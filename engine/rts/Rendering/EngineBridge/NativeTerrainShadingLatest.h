/* GPL v2 or later. */
#pragma once
#include <cstdint>
#include <memory>
#include <utility>
namespace rendering {
// Capture selection has no authority without the exact observed SMF writer.
struct NativeTerrainShadingWriteOptions {
 bool allowClip=false;
 bool validateFull=false;
 bool keepLatest=false;
};
constexpr NativeTerrainShadingWriteOptions SelectTerrainShadingWrite(
 bool legacyClip,bool detached,bool exact,unsigned index,unsigned count) noexcept
{
 if(!detached||!exact||!count||index>=count)return {legacyClip,false,false};
 return {true,index==0,index+1==count};
}
// This slot owns a complete, immutable at-write source for the StandardShading
// consumer only. The named chronological producer has its distinct payload.
template<typename T> class NativeTerrainShadingLatest {
 std::shared_ptr<const T> owner;
 uint64_t actualRevision=0;
public:
 void Publish(uint64_t revision,std::shared_ptr<const T> actual) noexcept {
  actualRevision=actual?revision:0;owner=std::move(actual);
 }
 void Clear() noexcept {owner.reset();actualRevision=0;}
 std::shared_ptr<const T> Exact(uint64_t revision)const noexcept {
  return revision&&revision==actualRevision?owner:nullptr;
 }
};
}
