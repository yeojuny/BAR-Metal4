/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4Sensor31657CircleNative.h"
#include "NativeSensor31657CircleShaders.h"
#include "Metal4NativeEffectState.h"
#include "Metal4FixedTriangleIndexBuffer.h"
#include "System/Log/ILog.h"
#include <cstdlib>
#include <algorithm>
#include <atomic>
#include <mutex>
#include <cmath>
#include <cstring>
#include <map>
#include <string>
#include <string_view>
#include <tuple>
#include <unordered_map>
namespace rendering::metal4 {
namespace {
bool EnablesSensor84(const char* key){
 const char* x=std::getenv(key);return x&&std::string_view(x)=="1";
}
constexpr std::size_t Invariant84Stride=32,Invariant84Alignment=256;
constexpr unsigned Invariant84PacketCap=16;
static_assert(RuntimeLease::SensorInvariantArenaBytes84 % Invariant84Alignment==0);
struct alignas(16) CircleUniform {
	std::array<float,16> cameraViewProjection{},cameraViewInverse{},cameraViewProjectionInverse{};
	std::array<float,4> timeInfo{},viewGeometry{},mapSize{},rangeColor{},viewport{},fragmentToLogical{},values{},parameters{};
	std::array<uint32_t,4> options{},counts{};
	std::array<float,4> distanceFade{};
};
static_assert(sizeof(CircleUniform)==368);
id<MTLBuffer> UploadCircle(RuntimeLease& lease,const void* bytes,size_t size)
{
	Require(bytes&&size&&size<=lease.Device().maxBufferLength,"Current original sensor buffer exceeds actual device bounds");
	auto buffer=[lease.Device()newBufferWithBytes:bytes length:size options:MTLResourceStorageModeShared];
	Require(buffer!=nil,"Cannot allocate current original sensor immutable bytes");lease.AddAllocation(buffer);return buffer;
}
MTLBlendOperation CircleEquation(ScreenBlendEquation equation)
{
	switch(equation){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}
	throw std::logic_error("Unknown original sensor blend equation");
}
uint64_t CircleBlendBits(const ScreenBlendState& blend,const std::array<bool,4>& mask)
{
	return uint64_t(blend.enabled)|uint64_t(blend.sourceColor)<<1|uint64_t(blend.destinationColor)<<5|
		uint64_t(blend.sourceAlpha)<<9|uint64_t(blend.destinationAlpha)<<13|uint64_t(mask[0])<<17|uint64_t(mask[1])<<18|
		uint64_t(mask[2])<<19|uint64_t(mask[3])<<20|uint64_t(blend.colorEquation)<<21|uint64_t(blend.alphaEquation)<<24;
}
// The packed shader uses cull.w as a per-cell coverage hint.
// Only the original AA0 HeightSkip entry. The other entry points and the untreated library are never rewritten.
// Local CPU-side original-library transformation, done only during optional initial library build.
static bool ApplyExactMajorSlab89(std::string& live) {
 constexpr std::string_view entry=R"MAJ(inline bool Sensor31657LineCoveredExactInterior()MAJ", next=R"MAJ(inline bool SensorAlpha()MAJ", key=R"MAJ( const long crossing=long(major)*256+128;
)MAJ", stockTail=R"MAJ( const long mb=ma+dm,first=dm>0?ma:mb,last=dm>0?mb:ma;
 // A nonintegral minor crossing at the major pixel center lies strictly
 // inside the diamond at floor(crossingMinor). Endpoints more than half a
 // pixel away on the major axis guarantee entry and exit before the end.
 // Keep the exact predicate for endpoints, tangencies and subpixel segments.
 bool covered=remainder!=0&&crossing>first+128&&crossing<last-128;
 if(!covered){
  for(int minor=center-1;minor<=center+1;++minor)
   if(SensorDiamond(a,b,xMajor?int2(major,minor):int2(minor,major))){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.0f&&depth<=1.0f;)MAJ";
 constexpr std::string_view add=R"MAJ( // Strict major-axis separation after the existing finite and quantization guards. Touching slabs keep stock.
 const int loMajor89=major*256;
 const int maMajor89=xMajor?a.x:a.y,mbMajor89=xMajor?b.x:b.y;
 if(max(maMajor89,mbMajor89)<loMajor89||min(maMajor89,mbMajor89)>loMajor89+256)return false;
)MAJ";
 const std::string_view view(live);
 const auto a=view.find(entry),b=view.find(next);
 if(a==view.npos||b==view.npos||a>=b||view.find(entry,a+entry.size())!=view.npos||view.find(next,b+next.size())!=view.npos)return false;
 const auto f=view.substr(a,b-a);const auto p=f.find(key),t=f.find(stockTail);
 if(p==f.npos||t==f.npos||p+key.size()>t||f.find(key,p+key.size())!=f.npos||f.find(stockTail,t+stockTail.size())!=f.npos)return false;
 try{std::string out=live;out.insert(a+p+key.size(),add.data(),add.size());live.swap(out);}
 catch(const std::bad_alloc&){return false;}
 catch(const std::length_error&){return false;}
 return true;
}
// Guarded one-time CPU library edit. Any marker failure leaves the completed R+Major source untouched.
static bool ApplyDisplayFiniteZeroSuffix89(std::string& live) {
 constexpr std::string_view entry=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragment()FZ89", next=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragmentMSAA()FZ89", parent=R"FZ89( // Strict major-axis separation after the existing finite and quantization guards. Touching slabs keep stock.
 const int loMajor89=major*256;
 const int maMajor89=xMajor?a.x:a.y,mbMajor89=xMajor?b.x:b.y;
 if(max(maMajor89,mbMajor89)<loMajor89||min(maMajor89,mbMajor89)>loMajor89+256)return false;
)FZ89", original=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragment(Sensor31657Varying in [[stage_in]],
	constant Sensor31657Uniform& u [[buffer(3)]],const device Sensor31657Instance* circles [[buffer(4)]],const device float4* positions [[buffer(5)]]
#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
	,const device Sensor31657Invariant* stage [[buffer(6)]]
#endif
	RECOIL_SAMPLE_ID_ARGUMENT RECOIL_SAMPLE_POSITION_ARGUMENT) {
	RECOIL_SAMPLE_FIX_POSITION(in.position,get_sample_position(recoilOriginalSampleID));
	const float2 p=in.position.xy;float coverageDepth;
	const bool viewportCovered=p.x>=u.viewport.x&&p.x<u.viewport.x+u.viewport.z&&p.y>=u.viewport.y&&p.y<u.viewport.y+u.viewport.w;
	const float2 glPixel=float2(p.x,-p.y);
#ifdef RECOIL_SENSOR31657_EXACT_INTERIOR
	const bool lineCovered=Sensor31657LineCoveredExactInterior(in.lineA.xyz,in.lineB.xyz,glPixel,u.parameters.x,coverageDepth);
#else
	const bool lineCovered=SensorLineCovered(in.lineA.xyz,in.lineB.xyz,glPixel,u.parameters.x,coverageDepth);
#endif
	const float2 delta=in.lineB.xy-in.lineA.xy;const float t=dot(glPixel-in.lineA.xy,delta)/dot(delta,delta);
	const float reciprocalW=mix(in.lineA.w,in.lineB.w,t);
	const float4 data=mix(in.dataA*in.lineA.w,in.dataB*in.lineB.w,t)/reciprocalW;
	const float2 sourceFragment=float2(p.x*u.fragmentToLogical.x,u.fragmentToLogical.y-p.y*u.fragmentToLogical.z);
#ifdef RECOIL_SENSOR31657_HEIGHT_SKIP
	// All quad derivatives (including helper lanes) precede the optional skip.
	const auto footprint=Sensor31657MakeFootprint(sourceFragment,data.z,u);
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
	if(!viewportCovered||!lineCovered){discard_fragment();return {float4(0.0f),0.0f};}
	const bool heightMasked=(u.options.w&512u)&&data.z>u.values.w;
	#if defined(RECOIL_SENSOR31657_INVARIANTS)
	const bool validFootprint=all(isfinite(footprint.position))&&isfinite(footprint.pixelSize);
	const float outside=heightMasked?0.0f:validFootprint?
		Sensor31657OutsideFromPackedFootprint(footprint,u,stage):
		Sensor31657OutsideFromFootprint(footprint,u,circles,positions);
#else
	const float outside=heightMasked?0.0f:Sensor31657OutsideFromFootprint(footprint,u,circles,positions);
#endif
#else
	const float outside=Sensor31657Outside(sourceFragment,data.z,u,circles,positions);
#endif
	float4 color=float4(u.rangeColor.rgb,u.rangeColor.a*outside);color.a*=data.w;
	if((u.options.w&512u)&&data.z>u.values.w)color.a=0.0f;
#ifndef RECOIL_SENSOR31657_HEIGHT_SKIP
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
#endif
	const float stipple=max(3.0f*sin(phase),0.0f);
	color.a*=mix(stipple,0.9549297f,smoothstep(1.5f,3.0f,phasePerPixel));
	const float2 centre=(mix(in.lineNDC.xy,in.lineNDC.zw,t)*0.5f+0.5f)*u.values.xy;
	const float maxOffset=max(3.14159265f/phasePerPixel,2.0f);
	color.a*=clamp(maxOffset+0.5f-distance(sourceFragment,centre),0.0f,1.0f);
	// Original derivatives run before its final alpha discard. Keep emulated
	// line-coverage helper lanes alive through those same expressions.
	if(!viewportCovered||!lineCovered||color.a<=0.0f||!SensorAlpha(color.a,u.parameters.y,u.options.w))discard_fragment();
	return {color,mix(in.lineA.z,in.lineB.z,t)};
})FZ89", insertAfter=R"FZ89(	if((u.options.w&512u)&&data.z>u.values.w)color.a=0.0f;
)FZ89", add=R"FZ89(#if defined(RECOIL_SENSOR31657_HEIGHT_SKIP) && defined(RECOIL_SENSOR31657_INVARIANTS)
 // Qualified packed single-sample original zero. All ordered scan work and derivative expressions are already complete.
 if(u.parameters.w==1.0f&&(u.options.w&512u)==0u&&validFootprint&&outside==0.0f&&color.a==0.0f&&
    isfinite(t)&&isfinite(reciprocalW)&&reciprocalW!=0.0f&&abs(phase)<=0x1p20f&&
    phasePerPixel>=0x1p-60f&&phasePerPixel<=0x1p60f&&all(abs(sourceFragment)<=float2(0x1p60f))){
  const float2 finiteZeroCentre89=(mix(in.lineNDC.xy,in.lineNDC.zw,t)*0.5f+0.5f)*u.values.xy;
  if(all(abs(finiteZeroCentre89)<=float2(0x1p60f))){
   discard_fragment();return {float4(0.0f),0.0f}; // certified finite-suffix zero
  }
 }
#endif
)FZ89";
 const std::string_view v(live);const auto a=v.find(entry),b=v.find(next),g=v.find(parent);
 if(a==v.npos||b==v.npos||g==v.npos||g+parent.size()>a||a>=b||
    v.find(entry,a+entry.size())!=v.npos||v.find(next,b+next.size())!=v.npos||v.find(parent,g+parent.size())!=v.npos||
    v.substr(a,original.size())!=original||original.size()>b-a||v.find(add)!=v.npos)return false;
 const auto h=original.find(insertAfter);if(h==v.npos||original.find(insertAfter,h+insertAfter.size())!=v.npos)return false;
 try{std::string tmp=live;tmp.insert(a+h+insertAfter.size(),add.data(),add.size());live.swap(tmp);}
 catch(const std::bad_alloc&){return false;}
 catch(const std::length_error&){return false;}
 return true;
}
static bool Sensor31657CoverageFirstBody89(std::string_view stock,std::string& result) {
 constexpr std::string_view entry="fragment Sensor31657Fragment OriginalSensor31657CircleFragment(";
 constexpr std::string_view msaa="fragment Sensor31657Fragment OriginalSensor31657CircleFragmentMSAA(";
 constexpr std::string_view marker="\tconst float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));\n\tconst bool heightMasked=";
 constexpr std::string_view line="\tif(!viewportCovered||!lineCovered){discard_fragment();return {float4(0.0f),0.0f};}\n";
 const size_t a=stock.find(entry),b=stock.find(msaa);
 if(a==std::string_view::npos||b==std::string_view::npos||a>=b||
    stock.find(entry,a+entry.size())!=std::string_view::npos||stock.find(msaa,b+msaa.size())!=std::string_view::npos)return false;
 auto original=stock.substr(a,b-a);const size_t i=original.find(marker);
 if(i==std::string_view::npos||original.find(marker,i+marker.size())!=std::string_view::npos)return false;
 result.assign(stock);result.insert(a+i+marker.find('\n')+1,line);return true;
}
MTL4LibraryDescriptor* LibraryDescriptor88(bool packed){
	auto descriptor=[MTL4LibraryDescriptor new];descriptor.name=@"Original31657 Radar/Sonar EXACT_CIRCLES";
		static const bool exactInterior=[] {
			const char* value=std::getenv("BAR_NATIVE_SENSOR31657_EXACT_INTERIOR");
			return value&&std::string_view(value)=="1";
		}();
		static const bool correctedDivision=[] {
			const char* value=std::getenv("BAR_NATIVE_SENSOR31657_CORRECTED_DIVISION");
			return value&&std::string_view(value)=="1";
		}();
		std::string source;
		if(exactInterior){
			source="#define RECOIL_SENSOR31657_EXACT_INTERIOR 1\n";
			if(correctedDivision)source+="#define RECOIL_SENSOR31657_CORRECTED_DIVISION 1\n";
		}
		const char* tightQuad=std::getenv("BAR_NATIVE_RADAR_SONAR_TIGHT_QUAD");
		if(tightQuad&&std::string_view(tightQuad)=="1")
			source+="#define RECOIL_SENSOR31657_TIGHT_QUAD 1\n";
		const char* saturate=std::getenv("BAR_SENSOR_CIRCLE_SATURATE");
		const bool saturationEnabled=saturate&&std::string_view(saturate)=="1";
		if(saturationEnabled)source+="#define RECOIL_SENSOR31657_SATURATE 1\n";
		const char* heightSkip=std::getenv("BAR_SENSOR_CIRCLE_HEIGHT_SKIP");
		const bool heightSkipEnabled=heightSkip&&std::string_view(heightSkip)=="1";
		if(heightSkipEnabled)source+="#define RECOIL_SENSOR31657_HEIGHT_SKIP 1\n";
		if(!packed)LOG("[SensorSaturation] enabled=%d height_skip=%d", int(saturationEnabled), int(heightSkipEnabled));
		if(packed){
			if(!saturationEnabled||!heightSkipEnabled){
				return nil;
			}
			source+="#define RECOIL_SENSOR31657_INVARIANTS 1\n";
		}
		static const bool coverageFirst89=EnablesSensor84("BAR_LOCAL_SENSOR_CIRCLE_EARLY_LINE89");
		std::string variant89;
		const bool applied89=coverageFirst89&&heightSkipEnabled&&Sensor31657CoverageFirstBody89(NativeSensor31657CircleShaderSource,variant89);
		// Fixed process arm; original R remains intact if not requested or any source marker fails.
		static const bool exactMajorSlabRequested89=EnablesSensor84("BAR_LOCAL_UI_MAJOR_SLAB_89");
		if(applied89&&exactInterior&&!correctedDivision&&exactMajorSlabRequested89){
			const bool majorForFiniteZero89=ApplyExactMajorSlab89(variant89);
			static const bool finiteZeroRequested89=EnablesSensor84("BAR_LOCAL_UI_FINITE_ZERO_SUFFIX_89");
			if(packed&&saturationEnabled&&heightSkipEnabled&&majorForFiniteZero89&&finiteZeroRequested89)ApplyDisplayFiniteZeroSuffix89(variant89);
		}
		if(applied89)descriptor.source=String(source+variant89);
		else descriptor.source=String(source+NativeSensor31657CircleShaderSource);
		auto options=[MTLCompileOptions new];
		if(!descriptor||!options){
			return nil;
		}
		options.mathMode=MTLMathModeSafe;
		options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;
		return descriptor;
}
MTL4RenderPipelineDescriptor* RenderDescriptor88(id<MTLLibrary> lib,MTLPixelFormat color,unsigned samples,bool validation,bool alpha,
 const ScreenBlendState& blend,const std::array<bool,4>& mask){
	auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		auto options=[MTL4PipelineOptions new];
		if(!descriptor||!vertex||!fragment||!options){
			return nil;
		}
		vertex.library=fragment.library=lib;vertex.name=@"OriginalSensor31657CircleVertex";fragment.name=samples>1?@"OriginalSensor31657CircleFragmentMSAA":@"OriginalSensor31657CircleFragment";
		descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
		descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=samples;descriptor.alphaToCoverageState=alpha?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
		auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=color;
		attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
		attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
		attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
		attachment.rgbBlendOperation=CircleEquation(blend.colorEquation);attachment.alphaBlendOperation=CircleEquation(blend.alphaEquation);
		attachment.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));
		options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		return descriptor;
}
MTL4ComputePipelineDescriptor* ComputeDescriptor88(id<MTLLibrary> lib,bool validation){
	auto function=[MTL4LibraryFunctionDescriptor new];function.library=lib;function.name=@"Sensor31657InvariantProducer";
		auto descriptor=[MTL4ComputePipelineDescriptor new];auto options=[MTL4PipelineOptions new];
		if(!descriptor||!function||!options){
			return nil;
		}
		descriptor.computeFunctionDescriptor=function;
		options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		return descriptor;
}
#include "PackedWorldSensorAsync.h"
}
struct PreparedSensor31657CircleDraw::Impl {
	NativeSensor31657CircleDraw source;
	PreparedStartBoxImage height;
	NativeWorldDrawState state;
	effectstate::Raster raster;
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTL4ArgumentTable> arguments=nil;
	__strong id<MTLBuffer> indices=nil;
	__strong id<MTL4ArgumentTable> packedArguments=nil;
	__strong id<MTLRenderPipelineState> packedPipeline=nil;
	__strong id<MTLComputePipelineState> invariantPipeline=nil;
	bool dispatched=false,packedReady=false;
	uint32_t vertices=0,instances=0;
};
PreparedSensor31657CircleDraw::PreparedSensor31657CircleDraw():impl(std::make_unique<Impl>()){}
PreparedSensor31657CircleDraw::~PreparedSensor31657CircleDraw()=default;
bool PreparedSensor31657CircleDraw::Empty()const{return !impl->vertices||!impl->instances;}
id<MTL4ComputeCommandEncoder> SensorInvariantFrame84::TryEncoder(id<MTL4CommandBuffer> command) {
 return [command computeCommandEncoder];
}
bool PreparedSensor31657CircleDraw::HasInvariantProducer84()const{
 return impl->packedPipeline&&impl->packedArguments&&impl->invariantPipeline&&!impl->packedReady;
}
void PreparedSensor31657CircleDraw::ProduceInvariants84(id<MTL4ComputeCommandEncoder> e){
 if(!e||!HasInvariantProducer84()||impl->dispatched||impl->instances!=uint32_t(impl->source.program.circleCount))return;
 [e setComputePipelineState:impl->invariantPipeline];[e setArgumentTable:impl->packedArguments];
 [e dispatchThreads:MTLSizeMake(impl->instances,1,1) threadsPerThreadgroup:MTLSizeMake(64,1,1)];
 impl->dispatched=true;
}
void PreparedSensor31657CircleDraw::PublishInvariants84(){
 if(!HasInvariantProducer84()||!impl->dispatched)return;
 impl->packedReady=true;
}
void PreparedSensor31657CircleDraw::Encode(id<MTL4RenderCommandEncoder> encoder)const
{
	if(Empty())return;
	Require(encoder!=nil,"Current sensor has no actual world encoder");
	// The exact original table/PSO always exists; candidate cannot read stale
	// or unwritten rows if producer acquisition/dispatch publication failed.
	const bool packed=impl->packedReady&&impl->dispatched&&impl->packedPipeline&&impl->packedArguments;
	if(impl->height.requireReadable)impl->height.requireReadable();
	effectstate::RasterState(encoder,impl->state,impl->raster);
	// Original GL lines are independent of polygon culling; these triangles
	// implement their existing diamond-exit/wide-line coverage only.
	[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
	[encoder setRenderPipelineState:(packed?impl->packedPipeline:impl->pipeline)];
	[encoder setArgumentTable:(packed?impl->packedArguments:impl->arguments) atStages:MTLRenderStageVertex|MTLRenderStageFragment];
	if (impl->indices) {
		[encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:impl->vertices indexType:MTLIndexTypeUInt16
		                   indexBuffer:impl->indices.gpuAddress indexBufferLength:impl->indices.length instanceCount:impl->instances];
		[[maybe_unused]] static const bool logged = [] {
			LOG("[NativeIndexedRoute] family=radar_sonar_circle mode=indexed");
			return true;
		}();
	} else {
		[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:impl->vertices instanceCount:impl->instances];
		[[maybe_unused]] static const bool logged = [] {
			LOG("[NativeIndexedRoute] family=radar_sonar_circle mode=direct");
			return true;
		}();
	}
}
struct Sensor31657CircleGPU::Impl {
	using Key=std::tuple<MTLPixelFormat,unsigned,bool,uint64_t,bool,bool>;
	__strong id<MTLLibrary> library=nil;
	std::map<Key,id<MTLRenderPipelineState>> pipelines;
	struct Slot {
		Key key{}; const Runtime* context=nullptr; __strong id<MTLDevice> device=nil; __strong id<MTL4Compiler> compiler=nil;
		std::shared_ptr<PackedJob88> job; bool registered=false;
	} async;
	void FencePacked(){
		if(async.job){auto j=async.job;j->phase.store(PackedPhase88::Cancelled,std::memory_order_release);
			dispatch_async(PackedQueue88(),^{j->Drop();});}
		async=Slot{};
	}
	~Impl(){FencePacked();}
	bool PollPacked(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,MTLPixelFormat color,
	                unsigned samples,bool validation,__strong id<MTLComputePipelineState>& cp,
	                __strong id<MTLRenderPipelineState>& rp){
		if(samples!=1)return false; // No runtime SampleLibrary rewrite is needed at exactly one sample.
		const auto device=lease.Device();const auto compiler=lease.Compiler();
		if(!device||!compiler)return false;
		const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		const Key key{color,lease.SampleShadingKey(samples),validation,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage,true};
		if(async.job&&(async.context!=lease.ContextIdentity()||async.device!=device||async.compiler!=compiler))FencePacked();
		if(!async.job){
			try {auto j=std::make_shared<PackedJob88>();
				async.key=key;async.context=lease.ContextIdentity();async.device=device;async.compiler=compiler;async.job=j;
				QueuePacked88(j,compiler,device,{color,samples,validation,draw.raster.alphaToCoverage,blend,mask});
			}catch(...){if(async.job)async.job->phase.store(PackedPhase88::Failed,std::memory_order_release);}
			return false;
		}
		// One optional ticket per family. Another exact render key always uses the stock PSO.
		const auto& j=async.job;
		if(async.key!=key||j->phase.load(std::memory_order_acquire)!=PackedPhase88::Ready||
		   !j->source||!j->library||!j->compute||!j->render||j->library.device!=device||
		   j->compute.device!=device||j->render.device!=device)return false;
		try{
			if(!async.registered){lease.RegisterShaderSource(j->library,j->source);async.registered=true;}
			lease.Retain(j->library);lease.Retain(j->compute);lease.Retain(j->render);
			cp=j->compute;rp=j->render;return true;
		}catch(...){j->phase.store(PackedPhase88::Failed,std::memory_order_release);return false;}
	}
	FixedTriangleIndexBuffer<triangleReuse::sensorCircle> indices;
	struct Buffer {std::weak_ptr<const NativeBufferSnapshot> source;__strong id<MTLBuffer> value=nil;};
	std::unordered_map<const NativeBufferSnapshot*,Buffer> buffers;
	id<MTLBuffer> Snapshot(RuntimeLease& lease,const NativeBufferSnapshotRef& source)
	{
		Require(bool(source),"Current sensor buffer lacks its actual immutable owner");
		auto& entry=buffers[source.get()];
		if(entry.source.lock()!=source)entry={source,UploadCircle(lease,source->bytes.data(),source->bytes.size())};
		lease.AddAllocation(entry.value);return entry.value;
	}
	bool Library(RuntimeLease& lease,double& milliseconds)
	{
		if(library){lease.Retain(library);return true;}
		const auto start=Clock::now();NSError* error=nil;
		auto descriptor=LibraryDescriptor88(false);
		Require(descriptor!=nil,"Cannot allocate original sensor source descriptor");
		auto compiled=lease.NewLibrary(descriptor,&error);
		Require(compiled!=nil,"Cannot compile current original sensor source family: "+Error(error));
		const bool hasEntries=[compiled newFunctionWithName:@"OriginalSensor31657CircleVertex"]!=nil&&
		                      [compiled newFunctionWithName:@"OriginalSensor31657CircleFragment"]!=nil;
		milliseconds+=Milliseconds(start);
		Require(hasEntries,"Current sensor source family lacks its actual native entrypoints");
		library=compiled;lease.Retain(library);return true;
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,
		MTLPixelFormat color,unsigned samples,bool validation,double& milliseconds)
	{
		if(!Library(lease,milliseconds))return nil;
		const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		const Key key{color,lease.SampleShadingKey(samples),validation,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage,false};
		if(auto it=pipelines.find(key);it!=pipelines.end()){lease.Retain(it->second);return it->second;}
		const auto start=Clock::now();NSError* error=nil;
		auto descriptor=RenderDescriptor88(library,color,samples,validation,draw.raster.alphaToCoverage,blend,mask);
		Require(descriptor!=nil,"Cannot allocate original sensor pipeline descriptor");
		auto pipeline=lease.NewRenderPipeline(descriptor,&error);milliseconds+=Milliseconds(start);
		Require(pipeline!=nil,"Cannot compile current original sensor target pipeline: "+Error(error));
		pipelines.emplace(key,pipeline);lease.Retain(pipeline);return pipeline;
	}
};
Sensor31657CircleGPU::Sensor31657CircleGPU():impl(std::make_shared<Impl>()){}
Sensor31657CircleGPU::~Sensor31657CircleGPU()=default;
void Sensor31657CircleGPU::Initialize(RuntimeLease& lease,double& milliseconds){impl->Library(lease,milliseconds);}
std::shared_ptr<const void> Sensor31657CircleGPU::CompiledFamilyLifetime()const
{
	if(!impl->library)return {};
	return impl;
}
void Sensor31657CircleGPU::ClearResources(){
 impl->buffers.clear();impl->pipelines.clear();impl->indices.Clear();
 impl->FencePacked();
}
std::unique_ptr<PreparedSensor31657CircleDraw> Sensor31657CircleGPU::Prepare(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,
	const StartBoxImageResolver& resolver,const WorldCamera& camera,uint32_t renderWidth,uint32_t renderHeight,
	uint32_t logicalWidth,uint32_t logicalHeight,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,
	unsigned samples,bool validation,double& milliseconds,SensorInvariantFrame84& frame,std::optional<NativePostprocessConsumer> consumer)
{
	ValidateNativeSensor31657CircleDraw(draw);
	Require(impl->library&&draw.consumerLifetime.get()==impl.get(),"Current sensor draw belongs to another or uncompiled original family/context");
	auto result=std::unique_ptr<PreparedSensor31657CircleDraw>(new PreparedSensor31657CircleDraw);
	if(!draw.count||!draw.instanceCount)return result;
	Require(renderWidth&&renderHeight&&logicalWidth&&logicalHeight&&samples&&[lease.Device() supportsTextureSampleCount:samples],"Current original sensor requires actual supported target dimensions/count");
	auto actualCamera=camera;
	if(draw.surface.viewport){const auto& v=*draw.surface.viewport;actualCamera.viewport={v.x,v.y,int32_t(v.width),int32_t(v.height)};}
	auto raster=effectstate::Viewport(actualCamera,renderWidth,renderHeight,logicalWidth,logicalHeight,draw.surface.scissor);
	if(!raster)return result;
	auto& out=*result->impl;out.source=draw;out.state=draw.raster;out.raster=*raster;
	if(depth==MTLPixelFormatInvalid){out.state.depthTest=false;out.state.depthWrite=false;}
	if(stencil==MTLPixelFormatInvalid)out.state.stencilTest=false;
	Require(bool(resolver),"Current original sensor lacks the shared actual map texture resolver");
	out.height=resolver(lease,draw.heightImage,consumer);const auto& original=*draw.heightImage.object;
	Require(out.height.kind==StartBoxImageKind::Color&&out.height.original==draw.heightImage.object&&out.height.texture&&out.height.sampler&&out.height.storageOwner,
		"Current sensor height resolver substituted its original image owner");
	Require(out.height.texture.pixelFormat==MTLPixelFormatR32Float&&out.height.texture.textureType==MTLTextureType2D&&
		out.height.texture.width==original.allocation.width&&out.height.texture.height==original.allocation.height&&out.height.texture.mipmapLevelCount==original.allocation.levels,
		"Current sensor height extent/storage differs from actual engine height source");
	Require(original.sampling.swizzle[0]==0x1903&&out.height.texture.swizzle.red==MTLTextureSwizzleRed,"Current sensor original height red channel differs");
	lease.AddAllocation(out.height.texture);lease.Retain(out.height.sampler);
	const auto source=ReadNativeSensor31657CircleUniforms(draw);const auto& defines=*draw.program.defines;
	CircleUniform uniform;uniform.cameraViewProjection=source.cameraViewProjection;uniform.cameraViewInverse=source.cameraViewInverse;
	uniform.cameraViewProjectionInverse=source.cameraViewProjectionInverse;uniform.timeInfo=source.timeInfo;
	uniform.viewGeometry=source.viewGeometry;uniform.mapSize=source.mapSize;uniform.rangeColor=draw.program.rangeColor;
	const auto& viewport=out.raster.viewport;
	uniform.viewport={float(viewport.originX),float(viewport.originY),float(viewport.width),float(viewport.height)};
	uniform.fragmentToLogical={float(logicalWidth)/renderWidth,float(logicalHeight),float(logicalHeight)/renderHeight,0};
	// No stencil side effects on failed samples are allowed for segment rejection.
 const auto passive=[](const auto& side){return side.fail==NativeWorldStencilOp::Keep&&side.depthFail==NativeWorldStencilOp::Keep;};
 const bool safeStencil=!out.state.stencilTest||(passive(out.state.frontStencil)&&passive(out.state.backStencil));
 uniform.distanceFade={defines.fadeStart,defines.fadeEnd,draw.program.fadeStrength,safeStencil?1.f:0.f};
	uniform.values={defines.viewWidth,defines.viewHeight,defines.stippleRate,defines.maxHeight.value_or(0)};
	uniform.parameters={draw.raster.lineWidth,draw.surface.alphaTest.reference,float(defines.circleSegments),float(samples)};
	uniform.options={uint32_t(!(source.renderCaps&1)),uint32_t(out.height.flipV),uint32_t(defines.visibilityCulling),
		uint32_t(draw.surface.alphaTest.compare)|(uint32_t(draw.surface.alphaTest.enabled)<<8)|(uint32_t(defines.maxHeight.has_value())<<9)};
	uniform.counts={draw.count,draw.first,draw.firstInstance,uint32_t(draw.program.circleCount)};
	const auto positions=ReadNativeSensor31657CircleModelPositions(draw);
	std::erase_if(impl->buffers,[](const auto& value){return value.second.source.expired();});
	std::array<id<MTLBuffer>,6> buffers{impl->Snapshot(lease,draw.vertices),impl->Snapshot(lease,draw.instances),
		UploadCircle(lease,positions.instances.data(),positions.instances.size()*16),UploadCircle(lease,&uniform,sizeof(uniform)),
		impl->Snapshot(lease,draw.circles.snapshot),UploadCircle(lease,positions.circles.data(),positions.circles.size()*16)};
	// Keep the exact 6-bind table, stock PSO and unchanged indexed draw ready
	// before trying anything optional or entering the Recording state.
	auto argumentTable=[&](unsigned slots) -> id<MTL4ArgumentTable> {
		auto descriptor=[MTL4ArgumentTableDescriptor new];if(!descriptor)return nil;
		descriptor.maxBufferBindCount=slots;
		descriptor.maxTextureBindCount=1;descriptor.maxSamplerStateBindCount=1;descriptor.initializeBindings=YES;
		NSError* error=nil;
		return [lease.Device() newArgumentTableWithDescriptor:descriptor error:&error];
	};
	const auto fillOriginalBindings=[&](id<MTL4ArgumentTable> target) {
		for(unsigned i=0;i<buffers.size();++i)[target setAddress:buffers[i].gpuAddress+(i==4?draw.circles.offset:0) atIndex:i];
		[target setTexture:out.height.texture.gpuResourceID atIndex:0];[target setSamplerState:out.height.sampler.gpuResourceID atIndex:0];
	};
	out.arguments=argumentTable(6);
	Require(out.arguments!=nil,"Cannot allocate current original sensor argument table");
	lease.Retain(out.arguments);fillOriginalBindings(out.arguments);
	out.pipeline=impl->Pipeline(lease,draw,color,samples,validation,milliseconds);out.depth=effectstate::Depth(lease,out.state,stencil);
	Require(uint64_t(draw.count)*6<=UINT32_MAX,"Current original sensor line invocation count overflow");out.vertices=draw.count*6;out.instances=draw.instanceCount;
	if (samples==1 && draw.count>=3 && draw.count<=triangleReuse::maxSensorSegments)
		out.indices=impl->indices.Prepare(lease);

	static const bool enabled=EnablesSensor84("BAR_NATIVE_WORLD_SENSOR_INVARIANTS_ASYNC")&&EnablesSensor84("BAR_SENSOR_CIRCLE_HEIGHT_SKIP")&&EnablesSensor84("BAR_SENSOR_CIRCLE_SATURATE");
	if(!(enabled&&samples==1&&draw.instanceCount>0&&
	     draw.instanceCount==uniform.counts[3]&&draw.instanceCount==positions.circles.size()&&
	     (defines.circleSegments==125||defines.circleSegments==61)))return result;
	const std::size_t bytes=std::size_t(draw.instanceCount)*Invariant84Stride;
	const std::size_t aligned=(bytes+Invariant84Alignment-1)&~(Invariant84Alignment-1);
	if(frame.packets>=Invariant84PacketCap||frame.used>RuntimeLease::SensorInvariantArenaBytes84||
	   aligned>RuntimeLease::SensorInvariantArenaBytes84-frame.used){
		return result;
	}
	for(const auto time:uniform.timeInfo)if(!std::isfinite(time)||std::abs(time)>16777216.0f)return result;
	for(size_t i=0;i<positions.circles.size();++i){
		std::array<float,4> radius{};
		std::memcpy(radius.data(),draw.circles.snapshot->bytes.data()+draw.circles.offset+32*i,16);
		const auto& pos=positions.circles[i];
		if(!(std::all_of(pos.begin(),pos.end(),[](float v){return std::isfinite(v)&&std::abs(v)<=131072.0f;})&&
		     std::isfinite(radius[0])&&radius[0]>=0.0f&&radius[0]<=16384.0f&&
		     std::isfinite(radius[1])&&std::abs(radius[1])<=16777216.0f&&
		     std::isfinite(radius[2])&&std::abs(radius[2])<=8192.0f&&
		     std::isfinite(radius[3])&&std::abs(radius[3])<=8192.0f))return result;
	}
	if(frame.allocationTried&&!frame.arena)return result;
	__strong id<MTLComputePipelineState> compute=nil;
	__strong id<MTLRenderPipelineState> render=nil;
	if(!impl->PollPacked(lease,draw,color,samples,validation,compute,render))return result;
	id<MTL4ArgumentTable> table=argumentTable(7);
	if(!table)return result;
	if(!frame.allocationTried){
		frame.allocationTried=true;
		frame.arena=lease.TrySensorInvariantArena84();
	}
	if(!frame.arena)return result;
	fillOriginalBindings(table);
	[table setAddress:frame.arena.gpuAddress+frame.used atIndex:6];
	lease.Retain(table);
	out.packedArguments=table;out.packedPipeline=render;out.invariantPipeline=compute;
	frame.used+=aligned;++frame.packets;
	return result;
}
}
