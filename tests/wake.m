// Test the production controller against synthetic preferences. No distributed notifications.
#ifndef BAR_TEST
#error Isolated test build required
#endif
#define main applicationEntry
#import "../src/Main.m"
#undef main
#include <assert.h>

static void spin(double seconds) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:seconds];
    [[NSRunLoop currentRunLoop] runUntilDate:deadline];
}
static BOOL allowed(void) {
    return [entry(currentRows())[@"isAllowed"] isEqual:@YES];
}
static BOOL hidden(void) {
    return [entry(currentRows())[@"isAllowed"] isEqual:@NO];
}
int main(void) {
    @autoreleasepool {
        Controller *app = [Controller new];
        NSArray *original = currentRows();
        NSNotification *wake = [NSNotification notificationWithName:@"com.apple.screenIsUnlocked" object:nil];
        [app start:@[ currentApps().firstObject[@"id"] ]];
        spin(0.9);
        assert(hidden());
        [app pause:nil];
        [app resume:wake];
        spin(0.65);
        assert(allowed());
        [app tick];
        assert(allowed());
        [app pause:nil];
        spin(1.5);
        assert(allowed());
        [app resume:wake];
        spin(0.65);
        assert(allowed());
        [app resume:wake];
        spin(1.2);
        assert(allowed());
        spin(1.1);
        assert(hidden());
        [app pause:nil];
        [app resume:wake];
        spin(0.65);
        assert(allowed());
        NSString *(^check)(void) = app.session.check;
        app.session.check = ^NSString *{ return @"New app"; };
        [app tick];
        assert([currentRows() isEqual:original]);
        spin(1.5);
        assert([currentRows() isEqual:original]);
        app.session.check = check;
        [app tick];
        spin(2.0);
        assert(hidden());
        // On a real unlock, activity data can disappear until well after the first timer.
        [app pause:nil];
        app.session.check = ^NSString *{ return @"Waiting for activity data"; };
        [app resume:wake];
        spin(2.0);
        assert([currentRows() isEqual:original]);
        app.session.check = check;
        [app tick];
        assert(allowed());
        spin(2.0);
        assert(hidden());
        [app pause:nil];
        [app.session restore];
        assert([currentRows() isEqual:original]);
        // Exercise real file notifications without touching the user's preferences.
        NSData *initial = [NSData dataWithContentsOfFile:uaFile()];
        [app start:@[FollowSystem]];
        spin(1.2);
        assert(hidden());
        NSArray *apps = @[
            @{@"client":@{@"identityKey":@"bundle:org.example.Tiles", @"teamIdentifier":@"EXAMPLE001"}},
            @{@"client":@{@"identityKey":@"bundle:org.example.New", @"teamIdentifier":@"EXAMPLE003"}}
        ];
        for (NSNumber *optOut in @[@NO, @YES, @NO]) {
            NSMutableArray *off = [NSMutableArray arrayWithObject:@"org.example.Tiles"];
            if (optOut.boolValue)
                [off addObject:@"org.example.New"];
            NSDictionary *snapshot = @{@"DisplayInUseState":encode(@{@"version":@1, @"clients":apps}),
                                       @"APIUsageLiveActivityHiddenClients":off};
            assert([encode(snapshot) writeToFile:uaFile() atomically:YES]);
            spin(1.5);
            assert(optOut.boolValue ? hidden() : [currentRows() isEqual:original]);
        }
        [app pause:nil];
        [app.session restore];
        assert([initial writeToFile:uaFile() atomically:YES]);
        puts("New client, Live Activity opt-out and opt-in passed");
        puts("Wake, duplicate unlock, intervening lock, delayed activity data, unselected app and restore passed");
    }
}
