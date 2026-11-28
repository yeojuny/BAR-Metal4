/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include <cstdint>

namespace rendering::scene {
struct NativeRenderExtent {
	std::uint32_t width, height;
};

// Window, camera and input coordinates remain in their original logical units.
// Automatic Retina uses the current window's actual backing when it fits the renderer.
constexpr NativeRenderExtent SelectNativeRenderExtent(std::uint32_t logicalWidth,
	std::uint32_t logicalHeight, bool fullscreen, bool borderless, int width, int height,
	NativeRenderExtent backing = {})
{
	constexpr std::uint32_t maxExtent = 4096;
	if (fullscreen && !borderless && width > 0 && height > 0 && width <= int(maxExtent) && height <= int(maxExtent))
		return {std::uint32_t(width), std::uint32_t(height)};
	const bool automatic = borderless || (fullscreen && width == 0 && height == 0);
	if (automatic && backing.width > 0 && backing.height > 0 && backing.width <= maxExtent && backing.height <= maxExtent)
		return backing;
	// Some displays expose a logical desktop larger than the renderer limit.
	// Keep the window and input in points and scale both render axes together.
	const auto longest = logicalWidth > logicalHeight ? logicalWidth : logicalHeight;
	if (longest > maxExtent) {
		const auto fit = [=](std::uint32_t edge) {
			const auto value = (std::uint64_t(edge) * maxExtent + longest / 2) / longest;
			return std::uint32_t(value > 0 ? value : 1);
		};
		return {fit(logicalWidth), fit(logicalHeight)};
	}
	return {logicalWidth, logicalHeight};
}

struct NativeDisplayGeometry {
	bool available = false;
	std::uint32_t logicalWidth = 0, logicalHeight = 0;
	std::uint32_t renderWidth = 0, renderHeight = 0;
	std::uint32_t backingWidth = 0, backingHeight = 0;
};
// Read cached scalar surface state only; never retire GPU work or resolve images.
NativeDisplayGeometry GetNativeDisplayGeometry();
}
