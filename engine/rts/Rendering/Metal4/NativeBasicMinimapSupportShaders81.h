/* BAR Native Metal4 stock Basic minimap exact conservative support; GPL v2 or later. */
#pragma once
namespace rendering::metal4 {
inline constexpr const char* NativeBasicMinimapSupportShaderSource81=R"MSL(
inline bool MiniSupportBox(float2 a,float2 b,float width,thread float2& low,thread float2& high,
 thread bool& snappedEmpty) {
 snappedEmpty=false;
 if(!all(isfinite(a))||!all(isfinite(b))||!isfinite(width)||width<=0.f||
    max(1.f,floor(width+.5f))!=1.f||any(abs(a)>16384.f)||any(abs(b)>16384.f))
  return false;
 const int2 qa=int2(floor(a*256.f+.5f)),qb=int2(floor(b*256.f+.5f)),dq=qb-qa;
 if(all(dq==0)){snappedEmpty=true;return true;} // original fragment rejects same snapped endpoints
 const bool xMajor=abs(dq.x)>=abs(dq.y);
 // Some accepted centered diamond imposes major center within .5 of segment.
 // The width=1 band center is within .5 of the rational minor crossing; major
 // extrapolation of at most .5 changes minor by at most .5 since |slope|<=1.
 // Add 1/4 pixel margin to each exact support bound for snap/viewport/raster
 // conversion. All new corners are strictly inside the old quad.
 const float2 slack=xMajor?float2(.75f,1.25f):float2(1.25f,.75f);
 const float2 narrowLow=float2(min(qa,qb))*(1.f/256.f)-slack;
 const float2 narrowHigh=float2(max(qa,qb))*(1.f/256.f)+slack;
 if(any(narrowLow<=low+.125f)||any(narrowHigh>=high-.125f))return false;
 low=narrowLow;high=narrowHigh;return true;
}
vertex RangeVarying OriginalWeaponRangeBasicMinimapSupportLine81(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
 const device float4* vertices [[buffer(0)]],const device RangeInstance* rows [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant RangeUniform& u [[buffer(3)]],
 texture2d<float> height [[texture(0)]],sampler hs [[sampler(0)]]) {
 const uint segment=vertexIndex/6,corner=vertexIndex%6;
 const float4 model=u.values1.w>0.5f?float4(0):positions[instance];
 const auto va=OriginalRangeVertex(vertices[segment],rows[instance],model,instance,u,height,hs);
 const auto vb=OriginalRangeVertex(vertices[(segment+1)%u.options.w],rows[instance],model,instance,u,height,hs);
 float4 a=va.position,b=vb.position;
 RangeVarying out;out.color=vb.color;
 out.lineA=out.lineB=float3(0);out.position=float4(2,2,2,1);
 if(!all(isfinite(a))||!all(isfinite(b))||!ClipRangeLine(a,b))return out;
 const float3 av=a.xyz/a.w,bv=b.xyz/b.w;
 // Negative Metal-window Y differs from the GL window grid by integer target height.
 out.lineA=float3(u.viewport.x+(av.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-av.y)*0.5f*u.viewport.w,av.z);
 out.lineB=float3(u.viewport.x+(bv.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-bv.y)*0.5f*u.viewport.w,bv.z);
 const float extent=max(1.0f,floor(u.raster.y+0.5f))*0.5f+2.0f;
 float2 low=min(out.lineA.xy,out.lineB.xy)-extent,high=max(out.lineA.xy,out.lineB.xy)+extent;
 bool snappedEmpty=false;MiniSupportBox(out.lineA.xy,out.lineB.xy,u.raster.y,low,high,snappedEmpty);
 if(snappedEmpty)return out;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}
)MSL";
}
