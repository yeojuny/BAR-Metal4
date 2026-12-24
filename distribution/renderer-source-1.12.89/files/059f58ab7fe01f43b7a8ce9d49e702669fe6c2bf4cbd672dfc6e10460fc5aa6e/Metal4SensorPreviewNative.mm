/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4SensorPreviewNative.h"
#include "Metal4SensorPreviewBufferCache.h"
#include "NativeSensorPreviewShaders.h"
#include "NativeJammerPreviewShaders.h"
#include "Metal4ScreenNative.h"
#include "Metal4NativeEffectState.h"
#include "JammerSeed87.h"
#include <limits>
#include <string_view>
#import <dispatch/dispatch.h>
#include <bit>
#include <atomic>
#include <chrono>
#include <cstring>
#include <map>
#include <regex>
#include <tuple>
#include <unordered_map>
#include <atomic>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
namespace rendering::metal4 {
namespace {
id<MTLBuffer> PreviewUpload(RuntimeLease& lease,const void* bytes,size_t size)
{
	Require(bytes&&size&&size<=lease.Device().maxBufferLength,"Original Preview buffer exceeds actual device bounds");
	auto value=[lease.Device()newBufferWithBytes:bytes length:size options:MTLResourceStorageModeShared];
	Require(value!=nil,"Cannot allocate actual original Preview buffer");lease.AddAllocation(value);return value;
}
bool PreviewDepth(id<MTLTexture> texture)
{
	return texture&&(texture.pixelFormat==MTLPixelFormatDepth32Float||texture.pixelFormat==MTLPixelFormatDepth32Float_Stencil8||texture.pixelFormat==MTLPixelFormatDepth16Unorm);
}
MTLBlendOperation PreviewEquation(ScreenBlendEquation equation)
{
	switch(equation){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}
	throw std::logic_error("Unknown original Preview blend equation");
}
uint64_t PreviewBlendBits(const ScreenBlendState& blend,const std::array<bool,4>& mask)
{
	return uint64_t(blend.enabled)|uint64_t(blend.sourceColor)<<1|uint64_t(blend.destinationColor)<<5|
		uint64_t(blend.sourceAlpha)<<9|uint64_t(blend.destinationAlpha)<<13|uint64_t(mask[0])<<17|uint64_t(mask[1])<<18|
		uint64_t(mask[2])<<19|uint64_t(mask[3])<<20|uint64_t(blend.colorEquation)<<21|uint64_t(blend.alphaEquation)<<24;
}
const char* PreviewFragmentName(NativeSensorPreviewProgramKind kind)
{
	using K=NativeSensorPreviewProgramKind;
	switch(kind){case K::Mip:return "OriginalPreviewMipFragment";case K::Coverage:return "OriginalPreviewCoverageFragment";case K::Smooth:return "OriginalPreviewSmoothFragment";case K::Sheet:return "OriginalPreviewSheetFragment";case K::Minimap:return "OriginalPreviewMinimapFragment";case K::JammerDisc:return "OriginalPreviewJammerDiscFragment";case K::JammerSheet:return "OriginalPreviewJammerSheetFragment";}
	throw std::logic_error("Unknown original Preview program kind");
}
NSString* PreviewVertexName(bool minimap)
{
	return minimap?@"OriginalPreviewMinimapVertex":@"OriginalPreviewPassVertex";
}
std::span<const NativeSensorPreviewProgramKind> PreviewKinds(bool jammer)
{
	using K=NativeSensorPreviewProgramKind;
	static constexpr std::array jammerKinds{K::JammerDisc,K::Smooth,K::JammerSheet,K::Minimap};
	static constexpr std::array radarKinds{K::Mip,K::Coverage,K::Smooth,K::Sheet,K::Minimap};
	if(jammer)return jammerKinds;
	return radarKinds;
}
struct PreviewLibraryJob {
	__strong MTL4LibraryDescriptor* descriptor=nil;
	__strong id<MTLLibrary> library=nil;
	__strong NSError* error=nil;
};
PreviewLibraryJob MakePreviewLibraryJob(const NativeSensorPreviewProgramSource& source,const std::string& defines,unsigned variant)
{
	PreviewLibraryJob job;
	const auto prefix=defines+"\n#define PREVIEW_MAP_DEPTH_IS_DEPTH "+std::to_string(variant&1u)+
		"\n#define PREVIEW_MODEL_DEPTH_IS_DEPTH "+std::to_string((variant>>1)&1u)+"\n";
	auto d=[MTL4LibraryDescriptor new];d.name=source.jammer?@"Original31657 Jammer four programs":@"Original31657 Preview five programs";
	const auto original=String(prefix+(source.jammer?NativeJammerPreviewShaderSource:NativeSensorPreviewShaderSource));
	d.source=original;
	auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;
	options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;d.options=options;
	job.descriptor=d;
	return job;
}

}
// Isolated opt-in radar preview packed-entry memoization experiment.
// Does not modify the original Coverage shader or public draw topology.
namespace {
bool PackedFlag87(const char* key) {
 const auto* v=std::getenv(key);
 return v&&std::string_view(v)=="1";
}
bool PackedEnabled87(){ static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED87");return yes;}
bool PackedTrace87(){ static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED87_TRACE");return yes;}
// Optional v2 only: schedule the exact v1 source and actual-state PSOs.
// Completion cells own compiler+descriptor; async callbacks never touch a RuntimeLease,
// source registry, renderer pointer, or mutable map.
bool PackedWarmEnabled87(){
 static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED87_ASYNC");return yes;
}
bool PackedWarmTrace87(){
 static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED87_WARM_TRACE");return yes;
}
uint64_t PackedWarmNow87()noexcept{
 return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());
}
struct PackedWarmLibraryCell87 {
 __strong id<MTL4Compiler> compiler=nil;
 __strong MTL4LibraryDescriptor* descriptor=nil;
 __strong id<MTLLibrary> library=nil;
 uint64_t queued=0,finished=0;
 std::atomic<bool> ready{false};
};
struct PackedWarmPipelineCell87{
 __strong id<MTL4Compiler> compiler=nil;
 __strong MTL4RenderPipelineDescriptor* descriptor=nil;
 __strong id<MTLRenderPipelineState> pipeline=nil;
 uint64_t queued=0,finished=0;
 std::atomic<bool> ready{false};
};


// At samples=1 and a full 1:1 viewport, the position is the pixel center.
// No interpolation/filter or altered packing: the original renderer wrote a
// private R32F integer entry. Zero means no contribution (stock discards).
// Runner's exact comparison is against ITS actual bound winner texture,
// using precisely the same GL/native cell and flip as stock PreviewFetch.
constexpr const char PackedLookupSource87[]=R"MSL(
#include <metal_stdlib>
using namespace metal;
fragment float4 RadarR16Value87(float4 position [[position]],
 texture2d<float,access::read> entry [[texture(0)]]) {
 // Preserve even original +0 return, without using packed-value discard rules.
 return float4(entry.read(uint2(position.xy)).r,0,0,1);
}
fragment float4 RadarPackedWinner87(float4 position [[position]],
 texture2d<float,access::read> entry [[texture(0)]]) {
 float v=entry.read(uint2(position.xy)).r;
 if(v<=0.0f)discard_fragment();
 return float4(v,0,0,1);
}
fragment float4 RadarPackedRunner87(float4 position [[position]],
 texture2d<float,access::read> entry [[texture(0)]],
 texture2d<float,access::read> winner [[texture(1)]],
 constant uint4& options [[buffer(4)]]) {
 uint2 native=uint2(position.xy);
 float v=entry.read(native).r;
 if(v<=0.0f)discard_fragment();
 // At the admitted 1:1 target the original fragmentTransform is
 // (1,-1,0,height), so int(sourceFragment.y) = H-1-native.y.
 uint y=(options.x&1u)?native.y:(winner.get_height()-1u-native.y);
 if(winner.read(uint2(native.x,y)).r==v)discard_fragment();
 return float4(v,0,0,1);
}
)MSL";

struct PackedEntry87 {
 bool binaryR16=false;
 std::shared_ptr<const NativeSensorPreviewDraw> draw;
 NativeSensorPreviewUniformBlock normalized{};
 std::shared_ptr<const NativePostprocessImage> winnerOwner;
 uint64_t winnerGeneration=0;
 std::shared_ptr<const NativePostprocessVersion> mipVersion;
 std::shared_ptr<const NativeCUSTextureObject> mipOriginal;
 std::shared_ptr<const NativePostprocessImage> mipAllocation;
 std::shared_ptr<const void> mipStorage;
 __strong id<MTLTexture> mip=nil;
 __strong id<MTLSamplerState> mipSampler=nil;
 __strong id<MTLTexture> contents=nil;
 __strong MTL4RenderPassDescriptor* producerPass=nil;
 // Must be produced first in this exact physical command buffer, not merely
 // prepared first; another command buffer or unexecuted producer falls back.
 mutable uintptr_t encodedCommand=0;
 uint32_t w=0,h=0;
 bool validation=false;
};
bool PackedSnapshotSame87(const NativeBufferSnapshotRef& a,const NativeBufferSnapshotRef& b) {
 if(a==b)return bool(a);
 // Snapshot capture may wrap an identical immutable object/revision twice.
 return a&&b&&a->object==b->object&&a->revision==b->revision&&a->layout==b->layout&&a->bytes==b->bytes;
}
bool PackedPlainR32Texture87(id<MTLTexture> tex,uint32_t w,uint32_t h) {
 if(!tex||!w||!h||tex.width!=w||tex.height!=h||tex.pixelFormat!=MTLPixelFormatR32Float||
    tex.textureType!=MTLTextureType2D||tex.depth!=1||tex.sampleCount!=1||
    tex.mipmapLevelCount!=1||tex.arrayLength!=1||tex.storageMode!=MTLStorageModePrivate||
    tex.parentTexture||tex.buffer||tex.iosurface||tex.heap||tex.isAliasable)return false;
 const auto swizz=tex.swizzle;
 return swizz.red==MTLTextureSwizzleRed;
}
bool PackedOriginalImage87(const PreparedSensorPreviewImage& i,uint32_t w,uint32_t h) {
 return i.version&&i.version->image&&i.version->generation&&i.original&&i.storageOwner&&i.allocation==i.version->image&&
    !i.version->sourceImage&&i.version->image->format==NativePostprocessFormat::R32Float&&
    i.version->image->renderToTexture&&i.version->image->width==w&&i.version->image->height==h&&
    PackedPlainR32Texture87(i.texture,w,h)&&(i.texture.usage&MTLTextureUsageShaderRead)&&bool(i.requireReadable);
}
bool PackedFinite4_87(const std::array<float,4>& v) {
 return std::all_of(v.begin(),v.end(),[](float x){return std::isfinite(x)&&std::abs(x)<=100000000.f;});
}
// Treat an absent source scissor as an admitted full physical scissor only
// when the native raster describes the entire current target. Existing
// admitted scissored draws are unchanged, including any clip. No donor,
// changed-cell count, pass list, owner, or source snapshot is synthesized.
bool FullFieldScissor89(const effectstate::Raster& raster,const SensorPreviewTarget& target) {
 static const bool on=PackedFlag87("BAR_NATIVE_RADAR_FULL_FIELD_PACKED89");
 return on&&raster.scissor.x==0&&raster.scissor.y==0&&
   raster.scissor.width==target.width&&raster.scissor.height==target.height;
}
bool PackedShape87(const NativeSensorPreviewCommand& command,const SensorPreviewTarget& t,
 const NativeSensorPreviewUniformBlock& u,const effectstate::Raster& r,
 unsigned mask,unsigned contents,const std::vector<PreparedSensorPreviewImage>& images) {
 if(!PackedEnabled87()||!command.output||!command.output->image||!command.previous||
    !t.output||!t.requirePreviousReadable||command.output!=t.outputVersion||command.previous!=t.previousVersion||
    command.callin!=NativeSensorPreviewCallin::World||!command.draw)return false;
 const auto& d=*command.draw;
 const auto& p=*d.program.source;
 using K=NativeSensorPreviewProgramKind;using F=ScreenBlendFactor;using E=ScreenBlendEquation;
 if(p.jammer||p.kind!=K::Coverage||p.originalVertexSHA512!="254e77f81bd14c68e95805648d479e8a83c04f4304b6b578a118188c2f4e4e223427ae9baeb5ab21e6ecda044b15d8befca024113fe3766d4ed8279af238aad6"||
    p.originalFragmentSHA512!="a25bcfb6b7a8542cc9cdb58b1feb574e14e1846d74d9360e3fc23286d585d4e29538b3dd17c705728f04f65b2cbe74ca37d75d0f8edd8729cb59a3321e7342c6"||
    u.coverageFlags[0]!=1.f||(u.coverageFlags[1]!=1.f&&u.coverageFlags[1]!=2.f)||
    (!d.surface.scissor&&!FullFieldScissor89(r,t))||d.surface.alphaTest.enabled||d.raster.polygonOffset||d.raster.alphaToCoverage||
    d.raster.depthTest||d.raster.depthClamp||d.raster.cullEnabled||d.raster.lineStipple||
    !d.raster.colorWrite[0]||d.count!=6||!d.storage.snapshot||!d.vertices||
    t.color!=MTLPixelFormatR32Float||t.samples!=1||t.depth!=MTLPixelFormatInvalid||t.stencil!=MTLPixelFormatInvalid||
    !t.width||!t.height||t.logicalWidth!=t.width||t.logicalHeight!=t.height||
    // Integral GL cell coordinates are exactly represented at float32 pixel centers.
    t.width>32768||t.height>32768||t.cameraViewport!=std::array<std::int32_t,4>{0,0,int32_t(t.width),int32_t(t.height)}||
    r.viewport.originX!=0||r.viewport.originY!=0||r.viewport.width!=t.width||r.viewport.height!=t.height||
    r.viewport.znear!=0||r.viewport.zfar!=1||!r.scissor.width||!r.scissor.height||
    r.scissor.x+r.scissor.width>t.width||r.scissor.y+r.scissor.height>t.height||
    !PackedPlainR32Texture87(t.output,t.width,t.height)||!(t.output.usage&MTLTextureUsageRenderTarget)||
    u.fragmentTransform!=std::array<float,4>{1.f,-1.f,0.f,float(t.height)}||
    u.imageOptions[1]>1||!PackedFinite4_87(u.losParams)||!PackedFinite4_87(u.passRect)||!PackedFinite4_87(u.alliedCircle)||
    u.losParams[2]<1||u.losParams[2]>256||u.losParams[2]!=std::floor(u.losParams[2])||
    u.alliedCircle[2]<0||u.alliedCircle[3]<0||u.alliedCircle[3]>=4096||u.alliedCircle[3]!=std::floor(u.alliedCircle[3]))return false;
 const bool runner=u.coverageFlags[1]==2.f;
 if(mask!=(runner?3u:1u)||contents!=mask||images.size()!=(runner?2u:1u)||(u.imageOptions[0]&~mask))return false;
 // These actual fields are generated by the native original shader.
 if(!PackedOriginalImage87(images[0],t.width,t.height)||images[0].texture==t.output)return false;
 if(runner&&(!PackedOriginalImage87(images[1],t.width,t.height)||images[1].texture==t.output))return false;
 const auto& blend=d.surface.blend;
 return blend.enabled&&blend.colorEquation==E::Maximum&&blend.alphaEquation==E::Maximum&&
    blend.sourceColor==F::One&&blend.destinationColor==F::One&&blend.sourceAlpha==F::One&&blend.destinationAlpha==F::One;
}
NativeSensorPreviewUniformBlock PackedNormalized87(NativeSensorPreviewUniformBlock u) {
 // The ONLY two intentional differences between original paired passes:
 // role2 excludes exactly one entry read from winner; perform this in lookup.
 u.coverageFlags[1]=1.f;
 u.imageOptions[0]&=~2u; // role2 winner flip handled by actual lookup.
 return u;
}
bool PackedMatches87(const PackedEntry87& e,const NativeSensorPreviewCommand& command,
 const SensorPreviewTarget& t,const NativeSensorPreviewUniformBlock& u,
 const std::vector<PreparedSensorPreviewImage>& images,bool validation) {
 const auto& a=*e.draw;const auto& b=*command.draw;
 const auto& mip=images[0];
 const bool runner=u.coverageFlags[1]==2.f;
 auto key=PackedNormalized87(u);
 if(e.w!=t.width||e.h!=t.height||e.validation!=validation||
    a.sequence>=b.sequence||a.sourceDrawFrame!=b.sourceDrawFrame||
    a.program.source!=b.program.source||a.program.consumer!=b.program.consumer||
    a.program.samplerUnits[0]!=b.program.samplerUnits[0]||
    a.images[0].effectiveUnit!=b.images[0].effectiveUnit||
    a.first!=b.first||a.count!=b.count||a.raster!=b.raster||
    a.surface.blend!=b.surface.blend||
    a.surface.viewport!=b.surface.viewport||
    a.storage.binding!=b.storage.binding||a.storage.size!=b.storage.size||
    a.storage.offset!=b.storage.offset||a.storageDefinedBytes!=b.storageDefinedBytes||
    !PackedSnapshotSame87(a.vertices,b.vertices)||!PackedSnapshotSame87(a.storage.snapshot,b.storage.snapshot)||
    e.mipVersion!=mip.version||e.mipOriginal!=mip.original||e.mipAllocation!=mip.allocation||
    e.mipStorage!=mip.storageOwner||e.mip!=mip.texture||e.mipSampler!=mip.sampler||
    std::memcmp(&e.normalized,&key,sizeof(key))!=0)return false;
 // Producer's public winning field stays untouched. Runner samples the
 // actual version supplied by stock, from that winner's owner. Never bind
 // the private contribution as the actual terminal winner.
 if(runner){
  const auto& winner=images[1];
  return winner.version->image==e.winnerOwner&&winner.version->generation>=e.winnerGeneration&&
         winner.texture!=e.contents;
 }
 return command.output->image==e.winnerOwner&&command.output->generation>e.winnerGeneration;
}
}

// V2 render-based fused predecessor transport. The public owner is unchanged;
// actual native scalar RTT textures are ShaderRead|RenderTarget, not UAVs.
namespace {
bool FusedEnabled87(){static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED_FUSED87");return yes&&PackedEnabled87();}
bool FirstWinnerEnabled89(){static const bool on=PackedFlag87("BAR_NATIVE_RADAR_FIRST_WINNER89");return on;}
bool FusedTrace87(){static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED_FUSED87_TRACE");return yes;}
// Independent candidate flags; async mode never waits or invokes synchronous
// compiler as recovery. Read only once at process startup.
bool FusedWarmEnabled87(){static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED_FUSED87_ASYNC");return yes;}
bool FusedWarmTrace87(){static const bool yes=PackedFlag87("BAR_QA_RADAR_PACKED_FUSED87_WARM_TRACE");return yes;}


// Only actual *encoded* versions proven to contain +0 or positive integers
// below 2^24 can take the float read/store transport. Never assume that an
// uninitialized texture or a generic R32F producer has this domain.
struct FusedDomain87 {
 std::weak_ptr<const NativePostprocessVersion> version;
 uintptr_t texture=0;
 bool fullZeroSeed=false;
 mutable std::atomic_bool actualEncodedKnown{false};
};
uintptr_t FusedTextureIdentity87(id<MTLTexture> texture){
 return reinterpret_cast<uintptr_t>((__bridge void*)texture);
}
bool FusedBase87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t){
 if(!c.output||!c.output->image||c.output->sourceImage||c.output!=t.outputVersion||
    c.callin!=NativeSensorPreviewCallin::World||!c.output->generation||
    c.output->image->format!=NativePostprocessFormat::R32Float||!c.output->image->renderToTexture||
    c.output->image->width!=t.width||c.output->image->height!=t.height||
    t.color!=MTLPixelFormatR32Float||t.depth!=MTLPixelFormatInvalid||t.stencil!=MTLPixelFormatInvalid||
    t.samples!=1||t.width!=t.logicalWidth||t.height!=t.logicalHeight||
    !t.width||!t.height||t.width>32768||t.height>32768||
    t.cameraViewport!=std::array<int32_t,4>{0,0,int32_t(t.width),int32_t(t.height)}||
    !PackedPlainR32Texture87(t.output,t.width,t.height)||!(t.output.usage&MTLTextureUsageRenderTarget)||
    !c.raster.colorWrite[0])return false;
 return true;
}
bool FusedPriorMatches87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t,
 const std::shared_ptr<FusedDomain87>& previous){
 return previous&&c.previous&&t.previous&&t.previousVersion==c.previous&&
    t.requirePreviousReadable&&c.previous->image==c.output->image&&
    c.previous->generation<c.output->generation&&!c.previous->sourceImage&&
    previous->version.lock()==c.previous&&previous->texture==FusedTextureIdentity87(t.previous)&&
    t.previous!=t.output&&PackedPlainR32Texture87(t.previous,t.width,t.height);
}
bool FusedZeroClear87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t){
 // Observing a genuine encoded full zero clear is sufficient for the
 // positive packed domain. Clear execution itself is NEVER fused/altered.
 return FusedBase87(c,t)&&c.kind==NativeSensorPreviewCommandKind::Clear&&!c.draw&&
    std::all_of(c.clearColor.begin(),c.clearColor.end(),[](float v){return std::bit_cast<uint32_t>(v)==0u;});
}
bool FusedPositiveDraw87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t,
 const NativeSensorPreviewUniformBlock& u,const effectstate::Raster& r){
 // This domain observation also sees original full redraws, which v1
 // intentionally does not cache. It changes no original producer.
 if(!FusedBase87(c,t)||!c.draw||c.kind!=NativeSensorPreviewCommandKind::Draw)return false;
 const auto& d=*c.draw;const auto& p=*d.program.source;
 using K=NativeSensorPreviewProgramKind;using F=ScreenBlendFactor;using E=ScreenBlendEquation;
 if(p.jammer||p.kind!=K::Coverage||
    p.originalVertexSHA512!="254e77f81bd14c68e95805648d479e8a83c04f4304b6b578a118188c2f4e4e223427ae9baeb5ab21e6ecda044b15d8befca024113fe3766d4ed8279af238aad6"||
    p.originalFragmentSHA512!="a25bcfb6b7a8542cc9cdb58b1feb574e14e1846d74d9360e3fc23286d585d4e29538b3dd17c705728f04f65b2cbe74ca37d75d0f8edd8729cb59a3321e7342c6"||
    u.coverageFlags[0]!=1.f||(u.coverageFlags[1]!=1.f&&u.coverageFlags[1]!=2.f)||
    d.surface.alphaTest.enabled||d.raster.polygonOffset||d.raster.alphaToCoverage||
    d.raster.depthTest||d.raster.depthClamp||d.raster.cullEnabled||d.raster.lineStipple||
    !d.raster.colorWrite[0]||d.count!=6||
    !PackedFinite4_87(u.losParams)||!PackedFinite4_87(u.passRect)||!PackedFinite4_87(u.alliedCircle)||
    u.losParams[2]<1||u.losParams[2]>256||u.losParams[2]!=std::floor(u.losParams[2])||
    u.alliedCircle[2]<0||u.alliedCircle[3]<0||u.alliedCircle[3]>=4096||u.alliedCircle[3]!=std::floor(u.alliedCircle[3])||
    u.fragmentTransform!=std::array<float,4>{1.f,-1.f,0.f,float(t.height)}||
    r.viewport.originX!=0||r.viewport.originY!=0||r.viewport.width!=t.width||r.viewport.height!=t.height||
    r.viewport.znear!=0||r.viewport.zfar!=1)return false;
 const auto& blend=d.surface.blend;
 return blend.enabled&&blend.colorEquation==E::Maximum&&blend.alphaEquation==E::Maximum&&
    blend.sourceColor==F::One&&blend.destinationColor==F::One&&blend.sourceAlpha==F::One&&blend.destinationAlpha==F::One;
}

// A single render pass writes every output pixel. The actual immutable prior
// supplies all pixels not touched by the actual admitted original scissor.
// Private per-emitter R32F entry already contains zero outside its original
// geometry/discard region. Vertex shader here creates a full-screen triangle
// only for this complete replacement transport, never changes the original
// circle geometry or its cached contribution.
constexpr const char RadarFusedSource87[]=R"MSL(
#include <metal_stdlib>
using namespace metal;
struct RadarFusedOptions87 { uint4 clip; uint4 extra; };
vertex float4 RadarFusedVertex87(uint vid [[vertex_id]]) {
 const float2 p[3]={float2(-1,-1),float2(3,-1),float2(-1,3)};
 return float4(p[vid],0,1);
}
inline bool RadarInClip87(uint2 p,constant RadarFusedOptions87& o) {
 return p.x>=o.clip.x&&p.y>=o.clip.y&&p.x<o.clip.z&&p.y<o.clip.w;
}
fragment float4 RadarFusedWinner87(float4 pos [[position]],
 texture2d<float,access::read> prior [[texture(0)]],
 texture2d<float,access::read> entry [[texture(1)]],
 constant RadarFusedOptions87& o [[buffer(0)]]) {
 const uint2 xy=uint2(pos.xy);
 const float old=prior.read(xy).r;
 if(!RadarInClip87(xy,o))return float4(old,0,0,1);
 const float v=entry.read(xy).r;
 // Domain proof prevents NaNs, signed zero and fractional values. Choose
 // the old value unless the actual original positive entry is larger.
 return float4(v>old?v:old,0,0,1);
}
fragment float4 RadarFusedRunner87(float4 pos [[position]],
 texture2d<float,access::read> prior [[texture(0)]],
 texture2d<float,access::read> entry [[texture(1)]],
 texture2d<float,access::read> winner [[texture(2)]],
 constant RadarFusedOptions87& o [[buffer(0)]]) {
 const uint2 xy=uint2(pos.xy);
 const float old=prior.read(xy).r;
 if(!RadarInClip87(xy,o))return float4(old,0,0,1);
 const float v=entry.read(xy).r;
 if(v<=old)return float4(old,0,0,1);
 // Exact original role2 comparison, including physical orientation.
 const uint y=(o.extra.x&1u)?xy.y:(winner.get_height()-1u-xy.y);
 if(winner.read(uint2(xy.x,y)).r==v)return float4(old,0,0,1);
 return float4(v,0,0,1);
}
)MSL";
}

namespace {
// Scope proof: this is a *per-generation* seed, not a compound producer.
// We admit only an actual consecutive clear -> mode2 MAX chain. Every
// actual version still has distinct storage, producer receipt and real Store.
struct JammerSeedProof87 {
 std::weak_ptr<const NativePostprocessVersion> output;
 __strong id<MTLTexture> texture=nil;
 uint64_t submission=0,draw=0,sequence=0;
};

bool SeedFlag87(const char* key) {
 const auto* value=std::getenv(key);
 return value&&std::string_view(value)=="1";
}
bool SeedEnabled87() {
 // Deliberately opt-in only. The second flag acknowledges an independent
 // exact raw half pattern probe passed on this GPU/backend/config.
 static const bool enabled=SeedFlag87("BAR_QA_JAMMER_R16_SEED87")&&
    SeedFlag87("BAR_QA_JAMMER_R16_SEED87_PRECISION_OK");
 return enabled;
}
bool SeedTrace87() {
 static const bool enabled=SeedFlag87("BAR_QA_JAMMER_R16_SEED87_TRACE");
 return enabled;
}
bool SeedRoot87(id<MTLTexture> tex,const SensorPreviewTarget& t) {
 if(!tex||tex.pixelFormat!=MTLPixelFormatR16Float||tex.width!=t.width||tex.height!=t.height||
    tex.depth!=1||tex.textureType!=MTLTextureType2D||tex.sampleCount!=1||tex.mipmapLevelCount!=1||
    tex.arrayLength!=1||tex.parentTexture||tex.buffer||tex.iosurface||tex.heap||tex.isAliasable||
    tex.storageMode!=MTLStorageModePrivate)return false;
 const auto swizzle=tex.swizzle;
 return swizzle.red==MTLTextureSwizzleRed&&swizzle.green==MTLTextureSwizzleGreen&&
    swizzle.blue==MTLTextureSwizzleBlue&&swizzle.alpha==MTLTextureSwizzleAlpha;
}
bool SeedTarget87(const NativeSensorPreviewCommand& command,const SensorPreviewTarget& t) {
 if(!command.output||command.callin!=NativeSensorPreviewCallin::World||!command.output->image||
    command.output->sourceImage||!t.outputVersion||t.outputVersion!=command.output||
    t.depth!=MTLPixelFormatInvalid||t.stencil!=MTLPixelFormatInvalid||
    t.color!=MTLPixelFormatR16Float||t.samples!=1||t.logicalWidth!=t.width||t.logicalHeight!=t.height||
    t.cameraViewport!=std::array<std::int32_t,4>{0,0,int32_t(t.width),int32_t(t.height)}||
    !SeedRoot87(t.output,t)||!(t.output.usage&MTLTextureUsageRenderTarget)||
    command.surface.scissor||!command.raster.colorWrite[0])return false;
 const auto& img=*command.output->image;
 const auto& sampler=img.sampler;
 // Original SDF allocator uses exactly LINEAR/LINEAR CLAMP_EDGE R16F.
 return img.renderToTexture&&img.format==NativePostprocessFormat::R16Float&&
    img.width==t.width&&img.height==t.height&&
    sampler.minFilter==NativePostprocessFilter::Linear&&sampler.magFilter==NativePostprocessFilter::Linear&&
    sampler.wrapS==NativePostprocessWrap::ClampEdge&&sampler.wrapT==NativePostprocessWrap::ClampEdge;
}
bool SeedStockDisc87(const NativeSensorPreviewCommand& command,const SensorPreviewTarget& t,
  const effectstate::Raster& raster,size_t actualImages,uint32_t count) {
 const auto* d=command.draw.get();
 using K=NativeSensorPreviewProgramKind;using F=ScreenBlendFactor;using E=ScreenBlendEquation;
 if(!d||!d->program.source||!d->program.source->jammer||d->program.source->kind!=K::JammerDisc||
    d->program.source->originalVertexSHA512!="254e77f81bd14c68e95805648d479e8a83c04f4304b6b578a118188c2f4e4e223427ae9baeb5ab21e6ecda044b15d8befca024113fe3766d4ed8279af238aad6"||
    d->program.source->originalFragmentSHA512!="bdb7558fd4762a3738f9877e00e469d82d184f150a27a2ac2cc2ff96080225b4c70ceed1e95a5603264de67756c2d54c11041d0af6795ff5c961ed070ef6bb60"||
    actualImages||count!=6||!SeedTarget87(command,t)||d->surface.alphaTest.enabled||
    d->raster.alphaToCoverage||d->raster.polygonOffset||
    raster.viewport.originX!=0||raster.viewport.originY!=0||raster.viewport.width!=t.width||raster.viewport.height!=t.height||
    raster.scissor.x!=0||raster.scissor.y!=0||raster.scissor.width!=t.width||raster.scissor.height!=t.height)return false;
 const auto& blend=d->surface.blend;
 const auto& p=d->program.uniforms.discParams;
 // Stock compilation validates exact numeric defines RADAR_CELL_SIZE=32,
 // CIRCLE_SDF_RANGE=128, and finite original program source. Bound actual
 // center/radius to the representable arithmetic domain of distance(). The
 // target extent <=32768 implies fragment coord magnitude <=1048576 elmos.
 // sqrt(max/16) leaves room for both coordinate squares and subtraction.
 const float finiteDistanceBound=std::sqrt(std::numeric_limits<float>::max()/16.f);
 const bool finiteDomain=std::all_of(p.begin(),p.end(),[&](float f){return std::isfinite(f)&&std::abs(f)<=finiteDistanceBound;})&&p[2]>=0.f&&p[3]==2.f&&
    std::all_of(d->program.uniforms.passRect.begin(),d->program.uniforms.passRect.end(),[](float f){return std::isfinite(f);});
 return blend.enabled&&blend.colorEquation==E::Maximum&&blend.alphaEquation==E::Maximum&&
    blend.sourceColor==F::One&&blend.destinationColor==F::One&&blend.sourceAlpha==F::One&&blend.destinationAlpha==F::One&&finiteDomain;
}

// Independent R16F 0/+1 domain. No packed-domain or jammer-chain reuse.
struct RadarR16Domain87 {
 std::weak_ptr<const NativePostprocessVersion> version;
 uintptr_t texture=0;
 bool fullZero=false;
 std::atomic_bool encodedKnown{false};
};
bool RadarR16Enabled87(){
 static const bool on=SeedFlag87("BAR_QA_RADAR_R16_SEED87")&&SeedFlag87("BAR_QA_RADAR_R16_SEED87_PRECISION_OK");
 return on;
}
bool RadarR16ValueEnabled87(){static const bool on=SeedFlag87("BAR_QA_RADAR_R16_VALUE87")&&SeedFlag87("BAR_QA_RADAR_R16_VALUE87_PRECISION_OK");return on;}
bool RadarR16ValueTrace87(){static const bool on=SeedFlag87("BAR_QA_RADAR_R16_VALUE87_TRACE");return on;}
bool RadarR16ValueMatches87(const PackedEntry87& e,const NativeSensorPreviewCommand& command,
 const SensorPreviewTarget& t,const NativeSensorPreviewUniformBlock& u,
 const std::vector<PreparedSensorPreviewImage>& images,bool validation) {
 const auto& a=*e.draw;const auto& b=*command.draw;
 const auto& mip=images[0];
 if(!e.binaryR16||u.coverageFlags[1]!=0.f)return false;
 auto key=u;
 if(e.w!=t.width||e.h!=t.height||e.validation!=validation||
    a.sequence>=b.sequence||a.sourceDrawFrame!=b.sourceDrawFrame||
    a.program.source!=b.program.source||a.program.consumer!=b.program.consumer||
    a.program.samplerUnits[0]!=b.program.samplerUnits[0]||
    a.images[0].effectiveUnit!=b.images[0].effectiveUnit||
    a.first!=b.first||a.count!=b.count||a.raster!=b.raster||
    a.surface.blend!=b.surface.blend||
    a.surface.viewport!=b.surface.viewport||
    a.storage.binding!=b.storage.binding||a.storage.size!=b.storage.size||
    a.storage.offset!=b.storage.offset||a.storageDefinedBytes!=b.storageDefinedBytes||
    !PackedSnapshotSame87(a.vertices,b.vertices)||!PackedSnapshotSame87(a.storage.snapshot,b.storage.snapshot)||
    e.mipVersion!=mip.version||e.mipOriginal!=mip.original||e.mipAllocation!=mip.allocation||
    e.mipStorage!=mip.storageOwner||e.mip!=mip.texture||e.mipSampler!=mip.sampler||
    std::memcmp(&e.normalized,&key,sizeof(key))!=0)return false;
 return command.output->image==e.winnerOwner&&command.output->generation>e.winnerGeneration&&
   e.contents&&e.contents!=t.output&&e.contents!=t.previous;
}
bool RadarR16Trace87(){static const bool on=SeedFlag87("BAR_QA_RADAR_R16_SEED87_TRACE");return on;}
bool RadarR16Base87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t){
 if(!c.output||!c.output->image||c.output->sourceImage||c.output!=t.outputVersion||!c.output->generation||
    c.callin!=NativeSensorPreviewCallin::World||!t.width||!t.height||
    t.width>32768||t.height>32768||t.logicalWidth!=t.width||t.logicalHeight!=t.height||
    t.color!=MTLPixelFormatR16Float||t.samples!=1||t.depth!=MTLPixelFormatInvalid||t.stencil!=MTLPixelFormatInvalid||
    t.cameraViewport!=std::array<int32_t,4>{0,0,int32_t(t.width),int32_t(t.height)}||
    !SeedRoot87(t.output,t)||!(t.output.usage&MTLTextureUsageRenderTarget)||!c.raster.colorWrite[0])return false;
 const auto& i=*c.output->image;
 return i.renderToTexture&&i.format==NativePostprocessFormat::R16Float&&i.width==t.width&&i.height==t.height&&
  i.sampler.minFilter==NativePostprocessFilter::Nearest&&i.sampler.magFilter==NativePostprocessFilter::Nearest&&
  i.sampler.wrapS==NativePostprocessWrap::ClampEdge&&i.sampler.wrapT==NativePostprocessWrap::ClampEdge;
}
bool RadarR16Draw87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t,
 const NativeSensorPreviewUniformBlock& u,const effectstate::Raster& r,unsigned mask,unsigned contents,
 const std::vector<PreparedSensorPreviewImage>& images){
 if(!RadarR16Base87(c,t)||!c.draw||!c.draw->program.source||c.kind!=NativeSensorPreviewCommandKind::Draw)return false;
 const auto& d=*c.draw;const auto& p=*d.program.source;
 using K=NativeSensorPreviewProgramKind;using E=ScreenBlendEquation;using F=ScreenBlendFactor;
 if(p.jammer||p.kind!=K::Coverage||
    p.originalVertexSHA512!="254e77f81bd14c68e95805648d479e8a83c04f4304b6b578a118188c2f4e4e223427ae9baeb5ab21e6ecda044b15d8befca024113fe3766d4ed8279af238aad6"||
    p.originalFragmentSHA512!="a25bcfb6b7a8542cc9cdb58b1feb574e14e1846d74d9360e3fc23286d585d4e29538b3dd17c705728f04f65b2cbe74ca37d75d0f8edd8729cb59a3321e7342c6"||
    u.coverageFlags[0]!=1.f||u.coverageFlags[1]!=0.f||
    d.surface.alphaTest.enabled||d.raster.polygonOffset||d.raster.alphaToCoverage||
    d.raster.depthTest||d.raster.depthClamp||d.raster.cullEnabled||d.raster.lineStipple||
    !d.raster.colorWrite[0]||d.count!=6||!d.storage.snapshot||!d.vertices||
    !PackedFinite4_87(u.losParams)||!PackedFinite4_87(u.passRect)||
    u.losParams[2]<1||u.losParams[2]>256||u.losParams[2]!=std::floor(u.losParams[2])||
    u.fragmentTransform!=std::array<float,4>{1.f,-1.f,0.f,float(t.height)}||
    r.viewport.originX!=0||r.viewport.originY!=0||r.viewport.width!=t.width||r.viewport.height!=t.height||
    r.viewport.znear!=0||r.viewport.zfar!=1||!r.scissor.width||!r.scissor.height||
    r.scissor.x+r.scissor.width>t.width||r.scissor.y+r.scissor.height>t.height||
    mask!=1u||contents!=mask||images.size()!=1||!PackedOriginalImage87(images[0],t.width,t.height)||
    images[0].texture==t.output||images[0].texture==t.previous||images[0].texture.device!=t.output.device||
    images[0].version->image==c.output->image||
    (c.previous&&images[0].version->image==c.previous->image)||
    (u.imageOptions[0]&~mask))return false;
 const auto& b=d.surface.blend;
 return b.enabled&&b.colorEquation==E::Maximum&&b.alphaEquation==E::Maximum&&
    b.sourceColor==F::One&&b.destinationColor==F::One&&b.sourceAlpha==F::One&&b.destinationAlpha==F::One;
}
}
struct PreparedSensorPreviewCommand::Impl {
 // A certified, freshly allocated V1 private donor, still unpublished.
 bool newWinnerTransport89=false;
 std::shared_ptr<RadarR16Domain87> radar16Prior,radar16Current;
 __strong id<MTLRenderPipelineState> radar16Pipeline=nil;
 __strong id<MTL4ArgumentTable> radar16Arguments=nil;

 __strong id<MTLRenderPipelineState> seedPipeline87=nil;
 __strong id<MTL4ArgumentTable> seedArguments87=nil;
 std::shared_ptr<FusedDomain87> fusedPrior87,fusedCurrent87;
 __strong id<MTLRenderPipelineState> fusedPipeline87=nil;
 __strong id<MTL4ArgumentTable> fusedArguments87=nil;
 __strong MTL4RenderPassDescriptor* fusedPass87=nil;
 mutable bool fusedUse87=false;
 std::shared_ptr<PackedEntry87> packedEntry87;
 __strong id<MTLRenderPipelineState> packedLookup87=nil;
 __strong id<MTL4ArgumentTable> packedArguments87=nil;
 bool packedProduce87=false;mutable bool packedUse87=false;
	NativeSensorPreviewCommand source;
	SensorPreviewTarget target;
	std::vector<PreparedSensorPreviewImage> images;
	NativeWorldDrawState state;
	effectstate::Raster raster;
	__strong id<MTLRenderPipelineState> pipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTL4ArgumentTable> arguments=nil;
	__strong MTL4RenderPassDescriptor* pass=nil;
	std::unique_ptr<PreparedScreenFrame> clear;
	uint32_t first=0,count=0;
	mutable bool encoded=false;
};
PreparedSensorPreviewCommand::PreparedSensorPreviewCommand():impl(std::make_unique<Impl>()){}
PreparedSensorPreviewCommand::~PreparedSensorPreviewCommand()=default;
bool PreparedSensorPreviewCommand::Empty()const{return !impl->count&&!impl->clear;}
bool PreparedSensorPreviewCommand::IsTarget()const{return bool(impl->source.output);}
bool PreparedSensorPreviewCommand::Encoded()const{return impl->encoded;}
std::shared_ptr<const NativePostprocessVersion> PreparedSensorPreviewCommand::OutputVersion()const{return impl->source.output;}
void PreparedSensorPreviewCommand::EncodeDependencies(id<MTL4CommandBuffer> command)const
{
	for(const auto& image:impl->images)if(image.encodeDependencies)image.encodeDependencies(command);
}
void PreparedSensorPreviewCommand::DidComplete()const
{
	for(const auto& image:impl->images)if(image.didComplete)image.didComplete();
}
void PreparedSensorPreviewCommand::Encode(id<MTL4RenderCommandEncoder> encoder)const
{
	Require(encoder!=nil,"Original Preview lacks an actual attachment encoder");
	if(impl->clear){impl->clear->Encode(encoder);return;}
	if(!impl->count)return;
	for(const auto& image:impl->images)if(image.requireReadable)image.requireReadable();
	if(impl->fusedUse87){
		// Actual original dependencies were retained and checked. This pass
		// writes each physical pixel exactly once, with clip in the fragment.
		auto raster=impl->raster;raster.scissor={0,0,impl->target.width,impl->target.height};
		effectstate::RasterState(encoder,impl->state,raster);
		[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
		[encoder setRenderPipelineState:impl->fusedPipeline87];
		[encoder setArgumentTable:impl->fusedArguments87 atStages:MTLRenderStageFragment];
		[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
		
		return;
	}

	effectstate::RasterState(encoder,impl->state,impl->raster);
	[encoder setCullMode:MTLCullModeNone];[encoder setDepthStencilState:impl->depth];
	[encoder setRenderPipelineState:impl->packedUse87?impl->packedLookup87:impl->pipeline];
	[encoder setArgumentTable:impl->packedUse87?impl->packedArguments87:impl->arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
	[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:impl->first vertexCount:impl->count];
}
void PreparedSensorPreviewCommand::EncodeTarget(id<MTL4CommandBuffer> command)const
{
	Require(command!=nil&&IsTarget()&&impl->pass&&!impl->encoded,"Original Preview target is absent or was encoded twice");
	EncodeDependencies(command);
		// Ready means actual prior generation has encoded the known scalar
	// domain and v1 already produced this exact packed-entry texture in the
	// SAME physical command buffer. Otherwise retain complete original copy.
	const uintptr_t fusedCommand87=reinterpret_cast<uintptr_t>((__bridge void*)command);
	impl->fusedUse87=FusedEnabled87()&&impl->fusedPipeline87&&impl->fusedArguments87&&impl->fusedPass87&&
		impl->fusedCurrent87&&impl->fusedPrior87&&impl->fusedPrior87->actualEncodedKnown.load(std::memory_order_acquire)&&
		impl->packedEntry87&&!impl->packedProduce87&&impl->packedEntry87->encodedCommand==fusedCommand87;

 const bool radar16Use=impl->radar16Pipeline&&impl->radar16Arguments&&impl->radar16Prior&&impl->radar16Current&&
  impl->radar16Prior->encodedKnown.load(std::memory_order_acquire)&&!impl->fusedUse87&&!impl->seedPipeline87;
 if(radar16Use)impl->pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
 // Defer the public copy only for an actual, independently allocated
 // first role1 with a proven prior domain. Start the private producer
 // on this command as before, never read the uninitialized public output;
 // if its physical encoding is not witnessed, run the original copy.
 const bool deferFirst89=impl->newWinnerTransport89&&!radar16Use&&impl->fusedPrior87&&
    impl->fusedCurrent87&&impl->fusedPipeline87&&impl->fusedArguments87&&impl->fusedPass87&&
    impl->target.previous&&impl->target.requirePreviousReadable&&
    impl->fusedPrior87->actualEncodedKnown.load(std::memory_order_acquire)&&
    impl->packedProduce87&&impl->packedEntry87&&impl->packedEntry87->encodedCommand==0;
 bool privateEndedHere89=false;
 const auto originalCopy89=[&](){
 auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot preserve actual Preview target previous generation");
		[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
		[copy copyFromTexture:impl->target.previous toTexture:impl->target.output];
		[copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];
 };
 if(impl->target.previous){
  if(impl->target.requirePreviousReadable)impl->target.requirePreviousReadable();
  if(!impl->fusedUse87&&!impl->seedPipeline87&&!radar16Use&&!deferFirst89){
   originalCopy89();
 }
	}
		// This private producer does not represent an original image version.
	// Keep the actual ordinal/previous copy/public Store of the caller
	// intact; the sole extra op is this private exact per-emitter field.
	const uintptr_t packedCommand87=reinterpret_cast<uintptr_t>((__bridge void*)command);
	if(impl->packedEntry87&&impl->packedProduce87){
		auto& entry=*impl->packedEntry87;
		for(const auto& image:impl->images)if(image.requireReadable)image.requireReadable();
		auto privateEncoder=[command renderCommandEncoderWithDescriptor:entry.producerPass];
		if(privateEncoder){
			[privateEncoder barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
			auto originalRaster=impl->raster;
			originalRaster.scissor={0,0,entry.w,entry.h};
			effectstate::RasterState(privateEncoder,impl->state,originalRaster);
			[privateEncoder setCullMode:MTLCullModeNone];[privateEncoder setDepthStencilState:impl->depth];
			// The actual certified original winner draw, unmodified.
			[privateEncoder setRenderPipelineState:impl->pipeline];
			[privateEncoder setArgumentTable:impl->arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
			[privateEncoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:impl->first vertexCount:impl->count];
			[privateEncoder barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
			[privateEncoder endEncoding];
			entry.encodedCommand=packedCommand87;privateEndedHere89=true;
		}
	}
 if(deferFirst89){
  // Only after the private fragment->later stages DEVICE barrier and encoder
  // end, in this exact EncodeTarget on this actual command, select the public
  // transport. A missing private encoder or proof gets the intact old copy.
  impl->fusedUse87=privateEndedHere89&&impl->packedEntry87->encodedCommand==fusedCommand87;
  if(!impl->fusedUse87)originalCopy89();
 }
	impl->packedUse87=impl->packedEntry87&&impl->packedEntry87->encodedCommand==packedCommand87&&impl->packedLookup87&&impl->packedArguments87;
	if(RadarR16ValueTrace87()&&impl->packedEntry87&&impl->packedEntry87->binaryR16){
  const auto& c=impl->source;
  std::fprintf(stderr,"[RadarR16Value87] draw=%llu seq=%llu image=%llu gen=%llu producer=%d producerReady=%d use=%d bytes=%zu\n",
    (unsigned long long)c.sourceDrawFrame,(unsigned long long)c.sequence,(unsigned long long)c.output->image->object,
    (unsigned long long)c.output->generation,int(impl->packedProduce87),int(impl->packedEntry87->encodedCommand==packedCommand87),int(impl->packedUse87),size_t(impl->packedEntry87->contents.allocatedSize));
 }
 if(PackedTrace87()&&impl->packedEntry87&&!impl->packedEntry87->binaryR16){
		std::fprintf(stderr,"[RadarPacked87] draw=%llu seq=%llu image=%llu gen=%llu role=%d producer=%d producerReady=%d use=%d bytes=%zu\n",
			(unsigned long long)impl->source.sourceDrawFrame,(unsigned long long)impl->source.sequence,
			(unsigned long long)impl->source.output->image->object,(unsigned long long)impl->source.output->generation,
			int(impl->source.draw->program.uniforms.coverageFlags[1]),int(impl->packedProduce87),int(impl->packedEntry87->encodedCommand==packedCommand87),
			int(impl->packedUse87),size_t(impl->packedEntry87->contents.allocatedSize));
	}

 auto encoder=[command renderCommandEncoderWithDescriptor:(impl->fusedUse87?impl->fusedPass87:impl->pass)];Require(encoder!=nil,"Cannot open actual original Preview float target");
	[encoder barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
 if(impl->seedPipeline87){
  Require(impl->target.previous&&impl->seedArguments87&&impl->depth,"QA seed lacks its retained prior/arguments/depth state");
  jammerseed87::Encode(encoder,impl->seedPipeline87,impl->seedArguments87,impl->depth,impl->target.width,impl->target.height);
 }
 if(radar16Use)jammerseed87::Encode(encoder,impl->radar16Pipeline,impl->radar16Arguments,impl->depth,impl->target.width,impl->target.height);
	Encode(encoder);
	[encoder barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
	[encoder endEncoding];impl->encoded=true;
	 if(SeedTrace87()&&impl->source.draw&&impl->source.draw->program.source->jammer&&
    impl->source.draw->program.source->kind==NativeSensorPreviewProgramKind::JammerDisc&&
    impl->source.draw->program.uniforms.discParams[3]==2.f){
  const auto& v=impl->source;
  std::fprintf(stderr,"[JammerR16Seed87] draw=%llu seq=%llu image=%llu prev=%llu out=%llu seeded=%d\n",
   (unsigned long long)v.sourceDrawFrame,(unsigned long long)v.sequence,(unsigned long long)v.output->image->object,
   (unsigned long long)(v.previous?v.previous->generation:0),(unsigned long long)v.output->generation,
   int(impl->seedPipeline87!=nil));
 }
 if(impl->radar16Current){
  const bool known=impl->radar16Current->fullZero||(impl->radar16Prior&&impl->radar16Prior->encodedKnown.load(std::memory_order_acquire));
  impl->radar16Current->encodedKnown.store(known,std::memory_order_release);
  if(RadarR16Trace87()){
   const auto& c=impl->source;
   std::fprintf(stderr,"[RadarR16Seed87] draw=%llu seq=%llu image=%llu prev=%llu out=%llu clear=%d known=%d seeded=%d bytes=%llu\n",
    (unsigned long long)c.sourceDrawFrame,(unsigned long long)c.sequence,(unsigned long long)c.output->image->object,
    (unsigned long long)(c.previous?c.previous->generation:0),(unsigned long long)c.output->generation,
    int(bool(impl->clear)),int(known),int(radar16Use),(unsigned long long)(radar16Use?uint64_t(impl->target.width)*impl->target.height*2:0));
  }
 }
if(impl->fusedCurrent87){
		impl->fusedCurrent87->actualEncodedKnown.store(impl->fusedCurrent87->fullZeroSeed||
			(impl->fusedPrior87&&impl->fusedPrior87->actualEncodedKnown.load(std::memory_order_acquire)),std::memory_order_release);
	}
	if(FusedTrace87()&&impl->fusedUse87){
		const auto& c=impl->source;
		std::fprintf(stderr,"[RadarFused87] draw=%llu seq=%llu image=%llu prev=%llu out=%llu role=%d use=1 skippedBlits=1 bytes=%llu\n",
		   (unsigned long long)c.sourceDrawFrame,(unsigned long long)c.sequence,
		   (unsigned long long)c.output->image->object,(unsigned long long)c.previous->generation,
		   (unsigned long long)c.output->generation,int(c.draw->program.uniforms.coverageFlags[1]),
		   (unsigned long long)impl->target.width*impl->target.height*4);
	}

}
struct SensorPreviewGPU::Impl {
 std::map<uint64_t,std::shared_ptr<RadarR16Domain87>> radar16Domains;
 __strong id<MTLLibrary> radar16Library=nil;
 std::map<MTLShaderValidation,id<MTLRenderPipelineState>> radar16Pipelines;
 bool radar16CompilerFailed=false;
 void ObserveRadar16(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t,bool fullZero,bool preserves,
  std::shared_ptr<RadarR16Domain87>& prior,std::shared_ptr<RadarR16Domain87>& current){
  if(!RadarR16Enabled87()||!c.output||!c.output->image)return;
  for(auto i=radar16Domains.begin();i!=radar16Domains.end();)
   if(i->second->version.expired())i=radar16Domains.erase(i);else ++i;
  const auto key=c.output->image->object;
  auto found=radar16Domains.find(key);
  auto prev=found==radar16Domains.end()?std::shared_ptr<RadarR16Domain87>{}:found->second;
  if(found!=radar16Domains.end())radar16Domains.erase(found);
  if(!RadarR16Base87(c,t))return;
  const bool match=prev&&c.previous&&t.previous&&t.previousVersion==c.previous&&!c.previous->sourceImage&&
    c.previous->image==c.output->image&&c.previous->generation!=std::numeric_limits<uint64_t>::max()&&
    c.output->generation==c.previous->generation+1&&prev->version.lock()==c.previous&&
    prev->texture==FusedTextureIdentity87(t.previous)&&t.previous!=t.output&&t.previous.device==t.output.device&&
    t.requirePreviousReadable&&SeedRoot87(t.previous,t)&&(t.previous.usage&MTLTextureUsageShaderRead);
  if(!fullZero&&(!preserves||!match))return;
  auto record=std::make_shared<RadarR16Domain87>();record->version=c.output;
  record->texture=FusedTextureIdentity87(t.output);record->fullZero=fullZero;
  radar16Domains.insert_or_assign(key,record);current=record;if(!fullZero)prior=prev;
 }
 JammerSeedProof87 seedKnown87;
 __strong id<MTLLibrary> seedLibrary87=nil;
 std::map<MTLShaderValidation,id<MTLRenderPipelineState>> seedPipelines87;
 bool seedCompilerFailed87=false;
	struct Libraries {std::array<id<MTLLibrary>,4> variants{};bool modelDepth=false;};
	struct Program {NativeSensorPreviewProgramSource source;std::shared_ptr<const Libraries> libraries;};
	std::map<std::string,std::weak_ptr<const Libraries>> libraries;
	std::unordered_map<const void*,std::weak_ptr<const Program>> programs;
	using Key=std::tuple<const Libraries*,NativeSensorPreviewProgramKind,unsigned,unsigned,MTLPixelFormat,unsigned,bool,uint64_t,bool>;
	struct Pipeline {std::weak_ptr<const Libraries> owner;__strong id<MTLRenderPipelineState> value=nil;};
	std::map<Key,Pipeline> pipelines;
// Only per-source-submission scratch, never an engine resource cache.
// If actual allocated footprint exceeds the byte budget, stock is retained.
 const RuntimeLease* packedLease87=nullptr;
 uint64_t packedSubmission87=0,packedFrame87=0;
 size_t packedBytes87=0;
 std::vector<std::shared_ptr<PackedEntry87>> packedEntries87;
 // Latest actual domain proof per original image. Weak version ownership
 // and exact previous identity prevent reuse across unrelated generations.
 // Prepared commands retain only immediately needed proofs, not history.
 std::map<uint64_t,std::shared_ptr<FusedDomain87>> fusedDomains87;
 __strong id<MTLLibrary> fusedLibrary87=nil;
 std::map<std::pair<bool,bool>,id<MTLRenderPipelineState>> fusedPipelines87;
 bool fusedCompileFailed87=false;
 // Separate asynchronous owner for V2's dedicated vertex and fragment
 // library. V1's warm library/PSOs and callback owners remain untouched.
 const Runtime* fusedWarmContext87=nullptr;
 __strong id<MTLDevice> fusedWarmDevice87=nil;
 __strong id<MTL4Compiler> fusedWarmCompiler87=nil;
 __strong id<MTL4CompilerTask> fusedWarmLibraryTask87=nil;
 std::shared_ptr<PackedWarmLibraryCell87> fusedWarmLibrary87;
 bool fusedWarmLibraryAttempt87=false,fusedWarmPendingLogged87=false;
 struct FusedPendingPipeline87 {
  __strong id<MTLLibrary> library=nil;
  std::shared_ptr<PackedWarmPipelineCell87> result;
  __strong id<MTL4CompilerTask> task=nil;
  bool failureLogged=false;
 };
 std::map<std::pair<bool,bool>,FusedPendingPipeline87> fusedWarmPSOs87;
 void ResetFusedWarm87()noexcept{
  // No wait/cancel. Completion owns compiler, descriptor and its own cell.
  // Old cells are detached from this owner and can never reinsert/adopt.
  fusedWarmPSOs87.clear();fusedWarmLibraryTask87=nil;fusedWarmLibrary87.reset();
  fusedWarmLibraryAttempt87=false;fusedWarmPendingLogged87=false;
  fusedWarmContext87=nullptr;fusedWarmDevice87=nil;fusedWarmCompiler87=nil;
 }
 bool FusedWarmIdentity87(RuntimeLease& lease)const noexcept{
  return fusedWarmContext87==lease.ContextIdentity()&&fusedWarmDevice87==lease.Device()&&
         fusedWarmCompiler87==lease.Compiler();
 }
 void EnsureFusedWarmContext87(RuntimeLease& lease)noexcept{
  if(!FusedWarmEnabled87()||FusedWarmIdentity87(lease))return;
  ResetFused87(); // drops only V2 optional library/tasks/domain map, not V1/public storage
  fusedWarmContext87=lease.ContextIdentity();fusedWarmDevice87=lease.Device();fusedWarmCompiler87=lease.Compiler();
  if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] context-reset ns=%llu\n",(unsigned long long)PackedWarmNow87());
 }
 MTL4LibraryDescriptor* FusedLibraryDescriptor87(){
  auto ld=[MTL4LibraryDescriptor new];ld.name=@"QA Radar own-generation fused predecessor";
  ld.source=[NSString stringWithUTF8String:RadarFusedSource87];
  auto math=[MTLCompileOptions new];math.mathMode=MTLMathModeSafe;
  math.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ld.options=math;
  return ld;
 }
 void QueueFusedLibrary87(RuntimeLease& lease)noexcept{
  if(!FusedWarmEnabled87()||!FusedEnabled87())return;
  EnsureFusedWarmContext87(lease);
  if(fusedLibrary87||fusedWarmLibraryAttempt87||fusedCompileFailed87)return;
  fusedWarmLibraryAttempt87=true;
  try {
   auto q=std::make_shared<PackedWarmLibraryCell87>();
   q->compiler=lease.Compiler();q->descriptor=FusedLibraryDescriptor87();q->queued=PackedWarmNow87();
   if(!q->compiler||!q->descriptor){fusedCompileFailed87=true;return;}
   auto task=[q->compiler newLibraryWithDescriptor:q->descriptor completionHandler:^(id<MTLLibrary> lib,NSError*){
    q->library=lib;q->finished=PackedWarmNow87();q->ready.store(true,std::memory_order_release);
   }];
   if(!task){fusedCompileFailed87=true;return;}
   fusedWarmLibrary87=std::move(q);fusedWarmLibraryTask87=task;
   if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] queue-library queued_ns=%llu return_ns=%llu\n",
    (unsigned long long)fusedWarmLibrary87->queued,(unsigned long long)PackedWarmNow87());
  }catch(...){fusedCompileFailed87=true;}
 }
 bool AdoptFusedLibrary87(RuntimeLease& lease,uint64_t frame){
  if(!FusedWarmEnabled87())return false;
  EnsureFusedWarmContext87(lease);
  if(fusedLibrary87)return true;
  QueueFusedLibrary87(lease);
  if(fusedCompileFailed87||!fusedWarmLibrary87)return false;
  auto q=fusedWarmLibrary87;
  if(!q->ready.load(std::memory_order_acquire)){
   if(FusedWarmTrace87()&&!fusedWarmPendingLogged87){
    fusedWarmPendingLogged87=true;
    std::fprintf(stderr,"[RadarFusedWarm87] pending-library-fallback draw=%llu ns=%llu\n",
      (unsigned long long)frame,(unsigned long long)PackedWarmNow87());
   }
   return false;
  }
  if(!FusedWarmIdentity87(lease)||q->compiler!=lease.Compiler()||!q->library||q->library.device!=lease.Device()){
   fusedCompileFailed87=true;
   if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] fail-library-fallback draw=%llu\n",(unsigned long long)frame);
   return false;
  }
  try{
   lease.RegisterShaderSource(q->library,q->descriptor);
   fusedLibrary87=q->library;lease.Retain(fusedLibrary87);
  }catch(...){fusedLibrary87=nil;fusedCompileFailed87=true;return false;}
  if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] adopt-library draw=%llu queued_ns=%llu done_ns=%llu adopt_ns=%llu\n",
   (unsigned long long)frame,(unsigned long long)q->queued,(unsigned long long)q->finished,(unsigned long long)PackedWarmNow87());
  fusedWarmLibraryTask87=nil;fusedWarmLibrary87.reset();return true;
 }
 bool PollFusedPipeline87(RuntimeLease& lease,std::pair<bool,bool> key,uint64_t frame,
  id<MTLRenderPipelineState> __strong& pipeline) {
  pipeline=nil;
  if(!FusedWarmEnabled87())return false;
  auto at=fusedWarmPSOs87.find(key);if(at==fusedWarmPSOs87.end())return false;
  auto& pending=at->second;
  if(pending.library!=fusedLibrary87){
   fusedWarmPSOs87.erase(at);return false;
  }
  if(!pending.result||!pending.result->ready.load(std::memory_order_acquire))return true;
  const auto& cell=*pending.result;
  if(!FusedWarmIdentity87(lease)||cell.compiler!=lease.Compiler()||!cell.pipeline||
     cell.pipeline.device!=lease.Device()||pending.library!=fusedLibrary87){
   if(FusedWarmTrace87()&&!pending.failureLogged){
    pending.failureLogged=true;std::fprintf(stderr,"[RadarFusedWarm87] fail-pipeline-fallback draw=%llu role=%u\n",
     (unsigned long long)frame,unsigned(key.first)+1);
   }
   return true; // No synchronous retry.
  }
  pipeline=cell.pipeline;
  try{fusedPipelines87.emplace(key,pipeline);lease.Retain(pipeline);}
  catch(...){fusedPipelines87.erase(key);pipeline=nil;return true;}
  if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] adopt-pipeline draw=%llu role=%u queued_ns=%llu done_ns=%llu adopt_ns=%llu\n",
    (unsigned long long)frame,unsigned(key.first)+1,(unsigned long long)cell.queued,
    (unsigned long long)cell.finished,(unsigned long long)PackedWarmNow87());
  fusedWarmPSOs87.erase(at);return true;
 }
 void QueueFusedPipeline87(RuntimeLease& lease,std::pair<bool,bool> key,
  MTL4RenderPipelineDescriptor* verified,uint64_t frame)noexcept {
  if(!FusedWarmIdentity87(lease)||!verified||!fusedLibrary87||fusedWarmPSOs87.find(key)!=fusedWarmPSOs87.end())return;
  try{
   auto q=std::make_shared<PackedWarmPipelineCell87>();q->compiler=lease.Compiler();
   q->descriptor=[verified copy];q->queued=PackedWarmNow87();
   if(!q->compiler||!q->descriptor){fusedCompileFailed87=true;return;}
   auto& pending=fusedWarmPSOs87[key];pending.library=fusedLibrary87;pending.result=q;
   auto task=[q->compiler newRenderPipelineStateWithDescriptor:q->descriptor compilerTaskOptions:nil
    completionHandler:^(id<MTLRenderPipelineState> result,NSError*){
     q->pipeline=result;q->finished=PackedWarmNow87();q->ready.store(true,std::memory_order_release);
    }];
   pending.task=task;
   if(!task){pending.result.reset();return;}
   if(FusedWarmTrace87())std::fprintf(stderr,"[RadarFusedWarm87] queue-pipeline draw=%llu role=%u queued_ns=%llu return_ns=%llu\n",
    (unsigned long long)frame,unsigned(key.first)+1,(unsigned long long)q->queued,(unsigned long long)PackedWarmNow87());
  }catch(...){fusedCompileFailed87=true;}
 }

 void ResetFused87(){
  ResetFusedWarm87();
  fusedDomains87.clear();fusedLibrary87=nil;fusedPipelines87.clear();fusedCompileFailed87=false;
 }
 void ObserveFused87(const NativeSensorPreviewCommand& c,const SensorPreviewTarget& t,
   bool fullZero,bool preserves,std::shared_ptr<FusedDomain87>& predecessor,
   std::shared_ptr<FusedDomain87>& current){
  if(!FusedEnabled87()||!c.output||!c.output->image)return;
  // Remove expired exact version proofs without keeping old image storage.
  for(auto i=fusedDomains87.begin();i!=fusedDomains87.end();)
    if(i->second->version.expired())i=fusedDomains87.erase(i);else ++i;
  const auto object=c.output->image->object;
  auto known=fusedDomains87.find(object);
  auto prior=known==fusedDomains87.end()?std::shared_ptr<FusedDomain87>{}:known->second;
  if(!FusedBase87(c,t)||(!fullZero&&(!preserves||!FusedPriorMatches87(c,t,prior)))){
   if(known!=fusedDomains87.end())fusedDomains87.erase(known);
   return;
  }
  auto record=std::make_shared<FusedDomain87>();
  record->version=c.output;record->texture=FusedTextureIdentity87(t.output);record->fullZeroSeed=fullZero;
  // Prepared alone never means readable/known. An original/fused encode
  // later sets this exact record only after endEncoding.
  fusedDomains87.insert_or_assign(object,record);
  if(!fullZero)predecessor=std::move(prior);
  current=std::move(record);
 }
 id<MTLRenderPipelineState> FusedPipeline87(RuntimeLease& lease,bool runner,bool validation,uint64_t sourceFrame,double& ms){
  if(FusedWarmEnabled87())EnsureFusedWarmContext87(lease);
  if(fusedCompileFailed87)return nil;
  const auto key=std::make_pair(runner,validation);
  if(auto pos=fusedPipelines87.find(key);pos!=fusedPipelines87.end()){lease.Retain(pos->second);return pos->second;}
  NSError* error=nil;const auto start=Clock::now();
  if(FusedWarmEnabled87()){
   id<MTLRenderPipelineState> __strong ready=nil;
   if(PollFusedPipeline87(lease,key,sourceFrame,ready))return ready;
   if(!AdoptFusedLibrary87(lease,sourceFrame))return nil;
  }else{
   if(!fusedLibrary87)fusedLibrary87=lease.NewLibrary(FusedLibraryDescriptor87(),&error);
   if(!fusedLibrary87){fusedCompileFailed87=true;return nil;}
  }
  auto descriptor=[MTL4RenderPipelineDescriptor new];
  auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
  vertex.library=fusedLibrary87;vertex.name=@"RadarFusedVertex87";
  fragment.library=fusedLibrary87;fragment.name=runner?@"RadarFusedRunner87":@"RadarFusedWinner87";
  descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
  descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=1;
  descriptor.alphaToCoverageState=MTL4AlphaToCoverageStateDisabled;
  auto a=descriptor.colorAttachments[0];a.pixelFormat=MTLPixelFormatR32Float;
  a.blendingState=MTL4BlendStateDisabled;a.writeMask=MTLColorWriteMaskRed;
  auto opts=[MTL4PipelineOptions new];opts.shaderValidation=ShaderValidationMode(validation);descriptor.options=opts;
  if(FusedWarmEnabled87()){
   QueueFusedPipeline87(lease,key,descriptor,sourceFrame);
   return nil; // Do not synchronously compile if the optional task is pending/failed.
  }
  auto pipeline=lease.NewRenderPipeline(descriptor,&error,false);
  if(!pipeline){fusedCompileFailed87=true;if(FusedTrace87())std::fprintf(stderr,"[RadarFused87] pipeline unavailable; original predecessor blit retained: %s\n",Error(error).c_str());return nil;}
  fusedPipelines87.emplace(key,pipeline);lease.Retain(pipeline);ms+=Milliseconds(start);return pipeline;
 }

 __strong id<MTLLibrary> packedLookupLibrary87=nil;
 using PackedPipelineKey87=std::tuple<const Libraries*,bool,bool,uint64_t>;
 std::map<PackedPipelineKey87,Pipeline> packedPipelines87;
 std::map<PackedPipelineKey87,Pipeline> radarValuePipelines;
 __strong id<MTLLibrary> radarValueLibrary=nil;
 const Runtime* radarValueContext=nullptr;
 __strong id<MTLDevice> radarValueDevice=nil;
 bool radarValueFailed=false;
 uint64_t radarValueSubmission=0,radarValueFrame=0;
 size_t radarValueBytes=0;
 std::vector<std::shared_ptr<PackedEntry87>> radarValueEntries;
 void ResetRadarValue(){
  radarValueEntries.clear();radarValueBytes=0;radarValueSubmission=radarValueFrame=0;
  radarValuePipelines.clear();radarValueLibrary=nil;radarValueFailed=false;radarValueContext=nullptr;radarValueDevice=nil;
 }
 void RadarValueScope(RuntimeLease& lease,uint64_t frame){
  if(radarValueContext!=lease.ContextIdentity()||radarValueDevice!=lease.Device()){
   ResetRadarValue();radarValueContext=lease.ContextIdentity();radarValueDevice=lease.Device();
  }
  if(radarValueSubmission!=lease.SourceSubmission()||radarValueFrame!=frame){
   radarValueEntries.clear();radarValueBytes=0;radarValueSubmission=lease.SourceSubmission();radarValueFrame=frame;
  }
 }
 bool packedCompileFailed87=false;
 // Actual runtime owner identity, separate from per-submission data and v1 caches.
 const Runtime* packedWarmContext87=nullptr;
 __strong id<MTLDevice> packedWarmDevice87=nil;
 __strong id<MTL4Compiler> packedWarmCompiler87=nil;
 __strong id<MTL4CompilerTask> packedWarmLibraryTask87=nil;
 std::shared_ptr<PackedWarmLibraryCell87> packedWarmLibrary87;
 bool packedWarmLibraryAttempt87=false,packedWarmWaitLogged87=false;
 struct PendingPackedPipeline87 {
  std::weak_ptr<const Libraries> owner;
  std::shared_ptr<PackedWarmPipelineCell87> result;
  __strong id<MTL4CompilerTask> task=nil;
  bool failureLogged=false;
 };
 std::map<PackedPipelineKey87,PendingPackedPipeline87> packedWarmPipelines87;
 void ResetWarmPacked87()noexcept{
  // Dropping a task is not a cancellation/wait; the task callback owns its result cell,
  // compiler and immutable descriptor until it returns. Late results cannot reappear
  // in this map, so an old device/context is never adopted into a new runtime.
  packedWarmPipelines87.clear();packedWarmLibraryTask87=nil;packedWarmLibrary87.reset();
  packedWarmLibraryAttempt87=false;packedWarmWaitLogged87=false;
  packedWarmContext87=nullptr;packedWarmDevice87=nil;packedWarmCompiler87=nil;
 }
 bool PackedWarmIdentity87(RuntimeLease& lease)const noexcept{
  return packedWarmContext87==lease.ContextIdentity()&&packedWarmDevice87==lease.Device()&&
         packedWarmCompiler87==lease.Compiler();
 }
 void EnsureWarmContext87(RuntimeLease& lease)noexcept{
  if(!PackedWarmEnabled87())return;
  if(PackedWarmIdentity87(lease))return;
  ResetPacked87(); // no GPU waits; public versions still retained by actual lease
  packedWarmContext87=lease.ContextIdentity();packedWarmDevice87=lease.Device();packedWarmCompiler87=lease.Compiler();
  if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] context-reset ns=%llu\n",(unsigned long long)PackedWarmNow87());
 }
 // This descriptor is intentionally identical to v1, including both math properties.
 MTL4LibraryDescriptor* PackedLookupDescriptor87(){
  auto ld=[MTL4LibraryDescriptor new];ld.name=@"QA Original Radar packed contribution lookup";
  ld.source=[NSString stringWithUTF8String:PackedLookupSource87];
  auto math=[MTLCompileOptions new];math.mathMode=MTLMathModeSafe;
  math.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ld.options=math;
  return ld;
 }
 void QueuePackedLibrary87(RuntimeLease& lease)noexcept{
  if(!PackedWarmEnabled87()||!PackedEnabled87())return;
  EnsureWarmContext87(lease);
  if(packedLookupLibrary87||packedWarmLibraryAttempt87||packedCompileFailed87)return;
  packedWarmLibraryAttempt87=true;
  try{
   auto q=std::make_shared<PackedWarmLibraryCell87>();q->compiler=lease.Compiler();
   q->descriptor=PackedLookupDescriptor87();q->queued=PackedWarmNow87();
   if(!q->compiler||!q->descriptor){packedCompileFailed87=true;return;}
   auto task=[q->compiler newLibraryWithDescriptor:q->descriptor completionHandler:^(id<MTLLibrary> lib,NSError*){
    q->library=lib;q->finished=PackedWarmNow87();q->ready.store(true,std::memory_order_release);
   }];
   if(!task){packedCompileFailed87=true;return;}
   packedWarmLibrary87=std::move(q);packedWarmLibraryTask87=task;
   if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] queue-library queued_ns=%llu return_ns=%llu\n",
    (unsigned long long)packedWarmLibrary87->queued,(unsigned long long)PackedWarmNow87());
  }catch(...){packedCompileFailed87=true;/* Optional; original renderer remains live. */}
 }
 bool AdoptPackedLibrary87(RuntimeLease& lease,uint64_t frame){
  if(!PackedWarmEnabled87())return false;
  EnsureWarmContext87(lease);
  if(packedLookupLibrary87)return true;
  QueuePackedLibrary87(lease);
  if(packedCompileFailed87||!packedWarmLibrary87)return false;
  auto result=packedWarmLibrary87;
  if(!result->ready.load(std::memory_order_acquire)){
   if(PackedWarmTrace87()&&!packedWarmWaitLogged87){packedWarmWaitLogged87=true;
    std::fprintf(stderr,"[RadarPackedWarm87] pending-library-stock draw=%llu ns=%llu\n",
     (unsigned long long)frame,(unsigned long long)PackedWarmNow87());}
   return false;
  }
  if(!PackedWarmIdentity87(lease)||result->compiler!=lease.Compiler()||!result->library||result->library.device!=lease.Device()){
   packedCompileFailed87=true;
   if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] fail-library-stock draw=%llu\n",(unsigned long long)frame);
   return false;
  }
  try{
   // Source registry mutation only on owning render thread with its valid current lease.
   lease.RegisterShaderSource(result->library,result->descriptor);
   packedLookupLibrary87=result->library;lease.Retain(packedLookupLibrary87);
  }catch(...){packedCompileFailed87=true;return false;}
  if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] adopt-library draw=%llu queued_ns=%llu done_ns=%llu adopt_ns=%llu\n",
   (unsigned long long)frame,(unsigned long long)result->queued,(unsigned long long)result->finished,(unsigned long long)PackedWarmNow87());
  packedWarmLibraryTask87=nil;packedWarmLibrary87.reset();return true;
 }
 // Called only after no regular cached PSO. Returns true for a handled pending/ready/
 // failed entry; nil result means original rendering, never a synchronous fallback.
 bool PollPackedPipeline87(RuntimeLease& lease,const PackedPipelineKey87& key,const Program& p,
                           uint64_t frame,bool runner, id<MTLRenderPipelineState> __strong& value){
  value=nil;if(!PackedWarmEnabled87())return false;
  auto at=packedWarmPipelines87.find(key);if(at==packedWarmPipelines87.end())return false;
  auto& pending=at->second;
  if(pending.owner.lock()!=p.libraries){packedWarmPipelines87.erase(at);return false;}
  if(!pending.result||!pending.result->ready.load(std::memory_order_acquire))return true;
  const auto& cell=*pending.result;
  if(!PackedWarmIdentity87(lease)||cell.compiler!=lease.Compiler()||!cell.pipeline||cell.pipeline.device!=lease.Device()){
   if(PackedWarmTrace87()&&!pending.failureLogged){pending.failureLogged=true;
    std::fprintf(stderr,"[RadarPackedWarm87] fail-pipeline-stock draw=%llu role=%u\n",(unsigned long long)frame,unsigned(runner)+1);}
   return true;
  }
  // No vertex-library address reuse: key points to precisely this still-owned original Libraries.
  value=cell.pipeline;packedPipelines87[key]={p.libraries,value};lease.Retain(value);
  if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] adopt-pipeline draw=%llu role=%u queued_ns=%llu done_ns=%llu adopt_ns=%llu\n",
   (unsigned long long)frame,unsigned(runner)+1,(unsigned long long)cell.queued,(unsigned long long)cell.finished,(unsigned long long)PackedWarmNow87());
  packedWarmPipelines87.erase(at);return true;
 }
 void QueuePackedPipeline87(RuntimeLease& lease,const PackedPipelineKey87& key,const Program& p,
                          MTL4RenderPipelineDescriptor* original,uint64_t frame,bool runner)noexcept{
  // Only the actual source draw after original shape/typed source admission supplies a PSO.
  if(!PackedWarmIdentity87(lease)||!original||!packedLookupLibrary87)return;
  auto at=packedWarmPipelines87.find(key);if(at!=packedWarmPipelines87.end())return;
  try{
   auto cell=std::make_shared<PackedWarmPipelineCell87>();cell->compiler=lease.Compiler();
   // v1 NewRenderPipeline copies descriptor and only adjusts sample shading when
   // shadeSamples=true; here v1 explicitly used false. Preserve same exact copy.
   cell->descriptor=[original copy];cell->queued=PackedWarmNow87();
   auto& pending=packedWarmPipelines87[key];pending.owner=p.libraries;pending.result=cell;
   auto task=[cell->compiler newRenderPipelineStateWithDescriptor:cell->descriptor compilerTaskOptions:nil
    completionHandler:^(id<MTLRenderPipelineState> state,NSError*){
     cell->pipeline=state;cell->finished=PackedWarmNow87();cell->ready.store(true,std::memory_order_release);
    }];
   pending.task=task;
   if(!task){pending.result.reset();return;}
   if(PackedWarmTrace87())std::fprintf(stderr,"[RadarPackedWarm87] queue-pipeline draw=%llu role=%u queued_ns=%llu return_ns=%llu\n",
    (unsigned long long)frame,unsigned(runner)+1,(unsigned long long)cell->queued,(unsigned long long)PackedWarmNow87());
  }catch(...){packedCompileFailed87=true;/* Optional attempt; no sync retry. */}
 }

 void ResetPacked87(){
  ResetWarmPacked87();
  packedEntries87.clear();packedLease87=nullptr;packedSubmission87=packedFrame87=0;
  packedBytes87=0;packedLookupLibrary87=nil;packedPipelines87.clear();packedCompileFailed87=false;
 }
 void PackedScope87(RuntimeLease& lease,uint64_t frame) {
  if(packedLease87!=&lease||packedSubmission87!=lease.SourceSubmission()){
   packedLease87=&lease;packedSubmission87=lease.SourceSubmission();
   packedEntries87.clear();packedBytes87=0;packedFrame87=frame;
  }
  if(packedFrame87!=frame){packedFrame87=frame;packedEntries87.clear();}
 }
 id<MTLRenderPipelineState> PackedPipeline87(RuntimeLease& lease,const Program& p,
  bool runner,bool validation,const NativeSensorPreviewDraw& draw,double& ms) {
  if(PackedWarmEnabled87())EnsureWarmContext87(lease);
  if(packedCompileFailed87)return nil;
  const auto mask=PreviewBlendBits(draw.surface.blend,draw.raster.colorWrite);
  const PackedPipelineKey87 key{p.libraries.get(),runner,validation,mask};
  if(auto at=packedPipelines87.find(key);at!=packedPipelines87.end()&&at->second.owner.lock()==p.libraries){
   lease.Retain(at->second.value);return at->second.value;
  }
  NSError* error=nil;
  const auto start=Clock::now();
  if(PackedWarmEnabled87()){
   id<MTLRenderPipelineState> __strong ready=nil;
   if(PollPackedPipeline87(lease,key,p,draw.sourceDrawFrame,runner,ready))return ready;
   if(!AdoptPackedLibrary87(lease,draw.sourceDrawFrame))return nil;
  }else{
   if(!packedLookupLibrary87)packedLookupLibrary87=lease.NewLibrary(PackedLookupDescriptor87(),&error);
   if(!packedLookupLibrary87){packedCompileFailed87=true;return nil;}
  }
  auto descriptor=[MTL4RenderPipelineDescriptor new];
  auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
  vertex.library=p.libraries->variants[0];vertex.name=PreviewVertexName(false);
  fragment.library=packedLookupLibrary87;fragment.name=runner?@"RadarPackedRunner87":@"RadarPackedWinner87";
  descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
  descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=1;
  descriptor.alphaToCoverageState=MTL4AlphaToCoverageStateDisabled;
  auto attachment=descriptor.colorAttachments[0];
  attachment.pixelFormat=MTLPixelFormatR32Float;attachment.blendingState=MTL4BlendStateEnabled;
  attachment.sourceRGBBlendFactor=effectstate::Factor(draw.surface.blend.sourceColor);
  attachment.destinationRGBBlendFactor=effectstate::Factor(draw.surface.blend.destinationColor);
  attachment.sourceAlphaBlendFactor=effectstate::Factor(draw.surface.blend.sourceAlpha);
  attachment.destinationAlphaBlendFactor=effectstate::Factor(draw.surface.blend.destinationAlpha);
  attachment.rgbBlendOperation=PreviewEquation(draw.surface.blend.colorEquation);
  attachment.alphaBlendOperation=PreviewEquation(draw.surface.blend.alphaEquation);
  const auto& write=draw.raster.colorWrite;
  attachment.writeMask=MTLColorWriteMask((write[0]?MTLColorWriteMaskRed:0)|(write[1]?MTLColorWriteMaskGreen:0)|(write[2]?MTLColorWriteMaskBlue:0)|(write[3]?MTLColorWriteMaskAlpha:0));
  auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);
  descriptor.options=options;
  if(PackedWarmEnabled87()){
   QueuePackedPipeline87(lease,key,p,descriptor,draw.sourceDrawFrame,runner);
   return nil; // No synchronous warm-mode library/PSO fallback or task wait.
  }
  auto pipeline=lease.NewRenderPipeline(descriptor,&error,false);
  if(!pipeline){packedCompileFailed87=true;if(PackedTrace87())std::fprintf(stderr,"[RadarPacked87] lookup pipeline unsupported; stock retained: %s\n",Error(error).c_str());return nil;}
  packedPipelines87[key]={p.libraries,pipeline};lease.Retain(pipeline);ms+=Milliseconds(start);return pipeline;
 }

 id<MTLRenderPipelineState> RadarValuePipeline(RuntimeLease& lease,const Program& p,
  bool validation,const NativeSensorPreviewDraw& draw,double& ms) {
  if(radarValueFailed)return nil;
  const auto mask=PreviewBlendBits(draw.surface.blend,draw.raster.colorWrite);
  const PackedPipelineKey87 key{p.libraries.get(),false,validation,mask};
  if(auto at=radarValuePipelines.find(key);at!=radarValuePipelines.end()&&at->second.owner.lock()==p.libraries){
   lease.Retain(at->second.value);return at->second.value;
  }
  NSError* error=nil;
  const auto start=Clock::now();
  if(!radarValueLibrary)radarValueLibrary=lease.NewLibrary(PackedLookupDescriptor87(),&error);
  if(!radarValueLibrary){radarValueFailed=true;return nil;}
  auto descriptor=[MTL4RenderPipelineDescriptor new];
  auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
  vertex.library=p.libraries->variants[0];vertex.name=PreviewVertexName(false);
  fragment.library=radarValueLibrary;fragment.name=@"RadarR16Value87";
  descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
  descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=1;
  descriptor.alphaToCoverageState=MTL4AlphaToCoverageStateDisabled;
  auto attachment=descriptor.colorAttachments[0];
  attachment.pixelFormat=MTLPixelFormatR16Float;attachment.blendingState=MTL4BlendStateEnabled;
  attachment.sourceRGBBlendFactor=effectstate::Factor(draw.surface.blend.sourceColor);
  attachment.destinationRGBBlendFactor=effectstate::Factor(draw.surface.blend.destinationColor);
  attachment.sourceAlphaBlendFactor=effectstate::Factor(draw.surface.blend.sourceAlpha);
  attachment.destinationAlphaBlendFactor=effectstate::Factor(draw.surface.blend.destinationAlpha);
  attachment.rgbBlendOperation=PreviewEquation(draw.surface.blend.colorEquation);
  attachment.alphaBlendOperation=PreviewEquation(draw.surface.blend.alphaEquation);
  const auto& write=draw.raster.colorWrite;
  attachment.writeMask=MTLColorWriteMask((write[0]?MTLColorWriteMaskRed:0)|(write[1]?MTLColorWriteMaskGreen:0)|(write[2]?MTLColorWriteMaskBlue:0)|(write[3]?MTLColorWriteMaskAlpha:0));
  auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);
  descriptor.options=options;
  auto pipeline=lease.NewRenderPipeline(descriptor,&error,false);
  if(!pipeline){radarValueFailed=true;if(RadarR16ValueTrace87())std::fprintf(stderr,"[RadarR16Value87] lookup pipeline unsupported; stock retained: %s\n",Error(error).c_str());return nil;}
  radarValuePipelines[key]={p.libraries,pipeline};lease.Retain(pipeline);ms+=Milliseconds(start);return pipeline;
 }
	SensorPreviewBufferCache<id<MTLBuffer>> buffers;
	template<class T>id<MTLBuffer> Cached(RuntimeLease& lease,std::shared_ptr<const T> owner,const void* bytes,size_t size)
	{
		Require(bool(owner),"Original Preview bytes lost their immutable owner");
		auto value=buffers.Acquire(owner,[&]{return PreviewUpload(lease,bytes,size);});
		Require(value.length==size,"Original Preview immutable byte extent changed");lease.AddAllocation(value);
		return value;
	}
	std::shared_ptr<const Libraries> LibrariesFor(RuntimeLease& lease,const NativeSensorPreviewProgramSource& source,double& milliseconds)
	{
		const auto key=source.defines;
		if(auto found=libraries.find(key);found!=libraries.end())if(auto retained=found->second.lock())return retained;
		auto out=std::make_shared<Libraries>();out->modelDepth=source.modelDepthTest;
		// A native image may be a real depth2d or a typed color backing. Compile
		// both exact sampled-type transports; select from the ACTUAL bound images.
		// They execute the same original source depth comparisons in either case.
		const auto defines=std::regex_replace(source.defines,std::regex("\\bvec3\\b"),"float3");
		const unsigned count=source.modelDepthTest?4:2;
		std::array<PreviewLibraryJob,4> jobs;
		const auto batchStart=Clock::now();
		{
			for(unsigned variant=0;variant<count;++variant)
				jobs[variant]=MakePreviewLibraryJob(source,defines,variant);
			const auto compiler=lease.Compiler();
			auto* const slots=jobs.data();
			// MTL4Compiler is Sendable. Keep its original synchronous selector,
			// device, descriptor and options; only dispatch distinct requests.
			// No worker calls into the lease, Lua, renderer or source registry.
			// dispatch_apply joins all 2/4 required requests before publication;
			// each slot is written by just its corresponding worker.
			dispatch_apply(count,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t variant){
				@autoreleasepool {
					auto& slot=slots[variant];
					NSError* error=nil;
					slot.library=[compiler newLibraryWithDescriptor:slot.descriptor error:&error];
					slot.error=error;
				}
			});
		}
		for(unsigned variant=0;variant<count;++variant){
			auto& slot=jobs[variant];
			auto library=slot.library;
			Require(library!=nil,"Cannot compile actual original Preview source: "+Error(slot.error));
			// Maintain the original renderer-owner order and registration needed
			// for specialized/sample-shading stages. No partly built cache entry.
			lease.RegisterShaderSource(library,slot.descriptor);
			for(auto kind:PreviewKinds(source.jammer))
				Require([library newFunctionWithName:String(PreviewFragmentName(kind))]!=nil,"Original Preview compiled fragment entrypoint missing");
			Require([library newFunctionWithName:PreviewVertexName(false)]!=nil&&
				[library newFunctionWithName:PreviewVertexName(true)]!=nil,
				"Original Preview compiled vertex entrypoint missing");
			out->variants[variant]=library;lease.Retain(library);
		}
		const auto batchMilliseconds=Milliseconds(batchStart);
		milliseconds+=batchMilliseconds;

		libraries[key]=out;return out;
	}
	id<MTLRenderPipelineState> PipelineFor(RuntimeLease& lease,const Program& program,unsigned variant,const NativeSensorPreviewDraw& draw,
		const SensorPreviewTarget& target,bool validation,double& milliseconds)
	{
		const auto& blend=draw.surface.blend;const auto& mask=draw.raster.colorWrite;
		// Presence comes from the same immutable source predicates that resolve
		// actual resources below. Runtime uniforms alone cannot make a declared
		// Metal entrypoint argument optional at API validation time.
		const unsigned bindings=NativeSensorPreviewRequiredTextureMask(draw.program)|
			(unsigned(NativeSensorPreviewRequiresStorage(draw.program))<<7);
		const Key key{program.libraries.get(),program.source.kind,variant,bindings,target.color,lease.SampleShadingKey(target.samples),validation,PreviewBlendBits(blend,mask),draw.raster.alphaToCoverage};
		if(auto found=pipelines.find(key);found!=pipelines.end()&&!found->second.owner.expired()){lease.Retain(found->second.value);return found->second.value;}
		const auto start=Clock::now();NSError* error=nil;auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		vertex.library=fragment.library=program.libraries->variants[variant];
		vertex.name=PreviewVertexName(program.source.kind==NativeSensorPreviewProgramKind::Minimap);
		fragment.name=String(PreviewFragmentName(program.source.kind));descriptor.vertexFunctionDescriptor=vertex;
		auto constants=[MTLFunctionConstantValues new];
		for(NSUInteger i=0;i<8;++i){const bool present=(bindings&(1u<<i))!=0;[constants setConstantValue:&present type:MTLDataTypeBool atIndex:i];}
		auto specialized=[MTL4SpecializedFunctionDescriptor new];
		specialized.functionDescriptor=fragment;specialized.constantValues=constants;
		descriptor.fragmentFunctionDescriptor=specialized;
		descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;descriptor.rasterSampleCount=target.samples;descriptor.alphaToCoverageState=draw.raster.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;
		auto attachment=descriptor.colorAttachments[0];attachment.pixelFormat=target.color;
		attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
		attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
		attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
		attachment.rgbBlendOperation=PreviewEquation(blend.colorEquation);attachment.alphaBlendOperation=PreviewEquation(blend.alphaEquation);
		attachment.writeMask=MTLColorWriteMask((mask[0]?MTLColorWriteMaskRed:0)|(mask[1]?MTLColorWriteMaskGreen:0)|(mask[2]?MTLColorWriteMaskBlue:0)|(mask[3]?MTLColorWriteMaskAlpha:0));
		auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		auto pipeline=lease.NewRenderPipeline(descriptor,&error);
		Require(pipeline!=nil,"Cannot compile actual original Preview attachment pipeline: "+Error(error));
		pipelines[key]={program.libraries,pipeline};lease.Retain(pipeline);milliseconds+=Milliseconds(start);return pipeline;
	}
};
SensorPreviewGPU::SensorPreviewGPU():impl(std::make_unique<Impl>()){}
SensorPreviewGPU::~SensorPreviewGPU()=default;
void SensorPreviewGPU::ClearResources(){impl->ResetRadarValue();impl->radar16Domains.clear();impl->radar16Library=nil;impl->radar16Pipelines.clear();impl->radar16CompilerFailed=false;impl->seedKnown87={};impl->seedLibrary87=nil;impl->seedPipelines87.clear();impl->seedCompilerFailed87=false;impl->ResetPacked87();impl->ResetFused87();impl->buffers.Clear();impl->pipelines.clear();std::erase_if(impl->programs,[](const auto& x){return x.second.expired();});std::erase_if(impl->libraries,[](const auto& x){return x.second.expired();});}
std::shared_ptr<const NativeSensorPreviewProgramConsumer> SensorPreviewGPU::CompileOriginalStages(RuntimeLease& lease,const NativeSensorPreviewProgramSource& source,double& milliseconds)
{
	ValidateNativeSensorPreviewProgramSource(source);
	auto program=std::make_shared<Impl::Program>();program->source=source;program->libraries=impl->LibrariesFor(lease,source,milliseconds);
	auto consumer=std::make_shared<NativeSensorPreviewProgramConsumer>();consumer->pipelineLifetime=program;consumer->source=source;
	impl->programs[program.get()]=program;
 if(!source.jammer&&PackedEnabled87()&&PackedWarmEnabled87())impl->QueuePackedLibrary87(lease);
 if(!source.jammer&&FusedEnabled87()&&FusedWarmEnabled87())impl->QueueFusedLibrary87(lease);
 return consumer;
}
std::unique_ptr<PreparedSensorPreviewCommand> SensorPreviewGPU::Prepare(RuntimeLease& lease,const NativeSensorPreviewCommand& command,
	const SensorPreviewTarget& target,const SensorPreviewImageResolver& resolver,ScreenGPU& screen,bool validation,double& milliseconds,NativePostprocessConsumer consumer)
{
	Require(target.width&&target.height&&target.logicalWidth&&target.logicalHeight&&(target.samples>=1&&target.samples<=32&&[lease.Device() supportsTextureSampleCount:target.samples])&&target.color!=MTLPixelFormatInvalid,
		"Original Preview requires its actual supported target dimensions/format/sample count");
	auto prepared=std::unique_ptr<PreparedSensorPreviewCommand>(new PreparedSensorPreviewCommand);auto& out=*prepared->impl;out.source=command;out.target=target;
 JammerSeedProof87 seedPrior{};
 if(SeedEnabled87()){seedPrior=std::move(impl->seedKnown87);impl->seedKnown87={};}
 const auto observeSeed87=[&](){
  if(!SeedEnabled87()||!SeedTarget87(command,target))return;
  const auto save=[&]{impl->seedKnown87={command.output,target.output,lease.SourceSubmission(),command.sourceDrawFrame,command.sequence};};
  const bool fullClear=command.kind==NativeSensorPreviewCommandKind::Clear&&!command.draw&&out.clear&&
    std::all_of(command.clearColor.begin(),command.clearColor.end(),[](float v){return std::bit_cast<uint32_t>(v)==0u;});
  if(fullClear){save();return;} // actual original clear, never a seeded clear
  if(command.kind!=NativeSensorPreviewCommandKind::Draw||!SeedStockDisc87(command,target,out.raster,out.images.size(),out.count))return;
  const bool canonical=command.previous&&target.previous&&target.previousVersion==command.previous&&
    !command.previous->sourceImage&&seedPrior.output.lock()==command.previous&&
    seedPrior.texture==target.previous&&seedPrior.submission==lease.SourceSubmission()&&
    seedPrior.draw==command.sourceDrawFrame&&seedPrior.sequence!=std::numeric_limits<uint64_t>::max()&&
    command.sequence==seedPrior.sequence+1&&command.previous->image==command.output->image&&
    command.previous->generation!=std::numeric_limits<uint64_t>::max()&&command.output->generation==command.previous->generation+1&&
    target.previous!=target.output&&target.requirePreviousReadable&&SeedRoot87(target.previous,target)&&
    (target.previous.usage&MTLTextureUsageShaderRead);
  if(!canonical)return;
  // Stock fallback produces the very same finite-positive R16F domain.
  // It is safe for a later member even if the optimization below is absent.
  save();
  if(impl->seedCompilerFailed87)return;
  NSError* error=nil;const auto start=Clock::now();
  try{
   auto validationMode=ShaderValidationMode(validation);
   auto pipeline=impl->seedPipelines87[validationMode];
   if(!pipeline){
    if(!impl->seedLibrary87)impl->seedLibrary87=lease.NewLibrary(jammerseed87::LibraryDescriptor(),&error);
    if(impl->seedLibrary87)pipeline=lease.NewRenderPipeline(jammerseed87::PipelineDescriptor(impl->seedLibrary87,validationMode),&error,false);
    if(!pipeline){impl->seedCompilerFailed87=true;if(SeedTrace87())std::fprintf(stderr,"[JammerR16Seed87] unsupported pipeline; original predecessor blit retained\n");return;}
    impl->seedPipelines87[validationMode]=pipeline;
    milliseconds+=Milliseconds(start);
   }
   auto arguments=jammerseed87::Arguments(lease.Device(),target.previous,&error);
   if(!arguments)return;
   lease.Retain(pipeline);lease.Retain(arguments);
   // All fallible cache/argument allocation work completed before changing
   // real pass topology. Existing Store, previous readability and resource
   // retention stay untouched. Don'tCare is safe only because seed writes
   // every actual R16F pixel center before original MAX fragment execution.
   out.seedPipeline87=pipeline;out.seedArguments87=arguments;
   out.pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
  }catch(...){
   // Unsupported optional path: stock retains real previous copy and LOAD.
   out.seedPipeline87=nil;out.seedArguments87=nil;
   out.pass.colorAttachments[0].loadAction=MTLLoadActionLoad;
   impl->seedCompilerFailed87=true;
  }
 };
	if(command.output){
		Require(command.output==target.outputVersion&&command.previous==target.previousVersion&&target.output&&command.output->image&&command.output->generation,
			"Original Preview actual target version identities differ");
		const auto& image=*command.output->image;
		Require(image.renderToTexture&&target.width==image.width&&target.height==image.height&&target.output.width==image.width&&target.output.height==image.height&&
			target.output.pixelFormat==target.color&&(target.color==MTLPixelFormatR16Float||target.color==MTLPixelFormatR32Float||target.color==MTLPixelFormatR8Unorm)&&target.output.sampleCount==1&&target.samples==1&&
			(target.output.usage&MTLTextureUsageRenderTarget)&&target.depth==MTLPixelFormatInvalid&&target.stencil==MTLPixelFormatInvalid,
			"Original Preview target is not its actual original scalar color attachment");
		Require(image.format==(target.color==MTLPixelFormatR8Unorm?NativePostprocessFormat::R8Unorm:target.color==MTLPixelFormatR16Float?NativePostprocessFormat::R16Float:NativePostprocessFormat::R32Float),
			"Original Preview scalar color storage differs from its actual declaration");
		lease.AddAllocation(target.output);
		if(command.previous){Require(target.previous&&command.previous->image==command.output->image&&command.previous->generation<command.output->generation&&
			target.previous!=target.output&&target.previous.width==target.width&&target.previous.height==target.height&&target.previous.pixelFormat==target.color,
			"Original Preview partial update lacks its exact previous generation");lease.AddAllocation(target.previous);}
		else Require(target.previous==nil,"Original Preview invented previous target contents");
		if(command.previous)Require(bool(target.requirePreviousReadable),"Original Preview previous target lacks its actual producer-readability proof");
		out.pass=[MTL4RenderPassDescriptor new];out.pass.colorAttachments[0].texture=target.output;
		out.pass.colorAttachments[0].loadAction=target.previous?MTLLoadActionLoad:MTLLoadActionDontCare;
		out.pass.colorAttachments[0].storeAction=MTLStoreActionStore;out.pass.renderTargetWidth=target.width;out.pass.renderTargetHeight=target.height;
	}else Require(!target.output&&!target.previous&&!target.outputVersion&&!target.previousVersion,"Final original Preview draw was given a private replacement target");
	if(command.kind==NativeSensorPreviewCommandKind::Clear){
		Require(bool(command.output)&&!command.draw,"Original Preview clear requires its actual FBO command");
		out.clear=screen.PrepareColorAttachmentClear(lease,command.clearColor,target.width,target.height,command.surface.scissor,command.raster.colorWrite,target.color,validation,milliseconds);
  observeSeed87();
  if(RadarR16Enabled87()&&command.output){
   try {
    const bool zero=out.clear&&consumer.stage==NativePostprocessStage::World&&RadarR16Base87(command,target)&&
     std::all_of(command.clearColor.begin(),command.clearColor.end(),[](float v){return std::bit_cast<uint32_t>(v)==0u;});
    impl->ObserveRadar16(command,target,zero&&!command.surface.scissor,zero,out.radar16Prior,out.radar16Current);
   }catch(...){out.radar16Prior.reset();out.radar16Current.reset();}
  }
  if(FusedEnabled87()&&out.clear){
   if(FusedWarmEnabled87())impl->EnsureFusedWarmContext87(lease);
   try{
    const bool zero=FusedZeroClear87(command,target);
    impl->ObserveFused87(command,target,zero&&!command.surface.scissor,zero,
      out.fusedPrior87,out.fusedCurrent87);
   }catch(...){out.fusedPrior87.reset();out.fusedCurrent87.reset();}
  }

		return prepared;
	}
	Require(command.draw&&command.kind==NativeSensorPreviewCommandKind::Draw,"Unknown actual original Preview command");
	const auto& draw=*command.draw;ValidateNativeSensorPreviewDraw(draw);
	Require(draw.sequence==command.sequence&&draw.sourceDrawFrame==command.sourceDrawFrame&&draw.callin==command.callin,"Original Preview command/draw ordinal differs");
	const auto found=impl->programs.find(draw.program.consumer->pipelineLifetime.get());
	Require(found!=impl->programs.end(),"Original Preview program belongs to another native context");const auto program=found->second.lock();
	Require(program&&program.get()==draw.program.consumer->pipelineLifetime.get()&&program->source.vertex==draw.program.source->vertex&&program->source.fragment==draw.program.source->fragment,
		"Original Preview actual compiled program owner expired or changed");
	WorldCamera camera;camera.viewport=target.cameraViewport;
	if(draw.surface.viewport){const auto& v=*draw.surface.viewport;camera.viewport={v.x,v.y,int32_t(v.width),int32_t(v.height)};}
	auto raster=effectstate::Viewport(camera,target.width,target.height,target.logicalWidth,target.logicalHeight,draw.surface.scissor);
	if(!raster)return prepared;
	out.raster=*raster;out.state=draw.raster;
	if(target.depth==MTLPixelFormatInvalid){out.state.depthTest=false;out.state.depthWrite=false;}
	if(target.stencil==MTLPixelFormatInvalid)out.state.stencilTest=false;
	const auto mask=NativeSensorPreviewRequiredTextureMask(draw.program),contents=NativeSensorPreviewRequiredContentsMask(draw.program);
	auto uniform=draw.program.uniforms;uniform.imageOptions={};
	uniform.imageOptions[2]=uint32_t(draw.surface.alphaTest.compare)|(uint32_t(draw.surface.alphaTest.enabled)<<8);
	uniform.imageOptions[3]=std::bit_cast<uint32_t>(draw.surface.alphaTest.reference);
	uniform.fragmentTransform={float(target.logicalWidth)/target.width,-float(target.logicalHeight)/target.height,0,float(target.logicalHeight)};
	Require(bool(draw.original),"Original Preview vertex clip control lacks actual engine uniforms");ValidateNativeCUSUniformPublication(*draw.original);
	uint32_t caps=0;std::memcpy(&caps,draw.original->params->bytes.data()+12,4);uniform.imageOptions[1]=caps&1u;
	std::array<id<MTLTexture>,7> textures{};std::array<id<MTLSamplerState>,7> samplers{};
	for(unsigned i=0;i<7;++i)if(mask&(1u<<i)){
		Require(bool(resolver),"Original Preview actual image resolver is not installed");const auto& input=draw.images[i];auto image=resolver(lease,input,bool(contents&(1u<<i)),consumer);
		Require(image.texture&&image.storageOwner&&image.texture.textureType==MTLTextureType2D&&image.texture.sampleCount==1&&
			image.original==input.binding.object&&image.allocation==input.allocation&&image.version==input.version,
			"Original Preview image resolver substituted owner/allocation/version");
		if(input.allocation)Require(image.texture.width==input.allocation->width&&image.texture.height==input.allocation->height,"Original Preview image storage differs from its original allocation");
		if(input.binding.object){const auto& a=input.binding.object->allocation;Require(image.texture.width==a.width&&image.texture.height==a.height&&image.texture.mipmapLevelCount==a.levels,"Original Preview foreign image extent differs");
			// All five original programs read only .r/.x. The actual heightmap has RRRR swizzle; unused GBA need not be identity.
			Require(input.binding.object->sampling.swizzle[0]==0x1903,"Original Preview consumed red swizzle needs its actual typed consumer");}
		Require(!(contents&(1u<<i))||bool(image.requireReadable),"Original Preview sampled texels lack actual producer-readability proof");
		if(!(contents&(1u<<i)))image.requireReadable={}; // Actual allocation-only size query, no invented contents.
		Require(!target.output||image.texture!=target.output,"Original Preview read/write framebuffer feedback is unsupported");
		uniform.imageOptions[0]|=uint32_t(image.flipV)<<i;textures[i]=image.texture;samplers[i]=image.sampler;
		lease.AddAllocation(image.texture);if(image.sampler)lease.Retain(image.sampler);out.images.push_back(std::move(image));
	}
	unsigned variant=0;
	if(program->source.kind==NativeSensorPreviewProgramKind::Sheet||program->source.kind==NativeSensorPreviewProgramKind::JammerSheet){
		variant=unsigned(PreviewDepth(textures[0]))|(unsigned(program->source.modelDepthTest&&PreviewDepth(textures[1]))<<1);
		Require(samplers[0]&&(!program->source.modelDepthTest||samplers[1]),"Original Preview sheet needs its actual depth/color samplers");
		if(program->source.kind==NativeSensorPreviewProgramKind::JammerSheet&&(mask&32u))Require(samplers[5]!=nil,"Original Jammer SDF needs its actual LINEAR sampler");
	}
	std::array<id<MTLBuffer>,5> buffers{};
	if(program->source.kind==NativeSensorPreviewProgramKind::Sheet||program->source.kind==NativeSensorPreviewProgramKind::JammerSheet){const auto& source=*draw.original;
		buffers[0]=impl->Cached(lease,source.matrices,source.matrices->bytes.data(),source.matrices->bytes.size());
		buffers[1]=impl->Cached(lease,source.params,source.params->bytes.data(),source.params->bytes.size());}
	buffers[2]=impl->Cached(lease,draw.vertices,draw.vertices->bytes.data(),draw.vertices->bytes.size());buffers[3]=PreviewUpload(lease,&uniform,sizeof(uniform));
	if(NativeSensorPreviewRequiresStorage(draw.program))buffers[4]=impl->Cached(lease,draw.storage.snapshot,draw.storage.snapshot->bytes.data(),draw.storage.snapshot->bytes.size());
	auto descriptor=[MTL4ArgumentTableDescriptor new];descriptor.maxBufferBindCount=5;descriptor.maxTextureBindCount=7;descriptor.maxSamplerStateBindCount=7;descriptor.initializeBindings=YES;
	NSError* error=nil;out.arguments=[lease.Device()newArgumentTableWithDescriptor:descriptor error:&error];Require(out.arguments!=nil,"Cannot allocate original Preview argument bindings");lease.Retain(out.arguments);
	for(unsigned i=0;i<buffers.size();++i)if(buffers[i])[out.arguments setAddress:buffers[i].gpuAddress+(i==4?draw.storage.offset:0) atIndex:i];
	for(unsigned i=0;i<textures.size();++i)if(textures[i]){[out.arguments setTexture:textures[i].gpuResourceID atIndex:i];if(samplers[i])[out.arguments setSamplerState:samplers[i].gpuResourceID atIndex:i];}
	out.pipeline=impl->PipelineFor(lease,*program,variant,draw,target,validation,milliseconds);out.depth=effectstate::Depth(lease,out.state,target.stencil);
	out.first=draw.first;out.count=draw.count;
 // Optional per-emitter memoization is deliberately late: actual stock
 // arguments, pipeline, depth and all producer-consumer ownership are
 // prepared exactly as before, so every miss has a complete fallback.
 if(PackedEnabled87()&&lease.SourceSubmission()&&consumer.stage==NativePostprocessStage::World){
  if(PackedWarmEnabled87())impl->EnsureWarmContext87(lease);
  impl->PackedScope87(lease,command.sourceDrawFrame);
  if(PackedShape87(command,target,uniform,out.raster,mask,contents,out.images)){
   try {
    constexpr size_t budget=32u*1024u*1024u; // actual per-submission texture bytes, not a count threshold.
    const bool runner=uniform.coverageFlags[1]==2.f;
    // Queue from the actual admitted winner/runner source state even when
    // the first winner's contribution cache is not ready. No field/entry is
    // created until a real ready candidate pipeline and normal admission exist.
    id<MTLRenderPipelineState> warmReady=nil;
    if(PackedWarmEnabled87())warmReady=impl->PackedPipeline87(lease,*program,runner,validation,draw,milliseconds);
    std::shared_ptr<PackedEntry87> entry;
    for(const auto& existing:impl->packedEntries87)
      if(PackedMatches87(*existing,command,target,uniform,out.images,validation)){entry=existing;break;}
    // Never synthesize a winner shader or create a role2 seed; only an
    // observed stock scissored role1 draw can supply the contribution.
    if(entry||(!runner&&impl->packedBytes87<budget&&
      uint64_t(target.width)*target.height*4<=budget-impl->packedBytes87)){
     auto pipeline=PackedWarmEnabled87()?warmReady:impl->PackedPipeline87(lease,*program,runner,validation,draw,milliseconds);
     if(pipeline){
      bool produce=false;
      size_t cost=0;
      if(!entry){
       auto td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR32Float width:target.width height:target.height mipmapped:NO];
       td.storageMode=MTLStorageModePrivate;
       td.usage=MTLTextureUsageShaderRead|MTLTextureUsageRenderTarget;
       auto texture=[lease.Device()newTextureWithDescriptor:td];
       if(PackedPlainR32Texture87(texture,target.width,target.height)){
        cost=std::max(size_t(texture.allocatedSize),size_t(target.width)*target.height*4);
        if(cost<=budget-impl->packedBytes87){
         auto next=std::make_shared<PackedEntry87>();
         next->draw=command.draw;next->normalized=PackedNormalized87(uniform);
         next->winnerOwner=command.output->image;next->winnerGeneration=command.output->generation;
         next->mipVersion=out.images[0].version;next->mipOriginal=out.images[0].original;next->mipAllocation=out.images[0].allocation;
         next->mipStorage=out.images[0].storageOwner;next->mip=out.images[0].texture;next->mipSampler=out.images[0].sampler;
         next->contents=texture;next->w=target.width;next->h=target.height;next->validation=validation;
         next->producerPass=[MTL4RenderPassDescriptor new];
         next->producerPass.renderTargetWidth=target.width;next->producerPass.renderTargetHeight=target.height;
         auto attachment=next->producerPass.colorAttachments[0];
         attachment.texture=texture;attachment.loadAction=MTLLoadActionClear;
         attachment.storeAction=MTLStoreActionStore;attachment.clearColor=MTLClearColorMake(0,0,0,0);
         if(next->producerPass){entry=std::move(next);produce=true;}
        }
       }
      }
      if(entry){
       auto ad=[MTL4ArgumentTableDescriptor new];ad.maxBufferBindCount=5;
       ad.maxTextureBindCount=2;ad.initializeBindings=YES;
       NSError* ee=nil;auto args=[lease.Device() newArgumentTableWithDescriptor:ad error:&ee];
       if(args){
        [args setAddress:buffers[2].gpuAddress atIndex:2];
        [args setAddress:buffers[3].gpuAddress atIndex:3];
        [args setTexture:entry->contents.gpuResourceID atIndex:0];
        if(runner){
         std::array<uint32_t,4> opts{(uniform.imageOptions[0]>>1)&1u,0,0,0};
         auto ob=PreviewUpload(lease,opts.data(),sizeof(opts));
         [args setAddress:ob.gpuAddress atIndex:4];
         [args setTexture:textures[1].gpuResourceID atIndex:1]; // actual winner, never a private substitute
        }
        // Finish all fallible work before any new GPU input is exposed.
        lease.AddAllocation(entry->contents);lease.Retain(args);lease.Retain(pipeline);
        if(produce){
         impl->packedEntries87.push_back(entry);impl->packedBytes87+=cost;
         lease.Retain(entry->producerPass);
        }
        out.packedEntry87=std::move(entry);out.packedLookup87=pipeline;
        out.packedArguments87=args;out.packedProduce87=produce;
       }
      }
     }
    }
   }catch(...){
    // Optional resources cannot replace or suppress an original command.
    // No pass encoded, no original state changed, complete stock prepared.
    out.packedEntry87.reset();out.packedLookup87=nil;out.packedArguments87=nil;out.packedProduce87=false;
   }
  }
 }

 if(RadarR16ValueEnabled87()&&lease.SourceSubmission()&&consumer.stage==NativePostprocessStage::World){
  impl->RadarValueScope(lease,command.sourceDrawFrame);
  if(command.surface.scissor&&RadarR16Draw87(command,target,uniform,out.raster,mask,contents,out.images)){
   try {
    constexpr size_t budget=32u*1024u*1024u; // actual per-submission texture bytes, not a count threshold.
    constexpr bool runner=false;
    // Queue from the actual admitted winner/runner source state even when
    // the first winner's contribution cache is not ready. No field/entry is
    // created until a real ready candidate pipeline and normal admission exist.
    std::shared_ptr<PackedEntry87> entry;
    for(const auto& existing:impl->radarValueEntries)
      if(RadarR16ValueMatches87(*existing,command,target,uniform,out.images,validation)){entry=existing;break;}
    // Never synthesize a winner shader or create a role2 seed; only an
    // observed stock scissored role1 draw can supply the contribution.
    if(entry||(!runner&&impl->radarValueBytes<budget&&
      uint64_t(target.width)*target.height*2<=budget-impl->radarValueBytes)){
     auto pipeline=impl->RadarValuePipeline(lease,*program,validation,draw,milliseconds);
     if(pipeline){
      bool produce=false;
      size_t cost=0;
      if(!entry){
       auto td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR16Float width:target.width height:target.height mipmapped:NO];
       td.storageMode=MTLStorageModePrivate;
       td.usage=MTLTextureUsageShaderRead|MTLTextureUsageRenderTarget;
       auto texture=[lease.Device()newTextureWithDescriptor:td];
       if(SeedRoot87(texture,target)){
        cost=std::max(size_t(texture.allocatedSize),size_t(target.width)*target.height*2);
        if(cost<=budget-impl->radarValueBytes){
         auto next=std::make_shared<PackedEntry87>();
         next->binaryR16=true;next->draw=command.draw;next->normalized=uniform;
         next->winnerOwner=command.output->image;next->winnerGeneration=command.output->generation;
         next->mipVersion=out.images[0].version;next->mipOriginal=out.images[0].original;next->mipAllocation=out.images[0].allocation;
         next->mipStorage=out.images[0].storageOwner;next->mip=out.images[0].texture;next->mipSampler=out.images[0].sampler;
         next->contents=texture;next->w=target.width;next->h=target.height;next->validation=validation;
         next->producerPass=[MTL4RenderPassDescriptor new];
         next->producerPass.renderTargetWidth=target.width;next->producerPass.renderTargetHeight=target.height;
         auto attachment=next->producerPass.colorAttachments[0];
         attachment.texture=texture;attachment.loadAction=MTLLoadActionClear;
         attachment.storeAction=MTLStoreActionStore;attachment.clearColor=MTLClearColorMake(0,0,0,0);
         if(next->producerPass){entry=std::move(next);produce=true;}
        }
       }
      }
      if(entry){
       auto ad=[MTL4ArgumentTableDescriptor new];ad.maxBufferBindCount=5;
       ad.maxTextureBindCount=2;ad.initializeBindings=YES;
       NSError* ee=nil;auto args=[lease.Device() newArgumentTableWithDescriptor:ad error:&ee];
       if(args){
        [args setAddress:buffers[2].gpuAddress atIndex:2];
        [args setAddress:buffers[3].gpuAddress atIndex:3];
        [args setTexture:entry->contents.gpuResourceID atIndex:0];
        // Finish all fallible work before any new GPU input is exposed.
        lease.AddAllocation(entry->contents);lease.Retain(args);lease.Retain(pipeline);
        if(produce){
         impl->radarValueEntries.push_back(entry);impl->radarValueBytes+=cost;
         lease.Retain(entry->producerPass);
        }
        out.packedEntry87=std::move(entry);out.packedLookup87=pipeline;
        out.packedArguments87=args;out.packedProduce87=produce;
       }
      }
     }
    }
   }catch(...){
    // Optional resources cannot replace or suppress an original command.
    // No pass encoded, no original state changed, complete stock prepared.
    out.packedEntry87.reset();out.packedLookup87=nil;out.packedArguments87=nil;out.packedProduce87=false;
   }
  }
 }

 // Optional new R16 role0 transport only; stock raster+args remain intact.
 if(RadarR16Enabled87()&&command.output){
  try {
   const bool preserves=consumer.stage==NativePostprocessStage::World&&RadarR16Draw87(command,target,uniform,out.raster,mask,contents,out.images);
   impl->ObserveRadar16(command,target,false,preserves,out.radar16Prior,out.radar16Current);
   if(preserves&&out.radar16Prior&&out.radar16Current&&!impl->radar16CompilerFailed&&
     target.output.device==lease.Device()&&target.previous.device==lease.Device()){
    const auto start=Clock::now();NSError* e=nil;
    const auto validationMode=ShaderValidationMode(validation);
    auto pipeline=impl->radar16Pipelines[validationMode];
    if(!pipeline){
     if(!impl->radar16Library)impl->radar16Library=lease.NewLibrary(jammerseed87::LibraryDescriptor(),&e);
     if(impl->radar16Library)pipeline=lease.NewRenderPipeline(jammerseed87::PipelineDescriptor(impl->radar16Library,validationMode),&e,false);
     if(pipeline)impl->radar16Pipelines[validationMode]=pipeline;
     else impl->radar16CompilerFailed=true;
     milliseconds+=Milliseconds(start);
    }
    if(pipeline){
     auto args=jammerseed87::Arguments(lease.Device(),target.previous,&e);
     if(args){lease.Retain(pipeline);lease.Retain(args);out.radar16Pipeline=pipeline;out.radar16Arguments=args;}
    }
   }
  }catch(...){out.radar16Pipeline=nil;out.radar16Arguments=nil;}
 }
 // Independent V2 opt-in; domain observation is completed before every
 // original public generation. No change to the scalar RTT allocator.
 if(FusedEnabled87()&&command.output){
  if(FusedWarmEnabled87())impl->EnsureFusedWarmContext87(lease);
  try {
   const bool preserves=FusedPositiveDraw87(command,target,uniform,out.raster);
   impl->ObserveFused87(command,target,false,preserves,out.fusedPrior87,out.fusedCurrent87);
   // Optional PSO warm request is independent of cache/proof readiness.
   // This is the *actual* observed original R32F absolute winner/runner
   // source, exact full 1:1 target, source role, and validation. A real
   // full original redraw may therefore compile the same target state's
   // optional PSO without predicting a count, allocating textures or drawing.
   id<MTLRenderPipelineState> warmedFused87=nil;
   if(FusedWarmEnabled87()&&preserves&&consumer.stage==NativePostprocessStage::World){
    const bool requestedRunner=uniform.coverageFlags[1]==2.f;
    const unsigned requestedMask=requestedRunner?3u:1u;
    const bool actualBindings=mask==requestedMask&&contents==mask&&
      out.images.size()==(requestedRunner?2u:1u)&&PackedOriginalImage87(out.images[0],target.width,target.height)&&
      (!requestedRunner||PackedOriginalImage87(out.images[1],target.width,target.height));
    if(actualBindings)warmedFused87=impl->FusedPipeline87(lease,requestedRunner,validation,command.sourceDrawFrame,milliseconds);
   }
   // Only reuse an already scheduled v1 private contribution, NOT its
   // creating command. That keeps v1's private producer/original copy order
   // unchanged and avoids trying to decide readiness after skipping a copy.
   const bool first89=out.packedProduce87&&FirstWinnerEnabled89()&&
      uniform.coverageFlags[1]==1.f&&draw.surface.scissor&&out.images.size()==1&&
      target.color==MTLPixelFormatR32Float&&
      out.packedEntry87&&!out.packedEntry87->binaryR16&&out.packedEntry87->contents&&out.packedEntry87->producerPass&&
      out.packedEntry87->producerPass.colorAttachments[0].texture==out.packedEntry87->contents&&
      out.packedEntry87->draw==command.draw&&out.packedEntry87->winnerOwner==command.output->image&&
      out.packedEntry87->winnerGeneration==command.output->generation&&
      out.images[0].texture!=target.previous&&out.images[0].texture!=target.output&&
      out.images[0].texture!=out.packedEntry87->contents;
   if(out.fusedPrior87&&out.fusedCurrent87&&out.packedEntry87&&!out.packedEntry87->binaryR16&&(!out.packedProduce87||first89)&&
      out.packedLookup87&&out.packedArguments87&&preserves&&
      FusedPriorMatches87(command,target,out.fusedPrior87)&&
      (target.previous.usage&MTLTextureUsageShaderRead)&&
      out.packedEntry87->contents!=target.previous&&out.packedEntry87->contents!=target.output&&
      PackedPlainR32Texture87(out.packedEntry87->contents,target.width,target.height)){
    const bool runner=uniform.coverageFlags[1]==2.f;
    if(!runner||(textures[1]&&textures[1]!=target.previous&&textures[1]!=target.output&&
       textures[1]!=out.packedEntry87->contents&&draw.images[1].version&&
       draw.images[1].version->image!=command.output->image&&
       PackedPlainR32Texture87(textures[1],target.width,target.height)&&
       (textures[1].usage&MTLTextureUsageShaderRead))){
     auto pipeline=FusedWarmEnabled87()?warmedFused87:impl->FusedPipeline87(lease,runner,validation,command.sourceDrawFrame,milliseconds);
     if(pipeline){
      // Use actual native raster scissor after effectstate::Viewport, not
      // a guessed Lua/view/camera rectangle. This is physical half-open XY.
      const auto s=out.raster.scissor;
      std::array<uint32_t,8> values{uint32_t(s.x),uint32_t(s.y),uint32_t(s.x+s.width),uint32_t(s.y+s.height),
       (uniform.imageOptions[0]>>1)&1u,0,0,0};
      auto packedOpts=PreviewUpload(lease,values.data(),sizeof(values));
      auto ad=[MTL4ArgumentTableDescriptor new];ad.maxBufferBindCount=1;
      ad.maxTextureBindCount=runner?3:2;ad.initializeBindings=YES;
      NSError* error=nil;auto args=[lease.Device()newArgumentTableWithDescriptor:ad error:&error];
      if(args){
       [args setAddress:packedOpts.gpuAddress atIndex:0];
       [args setTexture:target.previous.gpuResourceID atIndex:0];
       [args setTexture:out.packedEntry87->contents.gpuResourceID atIndex:1];
       if(runner)[args setTexture:textures[1].gpuResourceID atIndex:2];
       auto pass=[MTL4RenderPassDescriptor new];
       pass.renderTargetWidth=target.width;pass.renderTargetHeight=target.height;
       auto a=pass.colorAttachments[0];a.texture=target.output;
       a.loadAction=MTLLoadActionDontCare;a.storeAction=MTLStoreActionStore;
       if(pass){
        // All fallible work complete. Actual public output remains an
        // independent original allocation and version; only transport is
        // selected at EncodeTarget after the true predecessor is readable.
        lease.Retain(pipeline);lease.Retain(args);lease.Retain(pass);
        out.fusedPipeline87=pipeline;out.fusedArguments87=args;out.fusedPass87=pass;out.newWinnerTransport89=first89;
       }
      }
     }
    }
   }
  }catch(...){
   out.fusedPipeline87=nil;out.fusedArguments87=nil;out.fusedPass87=nil;
   // Optional allocation failure cannot replace an actual command.
  }
 }

 observeSeed87();
 return prepared;
}
}
