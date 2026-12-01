/* GPL v2 or later. */
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <optional>
#include <span>
#include <vector>

namespace rendering {
// Bind the exact current write's global coordinates and immutable height bits.
// A one-cell halo supplies every actual sample of the 3x3 shading stencil.
struct NativeTerrainShadingWindow {
 std::array<int32_t,4> written{};
 uint32_t fullWidth=0,fullHeight=0,x=0,z=0,width=0,height=0;
 std::vector<float> values;
 static constexpr uint64_t MaxElements=512*1024;
 struct Bounds{uint32_t x,z,w,h;};
 static std::optional<Bounds> Plan(uint32_t w,uint32_t h,std::array<int32_t,4> r) noexcept{
  if(!w||!h||w>INT32_MAX||h>INT32_MAX||r[0]<0||r[1]<0||r[2]<=r[0]||r[3]<=r[1]||uint32_t(r[2])>w||uint32_t(r[3])>h)return {};
  Bounds out{uint32_t(std::max(0,r[0]-1)),uint32_t(std::max(0,r[1]-1)),0,0};
  out.w=uint32_t(std::min<uint64_t>(w,uint64_t(r[2])+1))-out.x;
  out.h=uint32_t(std::min<uint64_t>(h,uint64_t(r[3])+1))-out.z;
  const uint64_t count=uint64_t(out.w)*out.h;
  if(!count||count>MaxElements||count>uint64_t(w)*h/4)return {};
  return out;
 }
 static std::optional<NativeTerrainShadingWindow> Capture(std::span<const float> src,uint32_t w,uint32_t h,std::array<int32_t,4> r){
  const auto b=Plan(w,h,r);if(!b||src.size()!=uint64_t(w)*h)return {};
  NativeTerrainShadingWindow a{r,w,h,b->x,b->z,b->w,b->h,{}};
  a.values.reserve(size_t(b->w)*b->h);
  for(uint32_t k=0;k<b->h;++k){
   const auto row=src.subspan(size_t(b->z+k)*w+b->x,b->w);
   if(!std::all_of(row.begin(),row.end(),[](float f){return std::isfinite(f);}))return {};
   a.values.insert(a.values.end(),row.begin(),row.end());
  }
  return a;
 }
 bool ValidFor(std::array<int32_t,4> r)const noexcept{
  const auto b=Plan(fullWidth,fullHeight,r);
  return b&&r==written&&x==b->x&&z==b->z&&width==b->w&&height==b->h&&values.size()==size_t(width)*height;
 }
};
}
