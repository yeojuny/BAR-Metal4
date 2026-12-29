#pragma once
#import <Metal/Metal.h>

// The two prepared passes construct their own descriptors internally.
// This adapter lives at a single encode call. The real command buffer
// receives every call and produces all encoders. No swizzling or shared
// device state. Only copies of qualifying descriptors get explicit tiles.
namespace fineScope89 {
inline bool compatible(MTL4RenderPassDescriptor *p,bool multiple){
 if(!p||p.tileWidth||p.tileHeight||p.visibilityResultBuffer||p.rasterizationRateMap||
    p.imageblockSampleLength||p.threadgroupMemoryLength||p.renderTargetArrayLength>1||
    p.stencilAttachment.texture||p.defaultRasterSampleCount>1)return false;
 const NSUInteger w=multiple?1920:960,h=multiple?1080:540;
 if((p.renderTargetWidth&&p.renderTargetWidth!=w)||(p.renderTargetHeight&&p.renderTargetHeight!=h))
  return false;
 auto valid=[&](MTLRenderPassAttachmentDescriptor* a){
  const auto t=a.texture;
  return t&&t.textureType==MTLTextureType2D&&t.sampleCount==1&&t.width==w&&t.height==h&&
   !a.resolveTexture&&!a.level&&!a.slice&&!a.depthPlane;
 };
 const auto c=p.colorAttachments[0];
 if(!valid(c)||c.storeAction!=MTLStoreActionStore)return false;
 if(multiple){
  if(c.texture.pixelFormat!=MTLPixelFormatRGBA8Unorm||c.loadAction!=MTLLoadActionClear||
     !valid(p.depthAttachment)||p.depthAttachment.texture.pixelFormat!=MTLPixelFormatDepth32Float)return false;
 }else if(c.texture.pixelFormat!=MTLPixelFormatRGBA16Float||c.loadAction!=MTLLoadActionLoad||
           p.depthAttachment.texture)return false;
 for(NSUInteger k=1;k<8;++k){
  auto a=p.colorAttachments[k];
  if(multiple&&k<5){if(!valid(a))return false;}
  else if(a.texture)return false;
 }
 return true;
}
}
@interface BARFinePassBuffer89 : NSObject {
 @public __strong id<MTL4CommandBuffer> buffer;
 @public BOOL multipleTargets;
}
@end
@implementation BARFinePassBuffer89
- (id)forwardingTargetForSelector:(SEL)sel {return buffer;}
- (BOOL)respondsToSelector:(SEL)sel {return [buffer respondsToSelector:sel]||[super respondsToSelector:sel];}
- (BOOL)conformsToProtocol:(Protocol*)proto {return [buffer conformsToProtocol:proto]||[super conformsToProtocol:proto];}
- (id<MTL4ComputeCommandEncoder>)computeCommandEncoder {return [buffer computeCommandEncoder];}
- (id<MTL4RenderCommandEncoder>)renderCommandEncoderWithDescriptor:(MTL4RenderPassDescriptor*)p {
 if(fineScope89::compatible(p,multipleTargets)){
  MTL4RenderPassDescriptor *copy=[p copy];
  if(copy&&copy!=p){
   copy.tileWidth=16;
   copy.tileHeight=16;
   return [buffer renderCommandEncoderWithDescriptor:copy];
  }
 }
 return [buffer renderCommandEncoderWithDescriptor:p];
}
@end
namespace fineScope89 {
inline id<MTL4CommandBuffer> select(id<MTL4CommandBuffer> real,bool enable,bool multiple){
 if(!enable||!real)return real;
 auto b=[BARFinePassBuffer89 new];
 if(!b)return real;
 b->buffer=real;b->multipleTargets=multiple;
 return (id<MTL4CommandBuffer>)b;
}
}
