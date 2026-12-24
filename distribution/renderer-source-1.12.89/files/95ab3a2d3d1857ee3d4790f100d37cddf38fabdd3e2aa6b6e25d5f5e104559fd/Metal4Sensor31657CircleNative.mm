/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4Sensor31657CircleNative.h"
#include "NativeSensor31657CircleShaders.h"
#include "Metal4NativeEffectState.h"
#include "Metal4FixedTriangleIndexBuffer.h"
#include "System/Log/ILog.h"
#include <cstdlib>
#include <map>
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
struct PreparedSensor31657CircleDraw::Impl {
	NativeSensor31657CircleDraw source;
	PreparedStartBoxImage height;
	NativeWorldDrawState state;
	effectstate::Raster raster;
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTL4ArgumentTable> arguments=nil;
	__strong id<MTLBuffer> indices=nil;
	uint32_t vertices=0,instances=0;
};
PreparedSensor31657CircleDraw::PreparedSensor31657CircleDraw():impl(std::make_unique<Impl>()){}
PreparedSensor31657CircleDraw::~PreparedSensor31657CircleDraw()=default;
bool PreparedSensor31657CircleDraw::Empty()const{return !impl->vertices||!impl->instances;}
void PreparedSensor31657CircleDraw::Encode(id<MTL4RenderCommandEncoder> encoder)const
{
	if(Empty())return;
	Require(encoder!=nil,"Current sensor has no actual world encoder");
	if(impl->height.requireReadable)impl->height.requireReadable();
	effectstate::RasterState(encoder,impl->state,impl->raster);
	// Original GL lines are independent of polygon culling; these triangles
	// implement their existing diamond-exit/wide-line coverage only.
	[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
	[encoder setRenderPipelineState:impl->pipeline];
	[encoder setArgumentTable:impl->arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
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
	using Key=std::tuple<MTLPixelFormat,unsigned,bool,uint64_t,bool>;
	__strong id<MTLLibrary> library=nil;
	std::map<Key,id<MTLRenderPipelineState>> pipelines;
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
	void Library(RuntimeLease& lease,double& milliseconds)
	{
		if(library){lease.Retain(library);return;}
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
		descriptor.source=String(source+NativeSensor31657CircleShaderSource);
		auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;
		options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;descriptor.options=options;
		auto compiled=lease.NewLibrary(descriptor,&error);
		Require(compiled!=nil,"Cannot compile current original sensor source family: "+Error(error));
		Require([compiled newFunctionWithName:@"OriginalSensor31657CircleVertex"]!=nil&&
			[compiled newFunctionWithName:@"OriginalSensor31657CircleFragment"]!=nil,
			"Current sensor source family lacks its actual native entrypoints");
		library=compiled;lease.Retain(library);milliseconds+=Milliseconds(start);
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,
		MTLPixelFormat color,unsigned samples,bool validation,double& milliseconds)
	{
		Library(lease,milliseconds);const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		const Key key{color,lease.SampleShadingKey(samples),validation,CircleBlendBits(blend,mask),draw.raster.alphaToCoverage};
		if(auto found=pipelines.find(key);found!=pipelines.end()){lease.Retain(found->second);return found->second;}
		const auto start=Clock::now();NSError* error=nil;auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		vertex.library=fragment.library=library;vertex.name=@"OriginalSensor31657CircleVertex";fragment.name=samples>1?@"OriginalSensor31657CircleFragmentMSAA":@"OriginalSensor31657CircleFragment";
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
};
Sensor31657CircleGPU::Sensor31657CircleGPU():impl(std::make_shared<Impl>()){}
Sensor31657CircleGPU::~Sensor31657CircleGPU()=default;
void Sensor31657CircleGPU::Initialize(RuntimeLease& lease,double& milliseconds){impl->Library(lease,milliseconds);}
std::shared_ptr<const void> Sensor31657CircleGPU::CompiledFamilyLifetime()const
{
	if(!impl->library)return {};
	return impl;
}
void Sensor31657CircleGPU::ClearResources(){impl->buffers.clear();impl->pipelines.clear();impl->indices.Clear();}
std::unique_ptr<PreparedSensor31657CircleDraw> Sensor31657CircleGPU::Prepare(RuntimeLease& lease,const NativeSensor31657CircleDraw& draw,
	const StartBoxImageResolver& resolver,const WorldCamera& camera,uint32_t renderWidth,uint32_t renderHeight,
	uint32_t logicalWidth,uint32_t logicalHeight,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,
	unsigned samples,bool validation,double& milliseconds,std::optional<NativePostprocessConsumer> consumer)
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
	auto descriptor=[MTL4ArgumentTableDescriptor new];descriptor.maxBufferBindCount=6;descriptor.maxTextureBindCount=1;descriptor.maxSamplerStateBindCount=1;descriptor.initializeBindings=YES;
	NSError* error=nil;out.arguments=[lease.Device()newArgumentTableWithDescriptor:descriptor error:&error];
	Require(out.arguments!=nil,"Cannot allocate current original sensor argument table");lease.Retain(out.arguments);
	for(unsigned i=0;i<buffers.size();++i)[out.arguments setAddress:buffers[i].gpuAddress+(i==4?draw.circles.offset:0) atIndex:i];
	[out.arguments setTexture:out.height.texture.gpuResourceID atIndex:0];[out.arguments setSamplerState:out.height.sampler.gpuResourceID atIndex:0];
	out.pipeline=impl->Pipeline(lease,draw,color,samples,validation,milliseconds);out.depth=effectstate::Depth(lease,out.state,stencil);
	Require(uint64_t(draw.count)*6<=UINT32_MAX,"Current original sensor line invocation count overflow");out.vertices=draw.count*6;out.instances=draw.instanceCount;
	if (samples==1 && draw.count>=3 && draw.count<=triangleReuse::maxSensorSegments)
		out.indices=impl->indices.Prepare(lease);
	return result;
}
}
