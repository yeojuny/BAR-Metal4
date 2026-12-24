/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "NativeMicroThreeWitness.h"
#include "Metal4SensorLOSNative.h"
#include "Metal4AttackMaskPreencode81.h"
#include "NativeSensorLOSShaders.h"
#include "LOSPrepoint89.h"
#include "Metal4NativeEffectState.h"
#include "Metal4FixedTriangleIndexBuffer.h"
#include "System/Log/ILog.h"
#include <cstdlib>
#include <map>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <string>
#include <string_view>
#include <tuple>
#include <unordered_map>
namespace rendering::metal4 {
namespace {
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
struct PreparedSensorLOSDraw::Impl {
	NativeSensorLOSDraw source;
 std::shared_ptr<losprepoint89::Packet> point89;
	PreparedStartBoxImage height,mask;
	NativeWorldDrawState state;
	effectstate::Raster raster;
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTL4ArgumentTable> arguments=nil;
	__strong id<MTLBuffer> indices=nil;
	uint32_t vertices=0,instances=0;
};
PreparedSensorLOSDraw::PreparedSensorLOSDraw():impl(std::make_unique<Impl>()){}
PreparedSensorLOSDraw::~PreparedSensorLOSDraw()=default;
bool PreparedSensorLOSDraw::Empty()const{return !impl->vertices||!impl->instances;}
bool PreparedSensorLOSDraw::CanCrossAttackMask84(const NativeSensorLOSDraw& source,
 id<MTLTexture> height,std::initializer_list<id<MTLTexture>> writes)const{
 if(Empty()||writes.size()!=5||!height||!source.program.defines||source.program.defines->stencilPass)return false;
 const auto& p=*impl;auto device=(*writes.begin()).device;
 return p.source.sequence==source.sequence&&p.source.sourceDrawFrame==source.sourceDrawFrame&&p.source.program.defines==source.program.defines&&
  p.height.texture==height&&p.height.storageOwner&&p.height.requireReadable&&
  attackMaskPreencode81::ExactReadRootV3(height,device,writes)&&
  p.mask.original==source.stencilImage.object&&p.mask.storageOwner&&p.mask.requireReadable&&p.mask.texture.textureType==MTLTextureType2D&&
  attackMaskPreencode81::ExactReadRootV3(p.mask.texture,device,writes);
}
void PreparedSensorLOSDraw::Encode(id<MTL4RenderCommandEncoder> encoder)const
{
	if(Empty())return;
	Require(encoder!=nil,"Current sensor has no actual world encoder");
 auto* point=impl->point89.get();const uint64_t issueStart=point&&point->qa?losprepoint89::Ns():0;
 const bool cachedPoint=point&&point->Use();
	if(impl->height.requireReadable){impl->height.requireReadable();if(point)point->liveHeightReadable=1;}
 if(impl->mask.requireReadable){impl->mask.requireReadable();if(point)point->liveMaskReadable=1;}
	effectstate::RasterState(encoder,impl->state,impl->raster);
	// Original GL lines are independent of polygon culling; these triangles
	// implement their existing diamond-exit/wide-line coverage only.
	[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
	[encoder setRenderPipelineState:(cachedPoint?point->pipeline:impl->pipeline)];
	[encoder setArgumentTable:(cachedPoint?point->args:impl->arguments) atStages:MTLRenderStageVertex|MTLRenderStageFragment];
	if (impl->indices) {
		[encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:impl->vertices indexType:MTLIndexTypeUInt16
		                   indexBuffer:impl->indices.gpuAddress indexBufferLength:impl->indices.length instanceCount:impl->instances];
		if (impl->source.program.defines->stencilPass) {
			[[maybe_unused]] static const bool logged = [] {
				LOG("[NativeIndexedRoute] family=sensorlos_r8_fan mode=indexed");
				return true;
			}();
		} else {
			[[maybe_unused]] static const bool logged = [] {
				LOG("[NativeIndexedRoute] family=sensorlos_outline mode=indexed");
				return true;
			}();
		}
	} else {
		[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:impl->vertices instanceCount:impl->instances];
		if (impl->source.program.defines->stencilPass) {
			[[maybe_unused]] static const bool logged = [] {
				LOG("[NativeIndexedRoute] family=sensorlos_r8_fan mode=direct");
				return true;
			}();
		} else {
			[[maybe_unused]] static const bool logged = [] {
				LOG("[NativeIndexedRoute] family=sensorlos_outline mode=direct");
				return true;
			}();
		}
	}
 if(point){point->actualEncoder=losprepoint89::Ptr(encoder);++point->issued;point->liveCandidate=unsigned(cachedPoint);point->actualRefs=impl->vertices;point->actualInstances=impl->instances;point->indexed=unsigned(impl->indices!=nil);point->issueNs+=losprepoint89::Diff(issueStart);}
}
struct SensorLOSGPU::Impl {
	using Key=std::tuple<MTLPixelFormat,unsigned,bool,bool,uint64_t,bool,bool>;
	__strong id<MTLLibrary> library=nil,workLibrary=nil;
	std::map<Key,id<MTLRenderPipelineState>> pipelines;
 std::string pointBaseSource89;
 __strong id<MTLLibrary> pointLibrary89=nil;
 bool pointLibraryFailed89=false;
 std::map<Key,id<MTLRenderPipelineState>> pointPipelines89;
 std::map<bool,id<MTLComputePipelineState>> pointCompute89;
 losprepoint89::Pool pointPool89;
	FixedTriangleIndexBuffer<triangleReuse::sensorLOS> indices;
	FixedTriangleIndexBuffer<triangleReuse::sensorLOSFan> fanIndices;
	struct Buffer {std::weak_ptr<const NativeBufferSnapshot> source;__strong id<MTLBuffer> value=nil;};
	std::unordered_map<const NativeBufferSnapshot*,Buffer> buffers;
	id<MTLBuffer> Snapshot(RuntimeLease& lease,const NativeBufferSnapshotRef& source)
	{
		Require(bool(source),"Current sensor buffer lacks its actual immutable owner");
		auto& entry=buffers[source.get()];
		if(entry.source.lock()!=source)entry={source,UploadCircle(lease,source->bytes.data(),source->bytes.size())};
		lease.AddAllocation(entry.value);return entry.value;
	}
	void Library(RuntimeLease& lease,double& milliseconds,bool work=false)
	{
 auto& selected=work?workLibrary:library;
		if(selected){lease.Retain(selected);return;}
		const auto start=Clock::now();NSError* error=nil;
		auto descriptor=[MTL4LibraryDescriptor new];descriptor.name=@"Original31657 LOS R8 fan and thinned outline";
		static const bool exactInterior=[] {
			const char* value=std::getenv("BAR_NATIVE_SENSORLOS_EXACT_INTERIOR");
			return value&&std::string_view(value)=="1";
		}();
        std::string source;
        if (exactInterior) {
            source += "#define RECOIL_SENSORLOS_EXACT_INTERIOR 1\n";
            const char* value = std::getenv("BAR_NATIVE_SENSORLOS_CORRECTED_DIVISION");
            if (value && std::string_view(value) == "1")
                source += "#define RECOIL_SENSORLOS_CORRECTED_DIVISION 1\n";
            const char* reuse = std::getenv("BAR_NATIVE_SENSORLOS_SEGMENT_REUSE");
            if (reuse && std::string_view(reuse) == "1")
                source += "#define RECOIL_SENSORLOS_SEGMENT_REUSE 1\n";
        }
        const char* alphaFirst = std::getenv("BAR_NATIVE_SENSORLOS_OUTLINE_ALPHA_FIRST");
        if (alphaFirst && std::string_view(alphaFirst) == "1")
            source += "#define RECOIL_SENSORLOS_OUTLINE_ALPHA_FIRST 1\n";
        if(work)source+="#define SENSORLOS_INSTANCE_WORK 1\n";
        source += NativeSensorLOSShaderSource;
        descriptor.source = String(source);
		auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;
		options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;
		auto compiled=lease.NewLibrary(descriptor,&error);
		Require(compiled!=nil,"Cannot compile current original sensor source family: "+Error(error));
		Require([compiled newFunctionWithName:@"OriginalSensorLOSVertex"]!=nil&&
			[compiled newFunctionWithName:@"OriginalSensorLOSFragment"]!=nil&&[compiled newFunctionWithName:@"OriginalSensorLOSFanVertex"]!=nil&&[compiled newFunctionWithName:@"OriginalSensorLOSFanFragment"]!=nil,
			"Current sensor source family lacks its actual native entrypoints");
		selected=compiled;lease.Retain(selected);milliseconds+=Milliseconds(start);
  // Freeze the actual original generated outline library text. No change
  // to its source or options; never infer active macro choices from defaults.
  if(!work&&losprepoint89::Enabled())try{pointBaseSource89=source;}catch(...){pointBaseSource89.clear();}
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const NativeSensorLOSDraw& draw,
		MTLPixelFormat color,unsigned samples,bool validation,double& milliseconds,bool work=false)
	{
		Library(lease,milliseconds,work);const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		const Key key{color,lease.SampleShadingKey(samples),validation,draw.program.defines->stencilPass,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage,work};
		if(auto found=pipelines.find(key);found!=pipelines.end()){lease.Retain(found->second);return found->second;}
		const auto start=Clock::now();NSError* error=nil;auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		vertex.library=fragment.library=work?workLibrary:library;vertex.name=draw.program.defines->stencilPass?@"OriginalSensorLOSFanVertex":@"OriginalSensorLOSVertex";fragment.name=draw.program.defines->stencilPass?@"OriginalSensorLOSFanFragment":samples>1?@"OriginalSensorLOSFragmentMSAA":@"OriginalSensorLOSFragment";
		descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
		descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=samples;descriptor.alphaToCoverageState=draw.raster.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
		auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=color;
		attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
		attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
		attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
		attachment.rgbBlendOperation=CircleEquation(blend.colorEquation);attachment.alphaBlendOperation=CircleEquation(blend.alphaEquation);
		attachment.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));
		auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		auto pipeline=lease.NewRenderPipeline(descriptor,&error);
		Require(pipeline!=nil,"Cannot compile current original sensor target pipeline: "+Error(error));
		pipelines.emplace(key,pipeline);lease.Retain(pipeline);milliseconds+=Milliseconds(start);return pipeline;
	}
 // Transform an independent copy of the actual original compiled outline
 // shader. The original helper, fragment, coverage, index and math mode are
 // untouched; only two endpoint producer calls are replaced by exact rows.
 static bool ReplaceOnce89(std::string& text,const std::string& old,const std::string& value){
  const size_t at=text.find(old);if(at==std::string::npos||text.find(old,at+old.size())!=std::string::npos)return false;
  text.replace(at,old.size(),value);return true;
 }
 id<MTLLibrary> PointLibrary(RuntimeLease& lease,double& milliseconds){
  if(pointLibrary89){if(pointLibrary89.device!=lease.Device())return nil;lease.Retain(pointLibrary89);return pointLibrary89;}
  if(pointLibraryFailed89||pointBaseSource89.empty())return nil;
  pointLibraryFailed89=true; // any optional compiler/ABI failure stays stock
  const auto start=Clock::now();std::string source=pointBaseSource89;
  const std::string anchor="vertex SensorLOSVarying OriginalSensorLOSVertex(";
  const std::string prefix=R"POINT(
struct SensorLOSPointRecord89 {float4 clip;float4 dataHalf;};
static_assert(sizeof(SensorLOSPointRecord89)==32,"Exact LOS prepoint GPU stride");
kernel void SensorLOSPrepointProducer89(
 const device float4* vertices [[buffer(0)]],const device SensorLOSInstance* instances [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant SensorLOSUniform& u [[buffer(3)]],
 device SensorLOSPointRecord89* points [[buffer(5)]],
 texture2d<float> height [[texture(0)]],sampler heightSampler [[sampler(0)]],
 uint2 gid [[thread_position_in_grid]]) {
 if(gid.x>=u.counts.x)return;
 const auto value=SensorLOSOriginalVertex(vertices[u.counts.y+gid.x],instances[u.counts.z+gid.y],positions[gid.y],u,height,heightSampler);
 points[gid.y*u.counts.x+gid.x]={value.clip,float4(value.data.yzw,value.halfWidth)};
}
)POINT";
  const std::string signature="const device float4* colors [[buffer(4)]],texture2d<float> height [[texture(0)]],sampler heightSampler [[sampler(0)]])";
  const std::string endpoints=R"POINT(	const auto instance=instances[u.counts.z+instanceIndex];const auto pos=positions[instanceIndex];
	const auto va=SensorLOSOriginalVertex(vertices[u.counts.y+segment],instance,pos,u,height,heightSampler
#ifdef SENSORLOS_INSTANCE_WORK
 ,false
#endif
 );
	const auto vb=SensorLOSOriginalVertex(vertices[u.counts.y+(segment+1)%u.counts.x],instance,pos,u,height,heightSampler
#ifdef SENSORLOS_INSTANCE_WORK
 ,false
#endif
 );)POINT";
  const std::string cached=R"POINT(	const auto pa=pointTable[instanceIndex*u.counts.x+segment];
	const auto pb=pointTable[instanceIndex*u.counts.x+(segment+1)%u.counts.x];
	const SensorLOSValue va={pa.clip,float4(0.0f,pa.dataHalf.xyz),pa.dataHalf.w};
	const SensorLOSValue vb={pb.clip,float4(0.0f,pb.dataHalf.xyz),pb.dataHalf.w};)POINT";
  if(!ReplaceOnce89(source,anchor,prefix+anchor)||
   !ReplaceOnce89(source,signature,"const device float4* colors [[buffer(4)]],const device SensorLOSPointRecord89* pointTable [[buffer(5)]],texture2d<float> height [[texture(0)]],sampler heightSampler [[sampler(0)]])")||
   !ReplaceOnce89(source,endpoints,cached))return nil;
  auto descriptor=[MTL4LibraryDescriptor new];auto options=[MTLCompileOptions new];if(!descriptor||!options)return nil;
  descriptor.name=@"Original31657 LOS exact outline point producer";descriptor.source=String(source);
  options.mathMode=MTLMathModeSafe;options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;
  NSError* error=nil;auto lib=lease.NewLibrary(descriptor,&error);milliseconds+=Milliseconds(start);
  if(!lib||![lib newFunctionWithName:@"SensorLOSPrepointProducer89"]||![lib newFunctionWithName:@"OriginalSensorLOSVertex"]||![lib newFunctionWithName:@"OriginalSensorLOSFragment"]){
   try{LOG("[LOSPrepoint89] optional candidate library unavailable: %s",Error(error).c_str());}catch(...){}return nil;}
  pointLibrary89=lib;pointLibraryFailed89=false;lease.Retain(lib);return lib;
 }
 id<MTLRenderPipelineState> PointPipeline(RuntimeLease& lease,id<MTLLibrary> lib,const NativeSensorLOSDraw& draw,MTLPixelFormat color,unsigned samples,bool validation,double& milliseconds){
  if(!lib||samples!=1||draw.program.defines->stencilPass)return nil;
  const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
  const Key key{color,lease.SampleShadingKey(samples),validation,false,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage,false};
  if(auto found=pointPipelines89.find(key);found!=pointPipelines89.end()){if(found->second)lease.Retain(found->second);return found->second;}
  // This is the byte-for-byte original descriptor policy with separate
  // optional library/cache and no fan or MSAA admission.
  const auto start=Clock::now();NSError* error=nil;auto descriptor=[MTL4RenderPipelineDescriptor new];
  auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];auto options=[MTL4PipelineOptions new];
  if(!descriptor||!vertex||!fragment||!options)return nil;
  vertex.library=fragment.library=lib;vertex.name=@"OriginalSensorLOSVertex";fragment.name=@"OriginalSensorLOSFragment";
  descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
  descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=samples;descriptor.alphaToCoverageState=draw.raster.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
  auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=color;
  attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
  attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
  attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
  attachment.rgbBlendOperation=CircleEquation(blend.colorEquation);attachment.alphaBlendOperation=CircleEquation(blend.alphaEquation);
  attachment.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));
  options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
  auto pipeline=lease.NewRenderPipeline(descriptor,&error);milliseconds+=Milliseconds(start);pointPipelines89.emplace(key,pipeline);
  if(!pipeline){try{LOG("[LOSPrepoint89] optional candidate render PSO unavailable: %s",Error(error).c_str());}catch(...){}return nil;}
  lease.Retain(pipeline);return pipeline;
 }
 id<MTLComputePipelineState> PointCompute(RuntimeLease& lease,id<MTLLibrary> lib,bool validation,double& milliseconds){
  if(!lib)return nil;
  if(auto found=pointCompute89.find(validation);found!=pointCompute89.end()){if(found->second)lease.Retain(found->second);return found->second;}
  const auto start=Clock::now();NSError* error=nil;
  auto function=[MTL4LibraryFunctionDescriptor new];auto descriptor=[MTL4ComputePipelineDescriptor new];auto options=[MTL4PipelineOptions new];
  if(!function||!descriptor||!options)return nil;function.library=lib;function.name=@"SensorLOSPrepointProducer89";
  descriptor.computeFunctionDescriptor=function;options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
  auto compute=[lease.Compiler() newComputePipelineStateWithDescriptor:descriptor compilerTaskOptions:nil error:&error];
  milliseconds+=Milliseconds(start);if(compute&&compute.maxTotalThreadsPerThreadgroup<32)compute=nil;pointCompute89.emplace(validation,compute);
  if(!compute){try{LOG("[LOSPrepoint89] optional candidate compute PSO unavailable: %s",Error(error).c_str());}catch(...){}return nil;}
  lease.Retain(compute);return compute;
 }

};
SensorLOSGPU::SensorLOSGPU():impl(std::make_shared<Impl>()){}
SensorLOSGPU::~SensorLOSGPU(){SetNativeSensorLOSConsumerLifetime({});}
void SensorLOSGPU::Initialize(RuntimeLease& lease,double& milliseconds){impl->Library(lease,milliseconds);SetNativeSensorLOSConsumerLifetime(impl);}
std::shared_ptr<const void> SensorLOSGPU::CompiledFamilyLifetime()const
{
	if(!impl->library)return {};
	return impl;
}
void SensorLOSGPU::ClearResources(){impl->buffers.clear();impl->pipelines.clear();impl->indices.Clear();impl->fanIndices.Clear();impl->pointPipelines89.clear();impl->pointCompute89.clear();impl->pointPool89.Clear();}
std::unique_ptr<PreparedSensorLOSDraw> SensorLOSGPU::Prepare(RuntimeLease& lease,const NativeSensorLOSDraw& draw,
	const StartBoxImageResolver& resolver,const WorldCamera& camera,uint32_t renderWidth,uint32_t renderHeight,
	uint32_t logicalWidth,uint32_t logicalHeight,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,
	unsigned samples,bool validation,double& milliseconds,std::optional<NativePostprocessConsumer> consumer)
{
	ValidateNativeSensorLOSDraw(draw);
	Require(impl->library&&draw.consumerLifetime.get()==impl.get(),"Current sensor draw belongs to another or uncompiled original family/context");
	auto result=std::unique_ptr<PreparedSensorLOSDraw>(new PreparedSensorLOSDraw);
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
 if(draw.program.defines->stencilPass){
  Require(color==MTLPixelFormatR8Unorm&&depth==MTLPixelFormatInvalid&&stencil==MTLPixelFormatInvalid,"LOS fan requires original color-only R8 target");
  Require(renderWidth==uint32_t(draw.program.defines->viewWidth/4)&&renderHeight==uint32_t(draw.program.defines->viewHeight/4),"LOS fan requires actual quarter-resolution target");
 }else{
  out.mask=resolver(lease,draw.stencilImage,consumer);const auto& s=draw.stencilImage.object->sampling;
  Require(out.mask.original==draw.stencilImage.object&&out.mask.texture&&out.mask.sampler&&out.mask.storageOwner&&out.mask.requireReadable&&out.mask.texture.pixelFormat==MTLPixelFormatR8Unorm,"LOS mask resolver lost actual generated R8 owner");
  Require(out.mask.texture.width==uint32_t(draw.program.defines->viewWidth/4)&&out.mask.texture.height==uint32_t(draw.program.defines->viewHeight/4)&&s.minFilter==0x2600&&s.magFilter==0x2601&&s.wrapS==0x812f&&s.wrapT==0x812f&&s.swizzle[0]==0x1903,"LOS mask dimensions/original nearest-linear sampling differ");
  lease.AddAllocation(out.mask.texture);lease.Retain(out.mask.sampler);
 }

	const auto source=ReadNativeSensorLOSUniforms(draw);const auto& defines=*draw.program.defines;
	CircleUniform uniform;uniform.cameraViewProjection=source.cameraViewProjection;uniform.cameraViewInverse=source.cameraViewInverse;
	uniform.cameraViewProjectionInverse=source.cameraViewProjectionInverse;uniform.timeInfo=source.timeInfo;
	uniform.viewGeometry=source.viewGeometry;uniform.mapSize=source.mapSize;uniform.rangeColor=draw.program.rangeColor;
	const auto& viewport=out.raster.viewport;
	uniform.viewport={float(viewport.originX),float(viewport.originY),float(viewport.width),float(viewport.height)};
	uniform.fragmentToLogical={float(logicalWidth)/renderWidth,float(logicalHeight),float(logicalHeight)/renderHeight,0};
	uniform.distanceFade={defines.fadeStart,defines.fadeEnd,draw.program.fadeStrength,0};
	uniform.values={defines.viewWidth,defines.viewHeight,draw.program.teamColorMix,draw.program.lineWidthPx};
	uniform.parameters={draw.raster.lineWidth,draw.surface.alphaTest.reference,float(out.mask.flipV),0};
	uniform.options={uint32_t(!(source.renderCaps&1)),uint32_t(out.height.flipV),uint32_t(defines.stencilPass),
		uint32_t(draw.surface.alphaTest.compare)|(uint32_t(draw.surface.alphaTest.enabled)<<8)};
	// The shared outline VS only tightens the proven single-sample coverage path.
	uniform.counts={draw.count,draw.first,draw.firstInstance,samples};
	const auto positions=ReadNativeSensorLOSInstances(draw);

 const bool eligible = defines.stencilPass && samples == 1 && draw.firstInstance == 0 &&
     !draw.surface.alphaTest.enabled;
 const bool specialized = eligible;
 static const bool enabled = [] {
  const char* value = std::getenv("BAR_NATIVE_SENSORLOS_FAN_SPECIALIZED");
  return value && std::strcmp(value, "1") == 0;
 }();
 const bool active = eligible && enabled;
 if(active) {
  static std::atomic<bool> reported{false};
  if(!reported.exchange(true))
   LOG("[SensorLOSFanSpecialized] active instances=%u", draw.instanceCount);
 }
std::erase_if(impl->buffers,[](const auto& value){return value.second.source.expired();});
    static const bool omitFanColor=microthree::Enabled("BAR_NATIVE_SENSORLOS_FAN_SKIP_UNUSED_COLOR");
    const bool omitColor=omitFanColor&&defines.stencilPass;
    const unsigned bufferCount=omitColor?4u:5u;
	 std::array<id<MTLBuffer>,5> buffers{impl->Snapshot(lease,draw.vertices),impl->Snapshot(lease,draw.instances),
		UploadCircle(lease,positions.positions.data(),positions.positions.size()*16),UploadCircle(lease,&uniform,sizeof(uniform)),
		omitColor?nil:UploadCircle(lease,positions.colors.data(),positions.colors.size()*16)};
	auto descriptor=[MTL4ArgumentTableDescriptor new];descriptor.maxBufferBindCount=5;descriptor.maxTextureBindCount=2;descriptor.maxSamplerStateBindCount=2;descriptor.initializeBindings=YES;
	NSError* error=nil;out.arguments=[lease.Device()newArgumentTableWithDescriptor:descriptor error:&error];
	Require(out.arguments!=nil,"Cannot allocate current original sensor argument table");lease.Retain(out.arguments);
    for(unsigned i=0;i<bufferCount;++i)[out.arguments setAddress:buffers[i].gpuAddress atIndex:i];
    if(microthree::Witness()){
        static microthree::Meter fan{"sensor","fan"},outline{"sensor","outline"};
        auto& meter=defines.stencilPass?fan:outline;
        const size_t logicalBytes=positions.colors.size()*16;
        if(meter.Record(!omitColor,omitColor?0u:logicalBytes,bufferCount)){
            const auto input=microthree::Hash(positions.colors.data(),logicalBytes,
                microthree::Hash(positions.positions.data(),positions.positions.size()*16));
            std::fprintf(stderr,"[NativeMicroThree] event=sample lane=sensor route=%s on=%u source_draw=%llu sequence=%llu count=%u instances=%u input=%016llx logical_color_bytes=%zu calls=%u bytes=%zu bindings=%u\n",
                meter.route,unsigned(omitFanColor),static_cast<unsigned long long>(draw.sourceDrawFrame),
                static_cast<unsigned long long>(draw.sequence),draw.count,draw.instanceCount,
                static_cast<unsigned long long>(input),logicalBytes,unsigned(!omitColor),omitColor?0u:logicalBytes,bufferCount);
        }
    }
	[out.arguments setTexture:out.height.texture.gpuResourceID atIndex:0];[out.arguments setSamplerState:out.height.sampler.gpuResourceID atIndex:0];
	if(out.mask.texture){[out.arguments setTexture:out.mask.texture.gpuResourceID atIndex:1];[out.arguments setSamplerState:out.mask.sampler.gpuResourceID atIndex:1];}
 out.pipeline=impl->Pipeline(lease,draw,color,samples,validation,milliseconds,active&&specialized);out.depth=effectstate::Depth(lease,out.state,stencil);
	Require(uint64_t(draw.count)*6<=UINT32_MAX,"Current original sensor line invocation count overflow");out.vertices=defines.stencilPass?(draw.count-2)*3:draw.count*6;out.instances=draw.instanceCount;
	if (samples==1 && draw.count>=3 && draw.count<=triangleReuse::maxSensorSegments)
		out.indices=defines.stencilPass ? impl->fanIndices.Prepare(lease) : impl->indices.Prepare(lease);
 if(auto* plan=losprepoint89::current;plan&&(plan->enabled||plan->qa)){
  const uint64_t start=plan->qa?losprepoint89::Ns():0;
  std::shared_ptr<losprepoint89::Packet> p;
  try{
   p=std::make_shared<losprepoint89::Packet>();p->qa=plan->qa;p->enabled=unsigned(plan->enabled);p->draw=draw.sourceDrawFrame;p->sequence=draw.sequence;p->submit=lease.SourceSubmission();p->source=losprepoint89::Ptr(&draw);
   p->points=draw.count;p->instances=draw.instanceCount;p->first=draw.first;p->firstInstance=draw.firstInstance;p->samples=samples;p->sourceStencil=unsigned(defines.stencilPass);
   p->stockPSO=losprepoint89::Ptr(out.pipeline);p->stockArgs=losprepoint89::Ptr(out.arguments);
   p->heightObject=losprepoint89::Ptr(out.height.original.get());p->height=losprepoint89::Ptr(out.height.texture);p->heightID=out.height.texture?out.height.texture.gpuResourceID._impl:0;
   p->heightSampler=losprepoint89::Ptr(out.height.sampler);p->heightSamplerID=out.height.sampler?out.height.sampler.gpuResourceID._impl:0;
   p->maskObject=losprepoint89::Ptr(out.mask.original.get());p->mask=losprepoint89::Ptr(out.mask.texture);p->maskID=out.mask.texture?out.mask.texture.gpuResourceID._impl:0;
   p->maskSampler=losprepoint89::Ptr(out.mask.sampler);p->maskSamplerID=out.mask.sampler?out.mask.sampler.gpuResourceID._impl:0;
   p->index=losprepoint89::Ptr(out.indices);p->indexAddress=out.indices?out.indices.gpuAddress:0;p->indexLength=out.indices?out.indices.length:0;
   p->rasterDepth=unsigned(draw.raster.depthTest);p->rasterStencil=unsigned(draw.raster.stencilTest);p->rasterWrite=unsigned(draw.raster.depthWrite);
   for(unsigned i=0;i<buffers.size();++i){p->input[i]=losprepoint89::Ptr(buffers[i]);p->address[i]=buffers[i]?buffers[i].gpuAddress:0;p->length[i]=buffers[i]?buffers[i].length:0;
    if(plan->qa&&buffers[i]&&buffers[i].storageMode==MTLStorageModeShared&&buffers[i].contents)p->inputHash[i]=microthree::Hash(buffers[i].contents,buffers[i].length);}
   const auto candidate=[&]{
    using namespace losprepoint89;
    if(defines.stencilPass||draw.first||draw.firstInstance||samples!=1||!out.indices||!out.mask.texture||!out.mask.sampler||!out.mask.requireReadable){p->reason=Shape;return;}
    if(!plan->Exact(lease,draw,out.height.storageOwner,out.height.texture)||out.height.original!=draw.heightImage.object||
      !out.height.requireReadable||!out.height.sampler||out.height.texture.pixelFormat!=MTLPixelFormatR32Float||out.height.texture.storageMode!=MTLStorageModeShared){p->reason=Height;return;}
    if(!draw.count||!draw.instanceCount||uint64_t(draw.count)*draw.instanceCount>UINT32_MAX||
      uint64_t(draw.count)*draw.instanceCount>std::numeric_limits<uint64_t>::max()/Stride){p->reason=Buffer;return;}
    for(auto b:buffers)if(!b||b.device!=lease.Device()||!b.gpuAddress){p->reason=Source;return;}
    p->eligible=1;p->bytes=uint64_t(draw.count)*draw.instanceCount*Stride;
    if(!plan->enabled){p->reason=Stock;return;}
    // Pure completed immutable map receipt only; original live callbacks
    // are not moved or suppressed. The R8 generated mask is NOT read here.
    out.height.requireReadable();p->earlyReadable=1;
    auto library=impl->PointLibrary(lease,milliseconds);if(!library){p->reason=Library;return;}
    p->pipeline=impl->PointPipeline(lease,library,draw,color,samples,validation,milliseconds);p->compute=impl->PointCompute(lease,library,validation,milliseconds);
    if(!p->pipeline||!p->compute){p->reason=Pipeline;return;}
    bool reused=false,previousDispatched=false;uint64_t previous=0;p->token=impl->pointPool89.Acquire(lease,p->bytes,reused,previous,previousDispatched,p->memory);
    if(!p->token){p->reason=p->memory.pressure?Pressure:Buffer;return;}p->reused=unsigned(reused);p->previous=previous;p->previousDispatched=unsigned(previousDispatched);p->generation=p->token->generation;
    auto b=p->token->buffer;p->output=Ptr(b);p->outputID=0; /* MTLBuffer exposes GPU address, no gpuResourceID in current SDK */ p->outputAddress=b.gpuAddress;p->capacity=p->token->capacity;p->allocated=b.allocatedSize;
    // Same retired token has sole current owner authority: the argument
    // table is coupled to that exact physical buffer. All 6/2/2 slots are
    // written every time; never mutate a table after current publication.
    if(!p->token->arguments){
     auto descriptor=[MTL4ArgumentTableDescriptor new];if(!descriptor){p->reason=Arguments;return;}
     descriptor.maxBufferBindCount=6;descriptor.maxTextureBindCount=2;descriptor.maxSamplerStateBindCount=2;descriptor.initializeBindings=YES;
     NSError* error=nil;p->token->arguments=[lease.Device()newArgumentTableWithDescriptor:descriptor error:&error];
    }else p->argsReused=1;
    p->args=p->token->arguments;if(!p->args||p->args.device!=lease.Device()){p->reason=Arguments;return;}
    lease.Retain(p->args);for(unsigned i=0;i<buffers.size();++i)[p->args setAddress:buffers[i].gpuAddress atIndex:i];
    [p->args setAddress:b.gpuAddress atIndex:5];[p->args setTexture:out.height.texture.gpuResourceID atIndex:0];[p->args setSamplerState:out.height.sampler.gpuResourceID atIndex:0];
    [p->args setTexture:out.mask.texture.gpuResourceID atIndex:1];[p->args setSamplerState:out.mask.sampler.gpuResourceID atIndex:1];
    p->newPSO=Ptr(p->pipeline);p->newArgs=Ptr(p->args);p->computePSO=Ptr(p->compute);p->reason=Ready;
   };
   candidate();
  }catch(...){if(p)p->reason=losprepoint89::Exception;}
  if(p&&plan->Add(p)){out.point89=p;p->prepNs=losprepoint89::Diff(start);}
 }
	return result;
}
}
