/* Scratch proof; context from Spring GPL v2 or later, see LICENSE.html. */
#pragma once
#include "Rendering/Backend/NativeSourceLineData133.h"
#include <cstdint>
#include <memory>
#include <limits>

namespace rendering::metal4::empAdjacent87 {
struct Batch {
 std::shared_ptr<const NativeSourceLineInput133> input;
 size_t end=0;
 uint64_t lastSequence=0;
};
// Plain world source lines with no lifetime/status or side-effectful inputs.
// This is an exact-state predicate, not a ring-count threshold.
inline bool IsSource(const NativeWorldDrawCommand& c){
 const auto& s=c.surface;const auto& q=c.sourceLines;
 return c.stage==NativeWorldDrawStage::PreUnit&&c.primitive==NativeDrawPrimitive::Lines&&
  c.sourcePrimitive==NativeDrawPrimitive::LineLoop&&q&&q->sourceKind==0&&!q->connectedStipple&&
  q->transforms.size()==1&&!q->segments.empty()&&!q->vertices.empty()&&
  c.vertices.empty()&&c.indices.empty()&&
  s.material==ScreenMaterial::Solid&&!s.texture&&!s.secondary.texture&&!s.alphaTest.enabled&&!s.alphaToCoverage&&
  !s.pointDisk&&!s.attachmentClear&&!s.terraformCapture&&!s.diffusePainter&&!s.splatPainter&&!s.decalCapture&&
  !s.deferredVisualizer&&!s.minimapBackground&&c.world.depthTest&&!c.world.depthWrite&&!c.world.stencilTest&&
  !c.world.lineStipple&&!c.world.inheritedClipPlane&&!c.world.alphaToCoverage&&!c.world.invertColorUnorm8&&
  !c.originalShadowInput&&!c.easyFacing&&!c.squadHull&&!c.terraformOverlay&&!c.losView&&!c.waterOverlay&&
  !c.unitEffect&&!c.unitGlass&&!c.distortion&&!c.objectSpotlight&&!c.grass&&!c.resourceSpots&&!c.sensorLOS&&!c.reclaimField;
}
inline bool AdjacentTo(const NativeWorldDrawCommand& next,const NativeWorldDrawCommand& prev,
 const NativeWorldDrawCommand& anchor){
 return next.sequence>prev.sequence&&next.sequence-prev.sequence==1&&IsSource(next)&&next.surface==anchor.surface&&
  next.world==anchor.world;
}
// Match the existing non-prefix SourceLinesGPU133 allocation, using its 256 B alignment.
// Four-million bound and the device byte length are source/device correctness limits.
inline bool Fits(size_t v,size_t s,size_t t,size_t maxBytes){
 constexpr size_t sourceLimit=4u*1024u*1024u;
 if(v>sourceLimit||s>sourceLimit||t>sourceLimit)return false;
 static_assert(std::numeric_limits<size_t>::max()>UINT32_MAX);
 const auto a=[](size_t n){return (n+255)&~size_t(255);};
 const size_t seg=a(v*sizeof(NativeWorldDrawVertex));
 const size_t xform=a(seg+s*sizeof(NativeSourceLineSegment133));
 const size_t raster=a(xform+t*sizeof(NativeSourceLineTransform133));
 const size_t surface=a(raster+48);
 const size_t tail=a(surface+96);
 return tail+16<=maxBytes;
}
template<class Frame>
Batch Make(const Frame& frame,size_t i,size_t maxBytes){
 const auto& a=frame.At(i);
 if(!IsSource(a))return {};
 size_t j=i+1,v=a.sourceLines->vertices.size(),s=a.sourceLines->segments.size(),t=1;
 if(!Fits(v,s,t,maxBytes))return {};
 while(j<frame.size()){
  const auto& b=frame.At(j);
  if(!AdjacentTo(b,frame.At(j-1),a))break;
  const auto& q=*b.sourceLines;
  if(!Fits(v+q.vertices.size(),s+q.segments.size(),t+1,maxBytes))break;
  v+=q.vertices.size();s+=q.segments.size();++t;++j;
 }
 // A singleton is already the existing one encoded draw; there is no merge.
 if(j==i+1)return {};
 auto out=std::make_shared<NativeSourceLineInput133>();
 out->vertices.reserve(v);out->segments.reserve(s);out->transforms.reserve(t);
 for(size_t k=i;k<j;k++){
  const auto& in=*frame.At(k).sourceLines;
  const uint32_t vb=out->vertices.size(),tb=out->transforms.size();
  out->vertices.insert(out->vertices.end(),in.vertices.begin(),in.vertices.end());
  out->transforms.insert(out->transforms.end(),in.transforms.begin(),in.transforms.end());
  for(auto sg:in.segments){sg.a+=vb;sg.b+=vb;sg.transform+=tb;out->segments.push_back(sg);}
 }
 return {std::move(out),j,frame.At(j-1).sequence};
}
}
