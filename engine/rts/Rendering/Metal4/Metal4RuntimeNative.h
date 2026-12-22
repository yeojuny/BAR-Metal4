/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#ifndef __OBJC__
#error "Metal4RuntimeNative.h is private to Objective-C++ native rendering"
#endif

#include "../Backend/RenderTypes.h"
#include "../Backend/NativeSubmissionReadScope.h"
#include "../Backend/NativeUIBindingResolverOwner.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <chrono>
#include <mutex>
#include <map>
#include <memory>
#include <functional>
#include <deque>
#include <stdexcept>

namespace rendering { struct NativeWaterGroundSourceFrame; }
namespace rendering::metal4 {

// The normal game target already defines RECOIL_METAL4_LIVE_SCENE.
// Standalone development tools retain their requested shader checks and timing.
#ifdef RECOIL_METAL4_LIVE_SCENE
inline constexpr bool NativeDiagnosticInstrumentation = false;
#else
inline constexpr bool NativeDiagnosticInstrumentation = true;
#endif

// Isolated comparison builds must select all three axes explicitly and use
// identical definitions in every translation unit. With no selectors, preserve
// the production/development policy above, including constructor/cache inputs.
#if defined(RECOIL_METAL4_COMPARE_VALIDATION) || defined(RECOIL_METAL4_COMPARE_CPU_TIMING) || defined(RECOIL_METAL4_COMPARE_GPU_TIMING)
#if !defined(RECOIL_METAL4_LIVE_SCENE)
#error "Metal4 comparison selectors require the live-scene diagnostic target"
#endif
#if !defined(RECOIL_METAL4_COMPARE_VALIDATION) || !defined(RECOIL_METAL4_COMPARE_CPU_TIMING) || !defined(RECOIL_METAL4_COMPARE_GPU_TIMING)
#error "Define validation, CPU timing and GPU timing comparison selectors together"
#endif
static_assert(RECOIL_METAL4_COMPARE_VALIDATION == 0 || RECOIL_METAL4_COMPARE_VALIDATION == 1);
static_assert(RECOIL_METAL4_COMPARE_CPU_TIMING == 0 || RECOIL_METAL4_COMPARE_CPU_TIMING == 1);
static_assert(RECOIL_METAL4_COMPARE_GPU_TIMING == 0 || RECOIL_METAL4_COMPARE_GPU_TIMING == 1);
inline constexpr bool NativeCPUTimingInstrumentation = RECOIL_METAL4_COMPARE_CPU_TIMING != 0;
inline constexpr bool NativeGPUTimingInstrumentation = RECOIL_METAL4_COMPARE_GPU_TIMING != 0;
#else
inline constexpr bool NativeCPUTimingInstrumentation = NativeDiagnosticInstrumentation;
inline constexpr bool NativeGPUTimingInstrumentation = NativeDiagnosticInstrumentation;
#endif

constexpr MTLShaderValidation ShaderValidationMode(bool requested) noexcept
{
#ifdef RECOIL_METAL4_COMPARE_VALIDATION
	// Override at the actual pipeline option: live defaults/requested values
	// stay fixed across cells and must not silently turn a V1 cell back off.
	(void)requested;
	return RECOIL_METAL4_COMPARE_VALIDATION != 0 ? MTLShaderValidationEnabled : MTLShaderValidationDisabled;
#else
	return NativeDiagnosticInstrumentation && requested ? MTLShaderValidationEnabled : MTLShaderValidationDisabled;
#endif
}

// This clock is used only for renderer diagnostic durations, never simulation
// time, animation, completion events or timeout deadlines.
struct Clock : std::chrono::steady_clock {
	static time_point now() noexcept {
		if constexpr (NativeCPUTimingInstrumentation) return std::chrono::steady_clock::now();
		return {};
	}
};
double Milliseconds(Clock::time_point start, Clock::time_point end = Clock::now());
NSString* String(const std::string& value);
std::string Error(NSError* error);
void Require(bool condition, const std::string& message);
// Literal diagnostics must not allocate a temporary string on successful checks.
// Preserve every condition and failure; expose the successful branch to callers.
inline void Require(bool condition, const char* message)
{
	if (!condition) throw std::runtime_error(message);
}

class TerrainInfoLeaseReceipts;
class TerrainShadingLeaseReceipts;
class CompletedCubeLeaseReceipts;
class CubeLeaseSamplers;
class WorldTexturePreparationJournal;
class CUSSharedPreparationScope;
class ParticleAtlasPreparationJournal;
struct ScreenMipOwnerIdentity;
class ScreenMipPreparationJournal;
class ScreenMipLeaseJournals;
class RuntimeLease;
class RuntimeCleanupLease;
struct RuntimeFrameSlot;
struct RuntimeFrameResources;
struct PostprocessTextureStorage181;
struct RuntimePendingSubmission;
struct PublishedRequestState;
class InterventionPersistentResidency;
enum class NativePriorRead : unsigned {
 Unclassified=1, Cube=2, WorldInfo=4, ScreenTarget=8, Bloom=16, Postprocess=32, TerrainInfo=64, BumpWater=128, RankAtlas=256
};

// One actual native context for both asset and screen passes. All requests hold
// a serialized lease; the monotonically increasing shared event spans requests.
// This private device is also available for a future surface AttachWithDevice.
class Runtime {
public:
	Runtime();
	~Runtime();
	DeviceCapabilities Capabilities() const { return capabilities; }
	id<MTLDevice> Device() const { return device; }
	bool CanSafelyDetach();
	bool ReclaimOldestForSceneCapacity();
	void ReportPendingGameStats();
private:
	struct ShaderSource {
		__weak id<MTLLibrary> original=nil;
		__strong MTL4LibraryDescriptor* descriptor=nil;
		__strong id<MTLLibrary> sampleLibrary=nil;
	};
	std::map<std::uintptr_t,ShaderSource> shaderSources;
	std::unique_ptr<InterventionPersistentResidency> persistentResidency;
	DeviceCapabilities capabilities;
	__strong id<MTLDevice> device = nil;
	__strong id<MTL4CommandQueue> queue = nil;
	// Separate intervention: optional third recording slot and bounded two-ticket queue.
	std::shared_ptr<RuntimeFrameSlot> frameSlot;
	__strong id<MTLSharedEvent> completionEvent = nil;
	__strong id<MTL4Compiler> compiler = nil;
	std::mutex requestMutex;
	uint64_t nextEventValue = 0;
	std::shared_ptr<RuntimeFrameResources> failedFrame;
	std::shared_ptr<RuntimePendingSubmission> pendingSubmission; // newest, for predecessor contracts
	std::deque<std::shared_ptr<RuntimePendingSubmission>> pendingSubmissions;
	struct PendingGameStats {
		unsigned long long submitted=0, eligible=0, adjacentEligible=0, joined=0, twoPending=0;
		unsigned long long noPredecessor=0, blockedReads=0, blockedCube=0, blockedInfo=0, blockedRTT=0;
		unsigned long long blockedBloom=0, blockedPostprocess=0, blockedTerrainInfo=0, blockedBumpWater=0, unclassified=0;
		unsigned long long capacityReclaims=0, orderedCube=0;
	} pendingGameStats;
	void DrainOldestLocked(std::shared_ptr<RuntimePendingSubmission>* completedOwner = nullptr);
	bool SlotPending(const std::shared_ptr<RuntimeFrameSlot>&) const;
	void DrainPendingLocked();
	void DrainPendingLocked(std::shared_ptr<RuntimePendingSubmission>* completedOwner);
	bool poisoned = false;
	bool unsafePendingWork = false;
	friend class RuntimeLease;
	friend class RuntimeCleanupLease;
};

Runtime& SharedRuntime();

// Hold the same serialization lock while releasing already-retired resources.
// A completed GPU error forbids another execution lease but still permits safe
// cleanup. This guard exposes no device, command, or submission operations.
class RuntimeCleanupLease {
public:
	enum class Retirement { DrainOnCaller, RequireAlreadyRetired };
 explicit RuntimeCleanupLease(Runtime& runtime = SharedRuntime(),Retirement retirement = Retirement::DrainOnCaller);
	RuntimeCleanupLease(const RuntimeCleanupLease&) = delete;
	RuntimeCleanupLease& operator=(const RuntimeCleanupLease&) = delete;
private:
	std::unique_lock<std::mutex> lock;
};

class RuntimeLease {
public:
 enum class Retirement { DrainOnCaller, RequireAlreadyRetired };
 explicit RuntimeLease(Retirement,Runtime& runtime = SharedRuntime());
	explicit RuntimeLease(Runtime& runtime = SharedRuntime());
 // Owned preparation/recording may precede retirement on an independent slot.
 // Every submit still requires the preceding event AND feedback to retire.
 explicit RuntimeLease(std::function<void()> previousRetired, Runtime& runtime = SharedRuntime());
 void RetirePreviousSubmission();
 bool PreparingWhilePending() const;
 uint64_t PendingEventForSource(uint64_t sourceSubmission) const noexcept;
 bool OrderGPUReadAfterSubmission(const void* owner,uint64_t source,uint64_t event,std::function<void()> check,
  NativePriorRead kind);
 void PrepareDeferredDrawable(bool orderedGameFrame,uint64_t simulationFrame);
 void AdmitDeferredGameFrame(uint64_t simulationFrame);
 // Admit only a pinned, already encoded predecessor. The supplied check must
 // establish its actual completion before this lease can submit GPU work.
 bool OrderAfterPreviousSubmission(const void* owner,std::function<void()> check,NativePriorRead kind);
	~RuntimeLease();
	RuntimeLease(const RuntimeLease&) = delete;
	RuntimeLease& operator=(const RuntimeLease&) = delete;
 void BindSourceSubmission(uint64_t submission) {sourceSubmission.Bind(submission);}
 uint64_t SourceSubmission() const noexcept {return sourceSubmission.Current();}
 void BindUIResolver(ui::NativeUICapturedBindingResolver resolver) {uiResolver.Bind(std::move(resolver));}
 const ui::NativeUIBindingResolverOwner& UIResolver() const noexcept {return uiResolver;}
	id<MTLDevice> Device() const { return runtime.device; }
	id<MTL4Compiler> Compiler() const { return runtime.compiler; }
	DeviceCapabilities Capabilities() const { return runtime.capabilities; }
	const Runtime* ContextIdentity() const noexcept { return &runtime; }
	// Cache and independent write-exclusion pins belong to this frame owner.
	PublishedRequestState& Publications();
 TerrainInfoLeaseReceipts* TerrainInfoReads() noexcept;
 TerrainShadingLeaseReceipts* TerrainShadingReads() noexcept;
 CompletedCubeLeaseReceipts* CompletedCubeReads() noexcept;
 CubeLeaseSamplers* CubeSamplers() noexcept;
 std::shared_ptr<WorldTexturePreparationJournal> WorldTexturePreparation();
 // Owned by this exact DrawPrepared lease; shared by all child CUS Prepare calls.
 void BindCUSSharedPreparation(std::shared_ptr<CUSSharedPreparationScope> scope);
 const std::shared_ptr<CUSSharedPreparationScope>& CUSSharedPreparation() const noexcept {return cusSharedPreparation;}
 void ValidatePreparationMutation() const;
 std::shared_ptr<ParticleAtlasPreparationJournal> ParticleAtlasPreparation();
 std::shared_ptr<ScreenMipPreparationJournal> ScreenMipPreparation(const std::shared_ptr<const ScreenMipOwnerIdentity>&);
	// Per-submission original shading rate. Output count still belongs to each
	// concrete target: named MRT/RTT/shadow targets never inherit main MSAA.
	void SetMinSampleShadingRate(float rate);
	unsigned MinimumShadedSamples(unsigned samples) const;
	bool SampleShadingEnabled(unsigned samples) const;
	unsigned SampleShadingKey(unsigned samples) const;
	id<MTLLibrary> NewLibrary(MTL4LibraryDescriptor*,NSError**);
	id<MTLLibrary> NewLibraryWithSource(NSString*,MTLCompileOptions*,NSError**);
	id<MTLRenderPipelineState> NewRenderPipeline(MTL4RenderPipelineDescriptor*,NSError**,bool shadeSamples=true);
	void RegisterShaderSource(id<MTLLibrary>,MTL4LibraryDescriptor*);
	void RegisterShaderSource(id<MTLLibrary>,NSString*,MTLCompileOptions*);
	void ConfigureSampleShading(MTL4RenderPipelineDescriptor*);
	std::string QueueClass() const;
	std::string CommandBufferClass() const;
	void AddAllocation(id<MTLAllocation> allocation);
	// Bench-only workspace; bytes never survive semantically into a later lease.
	static constexpr std::size_t SensorInvariantArenaBytes84=256u*1024u;
	id<MTLBuffer> TrySensorInvariantArena84();
	void AddPersistentAllocation(id<MTLAllocation> allocation);
	void Retain(id object);
 // Caller-only source pins; only pure numeric uniform leaves can be offloaded
 // after this request's original successful deferred-completion gates.
 void RetainTerrainUniformSources220(const std::shared_ptr<const NativeWaterGroundSourceFrame>&,
  const std::shared_ptr<const NativeWaterGroundSourceFrame>&);
	// Family-local reuse token with bounded request deduplication, retained
	// through every feedback/poison owner. True when an ownership pin is appended.
	bool RetainPostprocessTexture181(const std::shared_ptr<PostprocessTextureStorage181>&);
	// Returns an immutable cached state and retains it in this request.
	id<MTLDepthStencilState> CachedDepthState(MTLDepthStencilDescriptor*);
	void CommitResources();
	// Residency has one CPU owner; only independent command encoding may overlap.
	void CommitResourcesWhileEncoding();
	void FinishResourceCommit();
	// Actual recording/completion failure: retain this request and prohibit reuse.
	void PoisonAfterBegin() noexcept;
	uint64_t ResidentBytes() const;
	uint32_t AllocationCount() const;
	id<MTL4CommandBuffer> Begin(const std::string& label);
	// Optional drawable: wait before commit, signal after commit, then present.
	// Its render texture must already be registered before Begin. The drawable
	// itself is retained through feedback, including a late completion on error.
	FrameMetrics SubmitAndWait(Clock::time_point preparationStart, uint64_t frameIndex, id<MTLDrawable> drawable = nil);
	// Bounded CPU-update overlap. The next native lease/cleanup drains it.
	void SubmitAndDefer(Clock::time_point, uint64_t, id<MTLDrawable>, uint64_t sourceDraw, double drawableEnvelopeMs, std::function<void(const FrameMetrics&)>);
	std::vector<uint8_t> Readback(id<MTLTexture> texture, uint32_t width, uint32_t height, double& milliseconds);
private:
 RuntimeLease(std::function<void()> previousRetired,Runtime&,Retirement);
	Runtime& runtime;
	std::unique_lock<std::mutex> lock;
	std::shared_ptr<RuntimeFrameResources> frame;
	float minSampleShadingRate=0.0f;
 std::shared_ptr<TerrainInfoLeaseReceipts> terrainInfoReads;
 std::shared_ptr<TerrainShadingLeaseReceipts> terrainShadingReads;
 std::shared_ptr<CompletedCubeLeaseReceipts> completedCubeReads;
 std::shared_ptr<CubeLeaseSamplers> cubeSamplers;
 std::shared_ptr<WorldTexturePreparationJournal> worldTexturePreparation;
 std::shared_ptr<CUSSharedPreparationScope> cusSharedPreparation;
 std::shared_ptr<ParticleAtlasPreparationJournal> particleAtlasPreparation;
 // Declared after lock: capsule marks abandoned queues inactive before unlock.
 std::shared_ptr<ScreenMipLeaseJournals> screenMipJournals;
 NativeSubmissionReadIdentity sourceSubmission;
 ui::NativeUIBindingResolverOwner uiResolver;
	void StageResources(bool overlapEncoding);
	void RetirePreviousSubmission(std::shared_ptr<RuntimePendingSubmission>* completedOwner);
	id<MTLLibrary> SampleLibrary(id<MTLLibrary>);
	MTL4FunctionDescriptor* SampleFunction(MTL4FunctionDescriptor*);
};

class CaptureScope {
public:
	void Start(id<MTLDevice> device, const std::string& path);
	void Stop();
	~CaptureScope();
private:
	__strong MTLCaptureManager* manager = nil;
	bool active = false;
};

} // namespace rendering::metal4
