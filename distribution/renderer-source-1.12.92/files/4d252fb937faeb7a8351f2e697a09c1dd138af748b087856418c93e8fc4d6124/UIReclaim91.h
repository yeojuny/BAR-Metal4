/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
namespace rendering::metal4 {
// Conservative line only. GL coverage, blending and endpoint ownership still
// come from the stock ReclaimSourceFragment131 and original clipped endpoints.
inline constexpr char UIEdge91[]=R"MSL(
vertex ReclaimSourceOut131 UIEdge91Vertex(uint v [[vertex_id]],device const float4* vertices [[buffer(0)]],device const float4* params [[buffer(1)]],constant Uniform& u [[buffer(2)]],constant ReclaimSourceRaster131& raster [[buffer(3)]]) {
 const bool end=(v&1u)!=0;
 auto o=ReclaimSourceCorner131(ReclaimSourceLine131(v>>1u,vertices,params,u,raster),raster,end?2u:0u);
 float2 d=o.endpoints.zw-o.endpoints.xy;
 float len=length(d);
 if (len>0.f) {
   float2 p=(end?o.endpoints.zw:o.endpoints.xy)+(d/len)*(end?1.5f:-1.5f);
   o.position.xy=2.f*p/raster.target.xy-1.f;
 }
 return o;
}
)MSL";
}
