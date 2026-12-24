// Included beside the exact stock ShadowStoragePool; independent optional bank.
// Only already-allocated original byte spills, never an extra Metal allocation.
struct ShadowExtraStamp89 {
 uint64_t backing=0,draw=0,generation=0,version=0,submission=0,operation=0;
 bool complete=false;
};
struct ShadowExtraReceipt89 {
 uint64_t beforeSlots=0,beforeBytes=0,afterSlots=0,afterBytes=0,serial=0,priorSerial=0,priorUsers=0;
 uint64_t priorBacking=0,priorDraw=0,priorGeneration=0,priorVersion=0,priorSubmit=0,priorOperation=0,priorComplete=0;
 uint64_t registryEpoch=0,session=0,pressureValid=0,pressure=0,recommended=0,current=0,dropMask=0,baseBusy=0;
 bool promoted=false,reused=false,forced=false;
};
struct ShadowExtraState89 {
 struct Entry {
  std::shared_ptr<const Resource> owner;
  uint64_t bytes=0,serial=0,priorSerial=0;
  ShadowExtraStamp89 stamp,prior;
  bool reused=false;
 };
 std::mutex mutex;
 std::array<Entry,ShadowStoragePool::MaxSlots> entries{};
 uint64_t registryEpoch=0,session=0,nextSerial=0;
 const Runtime* context=nullptr;
 bool attached=false;
 uint64_t Count()const noexcept {uint64_t r=0;for(const auto& e:entries)r+=bool(e.owner);return r;}
 uint64_t Bytes()const noexcept {uint64_t r=0;for(const auto& e:entries)if(e.owner)r+=e.bytes;return r;}
 void Drop(Entry& e)noexcept{e=Entry{};}
 void Clear()noexcept{for(auto& e:entries)Drop(e);}
};
bool ShadowExtraEnabled89()noexcept{
 static const bool enabled=[](){const char* p=std::getenv("BAR_NATIVE_SHADOW_ROOT_EXTRA89");return p&&p[0]=='1'&&p[1]==0;}();
 return enabled;
}
ShadowExtraState89* ShadowExtraState()noexcept{
 if(!ShadowExtraEnabled89())return nullptr;
 // Tiny immortal bookkeeping only; actual resource owner has explicit clear
 // hooks at source detach/reattach, RuntimeCleanupLease and Runtime destructor.
 static auto* state=new(std::nothrow) ShadowExtraState89;return state;
}
uint64_t ShadowExtraPtr89(const void* p)noexcept{return uint64_t(reinterpret_cast<uintptr_t>(p));}
bool ShadowExtraHeadroom89(const Runtime& rt,uint64_t bytes,ShadowExtraReceipt89& q)noexcept{
 uint32_t pressure=0;size_t n=sizeof(pressure);
 q.pressureValid=sysctlbyname("kern.memorystatus_vm_pressure_level",&pressure,&n,nullptr,0)==0&&n==sizeof(pressure);
 q.pressure=pressure;
 auto device=rt.Device();if(!device)return false;
 q.recommended=device.recommendedMaxWorkingSetSize;q.current=device.currentAllocatedSize;
 return shadowExtraPolicy89::Headroom(q.recommended,q.current,bytes,ShadowStoragePool::MaxBytes,q.pressureValid&&pressure==DISPATCH_MEMORYPRESSURE_NORMAL);
}
bool ShadowExtraExact89(const Resource& owner,const NativeShadowTextureRequest& r,id<MTLDevice> device,MTLTextureDescriptor* d)noexcept{
 const auto& p=owner.request;auto t=owner.texture;
 return t&&device&&t.device==device&&p.kind==r.kind&&p.size==r.size&&p.originalFormat==r.originalFormat&&p.colored==r.colored&&
 t.textureType==d.textureType&&t.width==d.width&&t.height==d.height&&t.depth==d.depth&&t.mipmapLevelCount==d.mipmapLevelCount&&
 t.sampleCount==d.sampleCount&&t.arrayLength==d.arrayLength&&t.pixelFormat==d.pixelFormat&&t.storageMode==d.storageMode&&
 t.usage==d.usage&&!t.parentTexture&&!t.buffer&&!t.heap;
}
struct ShadowExtraAttempt89 {
 ShadowExtraState89* state=nullptr;
 std::unique_lock<std::mutex> lock;
 uint64_t session=0;
 ShadowExtraReceipt89 receipt;
 bool mainCapture=false;
 ShadowExtraAttempt89(const Runtime& rt,const NativeShadowTextureRequest& req,bool main):state(ShadowExtraState()),mainCapture(main){
  if(!state)return;
  lock=std::unique_lock<std::mutex>(state->mutex);
  auto& s=*state;
  receipt.beforeSlots=s.Count();receipt.beforeBytes=s.Bytes();receipt.registryEpoch=s.registryEpoch;receipt.session=s.session;
  if(!s.attached||!s.registryEpoch||!s.session){s.Clear();receipt.dropMask|=1;return;}
  if(!s.context&&main)s.context=&rt;
  if(s.context!=&rt){s.Clear();receipt.dropMask|=2;return;}
  session=s.session;
  for(auto& e:s.entries)if(e.owner){
   const auto& p=e.owner->request;
   // A changed pair extent/colored mode invalidates the extra pair. Original
   // format is independently exact for each kind (depth and color differ).
   if(e.owner->texture.device!=rt.Device()||p.size!=req.size||p.colored!=req.colored||
     (p.kind==req.kind&&p.originalFormat!=req.originalFormat)){s.Drop(e);receipt.dropMask|=4;continue;}
   // A canceled or never encoded reservation cannot mature by refcount alone.
   if(!e.stamp.complete&&e.owner.use_count()==1){s.Drop(e);receipt.dropMask|=8;}
  }
  if(s.Count()&&!ShadowExtraHeadroom89(rt,1,receipt)){s.Clear();receipt.dropMask|=16;}
 }
 bool Current(const Runtime& rt)const noexcept{
  return state&&lock.owns_lock()&&session&&state->attached&&state->session==session&&state->context==&rt&&state->registryEpoch;
 }
 void BeforeAllocation(){if(lock.owns_lock())lock.unlock();}
 void AfterAllocation(){if(state&&!lock.owns_lock())lock.lock();}
 void Finish()noexcept{if(state&&lock.owns_lock()){receipt.afterSlots=state->Count();receipt.afterBytes=state->Bytes();}}
 // Trim only cache references, never old logical owners or original base slots.
 void BeforeBaseInsert(size_t baseSlots)noexcept{
  if(!state||!lock.owns_lock())return;
  auto& s=*state;
  while(s.Count()&&baseSlots+s.Count()>=ShadowStoragePool::MaxSlots){
   auto it=std::find_if(s.entries.begin(),s.entries.end(),[](const auto& e){return bool(e.owner);});
   if(it==s.entries.end())break;s.Drop(*it);receipt.dropMask|=32;
  }
 }
 std::shared_ptr<const Resource> TryReuse(const ShadowStoragePool& base,const Runtime& rt,const NativeShadowTextureRequest& r,
      MTLTextureDescriptor* d,bool forceEligible)noexcept{
  if(!mainCapture||!Current(rt))return {};
  auto& s=*state;
  // Only the actual original byte-cap spill domain. An idle base entry might
  // permit the stock eviction+admission path: leave that path untouched.
  receipt.baseBusy=std::all_of(base.slots.begin(),base.slots.end(),[](const auto& e){return e.owner.use_count()!=1;});
  if(!receipt.baseBusy)return {};
  for(auto& e:s.entries)if(e.owner){
   if(!shadowExtraPolicy89::ByteOnly(base.slots.size(),ShadowStoragePool::MaxSlots,base.bytes,ShadowStoragePool::MaxBytes,e.bytes))continue;
   const bool exact=ShadowExtraExact89(*e.owner,r,rt.Device(),d)&&e.owner->texture.allocatedSize==e.bytes;
   const auto users=e.owner.use_count();const auto& old=e.stamp;
   if(!shadowExtraPolicy89::Reuse(exact,old.complete,users,old.draw,old.generation,old.version,old.submission,e.serial)||!old.backing)continue;
   if(!ShadowExtraHeadroom89(rt,e.bytes,receipt)){s.Clear();receipt.dropMask|=16;return {};}
#ifdef SHADOW_EXTRA_QA89
   static bool forcedOnce=false; // held under this same optional mutex
   if(forceEligible&&!forcedOnce){forcedOnce=true;receipt.forced=true;s.Clear();receipt.dropMask|=64;return {};}
#else
   (void)forceEligible;
#endif
   if(s.nextSerial==UINT64_MAX){s.Clear();receipt.dropMask|=128;return {};}
   receipt.reused=true;receipt.priorUsers=users;receipt.priorSerial=e.serial;
   receipt.priorBacking=old.backing;receipt.priorDraw=old.draw;receipt.priorGeneration=old.generation;
   receipt.priorVersion=old.version;receipt.priorSubmit=old.submission;receipt.priorOperation=old.operation;receipt.priorComplete=old.complete;
   e.prior=old;e.priorSerial=e.serial;
   e.serial=++s.nextSerial;e.stamp={};e.reused=true;receipt.serial=e.serial;
   return e.owner;
  }
  return {};
 }
 void Promote(const ShadowStoragePool& base,const Runtime& rt,const NativeShadowTextureRequest& r,MTLTextureDescriptor* d,
      const std::shared_ptr<const Resource>& owner,uint64_t bytes)noexcept{
  if(!mainCapture||!Current(rt)||!owner)return;
  auto& s=*state;
  if(!shadowExtraPolicy89::ByteOnly(base.slots.size(),ShadowStoragePool::MaxSlots,base.bytes,ShadowStoragePool::MaxBytes,bytes)||
     !ShadowExtraExact89(*owner,r,rt.Device(),d)||owner->texture.allocatedSize!=bytes)return;
  if(!ShadowExtraHeadroom89(rt,bytes,receipt)){s.Clear();receipt.dropMask|=16;return;}
  if(!shadowExtraPolicy89::Retain(base.slots.size(),s.Count(),ShadowStoragePool::MaxSlots,s.Bytes(),ShadowStoragePool::MaxBytes,bytes,true))return;
  if(s.nextSerial==UINT64_MAX){s.Clear();receipt.dropMask|=128;return;}
  for(auto& e:s.entries)if(!e.owner){e.owner=owner;e.bytes=bytes;e.serial=++s.nextSerial;receipt.serial=e.serial;receipt.promoted=true;break;}
 }
};
void ShadowExtraMark89(const NativeShadowTextureBacking& b,uint64_t submission,bool done)noexcept{
 auto* s=ShadowExtraState();if(!s)return;
 const auto* owner=dynamic_cast<const Resource*>(b.resource.get());if(!owner)return;
 std::lock_guard<std::mutex> guard(s->mutex);
 for(auto& e:s->entries)if(e.owner.get()==owner){
  // The backing keeps its exact Resource owner alive for this call; a new
  // acquisition was possible only at sole cache ownership. Old callbacks
  // cannot pass this epoch stamp after a new owner was returned.
  const auto backing=ShadowExtraPtr89(&b);
  if(!submission||b.encodedSubmission.load(std::memory_order_acquire)!=submission||!b.sourceDrawFrame||!b.storageGeneration||!b.contentVersion)return;
  const auto matches=[&]{const auto& t=e.stamp;return t.backing==backing&&t.draw==b.sourceDrawFrame&&t.generation==b.storageGeneration&&t.version==b.contentVersion&&t.submission==submission&&t.operation==unsigned(b.operation);};
  if(!done){
   if(e.stamp.backing&&!matches())return;
   e.stamp={backing,b.sourceDrawFrame,b.storageGeneration,b.contentVersion,submission,unsigned(b.operation),false};
  }else if(matches()&&b.completed.load(std::memory_order_acquire))e.stamp.complete=true;
  return;
 }
}
