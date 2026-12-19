#pragma once
inline constexpr const char* SpanSrc=R"MSL(
struct ExactSpanOutput {
 float4 position [[position]];
 float4 color [[flat]];
 float3 lineA [[flat]],lineB [[flat]];
 float z [[flat]];
 uint fallback [[flat]];
};
vertex ExactSpanOutput ExactSpanVertex(uint index [[vertex_id]],uint instance [[instance_id]],
 const device float4* vertices [[buffer(0)]],const device RangeInstance* rows [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant RangeUniform& u [[buffer(3)]],
 texture2d<float> height [[texture(0)]],sampler hs [[sampler(0)]]) {
 const uint segment=index/12,slot=(index/6)%2,corner=index%6;
 ExactSpanOutput out;
 out.position=float4(2,2,2,1);out.color=float4(0);out.lineA=out.lineB=float3(0);out.z=.5f;out.fallback=0;
 const float4 model=u.values1.w>0.5f?float4(0):positions[instance];
 const auto va=OriginalRangeVertex(vertices[segment],rows[instance],model,instance,u,height,hs);
 const auto vb=OriginalRangeVertex(vertices[(segment+1)%u.options.w],rows[instance],model,instance,u,height,hs);
 float4 a=va.position,b=vb.position;
 if(!all(isfinite(a))||!all(isfinite(b))||!ClipRangeLine(a,b))return out;
 const float3 av=a.xyz/a.w,bv=b.xyz/b.w;
 out.lineA=float3(u.viewport.x+(av.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-av.y)*0.5f*u.viewport.w,av.z);
 out.lineB=float3(u.viewport.x+(bv.x+1.0f)*0.5f*u.viewport.z,-u.viewport.y-(1.0f-bv.y)*0.5f*u.viewport.w,bv.z);
 out.color=vb.color;
 const float width=max(1.f,floor(u.raster.y+.5f));
 const float2 A=out.lineA.xy,B=out.lineB.xy;
 float2 low=min(A,B)-(.5f*width+2.f),high=max(A,B)+(.5f*width+2.f);
 bool ok=all(isfinite(A))&&all(isfinite(B))&&all(abs(A)<=16384.f)&&all(abs(B)<=16384.f)&&(width==1.f||width==3.f||width==4.f);
 int2 qa=0,qb=0,d=0;bool xMajor=true;int first=0,last=0,dm=0,di=0;
 if(ok){
  qa=int2(floor(A*256.f+.5f));qb=int2(floor(B*256.f+.5f));d=qb-qa;
  if(all(d==0))return out;
  xMajor=abs(d.x)>=abs(d.y);dm=xMajor?d.x:d.y;di=xMajor?d.y:d.x;
  const int ma=xMajor?qa.x:qa.y,mb=xMajor?qb.x:qb.y;
  const int lowMajor=min(ma,mb);
  first=int(floor(float(lowMajor)*(1.f/256.f)))-int(lowMajor%256==0);
  last=int(floor(float(max(ma,mb))*(1.f/256.f)));
  ok=last-first<2;
 }
 if(!ok){
  if(slot!=0)return out;
  out.fallback=1;
 }else{
  const int major=first+int(slot);
  if(major>last)return out;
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
  if(!hit)return out;
  const int lower=origin+floorDiv(2*n-(int(width)-1)*den-1,2*den);
  const float t=xMajor?(float(major)+.5f-A.x)/(B.x-A.x):(float(major)+.5f-A.y)/(B.y-A.y);
  out.z=out.lineA.z+(out.lineB.z-out.lineA.z)*t;
  if(!(out.z>=0.f&&out.z<=1.f))return out;
  low=xMajor?float2(major,lower):float2(lower,major);
  high=low+(xMajor?float2(1,width):float2(width,1));
 }
 constexpr uint indices[6]={0,1,2,0,2,3};
 constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.f-1.f,1.f+2.f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,.5f,1.f);
 return out;
}
fragment RangeFragment ExactSpanFragment(ExactSpanOutput in [[stage_in]],constant RangeUniform& u [[buffer(3)]]){
 float z=in.z;
 if(in.fallback!=0&&!PiPOneDiamondLineCovered81(in.lineA,in.lineB,float2(in.position.x,-in.position.y),u.raster.y,z))discard_fragment();
 if(!RangeAlpha(in.color.a,u.raster.z,u.renderOptions.y))discard_fragment();
 return {in.color,z};
}
)MSL";
