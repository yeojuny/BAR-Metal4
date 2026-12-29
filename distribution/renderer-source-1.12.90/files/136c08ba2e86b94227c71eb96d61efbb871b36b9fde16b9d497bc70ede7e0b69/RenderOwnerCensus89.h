/* Passive graphical resource evidence only. No registration/owner policy change. */
#pragma once
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "System/Log/ILog.h"
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <exception>

namespace rendering::metal4::owner89 {
inline unsigned long long U(uint64_t x) noexcept{return static_cast<unsigned long long>(x);}
inline bool Enabled()noexcept {static const bool v=[](){auto* e=std::getenv("BAR_QA_RENDER_OWNER_CENSUS89");return e&&e[0]=='1'&&e[1]=='\0';}();return v;}
inline NativeCPUTraceIdentity Job()noexcept{return CaptureNativeCPUPhaseContext().job;}
inline bool Known(const NativeCPUTraceIdentity& k)noexcept{return k.request&&k.job&&k.draw;}
inline bool Active(const NativeCPUTraceIdentity& k)noexcept{return Known(k)&&k.simulation>=300&&k.simulation<=302;}
struct Budget {
 unsigned rows=0,dropped=0,failed=0;bool closed=false;
 bool Admit(const NativeCPUTraceIdentity& k,unsigned cap,const char* family)noexcept{
  if(!Enabled()||!Known(k))return false;
  if(k.simulation>=303&&k.simulation<=311&&!closed&&rows){closed=true;try{LOG("[RenderOwner89] event=close family=%s sim=%lld rows=%u dropped=%u failed=%u",family,(long long)k.simulation,rows,dropped,failed);}catch(...){}}
  if(!Active(k)||closed)return false;
  if(rows>=cap){++dropped;return false;}++rows;return true;
 }
};
struct Scope;
struct Call;
inline thread_local Scope* current=nullptr;
inline thread_local Call* tagged=nullptr;
inline thread_local Budget terrainBudget{};
struct Scope{
 Scope* previous=current;Call* previousTag=tagged;const void* lease=nullptr;
 NativeCPUTraceIdentity job{};uint64_t source=0,draw=0,context=0,submit=0,generation=0,expected=0,actual=0;
 unsigned stage=0,serial=0,deferred=0;uint64_t calls=0,duplicate=0,persistent=0,unique=0,unknown=0,wallNS=0,omitted=0,argCalls=0,argProven=0,argOmitted=0,argRetained=0,argDirect=0,argWallNS=0;bool done=false;
 Scope(const void* l,uint64_t d,uint64_t s,uint64_t c,uint64_t sub,uint64_t gen,unsigned st,bool def,uint64_t n)noexcept{
  current=nullptr;tagged=nullptr;
  if(!Enabled())return;
  job=Job();if(!Active(job)){(void)terrainBudget.Admit(job,64,"terrain");return;}
  if(!terrainBudget.Admit(job,64,"terrain"))return;
  serial=terrainBudget.rows;lease=l;draw=d;source=s;context=c;submit=sub;generation=gen;stage=st;deferred=def;expected=n;
  if(!lease||!source||!context||!submit||!generation||draw!=job.draw){++terrainBudget.failed;return;}
  current=this;
 }
 void Finish(uint64_t n) noexcept{if(current==this){actual=n;done=true;}}
 ~Scope() noexcept{
  if(serial&&current==this){
   if(!done||unknown)++terrainBudget.failed;
   try{LOG("[RenderOwner89] event=terrain serial=%u request=%llu job=%llu draw=%llu sim=%lld lease_ptr=%llu context=%llu submit=%llu source=%llu gen=%llu stage=%u deferred=%u expected=%llu actual=%llu calls=%llu duplicate=%llu persistent=%llu unique=%llu omitted=%llu unknown=%llu wall_ns=%llu arg_calls=%llu arg_proven=%llu arg_omitted=%llu arg_retained=%llu arg_direct=%llu arg_wall_ns=%llu done=%u",
    serial,U(job.request),U(job.job),U(draw),(long long)job.simulation,U(reinterpret_cast<uintptr_t>(lease)),U(context),U(submit),U(source),U(generation),stage,deferred,U(expected),U(actual),U(calls),U(duplicate),U(persistent),U(unique),U(omitted),U(unknown),U(wallNS),U(argCalls),U(argProven),U(argOmitted),U(argRetained),U(argDirect),U(argWallNS),unsigned(done));}catch(...){++terrainBudget.failed;}
  }
  current=previous;tagged=previousTag;
 }
};
struct Call{
 Scope* s=nullptr;Call* previous=tagged;const void* lease=nullptr;
 unsigned result=0;int exceptions=std::uncaught_exceptions();std::chrono::steady_clock::time_point start{};
 explicit Call(const void* l)noexcept{
  tagged=nullptr;
  if(current&&current->lease==l){s=current;lease=l;tagged=this;start=std::chrono::steady_clock::now();}
 }
 void Omitted()noexcept{if(s){if(result)result=5;else result=4;}}
 ~Call()noexcept{
  if(s){
   ++s->calls;
   if(std::uncaught_exceptions()>exceptions||result==0||result>4)++s->unknown;
   else if(result==1)++s->persistent;else if(result==2)++s->duplicate;else if(result==3)++s->unique;else ++s->omitted;
   const auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-start).count();
   if(ns>=0)s->wallNS+=uint64_t(ns);else ++s->unknown;
  }
  tagged=previous;
 }
};
inline bool OmitRepeatedArgumentRetain89()noexcept{
 static const bool enabled=[](){const char*p=std::getenv("BAR_LOCAL_TERRAIN_DUPLICATE_TABLE_RETAIN89");return p&&p[0]=='1'&&p[1]=='\0';}();return enabled;
}
// Pool acquisition originally pushes the exact token then retains its actual
// table. Only the immediately repeated raw append after that owner is optional.
template<class Lease,class Table,class Owners>
inline void RepeatedArgumentRetain(Lease& lease,const Table& table,const Owners& owners,size_t before,bool pooled){
 auto* s=current&&current->lease==&lease?current:nullptr;
 const bool enabled=OmitRepeatedArgumentRetain89();
 if(!enabled&&!s){lease.Retain(table);return;}
 auto start=s?std::chrono::steady_clock::now():std::chrono::steady_clock::time_point{};
 auto prove=[&]{return pooled&&table&&owners.size()>before&&owners.size()-before==1&&owners.back()&&owners.back()->table==table;};
 // OFF timed operation is the actual stock Retain alone. The diagnostic
 // proof is observed after that timed call; ON includes real admission cost.
 if(!enabled){
  lease.Retain(table);
  if(s){const auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-start).count();
   const bool proof=prove();++s->argCalls;s->argProven+=proof;++s->argRetained;s->argDirect+=!pooled;s->argWallNS+=uint64_t(ns);}
  return;
 }
 const bool proof=prove();bool skipped=false;
 if constexpr(requires(Lease& l){l.ValidatePreparationMutation();}){
  if(proof){try{lease.ValidatePreparationMutation();skipped=true;}catch(...){lease.Retain(table);}}
  else lease.Retain(table);
 }else lease.Retain(table);
 if(s){const auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-start).count();++s->argCalls;s->argProven+=proof;s->argOmitted+=skipped;s->argRetained+=!skipped;s->argDirect+=!pooled;s->argWallNS+=uint64_t(ns);}
}
// Only actual preexisting branch outcomes, after the original guard/operation.
inline void Outcome(const void* lease,unsigned result)noexcept{
 if(tagged&&tagged->lease==lease){if(tagged->result)tagged->result=5;else tagged->result=result;}
}
}
