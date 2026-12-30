/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "UIOptions92.h"
#include "Metal4LocalWideLine.h"
namespace rendering::metal4::uiJoin91 {
enum class Shape : unsigned { Grid, Plan };
constexpr float Width(Shape s) { return s==Shape::Grid?1.75f:2.f; }
inline bool Enabled(Shape shape,float width,unsigned samples) {
 return uiRelease92::enabled()&&width==Width(shape)&&localLine::Enabled(width+2.f,samples);
}
// Both modes use the same bindings. Only the grid splits them across stages.
template<Shape S>inline bool Encode(id<MTL4RenderCommandEncoder> e,id<MTLRenderPipelineState> stock,
 id<MTLRenderPipelineState> line,id<MTL4ArgumentTable> vertex,id<MTL4ArgumentTable> fragment,NSUInteger segments){
 const bool selected=line&&[e respondsToSelector:@selector(setLineWidth:)];
 [e setRenderPipelineState:selected?line:stock];
 if constexpr(S==Shape::Grid){
  [e setArgumentTable:vertex atStages:MTLRenderStageVertex];
  [e setArgumentTable:fragment atStages:MTLRenderStageFragment];
 } else [e setArgumentTable:vertex atStages:MTLRenderStageVertex|MTLRenderStageFragment];
 if(selected){
  id<BARLocalWideEncoder> enc=static_cast<id<BARLocalWideEncoder>>(e);
  [enc setLineWidth:localLine::RasterWidth(Width(S)+2.f)];
  [e drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:2*segments instanceCount:1];
  [enc setLineWidth:1.f];
 }else [e drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:segments];
 return selected;
}
}
