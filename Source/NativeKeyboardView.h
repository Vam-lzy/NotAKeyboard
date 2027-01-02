#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol NativeKeyboardDelegate <NSObject>
- (NSInteger)kbDictate; // 1=started, 2=stopped, 0=unavailable in window, -1=system dictation disabled (settings opened)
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
- (void)kbRefreshClipboard;
- (void)kbPasteClipboardText:(NSString *)text;
- (void)kbClipboardTogglePin:(NSString *)text;
- (void)kbClipboardDelete:(NSString *)text fromPinned:(BOOL)pinned;
- (void)kbClipboardClearHistory;
- (void)kbPadLayoutChanged:(CGRect)pad left:(CGRect)left space:(CGRect)space right:(CGRect)right soloBtn:(CGRect)soloBtn resize:(CGRect)resize;
@end

@interface NativeKeyboardView : NSView
@property (nonatomic, weak, nullable) id<NativeKeyboardDelegate> delegate;

- (void)applyConfig:(NSDictionary *)cfg;
- (void)setRecentSymbols:(NSArray<NSString *> *)recent;
- (void)setClipboardHistory:(NSArray<NSString *> *)history pinned:(NSArray<NSString *> *)pinned;
- (void)applyRimeState:(NSDictionary *)state;
- (void)showToast:(NSString *)text duration:(NSTimeInterval)seconds;
- (void)setPadButton:(NSString *)key pressed:(BOOL)pressed;
- (void)setBallActiveZone:(NSInteger)zone;
- (void)setDictating:(BOOL)active;
- (void)clearComposition;
- (void)cancelAllTouches;
- (void)handleTouchId:(NSInteger)tid phase:(NSString *)phase point:(NSPoint)pt;
@end

NS_ASSUME_NONNULL_END
