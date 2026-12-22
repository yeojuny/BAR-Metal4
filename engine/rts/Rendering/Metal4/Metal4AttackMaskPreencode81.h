/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#import <Metal/Metal.h>
#include <array>
#include <initializer_list>
#include <limits>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <cstring>

namespace rendering::metal4::attackMaskPreencode81 {
enum Reject: uint32_t {
 Scope=1u<<0, OriginalInsertion=1u<<1, MaskShape=1u<<2, Clear=1u<<3,
 Target=1u<<4, Prior=1u<<5, Competing=1u<<6, Alias=1u<<7, Height=1u<<8,
 Successors=1u<<9, MainAttachment=1u<<10, NoLiveMain=1u<<11, Borrowed=1u<<12,
};
inline bool Enabled(){
 static const bool value=[] {const auto* p=std::getenv("BAR_NATIVE_ATTACK_MASK_PREENCODE81");return p&&std::strcmp(p,"1")==0;}();
 return value;
}
inline bool OrderOnly() {
 static const bool value=[] {const auto* p=std::getenv("BAR_NATIVE_ATTACK_MASK_PREENCODE81_ORDER_ONLY");return p&&std::strcmp(p,"1")==0;}();
 return value;
}
inline bool TrueRetainV3() {
 static const bool value=[] {const auto* p=std::getenv("BAR_NATIVE_ATTACK_MASK_TRUE_RETAIN84");return p&&std::strcmp(p,"1")==0;}();
 return value;
}
inline bool Witness() {
 static const bool value=[] {const auto* p=std::getenv("BAR_NATIVE_ATTACK_MASK_PREENCODE81_WITNESS");return p&&std::strcmp(p,"1")==0;}();
 return value;
}

struct PriorVersion {
 bool attached=false, exactLogicalAndPhysicalOwner=false, callback=false, completed=false, stored=false;
 uint64_t producer=0;
 constexpr bool MayRead(uint64_t submission) const {
  // Image() already installed its exact pending-event receipt or CPU fallback.
  // Never admit an unencoded generation or another writer in this command.
  return !attached || (exactLogicalAndPhysicalOwner&&callback&&stored&&producer&&submission&&producer!=submission);
 }
};

enum class SuccessorKind { RangeReadOnly, RangeReadsThisColor, OtherAttachmentOnly, NaturalClose, Unknown };
struct SuccessorsProof {
 unsigned matchingConsumers=0;
 unsigned attachmentPackets=0;
 bool atEnd=false;
 constexpr bool Advance(SuccessorKind k) {
  switch(k){
   case SuccessorKind::RangeReadsThisColor: ++matchingConsumers; [[fallthrough]];
   case SuccessorKind::RangeReadOnly: case SuccessorKind::OtherAttachmentOnly: ++attachmentPackets;return true;
   case SuccessorKind::NaturalClose: atEnd=true;return false;
   default: return false;
  }
 }
 constexpr bool Admit(bool closesAfterSuffix) const {
  return matchingConsumers!=0 && (atEnd || closesAfterSuffix);
 }
};

// The pinned Coverage FBO clears color once, then clears depth completely
// before each populated bit/channel. Retain every draw, including the later
// depth clear, at its exact inner-mask ordinal. No emptied or trailing
// channel; none may erase the accumulated R8 from an earlier channel.
struct ChannelProof {
 unsigned phase=0, bit=0, groups=0, maskDraws=0;
 constexpr bool ColorClear(){if(phase)return false;phase=1;return true;}
 constexpr bool DepthClear(){if(phase!=1&&phase!=3)return false;phase=2;return true;}
 constexpr bool Draw(float write){
  const unsigned channel=write==1.f/255.f?1u:write==2.f/255.f?2u:write==4.f/255.f?4u:write==8.f/255.f?8u:0u;
  if(!channel)return false;
  if(phase==2){if(channel<=bit)return false;bit=channel;++groups;phase=3;}
  else if(phase!=3||channel!=bit)return false;
  ++maskDraws;return true;
 }
 constexpr bool Complete() const{return phase==3&&groups>=1&&groups<=4&&maskDraws>=groups;}
};
// Metal's defaultRasterSampleCount is used only without attachments. A
// stock RTT leaves it zero; for the private mask pair the two actual
// attachment sampleCount=1 properties are authoritative. MAIN stays strict.
inline bool PlainDescriptor(MTL4RenderPassDescriptor* __unsafe_unretained p,bool attachedMask=false) {
 return p&&(p.defaultRasterSampleCount==1||(attachedMask&&p.defaultRasterSampleCount==0))&&p.renderTargetArrayLength<=1&&!p.imageblockSampleLength&&
  !p.threadgroupMemoryLength&&!p.tileWidth&&!p.tileHeight&&!p.rasterizationRateMap&&
  !p.visibilityResultBuffer&&p.visibilityResultType==MTLVisibilityResultTypeReset&&
  !p.supportColorAttachmentMapping&&![p getSamplePositions:nullptr count:0];
}
inline bool Root2D(id<MTLTexture> __unsafe_unretained t) {
 return t&&t.textureType==MTLTextureType2D&&t.sampleCount==1&&t.mipmapLevelCount==1&&
  t.arrayLength==1&&!t.parentTexture&&!t.buffer&&!t.heap&&!t.iosurface&&!t.shareable;
}
inline bool SameAttachment(MTLRenderPassAttachmentDescriptor* __unsafe_unretained a,
 id<MTLTexture> __unsafe_unretained t,MTLLoadAction load) {
 return a&&t&&a.texture==t&&!a.level&&!a.slice&&!a.depthPlane&&!a.resolveTexture&&
  a.loadAction==load&&a.storeAction==MTLStoreActionStore;
}
// This is an exact typed *segment*, including its existing command-level
// close. No general permission for other World draws or borrowed encoders.
enum class LeafV3 { Bloom, SensorLOS, Blueprint, SensorCircle, ResourceSpots, Target, Range, Lights, Distortion, Unknown };
inline constexpr std::array<LeafV3,16> KnownChainV3{
 LeafV3::Bloom,LeafV3::SensorLOS,LeafV3::Blueprint,LeafV3::SensorCircle,LeafV3::SensorCircle,LeafV3::ResourceSpots,
 LeafV3::Target,LeafV3::Range,LeafV3::Range,LeafV3::Range,LeafV3::Range,LeafV3::Range,
 LeafV3::Lights,LeafV3::Lights,LeafV3::Lights,LeafV3::Distortion
};
inline constexpr size_t TargetAtV3=6,FirstLightV3=12;
template<class At> constexpr bool IsKnownChainV3(size_t target,size_t count,At at) {
 if(target<TargetAtV3||target>=count||count-target<KnownChainV3.size()-TargetAtV3)return false;
 const size_t start=target-TargetAtV3;
 const uint64_t first=at(start).second;
 if(!first||first>std::numeric_limits<uint64_t>::max()-KnownChainV3.size())return false;
 for(size_t k=0;k<KnownChainV3.size();++k){
  const auto [kind,sequence]=at(start+k);
  if(kind!=KnownChainV3[k]||sequence!=first+k)return false;
 }
 return true;
}
inline bool ExactReadRootV3(id<MTLTexture> __unsafe_unretained t,id<MTLDevice> __unsafe_unretained device,
 std::initializer_list<id<MTLTexture>> writes) {
 if(!t||!device||t.device!=device||t.sampleCount!=1||t.parentTexture||t.buffer||t.heap||t.iosurface||t.shareable||
   t.framebufferOnly||!(t.usage&MTLTextureUsageShaderRead)||
   (t.storageMode!=MTLStorageModePrivate&&t.storageMode!=MTLStorageModeShared))return false;
 const auto tid=t.gpuResourceID._impl;
 if(!tid)return false;
 for(auto w:writes){
  if(!w||t==w||tid==w.gpuResourceID._impl)return false;
 }
 return true;
}
inline bool Extent(id<MTLTexture> __unsafe_unretained t,NSUInteger width,NSUInteger height) {
 return t&&width&&height&&t.width==width&&t.height==height;
}
inline bool NoMoreColors(MTL4RenderPassDescriptor* __unsafe_unretained p) {
 for(unsigned n=1;n<8;++n)if(p.colorAttachments[n].texture||p.colorAttachments[n].resolveTexture)return false;
 return true;
}
inline bool IsPrivateMaskPair(MTL4RenderPassDescriptor* __unsafe_unretained p, NSUInteger width, NSUInteger height) {
 if(!PlainDescriptor(p,true)||p.renderTargetWidth!=width||p.renderTargetHeight!=height||
  p.stencilAttachment.texture||p.stencilAttachment.resolveTexture||!NoMoreColors(p))return false;
 id<MTLTexture> __unsafe_unretained c=p.colorAttachments[0].texture,z=p.depthAttachment.texture;
 return Root2D(c)&&Root2D(z)&&c!=z&&c.device==z.device&&
  c.pixelFormat==MTLPixelFormatR8Unorm&&z.pixelFormat==MTLPixelFormatDepth16Unorm&&
  c.storageMode==MTLStorageModePrivate&&z.storageMode==MTLStorageModePrivate&&
  (c.usage&MTLTextureUsageShaderRead)&&(c.usage&MTLTextureUsageRenderTarget)&&
  (z.usage&MTLTextureUsageRenderTarget)&&Extent(c,width,height)&&Extent(z,width,height)&&
  SameAttachment(p.colorAttachments[0],c,MTLLoadActionDontCare)&&
  SameAttachment(p.depthAttachment,z,MTLLoadActionDontCare);
}
inline bool IsOrdinaryMain(MTL4RenderPassDescriptor* __unsafe_unretained p,
 id<MTLTexture> __unsafe_unretained c,id<MTLTexture> __unsafe_unretained z,id<MTLTexture> __unsafe_unretained s,
 NSUInteger width,NSUInteger height) {
 if(!PlainDescriptor(p)||!NoMoreColors(p)||p.renderTargetWidth!=width||p.renderTargetHeight!=height)return false;
 return Root2D(c)&&Root2D(z)&&Root2D(s)&&c!=z&&c!=s&&z!=s&&c.device==z.device&&c.device==s.device&&
  c.storageMode==MTLStorageModePrivate&&z.storageMode==MTLStorageModePrivate&&s.storageMode==MTLStorageModePrivate&&
  c.pixelFormat==MTLPixelFormatBGRA8Unorm&&z.pixelFormat==MTLPixelFormatDepth32Float&&s.pixelFormat==MTLPixelFormatStencil8&&
  Extent(c,width,height)&&Extent(z,width,height)&&Extent(s,width,height)&&
  SameAttachment(p.colorAttachments[0],c,MTLLoadActionLoad)&&
  SameAttachment(p.depthAttachment,z,MTLLoadActionLoad)&&
  SameAttachment(p.stencilAttachment,s,MTLLoadActionLoad);
}
// Same fresh dynamic defaults used by the existing ModelPass160 scheduler.
// Both the original resumed and retained encoders then run unchanged
// setupViewport and attachment-only draws, which bind their own PSO, table,
// and depth. No active native world path sets depth bounds or mesh state.
inline void RetainOriginalSeam(id<MTL4RenderCommandEncoder> __unsafe_unretained e, NSUInteger width, NSUInteger height) {
 // Preserve the original queue release for subsequent encoders. The
 // unchanged mask has already issued its own release; its R8 cannot be
 // sampled until this prior-encoder acquire. Never request an in-pass wait.
 [e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 [e barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
 [e setViewport:MTLViewport{0,0,double(width),double(height),0,1}];
 [e setScissorRect:MTLScissorRect{0,0,width,height}];
 [e setVertexAmplificationCount:1 viewMappings:nullptr];
 [e setVisibilityResultMode:MTLVisibilityResultModeDisabled offset:0];
 [e setFrontFacingWinding:MTLWindingClockwise];
 [e setCullMode:MTLCullModeNone];
 [e setDepthClipMode:MTLDepthClipModeClip];
 [e setDepthBias:0 slopeScale:0 clamp:0];
 [e setStencilFrontReferenceValue:0 backReferenceValue:0];
 [e setBlendColorRed:0 green:0 blue:0 alpha:0];
 [e setTriangleFillMode:MTLTriangleFillModeFill];
 [e setDepthStencilState:nil];
 [e setArgumentTable:nil atStages:MTLRenderStageVertex|MTLRenderStageFragment];
}
} // namespace rendering::metal4::attackMaskPreencode81
