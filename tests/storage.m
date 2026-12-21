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
            @"client" : @{@"identityKey" : @"bundle:com.example.altro", @"teamIdentifier" : @"ABCDE"}
        }];
    NSDictionary *d = @{
        @"DisplayInUseState" : encode(
            @{@"version" : @1,
              @"clients" : c}),
        @"APIUsageLiveActivityHiddenClients" : @[ @"org.example.Tiles" ]
    };
    require([encode(d) writeToFile:uaFile() atomically:YES], @"Dati di prova non salvati");
}
int main(int argc, char **argv) {
    @autoreleasepool {
        umask(0077);
        @try {
            require(argc == 2, @"Argomento mancante.");
            NSString *arg = [NSString stringWithUTF8String:argv[1]];
            NSString *file = [ccFolder() stringByAppendingPathComponent:@"it.test.barra.plist"];
            for (NSString *dir in @[ ccFolder(), uaFile().stringByDeletingLastPathComponent ])
                require([NSFileManager.defaultManager createDirectoryAtPath:dir
                                                withIntermediateDirectories:YES
                                                                 attributes:nil
                                                                      error:nil],
                        @"Cartella non creata.");
            NSArray *orig = @[ @{@"bundle" : @{@"_0" : @"estranea"}}, @{@"isAllowed" : @YES, @"kept" : @7} ];
            if ([arg isEqual:@"init"]) {
                check([encode(
                          @{@"trackedApplications" : encode(orig),
                            @"other" : @8}) writeToFile:file
                                             atomically:YES],
                      @"preferenze sintetiche su disco");
                active(NO);
                return 0;
            }
            int fd = exclusive();
            check(fd >= 0 && exclusive() < 0, @"esclusione seconda istanza");
            Session *s = newSession(@[ @"bundle:org.example.Tiles|EXAMPLE001" ]);
            NSData *u = [NSData dataWithContentsOfFile:uaFile()];
            if ([arg isEqual:@"apply"]) {
                check(![s update:YES] && [entry(currentRows())[@"isAllowed"] isEqual:@NO],
                      @"applicazione tramite CFPreferences");
                check(loadState(@"originale.plist") != nil, @"registro persistente");
                check([[NSData dataWithContentsOfFile:uaFile()] isEqual:u],
                      @"attività e permessi in sola lettura");
                return 0;
            }
            if ([arg isEqual:@"reopen"]) {
                check([entry(currentRows())[@"isAllowed"] isEqual:@NO], @"conferma da processo indipendente");
                active(YES);
                check([s update:NO] != nil && !loadState(@"originale.plist"),
                      @"nuova app dopo riavvio del processo");
                check([currentRows() isEqual:orig], @"ripristino dopo interruzione");
                active(NO);
                [s update:YES];
                [s restore];
                [s restore];
                check([currentRows() isEqual:orig], @"ripristino manuale idempotente");
                check([[NSDictionary dictionaryWithContentsOfURL:[NSURL fileURLWithPath:file]
                                                           error:nil][@"other"] isEqual:@8],
                      @"altre preferenze preservate");
                return 0;
            }
            if ([arg isEqual:@"verify"]) {
                check([currentRows() isEqual:orig] && !loadState(@"originale.plist"),
                      @"verifica finale indipendente");
                return 0;
            }
            return 2;
        } @catch (NSException *e) {
            fprintf(stderr, "%s\n", e.reason.UTF8String);
            return 1;
        }
    }
}
