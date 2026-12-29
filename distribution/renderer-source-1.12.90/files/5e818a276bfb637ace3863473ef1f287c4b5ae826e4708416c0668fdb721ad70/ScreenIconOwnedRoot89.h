/* Passive ordinary visual root icon packing and exact owned pristine root transfer.
 * Only original captured values and original synchronous draw-list append.
 * All original validations and literal geometry; no collector/provider/callback change. */
#pragma once
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "Rendering/Backend/NativeOwnedScreenFrame.h"
#include "Rendering/Backend/NativeScreenGeometry.h"
#include "Rendering/Backend/NativeWorldFontGeometry.h"
#include "ScreenIconOwnedRootCore89.h"
#include <array>
#include <atomic>
#include <bit>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <cerrno>
#include <limits.h>
#include <fcntl.h>
#include <unistd.h>
namespace rendering::iconowned89 {
inline bool Product()noexcept{static const bool b=[] {const char*x=std::getenv("BAR_LOCAL_SCREEN_ICON_OWNED_ROOT89");return x&&x[0]=='1'&&!x[1];}();return b;}
inline bool Enabled()noexcept{static const bool b=[] {const char*x=std::getenv("BAR_QA_SCREEN_ICON_OWNED_ROOT89");return x&&x[0]=='1'&&!x[1];}();return b;}
inline uint64_t Ptr(const void*x)noexcept{return reinterpret_cast<uintptr_t>(x);}
inline uint64_t Now()noexcept{const auto n=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();return n>0?uint64_t(n):0;}
using U=uint64_t;
template<size_t N>using Words=std::array<U,N>;
enum S:unsigned{SOrdinal,SDraw,SSim,SRequest,SParent,SIncomingJob,SContextJob,SSampled,SRoot,SCalls,SInput,SSecondAtlas,SGroupFirst,SGroupCount,
 SAcceptedGroups,SRasterGroups,SRejectedGroups,SAcceptedIcons,SFallbackIcons,SRawV,SRawUV,SRawI,
 SBeforeV,SBeforeUV,SBeforeI,SBeforeC,SAfterV,SAfterUV,SAfterI,SAfterC,
 SCallBeginW,SCallBeginCPU,SSetupEndW,SSetupEndCPU,SUnbindBeginW,SUnbindBeginCPU,SCallEndW,SCallEndCPU,
 SBeforeSealV,SBeforeSealUV,SBeforeSealI,SBeforeSealC,SSealBeginW,SSealBeginCPU,SSealEndW,SSealEndCPU,
 SSealedRoot,SStorage,SSealedV,SSealedUV,SSealedI,SSealedC,SWidth,SHeight,STargets,SSealOkay,SFailed,SWords};
enum G:unsigned{GOrdinal,GSource,GIndex,GFirst,GCount,GAtlas,GRoute,
 GRawV,GRawUV,GRawI,GCapV,GCapUV,GCapI,
 GBeforeV,GBeforeUV,GBeforeI,GBeforeC,GAfterV,GAfterUV,GAfterI,GAfterC,
 GAppendBeforeV,GAppendBeforeUV,GAppendBeforeI,GAppendBeforeC,GAppendAfterV,GAppendAfterUV,GAppendAfterI,GAppendAfterC,
 GBeginW,GBeginCPU,GRosterEndW,GRosterEndCPU,GSampleBeginW,GSampleBeginCPU,GSampleEndW,GSampleEndCPU,
 GReserveBeginW,GReserveBeginCPU,GReserveEndW,GReserveEndCPU,GFillBeginW,GFillBeginCPU,GFillEndW,GFillEndCPU,
 GAppendBeginW,GAppendBeginCPU,GAppendEndW,GAppendEndCPU,GFallbackBeginW,GFallbackBeginCPU,GFallbackEndW,GFallbackEndCPU,GEndW,GEndCPU,GFailed,
 GProduct,GEligible,GStorageRoute,GTryResult,GInputVPtr,GInputUVPtr,GInputIPtr,
 GRootBeforeCapV,GRootBeforeCapUV,GRootBeforeCapI,GRootBeforeCapC,GRootAfterCapV,GRootAfterCapUV,GRootAfterCapI,GRootAfterCapC,
 GRootAfterVPtr,GRootAfterUVPtr,GRootAfterIPtr,GSourceAfterV,GSourceAfterUV,GSourceAfterI,GSourceAfterCapV,GSourceAfterCapUV,GSourceAfterCapI,
 GTokenBeginW,GTokenBeginCPU,GTokenEndW,GTokenEndCPU,GTryBeginW,GTryBeginCPU,GMatchEndW,GMatchEndCPU,GAdmitBeginW,GAdmitBeginCPU,GAdmitEndW,GAdmitEndCPU,
 GStorageBeginW,GStorageBeginCPU,GStorageEndW,GStorageEndCPU,GTryEndW,GTryEndCPU,GPacket,GAttachedCount,GWords};
enum L:unsigned{LPresent,LOkayAfter,LOkaySeal,LGroup,LSource,LDraw,LSim,LRequest,LParent,LRoot,LProduct,LRoute,LVN,LUVN,LIN,LVBytes,LUVBytes,LIBytes,
 LPreW,LPreCPU,LAfterW,LAfterCPU,LSealW,LSealCPU,LPacket,LAtlas,LGeometryCount,LFirstIndex,LIndexCount,LKind,LInstanceCount,LExtentW,LExtentH,
 LLiveV,LLiveUV,LLiveI,LSealedV,LSealedUV,LSealedI,LSealedRoot,LStorage,LStateEqual,LStockBounds,LStockMatrix,LStockPosition,LGeometryEqual,LPayloadEqual,LSealPayloadEqual,LSealCommandEqual,LFailed,LWords};
struct Literal {
 std::array<ScreenVertex,4*4096> v{};std::array<ScreenTexCoord,4*4096> uv{};std::array<uint32_t,6*4096> i{};
};
static_assert(std::is_trivially_copyable_v<ScreenVertex>&&std::is_trivially_copyable_v<ScreenTexCoord>&&sizeof(ScreenVertex)==28&&sizeof(ScreenTexCoord)==16);
using LateRow=Words<LWords>;
inline constexpr U Magic=UINT64_C(0x003938524f434953),EndMagic=UINT64_C(0x39444e45524f4353),Version=1;
inline constexpr size_t HWords=29,FWords=10,SourceCapacity=512,GroupCapacity=16384;
static_assert(sizeof(U)==8&&std::endian::native==std::endian::little);
using Source=Words<SWords>;using GroupRow=Words<GWords>;using Counts=Words<4>;
inline Counts Count(const ScreenDrawList& root)noexcept{return {root.Vertices().size(),root.TexCoords().size(),root.Indices().size(),root.Commands().size()};}
template<size_t N>inline void SetCount(Words<N>&row,unsigned offset,const Counts&v)noexcept{for(unsigned k=0;k<4;++k)row[offset+k]=v[k];}
template<size_t N>inline Counts GetCount(const Words<N>&row,unsigned offset)noexcept{return {row[offset],row[offset+1],row[offset+2],row[offset+3]};}
struct Stream{
 std::atomic<unsigned> sources{0},groups{0},sealed{0},dropped{0},failed{0};std::atomic<bool> closed{false};
 Source close{};std::array<Source,SourceCapacity> rows{};std::array<GroupRow,GroupCapacity> groupRows{};LateRow late{};std::array<Literal,3> literal{};
};
inline Stream& State()noexcept{static Stream s;return s;}
inline void Fail(Source*r=nullptr,GroupRow*g=nullptr)noexcept{if(r)++(*r)[SFailed];if(g)++(*g)[GFailed];State().failed.fetch_add(1);}
template<size_t N>inline void Stamp(Words<N>&row,unsigned field,Source*r=nullptr,GroupRow*g=nullptr)noexcept{
 const U w=Now();const auto c=metal4::ReadNativeThreadCPUTime();if(!w||!c.valid||!c.ns)Fail(r,g);
 row[field]=w;row[field+1]=c.valid?c.ns:0;
}
inline bool ValidKey(const Source&s)noexcept{return s[SDraw]&&s[SRequest]&&s[SParent]&&s[SRoot]&&!s[SIncomingJob]&&!s[SContextJob]&&s[SSampled];}
inline const char*File()noexcept{static const char*p=[]()->const char*{const char*x=std::getenv("BAR_QA_SCREEN_ICON_OWNED_ROOT89_FILE");return x&&x[0]=='/'&&x[1]?x:nullptr;}();return p;}
template<size_t N>inline bool Write(int fd,const Words<N>&row)noexcept{
 const auto*p=reinterpret_cast<const unsigned char*>(row.data());size_t left=N*sizeof(U);
 while(left){const auto n=::write(fd,p,left);if(n<0&&errno==EINTR)continue;if(n<=0||size_t(n)>left)return false;p+=n;left-=size_t(n);}return true;
}
inline bool WriteBytes(int fd,const void*x,size_t left)noexcept{
 const auto*p=static_cast<const unsigned char*>(x);while(left){const auto n=::write(fd,p,left);if(n<0&&errno==EINTR)continue;if(n<=0||size_t(n)>left)return false;p+=n;left-=size_t(n);}return true;
}
inline void AtExit()noexcept{
 auto&s=State();const auto&c=s.close;const auto*path=File();if(!s.closed.load()||!ValidKey(c)||!c[SSealOkay]||!path)return;
 const unsigned ns=s.sources.load(),ng=s.groups.load(),done=s.sealed.load(),drop=s.dropped.load(),fail=s.failed.load();
 const size_t ss=ns<=SourceCapacity?ns:SourceCapacity,gs=ng<=GroupCapacity?ng:GroupCapacity;
 std::array<char,PATH_MAX> partial{};constexpr char suffix[]=".partial";const size_t n=strnlen(path,partial.size());if(n>partial.size()-sizeof(suffix))return;
 std::memcpy(partial.data(),path,n);std::memcpy(partial.data()+n,suffix,sizeof(suffix));
 const int fd=::open(partial.data(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0600);if(fd<0)return;
 bool ok=Write(fd,Words<HWords>{Magic,Version,HWords,SWords,GWords,SourceCapacity,GroupCapacity,ss,gs,ns,ng,done,drop,fail,1,c[SDraw],c[SSim],c[SRequest],c[SParent],c[SRoot],c[SSealBeginW],c[SSealBeginCPU],c[SSealEndW],c[SSealEndCPU],c[SStorage],SWords,Product(),LWords,s.late[LPresent]});
 if(ok)ok=Write(fd,c);
 for(size_t i=0;ok&&i<ss;++i)ok=Write(fd,s.rows[i]);for(size_t i=0;ok&&i<gs;++i)ok=Write(fd,s.groupRows[i]);
 if(ok)ok=Write(fd,s.late);
 if(ok&&s.late[LPresent])for(const auto& p:s.literal)if(ok)ok=WriteBytes(fd,p.v.data(),s.late[LVBytes])&&WriteBytes(fd,p.uv.data(),s.late[LUVBytes])&&WriteBytes(fd,p.i.data(),s.late[LIBytes]);
 if(ok)ok=Write(fd,Words<FWords>{EndMagic,Version,ss,gs,ns,ng,done,drop,fail,s.late[LPresent]});
 const int closed=::close(fd);if(ok&&closed==0)(void)::link(partial.data(),path);
}
inline bool Register()noexcept{(void)State();static const bool ok=std::atexit(AtExit)==0;return ok;}
inline thread_local Source* pending=nullptr;
inline bool KeyMatches(const Source&s,const metal4::NativeCPUPhaseContext&x,const ScreenDrawList&root)noexcept{
 return s[SDraw]==x.incoming.draw&&s[SSim]==U(x.incoming.simulation)&&s[SRequest]==x.incoming.request&&s[SParent]==x.parent&&s[SRoot]==Ptr(&root);
}
inline Source* Ensure(ScreenDrawList&root,bool seal)noexcept{
 const auto x=metal4::CaptureNativeCPUPhaseContext();const auto sim=x.incoming.simulation;
 if(sim<295||sim>333)return nullptr;
 auto& st=State();if(st.closed.load()){if(sim<=325)Fail();return nullptr;}
 if(!x.sampled||!x.parent||!x.incoming.request||!x.incoming.draw||x.incoming.job||x.job.job||!Register()){Fail();return nullptr;}
 if(pending){if(!KeyMatches(*pending,x,root)){Fail(pending);return nullptr;}return pending;}
 if(sim>=326&&!seal)return nullptr;
 Source r{};r[SDraw]=x.incoming.draw;r[SSim]=U(sim);r[SRequest]=x.incoming.request;r[SParent]=x.parent;r[SIncomingJob]=x.incoming.job;r[SContextJob]=x.job.job;r[SSampled]=x.sampled;r[SRoot]=Ptr(&root);
 if(sim>=326){st.close=r;return &st.close;}
 const auto ordinal=st.sources.fetch_add(1)+1;if(ordinal>SourceCapacity){st.dropped.fetch_add(1);return nullptr;}
 r[SOrdinal]=ordinal;pending=&st.rows[ordinal-1];*pending=r;return pending;
}
struct Call {
 Source*row=nullptr;ScreenDrawList*root=nullptr;bool finished=false;
 Call(ScreenDrawList&r,size_t count,bool secondAtlas)noexcept:row(Ensure(r,false)),root(&r){
  if(!row)return;if((*row)[SCalls]||!count){Fail(row);row=nullptr;return;}
  (*row)[SCalls]=1;(*row)[SInput]=count;(*row)[SSecondAtlas]=secondAtlas;
  SetCount(*row,SBeforeV,Count(r));Stamp(*row,SCallBeginW,row);
 }
 Call(const Call&)=delete;Call&operator=(const Call&)=delete;
 ~Call()noexcept{if(row&&!finished)Fail(row);}
 explicit operator bool()const noexcept{return row!=nullptr;}
 void SetupEnd()noexcept{if(row)Stamp(*row,SSetupEndW,row);}
 void UnbindBegin()noexcept{if(row)Stamp(*row,SUnbindBeginW,row);}
 void Finish()noexcept{
  if(!row||finished)return;finished=true;Stamp(*row,SCallEndW,row);SetCount(*row,SAfterV,Count(*root));
  if((*row)[SAcceptedIcons]+(*row)[SFallbackIcons]!=(*row)[SInput])Fail(row);
 }
};
struct Group {
 Call* call=nullptr;GroupRow*row=nullptr;bool finished=false,attempted=false;
 Group(Call&c,size_t first)noexcept:call(&c){
  if(!c.row)return;auto&s=State();const auto n=s.groups.fetch_add(1)+1;if(n>GroupCapacity){s.dropped.fetch_add(1);return;}
  auto& x=*c.row;row=&s.groupRows[n-1];(*row)[GOrdinal]=n;(*row)[GSource]=x[SOrdinal];(*row)[GIndex]=++x[SGroupCount];(*row)[GFirst]=first;
  if(!x[SGroupFirst])x[SGroupFirst]=n;
  if(n!=x[SGroupFirst]+x[SGroupCount]-1)Fail(&x,row);
  SetCount(*row,GBeforeV,Count(*c.root));Stamp(*row,GBeginW,&x,row);
 }
 Group(const Group&)=delete;Group&operator=(const Group&)=delete;
 ~Group()noexcept{if(row&&!finished)Fail(call->row,row);}
 void Mark(unsigned field)noexcept{if(row)Stamp(*row,field,call->row,row);}
 void Roster(size_t count,const void*atlas)noexcept{if(!row)return;Mark(GRosterEndW);(*row)[GCount]=count;(*row)[GAtlas]=Ptr(atlas);if(!count||count>4096||!atlas)Fail(call->row,row);}
 void ReserveEnd(size_t v,size_t uv,size_t i)noexcept{if(!row)return;Mark(GReserveEndW);(*row)[GCapV]=v;(*row)[GCapUV]=uv;(*row)[GCapI]=i;const auto n=(*row)[GCount];if(v<4*n||uv<4*n||i<6*n)Fail(call->row,row);}
 void FillEnd(size_t v,size_t uv,size_t i)noexcept{
  if(!row)return;Mark(GFillEndW);(*row)[GRawV]=v;(*row)[GRawUV]=uv;(*row)[GRawI]=i;auto&x=*call->row;x[SRawV]+=v;x[SRawUV]+=uv;x[SRawI]+=i;const auto n=(*row)[GCount];
  if(v!=4*n||uv!=4*n||i!=6*n)Fail(&x,row);
 }
 void AppendBegin()noexcept{if(!row)return;attempted=true;SetCount(*row,GAppendBeforeV,Count(*call->root));Mark(GAppendBeginW);}
 void AppendEnd(bool ok)noexcept{
  if(!row)return;Mark(GAppendEndW);SetCount(*row,GAppendAfterV,Count(*call->root));(*row)[GRoute]=ok?1:2;
  const auto a=GetCount(*row,GAppendBeforeV),b=GetCount(*row,GAppendAfterV);
  if(ok){if(b[0]!=a[0]+(*row)[GRawV]||b[1]!=a[1]+(*row)[GRawUV]||b[2]!=a[2]+(*row)[GRawI]||b[3]!=a[3]+1)Fail(call->row,row);}
  else if(a!=b)Fail(call->row,row);
 }
 void Finish(bool accepted)noexcept{
  if(!row||finished)return;finished=true;Mark(GEndW);SetCount(*row,GAfterV,Count(*call->root));auto&x=*call->row;const auto n=(*row)[GCount];
  if(accepted){if((*row)[GRoute]!=1)Fail(&x,row);++x[SAcceptedGroups];x[SAcceptedIcons]+=n;}
  else{if(!attempted){(*row)[GRoute]=3;++x[SRasterGroups];}else if((*row)[GRoute]==2)++x[SRejectedGroups];else Fail(&x,row);x[SFallbackIcons]+=n;}
 }
};
inline void CheckSealed(Source*,const ScreenFrameView&)noexcept;
struct SealProbe {
 Source*row=nullptr;bool finished=false;
 explicit SealProbe(ScreenDrawList&root)noexcept:row(Ensure(root,true)){
  if(row){SetCount(*row,SBeforeSealV,Count(root));Stamp(*row,SSealBeginW,row);}
 }
 SealProbe(const SealProbe&)=delete;SealProbe&operator=(const SealProbe&)=delete;
 ~SealProbe()noexcept{if(row&&!finished)Fail(row);}
 void Finish(const ScreenFrameView&f)noexcept{
  if(!row||finished)return;finished=true;Stamp(*row,SSealEndW,row);(*row)[SSealedRoot]=Ptr(f.drawList);(*row)[SStorage]=Ptr(f.storage.get());(*row)[SWidth]=f.coordinateWidth;(*row)[SHeight]=f.coordinateHeight;(*row)[STargets]=f.targetPasses.size();
  if(f.drawList)SetCount(*row,SSealedV,Count(*f.drawList));
  (*row)[SSealOkay]=f.storage&&f.drawList==&f.storage->root&&f.coordinateWidth&&f.coordinateHeight&&GetCount(*row,SBeforeSealV)==GetCount(*row,SSealedV);
  if(!(*row)[SSealOkay]||((*row)[SCalls]&&!(*row)[SCallEndW]))Fail(row);
  CheckSealed(row,f);
  if(row==&State().close)State().closed.store(true);
  else{if(pending!=row)Fail(row);pending=nullptr;State().sealed.fetch_add(1);}
 }
};
// Only the actual synchronous private producer sets this borrowed token.
struct Token;
inline thread_local Token* currentToken=nullptr;
struct Token {
 ScreenDrawList* root=nullptr;std::vector<ScreenVertex>*v=nullptr;std::vector<ScreenTexCoord>*uv=nullptr;std::vector<uint32_t>*i=nullptr;
 size_t icons=0;Group* group=nullptr;Token* previous=nullptr;bool installed=false;
 Token(bool ordinary,ScreenDrawList&r,std::vector<ScreenVertex>&a,std::vector<ScreenTexCoord>&b,std::vector<uint32_t>&c,size_t n,Group*g)noexcept{
  if(!ordinary||(!Product()&&!Enabled()))return;
  if(g&&g->row)g->Mark(GTokenBeginW);
  if(currentToken){if(g&&g->row)Fail(g->call->row,g->row);return;}
  root=&r;v=&a;uv=&b;i=&c;icons=n;group=g;previous=currentToken;currentToken=this;installed=true;
  if(g&&g->row){(*g->row)[GProduct]=Product();g->Mark(GTokenEndW);}
 }
 Token(const Token&)=delete;Token&operator=(const Token&)=delete;
 ~Token()noexcept{if(installed){if(currentToken!=this&&group&&group->row)Fail(group->call->row,group->row);currentToken=previous;}}
};
inline void CopyLiteral(Literal&d,std::span<const ScreenVertex>v,std::span<const ScreenTexCoord>uv,std::span<const uint32_t>i,size_t vn,size_t un,size_t in)noexcept{
 std::memcpy(d.v.data(),v.data(),vn*sizeof(ScreenVertex));std::memcpy(d.uv.data(),uv.data(),un*sizeof(ScreenTexCoord));std::memcpy(d.i.data(),i.data(),in*sizeof(uint32_t));
}
inline bool MatchLiteral(const Literal&a,const Literal&b,const LateRow&l)noexcept{
 return !std::memcmp(a.v.data(),b.v.data(),l[LVBytes])&&!std::memcmp(a.uv.data(),b.uv.data(),l[LUVBytes])&&!std::memcmp(a.i.data(),b.i.data(),l[LIBytes]);
}
inline void LateFail()noexcept{auto&s=State();++s.late[LFailed];Fail();}
struct TryScope;
inline thread_local TryScope* currentTry=nullptr;
struct TryScope {
 Token*t=nullptr;Group* group=nullptr;TryScope* previous=nullptr;bool matched=false,claimed=false,finished=false,eligible=false,late=false;
 TryScope(ScreenDrawList&r,std::span<const ScreenVertex>v,std::span<const ScreenTexCoord>uv,std::span<const uint32_t>i)noexcept{
  if(!currentToken||currentTry)return;auto*x=currentToken;group=x->group;
  Mark(GTryBeginW);
  if(x->root!=&r||!x->v||!x->uv||!x->i||x->v->data()!=v.data()||x->uv->data()!=uv.data()||x->i->data()!=i.data()||x->v->size()!=v.size()||x->uv->size()!=uv.size()||x->i->size()!=i.size()){
   if(group&&group->row)Fail(group->call->row,group->row);return;}
  t=x;matched=true;previous=currentTry;currentTry=this;Mark(GMatchEndW);
  if(Row()){auto& a=*Row();a[GInputVPtr]=Ptr(v.data());a[GInputUVPtr]=Ptr(uv.data());a[GInputIPtr]=Ptr(i.data());}
 }
 TryScope(const TryScope&)=delete;TryScope&operator=(const TryScope&)=delete;
 ~TryScope()noexcept{if(matched){if((!finished||currentTry!=this)&&Row())Fail(group->call->row,Row());currentTry=previous;}}
 GroupRow*Row()const noexcept{return group?group->row:nullptr;}
 void Mark(unsigned field)noexcept{if(Row())group->Mark(field);}
 bool Select(ScreenDrawList&r,const Shape&root,std::span<const ScreenVertex>v,std::span<const ScreenTexCoord>uv,std::span<const uint32_t>i)noexcept{
  if(!matched||claimed)return false;claimed=true;
  eligible=Admit(true,t->root,&r,root,t->icons,*t->v,*t->uv,*t->i,v,uv,i);Mark(GAdmitEndW);
  if(Row()){auto&a=*Row();a[GEligible]=eligible;for(unsigned k=0;k<4;++k)a[GRootBeforeCapV+k]=root.capacity[k];
   auto&s=State();auto&l=s.late;const auto&source=*group->call->row;
   if(eligible&&!l[LPresent]&&source[SSim]>=315&&source[SSim]<=325){
    late=true;l[LPresent]=1;l[LGroup]=a[GOrdinal];l[LSource]=source[SOrdinal];l[LDraw]=source[SDraw];l[LSim]=source[SSim];l[LRequest]=source[SRequest];l[LParent]=source[SParent];l[LRoot]=source[SRoot];l[LProduct]=Product();
    l[LVN]=v.size();l[LUVN]=uv.size();l[LIN]=i.size();l[LVBytes]=v.size_bytes();l[LUVBytes]=uv.size_bytes();l[LIBytes]=i.size_bytes();l[LAtlas]=a[GAtlas];Stamp(l,LPreW,group->call->row,Row());
    CopyLiteral(s.literal[0],v,uv,i,v.size(),uv.size(),i.size());
   }
  }
  return Product()&&eligible;
 }
 void StorageBegin()noexcept{Mark(GStorageBeginW);}
 void StorageEnd(ScreenDrawList&r,const Shape&after,bool moved)noexcept{
  Mark(GStorageEndW);if(!Row())return;auto&a=*Row();a[GStorageRoute]=moved?2:1;
  for(unsigned k=0;k<4;++k)a[GRootAfterCapV+k]=after.capacity[k];
  a[GRootAfterVPtr]=Ptr(r.Vertices().data());a[GRootAfterUVPtr]=Ptr(r.TexCoords().data());a[GRootAfterIPtr]=Ptr(r.Indices().data());
  a[GSourceAfterV]=t->v->size();a[GSourceAfterUV]=t->uv->size();a[GSourceAfterI]=t->i->size();
  a[GSourceAfterCapV]=t->v->capacity();a[GSourceAfterCapUV]=t->uv->capacity();a[GSourceAfterCapI]=t->i->capacity();
 }
 void Finish(bool result,ScreenDrawList&r,const ScreenDrawState&state,const NativeScreenGeometry&transform)noexcept{
  if(!matched||finished)return;finished=true;Mark(GTryEndW);if(!Row())return;auto&a=*Row();a[GTryResult]=result?1:2;
  if(result&&claimed&&!r.Commands().empty()){const auto& c=r.Commands().back();a[GPacket]=Ptr(c.geometry.get());a[GAttachedCount]=c.geometry?c.geometry->count:0;}
  if(!late)return;auto&s=State();auto&l=s.late;Stamp(l,LAfterW,group->call->row,Row());l[LRoute]=a[GStorageRoute];
  if(!result||r.Vertices().size()!=l[LVN]||r.TexCoords().size()!=l[LUVN]||r.Indices().size()!=l[LIN]||r.Commands().size()!=1){LateFail();return;}
  const auto&c=r.Commands()[0];const auto*p=c.geometry.get();if(!p){LateFail();return;}
  l[LPacket]=Ptr(p);l[LGeometryCount]=p->count;l[LFirstIndex]=c.firstIndex;l[LIndexCount]=c.indexCount;l[LKind]=uint64_t(p->kind);l[LInstanceCount]=p->instanceCount;l[LExtentW]=p->coordinateExtent[0];l[LExtentH]=p->coordinateExtent[1];
  l[LLiveV]=Ptr(r.Vertices().data());l[LLiveUV]=Ptr(r.TexCoords().data());l[LLiveI]=Ptr(r.Indices().data());
  l[LStateEqual]=(c.state==state)&&Ptr(c.state.texture.get())==l[LAtlas];
  // Independent late CPU-only original stock numeric oracle over the captured
  // pre-transfer literal, not over the possibly identical moved allocation.
  NativeScreenGeometry ref;ref.kind=transform.kind;ref.instanceCount=transform.instanceCount;ref.modelView=transform.modelView;ref.projection=transform.projection;ref.coordinateExtent=transform.coordinateExtent;
  const auto raw=std::span<const ScreenVertex>(s.literal[0].v.data(),size_t(l[LVN]));
  l[LStockBounds]=screenGeometry::CaptureFontBounds(ref,raw);const NativeWorldFontHeader h{ref.modelView,ref.projection,{}};
  l[LStockMatrix]=WorldFontMatricesSafe(h);bool position=bool(l[LStockMatrix]);if(position){const int m=WorldFontMinimumInputExponent(h);for(const auto&x:raw)if(!WorldFontPositionSafe({x.x,x.y,x.z,1},m)){position=false;break;}}l[LStockPosition]=position;
  l[LGeometryEqual]=p->kind==ref.kind&&p->instanceCount==ref.instanceCount&&p->count==l[LIN]&&p->coordinateExtent==ref.coordinateExtent&&
   !std::memcmp(p->modelView.data(),ref.modelView.data(),sizeof(ref.modelView))&&!std::memcmp(p->projection.data(),ref.projection.data(),sizeof(ref.projection))&&!std::memcmp(p->fontBounds.data(),ref.fontBounds.data(),sizeof(ref.fontBounds))&&
   !p->fontInput&&!p->retainedFont&&!p->affineTexture&&c.firstIndex==0&&c.indexCount==l[LIN];
  CopyLiteral(s.literal[1],r.Vertices(),r.TexCoords(),r.Indices(),l[LVN],l[LUVN],l[LIN]);l[LPayloadEqual]=MatchLiteral(s.literal[0],s.literal[1],l);
  l[LOkayAfter]=l[LStateEqual]&&l[LStockBounds]&&l[LStockMatrix]&&l[LStockPosition]&&l[LGeometryEqual]&&l[LPayloadEqual]&&l[LRoute]==(Product()?2:1);if(!l[LOkayAfter])LateFail();
 }
};
inline void CheckSealed(Source*row,const ScreenFrameView&f)noexcept{
 auto&s=State();auto&l=s.late;if(!l[LPresent]||(*row)[SOrdinal]!=l[LSource])return;
 Stamp(l,LSealW,row);if(!l[LOkayAfter]||!f.storage||!f.drawList||f.drawList!=&f.storage->root||f.drawList->Vertices().size()<l[LVN]||f.drawList->TexCoords().size()<l[LUVN]||f.drawList->Indices().size()<l[LIN]||f.drawList->Commands().empty()){LateFail();return;}
 const auto&r=*f.drawList;const auto&c=r.Commands()[0];l[LSealedRoot]=Ptr(&r);l[LStorage]=Ptr(f.storage.get());l[LSealedV]=Ptr(r.Vertices().data());l[LSealedUV]=Ptr(r.TexCoords().data());l[LSealedI]=Ptr(r.Indices().data());
 CopyLiteral(s.literal[2],r.Vertices(),r.TexCoords(),r.Indices(),l[LVN],l[LUVN],l[LIN]);l[LSealPayloadEqual]=MatchLiteral(s.literal[0],s.literal[2],l);
 l[LSealCommandEqual]=Ptr(c.geometry.get())==l[LPacket]&&Ptr(c.state.texture.get())==l[LAtlas]&&c.firstIndex==0&&c.indexCount==l[LIN]&&c.geometry&&c.geometry->count==l[LGeometryCount];
 l[LOkaySeal]=l[LSealPayloadEqual]&&l[LSealCommandEqual];if(!l[LOkaySeal])LateFail();
}
} // namespace rendering::iconowned89
