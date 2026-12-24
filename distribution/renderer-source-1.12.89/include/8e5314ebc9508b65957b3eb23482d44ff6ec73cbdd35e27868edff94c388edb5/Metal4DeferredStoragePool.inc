// Physical storage only. Logical versions, copies, clears and producer state
// remain owned by PreparedCUSDeferred and its original publication graph.
#include <mutex>
#include <vector>
@interface M4DeferredStorageLifetime : NSObject {
@public
 std::shared_ptr<const void> owner;
}
@end
@implementation M4DeferredStorageLifetime
@end
namespace rendering::metal4 { namespace {
// Value-only optional MRT174 counters; never retain another storage owner.
struct DeferredStorageObservation174 {bool requested=false,hit=false;uint64_t allocatedBytes=0;};
struct Storage {
 std::array<id<MTLTexture>,5> colors{};
 __strong id<MTLTexture> depth=nil,combinedColor=nil;
};
struct DeferredStoragePool {
 struct Slot {const Runtime* context;std::shared_ptr<Storage> owner;uint64_t bytes;};
 std::mutex mutex;std::vector<Slot> slots;uint64_t bytes=0;
 static constexpr uint64_t MaxBytes=uint64_t{256}<<20;
 static constexpr size_t MaxSlots=8;
};
#include "MRTExtra89.inc"
DeferredStoragePool& DeferredPool(){static DeferredStoragePool pool;return pool;}
std::shared_ptr<Storage> AcquireDeferredStorage(RuntimeLease& lease,uint32_t width,uint32_t height,bool combined,DeferredStorageObservation174* observation,const MRTExtraRequest89& extraRequest89,MRTExtraReceipt89& extra89)
{
 Require(width&&height&&width<=lease.Capabilities().maxTextureDimension2D&&height<=lease.Capabilities().maxTextureDimension2D,"Original MRT extent exceeds actual native storage limit");
 if(observation){*observation={};observation->requested=true;}
 auto& pool=DeferredPool();std::lock_guard<std::mutex> lock(pool.mutex);
 std::shared_ptr<Storage> result;
 auto* extra=ExtraState89();std::unique_lock<std::mutex> exclusive;
 if(extra){
  exclusive=std::unique_lock<std::mutex>(extra->mutex);
  if(extra->owner){
   const bool exact=extra->Exact(lease,width,height,combined);
   if(!exact||pool.slots.size()>=DeferredStoragePool::MaxSlots||!ExtraHeadroom89(lease,extra->bytes,extra89)){
    extra89.dropReason=!exact?1:pool.slots.size()>=DeferredStoragePool::MaxSlots?2:3;extra->Clear();
   }
  }
 }
 for(const auto& slot:pool.slots){
  if(slot.owner.use_count()==1&&slot.context==lease.ContextIdentity()&&slot.owner->depth.device==lease.Device()&&slot.owner->depth.width==width&&slot.owner->depth.height==height&&bool(slot.owner->combinedColor)==combined){result=slot.owner;break;}
 }
 // Base lookup takes precedence, without changing any original predicate.
 if(!result&&extra&&extra->owner){
  const auto users=extra->owner.use_count();
  if(mrtExtraPolicy89::CanReuse(extraRequest89.eligible,extra->Exact(lease,width,height,combined),extra->complete,users,extra->submit,extra->producer,extraRequest89.submit,extraRequest89.producer)){
   extra89.priorSubmit=extra->submit;extra89.priorDraw=extra->draw;extra89.priorProducer=extra->producer;extra89.priorComplete=true;extra89.priorUsers=users;extra89.bytes=extra->bytes;
   extra89.reused=true;result=extra->owner;extra89.owner=uint64_t(reinterpret_cast<uintptr_t>(result.get()));extra->Stamp(extraRequest89);
  }
 }
 if(observation)observation->hit=bool(result);
 if(!result){
  result=std::make_shared<Storage>();
  auto allocate=[&](MTLPixelFormat format){auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:width height:height mipmapped:NO];d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;auto image=[lease.Device()newTextureWithDescriptor:d];Require(image!=nil,"Cannot allocate original deferred output storage");return image;};
  for(auto& color:result->colors)color=allocate(MTLPixelFormatRGBA8Unorm);
  if(combined)result->combinedColor=allocate(MTLPixelFormatRGBA8Unorm);
  result->depth=allocate(MTLPixelFormatDepth32Float);
  uint64_t bytes=result->depth.allocatedSize+result->combinedColor.allocatedSize;
  for(auto color:result->colors)bytes+=color.allocatedSize;
  if(observation)observation->allocatedBytes=bytes;
  if(bytes<=DeferredStoragePool::MaxBytes){
   for(auto it=pool.slots.begin();it!=pool.slots.end()&&(pool.slots.size()>=DeferredStoragePool::MaxSlots||pool.bytes>DeferredStoragePool::MaxBytes-bytes);){
    if(it->owner.use_count()==1){pool.bytes-=it->bytes;it=pool.slots.erase(it);}else ++it;
   }
   if(pool.slots.size()<DeferredStoragePool::MaxSlots&&pool.bytes<=DeferredStoragePool::MaxBytes-bytes){
    // Existing base admission must never be narrowed. Drop only optional cache owner.
    if(extra&&extra->owner&&pool.slots.size()+1>=DeferredStoragePool::MaxSlots){extra89.dropReason=2;extra->Clear();}
    pool.slots.push_back({lease.ContextIdentity(),result,bytes});pool.bytes+=bytes;
   }else if(extra&&extraRequest89.eligible&&!extra->owner&&mrtExtraPolicy89::CanRetain(pool.slots.size(),DeferredStoragePool::MaxSlots,pool.bytes,DeferredStoragePool::MaxBytes,bytes,ExtraHeadroom89(lease,bytes,extra89),true)){
    // Actual stock spill is already allocated. This is one bounded cache pin,
    // not another allocation or a changed resource/slot capacity.
    extra->owner=result;extra->context=lease.ContextIdentity();extra->bytes=bytes;extra->Stamp(extraRequest89);
    extra89.promoted=true;extra89.bytes=bytes;extra89.owner=uint64_t(reinterpret_cast<uintptr_t>(result.get()));
   }
  }
 }
 if(extra)extra89.heldBytes=extra->bytes;
 // Even after prepared frames release, a pending or poisoned completion graph
 // must prevent pool reuse. Preserve the existing RuntimeLease failure rules.
 auto lifetime=[M4DeferredStorageLifetime new];lifetime->owner=result;lease.Retain(lifetime);
 return result;
}
} }
