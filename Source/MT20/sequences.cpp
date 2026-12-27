#include "Encoder.h"
#include <cassert>
int main(){
 Encoder e{}; PadFrame f{};
 auto phase=[](auto &r,int n){return r.bytes[12+9*n+3]>>5;};
 for(int i=0;i<5;i++)f.x[i]=f.y[i]=10000+i*9000;
 f.active=3;auto r=e.encode(f,0);assert(r.length==30&&phase(r,0)==3&&phase(r,1)==3);
 f.active=0;r=e.encode(f,1);assert(phase(r,0)==7&&phase(r,1)==7);
 f.active=1;r=e.encode(f,2);assert(r.length==21&&phase(r,0)==3);
 f.x[0]+=3000;r=e.encode(f,3);assert(phase(r,0)==4);
 f.active=0;e.encode(f,4);
 f.active=7;r=e.encode(f,5);assert(r.length==39);
 for(int j=0;j<60;j++){
  for(int i=0;i<3;i++)f.x[i]+=100;
  r=e.encode(f,6+j);for(int i=0;i<3;i++)assert(phase(r,i)==4);
 }
 f.active=5;r=e.encode(f,66);assert(phase(r,1)==7&&phase(r,2)==4);
 f.active=0;r=e.encode(f,67);assert(r.length==30&&phase(r,0)==7&&phase(r,1)==7);
 f.active=31;r=e.encode(f,68);assert(r.length==57);
 r=e.encode({},69);for(int i=0;i<5;i++)assert(phase(r,i)==7);
 assert(!e.last.occupied());
}
