/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include <algorithm>
#include <cstdint>

namespace rendering::scene {
inline constexpr std::uint32_t LegacyMaxRenderDimension = 4096;
inline constexpr std::uint32_t AutomaticRetinaAxisLimit = 16384;
inline constexpr std::uint64_t AutomaticRetinaPixelLimit =
	std::uint64_t(LegacyMaxRenderDimension) * LegacyMaxRenderDimension;

// Provenance is not an expanded manual render limit. Only the window's
// automatic backing picker assigns the budgeted authority.
enum class NativeRenderAuthority { Standard, BudgetedAutomaticRetina };
struct NativeRenderExtent {
	std::uint32_t width = 0, height = 0;
	NativeRenderAuthority authority = NativeRenderAuthority::Standard;
};
struct NativeRetinaBudget {
	std::uint32_t axisLimit = 0;
	std::uint64_t pixelLimit = 0, readbackByteLimit = 0;
};

constexpr bool IsOversizedAutomaticBacking(std::uint32_t width, std::uint32_t height)
{
	return width > 0 && height > 0 && (width > LegacyMaxRenderDimension || height > LegacyMaxRenderDimension);
}

// Stable policy budget, not a driver allocation guarantee. Reserve 3/4 of the
// recommended Metal working set for world/content and transient allocations.
// The screen estimate includes presentation and fixed resolves/postprocess
// generations (128 B/pixel), and sample-dependent color/depth/stencil and
// terrain copies (40 B/pixel/sampling lane). Never exceed the old 4096²
// pixel envelope, even on a high-memory machine. The existing <=4096 path
// remains unchanged.
constexpr NativeRetinaBudget SelectAutomaticRetinaBudget(bool directMetal4, bool appleGPU, bool unifiedMemory,
	std::uint32_t textureDimension2D, std::uint64_t maxBufferLength, std::uint64_t recommendedWorkingSet,
	int requestedSamples)
{
	if (!directMetal4 || !appleGPU || !unifiedMemory) return {};
	const auto samples = std::uint64_t(std::clamp(requestedSamples, 1, 32));
	const auto pixels = (recommendedWorkingSet / 4) / (128 + 40 * samples);
	return {std::min(textureDimension2D, AutomaticRetinaAxisLimit),
		std::min(pixels, AutomaticRetinaPixelLimit), maxBufferLength};
}

constexpr bool WithinAutomaticRetinaEnvelope(std::uint32_t width, std::uint32_t height)
{
	return width && height && width <= AutomaticRetinaAxisLimit && height <= AutomaticRetinaAxisLimit &&
		std::uint64_t(width) * height <= AutomaticRetinaPixelLimit;
}

constexpr bool FitsAutomaticRetinaBudget(std::uint32_t width, std::uint32_t height, NativeRetinaBudget budget)
{
	if (!WithinAutomaticRetinaEnvelope(width, height) || width > budget.axisLimit || height > budget.axisLimit ||
		std::uint64_t(width) * height > budget.pixelLimit)
		return false;
	// Full-width RGBA16Float is the largest actual screen readback lane.
	// Reserve conservatively aligned row pitch as for drawable screenshot copies.
	const auto row = (std::uint64_t(width) * 8 + 255) & ~std::uint64_t(255);
	return row * height <= budget.readbackByteLimit;
}

constexpr NativeRenderExtent FitAutomaticRetinaBacking(NativeRenderExtent backing, NativeRetinaBudget budget)
{
	if (!backing.width || !backing.height || !budget.axisLimit || !budget.pixelLimit) return {};
	const bool widthFirst = backing.width >= backing.height;
	const auto major = widthFirst ? backing.width : backing.height;
	const auto minor = widthFirst ? backing.height : backing.width;
	const auto candidate = [=](std::uint32_t length) {
		const auto rounded = std::uint32_t((std::uint64_t(minor) * length + major / 2) / major);
		const auto other = std::max(1u, rounded);
		return NativeRenderExtent{widthFirst ? length : other, widthFirst ? other : length,
			NativeRenderAuthority::BudgetedAutomaticRetina};
	};
	std::uint32_t low = 1, high = std::min({major, budget.axisLimit, AutomaticRetinaAxisLimit});
	NativeRenderExtent best{};
	while (low <= high) {
		const auto middle = low + (high - low) / 2;
		const auto size = candidate(middle);
		if (FitsAutomaticRetinaBudget(size.width, size.height, budget)) {
			best = size;
			low = middle + 1;
		} else {
			high = middle - 1;
		}
	}
	return best;
}

// The original logical policy, independent of physical backing pixels.
constexpr NativeRenderExtent FitLegacyLogicalRender(std::uint32_t logicalWidth, std::uint32_t logicalHeight)
{
	const auto longest = std::max(logicalWidth, logicalHeight);
	if (longest > LegacyMaxRenderDimension) {
		const auto fit = [=](std::uint32_t edge) {
			const auto value = (std::uint64_t(edge) * LegacyMaxRenderDimension + longest / 2) / longest;
			return std::uint32_t(value > 0 ? value : 1);
		};
		return {fit(logicalWidth), fit(logicalHeight)};
	}
	return {logicalWidth, logicalHeight};
}

// Window, camera and interaction remain in logical units. Only an actual
// fullscreen/borderless window with Automatic (no custom width or height)
// can receive the extended budget from the engine. Manual requests keep 4096.
constexpr NativeRenderExtent SelectNativeRenderExtent(std::uint32_t logicalWidth,
	std::uint32_t logicalHeight, bool fullscreen, bool borderless, int width, int height,
	NativeRenderExtent backing = {}, NativeRetinaBudget budget = {})
{
	constexpr std::uint32_t maxExtent = LegacyMaxRenderDimension;
	if (fullscreen && !borderless && width > 0 && height > 0 && width <= int(maxExtent) && height <= int(maxExtent))
		return {std::uint32_t(width), std::uint32_t(height)};
	const bool automatic = borderless || (fullscreen && width == 0 && height == 0);
	if (automatic && backing.width > 0 && backing.height > 0 && backing.width <= maxExtent && backing.height <= maxExtent)
		return {backing.width, backing.height};
	const auto logical = FitLegacyLogicalRender(logicalWidth, logicalHeight);
	if (automatic && width == 0 && height == 0 && IsOversizedAutomaticBacking(backing.width, backing.height)) {
		const auto bounded = FitAutomaticRetinaBacking(backing, budget);
		// If there is no real pixel gain, preserve the logical fallback.
		if (std::uint64_t(bounded.width) * bounded.height > std::uint64_t(logical.width) * logical.height)
			return bounded;
	}
	return logical;
}

struct NativeDisplayGeometry {
	bool available = false;
	std::uint32_t logicalWidth = 0, logicalHeight = 0;
	std::uint32_t renderWidth = 0, renderHeight = 0;
	std::uint32_t backingWidth = 0, backingHeight = 0;
	std::uint32_t automaticRetinaWidth = 0, automaticRetinaHeight = 0;
};
// Uses the exact shared live-window Metal4 device, never a model name.
NativeRetinaBudget DeviceAutomaticRetinaBudget(int requestedSamples);
// Read cached surface state and stable device caps; never retire GPU work or resolve images.
NativeDisplayGeometry GetNativeDisplayGeometry();
}
