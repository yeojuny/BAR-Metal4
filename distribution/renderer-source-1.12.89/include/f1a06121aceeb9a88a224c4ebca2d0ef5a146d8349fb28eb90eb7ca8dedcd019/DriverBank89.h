// Dedicated driver-owned snapshot bank. One global byte counter only (not a device registry).
#pragma once
#include <algorithm>
#include <atomic>
#include <charconv>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <sys/sysctl.h>
namespace rendering::driverbank89 {
inline size_t Budget(){static const size_t n=[]()->size_t{
 auto* v=std::getenv("BAR_NATIVE_GROUND_DECAL_DRIVER_RETIRED_MIB89");if(!v)return 0;
 size_t x=0;auto e=v+std::strlen(v);auto a=std::from_chars(v,e,x);if(a.ec!=std::errc{}||a.ptr!=e||!x||x>SIZE_MAX/(1024u*1024u))return 0;
 uint64_t mem=0;size_t sz=sizeof(mem);if(sysctlbyname("hw.memsize",&mem,&sz,nullptr,0)||sz!=sizeof(mem))return 0;return std::min(size_t(mem/32),x*size_t(1024u*1024u));
 }();return n;}
inline bool Stats(){static const bool y=[](){auto v=std::getenv("BAR_QA_DECAL_DRIVER89_COST");return v&&std::strcmp(v,"1")==0;}();return y;}
struct Sample{size_t certified=0,cap=0;uint64_t serial=0,uses=0,oldDone=0,oldIssued=0,apiNS=0,slot=0;int route=0;};
inline thread_local Sample sample;
inline uint64_t Time(){return std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();}
inline std::atomic<size_t> charged{0};inline std::atomic<uint64_t> nextID{0};
struct Charge{
 size_t n=0;~Charge(){if(n)charged.fetch_sub(n);}
 static std::shared_ptr<Charge> Take(size_t bytes,size_t limit){
  if(!bytes||bytes>limit)return {};auto c=std::make_shared<Charge>();
  auto old=charged.load();while(old<=limit-bytes){if(charged.compare_exchange_weak(old,old+bytes)){c->n=bytes;return c;}}
  return {};
 }
};
struct Ticket{
 std::atomic<uint64_t> issued{0},done{0};
 uint64_t serial=0,uses=0,oldIssued=0,oldDone=0;
 bool Retired()const{auto n=issued.load(std::memory_order_acquire);return n&&n==done.load(std::memory_order_acquire);}
};
template<class T> inline bool Reusable(const std::weak_ptr<T>& readers,const std::shared_ptr<Ticket>& t){
 return readers.expired()&&t&&t->Retired();
}

}
