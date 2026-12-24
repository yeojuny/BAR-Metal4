#pragma once
namespace rendering::metal4 {
inline constexpr const char* NativePiPRangeSupportShaderSource81=R"MSL(
// This pass only narrows the actual coverage quad; retain the original
// window endpoints and reference GL diamond fragment implementation.
inline bool PiPExactRangeBox81(float2 a,float2 b,float width,thread float2& low,thread float2& high,
 thread bool& snappedEmpty) {
 snappedEmpty=false;
 if(!all(isfinite(a))||!all(isfinite(b))||!isfinite(width)||width<=0.f||
    any(abs(a)>16384.f)||any(abs(b)>16384.f))return false;
 const float count=max(1.f,floor(width+.5f));
 if(count!=1.f&&count!=3.f)return false;
 const int2 qa=int2(floor(a*256.f+.5f)),qb=int2(floor(b*256.f+.5f)),delta=qb-qa;
 if(all(delta==0)){snappedEmpty=true;return true;}
 // A covered major center must be within 0.5 px of the snapped endpoints.
 // The final minor center is within count/2 of the exact rational crossing:
 // floor((2*n-(count-1)*d-1)/(2*d)) includes the negative-epsilon tie.
 // Extrapolate the center line at most 0.5 px in minor because |slope|<=1.
 // Extra .25px on each bound makes clipping/projection/raster roundoff safe.
 const bool xMajor=abs(delta.x)>=abs(delta.y);
 const float minorBound=count*.5f+.75f;
 const float2 slack=xMajor?float2(.75f,minorBound):float2(minorBound,.75f);
 const float2 aabbLo=float2(min(qa,qb))*(1.f/256.f)-slack;
 const float2 aabbHi=float2(max(qa,qb))*(1.f/256.f)+slack;
 if(any(aabbLo<=low+.125f)||any(aabbHi>=high-.125f))return false;
 low=aabbLo;high=aabbHi;return true;
}
vertex RangeVarying OriginalWeaponRangePiPSupportLine81(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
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
 bool snappedEmpty=false;PiPExactRangeBox81(out.lineA.xy,out.lineB.xy,u.raster.y,low,high,snappedEmpty);
 if(snappedEmpty)return out;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}
)MSL";
}
