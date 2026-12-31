#pragma once
// Private audited low4 TYPE producer descriptor. NOT a general dirty-byte proof.
// Registry entries exist only for actual native handler lifetimes. Never share
// latest type evidence with another capture, storage identity or epoch.
#include "DriverTypeCore89.h"
#include <atomic>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <new>
#include <thread>
#include <unordered_map>
namespace rendering::originaltypesource89 {
using drivertypecore89::Evidence;using drivertypecore89::All;
inline bool Enabled()noexcept{static const bool v=[](){auto p=std::getenv("BAR_NATIVE_GROUND_DECAL_TYPE_SOURCE89");return p&&std::strcmp(p,"1")==0;}();return v;}
struct Stamp {
 const void* capture=nullptr;const void* vector=nullptr;const void* raw=nullptr;
 size_t rows=0;uint64_t epoch=0,seq=0;std::thread::id thread{};Evidence ev{};
 bool Registered()const noexcept{return capture&&vector&&epoch&&seq;}
};
struct Entry {
 const void* vector=nullptr;size_t rows=0;uint64_t epoch=0,seq=1;std::thread::id thread{};
 Evidence ev{};
};
class Registry {
 std::mutex mutex;
 std::unordered_map<const void*,Entry> data;uint64_t nextEpoch=0;
 std::atomic<bool> poisoned{false};
 static bool Advance(Entry& e)noexcept{
  if(!e.seq||e.seq==UINT64_MAX){e.seq=0;e.ev={};return false;}++e.seq;return true;
 }
 public:
 void Register(const void* key,const void* vector,size_t n,Evidence e)noexcept{
  if(!key||!vector||poisoned)return;
  try{
   std::lock_guard l(mutex);
   if(nextEpoch==UINT64_MAX){poisoned=true;return;}
   if(e.known&&e.row!=All&&e.row>=n)e={};
   data.insert_or_assign(key,Entry{vector,n,++nextEpoch,1,std::this_thread::get_id(),e});
  }catch(...){poisoned=true;}
 }
 void Forget(const void* key)noexcept{
  if(!key||poisoned)return;
  try{std::lock_guard l(mutex);data.erase(key);}catch(...){poisoned=true;}
 }
 void Invalidate(const void* key,const void* vector,size_t n)noexcept{
  if(poisoned)return;
  try{std::lock_guard l(mutex);auto it=data.find(key);if(it==data.end())return;
   auto& e=it->second;Advance(e);e.ev={};if(e.vector==vector)e.rows=n;
  }catch(...){poisoned=true;}
 }
 void Append(const void* key,const void* vector,size_t n,bool track)noexcept{
  if(poisoned)return;
  try{std::lock_guard l(mutex);auto it=data.find(key);if(it==data.end())return;
   auto& e=it->second;const bool step=e.rows<SIZE_MAX&&n==e.rows+1&&e.vector==vector&&e.thread==std::this_thread::get_id();
   if(!Advance(e)||!step)e.ev={};
   if(e.vector!=vector)return;e.rows=n;
   if(e.ev.known&&e.ev.row==All&&!track)e.ev.row=n-1;
  }catch(...){poisoned=true;}
 }
 Stamp Begin(const void* key,const void* vector,const void* raw,size_t n)noexcept{
  if(poisoned)return {};
  try{std::lock_guard l(mutex);auto it=data.find(key);if(it==data.end())return {};
   auto& e=it->second;const auto tid=std::this_thread::get_id();
   if(e.vector!=vector||!e.seq)return {};
   if(e.rows!=n||e.thread!=tid){Advance(e);e.ev={};e.rows=n;e.thread=tid;}
   return {key,vector,raw,n,e.epoch,e.seq,tid,e.ev};
  }catch(...){poisoned=true;return {};}
 }
 bool Current(const Stamp& s)noexcept{
  if(poisoned||!s.Registered()||s.thread!=std::this_thread::get_id())return false;
  try{std::lock_guard l(mutex);auto it=data.find(s.capture);if(it==data.end())return false;
   const auto& e=it->second;
   return e.vector==s.vector&&e.rows==s.rows&&e.epoch==s.epoch&&e.seq==s.seq&&e.thread==s.thread&&e.ev.known==s.ev.known&&e.ev.row==s.ev.row;
  }catch(...){poisoned=true;return false;}
 }
 // Re-seed ONLY from the actual full live raw bytes copied by this publication,
 // never from previous+dirty stock output or a retired slot's previous bytes.
 bool Seed(const Stamp& s,Evidence exact)noexcept{
  if(poisoned||!s.Registered()||s.thread!=std::this_thread::get_id()||!exact.known||(exact.row!=All&&exact.row>=s.rows))return false;
  try{std::lock_guard l(mutex);auto it=data.find(s.capture);if(it==data.end())return false;
   auto& e=it->second;
   if(e.vector!=s.vector||e.rows!=s.rows||e.epoch!=s.epoch||e.seq!=s.seq||e.thread!=s.thread||!Advance(e))return false;
   e.ev=exact;return true;
  }catch(...){poisoned=true;return false;}
 }
};
inline Registry* Bank()noexcept{static Registry* p=[]() noexcept ->Registry*{try{return new Registry;}catch(...){return nullptr;}}();return p;}
inline void Register(const void* key,const void* vector,size_t rows,Evidence e)noexcept{if(Enabled())if(auto* b=Bank())b->Register(key,vector,rows,e);}
inline void Forget(const void* key)noexcept{if(Enabled())if(auto* b=Bank())b->Forget(key);}
inline void Invalidate(const void* key,const void* vector,size_t rows)noexcept{if(Enabled())if(auto* b=Bank())b->Invalidate(key,vector,rows);}
inline void Append(const void* key,const void* vector,size_t rows,bool track)noexcept{if(Enabled())if(auto* b=Bank())b->Append(key,vector,rows,track);}
inline Stamp Start(const void* key,const void* vector,const void* raw,size_t rows)noexcept{if(Enabled())if(auto* b=Bank())return b->Begin(key,vector,raw,rows);return {};}
struct Scope {
 inline static thread_local const Stamp* active=nullptr;
 Stamp stamp;const Stamp* prior;
 explicit Scope(Stamp v):stamp(v),prior(active){active=&stamp;}
 ~Scope(){active=prior;}
 Scope(const Scope&)=delete;Scope&operator=(const Scope&)=delete;
};
inline const Stamp* Match(const void* key,const void* vector,const void* raw,size_t rows)noexcept{
 if(!Enabled()||!Scope::active)return nullptr;
 const auto* s=Scope::active;
 if(s->capture!=key||s->vector!=vector||s->raw!=raw||s->rows!=rows)return nullptr;
 if(auto* b=Bank();b&&b->Current(*s))return s;return nullptr;
}
inline bool Seed(const Stamp& s,Evidence e)noexcept{if(auto* b=Bank())return b->Seed(s,e);return false;}
}
