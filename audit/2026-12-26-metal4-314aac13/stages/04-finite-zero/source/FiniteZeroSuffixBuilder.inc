// Guarded one-time CPU library edit. Any marker failure leaves the completed R+Major source untouched.
static bool ApplyDisplayFiniteZeroSuffix89(std::string& live) {
 constexpr std::string_view entry=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragment()FZ89", next=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragmentMSAA()FZ89", parent=R"FZ89( // Strict major-axis separation after the existing finite and quantization guards. Touching slabs keep stock.
 const int loMajor89=major*256;
 const int maMajor89=xMajor?a.x:a.y,mbMajor89=xMajor?b.x:b.y;
 if(max(maMajor89,mbMajor89)<loMajor89||min(maMajor89,mbMajor89)>loMajor89+256)return false;
)FZ89", original=R"FZ89(fragment Sensor31657Fragment OriginalSensor31657CircleFragment(Sensor31657Varying in [[stage_in]],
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
	if(!viewportCovered||!lineCovered){discard_fragment();return {float4(0.0f),0.0f};}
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
})FZ89", insertAfter=R"FZ89(	if((u.options.w&512u)&&data.z>u.values.w)color.a=0.0f;
)FZ89", add=R"FZ89(#if defined(RECOIL_SENSOR31657_HEIGHT_SKIP) && defined(RECOIL_SENSOR31657_INVARIANTS)
 // Qualified packed single-sample original zero. All ordered scan work and derivative expressions are already complete.
 if(u.parameters.w==1.0f&&(u.options.w&512u)==0u&&validFootprint&&outside==0.0f&&color.a==0.0f&&
    isfinite(t)&&isfinite(reciprocalW)&&reciprocalW!=0.0f&&abs(phase)<=0x1p20f&&
    phasePerPixel>=0x1p-60f&&phasePerPixel<=0x1p60f&&all(abs(sourceFragment)<=float2(0x1p60f))){
  const float2 finiteZeroCentre89=(mix(in.lineNDC.xy,in.lineNDC.zw,t)*0.5f+0.5f)*u.values.xy;
  if(all(abs(finiteZeroCentre89)<=float2(0x1p60f))){
   discard_fragment();return {float4(0.0f),0.0f}; // certified finite-suffix zero
  }
 }
#endif
)FZ89";
 const std::string_view v(live);const auto a=v.find(entry),b=v.find(next),g=v.find(parent);
 if(a==v.npos||b==v.npos||g==v.npos||g+parent.size()>a||a>=b||
    v.find(entry,a+entry.size())!=v.npos||v.find(next,b+next.size())!=v.npos||v.find(parent,g+parent.size())!=v.npos||
    v.substr(a,original.size())!=original||original.size()>b-a||v.find(add)!=v.npos)return false;
 const auto h=original.find(insertAfter);if(h==v.npos||original.find(insertAfter,h+insertAfter.size())!=v.npos)return false;
 try{std::string tmp=live;tmp.insert(a+h+insertAfter.size(),add.data(),add.size());live.swap(tmp);}
 catch(const std::bad_alloc&){return false;}
 catch(const std::length_error&){return false;}
 return true;
}
