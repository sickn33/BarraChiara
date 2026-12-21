#import "Storage.h"
#include <sys/stat.h>
#include <unistd.h>
static void check(BOOL condition, NSString *name) {
    printf("%s %s\n", condition ? "OK" : "FAIL", name.UTF8String);
    if (!condition)
        exit(1);
}
static void active(BOOL other) {
    NSMutableArray *c = [@[
        @{@"client" : @{@"identityKey" : @"bundle:org.example.Tiles", @"teamIdentifier" : @"EXAMPLE001"}}
    ] mutableCopy];
    if (other)
        [c addObject:@{
            @"client" : @{@"identityKey" : @"bundle:com.example.other", @"teamIdentifier" : @"ABCDE"}
        }];
    NSDictionary *d = @{
        @"DisplayInUseState" : encode(
            @{@"version" : @1,
              @"clients" : c}),
        @"APIUsageLiveActivityHiddenClients" : @[ @"org.example.Tiles" ]
    };
    require([encode(d) writeToFile:uaFile() atomically:YES], @"Could not save test data");
}
int main(int argc, char **argv) {
    @autoreleasepool {
        umask(0077);
        @try {
            require(argc == 2, @"Missing argument.");
            NSString *arg = [NSString stringWithUTF8String:argv[1]];
            NSString *file = [ccFolder() stringByAppendingPathComponent:@"org.example.menu.plist"];
            for (NSString *dir in @[ ccFolder(), uaFile().stringByDeletingLastPathComponent ])
                require([NSFileManager.defaultManager createDirectoryAtPath:dir
                                                withIntermediateDirectories:YES
                                                                 attributes:nil
                                                                      error:nil],
                        @"Could not create the directory.");
            NSArray *orig = @[ @{@"bundle" : @{@"_0" : @"unrelated"}}, @{@"isAllowed" : @YES, @"kept" : @7} ];
            if ([arg isEqual:@"init"]) {
                check([encode(
                          @{@"trackedApplications" : encode(orig),
                            @"other" : @8}) writeToFile:file
                                             atomically:YES],
                      @"synthetic preferences on disk");
                active(NO);
                return 0;
            }
            if ([arg isEqual:@"migration"]) {
                NSDictionary *sample = @{@"version" : @1, @"present" : @NO};
                check(saveState(@"originale.plist", sample) && saveState(@"restore.plist", sample),
                      @"create conflicting files");
                BOOL refused = NO;
                @try {
                    exclusive();
                } @catch (NSException *error) {
                    refused = YES;
                }
                check(refused && [loadState(@"originale.plist") isEqual:sample] &&
                          [loadState(@"restore.plist") isEqual:sample],
                      @"preserve conflicting recovery files");
                check(saveState(@"restore.plist", nil) && saveState(@"attivita.plist", sample) &&
                          saveState(@"scelta.plist", sample),
                      @"prepare previous beta state");
                int lock = exclusive();
                check(lock >= 0 && [loadState(@"restore.plist") isEqual:sample] &&
                          [loadState(@"activity.plist") isEqual:sample] &&
                          [loadState(@"selection.plist") isEqual:sample] && !loadState(@"originale.plist"),
                      @"migrate all previous beta state files");
                check(saveState(@"restore.plist", nil) && saveState(@"activity.plist", nil) &&
                          saveState(@"selection.plist", nil),
                      @"remove synthetic state");
                return 0;
            }
            int fd = exclusive();
            check(fd >= 0 && exclusive() < 0, @"second instance excluded");
            Session *s = newSession(@[ @"bundle:org.example.Tiles|EXAMPLE001" ]);
            NSData *u = [NSData dataWithContentsOfFile:uaFile()];
            if ([arg isEqual:@"apply"]) {
                check(![s update:YES] && [entry(currentRows())[@"isAllowed"] isEqual:@NO],
                      @"apply through CFPreferences");
                check(loadState(@"restore.plist") != nil, @"persistent journal");
                check([[NSData dataWithContentsOfFile:uaFile()] isEqual:u],
                      @"read-only activity and permissions");
                return 0;
            }
            if ([arg isEqual:@"reopen"]) {
                check([entry(currentRows())[@"isAllowed"] isEqual:@NO], @"independent process verification");
                active(YES);
                check([s update:NO] != nil && !loadState(@"restore.plist"), @"new app after process restart");
                check([currentRows() isEqual:orig], @"restore after interruption");
                active(NO);
                [s update:YES];
                [s restore];
                [s restore];
                check([currentRows() isEqual:orig], @"idempotent manual restore");
                check([[NSDictionary dictionaryWithContentsOfURL:[NSURL fileURLWithPath:file]
                                                           error:nil][@"other"] isEqual:@8],
                      @"unrelated preferences preserved");
                return 0;
            }
            if ([arg isEqual:@"verify"]) {
                check([currentRows() isEqual:orig] && !loadState(@"restore.plist"),
                      @"independent final verification");
                return 0;
            }
            return 2;
        } @catch (NSException *e) {
            fprintf(stderr, "%s\n", e.reason.UTF8String);
            return 1;
        }
    }
}
