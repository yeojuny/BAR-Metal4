/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "NativeWeaponRangeEarlyMask.h"
namespace rendering::weaponRangeDefenseAAV12 {
// This draw can use the original shared masked-line shader's exact early
// discard only when a zero-alpha fragment has no color or depth/stencil effect.
// The terrain, line widths, mask producer and per-class ownership stay original.
inline bool Admitted(const NativeWeaponRangeDraw& draw,const NativeWorldDrawState& effective,
 const NativeWeaponRangeUniformBlock& u,const std::array<uint32_t,2>& target,
 bool mainOwner,bool nativePlanes,bool pairedOriginalMask,unsigned samples) noexcept {
 const auto& p=draw.program;
 const bool classAA=p.maskChannelBit==2.f&&p.cannon==0.f&&draw.vertexCount==128&&u.options[3]==128;
 const bool classGround=p.maskChannelBit==1.f&&p.cannon==0.f&&draw.vertexCount==128&&u.options[3]==128;
 const bool classCannon=p.maskChannelBit==8.f&&p.cannon==1.f&&draw.vertexCount==1024&&u.options[3]==1024;

 return mainOwner && nativePlanes && pairedOriginalMask && samples==1 &&
  draw.stage==NativeWorldDrawStage::World && draw.primitive==NativeDrawPrimitive::LineLoop &&
  p.defines && p.defines->family==NativeWeaponRangeFamily::Defense &&
  !p.defines->maskPass && !p.defines->composite && p.defines->heightmapSteps==8 && p.defines->mouseMultiplier==5.f &&
  p.drawMode==0.f && p.inMiniMap==0.f && p.staticUnits==1.f &&
  p.maskClip==1.f && (classAA || classGround || classCannon) && draw.instanceCount!=0 &&
  u.raster[1]==5.f && u.values1[3]==1.f &&
  draw.raster.depthTest && draw.raster.depthCompare==ScreenAlphaCompare::LessEqual && !draw.raster.depthWrite &&
  effective.depthTest && effective.depthCompare==ScreenAlphaCompare::LessEqual && !effective.depthWrite &&
  !draw.raster.stencilTest && !effective.stencilTest &&
  !effective.alphaToCoverage && !draw.surface.alphaTest.enabled &&
  weaponRangeEarlyMask::ZeroAlphaBlendIsIdentity(draw.surface.blend) &&
  weaponRangeEarlyMask::MaskCoordinatesSafe(u,target);
}
}
