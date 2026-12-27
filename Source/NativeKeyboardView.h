#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol NativeKeyboardDelegate <NSObject>
- (BOOL)kbDictate;
- (void)kbEmitKey:(NSString *)k mods:(NSArray<NSString *> *)mods isText:(BOOL)isText;
- (NSDictionary *)kbRimeAction:(NSString *)op value:(nullable NSString *)val index:(NSInteger)idx;
- (void)kbSwitchMode:(NSInteger)mode;
- (void)kbSetPadStyle:(NSInteger)style;
- (void)kbToggleLock;
- (void)kbOpenSettings;
- (void)kbToggleBall;
- (void)kbHide;
- (void)kbSleep;
- (void)kbSwitchLanguage;
- (void)kbPlaySound;
- (void)kbDragBy:(CGPoint)delta;
- (void)kbResizeBy:(CGPoint)delta;
- (void)kbSetHeight:(CGFloat)height;
- (void)kbSaveRecentSyms:(NSArray<NSString *> *)list;
- (void)kbPadLayoutChanged:(CGRect)pad left:(CGRect)left right:(CGRect)right soloBtn:(CGRect)soloBtn resize:(CGRect)resize;
@end

@interface NativeKeyboardView : NSView
@property (nonatomic, weak, nullable) id<NativeKeyboardDelegate> delegate;

- (void)applyConfig:(NSDictionary *)cfg;
- (void)setRecentSymbols:(NSArray<NSString *> *)recent;
- (void)applyRimeState:(NSDictionary *)state;
- (void)showToast:(NSString *)text duration:(NSTimeInterval)seconds;
- (void)setPadButton:(NSString *)key pressed:(BOOL)pressed;
- (void)setBallActive:(BOOL)active;
- (void)clearComposition;
- (void)cancelAllTouches;
- (void)handleTouchId:(NSInteger)tid phase:(NSString *)phase point:(NSPoint)pt;
@end

NS_ASSUME_NONNULL_END
