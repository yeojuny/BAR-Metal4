/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#import <Metal/Metal.h>
#include <cmath>
#include <cstdlib>
#include <cstring>
// Experimental macOS-only build. This selector is SPI, not part of the public SDK.
@protocol BARLocalWideEncoder <MTL4RenderCommandEncoder>
- (void)setLineWidth:(float)width;
@end
namespace rendering::metal4::localLine {
// OpenGL 4.6 section 14.5.2.2: aliased line coverage has an integral width.
// Leave the original unrounded lineWidthPx in the shader for edge attenuation.
inline float RasterWidth(float width) { return std::floor(width + 0.5f); }
inline bool Enabled(float width, unsigned samples) {
 static const bool enabled=[] {
  const char* off=std::getenv("BAR_LOCAL_FORCE_TRIANGLE_LINES");
  return !(off && std::strcmp(off,"1")==0);
 }();
 return enabled && samples==1 && std::isfinite(width) && width>=1.f && width<=8.f;
}
inline bool Draw(id<MTL4RenderCommandEncoder> encoder,id<MTLRenderPipelineState> pipeline,
                 id<MTL4ArgumentTable> table,float width,uint32_t segments,uint32_t instances) {
 if (!pipeline || !table || ![encoder respondsToSelector:@selector(setLineWidth:)]) return false;
 [encoder setRenderPipelineState:pipeline];
 [encoder setArgumentTable:table atStages:MTLRenderStageVertex|MTLRenderStageFragment];
 id<BARLocalWideEncoder> lines=static_cast<id<BARLocalWideEncoder>>(encoder);
 [lines setLineWidth:RasterWidth(width)];
 [encoder drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:segments*2u instanceCount:instances];
 [lines setLineWidth:1.f];
 return true;
}
}
