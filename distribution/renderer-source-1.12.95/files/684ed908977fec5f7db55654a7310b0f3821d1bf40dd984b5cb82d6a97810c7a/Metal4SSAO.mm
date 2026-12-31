/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4SSAO.h"
#include "Metal4InterventionMath.h"
#include "Metal4TransientUpload177.h"
#include "Metal4RetiredArguments.h"
#include "Rendering/Backend/NativeSSAOOverwrite149.h"
#include "Rendering/Backend/NativeSSAOClear150.h"
#include "Rendering/Backend/NativeUnitStencilData.h"
#ifdef RECOIL_METAL4_LIVE_SCENE
#include "System/Log/ILog.h"
#endif
#include "NativeSSAOShaders.h"
#include "Metal4DeferredColorNative.h"
#include "Rendering/Metal4/Metal4NativeEffectState.h"
#import <simd/simd.h>
#include <cstring>
#include <cstdlib>
#include <atomic>
#include <array>
#include <cassert>
#include <filesystem>
#include <fstream>
#include <cmath>
#include <algorithm>
#include <sstream>
#include <iomanip>
#include <map>
#include <set>
#include "Metal4SSAOStoragePool.inc"
#include "SSAOImmutableTiles89.h" // ssaotile89
// Pool tokens outlive preparation and the runtime completion/poison graph.
@interface M4SSAOArgumentLifetime92 : NSObject {
 @public
 rendering::metal4::RetiredArgumentOwners slots;
}
@end
@implementation M4SSAOArgumentLifetime92
@end
namespace rendering::metal4 {
namespace {
struct Uniform {simd_float4x4 view,projection,inverseProjection,fuseInverseProjection;simd_float4 kernel[64],weights[12],offsets[12],directionStrength,alphaConfig;simd_uint4 flip,swizzle[8],depthMode[2];simd_float4 framebuffer;};static_assert(sizeof(Uniform)==1888);
// The specialization is a direct expression of the existing GLSL-compatible
// swizzle, depth logical-channel and vertical-coordinate mapping for these inputs.
bool CanonicalSSAODepthSample(const Uniform& u,bool modelColor,bool mapColor)
{
 return !modelColor&&!mapColor&&(u.flip[0]&(1u<<1))&&(u.flip[1]&1u)&&
        u.swizzle[1].x==0x1903u&&u.swizzle[4].x==0x1903u&&
        u.depthMode[0][1]!=0x1906u&&u.depthMode[1][0]!=0x1906u;
}

struct SSAORefinement {
 bool directDepth, relaxed;
 unsigned projection, phase;
 bool phaseProbe, fast;
};
static constexpr std::array<SSAORefinement,12> kSSAORefinements{{
 {false,false,0,0,false,false},
 {false,false,1,0,false,false},
 {false,false,2,0,false,false},
 {false,false,4,0,false,false},
 {false,false,5,0,false,false},
 {true,false,5,0,false,false},
 {false,true,0,0,false,false},
 {true,true,1,0,false,false},
 {true,true,4,0,false,false},
 {true,true,5,0,false,false},
 {true,false,5,0,false,true},
 {true,false,9,0,false,false}
}};
bool CanonicalSSAOProjection(const Uniform& u)
{
 const auto& p=u.projection.columns;
 const auto& q=u.inverseProjection.columns;
 for(unsigned i=0;i<4;++i)for(unsigned j=0;j<4;++j)
  if(!std::isfinite(p[i][j])||!std::isfinite(q[i][j]))return false;
 // Do not specialize skewed, translated, or oblique projections.
 const bool forward=p[0].x!=0&&p[1].y!=0&&p[2].w!=0&&
  p[0].y==0&&p[0].w==0&&p[1].x==0&&p[1].w==0&&
  p[2].x==0&&p[2].y==0&&p[3].x==0&&p[3].y==0&&p[3].w==0;
 const bool inverse=q[0].z==0&&q[1].z==0&&q[2].z==0&&q[3].z!=0&&q[0].w==0&&q[1].w==0;
 // The homogeneous denominator must remain nonzero on either clip convention.
 const float a=q[3].w-q[2].w,b=q[3].w+q[2].w;
 const bool finiteRange=std::isfinite(a)&&std::isfinite(b)&&((a>0&&b>0)||(a<0&&b<0));
 return forward&&inverse&&finiteRange;
}
unsigned RequestedSSAORefinement()
{
 static const unsigned value=[] {
  const char* text=std::getenv("BAR_NATIVE_SSAO_PROJECTION_VARIANT");
  // The user-selected profile is the normal eligible path.
  // Explicit safe/0 fully disables the added specialization.
  if(!text||!*text)return 7u;
  if(std::strcmp(text,"safe")==0)return 0u;
  if(std::strcmp(text,"relaxed")==0)return 6u;
  if(std::strcmp(text,"high-speed")==0)return 7u;
  if(std::strcmp(text,"exact")==0)return 11u;
  char* end=nullptr;const unsigned long v=std::strtoul(text,&end,10);
  return end&&!*end&&v<12?unsigned(v):0u;
 }();
 return InterventionFastMathEnabled()?0:value;
}
bool RelaxedSSAOFragmentRequested()
{
 static const bool enabled=[] {const char* value=std::getenv("BAR_NATIVE_SSAO_RELAXED_FRAGMENT");return value&&std::strcmp(value,"1")==0;}();
 return enabled&&!InterventionFastMathEnabled();
}
bool DirectSSAODepthRequested()
{
 static const bool enabled=[] {const char* value=std::getenv("BAR_NATIVE_SSAO_DIRECT_DEPTH_SAMPLE");return value&&std::strcmp(value,"1")==0;}();
 return enabled&&!InterventionFastMathEnabled();
}

struct ImageState final:NativeSSAOImageResource {std::shared_ptr<SSAOStorage> storage;std::weak_ptr<const NativeSSAOImageVersion>owner;__strong id<MTLTexture>texture=nil;__strong id<MTLSamplerState>sampler=nil;std::shared_ptr<NativeSSAOProducerState>producer;NativeDeferredPostprocessEpoch sourceModelEpoch;};
using ImageKey=std::pair<uint64_t,uint64_t>;
// Validate the captured original backing as well as the resolved DTO: texture
// names and a matching producer pointer alone do not identify an MRT attachment.
void ValidateModelColorInput(const NativeCUSTextureBinding& binding,ResolvedSSAOImage& image,unsigned attachment,uint64_t submission)
{
 Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,"SSAO model color requires its captured original binding");
 auto backing=std::dynamic_pointer_cast<const NativeDeferredColorBacking>(binding.object->backing);
 Require(backing&&backing->Metadata().role==NativeGeometryTextureRole::Models&&backing->Metadata().attachment==attachment,"SSAO model color names the wrong original MRT role/attachment");
 const auto actual=GetDeferredColorBackingImage(*backing);
 Require(actual.producer&&actual.producer->role==ShieldDepthRole::ModelsOnly&&image.texture==actual.texture&&image.texture.pixelFormat==MTLPixelFormatRGBA8Unorm&&image.texture.textureType==MTLTextureType2D&&image.texture.sampleCount==1,"SSAO model color is not its actual RGBA8 MRT output");
 Require(image.deferredEpoch.actualProducer==actual.producer&&image.deferredEpoch.allocatedUndefined==(actual.producer->operation==ShieldDepthOperation::AllocationOnly),"SSAO model color resolver changed its actual producer epoch");
 Require(bool(image.requireReadable),"SSAO model color lacks actual encode-time readability");
 auto readable=std::move(image.requireReadable);
 image.requireReadable=[readable=std::move(readable),actual,submission]{readable();Require(IsDeferredColorReadable(actual,submission),"SSAO actual model color has not encoded or retired");};
}
void ValidateDepthInput(const NativeCUSTextureBinding& binding,ResolvedSSAOImage& image,bool models,uint64_t submission)
{
 Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,"SSAO depth requires its captured original binding");
 auto backing=std::dynamic_pointer_cast<const NativeShieldDepthBacking>(binding.object->backing);
 const auto kind=models?NativeTextureBackingKind::ModelDepth:NativeTextureBackingKind::MapDepth;
 const auto role=models?ShieldDepthRole::ModelsOnly:ShieldDepthRole::TerrainOnly;
 Require(backing&&backing->Kind()==kind,"SSAO depth names the wrong original model/map attachment5");
 const auto actual=GetShieldDepthBackingImage(*backing);
 Require(actual.producer&&actual.role==role&&actual.producer->role==role&&image.texture==actual.texture&&image.texture.pixelFormat==MTLPixelFormatDepth32Float&&image.texture.textureType==MTLTextureType2D&&image.texture.sampleCount==1,"SSAO depth is not its actual independent D32F source");
 Require(image.deferredEpoch.actualProducer==actual.producer&&image.deferredEpoch.allocatedUndefined==(actual.producer->operation==ShieldDepthOperation::AllocationOnly),"SSAO depth resolver changed its actual producer epoch");
 Require(bool(image.requireReadable),"SSAO depth lacks actual encode-time readability");
 auto readable=std::move(image.requireReadable);
 image.requireReadable=[readable=std::move(readable),actual,submission]{readable();const auto& p=*actual.producer;Require(IsNativeShieldDepthReadable(p.encoded,p.completed,p.operation==ShieldDepthOperation::AllocationOnly,p.allocationVerified,p.submissionIdentity,submission),"SSAO actual depth has not encoded or retired");};
}
bool DepthFormat(MTLPixelFormat f){return f==MTLPixelFormatDepth32Float||f==MTLPixelFormatDepth16Unorm||f==MTLPixelFormatDepth32Float_Stencil8;}
id<MTLBuffer>Upload(RuntimeLease&l,const void*p,size_t n){Require(n&&n<=l.Device().maxBufferLength,"SSAO immutable buffer exceeds device capacity");auto b=[l.Device()newBufferWithBytes:p length:n options:MTLResourceStorageModeShared];Require(b!=nil,"Cannot allocate actual SSAO uniforms/vertices");l.AddAllocation(b);return b;}
std::string Defines(const NativeSSAODefines&d,bool modelColor,bool mapColor,bool normalColor){std::ostringstream s;s<<std::setprecision(9)<<"#define MODEL_COLOR "<<modelColor<<"\n#define MAP_COLOR "<<mapColor<<"\n#define NORMAL_COLOR "<<normalColor<<"\n";for(auto&[k,v]:d)s<<"#define "<<k<<' '<<v<<"\n";return s.str();}
NativeSSAODefines DefaultDefines(){return {{"VSX",64},{"VSY",48},{"HSX",64},{"HSY",48},{"DOWNSAMPLE",1},{"TEXPADDINGX",0},{"TEXPADDINGY",0},{"DEPTH_CLIP01",1},{"MERGE_MISC",0},{"SSAO_FIBONACCI",1},{"SSAO_KERNEL_MINZ",.04f},{"SSAO_RANDOM_LENGTH",.6f},{"SSAO_KERNEL_SIZE",28},{"SSAO_RADIUS",7},{"SSAO_RADIUS_FAR_SCALE",4.5f},{"SSAO_MIN",.61f},{"SSAO_OCCLUSION_POWER",4},{"SSAO_FADE_DIST_0",9000},{"SSAO_FADE_DIST_1",4500},{"DEBUG_SSAO",0},{"BRIGHTEN",30},{"BLUR_HALF_KERNEL_SIZE",5},{"BLUR_SIGMA",3.2f},{"MINCOSANGLE",.75f},{"ZTHRESHOLD",.005f},{"MINSELFWEIGHT",.2f},{"OUTLIERCORRECTIONFACTOR",.1f},{"BLUR_POWER",1.6f},{"BLUR_CLAMP",.145f},{"DEBUG_BLUR",0},{"USE_STENCIL",0},{"ENABLE",1},{"SLOWFUSE",0},{"NOFUSE",1},{"SSAO_ALPHA_POW",10},{"BLUR_COMPOSITE",0},{"TILE_PX",32},{"TILE_TEXELS",8}};}
const char*Entry(NativeSSAOProgram p){switch(p){case NativeSSAOProgram::Fuse:return "SSAOFuse";case NativeSSAOProgram::Sample:return "SSAOSample";case NativeSSAOProgram::Blur:case NativeSSAOProgram::BlurComposite:return "SSAOBlur";case NativeSSAOProgram::TexRect:return "SSAOTexRect";case NativeSSAOProgram::Composite:return "SSAOComposite";}throw std::runtime_error("Unknown SSAO program");}
std::vector<unsigned>InputUnits(const NativeSSAODraw&d){const bool fuse=d.defines.empty()?false:d.defines.at("NOFUSE")==0,stencil=d.defines.empty()?false:d.defines.at("USE_STENCIL")==1;std::vector<unsigned>r;switch(d.program){case NativeSSAOProgram::Fuse:r={1,4};break;case NativeSSAOProgram::Sample:r={0};if(fuse)r.push_back(5);else{r.push_back(1);r.push_back(4);}break;case NativeSSAOProgram::Blur:r={0};break;case NativeSSAOProgram::BlurComposite:r={0,1,4};break;case NativeSSAOProgram::TexRect:r={0};break;case NativeSSAOProgram::Composite:r={0,1,4};if(fuse&&d.defines.at("DOWNSAMPLE")>1)r.push_back(5);break;}if(d.defines.contains("TILE_CULL")||(stencil&&d.program!=NativeSSAOProgram::Composite&&d.program!=NativeSSAOProgram::TexRect))r.push_back(7);return r;}
struct FixedSSAOInputUnits95 {
 std::array<unsigned,5> slots{};
 unsigned count=0;
 void push_back(unsigned unit){assert(count<slots.size());slots[count++]=unit;}
 const unsigned* begin()const{return slots.data();}
 const unsigned* end()const{return slots.data()+count;}
};
FixedSSAOInputUnits95 FixedInputUnits95(const NativeSSAODraw&d){
 const bool fuse=d.defines.empty()?false:d.defines.at("NOFUSE")==0,stencil=d.defines.empty()?false:d.defines.at("USE_STENCIL")==1;
 FixedSSAOInputUnits95 r;
 switch(d.program){
 case NativeSSAOProgram::Fuse:r.push_back(1);r.push_back(4);break;
 case NativeSSAOProgram::Sample:r.push_back(0);if(fuse)r.push_back(5);else{r.push_back(1);r.push_back(4);}break;
 case NativeSSAOProgram::Blur:r.push_back(0);break;
 case NativeSSAOProgram::BlurComposite:r.push_back(0);r.push_back(1);r.push_back(4);break;
 case NativeSSAOProgram::TexRect:r.push_back(0);break;
 case NativeSSAOProgram::Composite:r.push_back(0);r.push_back(1);r.push_back(4);if(fuse&&d.defines.at("DOWNSAMPLE")>1)r.push_back(5);break;
 }
 if(d.defines.contains("TILE_CULL")||(stencil&&d.program!=NativeSSAOProgram::Composite&&d.program!=NativeSSAOProgram::TexRect))r.push_back(7);
 return r;
}
bool FixedSSAOInputUnits95Enabled(){
 static const bool enabled=[] {const char* v=std::getenv("BAR_LOCAL_EFFECT_FIXED_INPUT_UNITS95");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
template<class F> void ForInputUnits95(const NativeSSAODraw& draw,F&& use){
 if(FixedSSAOInputUnits95Enabled()){
  for(unsigned unit:FixedInputUnits95(draw))use(unit);
 }else{
  for(unsigned unit:InputUnits(draw))use(unit);
 }
}
uint64_t BlendKey(const ScreenBlendState&b,const std::array<bool,4>&m){return uint64_t(b.enabled)|uint64_t(b.sourceColor)<<1|uint64_t(b.destinationColor)<<5|uint64_t(b.sourceAlpha)<<9|uint64_t(b.destinationAlpha)<<13|uint64_t(m[0])<<17|uint64_t(m[1])<<18|uint64_t(m[2])<<19|uint64_t(m[3])<<20|uint64_t(b.colorEquation)<<21|uint64_t(b.alphaEquation)<<24;}
MTLBlendOperation Equation(ScreenBlendEquation e){switch(e){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}throw std::runtime_error("Unknown SSAO blend equation");}
}
struct PreparedSSAO::Impl {
 __strong M4SSAOArgumentLifetime92* argumentLifetime92=nil;
 __strong M4TransientUploadLifetime177* uploads177=nil;
 struct Draw {uint64_t sequence;__strong id<MTL4ArgumentTable>arguments;__strong id<MTLRenderPipelineState>pipeline;__strong id<MTLDepthStencilState>depth;__strong id<MTLTexture>color,z,stencil;std::shared_ptr<ImageState>output,previous;std::vector<ResolvedSSAOImage>inputs;std::vector<std::shared_ptr<ImageState>>localInputs;NativeWorldDrawState world;effectstate::Raster raster;uint64_t submission=0;mutable bool encoded=false;bool noop=false,clear=false,loadClear150=false;std::shared_ptr<NativeSSAOProducerState> initialClearProducer150;__strong id<MTLBuffer>indices=nil;NSUInteger instanceCount=0;std::array<float,4>clearColor{};uint64_t qaRow89=0;__weak id<MTLBuffer>qaInstance89=nil;}; // ssaotile89
 std::vector<Draw>draws;std::shared_ptr<const NativeSSAOFrame>owner;
 uint64_t qaSource89=0; // ssaotile89
};
PreparedSSAO::PreparedSSAO():impl(std::make_unique<Impl>()){}PreparedSSAO::~PreparedSSAO()=default;size_t PreparedSSAO::DrawCount()const{return impl->draws.size();}uint64_t PreparedSSAO::SequenceAt(size_t i)const{return impl->draws.at(i).sequence;}
void PreparedSSAO::EncodeDraw(size_t index,id<MTL4CommandBuffer>command)const{
 const auto&d=impl->draws.at(index);Require(command!=nil,"SSAO operation has no actual command buffer");Require(!d.encoded,"SSAO original operation was encoded twice");
 if(d.noop){
  if(d.previous)Require(d.previous->producer->completed||(d.previous->producer->encoded&&d.previous->producer->submissionIdentity==d.submission),"SSAO no-op previous contents have an outstanding original writer");
  if(d.output&&d.previous){auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot retain original SSAO no-coverage image contents");[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[copy copyFromTexture:d.previous->texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(d.color.width,d.color.height,1) toTexture:d.color destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];}
  d.encoded=true;if(d.output){d.output->producer->submissionIdentity=d.submission;d.output->producer->encoded=true;}if(d.qaRow89)ssaotile89::Issue(d.qaRow89,ssaotile89::Noop);return; // ssaotile89
 }
 if(d.initialClearProducer150){const auto& producer=*d.initialClearProducer150;Require(producer.completed||(producer.encoded&&producer.submissionIdentity==d.submission),"SSAO clear seed precedes its original producer encoding/retirement");}
 for(auto&i:d.inputs)i.requireReadable();for(auto&i:d.localInputs)Require(i->producer->completed||(i->producer->encoded&&i->producer->submissionIdentity==d.submission),"SSAO samples unencoded original FBO generation");
 if(d.output&&d.previous){Require(d.previous->producer->completed||(d.previous->producer->encoded&&d.previous->producer->submissionIdentity==d.submission),"SSAO partial update previous contents are not produced");auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot preserve actual SSAO partial image contents");[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[copy copyFromTexture:d.previous->texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(d.color.width,d.color.height,1) toTexture:d.color destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];}
 auto p=[MTL4RenderPassDescriptor new];p.defaultRasterSampleCount=d.color.sampleCount;p.renderTargetWidth=d.color.width;p.renderTargetHeight=d.color.height;p.colorAttachments[0].texture=d.color;p.colorAttachments[0].loadAction=d.loadClear150?MTLLoadActionClear:d.output?(d.previous?MTLLoadActionLoad:MTLLoadActionDontCare):MTLLoadActionLoad;if(d.loadClear150)p.colorAttachments[0].clearColor=MTLClearColorMake(d.clearColor[0],d.clearColor[1],d.clearColor[2],d.clearColor[3]);p.colorAttachments[0].storeAction=MTLStoreActionStore;
 if(d.z){p.depthAttachment.texture=d.z;p.depthAttachment.loadAction=MTLLoadActionLoad;p.depthAttachment.storeAction=MTLStoreActionStore;}
 if(d.stencil){p.stencilAttachment.texture=d.stencil;p.stencilAttachment.loadAction=MTLLoadActionLoad;p.stencilAttachment.storeAction=MTLStoreActionStore;}
 auto e=[command renderCommandEncoderWithDescriptor:p];Require(e!=nil,"Cannot encode actual SSAO render operation");[e barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];if(!(d.clear&&d.loadClear150)){effectstate::RasterState(e,d.world,d.raster);[e setCullMode:d.world.cullEnabled?(d.world.cull==NativeWorldCull::Front?MTLCullModeFront:d.world.cull==NativeWorldCull::Back?MTLCullModeBack:MTLCullModeNone):MTLCullModeNone];[e setRenderPipelineState:d.pipeline];[e setDepthStencilState:d.depth];[e setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];if(d.indices){[e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:6 indexType:MTLIndexTypeUInt32 indexBuffer:d.indices.gpuAddress indexBufferLength:d.indices.length instanceCount:d.instanceCount];if(d.qaRow89)ssaotile89::Issue(d.qaRow89,ssaotile89::NormalIndexed,d.indices,d.instanceCount);}else{[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];if(d.qaRow89)ssaotile89::Issue(d.qaRow89,ssaotile89::NormalPlain);}}[e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[e endEncoding];if(d.qaRow89&&d.clear&&d.loadClear150)ssaotile89::Issue(d.qaRow89,ssaotile89::AttachmentClear);d.encoded=true;if(d.output){d.output->producer->submissionIdentity=d.submission;d.output->producer->encoded=true;} // ssaotile89
}
PreparedSSAO::SSAOSceneRejection218 PreparedSSAO::InspectSceneDraw218(size_t index,MTL4RenderPassDescriptor* __unsafe_unretained p)const{
 using Reason=SSAOSceneRejection218;
 if(!p)return Reason::NoDescriptor;
 if(!impl->owner)return Reason::NoOwner;
 if(index>=impl->draws.size())return Reason::Index;
 if(index+1!=impl->draws.size())return Reason::NotFinal;
 if(impl->owner->draws.size()!=impl->draws.size())return Reason::SourceCount;
 if(!impl->owner->sourceDrawFrame||impl->owner->completed)return Reason::SourceFrame;
 const auto& d=impl->draws[index];const auto& source=impl->owner->draws[index];
 if(!source.sequence||source.sequence!=d.sequence)return Reason::SourceSequence;
 if(d.encoded)return Reason::AlreadyEncoded;
 if(d.noop)return Reason::NoRaster;
 if(d.clear||source.clear)return Reason::Clear;
 if(d.loadClear150)return Reason::LoadClear;
 if(d.initialClearProducer150)return Reason::ClearProducer;
 if(d.output)return Reason::PreparedOutput;
 if(d.previous)return Reason::PreparedPrevious;
 if(source.output)return Reason::SourceOutput;
 if(source.previous)return Reason::SourcePrevious;
 if(source.program!=NativeSSAOProgram::BlurComposite)return Reason::Program;
 const auto stencilDefine=source.defines.find("USE_STENCIL");
 const auto compositeDefine=source.defines.find("BLUR_COMPOSITE");
 const auto downsampleDefine=source.defines.find("DOWNSAMPLE");
 if(stencilDefine==source.defines.end()||compositeDefine==source.defines.end()||
  downsampleDefine==source.defines.end()||compositeDefine->second!=1||
  downsampleDefine->second!=1||(stencilDefine->second!=0&&stencilDefine->second!=1))return Reason::SourceDefines;
 const bool tiled=source.defines.contains("TILE_CULL");
 if(tiled!=bool(source.tiles))return Reason::Geometry;
 if(source.tiles){
  if(!d.indices||!d.instanceCount||d.instanceCount!=source.tiles->instances.size()||
   d.indices.length<sizeof(source.tiles->indices))return Reason::Geometry;
 }else if(d.indices||d.instanceCount)return Reason::Geometry;
 if(!d.pipeline||!d.arguments)return Reason::Bindings;
 if(!source.inputs[0].local)return Reason::NonlocalInput;
 if(source.inputs[0].actual.object)return Reason::ExternalInput;
 // For this one original program InputUnits is exactly 0,1,4 and optional 7.
 // Prepare already validated the source defines and resolved that exact order.
 const bool mask=tiled||stencilDefine->second==1;
 if(d.inputs.size()!=(mask?4u:3u))return Reason::InputCount;
 if(d.localInputs.size()!=1)return Reason::LocalReadCount;
 const auto& version=source.inputs[0].local;const auto& local=d.localInputs[0];
 if(!local||!version->image||!version->generation||!version->producer||
  version->sourceDrawFrame!=impl->owner->sourceDrawFrame||!version->producerSequence||
  version->producerSequence>=source.sequence||local->owner.lock()!=version||
  version->Resource()!=local||local->producer!=version->producer||
  d.inputs[0].owner!=local)return Reason::LocalVersion;
 if(!local->storage||local->storage->texture!=local->texture||
  local->texture!=d.inputs[0].texture)return Reason::LocalStorage;
 for(unsigned unit:{1u,4u}){
  const auto& input=source.inputs[unit];
  if(input.local||input.actual.knowledge!=NativeCUSBindingKnowledge::BoundObject||!input.actual.object)return Reason::DepthSource;
  const auto backing=std::dynamic_pointer_cast<const NativeShieldDepthBacking>(input.actual.object->backing);
  if(!backing||backing->Kind()!=(unit==1?NativeTextureBackingKind::ModelDepth:NativeTextureBackingKind::MapDepth))return Reason::DepthSource;
 }
 if(mask){
  const auto& input=source.inputs[7];
  if(input.local||input.actual.knowledge!=NativeCUSBindingKnowledge::BoundObject||!input.actual.object)return Reason::MaskSource;
  const auto backing=std::dynamic_pointer_cast<const NativeUnitStencilBacking>(input.actual.object->backing);
  if(!backing||!backing->version||!backing->version->image||!backing->version->producer)return Reason::MaskSource;
  if(!backing->version->Resource()||d.inputs[3].owner!=backing->version->Resource()||
   d.inputs[3].texture.pixelFormat!=MTLPixelFormatR8Unorm)return Reason::MaskOwner;
 }
 if(!d.color)return Reason::MissingColor;
 if(!d.z)return Reason::MissingDepth;
 if(!d.stencil)return Reason::MissingStencil;
 for(const auto& input:d.inputs){
  id<MTLTexture> __unsafe_unretained texture=input.texture;
  if(!texture||!input.owner||!input.requireReadable)return Reason::MissingInput;
  if(texture.parentTexture)return Reason::InputView;
  if(texture.buffer)return Reason::InputBuffer;
  if(texture.heap)return Reason::InputHeap;
  if(texture.storageMode!=MTLStorageModePrivate)return Reason::InputStorage;
  if(texture.iosurface||texture.shareable)return Reason::InputSharedStorage;
  if(texture.textureType!=MTLTextureType2D)return Reason::InputType;
  if(texture.sampleCount!=1)return Reason::InputSamples;
  if(texture.device!=d.color.device)return Reason::InputDevice;
  if(texture==d.color||texture==d.z||texture==d.stencil)return Reason::AttachmentAlias;
 }
 const auto independent=[&](id<MTLTexture> __unsafe_unretained texture){
  if(texture.parentTexture)return Reason::AttachmentView;
  if(texture.buffer)return Reason::AttachmentBuffer;
  if(texture.heap)return Reason::AttachmentHeap;
  if(texture.storageMode==MTLStorageModeMemoryless)return Reason::AttachmentStorage;
  if(texture.textureType!=MTLTextureType2D)return Reason::AttachmentType;
  if(texture.sampleCount!=1)return Reason::AttachmentSamples;
  if(!texture.width||!texture.height||texture.width!=d.color.width||texture.height!=d.color.height)return Reason::AttachmentExtent;
  if(texture.device!=d.color.device)return Reason::AttachmentDevice;
  return Reason::Eligible;
 };
 if(const auto reason=independent(d.color);reason!=Reason::Eligible)return reason;
 if(const auto reason=independent(d.z);reason!=Reason::Eligible)return reason;
 if(const auto reason=independent(d.stencil);reason!=Reason::Eligible)return reason;
 if(p.defaultRasterSampleCount!=1)return Reason::PassSamples;
 if(p.renderTargetWidth!=d.color.width||p.renderTargetHeight!=d.color.height)return Reason::PassExtent;
 if(p.renderTargetArrayLength>1)return Reason::PassArray;
 if(p.imageblockSampleLength)return Reason::PassImageblock;
 if(p.threadgroupMemoryLength)return Reason::PassThreadgroup;
 if(p.tileWidth||p.tileHeight)return Reason::PassTile;
 if(p.rasterizationRateMap)return Reason::PassRasterRate;
 if(p.visibilityResultBuffer||p.visibilityResultType!=MTLVisibilityResultTypeReset)return Reason::PassVisibility;
 if(p.supportColorAttachmentMapping)return Reason::PassColorMapping;
 if([p getSamplePositions:nullptr count:0])return Reason::PassSamplePositions;
 const auto matches=[](MTLRenderPassAttachmentDescriptor* __unsafe_unretained a,id<MTLTexture> __unsafe_unretained texture){
  return a.texture==texture&&!a.resolveTexture&&a.level==0&&a.slice==0&&a.depthPlane==0&&
   a.loadAction==MTLLoadActionLoad&&a.storeAction==MTLStoreActionStore;
 };
 if(!matches(p.colorAttachments[0],d.color))return Reason::ColorDescriptor;
 if(!matches(p.depthAttachment,d.z))return Reason::DepthDescriptor;
 if(!matches(p.stencilAttachment,d.stencil))return Reason::StencilDescriptor;
 for(NSUInteger i=1;i<8;++i)if(p.colorAttachments[i].texture||p.colorAttachments[i].resolveTexture)return Reason::ExtraColor;
 return Reason::Eligible;
}
bool PreparedSSAO::CanEncodeSceneDraw218(size_t index,MTL4RenderPassDescriptor* __unsafe_unretained p)const{
 return InspectSceneDraw218(index,p)==SSAOSceneRejection218::Eligible;
}
void PreparedSSAO::EncodeSceneDraw218(size_t index,id<MTL4RenderCommandEncoder> __unsafe_unretained e)const{
 const auto& d=impl->draws.at(index);
 Require(e!=nil&&!d.encoded&&!d.noop&&!d.clear&&!d.loadClear150&&!d.output&&!d.previous,
  "Borrowed SSAO operation lost its inspected main draw or was encoded twice");
 // Preserve EncodeDraw's checks, state, draw and both queue dependencies.
 // This encoder starts at the original SSAO boundary; suffix safety is separate.
 if(d.initialClearProducer150){const auto& producer=*d.initialClearProducer150;Require(producer.completed||(producer.encoded&&producer.submissionIdentity==d.submission),"SSAO clear seed precedes its original producer encoding/retirement");}
 for(auto&i:d.inputs)i.requireReadable();for(auto&i:d.localInputs)Require(i->producer->completed||(i->producer->encoded&&i->producer->submissionIdentity==d.submission),"SSAO samples unencoded original FBO generation");
 [e barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
 effectstate::RasterState(e,d.world,d.raster);
 [e setCullMode:d.world.cullEnabled?(d.world.cull==NativeWorldCull::Front?MTLCullModeFront:d.world.cull==NativeWorldCull::Back?MTLCullModeBack:MTLCullModeNone):MTLCullModeNone];
 [e setRenderPipelineState:d.pipeline];[e setDepthStencilState:d.depth];
 [e setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
 if(d.indices){[e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:6 indexType:MTLIndexTypeUInt32 indexBuffer:d.indices.gpuAddress indexBufferLength:d.indices.length instanceCount:d.instanceCount];if(d.qaRow89)ssaotile89::Issue(d.qaRow89,ssaotile89::BorrowedIndexed,d.indices,d.instanceCount);} // ssaotile89
 else{[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];if(d.qaRow89)ssaotile89::Issue(d.qaRow89,ssaotile89::BorrowedPlain);} // ssaotile89
 [e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 d.encoded=true;
}
void PreparedSSAO::DidComplete()const{
 // Validate the whole frame before publishing any retirement. A late missing
 // operation must not leave earlier outputs marked completed during rollback.
 for(const auto&d:impl->draws){Require(d.encoded,"Unencoded original SSAO operation cannot retire");if(d.output)Require(d.output->producer->encoded&&d.output->producer->submissionIdentity==d.submission,"Unencoded or unrelated SSAO output cannot retire");}
 for(const auto&d:impl->draws)if(d.output)d.output->producer->completed=true;
 impl->owner->completed=true;
 if(impl->qaSource89){ // ssaotile89
  for(size_t i=0;i<impl->draws.size();++i){const auto&d=impl->draws[i];const auto*row=ssaotile89::Row(d.qaRow89); // ssaotile89
   if(row&&(*row)[ssaotile89::RProofClaim]){const auto&source=impl->owner->draws[i];if(source.tiles)ssaotile89::Proof(d.qaRow89,*source.tiles,d.indices,d.qaInstance89,true);else ssaotile89::Fail(ssaotile89::Source(impl->qaSource89),ssaotile89::Row(d.qaRow89));} // ssaotile89
   ssaotile89::Retire(d.qaRow89); // ssaotile89
  }ssaotile89::FinishRetire(impl->qaSource89); // ssaotile89
 } // ssaotile89
}
struct SSAOGPU::Impl {
 TransientUploadPool177 uploads177{"ssao"};
 RetiredArguments argumentPool92;
 ssaotile89::Cache tileCache89;ssaotile89::History tileHistory89; // ssaotile89
 bool initialized=false,reported149=false,reported150=false;
 std::map<ImageKey,std::shared_ptr<ImageState>>images;
 SSAOStoragePool storagePool;
 // Sampler objects are immutable; the effective descriptor has only four
 // min/mag combinations. Existing ImageState/lease owners retain their sampler.
 std::map<std::pair<bool,bool>,id<MTLSamplerState>> samplers;
 __strong id<MTLDevice> samplerDevice=nil;
 const Runtime* samplerContext=nullptr;
 void ClearSamplerCache(){samplers.clear();samplerDevice=nil;samplerContext=nullptr;}
 id<MTLSamplerState> Sampler(RuntimeLease& l,unsigned minFilter,unsigned magFilter){
  if(samplerDevice!=l.Device()||samplerContext!=l.ContextIdentity()){
   ClearSamplerCache();samplerDevice=l.Device();samplerContext=l.ContextIdentity();
  }
  const auto key=std::pair{minFilter==0x2600,magFilter==0x2600};
  if(auto cached=samplers.find(key);cached!=samplers.end())return cached->second;
  auto s=[MTLSamplerDescriptor new];s.supportArgumentBuffers=YES;
  s.minFilter=key.first?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;
  s.magFilter=key.second?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;
  s.mipFilter=MTLSamplerMipFilterNotMipmapped;
  s.sAddressMode=s.tAddressMode=MTLSamplerAddressModeClampToEdge;
  auto sampler=[l.Device()newSamplerStateWithDescriptor:s];
  Require(sampler!=nil,"Cannot allocate actual SSAO sampler");
  samplers.emplace(key,sampler);return sampler;
 }
 struct ProgramKey {std::string definitions;unsigned program;MTLPixelFormat color,depth,stencil;uint64_t blend;bool clear,validation;unsigned samples;bool coverage,relaxedFragment;unsigned refinement;auto operator<=>(const ProgramKey&)const=default;};
 std::map<std::string,id<MTLLibrary>>libraries,relaxedFragmentLibraries,fastFragmentLibraries;std::map<ProgramKey,id<MTLRenderPipelineState>>pipelines;
 std::shared_ptr<ImageState>Image(RuntimeLease&l,std::shared_ptr<const NativeSSAOImageVersion>v){Require(v&&v->image&&v->generation,"Missing actual SSAO image version");if(v->Resource()){auto image=std::dynamic_pointer_cast<const ImageState>(v->Resource());Require(image&&image->texture.device==l.Device()&&image->owner.lock()==v,"Original SSAO image resource belongs to another device/version");RetainSSAOStorage(l,image->storage);return std::const_pointer_cast<ImageState>(image);}ImageKey k{v->image->identity,v->generation};if(auto i=images.find(k);i!=images.end()){Require(i->second->owner.lock()==v,"SSAO image identity/generation reused by unrelated owner");RetainSSAOStorage(l,i->second->storage);return i->second;}auto r=std::make_shared<ImageState>();r->owner=v;r->producer=v->producer;auto&im=*v->image;Require(im.width&&im.height&&im.width<=l.Capabilities().maxTextureDimension2D&&im.height<=l.Capabilities().maxTextureDimension2D,"SSAO original FBO exceeds actual device limits");r->storage=AcquireSSAOStorage(storagePool,l,im.width,im.height,im.format==NativeSSAOFormat::RGBA8?MTLPixelFormatRGBA8Unorm:MTLPixelFormatRGBA16Float);r->texture=r->storage->texture;Require(r->texture!=nil,"Cannot allocate actual SSAO FBO texture");r->sampler=Sampler(l,im.sampling.minFilter,im.sampling.magFilter);v->Fulfill(r);images.emplace(k,r);return r;}
 id<MTLRenderPipelineState>Pipeline(RuntimeLease&l,const NativeSSAODraw&draw,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,bool modelColor,bool mapColor,bool normalColor,bool validation,double&ms,unsigned samples,bool directDepth=false,bool relaxedFragment=false,unsigned refinement=0,unsigned blurProfile=0){auto d=draw.defines.empty()?DefaultDefines():draw.defines;const std::string vertexDefs=Defines(d,modelColor,mapColor,normalColor);
  const auto& policy=kSSAORefinements.at(refinement);
  std::string defs=vertexDefs;
  if(blurProfile)defs+="#define SSAO_BLUR_DIRECT_COLOR "+std::to_string(blurProfile)+"\n";
  if(directDepth||policy.directDepth)defs+="#define SSAO_CANONICAL_DEPTH_SAMPLE 1\n";
  if(policy.projection)defs+="#define SSAO_CANONICAL_PROJECTION "+std::to_string(policy.projection)+"\n";
  if(policy.phase)defs+="#define SSAO_PHASE_PRECISION "+std::to_string(policy.phase)+"\n";
  if(policy.phaseProbe)defs+="#define SSAO_PHASE_PROBE 1\n";ProgramKey key{defs,unsigned(draw.program),color,depth,stencil,BlendKey(draw.surface.blend,draw.world.colorWrite),draw.clear,validation,l.SampleShadingKey(samples),!draw.clear&&draw.world.alphaToCoverage,relaxedFragment,refinement};if(auto p=pipelines.find(key);p!=pipelines.end())return p->second;auto start=Clock::now();NSError*error=nil;auto getLibrary=[&](unsigned mode,const std::string& definitions){
  auto& cache=mode==2?fastFragmentLibraries:mode==1?relaxedFragmentLibraries:libraries;
  if(auto i=cache.find(definitions);i!=cache.end())return i->second;
  auto descriptor=[MTL4LibraryDescriptor new];
  descriptor.name=mode==2?@"SSAO fragment fast":mode==1?@"SSAO fragment relaxed":@"Fixed31657 complete SSAO program family";
  descriptor.source=String(definitions+ssao::SHADER+"\nfragment float4 SSAOClear(constant SSAOUniform& u [[buffer(0)]]){return u.directionStrength;}\n");
  auto options=[MTLCompileOptions new];
  options.mathMode=mode==2?MTLMathModeFast:mode==1?MTLMathModeRelaxed:MTLMathModeSafe;
  options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;
  ConfigureInterventionColorMath(options);descriptor.options=options;
  auto compiled=l.NewLibrary(descriptor,&error);
  Require(compiled!=nil,"Cannot compile exact original SSAO shaders: "+Error(error));
  cache.emplace(definitions,compiled);return compiled;
 };
 auto library=getLibrary(0,vertexDefs);
 unsigned fragmentMode=policy.fast?2u:(policy.relaxed||relaxedFragment)?1u:0u;
 auto fragmentLibrary=getLibrary(fragmentMode,defs);
 auto p=[MTL4RenderPipelineDescriptor new];p.rasterSampleCount=samples;p.alphaToCoverageState=key.coverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;auto v=[MTL4LibraryFunctionDescriptor new],f=[MTL4LibraryFunctionDescriptor new];v.library=library;f.library=fragmentLibrary;v.name=@"SSAOVertex";f.name=draw.clear?@"SSAOClear":String(Entry(draw.program));p.vertexFunctionDescriptor=v;p.fragmentFunctionDescriptor=f;p.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;auto a=p.colorAttachments[0];a.pixelFormat=color;auto b=draw.surface.blend;if(draw.clear)b.enabled=false;a.blendingState=b.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;a.sourceRGBBlendFactor=effectstate::Factor(b.sourceColor);a.destinationRGBBlendFactor=effectstate::Factor(b.destinationColor);a.sourceAlphaBlendFactor=effectstate::Factor(b.sourceAlpha);a.destinationAlphaBlendFactor=effectstate::Factor(b.destinationAlpha);a.rgbBlendOperation=Equation(b.colorEquation);a.alphaBlendOperation=Equation(b.alphaEquation);auto m=draw.world.colorWrite;a.writeMask=MTLColorWriteMask((m[0]?MTLColorWriteMaskRed:0)|(m[1]?MTLColorWriteMaskGreen:0)|(m[2]?MTLColorWriteMaskBlue:0)|(m[3]?MTLColorWriteMaskAlpha:0));auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);p.options=options;auto pipeline=l.NewRenderPipeline(p,&error);Require(pipeline!=nil,"Cannot compile exact SSAO actual attachment pipeline: "+Error(error));pipelines.emplace(key,pipeline);ms+=Milliseconds(start);return pipeline;}
};
SSAOGPU::SSAOGPU():impl(std::make_unique<Impl>()){}SSAOGPU::~SSAOGPU()=default;
void SSAOGPU::Initialize(RuntimeLease&l,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,bool validation,double&ms,unsigned samples){
 NativeSSAODraw d;d.defines=DefaultDefines();
 for(auto p:{NativeSSAOProgram::Fuse,NativeSSAOProgram::Sample,NativeSSAOProgram::Blur,NativeSSAOProgram::TexRect,NativeSSAOProgram::Composite,NativeSSAOProgram::BlurComposite}){
  d.program=p;d.defines["BLUR_COMPOSITE"]=p==NativeSSAOProgram::BlurComposite?1:0;
  const bool screen=p==NativeSSAOProgram::Composite||p==NativeSSAOProgram::BlurComposite;
  impl->Pipeline(l,d,p==NativeSSAOProgram::Fuse?MTLPixelFormatRGBA16Float:screen?color:MTLPixelFormatRGBA8Unorm,screen?depth:MTLPixelFormatInvalid,screen?stencil:MTLPixelFormatInvalid,false,false,true,validation,ms,screen?samples:1);
 }
 d.clear=true;d.defines["BLUR_COMPOSITE"]=0;
 impl->Pipeline(l,d,MTLPixelFormatRGBA8Unorm,MTLPixelFormatInvalid,MTLPixelFormatInvalid,false,false,true,validation,ms,1);impl->initialized=true;
}
bool SSAOGPU::Initialized()const noexcept{return impl->initialized;}
void SSAOGPU::ClearResources(){impl->uploads177.Clear();impl->images.clear();impl->storagePool.Clear();impl->tileCache89.Clear();impl->tileHistory89.Clear();impl->ClearSamplerCache();impl->argumentPool92.Clear();} // ssaotile89
ResolvedSSAOImage SSAOGPU::Resolve(RuntimeLease&l,std::shared_ptr<const NativeSSAOImageVersion>v,uint64_t submission){auto im=impl->Image(l,std::move(v));l.AddAllocation(im->texture);l.Retain(im->sampler);return {im->texture,im->sampler,im,[im,submission]{Require(im->producer->completed||(submission&&im->producer->encoded&&im->producer->submissionIdentity==submission),"SSAO immutable output is not readable before its real producer");},true,im->sourceModelEpoch};}
std::unique_ptr<PreparedSSAO>SSAOGPU::Prepare(RuntimeLease&l,std::shared_ptr<const NativeSSAOFrame>frame,const WorldCamera&camera,uint32_t logicalWidth,uint32_t logicalHeight,id<MTLTexture>sceneColor,id<MTLTexture>sceneDepth,id<MTLTexture>sceneStencil,const SSAOImageResolver&resolver,bool validation,double&ms,uint64_t submission){
 std::optional<ssaotile89::Scope> tileQA89;if(ssaotile89::QA()&&frame&&!frame->draws.empty())tileQA89.emplace(l,*frame,submission,logicalWidth,logicalHeight,sceneColor,sceneDepth,sceneStencil); // ssaotile89
 for(auto i=impl->images.begin();i!=impl->images.end();)if(i->second.use_count()==1&&i->second->owner.expired())i=impl->images.erase(i);else++i;
 if(!frame||frame->draws.empty())return{};Require(submission!=0,"SSAO requires the common actual submission identity");Require(sceneColor!=nil,"SSAO final composite needs actual scene color");Require(frame->publication&&frame->publication->matrices,"SSAO requires original uploaded camera UBO");auto result=std::make_unique<PreparedSSAO>();result->impl->owner=frame;
 if(tileQA89)result->impl->qaSource89=tileQA89->ordinal; // ssaotile89
 impl->uploads177.BeginBatch(l.Device());
 impl->argumentPool92.BeginBatch(l);
 // Opt-in local descriptor only: the original pool/lease/holder lifetime is unchanged.
 static const bool hoistPrepareDescriptor95=[] {const char* v=std::getenv("BAR_LOCAL_EFFECT_PREPARE_DESCRIPTOR_HOIST95");return v&&std::strcmp(v,"1")==0;}();
 __strong MTL4ArgumentTableDescriptor* prepareDescriptor95=nil;
 auto canonicalPrepareDescriptor95=[](MTL4ArgumentTableDescriptor* value){return value&&value.initializeBindings&&!value.supportAttributeStrides&&value.maxBufferBindCount==3&&value.maxTextureBindCount==8&&value.maxSamplerStateBindCount==8;};
 auto upload177=[&](const void* bytes,size_t length){
  return UploadTransient177(l,impl->uploads177,result->impl->uploads177,bytes,length,
   [&]{return Upload(l,bytes,length);});
 };
uint64_t prior=0;unsigned omittedCopies149=0;uint64_t omittedBytes149=0;NativeSSAOClearPlan150 clearPlan150;unsigned attachmentClears150=0,seededDraws150=0;uint64_t omittedBytes150=0;
 for(auto&draw:frame->draws){ValidateNativeSSAODraw(draw);Require(draw.sequence>prior,"SSAO source operations out of order");prior=draw.sequence;PreparedSSAO::Impl::Draw d{};d.sequence=draw.sequence;d.submission=submission;d.world=draw.world;Require(d.world.frontPolygonMode==NativePolygonMode::Fill&&d.world.backPolygonMode==NativePolygonMode::Fill,"Original SSAO non-fill raster consumer is not yet connected");d.clear=draw.clear;d.clearColor=draw.clearColor;d.color=sceneColor;d.z=sceneDepth;d.stencil=sceneStencil;
  if(tileQA89)d.qaRow89=ssaotile89::BeginRow(&*tileQA89,result->impl->draws.size(),draw); // ssaotile89
  if(draw.output){d.output=impl->Image(l,draw.output);d.color=d.output->texture;d.z=d.stencil=nil;d.world.depthTest=d.world.depthWrite=d.world.stencilTest=false;}
  // These inputs are original immutable named images. Only the final output
  // uses the main sample count; do not resolve or replace named map/model depth.
  Require(d.color.sampleCount && [l.Device() supportsTextureSampleCount:d.color.sampleCount],"SSAO output sample count is unsupported");
  for(auto attachment:{d.z,d.stencil})if(attachment)Require(attachment.device==d.color.device&&
   attachment.width==d.color.width&&attachment.height==d.color.height&&attachment.sampleCount==d.color.sampleCount,
   "SSAO output depth/stencil differs from the actual color storage");
  auto original=camera;if(draw.surface.viewport){auto&v=*draw.surface.viewport;original.viewport={v.x,v.y,int32_t(v.width),int32_t(v.height)};}
  // RawBindFBO does NOT alter GL viewport. Private images use the same actual
  // window-coordinate viewport, clipped by their own attachment dimensions.
  auto scissor=draw.surface.scissor;if(scissor&&!scissor->windowCoordinates){scissor->x+=camera.viewport[0];scissor->y+=camera.viewport[1];scissor->windowCoordinates=true;}
  if(draw.clear)original.viewport={0,0,int32_t(d.color.width),int32_t(d.color.height)};
  auto raster=effectstate::Viewport(original,uint32_t(d.color.width),uint32_t(d.color.height),draw.output?uint32_t(d.color.width):logicalWidth,draw.output?uint32_t(d.color.height):logicalHeight,scissor);d.noop=!raster||(!draw.clear&&d.world.cullEnabled&&d.world.cull==NativeWorldCull::FrontAndBack);if(raster)d.raster=*raster;
  // Classify before resolving/registering an immutable prior version. Only
  // a complete non-discarding overwrite makes every old destination texel dead.
  const bool overwrite149=!d.noop&&NativeSSAOOverwrite149(draw,
   {d.raster.viewport.originX,d.raster.viewport.originY,d.raster.viewport.width,d.raster.viewport.height},
   {d.raster.scissor.x,d.raster.scissor.y,d.raster.scissor.width,d.raster.scissor.height});
  const bool attachmentClear150=clearPlan150.Remember(draw,overwrite149);
  if(draw.output&&draw.previous){
   if(overwrite149){++omittedCopies149;omittedBytes149+=uint64_t(d.color.width)*d.color.height*(d.color.pixelFormat==MTLPixelFormatRGBA8Unorm?4:8);}
   else if(const auto known=clearPlan150.Previous(draw);!d.noop&&known){
    d.loadClear150=true;d.clearColor=*known;d.initialClearProducer150=draw.previous->producer;
    ++seededDraws150;omittedBytes150+=uint64_t(d.color.width)*d.color.height*(d.color.pixelFormat==MTLPixelFormatRGBA8Unorm?4:8);
   }else d.previous=impl->Image(l,draw.previous);
  }
  // A no-coverage Fuse copies the existing fused storage, so its model-depth
  // provenance follows that retained storage rather than the unsampled input.
  if(d.noop&&d.output&&d.previous)d.output->sourceModelEpoch=d.previous->sourceModelEpoch;
  // Source no-coverage/cull-both has no fragment samples or writes. Retain
  // actual prior storage, including its undefined-storage state; no clear is invented.
  // Storage follows the immutable version; never replace an image already
  // retained by a later generic UI argument table.
  if(draw.output&&draw.clear){d.raster.viewport={0,0,double(d.color.width),double(d.color.height),0,1};d.world.depthTest=d.world.depthWrite=d.world.stencilTest=d.world.cullEnabled=false;}
  // Preserve this clear's own immutable output and sequence for any reader.
  // The hardware attachment clear needs no shader,uniform,quad or arguments.
  if(attachmentClear150){d.loadClear150=true;++attachmentClears150;l.AddAllocation(d.color);result->impl->draws.push_back(std::move(d));if(tileQA89){const auto&done=result->impl->draws.back();ssaotile89::Prepared(done.qaRow89,done.noop,done.clear,done.loadClear150,done.color,done.z,done.stencil,done.pipeline,bool(done.indices));}continue;} // ssaotile89
  Uniform u{};auto&bytes=frame->publication->matrices->bytes;std::memcpy(&u.view,bytes.data()+3*64,64);std::memcpy(&u.projection,bytes.data()+4*64,64);std::memcpy(&u.inverseProjection,bytes.data()+8*64,64);std::memcpy(&u.fuseInverseProjection,draw.uniforms.inverseProjection.data(),64);for(unsigned i=0;i<64;++i)u.kernel[i]=simd_make_float4(draw.uniforms.samplingKernel[i][0],draw.uniforms.samplingKernel[i][1],draw.uniforms.samplingKernel[i][2],0);for(unsigned i=0;i<12;++i){u.weights[i].x=draw.uniforms.weights[i];u.offsets[i].x=draw.uniforms.offsets[i];}u.directionStrength=draw.clear?simd_make_float4(draw.clearColor[0],draw.clearColor[1],draw.clearColor[2],draw.clearColor[3]):simd_make_float4(draw.uniforms.direction[0],draw.uniforms.direction[1],draw.uniforms.strength,0);
  // Convert Metal attachment coordinates back to the captured source window
  // coordinates for gl_FragCoord and exact texelFetch; private targets are 1:1.
  u.framebuffer=simd_make_float4(draw.output?1.0f:float(logicalWidth)/float(d.color.width),draw.output?1.0f:float(logicalHeight)/float(d.color.height),float(d.color.height),0);
  u.alphaConfig=simd_make_float4(draw.surface.alphaTest.enabled,draw.surface.alphaTest.reference,unsigned(draw.surface.alphaTest.compare),0);
  MTL4ArgumentTableDescriptor* desc=nil;
  if(hoistPrepareDescriptor95&&canonicalPrepareDescriptor95(prepareDescriptor95))desc=prepareDescriptor95;
  else{
   desc=[MTL4ArgumentTableDescriptor new];desc.maxBufferBindCount=3;desc.maxTextureBindCount=desc.maxSamplerStateBindCount=8;desc.initializeBindings=YES;
   if(hoistPrepareDescriptor95&&canonicalPrepareDescriptor95(desc))prepareDescriptor95=desc;
  }
  NSError*error=nil;
  if(desc.initializeBindings&&!desc.supportAttributeStrides){
   if(!result->impl->argumentLifetime92){
    result->impl->argumentLifetime92=[M4SSAOArgumentLifetime92 new];
    Require(result->impl->argumentLifetime92!=nil,"Cannot retain SSAO argument ownership");
    // Same holder must be retained by the lease before reserving a recyclable token.
    l.Retain(result->impl->argumentLifetime92);
   }
   d.arguments=impl->argumentPool92.Acquire(l,desc,result->impl->argumentLifetime92->slots,&error);
  }else{
   // Preserve original allocation for any noncanonical descriptor.
   d.arguments=[l.Device()newArgumentTableWithDescriptor:desc error:&error];
   Require(d.arguments!=nil,"Cannot allocate SSAO original texture table: "+Error(error));
   l.Retain(d.arguments);
  }
  bool modelColor=false,mapColor=false,normalColor=true;NativeDeferredPostprocessEpoch normalEpoch,modelEpoch;
  for(unsigned unit=0;unit<8;++unit){const auto&input=draw.inputs[unit];const auto&s=input.local?input.local->image->sampling:input.actual.object?input.actual.object->sampling:input.actual.defaultSampling;u.swizzle[unit]=simd_make_uint4(s.swizzle[0],s.swizzle[1],s.swizzle[2],s.swizzle[3]);u.depthMode[unit/4][unit%4]=s.depthMode;}
  if(!draw.clear&&!d.noop)ForInputUnits95(draw,[&](unsigned unit){auto&input=draw.inputs[unit];ResolvedSSAOImage image;if(input.local){auto im=impl->Image(l,input.local);d.localInputs.push_back(im);image=Resolve(l,input.local,submission);if(unit==5){Require(input.local->image->format==NativeSSAOFormat::RGB16Float&&bool(im->sourceModelEpoch.actualProducer),"SSAO fused depth requires retained original Fuse storage/provenance");modelEpoch=im->sourceModelEpoch;}}else{Require(bool(resolver),"SSAO genuine GBuffer/stencil resolver is not installed");image=resolver(l,input.actual);}if(unit==0&&draw.program==NativeSSAOProgram::Sample){Require(!input.local,"SSAO normal0 cannot use private effect storage");ValidateModelColorInput(input.actual,image,0,submission);}
   if(unit==1||unit==4){Require(!input.local,"SSAO original model/map depth5 cannot use private effect storage");ValidateDepthInput(input.actual,image,unit==1,submission);}
   if(unit==5)Require(bool(input.local),"SSAO fused depth cannot use a scene/screen substitute");
   Require(image.texture&&image.sampler&&image.owner,"SSAO actual sampler owner/image missing");Require(bool(image.requireReadable),"SSAO sampled image lacks its actual producer readability check");Require(image.texture.textureType==MTLTextureType2D,"SSAO original sampler2D cannot silently sample an unresolved multisample image");if(unit==0&&draw.program==NativeSSAOProgram::Sample)normalEpoch=image.deferredEpoch;if(unit==1)modelEpoch=image.deferredEpoch;if(unit==0&&draw.program==NativeSSAOProgram::Sample)normalColor=!DepthFormat(image.texture.pixelFormat);if(unit==1)modelColor=!DepthFormat(image.texture.pixelFormat);if(unit==4){Require(bool(image.deferredEpoch.actualProducer),"SSAO map depth lacks independent actual producer provenance");mapColor=!DepthFormat(image.texture.pixelFormat);}if(image.flipV)u.flip[unit/4]|=1u<<(unit%4);[d.arguments setTexture:image.texture.gpuResourceID atIndex:unit];[d.arguments setSamplerState:image.sampler.gpuResourceID atIndex:unit];l.AddAllocation(image.texture);l.Retain(image.sampler);d.inputs.push_back(std::move(image));});
  if(!draw.clear&&!d.noop){
   if(draw.program==NativeSSAOProgram::Fuse){Require(bool(modelEpoch.actualProducer),"Original SSAO fuse lacks actual model-depth provenance");if(d.output)d.output->sourceModelEpoch=modelEpoch;}
   if(draw.program==NativeSSAOProgram::Sample){const std::array<NativeDeferredPostprocessEpoch,2> epochs{normalEpoch,modelEpoch};ValidateNativeDeferredModelEpochs(epochs);}
  }
  auto vertices=draw.clear?MakeNativeSSAOTexRect(-1,-1,1,1,0,0,1,1):draw.vertices;auto vb=upload177(vertices.data(),sizeof(vertices)),ub=upload177(&u,sizeof(u));[d.arguments setAddress:ub.gpuAddress atIndex:0];[d.arguments setAddress:vb.gpuAddress atIndex:1];
  if(draw.tiles){
   const auto&tiles=*draw.tiles;
   const bool tileExpected89=!d.noop&&!d.clear;const bool tileProduct89=ssaotile89::Product();const bool tileTry89=tileProduct89&&tileExpected89; // ssaotile89
   ssaotile89::Key tileKey89{};size_t tileMaximum89=0;ssaotile89::Pair pair89; // ssaotile89
   if(d.qaRow89)ssaotile89::TileClock(d.qaRow89); // ssaotile89
   if(tileTry89||d.qaRow89){tileKey89=ssaotile89::MakeKey(l,draw.tiles,frame->sourceDrawFrame,submission);tileMaximum89=l.Device().maxBufferLength;} // ssaotile89
   if(d.qaRow89){ssaotile89::TileBegin(d.qaRow89,tileKey89,tileMaximum89);impl->tileHistory89.Observe(d.qaRow89,draw.tiles,tileKey89,tileMaximum89,tileExpected89);} // ssaotile89
   if(tileTry89)pair89=ssaotile89::Use(impl->tileCache89,l,draw.tiles,tileKey89,tileMaximum89); // ssaotile89
   id<MTLBuffer> instances=nil;ssaotile89::Route tileRoute89=tileProduct89?ssaotile89::StockFallback:ssaotile89::StockBase;unsigned tileRegs89=0; // ssaotile89
   if(pair89.indices&&pair89.instances){d.indices=pair89.indices;d.instanceCount=tiles.instances.size();instances=pair89.instances;tileRoute89=pair89.decision==ssaotile89::Decision::Hit?ssaotile89::DedicatedHit:ssaotile89::DedicatedFresh;tileRegs89=pair89.registrations;}else{ // ssaotile89
   d.indices=Upload(l,tiles.indices.data(),sizeof(tiles.indices));d.instanceCount=tiles.instances.size();
   instances=upload177(tiles.instances.data(),tiles.instances.size()*sizeof(tiles.instances.front())); // ssaotile89
    if(d.qaRow89)tileRegs89=2; // ssaotile89
   } // ssaotile89
   if(d.qaRow89){ssaotile89::Storage(d.qaRow89,tileRoute89,pair89.decision,d.indices,instances,tileRegs89,pair89.allocationAttempts,pair89.createdBytes);if(ssaotile89::Claim(d.qaRow89)){d.qaInstance89=instances;ssaotile89::Proof(d.qaRow89,tiles,d.indices,instances,false);}} // ssaotile89
   [d.arguments setAddress:instances.gpuAddress atIndex:2];
   if(d.qaRow89){ssaotile89::Bound(d.qaRow89,d.arguments,instances.gpuAddress);impl->tileHistory89.Commit(d.qaRow89,draw.tiles,tileKey89);} // ssaotile89
  }
  const bool directDepthEligible=draw.program==NativeSSAOProgram::Sample&&
     (draw.defines.empty()||draw.defines.at("NOFUSE")==1)&&d.color.sampleCount==1&&
     CanonicalSSAODepthSample(u,modelColor,mapColor);
  const bool directDepth=directDepthEligible&&DirectSSAODepthRequested();
  const bool relaxedFragment=draw.program==NativeSSAOProgram::Sample&&!draw.clear&&d.color.sampleCount==1&&RelaxedSSAOFragmentRequested();
  const bool sampleEligible=draw.program==NativeSSAOProgram::Sample&&!draw.clear&&d.color.sampleCount==1;
  const bool projectionEligible=sampleEligible&&(draw.defines.empty()||draw.defines.at("NOFUSE")==1)&&CanonicalSSAOProjection(u);
  unsigned refined=0;
  if(sampleEligible&&!directDepth&&!relaxedFragment){
   unsigned requested=RequestedSSAORefinement();
   const auto& policy=kSSAORefinements[requested];
   if((!policy.projection||projectionEligible)&&(!policy.directDepth||directDepthEligible))refined=requested;
  }

#ifdef RECOIL_METAL4_LIVE_SCENE
  if(directDepth){static const bool reported=[] {LOG("[SSAODirectDepth] canonical depth sampling active");return true;}();(void)reported;}
  if(relaxedFragment){static const bool reported=[] {LOG("[SSAORelaxedFragment] sample fragment only active");return true;}();(void)reported;}
  if(refined){static const bool reported=[&] {LOG("[SSAOProjectionVariant] variant=%u active",refined);return true;}();(void)reported;}
#endif
  const bool blur=draw.program==NativeSSAOProgram::Blur||draw.program==NativeSSAOProgram::BlurComposite;
  const bool eligibleBlur=blur&&!d.clear&&!d.noop&&d.color.sampleCount==1&&!InterventionFastMathEnabled()&&
   draw.inputs[0].local&&!d.inputs.empty()&&d.inputs.front().texture.pixelFormat==MTLPixelFormatRGBA8Unorm&&
   u.swizzle[0].x==0x1903u&&u.swizzle[0].y==0x1904u&&u.swizzle[0].z==0x1905u&&u.swizzle[0].w==0x1906u;
  static const bool requestedBlur=[] {const char* v=std::getenv("BAR_NATIVE_SSAO_BLUR_DIRECT_COLOR");return !v||!*v||std::strcmp(v,"1")==0;}();
  const unsigned blurProfile=eligibleBlur?1u+unsigned(bool(u.flip[0]&1u)):0u;
  if(requestedBlur&&blurProfile){
   static std::atomic<unsigned> reported{0};const unsigned mask=draw.program==NativeSSAOProgram::Blur?1u:2u;
   if(!(reported.fetch_or(mask)&mask))LOG("[SSAOBlurDirect] active program=%u flip=%u",unsigned(draw.program),blurProfile-1);
  }
  d.pipeline=impl->Pipeline(l,draw,d.color.pixelFormat,d.z?d.z.pixelFormat:MTLPixelFormatInvalid,d.stencil?d.stencil.pixelFormat:MTLPixelFormatInvalid,modelColor,mapColor,normalColor,validation,ms,unsigned(d.color.sampleCount),directDepth,relaxedFragment,refined,requestedBlur?blurProfile:0);d.depth=effectstate::Depth(l,d.world,d.stencil?d.stencil.pixelFormat:MTLPixelFormatInvalid);l.Retain(d.pipeline);l.AddAllocation(d.color);if(d.z)l.AddAllocation(d.z);if(d.stencil)l.AddAllocation(d.stencil);if(d.previous)l.AddAllocation(d.previous->texture);result->impl->draws.push_back(std::move(d));
  if(tileQA89){const auto&done=result->impl->draws.back();ssaotile89::Prepared(done.qaRow89,done.noop,done.clear,done.loadClear150,done.color,done.z,done.stencil,done.pipeline,bool(done.indices));} // ssaotile89
 }
#ifdef RECOIL_METAL4_LIVE_SCENE
 if(!impl->reported150&&frame->sourceDrawFrame>=600&&attachmentClears150){
  impl->reported150=true;
  LOG("[NativeSSAO150] frame=%llu draws=%llu attachment_clears=%u omitted_clear_draws=%u seeded_draws=%u omitted_copies=%u omitted_logical_source_bytes=%llu omitted_argument_tables=%u omitted_upload_buffers=%u omitted_upload_bytes=%llu",
   (unsigned long long)frame->sourceDrawFrame,(unsigned long long)frame->draws.size(),attachmentClears150,attachmentClears150,seededDraws150,seededDraws150,(unsigned long long)omittedBytes150,attachmentClears150,attachmentClears150*2,(unsigned long long)(attachmentClears150*(sizeof(Uniform)+sizeof(std::array<std::array<float,4>,6>))));
 }
 if(!impl->reported149&&frame->sourceDrawFrame>=60&&omittedCopies149){
  impl->reported149=true;
  LOG("[NativeSSAO149] frame=%llu draws=%llu omitted_copies=%u omitted_logical_source_bytes=%llu omitted_prior_resolves=%u",
   (unsigned long long)frame->sourceDrawFrame,(unsigned long long)frame->draws.size(),omittedCopies149,(unsigned long long)omittedBytes149,omittedCopies149);
 }
#endif
 if(tileQA89)tileQA89->Finish(ssaotile89::Ptr(result.get()),result->impl->draws.size()); // ssaotile89
 return result;
}
}
