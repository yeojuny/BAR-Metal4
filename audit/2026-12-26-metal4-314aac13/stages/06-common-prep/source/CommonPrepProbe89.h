/* Isolated graphics preparation diagnostics, only when explicitly enabled. */
#pragma once
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <memory>
namespace rendering::metal4::commonprep89 {
#define CP89_FLAG(name,key) inline bool name() noexcept {static const bool on=[] {const char* p=std::getenv(key);return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
CP89_FLAG(DepthReuse,"BAR_LOCAL_TERRAIN_DEPTH_LEXICAL89")
CP89_FLAG(PSOReuse,"BAR_LOCAL_TERRAIN_PSO_LEXICAL89")
CP89_FLAG(SamplerReuse,"BAR_LOCAL_TERRAIN_SAMPLER_LEXICAL89")
CP89_FLAG(SamplerDiag,"BAR_QA_TERRAIN_SAMPLER89")
CP89_FLAG(OwnerHash,"BAR_LOCAL_TERRAIN_FIRST_OWNER_HASH89")
CP89_FLAG(StateDiag,"BAR_QA_TERRAIN_COMMON_STATE89")
CP89_FLAG(ViewDiag,"BAR_QA_TERRAIN_VIEW_OWNER89")
CP89_FLAG(OwnerDiag,"BAR_QA_TERRAIN_FIRST_OWNER89")
CP89_FLAG(IBLDiag,"BAR_QA_TERRAIN_IBL_PASS89")
CP89_FLAG(OrderedDiag,"BAR_QA_TERRAIN_ORDERED_PREP89")
CP89_FLAG(MainDiag,"BAR_QA_TERRAIN_MAIN_CAPTURE89")
#undef CP89_FLAG
using Clock=std::chrono::steady_clock;using Time=Clock::time_point;
inline Time Now(bool on)noexcept{return on?Clock::now():Time{};}
inline uint64_t NS(Time t)noexcept{return t==Time{}?0:uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-t).count());}
inline unsigned long long U(uint64_t x)noexcept{return static_cast<unsigned long long>(x);}
inline bool Claim(std::atomic<unsigned>& n,unsigned cap)noexcept{unsigned x=n.load(std::memory_order_relaxed);while(x<cap){if(n.compare_exchange_weak(x,x+1,std::memory_order_relaxed))return true;}return false;}
struct ViewKey {uintptr_t root=0;uint64_t layer=0,mip=0,count=0;bool Same(const ViewKey& b)const noexcept{return root==b.root&&layer==b.layer&&mip==b.mip&&count==b.count;}};
struct Probe {
 uint64_t draw=0,sim=0,job=0,request=0,submit=0,stage=0,face=0,source=0,generation=0,width=0,height=0,expected=0;bool deferred=false,state=false,sampler=false,view=false,owner=false,ibl=false;
 uint64_t depthCalls=0,depthMatch=0,depthReuse=0,depthNS=0,psoCalls=0,psoMatch=0,psoReuse=0,psoNS=0,samplerCalls=0,samplerMatch=0,samplerReuse=0,samplerNS=0,views=0,viewHits=0,viewEvicts=0,viewNS=0,owners=0,ownerNS=0,firstOwners=0,firstImages=0,firstMode=0,firstNS=0,preparedNS=0,unique=0,overflow=0;
 std::array<ViewKey,1024> keys{};Time start{};
 static std::unique_ptr<Probe> Open(uint64_t draw,uint64_t submit,uint64_t stage,uint64_t face,uint64_t source,uint64_t generation,bool reflection,bool deferred,uint64_t w,uint64_t h,uint64_t expected)noexcept{
  const bool state=StateDiag(),sampler=SamplerDiag(),view=ViewDiag(),owner=OwnerDiag(),ibl=IBLDiag()&&reflection;if(!state&&!sampler&&!view&&!owner&&!ibl)return {};
  const auto ctx=CaptureNativeCPUPhaseContext().job;static std::atomic<unsigned> count{0};if(!ctx.job||!ctx.request||ctx.draw!=draw||ctx.simulation<300||ctx.simulation>310||!submit||!Claim(count,48))return {};
  try{auto p=std::make_unique<Probe>();p->draw=draw;p->submit=submit;p->sim=uint64_t(ctx.simulation);p->job=ctx.job;p->request=ctx.request;p->stage=stage;p->face=face;p->source=source;p->generation=generation;p->deferred=deferred;p->width=w;p->height=h;p->expected=expected;p->state=state;p->sampler=sampler;p->view=view;p->owner=owner;p->ibl=ibl;p->start=Clock::now();return p;}catch(...){LOG("[CommonPrep89] allocation_failed=1 draw=%llu submit=%llu",U(draw),U(submit));return {};}
 }
 void View(ViewKey k,bool hit,bool evict,uint64_t elapsed)noexcept{if(!view)return;++views;viewHits+=hit;viewEvicts+=evict;viewNS+=elapsed;for(uint64_t i=0;i<unique;++i)if(keys[i].Same(k))return;if(unique<keys.size())keys[unique++]=k;else ++overflow;}
 void Report(uint64_t actual)noexcept{preparedNS=NS(start);LOG("[CommonPrep89] stage=terrain draw=%llu sim=%llu job=%llu request=%llu submit=%llu role=%llu face=%llu source=%llu generation=%llu deferred=%u w=%llu h=%llu expected=%llu actual=%llu state=%u sampler=%u view=%u owner=%u ibl=%u depth_calls=%llu depth_match=%llu depth_reuse=%llu depth_ns=%llu pso_calls=%llu pso_match=%llu pso_reuse=%llu pso_ns=%llu sampler_calls=%llu sampler_match=%llu sampler_reuse=%llu sampler_ns=%llu view_calls=%llu view_hits=%llu view_evicts=%llu view_ns=%llu view_unique=%llu view_overflow=%llu image_owners=%llu owner_ns=%llu first_owners=%llu first_images=%llu first_mode=%llu first_ns=%llu prepare_ns=%llu",U(draw),U(sim),U(job),U(request),U(submit),U(stage),U(face),U(source),U(generation),unsigned(deferred),U(width),U(height),U(expected),U(actual),unsigned(state),unsigned(sampler),unsigned(view),unsigned(owner),unsigned(ibl),U(depthCalls),U(depthMatch),U(depthReuse),U(depthNS),U(psoCalls),U(psoMatch),U(psoReuse),U(psoNS),U(samplerCalls),U(samplerMatch),U(samplerReuse),U(samplerNS),U(views),U(viewHits),U(viewEvicts),U(viewNS),U(unique),U(overflow),U(owners),U(ownerNS),U(firstOwners),U(firstImages),U(firstMode),U(firstNS),U(preparedNS));}
};
inline thread_local Probe* current=nullptr;
struct Scope {Probe* prior=nullptr;bool active=false;explicit Scope(Probe* p)noexcept{if(p||current){active=true;prior=current;current=p;}}~Scope(){if(active)current=prior;}};
struct Window {
 uint64_t draw=0,sim=0,request=0,job=0,submit=0;bool on=false;Time start{};
 static Window Worker(bool enabled,uint64_t draw,uint64_t submit,std::atomic<unsigned>& count)noexcept{Window w;if(!enabled)return w;auto c=CaptureNativeCPUPhaseContext().job;if(!c.job||!c.request||c.draw!=draw||c.simulation<300||c.simulation>310||!submit||!Claim(count,64))return w;w.on=true;w.draw=draw;w.sim=uint64_t(c.simulation);w.request=c.request;w.job=c.job;w.submit=submit;w.start=Clock::now();return w;}
 static Window Main(bool enabled,uint64_t draw,std::atomic<unsigned>& count)noexcept{Window w;if(!enabled)return w;auto c=CaptureNativeCPUPhaseContext().incoming;if(!c.request||c.draw!=draw||c.simulation<300||c.simulation>310||!Claim(count,32))return w;w.on=true;w.draw=draw;w.sim=uint64_t(c.simulation);w.request=c.request;w.start=Clock::now();return w;}
};
} // namespace rendering::metal4::commonprep89
