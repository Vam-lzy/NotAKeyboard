#import "NativeKeyboardView.h"
#import "KeyboardData.h"
#import <QuartzCore/QuartzCore.h>

static const NSTimeInterval SleepHoldDuration=1.5;
@interface KBItem : NSObject
@property (nonatomic, assign) CGRect rect;
@property (nonatomic, copy) NSString *kid;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, copy, nullable) NSString *subLabel;
@property (nonatomic, copy, nullable) NSString *symbol;
@property (nonatomic, assign) KBKeyStyle style;
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) BOOL dim;
@property (nonatomic, assign) BOOL railHint;
@property (nonatomic, assign) BOOL isPill;
@property (nonatomic, assign) BOOL isIcon;
@property (nonatomic, assign) BOOL isTool;
@property (nonatomic, assign) BOOL isCand;
@property (nonatomic, assign) BOOL isMenuRow;
@property (nonatomic, assign) BOOL isSymCell;
@property (nonatomic, assign) BOOL isChip;
@property (nonatomic, assign) BOOL isDelDo;
@property (nonatomic, assign) BOOL isDelNo;
@property (nonatomic, assign) BOOL isEditOp;
@property (nonatomic, assign) BOOL isNavArrow;
@property (nonatomic, assign) BOOL isSelToggle;
@property (nonatomic, assign) BOOL isEmoji;
@property (nonatomic, assign) BOOL isKaomoji;
@property (nonatomic, assign) BOOL isClipText;
@property (nonatomic, assign) BOOL isPressedOverride;
@end
@implementation KBItem
@end

@interface KBTouch : NSObject
@property (nonatomic, copy) NSString *kid;
@property (nonatomic, assign) CGRect originRect;
@property (nonatomic, assign) NSPoint pt;
@property (nonatomic, assign) NSPoint startPt;
@property (nonatomic, assign) double startTime;
@property (nonatomic, assign) double travel;
@property (nonatomic, assign) BOOL repeat;
@property (nonatomic, assign) BOOL swipeCand;
@property (nonatomic, assign) NSInteger scrollKind; // 0=none, 1=rail, 2=symGrid
@property (nonatomic, assign) BOOL scrolled;
@property (nonatomic, assign) BOOL spaceMoved, dictated;
@property (nonatomic, assign) CGFloat spaceAnchorX;
@property (nonatomic, copy, nullable) NSString *flickDigit;
@property (nonatomic, assign) BOOL swipedClear;
@property (nonatomic, assign) BOOL didLongCand;
@property (nonatomic, assign) BOOL popOpen;
@property (nonatomic, assign) CGFloat startPanelHeight;
@property (nonatomic, strong, nullable) NSTimer *timer;
@property (nonatomic, strong, nullable) NSTimer *loopTimer;
@end
@implementation KBTouch
@end

@implementation NativeKeyboardView {
    // Config
    NSInteger _mode;      // 1..5
    NSInteger _padStyle;  // 0=off, 1=combo, 2=solo
    BOOL _atTop;
    BOOL _locked;
    BOOL _showFn;
    BOOL _sound;
    BOOL _minimized;
    BOOL _ballDictate;
    BOOL _ballPad;
    BOOL _dark, _glass;
    CGFloat _clarity;
    NSInteger _ballActiveZone; // 0=none, 1=keyboard/single, 2=dictate, 3=pad
    BOOL _dictating;
    BOOL _padLeftPressed;
    BOOL _padSpacePressed;
    BOOL _padRightPressed;

    // Input & Layer state
    NSString *_layer;         // @"", @"编辑", @"123", @"最近", @"颜文字", @"表情", @"中文符号", @"英文符号", @"更多"
    NSString *_openMenu;      // @"", @"mode", @"pad"
    NSString *_kaoCat;
    BOOL _editSelecting;
    BOOL _english;
    NSInteger _returnNine;
    NSMutableDictionary<NSString *, NSNumber *> *_mods; // 1=sticky, 2=hold
    NSString *_lastModKey;
    double _lastModTime;
    NSMutableArray<NSString *> *_recentSyms;
    NSArray<NSString *> *_clipHistory;
    NSArray<NSString *> *_clipPinned;
    NSInteger _clipTab; // 0=history, 1=pinned

    // Rime state
    BOOL _rimeActive;
    NSString *_rimePrefix;
    NSString *_rimePending;
    NSString *_rimeRaw;
    NSArray<NSString *> *_rimeSyls;
    NSArray<NSDictionary *> *_rimeCands;
    BOOL _rimeHasMore;
    BOOL _expanded;
    NSInteger _candOffset;
    NSInteger _candPageEnd;
    NSInteger _sylStart;
    NSMutableArray<NSNumber *> *_historyPages;

    // Layout items
    CGRect _barRect;
    CGRect _candRect;
    CGRect _padRect;
    CGRect _padLeftRect;
    CGRect _padSpaceRect;
    CGRect _padRightRect;
    CGRect _padSoloBtnRect;
    CGRect _padResizeRect;
    CGRect _heightGripRect;
    CGRect _wordAreaRect;
    CGRect _moreWordsRect;
    CGRect _railRect;
    CGFloat _railScrollY;
    CGFloat _railMaxScrollY;
    CGRect _symGridRect;
    CGFloat _symScrollY;
    CGFloat _symMaxScrollY;
    CGRect _menuRect;

    NSMutableArray<KBItem *> *_barItems;
    NSMutableArray<KBItem *> *_candItems;
    NSMutableArray<KBItem *> *_mainItems;
    NSMutableArray<KBItem *> *_railItems;
    NSMutableArray<KBItem *> *_symItems;
    NSMutableArray<KBItem *> *_moreItems;
    NSMutableArray<KBItem *> *_menuItems;

    // Popups & live overlays
    BOOL _popVisible;
    CGRect _popRect;
    NSArray<NSString *> *_popChars;
    NSMutableArray<NSValue *> *_popCellRects;
    NSInteger _popIdx;
    BOOL _popMoved;
    BOOL _popCancelled;
    CGFloat _popKeyBottom;

    BOOL _flickVisible;
    CGRect _flickRect;
    NSString *_flickChar;

    BOOL _delPopVisible;
    CGRect _delPopRect;
    NSMutableArray<KBItem *> *_delPopItems;

    BOOL _sleepHolding;
    double _sleepStart;
    NSTimer *_sleepAnimTimer;

    NSString *_toastText;
    NSTimer *_toastTimer;

    // Touches & SF Symbol cache
    NSMutableDictionary<NSNumber *, KBTouch *> *_touches;
    NSMutableDictionary<NSString *, NSImage *> *_symCache;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (!self) return nil;
    _mode = 1;
    _showFn = YES;
    _layer = @"";
    _openMenu = @"";
    _kaoCat = @"全部";
    _mods = [NSMutableDictionary new];
    _recentSyms = [NSMutableArray new];
    _clipHistory = @[];
    _clipPinned = @[];
    _rimePrefix = @"";
    _rimePending = @"";
    _rimeRaw = @"";
    _rimeSyls = @[];
    _rimeCands = @[];
    _historyPages = [NSMutableArray new];
    _barItems = [NSMutableArray new];
    _candItems = [NSMutableArray new];
    _mainItems = [NSMutableArray new];
    _railItems = [NSMutableArray new];
    _symItems = [NSMutableArray new];
    _moreItems = [NSMutableArray new];
    _menuItems = [NSMutableArray new];
    _popCellRects = [NSMutableArray new];
    _delPopItems = [NSMutableArray new];
    _touches = [NSMutableDictionary new];
    _symCache = [NSMutableDictionary new];
    self.wantsLayer = YES;
    return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }

- (void)setFrameSize:(NSSize)newSize {
    [super setFrameSize:newSize];
    [self rebuildLayout];
    [self setNeedsDisplay:YES];
}

#pragma mark - Public API

- (void)applyConfig:(NSDictionary *)cfg {
    if (!cfg) return;
    NSInteger newMode = [cfg[@"mode"] integerValue];
    if (newMode < 1 || newMode > 5) newMode = 1;
    if (_mode != newMode) {
        [self clearComposition];
        if (![@[@2, @4] containsObject:@(newMode)] || (_returnNine && newMode != _returnNine - 1)) {
            _english = NO;
            _returnNine = 0;
        }
    }
    _mode = newMode;
    _atTop = [cfg[@"top"] boolValue];
    _padStyle = _mode >= 4 ? [cfg[@"padStyle"] integerValue] : 0;
    _locked = [cfg[@"lock"] boolValue];
    _showFn = [cfg[@"fn"] boolValue];
    _sound = [cfg[@"sound"] boolValue];
    _minimized = [cfg[@"mini"] boolValue];
    _ballDictate = [cfg[@"ballDictate"] boolValue];
    _ballPad = [cfg[@"ballPad"] boolValue];
    _glass = [cfg[@"glass"] boolValue];
    _dark = [cfg[@"dark"] boolValue];
    _openMenu = @"";
    [self closePopups];
    [self rebuildLayout];
    [self setNeedsDisplay:YES];
}

- (void)setRecentSymbols:(NSArray<NSString *> *)recent {
    [_recentSyms removeAllObjects];
    if ([recent isKindOfClass:NSArray.class]) {
        for (id x in recent) {
            if ([x isKindOfClass:NSString.class] && _recentSyms.count < 36) [_recentSyms addObject:x];
        }
    }
    if ([_layer isEqual:@"最近"]) {
        [self rebuildLayout];
        [self setNeedsDisplay:YES];
    }
}

- (void)setClipboardHistory:(NSArray<NSString *> *)history pinned:(NSArray<NSString *> *)pinned {
    _clipHistory = [history isKindOfClass:NSArray.class] ? [history copy] : @[];
    _clipPinned = [pinned isKindOfClass:NSArray.class] ? [pinned copy] : @[];
    if ([_layer isEqual:@"剪贴板"]) {
        [self rebuildLayout];
        [self setNeedsDisplay:YES];
    }
}

- (void)applyRimeState:(NSDictionary *)s {
    if (!s) return;
    BOOL keep = [s[@"keepPage"] boolValue];
    _rimeActive = [s[@"active"] boolValue];
    _rimePrefix = [s[@"prefix"] isKindOfClass:NSString.class] ? s[@"prefix"] : @"";
    _rimePending = [s[@"pending"] isKindOfClass:NSString.class] ? s[@"pending"] : @"";
    _rimeRaw = [s[@"raw"] isKindOfClass:NSString.class] ? s[@"raw"] : @"";
    _rimeSyls = [s[@"syllables"] isKindOfClass:NSArray.class] ? s[@"syllables"] : @[];
    _rimeCands = [s[@"candidates"] isKindOfClass:NSArray.class] ? s[@"candidates"] : @[];
    _rimeHasMore = [s[@"hasMore"] boolValue];
    if (!keep) {
        _candOffset = 0;
        _sylStart = 0;
        [_historyPages removeAllObjects];
        _railScrollY = 0;
    }
    if (!_rimeActive) {
        _expanded = NO;
        _delPopVisible = NO;
    }
    [self rebuildLayout];
    [self setNeedsDisplay:YES];
}

static NSTimer *scheduleCommonTimer(NSTimeInterval interval, BOOL repeats, void (^block)(NSTimer *)) {
    NSTimer *tm = [NSTimer timerWithTimeInterval:interval repeats:repeats block:block];
    [[NSRunLoop mainRunLoop] addTimer:tm forMode:NSRunLoopCommonModes];
    return tm;
}

- (void)showToast:(NSString *)text duration:(NSTimeInterval)seconds {
    [_toastTimer invalidate];
    _toastText = [text copy];
    [self setNeedsDisplay:YES];
    __weak typeof(self) weak = self;
    _toastTimer = scheduleCommonTimer(seconds, NO, ^(NSTimer *t) {
        NativeKeyboardView *s = weak;
        if (!s) return;
        s->_toastText = nil;
        [s setNeedsDisplay:YES];
    });
}

- (void)setPadButton:(NSString *)key pressed:(BOOL)pressed {
    if ([key isEqual:@"padLeft"]) _padLeftPressed = pressed;
    else if ([key isEqual:@"padSpace"]) _padSpacePressed = pressed;
    else if ([key isEqual:@"padRight"]) _padRightPressed = pressed;
    [self setNeedsDisplay:YES];
}

- (void)setBallActiveZone:(NSInteger)zone {
    _ballActiveZone = zone;
    [self setNeedsDisplay:YES];
}

- (void)setDictating:(BOOL)active {
    if (_dictating == active) return;
    _dictating = active;
    [self rebuildLayout];
    [self setNeedsDisplay:YES];
}

- (void)closePopups {
    _popVisible = NO;
    _popCancelled = NO;
    _flickVisible = NO;
    _flickChar = nil;
    _delPopVisible = NO;
    [_delPopItems removeAllObjects];
}

- (void)clearComposition {
    [self cancelAllTouches];
    [self closePopups];
    if (_rimeActive) [self.delegate kbRimeAction:@"clear" value:nil index:-1];
    _rimeActive = NO;
    _rimePrefix = @"";
    _rimePending = @"";
    _rimeRaw = @"";
    _rimeSyls = @[];
    _rimeCands = @[];
    _rimeHasMore = NO;
    _expanded = NO;
    _candOffset = 0;
    _sylStart = 0;
    [_historyPages removeAllObjects];
    [_mods removeAllObjects];
    _layer = @"";
    _openMenu = @"";
    _editSelecting = NO;
    _railScrollY = 0;
    _symScrollY = 0;
    [self rebuildLayout];
    [self setNeedsDisplay:YES];
}

- (void)cancelAllTouches {
    for (KBTouch *t in _touches.allValues) {
        [t.timer invalidate];
        [t.loopTimer invalidate];
    }
    [_touches removeAllObjects];
    [self stopSleepAnim];
    [self closePopups];
    [self setNeedsDisplay:YES];
}

- (void)stopSleepAnim {
    _sleepHolding = NO;
    [_sleepAnimTimer invalidate];
    _sleepAnimTimer = nil;
}

#pragma mark - Helpers

- (KBItem *)makeItem:(NSString *)kid label:(NSString *)label rect:(CGRect)r style:(KBKeyStyle)st {
    KBItem *it = [KBItem new];
    it.kid = kid ?: @"";
    it.label = label ?: @"";
    it.rect = r;
    it.style = st;
    return it;
}

- (NSImage *)sfSymbol:(NSString *)name pointSize:(CGFloat)pt weight:(NSFontWeight)w {
    NSString *key = [NSString stringWithFormat:@"%@_%.0f_%.2f", name, pt, w];
    NSImage *img = _symCache[key];
    if (!img) {
        NSImage *base = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
        if (base) {
            NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:pt weight:w];
            img = [base imageWithSymbolConfiguration:cfg] ?: base;
            img.template = YES;
            _symCache[key] = img;
        }
    }
    return img;
}

- (BOOL)isKeyPressed:(NSString *)kid {
    if (!kid.length) return NO;
    if ([kid isEqual:@"padLeft"]) return _padLeftPressed;
    if ([kid isEqual:@"padSpace"]) return _padSpacePressed;
    if ([kid isEqual:@"padRight"]) return _padRightPressed;
    for (KBTouch *t in _touches.allValues) {
        if (!t.scrolled && !t.didLongCand && [t.kid isEqual:kid]) {
            if ([kid isEqual:@"drag"] || [kid isEqual:@"height"] || [kid isEqual:@"closeMenu"]) return NO;
            return YES;
        }
    }
    return NO;
}

- (BOOL)isNineMode { return _mode == 3 || _mode == 5; }
- (BOOL)isTinyMode { return _mode == 5; }

#pragma mark - Layout Engine

- (void)rebuildLayout {
    [_barItems removeAllObjects];
    [_candItems removeAllObjects];
    [_mainItems removeAllObjects];
    [_railItems removeAllObjects];
    [_symItems removeAllObjects];
    [_moreItems removeAllObjects];
    [_menuItems removeAllObjects];
    _barRect = _candRect = _padRect = _padLeftRect = _padSpaceRect = _padRightRect = _padSoloBtnRect = _padResizeRect = _heightGripRect = _wordAreaRect = _moreWordsRect = _railRect = _symGridRect = _menuRect = CGRectZero;
    _railMaxScrollY = 0;
    _symMaxScrollY = 0;

    CGRect b = self.bounds;
    CGFloat W = b.size.width, H = b.size.height;
    if (W < 20 || H < 20) return;

    if (_minimized) {
        [self.delegate kbPadLayoutChanged:CGRectZero left:CGRectZero space:CGRectZero right:CGRectZero soloBtn:CGRectZero resize:CGRectZero];
        return;
    }

    BOOL tiny = (_mode == 5);
    BOOL nine = (_mode == 3 || _mode == 5);
    BOOL solo = (_mode >= 4 && _padStyle == 2);
    BOOL combo = (_mode >= 4 && _padStyle == 1);

    CGFloat padX = (_mode == 1) ? MAX(4, W * 0.005) : (tiny ? MAX(5, W * 0.015) : MAX(8, W * 0.01));
    CGFloat padBot = (_mode <= 3 && _atTop) ? 18 : MAX(5, H * 0.012);
    CGFloat gap = tiny ? MAX(4, MIN(7, W * 0.012)) : MAX(4, MIN(8, MIN(W * 0.0055, H * 0.013)));
    CGFloat barH = solo ? MAX(34, MIN(44, H * 0.16)) : (tiny ? MAX(32, MIN(40, H * 0.12)) : MAX(34, MIN(44, H * 0.105)));
    if (combo) barH = MAX(30, MIN(38, H * 0.075));

    barH = MAX(barH, W < 500 ? 40 : 48);
    _barRect = CGRectMake(padX, 2, W - padX * 2, barH);
    [self layoutTopBar:solo nine:nine tiny:tiny];

    // Height grip (standard/split) or resize corner (floating)
    if (_mode <= 3) {
        CGFloat gw = MAX(72, W * 0.14), gh = 16;
        _heightGripRect = CGRectMake((W - gw) * 0.5, _atTop ? H - gh : 0, gw, gh);
    } else {
        _padResizeRect = CGRectMake(W - 26, H - 26, 26, 26);
    }

    // Solo Touchpad mode
    if (solo) {
        CGFloat py = CGRectGetMaxY(_barRect) + 4;
        _padRect = CGRectMake(padX, py, W - padX * 2, MAX(40, H - py - padBot));
        [self layoutPadButtonsInRect:_padRect reserveResize:YES showSpace:YES];
        if (_openMenu.length) [self layoutDropdownMenu];
        [self notifyPadLayout];
        return;
    }

    // Reserve floating combo touchpad at bottom 33%
    CGFloat contentTop = CGRectGetMaxY(_barRect) + 2;
    CGFloat contentBottom = H - padBot;
    if (combo) {
        CGFloat padH = MAX(105, H * 0.325);
        CGFloat padY = H - padBot - padH;
        _padRect = CGRectMake(padX, padY, W - padX * 2, padH);
        [self layoutPadButtonsInRect:_padRect reserveResize:YES showSpace:NO];
        CGFloat sw = 68, sh = 24;
        _padSoloBtnRect = CGRectMake(CGRectGetMaxX(_padRect) - sw - 8, _padRect.origin.y + 8, sw, sh);
        contentBottom = padY - 6;
    }

    CGRect content = CGRectMake(padX, contentTop, W - padX * 2, MAX(40, contentBottom - contentTop));

    // Overlay layers (编辑 / 123 / 最近 / 颜文字 / 表情 / 中文符号 / 英文符号 / 更多)
    if (_layer.length > 0) {
        [self layoutOverlayLayerInRect:content gap:gap];
        if (_openMenu.length) [self layoutDropdownMenu];
        [self notifyPadLayout];
        return;
    }

    // Normal keyboard layouts
    if (nine) {
        // Keep candidate/toolbar slot height strictly constant so keys never jump when typing starts/ends.
        CGFloat candH = MAX(56, MIN(72, content.size.height * 0.24));
        _candRect = CGRectMake(content.origin.x, content.origin.y, content.size.width, candH);
        [self layoutCandidateBarInRect:_candRect tiny:tiny];
        CGRect body = CGRectMake(content.origin.x, CGRectGetMaxY(_candRect) + gap, content.size.width, MAX(40, CGRectGetMaxY(content) - CGRectGetMaxY(_candRect) - gap));
        if (_mode == 5) {
            [self layoutNineFloatInRect:body gap:gap];
        } else {
            [self layoutNineSplitInRect:body gap:gap];
        }
        if (_expanded && _rimeActive) {
            [self layoutMoreWordsPopupInRect:body];
        }
    } else {
        // 26-key modes (1, 2, 4)
        CGFloat y = content.origin.y;
        NSArray<KBKeyDef *> *fn = _showFn ? [KeyboardData fnRow] : nil;
        CGFloat totalUnits = fn ? 5.72 : 5.0;
        CGFloat rowH = (content.size.height - gap * (fn ? 5 : 4)) / totalUnits;
        if (fn) {
            CGFloat fh = rowH * 0.72;
            [self layoutKeyRow:fn inRect:CGRectMake(content.origin.x, y, content.size.width, fh) gap:gap target:_mainItems];
            y += fh + gap;
        }
        CGRect body = CGRectMake(content.origin.x, y, content.size.width, MAX(40, CGRectGetMaxY(content) - y));
        if (_mode == 2) {
            [self layoutQwertySplitInRect:body gap:gap];
        } else {
            [self layoutKeyRows:[KeyboardData qwertyFullRows] inRect:body gap:gap target:_mainItems];
        }
    }

    if (_openMenu.length) [self layoutDropdownMenu];
    [self notifyPadLayout];
}

- (void)layoutTopBar:(BOOL)solo nine:(BOOL)nine tiny:(BOOL)tiny {
    CGFloat x = _barRect.origin.x + 2;
    CGFloat cy = CGRectGetMidY(_barRect);
    CGFloat sp = _barRect.size.width < 510 ? 3 : 6;
    CGFloat iconW = MIN(_barRect.size.height-4, floor((_barRect.size.width-(tiny?120:110)-9*sp)/7));
    iconW = MAX(26,MIN(44,iconW));
    CGFloat btnH = iconW;
    // Right icons (from right to left): ball, sleep, settings, lock, dictate
    CGFloat rx = CGRectGetMaxX(_barRect) - 2;
    NSArray *rightDefs = @[
        @[@"ball",     @"circle.circle", @NO],
        @[@"sleep",    @"moon.stars",    @NO],
        @[@"settings", @"gearshape",     @NO],
        @[@"lock",     _locked ? @"lock.fill" : @"lock.open", @(_locked)],
        @[@"dictate",  _dictating ? @"waveform" : @"mic",     @(_dictating)]
    ];
    for (NSArray *rd in rightDefs) {
        rx -= iconW;
        KBItem *it = [self makeItem:rd[0] label:@"" rect:CGRectMake(rx, cy - btnH * 0.5, iconW, btnH) style:KBKeyStyleUtil];
        it.symbol = rd[1];
        it.isIcon = YES;
        it.active = [rd[2] boolValue];
        [_barItems addObject:it];
        rx -= sp;
    }

    // Left pills
    NSFont *pillFont = [NSFont systemFontOfSize:(tiny || solo) ? 12.5 : 13.5 weight:NSFontWeightMedium];
    if (solo) {
        NSString *lbl = @"仅触摸板 ▾";
        CGFloat pw = ceil([lbl sizeWithAttributes:@{NSFontAttributeName: pillFont}].width) + 18;
        KBItem *it = [self makeItem:@"menu:pad" label:lbl rect:CGRectMake(x, cy - btnH * 0.5, pw, btnH) style:KBKeyStyleAccent];
        it.isPill = YES; it.active = YES;
        [_barItems addObject:it];
    } else {
        NSArray *modeNames = @[@"", @"标准 26键", @"分离 26键", @"分离 9键", @"悬浮 26键", @"悬浮 9键"];
        NSString *mlbl = [NSString stringWithFormat:@"%@ ▾", modeNames[_mode]];
        CGFloat mw = ceil([mlbl sizeWithAttributes:@{NSFontAttributeName: pillFont}].width) + ((tiny) ? 14 : 18);
        KBItem *mIt = [self makeItem:@"menu:mode" label:mlbl rect:CGRectMake(x, cy - btnH * 0.5, mw, btnH) style:KBKeyStyleAccent];
        mIt.isPill = YES; mIt.active = YES;
        [_barItems addObject:mIt];
        x += mw + sp;

        {
            BOOL isSym = [@[@"最近",@"颜文字",@"表情",@"中文符号",@"英文符号",@"更多"] containsObject:_layer];
            if (x + iconW < rx - 10) {
                KBItem *sIt = [self makeItem:(isSym ? @"返回" : @"颜文字") label:@"" rect:CGRectMake(x, cy - btnH * 0.5, iconW, btnH) style:KBKeyStyleUtil];
                sIt.symbol = @"face.smiling"; sIt.isIcon = YES; sIt.active = isSym;
                [_barItems addObject:sIt];
                x += iconW + sp;
            }
            if (x + iconW < rx - 10) {
                BOOL isEd = [_layer isEqual:@"编辑"];
                KBItem *eIt = [self makeItem:(isEd ? @"返回" : @"编辑") label:@"" rect:CGRectMake(x, cy - btnH * 0.5, iconW, btnH) style:KBKeyStyleUtil];
                eIt.symbol = @"pencil"; eIt.isIcon = YES; eIt.active = isEd;
                [_barItems addObject:eIt]; x += iconW + sp;
            }
        }
        if (_mode >= 4) {
            NSArray *padNames = @[@"触摸板", @"键盘+板", @"仅触摸板"];
            NSString *plbl = [NSString stringWithFormat:@"%@ ▾", padNames[MIN(2, MAX(0, _padStyle))]];
            CGFloat pw = ceil([plbl sizeWithAttributes:@{NSFontAttributeName: pillFont}].width) + (tiny ? 12 : 16);
            if (x+pw > rx-2) { plbl=@"板"; pw=28; }
            if (x + pw <= rx - 2) {
                KBItem *pIt = [self makeItem:@"menu:pad" label:plbl rect:CGRectMake(x, cy - btnH * 0.5, pw, btnH) style:KBKeyStyleUtil];
                pIt.isPill = YES; pIt.active = (_padStyle > 0);
                [_barItems addObject:pIt];
                x += pw + sp;
            }
        }
    }
}

- (void)layoutPadButtonsInRect:(CGRect)padR reserveResize:(BOOL)resv showSpace:(BOOL)showSpace {
    (void)resv;
    CGFloat bh = MAX(36, MIN(56, padR.size.height * 0.22));
    CGFloat usableW = padR.size.width;
    CGFloat by = CGRectGetMaxY(padR) - bh;
    if (showSpace) {
        // 28% Left / 44% Space / 28% Right in solo touchpad mode
        CGFloat sideW = floor(usableW * 0.28);
        CGFloat midW = usableW - sideW * 2;
        _padLeftRect = CGRectMake(padR.origin.x, by, sideW, bh);
        _padSpaceRect = CGRectMake(CGRectGetMaxX(_padLeftRect), by, midW, bh);
        _padRightRect = CGRectMake(CGRectGetMaxX(_padSpaceRect), by, sideW, bh);
    } else {
        CGFloat half = usableW * 0.5;
        _padLeftRect = CGRectMake(padR.origin.x, by, half, bh);
        _padSpaceRect = CGRectZero;
        _padRightRect = CGRectMake(padR.origin.x + half, by, half, bh);
    }
}

- (void)notifyPadLayout {
    if (_openMenu.length > 0 || _minimized || _delPopVisible || _popVisible) {
        [self.delegate kbPadLayoutChanged:CGRectZero left:CGRectZero space:CGRectZero right:CGRectZero soloBtn:CGRectZero resize:_padResizeRect];
    } else {
        [self.delegate kbPadLayoutChanged:_padRect left:_padLeftRect space:_padSpaceRect right:_padRightRect soloBtn:_padSoloBtnRect resize:_padResizeRect];
    }
}

- (void)layoutCandidateBarInRect:(CGRect)r tiny:(BOOL)tiny {
    if (!_rimeActive) {
        // Icon-based toolbar centered inside the fixed-height candidate stage (zero jump)
        CGFloat h = MAX(36, MIN(44, r.size.height - 12));
        CGFloat y = r.origin.y + (r.size.height - h) * 0.5;
        CGFloat x = r.origin.x, sp = 5;
        BOOL isClip = [_layer isEqual:@"剪贴板"];
        NSArray *tools = @[
            @[@"剪贴板", @"剪贴板", @"list.clipboard", @(isClip)],
            @[@"全选",   @"全选",   @"selection.pin.in.out", @NO],
            @[@"复制",   @"复制",   @"doc.on.doc", @NO],
            @[@"粘贴",   @"粘贴",   @"doc.on.clipboard", @NO],
            @[@"撤销",   @"撤销",   @"arrow.uturn.backward", @NO],
            @[@"重做",   @"重做",   @"arrow.uturn.forward", @NO],
        ];
        CGFloat tw = (r.size.width - sp * (tools.count - 1)) / tools.count;
        BOOL showText = (tw >= 62);
        for (NSUInteger i = 0; i < tools.count; i++) {
            NSArray *td = tools[i];
            BOOL isAccent = (i == 0);
            KBItem *it = [self makeItem:td[0] label:(showText ? td[1] : @"") rect:CGRectMake(x, y, tw, h) style:(isAccent ? KBKeyStyleAccent : KBKeyStyleUtil)];
            it.symbol = td[2]; it.isTool = YES; it.active = isAccent || [td[3] boolValue];
            [_candItems addObject:it];
            x += tw + sp;
        }
        return;
    }

    // Two-row Rime composition bar
    CGFloat pyH = MAX(24, r.size.height * 0.42);
    CGFloat wdH = r.size.height - pyH - 2;
    CGRect pyRow = CGRectMake(r.origin.x, r.origin.y, r.size.width, pyH);
    CGRect wdRow = CGRectMake(r.origin.x, CGRectGetMaxY(pyRow) + 2, r.size.width, wdH);

    // Top row: [prefix] [pending] [quick syllable chips] ... [清空] [展开/收起]
    CGFloat rx = CGRectGetMaxX(pyRow);
    NSFont *btnF = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    NSString *expLbl = _expanded ? @"收起" : @"展开";
    CGFloat expW = ceil([expLbl sizeWithAttributes:@{NSFontAttributeName: btnF}].width) + 14;
    rx -= expW;
    KBItem *expBtn = [self makeItem:@"expand" label:expLbl rect:CGRectMake(rx, pyRow.origin.y + 1, expW, pyH - 3) style:KBKeyStyleAccent];
    expBtn.isChip = YES; expBtn.active = YES;
    [_candItems addObject:expBtn];
    rx -= 4;

    CGFloat clrW = 38;
    rx -= clrW;
    KBItem *clrBtn = [self makeItem:@"重输" label:@"清空" rect:CGRectMake(rx, pyRow.origin.y + 1, clrW, pyH - 3) style:KBKeyStyleUtil];
    clrBtn.isChip = YES;
    [_candItems addObject:clrBtn];
    rx -= 6;

    CGFloat lx = pyRow.origin.x;
    if (_rimePrefix.length > 0) {
        NSFont *pf = [NSFont systemFontOfSize:14 weight:NSFontWeightBold];
        CGFloat pw = MIN(120, ceil([_rimePrefix sizeWithAttributes:@{NSFontAttributeName: pf}].width) + 14);
        KBItem *pIt = [self makeItem:@"" label:_rimePrefix rect:CGRectMake(lx, pyRow.origin.y + 1, pw, pyH - 3) style:KBKeyStyleReturn];
        pIt.isChip = YES;
        [_candItems addObject:pIt];
        lx += pw + 4;
    }
    NSString *pend = _rimePending;
    if (pend.length > 0) {
        NSFont *pf = [NSFont systemFontOfSize:13.5 weight:NSFontWeightSemibold];
        CGFloat maxW = MAX(44, rx - lx);
        NSString *disp = pend;
        if (ceil([disp sizeWithAttributes:@{NSFontAttributeName: pf}].width) + 12 > maxW) {
            // Keep the latest tail of long pinyin visible rather than truncating it off the right edge.
            NSUInteger lo = 1, hi = pend.length;
            while (lo < hi) {
                NSUInteger mid = (lo + hi) / 2;
                NSString *cand = [@"…" stringByAppendingString:[pend substringFromIndex:mid]];
                if (ceil([cand sizeWithAttributes:@{NSFontAttributeName: pf}].width) + 12 <= maxW) hi = mid;
                else lo = mid + 1;
            }
            disp = (lo < pend.length) ? [@"…" stringByAppendingString:[pend substringFromIndex:lo]] : pend;
        }
        CGFloat pw = MIN(maxW, ceil([disp sizeWithAttributes:@{NSFontAttributeName: pf}].width) + 12);
        KBItem *pIt = [self makeItem:@"" label:disp rect:CGRectMake(lx, pyRow.origin.y + 1, pw, pyH - 3) style:KBKeyStyleAccent];
        pIt.isChip = YES; pIt.active = YES;
        [_candItems addObject:pIt];
        lx += pw + 5;
    }
    // Bottom row: ‹ [candidates...] ›
    CGFloat navW = 26;
    KBItem *prevBtn = [self makeItem:@"prev" label:@"‹" rect:CGRectMake(wdRow.origin.x, wdRow.origin.y, navW, wdH) style:KBKeyStyleUtil];
    prevBtn.isCand = YES; prevBtn.dim = (_candOffset == 0);
    [_candItems addObject:prevBtn];

    KBItem *nextBtn = [self makeItem:@"next" label:@"›" rect:CGRectMake(CGRectGetMaxX(wdRow) - navW, wdRow.origin.y, navW, wdH) style:KBKeyStyleUtil];
    nextBtn.isCand = YES;
    [_candItems addObject:nextBtn];

    _wordAreaRect = CGRectMake(wdRow.origin.x + navW + 3, wdRow.origin.y, wdRow.size.width - navW * 2 - 6, wdH);
    if (_expanded) {
        NSString *cnt = [NSString stringWithFormat:@"%lu 个候选（点按收起）", (unsigned long)_rimeCands.count];
        KBItem *cIt = [self makeItem:@"expand" label:cnt rect:_wordAreaRect style:KBKeyStyleUtil];
        cIt.isChip = YES;
        [_candItems addObject:cIt];
        nextBtn.dim = YES;
        return;
    }

    if (_candOffset >= (NSInteger)_rimeCands.count) _candOffset = 0;
    NSFont *wf = [NSFont systemFontOfSize:MAX(16, MIN(22, wdH * 0.62)) weight:NSFontWeightMedium];
    CGFloat cx = _wordAreaRect.origin.x;
    CGFloat maxX = CGRectGetMaxX(_wordAreaRect);
    _candPageEnd = _candOffset;
    for (NSInteger i = _candOffset; i < (NSInteger)_rimeCands.count; i++) {
        NSString *w = _rimeCands[i][@"t"] ?: @"";
        CGFloat ww = ceil([w sizeWithAttributes:@{NSFontAttributeName: wf}].width) + 16;
        if (i > _candOffset && cx + ww > maxX) break;
        ww = MIN(ww, maxX - cx);
        KBItem *it = [self makeItem:[NSString stringWithFormat:@"pick%ld", (long)i] label:w rect:CGRectMake(cx, wdRow.origin.y + 1, ww, wdH - 2) style:(i == _candOffset ? KBKeyStyleAccent : KBKeyStyleNormal)];
        it.isCand = YES; it.active = (i == _candOffset);
        [_candItems addObject:it];
        cx += ww + 5;
        _candPageEnd = i + 1;
    }
    nextBtn.dim = (_candPageEnd >= (NSInteger)_rimeCands.count && !_rimeHasMore);
}

static inline CGFloat W_OF(CGRect r) { return r.size.width; }

- (void)layoutMoreWordsPopupInRect:(CGRect)body {
    _moreWordsRect = body;
    CGFloat y = body.origin.y + 6;
    CGFloat x0 = body.origin.x + 6;
    CGFloat w = body.size.width - 12;

    // Syllable filter strip
    if (_rimeSyls.count > 0) {
        CGFloat fh = 28, fx = x0;
        NSFont *ff = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
        for (NSString *syl in _rimeSyls) {
            CGFloat cw = ceil([syl sizeWithAttributes:@{NSFontAttributeName: ff}].width) + 16;
            if (fx + cw > x0 + w) break;
            KBItem *it = [self makeItem:[@"syl:" stringByAppendingString:syl] label:syl rect:CGRectMake(fx, y, cw, fh) style:KBKeyStyleSyllable];
            it.isChip = YES;
            [_moreItems addObject:it];
            fx += cw + 5;
        }
        y += fh + 6;
    }

    // Wrapped candidate grid
    CGFloat gx = x0, gy = y;
    CGFloat cellH = 42, sp = 6;
    NSFont *wf = [NSFont systemFontOfSize:18 weight:NSFontWeightMedium];
    NSFont *sf = [NSFont systemFontOfSize:10.5 weight:NSFontWeightRegular];
    for (NSInteger i = 0; i < (NSInteger)_rimeCands.count; i++) {
        NSString *t = _rimeCands[i][@"t"] ?: @"";
        NSString *c = _rimeCands[i][@"c"] ?: @"";
        CGFloat tw = ceil([t sizeWithAttributes:@{NSFontAttributeName: wf}].width);
        CGFloat cw = c.length ? ceil([c sizeWithAttributes:@{NSFontAttributeName: sf}].width) : 0;
        CGFloat bw = MAX(52, MIN(w, MAX(tw, cw) + 18));
        if (gx > x0 && gx + bw > x0 + w) {
            gx = x0;
            gy += cellH + sp;
        }
        if (gy + cellH > CGRectGetMaxY(body) - 6) break;
        KBItem *it = [self makeItem:[NSString stringWithFormat:@"pick%ld", (long)i] label:t rect:CGRectMake(gx, gy, bw, cellH) style:(i == 0 ? KBKeyStyleAccent : KBKeyStyleNormal)];
        it.subLabel = c.length ? c : nil;
        it.isCand = YES; it.active = (i == 0);
        [_moreItems addObject:it];
        gx += bw + sp;
    }
}

- (void)layoutSideRailInRect:(CGRect)r visibleRows:(NSInteger)rows gap:(CGFloat)gap {
    _railRect = r;
    CGFloat cellH = (r.size.height - gap * (rows - 1)) / rows;
    NSArray<NSString *> *list = _rimeActive ? _rimeSyls : [KeyboardData railPunctuations];
    NSInteger count = MAX(rows, (NSInteger)list.count);
    CGFloat y = 0;
    for (NSInteger i = 0; i < count; i++) {
        NSString *val = (i < (NSInteger)list.count) ? list[i] : @"";
        NSString *kid = val.length ? (_rimeActive ? [@"syl:" stringByAppendingString:val] : [@"rail:" stringByAppendingString:val]) : @"";
        KBItem *it = [self makeItem:kid label:val rect:CGRectMake(r.origin.x, r.origin.y + y, r.size.width, cellH) style:(_rimeActive ? KBKeyStyleSyllable : KBKeyStyleNormal)];
        if ((NSInteger)list.count > rows && i == rows - 1) it.railHint = YES;
        [_railItems addObject:it];
        y += cellH + gap;
    }
    CGFloat totalH = MAX(0, y - gap);
    _railMaxScrollY = MAX(0, totalH - r.size.height);
    if (_railScrollY > _railMaxScrollY) _railScrollY = _railMaxScrollY;
    if (_railScrollY < 0) _railScrollY = 0;
}

- (void)layoutNineFloatInRect:(CGRect)r gap:(CGFloat)gap {
    CGFloat rowH = (r.size.height - gap * 3) / 4.0;
    CGFloat top3H = rowH * 3 + gap * 2;
    // Narrower left/right side rails (0.74 each) and wider center 3x3 T9 keys (1.17 each) -> 14.8% : 23.4%x3 : 14.8%
    CGFloat availW = r.size.width - gap * 4;
    CGFloat railW = availW * (0.74 / 4.99);

    [self layoutSideRailInRect:CGRectMake(r.origin.x, r.origin.y, railW, top3H) visibleRows:3 gap:gap];

    CGRect mainR = CGRectMake(r.origin.x + railW + gap, r.origin.y, r.size.width - railW - gap, top3H);
    [self layoutKeyRows:[KeyboardData nineFloatMainRows] inRect:mainR gap:gap target:_mainItems];

    CGRect botR = CGRectMake(r.origin.x, r.origin.y + top3H + gap, r.size.width, rowH);
    [self layoutKeyRow:[KeyboardData nineFloatBottomRow] inRect:botR gap:gap target:_mainItems];
}

- (void)layoutNineSplitInRect:(CGRect)r gap:(CGFloat)gap {
    CGFloat wingGap = MAX(8, r.size.width * 0.011);
    CGFloat wingW = r.size.width * 0.36;
    CGRect leftW = CGRectMake(r.origin.x, r.origin.y, wingW, r.size.height);
    CGRect rightW = CGRectMake(CGRectGetMaxX(r) - wingW, r.origin.y, wingW, r.size.height);
    _padRect = CGRectMake(CGRectGetMaxX(leftW) + wingGap, r.origin.y, rightW.origin.x - CGRectGetMaxX(leftW) - wingGap * 2, r.size.height);
    [self layoutPadButtonsInRect:_padRect reserveResize:NO showSpace:NO];

    // Left wing: 4 rows (rail + 3-col numpad) + 1 bottom row
    CGFloat rowH = (leftW.size.height - gap * 4) / 5.0;
    CGFloat top4H = rowH * 4 + gap * 3;
    CGFloat colW = (leftW.size.width - gap * 3) / 4.0;
    [self layoutSideRailInRect:CGRectMake(leftW.origin.x, leftW.origin.y, colW, top4H) visibleRows:4 gap:gap];
    CGRect numR = CGRectMake(leftW.origin.x + colW + gap, leftW.origin.y, leftW.size.width - colW - gap, top4H);
    [self layoutKeyRows:[KeyboardData nineSplitLeftNumpadRows] inRect:numR gap:gap target:_mainItems];
    [self layoutKeyRow:[KeyboardData nineSplitLeftBottomRow] inRect:CGRectMake(leftW.origin.x, leftW.origin.y + top4H + gap, leftW.size.width, rowH) gap:gap target:_mainItems];

    // Right wing: 5 rows
    [self layoutKeyRows:[KeyboardData nineSplitRightRows] inRect:rightW gap:gap target:_mainItems];
}

- (void)layoutQwertySplitInRect:(CGRect)r gap:(CGFloat)gap {
    CGFloat wingGap = MAX(8, r.size.width * 0.011);
    CGFloat wingW = r.size.width * 0.36;
    CGRect leftW = CGRectMake(r.origin.x, r.origin.y, wingW, r.size.height);
    CGRect rightW = CGRectMake(CGRectGetMaxX(r) - wingW, r.origin.y, wingW, r.size.height);
    _padRect = CGRectMake(CGRectGetMaxX(leftW) + wingGap, r.origin.y, rightW.origin.x - CGRectGetMaxX(leftW) - wingGap * 2, r.size.height);
    [self layoutPadButtonsInRect:_padRect reserveResize:NO showSpace:NO];
    [self layoutKeyRows:[KeyboardData qwertySplitLeftRows] inRect:leftW gap:gap target:_mainItems];
    [self layoutKeyRows:[KeyboardData qwertySplitRightRows] inRect:rightW gap:gap target:_mainItems];
}

- (void)layoutKeyRows:(NSArray<NSArray<KBKeyDef *> *> *)rows inRect:(CGRect)r gap:(CGFloat)gap target:(NSMutableArray<KBItem *> *)target {
    if (!rows.count) return;
    CGFloat rowH = (r.size.height - gap * (rows.count - 1)) / rows.count;
    CGFloat y = r.origin.y;
    for (NSArray<KBKeyDef *> *row in rows) {
        [self layoutKeyRow:row inRect:CGRectMake(r.origin.x, y, r.size.width, rowH) gap:gap target:target];
        y += rowH + gap;
    }
}

- (void)layoutKeyRow:(NSArray<KBKeyDef *> *)row inRect:(CGRect)r gap:(CGFloat)gap target:(NSMutableArray<KBItem *> *)target {
    if (!row.count) return;
    CGFloat totalW = 0;
    for (KBKeyDef *d in row) totalW += d.weight;
    CGFloat availW = r.size.width - gap * (row.count - 1);
    CGFloat x = r.origin.x;
    for (KBKeyDef *d in row) {
        CGFloat kw = availW * (d.weight / totalW);
        NSString *kid = d.keyId;
        NSString *lbl = d.label;
        KBKeyStyle st = d.style;
        // Dynamic idle 重输 key
        if ([kid isEqual:@"重输"] && !_rimeActive) {
            NSString *idleCh = (_mode == 5) ? @"！" : @"、";
            kid = [@"rail:" stringByAppendingString:idleCh];
            lbl = idleCh;
            st = KBKeyStyleNormal;
        }
        if ([kid isEqual:@"中/英"] && _english) {
            lbl = @"EN·中";
            st = KBKeyStyleAccent;
        }
        KBItem *it = [self makeItem:kid label:lbl rect:CGRectMake(x, r.origin.y, kw, r.size.height) style:st];
        it.subLabel = d.subLabel;
        it.symbol = d.symbol;
        [target addObject:it];
        x += kw + gap;
    }
}

- (void)layoutOverlayLayerInRect:(CGRect)r gap:(CGFloat)gap {
    CGFloat footH = MAX(34, MIN(44, r.size.height * 0.165));
    CGRect bodyR = CGRectMake(r.origin.x, r.origin.y, r.size.width, MAX(40, r.size.height - footH - gap));
    CGRect footR = CGRectMake(r.origin.x, CGRectGetMaxY(bodyR) + gap, r.size.width, footH);

    if ([_layer isEqual:@"编辑"]) {
        // Left 3x3 nav + Right 2x3 ops
        CGFloat deckGap = MAX(6, gap + 2);
        CGFloat navW = (bodyR.size.width - deckGap) * 0.53;
        CGRect navR = CGRectMake(bodyR.origin.x, bodyR.origin.y, navW, bodyR.size.height);
        CGRect opsR = CGRectMake(CGRectGetMaxX(navR) + deckGap, bodyR.origin.y, bodyR.size.width - navW - deckGap, bodyR.size.height);

        NSArray *navGrid = @[
            @[@[@"行首", @"⇤", @"行首", @(KBKeyStyleUtil)], @[@"↑", @"↑", @"", @(KBKeyStyleNormal)], @[@"行尾", @"⇥", @"行尾", @(KBKeyStyleUtil)]],
            @[@[@"←", @"←", @"", @(KBKeyStyleNormal)], @[@"toggleSelect", _editSelecting ? @"选字中" : @"选择", _editSelecting ? @"点方向选字" : @"移动光标", @(KBKeyStyleSyllable)], @[@"→", @"→", @"", @(KBKeyStyleNormal)]],
            @[@[@"⌫", @"⌫", @"退格", @(KBKeyStyleUtil)], @[@"↓", @"↓", @"", @(KBKeyStyleNormal)], @[@"⌦", @"⌦", @"前删", @(KBKeyStyleUtil)]]
        ];
        CGFloat nRowH = (navR.size.height - gap * 2) / 3.0;
        CGFloat nColW = (navR.size.width - gap * 2) / 3.0;
        for (NSInteger row = 0; row < 3; row++) {
            for (NSInteger col = 0; col < 3; col++) {
                NSArray *c = navGrid[row][col];
                CGRect cr = CGRectMake(navR.origin.x + col * (nColW + gap), navR.origin.y + row * (nRowH + gap), nColW, nRowH);
                KBItem *it = [self makeItem:c[0] label:c[1] rect:cr style:[c[3] integerValue]];
                if ([c[2] length]) it.subLabel = c[2];
                if ([c[0] isEqual:@"toggleSelect"]) { it.isSelToggle = YES; it.active = _editSelecting; }
                if ([@[@"↑",@"↓",@"←",@"→"] containsObject:c[0]]) it.isNavArrow = YES;
                [_mainItems addObject:it];
            }
        }

        NSArray *opsGrid = @[
            @[@[@"全选", @"全选", @"selection.pin.in.out"], @[@"复制", @"复制", @"doc.on.doc"], @[@"粘贴", @"粘贴", @"doc.on.clipboard"]],
            @[@[@"剪切", @"剪切", @"scissors"],             @[@"撤销", @"撤销", @"arrow.uturn.backward"], @[@"重做", @"重做", @"arrow.uturn.forward"]],
            @[@[@"查找", @"查找", @"magnifyingglass"],      @[@"新标签", @"新标签", @"plus.square"],      @[@"关标签", @"关标签", @"xmark.square"]]
        ];
        CGFloat oRowH = (opsR.size.height - gap * 2) / 3.0;
        CGFloat oColW = (opsR.size.width - gap * 2) / 3.0;
        for (NSInteger row = 0; row < 3; row++) {
            for (NSInteger col = 0; col < 3; col++) {
                NSArray *c = opsGrid[row][col];
                CGRect cr = CGRectMake(opsR.origin.x + col * (oColW + gap), opsR.origin.y + row * (oRowH + gap), oColW, oRowH);
                KBItem *it = [self makeItem:c[0] label:c[1] rect:cr style:KBKeyStyleNormal];
                it.symbol = c[2]; it.isEditOp = YES;
                [_mainItems addObject:it];
            }
        }

        CGFloat fw = (footR.size.width - gap * 2) / 3.0;
        [_mainItems addObject:[self makeItem:@"返回" label:@"返回键盘" rect:CGRectMake(footR.origin.x, footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        [_mainItems addObject:[self makeItem:@"切应用" label:@"切应用 ⌘⇥" rect:CGRectMake(footR.origin.x + (fw + gap), footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        [_mainItems addObject:[self makeItem:@"剪贴板" label:@"剪贴板" rect:CGRectMake(footR.origin.x + (fw + gap) * 2, footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        return;
    }

    if ([_layer isEqual:@"剪贴板"]) {
        CGFloat catH = 30;
        CGFloat clearW = (_clipTab == 0 && _clipHistory.count > 0) ? 58 : 0;
        CGFloat tabsW = bodyR.size.width - (clearW > 0 ? (clearW + gap) : 0);
        CGFloat tw = (tabsW - gap) * 0.5;
        NSString *hLbl = [NSString stringWithFormat:@"历史记录 (%lu)", (unsigned long)_clipHistory.count];
        NSString *pLbl = [NSString stringWithFormat:@"置顶常用语 (%lu)", (unsigned long)_clipPinned.count];
        KBItem *t0 = [self makeItem:@"clipTab:hist" label:hLbl rect:CGRectMake(bodyR.origin.x, bodyR.origin.y, tw, catH) style:KBKeyStyleUtil];
        t0.isChip = YES; t0.active = (_clipTab == 0);
        [_mainItems addObject:t0];
        KBItem *t1 = [self makeItem:@"clipTab:pin" label:pLbl rect:CGRectMake(bodyR.origin.x + tw + gap, bodyR.origin.y, tw, catH) style:KBKeyStyleUtil];
        t1.isChip = YES; t1.active = (_clipTab == 1);
        [_mainItems addObject:t1];
        if (clearW > 0) {
            KBItem *cl = [self makeItem:@"clipClear" label:@"清空" rect:CGRectMake(CGRectGetMaxX(bodyR) - clearW, bodyR.origin.y, clearW, catH) style:KBKeyStyleUtil];
            cl.isChip = YES;
            [_mainItems addObject:cl];
        }

        CGFloat gridTop = bodyR.origin.y + catH + gap;
        _symGridRect = CGRectMake(bodyR.origin.x, gridTop, bodyR.size.width, MAX(30, CGRectGetMaxY(bodyR) - gridTop));
        NSArray<NSString *> *list = (_clipTab == 0) ? _clipHistory : _clipPinned;
        NSSet<NSString *> *pinSet = [NSSet setWithArray:_clipPinned];
        CGFloat rowH = 40, btnW = 36;
        for (NSUInteger i = 0; i < list.count; i++) {
            NSString *raw = list[i];
            NSString *preview = [[raw stringByReplacingOccurrencesOfString:@"\r\n" withString:@" ↵ "] stringByReplacingOccurrencesOfString:@"\n" withString:@" ↵ "];
            preview = [preview stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (preview.length > 80) preview = [[preview substringToIndex:80] stringByAppendingString:@"…"];
            CGFloat ry = _symGridRect.origin.y + i * (rowH + gap);
            CGFloat delX = CGRectGetMaxX(_symGridRect) - btnW;
            CGFloat pinX = delX - btnW - 4;
            CGFloat textW = MAX(60, pinX - _symGridRect.origin.x - 4);
            BOOL pinned = [pinSet containsObject:raw];

            KBItem *txtIt = [self makeItem:[NSString stringWithFormat:@"clipEmit:%lu", (unsigned long)i] label:preview rect:CGRectMake(_symGridRect.origin.x, ry, textW, rowH) style:KBKeyStyleNormal];
            txtIt.isClipText = YES;
            [_symItems addObject:txtIt];

            KBItem *pinIt = [self makeItem:[NSString stringWithFormat:@"clipPin:%lu", (unsigned long)i] label:@"" rect:CGRectMake(pinX, ry, btnW, rowH) style:KBKeyStyleUtil];
            pinIt.symbol = pinned ? @"pin.fill" : @"pin";
            pinIt.isIcon = YES; pinIt.active = pinned;
            [_symItems addObject:pinIt];

            KBItem *delIt = [self makeItem:[NSString stringWithFormat:@"clipDel:%lu", (unsigned long)i] label:@"" rect:CGRectMake(delX, ry, btnW, rowH) style:KBKeyStyleUtil];
            delIt.symbol = @"trash";
            delIt.isIcon = YES;
            [_symItems addObject:delIt];
        }
        CGFloat totalH = list.count > 0 ? list.count * rowH + (list.count - 1) * gap : 0;
        _symMaxScrollY = MAX(0, totalH - _symGridRect.size.height);
        if (_symScrollY > _symMaxScrollY) _symScrollY = _symMaxScrollY;
        if (_symScrollY < 0) _symScrollY = 0;

        CGFloat fw = (footR.size.width - gap * 2) / 3.0;
        [_mainItems addObject:[self makeItem:@"返回" label:@"返回键盘" rect:CGRectMake(footR.origin.x, footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        [_mainItems addObject:[self makeItem:@"编辑" label:@"编辑" rect:CGRectMake(footR.origin.x + (fw + gap), footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        [_mainItems addObject:[self makeItem:@"颜文字" label:@"颜文字 / 表情" rect:CGRectMake(footR.origin.x + (fw + gap) * 2, footR.origin.y, fw, footH) style:KBKeyStyleUtil]];
        return;
    }

    if ([_layer isEqual:@"123"]) {
        [self layoutKeyRows:[KeyboardData numpadLayerRows] inRect:bodyR gap:gap target:_mainItems];
        NSArray *tabs = @[@[@"返回",@"返回"], @[@"颜文字",@"颜文字"], @[@"表情",@"表情"], @[@"中文符号",@"中符"], @[@"英文符号",@"英符"], @[@"⌫",@"⌫"]];
        CGFloat tw = (footR.size.width - gap * (tabs.count - 1)) / tabs.count;
        for (NSUInteger i = 0; i < tabs.count; i++) {
            [_mainItems addObject:[self makeItem:tabs[i][0] label:tabs[i][1] rect:CGRectMake(footR.origin.x + i * (tw + gap), footR.origin.y, tw, footH) style:KBKeyStyleUtil]];
        }
        return;
    }

    // Unified Kaomoji / Emoji / Symbols / Recent panel
    CGFloat gridTop = bodyR.origin.y;
    if ([_layer isEqual:@"颜文字"]) {
        CGFloat catH = 28, cx = bodyR.origin.x;
        NSArray *cats = [KeyboardData kaomojiCategories];
        CGFloat cw = (bodyR.size.width - gap * (cats.count - 1)) / cats.count;
        for (NSDictionary *cat in cats) {
            NSString *cid = cat[@"id"];
            KBItem *it = [self makeItem:[@"kaoCat:" stringByAppendingString:cid] label:cid rect:CGRectMake(cx, gridTop, cw, catH) style:KBKeyStyleUtil];
            it.isChip = YES; it.active = [_kaoCat isEqual:cid];
            [_mainItems addObject:it];
            cx += cw + gap;
        }
        gridTop += catH + gap;
    }

    _symGridRect = CGRectMake(bodyR.origin.x, gridTop, bodyR.size.width, MAX(30, CGRectGetMaxY(bodyR) - gridTop));
    NSArray<NSString *> *list = @[];
    BOOL isKao = [_layer isEqual:@"颜文字"];
    BOOL isEmo = [_layer isEqual:@"表情"];
    if ([_layer isEqual:@"最近"]) list = _recentSyms;
    else if (isKao) {
        for (NSDictionary *c in [KeyboardData kaomojiCategories]) {
            if ([c[@"id"] isEqual:_kaoCat]) { list = c[@"items"]; break; }
        }
    } else if (isEmo) list = [KeyboardData emojiList];
    else if ([_layer isEqual:@"中文符号"]) list = [KeyboardData cnSymbols];
    else if ([_layer isEqual:@"英文符号"]) list = [KeyboardData enSymbols];
    else list = [KeyboardData mathSymbols];

    NSInteger cols = isKao ? MAX(2, (NSInteger)(_symGridRect.size.width / 118)) : (isEmo ? MAX(6, (NSInteger)(_symGridRect.size.width / 46)) : MAX(5, (NSInteger)(_symGridRect.size.width / 54)));
    CGFloat cellW = (_symGridRect.size.width - gap * (cols - 1)) / cols;
    CGFloat cellH = isKao ? 38 : (isEmo ? 40 : 38);
    for (NSUInteger i = 0; i < list.count; i++) {
        NSInteger row = (NSInteger)(i / cols), col = (NSInteger)(i % cols);
        CGRect cr = CGRectMake(_symGridRect.origin.x + col * (cellW + gap), _symGridRect.origin.y + row * (cellH + gap), cellW, cellH);
        KBItem *it = [self makeItem:[@"sym:" stringByAppendingString:list[i]] label:list[i] rect:cr style:KBKeyStyleNormal];
        it.isSymCell = YES; it.isKaomoji = isKao; it.isEmoji = isEmo;
        [_symItems addObject:it];
    }
    NSInteger totalRows = (list.count + cols - 1) / cols;
    CGFloat totalH = totalRows > 0 ? totalRows * cellH + (totalRows - 1) * gap : 0;
    _symMaxScrollY = MAX(0, totalH - _symGridRect.size.height);
    if (_symScrollY > _symMaxScrollY) _symScrollY = _symMaxScrollY;
    if (_symScrollY < 0) _symScrollY = 0;

    // Bottom tab bar
    NSArray *tabs = @[
        @[@"返回",@"返回"], @[@"最近",@"最近"], @[@"颜文字",@"颜文字"], @[@"表情",@"表情"],
        @[@"中文符号",@"中符"], @[@"英文符号",@"英符"], @[@"更多",@"更多"], @[@"⌫",@"⌫"]
    ];
    CGFloat tw = (footR.size.width - gap * (tabs.count - 1)) / tabs.count;
    for (NSUInteger i = 0; i < tabs.count; i++) {
        KBItem *it = [self makeItem:tabs[i][0] label:tabs[i][1] rect:CGRectMake(footR.origin.x + i * (tw + gap), footR.origin.y, tw, footH) style:KBKeyStyleUtil];
        it.active = [_layer isEqual:tabs[i][0]];
        [_mainItems addObject:it];
    }
}

- (void)layoutDropdownMenu {
    NSArray *defs = [_openMenu isEqual:@"mode"] ? @[
        @[@"setMode:1", @"标准 26 键", @"", @(_mode == 1)],
        @[@"setMode:2", @"分离 26 键", @"含触摸板", @(_mode == 2)],
        @[@"setMode:3", @"分离 9 键",  @"含触摸板", @(_mode == 3)],
        @[@"setMode:4", @"悬浮 26 键", @"", @(_mode == 4)],
        @[@"setMode:5", @"悬浮 9 键",  @"", @(_mode == 5)],
    ] : @[
        @[@"setPad:0", @"仅键盘", @"", @(_padStyle == 0)],
        @[@"setPad:1", @"键盘 + 触摸板", @"", @(_padStyle == 1)],
        @[@"setPad:2", @"仅触摸板", @"", @(_padStyle == 2)],
    ];

    CGFloat mw = 178, rowH = 31, pad = 6;
    CGFloat mh = defs.count * rowH + pad * 2;
    CGFloat anchorX = _barRect.origin.x + 2;
    NSString *targetKid = [@"menu:" stringByAppendingString:_openMenu];
    for (KBItem *b in _barItems) {
        if ([b.kid isEqual:targetKid]) { anchorX = b.rect.origin.x; break; }
    }
    CGFloat mx = MAX(6, MIN(self.bounds.size.width - mw - 6, anchorX));
    CGFloat my = CGRectGetMaxY(_barRect) + 3;
    if (my + mh > self.bounds.size.height - 6) mh = MAX(60, self.bounds.size.height - my - 6);
    _menuRect = CGRectMake(mx, my, mw, mh);

    CGFloat itemH = (mh - pad * 2) / defs.count;
    for (NSUInteger i = 0; i < defs.count; i++) {
        NSArray *d = defs[i];
        KBItem *it = [self makeItem:d[0] label:d[1] rect:CGRectMake(mx + pad, my + pad + i * itemH, mw - pad * 2, itemH - 2) style:KBKeyStyleNormal];
        it.subLabel = [d[2] length] ? d[2] : nil;
        it.active = [d[3] boolValue];
        it.isMenuRow = YES;
        [_menuItems addObject:it];
    }
}

#pragma mark - Drawing

static void fillRoundRect(CGContextRef ctx, CGRect r, CGFloat rad, NSColor *fill) {
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:rad yRadius:rad];
    [fill setFill];
    [p fill];
}

static void fillGradRoundRect(CGContextRef ctx, CGRect r, CGFloat rad, NSColor *topC, NSColor *botC) {
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:rad yRadius:rad];
    NSGradient *g = [[NSGradient alloc] initWithStartingColor:topC endingColor:botC];
    [g drawInBezierPath:p angle:90];
}

static void strokeRoundRect(CGRect r, CGFloat rad, NSColor *stroke, CGFloat lw) {
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:CGRectInset(r, lw * 0.5, lw * 0.5) xRadius:rad yRadius:rad];
    p.lineWidth = lw;
    [stroke setStroke];
    [p stroke];
}

- (void)drawCenteredText:(NSString *)text inRect:(CGRect)r font:(NSFont *)font color:(NSColor *)color {
    if (!text.length) return;
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
    ps.alignment = NSTextAlignmentCenter;
    ps.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: ps};
    CGSize sz = [text sizeWithAttributes:attrs];
    CGRect tr = CGRectMake(r.origin.x + 2, r.origin.y + (r.size.height - sz.height) * 0.5, r.size.width - 4, sz.height + 2);
    [text drawInRect:tr withAttributes:attrs];
}

- (void)drawTintedSymbol:(NSString *)symName inRect:(CGRect)r pt:(CGFloat)pt weight:(NSFontWeight)w color:(NSColor *)color {
    NSImage *img = [self sfSymbol:symName pointSize:pt weight:w];
    if (!img) return;
    NSSize sz = img.size;
    CGRect dr = CGRectMake(r.origin.x + (r.size.width - sz.width) * 0.5, r.origin.y + (r.size.height - sz.height) * 0.5, sz.width, sz.height);
    // Render tinted symbol in flipped context
    NSImage *tinted = [NSImage imageWithSize:sz flipped:NO drawingHandler:^BOOL(NSRect dst) {
        [img drawInRect:dst];
        [color set];
        NSRectFillUsingOperation(dst, NSCompositingOperationSourceAtop);
        return YES;
    }];
    [tinted drawInRect:dr fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0 respectFlipped:YES hints:nil];
}

- (void)drawKeyItem:(KBItem *)it theme:(KBTheme *)th {
    CGRect r = it.rect;
    BOOL pressed = ![it.kid isEqual:@"sleep"] && [self isKeyPressed:it.kid];
    NSInteger modState = [_mods[it.kid] integerValue];
    BOOL sticky = (modState > 0);
    CGFloat rad = (it.isPill || it.isIcon || it.isTool) ? 9.0 : (it.isChip ? 7.0 : MIN(10.0, r.size.height * 0.2));

    // Spacebar cursor mode check
    BOOL spaceCursor = NO;
    if ([it.kid isEqual:@"空格"]) {
        for (KBTouch *t in _touches.allValues) if (t.spaceMoved) { spaceCursor = YES; break; }
    }

    BOOL glassTile = _glass && !it.active && !it.isCand && it.style != KBKeyStyleReturn
        && it.style != KBKeyStyleAccent;
    // Background & shadow
    if (it.isCand && !it.active && !pressed && ![it.kid isEqual:@"prev"] && ![it.kid isEqual:@"next"] && !_expanded) {
        // Clean flat candidate item in strip
    } else if (pressed || sticky || spaceCursor || (it.isSelToggle && it.active)) {
        fillRoundRect(nil, r, rad, th.pressedBg);
    } else if (glassTile) {
        CGFloat milk = 1-_clarity;
        NSColor *top=[NSColor colorWithWhite:1 alpha:.25+.38*milk];
        NSColor *bottom=[NSColor colorWithSRGBRed:.94 green:.97 blue:1 alpha:.14+.36*milk];
        // Restrict shadow to the lower edge so the key face transmits the wallpaper.
        [NSGraphicsContext saveGraphicsState];
        NSBezierPath *cut=[NSBezierPath bezierPathWithRect:CGRectInset(r,-3,-3)];
        [cut appendBezierPath:[NSBezierPath bezierPathWithRoundedRect:r xRadius:rad yRadius:rad]];
        cut.windingRule=NSWindingRuleEvenOdd;[cut addClip];
        fillRoundRect(nil,CGRectOffset(r,0,1.4),rad,[NSColor colorWithWhite:0 alpha:.10]);
        [NSGraphicsContext restoreGraphicsState];
        fillGradRoundRect(nil,r,rad,top,bottom);
        strokeRoundRect(r,rad,[NSColor colorWithWhite:1 alpha:.63],.85);
    } else if (it.isPill) {
        fillRoundRect(nil, r, rad, it.active ? th.pillPrimaryBg : th.pillBg);
    } else if (it.isIcon) {
        if ([it.kid isEqual:@"lock"] && _locked) fillRoundRect(nil, r, rad, th.pressedBg);
        else if ([it.kid isEqual:@"dictate"] && _dictating) fillRoundRect(nil, r, rad, NSColor.systemRedColor);
        else if (it.active) fillRoundRect(nil, r, rad, th.pillActiveBg);
        else fillRoundRect(nil, r, rad, th.pillBg);
    } else if (it.isTool) {
        fillRoundRect(nil, r, rad, it.active ? th.pillActiveBg : th.pillBg);
    } else if (it.isChip) {
        NSColor *bg = (it.style == KBKeyStyleReturn) ? th.pressedBg : (it.active ? th.pillActiveBg : th.pillBg);
        fillRoundRect(nil, r, rad, bg);
    } else if (it.style == KBKeyStyleReturn) {
        CGRect sh = CGRectOffset(r, 0, 1.5);
        fillRoundRect(nil, sh, rad, th.accentShadow);
        fillGradRoundRect(nil, r, rad, th.accentTop, th.accentBottom);
    } else if (it.style == KBKeyStyleSyllable) {
        CGRect sh = CGRectOffset(r, 0, 1.5);
        fillRoundRect(nil, sh, rad, _glass ? [NSColor colorWithWhite:0 alpha:.045] : th.keyShadow);
        fillGradRoundRect(nil, r, rad, th.sylTop, th.sylBottom);
    } else if (it.style == KBKeyStyleUtil || it.style == KBKeyStyleMod) {
        CGRect sh = CGRectOffset(r, 0, 1.5);
        fillRoundRect(nil, sh, rad, _glass ? [NSColor colorWithWhite:0 alpha:.045] : th.keyShadow);
        if (_glass) fillRoundRect(nil,r,rad,[NSColor colorWithWhite:.89 alpha:.34]); else fillGradRoundRect(nil, r, rad, th.utilTop, th.utilBottom);
        strokeRoundRect(r, rad, th.keyBorder, 1.0);
    } else if (it.style == KBKeyStyleAccent) {
        fillRoundRect(nil, r, rad, th.pillActiveBg);
    } else {
        CGRect sh = CGRectOffset(r, 0, 1.5);
        fillRoundRect(nil, sh, rad, _glass ? [NSColor colorWithWhite:0 alpha:.045] : th.keyShadow);
        if (_glass) fillRoundRect(nil,r,rad,[NSColor colorWithWhite:1 alpha:.46]); else fillGradRoundRect(nil, r, rad, th.keyTop, th.keyBottom);
        strokeRoundRect(r, rad, th.keyBorder, 1.0);
    }

    // Hold indicator dot for locked modifier (Caps/Shift/Cmd)
    if (modState == 2) {
        fillRoundRect(nil, CGRectMake(r.origin.x + 6, r.origin.y + 6, 6, 6), 3, NSColor.whiteColor);
    }

    // Foreground color
    NSColor *fg = th.keyText;
    if (pressed || sticky || spaceCursor || it.style == KBKeyStyleReturn || (it.isSelToggle && it.active) || ([it.kid isEqual:@"lock"] && _locked) || ([it.kid isEqual:@"dictate"] && _dictating)) {
        fg = NSColor.whiteColor;
    } else if (it.dim) {
        fg = th.mutedText;
    } else if (it.style == KBKeyStyleSyllable || it.style == KBKeyStyleAccent || (it.isPill && it.active) || (it.isIcon && it.active) || (it.isTool && it.active) || (it.isChip && it.active)) {
        fg = th.pillActiveText;
    } else if (it.style == KBKeyStyleUtil || it.style == KBKeyStyleMod || it.isPill || it.isIcon || it.isTool) {
        fg = th.utilText;
    }

    if(glassTile && !pressed && !sticky && !spaceCursor && !it.dim && it.style!=KBKeyStyleSyllable)
        fg=[NSColor colorWithSRGBRed:.045 green:.105 blue:.20 alpha:1];
    // Draw content
    if (spaceCursor) {
        [self drawCenteredText:@"◀ 光标 ▶" inRect:r font:[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold] color:NSColor.whiteColor];
        return;
    }

    if (it.isIcon && it.symbol.length) {
        CGFloat side=MIN(r.size.width,r.size.height);
        CGFloat fontSize=MIN(23,side*.54);
        [self drawTintedSymbol:it.symbol inRect:r pt:fontSize weight:NSFontWeightMedium color:fg];
        if (_sleepHolding && [it.kid isEqual:@"sleep"]) {
            CGFloat progress=MIN(1,MAX(0,(NSProcessInfo.processInfo.systemUptime-_sleepStart)/SleepHoldDuration));
            CGFloat wave=side*.045*sin(M_PI*progress);
            CGFloat level=CGRectGetMaxY(r)-side*(.19+.62*progress);
            NSBezierPath *water=[NSBezierPath bezierPath];
            [water moveToPoint:NSMakePoint(r.origin.x,CGRectGetMaxY(r))];
            for(int j=0;j<=32;j++){
                CGFloat u=j/32.0;
                [water lineToPoint:NSMakePoint(r.origin.x+side*u,level+wave*sin(2*M_PI*(u+progress*3)))];
            }
            [water lineToPoint:NSMakePoint(CGRectGetMaxX(r),CGRectGetMaxY(r))];
            [water closePath];
            [NSGraphicsContext saveGraphicsState];[water addClip];
            [self drawTintedSymbol:@"moon.stars.fill" inRect:r pt:fontSize weight:NSFontWeightMedium color:NSColor.systemBlueColor];
            [NSGraphicsContext restoreGraphicsState];
        }
        return;
    }

    if (it.isTool && it.symbol.length) {
        if (it.label.length) {
            CGRect ir = CGRectMake(r.origin.x + 6, r.origin.y, 18, r.size.height);
            CGRect tr = CGRectMake(r.origin.x + 24, r.origin.y, r.size.width - 28, r.size.height);
            [self drawTintedSymbol:it.symbol inRect:ir pt:13.5 weight:NSFontWeightMedium color:fg];
            [self drawCenteredText:it.label inRect:tr font:[NSFont systemFontOfSize:13 weight:NSFontWeightMedium] color:fg];
        } else {
            [self drawTintedSymbol:it.symbol inRect:r pt:15 weight:NSFontWeightMedium color:fg];
        }
        return;
    }

    if (it.isClipText) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineBreakMode = NSLineBreakByTruncatingTail;
        NSFont *cf = [NSFont systemFontOfSize:13.5 weight:NSFontWeightRegular];
        NSDictionary *ca = @{NSFontAttributeName: cf, NSForegroundColorAttributeName: fg, NSParagraphStyleAttributeName: ps};
        CGFloat lh = ceil(cf.ascender - cf.descender + cf.leading);
        CGRect tr = CGRectMake(r.origin.x + 10, r.origin.y + (r.size.height - lh) * 0.5, MAX(10, r.size.width - 20), lh);
        [it.label drawWithRect:tr options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:ca];
        return;
    }

    if (it.isEditOp && it.symbol.length) {
        CGRect ir = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.14, r.size.width, r.size.height * 0.45);
        CGRect tr = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.56, r.size.width, r.size.height * 0.36);
        [self drawTintedSymbol:it.symbol inRect:ir pt:MIN(20, r.size.height * 0.34) weight:NSFontWeightMedium color:fg];
        [self drawCenteredText:it.label inRect:tr font:[NSFont systemFontOfSize:MAX(11, MIN(13, r.size.height * 0.24)) weight:NSFontWeightMedium] color:(pressed ? NSColor.whiteColor : th.keySubText)];
        return;
    }

    if (it.symbol.length && !it.label.length) {
        [self drawTintedSymbol:it.symbol inRect:r pt:MIN(20, r.size.height * 0.44) weight:NSFontWeightRegular color:fg];
        return;
    }

    if (it.symbol.length && it.label.length) {
        // Function keys (icon + F1..F12)
        CGRect ir = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.1, r.size.width, r.size.height * 0.48);
        CGRect tr = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.55, r.size.width, r.size.height * 0.4);
        [self drawTintedSymbol:it.symbol inRect:ir pt:MIN(14, r.size.height * 0.36) weight:NSFontWeightRegular color:fg];
        [self drawCenteredText:it.label inRect:tr font:[NSFont systemFontOfSize:MAX(9.5, MIN(11.5, r.size.height * 0.28)) weight:NSFontWeightMedium] color:th.keySubText];
        return;
    }

    // Main text + optional subLabel
    CGFloat fs = 16;
    NSFontWeight fw = NSFontWeightMedium;
    if (it.isPill) { fs = ([self isTinyMode] || _padStyle == 2) ? 12.5 : 13.5; }
    else if (it.isChip) { fs = 12.5; fw = (it.style == KBKeyStyleReturn) ? NSFontWeightBold : NSFontWeightMedium; }
    else if (it.isCand) {
        if ([it.kid isEqual:@"prev"] || [it.kid isEqual:@"next"]) { fs = 20; fw = NSFontWeightMedium; }
        else { fs = MAX(16, MIN(22, r.size.height * 0.55)); }
    } else if (it.isEmoji) { fs = MAX(20, MIN(26, r.size.height * 0.62)); }
    else if (it.isKaomoji) { fs = MAX(12.5, MIN(15.5, r.size.width * 0.125)); }
    else if (it.isSymCell) { fs = MAX(16, MIN(22, r.size.height * 0.52)); }
    else if (it.isNavArrow) { fs = MAX(18, MIN(25, r.size.height * 0.46)); fw = NSFontWeightSemibold; }
    else if (it.style == KBKeyStyleSpace) { fs = MAX(12, MIN(15, r.size.height * 0.30)); }
    else if (it.style == KBKeyStyleSyllable) { fs = MAX(11.5, MIN(18, MIN(r.size.height * 0.38, r.size.width * 0.25))); fw = NSFontWeightSemibold; }
    else if (it.label.length >= 3) { fs = MAX(12, MIN(17, MIN(r.size.height * 0.34, r.size.width * 0.24))); }
    else { fs = MAX(14, MIN(22, r.size.height * 0.44)); }

    // Dynamic keycap display for 26-key letters (lowercase by default, uppercase when Shift ^ Caps)
    // and number row shift symbols (!@#$%^&*()) when Shift is active.
    NSString *dispLabel = it.label;
    NSString *dispSub = it.subLabel;
    if (it.style == KBKeyStyleNormal && !it.isCand && !it.isSymCell && it.kid.length == 1) {
        unichar ch = [it.kid characterAtIndex:0];
        if (ch >= 'A' && ch <= 'Z') {
            BOOL upper = (!!_mods[@"⇧"] != !!_mods[@"⇪"]);
            dispLabel = upper ? it.label : it.label.lowercaseString;
        } else if (ch >= '0' && ch <= '9' && dispSub.length == 1 && _mods[@"⇧"]) {
            dispLabel = it.subLabel;
            dispSub = it.label;
        }
    }

    if (dispSub.length > 0) {
        if (it.isCand || it.isSelToggle || [@[@"行首",@"行尾",@"⌫",@"⌦"] containsObject:it.kid]) {
            CGRect topR = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.1, r.size.width, r.size.height * 0.52);
            CGRect botR = CGRectMake(r.origin.x, r.origin.y + r.size.height * 0.58, r.size.width, r.size.height * 0.34);
            [self drawCenteredText:dispLabel inRect:topR font:[NSFont systemFontOfSize:MIN(17, fs) weight:fw] color:fg];
            [self drawCenteredText:dispSub inRect:botR font:[NSFont systemFontOfSize:MAX(10, MIN(12, r.size.height * 0.23)) weight:NSFontWeightRegular] color:(pressed || (it.isSelToggle && it.active) ? [NSColor colorWithWhite:1 alpha:0.85] : th.keySubText)];
        } else if (it.style == KBKeyStyleMod && r.size.width >= 68) {
            [self drawCenteredText:[NSString stringWithFormat:@"%@ %@", dispLabel, dispSub] inRect:r font:[NSFont systemFontOfSize:MAX(11, MIN(13.5, r.size.height * 0.28)) weight:NSFontWeightMedium] color:fg];
        } else {
            // Superscript at top-right (T9 digits 1-9, number row !@#)
            [self drawCenteredText:dispLabel inRect:CGRectOffset(r, 0, r.size.height * 0.06) font:[NSFont systemFontOfSize:fs weight:fw] color:fg];
            NSFont *sf = [NSFont systemFontOfSize:MAX(9.5, MIN(12, r.size.height * 0.24)) weight:NSFontWeightMedium];
            NSDictionary *sa = @{NSFontAttributeName: sf, NSForegroundColorAttributeName: (pressed ? [NSColor colorWithWhite:1 alpha:0.85] : th.keySubText)};
            CGSize ssz = [dispSub sizeWithAttributes:sa];
            [dispSub drawAtPoint:CGPointMake(CGRectGetMaxX(r) - ssz.width - MAX(4, r.size.width * 0.08), r.origin.y + MAX(2, r.size.height * 0.07)) withAttributes:sa];
        }
    } else {
        [self drawCenteredText:dispLabel inRect:r font:[NSFont systemFontOfSize:fs weight:fw] color:fg];
    }

    if (it.railHint) {
        fillRoundRect(nil, CGRectMake(CGRectGetMidX(r) - 8, CGRectGetMaxY(r) - 5, 16, 2.5), 1.25, [th.keySubText colorWithAlphaComponent:0.55]);
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    KBTheme *th = [KBTheme themeForDark:_dark];
    CGRect b = self.bounds;
    CGContextRef ctx = NSGraphicsContext.currentContext.CGContext;

    if (_minimized) {
        CGRect br = CGRectInset(b, 3, 3);
        NSInteger zones[3];
        NSInteger zc = 0;
        zones[zc++] = 1;
        if (_ballDictate) zones[zc++] = 2;
        if (_ballPad) zones[zc++] = 3;
        if (zc == 1) {
            NSBezierPath *c = [NSBezierPath bezierPathWithOvalInRect:br];
            if (_ballActiveZone > 0) {
                [th.pressedBg setFill];
                [c fill];
                [self drawTintedSymbol:@"keyboard" inRect:br pt:20 weight:NSFontWeightMedium color:NSColor.whiteColor];
            } else {
                fillGradRoundRect(ctx, br, br.size.width * 0.5, th.keyTop, th.utilTop);
                strokeRoundRect(br, br.size.width * 0.5, th.panelBorder, 1.5);
                [self drawTintedSymbol:@"keyboard" inRect:br pt:20 weight:NSFontWeightMedium color:th.pillActiveText];
            }
            return;
        }
        CGFloat rad = br.size.width * 0.5;
        CGFloat segH = br.size.height / (CGFloat)zc;
        fillGradRoundRect(ctx, br, rad, th.keyTop, th.utilTop);
        [NSGraphicsContext saveGraphicsState];
        [[NSBezierPath bezierPathWithRoundedRect:br xRadius:rad yRadius:rad] addClip];
        for (NSInteger i = 0; i < zc; i++) {
            NSInteger z = zones[i];
            CGFloat sy = br.origin.y + i * segH;
            CGFloat sh = (i == zc - 1) ? (CGRectGetMaxY(br) - sy) : segH;
            CGRect zr = CGRectMake(br.origin.x, sy, br.size.width, sh);
            if (z == 2 && _dictating) {
                [NSColor.systemRedColor setFill];
                NSRectFill(zr);
            } else if (_ballActiveZone == z) {
                [th.pressedBg setFill];
                NSRectFill(zr);
            }
        }
        [NSGraphicsContext restoreGraphicsState];
        [th.divider setFill];
        for (NSInteger i = 1; i < zc; i++) {
            CGFloat dy = br.origin.y + i * segH;
            NSRectFill(CGRectMake(br.origin.x + 8, dy - 0.5, br.size.width - 16, 1));
        }
        strokeRoundRect(br, rad, th.panelBorder, 1.5);
        for (NSInteger i = 0; i < zc; i++) {
            NSInteger z = zones[i];
            CGFloat sy = br.origin.y + i * segH;
            CGFloat sh = (i == zc - 1) ? (CGRectGetMaxY(br) - sy) : segH;
            CGRect zr = CGRectMake(br.origin.x, sy, br.size.width, sh);
            if (z == 1) {
                [self drawTintedSymbol:@"keyboard" inRect:zr pt:17 weight:NSFontWeightMedium color:(_ballActiveZone == 1 ? NSColor.whiteColor : th.pillActiveText)];
            } else if (z == 2) {
                NSString *micSym = _dictating ? @"waveform" : @"mic";
                NSColor *micCol = (_dictating || _ballActiveZone == 2) ? NSColor.whiteColor : th.pillActiveText;
                [self drawTintedSymbol:micSym inRect:zr pt:17.5 weight:NSFontWeightMedium color:micCol];
            } else {
                [self drawTintedSymbol:@"cursorarrow" inRect:zr pt:16.5 weight:NSFontWeightMedium color:(_ballActiveZone == 3 ? NSColor.whiteColor : th.pillActiveText)];
            }
        }
        return;
    }

    // Panel surface (semi-transparent over NSVisualEffectView for real frosted glass)
    CGContextClearRect(ctx,dirtyRect);
    CGFloat panelRad = 18;
    _clarity=[NSUserDefaults.standardUserDefaults doubleForKey:@"glassClear"]/100.0;
    if(_glass){
        CGFloat veil=.13+.49*(1-_clarity);
        fillGradRoundRect(ctx,b,panelRad,[NSColor colorWithWhite:1 alpha:veil+.09],
            [NSColor colorWithSRGBRed:.84 green:.90 blue:1 alpha:veil]);
        strokeRoundRect(b,panelRad,[NSColor colorWithWhite:1 alpha:.83],1.15);
    } else fillRoundRect(ctx,b,panelRad,th.panelBg);
    if (!_glass && panelRad > 0) strokeRoundRect(b, panelRad, th.panelBorder, 1.0);

    // Center grip bar in top bar
    if ((_mode >= 4 || _padStyle == 2) && b.size.width>=680) {
        CGFloat gw = [self isTinyMode] ? 32 : 52;
        fillRoundRect(ctx, CGRectMake(CGRectGetMidX(_barRect) - gw * 0.5, CGRectGetMidY(_barRect) - 2, gw, 4), 2, [th.keySubText colorWithAlphaComponent:0.45]);
    }
    if (!CGRectIsEmpty(_heightGripRect)) {
        CGFloat gw = _heightGripRect.size.width * 0.55;
        fillRoundRect(ctx, CGRectMake(CGRectGetMidX(_heightGripRect) - gw * 0.5, _atTop ? CGRectGetMaxY(_heightGripRect) - 8 : 4, gw, 4.5), 2.25, [th.keySubText colorWithAlphaComponent:0.55]);
    }

    // Top bar items
    for (KBItem *it in _barItems) [self drawKeyItem:it theme:th];

    // Candidate bar / idle toolbar
    if (!CGRectIsEmpty(_candRect)) {
        if (_rimeActive) {
            CGFloat pyH = MAX(24, _candRect.size.height * 0.42);
            [th.divider setFill];
            NSRectFill(CGRectMake(_candRect.origin.x, _candRect.origin.y + pyH, _candRect.size.width, 1));
        }
        for (KBItem *it in _candItems) [self drawKeyItem:it theme:th];
    }

    // Touchpad surface
    if (!CGRectIsEmpty(_padRect)) {
        if(_glass) fillRoundRect(ctx,_padRect,14,[NSColor colorWithWhite:1 alpha:.16+.3*(1-_clarity)]); else fillGradRoundRect(ctx, _padRect, 14, th.padBgTop, th.padBgBottom);
        strokeRoundRect(_padRect, 14, th.padBorder, 1.2);
        CGRect touchArea = CGRectMake(_padRect.origin.x, _padRect.origin.y, _padRect.size.width, _padRect.size.height - _padLeftRect.size.height);
        [self drawTintedSymbol:@"cursorarrow" inRect:touchArea pt:24 weight:NSFontWeightMedium color:th.padText];

        // Left / [Space] / Right mouse buttons
        if (!CGRectIsEmpty(_padLeftRect)) {
            [th.padBorder setFill];
            NSRectFill(CGRectMake(_padRect.origin.x + 1, _padLeftRect.origin.y, _padRect.size.width - 2, 1));
            fillRoundRect(ctx, CGRectInset(_padLeftRect, 2, 2), 9, _padLeftPressed ? th.pressedBg : th.padClickBg);
            [self drawCenteredText:@"左键" inRect:_padLeftRect font:[NSFont systemFontOfSize:14 weight:NSFontWeightMedium] color:(_padLeftPressed ? NSColor.whiteColor : th.utilText)];
            if (!CGRectIsEmpty(_padSpaceRect)) {
                fillRoundRect(ctx, CGRectInset(_padSpaceRect, 2, 2), 9, _padSpacePressed ? th.pressedBg : th.padClickBg);
                [self drawCenteredText:@"空格" inRect:_padSpaceRect font:[NSFont systemFontOfSize:14 weight:NSFontWeightMedium] color:(_padSpacePressed ? NSColor.whiteColor : th.utilText)];
            }
            fillRoundRect(ctx, CGRectInset(_padRightRect, 2, 2), 9, _padRightPressed ? th.pressedBg : th.padClickBg);
            [self drawCenteredText:@"右键" inRect:_padRightRect font:[NSFont systemFontOfSize:14 weight:NSFontWeightMedium] color:(_padRightPressed ? NSColor.whiteColor : th.utilText)];
            [th.padBorder setFill];
            NSRectFill(CGRectMake(CGRectGetMaxX(_padLeftRect), _padLeftRect.origin.y + 4, 1, _padLeftRect.size.height - 8));
            if (!CGRectIsEmpty(_padSpaceRect)) {
                NSRectFill(CGRectMake(CGRectGetMaxX(_padSpaceRect), _padSpaceRect.origin.y + 4, 1, _padSpaceRect.size.height - 8));
            }
        }

        // "仅触摸板" pill in combo mode
        if (!CGRectIsEmpty(_padSoloBtnRect)) {
            BOOL sp = [self isKeyPressed:@"pad2"];
            fillRoundRect(ctx, _padSoloBtnRect, 8, sp ? th.pressedBg : th.pillPrimaryBg);
            [self drawCenteredText:@"仅触摸板" inRect:_padSoloBtnRect font:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium] color:(sp ? NSColor.whiteColor : th.pillActiveText)];
        }
    }

    // Main keys
    for (KBItem *it in _mainItems) [self drawKeyItem:it theme:th];

    // Scrollable side rail (clipped)
    if (!CGRectIsEmpty(_railRect) && _railItems.count > 0) {
        CGContextSaveGState(ctx);
        CGContextClipToRect(ctx, _railRect);
        CGContextTranslateCTM(ctx, 0, -_railScrollY);
        for (KBItem *it in _railItems) {
            if (CGRectGetMaxY(it.rect) - _railScrollY >= _railRect.origin.y - 2 && it.rect.origin.y - _railScrollY <= CGRectGetMaxY(_railRect) + 2) {
                [self drawKeyItem:it theme:th];
            }
        }
        CGContextRestoreGState(ctx);
    }

    // Scrollable Kaomoji / Emoji / Symbols / Clipboard grid (clipped)
    if (!CGRectIsEmpty(_symGridRect)) {
        if (!_symItems.count) {
            NSString *emptyMsg = @"点击颜文字、表情或符号后会自动出现在这里";
            if ([_layer isEqual:@"剪贴板"]) {
                emptyMsg = (_clipTab == 0) ? @"复制文字后会自动记录在这里（密码类内容自动跳过）" : @"点击历史记录右侧的图钉，即可把常用语置顶保存";
            }
            [self drawCenteredText:emptyMsg inRect:_symGridRect font:[NSFont systemFontOfSize:13.5] color:th.mutedText];
        } else {
            CGContextSaveGState(ctx);
            CGContextClipToRect(ctx, _symGridRect);
            CGContextTranslateCTM(ctx, 0, -_symScrollY);
            for (KBItem *it in _symItems) {
                if (CGRectGetMaxY(it.rect) - _symScrollY >= _symGridRect.origin.y - 2 && it.rect.origin.y - _symScrollY <= CGRectGetMaxY(_symGridRect) + 2) {
                    [self drawKeyItem:it theme:th];
                }
            }
            CGContextRestoreGState(ctx);
        }
    }

    // Resize corner grip (floating)
    if (!CGRectIsEmpty(_padResizeRect)) {
        NSBezierPath *tri = [NSBezierPath bezierPath];
        [tri moveToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect), _padResizeRect.origin.y + 4)];
        [tri lineToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect), CGRectGetMaxY(_padResizeRect))];
        [tri lineToPoint:CGPointMake(_padResizeRect.origin.x + 4, CGRectGetMaxY(_padResizeRect))];
        [tri closePath];
        [[th.pillBg colorWithAlphaComponent:0.85] setFill];
        [tri fill];
        NSBezierPath *lines = [NSBezierPath bezierPath];
        lines.lineWidth = 1.8; lines.lineCapStyle = NSLineCapStyleRound;
        [lines moveToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect) - 14, CGRectGetMaxY(_padResizeRect) - 5)];
        [lines lineToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect) - 5, CGRectGetMaxY(_padResizeRect) - 14)];
        [lines moveToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect) - 9, CGRectGetMaxY(_padResizeRect) - 5)];
        [lines lineToPoint:CGPointMake(CGRectGetMaxX(_padResizeRect) - 5, CGRectGetMaxY(_padResizeRect) - 9)];
        [th.keySubText setStroke];
        [lines stroke];
    }

    // Expanded candidate grid overlay
    if (_expanded && !CGRectIsEmpty(_moreWordsRect)) {
        fillRoundRect(ctx, _moreWordsRect, 12, th.popupBg);
        strokeRoundRect(_moreWordsRect, 12, th.popupBorder, 1.0);
        for (KBItem *it in _moreItems) [self drawKeyItem:it theme:th];
    }

    // Dropdown menu overlay
    if (_openMenu.length > 0 && !CGRectIsEmpty(_menuRect)) {
        fillRoundRect(ctx, _menuRect, 12, th.popupBg);
        strokeRoundRect(_menuRect, 12, th.popupBorder, 1.0);
        for (KBItem *it in _menuItems) {
            BOOL pr = [self isKeyPressed:it.kid];
            if (pr) fillRoundRect(ctx, it.rect, 8, th.pressedBg);
            else if (it.active) fillRoundRect(ctx, it.rect, 8, th.pillActiveBg);
            NSColor *fg = pr ? NSColor.whiteColor : (it.active ? th.pillActiveText : th.keyText);
            if (it.active) {
                [self drawCenteredText:@"✓" inRect:CGRectMake(it.rect.origin.x + 2, it.rect.origin.y, 18, it.rect.size.height) font:[NSFont systemFontOfSize:13 weight:NSFontWeightBold] color:fg];
            }
            NSDictionary *la = @{NSFontAttributeName: [NSFont systemFontOfSize:13.5 weight:NSFontWeightMedium], NSForegroundColorAttributeName: fg};
            CGSize lsz = [it.label sizeWithAttributes:la];
            [it.label drawAtPoint:CGPointMake(it.rect.origin.x + 22, it.rect.origin.y + (it.rect.size.height - lsz.height) * 0.5) withAttributes:la];
            if (it.subLabel.length) {
                NSDictionary *sa = @{NSFontAttributeName: [NSFont systemFontOfSize:11], NSForegroundColorAttributeName: (pr ? NSColor.whiteColor : th.keySubText)};
                CGSize ssz = [it.subLabel sizeWithAttributes:sa];
                [it.subLabel drawAtPoint:CGPointMake(CGRectGetMaxX(it.rect) - ssz.width - 8, it.rect.origin.y + (it.rect.size.height - ssz.height) * 0.5) withAttributes:sa];
            }
        }
    }

    // 9-key long-press popout bubble
    if (_popVisible && _popChars.count > 0) {
        CGContextSaveGState(ctx);
        if (_popCancelled) CGContextSetAlpha(ctx, 0.42);
        fillRoundRect(ctx, _popRect, 12, th.popupBg);
        strokeRoundRect(_popRect, 12, th.popupBorder, 1.2);
        for (NSUInteger i = 0; i < _popChars.count && i < _popCellRects.count; i++) {
            CGRect cr = [_popCellRects[i] rectValue];
            BOOL sel = (!_popCancelled && (NSInteger)i == _popIdx);
            if (sel) fillRoundRect(ctx, cr, 8, th.pressedBg);
            [self drawCenteredText:_popChars[i] inRect:cr font:[NSFont systemFontOfSize:16 weight:NSFontWeightSemibold] color:(sel ? NSColor.whiteColor : th.keyText)];
        }
        CGContextRestoreGState(ctx);
    }

    // 9-key flick-up instant digit badge
    if (_flickVisible && _flickChar.length) {
        fillRoundRect(ctx, _flickRect, 11, th.pressedBg);
        [self drawCenteredText:_flickChar inRect:_flickRect font:[NSFont systemFontOfSize:22 weight:NSFontWeightBold] color:NSColor.whiteColor];
    }

    // Candidate delete confirm pill
    if (_delPopVisible && _delPopItems.count) {
        fillRoundRect(ctx, _delPopRect, 11, th.popupBg);
        strokeRoundRect(_delPopRect, 11, th.popupBorder, 1.0);
        for (KBItem *it in _delPopItems) {
            NSColor *bg = it.isDelDo ? [NSColor colorWithSRGBRed:0.88 green:0.22 blue:0.21 alpha:1] : th.pillBg;
            NSColor *fg = it.isDelDo ? NSColor.whiteColor : th.utilText;
            fillRoundRect(ctx, it.rect, 8, bg);
            [self drawCenteredText:it.label inRect:it.rect font:[NSFont systemFontOfSize:13 weight:NSFontWeightMedium] color:fg];
        }
    }

    // Toast overlay
    if (_toastText.length) {
        NSFont *tf = [NSFont systemFontOfSize:15 weight:NSFontWeightMedium];
        CGSize tsz = [_toastText sizeWithAttributes:@{NSFontAttributeName: tf}];
        CGFloat tw = tsz.width + 28, thh = tsz.height + 14;
        CGRect tr = CGRectMake((b.size.width - tw) * 0.5, MAX(12, b.size.height * 0.22), tw, thh);
        fillRoundRect(ctx, tr, thh * 0.5, [NSColor colorWithSRGBRed:0.10 green:0.15 blue:0.24 alpha:0.93]);
        [self drawCenteredText:_toastText inRect:tr font:tf color:NSColor.whiteColor];
    }
}

#pragma mark - Hit Testing

- (nullable KBItem *)hitTestPoint:(NSPoint)p scrollKind:(NSInteger *)outScroll {
    if (outScroll) *outScroll = 0;

    if (_delPopVisible) {
        for (KBItem *it in _delPopItems) if (CGRectContainsPoint(it.rect, p)) return it;
        return [self makeItem:@"closeDelPop" label:@"" rect:self.bounds style:KBKeyStyleNormal];
    }

    if (_openMenu.length > 0) {
        for (KBItem *it in _menuItems) if (CGRectContainsPoint(it.rect, p)) return it;
        for (KBItem *it in _barItems) if (CGRectContainsPoint(it.rect, p)) return it;
        return [self makeItem:@"closeMenu" label:@"" rect:self.bounds style:KBKeyStyleNormal];
    }

    if (!CGRectIsEmpty(_padResizeRect) && CGRectContainsPoint(_padResizeRect, p)) {
        return [self makeItem:@"resize" label:@"" rect:_padResizeRect style:KBKeyStyleNormal];
    }
    if (!CGRectIsEmpty(_padSoloBtnRect) && CGRectContainsPoint(_padSoloBtnRect, p)) {
        return [self makeItem:@"pad2" label:@"仅触摸板" rect:_padSoloBtnRect style:KBKeyStyleNormal];
    }
    if (!CGRectIsEmpty(_heightGripRect) && CGRectContainsPoint(_heightGripRect, p)) {
        return [self makeItem:@"height" label:@"" rect:_heightGripRect style:KBKeyStyleNormal];
    }

    if (_expanded && !CGRectIsEmpty(_moreWordsRect) && CGRectContainsPoint(_moreWordsRect, p)) {
        for (KBItem *it in _moreItems) if (CGRectContainsPoint(it.rect, p)) return it;
        return [self makeItem:@"swipe" label:@"" rect:_moreWordsRect style:KBKeyStyleNormal];
    }

    for (KBItem *it in _barItems) if (CGRectContainsPoint(it.rect, p)) return it;
    if (CGRectContainsPoint(_barRect, p)) {
        return [self makeItem:@"drag" label:@"" rect:_barRect style:KBKeyStyleNormal];
    }

    for (KBItem *it in _candItems) if (CGRectContainsPoint(it.rect, p)) return it;
    if (_rimeActive && CGRectContainsPoint(_wordAreaRect, p)) {
        return [self makeItem:@"swipe" label:@"" rect:_wordAreaRect style:KBKeyStyleNormal];
    }

    if (!CGRectIsEmpty(_railRect) && CGRectContainsPoint(_railRect, p)) {
        if (outScroll) *outScroll = 1;
        NSPoint adj = NSMakePoint(p.x, p.y + _railScrollY);
        for (KBItem *it in _railItems) if (CGRectContainsPoint(it.rect, adj)) return it;
        return [self makeItem:@"swipe" label:@"" rect:_railRect style:KBKeyStyleNormal];
    }

    if (!CGRectIsEmpty(_symGridRect) && CGRectContainsPoint(_symGridRect, p)) {
        if (outScroll) *outScroll = 2;
        NSPoint adj = NSMakePoint(p.x, p.y + _symScrollY);
        for (KBItem *it in _symItems) if (CGRectContainsPoint(it.rect, adj)) return it;
        return [self makeItem:@"swipe" label:@"" rect:_symGridRect style:KBKeyStyleNormal];
    }

    for (KBItem *it in _mainItems) if (CGRectContainsPoint(it.rect, p)) return it;
    return nil;
}

#pragma mark - Popout & Delete Helpers

- (void)openPopForRect:(CGRect)keyR chars:(NSArray<NSString *> *)chars {
    [self closePopups];
    _popVisible = YES;
    _popChars = chars;
    _popIdx = 0;
    _popMoved = NO;
    _popCancelled = NO;
    _popKeyBottom = CGRectGetMaxY(keyR);
    [_popCellRects removeAllObjects];

    CGFloat cellW = [self isTinyMode] ? 27 : 34;
    CGFloat cellH = [self isTinyMode] ? 34 : 38;
    CGFloat gap = 2, pad = 4;
    CGFloat totalW = chars.count * cellW + (chars.count - 1) * gap + pad * 2;
    if (totalW > self.bounds.size.width - 10) {
        cellW = floor((self.bounds.size.width - 10 - pad * 2 - (chars.count - 1) * gap) / chars.count);
        totalW = chars.count * cellW + (chars.count - 1) * gap + pad * 2;
    }
    CGFloat totalH = cellH + pad * 2;
    CGFloat px = CGRectGetMidX(keyR) - totalW * 0.5;
    px = MAX(5, MIN(MAX(5, self.bounds.size.width - totalW - 5), px));
    CGFloat py = MAX(4, keyR.origin.y - totalH - 6);
    _popRect = CGRectMake(px, py, totalW, totalH);
    for (NSUInteger i = 0; i < chars.count; i++) {
        CGRect cr = CGRectMake(px + pad + i * (cellW + gap), py + pad, cellW, cellH);
        [_popCellRects addObject:[NSValue valueWithRect:cr]];
    }
    [self notifyPadLayout];
    [self setNeedsDisplay:YES];
}

- (void)updatePopWithPoint:(NSPoint)pt startX:(CGFloat)sx {
    if (!_popVisible) return;
    if (pt.y > _popKeyBottom + 56) {
        _popCancelled = YES;
        _popIdx = -1;
        [self setNeedsDisplay:YES];
        return;
    }
    _popCancelled = NO;
    if (!_popMoved && fabs(pt.x - sx) <= 12) {
        _popIdx = 0;
    } else {
        _popMoved = YES;
        NSInteger best = 0;
        CGFloat bestD = 1e9;
        for (NSUInteger i = 0; i < _popCellRects.count; i++) {
            CGRect cr = [_popCellRects[i] rectValue];
            CGFloat d = fabs(pt.x - CGRectGetMidX(cr));
            if (d < bestD) { bestD = d; best = (NSInteger)i; }
        }
        _popIdx = best;
    }
    [self setNeedsDisplay:YES];
}

- (void)openDelPopForRect:(CGRect)elR index:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)_rimeCands.count) return;
    [self closePopups];
    NSString *w = _rimeCands[idx][@"t"] ?: @"";
    if (w.length > 8) w = [[w substringToIndex:8] stringByAppendingString:@"…"];
    NSString *lbl = [NSString stringWithFormat:@"删除词频「%@」", w];
    NSFont *f = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    CGFloat w1 = ceil([lbl sizeWithAttributes:@{NSFontAttributeName: f}].width) + 20;
    CGFloat w2 = 48, pad = 6, sp = 6, bh = 28;
    CGFloat pw = w1 + w2 + pad * 2 + sp, ph = bh + pad * 2;
    CGFloat px = MAX(6, MIN(MAX(6, self.bounds.size.width - pw - 6), CGRectGetMidX(elR) - pw * 0.5));
    CGFloat py = MAX(4, MIN(self.bounds.size.height - ph - 6, CGRectGetMaxY(elR) + 4));
    _delPopRect = CGRectMake(px, py, pw, ph);
    _delPopVisible = YES;

    KBItem *b1 = [self makeItem:[NSString stringWithFormat:@"delCand:%ld", (long)idx] label:lbl rect:CGRectMake(px + pad, py + pad, w1, bh) style:KBKeyStyleNormal];
    b1.isDelDo = YES;
    KBItem *b2 = [self makeItem:@"closeDelPop" label:@"取消" rect:CGRectMake(px + pad + w1 + sp, py + pad, w2, bh) style:KBKeyStyleNormal];
    b2.isDelNo = YES;
    [_delPopItems addObject:b1];
    [_delPopItems addObject:b2];
    [self notifyPadLayout];
    [self setNeedsDisplay:YES];
}

#pragma mark - Actions & Rime

- (void)emit:(NSString *)k isText:(BOOL)isText extraMods:(nullable NSArray<NSString *> *)extra {
    NSMutableArray *ms = [NSMutableArray arrayWithArray:_mods.allKeys];
    if (extra.count) [ms addObjectsFromArray:extra];
    [self.delegate kbEmitKey:k mods:ms isText:isText];
    for (NSString *m in _mods.allKeys.copy) {
        if ([_mods[m] integerValue] == 1) [_mods removeObjectForKey:m];
    }
    [self setNeedsDisplay:YES];
}

- (void)emitSmart:(NSString *)s {
    [self emit:s isText:YES extraMods:nil];
    if ([[KeyboardData pairedSymbols] containsObject:s]) {
        [self emit:@"←" isText:NO extraMods:nil];
    }
}

- (void)rememberSym:(NSString *)s {
    if (!s.length) return;
    [_recentSyms removeObject:s];
    [_recentSyms insertObject:s atIndex:0];
    if (_recentSyms.count > 36) [_recentSyms removeObjectsInRange:NSMakeRange(36, _recentSyms.count - 36)];
    [self.delegate kbSaveRecentSyms:[_recentSyms copy]];
}

- (void)triggerDictation {
    NSInteger res = [self.delegate kbDictate];
    if (res == 1) [self showToast:@"正在听写，再点结束" duration:1.4];
    else if (res == 2) [self showToast:@"听写已结束" duration:1.0];
    else if (res == 3) [self showToast:@"听写切换中，请稍候" duration:0.9];
    else if (res == -1) [self showToast:@"系统听写未开启，已为你打开键盘设置" duration:2.4];
    else [self showToast:@"当前窗口不支持听写，或请先点中输入框" duration:2.0];
}

- (void)runRime:(NSString *)op value:(nullable NSString *)val index:(NSInteger)idx {
    NSDictionary *res = [self.delegate kbRimeAction:op value:val index:idx];
    if (res) [self applyRimeState:res];
}

- (void)tapKey:(NSString *)k {
    if (!k.length || [k isEqual:@"swipe"]) return;
    if (_sound) [self.delegate kbPlaySound];

    if ([[KeyboardData modifierKeys] containsObject:k]) {
        double now = NSProcessInfo.processInfo.systemUptime;
        NSInteger cur = [_mods[k] integerValue];
        if (cur == 2) [_mods removeObjectForKey:k];
        else if ([k isEqual:@"⇪"] || ([_lastModKey isEqual:k] && now - _lastModTime < 0.41 && cur == 1)) _mods[k] = @2;
        else if (cur == 1) [_mods removeObjectForKey:k];
        else _mods[k] = @1;
        _lastModKey = k; _lastModTime = now;
        [self setNeedsDisplay:YES];
        return;
    }
    _lastModKey = @"";

    if ([k isEqual:@"closeMenu"]) { _openMenu = @""; [self rebuildLayout]; [self setNeedsDisplay:YES]; return; }
    if ([k isEqual:@"closeDelPop"]) { [self closePopups]; [self notifyPadLayout]; [self setNeedsDisplay:YES]; return; }
    if ([k hasPrefix:@"delCand:"]) {
        NSInteger idx = [[k substringFromIndex:8] integerValue];
        [self closePopups];
        [self runRime:@"delete" value:nil index:idx];
        [self showToast:@"已移除该词频" duration:1.1];
        return;
    }
    if ([k isEqual:@"menu:mode"] || [k isEqual:@"menu:pad"]) {
        NSString *want = [k substringFromIndex:5];
        _openMenu = [_openMenu isEqual:want] ? @"" : want;
        [self rebuildLayout]; [self setNeedsDisplay:YES];
        return;
    }
    if ([k hasPrefix:@"setMode:"]) { _openMenu = @""; [self.delegate kbSwitchMode:[[k substringFromIndex:8] integerValue]]; return; }
    if ([k hasPrefix:@"setPad:"])  { _openMenu = @""; [self.delegate kbSetPadStyle:[[k substringFromIndex:7] integerValue]]; return; }
    if ([k isEqual:@"pad2"])       { _openMenu = @""; [self.delegate kbSetPadStyle:2]; return; }
    if (_openMenu.length)          { _openMenu = @""; [self rebuildLayout]; }
    if (_delPopVisible)            { [self closePopups]; [self notifyPadLayout]; }

    if ([k isEqual:@"lock"])     { [self.delegate kbToggleLock]; return; }
    if ([k isEqual:@"settings"]) { [self.delegate kbOpenSettings]; return; }
    if ([k isEqual:@"ball"])     { [self.delegate kbToggleBall]; return; }
    if ([k isEqual:@"hide"])     { [self.delegate kbHide]; return; }
    if ([k isEqual:@"dictate"]) {
        [self triggerDictation];
        return;
    }
    if ([k isEqual:@"剪贴板"]) {
        _editSelecting = NO;
        _symScrollY = 0;
        if ([_layer isEqual:@"剪贴板"]) {
            _layer = @"";
        } else {
            _layer = @"剪贴板";
            [self.delegate kbRefreshClipboard];
        }
        [self rebuildLayout]; [self setNeedsDisplay:YES];
        return;
    }
    if ([k isEqual:@"clipTab:hist"] || [k isEqual:@"clipTab:pin"]) {
        _clipTab = [k isEqual:@"clipTab:pin"] ? 1 : 0;
        _symScrollY = 0;
        [self.delegate kbRefreshClipboard];
        [self rebuildLayout]; [self setNeedsDisplay:YES];
        return;
    }
    if ([k isEqual:@"clipClear"]) {
        [self.delegate kbClipboardClearHistory];
        [self showToast:@"已清空历史记录" duration:1.0];
        return;
    }
    if ([k hasPrefix:@"clipEmit:"] || [k hasPrefix:@"clipPin:"] || [k hasPrefix:@"clipDel:"]) {
        NSArray<NSString *> *list = (_clipTab == 0) ? _clipHistory : _clipPinned;
        NSInteger idx = [[k componentsSeparatedByString:@":"].lastObject integerValue];
        if (idx >= 0 && idx < (NSInteger)list.count) {
            NSString *txt = list[idx];
            if ([k hasPrefix:@"clipEmit:"]) {
                [self.delegate kbPasteClipboardText:txt];
            } else if ([k hasPrefix:@"clipPin:"]) {
                [self.delegate kbClipboardTogglePin:txt];
            } else {
                [self.delegate kbClipboardDelete:txt fromPinned:(_clipTab == 1)];
            }
        }
        return;
    }

    BOOL nine = [self isNineMode];
    if ([k isEqual:@"地球"] || [k isEqual:@"中/英"]) {
        if (nine || _returnNine) {
            NSInteger target = nine ? (_mode == 3 ? 2 : 4) : (_mode == 2 ? 3 : 5);
            _returnNine = nine ? _mode : 0;
            _english = nine;
            [self clearComposition];
            [self showToast:(nine ? @"英文 · 26 键" : @"中文 · 九键拼音") duration:1.1];
            [self.delegate kbSwitchMode:target];
            return;
        }
        _english = NO;
        [self.delegate kbSwitchLanguage];
        return;
    }

    if ([@[@"编辑",@"符号",@"123",@"最近",@"颜文字",@"表情",@"中文符号",@"英文符号",@"更多",@"返回"] containsObject:k]) {
        if ([k isEqual:@"返回"] || ![k isEqual:@"编辑"]) _editSelecting = NO;
        _layer = [k isEqual:@"符号"] ? @"中文符号" : ([k isEqual:@"返回"] ? @"" : k);
        _symScrollY = 0;
        [self rebuildLayout]; [self setNeedsDisplay:YES];
        return;
    }
    if ([k isEqual:@"toggleSelect"]) { _editSelecting = !_editSelecting; [self rebuildLayout]; [self setNeedsDisplay:YES]; return; }
    if ([k hasPrefix:@"kaoCat:"]) { _kaoCat = [k substringFromIndex:7]; _symScrollY = 0; [self rebuildLayout]; [self setNeedsDisplay:YES]; return; }
    if ([k hasPrefix:@"sym:"]) {
        if (_rimeActive) [self runRime:@"return" value:nil index:-1];
        NSString *s = [k substringFromIndex:4]; [self rememberSym:s]; [self emitSmart:s]; return;
    }
    if ([k hasPrefix:@"rail:"]) {
        if (_rimeActive) [self runRime:@"return" value:nil index:-1];
        NSString *s = [k substringFromIndex:5];
        [self emitSmart:s];
        _railScrollY = 0;
        [self setNeedsDisplay:YES];
        return;
    }
    if ([k isEqual:@"行首"] || [k isEqual:@"行尾"]) {
        NSArray *ex = _editSelecting ? @[@"command", @"⇧"] : @[@"command"];
        [self emit:([k isEqual:@"行首"] ? @"←" : @"→") isText:NO extraMods:ex];
        return;
    }
    if ([_layer isEqual:@"编辑"] && _editSelecting && [@[@"←",@"→",@"↑",@"↓"] containsObject:k]) {
        [self emit:k isText:NO extraMods:@[@"⇧"]];
        return;
    }

    // 9-key T9 digits
    if (k.length == 2 && [k characterAtIndex:0] == 't') {
        unichar d = [k characterAtIndex:1];
        if (d >= '1' && d <= '9') {
            if (d == '1') {
                if (_rimeActive) [self runRime:@"digit" value:@"1" index:-1];
                else [self emit:@"'" isText:YES extraMods:nil];
            } else {
                [self runRime:@"digit" value:[NSString stringWithFormat:@"%C", d] index:-1];
            }
            return;
        }
    }
    if ([k hasPrefix:@"syl:"]) { [self runRime:@"syl" value:[k substringFromIndex:4] index:-1]; return; }
    if ([k isEqual:@"重输"])   { [self runRime:@"clear" value:nil index:-1]; return; }
    if ([k isEqual:@"expand"]) {
        _expanded = !_expanded;
        _candOffset = 0;
        [_historyPages removeAllObjects];
        if (_expanded && _rimeHasMore) [self runRime:@"more" value:nil index:-1];
        else { [self rebuildLayout]; [self setNeedsDisplay:YES]; }
        return;
    }
    if ([k isEqual:@"next"]) {
        if (_candPageEnd < (NSInteger)_rimeCands.count) {
            [_historyPages addObject:@(_candOffset)];
            _candOffset = _candPageEnd;
            if (_rimeHasMore && (NSInteger)_rimeCands.count - _candOffset < 14) [self runRime:@"more" value:nil index:-1];
            else { [self rebuildLayout]; [self setNeedsDisplay:YES]; }
        }
        return;
    }
    if ([k isEqual:@"prev"]) {
        if (_historyPages.count) {
            _candOffset = [_historyPages.lastObject integerValue];
            [_historyPages removeLastObject];
        } else _candOffset = 0;
        [self rebuildLayout]; [self setNeedsDisplay:YES];
        return;
    }
    if ([k hasPrefix:@"pick"]) {
        NSInteger idx = [[k substringFromIndex:4] integerValue];
        if (idx >= 0 && idx < (NSInteger)_rimeCands.count) [self runRime:@"pick" value:nil index:idx];
        return;
    }
    if (_rimeActive && [k isEqual:@"⌫"])   { [self runRime:@"backspace" value:nil index:-1]; return; }
    if (_rimeActive && [k isEqual:@"空格"]) { [self runRime:@"space" value:nil index:-1]; return; }
    if (_rimeActive && [k isEqual:@"↵"])    { [self runRime:@"return" value:nil index:-1]; return; }

    NSDictionary *editMap = @{@"复制":@"C", @"粘贴":@"V", @"剪切":@"X", @"撤销":@"Z", @"重做":@"Z", @"全选":@"A", @"查找":@"F", @"关标签":@"W", @"新标签":@"T", @"切应用":@"⇥"};
    if (editMap[k]) {
        if ([@[@"复制",@"粘贴",@"剪切"] containsObject:k]) _editSelecting = NO;
        [self emit:editMap[k] isText:NO extraMods:([k isEqual:@"重做"] ? @[@"command", @"⇧"] : @[@"command"])];
        if ([@[@"复制",@"剪切"] containsObject:k]) [self.delegate kbRefreshClipboard];
        return;
    }
    if (_layer.length && ![_layer isEqual:@"编辑"] && ![k isEqual:@"⌫"] && ![k isEqual:@"⌦"] && ![k isEqual:@"↵"]) {
        if (_rimeActive) [self runRime:@"return" value:nil index:-1];
        [self emitSmart:k];
        return;
    }
    if (_english && k.length == 1 && [k characterAtIndex:0] >= 'A' && [k characterAtIndex:0] <= 'Z' && !_mods[@"command"] && !_mods[@"option"] && !_mods[@"control"]) {
        BOOL up = (!!_mods[@"⇧"] != !!_mods[@"⇪"]);
        [self emit:(up ? k : k.lowercaseString) isText:YES extraMods:nil];
        return;
    }
    if (_rimeActive && (k.length == 1 || [@"，。？！、*#" rangeOfString:k].location != NSNotFound)) {
        [self runRime:@"return" value:nil index:-1];
    }
    BOOL isPunc = ([@"，。？！、*#" rangeOfString:k].location != NSNotFound);
    [self emit:k isText:isPunc extraMods:nil];
}

#pragma mark - Multi-Touch Input Engine

static BOOL isRolloverTypingKey(NSString *kid) {
    if (!kid.length) return NO;
    if (kid.length == 2 && [kid characterAtIndex:0] == 't') {
        unichar d = [kid characterAtIndex:1];
        return d >= '1' && d <= '9';
    }
    if ([kid isEqual:@"空格"] || [kid isEqual:@"↵"] || [kid hasPrefix:@"rail:"] || [kid hasPrefix:@"sym:"]) return YES;
    if (kid.length == 1) {
        return ![@[@"⌫",@"⌦",@"←",@"→",@"↑",@"↓",@"⇧",@"⇪",@"⇥"] containsObject:kid];
    }
    return NO;
}

- (void)handleTouchId:(NSInteger)tid phase:(NSString *)phase point:(NSPoint)pt {
    NSNumber *key = @(tid);
    double now = NSProcessInfo.processInfo.systemUptime;

    if ([phase isEqual:@"down"]) {
        NSInteger scrollKind = 0;
        KBItem *hit = [self hitTestPoint:pt scrollKind:&scrollKind];
        if (!hit || !hit.kid.length) return;
        if (_touches[key]) [self cancelAllTouches];
        if (_sleepHolding && [hit.kid isEqual:@"sleep"]) return;

        // Multi-touch rollover: flush earlier held typing keys in press order so fast two-thumb
        // typing never reverses letters/T9 digits when the second finger lifts first.
        if (isRolloverTypingKey(hit.kid) && _touches.count > 0) {
            NSMutableArray<KBTouch *> *pending = [NSMutableArray new];
            for (KBTouch *ot in _touches.allValues) {
                if (!ot.repeat && !ot.popOpen && !ot.scrolled && !ot.spaceMoved && !ot.dictated &&
                    !ot.didLongCand && !ot.flickDigit.length && isRolloverTypingKey(ot.kid)) {
                    [pending addObject:ot];
                }
            }
            if (pending.count > 0) {
                [pending sortUsingComparator:^NSComparisonResult(KBTouch *a, KBTouch *b) {
                    return a.startTime < b.startTime ? NSOrderedAscending : (a.startTime > b.startTime ? NSOrderedDescending : NSOrderedSame);
                }];
                for (KBTouch *ot in pending) {
                    [ot.timer invalidate]; ot.timer = nil;
                    [ot.loopTimer invalidate]; ot.loopTimer = nil;
                    ot.repeat = YES;
                    [self tapKey:ot.kid];
                }
            }
        }

        if ([hit.kid isEqual:@"drag"] && _openMenu.length) {
            _openMenu = @""; [self rebuildLayout];
        }

        KBTouch *t = [KBTouch new];
        t.kid = hit.kid;
        t.originRect = hit.rect;
        t.pt = pt;
        t.startPt = pt;
        t.startTime = now;
        t.scrollKind = scrollKind;
        t.spaceAnchorX = pt.x;
        t.startPanelHeight = self.bounds.size.height;
        t.swipeCand = (_rimeActive && (CGRectContainsPoint(_wordAreaRect, pt) || (_expanded && CGRectContainsPoint(_moreWordsRect, pt))));
        _touches[key] = t;

        __weak typeof(self) weak = self;
        if ([hit.kid isEqual:@"sleep"]) {
            _sleepHolding = YES; _sleepStart = now;
            _sleepAnimTimer = scheduleCommonTimer(0.04, YES, ^(NSTimer *tm) { [weak setNeedsDisplay:YES]; });
            t.timer = scheduleCommonTimer(SleepHoldDuration, NO, ^(NSTimer *tm) {
                NativeKeyboardView *s = weak;
                if (s && s->_sleepHolding && s.window.visible && s->_touches[key] == t && CGRectContainsPoint(t.originRect,t.pt)) {
                    [s setNeedsDisplay:YES];[s displayIfNeeded];
                    [s stopSleepAnim];
                    [s.delegate kbSleep];
                }
            });
        } else if ([hit.kid isEqual:@"空格"] && !_rimeActive && !_mods.count) {
            t.timer=scheduleCommonTimer(.65,NO,^(NSTimer *tm){
                NativeKeyboardView *s=weak;
                if(!s||!s.window.visible||s->_touches[key]!=t||s->_touches.count!=1||
                   t.spaceMoved||s->_rimeActive||s->_mods.count||!CGRectContainsPoint(t.originRect,t.pt))return;
                t.dictated=YES;
                [s triggerDictation];
            });
        } else if ([hit.kid hasPrefix:@"pick"]) {
            NSInteger idx = [[hit.kid substringFromIndex:4] integerValue];
            CGRect origR = hit.rect;
            t.timer = scheduleCommonTimer(0.45, NO, ^(NSTimer *tm) {
                NativeKeyboardView *s = weak;
                if (s && s->_touches[key] == t && hypot(t.pt.x - t.startPt.x, t.pt.y - t.startPt.y) < 18) {
                    t.didLongCand = YES;
                    [s openDelPopForRect:origR index:idx];
                }
            });
        } else if ([KeyboardData t9LongMap][hit.kid]) {
            NSArray *chars = [KeyboardData t9LongMap][hit.kid];
            CGRect origR = hit.rect;
            t.timer = scheduleCommonTimer(0.42, NO, ^(NSTimer *tm) {
                NativeKeyboardView *s = weak;
                if (s && s->_touches[key] == t && hypot(t.pt.x - t.startPt.x, t.pt.y - t.startPt.y) < 22 && !t.flickDigit.length) {
                    t.popOpen = YES;
                    [s openPopForRect:origR chars:chars];
                }
            });
        } else if ([@[@"⌫",@"⌦",@"←",@"→",@"↑",@"↓"] containsObject:hit.kid]) {
            [self tapKey:hit.kid];
            t.repeat = YES;
            NSString *repKey = hit.kid;
            t.timer = scheduleCommonTimer(0.41, NO, ^(NSTimer *tm) {
                NativeKeyboardView *s = weak;
                if (!s || s->_touches[key] != t) return;
                t.loopTimer = scheduleCommonTimer(0.075, YES, ^(NSTimer *lm) {
                    [weak tapKey:repKey];
                });
            });
        } else if ([[KeyboardData modifierKeys] containsObject:hit.kid]) {
            [self tapKey:hit.kid];
            t.repeat = YES;
        }
        [self setNeedsDisplay:YES];
        return;
    }

    KBTouch *t = _touches[key];
    if (!t) return;
    CGFloat dx = pt.x - t.pt.x, dy = pt.y - t.pt.y;
    t.travel += hypot(dx, dy);

    if ([phase isEqual:@"move"]) {
        if (t.popOpen) {
            [self updatePopWithPoint:pt startX:t.startPt.x];
            t.pt = pt;
            return;
        }
        if ([KeyboardData t9LongMap][t.kid] && !t.popOpen && !_rimeActive) {
            CGFloat up = t.startPt.y - pt.y;
            if (up > 34 && up > fabs(pt.x - t.startPt.x) * 1.4) {
                if (!t.flickDigit.length) {
                    [t.timer invalidate]; t.timer = nil;
                    t.flickDigit = [t.kid substringFromIndex:1];
                    _flickVisible = YES;
                    _flickChar = t.flickDigit;
                    CGFloat fx = MAX(6, MIN(self.bounds.size.width - 46, CGRectGetMidX(t.originRect) - 20));
                    CGFloat fy = MAX(4, t.originRect.origin.y - 46);
                    _flickRect = CGRectMake(fx, fy, 40, 40);
                    [self setNeedsDisplay:YES];
                }
            } else if (t.flickDigit.length && up < 10) {
                t.flickDigit = nil; _flickVisible = NO; _flickChar = nil;
                [self setNeedsDisplay:YES];
            }
        }
        if ([t.kid isEqual:@"⌫"] && _rimeActive && !t.swipedClear && (t.startPt.x - pt.x) > 32 && (t.startPt.x - pt.x) > fabs(pt.y - t.startPt.y) * 1.3) {
            [t.timer invalidate]; [t.loopTimer invalidate];
            t.swipedClear = YES; t.repeat = YES;
            [self runRime:@"clear" value:nil index:-1];
            [self showToast:@"已清空拼音" duration:0.9];
            t.pt = pt;
            return;
        }
        if(t.dictated)return;
        if ([t.kid isEqual:@"空格"] && !_rimeActive) {
            if(hypot(pt.x-t.startPt.x,pt.y-t.startPt.y)>10||!CGRectContainsPoint(t.originRect,pt))[t.timer invalidate];
            if (!t.spaceMoved && fabs(pt.x - t.startPt.x) > 22 && fabs(pt.x - t.startPt.x) > fabs(pt.y - t.startPt.y)) {
                t.spaceMoved = YES; t.spaceAnchorX = pt.x;
                [self setNeedsDisplay:YES];
            }
            if (t.spaceMoved) {
                while (pt.x - t.spaceAnchorX >= 14) { [self emit:@"→" isText:NO extraMods:nil]; t.spaceAnchorX += 14; }
                while (t.spaceAnchorX - pt.x >= 14) { [self emit:@"←" isText:NO extraMods:nil]; t.spaceAnchorX -= 14; }
                t.pt = pt;
                return;
            }
        }
        if ([t.kid isEqual:@"height"] && _mode <= 3) {
            CGFloat nh = _atTop ? (pt.y + (t.startPanelHeight - t.pt.y)) : (self.bounds.size.height - pt.y + t.pt.y);
            [self.delegate kbSetHeight:nh];
            return;
        }
        if (([t.kid isEqual:@"drag"] || [t.kid isEqual:@"resize"]) && _mode >= 4) {
            if ([t.kid isEqual:@"drag"]) {
                [self.delegate kbDragBy:CGPointMake(dx, dy)];
                return; // Keep t.pt steady relative to moving window
            } else {
                [self.delegate kbResizeBy:CGPointMake(dx, dy)];
                t.pt = pt;
                return;
            }
        }
        if (t.scrollKind == 1 && (t.scrolled || fabs(pt.y - t.startPt.y) > 14)) {
            t.scrolled = YES;
            _railScrollY = MAX(0, MIN(_railMaxScrollY, _railScrollY - dy));
            [self setNeedsDisplay:YES];
        } else if (t.scrollKind == 2 && (t.scrolled || fabs(pt.y - t.startPt.y) > 14)) {
            t.scrolled = YES;
            _symScrollY = MAX(0, MIN(_symMaxScrollY, _symScrollY - dy));
            [self setNeedsDisplay:YES];
        }
        if ([t.kid isEqual:@"sleep"] && !CGRectContainsPoint(t.originRect,pt)) {
            [t.timer invalidate];
            [self stopSleepAnim];
            [self setNeedsDisplay:YES];
        }
        t.pt = pt;
        return;
    }

    // UP or CANCEL
    [_touches removeObjectForKey:key];
    [t.timer invalidate];
    [t.loopTimer invalidate];
    if ([t.kid isEqual:@"sleep"]) [self stopSleepAnim];

    if (t.spaceMoved || t.dictated) { [self setNeedsDisplay:YES]; return; }
    if (t.didLongCand) { [self setNeedsDisplay:YES]; return; }

    if (t.flickDigit.length) {
        NSString *ch = t.flickDigit;
        _flickVisible = NO; _flickChar = nil;
        if ([phase isEqual:@"up"]) {
            if (_sound) [self.delegate kbPlaySound];
            if (_rimeActive) [self runRime:@"return" value:nil index:-1];
            [self emit:ch isText:YES extraMods:nil];
        }
        [self setNeedsDisplay:YES];
        return;
    }

    if (t.popOpen) {
        NSString *chosen = ([phase isEqual:@"up"] && !_popCancelled && _popIdx >= 0 && _popIdx < (NSInteger)_popChars.count) ? _popChars[_popIdx] : nil;
        [self closePopups];
        [self notifyPadLayout];
        if (chosen.length) {
            if (_sound) [self.delegate kbPlaySound];
            if (_rimeActive) [self runRime:@"return" value:nil index:-1];
            [self emit:chosen isText:YES extraMods:nil];
        }
        [self setNeedsDisplay:YES];
        return;
    }

    if (t.scrolled || t.swipedClear) { [self setNeedsDisplay:YES]; return; }

    if ([phase isEqual:@"up"] && t.swipeCand && fabs(pt.x - t.startPt.x) > 32 && fabs(pt.x - t.startPt.x) > 1.5 * fabs(pt.y - t.startPt.y)) {
        [self tapKey:(pt.x < t.startPt.x ? @"next" : @"prev")];
        [self setNeedsDisplay:YES];
        return;
    }

    if ([phase isEqual:@"up"] && !t.repeat && ![@[@"drag",@"resize",@"height",@"sleep"] containsObject:t.kid]) {
        KBItem *upHit = [self hitTestPoint:pt scrollKind:NULL];
        NSString *upK = upHit.kid ?: @"";
        BOOL strict = [@[@"dictate",@"hide",@"lock",@"settings",@"ball",@"menu:mode",@"menu:pad",@"closeMenu",@"closeDelPop",@"clipClear"] containsObject:t.kid]
            || [t.kid hasPrefix:@"setMode:"] || [t.kid hasPrefix:@"setPad:"] || [t.kid hasPrefix:@"delCand:"]
            || [t.kid hasPrefix:@"clipDel:"] || [t.kid hasPrefix:@"clipPin:"];
        if ([upK isEqual:t.kid] || (!strict && t.travel < 28 && (now - t.startTime) < 0.45)) {
            [self tapKey:t.kid];
        }
    }
    [self setNeedsDisplay:YES];
}

@end
