/* Single-sample AA range eligibility; source draw and all submitted bindings remain intact. */
#pragma once
#include "NativeWeaponRangeInnerStrip.h"
namespace rendering::weaponRangeInnerStrip {
inline unsigned RejectAA1024Bits(const NativeWeaponRangeDraw& d,const NativeWorldDrawState& effective,
 const NativeWeaponRangeUniformBlock& u,const std::array<uint32_t,2>& extent,
 bool mainOwner,bool nativeAttachments,unsigned samples) {
 // In all authored original calls the base gate intentionally rejects 1024
 // by SegmentSource. Don't erase any rejection except the additionally
 // witnessed, fully checked 1024-point AA packet below.
 auto reject=RejectBits(d,effective,u,extent,mainOwner,nativeAttachments,samples);
 if(d.vertexCount==1024&&u.options[3]==1024&&d.instanceCount>=8&&d.instanceCount<=48&&
    d.firstVertex==0&&d.firstInstance==0&&d.program.staticUnits==0.f&&
    d.program.cannon==0.f&&u.values0[1]==0.f&&u.values0[2]==0.f&&
    u.values1[2]==2.f&&u.values1[3]==0.f&&u.maskParameters[1]==0.f&&
    std::isfinite(u.raster[1])&&u.raster[1]>=.5f&&std::floor(u.raster[1]+.5f)<=4.f)
  return reject&~unsigned(SegmentSource);
 return reject|SegmentSource;
}
}
