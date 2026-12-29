#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <span>
#include <string_view>
// Same local 0,1,2 / 0,2,3 order as ScreenDrawList. The inner edge can
// collapse at a chamfer. A mask covers only the last four, corner quads.
namespace flowOutline89 {
using U=std::uint32_t;
struct Pattern {std::array<U,48> ix{}; U n=0;};
inline constexpr auto lut=[]{
 std::array<Pattern,16> all{};
 for (unsigned m=0;m<16;m++){
  auto& d=all[m];
  for(U i=0;i!=32;i+=4){
   if(!((i==20&&(m&2))||(i==24&&(m&4))))
    for(auto k:{i,i+1,i+2})d.ix[d.n++]=k;
   if(!((i==16&&(m&1))||(i==28&&(m&8))))
    for(auto k:{i,i+2,i+3})d.ix[d.n++]=k;
  }
 }
 return all;
}();
template<class V> inline unsigned pick(const V* v) noexcept {
 static_assert(offsetof(V,x)==0 && offsetof(V,y)==4 && offsetof(V,z)==8 && sizeof(float)==4);
 unsigned mask=0;
 for(unsigned i:{18u,20u,24u,30u})mask|=unsigned(std::memcmp(v+i,v+i+1,12)==0)<<(i/4-4);
 return mask;
}
template<class V> inline std::span<const U> select(const V* v,std::string_view source) noexcept {
 if(!source.ends_with(":1997")||source.find("gui_flowui.lua")==source.npos)return {};
 const auto& p=lut[pick(v)];return {p.ix.data(),p.n};
}
}
