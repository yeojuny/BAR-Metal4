// Fresh chunks by default; optional bounded pool requires prepared-owner tokens.
#include "Rendering/Metal4/Metal4SharedUploadPool.h"
#include "TerrainUniformRetired89.h"
#include <algorithm>
#include <cstddef>
#include <cstring>
#include <limits>
#include <optional>
namespace rendering::metal4 {
class TerrainUniformBatch {
public:
 static constexpr std::size_t Alignment=256, ChunkBytes=256u*1024u;
 struct Slice { __strong id<MTLBuffer> buffer=nil; std::size_t offset=0; };
 TerrainUniformBatch(RuntimeLease& value,std::size_t count,std::size_t size,unsigned firstCounter=9,ScreenUploadPool* pool=nullptr,std::vector<std::shared_ptr<ScreenUploadStorage>>* owners=nullptr,terrainuniform89::Observation* observer=nullptr,terrainuniform89::PayloadProof* witness=nullptr)
  :lease(value),pool(pool),owners(owners),observer(observer),witness(witness),initial(count),remaining(count),length(size),counterBase(firstCounter) {
  Require(length>0&&length<=lease.Device().maxBufferLength,"Terrain uniform exceeds actual device buffer bounds");
  if(length<=std::numeric_limits<std::size_t>::max()-(Alignment-1))stride=(length+Alignment-1)&~(Alignment-1);
 }
 ~TerrainUniformBatch(){if(observer&&observer->Observing())observer->CloseBatch(initial,remaining,length);}
 Slice Upload(const void* data,std::size_t size) {
  Require(data&&size==length&&remaining,"Terrain uniform batch exceeded its original payload/count");
  CountPreparationTrace(counterBase,1);CountPreparationTrace(counterBase+2,length);
  const auto limit=std::min(ChunkBytes,std::size_t(lease.Device().maxBufferLength));
  if(!stride||stride>limit) {
   // Preserve valid oversized payloads; batching never imposes a draw limit.
   auto single=[lease.Device()newBufferWithBytes:data length:length options:MTLResourceStorageModeShared];
   Require(single!=nil,"Cannot retain actual original terrain uniforms");
   lease.AddAllocation(single);CountPreparationTrace(counterBase+1,1);if(witness)witness->Record(data,size,single,0,terrainuniform89::ChunkEvidence{});--remaining;return {single,0};
  }
  if(!available) {
   available=std::min(remaining,limit/stride);offset=0;
   const bool observe=observer&&observer->Observing();
   auto observed=observe?observer->BeginChunk(available*stride,stride,remaining,available,pool,owners):terrainuniform89::ChunkStamp{};
   bool admitted=false,caught=false;
   if(observer&&observer->LocalEnabled()){
    // New role-local pool only. If a token or its owner append cannot be
    // allocated, release the temporary token and perform the original fresh
    // allocation in this SAME chunk; never retry Upload after slice state.
    try{
     auto token=pool&&owners?pool->Acquire(lease.Device(),available*stride):nullptr;
     if(token){chunk=token->buffer;owners->push_back(std::move(token));admitted=true;}
    }catch(const std::bad_alloc&){caught=true;}
     catch(const std::length_error&){caught=true;}
    if(!admitted)chunk=[lease.Device()newBufferWithLength:available*stride options:MTLResourceStorageModeShared];
   }else{
    // Preserve the exact original broad pool and fresh fallback semantics.
    auto token=pool&&owners?pool->Acquire(lease.Device(),available*stride):nullptr;
    if(token){chunk=token->buffer;owners->push_back(std::move(token));admitted=true;}
    else chunk=[lease.Device()newBufferWithLength:available*stride options:MTLResourceStorageModeShared];
   }
   Require(chunk!=nil&&chunk.contents!=nullptr,"Cannot retain shared terrain uniform batch");
   chunk.label=@"Original terrain uniforms, distinct aligned draw slices";
   lease.AddAllocation(chunk);CountPreparationTrace(counterBase+1,1);
   if(observe){auto result=observer->FinishChunk(observed,chunk,pool,owners,admitted,caught);if(witness)chunkEvidence.emplace(result);}
  }
  Require(offset<=chunk.length&&length<=chunk.length-offset,"Terrain uniform slice exceeds its retained buffer");
  std::memcpy(static_cast<std::byte*>(chunk.contents)+offset,data,length);
  if(witness){if(chunkEvidence)witness->Record(data,size,chunk,offset,*chunkEvidence);else witness->Record(data,size,chunk,offset,terrainuniform89::ChunkEvidence{});}
  Slice result{chunk,offset};offset+=stride;--available;--remaining;return result;
 }
private:
 RuntimeLease& lease;
 ScreenUploadPool* pool=nullptr;
 std::vector<std::shared_ptr<ScreenUploadStorage>>* owners=nullptr;
 terrainuniform89::Observation* observer=nullptr;
 terrainuniform89::PayloadProof* witness=nullptr;
 std::size_t initial=0,remaining=0,length=0,stride=0,available=0,offset=0;
 unsigned counterBase=9;
 std::optional<terrainuniform89::ChunkEvidence> chunkEvidence;
 __strong id<MTLBuffer> chunk=nil;
};
} // namespace rendering::metal4
