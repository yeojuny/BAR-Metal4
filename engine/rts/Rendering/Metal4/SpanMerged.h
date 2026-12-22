#pragma once
inline constexpr const char* SpanMergedSrc=R"MSL(
struct MergedSpanOutput {
 float4 position [[position]];
 float4 color [[flat]],payload0 [[flat]],payload1 [[flat]];
};
struct MergedSpan {int lower;float z;bool hit;};
inline MergedSpan PiPMergedColumn(int2 qa,int2 qb,bool xMajor,int major,int dm,int di,float width,float3 A,float3 B){
 const int ma=xMajor?qa.x:qa.y,mi=xMajor?qa.y:qa.x;
 const int origin=int(floor(float(mi)*(1.f/256.f)));
 const int n=(mi-origin*256)*abs(dm)+(major*256+128-ma)*(dm>0?di:-di),den=abs(dm)*256;
 auto floorDiv=[](int n,int d){return n/d-int(n%d<0);};
 const int center=floorDiv(n,den);
 bool hit=false;
 for(int i=center-int(n==center*den);i<=center;++i){
  const int2 pixel=xMajor?int2(major,origin+i):int2(origin+i,major);
  if(PiPShortDiamond(qa,qb,pixel)){hit=true;break;}
 }
 if(!hit)return {0,.5f,false};
 const int lower=origin+floorDiv(2*n-(int(width)-1)*den-1,2*den);
 const float t=xMajor?(float(major)+.5f-A.x)/(B.x-A.x):(float(major)+.5f-A.y)/(B.y-A.y);
 const float z=A.z+(B.z-A.z)*t;
 return {lower,z,z>=0.f&&z<=1.f};
}
inline MergedSpanOutput PiPMergedGeometry(float3 A,float3 B,float4 color,uint corner,constant RangeUniform& u){
 MergedSpanOutput out;
 out.position=float4(2,2,2,1);out.color=color;out.payload0=out.payload1=float4(0);
 const float width=max(1.f,floor(u.raster.y+.5f));
 float2 low=min(A.xy,B.xy)-(.5f*width+2.f),high=max(A.xy,B.xy)+(.5f*width+2.f);
 bool ok=all(isfinite(A.xy))&&all(isfinite(B.xy))&&all(abs(A.xy)<=16384.f)&&all(abs(B.xy)<=16384.f)&&(width==1.f||width==3.f||width==4.f);
 int2 qa=0,qb=0,d=0;bool xMajor=true;int first=0,last=0,dm=0,di=0;
 if(ok){
  qa=int2(floor(A.xy*256.f+.5f));qb=int2(floor(B.xy*256.f+.5f));d=qb-qa;
  if(all(d==0)||(u.values0.y==1.f&&PiPLineNoDiamondExit(qa,qb)))return out;
  xMajor=abs(d.x)>=abs(d.y);dm=xMajor?d.x:d.y;di=xMajor?d.y:d.x;
  const int ma=xMajor?qa.x:qa.y,mb=xMajor?qb.x:qb.y;
  const int lowMajor=min(ma,mb);
  first=int(floor(float(lowMajor)*(1.f/256.f)))-int(lowMajor%256==0);
  last=int(floor(float(max(ma,mb))*(1.f/256.f)));
  ok=last-first<2;
  if(!ok&&u.values0.y==1.f){
   const float minorBound=width*.5f+.75f;
   const float2 slack=xMajor?float2(.75f,minorBound):float2(minorBound,.75f);
   const float2 lo=float2(min(qa,qb))*(1.f/256.f)-slack,hi=float2(max(qa,qb))*(1.f/256.f)+slack;
   if(all(lo>low+.125f)&&all(hi<high-.125f)){low=lo;high=hi;}
  }
 }
 if(!ok){
  out.payload0=float4(A,0);
  out.payload1=float4(B,1);
 }else{
  const auto a=PiPMergedColumn(qa,qb,xMajor,first,dm,di,width,A,B);
  const auto b=first<last?PiPMergedColumn(qa,qb,xMajor,last,dm,di,width,A,B):MergedSpan{0,.5f,false};
  if(!a.hit&&!b.hit)return out;
  float2 majorMinorLow,majorMinorHigh;
  if(a.hit&&b.hit){
   majorMinorLow=float2(first,min(a.lower,b.lower));
   majorMinorHigh=float2(last+1,max(a.lower,b.lower)+width);
   out.payload0=float4(a.z,b.z,a.lower,b.lower);
   out.payload1=float4(first,width,0,xMajor?2.f:3.f);
  }else{
   const auto col=a.hit?a:b;
   const int major=a.hit?first:last;
   majorMinorLow=float2(major,col.lower);
   majorMinorHigh=majorMinorLow+float2(1,width);
   out.payload0.x=col.z;
  }
  low=xMajor?majorMinorLow:majorMinorLow.yx;
  high=xMajor?majorMinorHigh:majorMinorHigh.yx;
 }
 constexpr uint indices[6]={0,1,2,0,2,3};
 constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.f-1.f,1.f+2.f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,.5f,1.f);
 return out;
}
vertex MergedSpanOutput PiPMergedSpanVertex(uint index [[vertex_id]],uint instance [[instance_id]],
 const device float4* vertices [[buffer(0)]],const device RangeInstance* rows [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant RangeUniform& u [[buffer(3)]],
 texture2d<float> height [[texture(0)]],sampler hs [[sampler(0)]]) {
 const uint segment=index/6,corner=index%6;
 const float4 model=u.values1.w>0.5f?float4(0):positions[instance];
 const auto va=OriginalRangeVertex(vertices[segment],rows[instance],model,instance,u,height,hs);
 const auto vb=OriginalRangeVertex(vertices[(segment+1)%u.options.w],rows[instance],model,instance,u,height,hs);
 float4 a=va.position,b=vb.position;
 if(!all(isfinite(a))||!all(isfinite(b))||!ClipRangeLine(a,b)) {
  MergedSpanOutput out;
  out.position=float4(2,2,2,1);out.color=out.payload0=out.payload1=float4(0);
  return out;
 }
 const float3 av=a.xyz/a.w,bv=b.xyz/b.w;
 const float3 A=float3(u.viewport.x+(av.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-av.y)*0.5f*u.viewport.w,av.z);
 const float3 B=float3(u.viewport.x+(bv.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-bv.y)*0.5f*u.viewport.w,bv.z);
 return PiPMergedGeometry(A,B,vb.color,corner,u);
}
fragment RangeFragment PiPMergedSpanFragment(MergedSpanOutput in [[stage_in]],constant RangeUniform& u [[buffer(3)]]){
 const float mode=in.payload1.w;
 float z=in.payload0.x;
 if(mode==1.f) {
  if(!PiPOneDiamondLineCovered81(in.payload0.xyz,in.payload1.xyz,float2(in.position.x,-in.position.y),u.raster.y,z))discard_fragment();
 } else if(mode>=2.f) {
  const float2 xy=floor(float2(in.position.x,-in.position.y));
  const float2 mm=mode==2.f?xy:xy.yx;
  const bool first=mm.x==in.payload1.x;
  const float lower=first?in.payload0.z:in.payload0.w;
  if(mm.y<lower||mm.y>=lower+in.payload1.y)discard_fragment();
  z=first?in.payload0.x:in.payload0.y;
 }
 if(!RangeAlpha(in.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {in.color,z};
}
)MSL";
