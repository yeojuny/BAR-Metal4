#pragma once
#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <limits>
#include <span>
#include <type_traits>
#include <vector>
#if defined(__aarch64__)
#include <arm_neon.h>
#endif

// Only used inside EndTransformed for sealed, literal 28/32-vertex solid
// FlowUI panels. All values, including inherited colour and UV, are inspected.
// An ineligible shape or a failed check goes back to the original validator.
namespace rendering::panelStore89 {
using U=std::uint32_t;
inline bool eligible(std::size_t vertices,std::size_t coords,std::size_t indices) noexcept{
 return (vertices==28||vertices==32)&&coords==vertices&&indices>0&&indices<=48&&indices%3==0;
}
#if defined(__aarch64__)
template<class T> inline bool finite(std::span<const T> a) noexcept {
 static_assert(sizeof(float)==4 && std::numeric_limits<float>::is_iec559);
 static_assert(std::is_trivially_copyable_v<T>);
 const auto bytes=std::as_bytes(a);
 if(bytes.size()%16!=0)return false;
 auto maximum=vdupq_n_u32(0);
 // Left shift each binary32 word by 1 to discard its sign. Infinity and
 // NaN have all exponent bits set. Never consume a float as a pointer to U.
 for(std::size_t i=0;i<bytes.size();i+=16){
  uint32x4_t lane;
  std::memcpy(&lane,bytes.data()+i,sizeof lane);
  maximum=vmaxq_u32(maximum,vshlq_n_u32(lane,1));
 }
 return vmaxvq_u32(maximum)<0xff000000u;
}
#endif
inline bool checked(std::span<const ScreenVertex> v,std::span<const ScreenTexCoord> uv,
                    std::span<const U> ids) noexcept {
#if defined(__aarch64__)
 static_assert(sizeof(ScreenVertex)==7*sizeof(float)&&offsetof(ScreenVertex,color)==3*sizeof(float));
 static_assert(sizeof(ScreenTexCoord)==4*sizeof(float));
 if(!eligible(v.size(),uv.size(),ids.size())||!finite(v)||!finite(uv))return false;
 U maximum=0;
 for(auto x:ids)maximum=std::max(maximum,x);
 return maximum<v.size();
#else
 return false;
#endif
}
// Called only after the original range checks and capacity reservation.
// The source is a fixed local index table, separate from the destination.
inline void append(std::vector<U>& to,U base,std::span<const U> local){
 const auto first=to.size();
 to.resize(first+local.size());
 for(std::size_t i=0;i<local.size();++i)to[first+i]=base+local[i];
}
}
