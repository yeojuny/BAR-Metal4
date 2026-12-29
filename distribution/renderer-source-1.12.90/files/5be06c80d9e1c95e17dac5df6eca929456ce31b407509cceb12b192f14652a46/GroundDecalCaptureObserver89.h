/* Passive exact immutable visual GroundDecal capture attribution.
 * No producer mutation, owner retention, allocation or source scan in early window. */
#pragma once
#include "ChargedDirectCore89.h"
#include <cstdio>
#include <exception>
#include <cstring>
namespace rendering::metal4::chargeddirect89::capture {
inline uint64_t Now() noexcept{return driverbank89::Time();}
inline unsigned long long U(uint64_t x) noexcept{return static_cast<unsigned long long>(x);}
template<class T> inline uint64_t Ptr(const T* p) noexcept{return static_cast<uint64_t>(reinterpret_cast<uintptr_t>(p));}
inline bool OracleQA()noexcept{static const bool b=decalcapacity89::ExactlyOne(std::getenv("BAR_QA_GROUND_DECAL_CHARGED_DIRECT_ORACLE89"));return b;}
struct Stream {uint64_t count=0,reported=0,failed=0,dropped=0;bool closed=false,lateAttempted=false;};
inline Stream& State() noexcept{static thread_local Stream s;return s;}
struct Identity {
 uint64_t source=0,revision=0,rows=0,bytes=0,driver=0,owner=0,block=0,raw=0,epoch=0;
 static Identity From(const decaldriver89::Snapshot& s)noexcept{
  Identity x;if(!s)return x;
  const auto r=decaldriver89::Rows(s);const auto* o=decaldriver89::Owner(s);
  x.source=Ptr(s.get());x.revision=s->revision;x.rows=r.size();x.bytes=r.size_bytes();x.raw=Ptr(r.data());
  if(o){x.driver=1;x.owner=Ptr(o);x.block=Ptr(o->block.get());x.epoch=Ptr(o->epoch.get());}
  return x;
 }
};
inline void Close(uint64_t draw,uint64_t sim)noexcept{
 if(!QA()||!draw||sim<326||sim>333)return;
 auto& s=State();if(s.closed)return;s.closed=true;
 if(std::fprintf(stderr,"[GroundDecalChargedCapture89] event=close draw=%llu sim=%llu count=%llu reported=%llu failed=%llu dropped=%llu\n",U(draw),U(sim),U(s.count),U(s.reported),U(s.failed),U(s.dropped))<0)++s.failed;
}
struct Observation {
 Identity prior{},out{};BrokerFacts broker{};driverbank89::Sample sample{};
 uint64_t draw=0,sim=0,ordinal=0,enabled=0,rows=0,bytes=0,replace=0,changed=0,writable=0,published=0,vector_route=0,vector_bytes=0,clone_bytes=0,full_bytes=0,dirty_spans=0,dirty_rows=0,dirty_bytes=0,dirty_hash=0,dirty_first=0,dirty_last=0,dirty_zero=0,dirty_ordered=1,type_meta=0,type_known=0,type_all=0,type_route=0,type_scanned=0;
 uint64_t whole_begin_ns=0,whole_end_ns=0,make_begin_ns=0,make_end_ns=0,object_begin_ns=0,object_end_ns=0,vector_begin_ns=0,vector_end_ns=0,metadata_begin_ns=0,metadata_end_ns=0,copy_begin_ns=0,copy_end_ns=0,full_ns=0,clone_ns=0,dirty_begin_ns=0,dirty_end_ns=0,revalidate_begin_ns=0,revalidate_end_ns=0,seal_begin_ns=0,seal_end_ns=0,publish_begin_ns=0,publish_end_ns=0,reset_begin_ns=0,reset_end_ns=0,first_write_ns=0,last_write_ns=0,charged_after_make=0;
 bool active=false,late=false,oracle_ok=true,oracle_report=false;
 uint64_t oracle_cursor=0,oracle_untouched=0,oracle_dirty=0,oracle_full=0;
 int uncaught=0;
 explicit Observation(uint64_t d,uint64_t s)noexcept:draw(d),sim(s),uncaught(std::uncaught_exceptions()){
  if(!QA()||!d||s<295||s>325)return;auto& q=State();ordinal=++q.count;active=ordinal<=512&&!q.closed;
  if(active){enabled=Product();whole_begin_ns=Now();}else ++q.dropped;
 }
 Observation(const Observation&)=delete;Observation&operator=(const Observation&)=delete;
 explicit operator bool()const noexcept{return active;}
 void SetPrior(const decaldriver89::Snapshot& s,size_t n,bool rep)noexcept{
  prior=Identity::From(s);out=prior;rows=n;bytes=n*RowBytes;replace=rep;
 }
 void MakeDone(bool write)noexcept{
  make_end_ns=Now();writable=write;sample=driverbank89::sample;broker=brokerFacts;charged_after_make=driverbank89::charged.load(std::memory_order_relaxed);
  // A natural first changed medium capture. BASE original CPU vector, ON
  // actual charge/ticket-backed admitted driver allocation only.
  const bool shape=broker.medium&&bytes>8*MiB&&bytes<=64*MiB;
  const bool route=enabled?(write&&(sample.route==1||sample.route==2)&&sample.serial&&sample.uses):!write;
  if(OracleQA()&&sim>=315&&sim<=325&&shape&&route&&!State().lateAttempted&&!oracleRevision.load(std::memory_order_acquire)){State().lateAttempted=true;late=true;}
 }
 void VectorBegin()noexcept{
  vector_begin_ns=Now();vector_route=writable?0:(replace?1:(prior.driver?3:2));
  if(vector_route){vector_bytes=bytes;first_write_ns=vector_begin_ns;}
 }
 void CopyBegin()noexcept{copy_begin_ns=Now();if(writable)first_write_ns=copy_begin_ns;}
 void Span(size_t off,size_t n,const std::byte* dst,const void* live,const decaldriver89::View& previous)noexcept{
  if(!dirty_spans){dirty_first=off;dirty_hash=1469598103934665603ULL;}
  if(dirty_spans&&off<dirty_last)dirty_ordered=0;
  ++dirty_spans;dirty_rows+=n;dirty_bytes+=n*RowBytes;if(!n)++dirty_zero;
  dirty_hash=(dirty_hash^uint64_t(off))*1099511628211ULL;
  dirty_hash=(dirty_hash^uint64_t(n))*1099511628211ULL;dirty_last=off+n;
  if(!late||replace)return;
  if(off<oracle_cursor||off>rows||n>rows-off||previous.size()!=rows||!dst||!live){oracle_ok=false;return;}
  const size_t gap=(off-oracle_cursor)*RowBytes;
  const auto* prev=static_cast<const std::byte*>(previous.data());
  const auto* raw=static_cast<const std::byte*>(live);
  if(gap){oracle_ok&=std::memcmp(dst+oracle_cursor*RowBytes,prev+oracle_cursor*RowBytes,gap)==0;oracle_untouched+=gap;}
  if(n){oracle_ok&=std::memcmp(dst+off*RowBytes,raw+off*RowBytes,n*RowBytes)==0;oracle_dirty+=n*RowBytes;}
  oracle_cursor=off+n;
 }
 void OracleFinish(const std::byte* dst,const void* live,const decaldriver89::View& previous)noexcept{
  if(!late)return;
  if(!dst||!live||!bytes){oracle_ok=false;return;}
  if(replace){oracle_ok=std::memcmp(dst,live,bytes)==0;oracle_full=bytes;return;}
  if(previous.size()!=rows||oracle_cursor>rows){oracle_ok=false;return;}
  const size_t n=(rows-oracle_cursor)*RowBytes;
  if(n){oracle_ok&=std::memcmp(dst+oracle_cursor*RowBytes,static_cast<const std::byte*>(previous.data())+oracle_cursor*RowBytes,n)==0;oracle_untouched+=n;}
  oracle_ok=oracle_ok&&oracle_untouched+oracle_dirty==bytes&&oracle_dirty==dirty_bytes&&dirty_ordered;
 }
 void Finish(const decaldriver89::Snapshot& s)noexcept{
  out=Identity::From(s);published=1;whole_end_ns=Now();
  if(late){uint64_t expected=0;oracle_report=oracleRevision.compare_exchange_strong(expected,out.revision,std::memory_order_release,std::memory_order_relaxed);if(!oracle_report)oracle_ok=false;}
 }
 ~Observation()noexcept{
  if(!active)return;auto& state=State();
  if(std::uncaught_exceptions()!=uncaught||(changed&&!published)){++state.failed;return;}
  if(!whole_end_ns)whole_end_ns=Now();
  const char* window=sim<300?"warm":sim<=310?"early":sim<315?"gap":"late";
  if(std::fprintf(stderr,"[GroundDecalChargedCapture89] event=source draw=%llu sim=%llu window=%s ordinal=%llu enabled=%llu rows=%llu bytes=%llu replace=%llu changed=%llu writable=%llu published=%llu source=%llu revision=%llu source_rows=%llu source_bytes=%llu driver=%llu owner=%llu block=%llu raw=%llu epoch=%llu prior_source=%llu prior_revision=%llu prior_rows=%llu prior_bytes=%llu prior_driver=%llu prior_owner=%llu prior_block=%llu prior_raw=%llu prior_epoch=%llu vector_route=%llu vector_bytes=%llu clone_bytes=%llu full_bytes=%llu dirty_spans=%llu dirty_rows=%llu dirty_bytes=%llu dirty_hash=%llu dirty_first=%llu dirty_last=%llu dirty_zero=%llu dirty_ordered=%llu type_meta=%llu type_known=%llu type_all=%llu type_route=%llu type_scanned=%llu whole_begin_ns=%llu whole_end_ns=%llu make_begin_ns=%llu make_end_ns=%llu object_begin_ns=%llu object_end_ns=%llu vector_begin_ns=%llu vector_end_ns=%llu metadata_begin_ns=%llu metadata_end_ns=%llu copy_begin_ns=%llu copy_end_ns=%llu full_ns=%llu clone_ns=%llu dirty_begin_ns=%llu dirty_end_ns=%llu revalidate_begin_ns=%llu revalidate_end_ns=%llu seal_begin_ns=%llu seal_end_ns=%llu publish_begin_ns=%llu publish_end_ns=%llu reset_begin_ns=%llu reset_end_ns=%llu first_write_ns=%llu last_write_ns=%llu sample_route=%llu sample_cap=%llu sample_serial=%llu sample_uses=%llu sample_old_issued=%llu sample_old_done=%llu sample_api_ns=%llu sample_slot=%llu sample_certified=%llu charged_after_make=%llu medium=%llu pressure=%llu working_set=%llu allocated=%llu device_max=%llu budget=%llu limit=%llu certified=%llu requested=%llu want=%llu charge_before=%llu charge_after=%llu broker_route=%llu physical=%llu serial=%llu uses=%llu old_issued=%llu old_done=%llu slot=%llu medium_no_uncharged=%llu late=%llu\n",
    U(draw),U(sim),window,U(ordinal),U(enabled),U(rows),U(bytes),U(replace),U(changed),U(writable),U(published),U(out.source),U(out.revision),U(out.rows),U(out.bytes),U(out.driver),U(out.owner),U(out.block),U(out.raw),U(out.epoch),U(prior.source),U(prior.revision),U(prior.rows),U(prior.bytes),U(prior.driver),U(prior.owner),U(prior.block),U(prior.raw),U(prior.epoch),U(vector_route),U(vector_bytes),U(clone_bytes),U(full_bytes),U(dirty_spans),U(dirty_rows),U(dirty_bytes),U(dirty_hash),U(dirty_first),U(dirty_last),U(dirty_zero),U(dirty_ordered),U(type_meta),U(type_known),U(type_all),U(type_route),U(type_scanned),U(whole_begin_ns),U(whole_end_ns),U(make_begin_ns),U(make_end_ns),U(object_begin_ns),U(object_end_ns),U(vector_begin_ns),U(vector_end_ns),U(metadata_begin_ns),U(metadata_end_ns),U(copy_begin_ns),U(copy_end_ns),U(full_ns),U(clone_ns),U(dirty_begin_ns),U(dirty_end_ns),U(revalidate_begin_ns),U(revalidate_end_ns),U(seal_begin_ns),U(seal_end_ns),U(publish_begin_ns),U(publish_end_ns),U(reset_begin_ns),U(reset_end_ns),U(first_write_ns),U(last_write_ns),U(sample.route),U(sample.cap),U(sample.serial),U(sample.uses),U(sample.oldIssued),U(sample.oldDone),U(sample.apiNS),U(sample.slot),U(sample.certified),U(charged_after_make),U(broker.medium),U(broker.pressure),U(broker.working_set),U(broker.allocated),U(broker.device_max),U(broker.budget),U(broker.limit),U(broker.certified),U(broker.requested),U(broker.want),U(broker.charge_before),U(broker.charge_after),U(broker.route),U(broker.physical),U(broker.serial),U(broker.uses),U(broker.old_issued),U(broker.old_done),U(broker.slot),U(broker.medium_no_uncharged),U(late))<0)++state.failed;else ++state.reported;
  if(late){
   if(std::fprintf(stderr,"[GroundDecalChargedCapture89] event=oracle draw=%llu sim=%llu source=%llu revision=%llu rows=%llu bytes=%llu driver=%llu raw=%llu replace=%llu prior_source=%llu prior_revision=%llu prior_raw=%llu full=%llu untouched=%llu dirty=%llu copied_dirty=%llu literal_equal=%llu claimed=%llu\n",U(draw),U(sim),U(out.source),U(out.revision),U(out.rows),U(out.bytes),U(out.driver),U(out.raw),U(replace),U(prior.source),U(prior.revision),U(prior.raw),U(oracle_full),U(oracle_untouched),U(oracle_dirty),U(dirty_bytes),U(oracle_ok),U(oracle_report))<0)++state.failed;
  }
 }
};
} // namespace rendering::metal4::chargeddirect89::capture
