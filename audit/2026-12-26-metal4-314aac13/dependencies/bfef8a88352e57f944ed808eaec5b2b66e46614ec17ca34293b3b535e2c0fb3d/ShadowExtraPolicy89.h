#pragma once
#include <cstdint>
namespace rendering::metal4::shadowExtraPolicy89 {
inline bool Headroom(uint64_t recommended,uint64_t current,uint64_t bytes,uint64_t cap,bool osNormal) noexcept {
 return osNormal&&bytes&&bytes<=cap&&recommended&&current<=recommended-recommended/10&&bytes<=recommended-recommended/10-current;
}
inline bool ByteOnly(uint64_t slots,uint64_t maxSlots,uint64_t baseBytes,uint64_t cap,uint64_t bytes) noexcept {
 return slots<maxSlots&&bytes&&bytes<=cap&&baseBytes>cap-bytes;
}
inline bool Retain(uint64_t slots,uint64_t extras,uint64_t maxSlots,uint64_t held,uint64_t cap,uint64_t bytes,bool headroom) noexcept {
 return headroom&&slots<maxSlots&&extras<maxSlots-slots&&held<=cap&&bytes<=cap-held&&bytes;
}
inline bool Reuse(bool exact,bool complete,uint64_t users,uint64_t draw,uint64_t generation,uint64_t version,uint64_t submit,uint64_t serial) noexcept {
 return exact&&complete&&users==1&&draw&&generation&&version&&submit&&serial;
}
}
