// SPDX-License-Identifier: GPL-2.0-only
#pragma once
#include "Frame.h"
#include "TrackpadFeatures.h"
struct Encoder {
 erhaimt::FrameClock clock{};
 erhaiwire::Contacts last{};
 erhaimt::InputReport encode(PadFrame f,uint64_t ms){
  auto now=last.released();
  for(int i=0;i<5;i++)if(f.active&(1<<i)){
   now.slots[i]={uint16_t((uint32_t(f.x[i])*erhaimt::surface.maxX+32767)/65535),
                 uint16_t((uint32_t(f.y[i])*erhaimt::surface.maxY+32767)/65535),3};
  }
  erhaimt::InputReport out{};
  out.encode(last,now,erhaimt::surface,clock.next(ms));
  last=now;
  return out;
 }
};
