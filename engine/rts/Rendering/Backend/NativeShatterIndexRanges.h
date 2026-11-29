/* This file is part of the Spring engine (GPL v2 or later, see LICENSE.html) */
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <memory>
#include <mutex>
#include <optional>
#include <span>
#include <unordered_map>
#include <utility>

namespace rendering {

// These are source identities, never a model name or a derived index offset.
// The VAO lifetime is the owning epoch; within it the loader keeps model/piece
// storage until VAO teardown. A publication owns the exact uploaded geometry.
struct NativeShatterPieceIdentity {
 const void* model = nullptr;
 const void* piece = nullptr;
 int modelId = -1;
 size_t ordinal = 0;
 bool operator==(const NativeShatterPieceIdentity&) const = default;
};

struct NativeShatterPieceRange {
 NativeShatterPieceIdentity identity;
 uint32_t first = 0, count = 0;
 uint32_t vertexFirst = 0, vertexCount = 0;
};

template<class SourceGeometry>
class NativeShatterIndexBook {
public:
 using Source = std::shared_ptr<const SourceGeometry>;
 struct Publication {
  uint64_t generation = 0;
  Source source;
  std::unordered_map<const void*, NativeShatterPieceRange> pieces;
 };
 using Snapshot = std::shared_ptr<const Publication>;
 struct DrawRange {
  Snapshot publication; // retain the exact source across later uploads/reset
  uint32_t first = 0, count = 0;
 };

 // Called at the actual shatter append site, AFTER rebasing the appended indices.
 // No range is inferred from a piece's ordinary index start/count or model end.
 bool Stage(NativeShatterPieceIdentity identity, size_t first, size_t vertexFirst,
            size_t vertexCount, std::span<const uint32_t> local,
            std::span<const uint32_t> appended) {
  std::lock_guard lock(mutex);
  if (!identity.piece || !identity.model || identity.modelId < 0)
   return false;
  auto [it, inserted] = staged.try_emplace(identity.piece, std::nullopt);
  if (!inserted) {
   // A repeated address is not evidence of unchanged source identity.
   it->second.reset();
   return false;
  }
  constexpr auto max = std::numeric_limits<uint32_t>::max();
  if (local.empty() || local.size() != appended.size() || local.size() % 3
      || first < lastEnd || first > max || local.size() > max - first
      || vertexFirst > max || vertexCount == 0 || vertexCount > max - vertexFirst)
   return false;
  for (size_t i = 0; i < local.size(); ++i) {
   if (local[i] >= vertexCount || appended[i] != vertexFirst + local[i])
    return false;
  }
  lastEnd = first + local.size();
  it->second = NativeShatterPieceRange{identity, static_cast<uint32_t>(first),
     static_cast<uint32_t>(local.size()), static_cast<uint32_t>(vertexFirst),
     static_cast<uint32_t>(vertexCount)};
  return true;
 }

 // Source must be the same exact immutable vertex/index owner as the uploader's
 // published global bytes. Never manufacture a second set of index bytes.
 Snapshot Publish(Source source, std::span<const uint32_t> uploadedIndices, size_t uploadedVertices) {
  std::lock_guard lock(mutex);
  if (!source || source->vertices.size() != uploadedVertices
      || source->indices.size() != uploadedIndices.size()
      || !std::equal(source->indices.begin(), source->indices.end(), uploadedIndices.begin())
      || generation == std::numeric_limits<uint64_t>::max()
      || (current && (source.get() == current->source.get()
          || SharesOwner(source, current->source)))) {
   current.reset();
   return {};
  }
  auto result = std::make_shared<Publication>();
  result->generation = ++generation;
  result->source = std::move(source);
  const auto& indices = result->source->indices;
  const auto& vertices = result->source->vertices;
  for (const auto& [piece, value]: staged) {
   if (!value) continue;
   const auto& r = *value;
   if (r.first > indices.size() || r.count > indices.size() - r.first
       || r.vertexFirst > vertices.size() || r.vertexCount > vertices.size() - r.vertexFirst)
    continue;
   bool valid = true;
   for (size_t i = r.first; i < size_t(r.first) + r.count; ++i)
    if (indices[i] < r.vertexFirst || indices[i] - r.vertexFirst >= r.vertexCount) {
     valid = false; break;
    }
   if (valid) result->pieces.emplace(piece, r);
  }
  current = std::move(result);
  return current;
 }

 Snapshot Current() const {
  std::lock_guard lock(mutex);
  return current;
 }

 // New captures must resolve against the CURRENT, exact publication owner.
 // An older already-captured DrawRange retains the old geometry, but it cannot
 // be used to make a new draw after publication advances or VAO teardown.
 std::optional<DrawRange> Resolve(const Snapshot& expected,
      NativeShatterPieceIdentity identity, uint32_t splitFirst, uint32_t splitCount) const {
  std::lock_guard lock(mutex);
  if (!expected || !current || expected.get() != current.get()
      || !SharesOwner(expected, current) || expected->generation != current->generation
      || !splitCount || splitFirst % 3 || splitCount % 3)
   return std::nullopt;
  const auto pending = staged.find(identity.piece);
  if (pending == staged.end() || !pending->second || pending->second->identity != identity)
   return std::nullopt;
  const auto it = current->pieces.find(identity.piece);
  if (it == current->pieces.end()) return std::nullopt;
  const auto& r = it->second;
  if (r.identity != identity || splitFirst > r.count || splitCount > r.count - splitFirst)
   return std::nullopt;
  return DrawRange{current, r.first + splitFirst, splitCount};
 }

 void Reset() {
  std::lock_guard lock(mutex);
  staged.clear();
  current.reset();
  lastEnd = 0;
  // generation is never reset at VAO teardown; old snapshots remain distinguishable.
 }

private:
 template<class T> static bool SharesOwner(const std::shared_ptr<T>& a, const std::shared_ptr<T>& b) {
  return !a.owner_before(b) && !b.owner_before(a);
 }
 mutable std::mutex mutex;
 uint64_t generation = 0;
 size_t lastEnd = 0;
 std::unordered_map<const void*, std::optional<NativeShatterPieceRange>> staged;
 Snapshot current;
};

struct NativeShadowPieceGeometry;
using NativeShatterRanges = NativeShatterIndexBook<NativeShadowPieceGeometry>;
// No renderer or shadow consumer is wired to this contract in this stage.
NativeShatterRanges::Snapshot CurrentNativeShatterPublication();
std::optional<NativeShatterRanges::DrawRange> ResolveNativeShatterRange(
 const NativeShatterRanges::Snapshot& expected, NativeShatterPieceIdentity identity,
 uint32_t splitFirst, uint32_t splitCount);

} // namespace rendering
