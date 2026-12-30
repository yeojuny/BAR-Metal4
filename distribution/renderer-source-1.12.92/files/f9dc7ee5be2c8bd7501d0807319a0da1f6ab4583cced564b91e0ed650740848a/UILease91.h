/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "UIOptions92.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <array>
#include <algorithm>
#include <atomic>
#include <memory>

namespace rendering::metal4::uiLease91 {
enum class Use { Fill, Edge, Grid, Plan };
struct Slot {
 __strong id<MTLBuffer> buffer=nil;
 __strong id<MTL4ArgumentTable> table=nil,fragment=nil;
 std::atomic<bool> busy{false};
 size_t capacity=0,footprint=0;
};
struct Pin {
 std::shared_ptr<Slot> held;
 ~Pin(){ if(held)held->busy.store(false,std::memory_order_release); }
};
}
@interface BARUIFrameHold91 : NSObject {
 @public rendering::metal4::uiLease91::Pin pin;
}
@end
#ifdef BAR_UI_FRAME_HOLD_IMPL
@implementation BARUIFrameHold91
@end
#endif
namespace rendering::metal4::uiLease91 {
inline id<MTL4ArgumentTable> NewTable(id<MTLDevice> dev,unsigned buffers,unsigned textures){
 auto d=[MTL4ArgumentTableDescriptor new];d.maxBufferBindCount=buffers;d.maxTextureBindCount=textures;d.initializeBindings=YES;
 NSError* error=nil;return [dev newArgumentTableWithDescriptor:d error:&error];
}
// Only the lease's serialized preparation thread may mutate this list. A frame
// token is held in the very same retirement set as its ordinary GPU resources.
// Only token destruction makes the slot available to a later preparation.
template<Use K> class Pool {
 __strong id<MTLDevice> device=nil;
 std::array<std::shared_ptr<Slot>,6> slots{};
 size_t bytes=0,count=0;
 static constexpr bool Grid=K==Use::Grid,Plan=K==Use::Plan;
 static constexpr unsigned Tables=Grid?2:1;
 using Ptr=std::shared_ptr<Slot>;
 static Slot* lock(const Ptr& p){
  if(p&& !p->busy.exchange(true,std::memory_order_acquire))return p.get();
  return nullptr;
 }
public:
 static constexpr size_t Limit=65536;
 size_t Bytes()const{return bytes;}
 size_t Count()const{return count;}
 void Clear(){slots={};bytes=0;count=0;device=nil;}
 template<class Lease> Slot* acquire(Lease& lease,size_t need){
  if(!uiRelease92::enabled()||!need||need>Limit)return nullptr;
  auto dev=lease.Device();
  if(device!=dev){Clear();device=dev;}
  size_t replace=slots.size();
  auto pin=[&](const Ptr& s)->Slot*{
   auto token=[BARUIFrameHold91 new];
   if(!token){s->busy.store(false,std::memory_order_release);return nullptr;}
   token->pin.held=s;lease.Retain(token);return s.get();
  };
  for(size_t i=0;i<count;++i){
   auto& s=slots[i];
   if(s->capacity<need){
    if(!s->busy.load(std::memory_order_acquire))replace=i;
    continue;
   }
   if(lock(s)){
    return pin(s);
   }
  }
  if(replace==slots.size()){
   if(count==slots.size())return nullptr;
   replace=count;
  }
  size_t length=need;
  if constexpr(Plan){ length=256;while(length<need)length*=2; }
  if(length>dev.maxBufferLength)return nullptr;
  auto s=std::make_shared<Slot>();
  s->buffer=[dev newBufferWithLength:length options:MTLResourceStorageModeShared];
  if(!s->buffer||!s->buffer.contents)return nullptr;
  s->capacity=length;s->footprint=std::max(length,size_t(s->buffer.allocatedSize));
  if(s->footprint>Limit)return nullptr;
  s->table=NewTable(dev,Grid?2:(K==Use::Edge?4:3),Grid||Plan?1:0);
  if constexpr(Grid)s->fragment=NewTable(dev,2,0);
  if(!s->table||(Grid&&!s->fragment))return nullptr;
  s->busy.store(true,std::memory_order_relaxed);
  if(!pin(s))return nullptr;
  if(replace==count)++count;else bytes-=slots[replace]->footprint;
  bytes+=s->footprint;slots[replace]=s;
  return s.get();
 }
};
inline constexpr size_t AlphaOffset=160;
inline void BindGridFragment(Slot& slot,const void* alpha,size_t length){
 std::memcpy(static_cast<unsigned char*>(slot.buffer.contents)+AlphaOffset,alpha,length);
 [slot.fragment setAddress:slot.buffer.gpuAddress atIndex:0];
 [slot.fragment setAddress:slot.buffer.gpuAddress+AlphaOffset atIndex:1];
}
}
