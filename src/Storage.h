#import "Policy.h"
NSString *base(void);
NSString *statePath(NSString *file);
NSDictionary *loadState(NSString *file);
BOOL saveState(NSString *file, NSDictionary *value);
NSArray *currentApps(void);
NSArray *currentRows(void);
BOOL setRows(NSArray *list);
Session *newSession(NSArray *choice);
void openScopes(BOOL interactive);
void closeScopes(void);
int exclusive(void);
NSString *ccFolder(void);
NSString *uaFile(void);
NSTimeInterval otherUse(NSArray *chosen, NSTimeInterval now);
void readActivityAccess(void);
