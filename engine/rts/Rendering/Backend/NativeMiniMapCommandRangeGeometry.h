#pragma once
#include "NativeMiniMapData.h"
#include <span>
#include <stdexcept>
namespace rendering {
inline std::array<float,2> NativeMiniMapNormalizedPosition(unsigned rotation,std::array<float,2> p,float xSpan,float zSpan) {
 const float x=p[0]/xSpan,z=p[1]/zSpan;
 switch(rotation) {
  case 0:return {x,1-z};
  case 1:return {z,x};
  case 2:return {1-x,z};
  case 3:return {1-z,1-x};
  default:throw std::runtime_error("Invalid original minimap quarter turn");
 }
}
constexpr bool NativeBasicMiniMapMayDrawCommandRanges(bool building,bool queue,bool anySelected){
 return building||queue||anySelected;
}
// Captured from the original ring producer in its original source order.
// Use logical pixel width requested by stock DrawMapStuff(true).
template<class Vertex>
void AppendNativeMiniMapCommandRing(std::vector<NativeMiniMapLine>& out,std::span<const Vertex> points, std::array<float,4> color, bool loop) {
 if(points.size()<2 || color[3]==0) return;
 const auto append=[&](const Vertex& a,const Vertex& b){out.push_back({{a.x,a.z},{b.x,b.z},color,1.49f});};
 if(loop) for(size_t i=0;i<points.size();++i)append(points[i],points[(i+1)%points.size()]);
 else for(size_t i=1;i<points.size();i+=2)append(points[i-1],points[i]);
}
}
