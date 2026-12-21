// Scoped preference access. The app leaves privacy permissions and Live Activities untouched.
#import "Storage.h"
#import <AppKit/AppKit.h>
#import <sys/file.h>
#import <sys/stat.h>
#import <unistd.h>
static NSString *homePath(void) {
#ifdef BAR_TEST
    NSString *p = NSProcessInfo.processInfo.environment[@"BAR_TEST_HOME"];
    require(
        [p.lastPathComponent hasPrefix:@"BarraChiaraTest."] &&
            [p.stringByDeletingLastPathComponent isEqual:NSTemporaryDirectory().stringByStandardizingPath],
        @"Invalid test directory.");
    return p;
#else
    return NSHomeDirectory();
#endif
}
static NSString *const tracked = @"trackedApplications";
static NSString *const journal = @"restore.plist";
static NSMutableArray<NSURL *> *scopes;
NSString *base(void) {
    return [homePath()
        stringByAppendingPathComponent:@"Library/Application Support/io.github.sickn33.BarraChiara"];
}
NSString *statePath(NSString *file) { return [base() stringByAppendingPathComponent:file]; }
static void ensureFolder(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    require([fm createDirectoryAtPath:base()
                withIntermediateDirectories:YES
                                 attributes:@{
                                     NSFilePosixPermissions : @0700
                                 }
                                      error:nil],
            @"Local storage unavailable.");
    struct stat s;
    require(!lstat(base().fileSystemRepresentation, &s) && S_ISDIR(s.st_mode) && s.st_uid == getuid() &&
                !(s.st_mode & 0077),
            @"Your state directory must be private.");
}
// Exact legacy disk keys from beta 1. Only the lock owner may migrate them.
// Never merge or overwrite two recovery records.
static void migrateLegacyState(void) {
    NSDictionary *names = @{
        @"originale.plist" : @"restore.plist",
        @"scelta.plist" : @"selection.plist",
        @"attivita.plist" : @"activity.plist"
    };
    NSMutableArray *pending = [NSMutableArray array];
    for (NSString *old in names) {
        struct stat st;
        if (lstat(statePath(old).fileSystemRepresentation, &st)) {
            require(errno == ENOENT, @"Cannot inspect a previous state file.");
            continue;
        }
        require(S_ISREG(st.st_mode) && st.st_uid == getuid(), @"Invalid previous state file.");
        require(lstat(statePath(names[old]).fileSystemRepresentation, &st) && errno == ENOENT,
                @"Two state files conflict. Keep both and review them before retrying.");
        [pending addObject:old];
    }
    // Move without decoding. A damaged selection must not block recovery of the menu setting.
    for (NSString *old in pending) {
        NSString *next = names[old];
        require([NSFileManager.defaultManager moveItemAtPath:statePath(old) toPath:statePath(next) error:nil],
                @"Could not migrate the previous beta's state. Keep the original files.");
    }
}
int exclusive(void) {
    ensureFolder();
    int fd = open(statePath(@"session.lock").fileSystemRepresentation,
                  O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    require(fd >= 0, @"Could not lock this session.");
    if (flock(fd, LOCK_EX | LOCK_NB)) {
        close(fd);
        return -1;
    }
    @try {
        migrateLegacyState();
    } @catch (NSException *error) {
        close(fd);
        @throw;
    }
    return fd;
}
NSDictionary *loadState(NSString *file) {
    NSString *p = statePath(file);
    struct stat s;
    if (lstat(p.fileSystemRepresentation, &s)) {
        require(errno == ENOENT, @"Local state is inaccessible.");
        return nil;
    }
    require(S_ISREG(s.st_mode) && s.st_uid == getuid(), @"Invalid state file.");
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfURL:[NSURL fileURLWithPath:p] error:nil];
    require(d != nil, @"Unreadable state file. Keep it for recovery.");
    return d;
}
BOOL saveState(NSString *file, NSDictionary *value) {
    ensureFolder();
    NSString *p = statePath(file);
    if (!value)
        return unlink(p.fileSystemRepresentation) == 0 || errno == ENOENT;
    NSData *d = encode(value);
    return [d writeToFile:p options:NSDataWritingAtomic error:nil] && [value isEqual:loadState(file)];
}
NSString *ccFolder(void) {
#ifdef BAR_TEST
    return [homePath() stringByAppendingPathComponent:@"test-menu"];
#else
    return [homePath() stringByAppendingPathComponent:
                           @"Library/Group Containers/group.com.apple.controlcenter/Library/Preferences"];
#endif
}
static NSString *ccDomain(void) {
#ifdef BAR_TEST
    return [ccFolder() stringByAppendingPathComponent:@"org.example.menu"];
#else
    return [ccFolder() stringByAppendingPathComponent:@"group.com.apple.controlcenter"];
#endif
}
static NSString *ccFile(void) { return [ccDomain() stringByAppendingPathExtension:@"plist"]; }
NSString *uaFile(void) {
    return [homePath() stringByAppendingPathComponent:@"Library/Preferences/com.apple.universalaccess.plist"];
}
static NSDictionary *readPlist(NSString *path) {
    return [NSDictionary dictionaryWithContentsOfURL:[NSURL fileURLWithPath:path] error:nil];
}
NSArray *currentApps(void) {
    NSArray *disk = clients(readPlist(uaFile()));
#ifndef BAR_TEST
    // Fail open for the indicator if the OS has already reported a new client
    // that has not reached the backing file yet.
    if (!disk)
        return nil;
    CFStringRef ua = CFSTR("com.apple.universalaccess");
    if (!CFPreferencesSynchronize(ua, kCFPreferencesCurrentUser, kCFPreferencesAnyHost))
        return nil;
    id raw = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("DisplayInUseState"), ua,
                                                      kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    id hidden = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("APIUsageLiveActivityHiddenClients"), ua,
                                                         kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if (raw) {
        NSArray *fresh = clients(
            @{@"DisplayInUseState" : raw,
              @"APIUsageLiveActivityHiddenClients" : hidden ?: @[]});
        if (!fresh)
            return nil;
        if (![fresh isEqual:disk])
            return nil;
    }
#endif
    return disk;
}
NSArray *currentRows(void) {
    CFStringRef domain = (__bridge CFStringRef)ccDomain();
    require(CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost),
            @"Could not synchronize menu preferences.");
    NSData *cf = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)tracked, domain,
                                                          kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    NSDictionary *p = readPlist(ccFile());
    require(p && cf, @"Could not read Control Center preferences.");
    NSArray *disk = rows(p[tracked]);
    require([rows(cf) isEqual:disk], @"Menu preferences are changing. The restore journal was kept.");
    return disk;
}
BOOL setRows(NSArray *list) {
    CFStringRef domain = (__bridge CFStringRef)ccDomain();
    if (!CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost))
        return NO;
    NSData *prior = CFBridgingRelease(CFPreferencesCopyValue(
        (__bridge CFStringRef)tracked, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    NSArray *latest = rows(prior);
    if (![latest isEqual:currentRows()])
        return NO;
    NSArray *merged = replaceEntry(latest, entry(list));
    if (![merged isEqual:list])
        return NO;
    CFPreferencesSetValue((__bridge CFStringRef)tracked, (__bridge CFDataRef)encode(merged), domain,
                          kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost))
        return NO;
    for (int n = 0; n < 12; n++) {
        NSData *ondisk = readPlist(ccFile())[tracked];
        if (ondisk && [rows(ondisk) isEqual:list])
            return YES;
        usleep(25000);
    }
    return NO;
}
static BOOL matches(NSURL *url, NSString *path) {
    return url.isFileURL && [url.URLByStandardizingPath.path isEqual:path] &&
           [url.URLByResolvingSymlinksInPath.path
               isEqual:[NSURL fileURLWithPath:path].URLByResolvingSymlinksInPath.path];
}
static BOOL available(BOOL cc) {
    NSString *p = cc ? ccFile() : uaFile();
    return readPlist(p) != nil && (!cc || access(p.fileSystemRepresentation, W_OK) == 0);
}
static void permit(BOOL cc, BOOL interactive) {
    NSString *p = cc ? ccFolder() : uaFile();
    NSString *file = cc ? @"menu.plist" : @"activity.plist";
    NSData *mark = nil;
    @try {
        mark = loadState(file)[@"data"];
    } @catch (NSException *exception) {
        NSLog(@"BarraChiara could not read a bookmark. Reopen settings to try again.");
    }
    BOOL stale = NO;
    if ([mark isKindOfClass:NSData.class]) {
        NSURL *url = [NSURL URLByResolvingBookmarkData:mark
                                               options:NSURLBookmarkResolutionWithSecurityScope |
                                                       NSURLBookmarkResolutionWithoutUI
                                         relativeToURL:nil
                                   bookmarkDataIsStale:&stale
                                                 error:nil];
        if (matches(url, p) && [url startAccessingSecurityScopedResource]) {
            [scopes addObject:url];
            if (stale) {
                NSData *fresh =
                    [url bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope |
                                                 (cc ? 0
                                                     : NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess)
                        includingResourceValuesForKeys:nil
                                         relativeToURL:nil
                                                 error:nil];
                if (fresh)
                    saveState(file, @{@"data" : fresh});
            }
        }
    }
    if (!interactive || available(cc))
        return;
    NSOpenPanel *panel = NSOpenPanel.openPanel;
    panel.title = cc ? @"Access menu preferences" : @"Read active apps";
    panel.message = cc ? @"Select only the Preferences folder inside the Control Center container."
                       : @"Select only com.apple.universalaccess.plist to read the active app list.";
    panel.directoryURL = [NSURL fileURLWithPath:p.stringByDeletingLastPathComponent isDirectory:YES];
    panel.showsHiddenFiles = YES;
    panel.canChooseDirectories = cc;
    panel.canChooseFiles = !cc;
    panel.canCreateDirectories = NO;
    panel.allowsMultipleSelection = NO;
    require(panel.runModal == NSModalResponseOK, @"Access cancelled.");
    require(matches(panel.URL, p), @"Unexpected path. No access was saved.");
    if ([panel.URL startAccessingSecurityScopedResource])
        [scopes addObject:panel.URL];
    require(available(cc), @"Access unavailable.");
    NSData *b =
        [panel.URL bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope |
                                           (cc ? 0 : NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess)
            includingResourceValuesForKeys:nil
                             relativeToURL:nil
                                     error:nil];
    require(b && saveState(file, @{@"data" : b}), @"Could not save the access bookmark.");
}
void readActivityAccess(void) {
    closeScopes();
    scopes = [NSMutableArray array];
    permit(NO, YES);
}
void closeScopes(void) {
    for (NSURL *url in scopes)
        [url stopAccessingSecurityScopedResource];
    scopes = nil;
}
void openScopes(BOOL interactive) {
    closeScopes();
    scopes = [NSMutableArray array];
    permit(YES, interactive);
    permit(NO, interactive);
}
Session *newSession(NSArray *choice) {
    Session *s = [Session new];
    s.readRows = ^{
        return currentRows();
    };
    s.writeRows = ^BOOL(NSArray *list) {
        return setRows(list);
    };
    s.check = ^NSString * {
        return reason(currentApps(), choice);
    };
    s.readJournal = ^{
        return loadState(journal);
    };
    s.saveJournal = ^BOOL(NSDictionary *d) {
        return saveState(journal, d);
    };
    s.settle = ^{
        usleep(150000);
    };
    return s;
}
NSTimeInterval otherUse(NSArray *chosen, NSTimeInterval now) {
    return lastOtherUse(readPlist(uaFile()), chosen, now);
}
