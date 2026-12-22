// BarraChiara. Preference format adapted from NoLive v26.12.21. See NOTICE.
#import "Policy.h"
NSString *const Agent = @"com.apple.accessibility.AXVisualSupportAgent";
void require(BOOL ok, NSString *message) {
    if (!ok)
        @throw [NSException exceptionWithName:@"BarraChiara" reason:message userInfo:nil];
}
static BOOL dict(id v) { return [v isKindOfClass:NSDictionary.class]; }
static BOOL array(id v) { return [v isKindOfClass:NSArray.class]; }
static BOOL string(id v) { return [v isKindOfClass:NSString.class] && [v length] > 0; }
static BOOL boolean(id v) { return v && CFGetTypeID((__bridge CFTypeRef)v) == CFBooleanGetTypeID(); }
static id decode(NSData *d) {
    if (![d isKindOfClass:NSData.class] || !d.length)
        return nil;
    return [NSPropertyListSerialization propertyListWithData:d options:0 format:NULL error:nil];
}
NSData *encode(id v) {
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:v
                                                           format:NSPropertyListBinaryFormat_v1_0
                                                          options:0
                                                            error:nil];
    require(d != nil, @"Could not encode preferences.");
    return d;
}
// These are identifiers reported by macOS, not independently verified signatures.
BOOL validIdentity(id token) {
    if (!string(token) || [token length] > 274)
        return NO;
    static NSRegularExpression *pattern;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pattern = [NSRegularExpression
            regularExpressionWithPattern:@"\\Abundle:[a-zA-Z0-9-]+(?:[.][a-zA-Z0-9-]+)+[|][A-Z0-9]{10}\\z"
                                 options:0
                                   error:NULL];
    });
    return [pattern numberOfMatchesInString:token options:0 range:NSMakeRange(0, [token length])] == 1;
}
NSArray<NSString *> *candidates(NSArray *apps, NSArray *saved) {
    NSMutableOrderedSet *result = [NSMutableOrderedSet orderedSet];
    for (NSDictionary *app in apps)
        if (validIdentity(app[@"id"]))
            [result addObject:app[@"id"]];
    for (id token in saved)
        if (validIdentity(token))
            [result addObject:token];
    return result.array;
}
NSString *const FollowSystem = @"mode:follow-live-activities";
NSArray *savedChoice(NSDictionary *prefs) {
    if (!prefs)
        return @[];
    NSArray *ids = prefs[@"selected"];
    id mode = prefs[@"followSystem"];
    if (!array(ids) || ![candidates(nil, ids) isEqual:ids] || (mode && !boolean(mode)))
        return nil;
    return [mode boolValue] ? [ids arrayByAddingObject:FollowSystem] : ids;
}
NSArray *clients(NSDictionary *ua) {
    if (!dict(ua))
        return nil;
    NSDictionary *state = decode(ua[@"DisplayInUseState"]);
    if (!dict(state) || boolean(state[@"version"]) ||
        !([state[@"version"] isEqual:@1] || [state[@"version"] isEqual:@"1"]) || !array(state[@"clients"]))
        return nil;
    NSArray *hidden = ua[@"APIUsageLiveActivityHiddenClients"] ?: @[];
    if (!array(hidden))
        return nil;
    for (id item in hidden)
        if (!string(item))
            return nil;
    NSMutableArray *out = [NSMutableArray array];
    for (id item in state[@"clients"]) {
        if (!dict(item) || !dict(item[@"client"]))
            return nil;
        NSDictionary *who = item[@"client"];
        NSString *key = who[@"identityKey"], *team = who[@"teamIdentifier"];
        if (!string(key) || [key containsString:@"|"])
            return nil;
        NSString *name = string(who[@"displayName"]) ? who[@"displayName"] : key;
        NSString *appID = [key hasPrefix:@"bundle:"] ? [key substringFromIndex:7] : key;
        NSString *token = [NSString stringWithFormat:@"%@|%@", key, string(team) ? team : @""];
        [out addObject:@{@"id" : token, @"name" : name, @"compact" : @([hidden containsObject:appID])}];
    }
    return out;
}
NSString *reason(NSArray *apps, NSArray *chosen) {
    if (!apps)
        return @"No reliable activity data. Using the original indicator setting.";
    if (!apps.count)
        return @"No active apps.";
    for (NSDictionary *app in apps) {
        NSString *token = app[@"id"];
        if (!validIdentity(token))
            return @"An app has no supported identity. Using the original indicator setting.";
        if (![chosen containsObject:token]) {
            if (![chosen containsObject:FollowSystem])
                return @"An unselected app is active. Using the original indicator setting.";
            // A saved bundle ID still pins its team, even in follow mode.
            NSString *bundle = [token componentsSeparatedByString:@"|"].firstObject;
            NSString *prefix = [bundle stringByAppendingString:@"|"];
            for (NSString *saved in chosen)
                if ([saved hasPrefix:prefix])
                    return @"An app changed teams. Review its identity before continuing.";
        }
        if (app[@"compact"] != (__bridge id)kCFBooleanTrue)
            return [NSString
                stringWithFormat:@"Turn off Live Activities for %@ in System Settings first.", app[@"name"]];
    }
    return nil;
}
static NSDictionary *key(void) {
    return @{@"bundle" : @{@"_0" : Agent}};
}
static NSInteger indexOf(NSArray *a) {
    require(array(a) && a.count % 2 == 0, @"Unknown Control Center format.");
    NSInteger idx = -1;
    for (NSUInteger i = 0; i < a.count; i += 2) {
        require(dict(a[i]) && dict(a[i + 1]), @"Invalid menu item.");
        id b = a[i][@"bundle"];
        if (!b)
            continue;
        require(dict(b) && string(b[@"_0"]), @"Invalid menu identifier.");
        if ([b[@"_0"] isEqual:Agent]) {
            require(idx == -1 && boolean(a[i + 1][@"isAllowed"]), @"Ambiguous indicator entry.");
            idx = (NSInteger)i;
        }
    }
    return idx;
}
NSArray *rows(NSData *data) {
    NSArray *r = decode(data);
    indexOf(r);
    return r;
}
NSDictionary *entry(NSArray *a) {
    NSInteger i = indexOf(a);
    return i < 0 ? nil : a[i + 1];
}
NSArray *replaceEntry(NSArray *a, NSDictionary *value) {
    NSInteger i = indexOf(a);
    NSMutableArray *m = [a mutableCopy];
    if (i < 0) {
        if (value) {
            [m addObject:key()];
            [m addObject:value];
        }
    } else if (!value)
        [m removeObjectsInRange:NSMakeRange(i, 2)];
    else
        m[i + 1] = value;
    return m;
}
NSDictionary *setting(NSDictionary *before, BOOL allowed) {
    NSMutableDictionary *d = before ? [before mutableCopy]
                                    : [@{@"location" : key(),
                                         @"menuItemLocations" : @[ key() ]} mutableCopy];
    d[@"isAllowed"] = @(allowed);
    return d;
}
NSDictionary *restoring(NSDictionary *before, NSDictionary *now) {
    if (!now)
        return before;
    if (!before && [now isEqual:setting(nil, [now[@"isAllowed"] boolValue])])
        return nil;
    // Keep metadata written by the OS or by another app while we were running.
    return setting(now, before ? [before[@"isAllowed"] boolValue] : YES);
}
static BOOL same(id a, id b) { return a == b || [a isEqual:b]; }
@implementation Session
- (NSDictionary *)journal {
    NSDictionary *d = self.readJournal();
    if (d) {
        require(dict(d) && [d[@"version"] isEqual:@1] && boolean(d[@"present"]), @"Invalid restore journal.");
        if ([d[@"present"] boolValue])
            require(dict(d[@"before"]) && [d[@"before"][@"isAllowed"] isEqual:@YES] &&
                        boolean(d[@"before"][@"isAllowed"]),
                    @"Invalid restore value.");
        else
            require(!d[@"before"], @"Inconsistent restore data.");
    }
    return d;
}
- (void)set:(NSDictionary *)next from:(NSArray *)original {
    if (same(entry(original), next))
        return;
    NSArray *wanted = replaceEntry(original, next);
    require([original isEqual:self.readRows()], @"The menu changed during the operation. Try again.");
    require(self.writeRows(wanted), @"macOS did not accept the menu change.");
    require(same(entry(self.readRows()), next), @"macOS did not confirm the change.");
}
- (void)restore {
    NSDictionary *d = [self journal];
    if (!d)
        return;
    NSArray *a = self.readRows();
    [self set:restoring(d[@"before"], entry(a)) from:a];
    // Check both the backing store and the preference service again, even if set: was a no-op.
    NSDictionary *verified = entry(self.readRows());
    require(same(verified, restoring(d[@"before"], verified)),
            @"Restore was not confirmed. The journal was kept.");
    require(self.saveJournal(nil) && ![self journal],
            @"Restored the original setting but could not remove the journal.");
}
- (NSString *)update:(BOOL)refresh prepareOnly:(BOOL)prepareOnly {
    @try {
        NSString *why = self.check();
        if (why) {
            [self restore];
            return why;
        }
        NSDictionary *d = [self journal];
        NSArray *a = self.readRows();
        NSDictionary *v = entry(a);
        if (!d) {
            if (v && ![v[@"isAllowed"] boolValue])
                return @"Another setting already hides this icon.";
            d = v ? @{@"version" : @1, @"present" : @YES, @"before" : v}
                  : @{@"version" : @1, @"present" : @NO};
            require(self.saveJournal(d) && [d isEqual:[self journal]],
                    @"Could not save the original setting.");
        }
        if (!refresh && v && ![v[@"isAllowed"] boolValue])
            return nil;
        [self set:setting(v, YES) from:a];
        // Leave the indicator available while the system rebuilds its menu.
        if (prepareOnly)
            return nil;
        self.settle();
        why = self.check();
        if (why) {
            [self restore];
            return why;
        }
        a = self.readRows();
        [self set:setting(entry(a), NO) from:a];
        why = self.check();
        if (why)
            [self restore];
        return why;
    } @catch (NSException *e) {
        @try {
            [self restore];
        } @catch (NSException *e2) {
            require(NO, [NSString stringWithFormat:@"%@ Restore pending. %@", e.reason, e2.reason]);
        } @
        throw;
    }
}
- (NSString *)beginRefresh {
    return [self update:YES prepareOnly:YES];
}
- (NSString *)update:(BOOL)refresh {
    return [self update:refresh prepareOnly:NO];
}
@end

// macOS 27.3 can keep showing the blue activity for a recently departed client.
// Read only the source and its timestamp. Do not retain client history or target apps.
NSTimeInterval lastOtherUse(NSDictionary *ua, NSArray *chosen, NSTimeInterval now) {
    if (!dict(ua))
        return 0;
    NSDictionary *state = decode(ua[@"DisplayInUseState"]);
    if (!dict(state) || !array(state[@"usage"]))
        return 0;
    NSTimeInterval newest = 0;
    for (id item in state[@"usage"]) {
        if (!dict(item) || !dict(item[@"source"]) || !dict(item[@"usage"]))
            continue;
        NSString *key = item[@"source"][@"identityKey"];
        NSNumber *t = item[@"usage"][@"lastUsageTime"];
        if (!string(key) || ![t isKindOfClass:NSNumber.class])
            continue;
        if ([chosen containsObject:FollowSystem]) {
            NSArray *off = ua[@"APIUsageLiveActivityHiddenClients"];
            if (array(off) && [key hasPrefix:@"bundle:"] && [off containsObject:[key substringFromIndex:7]])
                continue;
        }
        BOOL selected = NO;
        for (NSString *token in chosen) {
            if (validIdentity(token) && [[token componentsSeparatedByString:@"|"].firstObject isEqual:key]) {
                selected = YES;
                break;
            }
        }
        if (selected)
            continue;
        double time = t.doubleValue;
        if (time > newest && time <= now && now - time < 92)
            newest = time;
    }
    return newest;
}
