#import "KeyboardData.h"

@implementation KBKeyDef
@end

static KBKeyDef *K(NSString *kid, NSString *label, NSString * _Nullable sub, NSString * _Nullable sym, CGFloat w, KBKeyStyle st) {
    KBKeyDef *d = [KBKeyDef new];
    d.keyId = kid;
    d.label = label;
    d.subLabel = sub;
    d.symbol = sym;
    d.weight = w;
    d.style = st;
    return d;
}

static KBKeyDef *KN(NSString *k) { return K(k, k, nil, nil, 1.0, KBKeyStyleNormal); }
static KBKeyDef *KS(NSString *k, NSString *sub) { return K(k, k, sub, nil, 1.0, KBKeyStyleNormal); }
static KBKeyDef *KU(NSString *k, CGFloat w) { return K(k, k, nil, nil, w, KBKeyStyleUtil); }

@implementation KBTheme
+ (instancetype)themeForDark:(BOOL)dark {
    static KBTheme *lightT, *darkT;
    if (dark) {
        if (!darkT) {
            KBTheme *t = [KBTheme new];
            t.dark = YES;
            t.panelBg       = [NSColor colorWithSRGBRed:0.11 green:0.13 blue:0.17 alpha:0.84];
            t.panelBorder   = [NSColor colorWithWhite:1.0 alpha:0.15];
            t.keyTop        = [NSColor colorWithSRGBRed:0.21 green:0.24 blue:0.31 alpha:0.96];
            t.keyBottom     = [NSColor colorWithSRGBRed:0.18 green:0.20 blue:0.27 alpha:0.96];
            t.keyShadow     = [NSColor colorWithSRGBRed:0.06 green:0.08 blue:0.11 alpha:0.90];
            t.keyBorder     = [NSColor colorWithWhite:1.0 alpha:0.08];
            t.keyText       = [NSColor colorWithSRGBRed:0.93 green:0.96 blue:0.99 alpha:1.0];
            t.keySubText    = [NSColor colorWithSRGBRed:0.58 green:0.65 blue:0.76 alpha:1.0];
            t.utilTop       = [NSColor colorWithSRGBRed:0.15 green:0.17 blue:0.23 alpha:0.95];
            t.utilBottom    = [NSColor colorWithSRGBRed:0.13 green:0.15 blue:0.20 alpha:0.95];
            t.utilText      = [NSColor colorWithSRGBRed:0.78 green:0.84 blue:0.92 alpha:1.0];
            t.accentTop     = [NSColor colorWithSRGBRed:0.18 green:0.55 blue:1.00 alpha:1.0];
            t.accentBottom  = [NSColor colorWithSRGBRed:0.06 green:0.43 blue:0.91 alpha:1.0];
            t.accentShadow  = [NSColor colorWithSRGBRed:0.04 green:0.28 blue:0.64 alpha:1.0];
            t.pressedBg     = [NSColor colorWithSRGBRed:0.10 green:0.50 blue:0.96 alpha:1.0];
            t.sylTop        = [NSColor colorWithSRGBRed:0.15 green:0.22 blue:0.33 alpha:0.96];
            t.sylBottom     = [NSColor colorWithSRGBRed:0.12 green:0.18 blue:0.28 alpha:0.96];
            t.sylText       = [NSColor colorWithSRGBRed:0.50 green:0.76 blue:1.00 alpha:1.0];
            t.pillBg        = [NSColor colorWithSRGBRed:0.18 green:0.21 blue:0.28 alpha:0.92];
            t.pillPrimaryBg = [NSColor colorWithSRGBRed:0.22 green:0.26 blue:0.35 alpha:0.96];
            t.pillText      = [NSColor colorWithSRGBRed:0.84 green:0.89 blue:0.96 alpha:1.0];
            t.pillActiveBg  = [NSColor colorWithSRGBRed:0.11 green:0.24 blue:0.42 alpha:0.96];
            t.pillActiveText= [NSColor colorWithSRGBRed:0.49 green:0.76 blue:1.00 alpha:1.0];
            t.divider       = [NSColor colorWithWhite:1.0 alpha:0.12];
            t.padBgTop      = [NSColor colorWithSRGBRed:0.14 green:0.16 blue:0.22 alpha:0.92];
            t.padBgBottom   = [NSColor colorWithSRGBRed:0.11 green:0.13 blue:0.18 alpha:0.94];
            t.padBorder     = [NSColor colorWithSRGBRed:0.24 green:0.28 blue:0.36 alpha:0.90];
            t.padText       = [NSColor colorWithSRGBRed:0.58 green:0.65 blue:0.76 alpha:1.0];
            t.padClickBg    = [NSColor colorWithSRGBRed:0.16 green:0.19 blue:0.26 alpha:0.95];
            t.popupBg       = [NSColor colorWithSRGBRed:0.15 green:0.18 blue:0.24 alpha:0.98];
            t.popupBorder   = [NSColor colorWithSRGBRed:0.27 green:0.32 blue:0.42 alpha:0.95];
            t.mutedText     = [NSColor colorWithSRGBRed:0.42 green:0.48 blue:0.58 alpha:1.0];
            darkT = t;
        }
        return darkT;
    } else {
        if (!lightT) {
            KBTheme *t = [KBTheme new];
            t.dark = NO;
            t.panelBg       = [NSColor colorWithSRGBRed:0.94 green:0.96 blue:0.99 alpha:0.82];
            t.panelBorder   = [NSColor colorWithWhite:1.0 alpha:0.88];
            t.keyTop        = [NSColor colorWithSRGBRed:1.00 green:1.00 blue:1.00 alpha:0.97];
            t.keyBottom     = [NSColor colorWithSRGBRed:0.97 green:0.98 blue:1.00 alpha:0.97];
            t.keyShadow     = [NSColor colorWithSRGBRed:0.69 green:0.74 blue:0.81 alpha:0.85];
            t.keyBorder     = [NSColor colorWithSRGBRed:0.27 green:0.34 blue:0.46 alpha:0.08];
            t.keyText       = [NSColor colorWithSRGBRed:0.12 green:0.16 blue:0.23 alpha:1.0];
            t.keySubText    = [NSColor colorWithSRGBRed:0.41 green:0.48 blue:0.58 alpha:1.0];
            t.utilTop       = [NSColor colorWithSRGBRed:0.90 green:0.92 blue:0.96 alpha:0.95];
            t.utilBottom    = [NSColor colorWithSRGBRed:0.85 green:0.88 blue:0.94 alpha:0.95];
            t.utilText      = [NSColor colorWithSRGBRed:0.22 green:0.29 blue:0.40 alpha:1.0];
            t.accentTop     = [NSColor colorWithSRGBRed:0.22 green:0.59 blue:1.00 alpha:1.0];
            t.accentBottom  = [NSColor colorWithSRGBRed:0.04 green:0.45 blue:0.93 alpha:1.0];
            t.accentShadow  = [NSColor colorWithSRGBRed:0.07 green:0.38 blue:0.80 alpha:1.0];
            t.pressedBg     = [NSColor colorWithSRGBRed:0.08 green:0.48 blue:0.93 alpha:1.0];
            t.sylTop        = [NSColor colorWithSRGBRed:0.95 green:0.97 blue:1.00 alpha:0.98];
            t.sylBottom     = [NSColor colorWithSRGBRed:0.89 green:0.93 blue:0.99 alpha:0.98];
            t.sylText       = [NSColor colorWithSRGBRed:0.04 green:0.38 blue:0.80 alpha:1.0];
            t.pillBg        = [NSColor colorWithSRGBRed:0.88 green:0.91 blue:0.97 alpha:0.92];
            t.pillPrimaryBg = [NSColor colorWithSRGBRed:1.00 green:1.00 blue:1.00 alpha:0.98];
            t.pillText      = [NSColor colorWithSRGBRed:0.17 green:0.26 blue:0.38 alpha:1.0];
            t.pillActiveBg  = [NSColor colorWithSRGBRed:0.84 green:0.91 blue:1.00 alpha:0.98];
            t.pillActiveText= [NSColor colorWithSRGBRed:0.03 green:0.38 blue:0.82 alpha:1.0];
            t.divider       = [NSColor colorWithSRGBRed:0.75 green:0.81 blue:0.89 alpha:0.80];
            t.padBgTop      = [NSColor colorWithSRGBRed:0.90 green:0.93 blue:0.97 alpha:0.90];
            t.padBgBottom   = [NSColor colorWithSRGBRed:0.96 green:0.98 blue:1.00 alpha:0.94];
            t.padBorder     = [NSColor colorWithSRGBRed:0.74 green:0.80 blue:0.88 alpha:0.95];
            t.padText       = [NSColor colorWithSRGBRed:0.40 green:0.47 blue:0.56 alpha:1.0];
            t.padClickBg    = [NSColor colorWithWhite:1.0 alpha:0.65];
            t.popupBg       = [NSColor colorWithSRGBRed:0.98 green:0.99 blue:1.00 alpha:0.98];
            t.popupBorder   = [NSColor colorWithSRGBRed:0.76 green:0.82 blue:0.91 alpha:0.95];
            t.mutedText     = [NSColor colorWithSRGBRed:0.58 green:0.64 blue:0.73 alpha:1.0];
            lightT = t;
        }
        return lightT;
    }
}
@end

@implementation KeyboardData

+ (NSArray<KBKeyDef *> *)fnRow {
    static NSArray *r;
    if (!r) {
        r = @[
            KU(@"esc", 1.0),
            K(@"F1",  @"F1",  nil, @"sun.min", 1.0, KBKeyStyleNormal),
            K(@"F2",  @"F2",  nil, @"sun.max", 1.0, KBKeyStyleNormal),
            K(@"F3",  @"F3",  nil, @"rectangle.3.group", 1.0, KBKeyStyleNormal),
            K(@"F4",  @"F4",  nil, @"magnifyingglass", 1.0, KBKeyStyleNormal),
            K(@"F5",  @"F5",  nil, @"mic", 1.0, KBKeyStyleNormal),
            K(@"F6",  @"F6",  nil, @"moon", 1.0, KBKeyStyleNormal),
            K(@"F7",  @"F7",  nil, @"backward", 1.0, KBKeyStyleNormal),
            K(@"F8",  @"F8",  nil, @"playpause", 1.0, KBKeyStyleNormal),
            K(@"F9",  @"F9",  nil, @"forward", 1.0, KBKeyStyleNormal),
            K(@"F10", @"F10", nil, @"speaker.slash", 1.0, KBKeyStyleNormal),
            K(@"F11", @"F11", nil, @"speaker.wave.1", 1.0, KBKeyStyleNormal),
            K(@"F12", @"F12", nil, @"speaker.wave.3", 1.0, KBKeyStyleNormal),
        ];
    }
    return r;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)qwertyFullRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[KN(@"~"), KS(@"1",@"!"), KS(@"2",@"@"), KS(@"3",@"#"), KS(@"4",@"$"), KS(@"5",@"%"), KS(@"6",@"^"), KS(@"7",@"&"), KS(@"8",@"*"), KS(@"9",@"("), KS(@"0",@")"), KN(@"-"), KN(@"="), KU(@"⌫",1.6)],
            @[KU(@"⇥",1.35), KN(@"Q"), KN(@"W"), KN(@"E"), KN(@"R"), KN(@"T"), KN(@"Y"), KN(@"U"), KN(@"I"), KN(@"O"), KN(@"P"), KN(@"["), KN(@"]"), KN(@"\\")],
            @[KU(@"⇪",1.6), KN(@"A"), KN(@"S"), KN(@"D"), KN(@"F"), KN(@"G"), KN(@"H"), KN(@"J"), KN(@"K"), KN(@"L"), KN(@";"), KN(@"'"), K(@"↵",@"↵",nil,nil,1.8,KBKeyStyleReturn)],
            @[KU(@"⇧",2.0), KN(@"Z"), KN(@"X"), KN(@"C"), KN(@"V"), KN(@"B"), KN(@"N"), KN(@"M"), KN(@","), KN(@"."), KN(@"/"), KU(@"⇧",2.2)],
            @[K(@"地球",@"",nil,@"globe",1.0,KBKeyStyleUtil), KU(@"fn",1.0), K(@"control",@"⌃",@"control",nil,1.35,KBKeyStyleMod), K(@"option",@"⌥",@"option",nil,1.35,KBKeyStyleMod), K(@"command",@"⌘",@"command",nil,1.55,KBKeyStyleMod), KU(@"符号",1.0), K(@"空格",@"空格",nil,nil,3.5,KBKeyStyleSpace), KU(@"中/英",1.0), KU(@"←",1.0), KU(@"↑",1.0), KU(@"↓",1.0), KU(@"→",1.0)]
        ];
    }
    return rows;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)qwertySplitLeftRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[KS(@"1",@"!"), KS(@"2",@"@"), KS(@"3",@"#"), KS(@"4",@"$"), KS(@"5",@"%"), KN(@"-")],
            @[KU(@"⇥",1.0), KN(@"Q"), KN(@"W"), KN(@"E"), KN(@"R"), KN(@"T")],
            @[KU(@"⇪",1.0), KN(@"A"), KN(@"S"), KN(@"D"), KN(@"F"), KN(@"G")],
            @[KU(@"⇧",1.0), KN(@"Z"), KN(@"X"), KN(@"C"), KN(@"V"), KN(@"B")],
            @[K(@"地球",@"",nil,@"globe",1.0,KBKeyStyleUtil), K(@"control",@"⌃",nil,nil,1.0,KBKeyStyleMod), K(@"option",@"⌥",nil,nil,1.0,KBKeyStyleMod), K(@"command",@"⌘",nil,nil,1.0,KBKeyStyleMod), KU(@"符号",1.0), K(@"空格",@"空格",nil,nil,1.55,KBKeyStyleSpace)]
        ];
    }
    return rows;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)qwertySplitRightRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[KS(@"6",@"^"), KS(@"7",@"&"), KS(@"8",@"*"), KS(@"9",@"("), KS(@"0",@")"), KU(@"⌫",1.0)],
            @[KN(@"Y"), KN(@"U"), KN(@"I"), KN(@"O"), KN(@"P"), KN(@"[")],
            @[KN(@"H"), KN(@"J"), KN(@"K"), KN(@"L"), KN(@";"), K(@"↵",@"↵",nil,nil,1.4,KBKeyStyleReturn)],
            @[KN(@"N"), KN(@"M"), KN(@","), KN(@"."), KN(@"/"), KU(@"⇧",1.0)],
            @[K(@"空格",@"空格",nil,nil,1.5,KBKeyStyleSpace), KU(@"中/英",1.0), KU(@"←",1.0), KU(@"↑",1.0), KU(@"↓",1.0), KU(@"→",1.0)]
        ];
    }
    return rows;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)nineSplitLeftNumpadRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[KN(@"1"), KN(@"2"), KN(@"3")],
            @[KN(@"4"), KN(@"5"), KN(@"6")],
            @[KN(@"7"), KN(@"8"), KN(@"9")],
            @[KN(@"*"), KN(@"0"), KN(@"#")]
        ];
    }
    return rows;
}

+ (NSArray<KBKeyDef *> *)nineSplitLeftBottomRow {
    static NSArray *row;
    if (!row) {
        row = @[
            K(@"control",@"⌃",@"control",nil,1.0,KBKeyStyleMod),
            K(@"option",@"⌥",@"option",nil,1.0,KBKeyStyleMod),
            K(@"command",@"⌘",@"command",nil,1.2,KBKeyStyleMod)
        ];
    }
    return row;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)nineSplitRightRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[K(@"t1",@"分词",@"1",nil,1.16,KBKeyStyleNormal), K(@"t2",@"ABC",@"2",nil,1.16,KBKeyStyleNormal), K(@"t3",@"DEF",@"3",nil,1.16,KBKeyStyleNormal), KU(@"⌫",0.76)],
            @[K(@"t4",@"GHI",@"4",nil,1.16,KBKeyStyleNormal), K(@"t5",@"JKL",@"5",nil,1.16,KBKeyStyleNormal), K(@"t6",@"MNO",@"6",nil,1.16,KBKeyStyleNormal), KU(@"重输",0.76)],
            @[K(@"t7",@"PQRS",@"7",nil,1.16,KBKeyStyleNormal), K(@"t8",@"TUV",@"8",nil,1.16,KBKeyStyleNormal), K(@"t9",@"WXYZ",@"9",nil,1.16,KBKeyStyleNormal), K(@"0",@"0",nil,nil,0.76,KBKeyStyleNormal)],
            @[KU(@"符号",1.0), KU(@"123",1.0), K(@"空格",@"空格",nil,nil,1.7,KBKeyStyleSpace), K(@"↵",@"↵",nil,nil,1.0,KBKeyStyleReturn)],
            @[KU(@"中/英",1.0), KU(@"←",1.0), KU(@"↑",1.0), KU(@"↓",1.0), KU(@"→",1.0)]
        ];
    }
    return rows;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)nineFloatMainRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[K(@"t1",@"分词",@"1",nil,1.17,KBKeyStyleNormal), K(@"t2",@"ABC",@"2",nil,1.17,KBKeyStyleNormal), K(@"t3",@"DEF",@"3",nil,1.17,KBKeyStyleNormal), KU(@"⌫",0.74)],
            @[K(@"t4",@"GHI",@"4",nil,1.17,KBKeyStyleNormal), K(@"t5",@"JKL",@"5",nil,1.17,KBKeyStyleNormal), K(@"t6",@"MNO",@"6",nil,1.17,KBKeyStyleNormal), KU(@"重输",0.74)],
            @[K(@"t7",@"PQRS",@"7",nil,1.17,KBKeyStyleNormal), K(@"t8",@"TUV",@"8",nil,1.17,KBKeyStyleNormal), K(@"t9",@"WXYZ",@"9",nil,1.17,KBKeyStyleNormal), K(@"0",@"0",nil,nil,0.74,KBKeyStyleNormal)]
        ];
    }
    return rows;
}

+ (NSArray<KBKeyDef *> *)nineFloatBottomRow {
    static NSArray *row;
    if (!row) {
        row = @[
            KU(@"符号",1.0),
            KU(@"123",1.0),
            K(@"空格",@"空格",nil,nil,2.5,KBKeyStyleSpace),
            KU(@"中/英",1.0),
            K(@"↵",@"↵",nil,nil,1.2,KBKeyStyleReturn)
        ];
    }
    return row;
}

+ (NSArray<NSArray<KBKeyDef *> *> *)numpadLayerRows {
    static NSArray *rows;
    if (!rows) {
        rows = @[
            @[KN(@"1"), KN(@"2"), KN(@"3"), KN(@"+"), KU(@"⌫",1.0)],
            @[KN(@"4"), KN(@"5"), KN(@"6"), KN(@"-"), KN(@"×")],
            @[KN(@"7"), KN(@"8"), KN(@"9"), KN(@"÷"), KN(@"=")],
            @[KN(@"*"), KN(@"0"), KN(@"#"), KN(@"."), K(@"↵",@"↵",nil,nil,1.0,KBKeyStyleReturn)]
        ];
    }
    return rows;
}

+ (NSDictionary<NSString *, NSArray<NSString *> *> *)t9LongMap {
    static NSDictionary *m;
    if (!m) {
        m = @{
            @"t1": @[@"1",@"@",@".",@"/",@"_",@"-",@"："],
            @"t2": @[@"2",@"a",@"b",@"c",@"A",@"B",@"C"],
            @"t3": @[@"3",@"d",@"e",@"f",@"D",@"E",@"F"],
            @"t4": @[@"4",@"g",@"h",@"i",@"G",@"H",@"I"],
            @"t5": @[@"5",@"j",@"k",@"l",@"J",@"K",@"L"],
            @"t6": @[@"6",@"m",@"n",@"o",@"M",@"N",@"O"],
            @"t7": @[@"7",@"p",@"q",@"r",@"s",@"P",@"Q",@"R",@"S"],
            @"t8": @[@"8",@"t",@"u",@"v",@"T",@"U",@"V"],
            @"t9": @[@"9",@"w",@"x",@"y",@"z",@"W",@"X",@"Y",@"Z"]
        };
    }
    return m;
}

+ (NSArray<NSString *> *)railPunctuations {
    return @[@"，",@"。",@"？",@"！",@"、",@"：",@"；",@"“”",@"（）",@"…",@"～",@"—",@"《》",@"【】",@"·"];
}

+ (NSSet<NSString *> *)pairedSymbols {
    static NSSet *s;
    if (!s) s = [NSSet setWithArray:@[@"（）",@"“”",@"‘’",@"《》",@"【】",@"〈〉",@"「」",@"『』",@"〔〕",@"〖〗",@"()",@"[]",@"{}",@"<>",@"\"\"",@"''"]];
    return s;
}

+ (NSArray<NSDictionary *> *)kaomojiCategories {
    static NSArray *cats;
    if (!cats) {
        NSArray *c1 = @[@"(｡･ω･｡)",@"(≧▽≦)",@"(oﾟvﾟ)ノ",@"ヾ(≧▽≦*)o",@"(*^▽^*)",@"(๑•̀ㅂ•́)و✧",@"ヽ(✿ﾟ▽ﾟ)ノ",@"(●'◡'●)",@"٩(◕‿◕｡)۶",@"(✧ω✧)",@"(￣▽￣)~*",@"♪(´▽｀)"];
        NSArray *c2 = @[@"(｡•ᴗ•｡)",@"(つ✧ω✧)つ",@"(づ｡◕‿‿◕｡)づ",@"(⁄ ⁄•⁄ω⁄•⁄ ⁄)",@"(´,,•ω•,,)♡",@"(๑˃̵ᴗ˂̵)و",@"(=^･ω･^=)",@"(・ω・)",@"(｡♥‿♥｡)",@"(*/ω＼*)"];
        NSArray *c3 = @[@"╮(╯▽╰)╭",@"¯\\_(ツ)_/¯",@"(ー_ー)!!",@"(-_-;)",@"(；一_一)",@"(╯°□°）╯︵ ┻━┻",@"┬─┬ノ( º _ ºノ)",@"(´-﹏-`；)",@"(눈_눈)",@"orz"];
        NSArray *c4 = @[@"(⊙_⊙)?",@"(°ロ°)!",@"(・_・;)?",@"Σ(°△°|||)",@"(ﾟДﾟ≡ﾟдﾟ)!?",@"(´･_･`)?",@"(o_O)",@"∑(ﾟДﾟ)"];
        NSArray *c5 = @[@"(╥﹏╥)",@"(T_T)",@"(っ °Д °;)っ",@"(´；ω；`)",@"(>_<)",@"(｡•́︿•̀｡)",@"QAQ",@"qwq"];
        NSMutableArray *all = [NSMutableArray new];
        [all addObjectsFromArray:c1]; [all addObjectsFromArray:c2]; [all addObjectsFromArray:c3]; [all addObjectsFromArray:c4]; [all addObjectsFromArray:c5];
        cats = @[
            @{@"id":@"全部",@"items":all},
            @{@"id":@"开心",@"items":c1},
            @{@"id":@"卖萌",@"items":c2},
            @{@"id":@"无奈",@"items":c3},
            @{@"id":@"疑惑",@"items":c4},
            @{@"id":@"委屈",@"items":c5},
        ];
    }
    return cats;
}

+ (NSArray<NSString *> *)emojiList {
    static NSArray *e;
    if (!e) {
        e = @[@"😂",@"🤣",@"😊",@"😍",@"🥰",@"😘",@"😎",@"🤔",@"🤨",@"😐",@"🙄",@"😏",@"😣",@"😮",@"🤐",@"😴",@"😪",@"😌",@"😛",@"😜",@"🤪",@"😭",@"😤",@"😡",@"🤯",@"😳",@"🥺",@"🥹",@"😱",@"😨",@"😰",@"😓",@"🤗",@"🤭",@"🤫",@"😶",@"🫠",@"🫡",@"👍",@"👎",@"👌",@"✌️",@"🤞",@"🙏",@"👏",@"💪",@"🤝",@"👋",@"❤️",@"🧡",@"💛",@"💚",@"💙",@"💜",@"🖤",@"🤍",@"💔",@"🔥",@"✨",@"⭐",@"🎉",@"💯",@"✅",@"❌",@"⚠️",@"💡",@"📌",@"🎵"];
    }
    return e;
}

+ (NSArray<NSString *> *)cnSymbols {
    return @[
        @"，",@"。",@"？",@"！",@"、",@"；",@"：",@"“”",@"（）",@"《》",@"【】",@"「」",@"『』",@"‘’",@"〈〉",@"〔〕",@"〖〗",
        @"……",@"——",@"…",@"—",@"～",@"·",@"￥",@"％",@"＃",@"＠",@"※",@"§",@"№",
        @"①",@"②",@"③",@"④",@"⑤",@"⑥",@"⑦",@"⑧",@"⑨",@"⑩"
    ];
}

+ (NSArray<NSString *> *)enSymbols {
    return @[
        @".",@",",@"?",@"!",@":",@";",@"'",@"\"",@"\"\"",@"''",@"@",@"#",@"$",@"%",
        @"()",@"[]",@"{}",@"<>",@"_",@"-",@"+",@"=",@"/",@"\\",@"|",@"~",@"`",@"^",@"&",@"*",
        @"...",@"--",@"->",@"=>",@"!=",@"==",@"<=",@">=",@"&&",@"||",@"::",@"//",
        @"©",@"®",@"™",@"€",@"£",@"¥"
    ];
}

+ (NSArray<NSString *> *)mathSymbols {
    return @[
        @"±",@"×",@"÷",@"≠",@"≈",@"≡",@"≤",@"≥",@"∞",@"√",@"²",@"³",@"½",@"⅓",@"¼",@"¾",
        @"∑",@"∫",@"∂",@"∆",@"π",@"α",@"β",@"γ",@"θ",@"λ",@"μ",@"σ",@"ω",@"Ω",
        @"∈",@"∉",@"⊂",@"∪",@"∩",@"∅",@"∠",@"⊥",@"∥",@"∴",@"∵",
        @"℃",@"℉",@"°",@"‰",@"㎡",@"㎥",
        @"←",@"↑",@"→",@"↓",@"↖",@"↗",@"↘",@"↙",@"↔",@"↕",@"⇒",@"⇔",
        @"✓",@"✗",@"✔",@"✘",@"☑",@"☐",@"★",@"☆",@"●",@"○",@"◆",@"◇",@"■",@"□",@"▲",@"△",@"•",@"♡",@"♥",@"♪",@"♫"
    ];
}

+ (NSSet<NSString *> *)modifierKeys {
    static NSSet *m;
    if (!m) m = [NSSet setWithArray:@[@"command",@"control",@"option",@"⇧",@"fn",@"⇪"]];
    return m;
}

@end
