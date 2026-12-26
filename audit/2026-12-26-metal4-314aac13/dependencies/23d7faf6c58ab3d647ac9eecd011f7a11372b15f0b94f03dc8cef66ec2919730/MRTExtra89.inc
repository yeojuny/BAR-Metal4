// One optional overflow physical owner; never changes the original base pool.
// State holds no logical image/version/producer strong owner. Lifetime of the
// underlying GPU resource is still protected by the original lease and all
// published Strong Storage owners. Explicit lifecycle cleanup entry points
// are in the exact Runtime destructor and existing RuntimeCleanupLease.
struct MRTExtraRequest89 {
 bool eligible=false;
 uint64_t submit=0,draw=0,producer=0;
};
struct MRTExtraReceipt89 {
 bool promoted=false,reused=false,priorComplete=false,pressureValid=false,forced=false;
 uint64_t priorSubmit=0,priorDraw=0,priorProducer=0,priorUsers=0,bytes=0,owner=0,heldBytes=0;
 uint64_t recommended=0,current=0,pressureLevel=0,dropReason=0;
};
bool MRTExtraEnabled89() noexcept {
 static const bool enabled=[](){const auto* v=std::getenv("BAR_NATIVE_MRT_ONE_EXTRA89");return v&&v[0]=='1'&&v[1]==0;}();return enabled;
}
struct MRTExtraState89 {
 std::mutex mutex;std::shared_ptr<Storage> owner;
 const Runtime* context=nullptr;
 uint64_t bytes=0,submit=0,draw=0,producer=0;
 bool complete=false;
 void Clear()noexcept{owner.reset();context=nullptr;bytes=submit=draw=producer=0;complete=false;}
 bool Exact(RuntimeLease& l,uint32_t w,uint32_t h,bool combined)const noexcept {
  return owner&&context==l.ContextIdentity()&&owner->depth.device==l.Device()&&owner->depth.width==w&&owner->depth.height==h&&bool(owner->combinedColor)==combined;
 }
 void Stamp(const MRTExtraRequest89& r) noexcept {submit=r.submit;draw=r.draw;producer=r.producer;complete=false;}
};
MRTExtraState89* ExtraState89()noexcept {
 if(!MRTExtraEnabled89())return nullptr;
 // Process-local small bookkeeping can survive static destructor order. The
 // physical owner is explicitly released at runtime/context cleanup.
 static auto* state=new(std::nothrow) MRTExtraState89;return state;
}
bool ExtraHeadroom89(RuntimeLease& l,uint64_t bytes,MRTExtraReceipt89& r)noexcept{
 // Apple XNU sysctl handler exports dispatch-level flag, not internal enum.
 // See kern_memorystatus_notify.c::sysctl_memorystatus_vm_pressure_level.
 // Read only, fail closed for absent key/unknown/non-normal flags.
 uint32_t pressure=0;size_t size=sizeof(pressure);
 r.pressureValid=sysctlbyname("kern.memorystatus_vm_pressure_level",&pressure,&size,nullptr,0)==0&&size==sizeof(pressure);
 r.pressureLevel=pressure;r.recommended=l.Device().recommendedMaxWorkingSetSize;r.current=l.Device().currentAllocatedSize;
 return mrtExtraPolicy89::Headroom(r.recommended,r.current,bytes,DeferredStoragePool::MaxBytes,r.pressureValid&&pressure==DISPATCH_MEMORYPRESSURE_NORMAL);
}
void CompleteExtra89(const Runtime* context,const Storage* storage,uint64_t submit,uint64_t producer)noexcept {
 if(auto* e=ExtraState89()){std::lock_guard<std::mutex> lock(e->mutex);if(e->context==context&&e->owner.get()==storage&&e->submit==submit&&e->producer==producer)e->complete=true;}
}
