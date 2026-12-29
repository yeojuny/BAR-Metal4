#pragma once
// Scratch candidate for the three immutable uploads in deferred lights.
// The cache, each prepared consumer and each submission all pin the storage.
// Completion is also required. A dropped or failed prepare never frees a slot
// for reuse just because its CPU references have disappeared.
#include <array>
#include <atomic>
#include <memory>
#include <vector>
#include <stdexcept>
namespace studioLights89 {
struct Slot {
 __strong id<MTLBuffer> value=nil;
 std::atomic<size_t> users{0};
};
using Token=std::shared_ptr<Slot>;
struct Pool {
 // Owned and accessed by the same serialized prepare/clear path as buffers.
 std::array<Token,24> bank{};
 const void* context=nullptr;
 __strong id<MTLDevice> device=nil;
 void reset(){bank={};device=nil;context=nullptr;}
 template<class Lease> void begin(Lease& lease){
  if(context!=lease.ContextIdentity()||device!=lease.Device()){
   reset();context=lease.ContextIdentity();device=lease.Device();
  }
 }
 template<class Create> Token checkout(size_t bytes,Create&& make,bool& recycled){
  Token* open=nullptr;
  for(auto& slot:bank){
   if(!slot){if(!open)open=&slot;continue;}
   if(slot.use_count()!=1||slot->users.load(std::memory_order_acquire)!=0)continue;
   if(slot->value.length==bytes){recycled=true;return slot;}
  }
  if(!open)return {};
  auto next=std::make_shared<Slot>();next->value=make();*open=next;return next;
 }
};
struct PinList {
 std::vector<Token> keep;
 void pin(const Token& active){
  if(!active)return;
  keep.push_back(active);
  active->users.fetch_add(1,std::memory_order_relaxed);
 }
 void retire(){
  for(const auto& token:keep)
   if(!token->users.fetch_sub(1,std::memory_order_release))throw std::logic_error("Duplicate deferred light retirement");
 }
};
} // namespace
@interface StudioDeferredPins89 : NSObject {
 @public studioLights89::PinList pins;
}
@end
@implementation StudioDeferredPins89
@end
