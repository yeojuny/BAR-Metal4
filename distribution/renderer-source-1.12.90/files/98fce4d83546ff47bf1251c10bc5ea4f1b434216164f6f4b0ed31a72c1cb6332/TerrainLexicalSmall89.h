/* Private per-Prepare graphical CPU candidates: source-local value/owner roster only. */
#pragma once
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <atomic>
#include <bit>
#include <chrono>
#include <cstdlib>
#include <cstdint>
#include <optional>
#include <array>
#include <new>
#include <stdexcept>
#include <utility>
#include <set>
#include <vector>

namespace rendering::metal4::terrainlex89 {
inline bool On(const char* k) noexcept {const char* p=std::getenv(k);return p&&p[0]=='1'&&p[1]=='\0';}
inline bool Roster() noexcept {static const bool v=On("BAR_LOCAL_TERRAIN_ARENA_ROSTER89");return v;}
inline bool Reserve() noexcept {static const bool v=On("BAR_LOCAL_TERRAIN_STOCK_RESERVE89");return v;}
inline bool Viewport() noexcept {static const bool v=On("BAR_LOCAL_TERRAIN_VIEWPORT_LEXICAL89");return v;}
inline bool Observe() noexcept {static const bool v=On("BAR_QA_TERRAIN_LEXICAL_SMALL89");return v;}
inline std::atomic<bool> rosterRejected{false},viewportRejected{false};
inline unsigned long long U(uint64_t v) noexcept{return static_cast<unsigned long long>(v);}
using Clock=std::chrono::steady_clock;
struct Budget {unsigned rows=0,dropped=0,failed=0;bool closed=false;};
inline thread_local Budget budget;
struct Scope {
 NativeCPUTraceIdentity job{};uint64_t source=0,leasePtr=0,context=0,submit=0,generation=0,expected=0,actual=0;
 unsigned serial=0,stage=0,deferred=0;bool active=false,done=false,failed=false;
 bool rosterOn=false,reserveOn=false,viewportOn=false;
 uint64_t rosterNS=0,rosterLogical=0,rosterCompact=0,rosterUnique=0,rosterRepeat=0,rosterStock=0,rosterOwners=0,rosterUsed=0,rosterFallback=0,rosterCompared=0,rosterMismatch=0;
 uint64_t drawPushes=0,drawGrow=0,drawPushNS=0,drawAttempts=0,drawReserved=0,drawReserveNS=0;
 uint64_t imagePushes=0,imageGrow=0,imagePushNS=0,imageAttempts=0,imageReserved=0,imageReserveNS=0;
 uint64_t viewportCalls=0,viewportHits=0,viewportMisses=0,viewportNull=0,viewportNS=0,viewportCompared=0,viewportMismatch=0;
 Scope(uint64_t draw,uint64_t s,uint64_t l,uint64_t c,uint64_t sub,uint64_t gen,unsigned st,bool def,uint64_t n) noexcept {
  if(!Observe())return;job=CaptureNativeCPUPhaseContext().job;
  if(!job.request||!job.job||!job.draw)return;
  if(job.simulation>=303&&job.simulation<=311&&!budget.closed&&budget.rows){
   budget.closed=true;try{LOG("[TerrainLexical89] event=close sim=%lld rows=%u dropped=%u failed=%u",(long long)job.simulation,budget.rows,budget.dropped,budget.failed);}catch(...){++budget.failed;}
  }
  if(job.simulation<300||job.simulation>302||budget.closed)return;
  if(budget.rows>=64){++budget.dropped;return;}
  serial=++budget.rows;source=s;leasePtr=l;context=c;submit=sub;generation=gen;expected=n;stage=st;deferred=def;
  if(draw!=job.draw||!source||!leasePtr||!context||!submit||!generation){++budget.failed;return;}
  active=true;
 }
 Clock::time_point Now() const noexcept{return active?Clock::now():Clock::time_point{};}
 uint64_t Elapsed(Clock::time_point start) noexcept {if(!active)return 0;auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count();if(ns<0){failed=true;return 0;}return uint64_t(ns);}
 void Finish(uint64_t n)noexcept{actual=n;done=true;}
 ~Scope()noexcept{
  if(!active)return;if(!done||failed||rosterMismatch||viewportMismatch)++budget.failed;
  try{LOG("[TerrainLexical89] event=prepare serial=%u request=%llu job=%llu draw=%llu sim=%lld lease_ptr=%llu context=%llu submit=%llu source=%llu gen=%llu stage=%u deferred=%u expected=%llu actual=%llu roster_on=%u reserve_on=%u viewport_on=%u roster_ns=%llu roster_logical=%llu roster_compact=%llu roster_unique=%llu roster_repeat=%llu roster_stock=%llu roster_owners=%llu roster_used=%llu roster_fallback=%llu roster_compared=%llu roster_mismatch=%llu draw_push=%llu draw_grow=%llu draw_push_ns=%llu draw_attempt=%llu draw_reserved=%llu draw_reserve_ns=%llu image_push=%llu image_grow=%llu image_push_ns=%llu image_attempt=%llu image_reserved=%llu image_reserve_ns=%llu viewport_calls=%llu viewport_hits=%llu viewport_misses=%llu viewport_null=%llu viewport_ns=%llu viewport_compared=%llu viewport_mismatch=%llu done=%u failed=%u",
   serial,U(job.request),U(job.job),U(job.draw),(long long)job.simulation,U(leasePtr),U(context),U(submit),U(source),U(generation),stage,deferred,U(expected),U(actual),unsigned(rosterOn),unsigned(reserveOn),unsigned(viewportOn),U(rosterNS),U(rosterLogical),U(rosterCompact),U(rosterUnique),U(rosterRepeat),U(rosterStock),U(rosterOwners),U(rosterUsed),U(rosterFallback),U(rosterCompared),U(rosterMismatch),U(drawPushes),U(drawGrow),U(drawPushNS),U(drawAttempts),U(drawReserved),U(drawReserveNS),U(imagePushes),U(imageGrow),U(imagePushNS),U(imageAttempts),U(imageReserved),U(imageReserveNS),U(viewportCalls),U(viewportHits),U(viewportMisses),U(viewportNull),U(viewportNS),U(viewportCompared),U(viewportMismatch),unsigned(done),unsigned(failed));
  }catch(...){++budget.failed;}
 }
};
// No allocation/ownership change beyond exact optional vector storage. Failure leaves original append path.
template<class V> bool ReserveEmpty(V& v,size_t n){
 if(!n||!v.empty()||n>v.max_size())return false;
 try{v.reserve(n);return true;}catch(const std::bad_alloc&){}catch(const std::length_error&){}
 return false;
}
template<class V> void TryReserve(V& v,size_t n,Scope& q,bool draws){
 if(!n||!v.empty()||n>v.max_size())return;
 auto start=q.Now();const bool ok=ReserveEmpty(v,n);
 if(q.active){const auto ns=q.Elapsed(start);if(draws){++q.drawAttempts;q.drawReserved+=ok;q.drawReserveNS+=ns;}else{++q.imageAttempts;q.imageReserved+=ok;q.imageReserveNS+=ns;}}
}
template<class V,class T> void Push(V& v,T&& x,Scope& q,bool draws){
 if(!q.active){v.push_back(std::forward<T>(x));return;}
 const auto old=v.capacity();const auto start=q.Now();v.push_back(std::forward<T>(x));const auto ns=q.Elapsed(start);
 if(draws){++q.drawPushes;q.drawGrow+=v.capacity()!=old;q.drawPushNS+=ns;}else{++q.imagePushes;q.imageGrow+=v.capacity()!=old;q.imagePushNS+=ns;}
}
// Repeated indices were visited as exact immutable same record. The only new
// admission proof is monotonic first-use index order; full original fallback on
// a valid gap/orphan. Invalid row/index still raises original guard.
template<class Out> bool HighWaterRoster(Out& out){
 size_t next=0;std::set<const void*> seen;
 for(size_t draw=0;draw<out.draws.size();++draw){
  const auto view=out.Images(draw);
  for(size_t image=0;image<view.size();++image){
   if(view.Compact()){
    Require(image<view.row->count&&view.arena,"Original compact terrain image slot is missing");
    const auto id=view.row->ids[image];
    Require(id<view.arena->storage.size(),"Original terrain compact image identity is missing");
    if(id<next)continue;
    if(id>next)return false;
    ++next;
   }
   if(seen.insert(view[image].owner.get()).second)out.firstOwners.emplace_back(draw,image);
  }
 }
 return next==out.arena89->storage.size();
}
template<class Out> void RosterOracle(Out& out,Scope& q)noexcept {
 if(!q.active||!out.arena89)return;
 try{
  decltype(out.firstOwners) reference;std::set<const void*> seen;std::vector<uint8_t> visited(out.arena89->storage.size(),0);
  for(size_t d=0;d<out.draws.size();++d){const auto view=out.Images(d);for(size_t i=0;i<view.size();++i){
   ++q.rosterLogical;
   if(view.Compact()){
    ++q.rosterCompact;Require(i<view.row->count&&view.arena,"Original compact terrain image slot is missing");
    const auto id=view.row->ids[i];Require(id<visited.size(),"Original terrain compact image identity is missing");
    if(visited[id])++q.rosterRepeat;else{visited[id]=1;++q.rosterUnique;}
   }else ++q.rosterStock;
   if(seen.insert(view[i].owner.get()).second)reference.emplace_back(d,i);
  }}
  q.rosterCompared=1;q.rosterOwners=reference.size();
  if(reference!=out.firstOwners){q.rosterMismatch=1;rosterRejected.store(true,std::memory_order_relaxed);out.firstOwners.swap(reference);}
 }catch(...){q.failed=true;}
}
struct RasterKey {
 std::array<int32_t,4> camera{};unsigned w=0,h=0,lw=0,lh=0;
 std::optional<ScreenScissor> scissor;
 bool operator==(const RasterKey&)const=default;
};
struct RasterMemo {
 std::optional<RasterKey> key;std::optional<effectstate::Raster> value;
};
inline bool RasterExact(const std::optional<effectstate::Raster>& a,const std::optional<effectstate::Raster>& b)noexcept{
 if(bool(a)!=bool(b))return false;if(!a)return true;
 const auto eq=[](double x,double y){return std::bit_cast<uint64_t>(x)==std::bit_cast<uint64_t>(y);};
 const auto& x=a->viewport;const auto& y=b->viewport;const auto& s=a->scissor;const auto& t=b->scissor;
 return eq(x.originX,y.originX)&&eq(x.originY,y.originY)&&eq(x.width,y.width)&&eq(x.height,y.height)&&eq(x.znear,y.znear)&&eq(x.zfar,y.zfar)&&s.x==t.x&&s.y==t.y&&s.width==t.width&&s.height==t.height;
}
inline std::optional<effectstate::Raster> ResolveRaster(const WorldCamera& camera,unsigned w,unsigned h,unsigned lw,unsigned lh,const std::optional<ScreenScissor>& sc,RasterMemo& memo,bool& hit){
 const RasterKey k{camera.viewport,w,h,lw,lh,sc};
 hit=memo.key&&*memo.key==k;
 if(hit)return memo.value;
 auto result=effectstate::Viewport(camera,w,h,lw,lh,sc);memo.key=k;memo.value=result;return result;
}
inline std::optional<effectstate::Raster> MapRaster(const WorldCamera& camera,unsigned w,unsigned h,unsigned lw,unsigned lh,const std::optional<ScreenScissor>& sc,RasterMemo& memo,bool enabled,Scope& q){
 if(!enabled&&!q.active)return effectstate::Viewport(camera,w,h,lw,lh,sc);
 auto start=q.Now();std::optional<effectstate::Raster> result;bool hit=false;
 if(enabled)result=ResolveRaster(camera,w,h,lw,lh,sc,memo,hit);
 else result=effectstate::Viewport(camera,w,h,lw,lh,sc);
 if(q.active){
  const auto ns=q.Elapsed(start);
  if(!enabled){const RasterKey k{camera.viewport,w,h,lw,lh,sc};hit=memo.key&&*memo.key==k;memo.key=k;memo.value=result;}
  ++q.viewportCalls;q.viewportHits+=hit;q.viewportMisses+=!hit;q.viewportNull+=!result;q.viewportNS+=ns;
  if(enabled){auto reference=effectstate::Viewport(camera,w,h,lw,lh,sc);++q.viewportCompared;
   if(!RasterExact(result,reference)){++q.viewportMismatch;viewportRejected.store(true,std::memory_order_relaxed);memo.key.reset();result=reference;}}
 }
 return result;
}
} // rendering::metal4::terrainlex89
