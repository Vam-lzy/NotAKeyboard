#import <IOKit/hidsystem/IOHIDUserDevice.h>
#import <mach/mach_time.h>

// Relative mouse, three buttons and signed 8-bit X/Y. Never reports motion.
static IOHIDUserDeviceRef rightDevice;
static NSString *rightStatus;
static void closeRightDevice(void){
 if(!rightDevice)return;
 IOHIDUserDeviceCancel(rightDevice);
 rightDevice=NULL;
}
static void startRightDevice(void){
 if(rightDevice)return;
 static const uint8_t desc[]={
  0x05,1,0x09,2,0xa1,1,0x09,1,0xa1,0,
  0x05,9,0x19,1,0x29,3,0x15,0,0x25,1,0x95,3,0x75,1,0x81,2,
  0x95,1,0x75,5,0x81,3,0x05,1,0x09,0x30,0x09,0x31,
  0x15,0x81,0x25,0x7f,0x75,8,0x95,2,0x81,6,0xc0,0xc0};
 NSDictionary *props=@{@kIOHIDReportDescriptorKey:[NSData dataWithBytes:desc length:sizeof desc],
  @kIOHIDProductKey:@"NotAKeyboard Virtual Mouse",@kIOHIDTransportKey:@"Virtual"};
 IOHIDUserDeviceRef dev=IOHIDUserDeviceCreateWithProperties(NULL,(__bridge CFDictionaryRef)props,IOHIDUserDeviceOptionsCreateOnActivate);
 if(!dev){rightStatus=@"CGEvent（未创建 HID 设备）";return;}
 IOHIDUserDeviceSetDispatchQueue(dev,dispatch_queue_create("com.vamlzy.nak.mouse",DISPATCH_QUEUE_SERIAL));
 IOHIDUserDeviceSetCancelHandler(dev,^{CFRelease(dev);});
 IOHIDUserDeviceActivate(dev);
 rightDevice=dev;rightStatus=@"HID 设备已创建，待点按";
}
static BOOL rightReport(uint8_t button){
 uint8_t report[]={button,0,0};
 return IOHIDUserDeviceHandleReportWithTimeStamp(rightDevice,mach_absolute_time(),report,sizeof report)==kIOReturnSuccess;
}
static BOOL sendRightClick(void){
 if(!rightDevice)return NO;
 if(!rightReport(2)){
  closeRightDevice();rightStatus=@"CGEvent（HID 按下失败）";return NO;
 }
 // Never replay the click after a successful press.
 if(!rightReport(0)&&!rightReport(0)){
  closeRightDevice();rightStatus=@"HID 释放失败，已断开设备";
 }else rightStatus=@"HID 右键报告已提交";
 return YES;
}
