#import <sqlite3.h>
#import "RimeBridge.h"
#import "rime_api.h"

// Complete table of valid Mandarin pinyin syllables (410+) for T9 prefix fallback.
static const char *const kAllPinyin[] = {
    "a","ai","an","ang","ao","ba","bai","ban","bang","bao","bei","ben","beng","bi","bian","biao","bie","bin","bing","bo","bu",
    "ca","cai","can","cang","cao","ce","cen","ceng","cha","chai","chan","chang","chao","che","chen","cheng","chi","chong","chou","chu","chua","chuai","chuan","chuang","chui","chun","chuo","ci","cong","cou","cu","cuan","cui","cun","cuo",
    "da","dai","dan","dang","dao","de","dei","den","deng","di","dia","dian","diao","die","ding","diu","dong","dou","du","duan","dui","dun","duo",
    "e","ei","en","eng","er",
    "fa","fan","fang","fei","fen","feng","fo","fou","fu",
    "ga","gai","gan","gang","gao","ge","gei","gen","geng","gong","gou","gu","gua","guai","guan","guang","gui","gun","guo",
    "ha","hai","han","hang","hao","he","hei","hen","heng","hong","hou","hu","hua","huai","huan","huang","hui","hun","huo",
    "ji","jia","jian","jiang","jiao","jie","jin","jing","jiong","jiu","ju","juan","jue","jun",
    "ka","kai","kan","kang","kao","ke","kei","ken","keng","kong","kou","ku","kua","kuai","kuan","kuang","kui","kun","kuo",
    "la","lai","lan","lang","lao","le","lei","leng","li","lia","lian","liang","liao","lie","lin","ling","liu","lo","long","lou","lu","luan","lue","lun","luo","lv",
    "ma","mai","man","mang","mao","me","mei","men","meng","mi","mian","miao","mie","min","ming","miu","mo","mou","mu",
    "na","nai","nan","nang","nao","ne","nei","nen","neng","ni","nian","niang","niao","nie","nin","ning","niu","nong","nou","nu","nuan","nue","nun","nuo","nv",
    "o","ou",
    "pa","pai","pan","pang","pao","pei","pen","peng","pi","pian","piao","pie","pin","ping","po","pou","pu",
    "qi","qia","qian","qiang","qiao","qie","qin","qing","qiong","qiu","qu","quan","que","qun",
    "ran","rang","rao","re","ren","reng","ri","rong","rou","ru","rua","ruan","rui","run","ruo",
    "sa","sai","san","sang","sao","se","sen","seng","sha","shai","shan","shang","shao","she","shei","shen","sheng","shi","shou","shu","shua","shuai","shuan","shuang","shui","shun","shuo","si","song","sou","su","suan","sui","sun","suo",
    "ta","tai","tan","tang","tao","te","tei","teng","ti","tian","tiao","tie","ting","tong","tou","tu","tuan","tui","tun","tuo",
    "wa","wai","wan","wang","wei","wen","weng","wo","wu",
    "xi","xia","xian","xiang","xiao","xie","xin","xing","xiong","xiu","xu","xuan","xue","xun",
    "ya","yan","yang","yao","ye","yi","yin","ying","yo","yong","you","yu","yuan","yue","yun",
    "za","zai","zan","zang","zao","ze","zei","zen","zeng","zha","zhai","zhan","zhang","zhao","zhe","zhei","zhen","zheng","zhi","zhong","zhou","zhu","zhua","zhuai","zhuan","zhuang","zhui","zhun","zhuo","zi","zong","zou","zu","zuan","zui","zun","zuo"
};

static char charToT9(char c) {
    if (c >= 'A' && c <= 'Z') c = (char)(c - 'A' + 'a');
    if (c >= 'a' && c <= 'c') return '2';
    if (c >= 'd' && c <= 'f') return '3';
    if (c >= 'g' && c <= 'i') return '4';
    if (c >= 'j' && c <= 'l') return '5';
    if (c >= 'm' && c <= 'o') return '6';
    if (c >= 'p' && c <= 's') return '7';
    if (c >= 't' && c <= 'v') return '8';
    if (c >= 'w' && c <= 'z') return '9';
    return 0;
}

static NSString *pinyinToT9(NSString *py) {
    NSMutableString *out = [NSMutableString stringWithCapacity:py.length];
    const char *s = py.UTF8String;
    if (!s) return @"";
    for (; *s; s++) {
        char d = charToT9(*s);
        if (d) [out appendFormat:@"%c", d];
    }
    return out;
}

static NSString *digitsOnly(NSString *s) {
    NSMutableString *out = [NSMutableString stringWithCapacity:s.length];
    const char *p = s.UTF8String;
    if (!p) return @"";
    for (; *p; p++) {
        if (*p >= '2' && *p <= '9') [out appendFormat:@"%c", *p];
    }
    return out;
}

// Track locked segments when user locks a syllable after partially selecting candidates.
@interface LockedChunk : NSObject
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSString *rawInput;
@end
@implementation LockedChunk
@end

@implementation RimeBridge {
    RimeApi *_api;
    RimeSessionId _sid;
    NSArray *_offline;
    NSString *_offlinePrefix;
    NSString *_sharedDir;
    NSString *_userDir;
    NSMutableArray<LockedChunk *> *_chunks;
    NSArray<NSArray<NSString *> *> *_t9Syllables; // @[ @[py, t9], ... ]
}

- (instancetype)initWithSharedDir:(NSString *)sharedDir userDir:(NSString *)userDir {
    self = [super init];
    if (!self) return nil;
    _sharedDir = [sharedDir copy];
    _userDir = [userDir copy];
    _chunks = [NSMutableArray new];

    // Precompute T9 mapping for all valid Mandarin syllables.
    size_t count = sizeof(kAllPinyin) / sizeof(kAllPinyin[0]);
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:count];
    for (size_t i = 0; i < count; i++) {
        NSString *py = [NSString stringWithUTF8String:kAllPinyin[i]];
        [arr addObject:@[py, pinyinToT9(py)]];
    }
    _t9Syllables = arr;

    [NSFileManager.defaultManager createDirectoryAtPath:_userDir
                            withIntermediateDirectories:YES
                                             attributes:nil
                                                  error:nil];
    [self ensureUserConfigs];
    // Copy prebuilt binary prism/table before initialize if user build dir doesn't have them yet for instant startup.
    [self seedPrebuiltArtifactsIfNeeded];

    _api = rime_get_api();
    if (!_api) return self;

    RIME_STRUCT(RimeTraits, traits);
    traits.shared_data_dir = _sharedDir.UTF8String;
    traits.user_data_dir = _userDir.UTF8String;
    traits.distribution_name = "NotAKeyboard";
    traits.distribution_code_name = "NotAKeyboard";
    traits.distribution_version = "0.2";
    traits.app_name = "rime.notakeyboard";
    traits.min_log_level = 3; // fatal only

    _api->setup(&traits);
    _api->initialize(&traits);
    _sid = _api->create_session();
    if (_sid) {
        _api->select_schema(_sid, "t9");
        _ready = YES;
    }
    return self;
}

- (void)ensureUserConfigs {
    NSString *phrasePath = [self userPhrasePath];
    if (![NSFileManager.defaultManager fileExistsAtPath:phrasePath]) {
        NSString *tpl = @"# NotAKeyboard Rime 九宫格自定义短语（T9 数字编码）\n"
                         "# 格式：词语<Tab>九键数字编码<Tab>权重（可选）\n"
                         "# 修改保存后在菜单栏或设置点击「重载词库」立即生效。\n"
                         "# 示例：\n"
                         "# 一加平板\t945427464226\t100\n"
                         "# 妙控键盘\t642656645426726\t100\n";
        [tpl writeToFile:phrasePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

- (void)seedPrebuiltArtifactsIfNeeded {
    NSString *srcBuild = [_sharedDir stringByAppendingPathComponent:@"build"];
    NSString *dstBuild = [_userDir stringByAppendingPathComponent:@"build"];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm fileExistsAtPath:srcBuild]) return;
    [fm createDirectoryAtPath:dstBuild withIntermediateDirectories:YES attributes:nil error:nil];

    NSString *marker = [dstBuild stringByAppendingPathComponent:@"melt_eng.table.bin"];
    NSArray<NSString *> *files = [fm contentsOfDirectoryAtPath:srcBuild error:nil];
    if (![fm fileExistsAtPath:marker]) {
        for (NSString *name in files) {
            NSString *src = [srcBuild stringByAppendingPathComponent:name];
            NSString *dst = [dstBuild stringByAppendingPathComponent:name];
            [fm removeItemAtPath:dst error:nil];
            if ([name isEqual:@"rime_ice.table.bin"] || [name isEqual:@"melt_eng.table.bin"]) {
                [fm createSymbolicLinkAtPath:dst withDestinationPath:src error:nil];
            } else {
                [fm copyItemAtPath:src toPath:dst error:nil];
            }
        }
    } else {
        // Reclaim duplicate table.bin if previously copied and unchanged in size.
        for (NSString *tblName in @[@"rime_ice.table.bin", @"melt_eng.table.bin"]) {
            NSString *srcTbl = [srcBuild stringByAppendingPathComponent:tblName];
            NSString *dstTbl = [dstBuild stringByAppendingPathComponent:tblName];
            NSDictionary *da = [fm attributesOfItemAtPath:dstTbl error:nil];
            NSDictionary *sa = [fm attributesOfItemAtPath:srcTbl error:nil];
            if (da && sa && ![da[NSFileType] isEqual:NSFileTypeSymbolicLink] && [da[NSFileSize] isEqual:sa[NSFileSize]]) {
                [fm removeItemAtPath:dstTbl error:nil];
                [fm createSymbolicLinkAtPath:dstTbl withDestinationPath:srcTbl error:nil];
            }
        }
        // Keep compiled t9 schema/prism in sync when bundled config updates.
        for (NSString *syncName in @[@"t9.schema.yaml", @"t9.prism.bin"]) {
            NSString *srcF = [srcBuild stringByAppendingPathComponent:syncName];
            NSString *dstF = [dstBuild stringByAppendingPathComponent:syncName];
            NSDictionary *sa = [fm attributesOfItemAtPath:srcF error:nil];
            NSDictionary *da = [fm attributesOfItemAtPath:dstF error:nil];
            if (sa && (!da || [sa[NSFileModificationDate] compare:da[NSFileModificationDate]] == NSOrderedDescending)) {
                [fm removeItemAtPath:dstF error:nil];
                [fm copyItemAtPath:srcF toPath:dstF error:nil];
            }
        }
    }
    // Auto-enable optional Wanxiang N-gram language model if user placed wanxiang-lts-zh-hans.gram
    // in userDir (or sharedDir), and cleanly disable it if absent so baseline speed/accuracy stay intact.
    NSString *gramName = @"wanxiang-lts-zh-hans.gram";
    BOOL hasGram = [fm fileExistsAtPath:[_userDir stringByAppendingPathComponent:gramName]] ||
                   [fm fileExistsAtPath:[_sharedDir stringByAppendingPathComponent:gramName]];
    NSString *srcSchema = [srcBuild stringByAppendingPathComponent:@"t9.schema.yaml"];
    NSString *dstSchema = [dstBuild stringByAppendingPathComponent:@"t9.schema.yaml"];
    NSString *cur = [NSString stringWithContentsOfFile:dstSchema encoding:NSUTF8StringEncoding error:nil];
    BOOL enabledNow = [cur containsString:@"wanxiang-lts-zh-hans"];
    if (hasGram && !enabledNow) {
        NSString *base = [NSString stringWithContentsOfFile:srcSchema encoding:NSUTF8StringEncoding error:nil] ?: cur;
        if (base.length) {
            NSString *gramBlock = @"grammar:\n"
                                   "  language: wanxiang-lts-zh-hans\n"
                                   "  collocation_max_length: 5\n"
                                   "  collocation_min_length: 2\n"
                                   "  collocation_penalty: -22\n"
                                   "  non_collocation_penalty: -22\n"
                                   "  weak_collocation_penalty: -32\n"
                                   "  rear_penalty: -26\n"
                                   "translator:\n"
                                   "  contextual_suggestions: true\n"
                                   "  max_homophones: 7\n"
                                   "  max_homographs: 7\n";
            NSRange tr = [base rangeOfString:@"\ntranslator:\n"];
            if (tr.location != NSNotFound) {
                NSString *patched = [base stringByReplacingCharactersInRange:tr withString:[@"\n" stringByAppendingString:gramBlock]];
                [patched writeToFile:dstSchema atomically:YES encoding:NSUTF8StringEncoding error:nil];
            }
        }
    } else if (!hasGram && enabledNow && [fm fileExistsAtPath:srcSchema]) {
        [fm removeItemAtPath:dstSchema error:nil];
        [fm copyItemAtPath:srcSchema toPath:dstSchema error:nil];
    }
}

- (NSString *)userPhrasePath {
    return [_userDir stringByAppendingPathComponent:@"custom_phrase_t9.txt"];
}

- (void)redeploy {
    @synchronized(self) {
        if (!_api) return;
        [_chunks removeAllObjects];
        if (_sid) {
            _api->destroy_session(_sid);
            _sid = 0;
        }
        _api->finalize();
        [self ensureUserConfigs];
        [self seedPrebuiltArtifactsIfNeeded];
        RIME_STRUCT(RimeTraits, traits);
        traits.shared_data_dir = _sharedDir.UTF8String;
        traits.user_data_dir = _userDir.UTF8String;
        traits.distribution_name = "NotAKeyboard";
        traits.distribution_code_name = "NotAKeyboard";
        traits.distribution_version = "0.2";
        traits.app_name = "rime.notakeyboard";
        traits.min_log_level = 3;
        _api->initialize(&traits);
        _sid = _api->create_session();
        if (_sid) {
            _api->select_schema(_sid, "t9");
            _ready = YES;
        }
    }
}

- (void)shutdown {
    @synchronized(self) {
        if (!_api) return;
        if (_sid) {
            _api->destroy_session(_sid);
            _sid = 0;
        }
        _api->finalize();
        _ready = NO;
    }
}

- (BOOL)composing {
    if (!_ready || !_sid) return NO;
    if (_chunks.count > 0) return YES;
    const char *raw = _api->get_input(_sid);
    return raw && raw[0] != '\0';
}

- (NSString *)joinedChunkPrefix {
    if (!_chunks.count) return @"";
    NSMutableString *s = [NSMutableString new];
    for (LockedChunk *c in _chunks) [s appendString:c.text];
    return s;
}

- (void)feedRawString:(NSString *)str {
    const char *p = str.UTF8String;
    if (!p) return;
    for (; *p; p++) {
        _api->process_key(_sid, (int)(unsigned char)*p, 0);
    }
}

- (NSDictionary *)snapshotWithCommit:(nullable NSString *)commitText {
    return [self snapshotWithCommit:commitText limit:28 keepPage:NO];
}

- (NSDictionary *)snapshotWithCommit:(nullable NSString *)commitText limit:(int)maxCands keepPage:(BOOL)keepPage {
    if (!_ready || !_sid) {
        return @{@"active": @NO, @"prefix": @"", @"pending": @"", @"syllables": @[], @"candidates": @[], @"hasMore": @NO, @"commit": commitText ?: @""};
    }

    NSString *fullCommit = @"";
    if (commitText.length > 0) {
        NSString *pref = [self joinedChunkPrefix];
        [_chunks removeAllObjects];
        fullCommit = [pref stringByAppendingString:commitText];
    }

    RIME_STRUCT(RimeContext, ctx);
    BOOL hasCtx = _api->get_context(_sid, &ctx);
    const char *rawCStr = _api->get_input(_sid);
    NSString *raw = rawCStr ? [NSString stringWithUTF8String:rawCStr] : @"";

    NSString *chunkPrefix = [self joinedChunkPrefix];
    NSString *rimePrefix = @"";
    NSString *pendingRaw = @"";
    if (hasCtx && ctx.composition.preedit) {
        NSString *preedit = [NSString stringWithUTF8String:ctx.composition.preedit];
        NSData *utf8 = [preedit dataUsingEncoding:NSUTF8StringEncoding];
        NSInteger selStart = MAX(0, MIN((NSInteger)utf8.length, ctx.composition.sel_start));
        if (selStart > 0) {
            NSData *head = [utf8 subdataWithRange:NSMakeRange(0, selStart)];
            NSData *tail = [utf8 subdataWithRange:NSMakeRange(selStart, utf8.length - selStart)];
            rimePrefix = [[NSString alloc] initWithData:head encoding:NSUTF8StringEncoding] ?: @"";
            pendingRaw = [[NSString alloc] initWithData:tail encoding:NSUTF8StringEncoding] ?: @"";
        } else {
            pendingRaw = preedit;
        }
    }

    // Determine how many leading alphabetic syllables in pendingRaw are already locked (e.g. "lai'94 98" -> 1 locked, digitTail="9498").
    NSUInteger lockedAlphaCount = 0;
    NSString *digitTail = @"";
    {
        NSArray<NSString *> *segs = [pendingRaw componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"' "]];
        NSMutableString *rest = [NSMutableString new];
        BOOL sawDigit = NO;
        for (NSString *seg in segs) {
            if (seg.length == 0) continue;
            BOOL hasDigit = NO;
            for (NSUInteger k = 0; k < seg.length; k++) {
                unichar ch = [seg characterAtIndex:k];
                if (ch >= '2' && ch <= '9') { hasDigit = YES; break; }
            }
            if (!sawDigit && !hasDigit) {
                lockedAlphaCount++;
            } else {
                sawDigit = YES;
                [rest appendString:digitsOnly(seg)];
            }
        }
        digitTail = rest;
    }

    NSMutableArray *cands = [NSMutableArray arrayWithCapacity:(NSUInteger)maxCands];
    NSMutableArray<NSString *> *syllables = [NSMutableArray arrayWithCapacity:16];
    NSMutableSet<NSString *> *seenSyl = [NSMutableSet set];
    BOOL hasMore = NO;

    // Gather up to maxCands candidates (default 28; expands to 80 on demand).
    RimeCandidateListIterator it;
    if (_api->candidate_list_begin(_sid, &it)) {
        int n = 0;
        while (_api->candidate_list_next(&it)) {
            if (n >= maxCands) { hasMore = YES; break; }
            NSString *t = it.candidate.text ? [NSString stringWithUTF8String:it.candidate.text] : @"";
            NSString *c = it.candidate.comment ? [NSString stringWithUTF8String:it.candidate.comment] : @"";
            if (t.length > 0) {
                [cands addObject:@{@"t": t, @"c": c}];
                if (c.length > 0 && digitTail.length > 0) {
                    NSArray<NSString *> *rawParts = [c componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                    NSMutableArray<NSString *> *parts = [NSMutableArray new];
                    for (NSString *p in rawParts) if (p.length > 0) [parts addObject:p];
                    if (lockedAlphaCount < parts.count) {
                        NSString *clean = [parts[lockedAlphaCount] lowercaseString];
                        BOOL allAlpha = YES;
                        for (NSUInteger k = 0; k < clean.length; k++) {
                            unichar ch = [clean characterAtIndex:k];
                            if (ch < 'a' || ch > 'z') { allAlpha = NO; break; }
                        }
                        if (allAlpha && ![seenSyl containsObject:clean]) {
                            NSString *t9 = pinyinToT9(clean);
                            if (t9.length > 0 && t9.length <= digitTail.length && [digitTail hasPrefix:t9]) {
                                [seenSyl addObject:clean];
                                [syllables addObject:clean];
                            }
                        }
                    }
                }
                n++;
            }
        }
        _api->candidate_list_end(&it);
    }

    // Supplement with full Mandarin pinyin table matching digitTail prefix so no valid syllable is ever missing.
    if (digitTail.length > 0) {
        NSMutableArray<NSString *> *extra = [NSMutableArray new];
        for (NSArray<NSString *> *pair in _t9Syllables) {
            NSString *py = pair[0];
            NSString *t9 = pair[1];
            if (t9.length <= digitTail.length && [digitTail hasPrefix:t9]) {
                if (![seenSyl containsObject:py]) {
                    [seenSyl addObject:py];
                    [extra addObject:py];
                }
            }
        }
        [extra sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
            if (a.length != b.length) return b.length > a.length ? NSOrderedDescending : NSOrderedAscending;
            return [a compare:b];
        }];
        [syllables addObjectsFromArray:extra];
    }

    // Preserve engine indices for ordinary candidates. Only replace an empty/non-Chinese page.
    _offline=nil; _offlinePrefix=nil;
    if (!cands.count && hasCtx && ctx.menu.page_no==0) {
        for(int j=0;j<ctx.menu.num_candidates;j++){
            RimeCandidate c=ctx.menu.candidates[j];
            if(c.text) [cands addObject:@{@"t":@(c.text),@"c":c.comment?@(c.comment):@""}];
        }
    }
    BOOL chinese=NO;
    for(NSDictionary *v in cands) if([v[@"t"] rangeOfString:@"[一-鿿]" options:NSRegularExpressionSearch].location!=NSNotFound){chinese=YES;break;}
    NSMutableString *pendingDigits=[NSMutableString string];
    if(raw.length){
        NSString *input=rimePrefix.length?pendingRaw:raw;
        for(NSUInteger j=0;j<input.length;j++){
            unichar ch=[input characterAtIndex:j];
            char code=(ch>='2'&&ch<='9')?(char)ch:(ch<128?charToT9((char)ch):0);
            if(code)[pendingDigits appendFormat:@"%c",code];
        }
        NSString *digits=pendingDigits;
        NSString *comment=cands.count?cands[0][@"c"]:@"";
        BOOL partial=comment.length && pinyinToT9(comment).length<digits.length;
        // Skip expensive SQLite fallback completely when Rime already produced a full Chinese match.
        if(!chinese || (pendingRaw.length>=5 && (partial || !comment.length))){
            NSString *locked=[input componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"23456789"]].firstObject;
            locked=[locked stringByReplacingOccurrencesOfString:@"'" withString:@" "];
            locked=[locked stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            sqlite3 *db=NULL; sqlite3_stmt *q=NULL;
            NSString *path=[NSBundle.mainBundle pathForResource:@"words" ofType:@"db"];
            if(path && sqlite3_open_v2(path.fileSystemRepresentation,&db,SQLITE_OPEN_READONLY,NULL)==SQLITE_OK &&
               sqlite3_prepare_v2(db,"SELECT entries FROM words WHERE digits=?",-1,&q,NULL)==SQLITE_OK){
                NSMutableArray *choices=[NSMutableArray array];
                NSMutableSet *seen=[NSMutableSet set];
                for(NSUInteger length=MIN(digits.length,48);length>0 && choices.count<80;length--){
                    sqlite3_reset(q);
                    NSString *key=[digits substringToIndex:length];
                    sqlite3_bind_text(q,1,key.UTF8String,-1,SQLITE_TRANSIENT);
                    if(sqlite3_step(q)==SQLITE_ROW){
                        NSData *data=[NSData dataWithBytes:sqlite3_column_blob(q,0) length:sqlite3_column_bytes(q,0)];
                        NSArray *rows=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];

                        for(NSArray *row in rows){
                            if(locked.length && ![row[1] hasPrefix:locked])continue;
                            if(length<digits.length && ![pinyinToT9(row[1]) isEqual:key]) continue;
                            if([seen containsObject:row[0]])continue;
                            [seen addObject:row[0]];
                            [choices addObject:@{@"t":row[0],@"c":row[1],@"tail":[digits substringFromIndex:length]}];
                            if(choices.count>=80)break;
                        }
                        if(length==digits.length && choices.count)break;
                    }
                }
                // Pass 2: if Rime had no Chinese candidates and strict full-pinyin prefix matched nothing
                // (e.g. mistyped/double-tapped leading key or 4+ key jianpin), allow words.db prefix entries
                // down to single-key so the candidate bar never goes blank.
                if(!chinese && !choices.count && digits.length){
                    for(NSUInteger length=MIN(digits.length,48);length>0 && choices.count<40;length--){
                        sqlite3_reset(q);
                        NSString *key=[digits substringToIndex:length];
                        sqlite3_bind_text(q,1,key.UTF8String,-1,SQLITE_TRANSIENT);
                        if(sqlite3_step(q)==SQLITE_ROW){
                            NSData *data=[NSData dataWithBytes:sqlite3_column_blob(q,0) length:sqlite3_column_bytes(q,0)];
                            NSArray *rows=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                            for(NSArray *row in rows){
                                if(locked.length && ![row[1] hasPrefix:locked])continue;
                                if([seen containsObject:row[0]])continue;
                                [seen addObject:row[0]];
                                [choices addObject:@{@"t":row[0],@"c":row[1],@"tail":[digits substringFromIndex:length]}];
                                if(choices.count>=40)break;
                            }
                        }
                    }
                }
                // Join two complete entries when a longer phrase has no dictionary row.
                if(choices.count && [choices[0][@"tail"] length] && digits.length<=48){
                    NSMutableArray *joined=[NSMutableArray array];
                    NSString *previous=nil;
                    NSArray *ends=nil;
                    for(NSDictionary *start in choices){
                        NSString *tail=start[@"tail"];
                        if(![tail isEqual:previous]){
                            previous=tail; ends=nil;
                            sqlite3_reset(q);
                            sqlite3_bind_text(q,1,tail.UTF8String,-1,SQLITE_TRANSIENT);
                            if(sqlite3_step(q)==SQLITE_ROW){
                                NSData *data=[NSData dataWithBytes:sqlite3_column_blob(q,0) length:sqlite3_column_bytes(q,0)];
                                ends=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                            }
                        }
                        for(NSArray *end in ends){
                            if(![pinyinToT9(end[1]) isEqual:tail])continue;
                            NSString *word=[start[@"t"] stringByAppendingString:end[0]];
                            if([seen containsObject:word])continue;
                            [seen addObject:word];
                            [joined addObject:@{@"t":word,@"c":[NSString stringWithFormat:@"%@ %@",start[@"c"],end[1]],@"tail":@""}];
                            break;
                        }
                        if(joined.count>=6)break;
                    }
                    [joined addObjectsFromArray:choices];choices=joined;
                }
                // Keep Rime learning and ordering unless its page covers only a prefix.
                BOOL complete=choices.count && ![choices[0][@"tail"] length];
                if(choices.count && (!chinese || (complete && (partial || (!comment.length && [choices[0][@"t"] length]>[cands[0][@"t"] length]))))){
                    if(!chinese && cands.count){
                        NSUInteger insertAt=MIN(choices.count,(NSUInteger)4);
                        for(NSDictionary *v in cands){
                            NSString *t=v[@"t"];
                            if(t.length && ![seen containsObject:t]){
                                [seen addObject:t];
                                [choices insertObject:@{@"t":t,@"c":v[@"c"]?:@"",@"tail":@""} atIndex:insertAt++];
                            }
                        }
                    }
                    _offline=choices; _offlinePrefix=[chunkPrefix stringByAppendingString:rimePrefix];
                    cands=choices; hasMore=NO;
                }
            }
            if(q)sqlite3_finalize(q);
            if(db)sqlite3_close(db);
        }
    }
    // Build human-readable pending pinyin display (prefer first candidate's comment, fallback to pendingRaw).
    NSString *pendingSource = pendingRaw.length ? pendingRaw : (rimePrefix.length ? @"" : raw);
    NSString *displayPending = pendingSource;
    if (cands.count > 0) {
        NSString *firstComment = cands[0][@"c"];
        if (firstComment.length > 0) {
            displayPending = [firstComment stringByReplacingOccurrencesOfString:@" " withString:@"’"];
        }
    }

    NSString *totalPrefix = [chunkPrefix stringByAppendingString:rimePrefix];
    if([displayPending rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location!=NSNotFound)
        displayPending=syllables.firstObject?:@"";
    // Never lose the remainder of a partially matched input in the preedit (including after delimiter `'` or offline prefix).
    NSString *offlineTail = (_offline.count > 0) ? _offline[0][@"tail"] : nil;
    NSString *unmatchedTail = nil;
    if (offlineTail.length > 0) {
        unmatchedTail = offlineTail;
    } else if (pendingDigits.length > 0) {
        NSString *used = pinyinToT9(displayPending);
        if (used.length < pendingDigits.length && [pendingDigits hasPrefix:used]) {
            unmatchedTail = [pendingDigits substringFromIndex:used.length];
        }
    }
    if (unmatchedTail.length > 0) {
        NSMutableString *suffix = [NSMutableString string];
        NSString *tail = unmatchedTail;
        while (tail.length) {
            NSString *best = nil;
            for (NSArray *pair in _t9Syllables) {
                NSString *code = pair[1];
                if (code.length && [tail hasPrefix:code] && code.length > pinyinToT9(best ?: @"").length) best = pair[0];
            }
            if (!best) {
                if (displayPending.length > 0 || suffix.length > 0) [suffix appendFormat:@"’%@", tail];
                else [suffix appendString:tail];
                break;
            }
            if (displayPending.length > 0 || suffix.length > 0) [suffix appendFormat:@"’%@", best];
            else [suffix appendString:best];
            tail = [tail substringFromIndex:pinyinToT9(best).length];
        }
        displayPending = [displayPending stringByAppendingString:suffix];
    }
    if (!displayPending.length && (pendingSource.length || raw.length)) {
        displayPending = pendingSource.length ? pendingSource : raw;
    }
    BOOL active = (raw.length > 0 || chunkPrefix.length > 0);

    if (hasCtx) _api->free_context(&ctx);

    return @{
        @"commit": fullCommit,
        @"active": @(active),
        @"prefix": totalPrefix,
        @"pending": displayPending ?: @"",
        @"raw": raw ?: @"",
        @"syllables": syllables,
        @"candidates": cands,
        @"hasMore": @(hasMore),
        @"keepPage": @(keepPage)
    };
}

- (nullable NSString *)consumeCommit {
    RIME_STRUCT(RimeCommit, commit);
    NSString *text = nil;
    if (_api->get_commit(_sid, &commit)) {
        if (commit.text) text = [NSString stringWithUTF8String:commit.text];
        _api->free_commit(&commit);
    }
    return text;
}

- (NSDictionary *)commitOffline:(NSInteger)i {
    if(i<0 || i>=_offline.count)return [self snapshotWithCommit:nil];
    NSString *word=[_offlinePrefix stringByAppendingString:_offline[i][@"t"]];
    NSString *tail=_offline[i][@"tail"];
    [self resetState];
    if(tail.length)[self feedRawString:tail];
    return [self snapshotWithCommit:word];
}
- (NSDictionary *)processInput:(NSString *)action value:(nullable NSString *)value {
    @synchronized(self) {
    if (!_ready || !_sid) return [self snapshotWithCommit:nil];

    if ([action isEqual:@"digit"] && value.length > 0) {
        int ch = (int)[value characterAtIndex:0];
        if (ch == '1') {
            // '1' acts as syllable delimiter (apostrophe) during composition.
            if (self.composing) _api->process_key(_sid, '\'', 0);
        } else if ((ch >= '2' && ch <= '9') || (ch >= 'a' && ch <= 'z') || ch == '\'') {
            _api->process_key(_sid, ch, 0);
        }
        return [self snapshotWithCommit:[self consumeCommit]];
    }

    if ([action isEqual:@"backspace"]) {
        const char *raw = _api->get_input(_sid);
        if (raw && raw[0] != '\0') {
            _api->process_key(_sid, 0xff08, 0); // XK_BackSpace
            // If raw became empty and we had a previously chunked segment, restore it so user can step back!
            const char *after = _api->get_input(_sid);
            if ((!after || after[0] == '\0') && _chunks.count > 0) {
                LockedChunk *last = _chunks.lastObject;
                [_chunks removeLastObject];
                if (last.rawInput.length > 0) [self feedRawString:last.rawInput];
            }
        } else if (_chunks.count > 0) {
            LockedChunk *last = _chunks.lastObject;
            [_chunks removeLastObject];
            if (last.rawInput.length > 0) [self feedRawString:last.rawInput];
        }
        return [self snapshotWithCommit:[self consumeCommit]];
    }

    if(_offline.count && ([action isEqual:@"space"]||[action isEqual:@"return"]))return [self commitOffline:0];
    if ([action isEqual:@"space"]) {
        _api->process_key(_sid, 0x0020, 0); // XK_space
        return [self snapshotWithCommit:[self consumeCommit]];
    }

    if ([action isEqual:@"return"]) {
        // Commit current top candidate / full composed sentence.
        if (self.composing) {
            _api->process_key(_sid, 0x0020, 0);
            NSString *c = [self consumeCommit];
            if (!c.length) {
                // Fallback: force commit current preedit.
                _api->commit_composition(_sid);
                c = [self consumeCommit];
            }
            return [self snapshotWithCommit:c];
        }
        return [self snapshotWithCommit:nil];
    }

    if ([action isEqual:@"more"]) {
        return [self snapshotWithCommit:nil limit:80 keepPage:YES];
    }

    if ([action isEqual:@"clear"]) {
        return [self resetState];
    }

    return [self snapshotWithCommit:nil];
    }
}

- (NSDictionary *)selectCandidate:(NSInteger)index {
    @synchronized(self) {
        if (!_ready || !_sid || index < 0) return [self snapshotWithCommit:nil];
        if(_offline.count)return [self commitOffline:index];
        _api->select_candidate(_sid, (size_t)index);
        return [self snapshotWithCommit:[self consumeCommit]];
    }
}

- (NSDictionary *)deleteCandidate:(NSInteger)index {
    @synchronized(self) {
        if (!_ready || !_sid || index < 0) return [self snapshotWithCommit:nil];
        if(_offline.count)return [self snapshotWithCommit:nil];
        _api->delete_candidate(_sid, (size_t)index);
        return [self snapshotWithCommit:nil];
    }
}

- (NSDictionary *)lockSyllable:(NSString *)syllable {
    @synchronized(self) {
    if (!_ready || !_sid || syllable.length == 0) return [self snapshotWithCommit:nil];
    NSString *py = [syllable lowercaseString];
    NSString *pyT9 = pinyinToT9(py);
    if (pyT9.length == 0) return [self snapshotWithCommit:nil];

    RIME_STRUCT(RimeContext, ctx);
    BOOL hasCtx = _api->get_context(_sid, &ctx);
    const char *rawCStr = _api->get_input(_sid);
    NSString *raw = rawCStr ? [NSString stringWithUTF8String:rawCStr] : @"";

    NSString *rimePrefix = @"";
    NSString *pendingRaw = @"";
    if (hasCtx && ctx.composition.preedit) {
        NSString *preedit = [NSString stringWithUTF8String:ctx.composition.preedit];
        NSData *utf8 = [preedit dataUsingEncoding:NSUTF8StringEncoding];
        NSInteger selStart = MAX(0, MIN((NSInteger)utf8.length, ctx.composition.sel_start));
        if (selStart > 0) {
            NSData *head = [utf8 subdataWithRange:NSMakeRange(0, selStart)];
            NSData *tail = [utf8 subdataWithRange:NSMakeRange(selStart, utf8.length - selStart)];
            rimePrefix = [[NSString alloc] initWithData:head encoding:NSUTF8StringEncoding] ?: @"";
            pendingRaw = [[NSString alloc] initWithData:tail encoding:NSUTF8StringEncoding] ?: @"";
        } else {
            pendingRaw = preedit;
        }
    }
    if (hasCtx) _api->free_context(&ctx);

    // Build remaining input without spaces: if user already confirmed part of the sentence in Rime,
    // push that confirmed prefix into _chunks so we can cleanly lock the next syllable in Rime!
    if (rimePrefix.length > 0) {
        LockedChunk *chunk = [LockedChunk new];
        chunk.text = rimePrefix;
        chunk.rawInput = raw;
        [_chunks addObject:chunk];
        raw = [pendingRaw stringByReplacingOccurrencesOfString:@" " withString:@""];
    }

    // Strip leading apostrophes from raw, then replace leading matching T9 digits (or existing locked alpha syllable) with `py'`.
    NSString *trimmed = raw;
    while ([trimmed hasPrefix:@"'"]) trimmed = [trimmed substringFromIndex:1];

    // Find the first non-digit (already locked alpha segment) vs leading digits:
    // If raw starts with already-locked alphabetic syllable(s) separated by `'`, find where the pending digits start!
    NSUInteger idx = 0;
    while (idx < trimmed.length) {
        unichar ch = [trimmed characterAtIndex:idx];
        if (ch >= '2' && ch <= '9') break;
        idx++;
    }
    NSString *lockedAlphaHead = [trimmed substringToIndex:idx];
    NSString *digitTail = [trimmed substringFromIndex:idx];

    NSString *newRaw = nil;
    if (digitTail.length > 0) {
        // Count how many leading digits in digitTail match pyT9 (ignoring apostrophes).
        NSUInteger consumed = 0, matched = 0;
        while (consumed < digitTail.length && matched < pyT9.length) {
            unichar ch = [digitTail characterAtIndex:consumed];
            if (ch == '\'') { consumed++; continue; }
            if (ch == [pyT9 characterAtIndex:matched]) { consumed++; matched++; }
            else break;
        }
        if (matched == pyT9.length) {
            NSString *rest = [digitTail substringFromIndex:consumed];
            while ([rest hasPrefix:@"'"]) rest = [rest substringFromIndex:1];
            NSString *sep = (lockedAlphaHead.length > 0 && ![lockedAlphaHead hasSuffix:@"'"]) ? @"'" : @"";
            NSString *tailSep = rest.length > 0 ? @"'" : @"";
            newRaw = [NSString stringWithFormat:@"%@%@%@%@%@", lockedAlphaHead, sep, py, tailSep, rest];
        }
    }

    if (!newRaw) {
        // User tapped a different syllable to replace the first syllable of trimmed raw.
        NSRange ap = [trimmed rangeOfString:@"'"];
        NSString *rest = (ap.location != NSNotFound) ? [trimmed substringFromIndex:ap.location + 1] : @"";
        newRaw = rest.length > 0 ? [NSString stringWithFormat:@"%@'%@", py, rest] : py;
    }

    _api->clear_composition(_sid);
    [self feedRawString:newRaw];
    return [self snapshotWithCommit:[self consumeCommit]];
    }
}

- (NSDictionary *)resetState {
    @synchronized(self) {
        [_chunks removeAllObjects];
        if (_ready && _sid) _api->clear_composition(_sid);
        return [self snapshotWithCommit:nil];
    }
}

@end
