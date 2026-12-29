/* Actual bounded incoming writer source receipts; QA only, no owner or state mutation. */
#pragma once
#include "Rendering/Backend/NativeWaterGroundSourceData.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <chrono>
#include <cstdlib>
namespace rendering::terrainslot89 {
inline bool Witness()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_QA_TERRAIN_SLOT_ROOT_COPY89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
using Clock=std::chrono::steady_clock;using U=unsigned long long;
struct Probe{
 uint64_t draw=0,request=0,sim=0,records=0,dropped=0,logFailures=0;bool closed=false;uint64_t newOverlays=0,publishedEligible=0,prepared=0,rewrites=0,seals=0,ready=0,overlay=0,preparedSeal=0,copied=0,walk=0,compared=0,mismatch=0,sealNS=0,copySealNS=0,walkSealNS=0;
 void Flush()noexcept{
  if(newOverlays||rewrites||seals){if(records<64){++records;try{LOG("[TerrainSlotRoot89] event=source record=%llu draw=%llu request=%llu sim=%llu new=%llu eligible=%llu prepared=%llu rewrites=%llu seals=%llu ready=%llu overlay=%llu prepared_seal=%llu copy=%llu walk=%llu compared=%llu mismatch=%llu seal_ns=%llu copy_seal_ns=%llu walk_seal_ns=%llu",U(records),U(draw),U(request),U(sim),U(newOverlays),U(publishedEligible),U(prepared),U(rewrites),U(seals),U(ready),U(overlay),U(preparedSeal),U(copied),U(walk),U(compared),U(mismatch),U(sealNS),U(copySealNS),U(walkSealNS));if(records==64)LOG("[TerrainSlotRoot89] event=cap_reached records=64");}catch(...){++logFailures;}}
   else dropped+=newOverlays+rewrites+seals;}
  newOverlays=publishedEligible=prepared=rewrites=seals=ready=overlay=preparedSeal=copied=walk=compared=mismatch=sealNS=copySealNS=walkSealNS=0;
 }
 void Close(const metal4::NativeCPUTraceIdentity& x)noexcept{if(closed)return;Flush();closed=true;try{LOG("[TerrainSlotRoot89] event=closed records=%llu dropped_events=%llu log_failures=%llu draw=%llu request=%llu sim=%llu",U(records),U(dropped),U(logFailures),U(x.draw),U(x.request),U(x.simulation));}catch(...){++logFailures;}}
 Probe* Enter(const metal4::NativeCPUTraceIdentity& x)noexcept{if(closed)return nullptr;if(x.request&&x.draw&&x.simulation==311){Close(x);return nullptr;}if(!x.request||!x.draw||x.simulation<300||x.simulation>310){Flush();return nullptr;}if(draw!=x.draw||request!=x.request||sim!=uint64_t(x.simulation)){Flush();draw=x.draw;request=x.request;sim=x.simulation;}if(records>=64){++dropped;return nullptr;}return this;}
 void Write(bool eligible,bool actual)noexcept{++newOverlays;publishedEligible+=eligible;prepared+=actual;}
 void Rewrite()noexcept{++rewrites;}
 void Seal(const TerrainSealSlotObservation89& v,uint64_t elapsed)noexcept{++seals;ready+=v.already;overlay+=v.overlay;preparedSeal+=v.prepared;copied+=v.copied;walk+=v.walked;compared+=v.compared;mismatch+=v.mismatch;sealNS+=elapsed;if(v.copied)copySealNS+=elapsed;if(v.walked)walkSealNS+=elapsed;}
};
inline Probe* Active()noexcept{if(!Witness())return nullptr;static thread_local Probe probe;return probe.Enter(metal4::CaptureNativeCPUPhaseContext().incoming);}
}
