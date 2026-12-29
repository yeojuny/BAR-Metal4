#pragma once
// Process-bounded actual original issue+retire receipt only. No QA clock,
// compare, readback, resource/source ownership, or per-frame log.
#include <atomic>
#include <cstdint>
#include <cstdlib>
namespace rendering::metal4::terraincpu89 {
inline bool Enabled()noexcept{
 static const bool on=[](){const char* p=std::getenv("BAR_NATIVE_TERRAIN_GROUP_CPU89");return p&&p[0]=='1'&&p[1]=='\0';}();
 return on;
}
inline uint64_t Ptr(const void* p)noexcept{return reinterpret_cast<uintptr_t>(p);}
inline std::atomic<unsigned> issuedRoles{0},fallbackRoles{0};
struct Row {
 uint64_t draw=0,submit=0,context=0,source=0,generation=0,prepared=0,expected=0,actual=0;
 uint64_t candidateDraws=0,candidateIssued=0,numericStockBuilds=0,numericHits=0,numericGroupFirst=0,depthStock=0,depthFirst=0,depthHits=0;
 uint64_t arenaDraws=0,arenaUnique=0,arenaShares=0,logicalImages=0,stockImages=0,imageResolveCalls=0,c6Hits=0,c6Misses=0;
 uint64_t firstOwners=0,depCallbacks=0,readCallbacks=0,completeCallbacks=0;
};
struct Receipt {
 Row row{};bool observe=false,deferred=false,reflection=false,activeIBL=false,ready=false;
 uint64_t width=0,height=0,samples=0;
 unsigned RoleBit()const noexcept{return reflection?4u:(deferred?1u:2u);}
 const char* Role()const noexcept{return reflection?"ibl_forward":(deferred?"deferred":"forward");}
 void Init(uint64_t draw,uint64_t submit,const void* context,const void* source,uint64_t generation,const void* prepared,bool actualDeferred,
           unsigned w,unsigned h,unsigned s,uint64_t expected,bool reflectionRole=false,bool activeReflection=false)noexcept{
  reflection=reflectionRole;activeIBL=activeReflection;deferred=actualDeferred;width=w;height=h;samples=s;
  row.draw=draw;row.submit=submit;row.context=Ptr(context);row.source=Ptr(source);row.generation=generation;row.prepared=Ptr(prepared);row.expected=expected;
  observe=activeIBL||!(issuedRoles.load(std::memory_order_relaxed)&RoleBit());
 }
 bool Known()const noexcept{return row.draw&&row.submit&&row.context&&row.source&&row.generation&&row.prepared&&width&&height&&samples;}
 void Fallback(const char* reason)const noexcept{
  if(fallbackRoles.fetch_or(RoleBit(),std::memory_order_relaxed)&RoleBit())return;
  using U=unsigned long long;
  try{LOG("[TerrainGroupCPU89Clean] event=fallback role=%s reason=%s draw=%llu submit=%llu context=%llu source=%llu generation=%llu prepared=%llu",
   Role(),reason,U(row.draw),U(row.submit),U(row.context),U(row.source),U(row.generation),U(row.prepared));}catch(...){}
 }
 void Prepared(size_t count,size_t owners,size_t unique)noexcept{
  if(!observe)return;
  ready=true;row.actual=count;row.firstOwners=owners;
  if(row.candidateDraws&&(!Known()||row.expected!=count||row.numericStockBuilds+row.numericHits!=count||
     row.depthStock+row.depthFirst+row.depthHits!=count||row.numericGroupFirst+row.numericHits!=row.candidateDraws||
     row.depthFirst+row.depthHits!=row.candidateDraws||row.arenaDraws!=row.candidateDraws||row.arenaUnique!=unique||
     row.logicalImages!=row.imageResolveCalls||row.arenaUnique+row.arenaShares+row.stockImages!=row.logicalImages||
     row.arenaShares>row.c6Hits||row.c6Hits+row.c6Misses>row.logicalImages)){
    ready=false;Fallback("receipt_incomplete");
  }
 }
 void Retire(uint64_t visited,uint64_t issued)noexcept{
  // A stock/unsupported/no regular draw, or a genuine no-raster source, is
  // not a successful candidate receipt. Observe the next actual owner.
  if(!observe||!ready||!row.candidateDraws||!row.candidateIssued||row.candidateIssued!=row.candidateDraws||
     !row.numericHits||!row.depthHits||!row.arenaShares)return;
  if(row.actual!=visited||issued>visited||row.candidateIssued>issued||row.depCallbacks>row.firstOwners||row.completeCallbacks>row.firstOwners||
     row.readCallbacks>row.logicalImages){Fallback("receipt_incomplete");return;}
  if(activeIBL){static std::atomic<unsigned> n{0};unsigned old=n.load(std::memory_order_relaxed);while(old<32&&!n.compare_exchange_weak(old,old+1,std::memory_order_relaxed)){}if(old>=32)return;if(old+1==32)try{LOG("[TerrainGroupCPU89Clean] event=ibl_receipt_cap records=32");}catch(...){} }
  else if(issuedRoles.fetch_or(RoleBit(),std::memory_order_relaxed)&RoleBit())return;
  using U=unsigned long long;
  try{LOG("[TerrainGroupCPU89Clean] event=issued_retired role=%s draw=%llu submit=%llu context=%llu source=%llu generation=%llu prepared=%llu expected=%llu visited=%llu issued=%llu candidates=%llu candidateIssued=%llu numericHits=%llu depthHits=%llu arenaUnique=%llu arenaShares=%llu logicalImages=%llu stockImages=%llu firstOwners=%llu depCallbacks=%llu readCallbacks=%llu completeCallbacks=%llu c6Hits=%llu c6Misses=%llu",
   Role(),U(row.draw),U(row.submit),U(row.context),U(row.source),U(row.generation),U(row.prepared),U(row.expected),U(visited),U(issued),U(row.candidateDraws),U(row.candidateIssued),
   U(row.numericHits),U(row.depthHits),U(row.arenaUnique),U(row.arenaShares),U(row.logicalImages),U(row.stockImages),U(row.firstOwners),U(row.depCallbacks),U(row.readCallbacks),U(row.completeCallbacks),U(row.c6Hits),U(row.c6Misses));}catch(...){}
 }
};
} // namespace rendering::metal4::terraincpu89
