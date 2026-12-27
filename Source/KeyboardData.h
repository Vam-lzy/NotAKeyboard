#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, KBKeyStyle) {
    KBKeyStyleNormal = 0,
    KBKeyStyleUtil,
    KBKeyStyleReturn,
    KBKeyStyleSpace,
    KBKeyStyleMod,
    KBKeyStyleSyllable,
    KBKeyStyleAccent,
};

@interface KBKeyDef : NSObject
@property (nonatomic, copy) NSString *keyId;      // action identifier, e.g. "A", "t3", "⌫", "command", "地球"
@property (nonatomic, copy) NSString *label;      // main display label
@property (nonatomic, copy, nullable) NSString *subLabel; // superscript or modifier sublabel
@property (nonatomic, copy, nullable) NSString *symbol;   // SF Symbol name if icon-based
@property (nonatomic, assign) CGFloat weight;     // relative width in row
@property (nonatomic, assign) KBKeyStyle style;
@end

@interface KBTheme : NSObject
@property (nonatomic, assign) BOOL dark;
@property (nonatomic, strong) NSColor *panelBg;
@property (nonatomic, strong) NSColor *panelBorder;
@property (nonatomic, strong) NSColor *keyTop;
@property (nonatomic, strong) NSColor *keyBottom;
@property (nonatomic, strong) NSColor *keyShadow;
@property (nonatomic, strong) NSColor *keyBorder;
@property (nonatomic, strong) NSColor *keyText;
@property (nonatomic, strong) NSColor *keySubText;
@property (nonatomic, strong) NSColor *utilTop;
@property (nonatomic, strong) NSColor *utilBottom;
@property (nonatomic, strong) NSColor *utilText;
@property (nonatomic, strong) NSColor *accentTop;
@property (nonatomic, strong) NSColor *accentBottom;
@property (nonatomic, strong) NSColor *accentShadow;
@property (nonatomic, strong) NSColor *pressedBg;
@property (nonatomic, strong) NSColor *sylTop;
@property (nonatomic, strong) NSColor *sylBottom;
@property (nonatomic, strong) NSColor *sylText;
@property (nonatomic, strong) NSColor *pillBg;
@property (nonatomic, strong) NSColor *pillPrimaryBg;
@property (nonatomic, strong) NSColor *pillText;
@property (nonatomic, strong) NSColor *pillActiveBg;
@property (nonatomic, strong) NSColor *pillActiveText;
@property (nonatomic, strong) NSColor *divider;
@property (nonatomic, strong) NSColor *padBgTop;
@property (nonatomic, strong) NSColor *padBgBottom;
@property (nonatomic, strong) NSColor *padBorder;
@property (nonatomic, strong) NSColor *padText;
@property (nonatomic, strong) NSColor *padClickBg;
@property (nonatomic, strong) NSColor *popupBg;
@property (nonatomic, strong) NSColor *popupBorder;
@property (nonatomic, strong) NSColor *mutedText;
+ (instancetype)themeForDark:(BOOL)dark;
@end

@interface KeyboardData : NSObject
+ (NSArray<KBKeyDef *> *)fnRow;
+ (NSArray<NSArray<KBKeyDef *> *> *)qwertyFullRows;
+ (NSArray<NSArray<KBKeyDef *> *> *)qwertySplitLeftRows;
+ (NSArray<NSArray<KBKeyDef *> *> *)qwertySplitRightRows;
+ (NSArray<NSArray<KBKeyDef *> *> *)nineSplitLeftNumpadRows;   // 4 rows x 3 cols (rail is separate)
+ (NSArray<KBKeyDef *> *)nineSplitLeftBottomRow;
+ (NSArray<NSArray<KBKeyDef *> *> *)nineSplitRightRows;       // 5 rows
+ (NSArray<NSArray<KBKeyDef *> *> *)nineFloatMainRows;        // 3 rows x 4 cols (rail is separate)
+ (NSArray<KBKeyDef *> *)nineFloatBottomRow;
+ (NSArray<NSArray<KBKeyDef *> *> *)numpadLayerRows;
+ (NSDictionary<NSString *, NSArray<NSString *> *> *)t9LongMap;
+ (NSArray<NSString *> *)railPunctuations;
+ (NSSet<NSString *> *)pairedSymbols;
+ (NSArray<NSDictionary *> *)kaomojiCategories; // @{@"id": ..., @"items": @[...]}
+ (NSArray<NSString *> *)emojiList;
+ (NSArray<NSString *> *)cnSymbols;
+ (NSArray<NSString *> *)enSymbols;
+ (NSArray<NSString *> *)mathSymbols;
+ (NSSet<NSString *> *)modifierKeys;
@end

NS_ASSUME_NONNULL_END
