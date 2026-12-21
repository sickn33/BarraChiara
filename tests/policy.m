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
        check(!reason(apps(@[ a, b ], ids), both), @"due app approvate");
        check(!reason(apps(@[ a ], ids), @[ Tiles ]), @"solo Tiles");
        check(!reason(apps(@[ b ], ids), @[ Canvas ]), @"solo Canvas");
        check(reason(apps(@[ a, b ], ids), @[ Tiles ]) != nil, @"scelta parziale");
        check(reason(apps(@[ a, b ], @[ m ]), both) != nil, @"attività blu abilitata");
        check(reason(apps(@[ a, fake(@"nuova", @"TEAM") ], ids), both) != nil, @"app sconosciuta");
        check(reason(apps(@[ fake(m, @"OTHER") ], ids), both) != nil, @"stesso bundle con Team ID diverso");
        check(reason(apps(@[ fake(m, @"") ], ids), both) != nil, @"Team ID mancante");
        check(reason(nil, both) != nil, @"stato non disponibile");
        check(reason(@[], both) != nil, @"nessuna app attiva");
        check(clients(@{}) == nil, @"schermo bloccato senza elenco");
        check(clients(
                  @{@"DisplayInUseState" : encode(
                      @{@"version" : @2,
                        @"clients" : @[ a ]})}) == nil,
              @"schema futuro");
        check(apps(@[ @{} ], ids) == nil, @"client non valido");
        check(fails(^{
                  rows(nil);
              }),
              @"menu mancante");
        check(fails(^{
                  rows(encode(@[ @{} ]));
              }),
              @"menu incompleto");
        NSArray *other = @[ @{@"bundle" : @{@"_0" : @"estranea"}}, @{@"isAllowed" : @YES, @"kept" : @7} ];
        NSDictionary *v = @{@"isAllowed" : @YES, @"keep" : @22};
        NSArray *before = replaceEntry(other, v);
        check(fails(^{
                  rows(encode([before arrayByAddingObjectsFromArray:before]));
              }),
              @"indicatore duplicato");
        check(fails(^{
                  entry(replaceEntry(other, @{@"isAllowed" : @"false"}));
              }),
              @"tipo errato");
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
                why = @"nuova";
        };
        [s update:YES];
        check(log && [entry(menu) isEqual:setting(v, NO)], @"applicazione e registro");
        int n = writes;
        [s update:NO];
        check(writes == n, @"nessuna scrittura a riposo");
        [s restore];
        check(!log && [menu isEqual:before], @"ripristino esatto");
        n = writes;
        [s restore];
        check(n == writes, @"doppio ripristino senza effetti");
        menu = other;
        [s update:YES];
        check(![entry(menu)[@"isAllowed"] boolValue], @"creazione temporanea");
        why = @"non scelta";
        [s update:NO];
        check(!log && [menu isEqual:other], @"nuova app ripristina lo stato");
        why = nil;
        menu = replaceEntry(other, setting(v, NO));
        n = writes;
        [s update:YES];
        [s restore];
        check(!log && writes == n, @"preferenza già nascosta intatta");
        menu = before;
        [s update:NO];
        menu = replaceEntry(menu, @{@"isAllowed" : @NO, @"keep" : @42});
        [s restore];
        check([entry(menu)[@"keep"] isEqual:@42] && [entry(menu)[@"isAllowed"] boolValue],
              @"metadati aggiornati preservati");
        menu = other;
        [s update:YES];
        menu = [menu arrayByAddingObjectsFromArray:other];
        [s restore];
        check([menu isEqual:[other arrayByAddingObjectsFromArray:other]], @"altre voci intatte");
        menu = before;
        mode = 1;
        n = writes;
        check(fails(^{
                  [s update:YES];
              }) &&
                  writes == n,
              @"registro non scrivibile");
        mode = 2;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:before],
              @"scrittura negata");
        mode = 3;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:before],
              @"falso successo della scrittura");
        menu = other;
        mode = 4;
        check(fails(^{
                  [s update:YES];
              }) &&
                  !log && [menu isEqual:other],
              @"seconda scrittura fallita e annullata");
        mode = 5;
        [s update:YES];
        check(!log && [menu isEqual:other], @"nuova app durante la transizione");
        why = nil;
        mode = 0;
        [s update:YES];
        mode = 2;
        check(fails(^{
                  [s restore];
              }) &&
                  log,
              @"registro conservato dopo revoca");
        mode = 0;
        [s restore];
        check(!log && [menu isEqual:other], @"ripresa dopo revoca");
        log = @{@"present" : @YES};
        n = writes;
        check(fails(^{
                  [s restore];
              }) &&
                  writes == n,
              @"registro danneggiato");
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
                    why = @"nuova";
                    [s update:YES];
                }
                [s restore];
                if (log || ![start isEqual:menu])
                    return 2;
            }
        }
        check(YES, @"1000 cicli di attivazione e ripristino");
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
        check(lastOtherUse(ua, both, 150) == 100, @"recupero dopo attività esterna");
        check(lastOtherUse(ua, both, 195) == 0, @"nessuna ripetizione per attività scadute");
        check(lastOtherUse(ua, @[ Canvas ], 150) == 140, @"scelta parziale in transizione");
        check(lastOtherUse(@{}, both, 150) == 0, @"storico assente");
        printf("%d verifiche superate\n", count);
        return 0;
    }
}
