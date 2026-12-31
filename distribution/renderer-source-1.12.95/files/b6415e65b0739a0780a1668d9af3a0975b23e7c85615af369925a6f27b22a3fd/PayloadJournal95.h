#pragma once
// Isolated, strictly bounded ordinary visual payload certificate and retired slot journal.
// Never hold a source/slot reference. Original bank is the only authority on exclusivity.
#include <array>
#include <mutex>
#include <thread>
#include <cstdint>
#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <algorithm>
#include <limits>
namespace rendering::payload95 {
inline bool Enabled(){static const bool x=[](){auto* p=std::getenv("BAR_LOCAL_DECAL_PAYLOAD_JOURNAL95");return p&&std::strcmp(p,"1")==0;}();return x;}
inline bool Oracle(){static const bool x=[](){auto* p=std::getenv("BAR_QA_DECAL_PAYLOAD_ORACLE95");return p&&std::strcmp(p,"1")==0;}();return x;}
inline bool Stats(){static const bool x=[](){auto* p=std::getenv("BAR_QA_DECAL_PAYLOAD_STATS95");return p&&std::strcmp(p,"1")==0;}();return x;}
struct SourceStamp {
 const void* key=nullptr;const void* vec=nullptr;const void* raw=nullptr;
 size_t rows=0;uint64_t epoch=0,seq=0;
 bool Valid()const{return key&&vec&&raw&&rows&&epoch&&seq;}
};
struct Provider {
 std::mutex mu;
 const void* key=nullptr;const void* vec=nullptr;std::thread::id thread{};
 uint64_t epoch=0,seq=0;bool poisoned=true;
 void Register(const void* k,const void* v){
  std::lock_guard l(mu);
  if(key||epoch==UINT64_MAX){poisoned=true;return;}
  key=k;vec=v;thread=std::this_thread::get_id();++epoch;seq=1;poisoned=false;
 }
 void Forget(const void* k){
  std::lock_guard l(mu);
  if(k==key){key=nullptr;vec=nullptr;poisoned=true;seq=0;}
 }
 // Every actual writer method enters this BEFORE payload mutation. Unknown thread or raw mutable
 // exposure permanently revokes certificate for lifetime. Structural event resets epoch, not payload.
 void Note(const void* k,const void* v,bool reset=false,bool unsafe=false){
  std::lock_guard l(mu);
  if(key!=k||vec!=v||thread!=std::this_thread::get_id()||unsafe||seq==UINT64_MAX||epoch==UINT64_MAX){poisoned=true;return;}
  ++seq;if(reset)++epoch;
 }
 SourceStamp Begin(const void* k,const void* v,const void* p,size_t n){
  std::lock_guard l(mu);
  if(poisoned||key!=k||vec!=v||thread!=std::this_thread::get_id())return {};
  return {k,v,p,n,epoch,seq};
 }
 bool Current(const SourceStamp& s){
  std::lock_guard l(mu);
  return s.Valid()&&!poisoned&&key==s.key&&vec==s.vec&&thread==std::this_thread::get_id()&&s.epoch==epoch&&s.seq==seq;
 }
};
inline Provider provider;
inline void Register(const void*k,const void*v){if(Enabled())provider.Register(k,v);}
inline void Forget(const void*k){if(Enabled())provider.Forget(k);}
inline void Note(const void*k,const void*v,bool reset=false,bool unsafe=false){if(Enabled())provider.Note(k,v,reset,unsafe);}
struct Scope {
 inline static thread_local const SourceStamp* active=nullptr;
 SourceStamp stamp;const SourceStamp* prior;
 Scope(const void*k,const void*v,const void*p,size_t n):stamp(Enabled()?provider.Begin(k,v,p,n):SourceStamp{}),prior(active){active=&stamp;}
 ~Scope(){active=prior;}
 Scope(const Scope&)=delete;Scope& operator=(const Scope&)=delete;
};
inline SourceStamp Match(const void*k,const void*v,const void*p,size_t n){
 const auto* s=Scope::active;
 if(!s||s->key!=k||s->vec!=v||s->raw!=p||s->rows!=n||!provider.Current(*s))return {};
 return *s;
}
inline constexpr size_t RowBytes=192,MaxRanges=512,Depth=16,Slots=64;
struct Range{size_t off=0,n=0;};
struct Edge {
 uint64_t parent=0,child=0,epoch=0;size_t oldRows=0,newRows=0;size_t count=0;bool good=false;
 std::array<Range,MaxRanges> spans{};
 bool Add(size_t off,size_t n){
  if(!n)return true;if(off>newRows||n>newRows-off)return false;
  if(count){
   auto& p=spans[count-1];
   if(off<p.off)return false;
   if(off<=p.off+p.n){p.n=std::max(p.off+p.n,off+n)-p.off;return true;}
  }
  if(count==MaxRanges)return false;
  spans[count++]={off,n};return true;
 }
};
struct Slot {
 uint64_t serial=0,uses=0,address=0,revision=0,epoch=0;size_t rows=0,capacity=0;
};
struct Journal {
 std::array<Edge,Depth> edges{};size_t next=0;
 std::array<Slot,Slots> slots{};size_t nextSlot=0;
 SourceStamp prior{};uint64_t revision=0;
 void Reset(){for(auto&e:edges)e.good=false;for(auto&s:slots)s.serial=0;prior={};revision=0;next=nextSlot=0;}
 bool Chain(const SourceStamp&s,uint64_t prevRev,size_t prevRows)const{
  return s.Valid()&&prior.Valid()&&revision&&revision==prevRev&&s.key==prior.key&&s.vec==prior.vec&&s.raw==prior.raw&&s.epoch==prior.epoch&&s.seq>=prior.seq&&prior.rows==prevRows&&s.rows>prevRows&&s.rows<=SIZE_MAX/RowBytes;
 }
 const Slot* Find(uint64_t serial,uint64_t uses,uint64_t address,size_t capacity,uint64_t epoch)const{
  if(!serial||uses<=1||!address)return nullptr;
  for(auto& s:slots)if(s.serial==serial&&s.uses==uses-1&&s.address==address&&s.capacity==capacity&&s.epoch==epoch&&s.rows&&s.revision)return &s;
  return nullptr;
 }
 void Stamp(Slot s){
  if(!s.serial||!s.uses||!s.address||!s.revision)return;
  for(auto& v:slots)if(v.serial==s.serial){v=s;return;}
  slots[nextSlot++%Slots]=s;
 }
 bool Replay(const Slot& stale,const Edge& latest,const std::byte* raw,std::byte* dst,size_t& writes)const{
  writes=0;
  if(!latest.good||!raw||!dst||stale.epoch!=latest.epoch||stale.rows>latest.oldRows||latest.newRows>SIZE_MAX/RowBytes||stale.capacity<latest.newRows*RowBytes)return false;
  std::array<const Edge*,Depth+1> chain{};size_t count=0,n=stale.rows;uint64_t r=stale.revision;
  while(r!=latest.parent){
   if(count==Depth)return false;
   const Edge* e=nullptr;
   for(auto& q:edges)if(q.good&&q.parent==r&&q.epoch==latest.epoch){if(e)return false;e=&q;}
   if(!e||!e->child||e->child==r||e->oldRows!=n||e->newRows<=n||e->newRows>latest.oldRows)return false;
   chain[count++]=e;r=e->child;n=e->newRows;
  }
  if(n!=latest.oldRows)return false;
  chain[count++]=&latest;
  // Preflight entire exact bounded ranges and write budget before touching any byte.
  for(size_t i=0;i<count;++i){
   auto& e=*chain[i];
   if(e.count>MaxRanges||e.newRows>latest.newRows)return false;
   for(size_t j=0;j<e.count;++j){auto x=e.spans[j];if(!x.n||x.off>e.newRows||x.n>e.newRows-x.off||x.n>latest.newRows/4-writes)return false;writes+=x.n;}
  }
  // Reapply every historical dirty range using the current authoritative source, including
  // all newly appended rows. Duplicate ranges are harmless and bounded by preflight.
  for(size_t i=0;i<count;++i)for(size_t j=0;j<chain[i]->count;++j){auto x=chain[i]->spans[j];std::memcpy(dst+x.off*RowBytes,raw+x.off*RowBytes,x.n*RowBytes);}
  writes*=RowBytes;return true;
 }
 void Publish(const SourceStamp&s,uint64_t rev,Edge e,bool continuation){
  if(!continuation){Reset();}
  if(continuation){e.child=rev;edges[next++%Depth]=e;}
  prior=s;revision=rev;
 }
};
inline thread_local Journal journal;
}
