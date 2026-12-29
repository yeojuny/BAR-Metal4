/* Private one-owner immutable SSAO tile storage and optional scalar witness.
 * No producer callbacks, existing draw ordering, shader, quality, or retirement
 * policy changes. Diagnostic digests/memcmp run on one late actual source only. */
#pragma once
#include "SSAOImmutableTilesCore89.h"
#include "Rendering/Metal4/Metal4RuntimeNative.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "Rendering/Backend/NativeSSAOData.h"
#include <CommonCrypto/CommonDigest.h>
#include <algorithm>
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <cerrno>
#include <fcntl.h>
#include <limits.h>
#include <unistd.h>
namespace rendering::metal4::ssaotile89 {
inline bool Flag(const char*k)noexcept{const char*v=std::getenv(k);return v&&v[0]=='1'&&!v[1];}
inline bool Product()noexcept{static const bool v=Flag("BAR_LOCAL_SSAO_IMMUTABLE_TILE_STORAGE89");return v;}
inline bool QA()noexcept{static const bool v=Flag("BAR_QA_SSAO_IMMUTABLE_TILE_STORAGE89");return v;}
inline const char* File()noexcept{static const char*v=[]()->const char*{const char*p=std::getenv("BAR_QA_SSAO_IMMUTABLE_TILE_STORAGE89_FILE");return p&&p[0]=='/'&&p[1]?p:nullptr;}();return v;}
inline uint64_t Ptr(const void*x)noexcept{return reinterpret_cast<uintptr_t>(x);}
inline uint64_t Ptr(id x)noexcept{return reinterpret_cast<uintptr_t>((__bridge void*)x);}
inline uint64_t Now()noexcept{const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();return n>0?uint64_t(n):0;}
struct Cache {
 Certificate cert;__strong id<MTLBuffer> indices=nil,instances=nil;
 void Clear()noexcept{cert.Clear();indices=nil;instances=nil;}
};
inline Key MakeKey(RuntimeLease&l,const std::shared_ptr<const NativeSSAOTileGeometry>&owner,uint64_t draw,uint64_t submit)noexcept{
 static_assert(sizeof(owner->indices)==IndexBytes&&sizeof(owner->instances.front())==InstanceStride);
 const size_t n=owner->instances.size();
 return {Ptr(owner.get()),Ptr(owner->indices.data()),Ptr(owner->instances.data()),Ptr(l.Device()),Ptr(l.ContextIdentity()),n,sizeof(owner->indices),
  n<=std::numeric_limits<size_t>::max()/InstanceStride?n*InstanceStride:0,draw,submit};
}
inline bool BufferShape(id<MTLBuffer> buf,id<MTLDevice> device,size_t n,bool exact)noexcept{
 return buf&&buf.device==device&&buf.storageMode==MTLStorageModeShared&&buf.contents&&buf.gpuAddress&&n&&
  (exact?buf.length==n:buf.length>=n);
}
// Only the original positive indexed operation can use dedicated immutable storage.
// Both allocations are created from exact original bytes or stock remains in charge;
// no buffer is ever written again. Every invocation registers both actual buffers.
struct Pair {__strong id<MTLBuffer> indices=nil,instances=nil;Decision decision=Decision::NotIndexed;unsigned registrations=0,allocationAttempts=0;size_t createdBytes=0;};
inline Pair Use(Cache&cache,RuntimeLease&l,const std::shared_ptr<const NativeSSAOTileGeometry>&owner,const Key&key,size_t maximum) {
 Pair p;const auto decision=cache.cert.Inspect(owner,key,maximum);p.decision=decision;
 if(decision==Decision::Context||decision==Decision::Rewind)cache.Clear();
 if(decision==Decision::Hit){
  if(!BufferShape(cache.indices,l.Device(),key.indexBytes,true)||!BufferShape(cache.instances,l.Device(),key.instanceBytes,true)||cache.indices==cache.instances){
   cache.Clear();p.decision=Decision::Buffer;return p;
  }
  p.indices=cache.indices;p.instances=cache.instances;
 }else if(decision==Decision::Fresh){
  cache.Clear();++p.allocationAttempts;p.indices=[l.Device() newBufferWithBytes:owner->indices.data() length:key.indexBytes options:MTLResourceStorageModeShared];
  if(p.indices){p.createdBytes=key.indexBytes;++p.allocationAttempts;p.instances=[l.Device() newBufferWithBytes:owner->instances.data() length:key.instanceBytes options:MTLResourceStorageModeShared];if(p.instances)p.createdBytes+=key.instanceBytes;}
  if(!BufferShape(p.indices,l.Device(),key.indexBytes,true)||!BufferShape(p.instances,l.Device(),key.instanceBytes,true)||p.indices==p.instances){
   p.indices=nil;p.instances=nil;p.decision=Decision::Allocation;return p;
  }
 }else return p;
 l.AddAllocation(p.indices);++p.registrations;l.AddAllocation(p.instances);++p.registrations;
 cache.indices=p.indices;cache.instances=p.instances;cache.cert.Commit(owner,key);
 return p;
}
enum Route:unsigned {None=0,StockBase=1,DedicatedFresh=2,DedicatedHit=3,StockFallback=4};
enum IssueMode:unsigned {NormalIndexed=1,BorrowedIndexed=2,NormalPlain=3,BorrowedPlain=4,Noop=5,AttachmentClear=6};
enum SField:size_t {SOrdinal,SDraw,SSim,SJob,SRequest,SSubmit,SContext,SLeaseTrace,SLeasePtr,SDevice,SSource,SSourceDraw,SPublication,SPrepared,SLogicalW,SLogicalH,STarget,SWidth,SHeight,SSamples,SColor,SDepth,SStencil,SOriginalRows,SProduct,SBeginNs,SEndNs,SPreparedRows,SOperations,SCompleteRows,SRetireNs,SFailed,SWords};
enum RField:size_t {ROrdinal,RSourceOrdinal,RIndex,RSeq,RProgram,ROutput,RPrevious,RNoop,RClear,RLoadClear,RTileDeclared,RTilePrepared,RExpectedIndexed,ROwner,RIndexData,RInstanceData,RInstanceCount,RIndexBytes,RInstanceBytes,RMaximum,RHistoryDecision,RPrevRow,RPrevSource,RDistinctRow,RDistinctSource,RRoute,RDecision,RIndexBuffer,RInstanceBuffer,RIndexAddress,RInstanceAddress,RIndexLength,RInstanceLength,RArgument,RBindNs,RBindIndex,RUploadBeginNs,RUploadEndNs,RInitialBytes,RRegistrations,RTarget,RWidth,RHeight,RSamples,RColor,RDepth,RStencil,RPipeline,RBeginNs,REndNs,RIssueMode,RIssueNs,RIssueIndexBuffer,RIssueIndexAddress,RIssueIndexLength,RIssueIndexCount,RIssueInstanceCount,RActualComplete,RRetireNs,RProofClaim,RProofPre,RProofPost,RProofBytes,RSourceIndexSHA0,RSourceIndexSHA1,RSourceIndexSHA2,RSourceIndexSHA3,RSourceInstanceSHA0,RSourceInstanceSHA1,RSourceInstanceSHA2,RSourceInstanceSHA3,RPreIndexSHA0,RPreIndexSHA1,RPreIndexSHA2,RPreIndexSHA3,RPreInstanceSHA0,RPreInstanceSHA1,RPreInstanceSHA2,RPreInstanceSHA3,RPostIndexSHA0,RPostIndexSHA1,RPostIndexSHA2,RPostIndexSHA3,RPostInstanceSHA0,RPostInstanceSHA1,RPostInstanceSHA2,RPostInstanceSHA3,RFailed,RAllocationAttempts,RDedicatedCreatedBytes,RProofPreNs,RProofPostNs,RWords};
enum HField:size_t {HMagic,HVersion,HHeaderWords,HSourceWords,HRowWords,HSourceCapacity,HRowCapacity,HSourceStored,HRowStored,HSourceCount,HRowCount,HDropped,HFailed,HClosed,HCloseNs,HCloseDraw,HCloseSim,HCloseJob,HCloseRequest,HCloseSubmit,HCloseContext,HCloseLeaseTrace,HCloseLeasePtr,HCloseDevice,HCloseSource,HCloseSourceDraw,HClaimed,HWords};
enum FField:size_t {FEndMagic,FVersion,FSourceStored,FRowStored,FSourceCount,FRowCount,FDropped,FFailed,FClosed,FClaimed,FWords};
static_assert(std::endian::native==std::endian::little&&sizeof(uint64_t)==8&&SWords==32&&RWords==92&&HWords==27&&FWords==10);
inline constexpr uint64_t Magic=UINT64_C(0x003938544f415353),EndMagic=UINT64_C(0x39444e454f415353),Version=1;
inline constexpr size_t SourceCapacity=1024,RowCapacity=8192;
using SourceRow=std::array<uint64_t,SWords>;using DrawRow=std::array<uint64_t,RWords>;
struct TraceKey{uint64_t draw=0,sim=0,job=0,request=0,submit=0,context=0,leaseTrace=0,leasePtr=0,device=0,source=0,sourceDraw=0;};
inline bool Valid(const TraceKey&x)noexcept{return x.draw&&x.job&&x.request&&x.submit&&x.context&&x.leasePtr&&x.device&&x.source&&x.sourceDraw==x.draw;}
struct Stream {
 std::atomic<unsigned> sources{0},rows{0},dropped{0},failed{0};
 std::atomic<bool> closed{false},claimed{false};TraceKey close{};uint64_t closeNS=0;
 std::array<SourceRow,SourceCapacity> sourceRows{};std::array<DrawRow,RowCapacity> drawRows{};
};
inline Stream& State()noexcept{static Stream s;return s;}
inline SourceRow* Source(uint64_t i)noexcept{return i&&i<=SourceCapacity?&State().sourceRows[i-1]:nullptr;}
inline DrawRow* Row(uint64_t i)noexcept{return i&&i<=RowCapacity?&State().drawRows[i-1]:nullptr;}
template<size_t N>inline bool Write(int fd,const std::array<uint64_t,N>&a)noexcept{
 const auto*p=reinterpret_cast<const unsigned char*>(a.data());size_t left=N*sizeof(uint64_t);
 while(left){const auto n=::write(fd,p,left);if(n<0&&errno==EINTR)continue;if(n<=0||size_t(n)>left)return false;p+=n;left-=size_t(n);}return true;
}
inline void AtExit()noexcept{
 auto&s=State();const auto file=File();if(!s.closed.load()||!Valid(s.close)||!file)return;
 const auto sc=s.sources.load(),rc=s.rows.load();const auto sr=std::min<size_t>(sc,SourceCapacity),rr=std::min<size_t>(rc,RowCapacity);
 const auto drops=s.dropped.load(),fails=s.failed.load();const auto claim=s.claimed.load();std::array<char,PATH_MAX> partial{};constexpr char suffix[]=".partial";
 const size_t n=strnlen(file,partial.size());if(n>partial.size()-sizeof(suffix))return;std::memcpy(partial.data(),file,n);std::memcpy(partial.data()+n,suffix,sizeof(suffix));
 const int fd=::open(partial.data(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0600);if(fd<0)return;const auto&c=s.close;
 bool ok=Write(fd,std::array<uint64_t,HWords>{Magic,Version,HWords,SWords,RWords,SourceCapacity,RowCapacity,sr,rr,sc,rc,drops,fails,1,s.closeNS,c.draw,c.sim,c.job,c.request,c.submit,c.context,c.leaseTrace,c.leasePtr,c.device,c.source,c.sourceDraw,claim});
 for(size_t i=0;ok&&i<sr;++i)ok=Write(fd,s.sourceRows[i]);for(size_t i=0;ok&&i<rr;++i)ok=Write(fd,s.drawRows[i]);
 if(ok)ok=Write(fd,std::array<uint64_t,FWords>{EndMagic,Version,sr,rr,sc,rc,drops,fails,1,claim});
 const int res=::close(fd);if(ok&&res==0)(void)::link(partial.data(),file);
}
inline bool Register()noexcept{(void)State();static const bool ok=std::atexit(AtExit)==0;return ok;}
inline void Fail(SourceRow*s=nullptr,DrawRow*r=nullptr)noexcept{if(s)++(*s)[SFailed];if(r)++(*r)[RFailed];State().failed.fetch_add(1);}
struct Scope {
 uint64_t ordinal=0;SourceRow* row=nullptr;bool complete=false;
 Scope(RuntimeLease&l,const NativeSSAOFrame&frame,uint64_t submit,uint32_t lw,uint32_t lh,id<MTLTexture>color,id<MTLTexture>depth,id<MTLTexture>stencil)noexcept{
  const auto begin=Now();const auto t=CaptureNativeCPUPhaseContext().job;if(t.simulation<295||t.simulation>333)return;
  const TraceKey x{t.draw,uint64_t(t.simulation),t.job,t.request,submit,Ptr(l.ContextIdentity()),t.lease,Ptr(&l),Ptr(l.Device()),Ptr(&frame),frame.sourceDrawFrame};
  if(!Register()||!Valid(x)||submit!=l.SourceSubmission()){Fail();return;}auto&s=State();
  if(x.sim>=326){if(!s.closed.exchange(true)){s.close=x;s.closeNS=Now();}return;}
  ordinal=s.sources.fetch_add(1)+1;row=Source(ordinal);if(!row||s.closed.load()){s.dropped.fetch_add(1);ordinal=0;row=nullptr;return;}
  auto&r=*row;r[SOrdinal]=ordinal;r[SDraw]=x.draw;r[SSim]=x.sim;r[SJob]=x.job;r[SRequest]=x.request;r[SSubmit]=x.submit;r[SContext]=x.context;r[SLeaseTrace]=x.leaseTrace;r[SLeasePtr]=x.leasePtr;r[SDevice]=x.device;r[SSource]=x.source;r[SSourceDraw]=x.sourceDraw;
  r[SPublication]=Ptr(frame.publication.get());r[SLogicalW]=lw;r[SLogicalH]=lh;r[STarget]=Ptr(color);r[SWidth]=color.width;r[SHeight]=color.height;r[SSamples]=color.sampleCount;r[SColor]=color.pixelFormat;r[SDepth]=depth?depth.pixelFormat:0;r[SStencil]=stencil?stencil.pixelFormat:0;r[SOriginalRows]=frame.draws.size();r[SProduct]=Product();r[SBeginNs]=begin;
 }
 ~Scope()noexcept{if(row&&!complete)Fail(row);}
 Scope(const Scope&)=delete;Scope&operator=(const Scope&)=delete;
 void Finish(uint64_t prepared,size_t count)noexcept{
  if(!row)return;auto&r=*row;r[SPrepared]=prepared;r[SPreparedRows]=count;r[SEndNs]=Now();complete=true;
  if(!prepared||count!=r[SOriginalRows]||!r[SPublication]||!r[STarget]||!r[SLogicalW]||!r[SLogicalH]||!r[SWidth]||!r[SHeight]||!r[SSamples]||r[SEndNs]<r[SBeginNs])Fail(row);
 }
};
inline uint64_t BeginRow(Scope*scope,size_t index,const NativeSSAODraw&draw)noexcept{
 if(!scope||!scope->row)return 0;const auto i=State().rows.fetch_add(1)+1;auto*r=Row(i);if(!r){State().dropped.fetch_add(1);return 0;}
 (*r)[ROrdinal]=i;(*r)[RSourceOrdinal]=scope->ordinal;(*r)[RIndex]=index;(*r)[RSeq]=draw.sequence;(*r)[RProgram]=unsigned(draw.program);
 (*r)[ROutput]=bool(draw.output);(*r)[RPrevious]=bool(draw.previous);(*r)[RTileDeclared]=bool(draw.tiles);(*r)[RBeginNs]=Now();return i;
}
struct History{
 Certificate cert;uint64_t latest=0,distinct=0;
 void Clear()noexcept{cert.Clear();latest=distinct=0;}
 void Observe(uint64_t id,const std::shared_ptr<const NativeSSAOTileGeometry>&owner,const Key&key,size_t maximum,bool expected)noexcept{
  auto*r=Row(id);if(!r)return;const auto d=expected?cert.Inspect(owner,key,maximum):Decision::NotIndexed;(*r)[RHistoryDecision]=unsigned(d);
  if(d==Decision::Context||d==Decision::Rewind){Clear();return;}
  if(d!=Decision::Hit)return;const auto*p=Row(latest);if(!p){Fail(Source((*r)[RSourceOrdinal]),r);return;}
  (*r)[RPrevRow]=latest;(*r)[RPrevSource]=(*p)[RSourceOrdinal];
  const auto cross=(*p)[RSourceOrdinal]!=(*r)[RSourceOrdinal]?latest:distinct;const auto*q=Row(cross);
  if(q&&(*q)[RSourceOrdinal]!=(*r)[RSourceOrdinal]){(*r)[RDistinctRow]=cross;(*r)[RDistinctSource]=(*q)[RSourceOrdinal];}
 }
 void Commit(uint64_t id,const std::shared_ptr<const NativeSSAOTileGeometry>&owner,const Key&key)noexcept{
  auto*r=Row(id);if(!r)return;const auto d=Decision((*r)[RHistoryDecision]);
  if(d!=Decision::Fresh&&d!=Decision::Hit)return;
  if(d==Decision::Fresh)distinct=0;else distinct=(*r)[RDistinctRow];
  cert.Commit(owner,key);latest=id;
 }
};
inline void TileClock(uint64_t id)noexcept{if(auto*r=Row(id))(*r)[RUploadBeginNs]=Now();}
inline void TileBegin(uint64_t id,const Key&k,size_t maximum)noexcept{
 if(auto*r=Row(id)){(*r)[ROwner]=k.owner;(*r)[RIndexData]=k.indexData;(*r)[RInstanceData]=k.instanceData;(*r)[RInstanceCount]=k.count;(*r)[RIndexBytes]=k.indexBytes;(*r)[RInstanceBytes]=k.instanceBytes;(*r)[RMaximum]=maximum;}
}
inline void Storage(uint64_t ordinal,Route route,Decision decision,id<MTLBuffer>indices,id<MTLBuffer>instances,unsigned registrations,unsigned allocationAttempts,size_t createdBytes)noexcept{
 if(auto*r=Row(ordinal)){(*r)[RUploadEndNs]=Now();(*r)[RRoute]=route;(*r)[RDecision]=unsigned(decision);(*r)[RTilePrepared]=1;
 (*r)[RIndexBuffer]=Ptr(indices);(*r)[RInstanceBuffer]=Ptr(instances);(*r)[RIndexAddress]=indices.gpuAddress;(*r)[RInstanceAddress]=instances.gpuAddress;(*r)[RIndexLength]=indices.length;(*r)[RInstanceLength]=instances.length;
 (*r)[RInitialBytes]=route==DedicatedHit?0:(*r)[RIndexBytes]+(*r)[RInstanceBytes];(*r)[RRegistrations]=registrations;(*r)[RAllocationAttempts]=allocationAttempts;(*r)[RDedicatedCreatedBytes]=createdBytes;
 if(registrations!=2||!indices||!instances||!(*r)[RIndexAddress]||!(*r)[RInstanceAddress]||(*r)[RIndexLength]!=IndexBytes||(*r)[RInstanceLength]<(*r)[RInstanceBytes]||(*r)[RUploadEndNs]<(*r)[RUploadBeginNs]||(route==DedicatedFresh&&(allocationAttempts!=2||createdBytes!=(*r)[RInitialBytes]))||(route==DedicatedHit&&(allocationAttempts||createdBytes))||((route==DedicatedFresh||route==DedicatedHit)&&(*r)[RInstanceLength]!=(*r)[RInstanceBytes]))Fail(Source((*r)[RSourceOrdinal]),r);}
}
inline bool Claim(uint64_t id)noexcept{
 auto*r=Row(id);if(!r)return false;auto*s=Source((*r)[RSourceOrdinal]);if(!s)return false;
 if((*s)[SSim]<315||(*s)[SSim]>325||(*r)[RHistoryDecision]!=unsigned(Decision::Hit)||!(*r)[RDistinctRow]||!(*r)[RTilePrepared]||(*r)[RRoute]!=(Product()?DedicatedHit:StockBase))return false;
 if(State().claimed.exchange(true))return false;(*r)[RProofClaim]=1;return true;
}
inline bool Digest(const void*p,size_t n,DrawRow&r,size_t offset)noexcept{
 if(!p||!n||n>std::numeric_limits<CC_LONG>::max())return false;std::array<unsigned char,CC_SHA256_DIGEST_LENGTH> d{};
 if(!CC_SHA256(p,CC_LONG(n),d.data()))return false;static_assert(CC_SHA256_DIGEST_LENGTH==4*sizeof(uint64_t));std::memcpy(r.data()+offset,d.data(),d.size());return true;
}
inline bool SameDigest(const DrawRow&r,size_t a,size_t b)noexcept{return std::memcmp(r.data()+a,r.data()+b,4*sizeof(uint64_t))==0;}
inline void Proof(uint64_t ordinal,const NativeSSAOTileGeometry&tile,id<MTLBuffer>indices,id<MTLBuffer>instances,bool post)noexcept{
 auto*r=Row(ordinal);if(!r||!(*r)[RProofClaim])return;auto&s=*r;const auto n=s[RInstanceBytes];const auto ib=sizeof(tile.indices);
 bool ok=Ptr(&tile)==s[ROwner]&&Ptr(tile.indices.data())==s[RIndexData]&&Ptr(tile.instances.data())==s[RInstanceData]&&tile.instances.size()==s[RInstanceCount]&&ib==s[RIndexBytes]&&
  indices&&instances&&Ptr(indices)==s[RIndexBuffer]&&Ptr(instances)==s[RInstanceBuffer]&&indices.gpuAddress==s[RIndexAddress]&&instances.gpuAddress==s[RInstanceAddress]&&indices.length==s[RIndexLength]&&instances.length==s[RInstanceLength]&&
  indices.storageMode==MTLStorageModeShared&&instances.storageMode==MTLStorageModeShared&&indices.contents&&instances.contents&&indices.length>=ib&&instances.length>=n;
 if(ok){
  ok=std::memcmp(tile.indices.data(),indices.contents,ib)==0&&std::memcmp(tile.instances.data(),instances.contents,n)==0;
  const size_t a=post?RPostIndexSHA0:RPreIndexSHA0,b=post?RPostInstanceSHA0:RPreInstanceSHA0;
  ok=Digest(indices.contents,ib,s,a)&&Digest(instances.contents,n,s,b)&&ok;
  if(!post)ok=Digest(tile.indices.data(),ib,s,RSourceIndexSHA0)&&Digest(tile.instances.data(),n,s,RSourceInstanceSHA0)&&ok;
  // Exact original source bytes still match the bound pair at retirement, and
  // the robust independent pre/source/post digests all agree.
  ok=SameDigest(s,a,RSourceIndexSHA0)&&SameDigest(s,b,RSourceInstanceSHA0)&&ok;
 }
 s[post?RProofPost:RProofPre]=ok;s[post?RProofPostNs:RProofPreNs]=Now();s[RProofBytes]=ib+n;if(!ok)Fail(Source(s[RSourceOrdinal]),r);
}
inline void Bound(uint64_t ordinal,id<MTL4ArgumentTable>table,uint64_t address)noexcept{
 if(auto*r=Row(ordinal)){(*r)[RBindNs]=Now();(*r)[RArgument]=Ptr(table);(*r)[RBindIndex]=2;if(!table||address!=(*r)[RInstanceAddress])Fail(Source((*r)[RSourceOrdinal]),r);}
}
inline void Prepared(uint64_t ordinal,bool noop,bool clear,bool loadClear,id<MTLTexture>color,id<MTLTexture>depth,id<MTLTexture>stencil,id<MTLRenderPipelineState>pipeline,bool indexed)noexcept{
 if(auto*r=Row(ordinal)){(*r)[RNoop]=noop;(*r)[RClear]=clear;(*r)[RLoadClear]=loadClear;(*r)[RExpectedIndexed]=indexed&&!noop&&!(clear&&loadClear);
 (*r)[RTarget]=Ptr(color);(*r)[RWidth]=color.width;(*r)[RHeight]=color.height;(*r)[RSamples]=color.sampleCount;(*r)[RColor]=color.pixelFormat;(*r)[RDepth]=depth?depth.pixelFormat:0;(*r)[RStencil]=stencil?stencil.pixelFormat:0;(*r)[RPipeline]=Ptr(pipeline);(*r)[REndNs]=Now();
 if(indexed!=bool((*r)[RTilePrepared])||!color||(*r)[REndNs]<(*r)[RBeginNs]||((*r)[RTilePrepared]&&(!(*r)[RBindNs]||!(*r)[RTileDeclared])))Fail(Source((*r)[RSourceOrdinal]),r);}
}
inline void Issue(uint64_t ordinal,IssueMode mode,id<MTLBuffer>indices=nil,size_t instances=0)noexcept{
 auto*r=Row(ordinal);if(!r)return;auto*s=Source((*r)[RSourceOrdinal]);const auto t=Now();if(!s)return;
 if((*r)[RIssueMode]||!(*s)[SEndNs]||t<(*s)[SEndNs]||(*s)[SOperations]>=(*s)[SPreparedRows]){Fail(s,r);return;}
 (*r)[RIssueMode]=mode;(*r)[RIssueNs]=t;++(*s)[SOperations];
 const bool indexed=mode==NormalIndexed||mode==BorrowedIndexed;
 if(indexed){(*r)[RIssueIndexBuffer]=Ptr(indices);(*r)[RIssueIndexAddress]=indices.gpuAddress;(*r)[RIssueIndexLength]=indices.length;(*r)[RIssueIndexCount]=6;(*r)[RIssueInstanceCount]=instances;}
 if(indexed!=bool((*r)[RExpectedIndexed])||(indexed&&(!indices||Ptr(indices)!=(*r)[RIndexBuffer]||indices.gpuAddress!=(*r)[RIndexAddress]||indices.length!=(*r)[RIndexLength]||instances!=(*r)[RInstanceCount]))||
    (mode==Noop)!=bool((*r)[RNoop])||(mode==AttachmentClear)!=bool(!(*r)[RNoop]&&(*r)[RClear]&&(*r)[RLoadClear]))Fail(s,r);
}
inline void Retire(uint64_t id)noexcept{
 auto*r=Row(id);if(!r)return;auto*s=Source((*r)[RSourceOrdinal]);if(!s)return;const auto t=Now();
 if((*r)[RRetireNs]||!(*r)[RIssueNs]||t<(*r)[RIssueNs]||(*s)[SCompleteRows]>=(*s)[SPreparedRows]){Fail(s,r);return;}
 (*r)[RActualComplete]=1;(*r)[RRetireNs]=t;++(*s)[SCompleteRows];
}
inline void FinishRetire(uint64_t id)noexcept{
 if(auto*s=Source(id)){(*s)[SRetireNs]=Now();if((*s)[SCompleteRows]!=(*s)[SPreparedRows]||(*s)[SOperations]!=(*s)[SPreparedRows])Fail(s);}
}
}
