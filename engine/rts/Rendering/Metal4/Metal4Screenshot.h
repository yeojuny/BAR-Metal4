/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once

#include <atomic>
#include <cstdint>
#include <functional>
#include <limits>
#include <memory>
#include <mutex>
#include <utility>
#include <vector>

namespace rendering::metal4 {
struct PresentedScreenshot {
	uint32_t width, height;
	std::vector<uint8_t> rgba; // OpenGL-compatible lower-left origin.
};
using ScreenshotSink = std::function<void(std::shared_ptr<const PresentedScreenshot>)>;

// Requests can arrive on the game thread while an older draw is recording.
// Only a frame with an actual drawable can claim the pending batch.
class ScreenshotRequests {
public:
	static ScreenshotRequests& Get() {
		static ScreenshotRequests requests;
		return requests;
	}
	bool Pending() const { return requested.load(std::memory_order_acquire); }
	void Add(uint64_t firstDraw, ScreenshotSink sink) {
		std::lock_guard lock(mutex);
		sinks.emplace_back(firstDraw, std::move(sink));
		requested.store(true, std::memory_order_release);
	}
	std::vector<ScreenshotSink> Take(uint64_t draw = std::numeric_limits<uint64_t>::max()) {
		if (!Pending())
			return {};
		std::lock_guard lock(mutex);
		std::vector<ScreenshotSink> ready;
		ready.reserve(sinks.size());
		for (auto i = sinks.begin(); i != sinks.end();) {
			if (i->first > draw) { ++i; continue; }
			ready.push_back(std::move(i->second));
			i = sinks.erase(i);
		}
		requested.store(!sinks.empty(), std::memory_order_release);
		return ready;
	}
private:
	std::mutex mutex;
	std::vector<std::pair<uint64_t, ScreenshotSink>> sinks;
	std::atomic<bool> requested{false};
};
}
