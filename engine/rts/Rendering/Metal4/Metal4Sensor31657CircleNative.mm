/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4Sensor31657CircleNative.h"
#include "NativeSensor31657CircleShaders.h"
#include "Metal4NativeEffectState.h"
#include "Metal4FixedTriangleIndexBuffer.h"
#include "System/Log/ILog.h"
#include <cstdlib>
#include <algorithm>
#include <atomic>
#include <chrono>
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
enum class Invariant84Fallback : unsigned {
 Library, RenderPSO, ComputePSO, ArgumentTable, Allocation, Encoder, Publication, FrameBudget, PSOBudget, BudgetAfterOne, Dispatch
};
constexpr const char* Invariant84Reason(Invariant84Fallback reason) {
 constexpr const char* reasons[]={"library","render-pso","compute-pso","argument-table","allocation","encoder",
                                  "publication","frame-budget","pso-budget","budget-after-one","dispatch"};
 return reasons[unsigned(reason)];
}
std::string_view Invariant84FaultMode() {
 static const std::string_view selected=[]() -> std::string_view {
  const char* value=std::getenv("BAR_NATIVE_QA_SENSOR_INVARIANTS84_FAULT");
  return value?std::string_view(value):std::string_view{};
 }();
 return selected;
}
bool Invariant84Fault(Invariant84Fallback reason) {return Invariant84FaultMode()==Invariant84Reason(reason);}
void Invariant84Stock(Invariant84Fallback reason) noexcept {
 static std::atomic<unsigned> seen{0};
 const unsigned bit=1u<<unsigned(reason);
 if(!(seen.fetch_or(bit,std::memory_order_relaxed)&bit))
  try {LOG("[SensorInvariant84] original fallback=%s",Invariant84Reason(reason));}catch(...){}
}
// Real wall duration for cold QA only. The production timing shim compiles
// Clock::now() to zero in live builds; don't use it to certify first-use.
struct Invariant84CompileReceipt {
 const char* stage;
 bool enabled,ready=false;
 std::chrono::steady_clock::time_point t0{};
 Invariant84CompileReceipt(const char* label,bool candidate) noexcept:
  stage(label),enabled(candidate&&EnablesSensor84("BAR_NATIVE_QA_SENSOR_INVARIANTS84_COLD_TIMINGS")){
  if(enabled)t0=std::chrono::steady_clock::now();
 }
 ~Invariant84CompileReceipt(){
  if(enabled)try {
   using Ms=std::chrono::duration<double,std::milli>;
   LOG("[SensorInvariant84Cold] stage=%s ready=%d wall_ms=%.3f",stage,int(ready),
       Ms(std::chrono::steady_clock::now()-t0).count());
  }catch(...){}
 }
};
constexpr std::size_t Invariant84Stride=32,Invariant84Alignment=256;
constexpr unsigned Invariant84PacketCap=16,Invariant84PSOCap=8;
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
	unsigned sectors=0;
	uint32_t vertices=0,instances=0;
};
PreparedSensor31657CircleDraw::PreparedSensor31657CircleDraw():impl(std::make_unique<Impl>()){}
PreparedSensor31657CircleDraw::~PreparedSensor31657CircleDraw()=default;
bool PreparedSensor31657CircleDraw::Empty()const{return !impl->vertices||!impl->instances;}
id<MTL4ComputeCommandEncoder> SensorInvariantFrame84::TryEncoder(id<MTL4CommandBuffer> command) {
 id<MTL4ComputeCommandEncoder> encoder=Invariant84Fault(Invariant84Fallback::Encoder)?nil:[command computeCommandEncoder];
 if(!encoder)Invariant84Stock(Invariant84Fallback::Encoder);
 return encoder;
}
bool PreparedSensor31657CircleDraw::HasInvariantProducer84()const{
 return impl->packedPipeline&&impl->packedArguments&&impl->invariantPipeline&&!impl->packedReady;
}
void PreparedSensor31657CircleDraw::ProduceInvariants84(id<MTL4ComputeCommandEncoder> e){
 if(!e||!HasInvariantProducer84()||impl->dispatched||impl->instances!=uint32_t(impl->source.program.circleCount))return;
 if(Invariant84Fault(Invariant84Fallback::Dispatch)){Invariant84Stock(Invariant84Fallback::Dispatch);return;}
 [e setComputePipelineState:impl->invariantPipeline];[e setArgumentTable:impl->packedArguments];
 [e dispatchThreads:MTLSizeMake(impl->instances,1,1) threadsPerThreadgroup:MTLSizeMake(64,1,1)];
 impl->dispatched=true;
}
void PreparedSensor31657CircleDraw::PublishInvariants84(){
 if(!HasInvariantProducer84()||!impl->dispatched)return;
 if(Invariant84Fault(Invariant84Fallback::Publication)){Invariant84Stock(Invariant84Fallback::Publication);return;}
 impl->packedReady=true;
}
void PreparedSensor31657CircleDraw::Encode(id<MTL4RenderCommandEncoder> encoder)const
{
	if(Empty())return;
	Require(encoder!=nil,"Current sensor has no actual world encoder");
	// The exact original table/PSO always exists; candidate cannot read stale
	// or unwritten rows if producer acquisition/dispatch publication failed.
	const bool packed=impl->packedReady&&impl->dispatched&&impl->packedPipeline&&impl->packedArguments;
	if(!packed&&impl->instances==100&&!Invariant84FaultMode().empty()){
		static std::atomic<unsigned> stockSeen{0};
		const unsigned sectors=impl->source.program.defines->circleSegments;
		const unsigned bit=sectors==125?1u:sectors==61?2u:0u;
		if(bit&&!(stockSeen.fetch_or(bit,std::memory_order_relaxed)&bit))try{
			LOG("[SensorInvariant84] used stock typed rows=%u sectors=%u",impl->instances,sectors);
		}catch(...){}
	}
	if(impl->height.requireReadable)impl->height.requireReadable();
	effectstate::RasterState(encoder,impl->state,impl->raster);
	// Original GL lines are independent of polygon culling; these triangles
	// implement their existing diamond-exit/wide-line coverage only.
	[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
	[encoder setRenderPipelineState:(packed?impl->packedPipeline:impl->pipeline)];
	[encoder setArgumentTable:(packed?impl->packedArguments:impl->arguments) atStages:MTLRenderStageVertex|MTLRenderStageFragment];
	if(packed){
		static std::atomic<unsigned> enabled{0};
		const unsigned bit=1u<<((impl->sectors==125?0u:2u)+(impl->instances>=100?1u:0u));
		if(!(enabled.load(std::memory_order_relaxed)&bit)&&!(enabled.fetch_or(bit,std::memory_order_relaxed)&bit))try{
			LOG("[SensorInvariant84] enabled typed rows=%u sectors=%u aa0 same packet",impl->instances,impl->sectors);
		}catch(...){}
	}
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
	__strong id<MTLLibrary> library=nil,packedLibrary=nil;
	bool packedLibraryFailed=false;
	std::map<bool,id<MTLComputePipelineState>> invariantPipelines;
	std::map<Key,id<MTLRenderPipelineState>> pipelines,packedPipelines;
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
	bool Library(RuntimeLease& lease,double& milliseconds,bool packed=false)
	{
		auto& active=packed?packedLibrary:library;
		if(active){lease.Retain(active);return true;}
		if(packed&&(packedLibraryFailed||Invariant84Fault(Invariant84Fallback::Library))){
			packedLibraryFailed=true;Invariant84Stock(Invariant84Fallback::Library);return false;
		}
		Invariant84CompileReceipt cold("library",packed);
		const auto start=Clock::now();NSError* error=nil;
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
		LOG("[SensorSaturation] enabled=%d height_skip=%d", int(saturationEnabled), int(heightSkipEnabled));
		if(packed){
			if(!saturationEnabled||!heightSkipEnabled){
				packedLibraryFailed=true;Invariant84Stock(Invariant84Fallback::Library);return false;
			}
			source+="#define RECOIL_SENSOR31657_INVARIANTS 1\n";
		}
		descriptor.source=String(source+NativeSensor31657CircleShaderSource);
		auto options=[MTLCompileOptions new];
		if(packed&&(!descriptor||!options)){
			packedLibraryFailed=true;Invariant84Stock(Invariant84Fallback::Library);return false;
		}
		options.mathMode=MTLMathModeSafe;
		options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;
		auto compiled=lease.NewLibrary(descriptor,&error);
		if(!packed)Require(compiled!=nil,"Cannot compile current original sensor source family: "+Error(error));
		const bool hasEntrypoints=compiled&&[compiled newFunctionWithName:@"OriginalSensor31657CircleVertex"]!=nil&&
			[compiled newFunctionWithName:@"OriginalSensor31657CircleFragment"]!=nil&&
			(!packed||[compiled newFunctionWithName:@"Sensor31657InvariantProducer"]!=nil);
		milliseconds+=Milliseconds(start);
		if(packed&&!hasEntrypoints){
			packedLibraryFailed=true;Invariant84Stock(Invariant84Fallback::Library);return false;
		}
		Require(hasEntrypoints,"Current sensor source family lacks its actual native entrypoints");
		active=compiled;lease.Retain(active);cold.ready=true;return true;
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,
		MTLPixelFormat color,unsigned samples,bool validation,double& milliseconds,bool packed)
	{
		if(!Library(lease,milliseconds,packed))return nil;
		const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		const Key key{color,lease.SampleShadingKey(samples),validation,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage,packed};
		auto& cache=packed?packedPipelines:pipelines;
		if(auto found=cache.find(key);found!=cache.end()){
			if(found->second)lease.Retain(found->second);
			return found->second; // optional negative result is cached as well
		}
		if(packed&&(cache.size()>=Invariant84PSOCap||Invariant84Fault(Invariant84Fallback::PSOBudget))){
			Invariant84Stock(Invariant84Fallback::PSOBudget);return nil;
		}
		if(packed&&Invariant84Fault(Invariant84Fallback::RenderPSO)){
			cache.emplace(key,nil);Invariant84Stock(Invariant84Fallback::RenderPSO);return nil;
		}
		Invariant84CompileReceipt cold("render-pso",packed);
		const auto start=Clock::now();NSError* error=nil;auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		auto options=[MTL4PipelineOptions new];
		if(packed&&(!descriptor||!vertex||!fragment||!options)){
			cache.emplace(key,nil);Invariant84Stock(Invariant84Fallback::RenderPSO);return nil;
		}
		vertex.library=fragment.library=packed?packedLibrary:library;vertex.name=@"OriginalSensor31657CircleVertex";fragment.name=samples>1?@"OriginalSensor31657CircleFragmentMSAA":@"OriginalSensor31657CircleFragment";
		descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
		descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=samples;descriptor.alphaToCoverageState=draw.raster.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
		auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=color;
		attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
		attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
		attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
		attachment.rgbBlendOperation=CircleEquation(blend.colorEquation);attachment.alphaBlendOperation=CircleEquation(blend.alphaEquation);
		attachment.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));
		options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		auto pipeline=lease.NewRenderPipeline(descriptor,&error);
		milliseconds+=Milliseconds(start);
		if(packed&&!pipeline){cache.emplace(key,nil);Invariant84Stock(Invariant84Fallback::RenderPSO);return nil;}
		Require(pipeline!=nil,"Cannot compile current original sensor target pipeline: "+Error(error));
		cache.emplace(key,pipeline);lease.Retain(pipeline);cold.ready=true;return pipeline;
	}
	id<MTLComputePipelineState> InvariantPSO(RuntimeLease& lease,bool validation,double& ms){
		if(!Library(lease,ms,true))return nil;
		if(auto h=invariantPipelines.find(validation);h!=invariantPipelines.end()){
			if(h->second)lease.Retain(h->second);
			return h->second;
		}
		if(Invariant84Fault(Invariant84Fallback::ComputePSO)){
			invariantPipelines.emplace(validation,nil);Invariant84Stock(Invariant84Fallback::ComputePSO);return nil;
		}
		Invariant84CompileReceipt cold("compute-pso",true);
		const auto start=Clock::now();
		auto function=[MTL4LibraryFunctionDescriptor new];function.library=packedLibrary;function.name=@"Sensor31657InvariantProducer";
		auto descriptor=[MTL4ComputePipelineDescriptor new];auto options=[MTL4PipelineOptions new];
		if(!descriptor||!function||!options){
			invariantPipelines.emplace(validation,nil);Invariant84Stock(Invariant84Fallback::ComputePSO);return nil;
		}
		descriptor.computeFunctionDescriptor=function;
		options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		NSError* error=nil;auto p=[lease.Compiler() newComputePipelineStateWithDescriptor:descriptor compilerTaskOptions:nil error:&error];
		ms+=Milliseconds(start);
		if(p&&p.maxTotalThreadsPerThreadgroup<64)p=nil;
		invariantPipelines.emplace(validation,p);
		if(!p){Invariant84Stock(Invariant84Fallback::ComputePSO);return nil;}
		lease.Retain(p);cold.ready=true;return p;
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
 impl->packedPipelines.clear();impl->invariantPipelines.clear();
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
	uniform.distanceFade={defines.fadeStart,defines.fadeEnd,draw.program.fadeStrength,0};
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
	out.pipeline=impl->Pipeline(lease,draw,color,samples,validation,milliseconds,false);out.depth=effectstate::Depth(lease,out.state,stencil);
	Require(uint64_t(draw.count)*6<=UINT32_MAX,"Current original sensor line invocation count overflow");out.vertices=draw.count*6;out.instances=draw.instanceCount;
	if (samples==1 && draw.count>=3 && draw.count<=triangleReuse::maxSensorSegments)
		out.indices=impl->indices.Prepare(lease);

	static const bool qa=EnablesSensor84("BAR_NATIVE_QA_SENSOR_INVARIANTS84")&&EnablesSensor84("BAR_SENSOR_CIRCLE_HEIGHT_SKIP")&&EnablesSensor84("BAR_SENSOR_CIRCLE_SATURATE");
	if(!(qa&&samples==1&&draw.instanceCount>=32&&draw.instanceCount<=4096&&
	     draw.instanceCount==uniform.counts[3]&&draw.instanceCount==positions.circles.size()&&
	     (defines.circleSegments==125||defines.circleSegments==61)))return result;
	if(frame.packets&&Invariant84Fault(Invariant84Fallback::BudgetAfterOne)){
		Invariant84Stock(Invariant84Fallback::BudgetAfterOne);return result;
	}
	const std::size_t bytes=std::size_t(draw.instanceCount)*Invariant84Stride;
	const std::size_t aligned=(bytes+Invariant84Alignment-1)&~(Invariant84Alignment-1);
	if(frame.packets>=Invariant84PacketCap||frame.used>RuntimeLease::SensorInvariantArenaBytes84||
	   aligned>RuntimeLease::SensorInvariantArenaBytes84-frame.used||Invariant84Fault(Invariant84Fallback::FrameBudget)){
		Invariant84Stock(Invariant84Fallback::FrameBudget);return result;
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
	if(frame.allocationTried&&!frame.arena){Invariant84Stock(Invariant84Fallback::Allocation);return result;}
	const auto compute=impl->InvariantPSO(lease,validation,milliseconds);
	if(!compute)return result;
	const auto render=impl->Pipeline(lease,draw,color,samples,validation,milliseconds,true);
	if(!render)return result;
	id<MTL4ArgumentTable> table=Invariant84Fault(Invariant84Fallback::ArgumentTable)?nil:argumentTable(7);
	if(!table){Invariant84Stock(Invariant84Fallback::ArgumentTable);return result;}
	if(!frame.allocationTried){
		frame.allocationTried=true;
		if(!Invariant84Fault(Invariant84Fallback::Allocation))frame.arena=lease.TrySensorInvariantArena84();
	}
	if(!frame.arena){Invariant84Stock(Invariant84Fallback::Allocation);return result;}
	fillOriginalBindings(table);
	[table setAddress:frame.arena.gpuAddress+frame.used atIndex:6];
	lease.Retain(table);
	out.packedArguments=table;out.packedPipeline=render;out.invariantPipeline=compute;out.sectors=defines.circleSegments;
	frame.used+=aligned;++frame.packets;
	return result;
}
}
