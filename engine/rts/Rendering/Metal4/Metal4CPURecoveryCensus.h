#pragma once
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
namespace rendering::metal4::cpuRecovery {
enum ID{P01, P03, P04, P07, DS2, Count};
struct Counter {std::atomic<unsigned long long> requests{0},work{0},saved{0},hits{0};};
inline bool Enabled(){static const bool enabled=[](){const auto* v=std::getenv("BAR_NATIVE_CPU_RECOVERY_CENSUS");return v&&std::strcmp(v,"1")==0;}();return enabled;}
inline Counter* All(){
 static Counter* cs=[](){auto* out=new Counter[Count];return out;}();
 return cs;
}
inline void Emit(){const char* names[]={"P01","P03","P04","P07","DS2"};auto* cs=All();
 for(unsigned i=0;i<Count;++i)std::fprintf(stderr,"[CPURecoveryCensus] id=%s requests=%llu work=%llu saved=%llu hits=%llu\n",names[i],cs[i].requests.load(),cs[i].work.load(),cs[i].saved.load(),cs[i].hits.load());
}
inline void Record(ID id,bool work,bool saved,bool hit){
 if(!Enabled())return;
 static const bool installed=[](){std::atexit(Emit);return true;}();(void)installed;
 auto& c=All()[id]; c.requests.fetch_add(1,std::memory_order_relaxed);
 if(work)c.work.fetch_add(1,std::memory_order_relaxed);
 if(saved)c.saved.fetch_add(1,std::memory_order_relaxed);
 if(hit)c.hits.fetch_add(1,std::memory_order_relaxed);
}
inline bool Trial(const char* name){auto* v=std::getenv(name);return v&&std::strcmp(v,"1")==0;}
}
