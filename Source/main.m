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
#import "PadClient.h"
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
static BOOL systemDictationEnabled(void){
 NSUserDefaults *asst=[[NSUserDefaults alloc]initWithSuiteName:@"com.apple.assistant.support"];
 id d1=[asst objectForKey:@"Dictation Enabled"];
 if([d1 isKindOfClass:NSNumber.class])return [d1 boolValue];
 NSUserDefaults *hit=[[NSUserDefaults alloc]initWithSuiteName:@"com.apple.HIToolbox"];
 id d2=[hit objectForKey:@"AppleDictationAutoEnable"];
 if([d2 isKindOfClass:NSNumber.class])return [d2 boolValue];
 return YES;
}
// Invoke or query the system dictation command in the front application's Edit menu.
// Returns 1 if Start Dictation, 2 if Stop/End Dictation, 0 if unavailable.
static NSInteger invokeDictationMenu(BOOL queryOnly){
 pid_t pid=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 if(pid<=0||pid==getpid())return 0;
 AXUIElementRef app=AXUIElementCreateApplication(pid);
 AXUIElementSetMessagingTimeout(app,.35);
 id bar=attr(app,@"AXMenuBar");CFRelease(app);
 if(!bar)return 0;
 for(id root in attr((__bridge AXUIElementRef)bar,@"AXChildren")){
  NSString *title=attr((__bridge AXUIElementRef)root,@"AXTitle");
  if(![@[@"编辑",@"編輯",@"Edit"] containsObject:title?:@""])continue;
  for(id menu in attr((__bridge AXUIElementRef)root,@"AXChildren")){
   for(id entry in attr((__bridge AXUIElementRef)menu,@"AXChildren")){
    AXUIElementRef item=(__bridge AXUIElementRef)entry;
    NSString *name=attr(item,@"AXTitle");
    if(!name.length)continue;
    name=[name stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"… ."]];
    BOOL isStart=[@[@"开始听写",@"開始聽寫",@"Start Dictation"] containsObject:name];
    BOOL isStop=[@[@"停止听写",@"结束听写",@"停止聽寫",@"結束聽寫",@"Stop Dictation",@"End Dictation"] containsObject:name];
    if(!isStart&&!isStop)continue;
    id en=attr(item,@"AXEnabled");
    if(en&&![en boolValue])return -2;
    if(queryOnly)return isStop?2:1;
    return AXUIElementPerformAction(item,kAXPressAction)==kAXErrorSuccess?(isStop?2:1):0;
   }
  }
 }
 return 0; // Native F5 remains available as a user-configured shortcut.
}
static BOOL pressDictation(void){return invokeDictationMenu(NO)>0;}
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
static BOOL axRectOf(AXUIElementRef el,CGFloat top,NSRect *outRect){
 id pos=attr(el,@"AXPosition"),size=attr(el,@"AXSize");
 CGPoint q;CGSize z;
 if(!pos||!size||CFGetTypeID((__bridge CFTypeRef)pos)!=AXValueGetTypeID()||
    CFGetTypeID((__bridge CFTypeRef)size)!=AXValueGetTypeID()||
    !AXValueGetValue((__bridge AXValueRef)pos,kAXValueCGPointType,&q)||
    !AXValueGetValue((__bridge AXValueRef)size,kAXValueCGSizeType,&z))return NO;
 *outRect=NSMakeRect(q.x,top-q.y-z.height,z.width,z.height);
 return YES;
}
// Clip an AX element's bounds to every ancestor AXScrollArea so scrolled-out regions never match.
static NSRect clipToScrollAreas(AXUIElementRef el,CGFloat top,NSRect r){
 id cur=attr(el,@"AXParent");
 for(int i=0;cur&&i<16;i++){
  if(CFGetTypeID((__bridge CFTypeRef)cur)!=AXUIElementGetTypeID())break;
  AXUIElementRef node=(__bridge AXUIElementRef)cur;
  AXUIElementSetMessagingTimeout(node,.05);
  if([attr(node,@"AXRole") isEqual:@"AXScrollArea"]){
   NSRect sr;
   if(axRectOf(node,top,&sr)){
    r=NSIntersectionRect(r,sr);
    if(NSIsEmptyRect(r))return NSZeroRect;
   }
  }
  cur=attr(node,@"AXParent");
 }
 return r;
}
// Match Apple HIG 44pt minimum touch target for thin search bars / address bars.
static BOOL inTargetRect(NSPoint pt,NSRect r){
 if(r.size.width<=0||r.size.height<=0)return NO;
 CGFloat aside=r.size.width<44.0?(44.0-r.size.width)*0.5:0.0;
 CGFloat above=r.size.height<44.0?(44.0-r.size.height)*0.5:0.0;
 return pt.x>=r.origin.x-aside&&pt.x<=NSMaxX(r)+aside&&pt.y>=r.origin.y-above&&pt.y<=NSMaxY(r)+above;
}
static BOOL isIBeamCursor(void){
 NSCursor *cur=NSCursor.currentSystemCursor,*beam=NSCursor.IBeamCursor;
 return cur&&beam&&NSEqualSizes(cur.image.size,beam.image.size)&&NSEqualPoints(cur.hotSpot,beam.hotSpot);
}
// Browsers may expose the page or toolbar as focused rather than the child editor.
// Require an actual hit and its own bounds; never use an unrelated focused field.
static BOOL inputAtPoint(NSPoint pt, NSRect *bounds, BOOL requireFocus, BOOL *nonInputHit){
 if(nonInputHit)*nonInputHit=NO;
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
  if([@[@"AXLink",@"AXMenuItem",@"AXButton",@"AXCheckBox",@"AXRadioButton",@"AXPopUpButton",@"AXMenuButton"] containsObject:role]){
   if(nonInputHit)*nonInputHit=YES;
   break;
  }
  if([@[@"AXWindow",@"AXApplication"] containsObject:role])break;
  NSNumber *editable=attr(hit,@"AXEditable");
  BOOL text=[@[@"AXTextField",@"AXSearchField",@"AXTextArea",@"AXTextInput",@"AXSecureTextField"] containsObject:role];
  if(text||editable.boolValue||([role isEqual:@"AXComboBox"]&&attr(hit,@"AXSelectedTextRange"))){
   if([editable isEqual:@NO]||[attr(hit,@"AXEnabled") isEqual:@NO])return NO;
   if(!requireFocus||![attr(hit,@"AXFocused") isEqual:@NO]){
    NSRect frame;
    if(!axRectOf(hit,top,&frame))return NO;
    frame=clipToScrollAreas(hit,top,frame);
    if(!inTargetRect(pt,frame)||(!text&&frame.size.height>=420))return NO;
    if(frame.size.height<420)*bounds=frame;
    return YES;
   }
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
 if([attr(hit,@"AXEnabled") isEqual:@NO])return NO;
 pid_t owner=0;
 if(AXUIElementGetPid(hit,&owner)!=kAXErrorSuccess || owner!=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier)return NO;
 // A selectable static label or an entire web container is not a text editor.
 NSString *role=attr(hit,@"AXRole");
 if([attr(hit,@"AXEditable") isEqual:@NO])return NO;
 if([@[@"AXGroup",@"AXUnknown",@"AXStaticText",@"AXWebArea"] containsObject:role?:@""] && ![attr(hit,@"AXEditable") boolValue]){
  Boolean writable=false;
  if(AXUIElementIsAttributeSettable(hit,kAXValueAttribute,&writable)!=kAXErrorSuccess||!writable)return NO;
 }
 CGFloat top=NSMaxY(NSScreen.screens.firstObject.frame);
 NSRect r;
 if(!axRectOf(hit,top,&r))return NO;
 // Custom-drawn editors (e.g. Electron/Monaco/CodeMirror) often keep AX focus on a hidden tiny proxy textarea.
 BOOL tinyProxy=(r.size.width<=4.0||r.size.height<=4.0);
 if(tinyProxy){
  if(!isIBeamCursor())return NO;
  id win=attr(hit,@"AXWindow");
  if(win&&CFGetTypeID((__bridge CFTypeRef)win)==AXUIElementGetTypeID()){
   NSRect wr;
   if(axRectOf((__bridge AXUIElementRef)win,top,&wr)&&!NSPointInRect(point,wr))return NO;
  }
  return YES;
 }
 r=clipToScrollAreas(hit,top,r);
 if(!inTargetRect(point,r))return NO;
 if(r.size.height<420)*bounds=r;
 return YES;
}
// Parse HID Report Descriptor (HID 1.11, 6.2.2) to verify this device actually types letters
// (has Keyboard page 0x07 input for 'a' 0x04, and either has LED lock lights or isn't a mouse),
// filtering out styluses, mice with macro keys, and media remotes.
static BOOL hidDescriptorTypesLetters(const uint8_t *d,size_t length){
 uint32_t page=0,first=0,usage=0;
 BOOL letter=NO,letters=NO,lights=NO,mouse=NO;
 for(size_t i=0;i<length;){
  uint8_t item=d[i++];
  size_t sz=(item&3u)==3u?4u:(item&3u);
  if(sz>length-i)return NO;
  uint32_t val=0;
  for(size_t k=0;k<sz;++k)val|=(uint32_t)d[i+k]<<(8*k);
  i+=sz;
  switch(item&0xfcu){
   case 0x04: page=val; continue;
   case 0x08: usage=val; letter|=(val==0x04u); continue;
   case 0x18: first=val; continue;
   case 0x28: letter|=(first<=0x04u&&val>=0x04u); continue;
   case 0x80: letters|=(letter&&page==0x07u); break;
   case 0x90: lights|=(page==0x08u); break;
   case 0xa0: mouse|=(page==0x01u&&usage==0x02u); break;
   case 0xb0: case 0xc0: break;
   default: continue;
  }
  letter=NO;first=usage=0;
 }
 return letters&&(lights||!mouse);
}
static BOOL isRealExternalKeyboard(io_service_t s,NSString **outKind){
 id (^prop)(NSString*)=^id(NSString*n){return CFBridgingRelease(IORegistryEntryCreateCFProperty(s,(__bridge CFStringRef)n,NULL,0));};
 if([prop(@"PrimaryUsagePage") intValue]!=1||[prop(@"PrimaryUsage") intValue]!=6)return NO;
 if([prop(@"Built-In") boolValue])return NO;
 // Magnetic keyboard cover (0x22d9:0x3869) is tracked via sm8750-keyboard erhai-keyboard-in-use.
 if([prop(@"VendorID") unsignedIntValue]==0x22d9u&&[prop(@"ProductID") unsignedIntValue]==0x3869u)return NO;
 NSString *bus=prop(@"Transport"),*name=prop(@"Product");
 if(!bus.length||[bus isEqual:@"Virtual"]||!([bus hasPrefix:@"Bluetooth"]||[bus isEqual:@"USB"]))return NO;
 if([name containsString:@"ErhaiTouchKeyboard"]||[name containsString:@"Virtual"])return NO;
 NSData *desc=prop(@"ReportDescriptor");
 if(![desc isKindOfClass:NSData.class]||!hidDescriptorTypesLetters((const uint8_t*)desc.bytes,desc.length))return NO;
 if(outKind)*outKind=[bus isEqual:@"USB"]?@"usb":@"bluetooth";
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
  NSString *k=nil;
  if(isRealExternalKeyboard(s,&k)){sourceKind=k;found=YES;}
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
@property(copy) void (^flushFrame)(void);
@property(copy) void (^input)(NSInteger,NSString*,NSPoint);
@end
@interface Fingers:NSGestureRecognizer @end
@implementation Fingers
-(void)handle:(NSEvent*)e phase:(NSTouchPhase)p name:(NSString*)n{
 Surface *s=(Surface*)self.view;
 for(NSTouch *t in [e touchesMatchingPhase:p inView:s])s.input([t.identity hash]&0xffffffff,n,[t locationInView:s]);
 if(s.flushFrame)s.flushFrame();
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
 CGRect padRect,padLeftRect,padSpaceRect,padRightRect,padSoloBtnRect,padResizeRect;
 NSMutableDictionary<NSNumber*,NSString*> *nativeRole;
 NSNumber *leftBtnTouchId,*ballTouchId; NSPoint leftBtnLastPt,spaceBtnDownPt,rightBtnDownPt,ballDragStart,ballStartOrigin;
 RimeBridge *rime;
 dispatch_queue_t ioQueue;
 IOHIDManagerRef hidMgr;
 IONotificationPortRef ioPort;
 io_object_t coverNotif;
 NSDictionary *lastCfg;
 dispatch_source_t termSrc;
 AXObserverRef obs;pid_t observed; double lastTap,focusTime;NSPoint tapPoint;BOOL directTap;
 PadClient *mt; BOOL nativeSequence; NSPoint lastPadPoint; double lastPadDown;
 pid_t menuPID;
 CFMachPortRef padGuard;
 BOOL guardingPress;
 __weak Surface *padSurface;
 NSUInteger probeToken;CGPoint dragPos;NSString *lastHit,*lastGesture;
 NSInteger mode;NSRect field;double recent;NSMutableDictionary *fingers;
 NSInteger lastClipChange;
 NSMutableArray<NSString*> *clipHistory,*clipPins;
 BOOL dictating;
 double lastDictateTime;
 NSInteger ballZone,ballPadSavedMode;
 BOOL padScrolled,padMoved,leftBtnMoved;
 double scrollAccX,scrollAccY;
 IOHIDManagerRef hidTouchMgr;
 BOOL hidTouchReady,hidTouchActive,hidTouchMulti;
 NSPoint hidTouchStartPt,hidTouchLastPt;
 double hidTouchStartTime,hidTouchMaxTravel;
 uint8_t hidTouchBuf[64];
}
@end
static NSURL *loginAgentURL(void){
 return [NSURL fileURLWithPath:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/LaunchAgents/com.vamlzy.NotAKeyboard.login.plist"]];
}
@implementation App
-(NSString*)slot{return portrait?@"P":@"L";}
-(NSString*)frameName{return [NSString stringWithFormat:@"%@%ld%@",[self slot],(long)mode,mode<4?@"":ON(padOnly)?@"only":ON(floatPad)?@"plus":@""];}
-(void)updateHealth{
 BOOL trust=AXIsProcessTrusted();
 if(trust!=lastTrust){lastTrust=trust;[self syncOther:(trust&&ON(closeOther))];[self watchEditor];if(prefs.visible)[self settings:nil];}
 NSString *state=[NSString stringWithFormat:@"B22-Native ready=%d ax=%d hardware=%d visible=%d field=%d source=%@ auto=%d bypass=%d",ready,trust,physical,panel.visible,selected,sourceKind,ON(autoPopup),ignorePhysical];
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
 item.button.contentTintColor=(panel.visible&&!minimized&&!behind)?NSColor.systemBlueColor:nil;
 [self updateHealth];
 if(!ready||!kbView)return;
 BOOL dark=[self isDarkAppearance];
 BOOL frosted=[D integerForKey:@"theme"]==3;
 glass.material=frosted?NSVisualEffectMaterialHeaderView:dark?NSVisualEffectMaterialHUDWindow:NSVisualEffectMaterialPopover;
 // Cross-fade the system backdrop only. Key labels stay fully legible.
 glass.alphaValue=frosted ? [D doubleForKey:@"glassBlur"]/100.0 : 1;
 glass.appearance=[NSAppearance appearanceNamed:dark?NSAppearanceNameDarkAqua:NSAppearanceNameAqua];
 NSInteger ballSlots=1+(ON(ballDictate)?1:0)+(ON(ballPad)?1:0);
 glass.layer.cornerRadius=minimized?(ballSlots>1?24.0:28.0):18.0;
 NSDictionary *cfg=@{@"mode":@(mode),@"top":@(atTop),@"padStyle":@(mode<4?0:ON(padOnly)?2:ON(floatPad)?1:0),@"lock":@(locked),@"fn":@(ON(fn)),@"avoid":@(ON(avoid)),@"sound":@(ON(sound)),@"mini":@(minimized),@"ballDictate":@(ON(ballDictate)),@"ballPad":@(ON(ballPad)),@"glass":@(frosted),@"dark":@(dark)};
 if([cfg isEqualToDictionary:lastCfg])return;
 lastCfg=cfg;
 [kbView applyConfig:cfg];
}
-(NSString*)ballKey{return [[self slot] stringByAppendingString:@"BallPos"];}
-(void)place{
 if(fingers.count||leftBtnDown||nativeSequence)[self releasePad];
 NSRect f=NSScreen.screens.firstObject.visibleFrame;
 portrait=f.size.height>f.size.width;
 if(minimized){
  NSInteger ballSlots=1+(ON(ballDictate)?1:0)+(ON(ballPad)?1:0);
  CGFloat bw=ballSlots>1?48:56,bh=ballSlots>1?(46.0*ballSlots):56;
  NSPoint pt=NSMakePoint(NSMaxX(f)-bw-10,NSMidY(f)-bh/2);
  NSString *saved=[D stringForKey:[self ballKey]];
  if(saved)pt=NSPointFromString(saved);
  NSRect r=NSConstrainRect(NSMakeRect(pt.x,pt.y,bw,bh),f);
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
-(BOOL)wantsBall{return !sessionLocked&&ON(defaultBall)&&(!physical||ignorePhysical);}
-(void)tuckBehind{
 if(locked||minimized||!panel.visible||behind)return;
 if([self wantsBall]){[self enterBall];return;}
 [self releasePad];
 [rime resetState];
 contextPending=NO;
 behind=YES;
 panel.level=NSNormalWindowLevel;
 [panel orderOut:nil];
 [kbView clearComposition];
 item.button.contentTintColor=nil;
 [self updateHealth];
}
-(void)enterBall{
 [self releasePad];
 [rime resetState];
 [kbView clearComposition];
 if(dictating){dictating=NO;[kbView setDictating:NO];}
 contextPending=NO;
 behind=NO;minimized=YES;ballTouchId=nil;ballMoved=NO;
 panel.level=NSFloatingWindowLevel+3;
 padRect=padLeftRect=padSpaceRect=padRightRect=padSoloBtnRect=padResizeRect=CGRectZero;
 [self place];[panel orderFrontRegardless];
}
-(void)exitBall{
 if(ON(padOnly))[D setBool:NO forKey:@"padOnly"];
 if(ballPadSavedMode>0){[D setInteger:ballPadSavedMode forKey:[self slot]];ballPadSavedMode=0;}
 behind=NO;minimized=NO;ballTouchId=nil;ballMoved=NO;
 panel.level=NSFloatingWindowLevel+3;
 [self place];[panel orderFrontRegardless];
}
-(void)exitBallToPad{
 NSInteger curM=[D integerForKey:[self slot]];
 if(curM<4){ballPadSavedMode=(curM>=1?curM:1);[D setInteger:(curM==3?5:4) forKey:[self slot]];}
 [rime resetState];
 [D setBool:YES forKey:@"padOnly"];
 behind=NO;minimized=NO;ballTouchId=nil;ballMoved=NO;
 panel.level=NSFloatingWindowLevel+3;
 [self place];[panel orderFrontRegardless];
}
-(void)screen:(id)n{[self place];}
-(void)mode:(NSMenuItem*)m{minimized=NO;ballPadSavedMode=0;[rime resetState];[D setBool:NO forKey:@"padOnly"];[D setInteger:m.tag forKey:[self slot]];[self show];}
-(void)hide{
 if(dictating){dictating=NO;[kbView setDictating:NO];}
 contextPending=NO;clickSerial++;[self releasePad];[rime resetState];locked=NO;selected=NO;minimized=NO;behind=NO;ballTouchId=nil;panel.level=NSFloatingWindowLevel+3;[panel orderOut:nil];[fingers removeAllObjects];[kbView clearComposition];item.button.contentTintColor=nil;[self updateHealth];
}
-(void)show{
 if(sessionLocked)return;
 behind=NO;
 panel.level=NSFloatingWindowLevel+3;
 [self place];[panel orderFrontRegardless];[self refresh];
}
static BOOL erhaiSupportsIconOnly(void){
 static BOOL supported=NO;
 static dispatch_once_t once;
 dispatch_once(&once,^{
  NSData *bin=[NSData dataWithContentsOfFile:@"/System/Library/TextInput/ErhaiTouchKeyboard.app/Contents/MacOS/ErhaiTouchKeyboard"];
  if(bin.length){
   NSData *needle=[@"IconOnly" dataUsingEncoding:NSUTF8StringEncoding];
   supported=([bin rangeOfData:needle options:0 range:NSMakeRange(0,bin.length)].location!=NSNotFound);
  }
 });
 return supported;
}
-(void)syncOther:(BOOL)suppress {
 if(sessionLocked)return;
 BOOL canSuppress=suppress&&ready&&AXIsProcessTrusted()&&ON(closeOther);
 NSDictionary *filter=@{(__bridge id)kTISPropertyBundleID:@"org.erhai.inputmethod.touchkeyboard"};
 NSArray *list=CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)filter,true));
 TISInputSourceRef src=(__bridge TISInputSourceRef)list.firstObject;
 if(!src){[D setObject:@"未找到 Erhai 输入源" forKey:@"otherKeyboardStatus"];return;}
 BOOL enabled=[(__bridge NSNumber*)TISGetInputSourceProperty(src,kTISPropertyInputSourceIsEnabled) boolValue];
 BOOL isSelected=[(__bridge NSNumber*)TISGetInputSourceProperty(src,kTISPropertyInputSourceIsSelected) boolValue];
 if(erhaiSupportsIconOnly()){
  CFStringRef domain=CFSTR("org.erhai.inputmethod.touchkeyboard");
  if(canSuppress){
   // Erhai 1.3+: prefer official IconOnly silent coexistence instead of disabling the input source,
   // keeping ErhaiTouchKeyboard always available on lock screen and via menu bar fallback.
   id cur=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("IconOnly"),domain));
   if(![cur respondsToSelector:@selector(boolValue)]||![cur boolValue]){
    CFPreferencesSetAppValue(CFSTR("IconOnly"),kCFBooleanTrue,domain);
    CFPreferencesAppSynchronize(domain);
    [D setBool:YES forKey:@"restoreErhaiIconOnly"];
   }
   if(!enabled){
    if(isSelected)TISDeselectInputSource(src);
    if(TISEnableInputSource(src)==noErr)[D removeObjectForKey:@"restoreErhai"];
   }
   NSString *st=@"已开启 Erhai 1.3 静默共存（锁屏保留）";
   if(![[D stringForKey:@"otherKeyboardStatus"] isEqual:st])[D setObject:st forKey:@"otherKeyboardStatus"];
  }else{
   if(ON(restoreErhaiIconOnly)){
    CFPreferencesSetAppValue(CFSTR("IconOnly"),NULL,domain);
    CFPreferencesAppSynchronize(domain);
    [D removeObjectForKey:@"restoreErhaiIconOnly"];
   }
   if(ON(restoreErhai)||!enabled){
    if(isSelected&&!enabled)TISDeselectInputSource(src);
    if(TISEnableInputSource(src)==noErr)[D removeObjectForKey:@"restoreErhai"];
   }
   [D setObject:@"已恢复 Erhai 自动弹出" forKey:@"otherKeyboardStatus"];
  }
  return;
 }
 if(canSuppress){
  if(!enabled&&!isSelected){[D setObject:@"已关闭" forKey:@"otherKeyboardStatus"];return;}
  // Always deselect the palette before disabling so macOS never leaves it stuck in (en=0, sel=1).
  if(isSelected){
   TISDeselectInputSource(src);
   NSDictionary *abc=@{(__bridge id)kTISPropertyInputSourceID:@"com.apple.keylayout.ABC"};
   NSArray *layouts=CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)abc,false));
   if(layouts.count)TISSelectInputSource((__bridge TISInputSourceRef)layouts.firstObject);
  }
  [D setBool:YES forKey:@"restoreErhai"];
  OSStatus result=enabled?TISDisableInputSource(src):noErr;
  if(result){
   [D removeObjectForKey:@"restoreErhai"];
   [D setObject:[NSString stringWithFormat:@"系统拒绝关闭 Erhai（%d）",(int)result] forKey:@"otherKeyboardStatus"];
  }else [D setObject:@"已关闭 Erhai 键盘" forKey:@"otherKeyboardStatus"];
 }else if(ON(restoreErhai)||!enabled){
  // Fail-safe: whenever AX permission is missing (re-auth), closeOther is off, or quitting,
  // cleanly restore ErhaiTouchKeyboard so the user is never locked out of typing their password.
  if(isSelected&&!enabled)TISDeselectInputSource(src);
  OSStatus result=TISEnableInputSource(src);
  if(!result){
   [D removeObjectForKey:@"restoreErhai"];
   [D setObject:@"已恢复 Erhai 键盘" forKey:@"otherKeyboardStatus"];
   if(!physical&&[NSFileManager.defaultManager isExecutableFileAtPath:@"/opt/erhai/libexec/erhai-osk"]){
    [NSTask launchedTaskWithExecutableURL:[NSURL fileURLWithPath:@"/opt/erhai/libexec/erhai-osk"] arguments:@[@"--once"] error:nil terminationHandler:nil];
   }
  }else [D setObject:[NSString stringWithFormat:@"恢复失败（%d）",(int)result] forKey:@"otherKeyboardStatus"];
 }
}
-(void)applicationWillTerminate:(NSNotification*)n{
 if(padGuard){CFMachPortInvalidate(padGuard);CFRelease(padGuard);padGuard=NULL;}
 [mt stop];closeRightDevice();[self releasePad];[self syncOther:NO];[rime shutdown];
 if(hidTouchMgr){IOHIDManagerClose(hidTouchMgr,kIOHIDOptionsTypeNone);CFRelease(hidTouchMgr);hidTouchMgr=NULL;}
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
 if(!a->probeToken||a->clickSerial!=a->probeToken||now-a->lastTap>.45)return;
 NSUInteger token=a->probeToken;
 AFTER(.05,if(token==a->clickSerial&&token==a->probeToken)[a outside:a->tapPoint touch:a->directTap delayed:YES final:NO]);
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
-(void)outside:(NSPoint)p touch:(BOOL)touch delayed:(BOOL)delayed final:(BOOL)final {
 double now=NSProcessInfo.processInfo.systemUptime;
 if(sessionLocked||(minimized&&!ON(defaultBall))||ballTouchId||now-manualTime<.25||now-padTime<.45||fingers.count||leftBtnDown||dragging||nativeRole.count)return;
 if(panel.visible&&!behind&&NSPointInRect(p,panel.frame)){probeToken=0;return;}
 if(!NSPointInRect(p,NSScreen.screens.firstObject.visibleFrame)){probeToken=0;return;}
 BOOL expanded=panel.visible&&!minimized&&!behind;
 NSRect r=NSMakeRect(p.x,p.y,1,1);
 BOOL nonInput=NO;
 // Immediate check (delayed==NO) at the exact tap/click coordinate accepts browser web inputs
 // even before AXFocused flips; delayed checks require AXFocused != NO so newly loaded pages
 // cannot falsely open the keyboard on an unfocused field at the old click position.
 BOOL direct=inputAtPoint(p,&r,delayed,&nonInput);
 BOOL allowFocus=!touch||expanded||focusTime>=lastTap-.08;
 BOOL hit=direct||(allowFocus&&!nonInput&&focusedAt(p,&r));
 lastHit=direct?@"点中编辑控件":hit?@"点中当前输入框":@"未命中输入框";
 if(hit||nonInput||final)probeToken=0;
 if(hit){
  selected=YES;field=r;
  if(!physical||ignorePhysical){
   if(mode>=4&&ON(padOnly)){
    [D setBool:NO forKey:@"padOnly"];
    if(ballPadSavedMode>0){[D setInteger:ballPadSavedMode forKey:[self slot]];ballPadSavedMode=0;}
    else [D setBool:YES forKey:@"floatPad"];
   }
   if(minimized)[self exitBall];
   else if(!panel.visible||behind)[self show];
   else if(!locked)[self place];
  }
 }else if(final||nonInput){
  selected=NO;
  if(!locked&&expanded)[self tuckBehind];
 }
}
-(void)probe:(BOOL)touch point:(NSPoint)p {
 if(!ON(autoPopup))return;
 double now=NSProcessInfo.processInfo.systemUptime;
 if((minimized&&!ON(defaultBall))||ballTouchId||now-padTime<.45||fingers.count||leftBtnDown||dragging||nativeRole.count||sessionLocked)return;
 if(minimized&&panel.visible&&NSPointInRect(p,panel.frame))return;
 if([self sameContext]){
  if(touch||NSPointInRect(p,panel.frame)||now-lastDirect<=.4)return;
  contextPending=NO;
 }
 contextPending=NO;
 if(touch&&(now-lastMouse<.18||now-lastDirect<.15))return;
 if(!touch)lastMouse=now;
 [self watchEditor];
 lastTap=now;directTap=touch;tapPoint=p;probeToken=++clickSerial;
 NSUInteger token=probeToken;
 AFTER(.08,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch delayed:NO final:NO]);
 AFTER(.28,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch delayed:YES final:(self->panel.visible&&!self->minimized&&!self->behind)]);
 AFTER(.42,if(token==self->clickSerial&&self->probeToken==token)[self outside:p touch:touch delayed:YES final:YES]);
}
static NSPoint hidPointToScreen(uint16_t rawX,uint16_t rawY){
 NSScreen *scr=NSScreen.screens.firstObject;
 NSRect f=scr?scr.frame:NSMakeRect(0,0,1696,1200);
 double nx=MIN(1.0,MAX(0.0,(double)rawX/32767.0));
 double ny=MIN(1.0,MAX(0.0,(double)rawY/32767.0));
 int rot=((int)llround(CGDisplayRotation(CGMainDisplayID()))%360+360)%360;
 double sx=nx,sy=ny;
 if(rot==90){sx=1.0-ny;sy=nx;}
 else if(rot==180){sx=1.0-nx;sy=1.0-ny;}
 else if(rot==270){sx=ny;sy=1.0-nx;}
 return NSMakePoint(f.origin.x+sx*f.size.width,f.origin.y+(1.0-sy)*f.size.height);
}
static void hidTouchReport(void *ctx,IOReturn result,void *sender,IOHIDReportType type,uint32_t reportID,uint8_t *report,CFIndex len){
 App *a=(__bridge App*)ctx;
 if(!a||a->sessionLocked||result!=kIOReturnSuccess||reportID!=1||len<7||((len-1)%6)!=0)return;
 int slots=(int)((len-1)/6),active=0;
 NSPoint firstPt=NSZeroPoint;
 for(int s=0;s<slots;s++){
  uint8_t *b=report+1+s*6;
  if(b[0]&1){
   if(active==0){
    uint16_t rx=(uint16_t)b[2]|((uint16_t)b[3]<<8);
    uint16_t ry=(uint16_t)b[4]|((uint16_t)b[5]<<8);
    firstPt=hidPointToScreen(rx,ry);
   }
   active++;
  }
 }
 double now=NSProcessInfo.processInfo.systemUptime;
 if(active>0){
  if(!a->hidTouchActive){
   a->hidTouchActive=YES;a->hidTouchMulti=(active>1);
   a->hidTouchStartPt=firstPt;a->hidTouchLastPt=firstPt;
   a->hidTouchStartTime=now;a->hidTouchMaxTravel=0;
  }else{
   if(active>1)a->hidTouchMulti=YES;
   else{
    a->hidTouchLastPt=firstPt;
    double d=hypot(firstPt.x-a->hidTouchStartPt.x,firstPt.y-a->hidTouchStartPt.y);
    if(d>a->hidTouchMaxTravel)a->hidTouchMaxTravel=d;
   }
  }
 }else if(a->hidTouchActive){
  a->hidTouchActive=NO;
  BOOL cleanTap=!a->hidTouchMulti&&a->hidTouchMaxTravel<=20.0&&(now-a->hidTouchStartTime)<=0.48;
  if(cleanTap){
   NSPoint tapPt=a->hidTouchLastPt;
   if(a->panel.visible&&!a->behind&&NSPointInRect(tapPt,a->panel.frame))return;
   [a probe:NO point:tapPt];
  }
 }
}
-(void)setupTouchWatch{
 hidTouchMgr=IOHIDManagerCreate(kCFAllocatorDefault,kIOHIDOptionsTypeNone);
 if(!hidTouchMgr)return;
 NSDictionary *match=@{@kIOHIDDeviceUsagePageKey:@13,@kIOHIDDeviceUsageKey:@4};
 IOHIDManagerSetDeviceMatching(hidTouchMgr,(__bridge CFDictionaryRef)match);
 IOHIDManagerScheduleWithRunLoop(hidTouchMgr,CFRunLoopGetMain(),kCFRunLoopCommonModes);
 if(IOHIDManagerOpen(hidTouchMgr,kIOHIDOptionsTypeNone)==kIOReturnSuccess){
  NSSet *devs=CFBridgingRelease(IOHIDManagerCopyDevices(hidTouchMgr));
  for(id d in devs){
   IOHIDDeviceRef dev=(__bridge IOHIDDeviceRef)d;
   IOHIDDeviceRegisterInputReportCallback(dev,hidTouchBuf,sizeof(hidTouchBuf),hidTouchReport,(__bridge void*)self);
   hidTouchReady=YES;
   break;
  }
 }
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
     NSString *k=nil;
     if(isRealExternalKeyboard(s,&k)){kind=k;found=YES;}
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
   else if(!found&&[a wantsBall]&&!a->panel.visible)[a enterBall];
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
-(BOOL)sameContext{
 return contextPending&&!sessionLocked&&panel.visible&&menuPID==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier&&NSProcessInfo.processInfo.systemUptime-contextTime<15;
}
// A direct touch may also generate a primary mouse click at the pad's screen
// position. Keep that companion click out of the native menu tracking loop.
static CGEventRef guardPad(CGEventTapProxy proxy,CGEventType type,CGEventRef e,void *ctx){
 App *a=(__bridge App*)ctx;
 if(type==kCGEventTapDisabledByTimeout||type==kCGEventTapDisabledByUserInput){
  a->guardingPress=NO;
  if(a->padGuard)CGEventTapEnable(a->padGuard,true);
  return e;
 }
 if(CGEventGetIntegerValueField(e,kCGEventSourceUserData)==0x4e414b)return e;
 if(!a->guardingPress && type!=kCGEventLeftMouseDown)return e;
 if(!a->guardingPress && !a->contextPending && !a->mt.ready)return e;
 CGPoint q=CGEventGetLocation(e);
 NSRect f=a->panel.frame;
 NSPoint pt=NSMakePoint(q.x-f.origin.x,NSMaxY(f)-NSMaxY(NSScreen.screens.firstObject.frame)+q.y);
 if(type==kCGEventLeftMouseDown){
  if(![a sameContext]){
   // Only filter a companion click coincident with an actual pad contact.
   if(!a->mt.ready||!a->panel.visible||a->sessionLocked||NSProcessInfo.processInfo.systemUptime-a->lastPadDown>.10||
       hypot(pt.x-a->lastPadPoint.x,pt.y-a->lastPadPoint.y)>6)return e;
  }
  if(!NSPointInRect(pt,a->padRect)&&!NSPointInRect(pt,a->padLeftRect))return e;
  a->guardingPress=YES;
 }
 if(type==kCGEventLeftMouseUp)a->guardingPress=NO;
 NSString *phase=type==kCGEventLeftMouseDown?@"down":type==kCGEventLeftMouseUp?@"up":@"move";
 // Surface already deduplicates direct touches and companion mouse events.
 dispatch_async(dispatch_get_main_queue(),^{
  Surface *surface=a->padSurface;
  if(surface.input&&[a sameContext])surface.input(-1,phase,pt);
 });
 return NULL;
}
-(void)installPadGuard{
 if(!padGuard&&AXIsProcessTrusted()){
  CGEventMask mask=CGEventMaskBit(kCGEventLeftMouseDown)|CGEventMaskBit(kCGEventLeftMouseDragged)|CGEventMaskBit(kCGEventLeftMouseUp);
  padGuard=CGEventTapCreate(kCGSessionEventTap,kCGHeadInsertEventTap,kCGEventTapOptionDefault,mask,guardPad,(__bridge void*)self);
  if(padGuard){
   CFRunLoopSourceRef source=CFMachPortCreateRunLoopSource(NULL,padGuard,0);
   CFRunLoopAddSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);CFRelease(source);
  }
 }
}
-(void)beginContext:(CGPoint)pos{
 [self installPadGuard];
 menuPID=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
 contextPos=pos;contextTime=padTime;contextPending=YES;
 if(!sendRightClick()){pointer(kCGEventRightMouseDown,pos);pointer(kCGEventRightMouseUp,pos);}
 lastGesture=padGuard?@"原生菜单 · 点击过滤已启用":@"原生菜单 · 点击过滤不可用";
}
-(void)finishChoice{
 if(![self sameContext])return;
 contextPending=NO;
 id itemAtCursor=menuAt(contextPos,menuPID,YES);
 if(itemAtCursor){
  if([attr((__bridge AXUIElementRef)itemAtCursor,@"AXEnabled") isEqual:@NO]){
   lastGesture=@"菜单项不可用，取消点按";return;
  }
  if(AXUIElementPerformAction((__bridge AXUIElementRef)itemAtCursor,kAXPressAction)==kAXErrorSuccess){
   lastGesture=@"原生菜单项已选中";return;
  }
 }
 // Fallback for web/Electron custom context menus or clicking outside to dismiss.
 CGPoint pos=clampCursor(cursor());
 pointerClick(kCGEventLeftMouseDown,pos,1);
 pointerClick(kCGEventLeftMouseUp,pos,1);
 lastGesture=@"点按菜单/外部";
}
-(int)nextClickCountAt:(CGPoint)p now:(double)now{
 if(now-lastClickTime<=.45&&hypot(p.x-lastClickPos.x,p.y-lastClickPos.y)<=14.0)clickCount=MIN(3,clickCount+1);
 else clickCount=1;
 lastClickTime=now;lastClickPos=p;
 return clickCount;
}
-(void)releasePad{
 [mt releaseContacts];nativeSequence=NO;
 if(dragging)pointerClick(kCGEventLeftMouseUp,dragPos,1);
 if(leftBtnDown)pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));
 dragging=NO;leftBtnDown=NO;leftBtnMoved=NO;leftBtnTouchId=nil;leftBtnTravel=0;peak=0;padScrolled=NO;padMoved=NO;scrollAccX=0;scrollAccY=0;[fingers removeAllObjects];[nativeRole removeAllObjects];
}
-(void)padBtnLeftDown{
 double now=NSProcessInfo.processInfo.systemUptime;
 padTime=now;clickSerial++;
 if(contextPending&&[self sameContext]){[self finishChoice];return;}
 contextPending=NO;
 if(dragging){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
 if(leftBtnDown){pointerClick(kCGEventLeftMouseUp,dragPos,MAX(1,clickCount));leftBtnDown=NO;}
 CGPoint pos=clampCursor(cursor());
 int c=[self nextClickCountAt:pos now:now];
 dragPos=pos;leftBtnDown=YES;leftBtnMoved=NO;leftBtnTravel=0;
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
 if(!leftBtnMoved){
  if(leftBtnTravel<2.5)return;
  leftBtnMoved=YES;
  return;
 }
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
  leftBtnDown=NO;leftBtnMoved=NO;leftBtnTravel=0;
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
 if(!fingers.count&&[phase isEqual:@"down"]){
  if(contextPending&&![self sameContext])contextPending=NO;
  nativeSequence=mt.ready&&i.longLongValue>=0&&!leftBtnDown&&!contextPending;
 }
 if(nativeSequence){
  if([phase isEqual:@"down"]){lastPadDown=padTime;lastPadPoint=now;[self installPadGuard];fingers[i]=[NSValue valueWithPoint:now];}
  if([phase isEqual:@"up"]||[phase isEqual:@"cancel"])[fingers removeObjectForKey:i];
  maxTouches=MAX(maxTouches,fingers.count);
  [mt contact:i phase:phase point:now bounds:padRect];
  lastGesture=[NSString stringWithFormat:@"原生触点 %lu",(unsigned long)fingers.count];
  if(!fingers.count)nativeSequence=NO;
  return;
 }
 if(contextPending&&![self sameContext]){contextPending=NO;[self releasePad];if(![phase isEqual:@"down"])return;}
 if([phase isEqual:@"cancel"]){contextPending=NO;[self releasePad];return;}
 if([phase isEqual:@"down"]){
  if(!fingers.count){recent=padTime;travel=0;peak=0;padScrolled=NO;padMoved=NO;scrollAccX=0;scrollAccY=0;}
  fingers[i]=[NSValue valueWithPoint:now];peak=MAX(peak,fingers.count);maxTouches=MAX(maxTouches,peak);
  if(fingers.count==3){dragPos=clampCursor(cursor());travel=0;}
  if(peak>3&&dragging){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
  return;
 }
 if(!fingers[i])return;
 if([phase isEqual:@"up"]){
  [fingers removeObjectForKey:i];
  if(dragging&&!fingers.count){pointerClick(kCGEventLeftMouseUp,dragPos,1);dragging=NO;}
  double maxTravel=(peak==2)?22.0:15.0;
  double maxDur=(peak==2)?0.45:0.42;
  if(!fingers.count&&!leftBtnDown&&!padScrolled&&travel<maxTravel&&padTime-recent<maxDur){
   if(contextPending&&peak==1){
    if(travel<10)[self finishChoice];
    return;
   }
   if(peak==2||peak==1){
    CGPoint pos=clampCursor(cursor());
    if(peak==2){lastGesture=@"辅助点按";[self beginContext:pos];}
    else {
     int c=[self nextClickCountAt:pos now:padTime];
     lastGesture=c>1?[NSString stringWithFormat:@"轻点%d连击",c]:@"轻点";
     pointerClick(kCGEventLeftMouseDown,pos,c);pointerClick(kCGEventLeftMouseUp,pos,c);
    }
   }
  }

  return;
 }
 NSPoint prev=[fingers[i] pointValue];fingers[i]=[NSValue valueWithPoint:now];
 if(peak!=fingers.count)return;
 double dx=(now.x-prev.x)/peak,dy=(now.y-prev.y)/peak;
 double step=hypot(dx,dy);
 travel+=step;
 if(peak==2&&(padScrolled||(travel>=10&&padTime-recent>.06))){
  if(!padScrolled){
   padScrolled=YES;contextPending=NO;scrollAccX=0;scrollAccY=0;
   return;
  }
  contextPending=NO;
  int dir=[D objectForKey:@"com.apple.swipescrolldirection"]&&![D boolForKey:@"com.apple.swipescrolldirection"]?-1:1;
  double sScale=1.45*padScaleForLevel([D integerForKey:@"padSpeed"]);
  scrollAccX+=dx*sScale*dir;
  scrollAccY+=dy*sScale*dir;
  int ix=(int)trunc(scrollAccX),iy=(int)trunc(scrollAccY);
  scrollAccX-=ix;scrollAccY-=iy;
  if(ix!=0||iy!=0){
   CGEventRef e=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,2,iy,ix);
   if(e){CGEventPost(kCGHIDEventTap,e);CFRelease(e);}
  }
 }else if(peak==1||peak==3){
  if(peak==3)contextPending=NO;
  if(peak==1&&!leftBtnDown&&!dragging&&!padMoved){
   if(travel<3.0)return;
   padMoved=YES;
   return;
  }
  double gain=(step<=2.5?1.0:(1.0+MIN(1.8,(step-2.5)*0.12)))*padScaleForLevel([D integerForKey:@"padSpeed"]);
  dx*=gain;dy*=gain;
  BOOL isDrag=(peak==3)||(peak==1&&leftBtnDown);
  CGPoint pos=isDrag?dragPos:cursor();
  if(peak==3&&!dragging){
   if(travel<2)return;
   lastGesture=@"三指拖选";
   pos=clampCursor(pos);dragPos=pos;
   pointerClick(kCGEventLeftMouseDown,pos,1);dragging=YES;
  }
  CGPoint next=clampCursor(CGPointMake(pos.x+dx,pos.y+dy));
  double adx=next.x-pos.x,ady=next.y-pos.y;
  if(isDrag)dragPos=next;
  if(contextPending){contextPos=next;contextTime=padTime;}
  if(leftBtnDown&&peak==1)lastGesture=@"左键拖动";
  pointerDelta(isDrag?kCGEventLeftMouseDragged:kCGEventMouseMoved,next,leftBtnDown?MAX(1,clickCount):1,adx,ady);
 }
}
-(void)pad:(NSDictionary*)b{
 [self padTouchId:b[@"id"] phase:b[@"phase"] point:NSMakePoint([b[@"x"] doubleValue],[b[@"y"] doubleValue])];
}
#pragma mark - NativeKeyboardDelegate

-(NSInteger)kbDictate{
 if(!panel.visible||sessionLocked||!AXIsProcessTrusted())return 0;
 double now=NSProcessInfo.processInfo.systemUptime;
 if(now-lastDictateTime<0.45)return 3;
 if(!systemDictationEnabled()){
  openURL(@"x-apple.systempreferences:com.apple.Keyboard-Settings.extension");
  if(dictating){dictating=NO;[kbView setDictating:NO];}
  return -1;
 }
 if(dictating){
  NSInteger r=invokeDictationMenu(NO);
  if(r==-2&&now-lastDictateTime<1.5)return 3;
  lastDictateTime=now;
  dictating=NO;[kbView setDictating:NO];
  return 2;
 }
 NSInteger r=invokeDictationMenu(NO);
 if(r==1){lastDictateTime=now;dictating=YES;[kbView setDictating:YES];return 1;}
 if(r==2){lastDictateTime=now;dictating=NO;[kbView setDictating:NO];return 2;}
 if(r==-2&&now-lastDictateTime<1.5)return 3;
 return 0;
}
-(void)kbEmitKey:(NSString*)k mods:(NSArray<NSString*>*)mods isText:(BOOL)isText{
 if(!panel.visible||sessionLocked)return;
 if(dictating){dictating=NO;[kbView setDictating:NO];}
 contextPending=NO;
 key(k,mods,isText);
}
-(NSDictionary*)kbRimeAction:(NSString*)op value:(NSString*)val index:(NSInteger)idx{
 RimeBridge *rb=[self ensureRime];
 if(!rb)return nil;
 if(dictating){dictating=NO;[kbView setDictating:NO];}
 contextPending=NO;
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
 minimized=NO;ballPadSavedMode=0;[rime resetState];[D setBool:NO forKey:@"padOnly"];[D setInteger:m forKey:[self slot]];[self place];
}
-(void)kbSetPadStyle:(NSInteger)st{
 minimized=NO;if(st!=2&&ballPadSavedMode>0){[D setInteger:ballPadSavedMode forKey:[self slot]];ballPadSavedMode=0;}
 if(st==2)[rime resetState];[D setBool:(st==2) forKey:@"padOnly"];[D setBool:(st==1) forKey:@"floatPad"];[self place];
}
-(void)kbToggleLock{[self pin:nil];}
-(void)kbOpenSettings{[self settings:nil];}
-(void)kbToggleBall{
 if(minimized)[self exitBall];
 else{manualTime=NSProcessInfo.processInfo.systemUptime;clickSerial++;probeToken=0;selected=NO;locked=NO;[self enterBall];}
}
-(void)kbHide{
 if([self wantsBall]){manualTime=NSProcessInfo.processInfo.systemUptime;clickSerial++;probeToken=0;selected=NO;locked=NO;[self enterBall];}
 else [self hide];
}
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
-(void)syncClipboardView{
 if(kbView)[kbView setClipboardHistory:clipHistory pinned:clipPins];
}
-(void)pollClipboard{
 if(sessionLocked)return;
 NSPasteboard *pb=NSPasteboard.generalPasteboard;
 NSInteger cc=pb.changeCount;
 if(cc==lastClipChange)return;
 lastClipChange=cc;
 NSArray<NSPasteboardType> *types=pb.types;
 for(NSString *t in @[@"org.nspasteboard.ConcealedType",@"org.nspasteboard.TransientType",@"org.nspasteboard.AutoGeneratedType",@"com.agilebits.onepassword"]){
  if([types containsObject:t])return;
 }
 NSString *bid=NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier?:@"";
 if([bid isEqual:@"com.apple.keychainaccess"]||[bid isEqual:@"com.apple.Passwords"])return;
 NSString *str=[pb stringForType:NSPasteboardTypeString];
 if(![str isKindOfClass:NSString.class])return;
 NSString *trimmed=[str stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 if(!trimmed.length)return;
 if(str.length>4096)str=[str substringToIndex:4096];
 [clipHistory removeObject:str];
 [clipHistory insertObject:str atIndex:0];
 if(clipHistory.count>20)[clipHistory removeObjectsInRange:NSMakeRange(20,clipHistory.count-20)];
 [self syncClipboardView];
}
-(void)kbRefreshClipboard{
 [self pollClipboard];
 AFTER(.15,[self pollClipboard];);
}
-(void)kbPasteClipboardText:(NSString*)text{
 if(!panel.visible||sessionLocked||!text.length)return;
 contextPending=NO;
 if(text.length<=20&&[text rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location==NSNotFound){
  key(text,nil,YES);
 }else{
  NSPasteboard *pb=NSPasteboard.generalPasteboard;
  [pb clearContents];
  [pb setString:text forType:NSPasteboardTypeString];
  lastClipChange=pb.changeCount;
  key(@"V",@[@"command"],NO);
 }
}
-(void)kbClipboardTogglePin:(NSString*)text{
 if(!text.length)return;
 if([clipPins containsObject:text]){
  [clipPins removeObject:text];
  [kbView showToast:@"已取消置顶" duration:1.0];
 }else{
  [clipPins insertObject:text atIndex:0];
  if(clipPins.count>30)[clipPins removeObjectsInRange:NSMakeRange(30,clipPins.count-30)];
  [kbView showToast:@"已置顶到常用语" duration:1.0];
 }
 [D setObject:[clipPins copy] forKey:@"clipPins"];
 [self syncClipboardView];
}
-(void)kbClipboardDelete:(NSString*)text fromPinned:(BOOL)pinned{
 if(!text.length)return;
 if(pinned){
  [clipPins removeObject:text];
  [D setObject:[clipPins copy] forKey:@"clipPins"];
 }else{
  [clipHistory removeObject:text];
 }
 [self syncClipboardView];
}
-(void)kbClipboardClearHistory{
 [clipHistory removeAllObjects];
 [self syncClipboardView];
}
-(void)kbPadLayoutChanged:(CGRect)pad left:(CGRect)left space:(CGRect)space right:(CGRect)right soloBtn:(CGRect)soloBtn resize:(CGRect)resize{
 padRect=pad;padLeftRect=left;padSpaceRect=space;padRightRect=right;padSoloBtnRect=soloBtn;padResizeRect=resize;
}
-(void)change:(id)s{
 NSString*k=[s isKindOfClass:NSMenuItem.class]?[s representedObject]:[s identifier];
 if([k isEqual:@"nativeMT"]){
  [self releasePad];contextPending=NO;
  BOOL disable=!ON(disableMT);[D setBool:disable forKey:@"disableMT"];
  if(disable)[mt stop];else [mt start];return;
 }
 if([k isEqual:@"floatPad"]||[k isEqual:@"padOnly"]){
  [self releasePad];
  if(mode<4)[D setInteger:mode==3?5:4 forKey:[self slot]];
  if([k isEqual:@"floatPad"]&&ON(padOnly)){[D setBool:NO forKey:@"padOnly"];[D setBool:YES forKey:@"floatPad"];}
  else [D setBool:![D boolForKey:k] forKey:k];
  [self show];return;
 }
 if([k isEqual:@"bypass"]){
  ignorePhysical=!ignorePhysical;
  if(physical&&!ignorePhysical)[self hide];
  else if([self wantsBall]&&!panel.visible)[self enterBall];
  if(prefs.visible)[self settings:nil];
  return;
 }
 if([k isEqual:@"login"]){
  NSError *err=nil;
  NSURL *url=loginAgentURL();
  BOOL exists=[[NSFileManager defaultManager] fileExistsAtPath:url.path];
  if(exists){
   [[NSFileManager defaultManager] removeItemAtURL:url error:&err];
  }else{
   NSURL *app=NSBundle.mainBundle.bundleURL;
   NSDictionary *agent=@{@"Label":@"com.vamlzy.NotAKeyboard.login",
     @"ProgramArguments":@[@"/usr/bin/open",@"-a",app.path],
     @"RunAtLoad":@YES,@"LimitLoadToSessionType":@"Aqua"};
   [[NSFileManager defaultManager] createDirectoryAtURL:[url URLByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:&err];
   if(!err)[agent writeToURL:url error:&err];
  }
  if(err)[[NSAlert alertWithError:err] runModal];
 }else{
  [D setBool:![D boolForKey:k] forKey:k];
  if([k isEqual:@"closeOther"]) [self syncOther:ON(closeOther)];
  if([k isEqual:@"defaultBall"]){
   if([self wantsBall]&&!panel.visible)[self enterBall];
   else if(!ON(defaultBall)&&minimized)[self hide];
  }
 }
 [self place];if(prefs.visible)[self settings:nil];
}
-(void)reset:(id)s{minimized=NO;for(NSString*k in @[@"LHeight",@"PHeight",@"LSplitHeight",@"PSplitHeight",@"LBallPos",@"PBallPos",@"L4",@"L5",@"P4",@"P5",@"L4plus",@"L5plus",@"P4plus",@"P5plus",@"L4only",@"L5only",@"P4only",@"P5only"])[D removeObjectForKey:k];[self place];}
-(void)quit:(id)s{[NSApp terminate:nil];}
-(void)loginPanel:(id)sender{
 NSURL *url=[NSBundle.mainBundle URLForResource:@"NotAKeyboard" withExtension:@"ascconfig"];
 NSAlert *a=[NSAlert new];a.messageText=@"NotAKeyboard · 登录布局（实验）";
 a.informativeText=@"在系统面板编辑器中导入此面板并保存。使用 ABC 输入源，先在桌面测试大小写和符号。再到锁定屏幕的登录窗口无障碍选项启用系统键盘。自定义面板在登录窗口的可用性尚未验证，请保留默认键盘。";
 [a addButtonWithTitle:@"在访达中显示"];[a addButtonWithTitle:@"取消"];
 if([a runModal]==NSAlertFirstButtonReturn && url)[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[url]];
}
-(void)loginKeyboard:(id)sender{
 openURL(@"x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension");
}
-(NSMenu*)menu{
 NSMenu*m=[[NSMenu alloc]initWithTitle:@"NotAKeyboard"];
 void (^add)(NSString*,SEL,NSString*,BOOL)=^(NSString*t,SEL a,NSString*k,BOOL on){
  NSMenuItem*j=[m addItemWithTitle:t action:a keyEquivalent:@""];j.target=self;j.representedObject=k;j.state=on;
 };
 [m addItemWithTitle:[NSString stringWithFormat:@"Build 22 · %@ · %@",ready?@"界面就绪":@"界面未就绪",AXIsProcessTrusted()?@"已授权":@"需辅助功能授权"] action:nil keyEquivalent:@""];
 add(panel.visible&&!minimized&&!behind?@"隐藏键盘":@"显示键盘",@selector(toggle:),nil,NO);
 add(minimized?@"从悬浮球展开":@"缩成悬浮球",@selector(toggleBall:),nil,minimized);
 [m addItemWithTitle:[@"右键 · " stringByAppendingString:rightStatus?:@"CGEvent"] action:nil keyEquivalent:@""];
 add(@"查看登录布局（实验）…",@selector(loginPanel:),nil,NO);
 add(@"锁屏与登录 · 系统键盘设置…",@selector(loginKeyboard:),nil,NO);
 add(@"实验性 HID 多点触控板",@selector(change:),@"nativeMT",!ON(disableMT));
 NSString *mtInfo=@{@"native":@"已绑定系统多点驱动",@"starting":@"协商中",@"denied":@"未创建设备",@"unbound":@"未确认驱动绑定",@"noFeatures":@"未收到特性请求",@"off":@"已关闭"}[mt.status?:@""]?:mt.status;
 [m addItemWithTitle:[NSString stringWithFormat:@"触控板 · %@ · %@",mtInfo,mt.ready?@"原生":@"兼容"] action:nil keyEquivalent:@""];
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
 add(@"默认悬浮球（收起时保留）",@selector(change:),@"defaultBall",ON(defaultBall));
 add(@"悬浮胶囊显示听写键",@selector(change:),@"ballDictate",ON(ballDictate));
 add(@"悬浮胶囊显示触摸板键",@selector(change:),@"ballPad",ON(ballPad));
 add(@"点击输入框自动弹出",@selector(change:),@"autoPopup",ON(autoPopup));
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
  NSArray*lines=@[@"NotAKeyboard",@"版本 V0.2",@"为平板上的 macOS 设计的触控键盘。",@"支持全键盘与九宫格拼音，可分离、悬浮。",@"用分离键盘中央的触摸板控制指针，",@"长按睡眠键 1.5 秒即可让 Mac 睡眠。",@"@Vam-lzy"];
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
 if(!prefs)prefs=[self window:@"NotAKeyboard 设置" width:620 height:836];
 NSView*v=prefs.contentView;for(NSView*x in v.subviews.copy)[x removeFromSuperview];
 NSArray *items=@[@[@"login",@"登录后启动"],@[@"defaultBall",@"默认悬浮球（收起时保留悬浮球，防止键盘消失）"],@[@"ballDictate",@"悬浮胶囊显示听写键"],@[@"ballPad",@"悬浮胶囊显示触摸板键"],@[@"autoPopup",@"点击输入框自动弹出（关闭后仅手动呼出）"],@[@"avoid",@"自动避让输入框"],@[@"fn",@"显示 F1 – F12 功能键行（26 键）"],@[@"sound",@"按键音"],@[@"closeOther",@"关闭其他软键盘（Erhai 1.3 自动静默共存）"]];
 int y=788;
 for(NSArray*a in items){
  NSSwitch*w=[[NSSwitch alloc]initWithFrame:NSMakeRect(540,y,52,30)];w.identifier=a[0];w.state=[a[0] isEqual:@"login"]?[[NSFileManager defaultManager] fileExistsAtPath:loginAgentURL().path]:[D boolForKey:a[0]];w.target=self;w.action=@selector(change:);[v addSubview:w];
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
-(void)secure:(NSNotification*)n{sessionLocked=YES;probeToken=0;hidTouchActive=NO;[mt stop];guardingPress=NO;closeRightDevice();[kbView cancelAllTouches];[self watchEditor];[self hide];}
-(void)awake:(NSNotification*)n{if(!sessionLocked)return;sessionLocked=NO;if(!ON(disableMT))[mt start];startRightDevice();if(ON(closeOther))[self syncOther:YES];[self watchEditor];[self checkHardware];AFTER(.25,if([self wantsBall]&&!self->panel.visible)[self enterBall];);}
-(void)applicationDidFinishLaunching:(NSNotification*)note{
 [D registerDefaults:@{@"defaultBall":@YES,@"ballDictate":@YES,@"ballPad":@YES,@"autoPopup":@YES,@"avoid":@YES,@"fn":@YES,@"alpha":@1,@"L":@1,@"P":@1,@"padSpeed":@2,@"glassBlur":@82,@"glassClear":@65}];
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
 clipHistory=[NSMutableArray new];
 clipPins=[NSMutableArray new];
 NSArray *savedPins=[D arrayForKey:@"clipPins"];
 if([savedPins isKindOfClass:NSArray.class]){
  for(id x in savedPins)if([x isKindOfClass:NSString.class]&&clipPins.count<30)[clipPins addObject:x];
 }
 lastClipChange=NSPasteboard.generalPasteboard.changeCount-1;
 [self pollClipboard];
 [self syncClipboardView];
 [panel.contentView addSubview:kbView];
 Surface *surface=[[Surface alloc]initWithFrame:panel.contentView.bounds];padSurface=surface;surface.autoresizingMask=kbView.autoresizingMask;
 Fingers *g=[[Fingers alloc]initWithTarget:nil action:nil];g.allowedTouchTypes=NSTouchTypeMaskDirect;g.delaysPrimaryMouseButtonEvents=YES;[surface addGestureRecognizer:g];[panel.contentView addSubview:surface];
 __weak App*weak=self;
 surface.flushFrame=^{App *a=weak;if(a)[a->mt flush];};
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
     [a->kbView setPadButton:@"padSpace" pressed:NO];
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
    NSInteger zones[3];int zc=0;
    zones[zc++]=1;
    if(ON(ballDictate))zones[zc++]=2;
    if(ON(ballPad))zones[zc++]=3;
    int idx=(int)(n.y/(a->panel.frame.size.height/(double)zc));
    if(idx<0)idx=0;if(idx>=zc)idx=zc-1;
    a->ballZone=zones[idx];
    [a->kbView setBallActiveZone:a->ballZone];
   }else if([a->ballTouchId isEqual:tid]){
    if([p isEqual:@"move"]){
     double dx=screenPt.x-a->ballDragStart.x,dy=screenPt.y-a->ballDragStart.y;
     if(!a->ballMoved&&hypot(dx,dy)>12)a->ballMoved=YES;
     if(a->ballMoved){
      NSRect f=NSScreen.screens.firstObject.visibleFrame;
      NSRect r=NSConstrainRect(NSMakeRect(a->ballStartOrigin.x+dx,a->ballStartOrigin.y+dy,a->panel.frame.size.width,a->panel.frame.size.height),f);
      [a->panel setFrameOrigin:r.origin];
     }
    }else{
     NSInteger z=a->ballZone;
     a->ballTouchId=nil;a->ballZone=0;
     [a->kbView setBallActiveZone:0];
     if([p isEqual:@"up"]&&!a->ballMoved){
      if(z==2&&ON(ballDictate)){
       if(ON(sound))[a kbPlaySound];
       [a kbDictate];
      }else if(z==3&&ON(ballPad)){
       if(ON(sound))[a kbPlaySound];
       [a exitBallToPad];
      }else{
       [a exitBall];
      }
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
   if(!onOverlay&&!CGRectIsEmpty(a->padSpaceRect)&&CGRectContainsPoint(a->padSpaceRect,n)){
    a->nativeRole[tid]=@"space";a->spaceBtnDownPt=n;a->padTime=now;
    [a->kbView setPadButton:@"padSpace" pressed:YES];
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
    if([role isEqual:@"space"]){
     if([p isEqual:@"move"])return;
     [a->nativeRole removeObjectForKey:tid];
     [a->kbView setPadButton:@"padSpace" pressed:NO];
     if([p isEqual:@"up"]&&hypot(n.x-a->spaceBtnDownPt.x,n.y-a->spaceBtnDownPt.y)<30){
      a->padTime=now;
      if(ON(sound))[a kbPlaySound];
      [a kbEmitKey:@"空格" mods:@[] isText:NO];
     }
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
 ready=YES;NSDictionary *session=CFBridgingRelease(CGSessionCopyCurrentDictionary());sessionLocked=[session[@"CGSSessionScreenIsLocked"] boolValue];if(!sessionLocked)startRightDevice();mt=[PadClient new];if(!sessionLocked&&!ON(disableMT))[mt start];else [mt stop];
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
   if(b->sessionLocked||b->locked||b->minimized||!b->panel.visible||b->behind||!ON(autoPopup))return;
   if((b->mode>=4&&ON(padOnly))||now-b->padTime<1.0)return;
   if(now-b->manualTime<.4||now-b->lastTap<.45||b->fingers.count||b->leftBtnDown||b->dragging)return;
   NSRect r=NSZeroRect;
   if(!focusedAt(NSEvent.mouseLocation,&r)){b->selected=NO;[b tuckBehind];}
  );
 }];
 [self watchEditor];
 lastTrust=AXIsProcessTrusted();
 [self updateHealth];
 [self syncOther:(lastTrust&&ON(closeOther))];
 [self setupHardwareWatch];
 [self setupTouchWatch];
 if([self wantsBall]&&!panel.visible)[self enterBall];
 // Cleanly restore Erhai keyboard even on SIGTERM (e.g. pkill / upgrade).
 signal(SIGTERM,SIG_IGN);
 termSrc=dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL,SIGTERM,0,dispatch_get_main_queue());
 dispatch_source_set_event_handler(termSrc,^{[weak syncOther:NO];[NSApp terminate:nil];});
 dispatch_resume(termSrc);
 // Accessory input sources can be reselected without changing the current layout.
 NSTimer *bgTimer=[NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *timer){
  App *a=weak;if(!a){[timer invalidate];return;}
  if(a->sessionLocked)return;
  [a pollClipboard];
  BOOL trust=AXIsProcessTrusted();
  if(trust!=a->lastTrust)[a updateHealth];
  else if(trust&&ON(closeOther))[a syncOther:YES];
  else if(!trust&&(ON(restoreErhai)||ON(restoreErhaiIconOnly)))[a syncOther:NO];
 }];
 bgTimer.tolerance=0.5;
 [NSDistributedNotificationCenter.defaultCenter addObserverForName:(__bridge NSString*)kTISNotifySelectedKeyboardInputSourceChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){if(ON(closeOther))[weak syncOther:YES];}];
 [NSDistributedNotificationCenter.defaultCenter addObserverForName:@"AppleInterfaceThemeChangedNotification" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[weak refresh];}];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screen:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
 [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(secure:) name:@"com.apple.screenIsLocked" object:nil];
 [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(awake:) name:@"com.apple.screenIsUnlocked" object:nil];
 // Dock activation and return to the editor are not outside taps.
 void (^clicked)(void)=^{App *a=weak;if(!a||a->hidTouchReady)return;NSPoint point=NSEvent.mouseLocation;dispatch_async(dispatch_get_main_queue(),^{[a probe:YES point:point];});};
 [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent*(NSEvent*e){App*a=weak;if(a&&e.window&&(e.window==a->prefs||e.window==a->about)){a->clickSerial++;a->probeToken=0;a->selected=NO;[a tuckBehind];}return e;}];
 monitor=[NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown|NSEventMaskLeftMouseDragged handler:^(NSEvent*e){
  if(e.CGEvent&&CGEventGetIntegerValueField(e.CGEvent,kCGEventSourceUserData)==0x4e414b)return;
  NSPoint pt=e.window?[e.window convertPointToScreen:e.locationInWindow]:e.locationInWindow;
  if(e.subtype==NSEventSubtypeTabletPoint&&e.CGEvent){
   // Stylus (ErhaiPen) delivers reliable CG screen coordinates via CGEventGetLocation.
   CGPoint cg=CGEventGetLocation(e.CGEvent);
   pt=NSMakePoint(cg.x,NSMaxY(NSScreen.screens.firstObject.frame)-cg.y);
  }
  if(e.type==NSEventTypeLeftMouseDragged){
   App *a=weak;
   if(a&&a->probeToken&&!a->directTap&&hypot(pt.x-a->tapPoint.x,pt.y-a->tapPoint.y)>12.0)a->probeToken=0;
   return;
  }
  App *a=weak;
  if(a&&a->panel.visible&&!a->behind&&NSPointInRect(pt,a->panel.frame))return;
  [a probe:NO point:pt];
 }];
 SEL sel=NSSelectorFromString(@"addBackgroundTouchMonitorWithHandler:");
 if([NSEvent respondsToSelector:sel])background=((id(*)(id,SEL,id))objc_msgSend)(NSEvent.class,sel,clicked);
 if(!sessionLocked&&!AXIsProcessTrusted()){[self settings:nil];AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString*)kAXTrustedCheckOptionPrompt:@YES});}
}
@end
int main(int argc,const char**argv){@autoreleasepool{NSApplication *a=NSApplication.sharedApplication;static App *delegate;delegate=[App new];a.delegate=delegate;[a setActivationPolicy:NSApplicationActivationPolicyRegular];[a run];return 0;}}
