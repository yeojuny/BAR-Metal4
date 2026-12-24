#include "Metal4WeaponRangeViewport.h"
#include <cstdio>
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4WeaponRangeNative.h"
#include "Metal4TransientUpload177.h"
#include "NativeWeaponRangeShaders.h"
#include "Span.h"
#include "SpanFour.h"
#include "BasicSpan.h"
#include "BasicMergedSpan.h"
#include "SpanMerged.h"
#include "PiPLrpcWideShort87.h"
#include "PiPAAInnerMerged87.h"
#include "WorldInnerFast.h"
#include "WorldLineSupport87.h"
#include "NativeBasicMinimapSupportShaders81.h"
#include "NativeBasicAAMinimapShadersV10.h"
#include "NativePiPRangeSupportShaders81.h"
#include "PiPSupportProbe81.inc"
#include "PiPStencilOriginal81.h"
#include "Rendering/Backend/NativeWeaponRangeEarlyMask.h"
#include "Rendering/Backend/NativeDefenseAAEarlyMaskV12.h"
#include "Rendering/Backend/NativeWeaponRangeAA1024Gate.h"
#include "Rendering/Metal4/Metal4NativeEffectState.h"
#include <map>
#include <tuple>
#include <unordered_map>
#include <cmath>
#include <vector>
#include <cstdlib>
#include <cstring>
#include <atomic>
#include <chrono>
#include <mutex>
#include "System/Log/ILog.h"

namespace rendering::metal4 {
bool NativeBasicMinimapSupportEnabled81() noexcept {
 static const bool enabled=[](){const char* v=std::getenv("BAR_NATIVE_QA_MINIMAP_ATTACK_SUPPORT");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
namespace {
bool PiPRangeSupportEnabled81() noexcept{
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_SUPPORT");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool PiPRangeAASupportEnabled81() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_AA_SUPPORT");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool PiPRangeNoExitEnabled81() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_NO_EXIT");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool PiPRangeShortDiamondEnabled81() noexcept {
 static const bool on=[](){
  const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_SHORT_DIAMOND");
  const char* division=std::getenv("BAR_NATIVE_RANGE_DIVISION233");
  return v&&std::strcmp(v,"1")==0&&division&&std::strcmp(division,"1")==0;
 }();
 return on;
}
bool PiPDivisionFreeEnabled81() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_DIVISION_FREE");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool PiPOneDiamondEnabled81() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_PIP_ATTACK_ONE_DIAMOND");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool BasicOneDiamondEnabled81() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_MINIMAP_ATTACK_ONE_DIAMOND");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool BasicAAExactEnabledV10() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_BASIC_AA_EXACT_V10");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool BasicRangeRefinementEnabled81() noexcept {
 static const bool on=[](){
  const char* v=std::getenv("BAR_NATIVE_QA_MINIMAP_ATTACK_REFINEMENT");
  const char* division=std::getenv("BAR_NATIVE_RANGE_DIVISION233");
  return v&&std::strcmp(v,"1")==0&&division&&std::strcmp(division,"1")==0;
 }();
 return on;
}
// Offline QA only: small mixed selections, exact original Ground/Nano line states.
bool PiPReadOnlyStencil81(const NativeWorldStencilFace& f) {
 constexpr auto keep=NativeWorldStencilOp::Keep;
 return (f.writeMask&255)==0||(f.fail==keep&&f.depthFail==keep&&f.pass==keep);
}
// RANGE199_ALGORITHM_BEGIN
constexpr uint32_t MaxRangeLineVertices = 1024;

bool CanIndexRangeLine(bool composite, NativeDrawPrimitive primitive, uint32_t vertices, unsigned samples)
{
    return !composite && primitive == NativeDrawPrimitive::LineLoop && samples == 1 &&
           (vertices == 128 || vertices == MaxRangeLineVertices);
}

std::vector<uint16_t> MakeRangeLineIndices(uint32_t vertices)
{
    Require(vertices >= 3 && vertices <= MaxRangeLineVertices, "Invalid range line index extent");
    std::vector<uint16_t> indices;
    indices.reserve(6 * vertices);
    for (uint32_t segment = 0; segment < vertices; ++segment) {
        // The original line vertex shader maps IDs 0/3 and 2/4 to the same corners.
        // Reuse those IDs without changing either triangle or its provoking vertex value.
        const auto base = uint16_t(6 * segment);
        indices.insert(indices.end(), {base, uint16_t(base+1), uint16_t(base+2),
                                       base, uint16_t(base+2), uint16_t(base+5)});
    }
    return indices;
}
// RANGE199_ALGORITHM_END

id<MTLBuffer> Upload(RuntimeLease& lease,const void* source,size_t size)
{
	Require(source && size && size<=lease.Device().maxBufferLength,"Original weapon range buffer exceeds device capacity");
	auto result=[lease.Device()newBufferWithBytes:source length:size options:MTLResourceStorageModeShared];
	Require(result!=nil,"Cannot allocate original weapon range buffer");lease.AddAllocation(result);return result;
}
MTLBlendOperation Equation(ScreenBlendEquation value)
{
	switch(value){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}
	throw std::logic_error("Unknown weapon range blend equation");
}

uint64_t RangeWarmNow() noexcept{return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
bool RangeWarmEnabled(){static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_WEAPON_RANGE_ASYNC_WARM");return p&&std::strcmp(p,"1")==0;}();return v;}
bool RangeWarmWitness(){static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_WEAPON_RANGE_WARM_WITNESS");return p&&std::strcmp(p,"1")==0;}();return v;}
struct RangeWarmResult {__strong id<MTLLibrary> library=nil;uint64_t finished=0;std::atomic<bool> ready{false};};
struct RangeWarmEntry {const Runtime* context=nullptr;__strong id<MTLDevice> device=nil;__strong id<MTL4Compiler> compiler=nil;__strong MTL4LibraryDescriptor* descriptor=nil;__strong id<MTL4CompilerTask> task=nil;std::shared_ptr<RangeWarmResult> result;uint64_t queued=0;};
bool EarlyMaskEnabled();
bool InnerStripEnabled() {
 static const bool v=[] {const char* p=std::getenv("BAR_NATIVE_WEAPON_RANGE_INNER_STRIP");return p&&std::strcmp(p,"1")==0;}();
 return v;
}
bool InnerStripWitness() {
 static const bool v=[] {const char* p=std::getenv("BAR_NATIVE_WEAPON_RANGE_INNER_STRIP_WITNESS");return p&&std::strcmp(p,"1")==0;}();
 return v;
}
bool Support87(){static const bool v=[](){const char* x=std::getenv("BAR_QA_WORLD_LINE_SUPPORT87");return x&&std::strcmp(x,"1")==0;}();return v;}
bool SupportProof87On(){static const bool v=[](){const char* x=std::getenv("BAR_QA_WORLD_RANGE_FREEZE87");return x&&std::strcmp(x,"1")==0;}();return v;}
// Scratch treatment selector; never a per-roster eligibility rule.
bool CannonPiPInner87(){static const bool enabled=[](){const char* x=std::getenv("BAR_QA_PIP_CANNON_INNER87");return x&&std::strcmp(x,"1")==0;}();return enabled;}
// Scratch cumulative toggle, actual original mode1 only; no population rule.
bool CannonPiPOuter87(){static const bool enabled=[](){const char* x=std::getenv("BAR_QA_PIP_CANNON_OUTER87");return x&&std::strcmp(x,"1")==0;}();return enabled;}
// Rect-domain extension only for the already validated cannon exact-span
// shaders. The legacy 460x345 route and all other variants are unchanged.
bool CannonPiPViewport89() noexcept {
 static const bool enabled=[](){const char* x=std::getenv("BAR_NATIVE_PIP_CANNON_SPAN_VIEWPORT89");return x&&std::strcmp(x,"1")==0;}();
 return enabled;
}
bool CannonPiPSharedRect89(MTLViewport v,MTLScissorRect s,std::array<uint32_t,2> target) noexcept {
 // Original root target, origin and restricted viewport/scissor contract.
 // Exact integers in the existing validated shader numeric domain.
 return target[0]==1920&&target[1]==1080&&v.originX==0&&v.originY==0&&s.x==0&&s.y==0&&
   std::isfinite(v.width)&&std::isfinite(v.height)&&v.width>0&&v.height>0&&
   std::floor(v.width)==v.width&&std::floor(v.height)==v.height&&
   v.width==double(s.width)&&v.height==double(s.height)&&
   s.width<=target[0]&&s.height<=target[1]&&
   !(s.width==target[0]&&s.height==target[1]);
}
// Optional exact width-five LRPC outer PiP short geometry. No number-of-rings condition.
bool PiPLrpcWideShort87(){static const bool v=[](){const char* x=std::getenv("BAR_QA_PIP_LRPC_W5_SHORTONLY87");return x&&std::strcmp(x,"1")==0;}();return v;}
// Distinct, optional scratch AA inner PSO. No number-of-rings condition.
bool PiPAAInnerMerged87(){static const bool v=[](){const char* x=std::getenv("BAR_QA_PIP_AA_INNER_MERGE87");return x&&std::strcmp(x,"1")==0;}();return v;}
unsigned ExactSpanEnabled() noexcept {
 static const unsigned allow=[] {const char* v=std::getenv("BAR_NATIVE_QA_PIP_EXACT_SPAN");return !v?0u:std::strcmp(v,"1")==0?1u:std::strcmp(v,"2")==0?2u:std::strcmp(v,"4")==0?4u:0u;}();
 return allow;
}
bool BasicExactSpanEnabled() noexcept {
 static const bool v=[] {const char* p=std::getenv("BAR_NATIVE_QA_BASIC_EXACT_SPAN");return p&&std::strcmp(p,"1")==0;}();return v;
}
bool WorldInnerFastEnabled() noexcept {
 static const bool v=[](){const char* p=std::getenv("BAR_NATIVE_QA_WORLD_INNER_FAST");return p&&std::strcmp(p,"1")==0;}();
 return v;
}
MTL4LibraryDescriptor* RangeLibraryDescriptor(){
 auto descriptor=[MTL4LibraryDescriptor new];descriptor.name=@"Exact31657 original Attack/Defense range coverage and composite";const char* division233=std::getenv("BAR_NATIVE_RANGE_DIVISION233");
 const bool useDivision233=division233&&std::strcmp(division233,"1")==0;
 const char* exactInterior=std::getenv("BAR_NATIVE_WEAPON_RANGE_EXACT_INTERIOR");
 const bool useExactInterior=!useDivision233&&exactInterior&&std::strcmp(exactInterior,"1")==0;
 std::string text=std::string("#define RECOIL_RANGE_DIVISION233 ")+(useDivision233?"1\n":"0\n")+(useExactInterior?"#define RECOIL_WEAPON_RANGE_EXACT_INTERIOR 1\n":"")+NativeWeaponRangeShaderSource;
 if(EarlyMaskEnabled())text+=NativeWeaponRangeEarlyMaskShaderSource;
 if(InnerStripEnabled())text+=NativeWeaponRangeInnerStripShaderSource;
 if(Support87()||SupportProof87On()){text+=WorldSupportSrc87;if(InnerStripEnabled())text+=WorldInnerSupportSrc87;}
 const bool basicRefinement=NativeBasicMinimapSupportEnabled81()&&BasicRangeRefinementEnabled81();
 if(NativeBasicMinimapSupportEnabled81())text+=NativeBasicMinimapSupportShaderSource81;
 if(basicRefinement)text+=NativeBasicNoExitShaderSource81;
 if(PiPRangeSupportEnabled81()){
  text+=NativePiPRangeSupportShaderSource81;
  if(PiPRangeNoExitEnabled81()){
   text+=NativePiPNoExitShaderSource81;

  }
 }
 const bool pipShort=PiPRangeSupportEnabled81()&&PiPRangeNoExitEnabled81()&&PiPRangeShortDiamondEnabled81();
 if(basicRefinement||pipShort||WorldInnerFastEnabled())text+=NativePiPShortDiamondShaderSource81;
 if(WorldInnerFastEnabled())text+=WorldInnerFastSrc;
 const bool pipDiv=pipShort&&PiPDivisionFreeEnabled81();
 const bool basicOne=basicRefinement&&BasicOneDiamondEnabled81();
 if(pipDiv)text+=NativePiPDivisionFreeShaderSource81;
 if(basicOne||(pipDiv&&PiPOneDiamondEnabled81()))text+=NativePiPOneDiamondShaderSource81;
 if(pipDiv&&PiPOneDiamondEnabled81()){
  if(ExactSpanEnabled()){text+=SpanSrc;text+=SpanFourSrc;}
  if(ExactSpanEnabled()==1||CannonPiPInner87()||CannonPiPOuter87()||PiPLrpcWideShort87()||PiPAAInnerMerged87())text+=SpanMergedSrc;
  if(PiPLrpcWideShort87())text+=PiPLrpcWideShortSrc87;
  if(PiPAAInnerMerged87())text+=PiPAAInnerMergedSrc87;
 }
 if(basicOne&&BasicExactSpanEnabled()){text+=BasicSpanSrc;text+=BasicMergedSpanSrc;}
 if(basicOne&&BasicAAExactEnabledV10())text+=NativeBasicAAMinimapShaderSourceV10;
 descriptor.source=String(text);auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;return descriptor;
}

std::shared_ptr<RangeWarmEntry> SharedRangeWarm(RuntimeLease& lease,bool queue,int64_t simulation) {
 static std::mutex lock;static std::weak_ptr<RangeWarmEntry> weak;
 std::shared_ptr<RangeWarmEntry> shared;
 std::lock_guard<std::mutex> guard(lock);
 shared=weak.lock();
 if(shared&&shared->context==lease.ContextIdentity()&&shared->device==lease.Device()&&shared->compiler==lease.Compiler())return shared;
 if(!queue)return {};
 auto result=std::make_shared<RangeWarmResult>();auto descriptor=RangeLibraryDescriptor();const auto queued=RangeWarmNow();
 auto task=[lease.Compiler() newLibraryWithDescriptor:descriptor completionHandler:^(id<MTLLibrary> library,NSError* error){
  @autoreleasepool{(void)error;result->library=library;result->finished=RangeWarmNow();result->ready.store(true,std::memory_order_release);}
 }];
 if(!task)return {};
 shared=std::make_shared<RangeWarmEntry>(RangeWarmEntry{lease.ContextIdentity(),lease.Device(),lease.Compiler(),descriptor,task,result,queued});
 weak=shared;
 if(RangeWarmWitness())LOG("[WeaponRangeWarm] event=queued sim=%lld source_len=%llu queued_ns=%llu",(long long)simulation,(unsigned long long)descriptor.source.length,(unsigned long long)queued);
 return shared;
}

bool DefenseAAEarlyMaskEnabledV12() noexcept {
 static const bool on=[](){const char* v=std::getenv("BAR_NATIVE_QA_DEFENSE_AA_EARLYMASK_V12");return v&&std::strcmp(v,"1")==0;}();
 return on;
}
bool EarlyMaskEnabled() {
 static const bool enabled=[] {const char* v=std::getenv("BAR_NATIVE_WEAPON_RANGE_MASK_EARLY_DISCARD");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
bool EarlyMaskWitness() {
 static const bool enabled=[] {const char* v=std::getenv("BAR_NATIVE_WEAPON_RANGE_MASK_DISCARD_WITNESS");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
uint64_t PipelineBits(const ScreenBlendState& b,const std::array<bool,4>& m)
{
	return uint64_t(b.enabled)|uint64_t(b.sourceColor)<<1|uint64_t(b.destinationColor)<<5|uint64_t(b.sourceAlpha)<<9|uint64_t(b.destinationAlpha)<<13|
		uint64_t(m[0])<<17|uint64_t(m[1])<<18|uint64_t(m[2])<<19|uint64_t(m[3])<<20|uint64_t(b.colorEquation)<<21|uint64_t(b.alphaEquation)<<24;
}
}
struct PreparedWeaponRangeDraw::Impl {
 __strong M4TransientUploadLifetime177* uploads177=nil;
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
 __strong id<MTLRenderPipelineState> proof87=nil;unsigned supportTag=0;
	__strong id<MTL4ArgumentTable> arguments=nil;
	NativeWeaponRangeDraw source;
	PreparedStartBoxImage height,coverageMask;
	NativeWorldDrawState rasterState;
	effectstate::Raster raster;
	uint32_t count=0,instances=0;
 bool witnessStrip=false,stripApplied=false,basicSupportEligible81=false,basicSupport81=false;
 bool basicAAWitnessV10=false,basicAAAppliedV10=false;
 PiPSupportRow81 pipProbe;
 BasicRefinementRow81 basicProbe;
    __strong id<MTLBuffer> lineIndices=nil;
};
PreparedWeaponRangeDraw::PreparedWeaponRangeDraw():impl(std::make_unique<Impl>()){}
PreparedWeaponRangeDraw::~PreparedWeaponRangeDraw()=default;
bool PreparedWeaponRangeDraw::Empty()const{return !impl->count || !impl->instances;}
bool PreparedWeaponRangeDraw::DiagnosticBasicSupportEligible81()const noexcept{return impl->basicSupportEligible81;}
uint32_t PreparedWeaponRangeDraw::DiagnosticBasicSupportEncodedInstances81()const noexcept{return impl->basicSupport81?impl->instances:0;}
bool PreparedWeaponRangeDraw::MayMoveAttackMask81(const NativeWeaponRangeDraw& source,
 const NativeCUSTextureObject* height,id<MTLTexture> ready) const
{
 const auto& p=impl->source;
 return !Empty()&&height&&ready&&p.sourceDrawFrame==source.sourceDrawFrame&&p.sequence==source.sequence&&
  p.program.defines==source.program.defines&&p.program.defines&&p.program.defines->family==NativeWeaponRangeFamily::Attack&&
  p.program.defines->maskPass&&!p.program.defines->composite&&p.primitive==NativeDrawPrimitive::TriangleFan&&
  p.stage==NativeWorldDrawStage::World&&p.program.inMiniMap==0.f&&p.program.maskClip==0.f&&
  !p.dependencyImage&&!p.coverageDependencyImage&&!p.coverageMask.object&&!impl->coverageMask.texture&&
  p.height.object.get()==height&&impl->height.original.get()==height&&impl->height.texture==ready&&
  impl->height.storageOwner&&impl->height.requireReadable&&impl->pipeline&&impl->arguments;
}
bool PreparedWeaponRangeDraw::AttachmentOnlyWorldRange81(const NativeWeaponRangeDraw& source,
 const NativeCUSTextureObject* height,id<MTLTexture> ready,id<MTLTexture> color,bool reads) const
{
 const auto& p=impl->source;
 if(Empty()||!height||!ready||p.sourceDrawFrame!=source.sourceDrawFrame||p.sequence!=source.sequence||
  !p.program.defines||p.program.defines!=source.program.defines||p.program.defines->maskPass||
  p.stage!=NativeWorldDrawStage::World||p.program.inMiniMap!=0.f||p.dependencyImage||!impl->pipeline||!impl->arguments)return false;
 if(!p.program.defines->composite&&(p.height.object.get()!=height||impl->height.original.get()!=height||
   impl->height.texture!=ready||!impl->height.storageOwner||!impl->height.requireReadable))return false;
 return reads?(color&&p.coverageDependencyImage&&impl->coverageMask.texture==color&&
   impl->coverageMask.original==p.coverageMask.object&&impl->coverageMask.storageOwner&&impl->coverageMask.requireReadable):
  (!p.coverageDependencyImage&&!p.coverageMask.object&&!impl->coverageMask.texture);
}
void PreparedWeaponRangeDraw::Encode(id<MTL4RenderCommandEncoder> encoder)const
{EncodeImpl(encoder,false);}
bool PreparedWeaponRangeDraw::DiagnosticUsesIndexBuffer() const noexcept
{return impl->lineIndices!=nil;}
void PreparedWeaponRangeDraw::EncodeDiagnosticBindingsOnly(id<MTL4RenderCommandEncoder> encoder)const
{EncodeImpl(encoder,true);}
unsigned PreparedWeaponRangeDraw::SupportProof87()const noexcept{return impl->supportTag;}
void PreparedWeaponRangeDraw::EncodeSupportProof87(id<MTL4RenderCommandEncoder> e,bool on)const{EncodeImpl(e,false,on);}
void PreparedWeaponRangeDraw::EncodeImpl(id<MTL4RenderCommandEncoder> encoder,bool omitDiagnostics,bool proofOn)const
{
	if(Empty())return;
	if(impl->height.requireReadable)impl->height.requireReadable();
	if(impl->coverageMask.requireReadable)impl->coverageMask.requireReadable();
	effectstate::RasterState(encoder,impl->rasterState,impl->raster);
	const auto cull=impl->rasterState.cullEnabled?impl->rasterState.cull:NativeWorldCull::None;
	[encoder setCullMode:cull==NativeWorldCull::Front?MTLCullModeFront:cull==NativeWorldCull::Back?MTLCullModeBack:MTLCullModeNone];
	[encoder setDepthStencilState:impl->depth];[encoder setRenderPipelineState:(proofOn&&impl->proof87?impl->proof87:impl->pipeline)];
	[encoder setArgumentTable:impl->arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
    if(omitDiagnostics)return;
    if(impl->witnessStrip)LOG("[WeaponRangeInnerStrip] stage=encoded frame=%llu seq=%llu instances=%u strip=%u indexed=%u",
     (unsigned long long)impl->source.sourceDrawFrame,(unsigned long long)impl->source.sequence,impl->instances,
     unsigned(impl->stripApplied),unsigned(impl->lineIndices!=nil));
    // RANGE199_DRAW_BEGIN
    if (impl->lineIndices) {
        [encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:impl->count indexType:MTLIndexTypeUInt16
                           indexBuffer:impl->lineIndices.gpuAddress indexBufferLength:impl->lineIndices.length
                         instanceCount:impl->instances];
    } else {
        [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:impl->count instanceCount:impl->instances];
    }
    // RANGE199_DRAW_END
    if(impl->basicAAWitnessV10)LOG("[BasicAAEncodedV10] frame=%llu seq=%llu mode=%.0f instances=%u points=%u indexed=%u apply=%u",
     (unsigned long long)impl->source.sourceDrawFrame,(unsigned long long)impl->source.sequence,
     impl->source.program.drawMode,impl->instances,impl->source.vertexCount,unsigned(impl->lineIndices!=nil),
     unsigned(impl->basicAAAppliedV10));
    if(impl->pipProbe.submit)RecordPiPSupport81(impl->pipProbe);
    if(impl->basicProbe.submit)RecordBasicRefinement81(impl->basicProbe);
}
struct WeaponRangeGPU::Impl {
 TransientUploadPool177 uploads177{"weapon_range"};
	using PipelineKey=std::tuple<unsigned,MTLPixelFormat,MTLPixelFormat,MTLPixelFormat,unsigned,bool,uint64_t,bool>;
	__strong id<MTLLibrary> library=nil;
 std::shared_ptr<RangeWarmEntry> warm;const Runtime* attemptedContext=nullptr;__weak id<MTL4Compiler> attemptedCompiler=nil;int64_t witnessSimulation=0;
 void Warm(RuntimeLease& lease,int64_t simulation) noexcept {
  if(RangeWarmWitness())witnessSimulation=simulation;
  if(!RangeWarmEnabled()||library)return;
  if(attemptedContext==lease.ContextIdentity()&&attemptedCompiler==lease.Compiler())return;
  warm.reset();attemptedContext=lease.ContextIdentity();attemptedCompiler=lease.Compiler();
  try{warm=SharedRangeWarm(lease,true,simulation);}catch(...){/* optional prewarm never alters original fallback */}
 }
 bool Adopt(RuntimeLease& lease){
  if(!RangeWarmEnabled())return false;
  if(!warm||warm->context!=lease.ContextIdentity()||warm->device!=lease.Device()||warm->compiler!=lease.Compiler())warm=SharedRangeWarm(lease,false,witnessSimulation);
  if(!warm||warm->context!=lease.ContextIdentity()||warm->device!=lease.Device()||warm->compiler!=lease.Compiler()||!warm->result->ready.load(std::memory_order_acquire)||!warm->result->library)return false;
  auto result=warm->result;auto candidate=result->library;
  lease.RegisterShaderSource(candidate,warm->descriptor);library=candidate;
  if(RangeWarmWitness())LOG("[WeaponRangeWarm] event=adopt sim=%lld source_len=%llu queued_ns=%llu finished_ns=%llu adopt_ns=%llu",(long long)witnessSimulation,(unsigned long long)warm->descriptor.source.length,(unsigned long long)warm->queued,(unsigned long long)result->finished,(unsigned long long)RangeWarmNow());
  // Keep this owner until GPU resource cleanup so the second renderer can adopt.
  return true;
 }

	std::map<PipelineKey,id<MTLRenderPipelineState>> pipelines;
    // RANGE199_CACHE_BEGIN
    const Runtime* lineIndexContext=nullptr;
    __strong id<MTLBuffer> lineIndexBuffer=nil;

    id<MTLBuffer> LineIndices(RuntimeLease& lease)
    {
        if (lineIndexContext!=lease.ContextIdentity() || !lineIndexBuffer || lineIndexBuffer.device!=lease.Device()) {
            const auto indices=MakeRangeLineIndices(MaxRangeLineVertices);
            lineIndexBuffer=[lease.Device() newBufferWithBytes:indices.data() length:indices.size()*sizeof(uint16_t)
                                                      options:MTLResourceStorageModeShared];
            lineIndexContext=lease.ContextIdentity();
        }
        if (lineIndexBuffer) lease.AddAllocation(lineIndexBuffer);
        return lineIndexBuffer;
    }
    // RANGE199_CACHE_END
	struct CachedBuffer {std::weak_ptr<const NativeBufferSnapshot> original;__strong id<MTLBuffer> buffer=nil;};
	std::unordered_map<const NativeBufferSnapshot*,CachedBuffer> buffers;
	id<MTLBuffer> Buffer(RuntimeLease& lease,const NativeBufferSnapshotRef& source)
	{
		auto& entry=buffers[source.get()];
		if(entry.original.lock()!=source)entry={source,Upload(lease,source->bytes.data(),source->bytes.size())};
		lease.AddAllocation(entry.buffer);return entry.buffer;
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const NativeWeaponRangeDraw& draw,
		MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,unsigned samples,bool validation,double& ms,bool rebaseFill,bool earlyMaskedLine,bool innerStrip,bool basicSupport81,bool pipSupport81,bool pipNoExit81,bool pipShortDiamond81,bool basicRefinement81,bool basicAAExactV10,unsigned exactSpan,bool fastWorldInner,bool support87)
	{
		const bool line=draw.primitive==NativeDrawPrimitive::LineLoop;
		const unsigned program=draw.program.defines->composite?5:draw.program.defines->maskPass?2:draw.program.maskClip>0.5f?(line?3:4):(line?1:0);
		const PipelineKey key{program|(rebaseFill?8u:0u)|(earlyMaskedLine?16u:0u)|(innerStrip?32u:0u)|(basicSupport81?64u:0u)|(pipSupport81?128u:0u)|(pipNoExit81?256u:0u)|(pipShortDiamond81?512u:0u)|(basicRefinement81?1024u:0u)|(basicAAExactV10?2048u:0u)|(exactSpan==12?4194304u:exactSpan==10?1048576u:exactSpan==2?4096u:exactSpan==4?8192u:exactSpan==8?16384u:exactSpan==9?65536u:exactSpan==1?32768u:0u)|(fastWorldInner?262144u:0u)|(support87?524288u:0u),color,depth,stencil,lease.SampleShadingKey(samples),validation,PipelineBits(draw.surface.blend,draw.raster.colorWrite),draw.raster.alphaToCoverage};
		if(auto found=pipelines.find(key);found!=pipelines.end()){lease.Retain(found->second);return found->second;}
		const auto start=Clock::now();NSError* error=nil;
		if(!library&&!Adopt(lease)){
   auto descriptor=RangeLibraryDescriptor();const auto begin=RangeWarmWitness()?RangeWarmNow():0;
   library=lease.NewLibrary(descriptor,&error);Require(library!=nil,"Cannot compile original weapon range MSL: "+Error(error));
   if(RangeWarmWitness())LOG("[WeaponRangeWarm] event=sync sim=%lld source_len=%llu wall_ns=%llu",(long long)witnessSimulation,(unsigned long long)descriptor.source.length,(unsigned long long)(RangeWarmNow()-begin));
   // A late async completion can still be adopted by the other owner.
  }
		lease.Retain(library);auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];vertex.library=fragment.library=library;
		Require(!innerStrip||(program==1&&samples==1),"Inner strip outside validated single-sample line program");
  Require(!basicSupport81||(program==1&&samples==1&&!innerStrip&&!earlyMaskedLine&&!rebaseFill),
    "Basic minimap conservative support outside proved program");
  Require(!pipSupport81||(program==1&&samples==1&&!innerStrip&&!earlyMaskedLine&&!rebaseFill&&!basicSupport81),
    "PiP support outside its original AA0 line pipeline");
		vertex.name=support87?(innerStrip?@"OriginalWorldSupportedInner87":@"OriginalWorldSupportedLine87"):exactSpan==12?@"PiPLrpcWideShortVertex87":exactSpan==10?@"PiPAAInnerMergedVertex87":exactSpan==1?@"PiPMergedSpanVertex":exactSpan==9?@"BasicMergedSpanVertex":exactSpan==8?@"BasicSpanVertex":exactSpan==4?@"ExactSpanFourVertex":exactSpan==2?@"ExactSpanVertex":basicAAExactV10?@"BasicAAExactLineV10":basicRefinement81?@"BasicNoExitLine81":pipNoExit81?@"PiPSupportNoExitLine":pipSupport81?@"OriginalWeaponRangePiPSupportLine81":basicSupport81?@"OriginalWeaponRangeBasicMinimapSupportLine81":innerStrip?@"OriginalWeaponRangeInnerStrip":program==5?(rebaseFill?@"OriginalWeaponRangeCompositeRebased":@"OriginalWeaponRangeComposite"):line?@"OriginalWeaponRangeLine":(rebaseFill?@"OriginalWeaponRangeFillRebased":@"OriginalWeaponRangeFill");
		constexpr const char* fragments[]={"OriginalWeaponRangeFillFragment","OriginalWeaponRangeLineFragment","OriginalWeaponRangeMaskFragment","OriginalWeaponRangeMaskedLineFragment","OriginalWeaponRangeMaskedFillFragment","OriginalWeaponRangeCompositeFragment"};
		Require(!earlyMaskedLine||(program==3&&samples==1),"Early mask fragment outside proven program");
		const bool pipDivFree=pipShortDiamond81&&PiPDivisionFreeEnabled81();
  const bool pipOne=pipDivFree&&PiPOneDiamondEnabled81();
  const bool basicOne=basicRefinement81&&BasicOneDiamondEnabled81();
  if(basicOne)LOG("[BasicOneDiamond81] prepared exact Basic short pipeline program=%u",program);
  if(pipOne)LOG("[PiPOneDiamond81] prepared exact PiP short pipeline program=%u",program);
  if(pipDivFree)LOG("[PiPDivisionFree81] prepared exact PiP short pipeline program=%u",program);
  if(basicAAExactV10)LOG("[BasicAAExactV10] original Basic cache ally antiair path program=%u",program);
  fragment.name=fastWorldInner?@"WorldInnerFastFragment":exactSpan==12?@"PiPLrpcWideShortFragment87":(exactSpan==1||exactSpan==10)?@"PiPMergedSpanFragment":exactSpan==9?@"BasicMergedSpanFragment":exactSpan==8?@"BasicSpanFragment":exactSpan==4?@"ExactSpanFourFragment":exactSpan==2?@"ExactSpanFragment":basicAAExactV10?@"BasicAAExactFragmentV10":(pipOne||basicOne)?@"PiPOneDiamondOriginalLineFragment81":pipDivFree?@"PiPDivisionFreeOriginalLineFragment81":(pipShortDiamond81||basicRefinement81)?@"PiPShortOriginalLineFragment":earlyMaskedLine?@"OriginalWeaponRangeMaskedLineEarlyDiscardFragment":String(std::string(fragments[program])+((samples>1&&(program==1||program==3))?"MSAA":""));
		descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=samples;descriptor.alphaToCoverageState=draw.raster.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
		const auto& b=draw.surface.blend;const auto& m=draw.raster.colorWrite;auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=color;
		attachment.blendingState=b.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
		attachment.sourceRGBBlendFactor=effectstate::Factor(b.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(b.destinationColor);
		attachment.sourceAlphaBlendFactor=effectstate::Factor(b.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(b.destinationAlpha);
		attachment.rgbBlendOperation=Equation(b.colorEquation);attachment.alphaBlendOperation=Equation(b.alphaEquation);
		attachment.writeMask=MTLColorWriteMask((m[0]?MTLColorWriteMaskRed:0)|(m[1]?MTLColorWriteMaskGreen:0)|(m[2]?MTLColorWriteMaskBlue:0)|(m[3]?MTLColorWriteMaskAlpha:0));
		auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		auto result=lease.NewRenderPipeline(descriptor,&error);Require(result!=nil,"Cannot compile original weapon range pipeline: "+Error(error));
		pipelines.emplace(key,result);lease.Retain(result);ms+=Milliseconds(start);return result;
	}
};
WeaponRangeGPU::WeaponRangeGPU():impl(std::make_unique<Impl>()){}
WeaponRangeGPU::~WeaponRangeGPU()=default;
void WeaponRangeGPU::WarmLibrary(RuntimeLease& lease,int64_t simulation) noexcept {impl->Warm(lease,simulation);}
void WeaponRangeGPU::ClearResources(){impl->warm.reset();impl->attemptedContext=nullptr;impl->attemptedCompiler=nil;impl->uploads177.Clear();impl->buffers.clear();impl->lineIndexBuffer=nil;impl->lineIndexContext=nullptr;}
std::unique_ptr<PreparedWeaponRangeDraw> WeaponRangeGPU::Prepare(RuntimeLease& lease,const NativeWeaponRangeDraw& draw,
	const StartBoxImageResolver& resolver,MTLViewport viewport,MTLScissorRect scissor,std::array<std::uint32_t,2> targetExtent,
	MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,unsigned samples,bool validation,double& milliseconds,
	std::optional<NativePostprocessConsumer> consumer)
{
 return PrepareBasicSupport81(lease,draw,resolver,viewport,scissor,targetExtent,color,depth,stencil,samples,validation,milliseconds,consumer,false);
}
std::unique_ptr<PreparedWeaponRangeDraw> WeaponRangeGPU::PrepareBasicSupport81(RuntimeLease& lease,const NativeWeaponRangeDraw& draw,
	const StartBoxImageResolver& resolver,MTLViewport viewport,MTLScissorRect scissor,std::array<std::uint32_t,2> targetExtent,
	MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,unsigned samples,bool validation,double& milliseconds,
	std::optional<NativePostprocessConsumer> consumer,bool originalBasicMinimapCache,bool actualPiPRootScreen)
{
	ValidateNativeWeaponRangeDraw(draw);
	auto result=std::unique_ptr<PreparedWeaponRangeDraw>(new PreparedWeaponRangeDraw);
 impl->uploads177.BeginBatch(lease.Device());
 auto upload177=[&](const void* bytes,size_t length){
  return UploadTransient177(lease,impl->uploads177,result->impl->uploads177,bytes,length,
   [&]{return Upload(lease,bytes,length);});
 };

	const bool line=draw.primitive==NativeDrawPrimitive::LineLoop;
	if(!draw.instanceCount || !scissor.width || !scissor.height || (!line && draw.raster.cullEnabled && draw.raster.cull==NativeWorldCull::FrontAndBack))return result;
 // PiP deliberately describes the full virtual minimap viewport, which
 // can exceed the physical attachment by orders of magnitude. Keep its
 // coordinate transform unchanged; only the actual hardware viewport is
 // rebased for an extended filled/composite draw. Lines already encode in
 // full attachment coordinates and use the original virtual endpoints.
 const auto contract=ClassifyWeaponRangeViewport({viewport.originX,viewport.originY,viewport.width,viewport.height},line);
 if(!contract.valid || (scissor.x>targetExtent[0]||scissor.width>targetExtent[0]-scissor.x||scissor.y>targetExtent[1]||scissor.height>targetExtent[1]-scissor.y)){
  const auto v=draw.surface.viewport.value_or(ScreenViewport{});
  char detail[512];std::snprintf(detail,sizeof(detail),"Weapon range viewport exceeds validated raster bounds: raw=%d,%d,%u,%u mapped=%.9f,%.9f,%.9f,%.9f scissor=%llu,%llu,%llu,%llu target=%u,%u line=%u minimap=%g",v.x,v.y,v.width,v.height,viewport.originX,viewport.originY,viewport.width,viewport.height,(unsigned long long)scissor.x,(unsigned long long)scissor.y,(unsigned long long)scissor.width,(unsigned long long)scissor.height,targetExtent[0],targetExtent[1],unsigned(line),draw.program.inMiniMap);
  Require(false,detail);
 }
 static const bool witness=[] {const char* v=std::getenv("BAR_METAL4_WEAPON_RANGE_VIEWPORT_WITNESS");return v&&*v=='1';}();
 if(witness&&contract.extended){
  static std::array<std::atomic_bool,2> reported{};
  if(!reported[unsigned(line)].exchange(true)){
   const auto v=draw.surface.viewport.value_or(ScreenViewport{});const auto sc=draw.surface.scissor.value_or(ScreenScissor{});
   std::fprintf(stderr,"[WeaponRangeVirtualViewport] accepted line=%u rebaseFill=%u samples=%u raw=%d,%d,%u,%u rawScissor=%d,%d,%u,%u mapped=%.9f,%.9f,%.9f,%.9f scissor=%llu,%llu,%llu,%llu target=%u,%u\n",unsigned(line),unsigned(contract.rebaseFill),samples,v.x,v.y,v.width,v.height,sc.x,sc.y,sc.width,sc.height,viewport.originX,viewport.originY,viewport.width,viewport.height,(unsigned long long)scissor.x,(unsigned long long)scissor.y,(unsigned long long)scissor.width,(unsigned long long)scissor.height,targetExtent[0],targetExtent[1]);
  }
 }
	Require(viewport.width>0 && viewport.height>0 && viewport.znear==0 && viewport.zfar==1,"Weapon range requires original full clip-depth viewport");
	Require(targetExtent[0] && targetExtent[1] && targetExtent[0]<=16384 && targetExtent[1]<=16384,"Original weapon range target extent exceeds raster bounds");
	Require(samples&&[lease.Device() supportsTextureSampleCount:samples],"Weapon range output sample count unsupported");
	Require(depth==MTLPixelFormatInvalid || depth==MTLPixelFormatDepth16Unorm || depth==MTLPixelFormatDepth32Float || depth==MTLPixelFormatDepth32Float_Stencil8,"Original weapon range actual depth attachment format differs");
	Require(stencil==MTLPixelFormatInvalid || stencil==MTLPixelFormatStencil8 || stencil==MTLPixelFormatDepth32Float_Stencil8,"Original weapon range actual stencil attachment format differs");
 Require(bool(resolver),"Original31657 range images require actual shared owners");
 const bool composite=draw.program.defines->composite;
 if(draw.program.defines->maskPass)Require(samples==1 && color==MTLPixelFormatR8Unorm && depth==MTLPixelFormatDepth16Unorm && stencil==MTLPixelFormatInvalid,"Original31657 coverage requires its actual R8/D16 single-sample target");
 std::erase_if(impl->buffers,[](const auto& entry){return entry.second.original.expired();});
 auto& out=*result->impl;out.source=draw;out.rasterState=draw.raster;out.raster={viewport,scissor};
 if(!composite){
  auto image=resolver(lease,draw.height,consumer);
  Require(image.kind==StartBoxImageKind::Color && image.original==draw.height.object && image.texture && image.sampler && bool(image.storageOwner),"Weapon range resolver returned different height storage or sampler");
  const auto& allocation=image.original->allocation;
  Require(image.texture.textureType==MTLTextureType2D && image.texture.pixelFormat==MTLPixelFormatR32Float && image.texture.width==allocation.width && image.texture.height==allocation.height && image.texture.mipmapLevelCount==allocation.levels && (image.texture.usage&MTLTextureUsageShaderRead),"Original range requires real R32F height storage");
  Require(image.original->sampling.swizzle[0]==0x1903 && image.texture.swizzle.red==MTLTextureSwizzleRed,"Original range height red-channel mapping differs");
  out.height=std::move(image);
 }
 if(composite || draw.program.maskClip>0.5f){
  Require(draw.program.inMiniMap<0.5f || draw.surface.viewport.has_value(),"Original31657 minimap mask read requires its observed source viewport");
  auto image=resolver(lease,draw.coverageMask,consumer);
  Require(image.kind==StartBoxImageKind::Color && image.original==draw.coverageMask.object && image.texture && bool(image.storageOwner),"Original31657 mask resolver returned different image/version owner");
  Require(image.texture.textureType==MTLTextureType2D && image.texture.pixelFormat==MTLPixelFormatR8Unorm && image.texture.width==image.original->allocation.width && image.texture.height==image.original->allocation.height && image.texture.mipmapLevelCount==1 && (image.texture.usage&MTLTextureUsageShaderRead),"Original31657 coverage must sample its actual readable R8 image");
  Require(image.original->sampling.swizzle[0]==0x1903 && image.texture.swizzle.red==MTLTextureSwizzleRed,"Original31657 coverage red mapping differs");
  out.coverageMask=std::move(image);
 }
	// Original GL tests pass without writes when the actual FBO has no
	// corresponding attachment. Preserve the source capture and derive only
	// effective native state, as the common screen consumer already does.
	if(depth==MTLPixelFormatInvalid){out.rasterState.depthTest=false;out.rasterState.depthWrite=false;}
	if(stencil==MTLPixelFormatInvalid)out.rasterState.stencilTest=false;
	// GL face culling and polygon-offset fill do not apply to LINE_LOOP.
	if(line){out.rasterState.cullEnabled=false;out.rasterState.polygonOffset=false;
		// GL viewport maps and clips the center line, but does not scissor
		// its expanded width. Keep the captured scissor and rasterize the
		// coverage quads in the full attachment viewport.
		out.raster.viewport={0,0,double(targetExtent[0]),double(targetExtent[1]),0,1};}
 if(contract.rebaseFill)out.raster.viewport={0,0,double(targetExtent[0]),double(targetExtent[1]),0,1};
 auto u=ReadNativeWeaponRangeUniforms(draw);u.options[2]=unsigned(out.height.flipV);u.programOptions[3]=unsigned(out.coverageMask.flipV);
 u.viewport={float(viewport.originX),float(viewport.originY),float(viewport.width),float(viewport.height)};
 u.outputViewport={0,0,float(targetExtent[0]),float(targetExtent[1])};
 u.renderOptions={unsigned(line),unsigned(draw.surface.alphaTest.compare)|(unsigned(draw.surface.alphaTest.enabled)<<8),0,0};
 if(out.coverageMask.texture)Require(u.viewGeometry[0]>0 && u.viewGeometry[1]>0 && out.coverageMask.texture.width==u.viewGeometry[0] && out.coverageMask.texture.height==u.viewGeometry[1],"Original31657 mask extent differs from source world view");

 bool earlyMaskedLine=false;
 if(line && draw.program.maskClip>0.5f && (EarlyMaskEnabled() || EarlyMaskWitness())){
  const bool mainOwner=consumer && consumer->stage==NativePostprocessStage::World &&
   draw.sequence && consumer->sequence==draw.sequence && !consumer->screenCommandOffset && !consumer->commandSequence;
  const bool boundMask=out.coverageMask.texture && out.coverageMask.texture.pixelFormat==MTLPixelFormatR8Unorm &&
   out.coverageMask.texture.width==NSUInteger(u.viewGeometry[0]) && out.coverageMask.texture.height==NSUInteger(u.viewGeometry[1]);
  const auto rejected=weaponRangeEarlyMask::RejectBits(draw,out.rasterState,u,targetExtent,mainOwner,
   color==MTLPixelFormatBGRA8Unorm,boundMask,samples);
  earlyMaskedLine=EarlyMaskEnabled()&&!rejected&&draw.instanceCount>0;
  const bool defenseAA=weaponRangeDefenseAAV12::Admitted(draw,out.rasterState,u,targetExtent,mainOwner,
   color==MTLPixelFormatBGRA8Unorm&&depth==MTLPixelFormatDepth32Float&&stencil==MTLPixelFormatStencil8,boundMask,samples);
  earlyMaskedLine=earlyMaskedLine||(EarlyMaskEnabled()&&DefenseAAEarlyMaskEnabledV12()&&defenseAA);
  if(EarlyMaskWitness()&&mainOwner&&draw.program.defines->family==NativeWeaponRangeFamily::Defense&&draw.instanceCount!=0){
   static std::atomic<unsigned> budget{10};auto n=budget.load(std::memory_order_relaxed);
   while(n&&!budget.compare_exchange_weak(n,n-1,std::memory_order_relaxed)){}
   if(n)LOG("[DefenseAAV12] frame=%llu count=%u segment=%u width=%.3f mode=%.0f typed_mask=%.0f static=%.0f raw_stencil=%u raw_depthwrite=%u actual_stencil=%u actual_depthwrite=%u qualified=%u apply=%u",
    (unsigned long long)draw.sourceDrawFrame,draw.instanceCount,draw.vertexCount,u.raster[1],draw.program.drawMode,
    draw.program.maskChannelBit,draw.program.staticUnits,unsigned(draw.raster.stencilTest),unsigned(draw.raster.depthWrite),
    unsigned(out.rasterState.stencilTest),unsigned(out.rasterState.depthWrite),unsigned(defenseAA),unsigned(earlyMaskedLine));
  }
  if(EarlyMaskWitness()){
   static std::atomic<unsigned> remaining{12};
   auto n=remaining.load(std::memory_order_relaxed);
   while(n && !remaining.compare_exchange_weak(n,n-1,std::memory_order_relaxed)){}
   static std::atomic<bool> largeRecorded{false};
   const bool firstLarge=draw.instanceCount>=weaponRangeEarlyMask::MinSourceInstances&&!largeRecorded.exchange(true,std::memory_order_relaxed);
   if(n||firstLarge){
    const auto& b=draw.surface.blend;const auto& r=out.rasterState;
    LOG("[WeaponRangeMaskedDiscard] frame=%llu seq=%llu instances=%u vertices=%u threshold=30 main=%u apply=%u reject=0x%02x color=%llu depth=%llu stencil=%llu samples=%u depth_test=%u depth_write=%u stencil_test=%u blends=%u,%u,%u,%u,%u,%u,%u alpha_test=%u alpha_coverage=%u mask_flip=%u bit=%.0f vp=%.4g,%.4g,%.4g,%.4g scissor=%llu,%llu,%llu,%llu",
     (unsigned long long)draw.sourceDrawFrame,(unsigned long long)draw.sequence,draw.instanceCount,draw.vertexCount,unsigned(mainOwner),
     unsigned(earlyMaskedLine),rejected,(unsigned long long)color,(unsigned long long)depth,(unsigned long long)stencil,samples,
     unsigned(r.depthTest),unsigned(r.depthTest&&r.depthWrite),unsigned(r.stencilTest),unsigned(b.enabled),
     unsigned(b.sourceColor),unsigned(b.destinationColor),unsigned(b.colorEquation),unsigned(b.sourceAlpha),unsigned(b.destinationAlpha),unsigned(b.alphaEquation),
     unsigned(draw.surface.alphaTest.enabled),unsigned(r.alphaToCoverage),u.programOptions[3],u.maskParameters[2],
     viewport.originX,viewport.originY,viewport.width,viewport.height,(unsigned long long)scissor.x,(unsigned long long)scissor.y,
     (unsigned long long)scissor.width,(unsigned long long)scissor.height);
   }
  }
 }
 bool innerStrip=false,recordInnerStrip=false,fastAAInner86=false;
 if(line && draw.program.drawMode==2.f && (InnerStripEnabled() || InnerStripWitness())){
  const bool mainOwner=consumer && consumer->stage==NativePostprocessStage::World &&
   draw.sequence && consumer->sequence==draw.sequence && !consumer->screenCommandOffset && !consumer->commandSequence;
  const bool nativeAttachments=color==MTLPixelFormatBGRA8Unorm && depth==MTLPixelFormatDepth32Float && stencil==MTLPixelFormatStencil8;
  const auto rejected=weaponRangeInnerStrip::RejectBits(draw,out.rasterState,u,targetExtent,mainOwner,nativeAttachments,samples);
  innerStrip=InnerStripEnabled() && !rejected;
  if(draw.vertexCount==1024){
   const unsigned aaReject=weaponRangeInnerStrip::RejectAA1024Bits(draw,out.rasterState,u,targetExtent,mainOwner,nativeAttachments,samples);
   fastAAInner86=WorldInnerFastEnabled()&&!aaReject;
  }

  if(InnerStripWitness()){
   static std::atomic<unsigned> remaining{8};
   auto n=remaining.load(std::memory_order_relaxed);
   while(n && !remaining.compare_exchange_weak(n,n-1,std::memory_order_relaxed)){}
   static std::atomic<bool> largeRecorded{false};
   const bool large=draw.instanceCount>=30&&!largeRecorded.exchange(true,std::memory_order_relaxed);
   recordInnerStrip=n||large;
   if(recordInnerStrip)LOG("[WeaponRangeInnerStrip] stage=prepared frame=%llu seq=%llu instances=%u vertices=%u main=%u enable=%u reject=0x%02x color=%llu depth=%llu stencil=%llu samples=%u width=%.5f static=%.4g vp=%.4g,%.4g,%.4g,%.4g",
    (unsigned long long)draw.sourceDrawFrame,(unsigned long long)draw.sequence,draw.instanceCount,draw.vertexCount,
    unsigned(mainOwner),unsigned(innerStrip),rejected,(unsigned long long)color,(unsigned long long)depth,
    (unsigned long long)stencil,samples,u.raster[1],draw.program.staticUnits,
    viewport.originX,viewport.originY,viewport.width,viewport.height);
  }
 }
 auto vertices=impl->Buffer(lease,draw.vertices),uniforms=upload177(&u,sizeof(u));
 auto descriptor=[MTL4ArgumentTableDescriptor new];descriptor.maxBufferBindCount=4;descriptor.maxTextureBindCount=2;descriptor.maxSamplerStateBindCount=1;descriptor.initializeBindings=YES;
 NSError* error=nil;out.arguments=[lease.Device()newArgumentTableWithDescriptor:descriptor error:&error];Require(out.arguments!=nil,"Cannot allocate original31657 range arguments: "+Error(error));lease.Retain(out.arguments);
 [out.arguments setAddress:vertices.gpuAddress+size_t(draw.firstVertex)*16 atIndex:0];[out.arguments setAddress:uniforms.gpuAddress atIndex:3];
 if(!composite){
  auto instances=impl->Buffer(lease,draw.instances);auto positions=ReadNativeWeaponRangeModelPositions(draw);
  // Static source does not read model rows. This remains an unused ABI binding only.
  std::array<float,4> unused{};auto models=positions.empty()?upload177(unused.data(),sizeof(unused)):upload177(positions.data(),positions.size()*sizeof(positions.front()));
  [out.arguments setAddress:instances.gpuAddress+size_t(draw.firstInstance)*96 atIndex:1];[out.arguments setAddress:models.gpuAddress atIndex:2];
  lease.AddAllocation(out.height.texture);lease.Retain(out.height.sampler);
  [out.arguments setTexture:out.height.texture.gpuResourceID atIndex:0];[out.arguments setSamplerState:out.height.sampler.gpuResourceID atIndex:0];
 }
 if(out.coverageMask.texture){lease.AddAllocation(out.coverageMask.texture);[out.arguments setTexture:out.coverageMask.texture.gpuResourceID atIndex:1];}
    // The same buffer prefix works for both admitted circle sizes. Its GPU lease
    // owns submitted storage even after the private cache has been cleared.
    if (CanIndexRangeLine(composite,draw.primitive,draw.vertexCount,samples))
        out.lineIndices=impl->LineIndices(lease);
 // Geometry-only change: preserve original per-segment endpoints, clip depths,
 // fragment shader, indexed triangles/invocation order, render target and rate.
 // This first opt-in deliberately tests only real basic, full-viewport, dense
 // stock 128-point mobile outer/inner lines, with no sampled coverage mask.
 const bool basicCommon=originalBasicMinimapCache&&line&&out.lineIndices&&
  draw.program.defines->family==NativeWeaponRangeFamily::Attack&&!composite&&!draw.program.defines->maskPass&&
  draw.program.maskClip==0.f&&draw.program.inMiniMap==1.f&&
  draw.program.pipVisibleArea==std::array<float,4>{0,1,0,1}&&draw.program.rotation>=0&&draw.program.rotation<=3&&
  (draw.program.drawMode==1.f||draw.program.drawMode==2.f)&&draw.program.staticUnits==0.f&&
  samples==1&&color==MTLPixelFormatRGBA8Unorm&&
  depth==MTLPixelFormatInvalid&&stencil==MTLPixelFormatInvalid&&
  !out.rasterState.depthTest&&!out.rasterState.depthWrite&&!out.rasterState.stencilTest&&
  !out.rasterState.alphaToCoverage&&!out.rasterState.depthClamp&&!draw.raster.inheritedClipPlane&&
  !draw.raster.lineStipple&&!contract.extended&&!innerStrip&&!earlyMaskedLine&&
  viewport.originX==0&&viewport.originY==0&&viewport.width==targetExtent[0]&&viewport.height==targetExtent[1]&&
  targetExtent[0]<=4096&&targetExtent[1]<=4096&&std::isfinite(u.raster[1])&&u.raster[1]>0.f;
 out.basicSupportEligible81=basicCommon&&draw.vertexCount==128&&draw.instanceCount!=0&&
  std::max(1.f,std::floor(u.raster[1]+.5f))==1.f;
 out.basicSupport81=out.basicSupportEligible81&&NativeBasicMinimapSupportEnabled81();
 const bool basicRefinement81=out.basicSupport81&&BasicRangeRefinementEnabled81();
 if(out.basicSupport81&&BasicRefinementProbePath81()){
  out.basicProbe={lease.SourceSubmission(),draw.sourceDrawFrame,draw.sequence,draw.instanceCount,draw.vertexCount,
   unsigned(draw.program.drawMode),unsigned(basicRefinement81),samples,unsigned(color),unsigned(depth),unsigned(stencil),
   targetExtent[0],targetExtent[1],unsigned(out.lineIndices!=nil),u.raster[1]};
 }
 // No depth/stencil attachments in Basic. Read the original captured
 // per-class stencil metadata (not the effective state, disabled above)
 // to admit only the ally AA packet; do not admit enemy AA, LRPC or Defense.
 const auto& f=draw.raster.frontStencil;
 const bool basicAATyped=draw.raster.frontStencil==draw.raster.backStencil&&
  f.reference==4&&f.readMask==4&&f.writeMask==4&&f.compare==ScreenAlphaCompare::NotEqual&&
  f.fail==NativeWorldStencilOp::Keep&&f.depthFail==NativeWorldStencilOp::Keep&&
  (draw.program.drawMode==1.f?PiPOriginalOuterStencil81(draw.raster,draw.program.drawMode,true):
   !draw.raster.stencilTest&&f.pass==NativeWorldStencilOp::Keep);
 const bool basicAAAperture=draw.program.drawMode==1.f?u.raster[1]==1.5f:u.raster[1]==.5f;
 const bool basicAAExactV10=BasicAAExactEnabledV10()&&NativeBasicMinimapSupportEnabled81()&&
   BasicRangeRefinementEnabled81()&&BasicOneDiamondEnabled81()&&basicCommon&&
   !actualPiPRootScreen&&draw.vertexCount==1024&&draw.instanceCount!=0&&
   u.values0[1]==0.f&&basicAATyped&&basicAAAperture;
 if(originalBasicMinimapCache&&line&&draw.vertexCount==1024&&draw.instanceCount!=0&&
    draw.program.defines->family==NativeWeaponRangeFamily::Attack&&BasicRefinementProbePath81()){
   static std::atomic<unsigned> budget{64};auto n=budget.load(std::memory_order_relaxed);
   while(n&&!budget.compare_exchange_weak(n,n-1,std::memory_order_relaxed)){}
   out.basicAAWitnessV10=n&&basicCommon&&basicAATyped&&basicAAAperture&&u.values0[1]==0.f;
   out.basicAAAppliedV10=basicAAExactV10;
   if(n)LOG("[BasicAAWitnessV10] frame=%llu count=%u mode=%.0f width=%.4f ref=%u read=%u write=%u stencil=%u depth=%u cannon=%.0f common=%u typed=%u apply=%u",
    (unsigned long long)draw.sourceDrawFrame,draw.instanceCount,draw.program.drawMode,u.raster[1],
    unsigned(f.reference),unsigned(f.readMask),unsigned(f.writeMask),unsigned(draw.raster.stencilTest),
    unsigned(draw.raster.depthTest),u.values0[1],unsigned(basicCommon),unsigned(basicAATyped),unsigned(basicAAExactV10));
 }
 // The parent PiP rectangle/cache still renders transparently in its old order.
 // These forwarded packets are root DrawScreen with real BGRA/D32/S8, not a basic RTT.
 bool pipSupport81=false,pipNoExit81=false,pipShortDiamond81=false;
 if(draw.stage==NativeWorldDrawStage::PiPMinimapOverlay&&(PiPRangeSupportEnabled81()||PiPProbePath81())){
  const auto& r=out.rasterState;
  unsigned reject=0;
  // Class bit4 is the observed ally anti-air class; preserve all other 1024 cases.
  const bool aaClass=draw.vertexCount==1024&&draw.instanceCount!=0&&
    r.frontStencil.reference==4&&r.backStencil.reference==4&&
    r.frontStencil.readMask==4&&r.backStencil.readMask==4&&
    r.frontStencil.writeMask==4&&r.backStencil.writeMask==4;
  const bool knownClass=(draw.vertexCount==128&&draw.instanceCount!=0)||aaClass;
  if(!actualPiPRootScreen||originalBasicMinimapCache||draw.program.inMiniMap!=1.f||
     draw.program.defines->family!=NativeWeaponRangeFamily::Attack||composite||draw.program.defines->maskPass||
     draw.program.maskClip!=0.f||draw.program.pipVisibleArea!=std::array<float,4>{0,1,0,1}||
     draw.program.rotation<0||draw.program.rotation>3||!line||!out.lineIndices||draw.program.staticUnits!=0.f||!knownClass||
     (draw.program.drawMode!=1.f&&draw.program.drawMode!=2.f))reject|=1;
  if(samples!=1||color!=MTLPixelFormatBGRA8Unorm||depth!=MTLPixelFormatDepth32Float||stencil!=MTLPixelFormatStencil8)reject|=2;
  const bool exactOuterWrite=PiPOriginalOuterStencil81(r,draw.program.drawMode,aaClass);
  const bool testedStencilState=!r.stencilTest||(PiPReadOnlyStencil81(r.frontStencil)&&PiPReadOnlyStencil81(r.backStencil))||exactOuterWrite;
  if((r.depthTest&&r.depthWrite)||!testedStencilState||r.alphaToCoverage||r.depthClamp||r.inheritedClipPlane||
     r.lineStipple||earlyMaskedLine||innerStrip||out.basicSupport81)reject|=4;
  const auto width=u.raster[1];
  const unsigned rounded=std::isfinite(width)&&width>0.f&&width<=64.f?unsigned(std::max(1.f,std::floor(width+.5f))):0;
  if((draw.program.drawMode==1.f&&rounded!=(aaClass?4u:3u))||(draw.program.drawMode==2.f&&rounded!=1))reject|=8;
  // Honor original restricted real scissor and virtual source viewport. A
  // path outside the numeric test domain keeps the original line geometry.
  if(!draw.surface.viewport||!draw.surface.scissor||contract.extended||
      targetExtent[0]>4096||targetExtent[1]>4096||
      (scissor.width==targetExtent[0]&&scissor.height==targetExtent[1]))reject|=16;
  pipSupport81=!reject&&PiPRangeSupportEnabled81()&&(!aaClass||PiPRangeAASupportEnabled81());
  pipNoExit81=pipSupport81&&PiPRangeNoExitEnabled81();
  pipShortDiamond81=pipNoExit81&&PiPRangeShortDiamondEnabled81();
  if(PiPProbePath81()){
   const unsigned mode=draw.program.drawMode==0.f?0u:draw.program.drawMode==1.f?1u:draw.program.drawMode==2.f?2u:3u;
   auto& probe=out.pipProbe;
   probe.submit=lease.SourceSubmission();probe.source=draw.sourceDrawFrame;probe.mode=mode;probe.count=draw.instanceCount;
   probe.points=draw.vertexCount;probe.indexed=unsigned(out.lineIndices!=nil);probe.apply=unsigned(pipSupport81);probe.noExit=unsigned(pipNoExit81);probe.shortDiamond=unsigned(pipShortDiamond81);
   probe.rejected=reject;probe.roundedWidth=rounded;probe.targetW=targetExtent[0];probe.targetH=targetExtent[1];
   probe.format=unsigned(color);probe.depth=unsigned(depth);probe.stencil=unsigned(stencil);probe.samples=samples;
   probe.depthTest=unsigned(r.depthTest);probe.depthWrite=unsigned(r.depthTest&&r.depthWrite);probe.stencilTest=unsigned(r.stencilTest);
   probe.frontMask=r.frontStencil.writeMask;probe.backMask=r.backStencil.writeMask;
   probe.outerExactReplace=unsigned(exactOuterWrite);
   probe.frontFunction=unsigned(r.frontStencil.compare);probe.frontReference=r.frontStencil.reference;
   probe.frontRead=r.frontStencil.readMask;probe.frontFail=unsigned(r.frontStencil.fail);probe.frontDepthFail=unsigned(r.frontStencil.depthFail);
   probe.frontPass=unsigned(r.frontStencil.pass);
   probe.backFunction=unsigned(r.backStencil.compare);probe.backReference=r.backStencil.reference;
   probe.backRead=r.backStencil.readMask;probe.backFail=unsigned(r.backStencil.fail);probe.backDepthFail=unsigned(r.backStencil.depthFail);
   probe.backPass=unsigned(r.backStencil.pass);
   probe.scX=unsigned(scissor.x);probe.scY=unsigned(scissor.y);probe.scW=unsigned(scissor.width);probe.scH=unsigned(scissor.height);
   probe.vpX=viewport.originX;probe.vpY=viewport.originY;probe.vpW=viewport.width;probe.vpH=viewport.height;probe.width=width;
  }
 }
 const auto& typed=out.rasterState.frontStencil;
 const bool spanAllowed=ExactSpanEnabled()&&pipShortDiamond81&&PiPDivisionFreeEnabled81()&&PiPOneDiamondEnabled81()&&
  draw.vertexCount==128&&draw.instanceCount!=0&&u.values0[1]==0.f&&
  typed==out.rasterState.backStencil&&(typed.reference==1||typed.reference==2)&&
  typed.readMask==typed.reference&&typed.writeMask==typed.reference&&
  viewport.originX==0&&viewport.originY==0&&viewport.width==460&&viewport.height==345&&
  targetExtent[0]==1920&&targetExtent[1]==1080&&scissor.x==0&&scissor.y==0&&scissor.width==460&&scissor.height==345&&
  (draw.program.drawMode==1.f?u.raster[1]==2.5f:u.raster[1]==1.25f);
 const bool basicSpan=BasicExactSpanEnabled()&&basicRefinement81&&BasicOneDiamondEnabled81()&&!basicAAExactV10&&
  draw.vertexCount==128&&u.values0[1]==0.f&&
  (draw.program.drawMode==1.f?u.raster[1]==1.f:u.raster[1]==.5f);
 const unsigned stockExactSpan=basicSpan?9u:spanAllowed?ExactSpanEnabled():0;
 // The original cannon support/width/stencil/typed root predicates are
 // unchanged. Only the two cannon-specific hardcoded rectangle clauses
 // may be extended; generic span, AA, LRPC, Basic and WORLD retain theirs.
 const bool cannonLegacyRect89=viewport.originX==0&&viewport.originY==0&&viewport.width==460&&viewport.height==345&&
  targetExtent[0]==1920&&targetExtent[1]==1080&&scissor.x==0&&scissor.y==0&&scissor.width==460&&scissor.height==345;
 const bool cannonInnerEligible89=CannonPiPInner87()&&pipShortDiamond81&&PiPDivisionFreeEnabled81()&&PiPOneDiamondEnabled81()&&
  draw.program.drawMode==2.f&&draw.vertexCount==128&&draw.instanceCount!=0&&u.values0[1]==1.f&&u.raster[1]==1.25f;
 const bool cannonOuterEligible89=CannonPiPOuter87()&&pipShortDiamond81&&PiPDivisionFreeEnabled81()&&PiPOneDiamondEnabled81()&&
  draw.program.drawMode==1.f&&draw.vertexCount==128&&draw.instanceCount!=0&&u.values0[1]==1.f&&u.raster[1]==2.5f&&
  PiPOriginalOuterStencil81(out.rasterState,draw.program.drawMode,false)&&
  typed.reference==1&&typed.readMask==1&&typed.writeMask==1;
 const bool cannonRect89=cannonLegacyRect89||((cannonInnerEligible89||cannonOuterEligible89)&&
  CannonPiPViewport89()&&CannonPiPSharedRect89(viewport,scissor,targetExtent));
 const bool cannonInner87=cannonInnerEligible89&&cannonRect89;
 const bool cannonOuter87=cannonOuterEligible89&&cannonRect89;
 const auto& aas=out.rasterState;
 const bool lrpcWideShort87=PiPLrpcWideShort87()&&PiPRangeSupportEnabled81()&&PiPRangeNoExitEnabled81()&&PiPRangeShortDiamondEnabled81()&&
  PiPDivisionFreeEnabled81()&&PiPOneDiamondEnabled81()&&
  actualPiPRootScreen&&!originalBasicMinimapCache&&draw.stage==NativeWorldDrawStage::PiPMinimapOverlay&&draw.program.inMiniMap==1.f&&
  draw.program.defines->family==NativeWeaponRangeFamily::Attack&&!composite&&!draw.program.defines->maskPass&&draw.program.maskClip==0.f&&
  draw.program.pipVisibleArea==std::array<float,4>{0,1,0,1}&&line&&out.lineIndices&&draw.program.staticUnits==0.f&&draw.program.rotation==0&&
  draw.program.drawMode==1.f&&draw.vertexCount==1024&&draw.instanceCount!=0&&u.values0[1]==1.f&&u.raster[1]==5.f&&
  aas.depthTest&&!aas.depthWrite&&aas.depthCompare==ScreenAlphaCompare::LessEqual&&
  PiPOriginalOuterStencil81(aas,draw.program.drawMode,false)&&typed.reference==1&&typed.readMask==1&&typed.writeMask==1&&
  !aas.alphaToCoverage&&!aas.depthClamp&&!aas.inheritedClipPlane&&!aas.lineStipple&&!earlyMaskedLine&&!innerStrip&&!out.basicSupport81&&
  !contract.extended&&draw.surface.viewport&&draw.surface.scissor&&samples==1&&color==MTLPixelFormatBGRA8Unorm&&
  depth==MTLPixelFormatDepth32Float&&stencil==MTLPixelFormatStencil8&&
  viewport.originX==0&&viewport.originY==0&&viewport.width==460&&viewport.height==345&&
  targetExtent[0]==1920&&targetExtent[1]==1080&&scissor.x==0&&scissor.y==0&&scissor.width==460&&scissor.height==345;
 const bool aaInnerMerged87=PiPAAInnerMerged87()&&pipShortDiamond81&&PiPDivisionFreeEnabled81()&&PiPOneDiamondEnabled81()&&
  draw.program.drawMode==2.f&&draw.vertexCount==1024&&draw.instanceCount!=0&&draw.program.rotation==0&&
  u.values0[1]==0.f&&u.raster[1]==1.25f&&aas.depthTest&&!aas.depthWrite&&aas.depthCompare==ScreenAlphaCompare::LessEqual&&
  !aas.stencilTest&&typed==aas.backStencil&&typed.reference==4&&typed.readMask==4&&typed.writeMask==4&&
  PiPReadOnlyStencil81(typed)&&
  viewport.originX==0&&viewport.originY==0&&viewport.width==460&&viewport.height==345&&
  targetExtent[0]==1920&&targetExtent[1]==1080&&scissor.x==0&&scissor.y==0&&scissor.width==460&&scissor.height==345;
 const unsigned exactSpan=aaInnerMerged87?10u:lrpcWideShort87?12u:(cannonInner87||cannonOuter87)?1u:stockExactSpan;
 if(stockExactSpan&&!basicSpan){
  static std::atomic<uint32_t> witness{0};
  if(witness.fetch_add(1,std::memory_order_relaxed)<12)
   LOG("[ExactPiPSpan] frame=%llu mode=%.0f lines=%u instances=%u mask=%u slots=%u",(unsigned long long)draw.sourceDrawFrame,
       draw.program.drawMode,draw.vertexCount,draw.instanceCount,unsigned(typed.reference),exactSpan);
 }
 if(basicSpan){
  static std::array<std::atomic<uint32_t>,2> observed{};
  if(observed[exactSpan-8].fetch_add(1,std::memory_order_relaxed)<12)
   LOG("[ExactBasicSpan] frame=%llu mode=%.0f pts=%u instances=%u width=%.2f variant=%u",(unsigned long long)draw.sourceDrawFrame,draw.program.drawMode,draw.vertexCount,draw.instanceCount,u.raster[1],exactSpan==9?1u:2u);
 }
 const bool worldProbe=WorldInnerFastEnabled()&&innerStrip&&u.raster[1]>0.f&&std::floor(u.raster[1]+.5f)<=4.f;
 const bool fastWorldInner=worldProbe||fastAAInner86;
 if(worldProbe){
  static std::array<std::atomic<unsigned>,2> seen{};
  if(seen[unsigned(fastWorldInner)].fetch_add(1,std::memory_order_relaxed)<12)
    LOG("[WorldInnerFast] flag=%u pts=%u rings=%u width=%.4f",unsigned(fastWorldInner),draw.vertexCount,draw.instanceCount,u.raster[1]);
 }
	const bool supportEligible87=(Support87()||SupportProof87On())&&consumer&&consumer->stage==NativePostprocessStage::World&&
   consumer->sequence==draw.sequence&&draw.sequence&&!consumer->screenCommandOffset&&!consumer->commandSequence&&
   draw.stage==NativeWorldDrawStage::World&&draw.program.inMiniMap==0.f&&line&&!composite&&!draw.program.defines->maskPass&&
   samples==1&&color==MTLPixelFormatBGRA8Unorm&&depth==MTLPixelFormatDepth32Float&&stencil==MTLPixelFormatStencil8&&
   !out.rasterState.stencilTest&&!out.rasterState.alphaToCoverage&&!draw.raster.lineStipple&&!draw.raster.inheritedClipPlane&&
   !out.rasterState.depthClamp&&!contract.extended&&!exactSpan&&!out.basicSupport81&&!pipSupport81&&
   std::isfinite(u.raster[1])&&u.raster[1]>0.f&&u.raster[1]<=64.f&&targetExtent[0]<=8192&&targetExtent[1]<=8192;
 auto getPipeline87=[&](bool alt){return impl->Pipeline(lease,draw,color,depth,stencil,samples,validation,milliseconds,contract.rebaseFill,earlyMaskedLine,innerStrip,out.basicSupport81,pipSupport81,pipNoExit81,pipShortDiamond81,basicRefinement81,basicAAExactV10,exactSpan,fastWorldInner,alt);};
out.pipeline=getPipeline87(supportEligible87&&Support87()&&!SupportProof87On());
 if(supportEligible87&&SupportProof87On()){
   out.proof87=getPipeline87(true);
   out.supportTag=1u|(draw.program.maskClip>.5f?2u:0u)|(innerStrip?4u:0u);
 }
 out.depth=effectstate::Depth(lease,out.rasterState,stencil);

 out.witnessStrip=recordInnerStrip;out.stripApplied=innerStrip;
	out.count=composite?draw.vertexCount:line?draw.vertexCount*((exactSpan==9||exactSpan==10||exactSpan==12)?6:exactSpan==8?12:exactSpan?6*exactSpan:6):(draw.vertexCount-2)*3;out.instances=draw.instanceCount;return result;
}
}
