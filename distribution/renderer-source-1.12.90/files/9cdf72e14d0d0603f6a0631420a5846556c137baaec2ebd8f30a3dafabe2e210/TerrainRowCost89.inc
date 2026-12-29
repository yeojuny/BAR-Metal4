/* Included only in private NativeTerrainSourceData.cpp namespace. No new row owner. */
bool RowCost89()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_QA_TERRAIN_ROW_COST89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
bool RowAddressProduct89()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_LOCAL_TERRAIN_ROW_ADDRESS89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
struct RowCostProbe89 {
 uint64_t serial=0,draw=0,request=0,simulation=0,context=0,history=0,firstSeq=0,lastSeq=0,calls=0,misses=0,elapsed=0,dropped=0,failed=0,admitted=0,completed=0;unsigned records=0;bool closed=false;
 uint64_t oracleDraw=0,oracleRequest=0,oracleSim=0,oracleContext=0,oracleHistory=0,oracleFirstSeq=0,oracleLastSeq=0,oracleCalls=0,oracleChecks=0,oracleOld=0,oracleNew=0,oracleMismatch=0,oracleMissRows=0,oracleDropped=0,oracleAdmitted=0,oracleFailed=0;
 bool oracleDone=false,lateFailurePending=false;uint64_t lateDraw=0,lateRequest=0,lateSim=0;
 RowCostProbe89()noexcept{static std::atomic<uint64_t> next{0};serial=++next;}
 void RetryLateFailure()noexcept{
  if(!lateFailurePending)return;using U=unsigned long long;
  try{LOG("[TerrainRowCost89] event=late_failure thread=%llu draw=%llu request=%llu sim=%llu",U(serial),U(lateDraw),U(lateRequest),U(lateSim));lateFailurePending=false;}catch(...){}
 }
 void LateFailure(uint64_t d,uint64_t req,uint64_t sim)noexcept{
  lateFailurePending=true;lateDraw=d;lateRequest=req;lateSim=sim;RetryLateFailure();
 }
 void BeginCost(uint64_t d,uint64_t req,uint64_t sim)noexcept {
  ++admitted;if(closed){++failed;LateFailure(d,req,sim);}
 }
 void ValidationFailure(bool cost,bool oracle)noexcept{if(cost)++failed;if(oracle)++oracleFailed;}
 // Separate first actual ON-arm incoming draw after direct cost window.
 // Baseline never records extra row addresses and never runs this oracle.
 bool WantOracle(uint64_t d,uint64_t req,uint64_t sim,uint64_t ctx,uint64_t hist,uint64_t seq)noexcept{
  if(oracleDone){
   if(d==oracleDraw&&req==oracleRequest&&sim==oracleSim)LateFailure(d,req,sim);
   return false;}
  if(!oracleDraw){oracleDraw=d;oracleRequest=req;oracleSim=sim;oracleContext=ctx;oracleHistory=hist;oracleFirstSeq=seq;}
  if(d!=oracleDraw||req!=oracleRequest||sim!=oracleSim)return false;
  if(ctx!=oracleContext||hist!=oracleHistory||(oracleCalls&&seq<oracleLastSeq)||oracleCalls>=1024){++oracleDropped;return false;}
  ++oracleAdmitted;return true;
 }
 void OracleAdd(uint64_t seq,uint32_t mask,uint64_t checks,uint64_t oldHits,uint64_t newHits,uint64_t mismatch)noexcept{
  oracleLastSeq=seq;++oracleCalls;oracleMissRows+=std::popcount(mask);oracleChecks+=checks;oracleOld+=oldHits;oracleNew+=newHits;oracleMismatch+=mismatch;
 }
 void MaybeOracleFlush(uint64_t d,uint64_t req,uint64_t sim)noexcept{
  if(!oracleDraw||oracleDone||!d||!req||d<=oracleDraw||req<=oracleRequest||sim<oracleSim)return;oracleDone=true;using U=unsigned long long;
  try{LOG("[TerrainRowCost89] event=oracle thread=%llu draw=%llu request=%llu sim=%llu context=%llu history=%llu first_seq=%llu last_seq=%llu calls=%llu checks=%llu old_hits=%llu new_hits=%llu mismatches=%llu miss_rows=%llu dropped=%llu admitted=%llu failed=%llu close_draw=%llu close_request=%llu close_sim=%llu",U(serial),U(oracleDraw),U(oracleRequest),U(oracleSim),U(oracleContext),U(oracleHistory),U(oracleFirstSeq),U(oracleLastSeq),U(oracleCalls),U(oracleChecks),U(oracleOld),U(oracleNew),U(oracleMismatch),U(oracleMissRows),U(oracleDropped),U(oracleAdmitted),U(oracleFailed),U(d),U(req),U(sim));}catch(...){}
 }
 void Flush()noexcept{
  if(!calls)return;
  if(records>=64){dropped+=calls;}else{
   ++records;using U=unsigned long long;
   try{LOG("[TerrainRowCost89] event=rows thread=%llu record=%u draw=%llu request=%llu sim=%llu context=%llu history=%llu first_seq=%llu last_seq=%llu calls=%llu miss_rows=%llu validation_ns=%llu address=%u oracle=%u",
    U(serial),records,U(draw),U(request),U(simulation),U(context),U(history),U(firstSeq),U(lastSeq),U(calls),U(misses),U(elapsed),unsigned(RowAddressProduct89()),unsigned(RowOracle89()));}catch(...){++failed;}
  }
  calls=misses=elapsed=0;
 }
 void Add(uint64_t d,uint64_t req,uint64_t sim,uint64_t ctx,uint64_t hist,uint64_t seq,uint32_t mask,int64_t ns)noexcept{
  ++completed;if(closed){LateFailure(d,req,sim);return;}
  if(calls&&(draw!=d||request!=req||simulation!=sim||context!=ctx||history!=hist||seq<lastSeq))Flush();
  if(records>=64){++dropped;return;}
  if(!calls){draw=d;request=req;simulation=sim;context=ctx;history=hist;firstSeq=seq;}
  lastSeq=seq;++calls;misses+=std::popcount(mask);if(ns<0)++failed;else elapsed+=uint64_t(ns);
 }
 void Close(uint64_t d,uint64_t req,uint64_t sim)noexcept{
  if(closed)return;Flush();closed=true;using U=unsigned long long;
  try{LOG("[TerrainRowCost89] event=close thread=%llu records=%u dropped=%llu failed=%llu admitted=%llu completed=%llu close_draw=%llu close_request=%llu close_sim=%llu",U(serial),records,U(dropped),U(failed),U(admitted),U(completed),U(d),U(req),U(sim));}catch(...){++failed;}
 }
};
