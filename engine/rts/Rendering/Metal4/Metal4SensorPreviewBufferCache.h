/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once

#include <cstddef>
#include <memory>
#include <unordered_map>
#include <utility>

namespace rendering::metal4 {

// Called on the serialized native preparation path. The cache is not a GPU
// owner: Make/Register must pin the returned allocation in the current lease
// through commit, event, and feedback. Expiration of a CPU snapshot may drop
// only this redundant reference; it must not remove a pending lease's pin.
template<class Value>
class SensorPreviewBufferCache {
public:
 static constexpr std::size_t SweepEveryMiss = 64;
 static constexpr std::size_t EntryLimit = 512;
 std::size_t Size() const noexcept { return entries.size(); }

 template<class T, class Make>
 Value Acquire(const std::shared_ptr<const T>& owner, Make&& make)
 {
  const void* key=owner.get();
  if (const auto found=entries.find(key); found!=entries.end()) {
   if (const auto current=found->second.owner.lock();
       current.get()==key && !current.owner_before(owner) && !owner.owner_before(current)) {
    return found->second.buffer;
   }
  }
  if (++missesSinceSweep==SweepEveryMiss) {
   std::erase_if(entries, [](const auto& item) { return item.second.owner.expired(); });
   missesSinceSweep=0;
  }

  // Preserve exact immutable data and exception safety. A full cache skips
  // caching the new source; it never evicts another still-live source.
  Value value=std::forward<Make>(make)();
  if (entries.size()>=EntryLimit && !entries.contains(key)) {
   return value;
  }
  entries.insert_or_assign(key, Entry{owner, value});
  return value;
 }

 void Clear() {
  entries.clear();
  missesSinceSweep=0;
 }
private:
 struct Entry { std::weak_ptr<const void> owner; Value buffer; };
 std::unordered_map<const void*,Entry> entries;
 std::size_t missesSinceSweep=0;
};
} // namespace rendering::metal4
