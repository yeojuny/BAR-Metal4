#pragma once
namespace rendering::metal4 {
inline constexpr const char* WorldSupportSrc87=R"MSL(
// Raster-support-only difference. Original clipped center line, provoking color, exact coverage and depth stay unchanged.
inline bool WorldLineSupport87(float2 a,float2 b,float width,thread float2& low,thread float2& high){
 if(!all(isfinite(a))||!all(isfinite(b))||!isfinite(width)||width<=0.f||width>64.f||
    any(abs(a)>8192.f)||any(abs(b)>8192.f))return false; // leave original geometry
 const int2 qa=int2(floor(a*256.f+.5f)),qb=int2(floor(b*256.f+.5f)),d=qb-qa;
 if(all(d==0))return true;
 const int2 cell=int2(qa.x+qa.y+128,qa.x-qa.y+128)&255;
 const int2 end=cell+int2(d.x+d.y,d.x-d.y);
 if(all(cell>int2(0))&&all(end>int2(0))&&all(end<int2(256)))return true; // open diamond / gap; no exit or tie.
 const bool xMajor=abs(d.x)>=abs(d.y);
 const float band=max(1.f,floor(width+.5f))*.5f+.75f;
 const float2 pad=xMajor?float2(.75f,band):float2(band,.75f);
 const float2 lo=float2(min(qa,qb))*(1.f/256.f)-pad,hi=float2(max(qa,qb))*(1.f/256.f)+pad;
 if(all(lo>low+.125f)&&all(hi<high-.125f)){low=lo;high=hi;}
 return false;
}
vertex RangeVarying OriginalWorldSupportedLine87(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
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
 if(WorldLineSupport87(out.lineA.xy,out.lineB.xy,u.raster.y,low,high))return out;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}
)MSL";
inline constexpr const char* WorldInnerSupportSrc87=R"MSL(
inline RangeVarying WorldSupportedInnerCoverage87(float4 a,float4 b,float4 color,uint corner,constant RangeUniform& u) {
 RangeVarying out;out.color=color;
 out.lineA=out.lineB=float3(0);out.position=float4(2,2,2,1);
 if(!all(isfinite(a))||!all(isfinite(b))||!ClipRangeLine(a,b))return out;
 const float3 av=a.xyz/a.w,bv=b.xyz/b.w;
 out.lineA=float3(u.viewport.x+(av.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-av.y)*0.5f*u.viewport.w,av.z);
 out.lineB=float3(u.viewport.x+(bv.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-bv.y)*0.5f*u.viewport.w,bv.z);
 const float extent=max(1.0f,floor(u.raster.y+0.5f))*0.5f+2.0f;
 float2 low=min(out.lineA.xy,out.lineB.xy)-extent,high=max(out.lineA.xy,out.lineB.xy)+extent;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 float2 pixel;
 if(!WeaponRangeInnerStripPixel(out.lineA.xy,out.lineB.xy,u.raster.y,low,high,corner,pixel)){
  if(WorldLineSupport87(out.lineA.xy,out.lineB.xy,u.raster.y,low,high))return out;
  pixel=mix(low,high,corners[indices[corner]]);
 }
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}
vertex RangeVarying OriginalWorldSupportedInner87(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
 const device float4* vertices [[buffer(0)]],const device RangeInstance* rows [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant RangeUniform& u [[buffer(3)]],
 texture2d<float> height [[texture(0)]],sampler hs [[sampler(0)]]) {
 const uint segment=vertexIndex/6,corner=vertexIndex%6;
 const float4 model=u.values1.w>0.5f?float4(0):positions[instance];
 const auto va=OriginalRangeVertex(vertices[segment],rows[instance],model,instance,u,height,hs);
 const auto vb=OriginalRangeVertex(vertices[(segment+1)%u.options.w],rows[instance],model,instance,u,height,hs);
 return WorldSupportedInnerCoverage87(va.position,vb.position,vb.color,corner,u);
}
)MSL";
}
