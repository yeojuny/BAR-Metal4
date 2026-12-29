/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "Metal4LocalWideLine.h"
namespace rendering::metal4 {
inline float CalibratedEdge89(const NativeSourceLineInput133& g){
 if(g.sourceKind!=1||g.connectedStipple||g.vertices.empty()||g.segments.empty()||g.segments.size()>512)return 0;
 float w=g.segments[0].width;
 for(auto& s:g.segments)if(s.width!=w||s.stipple)return 0;
 return w;
}
class PanelLines89 {
 const void* context=nullptr;__strong id<MTLDevice> device=nil;
 std::map<unsigned,id<MTLLibrary>> libraries;
 std::map<std::array<uint64_t,5>,id<MTLRenderPipelineState>> pipelines;
 static MTLBlendOperation Equation133(ScreenBlendEquation x){switch(x){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}throw std::runtime_error("Common line blend equation");}
 static MTLBlendFactor Factor133(ScreenBlendFactor x){switch(x){case ScreenBlendFactor::Zero:return MTLBlendFactorZero;case ScreenBlendFactor::One:return MTLBlendFactorOne;case ScreenBlendFactor::SourceAlpha:return MTLBlendFactorSourceAlpha;case ScreenBlendFactor::OneMinusSourceAlpha:return MTLBlendFactorOneMinusSourceAlpha;case ScreenBlendFactor::DestinationAlpha:return MTLBlendFactorDestinationAlpha;case ScreenBlendFactor::OneMinusDestinationAlpha:return MTLBlendFactorOneMinusDestinationAlpha;case ScreenBlendFactor::SourceColor:return MTLBlendFactorSourceColor;case ScreenBlendFactor::OneMinusSourceColor:return MTLBlendFactorOneMinusSourceColor;case ScreenBlendFactor::DestinationColor:return MTLBlendFactorDestinationColor;case ScreenBlendFactor::OneMinusDestinationColor:return MTLBlendFactorOneMinusDestinationColor;case ScreenBlendFactor::SourceAlphaSaturate:return MTLBlendFactorSourceAlphaSaturated;}throw std::runtime_error("Common line blend factor");}
 static MTLColorWriteMask Mask133(unsigned m){return MTLColorWriteMask((m&1?MTLColorWriteMaskRed:0)|(m&2?MTLColorWriteMaskGreen:0)|(m&4?MTLColorWriteMaskBlue:0)|(m&8?MTLColorWriteMaskAlpha:0));}
 id<MTLLibrary> Library(RuntimeLease& lease,unsigned depth,bool mrt,bool combined,double& shaderMs){
  unsigned key=depth|unsigned(mrt)<<2|unsigned(combined)<<3;auto found=libraries.find(key);if(found!=libraries.end())return found->second;
  const auto start=Clock::now();auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;
  options.preprocessorMacros=@{@"COMMON_DEPTH0_133":@(depth&1),@"COMMON_DEPTH1_133":@(depth&2),@"COMMON_MRT133":@(mrt),@"COMMON_COMBINED133":@(combined)};
  NSError* error=nil;auto lib=lease.NewLibraryWithSource(String(std::string(SourceLineMath133)+SourceLineStages133+R"MSL(
vertex CommonOut133 PanelDirect89(uint corner [[vertex_id]],uint segment [[instance_id]],
 device const CommonVertex133* vertices [[buffer(0)]],device const CommonSegment133* segments [[buffer(1)]],
 device const CommonTransform133* transforms [[buffer(2)]],constant CommonRaster133& raster [[buffer(3)]]){
 auto seg=segments[segment];auto line=CommonClip133(segment,vertices,segments,transforms,raster);
 auto out=CommonCorner133(line,seg,raster,corner*2u,0);
 if(line.valid && any(line.pixelA!=line.pixelB)){
  float2 p=corner?line.pixelB:line.pixelA;
  float2 delta89=line.pixelB-line.pixelA;
  float extension89=1.f+0.5f*floor(seg.width+0.5f);
  p+=(corner?1.f:-1.f)*normalize(delta89)*extension89;
  out.position=float4(2*p/raster.target.xy-1.f,corner?out.depthW.w:out.depthW.z,1.f);
 }
 return out;
}
)MSL"+SourceLineFragment133),options,&error);
  Require(lib,"Cannot compile original common line shaders: "+Error(error));libraries.emplace(key,lib);shaderMs+=Milliseconds(start);return lib;
 }
public:
 id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const ScreenBlendState& b,const std::array<bool,4>& mask,MTLPixelFormat format,unsigned samples,bool alphaToCoverage,unsigned depth,bool validation,double& shaderMs,bool mrt=false,bool combined=false,unsigned combinedMask=15){
  if(context!=lease.ContextIdentity()||device!=lease.Device()){pipelines.clear();libraries.clear();context=lease.ContextIdentity();device=lease.Device();}
  Require(depth<=3&&(!combined||mrt)&&samples>=1&&samples<=32&&[lease.Device() supportsTextureSampleCount:samples]&&format!=MTLPixelFormatInvalid,"Common line pipeline family/attachment differs");unsigned m=0;for(unsigned i=0;i<4;++i)if(mask[i])m|=1u<<i;
  const uint64_t blend=uint64_t(b.enabled)|uint64_t(b.sourceColor)<<1|uint64_t(b.destinationColor)<<5|uint64_t(b.sourceAlpha)<<9|uint64_t(b.destinationAlpha)<<13|uint64_t(b.colorEquation)<<17|uint64_t(b.alphaEquation)<<20;
  const std::array<uint64_t,5> key{blend,uint64_t(format),lease.SampleShadingKey(samples),uint64_t(m)|uint64_t(combinedMask)<<4,uint64_t(alphaToCoverage)|uint64_t(depth)<<1|uint64_t(validation)<<3|uint64_t(mrt)<<4|uint64_t(combined)<<5};
  if(auto i=pipelines.find(key);i!=pipelines.end()){lease.Retain(i->second);return i->second;}
  auto lib=Library(lease,depth,mrt,combined,shaderMs);const auto start=Clock::now();auto d=[MTL4RenderPipelineDescriptor new];
  auto vs=[MTL4LibraryFunctionDescriptor new];vs.library=lib;vs.name=@"PanelDirect89";d.vertexFunctionDescriptor=vs;
  auto fs=[MTL4LibraryFunctionDescriptor new];fs.library=lib;fs.name=@"CommonFragmentMain133";d.fragmentFunctionDescriptor=fs;
  d.rasterSampleCount=samples;d.inputPrimitiveTopology=MTLPrimitiveTopologyClassLine;d.alphaToCoverageState=alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;d.options=[MTL4PipelineOptions new];d.options.shaderValidation=ShaderValidationMode(validation);
  for(unsigned i=0;i<(combined?6u:mrt?5u:1u);++i){auto c=d.colorAttachments[i];c.pixelFormat=format;c.blendingState=b.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;c.sourceRGBBlendFactor=Factor133(b.sourceColor);c.destinationRGBBlendFactor=Factor133(b.destinationColor);c.sourceAlphaBlendFactor=Factor133(b.sourceAlpha);c.destinationAlphaBlendFactor=Factor133(b.destinationAlpha);c.rgbBlendOperation=Equation133(b.colorEquation);c.alphaBlendOperation=Equation133(b.alphaEquation);c.writeMask=Mask133(i==5?combinedMask:m);}
  NSError* error=nil;auto p=lease.NewRenderPipeline(d,&error);Require(p,"Cannot compile original common line pipeline: "+Error(error));if(pipelines.size()>=256)pipelines.erase(pipelines.begin());pipelines.emplace(key,p);lease.Retain(p);shaderMs+=Milliseconds(start);return p;
 }
};
}
