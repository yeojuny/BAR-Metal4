/* Private diagnostic only: exact original Terrain fragment table lifetime.
 * Fixed bounded scalar source and actual IBL packet records; no retained owners,
 * provider, encoding, draw, resource or submission changes. */
#pragma once
#include "Rendering/Metal4/Metal4RuntimeNative.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include <algorithm>
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <cerrno>
#include <fcntl.h>
#include <limits.h>
#include <unistd.h>
namespace rendering::metal4::iblretfrag89 {
inline bool Flag(const char* k)noexcept{const char* p=std::getenv(k);return p&&p[0]=='1'&&!p[1];}
inline bool Product()noexcept{static const bool v=Flag("BAR_LOCAL_TERRAIN_IBL_RETIRED_COMMON89");return v;}
inline bool QA()noexcept{static const bool v=Flag("BAR_QA_IBL_RETIRED_FRAGMENT89");return v;}
inline const char* File()noexcept{static const char* p=[]()->const char*{const char* x=std::getenv("BAR_QA_IBL_RETIRED_FRAGMENT89_FILE");return x&&x[0]=='/'&&x[1]?x:nullptr;}();return p;}
inline uint64_t Ptr(const void*x)noexcept{return reinterpret_cast<uintptr_t>(x);}
inline uint64_t Ptr(id x)noexcept{return reinterpret_cast<uintptr_t>((__bridge void*)x);}
inline uint64_t Now()noexcept{const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();return n>0?uint64_t(n):0;}
enum Role:unsigned {GroundDeferred=1,GroundForward=2,IBLFace3=3,ReflectionOther=4,Other=5};
inline constexpr unsigned UnknownTag=255;
static_assert(sizeof(uint64_t)==8&&std::endian::native==std::endian::little);
enum SField : size_t {SOrdinal,SDraw,SSim,SJob,SRequest,SSubmit,SContext,SLeaseTrace,SLeasePtr,SDevice,SSource,SGeneration,SStage,SRole,SFace,SDeferred,SEligible,SProduct,STransport,SArena,SSourceRows,SExpectedRows,SPreparedRows,SCompactRows,SFragments,SGrouped,SGroupExists,SExact,SOmitted,SReused,SFresh,SDirect,SPriorRoleMismatch,SClearB,SClearT,SClearS,SSetT,SSetS,SUniformWrites,SFragmentNs,SBeginNs,SEndNs,SActualIssued,SFirstIssueNs,SLastIssueNs,SRetiredRows,SRetireNs,SFailed,SPreparedPtr,SPreparedImpl,STargetPtr,SWidth,SHeight,SLogicalW,SLogicalH,SSamples,SColor,SDepth,SStencil,SCombined,SExpectedIssue,SImageCalls,SC6Hits,SC6Misses,SAbiUsed,SAbiHash,SAbi0Count,SAbi0Active,SAbi0Rows,SAbi1Count,SAbi1Active,SAbi1Rows,SAbi2Count,SAbi2Active,SAbi2Rows,SAbi3Count,SAbi3Active,SAbi3Rows,SAbi4Count,SAbi4Active,SAbi4Rows,SAbi5Count,SAbi5Active,SAbi5Rows,SAbi6Count,SAbi6Active,SAbi6Rows,SAbi7Count,SAbi7Active,SAbi7Rows,SWords};
enum PField : size_t {POrdinal,PSourceOrdinal,PSeq,PRole,PTag,PCount,PActive,PUniformAddress,PTable,PToken,PBeginNs,PTakeNs,PMutateNs,PEndNs,PReused,PFresh,PDirect,PGrouped,PGroupExists,PPriorSealed,PPriorIssued,PPriorCompleted,PPriorTag,PPriorCommon,PPriorActive,PCurrentCommon,PCurrentActive,PMatch,PExact,PPairCached,PWeakLive,PPhysical,PPriorSourceOrdinal,PPriorPacketOrdinal,PPriorSeq,PPriorRole,PPriorTable,PPriorToken,PPriorIssueNs,PPriorRetireNs,PClearB,PClearT,PClearS,PSetT,PSetS,PUniformWrites,POmitted,PActualIssued,PIssueNs,PActualComplete,PRetireNs,PFailed,PWords};
enum HField : size_t {HMagic,HVersion,HHeaderWords,HSourceWords,HPacketWords,HSourceCapacity,HPacketCapacity,HSourceStored,HPacketStored,HSourceCount,HPacketCount,HDropped,HFailed,HClosed,HCloseNs,HCloseDraw,HCloseSim,HCloseJob,HCloseRequest,HCloseSubmit,HCloseContext,HCloseLeaseTrace,HCloseLeasePtr,HCloseDevice,HCloseSource,HCloseGeneration,HCloseStage,HWords};
enum FField : size_t {FEndMagic,FVersion,FSourceStored,FPacketStored,FSourceCount,FPacketCount,FDropped,FFailed,FClosed,FWords};
static_assert(SWords==90&&PWords==52&&HWords==27&&FWords==9);
inline constexpr uint64_t Magic=UINT64_C(0x00393846524c4249),EndMagic=UINT64_C(0x39444e45524c4249),Version=1;
inline constexpr size_t SourceCapacity=1024,PacketCapacity=8192;
using SourceRow=std::array<uint64_t,SWords>;using PacketRow=std::array<uint64_t,PWords>;
struct Key {uint64_t draw=0,sim=0,job=0,request=0,submit=0,context=0,leaseTrace=0,leasePtr=0,device=0,source=0,generation=0,stage=0;};
inline bool Valid(const Key& x)noexcept{return x.draw&&x.job&&x.request&&x.submit&&x.context&&x.leasePtr&&x.device&&x.source&&x.generation;}
struct Stamp {uint64_t source=0,packet=0,seq=0,role=0,table=0,token=0;};
struct Stream {
 std::atomic<unsigned> sources{0},packets{0},dropped{0},failed{0};
 std::atomic<bool> closed{false};Key close{};uint64_t closeNS=0;
 std::array<SourceRow,SourceCapacity> sourceRows{};std::array<PacketRow,PacketCapacity> packetRows{};
};
inline Stream& State()noexcept{static Stream s;return s;}
inline SourceRow* Source(uint64_t i)noexcept{return i&&i<=SourceCapacity?&State().sourceRows[i-1]:nullptr;}
inline PacketRow* Packet(uint64_t i)noexcept{return i&&i<=PacketCapacity?&State().packetRows[i-1]:nullptr;}
template<size_t N>inline bool Write(int fd,const std::array<uint64_t,N>& a)noexcept{
 const auto* p=reinterpret_cast<const unsigned char*>(a.data());size_t left=N*sizeof(uint64_t);
 while(left){const auto n=::write(fd,p,left);if(n<0&&errno==EINTR)continue;if(n<=0||size_t(n)>left)return false;p+=n;left-=size_t(n);}return true;
}
// A successful normal exit publishes only after real close and all writes.
// Preserve partial evidence on any failure; no write on an active frame.
inline void AtExit()noexcept{
 auto&s=State();const auto file=File();if(!s.closed.load()||!Valid(s.close)||!file)return;
 const auto sc=s.sources.load(),pc=s.packets.load();const auto sr=std::min<size_t>(sc,SourceCapacity),pr=std::min<size_t>(pc,PacketCapacity);
 const auto drops=s.dropped.load(),fails=s.failed.load();std::array<char,PATH_MAX> partial{};constexpr char suffix[]=".partial";
 const size_t n=strnlen(file,partial.size());if(n>partial.size()-sizeof(suffix))return;std::memcpy(partial.data(),file,n);std::memcpy(partial.data()+n,suffix,sizeof(suffix));
 const int fd=::open(partial.data(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0600);if(fd<0)return;
 const auto& c=s.close;
 const std::array<uint64_t,HWords> h{Magic,Version,HWords,SWords,PWords,SourceCapacity,PacketCapacity,sr,pr,sc,pc,drops,fails,1,s.closeNS,c.draw,c.sim,c.job,c.request,c.submit,c.context,c.leaseTrace,c.leasePtr,c.device,c.source,c.generation,c.stage};
 bool ok=Write(fd,h);for(size_t i=0;ok&&i<sr;++i)ok=Write(fd,s.sourceRows[i]);for(size_t i=0;ok&&i<pr;++i)ok=Write(fd,s.packetRows[i]);
 if(ok)ok=Write(fd,std::array<uint64_t,FWords>{EndMagic,Version,sr,pr,sc,pc,drops,fails,1});
 const int res=::close(fd);if(ok&&res==0)(void)::link(partial.data(),file);
}
inline bool Register()noexcept{(void)State();static const bool ok=std::atexit(AtExit)==0;return ok;}
inline void Fail(SourceRow* source=nullptr,PacketRow* packet=nullptr)noexcept{if(source)++(*source)[SFailed];if(packet)++(*packet)[PFailed];State().failed.fetch_add(1);}
struct Scope {
 uint64_t ordinal=0;SourceRow* row=nullptr;bool finished=false;
 explicit Scope(RuntimeLease& lease,uint64_t draw,uint64_t generation,unsigned stage,const void* source)noexcept{
  if(!QA())return;const auto begin=Now();const auto t=CaptureNativeCPUPhaseContext().job;
  if(t.simulation<295||t.simulation>333)return;
  const Key x{t.draw,uint64_t(t.simulation),t.job,t.request,lease.SourceSubmission(),Ptr(lease.ContextIdentity()),t.lease,Ptr(&lease),Ptr(lease.Device()),Ptr(source),generation,stage};
  if(!Register()||!Valid(x)||x.draw!=draw){Fail();return;}
  auto& s=State();
  if(x.sim>=326){if(!s.closed.exchange(true)){s.close=x;s.closeNS=Now();}return;}
  ordinal=s.sources.fetch_add(1)+1;row=Source(ordinal);if(!row||s.closed.load()){s.dropped.fetch_add(1);ordinal=0;row=nullptr;return;}
  auto&r=*row;r[SOrdinal]=ordinal;r[SDraw]=x.draw;r[SSim]=x.sim;r[SJob]=x.job;r[SRequest]=x.request;r[SSubmit]=x.submit;r[SContext]=x.context;r[SLeaseTrace]=x.leaseTrace;r[SLeasePtr]=x.leasePtr;r[SDevice]=x.device;r[SSource]=x.source;r[SGeneration]=x.generation;r[SStage]=x.stage;r[SProduct]=Product();r[SBeginNs]=begin;r[SFace]=UINT64_MAX;
 }
 Scope(const Scope&)=delete;Scope& operator=(const Scope&)=delete;
 ~Scope()noexcept{if(row&&!finished)Fail(row);}
 void Shape(unsigned role,bool deferred,bool eligible,bool transport,bool arena,uint64_t face,size_t sourceRows,size_t expectedRows,
  uint64_t prepared,uint64_t impl,uint64_t target,unsigned w,unsigned h,unsigned lw,unsigned lh,unsigned samples,uint64_t color,uint64_t depth,uint64_t stencil,uint64_t combined)noexcept{
  if(!row)return;auto&r=*row;r[SRole]=role;r[SDeferred]=deferred;r[SEligible]=eligible;r[STransport]=transport;r[SArena]=arena;r[SFace]=face;r[SSourceRows]=sourceRows;r[SExpectedRows]=expectedRows;
  r[SPreparedPtr]=prepared;r[SPreparedImpl]=impl;r[STargetPtr]=target;r[SWidth]=w;r[SHeight]=h;r[SLogicalW]=lw;r[SLogicalH]=lh;r[SSamples]=samples;r[SColor]=color;r[SDepth]=depth;r[SStencil]=stencil;r[SCombined]=combined;r[SAbiHash]=UINT64_C(14695981039346656037);
 }
 void ExpectedIssue(bool yes)noexcept{if(row)(*row)[SExpectedIssue]+=yes;}
 void Image()noexcept{if(row)++(*row)[SImageCalls];}
 void C6(bool hit)noexcept{if(row)++(*row)[hit?SC6Hits:SC6Misses];}
 void Compact(bool compact)noexcept{if(row)(*row)[SCompactRows]+=compact;}
 void Finish(size_t prepared)noexcept{
  if(!row)return;auto&r=*row;r[SPreparedRows]=prepared;r[SEndNs]=Now();finished=true;
  if(!r[SRole]||r[SExpectedRows]!=prepared||r[SFragments]!=prepared||r[SUniformWrites]!=prepared||
   r[SReused]+r[SFresh]+r[SDirect]!=prepared||r[SCompactRows]>prepared||r[SExpectedIssue]>prepared||r[SC6Hits]+r[SC6Misses]>r[SImageCalls]||r[SEndNs]<r[SBeginNs]||r[SFragmentNs]>r[SEndNs]-r[SBeginNs])Fail(row);
 }
};
struct Tap {
 SourceRow* source=nullptr;PacketRow r{};uint64_t ordinal=0,expectedClearT=0,expectedClearS=0,expectedSetT=0,expectedSetS=0;bool done=false;
 Tap(Scope* scope,uint64_t seq,unsigned tag,unsigned count,uint32_t active)noexcept:source(scope?scope->row:nullptr){
  if(!source)return;r[PSourceOrdinal]=scope->ordinal;r[PSeq]=seq;r[PRole]=(*source)[SRole];r[PTag]=tag;r[PCount]=count;r[PActive]=active;r[PCurrentActive]=active;r[PPriorTag]=UnknownTag;r[PBeginNs]=Now();
  if(r[PRole]==IBLFace3){ordinal=State().packets.fetch_add(1)+1;if(!Packet(ordinal)){State().dropped.fetch_add(1);ordinal=0;}}
  r[POrdinal]=ordinal;
 }
 Tap(const Tap&)=delete;Tap&operator=(const Tap&)=delete;
 ~Tap()noexcept{if(source&&!done)Fail(source);}
 explicit operator bool()const noexcept{return source!=nullptr;}
 void Taken(uint64_t token,uint64_t table,bool reused,bool sealed,bool issued,bool completed,unsigned priorTag,uint32_t priorCommon,uint32_t priorActive,const Stamp& prev,uint64_t priorIssue,uint64_t priorRetire)noexcept{
  if(!source)return;r[PToken]=token;r[PTable]=table;r[PReused]=reused;r[PFresh]=!reused;r[PTakeNs]=Now();r[PPriorSealed]=sealed;r[PPriorIssued]=issued;r[PPriorCompleted]=completed;r[PPriorTag]=priorTag;r[PPriorCommon]=priorCommon;r[PPriorActive]=priorActive;
  r[PPriorSourceOrdinal]=prev.source;r[PPriorPacketOrdinal]=prev.packet;r[PPriorSeq]=prev.seq;r[PPriorRole]=prev.role;r[PPriorTable]=prev.table;r[PPriorToken]=prev.token;r[PPriorIssueNs]=priorIssue;r[PPriorRetireNs]=priorRetire;
 }
 void Group(bool exists,uint32_t common,uint32_t active,bool match,bool exact,bool pair,uint32_t weak,uint32_t physical,uint32_t clearT,uint32_t clearS,uint32_t setT,uint32_t setS)noexcept{
  if(!source)return;r[PGrouped]=1;r[PGroupExists]=exists;r[PCurrentCommon]=common;r[PCurrentActive]=active;r[PMatch]=match;r[PExact]=exact;r[PPairCached]=pair;r[PWeakLive]=weak;r[PPhysical]=physical;expectedClearT=clearT;expectedClearS=clearS;expectedSetT=setT;expectedSetS=setS;
 }
 void Mutate()noexcept{if(source)r[PMutateNs]=Now();}
 void ClearB(unsigned i)noexcept{if(source){if(i<64)r[PClearB]|=uint64_t(1)<<i;else Fail(source,&r);}}
 void ClearT(unsigned i)noexcept{if(source){if(i<64)r[PClearT]|=uint64_t(1)<<i;else Fail(source,&r);}}
 void ClearS(unsigned i)noexcept{if(source){if(i<64)r[PClearS]|=uint64_t(1)<<i;else Fail(source,&r);}}
 void SetT(unsigned i)noexcept{if(source){if(i<64)r[PSetT]|=uint64_t(1)<<i;else Fail(source,&r);}}
 void SetS(unsigned i)noexcept{if(source){if(i<64)r[PSetS]|=uint64_t(1)<<i;else Fail(source,&r);}}
 void Uniform(uint64_t address)noexcept{if(source){++r[PUniformWrites];r[PUniformAddress]=address;}}
 Stamp Current()const noexcept{return source?Stamp{r[PSourceOrdinal],ordinal,r[PSeq],r[PRole],r[PTable],r[PToken]}:Stamp{};}
 void Finish(uint64_t table)noexcept{
  if(!source)return;done=true;r[PEndNs]=Now();if(!r[PTable]){r[PTable]=table;r[PDirect]=1;r[PMutateNs]=r[PBeginNs];}
  if(table!=r[PTable]||!table||!r[PSeq]||r[PCount]>16||r[PUniformWrites]!=1||!r[PUniformAddress]||r[PReused]+r[PFresh]+r[PDirect]!=1||
   !r[PBeginNs]||r[PEndNs]<r[PBeginNs]||r[PMutateNs]<r[PBeginNs]||r[PMutateNs]>r[PEndNs]||(!r[PDirect]&&(!r[PToken]||r[PTakeNs]<r[PBeginNs]||r[PTakeNs]>r[PMutateNs])))Fail(source,&r);
  const uint64_t count=r[PCount];const uint64_t all=count<=16?(uint64_t(1)<<count)-1:0,clearTextures=count<=16?(uint64_t(1)<<(count*2))-1:0;
  const bool omitted=r[PExact]&&r[PReused]&&(r[PClearT]!=clearTextures||r[PClearS]!=all||r[PSetT]!=r[PCurrentActive]||r[PSetS]!=all);
  r[POmitted]=omitted;
  // In grouped branch the exact already evaluated original Plan supplies
  // expected masks. Stock uses original full reset iff reused and full active
  // setters. The actual call masks, not a predicted-only census, must agree.
  if(!r[PGrouped]){expectedClearT=r[PReused]?clearTextures:0;expectedClearS=r[PReused]?all:0;expectedSetT=r[PActive];expectedSetS=all;}
  if(r[PClearB]!=uint64_t(bool(r[PReused]))||r[PClearT]!=expectedClearT||r[PClearS]!=expectedClearS||r[PSetT]!=expectedSetT||r[PSetS]!=expectedSetS||
    (r[PExact]&&(!omitted||!r[PGrouped]||!r[PGroupExists]||!r[PMatch]||!r[PPriorSealed]||!r[PPriorIssued]||!r[PPriorCompleted]||
     r[PPriorTag]!=r[PTag]||(r[PTag]!=0&&r[PTag]!=3))))Fail(source,&r);
  auto&s=*source;++s[SFragments];s[SGrouped]+=r[PGrouped];s[SGroupExists]+=r[PGroupExists];s[SExact]+=r[PExact];s[SOmitted]+=omitted;s[SReused]+=r[PReused];s[SFresh]+=r[PFresh];s[SDirect]+=r[PDirect];
  s[SPriorRoleMismatch]+=r[PGroupExists]&&r[PPriorTag]!=UnknownTag&&r[PPriorTag]!=r[PTag];
  s[SClearB]+=std::popcount(r[PClearB]);s[SClearT]+=std::popcount(r[PClearT]);s[SClearS]+=std::popcount(r[PClearS]);s[SSetT]+=std::popcount(r[PSetT]);s[SSetS]+=std::popcount(r[PSetS]);s[SUniformWrites]+=r[PUniformWrites];
  if(r[PEndNs]>=r[PBeginNs])s[SFragmentNs]+=r[PEndNs]-r[PBeginNs];
  // Exact bounded categorical shape census in first actual ABI occurrence order.
  // Ordered scalar hash supplemental only; never a replacement for actual masks.
  s[SAbiHash]=(s[SAbiHash]^r[PCount])*UINT64_C(1099511628211);s[SAbiHash]=(s[SAbiHash]^r[PActive])*UINT64_C(1099511628211);
  size_t i=0;const auto used=s[SAbiUsed];for(;i<used&&i<8;++i){const size_t b=SAbi0Count+3*i;if(s[b]==r[PCount]&&s[b+1]==r[PActive]){++s[b+2];break;}}
  if(i==used){if(used>=8)Fail(source,&r);else{const size_t b=SAbi0Count+3*i;s[b]=r[PCount];s[b+1]=r[PActive];s[b+2]=1;++s[SAbiUsed];}}
  if(auto*p=Packet(ordinal))*p=r;
 }
};
inline uint64_t Issue(uint64_t source,uint64_t packet,uint64_t seq)noexcept{
 auto*s=Source(source);if(!s)return 0;auto*p=Packet(packet);const auto now=Now();
 if(!(*s)[SEndNs]||now<(*s)[SEndNs]||(*s)[SActualIssued]>=(*s)[SPreparedRows]||(packet&&(!p||(*p)[PSourceOrdinal]!=source||(*p)[PSeq]!=seq||(*p)[PActualIssued]))) {Fail(s,p);return 0;}
 if(!(*s)[SActualIssued])(*s)[SFirstIssueNs]=now;(*s)[SLastIssueNs]=now;++(*s)[SActualIssued];if(p){(*p)[PActualIssued]=1;(*p)[PIssueNs]=now;}return now;
}
inline uint64_t Retire(uint64_t source,uint64_t packet,uint64_t seq)noexcept{
 auto*s=Source(source);if(!s)return 0;auto*p=Packet(packet);const auto now=Now();
 if(!(*s)[SEndNs]||now<(*s)[SEndNs]||(*s)[SRetiredRows]>=(*s)[SPreparedRows]||(packet&&(!p||(*p)[PSourceOrdinal]!=source||(*p)[PSeq]!=seq||(*p)[PRetireNs]||((*p)[PIssueNs]&&(*p)[PIssueNs]>now)))){Fail(s,p);return 0;}
 ++(*s)[SRetiredRows];if(p){(*p)[PActualComplete]=(*p)[PActualIssued];(*p)[PRetireNs]=now;}return now;
}
inline void FinishRetire(uint64_t source,size_t actualIssued)noexcept{
 auto*s=Source(source);if(!s)return;(*s)[SRetireNs]=Now();if((*s)[SActualIssued]!=actualIssued||(*s)[SActualIssued]!=(*s)[SExpectedIssue]||(*s)[SRetiredRows]!=(*s)[SPreparedRows]||(*s)[SRetireNs]<(*s)[SLastIssueNs])Fail(s);
}
} // namespace rendering::metal4::iblretfrag89
