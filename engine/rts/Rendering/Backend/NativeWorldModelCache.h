/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once

#include "WorldFrameData.h"

#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <list>
#include <limits>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace rendering {

// Validate the original piece-local drawable ranges before any Metal upload.
// Emitter-only rows keep their original pose slot and allocate no GPU storage.
inline void ValidateNativeWorldModelGeometry(const WorldModel& model)
{
	constexpr size_t maxVertices = 2'000'000, maxIndices = 12'000'000;
	if (model.pieces.size() > 65'534) throw std::runtime_error("Invalid world loaded model");
	size_t vertexCount = 0, indexCount = 0;
	for (size_t pieceIndex = 0; pieceIndex < model.pieces.size(); ++pieceIndex) {
		const auto& piece = model.pieces[pieceIndex];
		if (piece.vertices.size() > maxVertices - vertexCount || piece.indices.size() > maxIndices - indexCount)
			throw std::runtime_error("World model geometry exceeds diagnostic bounds");
		vertexCount += piece.vertices.size();
		indexCount += piece.indices.size();
		if (piece.indices.size() < 3) continue;
		if (piece.indices.size() % 3) throw std::runtime_error("World model has incomplete triangles: " + model.sourceName + "#" + piece.name);
		for (const auto& vertex: piece.vertices) {
			for (float value: vertex.position)
				if (!std::isfinite(value)) throw std::runtime_error("Non-finite world model position");
			for (float value: vertex.uv[0])
				if (!std::isfinite(value)) throw std::runtime_error("Non-finite world model UV");
			if (vertex.boneIds[0] != pieceIndex || vertex.boneWeights != std::array<uint8_t,4>{255,0,0,0})
				throw std::runtime_error("Unsupported world model bone data: " + model.sourceName + "#" + piece.name + " bone=" +
					std::to_string(vertex.boneIds[0]) + " piece=" + std::to_string(pieceIndex));
		}
		for (uint32_t index: piece.indices)
			if (index >= piece.vertices.size()) throw std::runtime_error("World model index exceeds local piece vertices");
	}
}

// Renderer-owner only (the existing mutable renderer gate serializes callers).
// A bounded cache of immutable *owners*, not a render-admission limit. Each
// request deduplicates its geometry; overflow does not sweep out the working
// set touched on this or the preceding model-bearing serialized request.
template<class Geometry>
class NativeWorldModelCache {
public:
	struct Built {
		Geometry geometry;
		std::optional<uint64_t> allocatedBytes = 0; // unknown => request-only
	};
	struct Entry {
		std::shared_ptr<const WorldModel> source;
		Geometry geometry;
		std::optional<uint64_t> allocatedBytes;
	};
	using Pin = std::shared_ptr<const Entry>;

	class Request {
		friend class NativeWorldModelCache;
		const NativeWorldModelCache* cache = nullptr;
		const void* context = nullptr;
		const void* device = nullptr;
		uint64_t serial = 0;
		std::unordered_map<const WorldModel*, Pin> entries;
	public:
		Request() = default;
		Request(const Request&) = delete;
		Request& operator=(const Request&) = delete;
	};
	static constexpr size_t DefaultRetainedEntries = 256;
	static constexpr uint64_t DefaultRetainedBytes = uint64_t{256} << 20;

	explicit NativeWorldModelCache(size_t maxEntries = DefaultRetainedEntries, uint64_t maxBytes = DefaultRetainedBytes)
		: maxEntries(maxEntries), maxBytes(maxBytes) {}
	NativeWorldModelCache(const NativeWorldModelCache&) = delete;
	NativeWorldModelCache& operator=(const NativeWorldModelCache&) = delete;

	template<class Build>
	Pin Get(Request& request, const void* context, const void* device, const std::shared_ptr<const WorldModel>& source, Build&& build)
	{
		if (!context || !device || !source || !source.use_count())
			throw std::runtime_error("World model cache requires an owned original model and actual renderer context/device");
		const bool opening = !request.serial;
		if (!opening && (request.cache != this || request.context != context || request.device != device))
			throw std::logic_error("World model request cannot mix renderer caches/contexts/devices");
		const auto* key = source.get();
		const auto requireOwner = [&](const Pin& found) {
			if (found->source.owner_before(source) || source.owner_before(found->source))
				throw std::logic_error("World model pointer has another source owner");
		};
		if (const auto local = request.entries.find(key); local != request.entries.end()) {
			requireOwner(local->second);
			return local->second;
		}
		// Advance the logical clock only after successful first access. A
		// rejected owner or failed build must not age protected resident entries.
		if (opening && newest == std::numeric_limits<uint64_t>::max())
			throw std::overflow_error("World model request serial exhausted");
		const uint64_t stamp = opening ? newest + 1 : newest;
		const auto bind = [&]() noexcept {
			if (opening) {
				request.cache = this;
				request.context = context;
				request.device = device;
				request.serial = newest = stamp;
			}
		};
		const bool sameEpoch = context == retainedContext && device == retainedDevice;
		if (sameEpoch) {
			if (const auto warm = retained.find(key); warm != retained.end()) {
				requireOwner(warm->second.entry);
				request.entries.emplace(key, warm->second.entry);
				warm->second.lastTouch = stamp;
				age.splice(age.begin(), age, warm->second.age);
				bind();
				return warm->second.entry;
			}
		}

		auto ready = std::forward<Build>(build)(); // failure cannot evict or publish an entry
		auto entry = std::make_shared<const Entry>(Entry{source, std::move(ready.geometry), ready.allocatedBytes});
		const bool cacheable = maxEntries && entry->allocatedBytes && *entry->allocatedBytes <= maxBytes;
		if (!sameEpoch) {
			// Construct a new epoch's retained state before replacing the old.
			// Either epoch's already-prepared pins remain valid.
			Age newAge;
			Residents newRetained;
			if (cacheable) {
				newAge.push_front(key);
				newRetained.emplace(key, Resident{entry, newAge.begin(), stamp});
			}
			request.entries.emplace(key, entry);
			age.swap(newAge);
			retained.swap(newRetained);
			retainedBytes = cacheable ? *entry->allocatedBytes : 0;
			retainedContext = context;
			retainedDevice = device;
			bind();
			return entry;
		}

		uint64_t freed = 0;
		std::vector<const WorldModel*> victims;
		if (cacheable) {
			const uint64_t bytes = *entry->allocatedBytes;
			const uint64_t bytesNeeded = retainedBytes > maxBytes - bytes ? retainedBytes - (maxBytes - bytes) : 0;
			const size_t entriesNeeded = retained.size() >= maxEntries ? retained.size() - maxEntries + 1 : 0;
			for (auto old = age.rbegin(); old != age.rend() &&
			     (freed < bytesNeeded || victims.size() < entriesNeeded); ++old) {
				const auto candidate = retained.find(*old);
				// Every newer list node was touched at least as recently.
				if (stamp - candidate->second.lastTouch <= 1) break;
				victims.push_back(*old);
				freed += *candidate->second.entry->allocatedBytes;
			}
			if (freed >= bytesNeeded && victims.size() >= entriesNeeded) {
				age.push_front(key);
				try {
					retained.emplace(key, Resident{entry, age.begin(), stamp});
					try {
						request.entries.emplace(key, entry);
					} catch (...) {
						retained.erase(key);
						throw;
					}
				} catch (...) {
					age.pop_front();
					throw;
				}
				for (const auto* victim: victims) {
					const auto old = retained.find(victim);
					age.erase(old->second.age);
					retained.erase(old);
				}
				retainedBytes = retainedBytes - freed + bytes;
				bind();
				return entry;
			}
		}
		// No safe victim set is old enough. This request still draws the exact
		// geometry once, without erasing even one protected/partially chosen slot.
		request.entries.emplace(key, entry);
		bind();
		return entry;
	}

	void Clear() noexcept
	{
		retained.clear();
		age.clear();
		retainedBytes = 0;
		retainedContext = retainedDevice = nullptr;
	}
	size_t RetainedCount() const noexcept { return retained.size(); }
	uint64_t RetainedBytes() const noexcept { return retainedBytes; }

private:
	using Age = std::list<const WorldModel*>;
	struct Resident { Pin entry; typename Age::iterator age; uint64_t lastTouch; };
	using Residents = std::unordered_map<const WorldModel*, Resident>;
	const size_t maxEntries;
	const uint64_t maxBytes;
	const void* retainedContext = nullptr;
	const void* retainedDevice = nullptr;
	uint64_t retainedBytes = 0;
	uint64_t newest = 0; // monotone across Clear; older request pins can still be alive
	Age age;
	Residents retained;
};
} // namespace rendering
