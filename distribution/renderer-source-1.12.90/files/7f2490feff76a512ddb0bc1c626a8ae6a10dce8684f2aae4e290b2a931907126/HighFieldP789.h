/* Passive graphical source preparation wall-time observation only.
 * No render, producer, callback, admission, owner, retirement or quality change.
 * Source private to the exact WorldRenderer translation unit. */
#pragma once
#include "Metal4RuntimeNative.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdlib>

namespace rendering::metal4::highp789 {
using Clock=std::chrono::steady_clock;
inline uint64_t Now() noexcept {
 const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now().time_since_epoch()).count();
 return n>0?uint64_t(n):0;
}
inline unsigned long long UL(uint64_t x) noexcept {return static_cast<unsigned long long>(x);}
inline uint64_t Ptr(const void* x) noexcept {return reinterpret_cast<uintptr_t>(x);}
inline uint64_t Ptr(id x) noexcept {return reinterpret_cast<uintptr_t>((__bridge void*)x);}
inline bool Enabled() noexcept {static const bool on=[](){const char* s=std::getenv("BAR_QA_HIGH_FIELD_P7_SUBSTAGE89");return s&&s[0]=='1'&&!s[1];}();return on;}
struct Identity {
 uint64_t draw=0,job=0,request=0,submit=0,context=0,lease=0,device=0,sourceDraw=0;
 int64_t sim=0,sourceSim=0;
};
inline Identity Key(RuntimeLease& lease,uint64_t draw,int64_t simulation) noexcept {
 const auto t=CaptureNativeCPUPhaseContext().job;
 return {t.draw,t.job,t.request,lease.SourceSubmission(),Ptr(lease.ContextIdentity()),t.lease,Ptr(lease.Device()),draw,t.simulation,simulation};
}
inline bool Valid(const Identity& x) noexcept {
 return x.draw&&x.job&&x.request&&x.submit&&x.context&&x.device&&x.sourceDraw==x.draw&&x.sourceSim==x.sim;
}
struct Stream {
 static constexpr unsigned Cap=256;
 std::atomic<unsigned> count{0},reported{0},dropped{0},failed{0};
 std::atomic<bool> closed{false};
};
inline Stream& State() noexcept {static Stream s;return s;}
inline void Close(const Identity& x) noexcept {
 if(!Valid(x)||x.sim<311||x.sim>313)return;
 auto& s=State();if(s.closed.exchange(true))return;
 try{LOG("[HighFieldP789] event=close draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu lease=%llu device=%llu source_draw=%llu source_sim=%lld count=%u reported=%u dropped=%u failed=%u",
   UL(x.draw),(long long)x.sim,UL(x.job),UL(x.request),UL(x.submit),UL(x.context),UL(x.lease),UL(x.device),UL(x.sourceDraw),(long long)x.sourceSim,s.count.load(),s.reported.load(),s.dropped.load(),s.failed.load());}catch(...){s.failed.fetch_add(1);}
}
struct Observation {
 Identity key;unsigned ordinal=0;bool active=false,finished=false;
 std::array<uint64_t,10> b{};
 uint64_t offscreen=0,continuation=0,readbackRequested=0,screenshotPrepared=0,readbackPrepared=0;
 uint64_t blockoutPresent=0,blockoutDepthInputs=0,blockoutPreparedDraws=0,preUnitBefore=0,preUnitAfter=0;
 uint64_t previewPresent=0,previewCommands=0,previewPrepared=0,previewNonnull=0,previewOutputs=0,previewPrevious=0;
 uint64_t cloudPresent=0,cloudCommands=0,cloudPrepared=0;
 uint64_t dynamicPresent=0,dynamicPrepared=0,legacyPresent=0,legacyBump=0,legacyRefraction=0,legacyPrepared=0;
 uint64_t basicPresent=0,basicPrepared=0,bumpPresent=0,bumpPrepared=0,bumpCandidate=0;
 uint64_t decalPresent=0,decalInstances=0,decalAtlasDraws=0;
 uint64_t dynamicRetireBegin=0,dynamicRetireEnd=0,legacyRetireBegin=0,legacyRetireEnd=0;
 explicit Observation(const Identity& x) noexcept:key(x) {
  if(!Valid(x)||x.sim<295||x.sim>310)return;
  auto& s=State();ordinal=s.count.fetch_add(1)+1;
  active=ordinal<=Stream::Cap&&!s.closed.load();if(!active)s.dropped.fetch_add(1);
 }
 Observation(const Observation&)=delete;
 Observation& operator=(const Observation&)=delete;
 ~Observation() noexcept {if(active&&!finished)State().failed.fetch_add(1);}
 explicit operator bool() const noexcept {return active;}
 void Mark(unsigned i) noexcept {b[i]=Now();}
 // Called only after the stock Mark(7), never inside the measured envelope.
 void Finish() noexcept {
  if(!active||finished)return;finished=true;auto& s=State();
  if(!b.front()||!b.back()){s.failed.fetch_add(1);return;}
  for(size_t i=1;i<b.size();++i)if(!b[i]||b[i]<b[i-1]){s.failed.fetch_add(1);return;}
  try{LOG("[HighFieldP789] event=source draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu lease=%llu device=%llu source_draw=%llu source_sim=%lld ordinal=%u window=%s offscreen=%llu continuation=%llu readback_requested=%llu screenshot_prepared=%llu readback_prepared=%llu blockout_present=%llu blockout_depth_inputs=%llu blockout_prepared_draws=%llu preunit_before=%llu preunit_after=%llu preview_present=%llu preview_commands=%llu preview_prepared=%llu preview_nonnull=%llu preview_outputs=%llu preview_previous=%llu cloud_present=%llu cloud_commands=%llu cloud_prepared=%llu dynamic_present=%llu dynamic_prepared=%llu legacy_present=%llu legacy_bump=%llu legacy_refraction=%llu legacy_prepared=%llu basic_present=%llu basic_prepared=%llu bump_present=%llu bump_prepared=%llu bump_candidate=%llu decal_present=%llu decal_instances=%llu decal_atlas_draws=%llu b0=%llu b1=%llu b2=%llu b3=%llu b4=%llu b5=%llu b6=%llu b7=%llu b8=%llu b9=%llu dynamic_retire_begin=%llu dynamic_retire_end=%llu legacy_retire_begin=%llu legacy_retire_end=%llu",
   UL(key.draw),(long long)key.sim,UL(key.job),UL(key.request),UL(key.submit),UL(key.context),UL(key.lease),UL(key.device),UL(key.sourceDraw),(long long)key.sourceSim,ordinal,key.sim<300?"warm":"early",
   UL(offscreen),UL(continuation),UL(readbackRequested),UL(screenshotPrepared),UL(readbackPrepared),UL(blockoutPresent),UL(blockoutDepthInputs),UL(blockoutPreparedDraws),UL(preUnitBefore),UL(preUnitAfter),
   UL(previewPresent),UL(previewCommands),UL(previewPrepared),UL(previewNonnull),UL(previewOutputs),UL(previewPrevious),UL(cloudPresent),UL(cloudCommands),UL(cloudPrepared),UL(dynamicPresent),UL(dynamicPrepared),
   UL(legacyPresent),UL(legacyBump),UL(legacyRefraction),UL(legacyPrepared),UL(basicPresent),UL(basicPrepared),UL(bumpPresent),UL(bumpPrepared),UL(bumpCandidate),UL(decalPresent),UL(decalInstances),UL(decalAtlasDraws),
   UL(b[0]),UL(b[1]),UL(b[2]),UL(b[3]),UL(b[4]),UL(b[5]),UL(b[6]),UL(b[7]),UL(b[8]),UL(b[9]),UL(dynamicRetireBegin),UL(dynamicRetireEnd),UL(legacyRetireBegin),UL(legacyRetireEnd));
   s.reported.fetch_add(1);
  }catch(...){s.failed.fetch_add(1);}
 }
};
} // namespace rendering::metal4::highp789
