// SPDX-License-Identifier: GPL-2.0-only
#import <Foundation/Foundation.h>
#import <IOKit/hidsystem/IOHIDUserDevice.h>
#import <mach/mach_time.h>
#include <unistd.h>
#include <sys/socket.h>
#include "Encoder.h"
using namespace erhaimt;
static Features features{0,true};
static unsigned reads,enabled=1;
static void status(char code){send(0,&code,1,MSG_DONTWAIT);}
static bool bound(NSString *serial){
 io_iterator_t it=0;
 if(IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("AppleMultitouchTrackpadHIDEventDriver"),&it)!=KERN_SUCCESS)return false;
 bool found=false;
 while(io_service_t svc=IOIteratorNext(it)){
  id value=CFBridgingRelease(IORegistryEntrySearchCFProperty(svc,kIOServicePlane,CFSTR(kIOHIDSerialNumberKey),NULL,kIORegistryIterateRecursively|kIORegistryIterateParents));
  IOObjectRelease(svc);
  if([serial isEqual:value]){found=true;break;}
 }
 IOObjectRelease(it);return found;
}
int main(){@autoreleasepool{
 if(isatty(0)||getppid()==1)return 1;
 NSString *serial=[NSString stringWithFormat:@"NAK-MT-%d",getpid()];
 NSDictionary *props=@{@kIOHIDReportDescriptorKey:[NSData dataWithBytes:kTrackpadDescriptor length:sizeof kTrackpadDescriptor],
 @kIOHIDProductKey:@"NotAKeyboard Virtual Trackpad",@kIOHIDTransportKey:@"USB",
 @kIOHIDSerialNumberKey:serial,@kIOHIDVendorIDKey:@0x05ac,@kIOHIDProductIDKey:@0x0265,
 @kIOHIDLocationIDKey:@0x4e414b20,@kIOHIDBuiltInKey:@NO};
 auto dev=IOHIDUserDeviceCreateWithProperties(NULL,(__bridge CFDictionaryRef)props,IOHIDUserDeviceOptionsCreateOnActivate);
 if(!dev){status('D');return 2;}
 IOHIDUserDeviceRegisterGetReportBlock(dev,^IOReturn(IOHIDReportType type,uint32_t ident,uint8_t *p,CFIndex *n){
  if(type!=kIOHIDReportTypeFeature||!p||!n||*n<0)return kIOReturnUnsupported;
  FeatureReport r{};
  auto result=features.get(ident,surface,*n,r);
  if(result!=GetResult::success)return result==GetResult::shortBuffer?kIOReturnNoSpace:kIOReturnUnsupported;
  memcpy(p,r.bytes,r.length);*n=r.length;__atomic_add_fetch(&reads,1,__ATOMIC_RELEASE);return kIOReturnSuccess;
 });
 IOHIDUserDeviceRegisterSetReportBlock(dev,^IOReturn(IOHIDReportType type,uint32_t ident,const uint8_t *p,CFIndex n){
  if(type!=kIOHIDReportTypeFeature||!p||n<1||n>2)return kIOReturnUnsupported;
  uint8_t pair[]={(uint8_t)ident,p[0]};
  if(!features.set(ident,n==1?pair:p,2,surface))return kIOReturnUnsupported;
  __atomic_store_n(&enabled,features.enabled,__ATOMIC_RELEASE);return kIOReturnSuccess;
 });
 IOHIDUserDeviceSetDispatchQueue(dev,dispatch_queue_create("nak.mt.features",DISPATCH_QUEUE_SERIAL));
 IOHIDUserDeviceSetCancelHandler(dev,^{CFRelease(dev);});
 IOHIDUserDeviceActivate(dev);
 bool ready=false;
 for(int i=0;i<40&&getppid()!=1;i++){
  usleep(125000);
  if(__atomic_load_n(&reads,__ATOMIC_ACQUIRE)&&__atomic_load_n(&enabled,__ATOMIC_ACQUIRE)&&bound(serial)){ready=true;break;}
 }
 if(!ready){status(__atomic_load_n(&reads,__ATOMIC_ACQUIRE)?'B':'N');IOHIDUserDeviceCancel(dev);return 3;}
 Encoder encoder{};
 auto post=[&](PadFrame f){
  auto report=encoder.encode(f,clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1000000);
  return IOHIDUserDeviceHandleReportWithTimeStamp(dev,mach_absolute_time(),report.bytes,report.length)==kIOReturnSuccess;
 };
 if(!post({})){status('E');IOHIDUserDeviceCancel(dev);return 4;}
 status('R');
 PadFrame frame{};
 while(recv(0,&frame,sizeof frame,MSG_WAITALL)==sizeof frame){
  if(!__atomic_load_n(&enabled,__ATOMIC_ACQUIRE)||!post(frame)){status('E');break;}
 }
 post({});IOHIDUserDeviceCancel(dev);return 0;
}}
