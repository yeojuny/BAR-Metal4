/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "NativeSampleShadingShaders.h"
#include "NativeMultisampleLineShaders.h"
namespace rendering::metal4 {
// Typed translation of the complete selected Radar/Sonar EXACT_CIRCLES paths
// from game31657 sensor_ranges_los.{vert,frag}.glsl. Original shaders are MIT,
// Copyright (c) 2026 Beherith (mysterme@gmail.com). Source attestation and the
// original LuaShader expansion remain with the private CPU program owner.
inline constexpr const char* NativeSensor31657CircleShaderSource=RECOIL_NATIVE_SAMPLE_SHADING_MSL R"MSL(
#include <metal_stdlib>
using namespace metal;
struct Sensor31657Uniform {
	float4x4 cameraViewProjection,cameraViewInverse,cameraViewProjectionInverse;
	float4 timeInfo,viewGeometry,mapSize,rangeColor,viewport,fragmentToLogical,values,parameters;
	uint4 options,counts;
	float4 distanceFade;
};
struct Sensor31657Instance { float4 radiusParams; uint4 instData; };
struct Sensor31657Value { float4 clip,data; };
inline float Sensor31657Visibility(float3 center,float radius,constant Sensor31657Uniform& u) {
	const float4 c=u.cameraViewProjection*float4(center,1.0f);
	if(c.w<=0.0f)return -1.0f;
	const float2 ndc=c.xy/c.w;
	const float4 x=c+radius*u.cameraViewProjection[0];
	const float r=length(x.xy/x.w-ndc);
	return max(max(-(ndc.x+1.0f)-r,(ndc.x-1.0f)-r),max(-(ndc.y+1.0f)-r,(ndc.y-1.0f)-r));
}
inline Sensor31657Value Sensor31657OriginalVertex(float4 point,Sensor31657Instance instance,float4 drawPos,
	constant Sensor31657Uniform& u,texture2d<float> height,sampler heightSampler) {
	float4 center=float4(drawPos.xyz,1.0f);
	const float2 front=float2(sin(drawPos.w),cos(drawPos.w));
	center.xz+=front*instance.radiusParams.w+float2(-front.y,front.x)*instance.radiusParams.z;
	const float now=u.timeInfo.x+u.timeInfo.w;
	const float grow=instance.radiusParams.y<-1.0f?15.0f-(now+instance.radiusParams.y):now-instance.radiusParams.y;
	const float radius=instance.radiusParams.x*clamp(grow/15.0f,0.0f,1.0f);
	if(u.options.z&&Sensor31657Visibility(center.xyz,radius,u)>0.0f)return {float4(2,0,0,1),float4(0)};
	center.y=max(0.0f,center.y);
	float4 world=center;world.xz+=point.xy*radius;
	// Original heightmapUVatWorldPos, including its corner-to-texel correction.
	float2 w=world.xz;w+=float2(-8.0f)*(w/u.mapSize.xy)+float2(4.0f);
	float2 uv=clamp(w,float2(8.0f),u.mapSize.xy-float2(8.0f))/u.mapSize.xy;
	if(u.options.y)uv.y=1.0f-uv.y;
	const float ground=height.sample(heightSampler,uv,level(0.0f)).r;
	world.y=max(0.0f,ground);
	float4 clip=u.cameraViewProjection*world;
	const float3 toCamera=normalize(u.cameraViewInverse[3].xyz-world.xyz);
	const float4 depth=u.cameraViewProjection*float4(world.xyz+toCamera*16.0f,1.0f);
	clip.z=depth.z/depth.w*clip.w;
	const float2 edge=min(world.xz,u.mapSize.xy-world.xz);
	float inside=1.0f-clamp(min(edge.x,edge.y)*-0.02f,0.0f,1.0f);
	const float camDist=distance(u.cameraViewInverse[3].xyz,world.xyz);
	inside*=1.0f-u.distanceFade.z*smoothstep(u.distanceFade.x,max(u.distanceFade.y,u.distanceFade.x+1.0f),camDist);
	return {clip,float4(0,radius*point.z*5.2345f,ground,inside)};
}
inline bool Sensor31657ClipLine(thread float4& a,thread float4& b,thread float& enter,thread float& leave) {
	enter=0.0f;leave=1.0f;const float4 start=a,delta=b-a;
	const float av[6]={a.x+a.w,a.w-a.x,a.y+a.w,a.w-a.y,a.z,a.w-a.z};
	const float bv[6]={b.x+b.w,b.w-b.x,b.y+b.w,b.w-b.y,b.z,b.w-b.z};
	for(uint i=0;i<6;++i){if(av[i]<0.0f&&bv[i]<0.0f)return false;if(av[i]<0.0f)enter=max(enter,av[i]/(av[i]-bv[i]));if(bv[i]<0.0f)leave=min(leave,av[i]/(av[i]-bv[i]));}
	if(enter>leave)return false;a=start+enter*delta;b=start+leave*delta;return a.w>0.0f&&b.w>0.0f;
}
struct Sensor31657Varying {
	float4 position [[position]];
	float4 dataA [[flat]],dataB [[flat]],lineA [[flat]],lineB [[flat]],lineNDC [[flat]];
};
#ifdef RECOIL_SENSOR31657_TIGHT_QUAD
// Single-sample only. Keep the quantized major slab (endpoint +/-0.5)
// and every possible minor pixel center (within roundedWidth/2).
// The extra eighth of a pixel covers float and subpixel raster rounding.
// All interpolants are flat. Derivative helpers are evaluated in the fragment.
inline bool Sensor31657TightPixel(float2 originalA,float2 originalB,float width,
 float4 viewport,uint samples,float2 low,float2 high,uint corner,thread float2& pixel) {
 if(samples!=1||!all(isfinite(originalA))||!all(isfinite(originalB))||
  !all(isfinite(viewport))||!isfinite(width)||width<=0.f||width>64.f||
  any(abs(originalA)>16384.f)||any(abs(originalB)>16384.f)||
  any(abs(viewport.xy)>16384.f)||any(viewport.zw<1.f)||any(viewport.zw>16384.f))return false;
 // Match SensorLineCovered's rounding and major-axis tie rule exactly.
 const int2 a=int2(floor(originalA*256.f+0.5f)),b=int2(floor(originalB*256.f+0.5f));
 const int2 delta=b-a;const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 if(abs(dm)<256)return false;
 const float ma=float(xMajor?a.x:a.y)*(1.f/256.f),mb=float(xMajor?b.x:b.y)*(1.f/256.f);
 const float mi=float(xMajor?a.y:a.x)*(1.f/256.f),slope=float(di)/float(dm);
 const float count=max(1.f,floor(width+0.5f)),halfBand=count*0.5f+0.125f;
 const float majorLow=min(ma,mb)-0.625f,majorHigh=max(ma,mb)+0.625f;
 const float minorLow=mi+(majorLow-ma)*slope,minorHigh=mi+(majorHigh-ma)*slope;
 const float oldArea=(high.x-low.x)*(high.y-low.y),newArea=(majorHigh-majorLow)*(2.f*halfBand);
 if(!isfinite(slope)||abs(slope)>1.f||!isfinite(minorLow)||!isfinite(minorHigh)||
  !isfinite(oldArea)||!isfinite(newArea)||!(newArea<oldArea))return false;
 constexpr uint indices[6]={0,1,2,0,2,3};
 constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 // Swapping major/minor axes reverses orientation. Reverse Y-major
 // triangle order only, preserving the old AABB front/back stencil contract.
 // Keep IDs 0 and 2 shared by the fixed triangle index buffer.
 constexpr uint indicesYMajor[6]={0,3,2,0,2,1};
 const float2 c=corners[(xMajor?indices:indicesYMajor)[corner]];
 const float major=mix(majorLow,majorHigh,c.x);
 const float minor=mix(minorLow,minorHigh,c.x)+(2.f*c.y-1.f)*halfBand;
 pixel=xMajor?float2(major,minor):float2(minor,major);return true;
}
#endif
#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
struct Sensor31657Invariant { float4 cull; float4 edges; };
// Only the packed, single sample pass. Cover the screen rectangle of the
// segment (including helpers) and a range for the interpolated ground height.
// On any uncertain projection, keep the segment.
inline bool RadarInteriorSegment(Sensor31657Varying l, float2 lo, float2 hi,
                                constant Sensor31657Uniform &u, const device Sensor31657Invariant *stage) {
 if(u.distanceFade.w!=1.f || u.counts.w<32u || u.counts.w>1024u ||
    !(u.parameters.x>0.f && u.parameters.x<=64.f && u.parameters.w==1.f && u.parameters.z>=3.f)
    || !all(u.mapSize.xy>0.f))return false;
 const float2 delta=l.lineB.xy-l.lineA.xy;
 const float sq=dot(delta,delta);
 if(!(sq>=1.f && sq<65536.f) || !all(abs(lo)<16384.f) || !all(abs(hi)<16384.f))return false;
 // Enclose both the diamond exit band and its adjacent derivative lanes.
 const float2 mid=(lo+hi)*0.5f, halfSize=(hi-lo)*0.5f+2.f;
 const float tPad=dot(abs(delta),halfSize)/sq+0.01f;
 const float2 t=float2(0.5f-tPad,0.5f+tPad);
 const float2 iw=mix(float2(l.lineA.w),float2(l.lineB.w),t);
 if(!all(iw>1.e-6f) || !all(iw<0.01f) || max(iw.x,iw.y)>2.f*min(iw.x,iw.y))return false;
 const float2 z=mix(float2(l.dataA.z*l.lineA.w),float2(l.dataB.z*l.lineB.w),t)/iw;
 if(!all(abs(z)<16384.f))return false;
 const float3 eye=u.cameraViewInverse[3].xyz;
 const float2 h=max(float2(0.f),float2(min(z.x,z.y)-1.f,max(z.x,z.y)+1.f))-eye.y;
 if(!all(abs(eye)<65536.f) || !(h.y < -512.f))return false;
 // Ray ratios are linear-fractional in screen x and y. With the same sign
 // of the denominator over this rectangle, extrema occur at its corners.
 float2 low=float2(INFINITY),high=float2(-INFINITY);
 for(uint j=0;j<4;j++){
   const float2 p=mid+float2((j&1u)?halfSize.x:-halfSize.x,(j&2u)?halfSize.y:-halfSize.y);
   const float2 source=float2(p.x*u.fragmentToLogical.x,u.fragmentToLogical.y+p.y*u.fragmentToLogical.z);
   const float2 ndc=(source-u.viewGeometry.zw)/u.viewGeometry.xy*2.f-1.f;
   const float4 rayEnd=u.cameraViewProjectionInverse*float4(ndc,1.f,1.f);
   if(!(rayEnd.w>1.e-7f && rayEnd.w<0.01f))return false;
   const float3 ray=rayEnd.xyz/rayEnd.w-eye;
   if(!(ray.y < -512.f) || !all(abs(ray.xz)<(-ray.y)*2.f))return false;
   const float2 a=eye.xz+ray.xz*(h.x/ray.y),b=eye.xz+ray.xz*(h.y/ray.y);
   low=min(low,min(a,b));high=max(high,max(a,b));
 }
 // The diagonal also bounds dfdx/dfdy within this helper rectangle.
 const float2 span=(high-low)*0.5f+16.f;
 const float2 center=(low+high)*0.5f;
 if(!all(span>0.f) || !all(span<2048.f) || !all(abs(center)<131072.f))return false;
 const float d=length(span);
 const uint nx=uint(sqrt(float(u.counts.w))), ny=u.counts.w/nx;
 const float2 grid=clamp(center/u.mapSize.xy*float2(nx,ny),float2(0.f),float2(nx-1u,ny-1u));
 const uint2 address=uint2(grid);
 const uint k=uint(stage[address.y*nx+address.x].cull.w);
 const float4 edges=stage[k].edges, cull=stage[k].cull;
 return length(abs(center-edges.xy)+span)+max(d,0.5f*edges.w)+2.f < edges.z &&
        length(abs(center-cull.xy)+span)+2.f < cull.z;
}
#endif
vertex Sensor31657Varying OriginalSensor31657CircleVertex(uint vertexIndex [[vertex_id]],uint instanceIndex [[instance_id]],
	const device float4* vertices [[buffer(0)]],const device Sensor31657Instance* instances [[buffer(1)]],
	const device float4* positions [[buffer(2)]],constant Sensor31657Uniform& u [[buffer(3)]],
	#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
 const device Sensor31657Invariant* stage [[buffer(6)]],
#endif
 texture2d<float> height [[texture(0)]],sampler heightSampler [[sampler(0)]]) {
	const uint segment=vertexIndex/6,corner=vertexIndex%6;
	const auto instance=instances[u.counts.z+instanceIndex];const auto pos=positions[instanceIndex];
	const auto va=Sensor31657OriginalVertex(vertices[u.counts.y+segment],instance,pos,u,height,heightSampler);
	const auto vb=Sensor31657OriginalVertex(vertices[u.counts.y+(segment+1)%u.counts.x],instance,pos,u,height,heightSampler);
	float4 a=va.clip,b=vb.clip;
	if(u.options.x){a.z=(a.z+a.w)*0.5f;b.z=(b.z+b.w)*0.5f;}
	Sensor31657Varying out;out.position=float4(2,2,2,1);out.dataA=out.dataB=out.lineA=out.lineB=out.lineNDC=float4(0);
	float enter,leave;if(!all(isfinite(a))||!all(isfinite(b))||!Sensor31657ClipLine(a,b,enter,leave))return out;
	out.dataA=mix(va.data,vb.data,enter);out.dataB=mix(va.data,vb.data,leave);
	const float3 av=a.xyz/a.w,bv=b.xyz/b.w;out.lineNDC=float4(av.xy,bv.xy);
	out.lineA=float4(u.viewport.x+(av.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-av.y)*0.5f*u.viewport.w,av.z,1.0f/a.w);
	out.lineB=float4(u.viewport.x+(bv.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-bv.y)*0.5f*u.viewport.w,bv.z,1.0f/b.w);
	const float extent=max(1.0f,floor(u.parameters.x+0.5f))*0.5f+2.0f;
	const float2 low=min(out.lineA.xy,out.lineB.xy)-extent,high=max(out.lineA.xy,out.lineB.xy)+extent;
	constexpr uint indices[6]={0,1,2,0,2,3};constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
	#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
 if(RadarInteriorSegment(out,low,high,u,stage))return out;
#endif
 float2 pixel=mix(low,high,corners[indices[corner]]);
#ifdef RECOIL_SENSOR31657_TIGHT_QUAD
	Sensor31657TightPixel(out.lineA.xy,out.lineB.xy,u.parameters.x,u.viewport,uint(u.parameters.w),low,high,corner,pixel);
#endif
	out.position=float4((pixel.x-u.viewport.x)/u.viewport.z*2.0f-1.0f,1.0f+2.0f*(pixel.y+u.viewport.y)/u.viewport.w,0.5f,1.0f);return out;
}
// Existing original GL wide-line/diamond-exit raster functions follow here.
struct SensorFraction {long n,d,e1,e2;};
inline int FractionCompare(SensorFraction a,SensorFraction b) {
 const long x=a.n*b.d-b.n*a.d;if(x)return x<0?-1:1;
 const long y=a.e1*b.d-b.e1*a.d;if(y)return y<0?-1:1;
 const long z=a.e2*b.d-b.e2*a.d;return z==0?0:z<0?-1:1;
}
inline SensorFraction Fraction(long n,long d,long e1,long e2) {if(d<0)return {-n,-d,-e1,-e2};return {n,d,e1,e2};}
inline bool SensorDiamond(int2 a,int2 b,int2 pixel) {
 const long2 start=long2(long(a.x)+a.y,long(a.x)-a.y),delta=long2(long(b.x)+b.y,long(b.x)-b.y)-start;
 const long2 center=long2(long(pixel.x)+pixel.y+1,long(pixel.x)-pixel.y)*256;
 const SensorFraction zero={0,1,0,0},one={1,1,0,0};SensorFraction enter=zero,leave=one;
 for(uint axis=0;axis<2;++axis){const long low=center[axis]-128,high=center[axis]+128;
  if(delta[axis]==0){if(start[axis]<=low||start[axis]>high)return false;continue;}
  SensorFraction lo=Fraction(low-start[axis],delta[axis],1,axis==0?1:-1),hi=Fraction(high-start[axis],delta[axis],1,axis==0?1:-1);
  if(FractionCompare(lo,hi)>0){auto swap=lo;lo=hi;hi=swap;}
  if(FractionCompare(lo,enter)>0)enter=lo;if(FractionCompare(hi,leave)<0)leave=hi;
 }
 return FractionCompare(leave,enter)>0&&FractionCompare(leave,zero)>=0&&FractionCompare(enter,one)<=0&&FractionCompare(leave,one)<0;
}
inline long FloorDivide(long n,long d) {return n>=0?n/d:-((-n+d-1)/d);}
inline bool SensorLineCovered(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 const int2 a=int2(floor(originalA.xy*256.0f+0.5f)),b=int2(floor(originalB.xy*256.0f+0.5f));
 const int2 delta=b-a;if(all(delta==0))return false;const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int2 pixel=int2(floor(fragmentPosition));const int major=xMajor?pixel.x:pixel.y;
 const long ma=xMajor?a.x:a.y,mi=xMajor?a.y:a.x,dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 long numerator=mi*dm+(long(major)*256+128-ma)*di,denominator=dm*256;
 if(denominator<0){denominator=-denominator;numerator=-numerator;}
 const int center=int(FloorDivide(numerator,denominator));bool covered=false;
 for(int minor=center-1;minor<=center+1;++minor)if(SensorDiamond(a,b,xMajor?int2(major,minor):int2(minor,major))){covered=true;break;}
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
#ifdef RECOIL_SENSOR31657_EXACT_INTERIOR
inline bool Sensor31657LineCoveredExactInterior(float3 originalA,float3 originalB,float2 fragmentPosition,float width,thread float& depth) {
 // Called by the single-sample fragment. Preserve the original outside the proved integer bounds.
 if(!all(isfinite(originalA))||!all(isfinite(originalB))||
  !all(isfinite(fragmentPosition))||!isfinite(width)||width<=0.f||width>64.f||
  any(abs(originalA.xy)>16384.f)||any(abs(originalB.xy)>16384.f)||
  any(abs(fragmentPosition)>32768.f))
  return SensorLineCovered(originalA,originalB,fragmentPosition,width,depth);
 const int2 a=int2(floor(originalA.xy*256.0f+0.5f)),b=int2(floor(originalB.xy*256.0f+0.5f));
 const int2 delta=b-a;if(all(delta==0))return false;const bool xMajor=abs(delta.x)>=abs(delta.y);
 const int2 pixel=int2(floor(fragmentPosition));const int major=xMajor?pixel.x:pixel.y;
 const long ma=xMajor?a.x:a.y,mi=xMajor?a.y:a.x,dm=xMajor?delta.x:delta.y,di=xMajor?delta.y:delta.x;
 const long crossing=long(major)*256+128;
 long numerator=mi*dm+(crossing-ma)*di,denominator=dm*256;
 if(denominator<0){denominator=-denominator;numerator=-numerator;}
#ifdef RECOIL_SENSOR31657_CORRECTED_DIVISION
 // The entry guard bounds the operands, and sign normalization gives d > 0.
 // Recover exact floor division and its remainder for integer and half-pixel ties.
 long quotient = long(floor(float(numerator) / float(denominator)));
 long remainder = numerator - quotient * denominator;
 while (remainder < 0) {
     --quotient;
     remainder += denominator;
 }
 while (remainder >= denominator) {
     ++quotient;
     remainder -= denominator;
 }
#else
 long quotient=numerator/denominator;
 long remainder=numerator-quotient*denominator;
 if(remainder<0){--quotient;remainder+=denominator;}
#endif
 const int center=int(quotient);
 const int count=max(1,int(floor(width+0.5f)));
 // The same rational crossing gives both the unit diamond and the wide-line
 // band. Keep the original negative epsilon on exact integer and half ties.
 const int bias=(count&1)?-int(remainder==0):int(2*remainder>denominator);
 const int lower=center-count/2+bias;
 const int actual=xMajor?pixel.y:pixel.x;if(actual<lower||actual>=lower+count)return false;
 const long mb=ma+dm,first=dm>0?ma:mb,last=dm>0?mb:ma;
 // A nonintegral minor crossing at the major pixel center lies strictly
 // inside the diamond at floor(crossingMinor). Endpoints more than half a
 // pixel away on the major axis guarantee entry and exit before the end.
 // Keep the exact predicate for endpoints, tangencies and subpixel segments.
 bool covered=remainder!=0&&crossing>first+128&&crossing<last-128;
 if(!covered){
  for(int minor=center-1;minor<=center+1;++minor)
   if(SensorDiamond(a,b,xMajor?int2(major,minor):int2(minor,major))){covered=true;break;}
 }
 if(!covered)return false;
 const float2 d=originalB.xy-originalA.xy;
 const float t=xMajor?(fragmentPosition.x-originalA.x)/d.x:(fragmentPosition.y-originalA.y)/d.y;
 depth=originalA.z+(originalB.z-originalA.z)*t;return depth>=0.0f&&depth<=1.0f;
}
#endif
inline bool SensorAlpha(float a,float reference,uint packed) {
 if(!(packed&256))return true;
 switch(packed&255){case 0:return false;case 1:return a<reference;case 2:return a==reference;case 3:return a<=reference;case 4:return a>reference;case 5:return a!=reference;case 6:return a>=reference;default:return true;}
}
#ifdef RECOIL_SENSOR31657_HEIGHT_SKIP
struct Sensor31657Footprint {float2 position;float pixelSize;};
inline Sensor31657Footprint Sensor31657MakeFootprint(float2 sourceFragment,float ground,constant Sensor31657Uniform& u) {
#else
inline float Sensor31657Outside(float2 sourceFragment,float ground,constant Sensor31657Uniform& u,
	const device Sensor31657Instance* circles,const device float4* positions) {
#endif
	const float2 ndc=(sourceFragment-u.viewGeometry.zw)/u.viewGeometry.xy*2.0f-1.0f;
	const float4 rayEnd=u.cameraViewProjectionInverse*float4(ndc,1,1);
	const float3 cam=u.cameraViewInverse[3].xyz,ray=rayEnd.xyz/rayEnd.w-cam;
	const float2 pos=(cam+ray*((max(0.0f,ground)-cam.y)/ray.y)).xz;
	const float pixelSize=max(length(dfdx(pos)),length(dfdy(pos)));
#ifdef RECOIL_SENSOR31657_HEIGHT_SKIP
	return {pos,pixelSize};
}
inline float Sensor31657OutsideFromFootprint(Sensor31657Footprint footprint,constant Sensor31657Uniform& u,
	const device Sensor31657Instance* circles,const device float4* positions) {
	const float2 pos=footprint.position;const float pixelSize=footprint.pixelSize;
#endif
	const float now=u.timeInfo.x+u.timeInfo.w,segment=6.2831853f/u.parameters.z;float nearest=1.0f;
	for(uint i=0;i<u.counts.w;++i){
		const auto radius=circles[i].radiusParams;const auto drawPos=positions[i];
		const float reach=radius.x+length(radius.zw)+pixelSize+8.0f;const float2 toUnit=pos-drawPos.xz;
		if(dot(toUnit,toUnit)>reach*reach)continue;
		const float2 front=float2(sin(drawPos.w),cos(drawPos.w));
		const float2 center=drawPos.xz+front*radius.w+float2(-front.y,front.x)*radius.z;
		const float grow=radius.y<-1.0f?15.0f-(now+radius.y):now-radius.y;
		const float r=radius.x*clamp(grow/15.0f,0.0f,1.0f);const float2 toPos=pos-center;
		const float angle=atan2(toPos.x,toPos.y);const float local=angle-segment*floor(angle/segment)-0.5f*segment;
		const float edgeRadius=(r+256.0f/(r+32.0f))*cos(0.5f*segment)/cos(local);
		const float edgeWidth=max(pixelSize,0.64f*(r+16.0f)/(r+32.0f));
		nearest=min(nearest,(length(toPos)-edgeRadius)/edgeWidth);
#ifdef RECOIL_SENSOR31657_SATURATE
        // A lower minimum cannot change a saturated smoothstep result.
        if(nearest<=-0.5f)return 0.0f;
#endif
	}
	return smoothstep(-0.5f,0.5f,nearest);
}
#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
;
// Same submission, same scalar data and association as the original fragment.
// Not the vertex expression: its vector center uses (draw + (front + side)).
kernel void Sensor31657InvariantProducer(
  constant Sensor31657Uniform& u [[buffer(3)]],
  const device Sensor31657Instance* circles [[buffer(4)]],
  const device float4* positions [[buffer(5)]],
  device Sensor31657Invariant* stage [[buffer(6)]],
  uint i [[thread_position_in_grid]]) {
 if(i>=u.counts.w)return;
 const auto radius=circles[i].radiusParams;
 const auto drawPos=positions[i];
 const float now=u.timeInfo.x+u.timeInfo.w,segment=6.2831853f/u.parameters.z;
 const float2 front=float2(sin(drawPos.w),cos(drawPos.w));
 const float2 center=drawPos.xz+front*radius.w+float2(-front.y,front.x)*radius.z;
 const float grow=radius.y<-1.0f?15.0f-(now+radius.y):now-radius.y;
 const float r=radius.x*clamp(grow/15.0f,0.0f,1.0f);
 // Reserve the existing unused scalar for a spatial hint. Each invocation
 // computes its own cell using only the immutable input buffers.
 float hint = 0.f;
 if (u.counts.w>=32u && u.counts.w<=1024u && u.parameters.w==1.f) {
   const uint nx=uint(sqrt(float(u.counts.w))), ny=u.counts.w/nx;
   const float2 centerOfCell=(float2(i%nx,i/nx)+0.5f)*u.mapSize.xy/float2(nx,ny);
   float best=-INFINITY;
   for(uint j=0;j<u.counts.w;++j) {
     const float4 rr=circles[j].radiusParams;
     const float age=rr.y<-1.f?15.f-(now+rr.y):now-rr.y;
     const float score=rr.x*clamp(age/15.f,0.f,1.f)-length(positions[j].xz-centerOfCell);
     if(score>best){best=score;hint=float(j);}
   }
 }
 stage[i]={float4(drawPos.xz,radius.x+length(radius.zw),hint),
  float4(center,(r+256.0f/(r+32.0f))*cos(0.5f*segment),
       0.64f*(r+16.0f)/(r+32.0f))};
}
inline float Sensor31657OutsideFromPackedFootprint(Sensor31657Footprint footprint,constant Sensor31657Uniform& u,
  const device Sensor31657Invariant* stage) {
 const float2 pos=footprint.position;const float pixelSize=footprint.pixelSize;
 const float segment=6.2831853f/u.parameters.z;float nearest=1.0f;
 // Test the most promising inner disk, then scan in original order on miss.
 if (u.parameters.w==1.f && u.parameters.z>=3.f && u.counts.w>=32u && u.counts.w<=1024u
     && all(u.mapSize.xy>0.f)) {
   const uint nx=uint(sqrt(float(u.counts.w))), ny=u.counts.w/nx;
   const uint2 cell=uint2(clamp(pos/u.mapSize.xy*float2(nx,ny),float2(0.f),float2(nx-1u,ny-1u)));
   const uint k=uint(stage[cell.y*nx+cell.x].cull.w);
   const float4 edges=stage[k].edges;
   const float2 v=pos-edges.xy;
   const float bound=edges.z-0.5f*max(pixelSize,edges.w)-max(0.125f,edges.z*0.0001f);
   if(bound>0.f && dot(v,v)<bound*bound){
     const float4 cull=stage[k].cull;
     const float reach=cull.z+pixelSize+8.f;
     const float2 dv=pos-cull.xy;
     if(dot(dv,dv)<=reach*reach)return 0.f;
   }
 }
 for(uint i=0;i<u.counts.w;++i){
   const float4 cull=stage[i].cull;
   const float reach=cull.z+pixelSize+8.0f;
   const float2 toUnit=pos-cull.xy;
   if(dot(toUnit,toUnit)>reach*reach)continue;
   const float4 edges=stage[i].edges;
   const float2 toPos=pos-edges.xy;
   const float angle=atan2(toPos.x,toPos.y);
   const float local=angle-segment*floor(angle/segment)-0.5f*segment;
   const float edgeRadius=edges.z/cos(local);
   const float edgeWidth=max(pixelSize,edges.w);
   nearest=min(nearest,(length(toPos)-edgeRadius)/edgeWidth);
#ifdef RECOIL_SENSOR31657_SATURATE
   if(nearest<=-0.5f)return 0.0f;
#endif
 }
 return smoothstep(-0.5f,0.5f,nearest);
}
#endif
struct Sensor31657Fragment {float4 color [[color(0)]];float depth [[depth(any)]];};
fragment Sensor31657Fragment OriginalSensor31657CircleFragment(Sensor31657Varying in [[stage_in]],
	constant Sensor31657Uniform& u [[buffer(3)]],const device Sensor31657Instance* circles [[buffer(4)]],const device float4* positions [[buffer(5)]]
#if defined(RECOIL_SENSOR31657_INVARIANTS) && defined(RECOIL_SENSOR31657_HEIGHT_SKIP)
	,const device Sensor31657Invariant* stage [[buffer(6)]]
#endif
	RECOIL_SAMPLE_ID_ARGUMENT RECOIL_SAMPLE_POSITION_ARGUMENT) {
	RECOIL_SAMPLE_FIX_POSITION(in.position,get_sample_position(recoilOriginalSampleID));
	const float2 p=in.position.xy;float coverageDepth;
	const bool viewportCovered=p.x>=u.viewport.x&&p.x<u.viewport.x+u.viewport.z&&p.y>=u.viewport.y&&p.y<u.viewport.y+u.viewport.w;
	const float2 glPixel=float2(p.x,-p.y);
#ifdef RECOIL_SENSOR31657_EXACT_INTERIOR
	const bool lineCovered=Sensor31657LineCoveredExactInterior(in.lineA.xyz,in.lineB.xyz,glPixel,u.parameters.x,coverageDepth);
#else
	const bool lineCovered=SensorLineCovered(in.lineA.xyz,in.lineB.xyz,glPixel,u.parameters.x,coverageDepth);
#endif
	const float2 delta=in.lineB.xy-in.lineA.xy;const float t=dot(glPixel-in.lineA.xy,delta)/dot(delta,delta);
	const float reciprocalW=mix(in.lineA.w,in.lineB.w,t);
	const float4 data=mix(in.dataA*in.lineA.w,in.dataB*in.lineB.w,t)/reciprocalW;
	const float2 sourceFragment=float2(p.x*u.fragmentToLogical.x,u.fragmentToLogical.y-p.y*u.fragmentToLogical.z);
#ifdef RECOIL_SENSOR31657_HEIGHT_SKIP
	// All quad derivatives (including helper lanes) precede the optional skip.
	const auto footprint=Sensor31657MakeFootprint(sourceFragment,data.z,u);
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
	const bool heightMasked=(u.options.w&512u)&&data.z>u.values.w;
	#if defined(RECOIL_SENSOR31657_INVARIANTS)
	const bool validFootprint=all(isfinite(footprint.position))&&isfinite(footprint.pixelSize);
	const float outside=heightMasked?0.0f:validFootprint?
		Sensor31657OutsideFromPackedFootprint(footprint,u,stage):
		Sensor31657OutsideFromFootprint(footprint,u,circles,positions);
#else
	const float outside=heightMasked?0.0f:Sensor31657OutsideFromFootprint(footprint,u,circles,positions);
#endif
#else
	const float outside=Sensor31657Outside(sourceFragment,data.z,u,circles,positions);
#endif
	float4 color=float4(u.rangeColor.rgb,u.rangeColor.a*outside);color.a*=data.w;
	if((u.options.w&512u)&&data.z>u.values.w)color.a=0.0f;
#ifndef RECOIL_SENSOR31657_HEIGHT_SKIP
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
#endif
	const float stipple=max(3.0f*sin(phase),0.0f);
	color.a*=mix(stipple,0.9549297f,smoothstep(1.5f,3.0f,phasePerPixel));
	const float2 centre=(mix(in.lineNDC.xy,in.lineNDC.zw,t)*0.5f+0.5f)*u.values.xy;
	const float maxOffset=max(3.14159265f/phasePerPixel,2.0f);
	color.a*=clamp(maxOffset+0.5f-distance(sourceFragment,centre),0.0f,1.0f);
	// Original derivatives run before its final alpha discard. Keep emulated
	// line-coverage helper lanes alive through those same expressions.
	if(!viewportCovered||!lineCovered||color.a<=0.0f||!SensorAlpha(color.a,u.parameters.y,u.options.w))discard_fragment();
	return {color,mix(in.lineA.z,in.lineB.z,t)};
}
)MSL"
RECOIL_NATIVE_MULTISAMPLE_LINE_MSL
RECOIL_NATIVE_SAMPLE_SHADING_MSL R"MSL(
// Actual per-sample rectangle coverage; original one-sample entry points above are unchanged.
fragment Sensor31657Fragment OriginalSensor31657CircleFragmentMSAA(Sensor31657Varying in [[stage_in]],
	constant Sensor31657Uniform& u [[buffer(3)]],const device Sensor31657Instance* circles [[buffer(4)]],const device float4* positions [[buffer(5)]],
	uint nativeSampleID [[sample_id]]) {
	const float2 nativeSamplePosition=get_sample_position(nativeSampleID);
	RECOIL_SAMPLE_FIX_POSITION(in.position,nativeSamplePosition);
	const float2 p=OriginalMultisampleFragmentPosition(in.position,nativeSamplePosition);float coverageDepth;
	const bool viewportCovered=p.x>=u.viewport.x&&p.x<u.viewport.x+u.viewport.z&&p.y>=u.viewport.y&&p.y<u.viewport.y+u.viewport.w;
	const float2 glPixel=float2(p.x,-p.y);
	const bool lineCovered=OriginalMultisampleLineCovered(in.lineA.xyz,in.lineB.xyz,glPixel,u.parameters.x,coverageDepth);
	const float2 delta=in.lineB.xy-in.lineA.xy;const float t=dot(glPixel-in.lineA.xy,delta)/dot(delta,delta);
	const float reciprocalW=mix(in.lineA.w,in.lineB.w,t);
	const float4 data=mix(in.dataA*in.lineA.w,in.dataB*in.lineB.w,t)/reciprocalW;
	const float2 sourceFragment=float2(p.x*u.fragmentToLogical.x,u.fragmentToLogical.y-p.y*u.fragmentToLogical.z);
#ifdef RECOIL_SENSOR31657_HEIGHT_SKIP
	// All quad derivatives (including helper lanes) precede the optional skip.
	const auto footprint=Sensor31657MakeFootprint(sourceFragment,data.z,u);
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
	const bool heightMasked=(u.options.w&512u)&&data.z>u.values.w;
	const float outside=heightMasked?0.0f:Sensor31657OutsideFromFootprint(footprint,u,circles,positions);
#else
	const float outside=Sensor31657Outside(sourceFragment,data.z,u,circles,positions);
#endif
	float4 color=float4(u.rangeColor.rgb,u.rangeColor.a*outside);color.a*=data.w;
	if((u.options.w&512u)&&data.z>u.values.w)color.a=0.0f;
#ifndef RECOIL_SENSOR31657_HEIGHT_SKIP
	const float phase=data.y*u.values.z+u.timeInfo.x*-0.2f;
	const float phasePerPixel=length(float2(dfdx(phase),dfdy(phase)));
#endif
	const float stipple=max(3.0f*sin(phase),0.0f);
	color.a*=mix(stipple,0.9549297f,smoothstep(1.5f,3.0f,phasePerPixel));
	const float2 centre=(mix(in.lineNDC.xy,in.lineNDC.zw,t)*0.5f+0.5f)*u.values.xy;
	const float maxOffset=max(3.14159265f/phasePerPixel,2.0f);
	color.a*=clamp(maxOffset+0.5f-distance(sourceFragment,centre),0.0f,1.0f);
	// Original derivatives run before its final alpha discard. Keep emulated
	// line-coverage helper lanes alive through those same expressions.
	if(!viewportCovered||!lineCovered||color.a<=0.0f||!SensorAlpha(color.a,u.parameters.y,u.options.w))discard_fragment();
	return {color,mix(in.lineA.z,in.lineB.z,t)};
}
)MSL";
}
