/* PiP original per-class 1-bit stencil preservation; GNU GPL v2 or later. */
#pragma once
#include "Rendering/Backend/NativeWorldDrawData.h"
namespace rendering::metal4 {
inline bool PiPOriginalOuterStencil81(const NativeWorldDrawState& s,float drawMode,bool aaClass=false) noexcept {
 // Exact forwarded outer Attack: GL_NOTEQUAL(ref=classBit, read=classBit),
 // classBit overrides the provisional glStencilMask(0) in DRAWRINGS.
 // Only a passing, non-discarded fragment writes that exact bit. A stencil or
 // depth failure keeps the previous bit. Restrict the first verified scope to
 // the two actual pinned ground and nano class bits (1,2).
 if(drawMode!=1.f||!s.stencilTest||!s.depthTest||s.depthWrite||
    s.depthCompare!=ScreenAlphaCompare::LessEqual)return false;
 const auto& face=s.frontStencil;
 if(aaClass ? face.reference!=4 : (face.reference!=1&&face.reference!=2))return false;
 const auto bit=static_cast<uint32_t>(face.reference);
 return s.frontStencil==s.backStencil&&face.compare==ScreenAlphaCompare::NotEqual&&
    face.readMask==bit&&face.writeMask==bit&&
    face.fail==NativeWorldStencilOp::Keep&&face.depthFail==NativeWorldStencilOp::Keep&&
    face.pass==NativeWorldStencilOp::Replace;
}
}
