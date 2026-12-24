/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "NativeWeaponRangeData.h"
#include <cmath>

namespace rendering::weaponRangeInnerStrip {
enum Reject : unsigned {
 Owner=1u, SegmentSource=2u, Attachment=4u, Raster=8u, Coordinates=16u,
};

inline unsigned RejectBits(const NativeWeaponRangeDraw& draw,const NativeWorldDrawState& effective,
 const NativeWeaponRangeUniformBlock& u,const std::array<uint32_t,2>& extent,
 bool mainOwner,bool nativeAttachments,unsigned samples) {
 const auto& p=draw.program;
 unsigned reject=0;
 if(!mainOwner||draw.stage!=NativeWorldDrawStage::World||draw.primitive!=NativeDrawPrimitive::LineLoop||
    !p.defines||p.defines->family!=NativeWeaponRangeFamily::Attack||p.defines->maskPass||
    p.defines->composite||p.inMiniMap!=0.f||p.drawMode!=2.f||p.maskClip!=0.f)
  reject|=Owner;
 if(draw.vertexCount!=128||u.options[3]!=128||p.staticUnits!=0.f||!draw.instanceCount)reject|=SegmentSource;
 if(!nativeAttachments||samples!=1)reject|=Attachment;
 if(!effective.depthTest||effective.depthCompare!=ScreenAlphaCompare::LessEqual||effective.depthWrite||
    effective.stencilTest||effective.cullEnabled||effective.alphaToCoverage||draw.surface.alphaTest.enabled||
    effective.depthClamp||effective.lineStipple||effective.inheritedClipPlane)
  reject|=Raster;
 if(!extent[0]||!extent[1]||extent[0]>16384u||extent[1]>16384u||
    u.viewport!=std::array<float,4>{0,0,float(extent[0]),float(extent[1])}||u.outputViewport!=u.viewport||
    !std::isfinite(u.raster[1])||u.raster[1]<.5f||u.raster[1]>8.f)
  reject|=Coordinates;
 return reject;
}
} // namespace rendering::weaponRangeInnerStrip
