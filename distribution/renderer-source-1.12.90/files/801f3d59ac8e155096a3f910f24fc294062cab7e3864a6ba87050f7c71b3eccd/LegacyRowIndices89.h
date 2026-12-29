#pragma once
#include <cstdint>
#include <array>
#include <cstddef>
#include <vector>
// Local to the legacy decorative grid. Geometry, order, winding, narrowing
// rules and the owning frame stay unchanged. Never retain a previous view.
namespace rendering::waterRows89 {
inline constexpr unsigned divisions=20, row=2*(divisions+1), maxRows=100;
inline constexpr auto canonical=[]{
 std::array<std::uint32_t,maxRows*(row-2)*3> indices{};
 std::size_t next=0;
 for(unsigned r=0;r<maxRows;r++)for(unsigned col=2;col<row;col++){
  const auto i=r*row+col;
  indices[next++]=i-2+(col&1u);
  indices[next++]=i-1-(col&1u);
  indices[next++]=i;
 }
 return indices;
}();
struct Rows{
 std::size_t first=0;
 bool pending=true;
 void flush(std::vector<std::uint32_t>& ids){
  if(!pending)return;
  ids.assign(canonical.begin(),canonical.begin()+(first/row)*(row-2)*3);
  pending=false;
 }
 void end(std::size_t end,std::vector<std::uint32_t>& ids){
  if(pending&&end==first+row&&end<=maxRows*row){first=end;return;}
  // Recover the accumulated prefix if row width or count ever changes.
  flush(ids);
  for(std::size_t i=first+2;i<end;++i){
   if((i-first)&1)ids.insert(ids.end(),{std::uint32_t(i-1),std::uint32_t(i-2),std::uint32_t(i)});
   else ids.insert(ids.end(),{std::uint32_t(i-2),std::uint32_t(i-1),std::uint32_t(i)});
  }
  first=end;
 }
};
}
