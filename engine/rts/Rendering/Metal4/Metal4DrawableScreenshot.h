/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once

#include "Metal4Screenshot.h"
#include "Metal4ScreenNative.h"
#import <QuartzCore/CAMetalLayer.h>

namespace rendering::metal4 {
class DrawableScreenshot {
public:
	static std::shared_ptr<DrawableScreenshot> Prepare(ScreenGPU& gpu, RuntimeLease& lease, id<CAMetalDrawable> drawable, uint64_t draw) {
		if (drawable == nil || !ScreenshotRequests::Get().Pending())
			return {};
		DrawableScreenshot claimed;
		claimed.sinks = ScreenshotRequests::Get().Take(draw);
		if (claimed.sinks.empty())
			return {};
		try {
			auto capture = std::make_shared<DrawableScreenshot>();
			capture->sinks.swap(claimed.sinks);
			const auto texture = drawable.texture;
			capture->width = uint32_t(texture.width);
			capture->height = uint32_t(texture.height);
			// The presentation source is the resolved drawable. Retain this
			// drawable independently of later in-flight frames.
			struct DrawableOwner { __strong id<CAMetalDrawable> drawable; };
			auto owner = std::make_shared<DrawableOwner>(DrawableOwner{drawable});
			PreparedScreenExternalImage image{texture, owner, []{}};
			capture->readback = gpu.PrepareReadback(lease, std::move(image), {0, 0, capture->width, capture->height});
			return capture;
		} catch (const std::exception&) {
			// No screenshot encoder has been opened. Continue presenting.
			return {};
		}
	}
	~DrawableScreenshot() noexcept { Deliver(nullptr); }
	void Encode(id<MTL4CommandBuffer> command) { readback->Encode(command); }
	void Complete() {
		readback->DidComplete();
		try {
			Deliver(std::make_shared<PresentedScreenshot>(PresentedScreenshot{width, height, readback->PixelsRGBA8()}));
		} catch (const std::exception&) {
			Deliver(nullptr);
		}
	}
private:
	void Deliver(const std::shared_ptr<const PresentedScreenshot>& pixels) noexcept {
		for (auto& sink: std::exchange(sinks, {})) {
			try { sink(pixels); } catch (...) {}
		}
	}
	uint32_t width = 0, height = 0;
	std::vector<ScreenshotSink> sinks;
	std::shared_ptr<PreparedScreenReadback> readback;
};
}
