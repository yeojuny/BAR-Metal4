#include "UILease91.h"
#include "UIJoin91.h"
#include "UIShapes91.h"
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4Placement.h"
#include "NativePlacementShaders.h"
#include "Rendering/Metal4/Metal4NativeEffectState.h"
#include <map>
#include "Rendering/Backend/NativeExactWorldLine.h"
#include "NativeExactWorldLineShaders.h"
#include "NativePlacementGridShaders.h"
#include "Metal4SharedUploadPool.h"
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
@interface M4PlacementLineLifetime125 : NSObject {
@public
 std::shared_ptr<rendering::metal4::ScreenUploadStorage> storage;
}
@end
@implementation M4PlacementLineLifetime125
@end
namespace rendering::metal4 {
namespace {
#include "Metal4PlacementLines125.inc"
#include "Metal4PlacementGrid128.inc"
struct Uniform {std::array<float,4> mouse,camera,alphaTest;};
static_assert(sizeof(Uniform)==48); // Three float4 fields, paired with PlacementGridUniform.
id<MTLBuffer> Buffer(RuntimeLease& lease,const void* bytes,size_t count){Require(count&&count<=lease.Device().maxBufferLength,"Original Building Grid GPU extent invalid");auto b=[lease.Device()newBufferWithBytes:bytes length:count options:MTLResourceStorageModeShared];Require(b!=nil,"Cannot allocate original Building Grid geometry");lease.AddAllocation(b);return b;}
MTLBlendOperation Equation(ScreenBlendEquation e){switch(e){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}throw std::runtime_error("Unknown original Building Grid blend equation");}
}
struct PreparedPlacementGrid::Impl {
	struct Draw {uint64_t sequence;__strong id<MTLRenderPipelineState> pipeline;__strong id<MTLDepthStencilState> depth;__strong id<MTL4ArgumentTable> arguments;__strong id<MTLBuffer> indices;NSUInteger count;NativeWorldDrawState world;effectstate::Raster raster;std::shared_ptr<PlacementLineJob125> line;std::shared_ptr<PlacementGridJob128> grid;__strong id<MTLRenderPipelineState> line91=nil;};
	std::vector<Draw> draws;
};
PreparedPlacementGrid::PreparedPlacementGrid():impl(std::make_unique<Impl>()){}
PreparedPlacementGrid::~PreparedPlacementGrid()=default;
size_t PreparedPlacementGrid::DrawCount()const{return impl->draws.size();}
uint64_t PreparedPlacementGrid::SequenceAt(size_t i)const{return impl->draws.at(i).sequence;}
void PreparedPlacementGrid::DidComplete()const{for(const auto& d:impl->draws)if(d.grid)d.grid->DidComplete();}
void PreparedPlacementGrid::EncodeDependencies(id<MTL4CommandBuffer> command)const {
 id<MTL4ComputeCommandEncoder> encoder=nil;
 for(const auto& d:impl->draws)if(d.line){auto& job=*d.line;Require(!job.encoded,"Placement line producer repeated");if(!encoder){encoder=[command computeCommandEncoder];Require(encoder,"Cannot encode placement line producer");}[encoder setComputePipelineState:job.pipeline];[encoder setArgumentTable:job.arguments];[encoder dispatchThreads:MTLSizeMake(job.quads,1,1) threadsPerThreadgroup:MTLSizeMake(64,1,1)];job.encoded=true;}
 if(encoder){[encoder barrierAfterStages:MTLStageDispatch beforeQueueStages:MTLStageVertex visibilityOptions:MTL4VisibilityOptionDevice];[encoder endEncoding];}
}
void PreparedPlacementGrid::EncodeDraw(size_t i,id<MTL4RenderCommandEncoder> encoder)const{
	const auto& d=impl->draws.at(i);Require(!d.line||d.line->encoded,"Placement line draw precedes producer");if(!d.grid)[encoder setRenderPipelineState:d.pipeline];[encoder setDepthStencilState:d.depth];effectstate::RasterState(encoder,d.world,d.raster);[encoder setCullMode:MTLCullModeNone];if(d.grid){Require(!d.grid->encoded,"Building Grid draw repeated");uiJoin91::Encode<uiJoin91::Shape::Grid>(encoder,d.pipeline,d.line91,d.grid->vertexArguments,d.arguments,d.grid->segments);d.grid->encoded=true;return;}[encoder setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];[encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:d.count indexType:MTLIndexTypeUInt32 indexBuffer:d.indices.gpuAddress indexBufferLength:d.indices.length];
}
struct PlacementGPU::Impl {
 PlacementLines125 lines;PlacementGrid128 grids;__strong id<MTLLibrary> direct91=nil;bool failed91=false;
	__strong id<MTLLibrary> library=nil;MTLPixelFormat format=MTLPixelFormatInvalid;bool validation=false;std::map<uint64_t,id<MTLRenderPipelineState>> pipelines;
	id<MTLRenderPipelineState> Direct(RuntimeLease& lease,const ScreenBlendState& blend,const std::array<bool,4>& mask,double& ms,unsigned samples,bool coverage){
  if(failed91)return nil;
  if(!direct91){
   const auto start=Clock::now();NSError* error=nil;
   auto opts=[MTLCompileOptions new];opts.mathMode=MTLMathModeSafe;
   direct91=lease.NewLibraryWithSource(String(std::string(NativePlacementShaderSource)+PlacementGridShader128+UIAxes91+UIGrid91),opts,&error);
   ms+=Milliseconds(start);if(!direct91){failed91=true;return nil;}
  }
  return Pipeline(lease,blend,mask,ms,samples,coverage,true,true);
 }
 id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const ScreenBlendState& blend,const std::array<bool,4>& mask,double& ms,unsigned samples,bool coverage,bool grid=false,bool direct=false){
		uint64_t key=(uint64_t(direct)<<41)|(uint64_t(grid)<<40)|(uint64_t(samples)<<32)|(uint64_t(lease.SampleShadingEnabled(samples))<<39)|(uint64_t(coverage)<<38)|uint64_t(blend.enabled)|uint64_t(blend.sourceColor)<<1|uint64_t(blend.destinationColor)<<5|uint64_t(blend.sourceAlpha)<<9|uint64_t(blend.destinationAlpha)<<13|uint64_t(mask[0])<<17|uint64_t(mask[1])<<18|uint64_t(mask[2])<<19|uint64_t(mask[3])<<20|uint64_t(blend.colorEquation)<<21|uint64_t(blend.alphaEquation)<<24;
		if(auto p=pipelines.find(key);p!=pipelines.end())return p->second;auto start=Clock::now();auto d=[MTL4RenderPipelineDescriptor new];d.rasterSampleCount=samples;d.alphaToCoverageState=coverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;auto v=[MTL4LibraryFunctionDescriptor new];v.library=direct?direct91:grid?grids.library:library;v.name=direct?@"UIGrid91Vertex":grid?(samples>1?@"GridSourceVertexMSAA":@"GridSourceVertex"):@"PlacementGridVertex";auto f=[MTL4LibraryFunctionDescriptor new];f.library=grid&&samples==1?grids.library:library;f.name=grid&&samples==1?@"GridSourceFragment":@"PlacementGridFragment";d.vertexFunctionDescriptor=v;d.fragmentFunctionDescriptor=f;d.inputPrimitiveTopology=direct?MTLPrimitiveTopologyClassLine:MTLPrimitiveTopologyClassTriangle;
		auto a=d.colorAttachments[0];a.pixelFormat=format;a.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;a.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);a.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);a.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);a.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);a.rgbBlendOperation=Equation(blend.colorEquation);a.alphaBlendOperation=Equation(blend.alphaEquation);a.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);d.options=options;
		NSError* error=nil;auto p=lease.NewRenderPipeline(d,&error);if(direct&&!p){pipelines.emplace(key,nil);return nil;}Require(p!=nil,"Cannot compile original Building Grid pipeline: "+Error(error));pipelines.emplace(key,p);ms+=Milliseconds(start);return p;
	}
};
PlacementGPU::PlacementGPU():impl(std::make_unique<Impl>()){}
PlacementGPU::~PlacementGPU(){if(impl->library!=nil)SetNativePlacementGridAvailable(false);}
void PlacementGPU::Initialize(RuntimeLease& lease,MTLPixelFormat format,bool validation,double& ms,unsigned samples){
	if(impl->library!=nil&&impl->format==format&&impl->validation==validation)return;SetNativePlacementGridAvailable(false);auto start=Clock::now();auto d=[MTL4LibraryDescriptor new];d.source=String(NativePlacementShaderSource);d.name=@"Original source-paired Building Grid";auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;d.options=options;NSError* error=nil;impl->library=lease.NewLibrary(d,&error);Require(impl->library!=nil,"Cannot compile original Building Grid Metal library: "+Error(error));impl->format=format;impl->validation=validation;impl->pipelines.clear();impl->direct91=nil;impl->failed91=false;ms+=Milliseconds(start);impl->Pipeline(lease,ScreenBlendState{},{true,true,true,true},ms,samples,false);SetNativePlacementGridAvailable(true);
}
std::unique_ptr<PreparedPlacementGrid> PlacementGPU::Prepare(RuntimeLease& lease,const NativePlacementFrame& frame,const WorldCamera& camera,uint32_t width,uint32_t height,uint32_t logicalWidth,uint32_t logicalHeight,MTLPixelFormat format,MTLPixelFormat stencil,bool validation,double& ms,unsigned samples,const PlacementGridHeight128& heights){
	Initialize(lease,format,validation,ms,samples);lease.Retain(impl->library);auto result=std::unique_ptr<PreparedPlacementGrid>(new PreparedPlacementGrid);
	for(const auto& source:frame.grids){
		ValidateNativeBuildingGrid(source);auto raster=effectstate::Viewport(camera,width,height,logicalWidth,logicalHeight,source.surface.scissor);if(!raster)continue;std::array<double,4> viewport{raster->viewport.originX,raster->viewport.originY,raster->viewport.width,raster->viewport.height};if(!source.vertexCount)continue;
  auto grid=impl->grids.Prepare(lease,source,heights,viewport,width,height,samples,validation,ms);NativeWorldRasterMesh mesh;std::shared_ptr<PlacementLineJob125> line;
  if(!grid){
   if(GridProbe128().Enabled())GridProbe128().fallback.fetch_add(1,std::memory_order_relaxed);
   auto command=BuildNativeBuildingGridCommand(source);if(command.indices.empty())continue;
   auto packet=exactWorldLine::TryBuild(command,viewport,width,height,samples);
   if(packet){line=impl->lines.Prepare(lease,*packet,validation,ms);mesh.fullViewport=samples>1;}
   else {mesh=BuildNativeWorldDrawGeometry(command,viewport,width,height,samples);if(PlacementProbe125().Enabled())PlacementProbe125().cpu.fetch_add(1,std::memory_order_relaxed);if(mesh.indices.empty())continue;}
  }
  if(grid||mesh.fullViewport)raster->viewport={0,0,double(width),double(height),0,1};
		auto vertices=grid?grid->input:line?line->vertices:Buffer(lease,mesh.vertices.data(),mesh.vertices.size()*sizeof(NativeWorldDrawVertex));auto indices=grid?nil:line?line->indices:Buffer(lease,mesh.indices.data(),mesh.indices.size()*sizeof(uint32_t));Uniform u{{source.mousePosition[0],source.mousePosition[1],source.mousePosition[2],source.cameraFade},{source.view.cameraPosition[0],source.view.cameraPosition[1],source.view.cameraPosition[2],float(source.generatedPatch31657)},{float(source.surface.alphaTest.enabled),float(source.surface.alphaTest.compare),source.surface.alphaTest.reference,0}};id<MTL4ArgumentTable> arguments=nil;
  static_assert(uiLease91::AlphaOffset+sizeof(u)<=256);
  if(grid&&grid->slot){
   uiLease91::BindGridFragment(*grid->slot,&u,sizeof(u));arguments=grid->slot->fragment;
  }else{auto uniform=Buffer(lease,&u,sizeof(u));auto desc=[MTL4ArgumentTableDescriptor new];desc.maxBufferBindCount=2;desc.initializeBindings=YES;NSError* error=nil;arguments=[lease.Device()newArgumentTableWithDescriptor:desc error:&error];Require(arguments!=nil,"Cannot allocate original Building Grid argument table: "+Error(error));[arguments setAddress:vertices.gpuAddress atIndex:0];[arguments setAddress:uniform.gpuAddress atIndex:1];}
  lease.Retain(arguments);
		auto pipeline=impl->Pipeline(lease,source.surface.blend,source.world.colorWrite,ms,samples,source.world.alphaToCoverage,bool(grid));lease.Retain(pipeline);result->impl->draws.push_back({source.sequence,pipeline,effectstate::Depth(lease,source.world,stencil),arguments,indices,line?NSUInteger(line->quads)*6:mesh.indices.size(),source.world,*raster,line,grid});
  if(grid&&uiJoin91::Enabled(uiJoin91::Shape::Grid,source.world.lineWidth,samples)){
   auto p=impl->Direct(lease,source.surface.blend,source.world.colorWrite,ms,samples,source.world.alphaToCoverage);
   if(p){lease.Retain(p);lease.Retain(impl->direct91);result->impl->draws.back().line91=p;}
  }
 }return result;
}
}
