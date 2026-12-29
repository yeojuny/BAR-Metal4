#pragma once
#include <array>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <stdexcept>
// Defined after ScreenDrawList.h. Only a single synchronous EndTransformed
// consumes a batch. No pointer into a command list escapes its replay.
namespace rendering::flowRecorded89 {
// Only the literal positions are invariant. The live projection,
 // viewport, inherited colors, UVs and all screen state remain dynamic.
 using Bounds = std::array<double,3>;
 inline bool localBounds(const ScreenVertex* vertices, unsigned count, Bounds& out) noexcept {
  Bounds box{};
  for(unsigned j=0;j<count;++j){
   const auto& v=vertices[j];
   const float xyz[3]={v.x,v.y,v.z};
   for(unsigned k=0;k<3;++k){
    if(!std::isfinite(xyz[k]))return false;
    box[k]=std::max(box[k],std::abs(double(xyz[k])));
   }
  }
  out=box;
  return true;
 }
struct Packet {
 Bounds bounds{};
 std::array<ScreenVertex,32> vertices;
 ScreenTexCoord uv;
 unsigned count=0;
 void set(const ScreenVertex* data,unsigned n,unsigned inherited,const ScreenColor& color,const ScreenTexCoord& coords){
  if((n!=28&&n!=32)||inherited>n)throw std::logic_error("Invalid retained panel bounds");
  std::memcpy(vertices.data(),data,n*sizeof(ScreenVertex));
  for(unsigned i=0;i<inherited;++i)vertices[i].color=color;
  count=n;uv=coords;
 }
};
struct Scope {
 const ScreenDrawList* list;
 const Packet& packet;
 const Scope* prev;
 static inline thread_local const Scope* current=nullptr;
 Scope(const ScreenDrawList& target,const Packet& input):list(&target),packet(input),prev(current){current=input.count?this:nullptr;}
 ~Scope(){current=prev;}
 Scope(const Scope&)=delete;
 Scope& operator=(const Scope&)=delete;
};
template<class V,class T,class F> void append(const Packet& x,V& vertices,T& uv,const F& reserve){
 if(!vertices.empty()||!uv.empty()||(x.count!=28&&x.count!=32))
  throw std::logic_error("Retained panel expects a single empty quad batch");
 reserve(vertices,x.count);reserve(uv,x.count);
 vertices.assign(x.vertices.begin(),x.vertices.begin()+x.count);uv.assign(x.count,x.uv);
}
}
