/* Derived from NativeScreenGeometry.h's xyz bound scan; ordinary font only. */
#pragma once
#include <array>
#include <bit>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <span>
#include <type_traits>
#if defined(__aarch64__)
#include <arm_neon.h>
namespace fontBounds96 {
// Integer IEEE754 absolute maxima, not floating reductions: retain exact
// NaN/Inf rejection, signed zeros, subnormals, all finite binary32 values,
// and stock double conversion. No assumption about FPCR or fast-math.
// Only a synchronous immutable input span is allowed. Return false WITHOUT
// publishing any bounds; caller must replay stock validation including its
// first invalid vertex and partial-bound behavior.
template<class Vertex>
bool ExactFiniteXYZ(std::span<const Vertex> vertices,std::array<double,3>& output) {
 static_assert(std::is_standard_layout_v<Vertex> && sizeof(Vertex)>=16);
 static_assert(offsetof(Vertex,x)==0&&offsetof(Vertex,y)==4&&offsetof(Vertex,z)==8);
 static_assert(sizeof(float)==4 && sizeof(uint32_t)==4);
 // Empty font stream has the stock zero bounds without a vector reduction.
 if(vertices.empty()){output={};return true;}
 const uint32x4_t absMask=vdupq_n_u32(0x7fffffffu);
 uint32x4_t maximum=vdupq_n_u32(0);
 for(const auto& v:vertices){
  // Copy exactly the first16 bytes of the complete object; lane3 (first
  // color float) stays ignored. No typed load across a member subobject.
  // Compiler may lower this fixed memcpy to an unaligned vector load.
  uint32x4_t raw;
  std::memcpy(&raw,&v,sizeof(raw));
  maximum=vmaxq_u32(maximum,vandq_u32(raw,absMask));
 }
 std::array<uint32_t,4> maxBits{};
 vst1q_u32(maxBits.data(),maximum);
 for(unsigned i=0;i<3;++i)if(maxBits[i]>0x7f7fffffu)return false;
 for(unsigned i=0;i<3;++i)output[i]=double(std::bit_cast<float>(maxBits[i]));
 return true;
}
}
#endif
