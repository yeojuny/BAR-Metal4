/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
namespace rendering::metal4 {
inline constexpr char UIAxes91[]=R"MSL(
inline float2 UIDirect91(float4 endpoints,float2 size,bool end){
 float2 delta=endpoints.zw-endpoints.xy;
 float len=length(delta);
 if(!(len>0.f))return float2(2,2);
 float2 p=(end?endpoints.zw:endpoints.xy)+delta/len*(end?1.5f:-1.5f);
 return 2.f*p/size-1.f;
}
)MSL";
inline constexpr char UIGrid91[]=R"MSL(
vertex GridSourceVarying UIGrid91Vertex(uint v [[vertex_id]],constant GridSourceUniform& u [[buffer(0)]],texture2d<float> heights [[texture(0)]]) {
 bool end=(v&1u)!=0;
 auto o=GridSourceCorner(GridSourceLine(u,heights,v>>1u),u,end?2u:0u);
 o.position.xy=UIDirect91(o.endpoints,u.raster.xy,end);return o;
}
)MSL";
inline constexpr char UIPlan91[]=R"MSL(
vertex BlueprintSourceOut129 UIPlan91Vertex(uint v [[vertex_id]],device const BlueprintOutlineInstance* instances [[buffer(0)]],constant BlueprintSourceUniform129& u [[buffer(2)]],texture2d<float> heights [[texture(0)]]) {
 uint id=v>>1u;bool end=(v&1u)!=0;
 auto o=BlueprintSourceCorner129(BlueprintSourceLine129(u,heights,instances[id/4],id%4),u,end?2u:0u);
 o.position.xy=UIDirect91(o.endpoints,u.raster.xy,end);return o;
}
)MSL";
}
