#pragma once
// Private TerrainSource TU only. Exact original adaptive slot policy, plus
// one CPU-only immutable weak physical common signature per lexical group.
// No shared public ABI or previous resource retention.
#include "Rendering/Metal4/Metal4RetiredArguments.h"
#include "RenderOwnerCensus89.h"
#include "IBLRetiredFragment89.h" // iblretfrag89
#include "Rendering/Metal4/Metal4SourceImage.h"
#include <bit>
#include <chrono>
#include <memory>
#include <array>
namespace rendering::metal4::terrainretired89 {
using Key=RetiredArguments::Key;
using Clock=std::chrono::steady_clock;
inline uint64_t Ns(Clock::time_point t){return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-t).count());}
inline uint64_t Ptr(id p){return uint64_t(reinterpret_cast<uintptr_t>((__bridge void*)p));}
inline bool Enabled(){static const bool on=[](){
 const char* v=std::getenv("BAR_NATIVE_TERRAIN_RETIRED_COMMON_GROUP89");
 const char* lazy=std::getenv("BAR_NATIVE_ARG_DESCRIPTOR_LAZY");
 return v&&std::string_view(v)=="1"&&lazy&&std::string_view(lazy)=="1"&&AdaptiveRetiredArguments::Enabled();
 }();return on;}
enum class Mode {Off,Stock,Omit};
inline Mode QAMode(){
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
 static const Mode m=[](){const char* v=std::getenv("BAR_QA_TERRAIN_RETIRED_COMMON_GROUP89");
  return !v?Mode::Off:std::string_view(v)=="stock"?Mode::Stock:std::string_view(v)=="omit"?Mode::Omit:Mode::Off;}();return m;
#else
 return Mode::Off;
#endif
}
// START EXACT SCALAR CONTRACT
enum class RoleTag:unsigned {Ground=0,IBLFace3=3}; // iblretfrag89
constexpr bool SameRole(unsigned prior,unsigned current)noexcept{return prior==current&&(current==unsigned(RoleTag::Ground)||current==unsigned(RoleTag::IBLFace3));} // iblretfrag89
constexpr bool AdmitIBL(bool product,bool iblArena,bool hasArena,bool compact,bool deferred,bool reflection)noexcept{return product&&iblArena&&hasArena&&compact&&!deferred&&reflection;} // iblretfrag89
constexpr uint32_t Low(unsigned n){return n>=32?0xffffffffu:n?((uint32_t(1)<<n)-1):0;}
constexpr uint32_t Spread(uint32_t x){x&=0xffffu;x=(x|(x<<8))&0x00ff00ffu;x=(x|(x<<4))&0x0f0f0f0fu;x=(x|(x<<2))&0x33333333u;x=(x|(x<<1))&0x55555555u;return x;}
constexpr uint32_t Active(unsigned n,uint32_t depth){const auto m=Low(n);return Spread(m&~depth)|(Spread(m&depth)<<1);}
constexpr uint32_t CommonTextures(uint32_t common,uint32_t active){const auto x=Spread(common);return active&(x|(x<<1));}
struct MaskPlan {uint32_t clearT=0,clearS=0,setT=0,setS=0;};
constexpr MaskPlan Plan(unsigned n,uint32_t active,uint32_t common,bool reused,bool exact,bool stock){
 const auto all=Low(n);
 // Any invalid prior, shape/active mask mismatch or unsupported common
 // proof uses the original ALL reset and actual live setters.
 if(!reused||!exact||stock)return {reused?Low(n*2):0,reused?all:0,active,all};
 // Exact same active and common masks => all previously inactive zeros
 // remain zero. Every dynamic active texture and sampler still written.
 return {0,0,active&~CommonTextures(common,active),all&~common};
}
constexpr bool SamePhysical(bool live,bool sameObject,uint64_t oldPtr,uint64_t newPtr,uint64_t oldID,uint64_t newID){
 return live&&sameObject&&oldPtr&&oldID&&oldPtr==newPtr&&oldID==newID;
}
constexpr bool SameLayout(unsigned oldCount,unsigned count,uint32_t oldCommon,uint32_t common,uint32_t oldActive,uint32_t active){
 return oldCount==count&&oldCommon==common&&oldActive==active;
}
constexpr bool Eligible(bool reused,bool sealed,bool issued,bool complete,bool group,bool equal){
 return reused&&sealed&&issued&&complete&&group&&equal;
}
// END EXACT SCALAR CONTRACT
struct Cert {uint64_t generation=0;unsigned unit=0;bool operator==(const Cert&)const=default;};
using Certs=std::array<Cert,16>;
struct CommonSignature {
 unsigned roleTag=unsigned(RoleTag::Ground); // iblretfrag89
 unsigned count=0;
 uint32_t common=0,active=0;
 struct Binding {__weak id<MTLTexture> texture=nil;uint64_t texturePtr=0,textureID=0,samplerPtr=0,samplerID=0;};
 std::array<Binding,16> values;
};
struct LexicalKey {
 unsigned roleTag=unsigned(RoleTag::Ground); // iblretfrag89
 const void* program=nullptr;unsigned count=0;uint32_t common=0,active=0;Certs certs{};
 bool operator==(const LexicalKey&)const=default;
};
struct PairResult {std::shared_ptr<const CommonSignature> prior;bool equal=false;uint32_t weakLive=0,physical=0;};
struct CurrentGroup {
 LexicalKey key;
 std::shared_ptr<const CommonSignature> signature;
 std::vector<PairResult> pairs;
 template<class Images> bool Match(const std::shared_ptr<const CommonSignature>& prior,const Images& images,size_t offset,bool& cached,uint32_t& weakLive,uint32_t& physical) {
  if(!prior)return false;
  if(!SameRole(prior->roleTag,signature->roleTag))return false; // iblretfrag89
  for(const auto& p:pairs)if(p.prior.get()==prior.get()){cached=true;weakLive=p.weakLive;physical=p.physical;return p.equal;}
  const auto& current=*signature;bool equal=SameLayout(prior->count,current.count,prior->common,current.common,prior->active,current.active);
  if(equal)for(uint32_t mask=current.common;mask;mask&=mask-1){
   const unsigned i=std::countr_zero(mask);const auto& a=prior->values[i];const auto& b=current.values[i];
   // Old exact weak texture must still be live and be this actual current
   // image. Numeric-ID equality alone is never accepted. Samplers are
   // append-only strongly owned by the same TerrainSourceGPU::Impl.
   id<MTLTexture> live=a.texture;const auto bit=uint32_t(1)<<i;if(live)weakLive|=bit;
   if(!SamePhysical(bool(live),live==images[offset+i].texture,a.texturePtr,b.texturePtr,a.textureID,b.textureID)||
      a.samplerPtr!=b.samplerPtr||a.samplerID!=b.samplerID){equal=false;break;}physical|=bit;
  }
  try{pairs.push_back({prior,equal,weakLive,physical});}catch(const std::bad_alloc&){} // no proof cache on failure
  return equal;
 }
};
class LexicalGroups {
 std::vector<CurrentGroup> groups;
public:
 template<class Images> CurrentGroup* Find(const void* program,unsigned count,uint32_t depth,const Certs& certs,
  const Images& images,size_t offset,bool& fresh,unsigned roleTag=unsigned(RoleTag::Ground)){ // iblretfrag89
  if(!program||!count||count>16||images.size()!=offset+count)return nullptr;
  if(!SameRole(roleTag,roleTag))return nullptr; // iblretfrag89
  LexicalKey key;key.program=program;key.count=count;key.active=Active(count,depth);key.certs=certs;
  key.roleTag=roleTag; // iblretfrag89
  for(unsigned i=0;i<count;++i)if(certs[i].generation)key.common|=uint32_t(1)<<i;
  if(!key.common)return nullptr;
  for(auto& g:groups)if(g.key==key)return &g;
  try{
   auto signature=std::make_shared<CommonSignature>();signature->count=count;signature->common=key.common;signature->active=key.active;
   signature->roleTag=roleTag; // iblretfrag89
   for(uint32_t mask=key.common;mask;mask&=mask-1){
    const unsigned i=std::countr_zero(mask);const auto& image=images[offset+i];
    if(!image.texture||!image.sampler||!image.owner)return nullptr;
    auto& v=signature->values[i];v.texture=image.texture;v.texturePtr=Ptr(image.texture);v.textureID=image.texture.gpuResourceID._impl;
    v.samplerPtr=Ptr(image.sampler);v.samplerID=image.sampler.gpuResourceID._impl;
    if(!v.texturePtr||!v.textureID||!v.samplerPtr||!v.samplerID)return nullptr;
   }
   groups.push_back({key,std::move(signature),{}});fresh=true;return &groups.back();
  }catch(const std::bad_alloc&){return nullptr;}
 }
};
struct Identity {uint64_t draw=0,sim=0,job=0,request=0,submit=0,source=0,seq=0;};
struct GroupSlot:RetiredArgumentSlot {
 std::shared_ptr<const CommonSignature> signature;
 std::atomic<bool> completed{false},issued{false};
 bool sealed=false;
 iblretfrag89::Stamp qaStamp89{};std::atomic<uint64_t> qaIssue89{0},qaRetire89{0}; // iblretfrag89
 void QAInvalidate89()noexcept{if(qaStamp89.source){qaStamp89={};qaIssue89.store(0,std::memory_order_relaxed);qaRetire89.store(0,std::memory_order_relaxed);}} // iblretfrag89
 void QAInstall89(const iblretfrag89::Stamp& stamp)noexcept{qaStamp89=stamp;qaIssue89.store(0,std::memory_order_relaxed);qaRetire89.store(0,std::memory_order_relaxed);} // iblretfrag89
 bool QAIs89(uint64_t source,uint64_t packet,uint64_t seq)const noexcept{return qaStamp89.source==source&&qaStamp89.packet==packet&&qaStamp89.seq==seq;} // iblretfrag89
 void QAIssued89(uint64_t source,uint64_t packet,uint64_t seq,uint64_t time)noexcept{if(!time||!QAIs89(source,packet,seq)){iblretfrag89::Fail(iblretfrag89::Source(source),iblretfrag89::Packet(packet));return;}qaIssue89.store(time,std::memory_order_release);} // iblretfrag89
 void QACompleted89(uint64_t source,uint64_t packet,uint64_t seq,uint64_t time)noexcept{if(!time||!QAIs89(source,packet,seq)){iblretfrag89::Fail(iblretfrag89::Source(source),iblretfrag89::Packet(packet));return;}qaRetire89.store(time,std::memory_order_release);} // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
 Identity identity{};
#endif
 void Invalidate()noexcept {completed.store(false,std::memory_order_relaxed);issued.store(false,std::memory_order_relaxed);sealed=false;signature.reset();
  QAInvalidate89(); // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
 identity={};
#endif
 }
 void Issued()noexcept{issued.store(true,std::memory_order_relaxed);}
 void Complete()noexcept {if(sealed&&issued.load(std::memory_order_relaxed))completed.store(true,std::memory_order_release);}
};
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
struct PacketAudit {
 Identity prior{},current{};
 uint64_t table=0,priorGroup=0,currentGroup=0,groupNs=0,lookupNs=0,proofNs=0,bindNs=0,totalNs=0;
 uint32_t common=0,active=0,priorCommon=0,priorActive=0,clearB=0,weakLive=0,physical=0;
 MaskPlan predicted{},actual{};
 unsigned stockMode=0,reused=0,priorSealed=0,priorIssued=0,priorComplete=0,eligible=0,pairCached=0,groupFresh=0,grouped=0;
 bool marked=false;
 void Report(bool issued,bool complete)const{
  if(!marked)return;
  using U=unsigned long long;
  LOG("[TerrainRetiredCommonGroup89] event=packet draw=%llu sim=%llu job=%llu request=%llu submit=%llu source=%llx seq=%llu table=%llx previousDraw=%llu previousSim=%llu previousJob=%llu previousRequest=%llu previousSubmit=%llu previousSource=%llx previousSeq=%llu priorGroup=%llx currentGroup=%llx modeStock=%u reused=%u priorSealed=%u priorIssued=%u priorComplete=%u group=%u eligible=%u pairCached=%u groupFresh=%u common=%u active=%u priorCommon=%u priorActive=%u weakLive=%u physical=%u predictedClearT=%u predictedClearS=%u predictedSetT=%u predictedSetS=%u actualClearB=%u actualClearT=%u actualClearS=%u actualSetT=%u actualSetS=%u uniformWrites=1 groupNs=%llu lookupNs=%llu proofNs=%llu bindNs=%llu totalNs=%llu issued=%u complete=%u",
  U(current.draw),U(current.sim),U(current.job),U(current.request),U(current.submit),U(current.source),U(current.seq),U(table),
  U(prior.draw),U(prior.sim),U(prior.job),U(prior.request),U(prior.submit),U(prior.source),U(prior.seq),U(priorGroup),U(currentGroup),
  stockMode,reused,priorSealed,priorIssued,priorComplete,grouped,eligible,pairCached,groupFresh,common,active,priorCommon,priorActive,weakLive,physical,
  predicted.clearT,predicted.clearS,predicted.setT,predicted.setS,clearB,actual.clearT,actual.clearS,actual.setT,actual.setS,
  U(groupNs),U(lookupNs),U(proofNs),U(bindNs),U(totalNs),unsigned(issued),unsigned(complete));
 }
};
#else
struct PacketAudit {};
#endif
// Private wrapper: OFF uses exact original; ON requires original adaptive +
// lazy descriptor flags, and implements the SAME slot owner/pressure policy.
class Pool {
 struct Slot{std::shared_ptr<GroupSlot> token;uint64_t used=0;};
 struct Bucket{std::vector<Slot> slots;size_t next=0;};
 AdaptiveRetiredArguments original;
 const char* witnessFamily="shadow";
 const void* context=nullptr;__strong id<MTLDevice> device=nil;
 std::map<Key,Bucket> buckets;
 size_t cached=0,limit=4096;uint64_t frame=0;
 struct Counts{uint64_t requested=0,reused=0,allocated=0,uncached=0,busy=0;};Counts counts{};
 static bool Diagnostics(){static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_TERRAIN_ARGUMENT_POOL_COUNTERS");return p&&std::string_view(p)=="1";}();return v;}
 void Clear(){buckets.clear();cached=0;frame=0;counts={};device=nil;context=nullptr;}
 void Trim(bool pressure){
  for(auto it=buckets.begin();it!=buckets.end();){
   auto& slots=it->second.slots;
   slots.erase(std::remove_if(slots.begin(),slots.end(),[&](const Slot& s){
    if(s.token.use_count()!=1)return false;
    if((frame>s.used&&frame-s.used>120)||(pressure&&cached>limit)){--cached;return true;}
    return false;
   }),slots.end());
   if(slots.empty())it=buckets.erase(it);else ++it;
  }
 }
 template<class Lease> std::shared_ptr<GroupSlot> Take(Lease& lease,const Key& key,NSError** error,bool& reused){
  Require(device==lease.Device()&&context==lease.ContextIdentity()&&frame,"Adaptive retired common arguments crossed actual context batch");
  lazyDescriptorWitness::Request(witnessFamily);
  auto& bucket=buckets[key];std::shared_ptr<GroupSlot> slot;
  ++counts.requested;argPoolWitness::Request(witnessFamily);
  while(bucket.next<bucket.slots.size()){
   auto& s=bucket.slots[bucket.next++];if(s.token.use_count()!=1){++counts.busy;continue;}
   s.used=frame;slot=s.token;++counts.reused;argPoolWitness::Reuse(witnessFamily);break;
  }
  reused=bool(slot);
  if(!slot){
   argPoolWitness::Allocate(witnessFamily);
   auto descriptor=lazyDescriptorWitness::Make(key[0],key[1],key[2],witnessFamily);
   auto table=[device newArgumentTableWithDescriptor:descriptor error:error];Require(table!=nil,"Cannot allocate retained adaptive argument table: "+Error(error?*error:nil));
   slot=std::make_shared<GroupSlot>();slot->table=table;++counts.allocated;
   if(cached<limit){bucket.slots.push_back({slot,frame});bucket.next=bucket.slots.size();++cached;}else ++counts.uncached;
  }else lazyDescriptorWitness::Elide(witnessFamily);
  if(argPoolWitness::Enabled())argPoolWitness::Peak(witnessFamily,cached);
  return slot;
 }
 static void ClearStock(GroupSlot& slot,const Key& key,uint64_t overwrittenBuffers,iblretfrag89::Tap* tap=nullptr){ // iblretfrag89
  for(NSUInteger i=0;i<key[0];++i)if(NeedsArgumentBufferReset(i,overwrittenBuffers)){[slot.table setAddress:0 atIndex:i];if(tap)tap->ClearB(unsigned(i));} // iblretfrag89
  for(NSUInteger i=0;i<key[1];++i){[slot.table setTexture:MTLResourceID{0} atIndex:i];if(tap)tap->ClearT(unsigned(i));} // iblretfrag89
  for(NSUInteger i=0;i<key[2];++i){[slot.table setSamplerState:MTLResourceID{0} atIndex:i];if(tap)tap->ClearS(unsigned(i));} // iblretfrag89
 }
 template<class Lease> static id<MTL4ArgumentTable> Own(Lease& lease,RetiredArgumentOwners& owners,std::shared_ptr<GroupSlot>&& slot){
  auto table=slot->table;owners.push_back(std::move(slot));lease.Retain(table);return table;
 }
public:
 template<class Lease> void BeginBatch(Lease& lease,uint64_t sourceFrame,const char* family){
  if(!Enabled()){original.BeginBatch(lease,sourceFrame,family);return;}
  witnessFamily=family;
  Require(sourceFrame!=0,"Adaptive retired argument batch lost its source frame");
  if(device!=lease.Device()||context!=lease.ContextIdentity()||sourceFrame<frame){Clear();device=lease.Device();context=lease.ContextIdentity();}
  if(sourceFrame!=frame){
   if(Diagnostics()&&frame&&frame%64==0)LOG("[AdaptiveTerrainArguments] family=%s source_frame=%llu requested=%llu reused=%llu allocated=%llu uncached=%llu busy=%llu cached=%zu limit=%zu",family,(unsigned long long)frame,(unsigned long long)counts.requested,(unsigned long long)counts.reused,(unsigned long long)counts.allocated,(unsigned long long)counts.uncached,(unsigned long long)counts.busy,cached,limit);
   const bool samplePressure=!frame||sourceFrame/64!=frame/64;frame=sourceFrame;counts={};
   if(samplePressure){const auto recommended=uint64_t(device.recommendedMaxWorkingSetSize);const bool pressure=recommended&&uint64_t(device.currentAllocatedSize)>recommended-recommended/10;limit=pressure?256:4096;Trim(pressure);}
  }
  for(auto& [key,bucket]:buckets)bucket.next=0;
 }
 template<class Lease> id<MTL4ArgumentTable> AcquireShape(Lease& lease,NSUInteger b,NSUInteger t,NSUInteger s,RetiredArgumentOwners& owners,NSError** error,uint64_t overwrittenBuffers=0,iblretfrag89::Tap* tap=nullptr,GroupSlot** qaSlot=nullptr){ // iblretfrag89
  if(!Enabled())return original.AcquireShape(lease,b,t,s,owners,error,overwrittenBuffers);
  const Key key{b,t,s};bool reused=false;auto slot=Take(lease,key,error,reused);
  if(tap){const auto& old=slot->signature;tap->Taken(iblretfrag89::Ptr(slot.get()),iblretfrag89::Ptr(slot->table),reused,slot->sealed,slot->issued.load(std::memory_order_relaxed),slot->completed.load(std::memory_order_acquire),old?old->roleTag:iblretfrag89::UnknownTag,old?old->common:0,old?old->active:0,slot->qaStamp89,slot->qaIssue89.load(std::memory_order_acquire),slot->qaRetire89.load(std::memory_order_acquire));if(qaSlot)*qaSlot=slot.get();tap->Mutate();} // iblretfrag89
  // Stock accesses (including ALL vertex and uncertified source paths)
  // invalidate any prior signature before original resets and setters.
  slot->Invalidate();if(reused)ClearStock(*slot,key,overwrittenBuffers,tap); // iblretfrag89
  return Own(lease,owners,std::move(slot));
 }
 template<class Lease,class Images> id<MTL4ArgumentTable> Fragment(Lease& lease,unsigned count,uint32_t depth,uint64_t uniformAddress,
  const Images& images,size_t offset,CurrentGroup* group,RetiredArgumentOwners& owners,
  GroupSlot*& stamp,const Identity& identity,PacketAudit* qa,iblretfrag89::Tap* tap=nullptr,GroupSlot** qaSlot=nullptr){ // iblretfrag89
  Require(Enabled()&&count&&count<=16&&images.size()==offset+count,"Retired common fragment lost exact original ABI");
  const Key key{2,count*2,count};const uint32_t active=Active(count,depth);
  const uint32_t common=group?group->signature->common:0;
  bool reused=false;
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  auto start=qa?Clock::now():Clock::time_point{};
#endif
  auto token=Take(lease,key,nullptr,reused);auto* slot=token.get();
  const bool wasComplete=slot->completed.load(std::memory_order_acquire);
  const bool wasIssued=slot->issued.load(std::memory_order_relaxed);
  const bool wasSealed=slot->sealed;const auto prior=slot->signature;bool cachedPair=false;uint32_t weakLive=0,physical=0;
  if(tap){tap->Taken(iblretfrag89::Ptr(slot),iblretfrag89::Ptr(slot->table),reused,wasSealed,wasIssued,wasComplete,prior?prior->roleTag:iblretfrag89::UnknownTag,prior?prior->common:0,prior?prior->active:0,slot->qaStamp89,slot->qaIssue89.load(std::memory_order_acquire),slot->qaRetire89.load(std::memory_order_acquire));if(qaSlot)*qaSlot=slot;} // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  if(qa){qa->lookupNs=Ns(start);start=Clock::now();qa->prior=slot->identity;qa->priorGroup=uint64_t(reinterpret_cast<uintptr_t>(prior.get()));qa->priorCommon=prior?prior->common:0;qa->priorActive=prior?prior->active:0;}
#endif
  const bool readyPrior=reused&&wasComplete&&wasIssued&&wasSealed&&group&&prior;
  const bool match=readyPrior&&group->Match(prior,images,offset,cachedPair,weakLive,physical);
  const bool exact=Eligible(reused,wasSealed,wasIssued,wasComplete,bool(group),match);
  const bool stock=QAMode()==Mode::Stock;
  const auto predicted=Plan(count,active,common,reused,exact,false);
  const auto actual=Plan(count,active,common,reused,exact,stock);
  if(tap){tap->Group(bool(group),common,active,match,exact,cachedPair,weakLive,physical,actual.clearT,actual.clearS,actual.setT,actual.setS);tap->Mutate();} // iblretfrag89
  slot->Invalidate();
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  if(qa){qa->proofNs=Ns(start);start=Clock::now();}
#endif
  // Always retain original buffer0 reset on reuse; current Uniform address
  // is always written, same as original overwrite promise. No shader change.
  auto table=slot->table;
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  MaskPlan executed{};uint32_t executedB=0;
#endif
  // Full fallback/stock executes exact original adaptive resets in original
  // order BEFORE Own and the caller's duplicate retain; fresh descriptor
  // initializes all slots. Proven same active mask needs no T/S clears.
  if(reused){
   [table setAddress:0 atIndex:0];
   if(tap)tap->ClearB(0); // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
   if(qa)executedB=1;
#endif
   if(!exact||stock){
    for(NSUInteger i=0;i<key[1];++i){[table setTexture:MTLResourceID{0} atIndex:i];
     if(tap)tap->ClearT(unsigned(i)); // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
     if(qa)executed.clearT|=uint32_t(1)<<i;
#endif
    }
    for(NSUInteger i=0;i<key[2];++i){[table setSamplerState:MTLResourceID{0} atIndex:i];
     if(tap)tap->ClearS(unsigned(i)); // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
     if(qa)executed.clearS|=uint32_t(1)<<i;
#endif
    }
   }
  }
  const auto ownerBefore89=owners.size();
  table=Own(lease,owners,std::move(token));owner89::RepeatedArgumentRetain(lease,table,owners,ownerBefore89,true);
  [table setAddress:uniformAddress atIndex:1];
  if(tap)tap->Uniform(uniformAddress); // iblretfrag89
  if(!exact||stock){
   for(unsigned i=0;i<count;++i){
    const auto& image=images[offset+i];const unsigned t=i*2+((depth>>i)&1u);
    [table setTexture:image.texture.gpuResourceID atIndex:t];[table setSamplerState:image.sampler.gpuResourceID atIndex:i];
    if(tap){tap->SetT(t);tap->SetS(i);} // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
    if(qa){executed.setT|=uint32_t(1)<<t;executed.setS|=uint32_t(1)<<i;}
#endif
   }
  }else{
   // Actual original per-role ordering of every dynamic current binding;
   // all other exact common active slots and prior inactive zeros untouched.
   for(unsigned i=0;i<count;++i)if(!(common&(uint32_t(1)<<i))){
    const auto& image=images[offset+i];const unsigned t=i*2+((depth>>i)&1u);
    [table setTexture:image.texture.gpuResourceID atIndex:t];[table setSamplerState:image.sampler.gpuResourceID atIndex:i];
    if(tap){tap->SetT(t);tap->SetS(i);} // iblretfrag89
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
    if(qa){executed.setT|=uint32_t(1)<<t;executed.setS|=uint32_t(1)<<i;}
#endif
   }
  }
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  if(qa)qa->bindNs=Ns(start);
#endif
  // Only after all actual original-equivalent writes succeeded. Current
  // source's per-use strong allocations and original callbacks unchanged.
  if(group){slot->signature=group->signature;slot->sealed=true;stamp=slot;}
#ifdef TERRAIN_RETIRED_COMMON_GROUP_QA89
  slot->identity=identity;
  if(qa){Require(executed.clearT==actual.clearT&&executed.clearS==actual.clearS&&executed.setT==actual.setT&&executed.setS==actual.setS&&executedB==unsigned(reused),"QA actual retired group setter masks differ");qa->current=identity;qa->table=Ptr(table);qa->currentGroup=group?uint64_t(reinterpret_cast<uintptr_t>(group->signature.get())):0;
   qa->stockMode=unsigned(stock);qa->reused=unsigned(reused);qa->priorSealed=unsigned(wasSealed);qa->priorIssued=unsigned(wasIssued);qa->priorComplete=unsigned(wasComplete);qa->grouped=unsigned(bool(group));qa->eligible=unsigned(exact);qa->pairCached=unsigned(cachedPair);qa->common=common;qa->active=active;qa->predicted=predicted;qa->actual=executed;qa->clearB=executedB;qa->weakLive=weakLive;qa->physical=physical;qa->marked=true;}
#endif
  return table;
 }
};
} // namespace rendering::metal4::terrainretired89
