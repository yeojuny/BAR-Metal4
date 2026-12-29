#pragma once
#include <cstddef>
#include <array>
#include <cstring>
#include <cstdint>
#include <span>
#include <string_view>
// Only for the ordinary filled, blended screen UI in this version of FlowUI.
// Unsupported caller, vertex layout or state goes through ScreenDrawList::End.
namespace flowQuads89 {
inline thread_local std::string_view origin;
struct Scope {
 std::string_view saved=origin;
 explicit Scope(std::string_view source) noexcept { origin=source; }
 ~Scope(){origin=saved;}
};
using Index=std::uint32_t;
struct Pattern{std::array<Index,42> index{};unsigned count=0;};
inline constexpr auto table=[]{
 std::array<Pattern,16> all{};
 for(unsigned m=0;m<16;m++){
  auto& p=all[m];
  for(unsigned i=0;i<28;i+=4){
   // The last four quads define the four corners. Drop their first
   // triangle only if its first two projected inputs are identical.
   if(i<12||!(m & (1u<<((i-12)/4))))for(auto a:{i,i+1,i+2})p.index[p.count++]=a;
   for(auto a:{i,i+2,i+3})p.index[p.count++]=a;
  }
 }
 return all;
}();
template<class V>inline unsigned pick(const V* v) noexcept {
 unsigned m=0;
 for(unsigned j=0;j<4;++j){
  const auto a=v+12+j*4;
  if(std::memcmp(a,a+1,3*sizeof(float))==0)m|=1u<<j;
 }
 return m;
}
template<class V>inline std::span<const Index> select(const V* v,bool solid,bool rgba) noexcept {
 if(!((solid && origin.ends_with(":305")) || (rgba && origin.ends_with(":715"))) ||
    origin.find("gui_flowui.lua")==origin.npos)return {};
 static_assert(offsetof(V,x)==0 && offsetof(V,y)==4 && offsetof(V,z)==8);
 const auto& t=table[pick(v)];
 return {t.index.data(),t.count};
}
}
