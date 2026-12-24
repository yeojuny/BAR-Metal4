#pragma once
#include <cstdint>
namespace rendering::metal4::mrtExtraPolicy89 {
// Same 10% device reserve already used by the renderer's retired resources.
// The overflow candidate has already been allocated by the unmodified path.
// Reserve one additional candidate-size of headroom before retaining it.
inline bool Headroom(uint64_t recommended,uint64_t current,uint64_t bytes,uint64_t originalMaxBytes,bool osNormal) noexcept {
 return osNormal&&bytes&&bytes<=originalMaxBytes&&recommended&&current<=recommended-recommended/10&&bytes<=recommended-recommended/10-current;
}
inline bool CanRetain(uint64_t baseSlots,uint64_t maxSlots,uint64_t baseBytes,uint64_t cap,uint64_t bytes,bool headroom,bool extraEmpty) noexcept {
 return headroom&&extraEmpty&&baseSlots<maxSlots&&bytes&&bytes<=cap&&baseBytes>cap-bytes;
}
inline bool CanReuse(bool eligible,bool exact,bool complete,uint64_t users,uint64_t oldSubmit,uint64_t oldProducer,uint64_t currentSubmit,uint64_t currentProducer) noexcept {
 return eligible&&exact&&complete&&users==1&&oldSubmit&&oldProducer&&currentSubmit&&currentProducer&&oldSubmit!=currentSubmit&&oldProducer!=currentProducer;
}
}
