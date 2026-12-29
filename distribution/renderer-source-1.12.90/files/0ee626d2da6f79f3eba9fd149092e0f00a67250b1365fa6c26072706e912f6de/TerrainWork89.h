#pragma once
#include <cstdint>
#include <memory>
namespace rendering::metal4::groundwork89 {
struct Work;
// Owner is lexical to one DrawPrepared. Join before any target consumption,
// including stack unwinding. The worker borrows immutable snapshots only.
class Batch final {
 std::unique_ptr<Work> work;
public:
 Batch(bool enabled,uint64_t draw,int64_t sim,
       const NativeWaterGroundSourceFrame* primary,const CUSSourceTarget& screen,
       const NativeWaterGroundSourceFrame* reflection,const CUSSourceTarget& cube) noexcept;
 Batch(const Batch&)=delete;
 Batch& operator=(const Batch&)=delete;
 ~Batch();
 void Join() noexcept;
};
}
