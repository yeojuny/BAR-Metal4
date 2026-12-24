/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "Rendering/Backend/NativeWorldDrawPlan167.h"
#include "Metal4RuntimeNative.h"
#include "Metal4ScreenNative.h"
#include "Metal4SourceImage.h"
#include "Rendering/Backend/NativeWorldDrawData.h"
#include "Rendering/Backend/WorldFrameData.h"
#include <memory>
namespace rendering { class NativeClippedFillPrecompute; }
namespace rendering::metal4 {
class WorldOverlayGPU;
class PreparedWorldOverlayFrame {
public:
	PreparedWorldOverlayFrame();~PreparedWorldOverlayFrame();
	std::size_t DrawCount() const;
	std::uint64_t SequenceAt(std::size_t index) const;
	NativeWorldDrawStage StageAt(std::size_t index) const;
	// Pure proof for this exact prepared ordinal and original source sequence.
	bool CanFollowSSAO218(std::size_t index,std::uint64_t sequence,MTL4RenderPassDescriptor* __unsafe_unretained scene) const;
	// Caller merges this ordinal with original Nano/effect draws in the same
	// stage and actual shared depth/stencil render pass. No separate present.
	void EncodeDraw(std::size_t index,id<MTL4RenderCommandEncoder> encoder) const;
#if defined(RECOIL_METAL4_LIVE_SCENE)
	std::array<std::uint64_t,3> EMPAdjacentProof87(std::size_t index) const;
	void EncodeEMPAdjacent87(std::size_t index,id<MTL4RenderCommandEncoder> encoder,bool proof) const;
#endif
 void EncodeDependencies(id<MTL4CommandBuffer>)const;
 // Lines only: independent of sampled-image producers and original draw order.
 void EncodeLineDependencies(id<MTL4CommandBuffer>)const;
 void CompleteLineDependencies()const;
 void DidComplete()const;
private:
	struct Impl;std::unique_ptr<Impl> impl;friend class WorldOverlayGPU;
};
class WorldOverlayGPU {
public:
	WorldOverlayGPU();~WorldOverlayGPU();
	std::unique_ptr<PreparedWorldOverlayFrame> Prepare(RuntimeLease& lease,const NativeWorldDrawSelection167& frame,
		ScreenGPU& images,const PreparedScreenFrame* targetProducers,const WorldCamera& camera,
		std::uint32_t width,std::uint32_t height,std::uint32_t logicalWidth,std::uint32_t logicalHeight,
		MTLPixelFormat colorFormat,MTLPixelFormat depthFormat,MTLPixelFormat stencilFormat,
		bool shaderValidation,double& shaderMilliseconds,bool mapMRTBroadcast=false,unsigned samples=1,bool mapCombinedColor=false,const CUSSourceImageProvider& glassImages={},NativeClippedFillPrecompute* clippedFill=nullptr);
	void InitializeReclaimLines(RuntimeLease&,MTLPixelFormat,bool validation,double& shaderMilliseconds,unsigned samples=1);
	void ClearResources();
private:
	struct Impl;std::unique_ptr<Impl> impl;
};
}
