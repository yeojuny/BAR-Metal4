#pragma once
#include "NativeExactWorldLine.h"
#include <array>
#include <atomic>
#include <cstdlib>
namespace rendering::selectedSonarGroupQA {
inline bool Enabled() {
 static const bool enabled=[] {const char* p=std::getenv("BAR_NATIVE_QA_GROUP_SELECTED_WORLD_SONAR");return p&&p[0]=='1'&&!p[1];}();
 return enabled;
}
inline std::array<std::atomic<uint64_t>,16384> sequenceWitness{};
inline void Mark(uint64_t seq) {if(seq)sequenceWitness[seq%sequenceWitness.size()].store(seq,std::memory_order_release);}
inline bool Marked(uint64_t seq) {return seq && sequenceWitness[seq%sequenceWitness.size()].load(std::memory_order_acquire)==seq;}
inline constexpr unsigned MaxRings=128, MinRings=8, MinQuads=8192, MaxQuads=500000;
inline bool Append(exactWorldLine::Packet& into,const exactWorldLine::Packet& from) {
 if(from.quads>MaxQuads-into.quads||from.segments.size()>16384-into.segments.size()||from.spans.size()>16384-into.spans.size())return false;
 const auto baseSeg=uint32_t(into.segments.size()),baseQuad=into.quads;
 uint32_t first=0;
 for(auto x:from.spans){
  if(x.first!=first||!x.count||x.count>from.quads-first||x.segment>=from.segments.size())return false;
  first+=x.count;
 }
 if(first!=from.quads)return false;
 into.segments.insert(into.segments.end(),from.segments.begin(),from.segments.end());
 for(auto x:from.spans){x.first+=baseQuad;x.segment+=baseSeg;into.spans.push_back(x);}
 into.quads+=from.quads;return true;
}
inline bool Eligible(const NativeWorldDrawCommand& d,const NativeWorldDrawCommand& first) {
 if(!Marked(d.sequence)||d.stage!=NativeWorldDrawStage::World||d.primitive!=NativeDrawPrimitive::Lines||
  d.sourcePrimitive!=NativeDrawPrimitive::LineLoop||d.sourceLines||d.vertices.size()!=128||d.indices.size()!=256||
  d.surface.material!=ScreenMaterial::Solid||d.surface.texture||d.surface.secondary.texture||d.surface.splatPainter||
  d.world.stencilTest||d.world.depthClamp||d.world.alphaToCoverage||d.world.lineStipple||d.world.invertColorUnorm8||
  d.world.inheritedClipPlane||!d.world.depthTest||d.world.depthWrite||d.world.cullEnabled||
  d.world!=first.world||d.surface!=first.surface)return false;
 for(unsigned i=0;i<128;++i)if(d.indices[i*2]!=i||d.indices[i*2+1]!=(i+1)%128)return false;
 return true;
}
}
