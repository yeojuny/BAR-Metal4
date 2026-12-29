/* Private terrain-only completed-token pool and bounded source observer.
 * Neither the existing shared pool policy nor actual retirement is changed.
 */
#pragma once
#include "Rendering/Metal4/Metal4SharedUploadPool.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <memory>
#include <new>
#include <stdexcept>

namespace rendering::metal4::terrainuniform89 {
enum class Role : unsigned { GroundDeferred=1,GroundForward=2,ShadowTerrain=3 };
inline bool Flag(const char* name) noexcept {const char* p=std::getenv(name);return p&&p[0]=='1'&&p[1]=='\0';}
inline bool QA() noexcept {static const bool v=Flag("BAR_QA_TERRAIN_UNIFORM_POOL89");return v;}
inline bool Enabled(Role role) noexcept {
 static const bool ground=Flag("BAR_LOCAL_TERRAIN_UNIFORM_RETIRED_POOL89"),shadow=Flag("BAR_LOCAL_SHADOW_TERRAIN_UNIFORM_RETIRED_POOL89");
 static const bool blocked=Flag("BAR_NATIVE_INTERVENTION_POOLS")||Flag("BAR_NATIVE_INTERVENTION_PERSISTENT_RESIDENCY");
 return !blocked&&(role==Role::ShadowTerrain?shadow:ground);
}
inline unsigned Family(Role r) noexcept {return r==Role::ShadowTerrain?2u:1u;}
inline const char* Name(Role r) noexcept {return r==Role::GroundDeferred?"ground_deferred":r==Role::GroundForward?"ground_forward":"shadow_terrain";}
inline uint64_t Ptr(const void* p) noexcept {return reinterpret_cast<uintptr_t>(p);}
inline uint64_t Ptr(id p) noexcept {return reinterpret_cast<uintptr_t>((__bridge void*)p);}
using U=unsigned long long;
inline U UL(uint64_t v) noexcept {return static_cast<U>(v);}
struct Identity {
 uint64_t draw=0,job=0,request=0,submit=0,context=0,generation=0,lease=0,device=0,poolEpoch=0;
 int64_t sim=0;unsigned role=0;
 bool ActualTrace() const noexcept {return draw&&job&&request&&submit&&context&&generation&&sim>=0;}
};
struct Previous {Identity source;uint64_t token=0,buffer=0,address=0,ordinal=0;};
struct Stream {std::atomic<unsigned> setup{0},chunk{0},close{0},dropped{0},failed{0};std::atomic<bool> closed{false};};
inline Stream& Counts()noexcept{static Stream v;return v;}
using Clock=std::chrono::steady_clock;
inline uint64_t Absolute(Clock::time_point x)noexcept{const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(x.time_since_epoch()).count();return n>0?uint64_t(n):0;}
class RetiredPool {
 std::unique_ptr<ScreenUploadPool> pool;
 const Runtime* context=nullptr;uint64_t generation=0,device=0,epoch=0;unsigned family=0;
 // Scalar diagnostic metadata only; bounded by the exact existing physical
 // token count. No additional strong owner, callback, or completion policy.
 std::array<Previous,ScreenUploadPool::EntryLimit> last{};
public:
 ScreenUploadPool* Begin(RuntimeLease& lease,Role role,uint64_t sourceDraw,uint64_t sourceGeneration) noexcept {
  if(!Enabled(role)||!sourceDraw||!sourceGeneration||!lease.SourceSubmission()||!lease.ContextIdentity()||!lease.Device())return nullptr;
  try{
   const auto c=lease.ContextIdentity();const auto d=Ptr(lease.Device());const auto f=Family(role);
   if(context!=c||device!=d||generation!=sourceGeneration||family!=f){
    // Old prepared owners still retain their exact tokens even when the
    // old pool root drops. No previous device/context may be reused here.
    pool.reset();last={};context=c;device=d;generation=sourceGeneration;family=f;
    if(epoch==UINT64_MAX)return nullptr;++epoch;
   }
   if(!pool)pool=std::make_unique<ScreenUploadPool>();
   pool->BeginBatch(lease.Device());return pool.get();
  }catch(...){return nullptr;}
 }
 ScreenUploadPool* Active()const noexcept {return pool.get();}
 uint64_t Epoch()const noexcept{return epoch;}
 Previous Find(uint64_t token,uint64_t buffer,uint64_t address)const noexcept {
  if(!token||!buffer||!address)return {};
  for(const auto& x:last)if(x.token==token){return x.buffer==buffer&&x.address==address?x:Previous{};}
  return {};
 }
 bool Remember(const Previous& value)noexcept {
  if(!value.token||!value.buffer||!value.address)return false;
  for(auto& x:last)if(x.token==value.token){x=value;return true;}
  for(auto& x:last)if(!x.token){x=value;return true;}
  return false; // no unbounded growth, not a product admission veto
 }
};
enum class ChunkKind:unsigned {Context=0,StockFresh,NewCached,ExclusiveReused,FreshFallback};
inline const char* Kind(ChunkKind k)noexcept{switch(k){case ChunkKind::StockFresh:return "stock_fresh";case ChunkKind::NewCached:return "new_cached";case ChunkKind::ExclusiveReused:return "exclusive_reused";case ChunkKind::FreshFallback:return "fresh_fallback";default:return "context";}}
struct ChunkEvidence {
 Identity current;Previous previous;ChunkKind kind=ChunkKind::Context;
 uint64_t token=0,buffer=0,address=0,length=0,allocated=0,ordinal=0,requested=0,stride=0,draws=0,beginNS=0,endNS=0;
 bool remembered=false;
};
struct ChunkStamp {
 std::chrono::steady_clock::time_point started{};
 bool timed=false,track=false;
 size_t ordinal=0,requestBytes=0,stride=0,remaining=0,draws=0,beforeOwners=0,beforeCache=0,beforeCacheBytes=0;
};
class Observation {
 RuntimeLease& lease;
 Role role;
 Identity key;
 RetiredPool* retired=nullptr;
 const bool local,qa;
 bool sampled=false,setupSeen=false,closed=false;
 size_t ordinal=0,plannedDraws=0,registeredChunks=0,rows=0,dropped=0,failed=0;
 static const char* Window(int64_t sim)noexcept{return sim<300?"warm":sim<=310?"early":"history";}
 void MaybeCloseStream()noexcept{
  if(!qa||!key.ActualTrace()||key.sim<=325)return;auto& c=Counts();if(c.closed.exchange(true))return;
  try{LOG("[TerrainUniformPool89] event=stream_close draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu setup=%u chunk=%u close=%u dropped=%u failed=%u",UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),c.setup.load(),c.chunk.load(),c.close.load(),c.dropped.load(),c.failed.load());}catch(...){c.failed.fetch_add(1);}
 }
 static bool Claim() noexcept {
  static std::atomic<unsigned> count{0};unsigned n=count.load(std::memory_order_relaxed);
  while(n<1024&&!count.compare_exchange_weak(n,n+1,std::memory_order_relaxed)){}
  if(n>=1024){Counts().dropped.fetch_add(1);return false;}
  if(n+1==1024)try{LOG("[TerrainUniformPool89] event=cap_reached records=1024");}catch(...){Counts().failed.fetch_add(1);}
  return true;
 }
public:
 // Construct even when OFF if QA is enabled, but never around other roles or
 // the legacy broad pool. The source caller supplies exact actual scope.
 Observation(RuntimeLease& value,Role r,uint64_t sourceDraw,uint64_t sourceGeneration,bool localEnabled,RetiredPool* p=nullptr)noexcept
  :lease(value),role(r),retired(p),local(localEnabled),qa(QA()) {
  if(!qa)return;
  const auto t=CaptureNativeCPUPhaseContext().job;
  key.draw=sourceDraw;key.submit=value.SourceSubmission();key.context=Ptr(value.ContextIdentity());key.generation=sourceGeneration;key.role=unsigned(r);key.device=Ptr(value.Device());
  if(t.draw==sourceDraw){key.sim=t.simulation;key.job=t.job;key.request=t.request;key.lease=t.lease;}
  sampled=key.ActualTrace()&&key.sim>=295&&key.sim<=325;MaybeCloseStream();
 }
 bool LocalEnabled()const noexcept{return local;}
 bool Observing()const noexcept{return qa;}
 // Call once per role before the batch. OFF emits zero candidate-specific
 // setup, ON includes all actual context/device/generation/reset/BeginBatch.
 // No metadata getter or receipt work lies inside this setup envelope.
 ScreenUploadPool* BeginPool(uint64_t sourceDraw,uint64_t sourceGeneration)noexcept {
  ScreenUploadPool* result=nullptr;const auto a=sampled&&local?Clock::now():Clock::time_point{};
  if(local&&retired)result=retired->Begin(lease,role,sourceDraw,sourceGeneration);
  const auto b=sampled&&local?Clock::now():Clock::time_point{};
  if(!qa)return result;setupSeen=true;key.poolEpoch=retired&&local?retired->Epoch():0;
  if(sampled)try{const auto begin=Absolute(a),end=Absolute(b);LOG("[TerrainUniformPool89] event=setup role=%s role_id=%u window=%s draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu lease=%llu device=%llu pool_epoch=%llu local=%u pool_ready=%u setup_begin_ns=%llu setup_end_ns=%llu setup_ns=%llu",Name(role),unsigned(role),Window(key.sim),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),UL(key.lease),UL(key.device),UL(key.poolEpoch),unsigned(local),unsigned(result!=nullptr),UL(begin),UL(end),UL(end>=begin?end-begin:0));Counts().setup.fetch_add(1);}catch(...){++failed;Counts().failed.fetch_add(1);}
  return result;
 }
 // Metadata getters precede the timing. Only actual new chunk paths call
 // this; neither uniform memcpy nor per-draw timing is included.
 ChunkStamp BeginChunk(size_t requested,size_t stride,size_t remaining,size_t draws,ScreenUploadPool* pool,
   const std::vector<std::shared_ptr<ScreenUploadStorage>>* owners) noexcept {
  ChunkStamp k;k.ordinal=++ordinal;k.requestBytes=requested;k.stride=stride;k.remaining=remaining;k.draws=draws;
  if(qa){plannedDraws+=draws;k.track=local&&retired&&pool&&retired->Active()==pool;k.timed=sampled;
   k.beforeOwners=owners?owners->size():0;k.beforeCache=pool?pool->CachedCount():0;k.beforeCacheBytes=pool?pool->CachedBytes():0;
   if(k.timed)k.started=std::chrono::steady_clock::now();}
  return k;
 }
 // Called only after the original registration and counter, before memcpy.
 // No ownership is added, released early, or used to certify GPU retirement.
 ChunkEvidence FinishChunk(const ChunkStamp& k,id<MTLBuffer> chunk,ScreenUploadPool* pool,
   const std::vector<std::shared_ptr<ScreenUploadStorage>>* owners,bool admitted,bool caught)noexcept {
  const auto end=k.timed?std::chrono::steady_clock::now():std::chrono::steady_clock::time_point{};
  ChunkEvidence evidence;if(!qa)return evidence;
  ++registeredChunks;
  try{
   const auto afterOwners=owners?owners->size():0,afterCache=pool?pool->CachedCount():0,afterBytes=pool?pool->CachedBytes():0;
   const auto bp=Ptr(chunk),gpu=chunk?uint64_t(chunk.gpuAddress):0;
   const uint64_t length=chunk?uint64_t(chunk.length):0,allocated=chunk?uint64_t(chunk.allocatedSize):0;
   uint64_t token=0,use=0;bool exact=false;
   if(admitted&&owners&&afterOwners==k.beforeOwners+1){
    const auto& owner=owners->back();if(owner){token=Ptr(owner.get());use=uint64_t(owner.use_count());exact=(owner->buffer==chunk&&use==2&&token&&bp&&gpu);}
   }
   const bool newCached=local&&k.track&&admitted&&exact&&afterCache==k.beforeCache+1;
   const bool reused=local&&k.track&&admitted&&exact&&afterCache==k.beforeCache;
   const bool fresh=!admitted&&afterOwners==k.beforeOwners;
   const auto kind=newCached?ChunkKind::NewCached:reused?ChunkKind::ExclusiveReused:fresh?(local?ChunkKind::FreshFallback:pool?ChunkKind::Context:ChunkKind::StockFresh):ChunkKind::Context;
   Previous prev;bool remembered=false;
   if(k.track&&exact&&admitted){
    prev=retired->Find(token,bp,gpu);
    // A previously returned but never used pool token is not a completed
    // GPU source; leave a zero prior if history is absent or contradictory.
    remembered=retired->Remember(Previous{key,token,bp,gpu,k.ordinal});
   }
   evidence={key,prev,kind,token,bp,gpu,length,allocated,k.ordinal,k.requestBytes,k.stride,k.draws,Absolute(k.started),Absolute(end),remembered};
   if(!k.timed)return evidence;if(!Claim()){++dropped;return evidence;}
   const auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(end-k.started).count();
   LOG("[TerrainUniformPool89] event=chunk role=%s role_id=%u window=%s draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu lease=%llu device=%llu pool_epoch=%llu ordinal=%llu requested=%llu stride=%llu remaining=%llu chunk_draws=%llu buffer_ptr=%llu gpu_address=%llu length=%llu allocated=%llu token_ptr=%llu owners_before=%llu owners_after=%llu cache_before=%llu cache_after=%llu cache_bytes_before=%llu cache_bytes_after=%llu token_owners=%llu local=%u class=%s caught=%u remembered=%u acquire_begin_ns=%llu acquire_end_ns=%llu ns=%llu prev_draw=%llu prev_sim=%lld prev_job=%llu prev_request=%llu prev_submit=%llu prev_context=%llu prev_generation=%llu prev_role=%u prev_lease=%llu prev_device=%llu prev_pool_epoch=%llu prev_ordinal=%llu prev_token=%llu prev_buffer=%llu prev_gpu_address=%llu",
    Name(role),unsigned(role),Window(key.sim),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),UL(key.lease),UL(key.device),UL(key.poolEpoch),UL(k.ordinal),UL(k.requestBytes),UL(k.stride),UL(k.remaining),UL(k.draws),UL(bp),UL(gpu),UL(length),UL(allocated),UL(token),UL(k.beforeOwners),UL(afterOwners),UL(k.beforeCache),UL(afterCache),UL(k.beforeCacheBytes),UL(afterBytes),UL(use),unsigned(local),Kind(kind),unsigned(caught),unsigned(remembered),UL(Absolute(k.started)),UL(Absolute(end)),UL(ns>0?uint64_t(ns):0),UL(prev.source.draw),static_cast<long long>(prev.source.sim),UL(prev.source.job),UL(prev.source.request),UL(prev.source.submit),UL(prev.source.context),UL(prev.source.generation),prev.source.role,UL(prev.source.lease),UL(prev.source.device),UL(prev.source.poolEpoch),UL(prev.ordinal),UL(prev.token),UL(prev.buffer),UL(prev.address));++rows;Counts().chunk.fetch_add(1);
  }catch(...){++failed;Counts().failed.fetch_add(1);}
  return evidence;
 }
 // Original stack batch destruction, not a retirement callback. Exact count
 // closure quantifies missing/oversized or failed preparation; no net proof
 // from a partial source even if individual chunks were logged.
 void CloseBatch(size_t expected,size_t remaining,size_t payload)noexcept{
  if(!qa||!sampled||closed)return;closed=true;
  try{
   const auto actual=remaining<=expected?expected-remaining:0;
   const uint64_t bytes=payload&&actual<=UINT64_MAX/payload?uint64_t(actual)*payload:0;
   LOG("[TerrainUniformPool89] event=batch_close role=%s role_id=%u window=%s draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu lease=%llu device=%llu pool_epoch=%llu local=%u setup_seen=%u expected=%llu remaining=%llu actual=%llu payload=%llu logical_bytes=%llu planned_chunk_draws=%llu chunk_attempted=%llu chunk_registered=%llu chunk_rows=%llu dropped=%llu failed=%llu",Name(role),unsigned(role),Window(key.sim),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),UL(key.lease),UL(key.device),UL(key.poolEpoch),unsigned(local),unsigned(setupSeen),UL(expected),UL(remaining),UL(actual),UL(payload),UL(bytes),UL(plannedDraws),UL(ordinal),UL(registeredChunks),UL(rows),UL(dropped),UL(failed));Counts().close.fetch_add(1);
  }catch(...){Counts().failed.fetch_add(1);}
 }
};

// Late independent storage-only witness. One positive actual source per role,
// no early timing, no GPU copies/encoders, no additional resource owner or
// completion callback. A weak Objective-C reference is locked only locally
// while the existing real prepared lifetime must still retain the buffer.
class PayloadProof {
 struct Row {
  __weak id<MTLBuffer> buffer=nil;
  uint64_t ptr=0,address=0,length=0,offset=0,vertex=0,fragment=0,boundAddress=0,hash=0;
  unsigned mask=0;bool issued=false,preEqual=false;
  ChunkEvidence chunk;
 };
 Identity key;Role role;bool local=false,failed=false,retired=false;
 size_t expected=0,payload=0,recorded=0,issued=0,reusedSlices=0,reusedChunks=0;
 std::vector<Row> rows;
 std::vector<uint8_t> bytes;
 static bool Enabled()noexcept{static const bool on=Flag("BAR_QA_TERRAIN_UNIFORM_PAYLOAD89");return on;}
 static uint64_t Hash(const uint8_t* data,size_t size)noexcept{
  uint64_t h=14695981039346656037ULL;for(size_t i=0;i<size;++i){h^=data[i];h*=1099511628211ULL;}return h;
 }
 void Reject(const char* reason)noexcept{
  if(failed)return;failed=true;try{LOG("[TerrainUniformPool89] event=payload_context role=%s role_id=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu reason=%s",Name(role),unsigned(role),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),reason);}catch(...){}
 }
 static bool Same(const Row& r,id<MTLBuffer> b)noexcept{
  return b&&r.ptr==Ptr(b)&&r.address==b.gpuAddress&&r.length==b.length&&b.storageMode==MTLStorageModeShared&&b.contents;
 }
 bool ExactBytes(const Row& r,id<MTLBuffer> b,size_t i)const noexcept{
  return i<expected&&Same(r,b)&&r.offset<=r.length&&payload<=r.length-r.offset&&
   std::memcmp(bytes.data()+i*payload,static_cast<const uint8_t*>(b.contents)+r.offset,payload)==0;
 }
 PayloadProof(Role r,const Identity& k,size_t n,size_t size,bool on):key(k),role(r),local(on),expected(n),payload(size),rows(n),bytes(n*size){}
public:
 PayloadProof(const PayloadProof&)=delete;PayloadProof& operator=(const PayloadProof&)=delete;
 static std::unique_ptr<PayloadProof> Open(RuntimeLease& lease,Role r,uint64_t draw,uint64_t generation,size_t count,size_t size,bool localEnabled)noexcept{
  if(!Enabled()||!draw||!generation||!count||!size||count>8192||size>1024*1024||count>(1024*1024)/size)return {};
  const auto t=CaptureNativeCPUPhaseContext().job;
  if(t.draw!=draw||!t.job||!t.request||t.simulation<315||t.simulation>325||!lease.SourceSubmission()||!lease.ContextIdentity()||!lease.Device())return {};
  static std::atomic<unsigned> claimed{0};const unsigned bit=1u<<unsigned(r);
  if(claimed.fetch_or(bit,std::memory_order_relaxed)&bit)return {};
  Identity k;k.draw=draw;k.job=t.job;k.request=t.request;k.submit=lease.SourceSubmission();k.context=Ptr(lease.ContextIdentity());k.generation=generation;k.lease=t.lease;k.device=Ptr(lease.Device());k.sim=t.simulation;k.role=unsigned(r);
  try{return std::unique_ptr<PayloadProof>(new PayloadProof(r,k,count,size,localEnabled));}
  catch(...){try{LOG("[TerrainUniformPool89] event=payload_context role=%s role_id=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu reason=allocation",Name(r),unsigned(r),UL(k.draw),static_cast<long long>(k.sim),UL(k.job),UL(k.request),UL(k.submit),UL(k.context),UL(k.generation));}catch(...){}return {};}
 }
 // Match exact selected role source and its original actual chunk receipt.
 // Genuine late reused slices must name the actual previous successful
 // token acquisition; external trace must prove that prior real retire.
 bool ExactChunk(const ChunkEvidence& c,id<MTLBuffer> b,size_t offset)const noexcept{
  const auto& k=c.current;
  if(k.draw!=key.draw||k.sim!=key.sim||k.job!=key.job||k.request!=key.request||k.submit!=key.submit||k.context!=key.context||k.generation!=key.generation||k.device!=key.device||k.role!=key.role||
     c.buffer!=Ptr(b)||c.address!=b.gpuAddress||c.length!=b.length||!c.allocated||!c.ordinal||!c.stride||c.stride%256||!c.draws||c.draws>UINT64_MAX/c.stride||c.requested!=c.draws*c.stride||offset%c.stride||offset/c.stride>=c.draws||!c.beginNS||c.endNS<c.beginNS)return false;
  if(!local)return c.kind==ChunkKind::StockFresh&&!c.token&&!c.previous.token&&!k.poolEpoch;
  if(c.kind==ChunkKind::FreshFallback)return !c.token&&!c.previous.token;
  if(c.kind==ChunkKind::NewCached)return c.token&&c.remembered&&k.poolEpoch&&!c.previous.token;
  if(c.kind!=ChunkKind::ExclusiveReused)return false;
  const auto& a=c.previous;const auto& prev=a.source;
  return c.token&&c.remembered&&k.poolEpoch&&a.ordinal&&a.token==c.token&&a.buffer==c.buffer&&a.address==c.address&&
   prev.ActualTrace()&&prev.sim>=295&&prev.sim<=key.sim&&prev.draw<key.draw&&prev.submit<key.submit&&prev.job<key.job&&prev.request<key.request&&
   prev.context==key.context&&prev.generation==key.generation&&prev.device==key.device&&prev.poolEpoch==k.poolEpoch&&
   prev.role>=unsigned(Role::GroundDeferred)&&prev.role<=unsigned(Role::ShadowTerrain)&&Family(Role(prev.role))==Family(role);
 }
 // Batch calls AFTER its original copy/allocation with the exact bytes and
 // actual returned slice. No clone of the resource, only expected CPU data.
 void Record(const void* value,size_t size,id<MTLBuffer> b,size_t offset,const ChunkEvidence& chunk)noexcept{
  if(failed)return;
  try{
   if(!value||size!=payload||recorded>=expected||!b||!b.contents||b.storageMode!=MTLStorageModeShared||!b.gpuAddress||Ptr(b.device)!=key.device||
      offset>b.length||size>b.length-offset||offset%256||b.gpuAddress>UINT64_MAX-offset)return Reject("record_shape");
   if(!ExactChunk(chunk,b,offset))return Reject("actual_chunk_or_late_reuse_unproved");
   auto& r=rows[recorded];r.buffer=b;r.ptr=Ptr(b);r.address=b.gpuAddress;r.length=b.length;r.offset=offset;r.chunk=chunk;
   if(chunk.kind==ChunkKind::ExclusiveReused){++reusedSlices;if(!offset)++reusedChunks;}
   auto* dst=bytes.data()+recorded*payload;std::memcpy(dst,value,payload);r.hash=Hash(dst,payload);
   r.preEqual=ExactBytes(r,b,recorded);if(!r.preEqual)return Reject("pre_bytes");++recorded;
  }catch(...){Reject("record_exception");}
 }
 // Source owner supplies the exact ORIGINAL argument-table API address and
 // binding index after setAddress (or the original verified compact helper).
 // Main vertex=1, fragment=2; the original MAP shadow combined table=3.
 void Bind(size_t i,id<MTLBuffer> b,size_t offset,id<MTL4ArgumentTable> table,unsigned stage,unsigned bindIndex,uint64_t address)noexcept{
  if(failed)return;
  try{
   if(i>=recorded||!table||bindIndex!=1||Ptr(table.device)!=key.device||
      (role==Role::ShadowTerrain?stage!=3:(stage!=1&&stage!=2)))return Reject("binding_shape");
   auto& r=rows[i];if(!r.preEqual||!Same(r,b)||r.offset!=offset||r.address>UINT64_MAX-offset||address!=r.address+offset||!address||address%256||r.mask&stage)return Reject("binding_address");
   if(r.mask&&r.boundAddress!=address)return Reject("binding_address_changed");
   if(stage&1)r.vertex=Ptr(table);if(stage&2)r.fragment=Ptr(table);r.boundAddress=address;r.mask|=stage;
  }catch(...){Reject("binding_exception");}
 }
 // The owner's actual issued draw path calls only after its original draw.
 // Shadow passes its one combined table as both arguments.
 void Issue(size_t i,id<MTL4ArgumentTable> vertex,id<MTL4ArgumentTable> fragment)noexcept{
  if(failed)return;
  try{
   if(i!=issued||i>=recorded||!vertex||!fragment)return Reject("issue_order");
   auto& r=rows[i];if(r.issued||r.mask!=3||Ptr(vertex)!=r.vertex||Ptr(fragment)!=r.fragment)return Reject("issue_binding");
   r.issued=true;++issued;
  }catch(...){Reject("issue_exception");}
 }
 // Invoke in existing genuine DidComplete while original owner/lease still
 // keeps all buffers alive. No extra GPU waits, draw, or long-lived owner.
 void Retire()noexcept{
  if(failed||retired)return;retired=true;
  try{
   if(recorded!=expected||issued!=expected)return Reject("retired_count");
   if(local&&(!reusedSlices||!reusedChunks))return Reject("no_late_exclusive_reused_slice");
   for(size_t i=0;i<rows.size();++i){const auto& r=rows[i];id<MTLBuffer> buffer=r.buffer;
    if(!r.preEqual||!r.issued||r.mask!=3||!r.vertex||!r.fragment||!ExactBytes(r,buffer,i))return Reject("retired_bytes_or_owner");
   }
   // Emit only now, after exact full memory comparisons. The hash is an
   // additional scalar witness, not a substitute for those comparisons.
   for(size_t i=0;i<rows.size();++i){const auto& r=rows[i];
    LOG("[TerrainUniformPool89] event=payload_row role=%s role_id=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu index=%llu buffer_ptr=%llu gpu_address=%llu length=%llu offset=%llu payload=%llu vertex_table=%llu fragment_table=%llu bound_address=%llu stage_mask=%u expected_hash=%llu chunk_ordinal=%llu requested=%llu stride=%llu chunk_draws=%llu token_ptr=%llu pool_epoch=%llu class=%s acquire_begin_ns=%llu acquire_end_ns=%llu prev_draw=%llu prev_sim=%lld prev_job=%llu prev_request=%llu prev_submit=%llu prev_context=%llu prev_generation=%llu prev_role=%u prev_lease=%llu prev_device=%llu prev_pool_epoch=%llu prev_ordinal=%llu prev_token=%llu prev_buffer=%llu prev_gpu_address=%llu pre_equal=1 post_equal=1 issued=1",Name(role),unsigned(role),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),UL(i),UL(r.ptr),UL(r.address),UL(r.length),UL(r.offset),UL(payload),UL(r.vertex),UL(r.fragment),UL(r.boundAddress),r.mask,UL(r.hash),UL(r.chunk.ordinal),UL(r.chunk.requested),UL(r.chunk.stride),UL(r.chunk.draws),UL(r.chunk.token),UL(r.chunk.current.poolEpoch),Kind(r.chunk.kind),UL(r.chunk.beginNS),UL(r.chunk.endNS),UL(r.chunk.previous.source.draw),static_cast<long long>(r.chunk.previous.source.sim),UL(r.chunk.previous.source.job),UL(r.chunk.previous.source.request),UL(r.chunk.previous.source.submit),UL(r.chunk.previous.source.context),UL(r.chunk.previous.source.generation),r.chunk.previous.source.role,UL(r.chunk.previous.source.lease),UL(r.chunk.previous.source.device),UL(r.chunk.previous.source.poolEpoch),UL(r.chunk.previous.ordinal),UL(r.chunk.previous.token),UL(r.chunk.previous.buffer),UL(r.chunk.previous.address));
   }
   LOG("[TerrainUniformPool89] event=payload_retired role=%s role_id=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu lease=%llu device=%llu local=%u expected=%llu recorded=%llu issued=%llu payload=%llu compared_bytes=%llu reused_slices=%llu reused_chunks=%llu pre_mismatch=0 post_mismatch=0 retired=1",Name(role),unsigned(role),UL(key.draw),static_cast<long long>(key.sim),UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.generation),UL(key.lease),UL(key.device),unsigned(local),UL(expected),UL(recorded),UL(issued),UL(payload),UL(bytes.size()),UL(reusedSlices),UL(reusedChunks));
  }catch(...){Reject("retired_exception");}
 }
};
} // namespace rendering::metal4::terrainuniform89
