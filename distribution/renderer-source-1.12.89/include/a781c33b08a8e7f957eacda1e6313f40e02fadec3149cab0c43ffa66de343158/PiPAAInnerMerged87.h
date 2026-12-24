/** Isolated AA inner specialization. Long and unsupported geometry use existing exact support. */
#pragma once
inline constexpr const char* PiPAAInnerMergedSrc87=R"MSL(
inline MergedSpanOutput PiPAAInnerMergedGeometry87(float3 A,float3 B,float4 color,uint corner,constant RangeUniform& u){
 MergedSpanOutput out;
 out.position=float4(2,2,2,1);out.color=color;out.payload0=out.payload1=float4(0);
 const float width=max(1.f,floor(u.raster.y+.5f));
 const float extent=width*.5f+2.f;
 float2 low=min(A.xy,B.xy)-extent,high=max(A.xy,B.xy)+extent;
 bool snappedEmpty=false;
 // Always invoke the UNCHANGED PiP AA vertex bounds helper. This preserves the
 // proven no-exit predicate and the tight long-line support box, including
 // the original broad fallback when its input cannot safely be snapped.
 const bool accepted=PiPNoExitRangeBox81(A.xy,B.xy,u.raster.y,low,high,snappedEmpty);
 if(snappedEmpty)return out;
 out.payload0=float4(A,0);out.payload1=float4(B,1);
 if(accepted&&width==1.f){
  const int2 qa=int2(floor(A.xy*256.f+.5f)),qb=int2(floor(B.xy*256.f+.5f)),d=qb-qa;
  const bool xMajor=abs(d.x)>=abs(d.y);
  const int ma=xMajor?qa.x:qa.y,mb=xMajor?qb.x:qb.y;
  const int lowMajor=min(ma,mb),dm=xMajor?d.x:d.y,di=xMajor?d.y:d.x;
  const int first=int(floor(float(lowMajor)*(1.f/256.f)))-int(lowMajor%256==0);
  const int last=int(floor(float(max(ma,mb))*(1.f/256.f)));
  if(last-first<2){
   // At most two major columns, |dm|<512; signed int32 coverage is bounded.
   const auto a=PiPMergedColumn(qa,qb,xMajor,first,dm,di,width,A,B);
   const auto b=first<last?PiPMergedColumn(qa,qb,xMajor,last,dm,di,width,A,B):MergedSpan{0,.5f,false};
   if(!a.hit&&!b.hit)return out;
   float2 lo,hi;
   if(a.hit&&b.hit){
    lo=float2(first,min(a.lower,b.lower));hi=float2(last+1,max(a.lower,b.lower)+width);
    out.payload0=float4(a.z,b.z,a.lower,b.lower);out.payload1=float4(first,width,0,xMajor?2.f:3.f);
   }else{
    const auto c=a.hit?a:b;const int major=a.hit?first:last;
    lo=float2(major,c.lower);hi=lo+float2(1,width);
    out.payload0=float4(c.z,0,0,0);out.payload1=float4(0);
   }
   const float2 simpLo=xMajor?lo:lo.yx,simpHi=xMajor?hi:hi.yx;
   // Intersect with the original support box: unchanged limiting edges and
   // never any additional candidate geometry outside the safe stock box.
   const float2 boundedLo=max(simpLo,low),boundedHi=min(simpHi,high);
   if(all(boundedHi>boundedLo)){
    low=boundedLo;high=boundedHi;
   }else{
    out.payload0=float4(A,0);out.payload1=float4(B,1);
   }
  }
 }
 constexpr uint indices[6]={0,1,2,0,2,3};
 constexpr float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
 const float2 pixel=mix(low,high,corners[indices[corner]]);
 out.position=float4((pixel.x-u.outputViewport.x)/u.outputViewport.z*2.f-1.f,1.f+2.f*(pixel.y+u.outputViewport.y)/u.outputViewport.w,.5f,1.f);
 return out;
}
vertex MergedSpanOutput PiPAAInnerMergedVertex87(uint index [[vertex_id]],uint instance [[instance_id]],
 const device float4* vertices [[buffer(0)]],const device RangeInstance* rows [[buffer(1)]],
 const device float4* positions [[buffer(2)]],constant RangeUniform& u [[buffer(3)]],
 texture2d<float> height [[texture(0)]],sampler hs [[sampler(0)]]) {
 const uint segment=index/6,corner=index%6;
 const float4 model=u.values1.w>0.5f?float4(0):positions[instance];
 const auto va=OriginalRangeVertex(vertices[segment],rows[instance],model,instance,u,height,hs);
 const auto vb=OriginalRangeVertex(vertices[(segment+1)%u.options.w],rows[instance],model,instance,u,height,hs);
 float4 a=va.position,b=vb.position;
 if(!all(isfinite(a))||!all(isfinite(b))||!ClipRangeLine(a,b)) {
  MergedSpanOutput out;out.position=float4(2,2,2,1);out.color=out.payload0=out.payload1=float4(0);return out;
 }
 const float3 av=a.xyz/a.w,bv=b.xyz/b.w;
 const float3 A=float3(u.viewport.x+(av.x+1.f)*.5f*u.viewport.z,-u.viewport.y-(1.f-av.y)*.5f*u.viewport.w,av.z);
 const float3 B=float3(u.viewport.x+(bv.x+1.f)*.5f*u.viewport.z,-u.viewport.y-(1.f-bv.y)*.5f*u.viewport.w,bv.z);
 return PiPAAInnerMergedGeometry87(A,B,vb.color,corner,u);
}
)MSL";
