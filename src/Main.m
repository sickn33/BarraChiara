#import "Storage.h"
#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>
#import <fcntl.h>
#import <notify.h>
#import <signal.h>
#import <sys/stat.h>
#import <unistd.h>

static NSString *const Prefs = @"selection.plist";
static BOOL locked(void) {
#ifdef BAR_TEST
    return NO;
#else
    NSDictionary *session = CFBridgingRelease(CGSessionCopyCurrentDictionary());
    return !session || [session[@"CGSSessionScreenIsLocked"] boolValue];
#endif
}
static BOOL supported(void) {
#ifdef BAR_TEST
    return YES;
#endif
    NSOperatingSystemVersion v = NSProcessInfo.processInfo.operatingSystemVersion;
    return v.majorVersion == 27 && v.minorVersion == 3;
}
static void message(NSString *title, NSString *detail) {
#ifdef BAR_TEST
    fprintf(stderr, "%s %s\n", title.UTF8String, detail.UTF8String);
    exit(6);
#endif
#ifndef BAR_TEST
    [NSApp activate];
#endif
    NSAlert *a = [NSAlert new];
    a.messageText = title;
    a.informativeText = detail;
    [a addButtonWithTitle:@"OK"];
    [a runModal];
}
#if defined(BAR_TEST)
static BOOL pendingLogin(void) { return NO; }
static BOOL mockLogin;
static BOOL loginActive(void) { return mockLogin; }
static void login(BOOL turnOn) { mockLogin = turnOn; }
#ifdef BAR_PANEL
#import "Panel.h"
#endif
#else
static BOOL pendingLogin(void) {
    return SMAppService.mainAppService.status == SMAppServiceStatusRequiresApproval;
}
static BOOL loginActive(void) { return SMAppService.mainAppService.status == SMAppServiceStatusEnabled; }
static void login(BOOL turnOn) {
    SMAppService *service = SMAppService.mainAppService;
    if (turnOn && !loginActive() && service.status != SMAppServiceStatusRequiresApproval) {
        NSError *e = nil;
        require([service registerAndReturnError:&e],
                e.localizedDescription
                    ?: @"Move the app to Applications and try enabling Open at login again.");
        require(loginActive() || service.status == SMAppServiceStatusRequiresApproval,
                @"macOS did not confirm registration.");
    } else if (!turnOn && (loginActive() || service.status == SMAppServiceStatusRequiresApproval)) {
        NSError *e = nil;
        require([service unregisterAndReturnError:&e],
                e.localizedDescription ?: @"Could not remove the login item.");
        require(service.status == SMAppServiceStatusNotRegistered ||
                    service.status == SMAppServiceStatusNotFound,
                @"macOS did not confirm removal of the login item.");
    }
}
#endif
@interface Controller : NSObject <NSApplicationDelegate>
@property(strong) Session *session;
@property(copy) NSArray *choice;
@property(copy) NSArray<NSButton *> *manualBoxes;
@property(strong) dispatch_source_t activityFile;
@property(strong) NSTimer *timer;
@property(strong) NSTimer *soon;
@property(strong) NSTimer *trailing;
@property(strong) NSTimer *settling;
@property NSTimeInterval scheduledUse;
@property BOOL pendingRecovery;
@property BOOL rebuilding;
@property(strong) NSTimer *rebuildTimer;
@property(copy) NSString *status;
@property BOOL panel, running, sleeping, refresh, ended, reported;
@property int lockFD;
@property(strong) NSMutableArray *signals;
@end

@implementation Controller
- (void)observeActivities {
    if (self.activityFile || self.sleeping || !self.running)
        return;
    int fd = open(uaFile().fileSystemRepresentation, O_EVTONLY | O_CLOEXEC);
    if (fd < 0)
        return;
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd,
                                                   DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME |
                                                       DISPATCH_VNODE_WRITE | DISPATCH_VNODE_REVOKE,
                                                   dispatch_get_main_queue());
    if (!src) {
        close(fd);
        return;
    }
    self.activityFile = src;
    dispatch_source_set_cancel_handler(src, ^{
        close(fd);
    });
    __weak Controller *weak = self;
    dispatch_source_set_event_handler(src, ^{
        Controller *owner = weak;
        if (!owner)
            return;
        if (owner.activityFile) {
            dispatch_source_cancel(owner.activityFile);
            owner.activityFile = nil;
        }
        [owner queue:NO];
    });
    dispatch_resume(src);
}
// A confirmed plist can predate the system's creation of the white item.
// Bound the refresh to a transition. Never repeatedly rewrite idle preferences.
- (void)cancelRecovery {
    [self.trailing invalidate];
    self.trailing = nil;
    [self.settling invalidate];
    self.settling = nil;
}
- (void)recoverAfterTransition {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    NSTimeInterval last = otherUse(self.choice, now);
    if (!self.pendingRecovery && (!last || last <= self.scheduledUse))
        return;
    [self cancelRecovery];
    self.pendingRecovery = NO;
    self.scheduledUse = last;
    NSTimeInterval delay = last ? MAX(1.0, 82.0 - (now - last)) : 52.0;
    __weak Controller *weak = self;
    self.trailing = [NSTimer scheduledTimerWithTimeInterval:delay
                                                    repeats:NO
                                                      block:^(NSTimer *t) {
                                                          (void)t;
                                                          [weak queue:YES];
                                                      }];
    self.settling = [NSTimer scheduledTimerWithTimeInterval:(last ? delay + 10 : 85)
                                                    repeats:NO
                                                      block:^(NSTimer *t) {
                                                          (void)t;
                                                          [weak queue:YES];
                                                      }];
}
- (void)cancelRebuild {
    [self.rebuildTimer invalidate];
    self.rebuildTimer = nil;
    self.rebuilding = NO;
}
// A preference write can succeed before the new menu exists. Separate the two
// writes across run-loop turns and recheck all active apps before committing.
- (NSString *)beginRebuild {
    [self cancelRebuild];
    NSString *why = [self.session beginRefresh];
    if (why)
        return why;
    __weak Controller *weak = self;
    self.rebuildTimer = [NSTimer scheduledTimerWithTimeInterval:1.2 repeats:NO block:^(NSTimer *timer) {
        Controller *owner = weak;
        if (!owner || owner.rebuildTimer != timer)
            return;
        owner.rebuildTimer = nil;
        [owner tick];
    }];
    return nil;
}
- (void)tick {
    if (!self.running || self.sleeping)
        return;
    [self observeActivities];
    if (self.panel || locked())
        return;
    @try {
        if (!supported()) {
            [self.session restore];
            self.status = @"Unsupported macOS version. Indicator management paused.";
            return;
        }
        if (self.rebuildTimer.valid) {
            if (!self.session.check())
                return;
            [self cancelRebuild];
        }
        BOOL rebuild = self.rebuilding;
        NSString *why = rebuild ? [self beginRebuild] : [self.session update:self.refresh];
        self.refresh = NO;
        if (rebuild && !why)
            return;
        if (why) {
            self.rebuilding = rebuild;
            [self cancelRecovery];
            self.pendingRecovery = YES;
        } else
            [self recoverAfterTransition];
        self.status = why;
        self.reported = NO;
    } @catch (NSException *e) {
        self.status = e.reason;
        if (!self.reported) {
            self.reported = YES;
            self.panel = YES;
            message(@"Change not confirmed", e.reason);
            self.panel = NO;
        }
    }
}
- (void)queue:(BOOL)force {
    self.refresh |= force;
    if (!self.running || self.sleeping || self.soon.valid)
        return;
    self.soon = [NSTimer scheduledTimerWithTimeInterval:0.35
                                                repeats:NO
                                                  block:^(NSTimer *t) {
                                                      (void)t;
                                                      self.soon = nil;
                                                      [self tick];
                                                  }];
}
- (void)pause:(NSNotification *)n {
    (void)n;
    if (self.activityFile) {
        dispatch_source_cancel(self.activityFile);
        self.activityFile = nil;
    }
    [self cancelRebuild];
    [self cancelRecovery];
    self.scheduledUse = 0;
    self.sleeping = YES;
    [self.timer invalidate];
    self.timer = nil;
    [self.soon invalidate];
    self.soon = nil;
}
- (void)resume:(NSNotification *)n {
    (void)n;
    if (!self.running)
        return;
    self.sleeping = NO;
    if (n) {
        [self cancelRebuild];
        self.rebuilding = YES;
    }
    if (!self.timer) {
        self.timer = [NSTimer scheduledTimerWithTimeInterval:15
                                                     repeats:YES
                                                       block:^(NSTimer *t) {
                                                           (void)t;
                                                           [self tick];
                                                       }];
        self.timer.tolerance = 2;
    }
    [self queue:YES];
}
- (void)launched:(NSNotification *)n {
    NSRunningApplication *other = n.userInfo[NSWorkspaceApplicationKey];
    [self queue:[other.bundleIdentifier isEqual:@"com.apple.MenuBarAgent"] ||
                [other.bundleIdentifier isEqual:Agent]];
}
- (void)watch {
    NSNotificationCenter *w = NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *name in @[
             NSWorkspaceWillSleepNotification, NSWorkspaceScreensDidSleepNotification,
             NSWorkspaceSessionDidResignActiveNotification
         ])
        [w addObserver:self selector:@selector(pause:) name:name object:nil];
    for (NSString *name in @[
             NSWorkspaceDidWakeNotification, NSWorkspaceScreensDidWakeNotification,
             NSWorkspaceSessionDidBecomeActiveNotification
         ])
        [w addObserver:self selector:@selector(resume:) name:name object:nil];
    for (NSString *name in
         @[ NSWorkspaceDidLaunchApplicationNotification, NSWorkspaceDidTerminateApplicationNotification ])
        [w addObserver:self selector:@selector(launched:) name:name object:nil];
    NSDistributedNotificationCenter *d = NSDistributedNotificationCenter.defaultCenter;
    [d addObserver:self selector:@selector(pause:) name:@"com.apple.screenIsLocked" object:nil];
    [d addObserver:self selector:@selector(resume:) name:@"com.apple.screenIsUnlocked" object:nil];
    for (NSString *name in @[
             @"com.apple.coregraphics.eventTapAdded",
             @"com.apple.accessibility.api-usage.live-activity-hidden-clients.changed"
         ]) {
        int token;
        notify_register_dispatch(name.UTF8String, &token, dispatch_get_main_queue(), ^(int t) {
            (void)t;
            [self queue:NO];
        });
    }
    self.signals = [NSMutableArray array];
    for (NSNumber *num in @[ @(SIGTERM), @(SIGINT) ]) {
        signal(num.intValue, SIG_IGN);
        dispatch_source_t source =
            dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, num.intValue, 0, dispatch_get_main_queue());
        dispatch_source_set_event_handler(source, ^{
            [NSApp terminate:nil];
        });
        [self.signals addObject:source];
        dispatch_resume(source);
    }
}
- (void)start:(NSArray *)choice {
    require(choice.count > 0, @"Select at least one app.");
    [self cancelRebuild];
    self.choice = choice;
    self.session = newSession(choice);
    self.running = YES;
    self.refresh = YES;
    self.pendingRecovery = NO;
    [self resume:nil];
}
- (void)finish {
    self.running = NO;
    [self pause:nil];
    [self.session restore];
    login(NO);
    require(saveState(Prefs, nil), @"Could not remove saved choices.");
    closeScopes();
    require(saveState(@"menu.plist", nil) && saveState(@"activity.plist", nil),
            @"Could not remove local access bookmarks.");
#ifdef BAR_PANEL
    if (mockLogin || self.running || loadState(Prefs) || loadState(@"restore.plist"))
        abort();
    fprintf(stderr, "Panel and restore passed\n");
#endif
    self.ended = YES;
}
- (void)followChanged:(NSButton *)sender {
    for (NSButton *box in self.manualBoxes)
        box.enabled = sender.state != NSControlStateValueOn;
}
- (void)configure {
    if (self.panel || self.ended)
        return;
    [self cancelRebuild];
    self.panel = YES;
    @try {
        if (self.running) {
            @try {
                [self.session restore];
            } @catch (NSException *e) {
                self.status = e.reason;
            }
        }
#ifndef BAR_TEST
        [NSApp activate];
#endif
        NSAlert *a = [NSAlert new];
#ifdef BAR_PANEL
        a.icon = [[NSImage alloc] initWithContentsOfFile:@"brand/icon.png"];
#endif
        NSArray *activeApps = currentApps();
        NSArray<NSString *> *tokens = candidates(activeApps, self.choice);
        BOOL needsAccess = !activeApps && !self.choice.count;
        a.messageText = self.running ? @"Manage your apps" : @"Choose your apps";
        NSString *desc = @"Choose trusted apps below or follow macOS to include every eligible app "
                         @"whose Live Activities you turn off, including future apps. "
                         @"This hides the white reminder while those apps control your Mac.";
        if (needsAccess)
            desc = @"Use a supported app first. Allow BarraChiara to read the activity list if macOS asks. "
                   @"No app is selected automatically.";
        else if (!tokens.count)
            desc = @"No eligible apps. Use an app that triggers the indicator and reopen BarraChiara. Both a "
                   @"bundle ID and a team ID are required.";
        else {
            for (NSDictionary *item in activeApps)
                if (!validIdentity(item[@"id"])) {
                    desc = @"An active app has no supported identity. The system indicator stays available "
                           @"while it is active.";
                    break;
                }
        }
        if (self.status.length && !needsAccess)
            desc = [NSString stringWithFormat:@"%@\n\n%@", self.status, desc];
        a.informativeText = desc;
        NSButton *follow = [NSButton checkboxWithTitle:@"Follow macOS Live Activities"
                                                 target:self action:@selector(followChanged:)];
        follow.state = [self.choice containsObject:FollowSystem];
        follow.toolTip = @"Use the Live Activities choices in Privacy & Security. Your manual list is saved.";
        NSButton *autoRun = [NSButton checkboxWithTitle:@"Open at login" target:nil action:nil];
        autoRun.state = loginActive() || pendingLogin();
        NSMutableArray<NSButton *> *boxes = [NSMutableArray array];
        if (tokens.count || follow.state) {
            CGFloat height = MIN(tokens.count, 4) * 54 + 4;
            NSView *body = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 368, height + 66)];
            NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 36, 368, height)];
            scroll.hasVerticalScroller = tokens.count > 4;
            scroll.autohidesScrollers = YES;
            scroll.borderType = NSBezelBorder;
            NSView *list = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 344, tokens.count * 54)];
            for (NSString *token in tokens) {
                NSArray *parts = [[token substringFromIndex:7] componentsSeparatedByString:@"|"];
                NSString *state = @"Inactive";
                for (NSDictionary *app in activeApps)
                    if ([app[@"id"] isEqual:token]) {
                        state = [app[@"compact"] boolValue] ? @"Ready" : @"Turn off Live Activities";
                        break;
                    }
                CGFloat bottom = (tokens.count - boxes.count - 1) * 54;
                NSButton *button = [NSButton checkboxWithTitle:parts.firstObject target:nil action:nil];
                button.frame = NSMakeRect(10, bottom + 26, 328, 23);
                button.cell.lineBreakMode = NSLineBreakByTruncatingMiddle;
                button.state = [self.choice containsObject:token];
                button.toolTip = token;
                // Keep the entire ID available for inspection when a checkbox truncates.
                button.accessibilityLabel = parts.firstObject;
                NSString *subtitle = [NSString stringWithFormat:@"Team %@   ·   %@", parts.lastObject, state];
                button.accessibilityHelp = subtitle;
                NSTextField *label = [NSTextField labelWithString:subtitle];
                label.font = [NSFont systemFontOfSize:11];
                label.textColor = NSColor.secondaryLabelColor;
                label.frame = NSMakeRect(28, bottom + 6, 310, 17);
                [list addSubview:button];
                [list addSubview:label];
                [boxes addObject:button];
            }
            self.manualBoxes = boxes;
            [self followChanged:follow];
            follow.frame = NSMakeRect(0, height + 40, 368, 24);
            [body addSubview:follow];
            scroll.documentView = list;
            [list scrollPoint:NSMakePoint(0, NSHeight(list.bounds))];
            [body addSubview:scroll];
            autoRun.frame = NSMakeRect(0, 2, 340, 24);
            [body addSubview:autoRun];
            a.accessoryView = body;
        }
        [a addButtonWithTitle:needsAccess ? @"Read activities" : self.running ? @"Apply" : @"Enable"];
        a.buttons.firstObject.enabled = needsAccess || tokens.count || follow.state;
        [a addButtonWithTitle:self.running ? @"Close" : @"Cancel"];
        if (self.running || [NSFileManager.defaultManager fileExistsAtPath:statePath(@"restore.plist")] ||
            [NSFileManager.defaultManager fileExistsAtPath:statePath(Prefs)] ||
            [NSFileManager.defaultManager fileExistsAtPath:statePath(@"menu.plist")] ||
            [NSFileManager.defaultManager fileExistsAtPath:statePath(@"activity.plist")] || loginActive() ||
            pendingLogin())
            [a addButtonWithTitle:@"Restore and Quit"];
#ifdef BAR_PANEL
        stage(a, boxes, autoRun, follow);
#endif
        NSInteger result = [a runModal];
        if (result == NSAlertThirdButtonReturn) {
            @try {
                [self finish];
            } @catch (NSException *e) {
                if (loadState(@"restore.plist")) {
                    openScopes(YES);
                    [self finish];
                } else
                    @throw;
            }
            [NSApp terminate:nil];
            return;
        }
        if (result != NSAlertFirstButtonReturn) {
            if (!self.running)
                [NSApp terminate:nil];
            return;
        }
        NSMutableArray *selected = [NSMutableArray array];
        if (needsAccess) {
            readActivityAccess();
            require(currentApps() != nil, @"No activity list yet. Use a supported app and try again.");
            dispatch_async(dispatch_get_main_queue(), ^{
                [self configure];
            });
            return;
        }
        for (NSUInteger i = 0; i < tokens.count; i++)
            if (boxes[i].state == NSControlStateValueOn) {
                if (![self.choice containsObject:tokens[i]] && boxes[i].intrinsicContentSize.width > 328) {
                    NSAlert *review = [NSAlert new];
                    review.messageText = @"Confirm the full app identity";
                    review.informativeText = tokens[i];
                    [review addButtonWithTitle:@"Cancel"];
                    [review addButtonWithTitle:@"Select"];
                    if ([review runModal] != NSAlertSecondButtonReturn) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            [self configure];
                        });
                        return;
                    }
                }
                [selected addObject:tokens[i]];
            }
        BOOL useSystem = follow.state == NSControlStateValueOn;
        if (!selected.count && !useSystem) {
            message(@"No app selected", @"Choose an app or use Restore and Quit to turn off BarraChiara.");
            dispatch_async(dispatch_get_main_queue(), ^{
                [self configure];
            });
            return;
        }
        require(supported(), @"This build requires macOS 27.3.x.");
        require(!locked(), @"Unlock your Mac first.");
        openScopes(YES);
        currentRows();
        NSArray *active = currentApps();
        require(active != nil, @"The activity list is unavailable. Unlock your Mac and try again.");
        BOOL previous = loginActive() || pendingLogin();
        BOOL wasRunning = self.running;
        NSArray *priorChoice = self.choice;
        NSDictionary *previousPrefs = nil;
        @try {
            previousPrefs = loadState(Prefs);
        } @catch (NSException *e) {
            require([NSFileManager.defaultManager
                        moveItemAtPath:statePath(Prefs)
                                toPath:statePath([@"damaged-selection-"
                                           stringByAppendingString:NSUUID.UUID.UUIDString])
                                 error:nil],
                    @"Cannot read your selection. The original file was preserved.");
        }
        @try {
            login(autoRun.state == NSControlStateValueOn);
            require(
                saveState(Prefs,
                          @{@"selected" : selected, @"followSystem" : @(useSystem),
                            @"login" : @(autoRun.state == NSControlStateValueOn)}),
                @"Could not save your selection.");
            [self start:useSystem ? [selected arrayByAddingObject:FollowSystem] : selected];
            [self observeActivities];
            self.status = [self.session update:YES];
            self.refresh = NO;
        } @catch (NSException *e) {
            self.running = NO;
            [self pause:nil];
            BOOL saved = saveState(Prefs, previousPrefs);
            login(previous);
            if (wasRunning && priorChoice.count)
                [self start:priorChoice];
            require(saved, @"Could not restore your previous selection.");

            @throw;
        }
        if (autoRun.state == NSControlStateValueOn && !loginActive())
            message(@"Approve Open at login",
                    @"Open System Settings → General → Login Items & Extensions and allow BarraChiara.");
        if (self.status) {
            self.pendingRecovery = YES;
            message(@"Waiting for eligible activity", self.status);
        }
    } @catch (NSException *e) {
        message(@"Setup incomplete", e.reason);
        if (!self.running)
            dispatch_async(dispatch_get_main_queue(), ^{
                [self configure];
            });
    } @finally {
        self.manualBoxes = nil;
        self.panel = NO;
        if (self.running)
            [self queue:NO];
    }
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    (void)n;
    self.lockFD = -1;
    @try {
        self.lockFD = exclusive();
        require(self.lockFD >= 0, @"Another copy of BarraChiara is running.");
        self.session = newSession(@[]);
        openScopes(NO);
        NSDictionary *opts = nil;
        @try {
            opts = loadState(Prefs);
        } @catch (NSException *e) {
            [self.session restore];
            self.status = @"Cannot read the saved selection. Select your apps again.";
        }
        self.choice = savedChoice(opts);
        if (!self.choice) {
            self.choice = @[];
            self.status = @"Saved app identities could not be verified. Select your apps again.";
        }
        [self watch];
        if (!supported()) {
            [self.session restore];
            message(@"Unsupported macOS version",
                    @"BarraChiara requires macOS 27.3.x. No new changes were made.");
            [NSApp terminate:nil];
            return;
        }
#ifdef BAR_TEST
#ifdef BAR_PANEL
        [self configure];
        if (!self.running || !mockLogin || ![entry(currentRows())[@"isAllowed"] isEqual:@NO] ||
            ![self.choice isEqual:savedChoice(loadState(Prefs))] || ![self.choice containsObject:FollowSystem])
            abort();
        [self applicationShouldHandleReopen:NSApp hasVisibleWindows:NO];
#else
        [self start:@[ candidates(currentApps(), @[]).firstObject ]];
#endif
        return;
#endif
        if (opts[@"login"] == (__bridge id)kCFBooleanTrue && loginActive() && self.choice.count &&
            supported()) {
            [self start:self.choice];
            return;
        }
        @try {
            [self.session restore];
        } @catch (NSException *e) {
            self.status = [NSString stringWithFormat:@"Restore pending. %@", e.reason];
        }
        [self configure];
    } @catch (NSException *e) {
        message(@"Could not start BarraChiara", e.reason);
        [NSApp terminate:nil];
    }
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)windows {
    (void)app;
    (void)windows;
    if (!self.panel && !self.ended)
        [self configure];
    return NO;
}
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)app {
    (void)app;
    if (!self.ended && self.lockFD >= 0) {
        @try {
            [self.session restore];
        } @catch (NSException *e) {
            fprintf(stderr, "%s\n", e.reason.UTF8String);
        }
    }
    closeScopes();
    return NSTerminateNow;
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        umask(0077);
        if (argc > 1 && strcmp(argv[1], "--check") == 0) {
            @try {
                printf("Open at login: %s\n", loginActive() ? "enabled" : "disabled");
                openScopes(NO);
                NSArray *apps = currentApps();
                NSArray *r = currentRows();
                printf("macOS 27.3: %s\nActivity list: %s\nMenu entries: %lu\nRestore journal present: %s\n",
                       supported() ? "yes" : "no", apps ? "available" : "unavailable",
                       (unsigned long)r.count / 2, loadState(@"restore.plist") ? "yes" : "no");
                closeScopes();
                return supported() && apps ? 0 : 2;
            } @catch (NSException *e) {
                fprintf(stderr, "%s\n", e.reason.UTF8String);
                return 1;
            }
        }
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) Controller *c = [Controller new];
        app.delegate = c;
        [app run];
        return 0;
    }
}
