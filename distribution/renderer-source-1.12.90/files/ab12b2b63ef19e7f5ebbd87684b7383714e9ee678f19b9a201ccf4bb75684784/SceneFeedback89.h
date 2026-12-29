#pragma once
#include <atomic>
#include <cstdint>
#include <cmath>
namespace sceneFeedback89 {
// The original feedback handler signals before retirement. Expose the
// duration only for the matching synchronous completion callback. A nested
// retirement restores the previous value and published frame metrics stay
// exactly as before. No new GPU commands, waits, timers, or exported state.
struct DuringRetire {
 static inline thread_local double elapsed = 0;
 double prior;
 explicit DuringRetire(double ms) noexcept : prior(elapsed) {elapsed=ms;}
 ~DuringRetire(){elapsed=prior;}
 DuringRetire(const DuringRetire&)=delete;
 DuringRetire& operator=(const DuringRetire&)=delete;
};
// Only completed, eligible submissions vote on the next scene. Misses,
// resets and bad timestamps fall back to automatic Metal tile dimensions.
class Schedule {
 using U=std::uint64_t;
 std::atomic<U> serial{0},published{0};
public:
 U reserve() noexcept {return serial.fetch_add(1,std::memory_order_relaxed)+1;}
 void clear() noexcept {accept(reserve(),0);}
 bool useRectangle() const noexcept {return (published.load(std::memory_order_acquire)&1)!=0;}
 void accept(U id,double ms) noexcept {
  U old=published.load(std::memory_order_relaxed);
  while(id>(old>>2)){
   const bool valid=std::isfinite(ms)&&ms>0&&ms<1000;
   const bool current=old&1;
   const bool candidate=valid&&ms>(current?6.5:8.25);
   const bool changed=valid&&(candidate!=current);
   const bool first=changed&&!(old&2);
   const U fresh=(id<<2)|(first?2:0)|U(first?current:candidate);
   if(published.compare_exchange_weak(old,fresh,std::memory_order_release,std::memory_order_relaxed))break;
  }
 }
};
}
