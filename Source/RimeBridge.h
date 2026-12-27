#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface RimeBridge : NSObject
@property (nonatomic, readonly) BOOL ready;
@property (nonatomic, readonly) BOOL composing;

- (instancetype)initWithSharedDir:(NSString *)sharedDir userDir:(NSString *)userDir;
- (NSDictionary *)processInput:(NSString *)action value:(nullable NSString *)value;
- (NSDictionary *)selectCandidate:(NSInteger)index;
- (NSDictionary *)deleteCandidate:(NSInteger)index;
- (NSDictionary *)lockSyllable:(NSString *)syllable;
- (NSDictionary *)resetState;
- (NSString *)userPhrasePath;
- (void)redeploy;
- (void)shutdown;
@end

NS_ASSUME_NONNULL_END
