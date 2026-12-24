/* Private world-LOS point producer: original public class definitions unchanged. */
#pragma once
#include "Rendering/Metal4/Metal4RuntimeNative.h"
#include "Rendering/Backend/NativeSensorLOSData.h"
#include "System/Log/ILog.h"
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <memory>
#include <vector>

namespace rendering::metal4::losprepoint89 {
inline bool Flag(const char* name)noexcept {const char* p=std::getenv(name);return p&&std::strcmp(p,"1")==0;}
inline bool Enabled()noexcept {static const bool b=Flag("BAR_NATIVE_SENSORLOS_PREPOINT89");return b;}
inline bool QAEnabled()noexcept {static const bool b=Flag("BAR_QA_SENSORLOS_PREPOINT89");return b;}
inline uint64_t Ptr(id o)noexcept{return uint64_t(reinterpret_cast<uintptr_t>((__bridge const void*)o));}
inline uint64_t Ptr(const void* o)noexcept{return uint64_t(reinterpret_cast<uintptr_t>(o));}
using Clock=std::chrono::steady_clock;
inline uint64_t Ns()noexcept{return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now().time_since_epoch()).count());}
inline uint64_t Diff(uint64_t start)noexcept{return start?Ns()-start:0;}
inline bool SameOwner(const std::shared_ptr<const void>& a,const std::shared_ptr<const void>& b)noexcept{return a&&b&&a.get()==b.get()&&!a.owner_before(b)&&!b.owner_before(a);}
inline constexpr uint64_t Stride=32,Align=256;
enum Reason:unsigned {Stock=0,Scope=1,Source=2,Shape=3,Height=4,Library=5,Pipeline=6,Buffer=7,Arguments=8,Ready=9,NoExistingEncoder=10,NotPublished=11,Exception=12,Pressure=13};
struct Token {
 __strong id<MTLBuffer> buffer=nil;
 __strong id<MTL4ArgumentTable> arguments=nil; // same token, all slots overwritten only after actual retirement
 const Runtime* context=nullptr;
 uint64_t capacity=0,generation=0,lastSubmission=0;
 bool lastDispatched=false;
 std::atomic<bool> retired{true};
};
struct Budget {
 uint64_t recommended=0,allocatedBefore=0,allocatedAfter=0,deviceLimit=0,poolHard=0,poolCharge=0;
 unsigned postKnown=0,pressure=0;
};
struct Pool {
 std::array<std::shared_ptr<Token>,4> slots{}; // physical retired storage, never a draw-count gate
 std::shared_ptr<Token> Acquire(RuntimeLease& lease,uint64_t bytes,bool& reused,uint64_t& previous,bool& previousDispatched,Budget& pressure) {
  reused=false;previous=0;previousDispatched=false;lease.ValidatePreparationMutation();
  auto device=lease.Device();
  if(!device||!bytes||bytes>device.maxBufferLength||bytes>std::numeric_limits<uint64_t>::max()-(Align-1))return {};
  const uint64_t capacity=(bytes+Align-1)&~(Align-1);if(capacity>device.maxBufferLength)return {};
  // Existing native ShadowTerrainGeometryCache physical budget policy:
  // recommended/32 clamped 64..512 MiB, with real 90% device pressure.
  // Apply to all this optional arena's physical slots, including pending
  // owners. Unknown budget, projected or actual pressure falls back stock.
  constexpr uint64_t MiB=uint64_t(1)<<20;
  pressure.recommended=device.recommendedMaxWorkingSetSize;
  pressure.allocatedBefore=device.currentAllocatedSize;
  if(pressure.recommended){
   pressure.deviceLimit=pressure.recommended-pressure.recommended/10;
   pressure.poolHard=std::clamp(pressure.recommended/32,64*MiB,512*MiB);
  }
  for(const auto& slot:slots)if(slot&&slot->buffer){
   const uint64_t size=slot->buffer.allocatedSize;
   pressure.poolCharge=size>std::numeric_limits<uint64_t>::max()-pressure.poolCharge?std::numeric_limits<uint64_t>::max():pressure.poolCharge+size;
  }
  if(!pressure.recommended||pressure.allocatedBefore>pressure.deviceLimit||pressure.poolCharge>pressure.poolHard){
   pressure.pressure=1;
   for(auto& slot:slots)if(slot&&slot.use_count()==1&&slot->retired.load(std::memory_order_acquire))slot.reset();
   return {};
  }
  size_t empty=slots.size(),best=slots.size();
  for(size_t i=0;i<slots.size();++i){
   const auto& s=slots[i];
   if(!s){if(empty==slots.size())empty=i;continue;}
   if(s.use_count()!=1||!s->retired.load(std::memory_order_acquire))continue;
   if(s->context==lease.ContextIdentity()&&s->buffer&&s->buffer.device==device&&s->capacity>=capacity&&s->generation<std::numeric_limits<uint64_t>::max()){
    if(best==slots.size()||s->capacity<slots[best]->capacity)best=i;
   }
   if(empty==slots.size())empty=i;
  }
  if(best!=slots.size()){
   auto s=slots[best];lease.AddAllocation(s->buffer);
   previous=s->lastSubmission;previousDispatched=s->lastDispatched;reused=true;++s->generation;s->lastSubmission=lease.SourceSubmission();s->lastDispatched=false;
   s->retired.store(false,std::memory_order_release);return s;
  }
  // A busy pool never allocates an uncached additional GPU object just for
  // this optional path. The complete original pipeline/table remains ready.
  if(empty==slots.size())return {};
  // Include old idle victim charge until replacement actually succeeds;
  // pending writes/retired tokens cannot make headroom by subtraction.
  if(capacity>pressure.poolHard-pressure.poolCharge||capacity>pressure.deviceLimit-pressure.allocatedBefore){pressure.pressure=2;return {};}
  auto s=std::make_shared<Token>();s->buffer=[device newBufferWithLength:capacity options:MTLResourceStorageModePrivate];
  if(!s->buffer||s->buffer.storageMode!=MTLStorageModePrivate||s->buffer.length!=capacity||s->buffer.device!=device||
      !s->buffer.gpuAddress||(s->buffer.gpuAddress&(Align-1))||s->buffer.allocatedSize<capacity)return {};
  pressure.allocatedAfter=device.currentAllocatedSize;pressure.postKnown=1;
  if(s->buffer.allocatedSize>pressure.poolHard-pressure.poolCharge||pressure.allocatedAfter>pressure.deviceLimit){pressure.pressure=3;return {};}
  s->capacity=capacity;s->context=lease.ContextIdentity();s->generation=1;s->lastSubmission=lease.SourceSubmission();
  lease.AddAllocation(s->buffer);s->retired.store(false,std::memory_order_release);slots[empty]=s;return s;
 }
 void Clear()noexcept{for(auto& s:slots)s.reset();}
};
struct Packet {
 // Packet is retained by the original prepared LOS owner AND this frame
 // plan through original event+feedback retirement. No cache of source rows.
 std::shared_ptr<Token> token;
 __strong id<MTL4ArgumentTable> args=nil;
 __strong id<MTLRenderPipelineState> pipeline=nil;
 __strong id<MTLComputePipelineState> compute=nil;
 uint64_t draw=0,sequence=0,submit=0,source=0,bytes=0,previous=0,generation=0,prepNs=0,producerNs=0,publishNs=0,issueNs=0;
 uint64_t heightObject=0,height=0,heightID=0,heightSampler=0,heightSamplerID=0,maskObject=0,mask=0,maskID=0,maskSampler=0,maskSamplerID=0;
 uint64_t stockPSO=0,newPSO=0,stockArgs=0,newArgs=0,computePSO=0,output=0,outputID=0,outputAddress=0,capacity=0,allocated=0;
 uint64_t index=0,indexAddress=0,indexLength=0,actualEncoder=0;
 std::array<uint64_t,5> input{},address{},length{},inputHash{};
 Budget memory;
 unsigned previousDispatched=0,argsReused=0;
 unsigned points=0,instances=0,first=0,firstInstance=0,samples=0,sourceStencil=0,actualRefs=0,actualInstances=0,indexed=0;
 unsigned reason=Stock,enabled=0,eligible=0,reused=0,earlyReadable=0,liveHeightReadable=0,liveMaskReadable=0;
 unsigned attempted=0,dispatched=0,published=0,liveCandidate=0,issued=0,retired=0,rasterDepth=0,rasterStencil=0,rasterWrite=0;
 bool qa=false;
 ~Packet(){if(token&&!attempted){token->lastDispatched=false;token->retired.store(true,std::memory_order_release);}}
 bool Candidate()const noexcept {return token&&args&&pipeline&&compute&&reason==Ready&&token->generation==generation&&token->lastSubmission==submit;}
 bool Produce(id<MTL4ComputeCommandEncoder> e) {
  if(!e||!Candidate()||attempted)return false;
  const uint64_t start=qa?Ns():0;
  attempted=1; // no possible reuse after a partially attempted dispatch
  [e setComputePipelineState:compute];[e setArgumentTable:args];
  [e dispatchThreads:MTLSizeMake(points,instances,1) threadsPerThreadgroup:MTLSizeMake(32,1,1)];
  dispatched=1;producerNs+=Diff(start);return true;
 }
 void Publish()noexcept {const uint64_t start=qa?Ns():0;if(Candidate()&&dispatched)published=1;publishNs+=Diff(start);}
 bool Use()const noexcept {return Candidate()&&dispatched&&published&&!retired;}
 void Finish()noexcept {retired=1;if(token){token->lastDispatched=dispatched!=0;token->retired.store(true,std::memory_order_release);}}
};
struct Plan {
 RuntimeLease* lease=nullptr;
 std::shared_ptr<const NativeCUSTextureObject> heightObject;
 std::shared_ptr<const void> heightOwner;
 __strong id<MTLTexture> height=nil;
 uint64_t draw=0,sim=0,submit=0,setupNs=0,groupNs=0,retireNs=0,job=0,request=0,hz=0,cmd=0,encoder=0;
 unsigned sample=~0u,radarCalls=0,producerCalls=0,vertexVisibility=0,groupClosed=0,stampMask=0,heapError=0,apiMissing=0;
 bool enabled=false,qa=false,sampled=false,finished=false;
 __strong id<MTL4CounterHeap> heap=nil;
 std::vector<std::shared_ptr<Packet>> packets;
 Plan(RuntimeLease& l,std::shared_ptr<const NativeCUSTextureObject> h,std::shared_ptr<const void> own,id<MTLTexture> tex,
  uint64_t source,uint64_t simulation,uint64_t sub,bool e,bool q):lease(&l),heightObject(std::move(h)),heightOwner(std::move(own)),height(tex),draw(source),sim(simulation),submit(sub),enabled(e),qa(q){}
 bool Exact(const RuntimeLease& l,const NativeSensorLOSDraw& d,const std::shared_ptr<const void>& actualOwner,id<MTLTexture> actual)const noexcept{
  return lease==&l&&submit&&l.SourceSubmission()==submit&&draw==d.sourceDrawFrame&&heightObject&&
   d.heightImage.object==heightObject&&!d.heightImage.object.owner_before(heightObject)&&!heightObject.owner_before(d.heightImage.object)&&
   !d.heightDependency&&height&&height==actual&&SameOwner(heightOwner,actualOwner);
 }
 bool Add(const std::shared_ptr<Packet>& p)noexcept {try{packets.push_back(p);return true;}catch(...){return false;}}
 void InitQA(RuntimeLease& l,unsigned s,uint64_t j,uint64_t r,uint64_t f)noexcept {
  if(!qa)return;sample=s;job=j;request=r;hz=f;sampled=true;
  try{if(@available(macOS 26.0,*)){auto dev=l.Device();if(!dev||!hz||![(id)dev respondsToSelector:@selector(newCounterHeapWithDescriptor:error:)]){apiMissing=1;return;}
   auto d=[MTL4CounterHeapDescriptor new];d.type=MTL4CounterHeapTypeTimestamp;d.count=2;NSError* error=nil;heap=[dev newCounterHeapWithDescriptor:d error:&error];heapError=unsigned(error!=nil||!heap);if(heap)l.Retain(heap);
  }else apiMissing=1;}catch(...){heapError=1;}
 }
 void Stamp(id<MTL4CommandBuffer> command,id<MTL4ComputeCommandEncoder> open,unsigned i)noexcept {
  if(!sampled||!heap||heapError||apiMissing)return;
  if(open||!command||i>=2||(stampMask&(1u<<i))){apiMissing=1;return;}
  if(!cmd)cmd=Ptr(command);if(cmd!=Ptr(command)){apiMissing=1;return;}
  try{if(@available(macOS 26.0,*)){if(![(id)command respondsToSelector:@selector(writeTimestampIntoHeap:atIndex:)]){apiMissing=1;return;}
   [command writeTimestampIntoHeap:heap atIndex:i];stampMask|=1u<<i;
  }else apiMissing=1;}catch(...){heapError=1;}
 }
 bool ProduceExisting(id<MTL4ComputeCommandEncoder> e) {
  const uint64_t start=qa?Ns():0;
  // Caller has already opened the exact radar encoder for its original work.
  if(!e){for(auto& p:packets)if(p->Candidate())p->reason=NoExistingEncoder;groupNs+=Diff(start);return false;}
  encoder=Ptr(e);if(enabled)for(auto& p:packets)if(p->Produce(e))++producerCalls;
  groupNs+=Diff(start);return producerCalls!=0;
 }
 void PublishExisting(bool expanded)noexcept {
  const uint64_t start=qa?Ns():0;groupClosed=1;vertexVisibility=unsigned(expanded);
  if(expanded)for(auto& p:packets)p->Publish();groupNs+=Diff(start);
 }
 void Complete()noexcept {
  if(finished)return;finished=true;const uint64_t start=qa?Ns():0;
  for(auto& p:packets)p->Finish();retireNs+=Diff(start);
  if(!sampled)return;
  std::array<uint64_t,2> t{};unsigned resolved=0,bytes=0;
  try{if(heap&&hz&&stampMask==3&&!apiMissing&&!heapError){
   if(@available(macOS 26.0,*)){if([(id)heap respondsToSelector:@selector(resolveCounterRange:)]){auto raw=[heap resolveCounterRange:NSMakeRange(0,2)];bytes=unsigned(raw.length);if(raw.length==sizeof(t)){std::memcpy(t.data(),raw.bytes,sizeof(t));resolved=1;}}else apiMissing=1;}
  }}catch(...){heapError=1;}
  using U=unsigned long long;
  LOG("[LOSPrepoint89] event=retired sample=%u draw=%llu sim=%llu submit=%llu job=%llu request=%llu enabled=%u packets=%zu radarCalls=%u producerCalls=%u groupClosed=%u vertexVisibility=%u encoder=%llx cmd=%llx heap=%llx hz=%llu mask=%u resolved=%u bytes=%u heapError=%u apiMissing=%u start=%llu end=%llu setupNs=%llu groupNs=%llu retireNs=%llu",
   sample,U(draw),U(sim),U(submit),U(job),U(request),unsigned(enabled),packets.size(),radarCalls,producerCalls,groupClosed,vertexVisibility,U(encoder),U(cmd),U(Ptr(heap)),U(hz),stampMask,resolved,bytes,heapError,apiMissing,U(t[0]),U(t[1]),U(setupNs),U(groupNs),U(retireNs));
  for(const auto& x:packets){const auto& p=*x;
   LOG("[LOSPrepoint89] event=packet sample=%u draw=%llu sim=%llu submit=%llu sequence=%llu source=%llx enabled=%u eligible=%u reason=%u points=%u instances=%u first=%u firstInstance=%u samples=%u sourceStencil=%u refs=%u actualInstances=%u indexed=%u attempted=%u dispatched=%u published=%u liveCandidate=%u issued=%u retired=%u earlyReadable=%u heightReadable=%u maskReadable=%u rasterDepth=%u rasterStencil=%u rasterWrite=%u stride=%llu bytes=%llu capacity=%llu allocated=%llu reused=%u argsReused=%u generation=%llu previousSubmission=%llu previousDispatched=%u output=%llx outputID=%llu outputAddress=%llx stockPSO=%llx candidatePSO=%llx stockArgs=%llx candidateArgs=%llx computePSO=%llx encoder=%llx heightObject=%llx height=%llx heightID=%llu heightSampler=%llx heightSamplerID=%llu maskObject=%llx maskTexture=%llx maskID=%llu maskSampler=%llx maskSamplerID=%llu index=%llx indexAddress=%llx indexLength=%llu input=%llx,%llx,%llx,%llx,%llx addresses=%llx,%llx,%llx,%llx,%llx recommended=%llu deviceBefore=%llu deviceAfter=%llu deviceLimit=%llu poolHard=%llu poolCharge=%llu postKnown=%u pressure=%u lengths=%llu,%llu,%llu,%llu,%llu inputHashes=%llx,%llx,%llx,%llx,%llx prepNs=%llu producerNs=%llu publishNs=%llu issueNs=%llu",
   sample,U(draw),U(sim),U(submit),U(p.sequence),U(p.source),p.enabled,p.eligible,p.reason,p.points,p.instances,p.first,p.firstInstance,p.samples,p.sourceStencil,p.actualRefs,p.actualInstances,p.indexed,p.attempted,p.dispatched,p.published,p.liveCandidate,p.issued,p.retired,p.earlyReadable,p.liveHeightReadable,p.liveMaskReadable,p.rasterDepth,p.rasterStencil,p.rasterWrite,U(Stride),U(p.bytes),U(p.capacity),U(p.allocated),p.reused,p.argsReused,U(p.generation),U(p.previous),p.previousDispatched,U(p.output),U(p.outputID),U(p.outputAddress),U(p.stockPSO),U(p.newPSO),U(p.stockArgs),U(p.newArgs),U(p.computePSO),U(p.actualEncoder),U(p.heightObject),U(p.height),U(p.heightID),U(p.heightSampler),U(p.heightSamplerID),U(p.maskObject),U(p.mask),U(p.maskID),U(p.maskSampler),U(p.maskSamplerID),U(p.index),U(p.indexAddress),U(p.indexLength),U(p.input[0]),U(p.input[1]),U(p.input[2]),U(p.input[3]),U(p.input[4]),U(p.address[0]),U(p.address[1]),U(p.address[2]),U(p.address[3]),U(p.address[4]),U(p.memory.recommended),U(p.memory.allocatedBefore),U(p.memory.allocatedAfter),U(p.memory.deviceLimit),U(p.memory.poolHard),U(p.memory.poolCharge),p.memory.postKnown,p.memory.pressure,U(p.length[0]),U(p.length[1]),U(p.length[2]),U(p.length[3]),U(p.length[4]),U(p.inputHash[0]),U(p.inputHash[1]),U(p.inputHash[2]),U(p.inputHash[3]),U(p.inputHash[4]),U(p.prepNs),U(p.producerNs),U(p.publishNs),U(p.issueNs));
  }
 }
};
inline thread_local Plan* current=nullptr;
struct Scope89 {Plan* prior;explicit Scope89(Plan* p)noexcept:prior(current){current=p;}~Scope89(){current=prior;}};
}
