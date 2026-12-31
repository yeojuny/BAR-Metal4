// Private isolated wrapper: stock shared header stays byte-identical.
// No changes to engine/game/source; synthetic decorative test only.
#pragma once
#include "NativeTerrainShadingWindow.h"
#include <cstdlib>
#include <cstring>
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#endif
namespace terrainfinite93 {
using W=rendering::NativeTerrainShadingWindow;
using Rect=std::array<int32_t,4>;
inline bool flag(const char* name) noexcept{const char*v=std::getenv(name);return v&&std::strcmp(v,"1")==0;}
inline bool enabled() noexcept{
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
 const static bool yes=flag("BAR_LOCAL_TERRAIN_FINITE_NEON93");return yes;
#else
 return false;
#endif
}
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
inline bool finite(std::span<const float> row) noexcept{
 const uint32x4_t exp=vdupq_n_u32(0x7f800000u);
 auto bad=[&](const float*p){return vceqq_u32(vandq_u32(vreinterpretq_u32_f32(vld1q_f32(p)),exp),exp);};
 size_t i=0;for(;i+16<=row.size();i+=16){
  auto b=vorrq_u32(vorrq_u32(bad(row.data()+i),bad(row.data()+i+4)),vorrq_u32(bad(row.data()+i+8),bad(row.data()+i+12)));if(vmaxvq_u32(b))return false;}
 for(;i+4<=row.size();i+=4)if(vmaxvq_u32(bad(row.data()+i)))return false;
 for(;i<row.size();++i)if(!std::isfinite(row[i]))return false;
 return true;
}
inline std::optional<W> neon(std::span<const float> s,uint32_t w,uint32_t h,Rect r){
 const auto b=W::Plan(w,h,r);if(!b||s.size()!=uint64_t(w)*h)return {};
 W a{r,w,h,b->x,b->z,b->w,b->h,{}};a.values.reserve(size_t(b->w)*b->h);
 for(uint32_t k=0;k<b->h;++k){const auto row=s.subspan(size_t(b->z+k)*w+b->x,b->w);if(!finite(row))return {};a.values.insert(a.values.end(),row.begin(),row.end());}
 return a;
}
#endif
inline std::optional<W> CaptureOptional(std::span<const float> s,uint32_t w,uint32_t h,Rect r){
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
 if(enabled())return neon(s,w,h,r);
#endif
 return W::Capture(s,w,h,r);
}
}
