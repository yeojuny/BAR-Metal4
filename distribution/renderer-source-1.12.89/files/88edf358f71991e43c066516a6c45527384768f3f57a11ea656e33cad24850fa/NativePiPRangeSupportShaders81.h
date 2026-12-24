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
 if(count!=1.f&&count!=3.f&&count!=4.f)return false;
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
inline constexpr const char* NativePiPNoExitShaderSource81=R"MSL(
// Same snapped points as RangeDiamond. Each transformed cell is either an
// open unit sample diamond (checkerboard parity) or a gap. Strictly inside
// one cell at both ends guarantees no diamond EXIT anywhere along the line.
// Do not admit ties: integer boundary cases keep the original symbolic test.
inline bool PiPLineNoDiamondExit(int2 a,int2 b){
 const int2 d=b-a;
 const int2 cellPos=int2(a.x+a.y+128,a.x-a.y+128)&255;
 const int2 cellEnd=cellPos+int2(d.x+d.y,d.x-d.y);
 return all(cellPos>int2(0))&&all(cellEnd>int2(0))&&all(cellEnd<int2(256));
}
inline bool PiPNoExitRangeBox81(float2 a,float2 b,float width,thread float2& low,thread float2& high,
 thread bool& snappedEmpty) {
 snappedEmpty=false;
 if(!all(isfinite(a))||!all(isfinite(b))||!isfinite(width)||width<=0.f||
    any(abs(a)>16384.f)||any(abs(b)>16384.f))return false;
 const float count=max(1.f,floor(width+.5f));
 if(count!=1.f&&count!=3.f&&count!=4.f)return false;
 const int2 qa=int2(floor(a*256.f+.5f)),qb=int2(floor(b*256.f+.5f)),delta=qb-qa;
 if(all(delta==0)||PiPLineNoDiamondExit(qa,qb)){snappedEmpty=true;return true;}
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
vertex RangeVarying PiPSupportNoExitLine(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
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
 bool snappedEmpty=false;PiPNoExitRangeBox81(out.lineA.xy,out.lineB.xy,u.raster.y,low,high,snappedEmpty);
 if(snappedEmpty)return out;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}
)MSL";
inline constexpr const char* NativePiPShortDiamondShaderSource81=R"MSL(
// Exact bounded integer local slab intersection, preserving GL symbolics.
// Closed/open and terminal exclusion match original RangeDiamond.
struct PiPShortFrac {int n,d,e1,e2;};
inline int PiPShortCmp(PiPShortFrac a,PiPShortFrac b) {
 const int x=a.n*b.d-b.n*a.d;if(x)return x;
 const int y=a.e1*b.d-b.e1*a.d;if(y)return y;
 return a.e2*b.d-b.e2*a.d;
}
inline bool PiPShortDiamond(int2 a,int2 b,int2 pixel){
 // 15-bit local values; products/subtractions fit signed 32-bit after
 // adjustment. Real PiP coordinates are bounded by the caller's root box.
 const int2 dif=b-a;
 const int2 rel=a-pixel*256-int2(128);
 const int2 start=int2(rel.x+rel.y,rel.x-rel.y);
 const int2 delta=int2(dif.x+dif.y,dif.x-dif.y);
 if(any(abs(start)>16383)||any(abs(delta)>16383))
  return RangeDiamond(a,b,pixel);
 constexpr PiPShortFrac zero={0,1,0,0},one={1,1,0,0};
 const int2 sg=select(int2(1),int2(-1),delta<int2(0));
 const int2 den=abs(delta);
 const int2 lo= -start*sg-128,hi=-start*sg+128;
 if(delta.x==0){
  if(start.x<=-128||start.x>128)return false;
  if(delta.y==0)return false;
  PiPShortFrac h={hi.y,den.y,sg.y,-sg.y};
  return PiPShortCmp(h,zero)>0&&PiPShortCmp(h,one)<0;
 }
 if(delta.y==0){
  if(start.y<=-128||start.y>128)return false;
  PiPShortFrac h={hi.x,den.x,sg.x,sg.x};
  return PiPShortCmp(h,zero)>0&&PiPShortCmp(h,one)<0;
 }
 const PiPShortFrac lx={lo.x,den.x,sg.x,sg.x},hx={hi.x,den.x,sg.x,sg.x};
 const PiPShortFrac ly={lo.y,den.y,sg.y,-sg.y},hy={hi.y,den.y,sg.y,-sg.y};
 return (PiPShortCmp(hx,one)<0||PiPShortCmp(hy,one)<0)&&
        PiPShortCmp(hx,zero)>0&&PiPShortCmp(hy,zero)>0&&
        PiPShortCmp(hx,ly)>0&&PiPShortCmp(hy,lx)>0;
}
inline bool PiPShortLineCovered(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 if(!all(isfinite(originalA.xy))||!all(isfinite(originalB.xy))||!all(isfinite(fragmentPosition))||any(abs(originalA.xy)>16384.f)||any(abs(originalB.xy)>16384.f)||any(abs(fragmentPosition)>32768.f))return RangeLineCoveredAA0(originalA,originalB,fragmentPosition,width,depth);
 const int2 a=int2(floor(originalA.xy*256.0f+0.5f)),b=int2(floor(originalB.xy*256.0f+0.5f));
 const int2 delta=b-a;if(all(delta==0))return false;const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int2 pixel=int2(floor(fragmentPosition));const int major=xMajor?pixel.x:pixel.y;
 const long ma=xMajor?a.x:a.y,mi=xMajor?a.y:a.x,dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 long numerator=mi*dm+(long(major)*256+128-ma)*di,denominator=dm*256;
 if(denominator<0){denominator=-denominator;numerator=-numerator;}
 const int center=int(FloorDivide(numerator,denominator));bool covered=false;
 for(int minor=center-1;minor<=center+1;++minor)if(PiPShortDiamond(a,b,xMajor?int2(major,minor):int2(minor,major))){covered=true;break;}
 if(!covered)return false;
 const int count=max(1,int(floor(width+0.5f)));
 // minor+(1-count)/2-epsilon, exactly as NativeScreenLine's GL wide-line
 // replication. Unit-width major coverage is retained for every width.
 const int lower=int(FloorDivide(2*numerator-long(count-1)*denominator-1,2*denominator));
 const int actual=xMajor?pixel.y:pixel.x;if(actual<lower||actual>=lower+count)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.0f&&depth<=1.0f;
}
fragment RangeFragment PiPShortOriginalLineFragment(RangeVarying input [[stage_in]],constant RangeUniform& u [[buffer(3)]]) {
 const float2 p=input.position.xy;float depth=input.position.z;
 if(!PiPShortLineCovered(input.lineA,input.lineB,float2(p.x,-p.y),u.raster.y,depth))discard_fragment();
 if(!RangeAlpha(input.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {input.color,depth};
}

)MSL";
inline constexpr const char* NativePiPDivisionFreeShaderSource81=R"MSL(
// PiP-only bounded specialization. The original V6 path remains the fallback.
// Work in a fragment-local fixed grid so exact strip bounds fit int32.
inline bool PiPDivisionFreeLineCovered81(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 if(!all(isfinite(originalA.xy))||!all(isfinite(originalB.xy))||!all(isfinite(fragmentPosition))||
    any(abs(originalA.xy)>16384.f)||any(abs(originalB.xy)>16384.f)||
    any(abs(fragmentPosition)>32768.f)||!isfinite(width))
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 const float rounded=max(1.f,floor(width+.5f));
 if(rounded!=1.f&&rounded!=3.f&&rounded!=4.f)
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 const int count=int(rounded);
 const int2 a=int2(floor(originalA.xy*256.f+.5f)),b=int2(floor(originalB.xy*256.f+.5f));
 const int2 delta=b-a;if(all(delta==0))return false;
 const int2 pixel=int2(floor(fragmentPosition));const int2 q=a-pixel*256;
 const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int majorOffset=xMajor?q.x:q.y,minorOffset=xMajor?q.y:q.x;
 const int dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 if(any(abs(delta)>16383)||abs(128-majorOffset)>16383||abs(minorOffset)>16383)
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 // Exact V6 numerator relative to the actual minor pixel, normalized.
 // |N| <= 2*(16383^2); 2*N and the <=6*D corrections fit int32.
 const int sign=dm<0?-1:1;
 const int D=abs(dm)*256;
 const int N=minorOffset*abs(dm)+(128-majorOffset)*(sign*di);
 const int top=N*2-(count-1)*D-1;
 // lower is floor((2*N-(count-1)*D-1)/(2*D)); require -count < lower <= 0.
 if(top<-(count-1)*(D*2)||top>=D*2)return false;
 // Admitted crossing N/D is in [-1.5+eps, 2.5+eps), so floor is in [-2,2].
 const int center=int(N>=-D)+int(N>=0)+int(N>=D)+int(N>=D*2)-2;
 const int minor=xMajor?pixel.y:pixel.x;
 bool covered=false;
 for(int off=center-1;off<=center+1;++off) {
  const int2 candidate=xMajor?int2(pixel.x,minor+off):int2(minor+off,pixel.y);
  if(PiPShortDiamond(a,b,candidate)){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.f&&depth<=1.f;
}
fragment RangeFragment PiPDivisionFreeOriginalLineFragment81(RangeVarying input [[stage_in]],constant RangeUniform& u [[buffer(3)]]) {
 const float2 p=input.position.xy;float depth=input.position.z;
 if(!PiPDivisionFreeLineCovered81(input.lineA,input.lineB,float2(p.x,-p.y),u.raster.y,depth))discard_fragment();
 if(!RangeAlpha(input.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {input.color,depth};
}

)MSL";
inline constexpr const char* NativePiPOneDiamondShaderSource81=R"MSL(
// PiP-only bounded specialization. The original V6 path remains the fallback.
// Work in a fragment-local fixed grid so exact strip bounds fit int32.
inline bool PiPOneDiamondLineCovered81(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 if(!all(isfinite(originalA.xy))||!all(isfinite(originalB.xy))||!all(isfinite(fragmentPosition))||
    any(abs(originalA.xy)>16384.f)||any(abs(originalB.xy)>16384.f)||
    any(abs(fragmentPosition)>32768.f)||!isfinite(width))
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 const float rounded=max(1.f,floor(width+.5f));
 if(rounded!=1.f&&rounded!=3.f&&rounded!=4.f)
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 const int count=int(rounded);
 const int2 a=int2(floor(originalA.xy*256.f+.5f)),b=int2(floor(originalB.xy*256.f+.5f));
 const int2 delta=b-a;if(all(delta==0))return false;
 const int2 pixel=int2(floor(fragmentPosition));const int2 q=a-pixel*256;
 const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int majorOffset=xMajor?q.x:q.y,minorOffset=xMajor?q.y:q.x;
 const int dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 if(any(abs(delta)>16383)||abs(128-majorOffset)>16383||abs(minorOffset)>16383)
  return PiPShortLineCovered(originalA,originalB,fragmentPosition,width,depth);
 // Exact V6 numerator relative to the actual minor pixel, normalized.
 // |N| <= 2*(16383^2); 2*N and the <=6*D corrections fit int32.
 const int sign=dm<0?-1:1;
 const int D=abs(dm)*256;
 const int N=minorOffset*abs(dm)+(128-majorOffset)*(sign*di);
 const int top=N*2-(count-1)*D-1;
 // lower is floor((2*N-(count-1)*D-1)/(2*D)); require -count < lower <= 0.
 if(top<-(count-1)*(D*2)||top>=D*2)return false;
 // Admitted crossing N/D is in [-1.5+eps, 2.5+eps), so floor is in [-2,2].
 const int center=int(N>=-D)+int(N>=0)+int(N>=D)+int(N>=D*2)-2;
 const int minor=xMajor?pixel.y:pixel.x;
 // Along the chosen major axis the snapped slope magnitude is at
 // most one. Any point in a pixel diamond is therefore no farther
 // than 1/2 pixel in minor from the exact major-center crossing.
 // floor(N/D) gives the only candidate except when the crossing is
 // exactly on an integer boundary: also retain the preceding cell.
 // Keep original candidate order and the exact symbolic exit rule.
 bool covered=false;
 for(int off=center-int(N==center*D);off<=center;++off){
  const int2 candidate=xMajor?int2(pixel.x,minor+off):int2(minor+off,pixel.y);
  if(PiPShortDiamond(a,b,candidate)){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.f&&depth<=1.f;
}
fragment RangeFragment PiPOneDiamondOriginalLineFragment81(RangeVarying input [[stage_in]],constant RangeUniform& u [[buffer(3)]]) {
 const float2 p=input.position.xy;float depth=input.position.z;
 if(!PiPOneDiamondLineCovered81(input.lineA,input.lineB,float2(p.x,-p.y),u.raster.y,depth))discard_fragment();
 if(!RangeAlpha(input.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {input.color,depth};
}

)MSL";
inline constexpr const char* NativeBasicNoExitShaderSource81=R"MSL(
// Same snapped points as RangeDiamond. Each transformed cell is either an
// open unit sample diamond (checkerboard parity) or a gap. Strictly inside
// one cell at both ends guarantees no diamond EXIT anywhere along the line.
// Do not admit ties: integer boundary cases keep the original symbolic test.
inline bool BasicLineNoDiamondExit81(int2 a,int2 b){
 const int2 d=b-a;
 const int2 cellPos=int2(a.x+a.y+128,a.x-a.y+128)&255;
 const int2 cellEnd=cellPos+int2(d.x+d.y,d.x-d.y);
 return all(cellPos>int2(0))&&all(cellEnd>int2(0))&&all(cellEnd<int2(256));
}
inline bool BasicNoExitBox81(float2 a,float2 b,float width,thread float2& low,thread float2& high,
 thread bool& snappedEmpty) {
 snappedEmpty=false;
 if(!all(isfinite(a))||!all(isfinite(b))||!isfinite(width)||width<=0.f||
    max(1.f,floor(width+.5f))!=1.f||any(abs(a)>16384.f)||any(abs(b)>16384.f))
  return false;
 const int2 qa=int2(floor(a*256.f+.5f)),qb=int2(floor(b*256.f+.5f)),dq=qb-qa;
 if(all(dq==0)||BasicLineNoDiamondExit81(qa,qb)){snappedEmpty=true;return true;} // original fragment rejects same snapped endpoints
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
vertex RangeVarying BasicNoExitLine81(uint vertexIndex [[vertex_id]],uint instance [[instance_id]],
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
 bool snappedEmpty=false;BasicNoExitBox81(out.lineA.xy,out.lineB.xy,u.raster.y,low,high,snappedEmpty);
 if(snappedEmpty)return out;
 constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,0.5f,1.0f);return out;
}

)MSL";
}
