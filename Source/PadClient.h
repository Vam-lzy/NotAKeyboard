#import <fcntl.h>
#import <sys/socket.h>
#import <unistd.h>
#import "MT20/Frame.h"

// Main-thread only. A frame is never split between native and compatibility paths.
@interface PadClient:NSObject {
 NSTask *_task;
 int _fd; BOOL _dirty;
 struct PadFrame _frame;
 NSNumber *_ids[5];
}
@property(nonatomic,readonly) BOOL ready;
@property(nonatomic,readonly) NSString *status;
-(void)start;
-(void)stop;
-(void)releaseContacts;
-(void)flush;
-(void)contact:(NSNumber*)tid phase:(NSString*)phase point:(NSPoint)p bounds:(CGRect)bounds;
@end
@implementation PadClient
-(id)init{if((self=[super init])){_fd=-1;_status=@"off";}return self;}
-(void)end:(NSString*)reason{
 if(_fd>=0){close(_fd);_fd=-1;}
 _task=nil;_dirty=NO;_ready=NO;_status=reason;
 _frame=(struct PadFrame){0};for(int i=0;i<5;i++)_ids[i]=nil;
 [D setObject:reason forKey:@"mtStatus"];
}
-(void)stop{[self releaseContacts];[self end:@"off"];}
-(void)start{
 if(_fd>=0)return;
 [self end:@"starting"];
 int pair[2];
 if(socketpair(AF_UNIX,SOCK_STREAM,0,pair)){[self end:@"socket"];return;}
 _fd=pair[0];int yes=1;
 setsockopt(_fd,SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof yes);
 fcntl(_fd,F_SETFD,FD_CLOEXEC);
 NSFileHandle *child=[[NSFileHandle alloc]initWithFileDescriptor:pair[1] closeOnDealloc:YES];
 _task=[NSTask new];_task.standardInput=child;
 NSURL *helper=[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"Contents/Helpers/NAKTrackpad.app"];
 // NSTask rejects a nil URL before a fallback can be selected.
 NSURL *exe=[NSBundle bundleWithURL:helper].executableURL ?: [NSBundle.mainBundle URLForAuxiliaryExecutable:@"NAKTrackpad"];
 if(exe)_task.executableURL=exe;
 BOOL launched=exe&&[_task launchAndReturnError:nil];
 [child closeFile];
 if(!launched){[self end:@"launch"];return;}
 NSTask *task=_task;
 [NSTimer scheduledTimerWithTimeInterval:.25 repeats:YES block:^(NSTimer *t){
  if(task!=self->_task){[t invalidate];return;}
  char code=0;ssize_t n=recv(self->_fd,&code,1,MSG_DONTWAIT);
  if(n==1&&code=='R'){
   self->_ready=YES;self->_status=@"native";[D setObject:@"native" forKey:@"mtStatus"];return;
  }
  if(n<0&&(errno==EINTR||errno==EAGAIN))return;
  NSString *reason=@{@68:@"denied",@78:@"noFeatures",@66:@"unbound",@69:@"reportError"}[@(code)]?:@"exit";
  [self end:reason];[t invalidate];
 }];
}
-(void)publish{
 if(_ready&&send(_fd,&_frame,sizeof _frame,MSG_DONTWAIT)!=sizeof _frame)[self end:@"sendError"];
}
-(void)flush{if(_dirty){_dirty=NO;[self publish];}}
-(void)releaseContacts{
 if(!_frame.active){[self flush];return;}
 _dirty=NO;
 _frame=(struct PadFrame){0};for(int j=0;j<5;j++)_ids[j]=nil;
 [self publish];
}
-(void)contact:(NSNumber*)tid phase:(NSString*)phase point:(NSPoint)p bounds:(CGRect)b{
 if(!_ready)return;
 if([phase isEqual:@"cancel"]||CGRectIsEmpty(b)){[self releaseContacts];return;}
 int slot=0;
 while(slot<5&&![_ids[slot] isEqual:tid])slot++;
 if(slot==5){
  if(![phase isEqual:@"down"])return;
  slot=0;while(slot<5&&_ids[slot])slot++;
  if(slot==5)return;
  _ids[slot]=tid;
 }
 if([phase isEqual:@"up"]){_ids[slot]=nil;_frame.active&=~(1u<<slot);}
 else{
  _frame.active|=1u<<slot;
  _frame.x[slot]=lround(65535*fmin(1,fmax(0,(p.x-b.origin.x)/b.size.width)));
  _frame.y[slot]=lround(65535*fmin(1,fmax(0,(p.y-b.origin.y)/b.size.height)));
 }
 _dirty=YES;
}
@end
