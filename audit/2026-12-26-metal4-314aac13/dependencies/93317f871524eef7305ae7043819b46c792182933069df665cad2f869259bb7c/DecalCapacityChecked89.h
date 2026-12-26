/* Pure size checks for the original, ordered instanced draw. */
#pragma once
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <limits>
namespace rendering::decalcapacity89 {
inline bool ExactlyOne(const char* v) noexcept {return v&&v[0]=='1'&&v[1]==0;}
inline bool Enabled() noexcept {static const bool v=ExactlyOne(std::getenv("BAR_NATIVE_GROUND_DECAL_VALID_CAPACITY89"));return v;}
constexpr bool Representable(std::size_t rows, std::size_t stride) noexcept {
    // Upstream glDrawElementsInstanced instancecount is GLsizei, the shader iid is uint.
    return stride && rows<=std::size_t(std::numeric_limits<std::int32_t>::max()) &&
           rows<=std::numeric_limits<std::size_t>::max()/stride;
}
constexpr bool Fits(std::size_t bytes,std::size_t maxBytes) noexcept {return bytes&&bytes<=maxBytes;}
constexpr bool RoundedFits(std::size_t bytes,std::size_t bucket,std::size_t maxBytes) noexcept {
    return bucket && Fits(bytes,(maxBytes/bucket)*bucket);
}
} // namespace rendering::decalcapacity89
