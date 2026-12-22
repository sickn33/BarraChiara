#import <Foundation/Foundation.h>

extern NSString *const Agent;
BOOL validIdentity(id token);
NSArray<NSString *> *candidates(NSArray *apps, NSArray *saved);

NSArray *clients(NSDictionary *ua);
NSString *reason(NSArray *apps, NSArray *chosen);
NSArray *rows(NSData *data);
NSData *encode(id value);
NSDictionary *entry(NSArray *array);
NSArray *replaceEntry(NSArray *array, NSDictionary *value);
NSDictionary *setting(NSDictionary *before, BOOL allowed);
NSDictionary *restoring(NSDictionary *before, NSDictionary *now);

@interface Session : NSObject
@property(copy) NSArray * (^readRows)(void);
@property(copy) BOOL (^writeRows)(NSArray *);
@property(copy) NSDictionary * (^readJournal)(void);
@property(copy) BOOL (^saveJournal)(NSDictionary *);
@property(copy) NSString * (^check)(void);
@property(copy) void (^settle)(void);
- (void)restore;
- (NSString *)beginRefresh;
- (NSString *)update:(BOOL)refresh;
@end
void require(BOOL ok, NSString *message);
NSTimeInterval lastOtherUse(NSDictionary *ua, NSArray *chosen, NSTimeInterval now);
