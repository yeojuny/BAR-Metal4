/* Private lexical certificate of existing non-sky IBL cube face; optional separate active source witness. */
#pragma once
#include "Rendering/Metal4/Metal4TerrainSourceGPU.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "TerrainTransportOnce89.h"
#include "System/Log/ILog.h"
#include <atomic>
#include <cstdlib>
#include <cstdint>
namespace rendering::metal4::terraincpuibl89 {
inline bool Enabled()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_LOCAL_TERRAIN_GROUP_CPU_IBL89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
inline bool WitnessEnabled()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_QA_TERRAIN_IBL_WITNESS89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
inline NativeCPUTraceIdentity Active(uint64_t draw)noexcept{
 if(!WitnessEnabled())return {};
 const auto c=CaptureNativeCPUPhaseContext().job;
 return c.job&&c.request&&c.draw==draw&&c.simulation>=300&&c.simulation<=310?c:NativeCPUTraceIdentity{};
}
struct Scope;inline thread_local Scope* current=nullptr;
struct Scope{
 RuntimeLease* const lease;const std::shared_ptr<const NativeWaterGroundSourceFrame>& source;const CUSSourceTarget* const target;const void*const context;uint64_t submit=0;const unsigned face;uintptr_t image=0;uint64_t resourceID=0;const NativeCPUTraceIdentity active;Scope* const previous;bool bound=false,armed=false;
 Scope(RuntimeLease&l,const std::shared_ptr<const NativeWaterGroundSourceFrame>&s,const CUSSourceTarget&t,unsigned f,id<MTLTexture> texture,bool eligible)noexcept
  :lease(&l),source(s),target(&t),context(eligible?l.ContextIdentity():nullptr),submit(eligible?l.SourceSubmission():0),face(f),image(eligible?reinterpret_cast<uintptr_t>((__bridge void*)texture):0),resourceID(eligible&&texture?texture.gpuResourceID._impl:0),active(eligible&&s?Active(s->sourceDrawFrame):NativeCPUTraceIdentity{}),previous(current),bound(Enabled()),armed(bound&&eligible&&s&&context&&submit&&texture&&resourceID&&f==3){if(bound)current=this;}
 Scope(const Scope&)=delete;Scope&operator=(const Scope&)=delete;
 ~Scope(){Close();}
 void Close()noexcept{if(bound){if(current==this)current=previous;bound=false;armed=false;}}
 bool Matches(RuntimeLease&l,const std::shared_ptr<const NativeWaterGroundSourceFrame>&s,const CUSSourceTarget&t)const noexcept{
  return armed&&face==3&&current==this&&lease==&l&&target==&t&&terraintransport89::Owner(source,s)&&context==l.ContextIdentity()&&submit==l.SourceSubmission()&&s&&s->stage==NativeWorldDrawStage::TerrainReflection&&!s->deferredEntered&&!s->deferred;
 }
 bool ActiveWitness()const noexcept{return armed&&active.job&&active.request;}
};
inline void ReportSource(RuntimeLease& l,const std::shared_ptr<const NativeWaterGroundSourceFrame>& ground,const CUSSourceTarget& target,
 uint64_t draw,unsigned face,bool skyOnly,bool invoked,bool eligible,id<MTLTexture> texture,id<MTLTexture> depth,NSUInteger slice,NSUInteger level,const void* prepared,size_t count)noexcept{
 const auto c=Active(draw);if(!c.job)return;
 static std::atomic<unsigned> n{0};unsigned old=n.load(std::memory_order_relaxed);while(old<128&&!n.compare_exchange_weak(old,old+1,std::memory_order_relaxed)){}if(old>=128)return;
 using U=unsigned long long;
 try{LOG("[TerrainGroupIBL89] event=source record=%u face=%u sky=%u invoked=%u eligible=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu source=%llu context=%llu generation=%llu texture=%llu resource=%llu depth=%llu depth_resource=%llu slice=%llu level=%llu width=%u height=%u logical_w=%u logical_h=%u samples=%u color=%llu depth_format=%llu stencil=%llu prepared_ptr=%llu prepared_draws=%zu",old+1,face,unsigned(skyOnly),unsigned(invoked),unsigned(eligible),U(draw),static_cast<long long>(c.simulation),U(c.job),U(c.request),U(l.SourceSubmission()),U(reinterpret_cast<uintptr_t>(ground.get())),U(reinterpret_cast<uintptr_t>(l.ContextIdentity())),U(ground?ground->contextGeneration:0),U(reinterpret_cast<uintptr_t>((__bridge void*)texture)),U(texture?texture.gpuResourceID._impl:0),U(reinterpret_cast<uintptr_t>((__bridge void*)depth)),U(depth?depth.gpuResourceID._impl:0),U(slice),U(level),target.width,target.height,target.logicalWidth,target.logicalHeight,target.samples,U(target.colors[0]),U(target.depth),U(target.stencil),U(reinterpret_cast<uintptr_t>(prepared)),count);
 if(old+1==128)LOG("[TerrainGroupIBL89] event=cap_reached records=128");}catch(...){}
}
}
