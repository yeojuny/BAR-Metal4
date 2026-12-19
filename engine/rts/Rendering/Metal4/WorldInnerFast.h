#pragma once
inline constexpr const char* WorldInnerFastSrc=R"MSL(
// PiP-only bounded specialization. The original V6 path remains the fallback.
// Work in a fragment-local fixed grid so exact strip bounds fit int32.
inline bool WorldInnerFastCovered(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 if(!all(isfinite(originalA.xy))||!all(isfinite(originalB.xy))||!all(isfinite(fragmentPosition))||
    any(abs(originalA.xy)>16384.f)||any(abs(originalB.xy)>16384.f)||
    any(abs(fragmentPosition)>32768.f)||!isfinite(width))
  return RangeLineCoveredAA0(originalA,originalB,fragmentPosition,width,depth);
 const float rounded=max(1.f,floor(width+.5f));
 if(rounded<1.f||rounded>4.f)
  return RangeLineCoveredAA0(originalA,originalB,fragmentPosition,width,depth);
 const int count=int(rounded);
 const int2 a=int2(floor(originalA.xy*256.f+.5f)),b=int2(floor(originalB.xy*256.f+.5f));
 const int2 delta=b-a;if(all(delta==0))return false;
 const int2 pixel=int2(floor(fragmentPosition));const int2 q=a-pixel*256;
 const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int majorOffset=xMajor?q.x:q.y,minorOffset=xMajor?q.y:q.x;
 const int dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 if(any(abs(delta)>16383)||abs(128-majorOffset)>16383||abs(minorOffset)>16383)
  return RangeLineCoveredAA0(originalA,originalB,fragmentPosition,width,depth);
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
 const int relativeCross=128-majorOffset;
 bool covered=N!=center*D&&relativeCross>min(0,dm)+128&&relativeCross<max(0,dm)-128;
 for(int off=center-int(N==center*D);!covered&&off<=center;++off){
  const int2 candidate=xMajor?int2(pixel.x,minor+off):int2(minor+off,pixel.y);
  if(PiPShortDiamond(a,b,candidate)){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.f&&depth<=1.f;
}
fragment RangeFragment WorldInnerFastFragment(RangeVarying input [[stage_in]],constant RangeUniform& u [[buffer(3)]]) {
 const float2 p=input.position.xy;float depth=input.position.z;
 if(!WorldInnerFastCovered(input.lineA,input.lineB,float2(p.x,-p.y),u.raster.y,depth))discard_fragment();
 if(!RangeAlpha(input.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {input.color,depth};
}

)MSL";
