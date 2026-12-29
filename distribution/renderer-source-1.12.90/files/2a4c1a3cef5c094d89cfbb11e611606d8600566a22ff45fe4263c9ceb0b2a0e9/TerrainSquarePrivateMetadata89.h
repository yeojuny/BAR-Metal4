/* Private, ordinary visual terrain resolver diagnostic and immutable metadata certificate.
 * No new source, provider, graphics operation or Metal ownership in the observer. */
#pragma once
#include "TerrainSquarePrivateMetadataCore89.h"
#include "Rendering/Metal4/Metal4TerrainSquareSource.h"
#include "Rendering/Metal4/Metal4CUSSource.h"
#include "Rendering/Metal4/Metal4RuntimeNative.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "Rendering/Backend/NativeTerrainSourceData.h"
#include <array>
#include <bit>
#include <chrono>
#include <atomic>
#include <cstdlib>
#include <cstring>
#include <cerrno>
#include <fcntl.h>
#include <unistd.h>
#include <limits.h>
namespace rendering::metal4::squaremeta89 {
inline bool Product()noexcept{static const bool p=[] {const char* x=std::getenv("BAR_LOCAL_TERRAIN_SQUARE_PRIVATE_METADATA89");return x&&x[0]=='1'&&!x[1];}();return p;}
inline bool QA()noexcept{static const bool q=[] {const char* x=std::getenv("BAR_QA_TERRAIN_SQUARE_PRIVATE_METADATA89");return x&&x[0]=='1'&&!x[1];}();return q;}
inline uint64_t Ptr(const void*x)noexcept{return reinterpret_cast<uintptr_t>(x);}
inline uint64_t Ptr(id x)noexcept{return reinterpret_cast<uintptr_t>((__bridge void*)x);}
inline uint64_t Now()noexcept{const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();return n>0?uint64_t(n):0;}
inline constexpr uint64_t Magic=UINT64_C(0x0039384d53525154),EndMagic=UINT64_C(0x39444e454d535154),Version=1;
static_assert(sizeof(uint64_t)==8&&std::endian::native==std::endian::little);
enum S:unsigned{SOrdinal,SDraw,SSim,SJob,SRequest,SSubmit,SContext,SLeaseTrace,SLeasePtr,SDevice,SSource,SBegin,SIssue,SRoleCount,SFailed,SMapPasses,SProduct,SWords};
enum R:unsigned{RRole,RPresent,RSource,RGeneration,RTarget,RFace,RSky,RWidth,RHeight,RLogicalW,RLogicalH,RSamples,RColor,RDepth,RStencil,RCombined,RBegin,REnd,RPrepared,RDraws,RIssued,RIssueNS,RCalls,RCompleted,RArrayFull,RArraySkip,RCertMatch,RCertPublish,RCertClear,RViewHit,RViewMiss,RViewFull,RViewSkip,REvict,RFullNS,RArrayNS,RViewNS,RClocks,RFallbackNonempty,RArrayEligible,RArrayEligibleNS,RViewEligible,RViewEligibleNS,RQABaseOnlyNS,ROmittedArrayCalls,ROmittedArrayNS,ROmittedViewCalls,ROmittedViewNS,RPostQACalls,RPostQANS,RAllowed,RProductCertNS,RNullArrayCalls,RNullArrayNS,RNullViewCalls,RNullViewNS,RFailed,RWords};
enum W:unsigned{WPresent,WCall,WArray,WView,WCache,WOwner,WFirst,WLayer,WMip,WCount,WObject,WBacking,WSampler,WArrayID,WViewID,WReturnOwner,WPriorDraw,WPriorSubmit,WDraw,WSubmit,WWords};
enum O:unsigned{OPresent,OOkay,ORole,OCall,OBegin,OEnd,OOwner,OObject,OBacking,OObjectIdentity,OObjectContext,OObjectVersion,OStorageGeneration,OContentVersion,OFirst,OSourceSquare,OLayer,OMip,OCount,OTotal,OArray,OView,OCache,OSampler,OReturnOwner,OArrayDevice,OSamplerDevice,OViewDevice,OParent,ORelLevel,ORelSlice,OArrayLength,OArrayType,OArrayFormat,OArrayW,OArrayH,OArrayDepth,OArraySamples,OArrayMips,OArrayStorage,OArrayUsage,OViewType,OViewFormat,OViewW,OViewH,OViewDepth,OViewArrayLength,OViewSamples,OViewMips,OArrayID,OViewID,OSamplerID,OCertMatch,OHit,OArraySkip,OViewSkip,OStockAll,OWords};
inline constexpr size_t HWords=28,FWords=9,Capacity=512,RoleCount=3,RecordWords=SWords+RoleCount*(RWords+WWords+OWords);
template<size_t N>using Words=std::array<uint64_t,N>;
using SourceRow=Words<SWords>;using RoleRow=Words<RWords>;using Witness=Words<WWords>;using Oracle=Words<OWords>;
struct RoleRecord{RoleRow row{};Witness witness{};Oracle oracle{};};
struct Record{SourceRow source{};std::array<RoleRecord,RoleCount> roles{};};
struct Stream{
 std::atomic<unsigned> count{0},reported{0},dropped{0},failed{0};
 bool closed=false;SourceRow close{};
 std::array<bool,RoleCount> claimed{};
 std::array<Witness,RoleCount> previous{};
 std::array<Record,Capacity> records{};
};
inline Stream& State()noexcept{static Stream s;return s;}
inline void Fail(SourceRow* s=nullptr,RoleRow* r=nullptr)noexcept{if(s)++(*s)[SFailed];if(r)++(*r)[RFailed];State().failed.fetch_add(1);}
inline const char* File()noexcept{static const char* p=[]()->const char*{const char*x=std::getenv("BAR_QA_TERRAIN_SQUARE_PRIVATE_METADATA89_FILE");return x&&x[0]=='/'&&x[1]?x:nullptr;}();return p;}
template<size_t N>inline bool Write(int fd,const Words<N>&a)noexcept{
 const auto*p=reinterpret_cast<const unsigned char*>(a.data());size_t left=N*sizeof(uint64_t);
 while(left){const auto n=::write(fd,p,left);if(n<0&&errno==EINTR)continue;if(n<=0||size_t(n)>left)return false;p+=n;left-=size_t(n);}return true;
}
inline bool TraceKey(const SourceRow&s)noexcept{return s[SDraw]&&s[SJob]&&s[SRequest]&&s[SSubmit]&&s[SContext]&&s[SLeasePtr]&&s[SDevice]&&s[SSource]&&s[SBegin];}
inline void AtExit()noexcept{
 auto& s=State();const auto*path=File();const auto&z=s.close;
 if(!path||!s.closed||!TraceKey(z)||z[SIssue]<z[SBegin])return;
 const unsigned count=s.count.load(),reported=s.reported.load(),drop=s.dropped.load(),fail=s.failed.load();
 const size_t stored=count<=Capacity?count:Capacity;
 std::array<char,PATH_MAX> partial{};constexpr char suffix[]=".partial";const size_t n=strnlen(path,partial.size());if(n>partial.size()-sizeof(suffix))return;
 std::memcpy(partial.data(),path,n);std::memcpy(partial.data()+n,suffix,sizeof(suffix));
 const int fd=::open(partial.data(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0600);if(fd<0)return;
 const uint64_t claims=uint64_t(s.claimed[0])+uint64_t(s.claimed[1])+uint64_t(s.claimed[2]);
 bool ok=Write(fd,Words<HWords>{Magic,Version,HWords,SWords,RWords,WWords,OWords,RecordWords,Capacity,stored,count,reported,drop,fail,1,Product(),z[SBegin],z[SIssue],z[SDraw],z[SSim],z[SJob],z[SRequest],z[SSubmit],z[SContext],z[SLeaseTrace],z[SLeasePtr],z[SDevice],claims});
 for(size_t i=0;ok&&i<stored;++i){const auto&rec=s.records[i];ok=Write(fd,rec.source);for(const auto& r:rec.roles)if(ok)ok=Write(fd,r.row)&&Write(fd,r.witness)&&Write(fd,r.oracle);}
 if(ok)ok=Write(fd,Words<FWords>{EndMagic,Version,stored,count,reported,drop,fail,1,claims});
 const int closed=::close(fd);if(ok&&closed==0)(void)::link(partial.data(),path);
}
inline bool Register()noexcept{(void)State();static const bool ok=std::atexit(AtExit)==0;return ok;}
struct Frame;
inline thread_local Frame* currentFrame=nullptr;
inline thread_local RoleRecord* currentRole=nullptr;
struct Frame {
 Record* record=nullptr;Record closing{};Frame* previous=nullptr;bool active=false,closer=false,finished=false;
 Frame(RuntimeLease&lease,uint64_t draw,int64_t sim,const void* source)noexcept{
  if(sim<295||sim>333)return;
  auto& s=State();if(s.closed){if(sim<=325)Fail();return;}
  const auto t=CaptureNativeCPUPhaseContext().job;
  SourceRow x{};x[SDraw]=draw;x[SSim]=uint64_t(sim);x[SJob]=t.job;x[SRequest]=t.request;x[SSubmit]=lease.SourceSubmission();x[SContext]=Ptr(lease.ContextIdentity());x[SLeaseTrace]=t.lease;x[SLeasePtr]=Ptr(&lease);x[SDevice]=Ptr(lease.Device());x[SSource]=Ptr(source);x[SBegin]=Now();x[SProduct]=Product();
  if(!TraceKey(x)||draw!=t.draw||sim!=t.simulation||currentFrame||currentRole||!Register()){Fail();return;}
  if(sim>=326){closer=true;closing.source=x;record=&closing;return;}
  const unsigned ordinal=s.count.fetch_add(1)+1;if(ordinal>Capacity){s.dropped.fetch_add(1);return;}
  record=&s.records[ordinal-1];x[SOrdinal]=ordinal;record->source=x;
  previous=currentFrame;currentFrame=this;active=true;
 }
 Frame(const Frame&)=delete;Frame&operator=(const Frame&)=delete;
 ~Frame()noexcept{if(record&&!finished)Fail(&record->source);if(active){if(currentFrame!=this||currentRole)Fail(&record->source);currentFrame=previous;}}
 void Issue(unsigned role,const void* prepared,uint64_t count)noexcept{
  if(!active||role>=RoleCount)return;auto& rr=record->roles[role].row;
  if(!rr[RPresent]||rr[RPrepared]!=Ptr(prepared)||rr[RIssueNS]||count>rr[RDraws]){Fail(&record->source,&rr);return;}
  rr[RIssued]=count;rr[RIssueNS]=Now();
 }
 void Finish(uint64_t mapPasses)noexcept{
  if(!record||finished)return;finished=true;auto& s=State();auto& x=record->source;
  x[SIssue]=Now();x[SMapPasses]=mapPasses;
  if(closer){if(s.closed){Fail(&x);return;}s.close=x;s.closed=true;return;}
  for(unsigned i=0;i<RoleCount;++i){auto& r=record->roles[i];auto& a=r.row;if(!a[RPresent])continue;++x[SRoleCount];
   if(a[RRole]!=i||(!a[RAllowed]&&a[RCalls])||!a[RBegin]||a[REnd]<a[RBegin]||a[RBegin]<x[SBegin]||!a[RPrepared]||!a[RIssueNS]||a[RIssueNS]<a[REnd]||a[RIssueNS]>x[SIssue]||a[RFailed]||a[RCalls]!=a[RCompleted]||a[RCalls]!=a[RArrayFull]+a[RArraySkip]||a[RCalls]!=a[RViewHit]+a[RViewMiss]||a[RCalls]!=a[RViewFull]+a[RViewSkip]||a[RArrayNS]+a[RViewNS]>a[RFullNS]||a[RFullNS]>a[REnd]-a[RBegin]||a[RClocks]!=10*a[RCalls]+2*(a[ROmittedArrayCalls]+a[ROmittedViewCalls]+a[RNullArrayCalls]+a[RNullViewCalls])||a[RQABaseOnlyNS]>a[RFullNS]||(x[SProduct]&&a[RQABaseOnlyNS])||a[RArrayNS]+a[RViewNS]>a[RFullNS]-a[RQABaseOnlyNS]||a[RViewSkip]>a[RArraySkip]||a[RCertMatch]>a[RCalls]||a[RArrayEligible]!=a[RCertMatch]||a[RArrayEligibleNS]>a[RArrayNS]||a[RViewEligible]>a[RViewHit]||a[RViewEligible]>a[RCertMatch]||a[RViewEligibleNS]>a[RViewNS]||a[ROmittedArrayCalls]!=(x[SProduct]?0:a[RArrayEligible])||a[ROmittedViewCalls]!=(x[SProduct]?0:a[RViewEligible])||a[ROmittedArrayNS]>a[RArrayEligibleNS]||a[ROmittedViewNS]>a[RViewEligibleNS]||a[RProductCertNS]>a[RFullNS]||(!x[SProduct]&&a[RProductCertNS])||a[RNullArrayCalls]!=(x[SProduct]?a[RArrayEligible]:0)||a[RNullViewCalls]!=(x[SProduct]?a[RViewEligible]:0)||a[RNullArrayNS]>a[RArrayEligibleNS]||a[RNullViewNS]>a[RViewEligibleNS]||a[RPostQACalls]!=r.witness[WPresent]||a[RFullNS]+a[RPostQANS]>a[REnd]-a[RBegin])Fail(&x,&a);
   if(r.oracle[OPresent]&&(!r.oracle[OOkay]||a[RIssued]!=a[RDraws]||!a[RIssued]))Fail(&x,&a);
  }
  if(currentRole||mapPasses!=record->roles[0].row[RPresent])Fail(&x);
  s.reported.fetch_add(1);
 }
};
inline void MapIssue(const void* prepared,uint64_t count)noexcept{if(currentFrame)currentFrame->Issue(0,prepared,count);}
struct RoleScope {
 RoleRecord* record=nullptr;RoleRecord* previous=nullptr;bool finished=false;
 RoleScope(Frame* f,unsigned role,const void* source,uint64_t generation,const CUSSourceTarget&target,unsigned face=0,bool sky=false,bool allowed=true)noexcept{
  if(!f||!f->active||role>=RoleCount)return;auto& sr=f->record->source;record=&f->record->roles[role];auto& r=record->row;
  if(r[RPresent]||currentRole||!source||!generation){Fail(&sr,&r);record=nullptr;return;}
  r[RRole]=role;r[RPresent]=1;r[RSource]=Ptr(source);r[RGeneration]=generation;r[RTarget]=Ptr(&target);r[RFace]=face;r[RSky]=sky;r[RAllowed]=allowed;
  r[RWidth]=target.width;r[RHeight]=target.height;r[RLogicalW]=target.logicalWidth;r[RLogicalH]=target.logicalHeight;r[RSamples]=target.samples;r[RColor]=target.colors[0];r[RDepth]=target.depth;r[RStencil]=target.stencil;r[RCombined]=target.combinedColor;
  r[RBegin]=Now();previous=currentRole;currentRole=record;
 }
 void Finish(const void* prepared,uint64_t count)noexcept{
  if(!record||finished)return;finished=true;auto& r=record->row;r[REnd]=Now();r[RPrepared]=Ptr(prepared);r[RDraws]=count;
  if(currentRole!=record)Fail(nullptr,&r);currentRole=previous;
 }
 ~RoleScope()noexcept{if(record&&!finished){Fail(nullptr,&record->row);currentRole=previous;}}
 RoleScope(const RoleScope&)=delete;RoleScope&operator=(const RoleScope&)=delete;
};
inline bool SameWitness(const Witness&a,const Witness&b)noexcept{
 if(!a[WPresent]||!b[WPresent])return false;
 for(unsigned i=WArray;i<=WCount;++i)if(a[i]!=b[i])return false;
 return a[WArrayID]==b[WArrayID]&&a[WViewID]==b[WViewID];
}
struct Call {
 RoleRecord* record=nullptr;uint64_t begin=0,arrayBegin=0,viewBegin=0,baseQAStart=0,omittedStart=0;bool ended=false,match=false,hit=false,arraySkip=false,viewSkip=false;
 uint64_t call=0;
 explicit Call(RuntimeLease& lease)noexcept{
  if(!currentRole||!currentFrame)return;auto& x=currentFrame->record->source;
  if(x[SLeasePtr]!=Ptr(&lease)||x[SContext]!=Ptr(lease.ContextIdentity())||x[SSubmit]!=lease.SourceSubmission()){Fail(&x,&currentRole->row);return;}
  record=currentRole;auto&r=record->row;call=++r[RCalls];begin=Now();++r[RClocks];
 }
 ~Call()noexcept{if(record&&!ended)Fail(nullptr,&record->row);}
 void CertBegin()noexcept{if(record){baseQAStart=Now();++record->row[RClocks];}}
 void CertEnd(bool product)noexcept{if(record){auto&r=record->row;const auto end=Now();++r[RClocks];if(!baseQAStart||end<baseQAStart)Fail(nullptr,&r);else r[product?RProductCertNS:RQABaseOnlyNS]+=end-baseQAStart;baseQAStart=0;}}
 void OmittedBegin()noexcept{if(record){omittedStart=Now();++record->row[RClocks];}}
 void OmittedEnd(bool view,bool null=false)noexcept{if(record){auto&r=record->row;const auto end=Now();++r[RClocks];++r[null?(view?RNullViewCalls:RNullArrayCalls):(view?ROmittedViewCalls:ROmittedArrayCalls)];if(!omittedStart||end<omittedStart)Fail(nullptr,&r);else r[null?(view?RNullViewNS:RNullArrayNS):(view?ROmittedViewNS:ROmittedArrayNS)]+=end-omittedStart;omittedStart=0;}}
 void ArrayBegin()noexcept{if(record){arrayBegin=Now();++record->row[RClocks];}}
 void ArrayEnd(bool m,bool skip,bool clear,bool nonempty)noexcept{
  match=m;arraySkip=skip;if(!record)return;auto&r=record->row;const auto t=Now();++r[RClocks];if(!arrayBegin||t<arrayBegin)Fail(nullptr,&r);else {r[RArrayNS]+=t-arrayBegin;if(m)r[RArrayEligibleNS]+=t-arrayBegin;}
  r[RArrayEligible]+=m;
  ++r[skip?RArraySkip:RArrayFull];r[RCertMatch]+=m;r[RCertClear]+=clear;r[RFallbackNonempty]+=nonempty;
 }
 void ViewBegin()noexcept{if(record){viewBegin=Now();++record->row[RClocks];}}
 void ViewEnd(bool h,bool skip,bool evict)noexcept{
  hit=h;viewSkip=skip;if(!record)return;auto&r=record->row;const auto t=Now();++r[RClocks];if(!viewBegin||t<viewBegin)Fail(nullptr,&r);else {r[RViewNS]+=t-viewBegin;if(match&&h)r[RViewEligibleNS]+=t-viewBegin;}
  r[RViewEligible]+=match&&h;
  ++r[h?RViewHit:RViewMiss];++r[skip?RViewSkip:RViewFull];r[REvict]+=evict;
 }
 void End(bool publish)noexcept{
  if(!record||ended)return;ended=true;auto&r=record->row;const auto end=Now();++r[RClocks];if(!begin||end<begin)Fail(nullptr,&r);else r[RFullNS]+=end-begin;++r[RCompleted];r[RCertPublish]+=publish;
 }
 // First actual cert+view hit per current source/role. Store raw scalar only.
 bool WitnessHit(const Identity&key,uint64_t layer,uint64_t mip,uint64_t count,const void*object,const void*backing,id<MTLTexture>array,id<MTLTexture>view,id<MTLSamplerState>sampler,const void*returned)noexcept{
  if(!record||!ended||!match||!hit||record->witness[WPresent])return false;
  const auto& x=currentFrame->record->source;const unsigned role=unsigned(record->row[RRole]);
  auto& w=record->witness;auto& p=State().previous[role];
  w[WPresent]=1;w[WCall]=call;w[WArray]=key.array;w[WView]=Ptr(view);w[WCache]=key.cache;w[WOwner]=key.owner;w[WFirst]=key.first;w[WLayer]=layer;w[WMip]=mip;w[WCount]=count;w[WObject]=Ptr(object);w[WBacking]=Ptr(backing);w[WSampler]=Ptr(sampler);w[WArrayID]=array.gpuResourceID._impl;w[WViewID]=view.gpuResourceID._impl;w[WReturnOwner]=Ptr(returned);w[WDraw]=x[SDraw];w[WSubmit]=x[SSubmit];
  if(SameWitness(w,p)&&p[WDraw]<w[WDraw]&&p[WSubmit]<w[WSubmit]){w[WPriorDraw]=p[WDraw];w[WPriorSubmit]=p[WSubmit];}
  p=w;
  // Actual map, main and positive natural face3 only. No forced replay.
  if(x[SSim]<315||x[SSim]>325||(role==2&&(record->row[RFace]!=3||record->row[RSky]))||State().claimed[role])return false;
  State().claimed[role]=true;return true;
 }
};
CUSSourceImage ResolvePrivateTerrainSquareImage89(RuntimeLease&,const NativeCUSTextureBinding&,
 std::shared_ptr<const WorldTerrainTiles>,id<MTLTexture>,uint32_t,id<MTLSamplerState>,TerrainSquareViewCache&,Certificate&);
} // namespace rendering::metal4::squaremeta89
