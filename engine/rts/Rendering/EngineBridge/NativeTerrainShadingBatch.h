/* GPL v2 or later. */
#pragma once
#include "Rendering/EngineBridge/NativeTerrainShadingLatest.h"
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <stdexcept>

namespace rendering {
// Sole entry: the original synchronous CReadMap dirty-rect loop. No callbacks
// until the last actual successful, full snapshot has sealed the batch.
class NativeTerrainShadingBatch {
public:
 static bool Enabled()noexcept{
  static const bool enabled=[](){
   const char* v=std::getenv("BAR_NATIVE_TERRAIN_SHADING_CLIP");
   return v&&v[0]=='1'&&!v[1];
  }();return enabled;
 }
 explicit NativeTerrainShadingBatch(const void* actual,unsigned n,bool allow)noexcept
    :previous(active),owner(actual),count(n),allow(allow){
  if(owner&&count&&count<=128&&!previous&&allow)active=this;
  else active=nullptr;
 }
 ~NativeTerrainShadingBatch()noexcept{active=previous;}
 NativeTerrainShadingBatch(const NativeTerrainShadingBatch&)=delete;
 NativeTerrainShadingBatch& operator=(const NativeTerrainShadingBatch&)=delete;
 void Next(unsigned i)noexcept{
  if(active!=this)return;
  if(i>=count||i!=actualPublished||inside){valid=false;}
  index=i;
 }
 class ExactWriter {
 public:
  explicit ExactWriter(const void* source)noexcept:batch(Match(source)){
   if(batch&&batch->inside){batch->valid=false;batch=nullptr;}else if(batch)batch->inside=true;
  }
  ~ExactWriter(){if(batch)batch->inside=false;}
  ExactWriter(const ExactWriter&)=delete;
 private:NativeTerrainShadingBatch* batch;
 };
 static bool ClipAllowed(const void* source)noexcept{
  const auto* b=Match(source);
  return b&&b->allow&&b->valid&&b->inside&&b->count>=3&&b->index>0&&b->index+1<b->count&&b->index==b->actualPublished;
 }
 static NativeTerrainShadingWriteOptions WriteOptions(const void* source)noexcept{
  static const bool detached=[] {
   const char* v=std::getenv("BAR_NATIVE_TERRAIN_SHADING_STANDARD_DETACH");
   return v&&v[0]=='1'&&!v[1];
  }();
  const auto* b=Match(source);
  const bool exact=b&&b->allow&&b->valid&&b->inside&&b->index==b->actualPublished;
  return SelectTerrainShadingWrite(ClipAllowed(source),detached,exact,b?b->index:0,b?b->count:0);
 }
 static void Published(const void* source,bool clip,bool exactFullStandard)noexcept{
  auto* b=Match(source);if(!b||!b->inside)return;
  if(b->actualPublished!=b->index||b->index>=b->count)b->valid=false;
  ++b->actualPublished;
  b->anyClip|=clip;b->lastFull=exactFullStandard;
 }
 void SealBeforeCallbacks()const{
  if(anyClip&&(!valid||inside||actualPublished!=count||!lastFull))
   throw std::logic_error("Compact SMF shading did not seal its last actual write as a full stock source");
 }
private:
 static NativeTerrainShadingBatch* Match(const void* source)noexcept{
  return active&&source&&source==active->owner?active:nullptr;
 }
 static inline thread_local NativeTerrainShadingBatch* active=nullptr;
 NativeTerrainShadingBatch* previous=nullptr;
 const void* owner=nullptr;
 const unsigned count=0;
 const bool allow=false;
 bool valid=true,inside=false,anyClip=false,lastFull=false;
 unsigned index=0,actualPublished=0;
};
}
