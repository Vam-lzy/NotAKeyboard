#import <IOKit/hidsystem/ev_keymap.h>
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>
#import <IOKit/hid/IOHIDManager.h>
#import <ServiceManagement/ServiceManagement.h>
#import <objc/message.h>
#import "RimeBridge.h"
#import "NativeKeyboardView.h"
static NSRect NSConstrainRect(NSRect r,NSRect f){r.size.width=MIN(r.size.width,f.size.width);r.size.height=MIN(r.size.height,f.size.height);r.origin.x=MAX(f.origin.x,MIN(r.origin.x,NSMaxX(f)-r.size.width));r.origin.y=MAX(f.origin.y,MIN(r.origin.y,NSMaxY(f)-r.size.height));return r;}
#define D NSUserDefaults.standardUserDefaults
#define ON(k) [D boolForKey:@#k]
#define AFTER(t,...) dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((t)*NSEC_PER_SEC)),dispatch_get_main_queue(),^{__VA_ARGS__;})
static void openURL(NSString*s){[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:s]];}
#import "RightButton.h"
static BOOL pressDictation(void);
static NSDictionary *codes;
static void key(NSString*k,NSArray*m,BOOL text){
 if(!AXIsProcessTrusted()||!k.length)return;
 CGEventFlags flags=0;
 if([m containsObject:@"command"])flags|=kCGEventFlagMaskCommand;
 if([m containsObject:@"control"])flags|=kCGEventFlagMaskControl;
 if([m containsObject:@"option"])flags|=kCGEventFlagMaskAlternate;
 if([m containsObject:@"⇧"]^([m containsObject:@"⇪"]&&k.length==1&&[k characterAtIndex:0]>='A'&&[k characterAtIndex:0]<='Z'))flags|=kCGEventFlagMaskShift;
 if(!text&&[k hasPrefix:@"F"]&&k.length>1&&![m containsObject:@"fn"]&&!flags){
  NSInteger n=[[k substringFromIndex:1] integerValue];
  int media[]={-1,NX_KEYTYPE_BRIGHTNESS_DOWN,NX_KEYTYPE_BRIGHTNESS_UP,-1,-1,-1,-1,18,16,17,7,1,0};
  if(n>0&&n<=12&&media[n]>=0){
   for(int b=0;b<2;b++){int f=b?0xb00:0xa00;
    NSEvent *e=[NSEvent otherEventWithType:NSEventTypeSystemDefined location:NSZeroPoint modifierFlags:f timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:0 context:nil subtype:8 data1:(media[n]<<16)|f data2:-1];
    if(e.CGEvent)CGEventPost(kCGHIDEventTap,e.CGEvent);}
   return;
  }
  if(n==3){
   NSTask *task=[NSTask new];
   task.executableURL=[NSURL fileURLWithPath:@"/System/Applications/Mission Control.app/Contents/MacOS/Mission Control"];
   if(![task launchAndReturnError:nil])key(@"↑",@[@"control"],NO);
   return;
  }
  if(n==5&&pressDictation())return;
  if(n==4){key(@"空格",@[@"command"],NO);return;}
 }
 if(!text&&!codes[k])return;
 for(int i=0;i<2;i++){
  CGEventRef e=CGEventCreateKeyboardEvent(NULL,text?0:[codes[k] intValue],!i);
  if(!e)continue;
  CGEventSetFlags(e,flags);
  if(text){UniChar buf[128];NSUInteger len=MIN(k.length,128);[k getCharacters:buf range:NSMakeRange(0,len)];CGEventKeyboardSetUnicodeString(e,len,buf);}
  CGEventPost(kCGHIDEventTap,e);CFRelease(e);
 }
}
static id attr(AXUIElementRef e,NSString*k){
 CFTypeRef a=NULL;if(e)AXUIElementCopyAttributeValue(e,(__bridge CFStringRef)k,&a);return CFBridgingRelease(a);
}
// Invoke only the system dictation command in the front application's Edit menu.
static BOOL pressDictation(void){
 pid_t pid=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 if(pid<=0||pid==getpid())return NO;
 AXUIElementRef app=AXUIElementCreateApplication(pid);
 AXUIElementSetMessagingTimeout(app,.12);
 id bar=attr(app,@"AXMenuBar");CFRelease(app);
 if(!bar)return NO;
 for(id root in attr((__bridge AXUIElementRef)bar,@"AXChildren")){
  NSString *title=attr((__bridge AXUIElementRef)root,@"AXTitle");
  if(![@[@"编辑",@"編輯",@"Edit"] containsObject:title?:@""])continue;
  for(id menu in attr((__bridge AXUIElementRef)root,@"AXChildren")){
   for(id entry in attr((__bridge AXUIElementRef)menu,@"AXChildren")){
    AXUIElementRef item=(__bridge AXUIElementRef)entry;
    NSString *name=attr(item,@"AXTitle");
    if(!name.length)continue;
    name=[name stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"… ."]];
    if(![@[@"开始听写",@"停止听写",@"结束听写",@"開始聽寫",@"停止聽寫",@"結束聽寫",@"Start Dictation",@"Stop Dictation",@"End Dictation"] containsObject:name])continue;
    return AXUIElementPerformAction(item,kAXPressAction)==kAXErrorSuccess;
   }
  }
 }
 return NO; // Native F5 remains available as a user-configured shortcut.
}
static void prepareAX(void){
 NSRunningApplication*a=NSWorkspace.sharedWorkspace.frontmostApplication;
 if(!AXIsProcessTrusted()||!a||a.processIdentifier==getpid())return;
 NSString *framework=[a.bundleURL.path stringByAppendingPathComponent:@"Contents/Frameworks/Electron Framework.framework"];
 NSString *bundle=a.bundleIdentifier.lowercaseString;
 BOOL chromium=[bundle hasPrefix:@"com.google.chrome"]||[bundle hasPrefix:@"com.microsoft.edgemac"]||
   [bundle hasPrefix:@"com.brave.browser"]||[bundle hasPrefix:@"org.chromium.chromium"]||[bundle hasPrefix:@"com.vivaldi.vivaldi"];
 if(!chromium&&![NSFileManager.defaultManager fileExistsAtPath:framework]&&![a.localizedName.lowercaseString containsString:@"workbuddy"]&&![a.bundleIdentifier.lowercaseString containsString:@"workbuddy"])return;
 AXUIElementRef app=AXUIElementCreateApplication(a.processIdentifier);
 AXUIElementSetMessagingTimeout(app,.15);
 if(chromium)AXUIElementSetAttributeValue(app,CFSTR("AXEnhancedUserInterface"),kCFBooleanTrue);
 else if(![attr(app,@"AXManualAccessibility") boolValue])AXUIElementSetAttributeValue(app,CFSTR("AXManualAccessibility"),kCFBooleanTrue);
 CFRelease(app);
}
static BOOL chinese(TISInputSourceRef src){
 if(!src)return NO;
 for(NSString*l in (__bridge NSArray*)TISGetInputSourceProperty(src,kTISPropertyInputSourceLanguages))if([l hasPrefix:@"zh"])return YES;
 return NO;
}
static BOOL selectLang(BOOL zh){
 NSDictionary*q=@{(__bridge id)kTISPropertyInputSourceCategory:(__bridge id)kTISCategoryKeyboardInputSource,(__bridge id)kTISPropertyInputSourceIsSelectCapable:@YES};
 NSArray*list=CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)q,false));
 for(int pass=0;pass<2;pass++)for(id o in list){
  TISInputSourceRef src=(__bridge TISInputSourceRef)o;
  NSString*sid=(__bridge NSString*)TISGetInputSourceProperty(src,kTISPropertyInputSourceID);
  if(chinese(src)!=zh||[sid.lowercaseString containsString:@"erhai"])continue;
  if(!zh&&![(__bridge NSNumber*)TISGetInputSourceProperty(src,kTISPropertyInputSourceIsASCIICapable) boolValue])continue;
  if(!pass&&!(zh?([sid.lowercaseString containsString:@"pinyin"]||[sid containsString:@"ITABC"]):([sid hasSuffix:@".ABC"]||[sid hasSuffix:@".US"])))continue;
  if(!TISSelectInputSource(src))return YES;
 }
 return NO;
}
static BOOL editor(AXUIElementRef hit){
 NSString *role=attr(hit,@"AXRole");
 if(!role||[attr(hit,@"AXEnabled") isEqual:@NO])return NO;
 if([@[@"AXTextField",@"AXTextArea",@"AXComboBox",@"AXSearchField",@"AXTextInput"] containsObject:role]||[attr(hit,@"AXEditable") boolValue])return YES;
 if([@[@"AXTextInput",@"AXSearchField",@"AXSecureTextField"] containsObject:attr(hit,@"AXSubrole")?:@""])return YES;
 if(![@[@"AXGroup",@"AXUnknown",@"AXStaticText"] containsObject:role])return NO;
 Boolean set=false;
 if(AXUIElementIsAttributeSettable(hit,kAXValueAttribute,&set)==kAXErrorSuccess&&set)return YES;
 return [attr(hit,@"AXFocused") boolValue]&&AXUIElementIsAttributeSettable(hit,kAXSelectedTextRangeAttribute,&set)==kAXErrorSuccess&&set;
}
// Browsers may expose the page or toolbar as focused rather than the child editor.
// Require an actual hit and its own bounds; never use an unrelated focused field.
static BOOL inputAtPoint(NSPoint pt, NSRect *bounds){
 if(!AXIsProcessTrusted())return NO;
 CGFloat top=NSMaxY(NSScreen.screens.firstObject.frame);
 AXUIElementRef sys=AXUIElementCreateSystemWide(),element=NULL;
 AXUIElementSetMessagingTimeout(sys,.12);
 AXUIElementCopyElementAtPosition(sys,pt.x,top-pt.y,&element);
 CFRelease(sys);
 if(!element)return NO;
 id node=CFBridgingRelease(element);
 pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 for(int i=0;node&&i<6;i++){
  if(CFGetTypeID((__bridge CFTypeRef)node)!=AXUIElementGetTypeID())break;
  AXUIElementRef hit=(__bridge AXUIElementRef)node;
  AXUIElementSetMessagingTimeout(hit,.08);
  pid_t pid=0;
  if(AXUIElementGetPid(hit,&pid)!=kAXErrorSuccess||pid!=front||pid==getpid())break;
  NSString *role=attr(hit,@"AXRole")?:@"";
  if([@[@"AXWindow",@"AXApplication",@"AXButton",@"AXLink",@"AXMenuItem"] containsObject:role])break;
  NSNumber *editable=attr(hit,@"AXEditable");
  BOOL text=[@[@"AXTextField",@"AXSearchField",@"AXTextArea",@"AXTextInput",@"AXSecureTextField"] containsObject:role];
  if(text||editable.boolValue||([role isEqual:@"AXComboBox"]&&attr(hit,@"AXSelectedTextRange"))){
   if([editable isEqual:@NO]||[attr(hit,@"AXEnabled") isEqual:@NO])return NO;
   id pos=attr(hit,@"AXPosition"),size=attr(hit,@"AXSize");
   CGPoint q;CGSize z;
   if(!pos||!size||CFGetTypeID((__bridge CFTypeRef)pos)!=AXValueGetTypeID()||
      CFGetTypeID((__bridge CFTypeRef)size)!=AXValueGetTypeID()||
      !AXValueGetValue((__bridge AXValueRef)pos,kAXValueCGPointType,&q)||
      !AXValueGetValue((__bridge AXValueRef)size,kAXValueCGSizeType,&z))return NO;
   NSRect frame=NSMakeRect(q.x,top-q.y-z.height,z.width,z.height);
   if(!NSPointInRect(pt,frame)||(!text&&z.height>=420))return NO;
   if(z.height<420)*bounds=frame;
   return YES;
  }
  if([role isEqual:@"AXWebArea"])break;
  node=attr(hit,@"AXParent");
 }
 return NO;
}
// Only called following an explicit pointer event. Never open on focus alone.
static BOOL focusedAt(NSPoint point, NSRect *bounds){
 if(!AXIsProcessTrusted())return NO;
 AXUIElementRef sys=AXUIElementCreateSystemWide();
 AXUIElementSetMessagingTimeout(sys,.15);
 id e=attr(sys,@"AXFocusedUIElement");CFRelease(sys);
 if(!e){
  pid_t pid=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
  if(pid<=0)return NO;
  AXUIElementRef front=AXUIElementCreateApplication(pid);
  AXUIElementSetMessagingTimeout(front,.15);e=attr(front,@"AXFocusedUIElement");CFRelease(front);
 }
 if(!e||CFGetTypeID((__bridge CFTypeRef)e)!=AXUIElementGetTypeID())return NO;
 AXUIElementRef hit=(__bridge AXUIElementRef)e;
 AXUIElementSetMessagingTimeout(hit,.12);
 for(int j=0;!editor(hit);j++){
  if(j>=4)return NO;
  e=attr(hit,@"AXParent");if(!e||CFGetTypeID((__bridge CFTypeRef)e)!=AXUIElementGetTypeID())return NO;
  hit=(__bridge AXUIElementRef)e;
  AXUIElementSetMessagingTimeout(hit,.08);
 }
 id pos=attr(hit,@"AXPosition"),size=attr(hit,@"AXSize");
 CGPoint q; CGSize z;
 
 if(!pos||!size||CFGetTypeID((__bridge CFTypeRef)pos)!=AXValueGetTypeID()||CFGetTypeID((__bridge CFTypeRef)size)!=AXValueGetTypeID())return NO;
 if(!AXValueGetValue((__bridge AXValueRef)pos,kAXValueCGPointType,&q)||!AXValueGetValue((__bridge AXValueRef)size,kAXValueCGSizeType,&z))return NO;
 NSRect r=NSMakeRect(q.x,NSMaxY(NSScreen.screens.firstObject.frame)-q.y-z.height,z.width,z.height);
 if(!NSPointInRect(point,r)||[attr(hit,@"AXEnabled") isEqual:@NO])return NO;
 pid_t owner=0;
 if(AXUIElementGetPid(hit,&owner)!=kAXErrorSuccess || owner!=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier)return NO;
 // A selectable static label or an entire web container is not a text editor.
 NSString *role=attr(hit,@"AXRole");
 if([attr(hit,@"AXEditable") isEqual:@NO])return NO;
 if([@[@"AXGroup",@"AXUnknown",@"AXStaticText",@"AXWebArea"] containsObject:role?:@""] && ![attr(hit,@"AXEditable") boolValue]){
  Boolean writable=false;
  if(AXUIElementIsAttributeSettable(hit,kAXValueAttribute,&writable)!=kAXErrorSuccess||!writable)return NO;
 }
 if(z.height<420)*bounds=r;
 return YES;
}
static NSString *sourceKind=@"none";
static BOOL hardware(void){
 sourceKind=@"none";
 io_service_t smCover=IOServiceGetMatchingService(0,IOServiceNameMatching("sm8750-keyboard"));
 if(smCover){id inUse=CFBridgingRelease(IORegistryEntryCreateCFProperty(smCover,CFSTR("erhai-keyboard-in-use"),NULL,0));IOObjectRelease(smCover);if([inUse respondsToSelector:@selector(boolValue)]&&[inUse boolValue]){sourceKind=@"cover";return YES;}}
 io_service_t cover=IOServiceGetMatchingService(0,IOServiceMatching("ErhaiKeyboard"));
 if(cover){id connected=CFBridgingRelease(IORegistryEntryCreateCFProperty(cover,CFSTR("erhai-keyboard-attached"),NULL,0));IOObjectRelease(cover);if([connected respondsToSelector:@selector(boolValue)]&&[connected boolValue]){sourceKind=@"cover";return YES;}}
 io_iterator_t it=0;io_service_t s;BOOL found=NO;
 if(IOServiceGetMatchingServices(0,IOServiceMatching("IOHIDDevice"),&it))return NO;
 while((s=IOIteratorNext(it))){
  id (^prop)(NSString*)=^id(NSString*n){return CFBridgingRelease(IORegistryEntryCreateCFProperty(s,(__bridge CFStringRef)n,NULL,0));};
  NSString *bus=prop(@"Transport"),*name=prop(@"Product");
  BOOL keyboard=[prop(@"PrimaryUsagePage") intValue]==1&&[prop(@"PrimaryUsage") intValue]==6;
  if(keyboard&&![prop(@"Built-In") boolValue]&&([bus hasPrefix:@"Bluetooth"]||[bus isEqual:@"USB"])&&![name containsString:@"ErhaiTouchKeyboard"]&&![name containsString:@"Virtual"]){
   sourceKind=[bus isEqual:@"USB"]?@"usb":@"bluetooth";found=YES;
  }
  IOObjectRelease(s);if(found)break;
 }
 IOObjectRelease(it);return found;
}
@interface Panel:NSPanel @end
@implementation Panel
-(BOOL)canBecomeKeyWindow{return NO;}
-(BOOL)canBecomeMainWindow{return NO;}
@end
@interface Surface:NSView
@property(copy) void (^input)(NSInteger,NSString*,NSPoint);
@end
@interface Fingers:NSGestureRecognizer @end
@implementation Fingers
-(void)handle:(NSEvent*)e phase:(NSTouchPhase)p name:(NSString*)n{
 Surface *s=(Surface*)self.view;
 for(NSTouch *t in [e touchesMatchingPhase:p inView:s])s.input([t.identity hash]&0xffffffff,n,[t locationInView:s]);
 if(p==NSTouchPhaseBegan&&self.state==NSGestureRecognizerStatePossible)self.state=NSGestureRecognizerStateBegan;
 if(p==NSTouchPhaseCancelled||![e touchesMatchingPhase:NSTouchPhaseTouching inView:s].count){
  s.input(-2,@"reset",NSZeroPoint);
  self.state=p==NSTouchPhaseCancelled?NSGestureRecognizerStateCancelled:NSGestureRecognizerStateEnded;
 }
}
-(void)touchesBeganWithEvent:(NSEvent*)e{[self handle:e phase:NSTouchPhaseBegan name:@"down"];}
-(void)touchesMovedWithEvent:(NSEvent*)e{[self handle:e phase:NSTouchPhaseMoved name:@"move"];}
-(void)touchesEndedWithEvent:(NSEvent*)e{[self handle:e phase:NSTouchPhaseEnded name:@"up"];}
-(void)touchesCancelledWithEvent:(NSEvent*)e{[self handle:e phase:NSTouchPhaseCancelled name:@"cancel"];}
@end
@implementation Surface
-(BOOL)isFlipped{return YES;}
-(BOOL)acceptsFirstMouse:(NSEvent*)e{return YES;}
-(BOOL)acceptsFirstResponder{return NO;}
-(void)mouseDown:(NSEvent*)e{self.input(-1,@"down",[self convertPoint:e.locationInWindow fromView:nil]);}
-(void)mouseDragged:(NSEvent*)e{self.input(-1,@"move",[self convertPoint:e.locationInWindow fromView:nil]);}
-(void)mouseUp:(NSEvent*)e{self.input(-1,@"up",[self convertPoint:e.locationInWindow fromView:nil]);}
@end
@interface App:NSObject<NSApplicationDelegate,NativeKeyboardDelegate>{
 Panel *panel;NSVisualEffectView *glass;NativeKeyboardView *kbView;NSStatusItem *item;NSWindow *prefs,*about;
 id monitor,background;BOOL ready,locked,physical,selected,portrait,sessionLocked;
 NSUInteger clickSerial; double manualTime; BOOL lastTrust,ignorePhysical,dragging,leftBtnDown,hwBusy,minimized,ballMoved,behind; NSUInteger peak; double travel,padTime,lastDirect,lastMouse,lastClickTime,leftBtnTravel; BOOL mouseActive; NSUInteger maxTouches; BOOL contextPending,atTop; double contextTime; CGPoint contextPos,lastClickPos; int clickCount;
 CGRect padRect,padLeftRect,padRightRect,padSoloBtnRect,padResizeRect;
 NSMutableDictionary<NSNumber*,NSString*> *nativeRole;
 NSNumber *leftBtnTouchId,*ballTouchId; NSPoint leftBtnLastPt,rightBtnDownPt,ballDragStart,ballStartOrigin;
 RimeBridge *rime;
 dispatch_queue_t ioQueue;
 IOHIDManagerRef hidMgr;
 IONotificationPortRef ioPort;
 io_object_t coverNotif;
 NSDictionary *lastCfg;
 AXObserverRef obs;pid_t observed; double lastTap,focusTime;NSPoint tapPoint;BOOL directTap;
 Panel *mirror;NSArray *entries;CGRect box;NSUInteger sessionToken;
 NSUInteger menuSerial;pid_t menuPID;id menuWindow;CGPoint anchor,sample;CGRect menuFrame;
 BOOL menuSeen,resuming,chooseLater,reopened;NSString *hoverTitle;
 NSUInteger probeToken;CGPoint dragPos;NSString *lastHit,*lastGesture;
 NSInteger mode;NSRect field;double recent;NSMutableDictionary *fingers;
}
@end
@implementation App
-(NSString*)slot{return portrait?@"P":@"L";}
-(NSString*)frameName{return [NSString stringWithFormat:@"%@%ld%@",[self slot],(long)mode,mode<4?@"":ON(padOnly)?@"only":ON(floatPad)?@"plus":@""];}
-(void)updateHealth{
 BOOL trust=AXIsProcessTrusted();
 if(trust!=lastTrust){lastTrust=trust;if(trust&&ON(closeOther))[self syncOther:YES];[self watchEditor];if(prefs.visible)[self settings:nil];}
 NSString *state=[NSString stringWithFormat:@"B18-Native ready=%d ax=%d hardware=%d visible=%d field=%d source=%@ auto=%d bypass=%d",ready,trust,physical,panel.visible,selected,sourceKind,YES,ignorePhysical];
 if(![[D stringForKey:@"health"] isEqual:state])[D setObject:state forKey:@"health"];
}
-(BOOL)isDarkAppearance{
 NSInteger th=[D integerForKey:@"theme"];
 if(th==1||th==3)return NO;
 if(th==2)return YES;
 NSString *style=[D stringForKey:@"AppleInterfaceStyle"];
 return [style isKindOfClass:NSString.class]&&[style isEqual:@"Dark"];
}
-(void)setThemeMode:(id)sender{
 NSInteger th=0;
 if([sender isKindOfClass:NSMenuItem.class])th=((NSMenuItem*)sender).tag;
 else if([sender isKindOfClass:NSSegmentedControl.class])th=((NSSegmentedControl*)sender).selectedSegment;
 if(th<0||th>3)th=0;
 [D setInteger:th forKey:@"theme"];
 [self refresh];
 if(prefs.visible)[self settings:nil];
}
-(void)refresh{
 item.button.contentTintColor=(panel.visible&&!behind)?NSColor.systemBlueColor:nil;
 [self updateHealth];
 if(!ready||!kbView)return;
 BOOL dark=[self isDarkAppearance];
 BOOL frosted=[D integerForKey:@"theme"]==3;
 glass.material=frosted?NSVisualEffectMaterialHeaderView:dark?NSVisualEffectMaterialHUDWindow:NSVisualEffectMaterialPopover;
 // Cross-fade the system backdrop only. Key labels stay fully legible.
 glass.alphaValue=frosted ? [D doubleForKey:@"glassBlur"]/100.0 : 1;
 glass.appearance=[NSAppearance appearanceNamed:dark?NSAppearanceNameDarkAqua:NSAppearanceNameAqua];
 glass.layer.cornerRadius=minimized?28.0:18.0;
 NSDictionary *cfg=@{@"mode":@(mode),@"top":@(atTop),@"padStyle":@(mode<4?0:ON(padOnly)?2:ON(floatPad)?1:0),@"lock":@(locked),@"fn":@(ON(fn)),@"avoid":@(ON(avoid)),@"sound":@(ON(sound)),@"mini":@(minimized),@"glass":@(frosted),@"dark":@(dark)};
 if([cfg isEqualToDictionary:lastCfg])return;
 lastCfg=cfg;
 [kbView applyConfig:cfg];
}
-(NSString*)ballKey{return [[self slot] stringByAppendingString:@"BallPos"];}
-(void)place{
 if(fingers.count||leftBtnDown)[self releasePad];
 NSRect f=NSScreen.screens.firstObject.visibleFrame;
 portrait=f.size.height>f.size.width;
 if(minimized){
  CGFloat s=56;
  NSPoint pt=NSMakePoint(NSMaxX(f)-s-10,NSMidY(f)-s/2);
  NSString *saved=[D stringForKey:[self ballKey]];
  if(saved)pt=NSPointFromString(saved);
  NSRect r=NSConstrainRect(NSMakeRect(pt.x,pt.y,s,s),f);
  [panel setFrame:r display:YES];[self refresh];
  return;
 }
 mode=[D integerForKey:[self slot]];if(mode<1||mode>5)mode=1;
 CGFloat w=f.size.width-24,h=MIN(f.size.height*.52,w*(portrait?.56:.37));
 if(!ON(fn)&&mode!=5)h*=.89;
 NSRect r=NSMakeRect(f.origin.x+12,f.origin.y+8,w,h);
 atTop=selected&&ON(avoid)&&NSMidY(field)<NSMidY(f);
 if(mode==1){
  double fraction=[D doubleForKey:[[self slot] stringByAppendingString:@"Height"]];
  h=round(f.size.height*(fraction?MAX(.28,MIN(.72,fraction)):.5));
  r=NSMakeRect(f.origin.x+12,atTop?NSMaxY(f)-h-8:f.origin.y+8,w,h);
 }else if(mode==2||mode==3){
  double fraction=[D doubleForKey:[[self slot] stringByAppendingString:@"SplitHeight"]];
  if(fraction>0)h=round(f.size.height*MAX(.28,MIN(.72,fraction)));
  r=NSMakeRect(f.origin.x+12,atTop?NSMaxY(f)-h-8:f.origin.y+8,w,h);
 }else if(mode>=4){
  w=MIN(w,mode==4?1030:566);h=MIN(f.size.height*.72,w*(mode==4?.48:.87));
  if(ON(padOnly)){w=MIN(w,580);h=MIN(f.size.height*.65,360);}else if(ON(floatPad))h=MIN(f.size.height*.9,h*1.47);
  r=NSMakeRect(NSMaxX(f)-w-16,NSMinY(f)+28,w,h);
  NSString *saved=[D stringForKey:[self frameName]];if(saved)r=NSRectFromString(saved);
  r.size.width=MAX(r.size.width,ON(padOnly)?300:(mode==4?520:390));
  if(selected&&ON(avoid)&&!ON(padOnly)&&NSIntersectsRect(r,NSInsetRect(field,-8,-8))){
   CGFloat aboveY=NSMaxY(field)+12,belowY=NSMinY(field)-r.size.height-12;
   if(aboveY+r.size.height<=NSMaxY(f))r.origin.y=aboveY;
   else if(belowY>=NSMinY(f))r.origin.y=belowY;
   else{
    CGFloat leftX=NSMinX(field)-r.size.width-12,rightX=NSMaxX(field)+12;
    if(leftX>=NSMinX(f))r.origin.x=leftX;
    else if(rightX+r.size.width<=NSMaxX(f))r.origin.x=rightX;
   }
  }
 }
 [panel setFrame:NSConstrainRect(r,f) display:YES];[self refresh];
}
-(void)raisePanel{
 behind=NO;
 panel.level=NSFloatingWindowLevel+3;
 [panel orderFrontRegardless];
 item.button.contentTintColor=NSColor.systemBlueColor;
 [self updateHealth];
}
-(void)tuckBehind{
 if(locked||minimized||!panel.visible||behind)return;
 [self releasePad];
 [rime resetState];
 contextPending=NO;[self dropMirror];
 behind=YES;
 panel.level=NSNormalWindowLevel;
 [panel orderOut:nil];
 [kbView clearComposition];
 item.button.contentTintColor=nil;
 [self updateHealth];
}
-(void)enterBall{
 [self releasePad];
 contextPending=NO;[self dropMirror];
 behind=NO;minimized=YES;ballTouchId=nil;ballMoved=NO;
 panel.level=NSFloatingWindowLevel+3;
 padRect=padLeftRect=padRightRect=padSoloBtnRect=padResizeRect=CGRectZero;
 [self place];[panel orderFrontRegardless];
}
-(void)exitBall{
 behind=NO;minimized=NO;ballTouchId=nil;ballMoved=NO;
 panel.level=NSFloatingWindowLevel+3;
 [self place];[panel orderFrontRegardless];
}
-(void)screen:(id)n{[self place];}
-(void)mode:(NSMenuItem*)m{minimized=NO;[rime resetState];[D setBool:NO forKey:@"padOnly"];[D setInteger:m.tag forKey:[self slot]];[self show];}
-(void)hide{
 sessionToken++;[self dropMirror];menuSerial++;menuWindow=nil;hoverTitle=nil;contextPending=NO;clickSerial++;[self releasePad];[rime resetState];locked=NO;selected=NO;minimized=NO;behind=NO;ballTouchId=nil;panel.level=NSFloatingWindowLevel+3;[panel orderOut:nil];[fingers removeAllObjects];[kbView clearComposition];item.button.contentTintColor=nil;[self updateHealth];
}
-(void)show{
 if(sessionLocked)return;
 behind=NO;
 panel.level=NSFloatingWindowLevel+3;
 [self place];[panel orderFrontRegardless];[self refresh];
}
-(void)syncOther:(BOOL)suppress {
 if(suppress&&(!ready||!AXIsProcessTrusted()||!ON(closeOther)))return;
 if(sessionLocked || (!suppress && !ON(restoreErhai)))return;
 NSDictionary *filter=@{(__bridge id)kTISPropertyBundleID:@"org.erhai.inputmethod.touchkeyboard"};
 NSArray *list=CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)filter,true));
 TISInputSourceRef src=(__bridge TISInputSourceRef)list.firstObject;
 if(!src)return;
 BOOL active=[(__bridge NSNumber*)TISGetInputSourceProperty(src,kTISPropertyInputSourceIsSelected) boolValue];
 if(suppress){
  if(!active)return;
  OSStatus result=TISDeselectInputSource(src);
  if(!result)[D setBool:YES forKey:@"restoreErhai"];
  else NSLog(@"Erhai deselect failed %d",(int)result);
 }else{
  if(!active && (!physical||ignorePhysical)){
   OSStatus result=TISSelectInputSource(src);
   if(result){NSLog(@"Erhai restore failed %d",(int)result);return;}
  }
  [D removeObjectForKey:@"restoreErhai"];
 }
}
-(void)applicationWillTerminate:(NSNotification*)n{
 closeRightDevice();[self releasePad];[self syncOther:NO];[rime shutdown];
 if(hidMgr){IOHIDManagerClose(hidMgr,kIOHIDOptionsTypeNone);CFRelease(hidMgr);hidMgr=NULL;}
 if(coverNotif){IOObjectRelease(coverNotif);coverNotif=0;}
 if(ioPort){IONotificationPortDestroy(ioPort);ioPort=NULL;}
}
-(void)toggle:(id)sender{
 double now=NSProcessInfo.processInfo.systemUptime;
 if(now-manualTime<.32)return;
 manualTime=now;clickSerial++;
 if(panel.visible&&minimized)[self exitBall];
 else if(panel.visible&&behind)[self raisePanel];
 else if(panel.visible)[self hide];
 else [self show];
}
-(void)toggleBall:(id)sender{
 if(!panel.visible)[self show];
 if(minimized)[self exitBall];else [self enterBall];
}
-(void)pin:(id)sender{
 clickSerial++;probeToken=0;locked=!locked;[self refresh];if(locked){if(!panel.visible||behind)[self show];}else if(!selected)[self tuckBehind];
}
static void changedFocus(AXObserverRef observer,AXUIElementRef e,CFStringRef name,void *ctx){
 App *a=(__bridge App*)ctx;
 if(observer!=a->obs||a->sessionLocked)return;
 double now=NSProcessInfo.processInfo.systemUptime;
 a->focusTime=now;
 if(!a->probeToken||a->clickSerial!=a->probeToken||now-a->lastTap>1.4)return;
 NSUInteger token=a->probeToken;
 AFTER(.05,if(token==a->clickSerial&&token==a->probeToken)[a outside:a->tapPoint touch:a->directTap final:NO]);
}
-(void)watchEditor{
 pid_t pid=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 if(!AXIsProcessTrusted()||sessionLocked||pid==getpid()||pid<=0)pid=0;
 if(pid==observed&&obs)return;
 if(obs){CFRunLoopRemoveSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(obs),kCFRunLoopCommonModes);CFRelease(obs);obs=NULL;}
 observed=0;focusTime=0;
 if(!pid||AXObserverCreate(pid,changedFocus,&obs)!=kAXErrorSuccess)return;
 observed=pid;prepareAX();
 AXUIElementRef app=AXUIElementCreateApplication(pid);
 AXUIElementSetMessagingTimeout(app,.15);
 AXObserverAddNotification(obs,app,kAXFocusedUIElementChangedNotification,(__bridge void*)self);
 CFRunLoopAddSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(obs),kCFRunLoopCommonModes);CFRelease(app);
}
-(void)outside:(NSPoint)p touch:(BOOL)touch final:(BOOL)final {
 double now=NSProcessInfo.processInfo.systemUptime;
 if(sessionLocked||minimized||now-manualTime<.25||now-padTime<.45||fingers.count||leftBtnDown||dragging||nativeRole.count)return;
 if(panel.visible&&!behind&&NSPointInRect(p,panel.frame)){probeToken=0;return;}
 if(!NSPointInRect(p,NSScreen.screens.firstObject.visibleFrame)){probeToken=0;return;}
 NSRect r=NSMakeRect(p.x,p.y,1,1);
 BOOL direct=inputAtPoint(p,&r);
 BOOL hit=direct||((!touch||panel.visible||focusTime>=lastTap-.08)&&focusedAt(p,&r));
 lastHit=direct?@"点中编辑控件":hit?@"点中当前输入框":@"未命中输入框";
 if(hit||final)probeToken=0;
 if(hit){
  selected=YES;field=r;
  if(!physical||ignorePhysical){
   if(mode>=4&&ON(padOnly)){[D setBool:NO forKey:@"padOnly"];[D setBool:YES forKey:@"floatPad"];}
   if(!panel.visible||behind)[self show];else if(!locked)[self place];
  }
 }else if(final){
  selected=NO;
  if(!locked&&panel.visible&&!behind)[self tuckBehind];
 }
}
-(void)probe:(BOOL)touch point:(NSPoint)p {
 double now=NSProcessInfo.processInfo.systemUptime;
 if(minimized||now-padTime<.45||fingers.count||leftBtnDown||dragging||nativeRole.count||sessionLocked)return;
 if([self sameContext]){
  if(touch||NSPointInRect(p,panel.frame)||now-lastDirect<=.4)return;
  contextPending=NO;[self dropMirror];
 }
 contextPending=NO;
 if(touch&&(now-lastMouse<.18||now-lastDirect<.15))return;
 if(!touch)lastMouse=now;
 [self watchEditor];
 lastTap=now;directTap=touch;tapPoint=p;probeToken=++clickSerial;
 NSUInteger token=probeToken;
 AFTER(.08,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch final:NO]);
 AFTER(.28,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch final:(self->panel.visible&&!self->behind)]);
 AFTER(.65,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch final:YES]);
}
static void hidChanged(void *ctx,IOReturn r,void *sender,IOHIDDeviceRef dev){
 App *a=(__bridge App*)ctx;if(!a)return;
 AFTER(.15,[a checkHardware]);
}
static void coverInterest(void *ctx,io_service_t service,natural_t msgType,void *msgArg){
 App *a=(__bridge App*)ctx;if(!a)return;
 AFTER(.1,[a checkHardware]);
}
-(void)setupHardwareWatch{
 hidMgr=IOHIDManagerCreate(kCFAllocatorDefault,kIOHIDOptionsTypeNone);
 if(hidMgr){
  NSDictionary *match=@{@kIOHIDDeviceUsagePageKey:@1,@kIOHIDDeviceUsageKey:@6};
  IOHIDManagerSetDeviceMatching(hidMgr,(__bridge CFDictionaryRef)match);
  IOHIDManagerRegisterDeviceMatchingCallback(hidMgr,hidChanged,(__bridge void*)self);
  IOHIDManagerRegisterDeviceRemovalCallback(hidMgr,hidChanged,(__bridge void*)self);
  IOHIDManagerScheduleWithRunLoop(hidMgr,CFRunLoopGetMain(),kCFRunLoopCommonModes);
  IOHIDManagerOpen(hidMgr,kIOHIDOptionsTypeNone);
 }
 ioPort=IONotificationPortCreate(kIOMainPortDefault);
 if(ioPort){
  CFRunLoopAddSource(CFRunLoopGetMain(),IONotificationPortGetRunLoopSource(ioPort),kCFRunLoopCommonModes);
  io_service_t svc=IOServiceGetMatchingService(0,IOServiceNameMatching("sm8750-keyboard"));
  if(!svc)svc=IOServiceGetMatchingService(0,IOServiceMatching("ErhaiKeyboard"));
  if(svc){
   IOServiceAddInterestNotification(ioPort,svc,kIOGeneralInterest,coverInterest,(__bridge void*)self,&coverNotif);
   IOObjectRelease(svc);
  }
 }
}
-(void)checkHardware{
 [self updateHealth];
 if(hwBusy||nativeRole.count||fingers.count||leftBtnDown||dragging)return;
 hwBusy=YES;
 __weak App *weak=self;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
  NSString *kind=@"none";
  BOOL found=NO;
  io_service_t smCover=IOServiceGetMatchingService(0,IOServiceNameMatching("sm8750-keyboard"));
  if(smCover){id inUse=CFBridgingRelease(IORegistryEntryCreateCFProperty(smCover,CFSTR("erhai-keyboard-in-use"),NULL,0));IOObjectRelease(smCover);if([inUse respondsToSelector:@selector(boolValue)]&&[inUse boolValue]){kind=@"cover";found=YES;}}
  if(!found){
   io_service_t cover=IOServiceGetMatchingService(0,IOServiceMatching("ErhaiKeyboard"));
   if(cover){id connected=CFBridgingRelease(IORegistryEntryCreateCFProperty(cover,CFSTR("erhai-keyboard-attached"),NULL,0));IOObjectRelease(cover);if([connected respondsToSelector:@selector(boolValue)]&&[connected boolValue]){kind=@"cover";found=YES;}}
  }
  if(!found){
   io_iterator_t it=0;io_service_t s;
   if(!IOServiceGetMatchingServices(0,IOServiceMatching("IOHIDDevice"),&it)){
    while((s=IOIteratorNext(it))){
     id (^prop)(NSString*)=^id(NSString*n){return CFBridgingRelease(IORegistryEntryCreateCFProperty(s,(__bridge CFStringRef)n,NULL,0));};
     NSString *bus=prop(@"Transport"),*name=prop(@"Product");
     BOOL keyboard=[prop(@"PrimaryUsagePage") intValue]==1&&[prop(@"PrimaryUsage") intValue]==6;
     if(keyboard&&![prop(@"Built-In") boolValue]&&([bus hasPrefix:@"Bluetooth"]||[bus isEqual:@"USB"])&&![name containsString:@"ErhaiTouchKeyboard"]&&![name containsString:@"Virtual"]){
      kind=[bus isEqual:@"USB"]?@"usb":@"bluetooth";found=YES;
     }
     IOObjectRelease(s);if(found)break;
    }
    IOObjectRelease(it);
   }
  }
  dispatch_async(dispatch_get_main_queue(),^{
   App *a=weak;if(!a)return;
   a->hwBusy=NO;
   sourceKind=kind;
   BOOL changed=(found!=a->physical);
   a->physical=found;
   [a updateHealth];
   if(!changed)return;
   if(found&&!a->ignorePhysical)[a hide];
   a->clickSerial++;a->probeToken=0;a->selected=NO;
   if(!found&&ON(closeOther)){
    [a syncOther:YES];
    // Erhai's cover daemon may finish selecting its keyboard after the HID callback.
    for(NSNumber *delay in @[@.25,@.8,@1.8,@3.5]){
     AFTER(delay.doubleValue,if(!a->physical&&ON(closeOther))[a syncOther:YES]);
    }
   }
   if(a->prefs.visible)[a settings:nil];
  });
 });
}
static BOOL preference(NSString *key,BOOL fallback){
 if([key isEqual:@"TrackpadThreeFingerDrag"]){
  for(NSString *domain in @[@"com.apple.AppleMultitouchTrackpad",@"com.apple.driver.AppleBluetoothMultitouch.trackpad",@"com.apple.universalaccess"]){
   id v=CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,(__bridge CFStringRef)domain));
   if([v boolValue])return YES;
  }
 }
 for(NSString *domain in @[@"com.apple.AppleMultitouchTrackpad",@"com.apple.driver.AppleBluetoothMultitouch.trackpad",@"com.apple.universalaccess",NSGlobalDomain]){
  id v=[D persistentDomainForName:domain][key];
  if([v respondsToSelector:@selector(boolValue)])return [v boolValue];
 }
 return fallback;
}
static CGPoint cursor(void){
 CGEventRef base=CGEventCreate(NULL);if(!base)return CGPointZero;
 CGPoint p=CGEventGetLocation(base);CFRelease(base);return p;
}
static CGPoint clampCursor(CGPoint p){
 CGDirectDisplayID displays[16];uint32_t count=0;
 if(CGGetActiveDisplayList(16,displays,&count)!=kCGErrorSuccess||count==0){
  CGRect b=CGDisplayBounds(CGMainDisplayID());
  p.x=MAX(CGRectGetMinX(b),MIN(CGRectGetMaxX(b)-1,p.x));
  p.y=MAX(CGRectGetMinY(b),MIN(CGRectGetMaxY(b)-1,p.y));
  return p;
 }
 CGPoint best=p;double bestDist=1e30;
 for(uint32_t i=0;i<count;i++){
  CGRect b=CGDisplayBounds(displays[i]);
  if(CGRectContainsPoint(b,p))return p;
  CGPoint c=CGPointMake(MAX(CGRectGetMinX(b),MIN(CGRectGetMaxX(b)-1,p.x)),MAX(CGRectGetMinY(b),MIN(CGRectGetMaxY(b)-1,p.y)));
  double d=hypot(p.x-c.x,p.y-c.y);
  if(d<bestDist){bestDist=d;best=c;}
 }
 return best;
}
static void pointerDelta(CGEventType type,CGPoint p,int clicks,double dx,double dy){
 p=clampCursor(p);
 CGEventRef e=CGEventCreateMouseEvent(NULL,type,p,(type==kCGEventRightMouseDown||type==kCGEventRightMouseUp)?kCGMouseButtonRight:kCGMouseButtonLeft);
 if(e){
  CGEventSetFlags(e,0);
  CGEventSetIntegerValueField(e,kCGEventSourceUserData,0x4e414b);
  if(type==kCGEventMouseMoved||type==kCGEventLeftMouseDragged){
   CGEventSetDoubleValueField(e,kCGMouseEventDeltaX,dx);
   CGEventSetDoubleValueField(e,kCGMouseEventDeltaY,dy);
  }
  if(type==kCGEventLeftMouseDragged||type==kCGEventLeftMouseDown||type==kCGEventLeftMouseUp||type==kCGEventRightMouseDown||type==kCGEventRightMouseUp)
   CGEventSetIntegerValueField(e,kCGMouseEventClickState,MAX(1,clicks));
  CGEventPost(kCGHIDEventTap,e);CFRelease(e);
 }
}
static void pointerClick(CGEventType type,CGPoint p,int clicks){pointerDelta(type,p,clicks,0,0);}
static void pointer(CGEventType type,CGPoint p){pointerDelta(type,p,1,0,0);}
// Only inspect an AX menu belonging to the foreground application. Never
// dispatch an unverified left click after a menu has disappeared.
static id menuAt(CGPoint point,pid_t pid,BOOL itemOnly){
 AXUIElementRef sys=AXUIElementCreateSystemWide(),el=NULL;
 AXUIElementSetMessagingTimeout(sys,.07);
 AXUIElementCopyElementAtPosition(sys,point.x,point.y,&el);CFRelease(sys);
 id obj=CFBridgingRelease(el);
 for(int j=0;obj&&j<5;j++){
  AXUIElementRef node=(__bridge AXUIElementRef)obj;
  pid_t owner=0;if(AXUIElementGetPid(node,&owner)||owner!=pid)return nil;
  AXUIElementSetMessagingTimeout(node,.06);
  NSString *role=attr(node,@"AXRole");
  if([role isEqual:@"AXMenuItem"]||(!itemOnly&&[role isEqual:@"AXMenu"]))return obj;
  if(![@[@"AXGroup",@"AXStaticText",@"AXImage",@"AXUnknown"] containsObject:role?:@""])break;
  obj=attr(node,@"AXParent");
 }
 return nil;
}
static id activeWindow(pid_t pid){
 if(pid<=0)return nil;
 AXUIElementRef app=AXUIElementCreateApplication(pid);
 AXUIElementSetMessagingTimeout(app,.1);
 id window=attr(app,@"AXFocusedWindow");CFRelease(app);return window;
}
static BOOL anchorBelongsTo(CGPoint point,id window){
 AXUIElementRef sys=AXUIElementCreateSystemWide(),node=NULL;
 AXUIElementSetMessagingTimeout(sys,.1);
 AXUIElementCopyElementAtPosition(sys,point.x,point.y,&node);CFRelease(sys);
 if(!node)return NO;
 AXUIElementSetMessagingTimeout(node,.08);
 BOOL ok=[window isEqual:attr(node,@"AXWindow")]||[window isEqual:(__bridge id)node];
 CFRelease(node);return ok;
}
-(BOOL)sameContext{
 return contextPending&&!sessionLocked&&panel.visible&&menuPID==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier&&NSProcessInfo.processInfo.systemUptime-contextTime<15;
}
static BOOL rectOf(id node,CGRect *out){
 AXUIElementRef e=(__bridge AXUIElementRef)node;
 id pos=attr(e,@"AXPosition"),size=attr(e,@"AXSize");CGPoint p;CGSize s;
 if(!pos||!size||CFGetTypeID((__bridge CFTypeRef)pos)!=AXValueGetTypeID()||CFGetTypeID((__bridge CFTypeRef)size)!=AXValueGetTypeID())return NO;
 if(!AXValueGetValue((__bridge AXValueRef)pos,kAXValueCGPointType,&p)||!AXValueGetValue((__bridge AXValueRef)size,kAXValueCGSizeType,&s)||s.width<=0||s.height<=0)return NO;
 *out=CGRectMake(p.x,p.y,s.width,s.height);return YES;
}
-(void)dropMirror{
 [mirror orderOut:nil];mirror=nil;entries=nil;hoverTitle=nil;menuWindow=nil;
}
-(void)cacheMenu:(id)node{
 AXUIElementRef el=(__bridge AXUIElementRef)node;
 id container=[attr(el,@"AXRole") isEqual:@"AXMenu"]?node:attr(el,@"AXParent");
 AXUIElementRef menu=(__bridge AXUIElementRef)container;
 if(![attr(menu,@"AXRole") isEqual:@"AXMenu"]||!rectOf(container,&box))return;
 NSArray *children=attr(menu,@"AXChildren");
 if(![children isKindOfClass:NSArray.class]||children.count>70)return;
 NSMutableArray *rows=[NSMutableArray array];
 for(id child in children){
  AXUIElementRef c=(__bridge AXUIElementRef)child;
  if(![attr(c,@"AXRole") isEqual:@"AXMenuItem"])continue;
  NSString *title=attr(c,@"AXTitle");CGRect r;
  if(![title isKindOfClass:NSString.class]||!title.length||!rectOf(child,&r)||!CGRectIntersectsRect(box,r))continue;
  [rows addObject:@{@"name":title,@"rect":[NSValue valueWithRect:r],@"enabled":@([attr(c,@"AXEnabled") boolValue])}];
 }
 if(rows.count)entries=rows;
}
-(void)paintMirror{
 if(!mirror)return;
 hoverTitle=nil;
 for(NSView *view in mirror.contentView.subviews){
  if(![view isKindOfClass:NSTextField.class])continue;
  NSTextField *label=(NSTextField*)view;
  NSDictionary *row=entries[label.tag];
  BOOL enabled=[row[@"enabled"] boolValue];
  BOOL hot=enabled&&CGRectContainsPoint([row[@"rect"] rectValue],contextPos);
  label.backgroundColor=hot?NSColor.systemBlueColor:NSColor.clearColor;
  label.textColor=hot?NSColor.whiteColor:enabled?NSColor.labelColor:NSColor.disabledControlTextColor;
  if(hot)hoverTitle=row[@"name"];
 }
}
-(void)watchMenu:(NSUInteger)token{
 if(token!=sessionToken)return;
 if(![self sameContext]){contextPending=NO;[self dropMirror];return;}
 if(!mirror&&entries.count&&!resuming&&!menuAt(sample,menuPID,NO)){
  if(![menuWindow isEqual:activeWindow(menuPID)]){contextPending=NO;[self dropMirror];return;}
  CGRect f=box;f.origin.y=NSMaxY(NSScreen.screens.firstObject.frame)-CGRectGetMaxY(box);
  mirror=[[Panel alloc]initWithContentRect:f styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
  mirror.releasedWhenClosed=NO;mirror.ignoresMouseEvents=YES;mirror.hidesOnDeactivate=NO;
  mirror.opaque=NO;mirror.backgroundColor=NSColor.clearColor;mirror.hasShadow=YES;mirror.level=panel.level+1;
  mirror.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
  mirror.contentView.wantsLayer=YES;mirror.contentView.layer.cornerRadius=10;
  mirror.contentView.layer.backgroundColor=NSColor.windowBackgroundColor.CGColor;
  NSInteger j=0;
  for(NSDictionary *row in entries){
   NSRect r=[row[@"rect"] rectValue];
   NSTextField *label=[NSTextField labelWithString:[@"   " stringByAppendingString:row[@"name"]]];
   label.tag=j++;label.drawsBackground=YES;label.lineBreakMode=NSLineBreakByTruncatingTail;
   label.frame=NSMakeRect(4,CGRectGetMaxY(box)-NSMaxY(r),box.size.width-8,r.size.height);
   [mirror.contentView addSubview:label];
  }
  [self paintMirror];[mirror orderFrontRegardless];lastGesture=@"触摸板菜单已接管";
 }
 AFTER(.12,[self watchMenu:token]);
}
-(void)confirmMirror{
 [self paintMirror];
 if(!hoverTitle.length){contextPending=NO;[self dropMirror];return;}
 [mirror orderOut:nil];
 if(![menuWindow isEqual:activeWindow(menuPID)]||!CGRectContainsPoint(menuFrame,anchor)||!anchorBelongsTo(anchor,menuWindow)){
  contextPending=NO;[self dropMirror];lastGesture=@"窗口已变化，取消";return;
 }
 resuming=YES;reopened=YES;
 NSUInteger serial=++menuSerial;
 pointer(kCGEventMouseMoved,anchor);pointer(kCGEventRightMouseDown,anchor);pointer(kCGEventRightMouseUp,anchor);
 AFTER(.18,if(serial!=self->menuSerial||![self sameContext])return;
  self->resuming=NO;pointer(kCGEventMouseMoved,self->contextPos);[self finishChoice];[self dropMirror]);
}
-(void)captureMenu:(NSUInteger)serial{
 if(serial!=menuSerial||![self sameContext])return;
 for(int j=0;j<4;j++){
  CGPoint q=CGPointMake(anchor.x+(j%2?-16:16),anchor.y+(j>=2?-14:14));
  id node=menuAt(q,menuPID,NO);if(node){sample=q;menuSeen=YES;[self cacheMenu:node];lastGesture=entries.count?@"已缓存菜单":@"未读取到菜单列表";return;}
 }
 lastGesture=@"菜单未提供辅助功能信息";
}
-(void)rememberHover{
 id menuEntry=menuAt(contextPos,menuPID,YES);
 hoverTitle=menuEntry?attr((__bridge AXUIElementRef)menuEntry,@"AXTitle"):nil;
}
-(void)finishChoice{
 if(![self sameContext])return;
 id menuEntry=menuAt(contextPos,menuPID,YES);
 contextPending=NO;
 AXUIElementRef el=(__bridge AXUIElementRef)menuEntry;
 NSString *title=attr(el,@"AXTitle");
 BOOL valid=menuEntry&&[attr(el,@"AXEnabled") boolValue]&&(!hoverTitle||[hoverTitle isEqual:title]);
 if(reopened&&(!hoverTitle.length||![hoverTitle isEqual:title]))valid=NO;
 if(valid&&AXUIElementPerformAction(el,kAXPressAction)==kAXErrorSuccess)lastGesture=@"已执行菜单项";
 else lastGesture=@"未匹配菜单项，已取消";
 hoverTitle=nil;menuWindow=nil;
}
-(void)resumeMenu:(NSUInteger)serial{
 if(serial!=menuSerial||![self sameContext]||peak>1)return;
 if(menuSeen&&!menuAt(sample,menuPID,NO)){
  if(!menuWindow||![menuWindow isEqual:activeWindow(menuPID)]||!CGRectContainsPoint(menuFrame,anchor)||!anchorBelongsTo(anchor,menuWindow)){
   contextPending=NO;lastGesture=@"原窗口已变化";return;
  }
  // Only replay once per new contact and only at the original anchor.
  reopened=YES;lastGesture=@"正在恢复菜单";
  pointer(kCGEventMouseMoved,anchor);
  pointer(kCGEventRightMouseDown,anchor);pointer(kCGEventRightMouseUp,anchor);
  AFTER(.15,if(serial!=self->menuSerial||![self sameContext])return;
   if(!menuAt(self->sample,self->menuPID,NO)){self->contextPending=NO;self->lastGesture=@"菜单恢复失败";return;}
   self->resuming=NO;self->lastGesture=@"菜单已恢复";
   pointer(kCGEventMouseMoved,self->contextPos);
   if(self->chooseLater)[self finishChoice];else if(!self->fingers.count)[self rememberHover];);
 }else{
  resuming=NO;
  if(chooseLater)[self finishChoice];else {pointer(kCGEventMouseMoved,contextPos);if(!fingers.count)[self rememberHover];}
 }
}
-(void)beginContext:(CGPoint)pos{
 [self dropMirror];sessionToken++;
 menuPID=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 menuWindow=activeWindow(menuPID);menuFrame=CGRectZero;
 AXUIElementRef win=(__bridge AXUIElementRef)menuWindow;
 CGPoint origin;CGSize size;
 id xy=attr(win,@"AXPosition"),wh=attr(win,@"AXSize");
 if(xy&&wh&&AXValueGetValue((__bridge AXValueRef)xy,kAXValueCGPointType,&origin)&&AXValueGetValue((__bridge AXValueRef)wh,kAXValueCGSizeType,&size))menuFrame=CGRectMake(origin.x,origin.y,size.width,size.height);
 menuSeen=resuming=chooseLater=reopened=NO;hoverTitle=nil;
 anchor=contextPos=pos;contextTime=padTime;contextPending=YES;
 NSUInteger serial=++menuSerial;
 if(!sendRightClick()){pointer(kCGEventRightMouseDown,pos);pointer(kCGEventRightMouseUp,pos);}
 NSUInteger token=sessionToken;
 AFTER(.08,[self captureMenu:serial]);
 AFTER(.19,[self watchMenu:token]);
 AFTER(.35,if(!self->menuSeen)[self captureMenu:serial]);
}
-(int)nextClickCountAt:(CGPoint)p now:(double)now{
 if(now-lastClickTime<=.45&&hypot(p.x-lastClickPos.x,p.y-lastClickPos.y)<=14.0)clickCount=MIN(3,clickCount+1);
 else clickCount=1;
 lastClickTime=now;lastClickPos=p;
 return clickCount;
}
-(void)releasePad{
 if(dragging)pointerClick(kCGEventLeftMouseUp,dragPos,1);
 if(leftBtnDown)pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));
 dragging=NO;leftBtnDown=NO;leftBtnTouchId=nil;leftBtnTravel=0;peak=0;[fingers removeAllObjects];[nativeRole removeAllObjects];
}
-(void)padBtnLeftDown{
 double now=NSProcessInfo.processInfo.systemUptime;
 padTime=now;clickSerial++;
 if(contextPending&&[self sameContext]){
  if(mirror){if(!resuming)[self confirmMirror];}
  else if(resuming)chooseLater=YES;else [self finishChoice];
  return;
 }
 contextPending=NO;[self dropMirror];
 if(dragging){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
 if(leftBtnDown){pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));leftBtnDown=NO;}
 CGPoint pos=clampCursor(cursor());
 int c=[self nextClickCountAt:pos now:now];
 dragPos=pos;leftBtnDown=YES;leftBtnTravel=0;
 lastGesture=c>1?[NSString stringWithFormat:@"左键%d连击",c]:@"左键按下";
 pointerClick(kCGEventLeftMouseDown,pos,c);
}
static double padScaleForLevel(NSInteger lv){
 static const double scales[]={0.6,0.8,1.0,1.35,1.75};
 if(lv<0)lv=0;if(lv>4)lv=4;
 return scales[lv];
}
-(RimeBridge*)ensureRime{
 if(!rime){
  NSString *rimeShared=[[NSBundle.mainBundle resourcePath] stringByAppendingPathComponent:@"rime"];
  NSString *rimeUser=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/NotAKeyboardNative/rime"];
  rime=[[RimeBridge alloc] initWithSharedDir:rimeShared userDir:rimeUser];
 }
 return rime;
}
-(void)openUserDict:(id)s{
 [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:[[self ensureRime] userPhrasePath]]];
}
-(void)reloadUserDict:(id)s{
 if(!rime)return;
 __weak App *weak=self;
 dispatch_async(ioQueue,^{
  App *a=weak;if(!a)return;
  [a->rime redeploy];
  dispatch_async(dispatch_get_main_queue(),^{
   App *m=weak;if(!m)return;
   [m->kbView clearComposition];
  });
 });
}
-(void)setPadSpeed:(id)sender{
 NSInteger lv=2;
 if([sender isKindOfClass:NSMenuItem.class])lv=((NSMenuItem*)sender).tag;
 else if([sender isKindOfClass:NSSegmentedControl.class])lv=((NSSegmentedControl*)sender).selectedSegment;
 if(lv<0)lv=0;if(lv>4)lv=4;
 [D setInteger:lv forKey:@"padSpeed"];
 if(prefs.visible)[self settings:nil];
}
-(void)padBtnLeftMove:(CGPoint)delta{
 if(!leftBtnDown)return;
 double now=NSProcessInfo.processInfo.systemUptime;
 padTime=now;clickSerial++;
 double step=hypot(delta.x,delta.y);
 leftBtnTravel+=step;
 if(leftBtnTravel<2.5)return;
 double gain=(step<=2.5?1.0:(1.0+MIN(1.8,(step-2.5)*0.12)))*padScaleForLevel([D integerForKey:@"padSpeed"]);
 double dx=delta.x*gain,dy=delta.y*gain;
 CGPoint next=clampCursor(CGPointMake(dragPos.x+dx,dragPos.y+dy));
 double adx=next.x-dragPos.x,ady=next.y-dragPos.y;
 dragPos=next;
 lastGesture=@"左键拖动";
 pointerDelta(kCGEventLeftMouseDragged,dragPos,MAX(1,clickCount),adx,ady);
}
-(void)padBtnLeftUp{
 padTime=NSProcessInfo.processInfo.systemUptime;clickSerial++;
 if(leftBtnDown){
  pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));
  leftBtnDown=NO;leftBtnTravel=0;
  lastGesture=@"左键点按";
 }
}
-(void)padBtnRightClick{
 padTime=NSProcessInfo.processInfo.systemUptime;clickSerial++;
 if(leftBtnDown){pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));leftBtnDown=NO;}
 if(dragging){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
 CGPoint pos=clampCursor(cursor());
 lastGesture=@"右键菜单";
 [self beginContext:pos];
}
-(void)padBtn:(NSDictionary*)b{
 NSString *btn=b[@"btn"],*phase=b[@"phase"];
 if([btn isEqual:@"left"]){
  if([phase isEqual:@"down"])[self padBtnLeftDown];
  else if([phase isEqual:@"up"])[self padBtnLeftUp];
 }else if([btn isEqual:@"right"]&&[phase isEqual:@"click"]){
  [self padBtnRightClick];
 }
}
-(void)padTouchId:(NSNumber*)i phase:(NSString*)phase point:(NSPoint)now{
 padTime=NSProcessInfo.processInfo.systemUptime;clickSerial++;
 if(contextPending&&![self sameContext]){contextPending=NO;[self releasePad];return;}
 if([phase isEqual:@"cancel"]){menuSerial++;contextPending=NO;[self releasePad];return;}
 if([phase isEqual:@"down"]){
  if(!fingers.count){recent=padTime;travel=0;peak=0;}
  fingers[i]=[NSValue valueWithPoint:now];peak=MAX(peak,fingers.count);maxTouches=MAX(maxTouches,peak);
  if(contextPending&&peak==1&&!entries.count){
   resuming=YES;chooseLater=NO;reopened=NO;
   NSUInteger serial=++menuSerial;
   AFTER(.055,[self resumeMenu:serial]);
  }else if(contextPending&&peak>1){menuSerial++;resuming=NO;}
  if(fingers.count==3){dragPos=clampCursor(cursor());travel=0;}
  if(peak>3&&dragging){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
  return;
 }
 if(!fingers[i])return;
 if([phase isEqual:@"up"]){
  [fingers removeObjectForKey:i];
  if(dragging&&fingers.count<3){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
  if(!fingers.count&&!leftBtnDown&&travel<15&&padTime-recent<.42){
   BOOL right=peak==2&&preference(@"TrackpadRightClick",preference(@"com.apple.trackpad.enableSecondaryClick",YES));
   if(contextPending&&peak==1){
    if(!mirror&&entries.count&&!menuAt(sample,menuPID,NO)){
     NSUInteger serial=menuSerial;
     AFTER(.17,if(serial==self->menuSerial&&self->mirror&&[self sameContext]&&!self->resuming&&!self->fingers.count)[self confirmMirror]);
     return;
    }
    if(mirror){if(!resuming)[self confirmMirror];}
    else if(resuming)chooseLater=YES;else [self finishChoice];
    return;
   }
   if(right||(peak==1&&preference(@"Clicking",preference(@"com.apple.mouse.tapBehavior",YES)))){
    CGPoint pos=clampCursor(cursor());
    if(right){lastGesture=@"辅助点按";[self beginContext:pos];}
    else {
     int c=[self nextClickCountAt:pos now:padTime];
     lastGesture=c>1?[NSString stringWithFormat:@"轻点%d连击",c]:@"轻点";
     pointerClick(kCGEventLeftMouseDown,pos,c);pointerClick(kCGEventLeftMouseUp,pos,c);
    }
   }
  }
  if(!mirror&&!fingers.count&&peak==1&&contextPending&&!resuming)[self rememberHover];
  return;
 }
 NSPoint prev=[fingers[i] pointValue];fingers[i]=[NSValue valueWithPoint:now];
 if(peak!=fingers.count)return;
 double dx=(now.x-prev.x)/peak,dy=(now.y-prev.y)/peak;
 double step=hypot(dx,dy);
 travel+=step;
 if(peak==2&&travel>=10&&!contextPending&&padTime-recent>.075){
  int dir=[D objectForKey:@"com.apple.swipescrolldirection"]&&![D boolForKey:@"com.apple.swipescrolldirection"]?-1:1;
  CGEventRef e=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,2,(int)round(dy*dir),(int)round(dx*dir));
  if(e){CGEventPost(kCGHIDEventTap,e);CFRelease(e);}
 }else if(peak==1||peak==3){
  if(peak==3)contextPending=NO;
  double gain=(step<=2.5?1.0:(1.0+MIN(1.8,(step-2.5)*0.12)))*padScaleForLevel([D integerForKey:@"padSpeed"]);
  dx*=gain;dy*=gain;
  BOOL isDrag=(peak==3)||(peak==1&&leftBtnDown);
  CGPoint pos=isDrag?dragPos:(contextPending?contextPos:cursor());
  if(peak==3&&!dragging){
   if(travel<2)return;
   if(!preference(@"TrackpadThreeFingerDrag",NO)){lastGesture=@"未读取到三指拖移开关";return;}
   lastGesture=@"三指拖选";
   pos=clampCursor(pos);dragPos=pos;
   pointerClick(kCGEventLeftMouseDown,pos,1);dragging=YES;
  }
  if(contextPending&&(travel<5||(mirror&&resuming)))return;
  CGPoint next=clampCursor(CGPointMake(pos.x+dx,pos.y+dy));
  double adx=next.x-pos.x,ady=next.y-pos.y;
  if(isDrag)dragPos=next;
  if(contextPending){contextPos=next;contextTime=padTime;if(mirror){[self paintMirror];return;}if(resuming)return;}
  if(leftBtnDown&&peak==1)lastGesture=@"左键拖动";
  pointerDelta(isDrag?kCGEventLeftMouseDragged:kCGEventMouseMoved,next,leftBtnDown?MAX(1,clickCount):1,adx,ady);
 }
}
-(void)pad:(NSDictionary*)b{
 [self padTouchId:b[@"id"] phase:b[@"phase"] point:NSMakePoint([b[@"x"] doubleValue],[b[@"y"] doubleValue])];
}
#pragma mark - NativeKeyboardDelegate

-(void)kbEmitKey:(NSString*)k mods:(NSArray<NSString*>*)mods isText:(BOOL)isText{
 if(!panel.visible||sessionLocked)return;
 contextPending=NO;[self dropMirror];
 key(k,mods,isText);
}
-(NSDictionary*)kbRimeAction:(NSString*)op value:(NSString*)val index:(NSInteger)idx{
 RimeBridge *rb=[self ensureRime];
 if(!rb)return nil;
 contextPending=NO;[self dropMirror];
 NSDictionary *res=nil;
 if([op isEqual:@"pick"])res=[rb selectCandidate:idx];
 else if([op isEqual:@"delete"])res=[rb deleteCandidate:idx];
 else if([op isEqual:@"syl"])res=[rb lockSyllable:val];
 else res=[rb processInput:op value:val];
 NSString *commit=res[@"commit"];
 if([commit isKindOfClass:NSString.class]&&commit.length>0)key(commit,nil,YES);
 return res;
}
-(void)kbSwitchMode:(NSInteger)m{
 minimized=NO;[rime resetState];[D setBool:NO forKey:@"padOnly"];[D setInteger:m forKey:[self slot]];[self place];
}
-(void)kbSetPadStyle:(NSInteger)st{
 minimized=NO;if(st==2)[rime resetState];[D setBool:(st==2) forKey:@"padOnly"];[D setBool:(st==1) forKey:@"floatPad"];[self place];
}
-(void)kbToggleLock{[self pin:nil];}
-(void)kbOpenSettings{[self settings:nil];}
-(void)kbToggleBall{if(minimized)[self exitBall];else [self enterBall];}
-(void)kbHide{[self hide];}
-(void)kbSleep{[self hide];[NSTask launchedTaskWithExecutableURL:[NSURL fileURLWithPath:@"/usr/bin/pmset"] arguments:@[@"sleepnow"] error:nil terminationHandler:nil];}
-(void)kbSwitchLanguage{
 TISInputSourceRef current=TISCopyCurrentKeyboardInputSource();
 BOOL zh=!chinese(current);if(current)CFRelease(current);
 BOOL ok=selectLang(zh);
 AFTER(.15,TISInputSourceRef actual=TISCopyCurrentKeyboardInputSource();
  BOOL matched=actual&&chinese(actual)==zh;
  if(actual)CFRelease(actual);
  NSString *msg=(ok&&matched)?(zh?@"中文输入源":@"英文输入源"):(zh?@"请在系统键盘设置添加简体拼音":@"请在系统键盘设置添加 ABC");
  [self->kbView showToast:msg duration:(ok&&matched)?1.2:3.0];);
}
-(void)kbPlaySound{[[NSSound soundNamed:@"Tink"] play];}
-(void)kbDragBy:(CGPoint)d{
 NSRect f=NSScreen.screens.firstObject.visibleFrame,r=panel.frame;
 r.origin.x+=d.x;r.origin.y-=d.y;
 r=NSConstrainRect(r,f);[panel setFrame:r display:YES];[D setObject:NSStringFromRect(r) forKey:[self frameName]];
}
-(void)kbResizeBy:(CGPoint)d{
 NSRect f=NSScreen.screens.firstObject.visibleFrame,r=panel.frame;
 CGFloat top=NSMaxY(r);
 CGFloat minW=ON(padOnly)?300:(mode==4?520:390);
 CGFloat minH=ON(padOnly)?180:240;
 r.size.width=MAX(minW,MIN(NSMaxX(f)-r.origin.x,r.size.width+d.x));
 r.size.height=MAX(minH,MIN(top-f.origin.y,r.size.height+d.y));
 r.origin.y=top-r.size.height;
 r=NSConstrainRect(r,f);[panel setFrame:r display:YES];[D setObject:NSStringFromRect(r) forKey:[self frameName]];
}
-(void)kbSetHeight:(CGFloat)height{
 if(mode>3)return;
 NSRect f=NSScreen.screens.firstObject.visibleFrame,r=panel.frame;
 r.size.height=round(MAX(.28*f.size.height,MIN(.72*f.size.height,height)));
 CGFloat padY=8;
 r.origin.y=atTop?NSMaxY(f)-r.size.height-padY:f.origin.y+padY;
 [panel setFrame:r display:YES];
 NSString *hk=[[self slot] stringByAppendingString:(mode==1?@"Height":@"SplitHeight")];
 [D setDouble:r.size.height/f.size.height forKey:hk];
}
-(void)kbSaveRecentSyms:(NSArray<NSString*>*)list{
 if(list)[D setObject:list forKey:@"recentSyms"];
}
-(void)kbPadLayoutChanged:(CGRect)pad left:(CGRect)left right:(CGRect)right soloBtn:(CGRect)soloBtn resize:(CGRect)resize{
 padRect=pad;padLeftRect=left;padRightRect=right;padSoloBtnRect=soloBtn;padResizeRect=resize;
}
-(void)change:(id)s{
 NSString*k=[s isKindOfClass:NSMenuItem.class]?[s representedObject]:[s identifier];
 if([k isEqual:@"floatPad"]||[k isEqual:@"padOnly"]){
  [self releasePad];
  if(mode<4)[D setInteger:mode==3?5:4 forKey:[self slot]];
  if([k isEqual:@"floatPad"]&&ON(padOnly)){[D setBool:NO forKey:@"padOnly"];[D setBool:YES forKey:@"floatPad"];}
  else [D setBool:![D boolForKey:k] forKey:k];
  [self show];return;
 }
 if([k isEqual:@"bypass"]){ignorePhysical=!ignorePhysical;if(physical&&!ignorePhysical)[self hide];return;}
 if([k isEqual:@"login"]){
  NSError *err=nil;SMAppService *service=SMAppService.mainAppService;
  if(service.status==SMAppServiceStatusEnabled)[service unregisterAndReturnError:&err];else [service registerAndReturnError:&err];
  if(err)[[NSAlert alertWithError:err] runModal];
 }else{
  [D setBool:![D boolForKey:k] forKey:k];
  if([k isEqual:@"closeOther"]) [self syncOther:ON(closeOther)];
 }
 [self place];if(prefs.visible)[self settings:nil];
}
-(void)reset:(id)s{minimized=NO;for(NSString*k in @[@"LHeight",@"PHeight",@"LSplitHeight",@"PSplitHeight",@"LBallPos",@"PBallPos",@"L4",@"L5",@"P4",@"P5",@"L4plus",@"L5plus",@"P4plus",@"P5plus",@"L4only",@"L5only",@"P4only",@"P5only"])[D removeObjectForKey:k];[self place];}
-(void)quit:(id)s{[NSApp terminate:nil];}
-(void)loginKeyboard:(id)sender{
 openURL(@"x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension");
}
-(NSMenu*)menu{
 NSMenu*m=[[NSMenu alloc]initWithTitle:@"NotAKeyboard"];
 void (^add)(NSString*,SEL,NSString*,BOOL)=^(NSString*t,SEL a,NSString*k,BOOL on){
  NSMenuItem*j=[m addItemWithTitle:t action:a keyEquivalent:@""];j.target=self;j.representedObject=k;j.state=on;
 };
 [m addItemWithTitle:[NSString stringWithFormat:@"Native 18 · %@ · %@",ready?@"界面就绪":@"界面未就绪",AXIsProcessTrusted()?@"已授权":@"需辅助功能授权"] action:nil keyEquivalent:@""];
 add(panel.visible&&!minimized&&!behind?@"隐藏键盘":@"显示键盘",@selector(toggle:),nil,NO);
 add(minimized?@"从悬浮球展开":@"缩成悬浮球",@selector(toggleBall:),nil,minimized);
 [m addItemWithTitle:[@"右键 · " stringByAppendingString:rightStatus?:@"CGEvent"] action:nil keyEquivalent:@""];
 add(@"登录窗口 · 系统辅助功能键盘设置…",@selector(loginKeyboard:),nil,NO);
 add(@"锁定键盘",@selector(pin:),nil,locked);
 [m addItemWithTitle:[NSString stringWithFormat:@"输入检测 · %@   /   %@",lastHit?:@"等待点按",lastGesture?:@"等待手势"] action:nil keyEquivalent:@""];
 [m addItemWithTitle:[NSString stringWithFormat:@"触摸板最多检测到 %lu 指 · 三指拖移%@ · 双指辅助点按%@",(unsigned long)maxTouches,preference(@"TrackpadThreeFingerDrag",NO)?@"开":@"关",preference(@"TrackpadRightClick",preference(@"com.apple.trackpad.enableSecondaryClick",NO))?@"开":@"关"] action:nil keyEquivalent:@""];
 if(physical){
  NSString *kind=[sourceKind isEqual:@"cover"]?@"磁吸":([sourceKind isEqual:@"usb"]?@"USB":@"蓝牙");
  [m addItemWithTitle:[NSString stringWithFormat:@"检测到%@键盘",kind] action:nil keyEquivalent:@""];
  add(@"临时忽略实体键盘（重启应用后重置）",@selector(change:),@"bypass",ignorePhysical);
 }
 [m addItem:NSMenuItem.separatorItem];NSInteger i=0;
 for(NSString*t in @[@"标准 26 键",@"分离 26 键",@"分离 9 键",@"悬浮 26 键",@"悬浮 9 键"]){
  ++i;add(t,@selector(mode:),nil,i==mode);m.itemArray.lastObject.tag=i;
 }
 [m addItem:NSMenuItem.separatorItem];
 add(@"悬浮键盘附带触摸板",@selector(change:),@"floatPad",mode>=4&&ON(floatPad)&&!ON(padOnly));
 add(@"仅显示悬浮触摸板",@selector(change:),@"padOnly",mode>=4&&ON(padOnly));
 NSMenuItem *spdRoot=[m addItemWithTitle:@"触摸板灵敏度" action:nil keyEquivalent:@""];
 NSMenu *spdMenu=[[NSMenu alloc]initWithTitle:@"触摸板灵敏度"];
 NSInteger curSpd=[D integerForKey:@"padSpeed"];
 NSArray *spdLabels=@[@"极慢 (0.6×)",@"较慢 (0.8×)",@"标准 (1.0×)",@"较快 (1.35×)",@"极快 (1.75×)"];
 for(NSInteger k=0;k<5;k++){
  NSMenuItem *si=[spdMenu addItemWithTitle:spdLabels[k] action:@selector(setPadSpeed:) keyEquivalent:@""];
  si.target=self;si.tag=k;si.state=(k==curSpd);
 }
 spdRoot.submenu=spdMenu;
 NSMenuItem *thRoot=[m addItemWithTitle:@"键盘外观" action:nil keyEquivalent:@""];
 NSMenu *thMenu=[[NSMenu alloc]initWithTitle:@"键盘外观"];
 NSInteger curTh=[D integerForKey:@"theme"];
 NSArray *thLabels=@[@"跟随系统",@"浅色",@"深色",@"毛玻璃"];
 for(NSInteger k=0;k<thLabels.count;k++){
  NSMenuItem *ti=[thMenu addItemWithTitle:thLabels[k] action:@selector(setThemeMode:) keyEquivalent:@""];
  ti.target=self;ti.tag=k;ti.state=(k==curTh);
 }
 thRoot.submenu=thMenu;
 add(@"自动避让输入框",@selector(change:),@"avoid",ON(avoid));
 add(@"显示功能键行（26 键）",@selector(change:),@"fn",ON(fn));
 add(@"关闭其他软键盘",@selector(change:),@"closeOther",ON(closeOther));
 [m addItem:NSMenuItem.separatorItem];
 add(@"打开自定义词库…",@selector(openUserDict:),nil,NO);
 add(@"重载自定义词库",@selector(reloadUserDict:),nil,NO);
 [m addItem:NSMenuItem.separatorItem];add(@"设置…",@selector(settings:),nil,NO);add(@"关于 NotAKeyboard",@selector(about:),nil,NO);
 add(@"退出 NotAKeyboard",@selector(quit:),nil,NO);return m;
}
-(NSMenu*)applicationDockMenu:(NSApplication*)a{return [self menu];}
-(void)status:(id)s{
 NSEvent*e=NSApp.currentEvent;
 if(e.type==NSEventTypeRightMouseUp||(e.modifierFlags&NSEventModifierFlagControl)){
  [[self menu] popUpMenuPositioningItem:nil atLocation:NSMakePoint(0,item.button.bounds.size.height) inView:item.button];
 }else [self toggle:nil];
}
-(void)longPress:(NSPressGestureRecognizer*)g{if(g.state==NSGestureRecognizerStateBegan)[[self menu] popUpMenuPositioningItem:nil atLocation:NSMakePoint(0,28) inView:item.button];}
-(BOOL)applicationShouldHandleReopen:(NSApplication*)app hasVisibleWindows:(BOOL)v{[self toggle:nil];return NO;}
-(NSWindow*)window:(NSString*)name width:(CGFloat)w height:(CGFloat)h{
 NSWindow*x=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,w,h) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
 x.title=name;x.releasedWhenClosed=NO;x.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];[x center];return x;
}
-(void)link:(id)s{openURL(@"https://github.com/Vam-lzy");}
-(void)about:(id)s{
 if(!about){
  about=[self window:@"关于 NotAKeyboard" width:520 height:468];
  NSImageView*i=[NSImageView imageViewWithImage:NSApp.applicationIconImage];i.frame=NSMakeRect(180,312,160,150);[about.contentView addSubview:i];
  NSArray*lines=@[@"NotAKeyboard",@"版本 V0.2",@"为平板上的 macOS 设计的触控键盘。",@"支持全键盘与九宫格拼音，可分离、悬浮。",@"用分离键盘中央的触摸板控制指针，",@"长按睡眠键 1 秒即可让 Mac 睡眠。",@"@Vam-lzy"];
  int y[]={266,233,188,157,126,95,50};
  for(int j=0;j<7;j++){NSTextField*l=[NSTextField labelWithString:lines[j]];l.alignment=NSTextAlignmentCenter;l.font=j?[NSFont systemFontOfSize:17]:[NSFont boldSystemFontOfSize:33];l.frame=NSMakeRect(5,y[j],510,j?26:43);[about.contentView addSubview:l];}
  NSButton *link=[NSButton buttonWithTitle:@"https://github.com/Vam-lzy  ↗" target:self action:@selector(link:)];link.bordered=NO;link.contentTintColor=NSColor.linkColor;link.frame=NSMakeRect(70,14,380,32);[about.contentView addSubview:link];
 }
 [NSApp activateIgnoringOtherApps:YES];[about makeKeyAndOrderFront:nil];
}
-(void)access:(id)s{openURL(@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility");}
-(void)track:(id)s{openURL(@"x-apple.systempreferences:com.apple.preference.trackpad");}
-(void)opacity:(NSSlider*)s{panel.alphaValue=s.doubleValue;[D setDouble:s.doubleValue forKey:@"alpha"];}
-(void)glassChanged:(NSSlider*)slider{
 [D setInteger:slider.integerValue forKey:slider.identifier];
 NSTextField *value=(NSTextField*)[slider.superview viewWithTag:slider.tag+10];
 value.stringValue=[NSString stringWithFormat:@"%ld%%",(long)slider.integerValue];
 if([slider.identifier isEqual:@"glassBlur"])glass.alphaValue=slider.integerValue/100.0;
 else [kbView setNeedsDisplay:YES];
}
-(void)settings:(id)s{
 if(!prefs)prefs=[self window:@"NotAKeyboard 设置" width:620 height:676];
 NSView*v=prefs.contentView;for(NSView*x in v.subviews.copy)[x removeFromSuperview];
 NSArray *items=@[@[@"login",@"登录后启动"],@[@"avoid",@"自动避让输入框"],@[@"fn",@"显示 F1 – F12 功能键行（26 键）"],@[@"sound",@"按键音"],@[@"closeOther",@"关闭其他软键盘"]];
 int y=628;
 for(NSArray*a in items){
  NSSwitch*w=[[NSSwitch alloc]initWithFrame:NSMakeRect(540,y,52,30)];w.identifier=a[0];w.state=[a[0] isEqual:@"login"]?SMAppService.mainAppService.status==SMAppServiceStatusEnabled:[D boolForKey:a[0]];w.target=self;w.action=@selector(change:);[v addSubview:w];
  NSTextField*l=[NSTextField labelWithString:a[1]];l.font=[NSFont systemFontOfSize:16];l.frame=NSMakeRect(25,y+3,500,24);[v addSubview:l];y-=40;
 }
 NSTextField *thLbl=[NSTextField labelWithString:@"键盘外观"];thLbl.font=[NSFont systemFontOfSize:16];thLbl.frame=NSMakeRect(25,y+2,130,24);[v addSubview:thLbl];
 NSSegmentedControl *thSeg=[NSSegmentedControl segmentedControlWithLabels:@[@"跟随系统",@"浅色",@"深色",@"毛玻璃"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(setThemeMode:)];
 thSeg.frame=NSMakeRect(170,y,422,28);thSeg.selectedSegment=MAX(0,MIN(3,[D integerForKey:@"theme"]));[v addSubview:thSeg];y-=40;
 NSTextField *spdLbl=[NSTextField labelWithString:@"触摸板灵敏度"];spdLbl.font=[NSFont systemFontOfSize:16];spdLbl.frame=NSMakeRect(25,y+2,130,24);[v addSubview:spdLbl];
 NSSegmentedControl *seg=[NSSegmentedControl segmentedControlWithLabels:@[@"极慢",@"较慢",@"标准",@"较快",@"极快"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(setPadSpeed:)];
 seg.frame=NSMakeRect(170,y,422,28);seg.selectedSegment=MAX(0,MIN(4,[D integerForKey:@"padSpeed"]));[v addSubview:seg];y-=40;
 NSTextField *opLbl=[NSTextField labelWithString:@"键盘不透明度"];opLbl.font=[NSFont systemFontOfSize:16];opLbl.frame=NSMakeRect(25,y+2,130,24);[v addSubview:opLbl];
 NSSlider*sl=[NSSlider sliderWithValue:panel.alphaValue minValue:.55 maxValue:1 target:self action:@selector(opacity:)];sl.frame=NSMakeRect(170,y+1,422,26);[v addSubview:sl];y-=40;
 if([D integerForKey:@"theme"]==3){
  NSInteger i=0;
  for(NSString *key in @[@"glassBlur",@"glassClear"]){
   NSTextField *label=[NSTextField labelWithString:i?@"玻璃透明度":@"模糊强度"];
   label.font=[NSFont systemFontOfSize:16];label.frame=NSMakeRect(25,y+2,130,24);[v addSubview:label];
   NSSlider *slider=[NSSlider sliderWithValue:[D integerForKey:key] minValue:0 maxValue:100 target:self action:@selector(glassChanged:)];
   slider.continuous=YES;slider.identifier=key;slider.tag=300+i;slider.frame=NSMakeRect(170,y,362,26);
   [slider setAccessibilityLabel:label.stringValue];[v addSubview:slider];
   NSTextField *percent=[NSTextField labelWithString:[NSString stringWithFormat:@"%ld%%",(long)slider.integerValue]];
   percent.tag=slider.tag+10;percent.alignment=NSTextAlignmentRight;percent.frame=NSMakeRect(535,y+3,55,22);
   [v addSubview:percent];y-=38;i++;
  }
 }
 NSArray*notes=@[@"九键采用 Rime + 雾凇拼音引擎，自动学习词频；自定义短语位于 Application Support/NotAKeyboardNative/rime/custom_phrase_t9.txt。",(physical&&!ignorePhysical)?@"已连接实体键盘 · 仅允许手动打开":@"蓝牙或磁吸键盘接入时解除锁定并收起。",@"始终保留 macOS 系统键盘。横竖屏分别记忆布局、悬浮位置与悬浮球位置。"];
 for(NSString*t in notes){NSTextField*l=[NSTextField labelWithString:t];l.textColor=NSColor.secondaryLabelColor;l.font=[NSFont systemFontOfSize:12.5];l.frame=NSMakeRect(25,y+2,575,20);[v addSubview:l];y-=26;}
 NSArray *row1N=@[@"打开自定义词库",@"重载词库",@"恢复键盘尺寸"];
 int j=0;for(NSString*k in @[@"openUserDict:",@"reloadUserDict:",@"reset:"]){
  NSButton*b=[NSButton buttonWithTitle:row1N[j] target:self action:NSSelectorFromString(k)];b.frame=NSMakeRect(22+194*j++,96,184,34);[v addSubview:b];}
 NSArray *row2N=@[@"系统触控板设置",@"辅助功能授权",@"关于"];
 j=0;for(NSString*k in @[@"track:",@"access:",@"about:"]){
  NSButton*b=[NSButton buttonWithTitle:row2N[j] target:self action:NSSelectorFromString(k)];b.frame=NSMakeRect(22+194*j++,54,184,34);[v addSubview:b];}
 NSTextField*msg=[NSTextField labelWithString:AXIsProcessTrusted()?@"辅助功能已授权":@"请在系统设置中允许辅助功能，然后退出并重新打开应用。"];msg.frame=NSMakeRect(25,18,575,24);[v addSubview:msg];
 [NSApp activateIgnoringOtherApps:YES];[prefs makeKeyAndOrderFront:nil];
}
-(void)secure:(NSNotification*)n{sessionLocked=YES;closeRightDevice();[kbView cancelAllTouches];[self watchEditor];[self hide];}
-(void)awake:(NSNotification*)n{sessionLocked=NO;startRightDevice();if(ON(closeOther))[self syncOther:YES];[self watchEditor];[self checkHardware];}
-(void)applicationDidFinishLaunching:(NSNotification*)note{
 [D registerDefaults:@{@"avoid":@YES,@"fn":@YES,@"alpha":@1,@"L":@1,@"P":@1,@"padSpeed":@2,@"glassBlur":@82,@"glassClear":@65}];
 fingers=[NSMutableDictionary new];
 nativeRole=[NSMutableDictionary new];
 ioQueue=dispatch_queue_create("com.vamlzy.notakeyboard.io",DISPATCH_QUEUE_SERIAL);
 codes=@{@"A":@0,@"S":@1,@"D":@2,@"F":@3,@"H":@4,@"G":@5,@"Z":@6,@"X":@7,@"C":@8,@"V":@9,@"B":@11,@"Q":@12,@"W":@13,@"E":@14,@"R":@15,@"Y":@16,@"T":@17,@"1":@18,@"2":@19,@"3":@20,@"4":@21,@"6":@22,@"5":@23,@"=":@24,@"9":@25,@"7":@26,@"-":@27,@"8":@28,@"0":@29,@"]":@30,@"O":@31,@"U":@32,@"[":@33,@"I":@34,@"P":@35,@"↵":@36,@"L":@37,@"J":@38,@"'":@39,@"K":@40,@";":@41,@"\\":@42,@",":@43,@"/":@44,@"N":@45,@"M":@46,@".":@47,@"⇥":@48,@"空格":@49,@"~":@50,@"⌫":@51,@"⌦":@117,@"esc":@53,@"F1":@122,@"F2":@120,@"F3":@99,@"F4":@118,@"F5":@96,@"F6":@97,@"F7":@98,@"F8":@100,@"F9":@101,@"F10":@109,@"F11":@103,@"F12":@111,@"←":@123,@"→":@124,@"↓":@125,@"↑":@126};
 panel=[[Panel alloc]initWithContentRect:NSMakeRect(0,0,920,400) styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
 panel.backgroundColor=NSColor.clearColor;panel.opaque=NO;panel.hasShadow=YES;panel.hidesOnDeactivate=NO;panel.level=NSFloatingWindowLevel+3;panel.alphaValue=[D doubleForKey:@"alpha"];
 panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorStationary;
 glass=[[NSVisualEffectView alloc]initWithFrame:panel.contentView.bounds];
 glass.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
 glass.blendingMode=NSVisualEffectBlendingModeBehindWindow;
 glass.state=NSVisualEffectStateActive;
 glass.wantsLayer=YES;glass.layer.masksToBounds=YES;
 [panel.contentView addSubview:glass];
 kbView=[[NativeKeyboardView alloc]initWithFrame:panel.contentView.bounds];
 kbView.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
 kbView.delegate=self;
 NSArray *rec=[D arrayForKey:@"recentSyms"];
 if(rec.count)[kbView setRecentSymbols:rec];
 [panel.contentView addSubview:kbView];
 Surface *surface=[[Surface alloc]initWithFrame:panel.contentView.bounds];surface.autoresizingMask=kbView.autoresizingMask;
 Fingers *g=[[Fingers alloc]initWithTarget:nil action:nil];g.allowedTouchTypes=NSTouchTypeMaskDirect;g.delaysPrimaryMouseButtonEvents=YES;[surface addGestureRecognizer:g];[panel.contentView addSubview:surface];
 __weak App*weak=self;
 surface.input=^(NSInteger i,NSString*p,NSPoint n){
  App*a=weak;if(!a)return;
  double now=NSProcessInfo.processInfo.systemUptime;
  if(i==-1){
   if(([a sameContext]&&now-a->lastDirect<.6)||now-a->lastDirect<.35)return;
   if([p isEqual:@"down"])a->mouseActive=YES;
   if(!a->mouseActive)return;
   if([p isEqual:@"up"])a->mouseActive=NO;
  }else{
   a->lastDirect=now;
   if(a->mouseActive){a->mouseActive=NO;[a->kbView cancelAllTouches];}
   if(i==-2){
    if(a->nativeRole.count||a->leftBtnDown||a->dragging){
     [a releasePad];
     [a->kbView setPadButton:@"padLeft" pressed:NO];
     [a->kbView setPadButton:@"padRight" pressed:NO];
    }
    [a->kbView cancelAllTouches];return;
   }
  }
  a->clickSerial++;
  NSNumber *tid=@(i);
  if(a->minimized){
   NSPoint screenPt=[a->panel convertPointToScreen:NSMakePoint(n.x,a->panel.frame.size.height-n.y)];
   if([p isEqual:@"down"]){
    a->ballTouchId=tid;a->ballDragStart=screenPt;a->ballStartOrigin=a->panel.frame.origin;a->ballMoved=NO;
    [a->kbView setBallActive:YES];
   }else if([a->ballTouchId isEqual:tid]){
    if([p isEqual:@"move"]){
     double dx=screenPt.x-a->ballDragStart.x,dy=screenPt.y-a->ballDragStart.y;
     if(!a->ballMoved&&hypot(dx,dy)>6)a->ballMoved=YES;
     if(a->ballMoved){
      NSRect f=NSScreen.screens.firstObject.visibleFrame;
      NSRect r=NSConstrainRect(NSMakeRect(a->ballStartOrigin.x+dx,a->ballStartOrigin.y+dy,a->panel.frame.size.width,a->panel.frame.size.height),f);
      [a->panel setFrameOrigin:r.origin];
     }
    }else{
     a->ballTouchId=nil;
     [a->kbView setBallActive:NO];
     if([p isEqual:@"up"]&&!a->ballMoved){
      [a exitBall];
     }else{
      NSRect f=NSScreen.screens.firstObject.visibleFrame,r=a->panel.frame;
      if(r.origin.x-f.origin.x<48)r.origin.x=f.origin.x+10;
      else if(NSMaxX(f)-NSMaxX(r)<48)r.origin.x=NSMaxX(f)-r.size.width-10;
      r=NSConstrainRect(r,f);
      [a->panel setFrameOrigin:r.origin];
      [D setObject:NSStringFromPoint(r.origin) forKey:[a ballKey]];
     }
    }
   }
   return;
  }
  if([p isEqual:@"down"]){
   if(a->behind){[a raisePanel];}
   BOOL onOverlay=(!CGRectIsEmpty(a->padSoloBtnRect)&&CGRectContainsPoint(a->padSoloBtnRect,n))||(!CGRectIsEmpty(a->padResizeRect)&&CGRectContainsPoint(a->padResizeRect,n));
   if(!onOverlay&&!CGRectIsEmpty(a->padLeftRect)&&CGRectContainsPoint(a->padLeftRect,n)){
    a->nativeRole[tid]=@"left";a->leftBtnTouchId=tid;a->leftBtnLastPt=n;
    [a->kbView setPadButton:@"padLeft" pressed:YES];
    [a padBtnLeftDown];
    return;
   }
   if(!onOverlay&&!CGRectIsEmpty(a->padRightRect)&&CGRectContainsPoint(a->padRightRect,n)){
    a->nativeRole[tid]=@"right";a->rightBtnDownPt=n;
    [a->kbView setPadButton:@"padRight" pressed:YES];
    return;
   }
   if(!onOverlay&&!CGRectIsEmpty(a->padRect)&&CGRectContainsPoint(a->padRect,n)){
    a->nativeRole[tid]=@"pad";
    [a padTouchId:tid phase:@"down" point:n];
    return;
   }
  }else{
   NSString *role=a->nativeRole[tid];
   if(role){
    if([role isEqual:@"pad"]){
     if([p isEqual:@"up"]||[p isEqual:@"cancel"])[a->nativeRole removeObjectForKey:tid];
     [a padTouchId:tid phase:p point:n];
     return;
    }
    if([role isEqual:@"left"]){
     if([p isEqual:@"move"]){
      CGPoint d=CGPointMake(n.x-a->leftBtnLastPt.x,n.y-a->leftBtnLastPt.y);
      a->leftBtnLastPt=n;
      if(!a->fingers.count)[a padBtnLeftMove:d];
      return;
     }
     [a->nativeRole removeObjectForKey:tid];
     [a->kbView setPadButton:@"padLeft" pressed:NO];
     if([a->leftBtnTouchId isEqual:tid]){a->leftBtnTouchId=nil;[a padBtnLeftUp];}
     return;
    }
    if([role isEqual:@"right"]){
     if([p isEqual:@"move"])return;
     [a->nativeRole removeObjectForKey:tid];
     [a->kbView setPadButton:@"padRight" pressed:NO];
     if([p isEqual:@"up"]&&hypot(n.x-a->rightBtnDownPt.x,n.y-a->rightBtnDownPt.y)<30)[a padBtnRightClick];
     return;
    }
   }
  }
  [a->kbView handleTouchId:i phase:p point:n];};
 ready=YES;startRightDevice();
 item=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];item.button.image=[NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:@"NotAKeyboard"];item.button.target=self;item.button.action=@selector(status:);[item.button sendActionOn:NSEventMaskLeftMouseUp|NSEventMaskRightMouseUp];item.button.toolTip=@"点按显示或收起，右键打开设置";
 [item.button addGestureRecognizer:[[NSPressGestureRecognizer alloc]initWithTarget:self action:@selector(longPress:)]];
 NSMenu*bar=[NSMenu new];NSMenuItem*top=[NSMenuItem new];[bar addItem:top];NSMenu*sub=[NSMenu new];top.submenu=sub;[sub addItemWithTitle:@"关于 NotAKeyboard" action:@selector(about:) keyEquivalent:@""].target=self;[sub addItemWithTitle:@"设置…" action:@selector(settings:) keyEquivalent:@","].target=self;[sub addItemWithTitle:@"退出 NotAKeyboard" action:@selector(quit:) keyEquivalent:@"q"].target=self;NSApp.mainMenu=bar;
 [self place];physical=hardware();
 [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidActivateApplicationNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*n){
  App *a=weak;if(!a)return;
  [a updateHealth];
  [a watchEditor];
  NSRunningApplication *app=n.userInfo[NSWorkspaceApplicationKey];
  if(!app||app.processIdentifier==getpid())return;
  AFTER(.25,
   App *b=weak;if(!b)return;
   double now=NSProcessInfo.processInfo.systemUptime;
   if(b->sessionLocked||b->locked||b->minimized||!b->panel.visible||b->behind)return;
   if(now-b->manualTime<.4||now-b->lastTap<.45||b->fingers.count||b->leftBtnDown||b->dragging)return;
   NSRect r=NSZeroRect;
   if(!focusedAt(NSEvent.mouseLocation,&r)){b->selected=NO;[b tuckBehind];}
  );
 }];
 [self watchEditor];
 lastTrust=AXIsProcessTrusted();
 [self updateHealth];
 [self syncOther:ON(closeOther)];
 [self setupHardwareWatch];
 // Accessory input sources can be reselected without changing the current layout.
 [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *timer){
  App *a=weak;if(!a){[timer invalidate];return;}
  if(!a->sessionLocked&&ON(closeOther))[a syncOther:YES];
 }];
 [NSDistributedNotificationCenter.defaultCenter addObserverForName:(__bridge NSString*)kTISNotifySelectedKeyboardInputSourceChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){if(ON(closeOther))[weak syncOther:YES];}];
 [NSDistributedNotificationCenter.defaultCenter addObserverForName:@"AppleInterfaceThemeChangedNotification" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[weak refresh];}];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screen:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
 [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(secure:) name:@"com.apple.screenIsLocked" object:nil];
 [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(awake:) name:@"com.apple.screenIsUnlocked" object:nil];
 // Dock activation and return to the editor are not outside taps.
 void (^clicked)(void)=^{NSPoint point=NSEvent.mouseLocation;dispatch_async(dispatch_get_main_queue(),^{[weak probe:YES point:point];});};
 [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent*(NSEvent*e){App*a=weak;if(a&&e.window&&(e.window==a->prefs||e.window==a->about)){a->clickSerial++;a->probeToken=0;a->selected=NO;[a tuckBehind];}return e;}];
 monitor=[NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^(NSEvent*e){
  if(!e.CGEvent||CGEventGetIntegerValueField(e.CGEvent,kCGEventSourceUserData)!=0x4e414b)[weak probe:NO point:(e.window?[e.window convertPointToScreen:e.locationInWindow]:e.locationInWindow)];
 }];
 SEL sel=NSSelectorFromString(@"addBackgroundTouchMonitorWithHandler:");
 if([NSEvent respondsToSelector:sel])background=((id(*)(id,SEL,id))objc_msgSend)(NSEvent.class,sel,clicked);
 if(!AXIsProcessTrusted()){[self settings:nil];AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString*)kAXTrustedCheckOptionPrompt:@YES});}
}
@end
int main(int argc,const char**argv){@autoreleasepool{NSApplication *a=NSApplication.sharedApplication;static App *delegate;delegate=[App new];a.delegate=delegate;[a setActivationPolicy:NSApplicationActivationPolicyRegular];[a run];return 0;}}
