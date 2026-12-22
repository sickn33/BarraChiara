#import "Policy.h"
#include <stdlib.h>
static NSString *const Tiles = @"bundle:org.example.Tiles|EXAMPLE001";
static NSString *const Canvas = @"bundle:org.example.Canvas|EXAMPLE002";
static int count = 0;
static void check(BOOL condition, NSString *name) {
    printf("%s %s\n", condition ? "OK" : "FAIL", name.UTF8String);
    if (!condition)
        exit(1);
    count++;
}
static BOOL fails(void (^operation)(void)) {
    @try {
        operation();
        return NO;
    } @catch (NSException *e) {
        return YES;
    }
}
static NSDictionary *fake(NSString *bundle, NSString *team) {
    return @{
        @"client" : @{@"identityKey" : [@"bundle:" stringByAppendingString:bundle], @"teamIdentifier" : team}
    };
}
static NSArray *apps(NSArray *list, NSArray *hidden) {
    return clients(@{
        @"DisplayInUseState" : encode(
            @{@"version" : @1,
              @"clients" : list}),
        @"APIUsageLiveActivityHiddenClients" : hidden
    });
}
int main() {
    @autoreleasepool {
        NSString *m = @"org.example.Tiles", *c = @"org.example.Canvas";
        NSDictionary *a = fake(m, @"EXAMPLE001"), *b = fake(c, @"EXAMPLE002");
        NSArray *both = @[ Tiles, Canvas ], *ids = @[ m, c ];
        NSString *third = @"bundle:dev.test.My-App|MYTEAM1234";
        NSArray *fresh = apps(@[ fake(@"dev.test.My-App", @"MYTEAM1234") ], @[ @"dev.test.My-App" ]);
        NSArray *automatic = @[ FollowSystem ];
        check([savedChoice(@{@"selected":both}) isEqual:both], @"existing settings stay manual");
        check([savedChoice(@{@"selected":@[], @"followSystem":@YES}) isEqual:automatic],
              @"follow mode survives a restart with no manual selection");
        check([savedChoice(@{@"selected":both, @"followSystem":@NO}) isEqual:both],
              @"switching back restores manual preferences");
        check(!savedChoice(@{@"selected":both, @"followSystem":@1}), @"reject a numeric mode");
        check(!savedChoice(@{@"selected":automatic}), @"mode cannot be smuggled in as an identity");
        check(!savedChoice(@{@"followSystem":@YES}), @"missing selection fails closed");
        check(!reason(fresh, automatic), @"follow a new app with Live Activities off");
        check(reason(apps(@[a,b], @[m]), automatic) != nil, @"respect an enabled Live Activity");
        check(!reason(apps(@[a,b], ids), @[Tiles, FollowSystem]), @"include apps outside the manual list");
        check(reason(apps(@[fake(m, @"EXAMPLE003")], ids), @[Tiles, FollowSystem]) != nil,
              @"preserve a saved team ID in follow mode");
        check(reason(apps(@[fake(m, @"")], ids), automatic) != nil, @"reject teamless apps in follow mode");
        check(reason(nil, automatic) && reason(@[], automatic), @"missing and empty data restore the indicator");
        check(reason(@[@{@"id":Tiles, @"compact":@1}], automatic) != nil, @"require an explicit boolean");
        check(!reason(fresh, @[ third ]), @"arbitrary selected app");
        check(reason(fresh, @[]) != nil, @"nothing selected by default");
        check(reason(fresh, both) != nil, @"new app is not auto-selected");
        check([candidates(fresh, both) isEqual:@[ third, Tiles, Canvas ]], @"retain inactive selections");
        check([candidates(apps(@[ a, a, b ], ids), both) isEqual:both], @"deduplicate active identities");
        check([candidates(nil, @[ third, @5, @"invalid" ]) isEqual:@[ third ]],
              @"discard corrupt selections");
        check(!validIdentity(@"bundle:org.example.Tiles|"), @"missing team");
        check(!validIdentity(@"path:/tmp/Helper|EXAMPLE001"), @"paths not selectable");
        check(!validIdentity(@"bundle:org.fake|EXAMPLE001|EXAMPLE002"), @"extra separator");
        check(!validIdentity(@"bundle:org.fake|EXAMPLE001\n"), @"reject newline");
        check(!validIdentity(@"bundle:org..fake|EXAMPLE001"), @"malformed bundle");
        check(!validIdentity(@"bundle:org.fake|example001"), @"malformed team");
        check(reason(apps(@[ fake(m, @"EXAMPLE003") ], ids), both) != nil, @"changed team");
        check(reason(apps(@[ a, fake(@"org.no.team", @"") ], ids), both) != nil,
              @"unidentified app blocks hiding");
        check(!clients(
                  @{@"DisplayInUseState" : encode(
                      @{@"version" : @YES,
                        @"clients" : @[ a ]})}),
              @"boolean schema version");
        check(!reason(apps(@[ a, b ], ids), both), @"two selected apps");
        check(!reason(apps(@[ a ], ids), @[ Tiles ]), @"Tiles only");
        check(!reason(apps(@[ b ], ids), @[ Canvas ]), @"Canvas only");
        check(reason(apps(@[ a, b ], ids), @[ Tiles ]) != nil, @"partial selection");
        check(reason(apps(@[ a, b ], @[ m ]), both) != nil, @"blue Live Activity enabled");
        check(reason(apps(@[ a, fake(@"new", @"TEAM") ], ids), both) != nil, @"unknown app");
        check(reason(apps(@[ fake(m, @"OTHER") ], ids), both) != nil, @"same bundle with a different team ID");
        check(reason(apps(@[ fake(m, @"") ], ids), both) != nil, @"missing team ID");
        check(reason(nil, both) != nil, @"state unavailable");
        check(reason(@[], both) != nil, @"no active app");
        check(clients(@{}) == nil, @"locked screen without an activity list");
        check(clients(
                  @{@"DisplayInUseState" : encode(
                      @{@"version" : @2,
                        @"clients" : @[ a ]})}) == nil,
              @"future schema");
        check(apps(@[ @{} ], ids) == nil, @"invalid client");
        check(fails(^{
                  rows(nil);
              }),
              @"missing menu");
        check(fails(^{
                  rows(encode(@[ @{} ]));
              }),
              @"incomplete menu");
        NSArray *other = @[ @{@"bundle" : @{@"_0" : @"unrelated"}}, @{@"isAllowed" : @YES, @"kept" : @7} ];
        NSDictionary *v = @{@"isAllowed" : @YES, @"keep" : @22};
        NSArray *before = replaceEntry(other, v);
        check(fails(^{
                  rows(encode([before arrayByAddingObjectsFromArray:before]));
              }),
              @"duplicate indicator");
        check(fails(^{
                  entry(replaceEntry(other, @{@"isAllowed" : @"false"}));
              }),
              @"incorrect value type");
        __block NSArray *menu = before;
        __block NSDictionary *log = nil;
        __block int writes = 0, mode = 0;
        __block NSString *why = nil;
        Session *s = [Session new];
        s.readRows = ^{
            return rows(encode(menu));
        };
        s.writeRows = ^BOOL(NSArray *r) {
            writes++;
            if (mode == 2)
                return NO;
            if (mode == 3)
                return YES;
            if (mode == 4 && entry(r) && ![entry(r)[@"isAllowed"] boolValue])
                return NO;
            menu = r;
            return YES;
        };
        s.readJournal = ^{
            return log;
        };
        s.saveJournal = ^BOOL(NSDictionary *d) {
            if (mode == 1)
                return NO;
            log = d;
            return YES;
        };
        s.check = ^NSString * {
            return why;
        };
        s.settle = ^{
            if (mode == 5)
                why = @"new";
        };
        [s update:YES];
        check(log && [entry(menu) isEqual:setting(v, NO)], @"apply and journal");
        int n = writes;
        [s update:NO];
        check(writes == n, @"no idle writes");
        [s restore];
        check(!log && [menu isEqual:before], @"exact restoration");
        n = writes;
        [s restore];
        check(n == writes, @"repeated restore is idempotent");
        menu = other;
        [s update:YES];
        check(![entry(menu)[@"isAllowed"] boolValue], @"temporary entry creation");
        why = @"unselected";
        [s update:NO];
        check(!log && [menu isEqual:other], @"new app restores the previous state");
        why = nil;
        menu = replaceEntry(other, setting(v, NO));
        n = writes;
        [s update:YES];
        [s restore];
        check(!log && writes == n, @"existing hidden preference preserved");
        menu = before;
        [s update:NO];
        menu = replaceEntry(menu, @{@"isAllowed" : @NO, @"keep" : @42});
        [s restore];
        check([entry(menu)[@"keep"] isEqual:@42] && [entry(menu)[@"isAllowed"] boolValue],
              @"updated metadata preserved");
        menu = other;
        [s update:YES];
        menu = [menu arrayByAddingObjectsFromArray:other];
        [s restore];
        check([menu isEqual:[other arrayByAddingObjectsFromArray:other]], @"unrelated entries untouched");
        menu = before;
        mode = 1;
        n = writes;
        check(fails(^{
                  [s update:YES];
              }) &&
                  writes == n,
              @"unwritable journal");
        mode = 2;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:before],
              @"write denied");
        mode = 3;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:before],
              @"unconfirmed write");
        menu = other;
        mode = 4;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:other],
              @"rollback after failed second write");
        mode = 5;
        [s update:YES];
        check(!log && [menu isEqual:other], @"new app during transition");
        why = nil;
        mode = 0;
        [s update:YES];
        mode = 2;
        check(fails(^{
                  [s restore];
              }) &&
                  log,
              @"journal retained after access revocation");
        mode = 0;
        [s restore];
        check(!log && [menu isEqual:other], @"recovery after access revocation");
        log = @{@"present" : @YES};
        n = writes;
        check(fails(^{
                  [s restore];
              }) &&
                  writes == n,
              @"damaged journal");
        log = nil;
        mode = 0;
        for (int i = 0; i < 1000; i++) {
            @autoreleasepool {
                NSArray *start = i % 2 ? before : other;
                menu = start;
                why = nil;
                [s update:YES];
                [s update:NO];
                if (i % 3 == 0) {
                    why = @"new";
                    [s update:YES];
                }
                [s restore];
                if (log || ![start isEqual:menu])
                    return 2;
            }
        }
        check(YES, @"1000 apply and restore cycles");
        NSArray *recent = @[
            @{@"source" : @{@"identityKey" : @"bundle:other"},
              @"usage" : @{@"lastUsageTime" : @100}},
            @{
                @"source" : @{@"identityKey" : @"bundle:org.example.Tiles"},
                @"usage" : @{@"lastUsageTime" : @140}
            },
            @{@"source" : @{@"identityKey" : @"bundle:other"},
              @"usage" : @{@"lastUsageTime" : @999}}
        ];
        NSDictionary *ua = @{@"DisplayInUseState" : encode(@{@"usage" : recent})};
        NSDictionary *followUA = @{@"DisplayInUseState":ua[@"DisplayInUseState"],
                                    @"APIUsageLiveActivityHiddenClients":@[m]};
        check(lastOtherUse(followUA, automatic, 150) == 100, @"avoid retries for an opted-out app");
        check(lastOtherUse(ua, automatic, 150) == 140, @"retry a recent Live Activity transition");
        check(lastOtherUse(ua, both, 150) == 100, @"recovery after external activity");
        check(lastOtherUse(ua, both, 195) == 0, @"expired activity does not trigger a retry");
        check(lastOtherUse(ua, @[ Canvas ], 150) == 140, @"partial selection during transition");
        check(lastOtherUse(@{}, both, 150) == 0, @"no history");
        printf("%d checks passed\n", count);
        return 0;
    }
}
