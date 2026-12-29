#include <QuartzCore/QuartzCore.h>
#include "Metal4PublishedRequestCache.h"
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4RuntimeNative.h"
#include "CommonPrepDepth89.h"
#include "RenderOwnerCensus89.h"
#include "Metal4PersistentResidencyIntervention.h"
#include "Metal4TransientUpload177.h"
#include "Metal4FrameResources.h"
#include "Rendering/Backend/NativeGameFrameLimit.h"
#include "Metal4RankAtlasBorrow.h"
#include "Rendering/Backend/NativePreparationTrace.h"
#include "Rendering/Backend/NativeSubmissionTrace.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include "Rendering/Backend/NativeLeaseRetirementPolicy.h"
#include <atomic>
#include <cstdlib>
#ifdef RECOIL_METAL4_LIVE_SCENE
#include "System/Log/ILog.h"
#endif
#include <cmath>

#include <cmath>
#include "Metal4AssetRenderer.h"
#include <filesystem>
#include <limits>
#include <memory>
#include <stdexcept>
#include <string_view>
#include <utility>

#include "Metal4DeferredResidencyOwners.inc"
#include "Metal4TerrainUniformRelease220.inc"
#include "Metal4FrameOverlapProbe.inc"

@implementation M4PersistentResidencySnapshot
@end

@implementation M4TransientUploadLifetime177
@end

#include "SceneFeedback89.h"
namespace rendering::metal4 {
#include "OwnerGraphPinRuntime89.inc"
void ClearMRTExtra89(const Runtime* context)noexcept;
void ClearShadowExtra89(const Runtime* context)noexcept;

TransientUploadPool177::~TransientUploadPool177()
{
#ifdef RECOIL_METAL4_LIVE_SCENE
 if(requests)LOG("[NativeTransientUpload177] family=%s requests=%llu reused=%llu created=%llu fallback=%llu uploaded_bytes=%llu cached_count=%zu cached_bytes=%zu peak_cached_count=%zu peak_cached_bytes=%zu scope=owner_lifetime",
  family,(unsigned long long)requests,(unsigned long long)reused,
  (unsigned long long)created,(unsigned long long)fallbacks,
  (unsigned long long)uploadedBytes,storage.CachedCount(),storage.CachedBytes(),peakCachedCount,peakCachedBytes);
#endif
}

namespace {
std::uint64_t SubmissionTraceNow() noexcept {
 return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
  std::chrono::steady_clock::now().time_since_epoch()).count());
}
struct SubmissionTraceState {
 const bool enabled=[] {
#ifdef RECOIL_METAL4_LIVE_SCENE
  const auto* value=std::getenv("BAR_NATIVE_SUBMISSION_TRACE");
  return value && value[0]=='1' && value[1]=='\0';
#else
  return false;
#endif
 }();
 std::atomic<bool> finished{false};
 std::mutex mutex;
 NativeSubmissionTraceBudget budget;
};
SubmissionTraceState& SubmissionTrace() {static SubmissionTraceState state;return state;}
struct SubmissionTraceLease {
 const void* owner=nullptr;
 bool active=false,encoding=false;
 std::uint64_t lease=0,encode=0,deadline=0;
 std::uint64_t drawableBegin=0,drawableEnd=0;
 bool drawableStarted=false,drawableCompleted=false,drawableInvalid=false;
};
thread_local SubmissionTraceLease submissionTraceLease;

void BeginSubmissionTraceLease(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return;
 auto& trace=submissionTraceLease;trace={};trace.owner=owner;
 if(state.finished.load(std::memory_order_relaxed))return;
 try {
  const auto now=SubmissionTraceNow();std::lock_guard<std::mutex> lock(state.mutex);
  if(!state.budget.Open(now)||state.budget.tickets>=NativeSubmissionTraceBudget::MaxRecords){state.finished=true;return;}
  trace.active=true;trace.lease=now;trace.deadline=state.budget.Deadline();
 } catch(...) {state.finished=true;}
}
void EndSubmissionTraceLease(const void* owner) noexcept {
 if(!SubmissionTrace().enabled)return;
 if(submissionTraceLease.owner==owner)submissionTraceLease={};
}
void BeginSubmissionTraceEncoding(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return;
 auto& trace=submissionTraceLease;if(trace.owner!=owner||!trace.active)return;
 if(state.finished.load(std::memory_order_relaxed)){trace.active=false;return;}
 const auto now=SubmissionTraceNow();
 if(now>=trace.deadline){trace.active=false;return;}
 trace.encode=now;trace.encoding=true;
}
NativeSubmissionTraceSample BeginSubmissionTraceSubmit(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return {};
 auto& trace=submissionTraceLease;
 if(trace.owner!=owner||!trace.active||!trace.encoding)return {};
 if(state.finished.load(std::memory_order_relaxed)){trace.active=false;return {};}
 try {
  const auto now=SubmissionTraceNow();std::lock_guard<std::mutex> lock(state.mutex);
  if(!state.budget.TakeSample(now)){state.finished=true;trace.active=false;return {};}
  return {true,trace.deadline,trace.lease,trace.encode,now,
   trace.drawableStarted&&trace.drawableCompleted&&!trace.drawableInvalid,trace.drawableBegin,trace.drawableEnd};
 } catch(...) {state.finished=true;return {};}
}
std::uint64_t SubmissionTraceStamp(const NativeSubmissionTraceSample& sample) noexcept {
 return sample.active?SubmissionTraceNow():0;
}
bool SubmissionTraceWantsGPU(const NativeSubmissionTraceSample& sample) noexcept {
 return sample.active && SubmissionTraceNow()<sample.deadline;
}
void RestartSubmissionTraceRequest(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return;
 auto& trace=submissionTraceLease;if(trace.owner!=owner||!trace.active)return;
 trace.encoding=false;
 trace.drawableBegin=trace.drawableEnd=0;
 trace.drawableStarted=trace.drawableCompleted=trace.drawableInvalid=false;
 if(state.finished.load(std::memory_order_relaxed)){trace.active=false;return;}
 // A lease may submit more than once. Start its next request after this
 // submission's reset and diagnostic output, not at the old lease start.
 trace.lease=SubmissionTraceNow();trace.active=trace.lease<trace.deadline;
}
void FinishSubmissionTrace(const NativeSubmissionTraceSample& sample,std::uint64_t submitted,
 std::uint64_t eventDone,std::uint64_t feedbackDone,std::uint64_t event,std::uint64_t frame,
 bool drawable,double gpuStart,double gpuEnd,std::uint64_t cleanupDone=0) noexcept
{
 if(!sample.active)return;
 auto& state=SubmissionTrace();
 try {
  char text[768];const auto length=FormatNativeSubmissionTrace(text,sizeof(text),sample,
   submitted,eventDone,feedbackDone,event,frame,drawable,gpuStart,gpuEnd,cleanupDone);
  if(!length)return;
  const auto now=SubmissionTraceNow();std::lock_guard<std::mutex> lock(state.mutex);
  // Match the existing trace's conservative allowance for the engine logger's
  // timestamp/frame prefix. Diagnostic output never changes render results.
  if(!state.budget.TakeRecord(now,length+160)){state.finished=true;return;}
#ifdef RECOIL_METAL4_LIVE_SCENE
  LOG("%s",text);
#endif
 } catch(...) {state.finished=true;}
}
} // namespace

void BeginNativeSubmissionTraceDrawable(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return;
 auto& trace=submissionTraceLease;if(trace.owner!=owner||!trace.active)return;
 if(trace.encoding||trace.drawableStarted){trace.drawableInvalid=true;return;}
 if(state.finished.load(std::memory_order_relaxed))return;
 trace.drawableBegin=SubmissionTraceNow();trace.drawableStarted=true;
}
void EndNativeSubmissionTraceDrawable(const void* owner) noexcept {
 auto& state=SubmissionTrace();if(!state.enabled)return;
 auto& trace=submissionTraceLease;if(trace.owner!=owner||!trace.active)return;
 if(trace.encoding||!trace.drawableStarted||trace.drawableCompleted){trace.drawableInvalid=true;return;}
 if(state.finished.load(std::memory_order_relaxed))return;
 trace.drawableEnd=SubmissionTraceNow();trace.drawableCompleted=true;
}


#include "Metal4PreparationTrace.inc"

// BEGIN NATIVE_CPU_PHASE_RUNTIME
namespace {
struct CPUPhaseTraceState {
 const bool enabled=[] {
#ifdef RECOIL_METAL4_LIVE_SCENE
  const auto* value=std::getenv("BAR_NATIVE_FRAME_TRACE");
  return value && value[0]=='1' && value[1]=='\0';
#else
  return false;
#endif
 }();
 const std::int64_t first=[] {const auto* p=std::getenv("BAR_NATIVE_FRAME_TRACE_START_SIM");return p?std::strtoll(p,nullptr,10):0;}();
 const std::int64_t last=[] {const auto* p=std::getenv("BAR_NATIVE_FRAME_TRACE_END_SIM");return p?std::strtoll(p,nullptr,10):std::numeric_limits<long long>::max();}();
 const bool bufferedWindow=first>0&&last>=first&&last<std::numeric_limits<long long>::max();
 std::atomic<bool> collectionClosed{false};
 std::atomic<bool> finished{false};
 std::atomic<std::uint64_t> ids{0},requests{0},jobs{0},leases{0};
 std::mutex mutex;
 NativeSubmissionTraceBudget budget;
};
CPUPhaseTraceState& CPUPhaseTrace() {static CPUPhaseTraceState state;return state;}
struct CPUPhaseSlot {const void* owner=nullptr;NativeCPUPhaseSample sample;NativeCPUPhaseBuffer* buffer=nullptr;};
struct CPUPhaseStack {
 std::array<CPUPhaseSlot,16> slots{};
 std::uint64_t loopOrdinal=0;
 bool captureLoop=false;
 std::uint64_t inheritedParent=0;
 std::array<std::uint64_t,unsigned(NativeCPUPhaseKind::Count)> previous{};
 unsigned depth=0;
 NativeCPUPhaseContext context{};
 std::array<std::shared_ptr<NativeCPUPhaseBuffer>,128> joined{};
};
thread_local CPUPhaseStack cpuPhaseStack;
bool CPUPhaseEnabled(std::int64_t frame) noexcept {
 auto& state=CPUPhaseTrace();
 return state.enabled&&!state.collectionClosed.load(std::memory_order_relaxed)&&!state.finished.load(std::memory_order_relaxed)&&frame>0&&frame>=state.first&&frame<=state.last;
}
// The caller is outside request/cache locks. The shared budget includes buffer
// manifests, so an incomplete chain is recognizable even if a cap cuts it off.
bool EmitCPUPhaseText(CPUPhaseTraceState& state,std::uint64_t now,const char* text,std::size_t length,bool ticket=false) {
 if(!length)return true;
 if((!ticket&&!state.budget.TakeSample(now))||!state.budget.TakeRecord(now,length+160)){state.finished=true;return false;}
#ifdef RECOIL_METAL4_LIVE_SCENE
 LOG("%s",text);
#endif
 return true;
}
} // namespace

NativeCPUPhaseContext CaptureNativeCPUPhaseContext() noexcept {
 auto context=cpuPhaseStack.context;
 context.parent=cpuPhaseStack.depth?cpuPhaseStack.slots[cpuPhaseStack.depth-1].sample.id:cpuPhaseStack.inheritedParent;
 context.sampled=cpuPhaseStack.captureLoop;
 return context;
}
NativeCPUPhaseContextScope::NativeCPUPhaseContextScope(NativeCPUPhaseContext context) noexcept {
 auto& stack=cpuPhaseStack;
 if(stack.depth)return;
 previous=CaptureNativeCPUPhaseContext();installed=true;
 stack.context=context;stack.inheritedParent=context.parent;stack.captureLoop=context.sampled;
}
NativeCPUPhaseContextScope::~NativeCPUPhaseContextScope() {
 if(!installed)return;
 auto& stack=cpuPhaseStack;
 stack.context=previous;stack.inheritedParent=previous.parent;stack.captureLoop=previous.sampled;
}
namespace {
void EmitDeferredCPUPhaseBuffers() noexcept {
 // Only the main CGame boundary calls this, after the bounded attribution
 // window has closed. These owners contain diagnostic records only.
 const auto start=SubmissionTraceNow();std::size_t buffers=0;
 for(auto& joined:cpuPhaseStack.joined)if(joined){++buffers;FlushNativeCPUPhaseBuffer(*joined);joined.reset();}
 if(!buffers)return;
 auto& state=CPUPhaseTrace();
 try {
  std::lock_guard<std::mutex> lock(state.mutex);char text[256];
  const auto end=SubmissionTraceNow();
  const auto length=std::snprintf(text,sizeof(text),"[NativeCPUTraceEmission] buffers=%zu start_ns=%llu end_ns=%llu outside_window=%u",
   buffers,(unsigned long long)start,(unsigned long long)end,unsigned(state.bufferedWindow));
  if(!state.finished.load(std::memory_order_relaxed)&&length>0)EmitCPUPhaseText(state,end,text,std::size_t(length));
 }catch(...){state.finished=true;}
}
}
NativeCPUCaptureTraceScope::NativeCPUCaptureTraceScope(std::uint64_t draw,std::int64_t simulation) noexcept {
 auto& state=CPUPhaseTrace();
 if(state.enabled&&state.bufferedWindow&&(simulation>state.last||state.collectionClosed.load(std::memory_order_relaxed))){
  state.collectionClosed=true;EmitDeferredCPUPhaseBuffers();
 }
 if(!CPUPhaseEnabled(simulation)||!cpuPhaseStack.captureLoop||cpuPhaseStack.context.buffer)return;
 try {
  buffer=std::make_shared<NativeCPUPhaseBuffer>();
  previous=cpuPhaseStack.context;
  buffer->identity={.request=state.requests.fetch_add(1,std::memory_order_relaxed)+1,.draw=draw,.simulation=simulation};
  cpuPhaseStack.context.incoming=buffer->identity;cpuPhaseStack.context.job={};cpuPhaseStack.context.retired={};
  cpuPhaseStack.context.buffer=buffer.get();cpuPhaseStack.context.reason=0;
 }catch(...){state.finished=true;}
}
NativeCPUCaptureTraceScope::~NativeCPUCaptureTraceScope() {
 if(!buffer)return;
 cpuPhaseStack.context=previous;
 QueueJoinedNativeCPUTrace(buffer);
 if(!CPUPhaseTrace().bufferedWindow)EmitDeferredCPUPhaseBuffers();
}

namespace {
struct QuietWorkerSink {
 const char* path=nullptr;
 std::array<std::shared_ptr<NativeCPUPhaseBuffer>,2048> rows{};
 std::size_t n=0,lost=0;
 void dump() noexcept {
  auto* f=std::fopen(path,"wx");if(!f)return;
  std::fprintf(f,"# buffers=%zu lost=%zu\n",n,lost);
  for(std::size_t i=0;i<n;++i){
   const auto& x=*rows[i];
   std::fprintf(f,"# manifest request=%llu job=%llu count=%zu dropped=%zu\n",
    (unsigned long long)x.identity.request,(unsigned long long)x.identity.job,x.size,x.dropped);
   for(std::size_t j=0;j<x.size;++j){
    char line[2048];const auto& r=x.records[j];
    if(const auto n=FormatNativeCPUPhase(line,sizeof(line),r.sample,r.end))std::fprintf(f,"%.*s\n",int(n),line);
   }
  }
  std::fclose(f);
 }
};
QuietWorkerSink& QuietWorkerTrace(){
 static QuietWorkerSink state;
 static const bool init=[]{
  const auto* p=std::getenv("BAR_QA_QUIET_WORKER_FILE");if(p&&p[0]=='/'){
   state.path=p;
   std::atexit([]{state.dump();});
  }
  return true;
 }();
 (void)init;return state;
}
}
void QueueJoinedNativeCPUTrace(std::shared_ptr<NativeCPUPhaseBuffer>& buffer) noexcept {
 if(!buffer)return;
 auto& quiet=QuietWorkerTrace();
 if(quiet.path){
  if(quiet.n<quiet.rows.size())quiet.rows[quiet.n++]=std::move(buffer);
  else {++quiet.lost;buffer.reset();}
  return;
 }

 for(auto& slot:cpuPhaseStack.joined)if(!slot){slot=std::move(buffer);return;}
 // No unbounded collection, emission under a caller lock, or source owner.
 // The surviving final manifest marks loss explicitly.
 if(cpuPhaseStack.joined.back())++cpuPhaseStack.joined.back()->dropped;
 CPUPhaseTrace().collectionClosed=true;
 buffer.reset();
}
std::shared_ptr<NativeCPUPhaseBuffer> MakeNativeCPUJobTrace(std::uint64_t draw,std::int64_t simulation) noexcept {
 if(!CPUPhaseEnabled(simulation)||!cpuPhaseStack.context.buffer)return {};
 try {
  auto buffer=std::make_shared<NativeCPUPhaseBuffer>();
  buffer->identity=cpuPhaseStack.context.incoming;
  buffer->identity.job=CPUPhaseTrace().jobs.fetch_add(1,std::memory_order_relaxed)+1;
  buffer->identity.draw=draw;buffer->identity.simulation=simulation;
  return buffer;
 }catch(...){CPUPhaseTrace().finished=true;return {};}
}
NativeCPUTraceIdentity NewNativeCPUTraceLease() noexcept {
 if(!cpuPhaseStack.context.buffer)return {};
 auto value=cpuPhaseStack.context.job;
 if(!value.request)value=cpuPhaseStack.context.incoming;
 value.lease=CPUPhaseTrace().leases.fetch_add(1,std::memory_order_relaxed)+1;
 return value;
}
NativeCPUTraceRelationScope::NativeCPUTraceRelationScope(NativeCPUTraceIdentity value,NativeCPUFinishReason reason) noexcept {
 previous=cpuPhaseStack.context;
 if(!previous.buffer)return;
 cpuPhaseStack.context.job=value;cpuPhaseStack.context.reason=unsigned(reason);
}
NativeCPUTraceRelationScope::NativeCPUTraceRelationScope(NativeCPUTraceIdentity retired) noexcept {
 previous=cpuPhaseStack.context;
 if(previous.buffer)cpuPhaseStack.context.retired=retired;
}
NativeCPUTraceRelationScope::~NativeCPUTraceRelationScope() {cpuPhaseStack.context=previous;}
std::int64_t NativeCPUTraceFrame() noexcept {
 const auto& context=cpuPhaseStack.context;
 return context.buffer?(context.incoming.simulation?context.incoming.simulation:context.job.simulation):0;
}
void FlushNativeCPUPhaseBuffer(NativeCPUPhaseBuffer& buffer) noexcept {
 if(buffer.emitted)return;
 buffer.emitted=true;
 auto& state=CPUPhaseTrace();if(!state.enabled||state.finished.load(std::memory_order_relaxed))return;
 try {
  std::lock_guard<std::mutex> lock(state.mutex);
  const auto now=SubmissionTraceNow();char text[2048];
  const auto length=std::snprintf(text,sizeof(text),"[NativeCPUTraceBuffer] request=%llu job=%llu records=%zu dropped=%zu",
   (unsigned long long)buffer.identity.request,(unsigned long long)buffer.identity.job,buffer.size,buffer.dropped);
  if(length<=0||!EmitCPUPhaseText(state,now,text,std::size_t(length)))return;
  for(std::size_t i=0;i<buffer.size;++i){
   const auto& record=buffer.records[i];
   if(!EmitCPUPhaseText(state,now,text,FormatNativeCPUPhase(text,sizeof(text),record.sample,record.end)))return;
  }
 }catch(...){state.finished=true;}
}

bool BeginNativeCPUPhase(const void* owner,unsigned kind,std::int64_t frame) noexcept {
 auto& stack=cpuPhaseStack;
 if(kind==1)stack.captureLoop=false;
 // An admitted worker finishes its bounded chain even when a younger main
 // capture closes the collection window. No new buffer/job is admitted here.
 const bool completingJob=stack.context.buffer&&stack.context.buffer->identity.job!=0;
 if(!CPUPhaseEnabled(frame)&&!completingJob)return false;
 auto& state=CPUPhaseTrace();
 if(!owner || kind==0 || kind>=stack.previous.size() || stack.depth>=stack.slots.size())return false;
 if(kind==1){
  static const bool everyLoop=[] {const char* v=std::getenv("BAR_NATIVE_FRAME_TRACE_EVERY_LOOP");return v&&v[0]=='1'&&v[1]=='\0';}();
  stack.captureLoop=everyLoop || (++stack.loopOrdinal%16==1);
 }
 if(!stack.captureLoop)return false;
 // Bounded-window mode suppresses unsunk outer loops; capture/job rows have
 // explicit identities and are all emitted after this window.
 if(state.bufferedWindow&&!stack.context.buffer)return false;
 // New critical-path scopes require a sink; this prevents a new logging call
 // under runtime locks on maintenance/direct paths outside a capture.
 if(kind>=unsigned(NativeCPUPhaseKind::MainFinish)&&!stack.context.buffer)return false;
 try {
  const auto now=SubmissionTraceNow();
  if(!stack.context.buffer){
   std::lock_guard<std::mutex> lock(state.mutex);
   if(!state.budget.TakeSample(now)){state.finished=true;return false;}
  }
  NativeCPUPhaseSample sample;sample.id=state.ids.fetch_add(1,std::memory_order_relaxed)+1;sample.kind=kind;sample.frame=frame;
  sample.parent=stack.depth?stack.slots[stack.depth-1].sample.id:stack.inheritedParent;
  sample.incoming=stack.context.incoming;sample.job=stack.context.job;sample.retired=stack.context.retired;sample.reason=stack.context.reason;
  sample.threadCPUStart=ReadNativeThreadCPUTime();
  sample.start=now;sample.previous=stack.previous[kind];stack.previous[kind]=now;
  stack.slots[stack.depth++]={owner,sample,stack.context.buffer};return true;
 } catch(...) {state.finished=true;return false;}
}
void SetNativeCPUPhaseDraw(const void* owner,std::uint64_t draw) noexcept {
 auto& stack=cpuPhaseStack;
 if(!stack.depth || stack.slots[stack.depth-1].owner!=owner)return;
 auto& sample=stack.slots[stack.depth-1].sample;
 if(sample.hasSourceDraw && sample.sourceDraw!=draw){sample.invalid=true;return;}
 sample.sourceDraw=draw;sample.hasSourceDraw=true;
}
void SetNativeCPUPhaseIdentity(const void* owner,NativeCPUTraceIdentity value) noexcept {
 auto& stack=cpuPhaseStack;
 if(stack.depth&&stack.slots[stack.depth-1].owner==owner)stack.slots[stack.depth-1].sample.job=value;
}
void SetNativeCPUPhaseStatus(const void* owner,unsigned value) noexcept {
 auto& stack=cpuPhaseStack;
 if(stack.depth&&stack.slots[stack.depth-1].owner==owner)stack.slots[stack.depth-1].sample.status=value;
}
void MarkNativeCPUPhase(const void* owner,unsigned phase) noexcept {
 auto& stack=cpuPhaseStack;
 if(!stack.depth || stack.slots[stack.depth-1].owner!=owner)return;
 auto& sample=stack.slots[stack.depth-1].sample;
 if(phase!=sample.count || phase>=sample.marks.size()){sample.invalid=true;return;}
 sample.marks[sample.count++]=SubmissionTraceNow();
}
void CountNativeCPUPhase(const void* owner,std::uint64_t a,std::uint64_t b) noexcept {
 auto& stack=cpuPhaseStack;
 if(!stack.depth || stack.slots[stack.depth-1].owner!=owner)return;
 auto& sample=stack.slots[stack.depth-1].sample;sample.bytes=a;sample.allocations=b;
}
void FinishNativeCPUPhase(const void* owner) noexcept {
 auto& stack=cpuPhaseStack;
 if(!stack.depth || stack.slots[stack.depth-1].owner!=owner)return;
 auto slot=stack.slots[--stack.depth];auto& sample=slot.sample;
 const auto cpuEnd=ReadNativeThreadCPUTime();
 sample.threadCPUValid=sample.threadCPUStart.valid&&cpuEnd.valid&&cpuEnd.ns>=sample.threadCPUStart.ns;
 if(sample.threadCPUValid)sample.threadCPUNs=cpuEnd.ns-sample.threadCPUStart.ns;
 if(sample.kind==1)stack.captureLoop=false;
 const auto now=SubmissionTraceNow();
 // No shared mutex, formatting, logging, or callback here on the worker.
 if(slot.buffer){slot.buffer->Append(sample,now);return;}
 auto& state=CPUPhaseTrace();if(!state.enabled||state.finished.load(std::memory_order_relaxed))return;
 try {
  char text[2048];const auto length=FormatNativeCPUPhase(text,sizeof(text),sample,now);
  if(!length)return;
  std::lock_guard<std::mutex> lock(state.mutex);
  EmitCPUPhaseText(state,now,text,length,true);
 } catch(...) {state.finished=true;}
}
// END NATIVE_CPU_PHASE_RUNTIME

double Milliseconds(Clock::time_point start, Clock::time_point end)
{
	if constexpr (NativeCPUTimingInstrumentation)
		return std::chrono::duration<double, std::milli>(end - start).count();
	return 0;
}

NSString* String(const std::string& value)
{
	NSString* result = [[NSString alloc] initWithBytes:value.data() length:value.size() encoding:NSUTF8StringEncoding];
	Require(result != nil, "Native renderer text is not valid UTF-8");
	return result;
}

std::string Error(NSError* error)
{
	return error == nil ? "Metal returned nil without an error" : std::string(error.localizedDescription.UTF8String);
}

void Require(bool condition, const std::string& message)
{
	if (!condition) throw std::runtime_error(message);
}


// The GPU handler writes feedback only. Renderer retirement runs on the caller
// thread under requestMutex; engine recorder acknowledgments run after that lock.
struct PresentPoolWatchRow {
 uint64_t draw{},sim{};
 double cpuSubmit{},presentRequest{};
 std::atomic<double> cb{-1},presented{-1},gpuStart{-1},gpuEnd{-1},gpuFeedbackHost{-1};
};
struct RuntimePendingSubmission {
 explicit RuntimePendingSubmission(const std::shared_ptr<RuntimeFrameResources>& frame):
  resources(frame, RuntimeSubmissionResources::DeferredPresentation{}) {}
 RuntimeSubmissionResources resources;
 NativeCPUTraceIdentity traceIdentity{};
 __strong NSHashTable* retirementTable220=nil;
 __strong M4TerrainUniformSources220* uniformSources220=nil;
 TerrainUniformReceipt220 uniformReceipt220;
 __strong NSError* error = nil;
 dispatch_semaphore_t feedback = dispatch_semaphore_create(0);
 __strong id<MTLDrawable> drawableToPresent = nil;
 // Private test: release only the drawable wrapper on successful GPU feedback.
 // No source textures, command storage, or frame/presentation receipts move.
 __strong id<MTLDrawable> gpuFeedbackDrawable = nil;
 std::map<const void*,std::function<void()>,std::less<const void*>> orderedGPUReadChecks;
 bool orderedGameFrame = false;
 std::function<void(const FrameMetrics&)> retire;
 FrameMetrics metrics;
 double sceneTime89=0.0;
 std::uint64_t eventValue=0;
 FrameOverlapSample* probe=nullptr;
 PresentPoolWatchRow* watch=nullptr;
};

namespace {
bool InterventionTwoInFlight() {
 return GameFrameLimit().submissions>=2;
}
bool PresentAfterSubmitCap2() {
 static const bool enabled=[] {
  const char* value=std::getenv("BAR_NATIVE_CAP2_PRESENT_AFTER_SUBMIT");
  return InterventionTwoInFlight() && value && std::string_view(value)=="1";
 }();
 return enabled;
}
bool PresentBeforeNextAcquire() {
 static const bool enabled=[] {
  if(GameFrameLimit().submissions==3)return true;
  const char* value=std::getenv("BAR_NATIVE_CAP2_PRESENT_BEFORE_NEXT_ACQUIRE");
  return PresentAfterSubmitCap2() && value && std::string_view(value)=="1";
 }();
 return enabled;
}
struct RankAtlasBorrowStats {
 unsigned long long queued=0;
 unsigned long long firstSim=0;
};
RankAtlasBorrowStats rankAtlasBorrowStats;
bool DeferredPresentAtRetirement() {
 return GameFrameLimit().configured;
}
std::shared_ptr<RuntimeFrameSlot> SelectRecordingSlot158(const std::shared_ptr<RuntimeFrameSlot>& primary,
 const std::shared_ptr<RuntimeFrameResources>& pending) {
 Require(bool(primary),"Missing primary command slot");
 if(!pending)return primary;
 Require(pending->slot==primary||pending->slot==primary->spare,"Pending submission has an unknown command slot");
 return pending->slot==primary&&primary->spare?primary->spare:primary;
}
bool RecordOverlap158() {
 static const bool enabled=[] {const char* value=std::getenv("BAR_NATIVE_RECORD158");return !value||std::string_view(value)=="1";}();
 return enabled;
}
void CreateFrameSlot158(id<MTLDevice> device,RuntimeFrameSlot& slot) {
 slot.allocator=[device newCommandAllocator];slot.command=[device newCommandBuffer];
 NSError* error=nil;auto descriptor=[MTLResidencySetDescriptor new];descriptor.initialCapacity=16;
 descriptor.label=@"Independent Metal4 recording-slot allocations";
 slot.residency=[device newResidencySetWithDescriptor:descriptor error:&error];
 Require(slot.allocator&&slot.command&&slot.residency,"Cannot allocate independent Metal4 recording slot: "+Error(error));
 [slot.residency commit];
}
void ClearFrameSlot158(RuntimeFrameSlot& slot) {
 if(!slot.residency)return;
 [slot.residency removeAllAllocations];[slot.residency commit];slot.residentAllocations=nil;
 // Arena ownership lasts until physical slot destruction, not residency reset.
}
}

Runtime::Runtime(): frameSlot(std::make_shared<RuntimeFrameSlot>())
{
	device = MTLCreateSystemDefaultDevice();
	Require(device != nil, "No Metal device available");
	capabilities.deviceName = device.name.UTF8String;
	capabilities.bcTextureCompression = device.supportsBCTextureCompression;
	capabilities.unifiedMemory = device.hasUnifiedMemory;
	capabilities.appleGPU = [device supportsFamily:MTLGPUFamilyApple1];
	if (@available(macOS 26.0, *)) {
		capabilities.directMetal4 = [device supportsFamily:MTLGPUFamilyMetal4];
		if (!capabilities.directMetal4) return;
		for (std::uint32_t samples : {1u,2u,4u,8u,16u,32u})
			if ([device supportsTextureSampleCount:samples]) capabilities.supportedSampleCounts |= std::uint64_t{1} << samples;
		// Apple Metal Feature Set Tables (May21,2026), Resources row:
		// Apple3..9:16384, Apple10:32768. Footnote1 guarantees at least
		// Apple7 limits on every Metal4 device; query the actual family,
		// never infer a resource limit from the OS, SDK or device name.
		// https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf
		capabilities.maxTextureDimension2D = [device supportsFamily:MTLGPUFamilyApple10] ? 32768u : 16384u;
		// Metal defines a sampler anisotropy range of 1..16. Establish the
		// actual argument-buffer sampler before publishing that native limit.
		// https://developer.apple.com/documentation/metal/mtlsamplerdescriptor/maxanisotropy
		MTLSamplerDescriptor* anisotropyDescriptor = [MTLSamplerDescriptor new];
		anisotropyDescriptor.minFilter = MTLSamplerMinMagFilterLinear;
		anisotropyDescriptor.magFilter = MTLSamplerMinMagFilterLinear;
		anisotropyDescriptor.mipFilter = MTLSamplerMipFilterLinear;
		anisotropyDescriptor.maxAnisotropy = 16;
		anisotropyDescriptor.supportArgumentBuffers = YES;
		id<MTLSamplerState> anisotropySampler = [device newSamplerStateWithDescriptor:anisotropyDescriptor];
		Require(anisotropySampler != nil, "Cannot create native anisotropic texture sampler");
		capabilities.maxSamplerAnisotropy = static_cast<std::uint32_t>(anisotropyDescriptor.maxAnisotropy);
		queue = [device newMTL4CommandQueue];
		frameSlot->allocator = [device newCommandAllocator];
		frameSlot->command = [device newCommandBuffer];
		completionEvent = [device newSharedEvent];
		Require(queue != nil && frameSlot->allocator != nil && frameSlot->command != nil && completionEvent != nil, "Cannot create shared direct Metal4 command objects");
		NSError* error = nil;
		MTL4CompilerDescriptor* compilerDescriptor = [MTL4CompilerDescriptor new];
		compiler = [device newCompilerWithDescriptor:compilerDescriptor error:&error];
		Require(compiler != nil, "Cannot create shared MTL4 compiler: " + Error(error));
		MTLResidencySetDescriptor* residencyDescriptor = [MTLResidencySetDescriptor new];
		residencyDescriptor.initialCapacity = 16;
		residencyDescriptor.label = @"Shared direct Metal4 request allocations";
		frameSlot->residency = [device newResidencySetWithDescriptor:residencyDescriptor error:&error];
		Require(frameSlot->residency != nil, "Cannot create shared Metal4 residency: " + Error(error));
		[frameSlot->residency commit];
		// Each command buffer declares only its own retired slot residency.
		if(RecordOverlap158() || InterventionTwoInFlight()) {
			auto spare=std::make_shared<RuntimeFrameSlot>();CreateFrameSlot158(device,*spare);frameSlot->spare=std::move(spare);
   if(InterventionTwoInFlight()){auto third=std::make_shared<RuntimeFrameSlot>();CreateFrameSlot158(device,*third);frameSlot->third=std::move(third);}
		}
		RegisterPublishedRuntime(this);
	}
}

// A command-owned set can outlive the last lease. Clear completed slots before
// releasing its explicit allocation owners. Outstanding GPU work retains its
// original immutable completion graph and keeps the existing poisoned policy.
Runtime::~Runtime()
{
	if (!poisoned) { try { DrainPendingLocked(); } catch (...) {} }
 ClearMRTExtra89(this);ClearShadowExtra89(this);
	StopTerrainUniformWorker220(queue);
	StopResidencyWorker220(queue);
	UnregisterPublishedRuntime(this);
	if (!unsafePendingWork) { // Each individual slot may have been detached.
		ClearFrameSlot158(*frameSlot);
		if(frameSlot->spare)ClearFrameSlot158(*frameSlot->spare);
  if(frameSlot->third)ClearFrameSlot158(*frameSlot->third);
	}
}

Runtime& SharedRuntime()
{
	static Runtime runtime;
	return runtime;
}

bool Runtime::CanSafelyDetach()
{
	std::lock_guard<std::mutex> lock(requestMutex);
	if (!poisoned) DrainPendingLocked();
	return !unsafePendingWork;
}

// Single source-thread handoff, never a lifetime extension on the GPU queue.
// Only the existing successful FIFO drain may fill the local holder.
namespace { thread_local std::shared_ptr<void>* completedForCaller89=nullptr; }
bool ReclaimForQueuedScene89(std::shared_ptr<void>& storage){
 Require([NSThread isMainThread]&&!completedForCaller89&&!storage,"Invalid completed frame holder");
 struct Reset { ~Reset(){completedForCaller89=nullptr;} } reset;
 completedForCaller89=&storage;
 return SharedRuntime().ReclaimOldestForSceneCapacity();
}

bool Runtime::ReclaimOldestForSceneCapacity()
{
 if(!InterventionTwoInFlight())return false;
 const std::lock_guard lock(requestMutex);
 Require(!poisoned,"Cannot reclaim scene admission capacity from a poisoned runtime");
 if(pendingSubmissions.size()<GameFrameLimit().submissions)return false;
 if(completedForCaller89){
  std::shared_ptr<RuntimePendingSubmission> retired;
  DrainOldestLocked(&retired);
  // Completion callbacks, residency, allocator reset, fences, presentation
  // and error handling have all run. Only final reference destruction moves.
  *completedForCaller89=std::move(retired);
 }else DrainOldestLocked();
 ++pendingGameStats.capacityReclaims;
 return true;
}

void Runtime::ReportPendingGameStats()
{
 const std::lock_guard lock(requestMutex);
 const auto totals=std::exchange(pendingGameStats,{});
#ifdef RECOIL_METAL4_LIVE_SCENE
 const auto rankAtlas=std::exchange(rankAtlasBorrowStats,{});
 unsigned long long submittedAtThree=0,threeOutstanding=0;
 for(const auto& slot:{frameSlot,frameSlot->spare,frameSlot->third}) {
  if(!slot)continue;
  submittedAtThree+=std::exchange(slot->submittedAtThree,0ULL);
  threeOutstanding+=std::exchange(slot->threeOutstanding,0ULL);
 }
 LOG("[NativeRankAtlasBorrow] enabled=%u queued=%llu first_sim=%llu",
  unsigned(rankAtlasBorrow::Enabled()),rankAtlas.queued,rankAtlas.firstSim);
 if(totals.submitted)
  LOG("[NativePendingGameSummary] cap=%u first_sim=540 last_sim_exclusive=1740 submitted=%llu eligible=%llu adjacent_eligible=%llu joined=%llu two_pending=%llu no_predecessor=%llu serial_reads=%llu cube=%llu world_info=%llu screen_rtt=%llu bloom=%llu postprocess=%llu terrain_info=%llu bump_water=%llu unclassified=%llu ordered_cube=%llu scene_reclaims_all_frames=%llu submitted_at_three=%llu three_pending=%llu",
   GameFrameLimit().submissions,totals.submitted,totals.eligible,totals.adjacentEligible,
   totals.joined,totals.twoPending,totals.noPredecessor,totals.blockedReads,totals.blockedCube,
   totals.blockedInfo,totals.blockedRTT,totals.blockedBloom,totals.blockedPostprocess,totals.blockedTerrainInfo,
   totals.blockedBumpWater,totals.unclassified,totals.orderedCube,totals.capacityReclaims,submittedAtThree,threeOutstanding);
#endif
}

RuntimeCleanupLease::RuntimeCleanupLease(Runtime& runtime,Retirement retirement): lock(runtime.requestMutex)
{
 if(retirement==Retirement::RequireAlreadyRetired)
  Require(runtime.pendingSubmissions.empty(),"Renderer control requires main-retired completion receipts");
 else if (!runtime.poisoned) runtime.DrainPendingLocked();
	Require(!runtime.unsafePendingWork, "Cannot retire native resources with outstanding GPU work");
 runtime.persistentResidency.reset();
 ClearMRTExtra89(&runtime);ClearShadowExtra89(&runtime);
	if (runtime.capabilities.directMetal4) ClearPublishedPool(&runtime);
	if (!runtime.poisoned) {
		ClearFrameSlot158(*runtime.frameSlot);
		if(runtime.frameSlot->spare)ClearFrameSlot158(*runtime.frameSlot->spare);
  if(runtime.frameSlot->third)ClearFrameSlot158(*runtime.frameSlot->third);
	}
}

void RuntimeLease::SetMinSampleShadingRate(float rate)
{
	Require(!frame->recording && std::isfinite(rate) && rate>=0 && rate<=1,"Original sample shading rate is invalid or changed during encoding");
	minSampleShadingRate=rate;
}
unsigned RuntimeLease::MinimumShadedSamples(unsigned samples) const
{
	Require(samples>=1 && samples<=32,"Sample shading needs the actual target sample count");
	return std::max(1u,unsigned(std::ceil(double(minSampleShadingRate)*samples)));
}
bool RuntimeLease::SampleShadingEnabled(unsigned samples) const
{
	MinimumShadedSamples(samples);
	// Full-sample evaluation satisfies every positive GL minimum fraction.
	// Zero retains the original pixel shader; count1 has only one sample.
	return samples>1 && minSampleShadingRate>0;
}
unsigned RuntimeLease::SampleShadingKey(unsigned samples) const
{
	return samples | (SampleShadingEnabled(samples)?256u:0u);
}
id<MTLLibrary> RuntimeLease::NewLibrary(MTL4LibraryDescriptor* descriptor,NSError** error)
{
	__strong id<MTLLibrary> library=nil;
	__strong NSError* retainedError=error?*error:nil;
	@autoreleasepool {
		NSError* localError=retainedError;
		library=[Compiler() newLibraryWithDescriptor:descriptor error:error?&localError:nullptr];
		retainedError=localError;
		if(library)RegisterShaderSource(library,descriptor);
	}
	// Publish only after the inner pool drains; both outputs have strong owners.
	if(error)*error=retainedError;
	return library;
}
id<MTLLibrary> RuntimeLease::NewLibraryWithSource(NSString* source,MTLCompileOptions* options,NSError** error)
{
	__strong id<MTLLibrary> library=nil;
	__strong NSError* retainedError=error?*error:nil;
	@autoreleasepool {
		NSError* localError=retainedError;
		library=[Device() newLibraryWithSource:source options:options error:error?&localError:nullptr];
		retainedError=localError;
		if(library)RegisterShaderSource(library,source,options);
	}
	if(error)*error=retainedError;
	return library;
}
id<MTLRenderPipelineState> RuntimeLease::NewRenderPipeline(MTL4RenderPipelineDescriptor* descriptor,NSError** error,bool shadeSamples)
{
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong NSError* retainedError=error?*error:nil;
	@autoreleasepool {
		MTL4RenderPipelineDescriptor* selected=[descriptor copy];
		if(shadeSamples)ConfigureSampleShading(selected);
		NSError* localError=retainedError;
		pipeline=[Compiler() newRenderPipelineStateWithDescriptor:selected compilerTaskOptions:nil error:error?&localError:nullptr];
		retainedError=localError;
	}
	if(error)*error=retainedError;
	return pipeline;
}
void RuntimeLease::RegisterShaderSource(id<MTLLibrary> library,MTL4LibraryDescriptor* descriptor)
{
	Require(library && library.device==Device() && descriptor && descriptor.source,"Native shader source registration lacks its actual library/source owner");
	for(auto it=runtime.shaderSources.begin();it!=runtime.shaderSources.end();)
		if(!it->second.original)it=runtime.shaderSources.erase(it);else ++it;
	const auto key=reinterpret_cast<std::uintptr_t>((__bridge void*)library);
	auto& entry=runtime.shaderSources[key];
	Require(!entry.original || (entry.original==library && [entry.descriptor.source isEqualToString:descriptor.source]),"Native shader source identity changed for a live library");
	entry.original=library;entry.descriptor=[descriptor copy];
}
void RuntimeLease::RegisterShaderSource(id<MTLLibrary> library,NSString* source,MTLCompileOptions* options)
{
	auto descriptor=[MTL4LibraryDescriptor new];descriptor.source=source;descriptor.options=options;
	RegisterShaderSource(library,descriptor);
}
id<MTLLibrary> RuntimeLease::SampleLibrary(id<MTLLibrary> library)
{
	Require(library && library.device==Device(),"Sample shading library belongs to another device");
	const auto key=reinterpret_cast<std::uintptr_t>((__bridge void*)library);
	const auto found=runtime.shaderSources.find(key);
	Require(found!=runtime.shaderSources.end() && found->second.original==library,"Sample shading requires its registered original source-qualified library");
	auto& entry=found->second;
	Require([entry.descriptor.source rangeOfString:@"RECOIL_NATIVE_SAMPLE_SHADING_ANNOTATED"].location!=NSNotFound,
		"Sample shading requires reviewed original fragment input annotations");
	if(!entry.sampleLibrary) {
		MTL4LibraryDescriptor* descriptor=[entry.descriptor copy];
		descriptor.source=[@"#define RECOIL_NATIVE_SAMPLE_SHADING 1\n" stringByAppendingString:entry.descriptor.source];
		NSError* error=nil;
		auto variant=[Compiler() newLibraryWithDescriptor:descriptor error:&error];
		Require(variant!=nil,"Cannot compile original per-sample shader variant: "+Error(error));
		entry.sampleLibrary=variant;
	}
	Retain(entry.sampleLibrary);return entry.sampleLibrary;
}
MTL4FunctionDescriptor* RuntimeLease::SampleFunction(MTL4FunctionDescriptor* function)
{
	if(!function)return nil;
	if([function isKindOfClass:[MTL4LibraryFunctionDescriptor class]]) {
		MTL4LibraryFunctionDescriptor* copy=[(MTL4LibraryFunctionDescriptor*)function copy];
		copy.library=SampleLibrary(copy.library);return copy;
	}
	if([function isKindOfClass:[MTL4SpecializedFunctionDescriptor class]]) {
		MTL4SpecializedFunctionDescriptor* copy=[(MTL4SpecializedFunctionDescriptor*)function copy];
		copy.functionDescriptor=SampleFunction(copy.functionDescriptor);return copy;
	}
	throw std::runtime_error("Original per-sample stage requires its actual library or specialized function descriptor");
}
void RuntimeLease::ConfigureSampleShading(MTL4RenderPipelineDescriptor* descriptor)
{
	Require(descriptor!=nil,"Sample shading pipeline descriptor is absent");
	if(!SampleShadingEnabled(unsigned(descriptor.rasterSampleCount)))return;
	descriptor.vertexFunctionDescriptor=SampleFunction(descriptor.vertexFunctionDescriptor);
	descriptor.fragmentFunctionDescriptor=SampleFunction(descriptor.fragmentFunctionDescriptor);
}

RuntimeLease::RuntimeLease(Runtime& selectedRuntime): RuntimeLease({},selectedRuntime,Retirement::DrainOnCaller) {}
RuntimeLease::RuntimeLease(std::function<void()> previousRetired, Runtime& selectedRuntime): RuntimeLease(std::move(previousRetired),selectedRuntime,Retirement::DrainOnCaller) {}
RuntimeLease::RuntimeLease(Retirement retirement,Runtime& selectedRuntime): RuntimeLease({},selectedRuntime,retirement) {}
RuntimeLease::RuntimeLease(std::function<void()> previousRetired, Runtime& selectedRuntime,Retirement retirement): runtime(selectedRuntime), lock(runtime.requestMutex)
{
	Require(runtime.capabilities.directMetal4, "Device does not support MTLGPUFamilyMetal4; no renderer fallback exists");
	Require(runtime.capabilities.unifiedMemory, "Native diagnostic shared-resource contract requires unified memory");
	Require(!runtime.poisoned, "Shared Metal4 runtime is poisoned after an unsafe recording/execution failure; restart required");
	const auto drainProbe91=StartPreparationScope();
	ApplyNativeLeaseRetirementPolicy(retirement==Retirement::RequireAlreadyRetired,bool(previousRetired),
  bool(runtime.pendingSubmission)||!runtime.pendingSubmissions.empty(),[&]{runtime.DrainPendingLocked();});
 // Reclaim the oldest ticket at capacity before selecting an independent recording slot.
 if(InterventionTwoInFlight()&&previousRetired&&runtime.pendingSubmissions.size()>=GameFrameLimit().submissions)
  runtime.DrainOldestLocked();
	EndPreparationScope(39,drainProbe91);
 auto selected=InterventionTwoInFlight()?std::shared_ptr<RuntimeFrameSlot>{}:SelectRecordingSlot158(runtime.frameSlot,
  previousRetired&&runtime.pendingSubmission?runtime.pendingSubmission->resources.owner:nullptr);
 if(InterventionTwoInFlight()){
  selected.reset();
  for(const auto& slot:{runtime.frameSlot,runtime.frameSlot->spare,runtime.frameSlot->third})
   if(slot&&!runtime.SlotPending(slot)){selected=slot;break;}
  Require(bool(selected),"Bounded native queue has no retired recording slot");
 }
	frame = std::make_shared<RuntimeFrameResources>(std::move(selected));
 frame->traceIdentity=NewNativeCPUTraceLease();
 frame->previousRetired=std::move(previousRetired);
	frame->publications.context = &runtime;
	frame->publications.device = runtime.device;
	frame->publications.pool = FindPublishedPool(&runtime);
	BeginSubmissionTraceLease(this);
	frame->requestedAllocations = [NSHashTable hashTableWithOptions:
		NSPointerFunctionsStrongMemory | NSPointerFunctionsObjectPointerPersonality];
	frame->retained = [NSMutableArray arrayWithArray:@[runtime.device, runtime.queue, frame->slot->allocator, frame->slot->command,
		runtime.completionEvent, runtime.compiler, frame->slot->residency]];
 frame->InitializeOwnerGraph89(InitialRequestGraphPin89()&&!PersistentResidencyInterventionEnabled()&&!runtime.persistentResidency);
 frame->ownerGraphTrace89.active=ObserveOwnerPin89()&&owner89::Active(frame->traceIdentity);
	// Capability/allocation helpers may open a lease without committing. Their
	// requested allocations never enter the residency set; preserve the last
	// completed, bounded set and its owners until an actual commit replaces it.
	frame->keepResidency = frame->slot->residentAllocations != nil;
}

RuntimeLease::~RuntimeLease()
{
	// Join even on abandoned preparation or an encoder exception before cleanup.
	try { FinishResourceCommit(); } catch (...) { runtime.poisoned=true; }
	if (frame->recording || (frame->pending && !frame->completionTransferred)) runtime.poisoned = true;
	if (runtime.poisoned) runtime.failedFrame = frame;
	if (frame->pending && runtime.poisoned) runtime.unsafePendingWork = true;
 if(runtime.poisoned&&runtime.pendingSubmission&&runtime.pendingSubmission->resources.owner->pending)runtime.unsafePendingWork=true;
	// A poisoned request's allocations must remain resident for late completion.
	// Its immutable completion graph also retains all resources independently.
	if (!runtime.poisoned && !runtime.pendingSubmission && !frame->pending && !frame->keepResidency) {
		[frame->slot->residency removeAllAllocations];
		[frame->slot->residency commit];
		frame->slot->residentAllocations = nil;
	}
	EndSubmissionTraceLease(this);
}

PublishedRequestState& RuntimeLease::Publications() { return frame->publications; }

std::string RuntimeLease::QueueClass() const { return NSStringFromClass([runtime.queue class]).UTF8String; }
std::string RuntimeLease::CommandBufferClass() const { return NSStringFromClass([frame->slot->command class]).UTF8String; }

#include "Metal4MemoryLedger.inc"

void RuntimeLease::ValidatePreparationMutation() const
{
 Require(!frame->recording&&!frame->pending&&!frame->residencyCommit.Active(),
  "Shared binding preparation is outside its actual writable lease");
}
void RuntimeLease::BindCUSSharedPreparation(std::shared_ptr<CUSSharedPreparationScope> scope)
{
 ValidatePreparationMutation();Require(scope&&!cusSharedPreparation,"Shared CUS preparation scope repeated or absent");
 cusSharedPreparation=std::move(scope);
}

void RuntimeLease::AddAllocation(id<MTLAllocation> allocation)
{
	Require(allocation != nil && !frame->recording && !frame->pending && !frame->residencyCommit.Active(), "Cannot add invalid allocation during Metal4 execution");
	// Only stage this lease's request. CommitResources invalidates retention
	// before it mutates the shared set, including its exception cleanup path.
	++frame->allocationRequests148;
 if(runtime.persistentResidency){
  frame->CloseOwnerGraph89();
  if(runtime.persistentResidency->Contains(allocation)){if(frame->ownerGraphTrace89.active)++frame->ownerGraphTrace89.persistent;owner89::Outcome(this,1);return;}
 }
	// The strong, pointer-identity request set already owns the exact object.
	// Repeated consumers cannot add residency or extend its request lifetime.
	// Keep the execution guards above this lookup, even for an existing object.
	if ([frame->requestedAllocations containsObject:allocation]) {if(frame->ownerGraphTrace89.active)++frame->ownerGraphTrace89.duplicate;owner89::Outcome(this,2);return;}
	frame->AddUniqueRequestedAllocation(allocation);
 auto& ownerTrace=frame->ownerGraphTrace89;
 const auto start=ownerTrace.active?std::chrono::steady_clock::now():std::chrono::steady_clock::time_point{};
 const auto action=frame->DecideOwnerGraph89();
 if(action==RuntimeFrameResources::OwnerGraphAction89::PinInitial){
  NSHashTable* table=frame->requestedAllocations;NSMutableArray* graph=frame->retained;
  Retain(table);
  if(ownerTrace.active)++ownerTrace.table;
  if(!frame->ConfirmOwnerGraph89(table,graph)){Retain(allocation);if(ownerTrace.active)++ownerTrace.raw;}
 }else if(action==RuntimeFrameResources::OwnerGraphAction89::Covered){
  ValidatePreparationMutation();if(ownerTrace.active)++ownerTrace.covered;
 }else{Retain(allocation);if(ownerTrace.active)++ownerTrace.raw;}
 if(ownerTrace.active){++ownerTrace.unique;ownerTrace.appendNS+=uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-start).count());}
	TrackResourceMemory(allocation);owner89::Outcome(this,3);
}

id<MTLBuffer> RuntimeLease::TrySensorInvariantArena84()
{
	// Hold the original requestMutex throughout. A pending slot cannot mutate
	// its bytes and must not spur a replacement allocation.
	ValidatePreparationMutation();
	if(runtime.SlotPending(frame->slot)||Device().maxBufferLength<SensorInvariantArenaBytes84)return nil;
	auto& arena=frame->slot->sensorInvariantArena84;
	if(!arena){
		if(frame->slot->sensorInvariantArenaTried84)return nil;
		frame->slot->sensorInvariantArenaTried84=true;
		auto candidate=[Device() newBufferWithLength:SensorInvariantArenaBytes84 options:MTLResourceStorageModePrivate];
		if(!candidate || candidate.length!=SensorInvariantArenaBytes84 ||
		   candidate.allocatedSize==0 || candidate.allocatedSize>SensorInvariantArenaBytes84 || candidate.gpuAddress==0 ||
		   (candidate.gpuAddress&255u)!=0)return nil;
		arena=candidate;
		try{LOG("[SensorInvariant84Arena] bytes=%llu",static_cast<unsigned long long>(arena.allocatedSize));}catch(...){}
	}
	AddAllocation(arena);
	return arena;
}

void RuntimeLease::AddPersistentAllocation(id<MTLAllocation> allocation)
{
 Require(allocation!=nil&&!frame->recording&&!frame->pending&&!frame->residencyCommit.Active(),"Cannot add persistent allocation during Metal4 execution");
 if(PersistentResidencyInterventionEnabled()){
  if(!runtime.persistentResidency)runtime.persistentResidency=std::make_unique<InterventionPersistentResidency>(Device());
  if(runtime.persistentResidency->TryAdd(allocation)){++frame->allocationRequests148;TrackResourceMemory(allocation);return;}
 }
 AddAllocation(allocation);
}

void RuntimeLease::PoisonAfterBegin() noexcept
{
	runtime.poisoned=true;runtime.failedFrame=frame;
}

void RuntimeLease::RetainTerrainUniformSources220(
 const std::shared_ptr<const NativeWaterGroundSourceFrame>& main,
 const std::shared_ptr<const NativeWaterGroundSourceFrame>& reflection)
{
 if(!TerrainUniformReleaseEnabled220()&&!TerrainUniformReleaseCounters220())return;
 if(!main&&!reflection)return;
 auto holder=[M4TerrainUniformSources220 new];if(!holder)return;
 holder->sources={main,reflection};
 // Caller-only ownership attached to the actual immutable graph. A copied
 // prefix graph receives no receipt and cannot trigger asynchronous release.
 objc_setAssociatedObject(frame->WritableRetained(),&terrainUniformSourcesKey220,holder,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void RuntimeLease::Retain(id object)
{
	Require(object != nil && !frame->recording && !frame->pending && !frame->residencyCommit.Active(), "Cannot retain invalid native object during Metal4 execution");
	[frame->WritableRetained() addObject:object];
}

bool RuntimeLease::RetainPostprocessTexture181(const std::shared_ptr<PostprocessTextureStorage181>& owner)
{
	// Preserve the mutation guards even when this request already owns the slot.
	Require(owner && !frame->recording && !frame->pending && !frame->residencyCommit.Active(), "Cannot retain postprocess storage during Metal4 execution");
	auto& owners=frame->postprocessTextureOwners181;
	std::size_t checked=0;
	for(const auto& held:owners) {
		// The physical cache has at most32 slots. Oversized/uncached requests
		// can exceed that: retain them conservatively instead of growing scans.
		if(checked++==32) break;
		// Shared ownership identity also handles aliases without confusing two
		// different control blocks which happen to expose the same raw address.
		if(!held.owner_before(owner) && !owner.owner_before(held)) return false;
	}
	owners.push_back(owner);return true;
}

namespace {
 bool TerrainDepthReuseEnabled89() noexcept{static const bool enabled=[] {const char* p=std::getenv("BAR_LOCAL_TERRAIN_DEPTH_LEXICAL89");return p&&p[0]=='1'&&p[1]=='\0';}();return enabled;}
 // Invalidate any earlier lexical receipt on every actual stock acquisition.
 thread_local uint64_t terrainDepthEpoch89=1;
 thread_local bool terrainDepthEpochExhausted89=false;
 void AdvanceTerrainDepthEpoch89() noexcept{if(terrainDepthEpoch89==UINT64_MAX)terrainDepthEpochExhausted89=true;else ++terrainDepthEpoch89;}
}
commonprep89::DepthHint*& commonprep89::ActiveDepthHint89() noexcept
{static thread_local DepthHint* active=nullptr;return active;}
id<MTLDepthStencilState> RuntimeLease::CachedDepthState(MTLDepthStencilDescriptor* descriptor)
{
 // Exact original guard executes for every call, including every reuse.
 Require(!frame->recording&&!frame->pending&&!runtime.poisoned&&!frame->residencyCommit.Active(),"Cannot prepare depth state during Metal4 execution");
 const bool enabled89=TerrainDepthReuseEnabled89();
 commonprep89::DepthHint* hint89=nullptr;
 if(enabled89){auto& active=commonprep89::ActiveDepthHint89();hint89=active;active=nullptr;}
 auto* memo89=hint89?hint89->memo:nullptr;
 if(memo89&&hint89->match&&!terrainDepthEpochExhausted89&&memo89->token==terrainDepthEpoch89&&memo89->token&&
    memo89->lease==this&&memo89->context==ContextIdentity()&&memo89->submit==SourceSubmission()&&memo89->descriptor==descriptor&&memo89->stencil==hint89->stencil&&memo89->state&&memo89->state.device==Device()){
  // The exact first successful stock Retain already owns this state in this
  // lease. The original Retain guards (non-null, recording/pending/residency)
  // are included in the original guard and the state predicate above.
  memo89->reused=true;return memo89->state;
 }
 // Invalidate BEFORE a potentially throwing stock acquisition/retain.
 if(enabled89)AdvanceTerrainDepthEpoch89();
 auto state=frame->slot->depthStates.Acquire(Device(),descriptor);Retain(state);
 if(memo89){memo89->lease=this;memo89->context=ContextIdentity();memo89->submit=SourceSubmission();memo89->descriptor=descriptor;memo89->stencil=hint89->stencil;memo89->state=state;memo89->token=terrainDepthEpochExhausted89?0:terrainDepthEpoch89;}
 return state;
}

namespace { std::atomic<unsigned> residencyCensusSamples{0}; }

bool RuntimeLease::PreparingWhilePending() const {return bool(frame->previousRetired)&&bool(runtime.pendingSubmission);}
uint64_t RuntimeLease::PendingEventForSource(uint64_t sourceSubmission) const noexcept
{
 if(!sourceSubmission)return 0;
 uint64_t event=0;
 for(const auto& producer:runtime.pendingSubmissions){
  if(producer->traceIdentity.submission!=sourceSubmission)continue;
  if(event)return 0;
  event=producer->eventValue;
 }
 return event;
}
bool RuntimeLease::OrderGPUReadAfterSubmission(const void* owner,uint64_t source,uint64_t event,
 std::function<void()> check,NativePriorRead kind)
{
 Require(owner&&bool(check)&&!frame->recording&&!frame->pending&&!runtime.poisoned,
  "GPU read ordering requires owned preparation");
 if(!event||PendingEventForSource(source)!=event)return false;
 if(kind==NativePriorRead::RankAtlas && (!InterventionTwoInFlight() ||
    runtime.pendingSubmissions.size()!=1 || !runtime.pendingSubmission || !runtime.pendingSubmission->orderedGameFrame ||
    !rankAtlasBorrow::CanRegister(source,SourceSubmission(),event,runtime.pendingSubmission->eventValue)))return false;
 if(!InterventionTwoInFlight())return OrderAfterPreviousSubmission(owner,std::move(check),kind);
 if(!PreparingWhilePending()||runtime.SlotPending(frame->slot))return false;
 frame->orderedGPUReadChecks.try_emplace(owner,std::move(check));
 frame->orderedCubeRead|=kind==NativePriorRead::Cube;
 if(kind==NativePriorRead::RankAtlas)frame->rankAtlasEvent=event;
 return true;
}

namespace {
struct PresentWatch {
 using Row=PresentPoolWatchRow;
 const char* path{};
 std::array<Row,2048> rows{};
 std::atomic<size_t> n{0};
 static PresentWatch& Instance() noexcept {
  static auto* watch=[] {
   // Callbacks may still be queued during shutdown; no destructed sink is captured.
   auto* w=new PresentWatch;
   const auto* p=std::getenv("BAR_QA_PRESENTED_CSV");
   if(p&&p[0]=='/'){
    w->path=p;
    std::atexit([]{Instance().Dump();});
   }
   return w;
  }();
  return *watch;
 }
 void Dump() const noexcept {
  auto* f=std::fopen(path,"wx");if(!f)return;
  auto size=n.load();
  std::fprintf(f,"# observed=%zu lost=%zu\n",size,size>rows.size()?size-rows.size():0);
  std::fprintf(f,"draw,sim,submit_host,presented_host,present_request,present_callback,gpu_start,gpu_end,gpu_feedback_host\n");
  for(size_t i=0;i<std::min(size,rows.size());++i){
   const auto& r=rows[i];
   std::fprintf(f,"%llu,%llu,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f\n",(unsigned long long)r.draw,(unsigned long long)r.sim,
    r.cpuSubmit,r.presented.load(std::memory_order_acquire),r.presentRequest,r.cb.load(),r.gpuStart.load(),r.gpuEnd.load(),r.gpuFeedbackHost.load());
  }
  std::fclose(f);
 }
};
PresentPoolWatchRow* NewPresentRow(uint64_t draw,uint64_t sim) noexcept {
 if(sim<455||sim>675)return nullptr;
 auto& w=PresentWatch::Instance();
 if(!w.path)return nullptr;
 auto i=w.n.fetch_add(1,std::memory_order_relaxed);
 if(i>=w.rows.size())return nullptr;
 auto* slot=&w.rows[i];slot->draw=draw;slot->sim=sim;
 return slot;
}
void ObservePresent(id<MTLDrawable> drawable,PresentPoolWatchRow* slot) noexcept {
 if(!slot)return;
 slot->cpuSubmit=CACurrentMediaTime();
 // Keep the sequence as scalars only; do not retain the drawable or add a wait.
 [drawable addPresentedHandler:^(id<MTLDrawable> shown){
  slot->cb.store(CACurrentMediaTime(),std::memory_order_relaxed);
  slot->presented.store(shown.presentedTime,std::memory_order_release);
 }];
}
}
void RuntimeLease::PrepareDeferredDrawable(bool orderedGameFrame,uint64_t simulationFrame)
{
 frame->orderedGameFrame=orderedGameFrame;
 frame->simulationFrame=simulationFrame;
 Require(runtime.pendingSubmissions.size()<GameFrameReceiptCapacity(),"Drawable acquisition requires a reclaimed native slot");
 if(PresentBeforeNextAcquire()) {
  for(const auto& previous:runtime.pendingSubmissions) {
   if(!previous->drawableToPresent)continue;
   if(previous->watch)previous->watch->presentRequest=CACurrentMediaTime();
   [previous->drawableToPresent present];
   previous->drawableToPresent=nil;
  }
 }

}
void RuntimeLease::AdmitDeferredGameFrame(uint64_t simulationFrame)
{
 Require(!frame->recording&&!frame->pending&&!runtime.poisoned&&!frame->orderedGameFrame&&frame->simulationFrame==simulationFrame,"Water4 late admission lacks its actual deferred drawable preparation");
 frame->orderedGameFrame=true;
}
bool RuntimeLease::OrderAfterPreviousSubmission(const void* owner,std::function<void()> check,NativePriorRead kind)
{
 Require(owner&&bool(check)&&!frame->recording&&!frame->pending&&!runtime.poisoned,
  "Prior producer ordering requires owned preparation");
 if(!PreparingWhilePending()||runtime.SlotPending(frame->slot))return false;
 frame->priorReadChecks.try_emplace(owner,std::move(check));
 frame->priorReadClasses|=unsigned(kind);
 return true;
}
void RuntimeLease::RetirePreviousSubmission()
{
 RetirePreviousSubmission(nullptr);
}
void RuntimeLease::RetirePreviousSubmission(std::shared_ptr<RuntimePendingSubmission>* completedOwner)
{
 try {
 const auto started=StartPreparationScope();
 runtime.DrainPendingLocked(completedOwner);
 EndPreparationScope(39,started);
 NativeCPUPhaseScope trace(NativeCPUPhaseKind::ReadChecks);
 if(frame->previousRetired){auto receipt=std::exchange(frame->previousRetired,{});receipt();}
 auto checks=std::move(frame->priorReadChecks);frame->priorReadChecks.clear();
 frame->priorReadClasses=0;
 for(const auto& [owner,check]:checks)check();
 auto gpuChecks=std::move(frame->orderedGPUReadChecks);frame->orderedGPUReadChecks.clear();
 for(const auto& [owner,check]:gpuChecks)check();
 } catch(...) {runtime.poisoned=true;runtime.failedFrame=frame;throw;}
}
static bool ResidencyDiffEnabled220(){static const bool value=[](){const char* p=std::getenv("BAR_NATIVE_RESIDENCY_DIFF220");return p&&std::string_view(p)=="1";}();return value;}
static bool ResidencyDiffCounters220(){static const bool value=[](){const char* p=std::getenv("BAR_NATIVE_RESIDENCY_DIFF220_COUNTERS");return p&&std::string_view(p)=="1";}();return value;}
static bool ResidencyBulkEnabled(){static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_RESIDENCY_BULK_DELTA");return p&&std::string_view(p)=="1";}();return v;}
static bool ResidencyFullTiming(){static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_RESIDENCY_FULL_TIMING");return p&&std::string_view(p)=="1";}();return v;}
static bool ResidencyTimeFrame(uint64_t sim){return ResidencyFullTiming()&&sim>=540&&sim<1740;}
static void ReportResidencyFullTiming(const ResidencyCommitTask::Timing& t,uint64_t simulation){
 // Runtime request mutex serializes this caller, across slots/worker threads.
 // Report cumulative sums only every 32 completed residency jobs. No timing
 // probe output, allocation, or shared bookkeeping on the asynchronous worker.
 struct Census {uint64_t n=0,requested=0,added=0,removed=0,diff=0,commit=0,join=0,dispatch=0,worker=0,bulk=0;};
 static Census c;c.n++;c.requested+=t.requested;c.added+=t.added;c.removed+=t.removed;c.diff+=t.diffNs;c.commit+=t.commitNs;c.join+=t.joinNs;c.dispatch+=t.dispatchNs;c.worker+=t.workerDiff220;c.bulk+=t.bulk;
 if(c.n%32==0)LOG("[NativeResidencyFullTiming] sim=%llu samples=%llu requested=%llu added=%llu removed=%llu diff_ns=%llu commit_ns=%llu join_ns=%llu dispatch_ns=%llu worker=%llu bulk=%llu",(unsigned long long)simulation,(unsigned long long)c.n,(unsigned long long)c.requested,(unsigned long long)c.added,(unsigned long long)c.removed,(unsigned long long)c.diff,(unsigned long long)c.commit,(unsigned long long)c.join,(unsigned long long)c.dispatch,(unsigned long long)c.worker,(unsigned long long)c.bulk);
}
void RuntimeLease::CommitResources() { StageResources(false); }
void RuntimeLease::CommitResourcesWhileEncoding() { StageResources(true); }
void RuntimeLease::StageResources(bool overlapEncoding)
{
 if(!runtime.pendingSubmission||runtime.SlotPending(frame->slot))RetirePreviousSubmission();
	Require(!frame->recording && !frame->pending && !runtime.poisoned && !frame->residencyCommit.Active(), "Cannot update residency during Metal4 execution");
 if(runtime.persistentResidency){auto snapshot=runtime.persistentResidency->SnapshotForRecording();if(snapshot)Retain(snapshot);}
	frame->keepResidency = false;
	const bool census = !cpuPhaseStack.context.buffer && cpuPhaseStack.depth && cpuPhaseStack.captureLoop && !CPUPhaseTrace().finished.load(std::memory_order_relaxed) && residencyCensusSamples.load(std::memory_order_relaxed)<128;
	if(census)residencyCensusSamples.fetch_add(1,std::memory_order_relaxed);
	const bool fullTiming=ResidencyTimeFrame(frame->simulationFrame);
	const auto censusStart = census ? SubmissionTraceNow() : 0;
	const auto previousCount = census ? frame->slot->residentAllocations.count : 0;
	uint64_t added=0,removed=0,addedBytes=0,removedBytes=0,textureAdds=0,textureBytes=0,bufferAdds=0,bufferBytes=0;
	id<MTLAllocation> largest[4]={nil,nil,nil,nil};
	uint64_t largestBytes[4]={0,0,0,0};
	// Take ownership before touching staged membership. The original Retain
	// graph also keeps every requested allocation through completion/poison.
	const auto prepCopyStart=StartPreparationScope();
	NSHashTable* next = frame->PublishRequestedAllocations();
	EndPreparationScope(22,prepCopyStart);
 // The exact original synchronous/census and flag-off paths remain below.
 // Publish all caller metadata before dispatch: no table/set reads while active.
 if(overlapEncoding&&!census&&ResidencyDiffEnabled220()){
  const auto ownerStart=StartPreparationScope();
  NSHashTable* old=frame->slot->residentAllocations;
  const auto requested=next.count;
  if(old)DeferCompletedResidencyOwners(frame->WritableRetained(),old,next,runtime.queue);
  InvalidateResidencyTable220(next);
  EndPreparationScope(25,ownerStart);CountPreparationTrace(6,requested);
  frame->residencyCommit.StartDiff220(frame->slot->residencyWorker,frame->slot->residency,
   old,next,requested,StartPreparationScope()!=0||ResidencyDiffCounters220()||fullTiming,ResidencyBulkEnabled());
  // Admission can allocate/throw before dispatch. Publish only after success;
  // this pointer assignment does not read either immutable table or the set.
  frame->slot->residentAllocations=next;
  return;
 }
	const auto prepDiffStart=StartPreparationScope();
	const auto fullDiffStart=fullTiming?SubmissionTraceNow():0;
	for (id<MTLAllocation> allocation in frame->slot->residentAllocations) {
		if (![next containsObject:allocation]) {
			if(census){++removed;removedBytes+=allocation.allocatedSize;}else if(fullTiming)++removed;
			[frame->slot->residency removeAllocation:allocation];
		}
	}
	for (id<MTLAllocation> allocation in next) {
		if (![frame->slot->residentAllocations containsObject:allocation]) {
			if(fullTiming&&!census)++added;
			if(census){
				++added;const uint64_t bytes=allocation.allocatedSize;addedBytes+=bytes;
				if([allocation conformsToProtocol:@protocol(MTLTexture)]){++textureAdds;textureBytes+=bytes;}
				else if([allocation conformsToProtocol:@protocol(MTLBuffer)]){++bufferAdds;bufferBytes+=bytes;}
				for(unsigned i=0;i<4;++i)if(bytes>largestBytes[i]){for(unsigned j=3;j>i;--j){largest[j]=largest[j-1];largestBytes[j]=largestBytes[j-1];}largest[i]=allocation;largestBytes[i]=bytes;break;}
			}
			[frame->slot->residency addAllocation:allocation];
		}
	}
	EndPreparationScope(23,prepDiffStart);
	ResidencyCommitTask::Timing preset;if(fullTiming){preset.diffNs=SubmissionTraceNow()-fullDiffStart;preset.requested=next.count;preset.added=added;preset.removed=removed;}
	// Legacy allocation census remains synchronous so its per-resource timing
	// keeps its old meaning. The bounded resource probe measures this async path.
	if(overlapEncoding && !census) {
		const auto ownerStart=StartPreparationScope();
		NSHashTable* old=frame->slot->residentAllocations;
		if (old) DeferCompletedResidencyOwners(frame->WritableRetained(),old,next,runtime.queue);
		InvalidateResidencyTable220(next);
		frame->slot->residentAllocations=next;
		EndPreparationScope(25,ownerStart);CountPreparationTrace(6,next.count);
		frame->residencyCommit.Start(frame->slot->residencyWorker,frame->slot->residency,old,next,StartPreparationScope()!=0||fullTiming,preset);
		return;
	}
	const auto prepCommitStart=StartPreparationScope();
	const auto censusBeforeCommit=census?SubmissionTraceNow():0;
	[frame->slot->residency commit];
	const auto censusAfterCommit=census?SubmissionTraceNow():0;
	EndPreparationScope(24,prepCommitStart);
	const auto prepOwnerStart=StartPreparationScope();
	if (frame->slot->residentAllocations) DeferCompletedResidencyOwners(frame->WritableRetained(),frame->slot->residentAllocations,next,runtime.queue);
	InvalidateResidencyTable220(next);
	frame->slot->residentAllocations = next;
	EndPreparationScope(25,prepOwnerStart);
	CountPreparationTrace(6,next.count);
	const auto censusAfterOwners=census?SubmissionTraceNow():0;
	// Bound additional between-lease residency; larger requests keep the
	// original completed-lease clear behavior, with no omitted allocation.
	frame->keepResidency = next.count <= 4096 && frame->slot->residency.allocatedSize <= (uint64_t{2} << 30);
	if(cpuPhaseStack.depth&&!cpuPhaseStack.context.buffer)SnapshotResourceMemory(Device(),cpuPhaseStack.slots[cpuPhaseStack.depth-1].sample.frame,frame->slot->allocator);
#ifdef RECOIL_METAL4_LIVE_SCENE
	if(census){
		const auto parent=cpuPhaseStack.slots[cpuPhaseStack.depth-1].sample.id;
		LOG("[NativeResidencyChurn] parent=%llu previous=%llu requested=%llu added=%llu removed=%llu added_bytes=%llu removed_bytes=%llu texture_adds=%llu texture_bytes=%llu buffer_adds=%llu buffer_bytes=%llu diff_with_probe_us=%.3f commit_us=%.3f release_old_owners_us=%.3f keep=%d",
			(unsigned long long)parent,(unsigned long long)previousCount,(unsigned long long)next.count,(unsigned long long)added,(unsigned long long)removed,(unsigned long long)addedBytes,(unsigned long long)removedBytes,
			(unsigned long long)textureAdds,(unsigned long long)textureBytes,(unsigned long long)bufferAdds,(unsigned long long)bufferBytes,
			double(censusBeforeCommit-censusStart)/1000.0,double(censusAfterCommit-censusBeforeCommit)/1000.0,double(censusAfterOwners-censusAfterCommit)/1000.0,int(frame->keepResidency));
		for(unsigned i=0;i<4;++i)if(largest[i]){
			const bool texture=[largest[i] conformsToProtocol:@protocol(MTLTexture)];
			id<MTLTexture> image=texture?(id<MTLTexture>)largest[i]:nil;
			NSString* label=[largest[i] respondsToSelector:@selector(label)]?[(id<MTLResource>)largest[i] label]:nil;if(label.length>160)label=[label substringToIndex:160];
			LOG("[NativeResidencyLargest] parent=%llu rank=%u bytes=%llu texture=%d width=%llu height=%llu format=%llu label=%s",
				(unsigned long long)parent,i,(unsigned long long)largestBytes[i],int(texture),(unsigned long long)image.width,(unsigned long long)image.height,(unsigned long long)image.pixelFormat,label.UTF8String?:"");
		}
	}
#endif
}
void RuntimeLease::FinishResourceCommit()
{
	if(!frame->residencyCommit.Active())return;
 NativeCPUPhaseScope trace(NativeCPUPhaseKind::ResourceCommit);
	try {
		const auto timing=frame->residencyCommit.Finish();
		if(ResidencyTimeFrame(frame->simulationFrame))ReportResidencyFullTiming(timing,frame->simulationFrame);
		CountPreparationTrace(42,timing.commitNs);CountPreparationTrace(43,timing.joinNs);
		CountPreparationTrace(44,timing.dispatchNs);CountPreparationTrace(45,1);
#ifdef RECOIL_METAL4_LIVE_SCENE
  if(timing.workerDiff220&&ResidencyDiffCounters220()){
   static std::atomic<unsigned> receipts{0};
   const auto receipt=receipts.fetch_add(1,std::memory_order_relaxed)+1;
   if(receipt<=32)LOG("[NativeResidencyDiff220] worker_diff=1 receipt=%u requested=%llu added=%llu removed=%llu diff_ns=%llu commit_ns=%llu join_ns=%llu dispatch_ns=%llu",
    receipt,(unsigned long long)timing.requested,(unsigned long long)timing.added,(unsigned long long)timing.removed,
    (unsigned long long)timing.diffNs,(unsigned long long)timing.commitNs,(unsigned long long)timing.joinNs,(unsigned long long)timing.dispatchNs);
  }
#endif
		frame->keepResidency=frame->slot->residentAllocations.count<=4096 && frame->slot->residency.allocatedSize<=(uint64_t{2}<<30);
		if(cpuPhaseStack.depth&&!cpuPhaseStack.context.buffer)SnapshotResourceMemory(Device(),cpuPhaseStack.slots[cpuPhaseStack.depth-1].sample.frame,frame->slot->allocator);
	} catch (...) {
		// A timed-out call cannot be cancelled inside the driver. Its isolated
		// job owns the immutable tables and set; no teardown path may clear
		// that set while the worker is still using it. No frame was submitted.
		if (frame->residencyCommit.TimedOut()) frame->slot->residency = nil;
		runtime.poisoned=true;runtime.failedFrame=frame;throw;
	}
}
uint64_t RuntimeLease::ResidentBytes() const {
	Require(!frame->residencyCommit.Active(),"Residency size requires completed registration");
	return frame->slot->residency.allocatedSize+(runtime.persistentResidency?runtime.persistentResidency->Bytes():0);
}
uint32_t RuntimeLease::AllocationCount() const {
	Require(!frame->residencyCommit.Active(),"Residency count requires completed registration");
	return uint32_t(frame->slot->residency.allocationCount+(runtime.persistentResidency?runtime.persistentResidency->Count():0));
}

id<MTL4CommandBuffer> RuntimeLease::Begin(const std::string& label)
{
	Require(!frame->recording && !frame->pending && !runtime.poisoned &&
  (!runtime.pendingSubmission||(frame->previousRetired&&!runtime.SlotPending(frame->slot))),
  "Metal4 command memory is not independently retired for recording");
 frame->recordedWhilePending=bool(runtime.pendingSubmission);
 frame->CloseOwnerGraph89();
	BeginSubmissionTraceEncoding(this);
	frame->slot->command.label = String(label);
	[frame->slot->command beginCommandBufferWithAllocator:frame->slot->allocator];
	frame->recording = true;
 if(runtime.persistentResidency)runtime.persistentResidency->Bind(frame->slot->command);
	return frame->slot->command;
}

namespace {
void ReportAllocationPreparation148(const RuntimeFrameResources& frame,uint64_t frameIndex) {
#ifdef RECOIL_METAL4_LIVE_SCENE
 static std::atomic<bool> overlapReported{false};
 if(!InterventionTwoInFlight()&&frameIndex>=300&&frame.recordedWhilePending&&!overlapReported.exchange(true,std::memory_order_relaxed))
  LOG("[NativeRecord158] frame=%llu pending_at_begin=1 independent_command_slot=1 gpu_pending_limit=1 prior_retired_before_submit=1",(unsigned long long)frameIndex);
 static std::atomic<bool> reported{false};
 if(frameIndex<300 || frame.requestedAllocations.count<256 || reported.load(std::memory_order_relaxed))return;
 if(reported.exchange(true,std::memory_order_relaxed))return;
 const auto unique=frame.requestedAllocations.count;
 LOG("[NativeAllocation148] frame=%llu requests=%llu unique=%llu omitted_owner_appends=%llu completion_graph_entries=%llu",
  (unsigned long long)frameIndex,(unsigned long long)frame.allocationRequests148,(unsigned long long)unique,
  (unsigned long long)(frame.allocationRequests148-unique),(unsigned long long)frame.retained.count);
#endif
}
}

void RuntimeLease::SubmitAndDefer(Clock::time_point preparationStart, uint64_t frameIndex,
 id<MTLDrawable> drawable, uint64_t sourceDraw, double drawableEnvelopeMs, std::function<void(const FrameMetrics&)> retire)
{
 Require(!runtime.poisoned, "Cannot submit a poisoned Metal4 request");
 FinishResourceCommit();
 std::shared_ptr<RuntimePendingSubmission> completedPredecessor186;
 const bool adjacentEligible=frame->orderedGameFrame&&runtime.pendingSubmission&&runtime.pendingSubmission->orderedGameFrame;
 const bool queueBehind=InterventionTwoInFlight()&&adjacentEligible&&frame->priorReadChecks.empty()&&
  (!frame->rankAtlasEvent||frame->rankAtlasEvent==runtime.pendingSubmission->eventValue);
 const bool counted=DeferredPresentAtRetirement()&&frame->simulationFrame>=540&&frame->simulationFrame<1740;
 if(counted){
  auto& stats=runtime.pendingGameStats;
  ++stats.submitted;
  stats.eligible+=frame->orderedGameFrame;
  stats.adjacentEligible+=adjacentEligible;
  stats.noPredecessor+=!runtime.pendingSubmission;
  stats.orderedCube+=queueBehind&&frame->orderedCubeRead;
  if(adjacentEligible&&!frame->priorReadChecks.empty()){
   ++stats.blockedReads;
   stats.blockedCube+=bool(frame->priorReadClasses&unsigned(NativePriorRead::Cube));
   stats.blockedInfo+=bool(frame->priorReadClasses&unsigned(NativePriorRead::WorldInfo));
   stats.blockedRTT+=bool(frame->priorReadClasses&unsigned(NativePriorRead::ScreenTarget));
   stats.blockedBloom+=bool(frame->priorReadClasses&unsigned(NativePriorRead::Bloom));
   stats.blockedPostprocess+=bool(frame->priorReadClasses&unsigned(NativePriorRead::Postprocess));
   stats.blockedTerrainInfo+=bool(frame->priorReadClasses&unsigned(NativePriorRead::TerrainInfo));
   stats.blockedBumpWater+=bool(frame->priorReadClasses&unsigned(NativePriorRead::BumpWater));
   stats.unclassified+=!frame->priorReadClasses||bool(frame->priorReadClasses&unsigned(NativePriorRead::Unclassified));
  }
 }
 if(!queueBehind)RetirePreviousSubmission(&completedPredecessor186);
 else if(frame->previousRetired){
  auto receipt=std::exchange(frame->previousRetired,{});
  try{receipt();}catch(...){PoisonAfterBegin();throw;}
 }
 const bool capacityAvailable=queueBehind ? runtime.pendingSubmissions.size()<GameFrameLimit().submissions : runtime.pendingSubmissions.empty();
 Require(frame->recording&&!frame->pending&&capacityAvailable&&
  !runtime.SlotPending(frame->slot)&&bool(retire)&&drawable!=nil,
  "Deferred Metal4 submission requires a free slot and an owned presentation");
 const auto predecessorEvent=queueBehind?runtime.pendingSubmission->eventValue:0;
 Require(runtime.nextEventValue != std::numeric_limits<uint64_t>::max(), "Metal4 completion event exhausted its monotonic value range");
 static const bool testFeedbackPin=[]{
  const auto* f=std::getenv("BAR_QA_DRAWABLE_PIN_TO_FEEDBACK");
  return f&&f[0]=='1'&&f[1]=='\0';
 }();
 const bool feedbackPin=testFeedbackPin&&InterventionTwoInFlight()&&frame->orderedGameFrame;
 // Seal the same immutable graph, minus this wrapper object only. Existing
 // color texture/attachment allocations and independent screenshot pins remain.
 auto* retained=frame->WritableRetained();
 if(feedbackPin)[retained removeObjectIdenticalTo:drawable];
 else [retained addObject:drawable];
 ReportAllocationPreparation148(*frame,frameIndex);
 OwnerGraphPinReport89(*frame,frameIndex,SourceSubmission(),ContextIdentity(),this,1,bool(runtime.persistentResidency));
 auto pending=std::make_shared<RuntimePendingSubmission>(frame);
 pending->orderedGameFrame=frame->orderedGameFrame;
 if(feedbackPin){
  pending->gpuFeedbackDrawable=drawable;
#ifdef RECOIL_METAL4_LIVE_SCENE
  static bool reportedFeedbackPin=false;
  if(!reportedFeedbackPin&&frame->simulationFrame>=300){reportedFeedbackPin=true;
   LOG("[QADrawableFeedbackPin] routed=1 frame=%llu texture_owners_unchanged=1", (unsigned long long)frame->simulationFrame);
  }
#endif
 }
 pending->orderedGPUReadChecks.swap(frame->orderedGPUReadChecks);
 if(DeferredPresentAtRetirement() && (!PresentAfterSubmitCap2() || PresentBeforeNextAcquire()))pending->drawableToPresent=drawable;
 pending->traceIdentity=frame->traceIdentity;pending->traceIdentity.submission=SourceSubmission();
 if(pending->traceIdentity.lease)pending->traceIdentity.runtimeIndex=frameIndex;
#ifdef RECOIL_METAL4_LIVE_SCENE
 static std::atomic<bool> reported175{false};
 if (frameIndex>=300 && !reported175.load(std::memory_order_relaxed) &&
     frame->requestedAllocations.count>=256 && !reported175.exchange(true,std::memory_order_relaxed)) {
  LOG("[NativeSubmission175] index=%llu request_entries=%llu request_table_shared=%u graph_entries=%llu deferred_graph_shared=%u",
   (unsigned long long)frameIndex,(unsigned long long)frame->requestedAllocations.count,
   unsigned(frame->requestedAllocations==frame->slot->residentAllocations),
   (unsigned long long)pending->resources.retained.count,unsigned(pending->resources.retained==frame->retained));
 }
#endif
 pending->retire=std::move(retire);pending->metrics.frameIndex=frameIndex;
 pending->probe=BeginFrameOverlapProbe(frame->simulationFrame);
 pending->watch=NewPresentRow(sourceDraw,frame->simulationFrame);
 if(auto* p=pending->probe){
  p->frame=frameIndex;p->sim=frame->simulationFrame;p->draw=sourceDraw;p->drawableEnvelopeMs=drawableEnvelopeMs;
  p->predecessor=predecessorEvent;p->pendingAtSubmit=runtime.pendingSubmissions.size()+1;
  const auto& t=pending->traceIdentity;
  p->request=t.request;p->job=t.job;p->lease=t.lease;p->submission=t.submission;
  p->workerSim=t.simulation;p->workerDraw=t.draw;
 }
 if constexpr(NativeCPUTimingInstrumentation)pending->metrics.cpuCommandPrepMs=Milliseconds(preparationStart);
 MTL4CommitOptions* options=[MTL4CommitOptions new];
 [options addFeedbackHandler:^(id<MTL4CommitFeedback> feedback){
  (void)pending->resources.retained.count;
  pending->error=feedback.error;
  if(!pending->error){
   const double start89=feedback.GPUStartTime,end89=feedback.GPUEndTime;
   if(start89>0.0&&end89>start89)pending->sceneTime89=(end89-start89)*1000.0;
  }
  // On error preserve the drawable pin with the quarantined submission.
  // Presentation ownership is distinct and is held until the existing present call.
  if(pending->error==nil&&feedbackPin)pending->gpuFeedbackDrawable=nil;
  if(pending->probe){pending->probe->gpuStart=feedback.GPUStartTime;pending->probe->gpuEnd=feedback.GPUEndTime;}
  if(auto* watch=pending->watch){
   watch->gpuStart.store(feedback.GPUStartTime,std::memory_order_relaxed);watch->gpuEnd.store(feedback.GPUEndTime,std::memory_order_relaxed);
   watch->gpuFeedbackHost.store(CACurrentMediaTime(),std::memory_order_release);
  }
  dispatch_semaphore_signal(pending->feedback);
 }];
 [frame->slot->command useResidencySet:frame->slot->residency];
 [frame->slot->command endCommandBuffer];frame->recording=false;
 pending->eventValue=++runtime.nextEventValue;
 if(pending->traceIdentity.lease)pending->traceIdentity.event=pending->eventValue;
 if(pending->probe)pending->probe->event=pending->eventValue;
 pending->uniformSources220=TerrainUniformSources220(pending->resources.retained);
 pending->uniformReceipt220=StampTerrainUniform220(runtime.queue,pending->uniformSources220,pending->eventValue);
 if(ResidencyReleaseEnabled220()||ResidencyReleaseCounters220()){
  // Receipt pins exactly the table bound to this slot, never a requested-only table.
  if(frame->requestedAllocations==frame->slot->residentAllocations){pending->retirementTable220=frame->slot->residentAllocations;StampResidencyTable220(runtime.queue,pending->retirementTable220,pending->eventValue);}
  else {InvalidateResidencyTable220(frame->slot->residentAllocations);InvalidateResidencyTable220(frame->requestedAllocations);}
 }
 // Publish the quarantine owner before committing anything to the GPU.
 runtime.pendingSubmissions.push_back(pending);runtime.pendingSubmission=pending;frame->pending=true;
 NativeCPUPhaseScope submitTrace(NativeCPUPhaseKind::Submit);submitTrace.Identity(pending->traceIdentity);
 id<MTL4CommandBuffer> commands[]={frame->slot->command};
 const auto submitted=Clock::now();
 if(pending->probe)pending->probe->submit=FrameOverlapHostTime();
 // A whole-command dependency protects same-queue attachment reuse (RAW,
 // WAR and WAW), including texture views and non-postprocess scratch. The
 // CPU-only producer checks above still force the serial path.
 if(predecessorEvent)[runtime.queue waitForEvent:runtime.completionEvent value:predecessorEvent];
 ObservePresent(drawable,pending->watch);
 [runtime.queue waitForDrawable:drawable];
 [runtime.queue commit:commands count:1 options:options];
 if(predecessorEvent && frame->rankAtlasEvent==predecessorEvent) {
  if(!rankAtlasBorrowStats.queued)rankAtlasBorrowStats.firstSim=frame->simulationFrame;
  ++rankAtlasBorrowStats.queued;
 }
 [runtime.queue signalDrawable:drawable];
 if(!pending->drawableToPresent){if(pending->watch)pending->watch->presentRequest=CACurrentMediaTime();[drawable present];}
 [runtime.queue signalEvent:runtime.completionEvent value:pending->eventValue];
 if(counted&&predecessorEvent){
  auto& stats=runtime.pendingGameStats;
  ++stats.joined;
  const auto lastCompleted=runtime.completionEvent.signaledValue;
  stats.twoPending+=lastCompleted<predecessorEvent;
  if(runtime.pendingSubmissions.size()==3) {
   ++frame->slot->submittedAtThree;
   // Ordered events make an unsignaled oldest ticket a witness for all three.
   frame->slot->threeOutstanding+=lastCompleted<runtime.pendingSubmissions.front()->eventValue;
  }
 }
 submitTrace.Finish();
 if constexpr(NativeCPUTimingInstrumentation)pending->metrics.cpuSubmissionMs=Milliseconds(submitted);
 // Release on this same serialized caller, before another preparation can
 // acquire pool slots. No extra pending GPU frame or deferred cleanup queue.
#ifdef RECOIL_METAL4_LIVE_SCENE
 static std::atomic<bool> reported186{false};
 const bool report186=!InterventionTwoInFlight() && completedPredecessor186 && frameIndex>=600 &&
  !reported186.exchange(true,std::memory_order_relaxed);
 const auto graphEntries186=report186?completedPredecessor186->resources.retained.count:0;
 const auto ownerReferences186=report186?completedPredecessor186.use_count():0;
 const auto releaseStart186=report186?SubmissionTraceNow():0;
#endif
 // Capture only proven pure-CPU leaves immediately before the original
 // caller-side graph destruction, after the successor has been committed.
 NativeCPUTraceRelationScope releaseIdentity(completedPredecessor186?completedPredecessor186->traceIdentity:NativeCPUTraceIdentity{});
 NativeCPUPhaseScope ownerReleaseTrace(NativeCPUPhaseKind::CompletedOwnerRelease);
 if(!completedPredecessor186)ownerReleaseTrace.Status(3);
 TerrainUniformAttempt220 uniformAttempt220;
 __strong M4TerrainUniformJob220* uniformJob220=nil;
 if(completedPredecessor186)uniformJob220=PrepareTerrainUniformRelease220(runtime.queue,
  completedPredecessor186->uniformSources220,completedPredecessor186->uniformReceipt220,
  completedPredecessor186->eventValue,frameIndex,uniformAttempt220);
 completedPredecessor186.reset();
 DispatchTerrainUniformRelease220(runtime.queue,uniformJob220,uniformAttempt220);
 uniformJob220=nil;
 ownerReleaseTrace.Finish();
#ifdef RECOIL_METAL4_LIVE_SCENE
 if(report186)LOG("[NativeRetirement186] submission=%llu completed_graph_entries=%llu owner_references_at_release=%ld release_ns=%llu release_after_submit=1 same_thread=1 pending_gpu_limit=1 early_drains_unchanged=1 gain=unknown",
  (unsigned long long)frameIndex,(unsigned long long)graphEntries186,
  ownerReferences186,(unsigned long long)(SubmissionTraceNow()-releaseStart186));
#endif
 if(ResidencyReleaseEnabled220()||ResidencyReleaseCounters220())ReleaseCompletedResidencyOwners220(frame->retained,runtime.queue,frameIndex);
 else ReleaseCompletedResidencyOwners(frame->retained);
 // Only this successful transfer permits a pending lease to end without poison.
 frame->completionTransferred=true;
 if(pending->probe)pending->probe->returned=FrameOverlapHostTime();
 // The existing synchronous trace cannot represent a CPU-update gap as a wait.
 EndSubmissionTraceLease(this);
}

void Runtime::DrainPendingLocked()
{
 DrainPendingLocked(nullptr);
}
void Runtime::DrainPendingLocked(std::shared_ptr<RuntimePendingSubmission>* completedOwner)
{
 while(!pendingSubmissions.empty())DrainOldestLocked(completedOwner);
}
bool Runtime::SlotPending(const std::shared_ptr<RuntimeFrameSlot>& slot) const
{
 for(const auto& pending:pendingSubmissions)if(pending->resources.owner->slot==slot)return true;
 return false;
}
void Runtime::DrainOldestLocked(std::shared_ptr<RuntimePendingSubmission>* completedOwner)
{
 if(pendingSubmissions.empty())return;
 Require(!poisoned,"Cannot retire a poisoned deferred Metal4 request");
 auto identity=pendingSubmissions.front()->traceIdentity;
 if(cpuPhaseStack.context.buffer)identity.event=pendingSubmissions.front()->eventValue;
 NativeCPUTraceRelationScope retiredIdentity(identity);
 NativeCPUPhaseScope retireTrace(NativeCPUPhaseKind::RuntimeRetire);
 if(!identity.job)retireTrace.Status(4); // Exact event, unavailable boundary job.
 auto pending=pendingSubmissions.front();auto frame=pending->resources.owner;
 try {
  const auto start=Clock::now();
  if(pending->probe){pending->probe->drain=FrameOverlapHostTime();pending->probe->ready=completionEvent.signaledValue>=pending->eventValue;}
  {NativeCPUPhaseScope trace(NativeCPUPhaseKind::EventWait);
   Require([completionEvent waitUntilSignaledValue:pending->eventValue timeoutMS:30000],"GPU completion shared-event timeout (30 seconds)");}
  if(pending->probe)pending->probe->eventDone=FrameOverlapHostTime();
  {NativeCPUPhaseScope trace(NativeCPUPhaseKind::FeedbackWait);
   Require(dispatch_semaphore_wait(pending->feedback,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC))==0,"MTL4 commit feedback timeout (30 seconds)");}
  if constexpr(NativeCPUTimingInstrumentation)pending->metrics.cpuCompletionWaitMs=Milliseconds(start);
  frame->pending=false;
  if(pending->probe){pending->probe->done=FrameOverlapHostTime();pending->probe->success=pending->error==nil;pending->probe->complete.store(true,std::memory_order_release);}
  if(pending->error!=nil) {
   NSString* details=pending->error.userInfo.description;
   if(details.length>4096)details=[details substringToIndex:4096];
   throw std::runtime_error("GPU reported deferred failure: "+Error(pending->error)+"; userInfo="+(details.UTF8String?:""));
  }
  for(const auto& [owner,check]:pending->orderedGPUReadChecks)check();
  {NativeCPUPhaseScope trace(NativeCPUPhaseKind::AllocatorReset);[frame->slot->allocator reset];}
  // Same completion order as the synchronous renderer; no acknowledgment on
  // submission, event timeout, feedback timeout, or GPU execution failure.
  {NativeCPUPhaseScope trace(NativeCPUPhaseKind::GPUCallback);sceneFeedback89::DuringRetire scope89(pending->sceneTime89);pending->retire(pending->metrics);}
  NativeCPUPhaseScope cleanupTrace(NativeCPUPhaseKind::ResidencyCleanup);
  if(!frame->keepResidency){[frame->slot->residency removeAllAllocations];[frame->slot->residency commit];frame->slot->residentAllocations=nil;}
  // Publish only after every successful retirement action. On failure the
  // original pending owner remains quarantined, with no completion handoff.
  CompleteResidencyTable220(queue,pending->retirementTable220,pending->eventValue);
  CompleteTerrainUniform220(queue,pending->uniformReceipt220,pending->eventValue);
  if(pending->drawableToPresent){
   if(pending->watch)pending->watch->presentRequest=CACurrentMediaTime();
   [pending->drawableToPresent present];
#ifdef RECOIL_METAL4_LIVE_SCENE
   static bool reportedPresent=false;
   if(!reportedPresent&&pending->metrics.frameIndex>=300){
    LOG("[NativePendingGame] retired_and_present_requested=1 event=%llu",(unsigned long long)pending->eventValue);
    reportedPresent=true;
   }
#endif
  }
  if(completedOwner)*completedOwner=pending;
  pendingSubmissions.pop_front();
  pendingSubmission=pendingSubmissions.empty()?nullptr:pendingSubmissions.back();
 } catch(...) {
  poisoned=true;failedFrame=frame;unsafePendingWork=frame->pending;
  if(!frame->pending){
   // The oldest ticket reached terminal feedback. Discard any younger
   // result, keep its graph until terminal, and never publish or present it.
   for(const auto& ticket:pendingSubmissions){
    if(!ticket->resources.owner->pending)continue;
    if([completionEvent waitUntilSignaledValue:ticket->eventValue timeoutMS:30000]&&
       dispatch_semaphore_wait(ticket->feedback,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC))==0)
     ticket->resources.owner->pending=false;
   }
  }
  for(const auto& ticket:pendingSubmissions)unsafePendingWork=unsafePendingWork||ticket->resources.owner->pending;
  // Keep pendingSubmission and its renderer owners quarantined as well.
  throw;
 }
}

FrameMetrics RuntimeLease::SubmitAndWait(Clock::time_point preparationStart, uint64_t frameIndex, id<MTLDrawable> drawable)
{
	FinishResourceCommit();
	RetirePreviousSubmission();
	Require(frame->recording && !frame->pending && !runtime.pendingSubmission && !runtime.poisoned, "Metal4 submission requires one recording command buffer and retired predecessor");
	Require(runtime.nextEventValue != std::numeric_limits<uint64_t>::max(), "Metal4 completion event exhausted its monotonic value range");
	const auto trace=BeginSubmissionTraceSubmit(this);
	[frame->slot->command useResidencySet:frame->slot->residency];
 [frame->slot->command endCommandBuffer];
	frame->recording = false;
	FrameMetrics metrics;
	metrics.frameIndex = frameIndex;
	if constexpr (NativeCPUTimingInstrumentation) metrics.cpuCommandPrepMs = Milliseconds(preparationStart);
	struct Feedback {
		explicit Feedback(const std::shared_ptr<RuntimeFrameResources>& owner): resources(owner) {}
		RuntimeSubmissionResources resources;
		__strong NSError* error = nil;
		double start = 0;
		double end = 0;
	};
	if (drawable != nil) [frame->WritableRetained() addObject:drawable];
	ReportAllocationPreparation148(*frame,frameIndex);
 OwnerGraphPinReport89(*frame,frameIndex,SourceSubmission(),ContextIdentity(),this,2,bool(runtime.persistentResidency));
	const auto feedback = std::make_shared<Feedback>(frame);
	dispatch_semaphore_t feedbackSemaphore = dispatch_semaphore_create(0);
	MTL4CommitOptions* options = [MTL4CommitOptions new];
	// Capture only a deadline in the asynchronous block, not all CPU timestamps.
	const auto traceGPUDeadline=trace.active?trace.deadline:0;
	[options addFeedbackHandler:^(id<MTL4CommitFeedback> result) {
		// The callback owns both native objects and the C++ pool write-exclusion
		// pins, even if a timeout unwinds the submitting lease.
		(void)feedback->resources.retained.count;
		feedback->error = result.error;
		if constexpr (NativeGPUTimingInstrumentation) {
			feedback->start = result.GPUStartTime;
			feedback->end = result.GPUEndTime;
		} else if (SubmissionTraceWantsGPU({traceGPUDeadline!=0,traceGPUDeadline})) {
			feedback->start = result.GPUStartTime;
			feedback->end = result.GPUEndTime;
		}
		dispatch_semaphore_signal(feedbackSemaphore);
	}];
	InvalidateResidencyTable220(frame->slot->residentAllocations);
	InvalidateResidencyTable220(frame->requestedAllocations);
	const uint64_t eventValue = ++runtime.nextEventValue;
	frame->pending = true;
	const auto submissionStart = Clock::now();
	id<MTL4CommandBuffer> commands[] = {frame->slot->command};
	if (drawable != nil) [runtime.queue waitForDrawable:drawable];
	[runtime.queue commit:commands count:1 options:options];
	if (drawable != nil) {
		[runtime.queue signalDrawable:drawable];
		[drawable present];
	}
	[runtime.queue signalEvent:runtime.completionEvent value:eventValue];
	if constexpr (NativeCPUTimingInstrumentation) metrics.cpuSubmissionMs = Milliseconds(submissionStart);
	const auto traceSubmitted=SubmissionTraceStamp(trace);
	// Only the already-completed previous request loses owners here. The
	// current request keeps its next-table and immutable feedback graph.
	const auto releaseStart=StartPreparationScope();
	ReleaseCompletedResidencyOwners(frame->retained);
	EndPreparationScope(26,releaseStart);
	const auto traceCleanupDone=SubmissionTraceStamp(trace);
	const auto waitStart = Clock::now();
	Require([runtime.completionEvent waitUntilSignaledValue:eventValue timeoutMS:30000], "GPU completion shared-event timeout (30 seconds)");
	const auto traceEventDone=SubmissionTraceStamp(trace);
	Require(dispatch_semaphore_wait(feedbackSemaphore, dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC)) == 0,
		"MTL4 commit feedback timeout (30 seconds)");
	const auto traceFeedbackDone=SubmissionTraceStamp(trace);
	if constexpr (NativeCPUTimingInstrumentation) metrics.cpuCompletionWaitMs = Milliseconds(waitStart);
	// Both completion mechanisms have retired the submission, even when its
	// feedback reports an error. Reuse is poisoned on error; teardown is safe.
	frame->pending = false;
	if (feedback->error != nil) {
		runtime.poisoned = true;
		// Failure-only context: preserve the queue's detailed error without
		// enabling shader validation or collecting successful-frame timings.
		NSString* details = feedback->error.userInfo.description;
		if (details.length > 4096) details = [details substringToIndex:4096];
		const auto text = [](NSString* value) -> std::string {
			const char* utf8 = value.UTF8String;
			return utf8 != nullptr ? std::string(utf8) : std::string();
		};
		throw std::runtime_error("GPU reported failure: " + Error(feedback->error) +
			"; command=" + text(frame->slot->command.label) +
			"; domain=" + text(feedback->error.domain) +
			"; code=" + std::to_string(static_cast<long long>(feedback->error.code)) +
			"; userInfo=" + text(details));
	}
	if constexpr (NativeGPUTimingInstrumentation) {
		if (std::isfinite(feedback->start) && std::isfinite(feedback->end) && feedback->start > 0 && feedback->end >= feedback->start)
			metrics.gpuExecutionMs = (feedback->end - feedback->start) * 1000.0;
	}
	// Both the queue event and feedback completed before command memory reuse.
	[frame->slot->allocator reset];
	FinishSubmissionTrace(trace,traceSubmitted,traceEventDone,traceFeedbackDone,eventValue,frameIndex,
		drawable!=nil,feedback->start,feedback->end,traceCleanupDone);
	RestartSubmissionTraceRequest(this);
	return metrics;
}

} // namespace rendering::metal4

namespace rendering {
bool Metal4MemoryReportingEnabled()
{
	static const bool enabled = video_memory::OptedIn(std::getenv("BAR_NATIVE_GPU_MEMORY_REPORT"));
	return enabled;
}

video_memory::MetalSample QueryMetal4MemorySample()
{
	@autoreleasepool {
		id<MTLDevice> device = metal4::SharedRuntime().Device();
		return {device.recommendedMaxWorkingSetSize, static_cast<std::uint64_t>(device.currentAllocatedSize)};
	}
}

DeviceCapabilities QueryMetal4Capabilities()
{
	@autoreleasepool { return metal4::SharedRuntime().Capabilities(); }
}
} // namespace rendering
