/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "NativeWeaponRangeData.h"
#include <cmath>

namespace rendering::weaponRangeEarlyMask {
enum Reject : unsigned {
	Owner=1u, Attachment=2u, Depth=4u, Stencil=8u, Blend=16u,
	Alpha=32u, Mask=64u, Coordinates=128u,
};

inline constexpr unsigned MinSourceInstances = 30;
inline constexpr bool EnableDraw(bool enabled, unsigned rejected, unsigned sourceInstances)
{
	return enabled && !rejected && sourceInstances >= MinSourceInstances;
}

inline bool ZeroAlphaBlendIsIdentity(const ScreenBlendState& b)
{
	return b.enabled && b.sourceColor==ScreenBlendFactor::SourceAlpha &&
		b.sourceAlpha==ScreenBlendFactor::SourceAlpha &&
		b.destinationColor==ScreenBlendFactor::OneMinusSourceAlpha &&
		b.destinationAlpha==ScreenBlendFactor::OneMinusSourceAlpha &&
		b.colorEquation==ScreenBlendEquation::Add && b.alphaEquation==ScreenBlendEquation::Add;
}

// The original mask read was reached only by covered line fragments. Reading
// it before coverage is permitted only when conversion to int2 remains safe
// everywhere the early predicate could run. Bound the whole attachment, not
// just analytically covered line samples. Keep ample float rounding margin.
inline bool MaskCoordinatesSafe(const NativeWeaponRangeUniformBlock& u,const std::array<uint32_t,2>& target)
{
	for(unsigned i=0;i<2;++i){
		const double outOrigin=u.viewport[i],outSize=u.viewport[i+2];
		const double srcOrigin=u.sourceViewport[i],srcSize=u.sourceViewport[i+2];
		const double imageSize=u.viewGeometry[i],imageOrigin=u.viewGeometry[i+2];
		for(const double v:{outOrigin,outSize,srcOrigin,srcSize,imageSize,imageOrigin})
			if(!std::isfinite(v)||std::abs(v)>32768.0)return false;
		if(!target[i]||target[i]>16384||outSize<1||srcSize<1||imageSize<1||imageSize>16384)return false;
		for(const double p:{0.0,double(target[i])}){
			const double texel=srcOrigin+(p-outOrigin)/outSize*srcSize-imageOrigin;
			if(!std::isfinite(texel)||std::abs(texel)>1048576.0)return false;
		}
	}
	return true;
}

inline unsigned RejectBits(const NativeWeaponRangeDraw& draw,const NativeWorldDrawState& effective,
	const NativeWeaponRangeUniformBlock& u,const std::array<uint32_t,2>& target,
	bool mainWorldOwner,bool linearBGRA8,bool pairedR8Mask,unsigned samples) {
	const auto& p=draw.program;
	unsigned rejected=0;
	if(!mainWorldOwner||draw.stage!=NativeWorldDrawStage::World||draw.primitive!=NativeDrawPrimitive::LineLoop||
		!p.defines||p.defines->family!=NativeWeaponRangeFamily::Attack||p.defines->maskPass||
		p.defines->composite||p.inMiniMap!=0.f||p.drawMode!=1.f||!(p.maskClip>0.5f))rejected|=Owner;
	if(!linearBGRA8||samples!=1)rejected|=Attachment;
	if(effective.depthTest&&effective.depthWrite)rejected|=Depth; // effectstate::Depth contract
	if(effective.stencilTest)rejected|=Stencil;
	if(!ZeroAlphaBlendIsIdentity(draw.surface.blend))rejected|=Blend;
	if(draw.surface.alphaTest.enabled||effective.alphaToCoverage)rejected|=Alpha;
	if(!pairedR8Mask||(p.maskChannelBit!=1.f&&p.maskChannelBit!=2.f&&p.maskChannelBit!=4.f&&p.maskChannelBit!=8.f))rejected|=Mask;
	if(!MaskCoordinatesSafe(u,target))rejected|=Coordinates;
	return rejected;
}
} // namespace rendering::weaponRangeEarlyMask
