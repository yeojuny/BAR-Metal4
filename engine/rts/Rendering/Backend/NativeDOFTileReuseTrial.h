/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "NativePostprocessData.h"

namespace rendering {
// Materialization only, after ordinary source and sequence validation. The
// fixed DOFFragmentPass6/7HQ write RGBA for every fragment; no discard, alpha
// coverage, depth/stencil attachment, blending, culling or write mask applies.
// A change to those shaders or the fixed raster path must re-check this proof.
inline bool NativeDOFTileFullWriteReuseTrial(const NativePostprocessOperation& op)
{
 if(op.kind!=NativePostprocessOperationKind::DOF || op.stage!=NativePostprocessStage::Screen ||
    op.sequence || op.screenOutput || op.priorScreen || !op.viewport ||
    op.uniforms.quality!=1 || (op.uniforms.pass!=6 && op.uniforms.pass!=7) ||
    op.outputs.size()!=1 || op.previous.size()!=1 || !op.outputs[0] ||
    !op.outputs[0]->image || op.outputs[0]->sourceImage) return false;
 const auto& image=*op.outputs[0]->image;
 const auto& vp=*op.viewport;
 return image.format==NativePostprocessFormat::RGBA8 && !image.originalScreenTarget &&
  image.width!=0 && image.height!=0 && vp.x==0 && vp.y==0 &&
  vp.width==image.width && vp.height==image.height &&
  op.quad.clip==std::array<float,4>{-1,-1,1,1} && op.quad.uv==std::array<float,4>{0,0,1,1};
}
}
