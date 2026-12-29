/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4CubeTextureSource.h"
#include "TerrainIBLOptical89.h"
#include "System/Log/ILog.h"
#include <cerrno>
#include <cstdio>
#include <fcntl.h>
#include <mutex>
#include <string>
#include <unistd.h>
#include "Metal4CubeCopy206.h"
#include "Rendering/Backend/NativeInitialClearLoad.h"
#include <algorithm>
#include <array>
#include <optional>
#include <new>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <utility>
#include "Metal4CubeStoragePool.inc"
#include "Metal4CPURecoveryCensus.h"
namespace rendering::metal4 {
// BEGIN COMPLETED_CUBE_LEASE_RECEIPTS
// Read wrappers only. Unfinished/borrowed producers and environment face writers
// never enter this cache. Runtime/device identity is confined to one lease.
class CompletedCubeLeaseReceipts {
public:
 struct Key {
  std::shared_ptr<const NativeCUSTextureObject> object;
  std::shared_ptr<const NativeCubeTextureResource> resource;
  uint64_t submission=0;
  uintptr_t sampler=0;
  bool operator==(const Key&)const=default;
 };
private:
 struct Entry {Key key;CUSSourceImage image;};
 std::array<std::optional<Entry>,32> entries;
 size_t count=0;
public:
 const CUSSourceImage* Find(const Key& key)const noexcept {
  for(size_t i=0;i<count;++i)if(entries[i]->key==key)return &entries[i]->image;
  return nullptr;
 }
 void Remember(const Key& key,const CUSSourceImage& image) {
  if(count==entries.size())return;
  try{entries[count].emplace(Entry{key,image});++count;}
  catch(const std::bad_alloc&){/* Optional cache; retain the original result. */}
 }
};
// END COMPLETED_CUBE_LEASE_RECEIPTS
CompletedCubeLeaseReceipts* RuntimeLease::CompletedCubeReads() noexcept {
 try{if(!completedCubeReads)completedCubeReads=std::make_shared<CompletedCubeLeaseReceipts>();}
 catch(const std::bad_alloc&){return nullptr;}
 return completedCubeReads.get();
}
// BEGIN CUBE_LEASE_SAMPLERS
namespace {
enum class CubeSamplerMode { Original, Lazy, FilterStart };

CubeSamplerMode SamplerMode() noexcept {
 static const auto mode = [] {
  const char* value = std::getenv("BAR_NATIVE_TRIAL_CUBE_SAMPLER_COLD_DESCRIPTOR");
  if (value && std::strcmp(value, "1") == 0) return CubeSamplerMode::Lazy;
  if (value && std::strcmp(value, "2") == 0) return CubeSamplerMode::FilterStart;
  return CubeSamplerMode::Original;
 }();
 return mode;
}

// Only instantiated in an instrumented run. The common work counter is kept
// for compatibility; these events measure lookup work and successful creations.
struct CubeSamplerCensus {
 std::atomic<unsigned long long> lookups{0}, comparisons{0}, skippedPrefix{0}, eligiblePrefix{0};
 std::atomic<unsigned long long> hits{0}, adjacentHits{0}, descriptors{0}, states{0};

 ~CubeSamplerCensus() {
  std::fprintf(stderr, "[P01SamplerWork] lookups=%llu comparisons=%llu skipped_prefix=%llu eligible_prefix=%llu hits=%llu adjacent_hits=%llu descriptors=%llu states=%llu\n",
   lookups.load(), comparisons.load(), skippedPrefix.load(), eligiblePrefix.load(), hits.load(), adjacentHits.load(),
   descriptors.load(), states.load());
 }
};
CubeSamplerCensus& SamplerCensus() {
 static CubeSamplerCensus census;
 return census;
}
}

// Every entry retains its validated immutable state for this lease/device.
class CubeLeaseSamplers {
 struct Entry {NativeTextureSampling sampling; __strong id<MTLSamplerState> sampler;};
 static constexpr size_t capacity = 32;
 std::array<std::optional<Entry>,capacity> entries;
 size_t count=0;
 static constexpr size_t absent = capacity;
 size_t firstLinear = absent, firstTrilinear = absent;
 size_t previousCensusHit = absent;

 size_t FirstPossible(unsigned filter) const noexcept {
  // NativeCubeTextureSource::Create selects these two original GL filters.
  // If this filter has never been inserted, all current entries are unequal.
  if (filter == 0x2601) return std::min(count, firstLinear);
  if (filter == 0x2703) return std::min(count, firstTrilinear);
  return 0;
 }
public:
 id<MTLSamplerState> Find(const NativeTextureSampling& sampling, bool indexed, bool census) noexcept {
  const size_t start = indexed ? FirstPossible(sampling.minFilter) : 0;
  size_t slot = start;
  while (slot < count && !(entries[slot]->sampling == sampling)) ++slot;
  const bool hit = slot < count;
  if (census) {
   auto& work = SamplerCensus();
   work.lookups.fetch_add(1, std::memory_order_relaxed);
   work.comparisons.fetch_add(slot - start + size_t(hit), std::memory_order_relaxed);
   work.skippedPrefix.fetch_add(start, std::memory_order_relaxed);
   work.eligiblePrefix.fetch_add(indexed ? start : FirstPossible(sampling.minFilter), std::memory_order_relaxed);
   if (hit) {
    work.hits.fetch_add(1, std::memory_order_relaxed);
    if (previousCensusHit == slot) work.adjacentHits.fetch_add(1, std::memory_order_relaxed);
   }
   previousCensusHit = hit ? slot : absent;
  }
  return hit ? entries[slot]->sampler : nil;
 }
 void Remember(const NativeTextureSampling& sampling,id<MTLSamplerState> sampler,bool trackFilters) {
  if(!sampler||count==entries.size())return;
  entries[count].emplace(Entry{sampling,sampler});
  if (trackFilters) {
   if (sampling.minFilter == 0x2601 && firstLinear == absent) firstLinear = count;
   if (sampling.minFilter == 0x2703 && firstTrilinear == absent) firstTrilinear = count;
  }
  ++count;
 }
};
// END CUBE_LEASE_SAMPLERS
CubeLeaseSamplers* RuntimeLease::CubeSamplers() noexcept {
 try{if(!cubeSamplers)cubeSamplers=std::make_shared<CubeLeaseSamplers>();}
 catch(const std::bad_alloc&){return nullptr;}
 return cubeSamplers.get();
}
namespace {
bool ReuseReflectionCubeContents() {
 static const bool enabled = [] {
  const char* setting = std::getenv("BAR_NATIVE_CUBE_REUSE_UNCHANGED_SUBRESOURCES");
  return setting && std::strcmp(setting, "1") == 0;
 }();
 return enabled;
}

// Tokens identify writes, including partially overwritten faces. Never wrap
// and reuse a token. Zero leaves the subresource unproven.
uint64_t NextCubeWriteStamp() {
 static std::atomic<uint64_t> next{1};
 uint64_t value = next.load(std::memory_order_relaxed);
 while (value != std::numeric_limits<uint64_t>::max()) {
  if (next.compare_exchange_weak(value, value + 1, std::memory_order_relaxed)) return value;
 }
 return 0;
}

struct Resource final:NativeCubeTextureResource {
 std::shared_ptr<CubeStorage> storage;
 mutable bool cpuUploaded=false;
 // A per-version proof stamp; previous versions and pool ownership are unchanged.
 mutable std::atomic<uint64_t> overwriteSubmission206{0};
 mutable std::mutex contentsMutex;
 mutable uint64_t writerSubmission = 0;
 mutable std::shared_ptr<cubedelta220::Contents> pending;
 mutable std::shared_ptr<const cubedelta220::Contents> encoded;

 std::shared_ptr<const cubedelta220::Contents> EncodedContents() const {
  std::lock_guard lock(contentsMutex);
  return encoded;
 }
 void RecordContents(uint64_t submission, std::shared_ptr<cubedelta220::Contents> contents, bool needsFace) const {
  std::lock_guard lock(contentsMutex);
  writerSubmission = submission;
  encoded.reset();
  if (needsFace) pending = std::move(contents);
  else { pending.reset(); encoded = std::move(contents); }
 }
 void FinishContents(const NativeCubeTextureBacking& image, uint64_t submission) const {
  std::lock_guard lock(contentsMutex);
  if (!pending || writerSubmission != submission) {
   storage->InvalidateContents();
   encoded.reset();
   return;
  }
  cubedelta220::SetFaceWrite(*pending, image.sourceFace, NextCubeWriteStamp());
  if (image.regenerateMipmaps) cubedelta220::SetGeneratedMips(*pending, image.levels, NextCubeWriteStamp());
  encoded = std::move(pending);
 }
 void RetireContents(uint64_t submission) const {
  std::lock_guard lock(contentsMutex);
  if (writerSubmission == submission && encoded) storage->RetireContents(encoded);
 }
};
// BEGIN COMPLETED_CUBE_ELIGIBILITY
bool CompletedCubeReadEligible(const NativeCubeTextureBacking& image,const Resource& resource,bool actualSampler) {
 return actualSampler&&image.content!=NativeTextureContent::AllocationOnly&&
  image.completed.load(std::memory_order_acquire)&&!image.prior&&
  (image.kind!=NativeCubeTextureKind::Specular||resource.cpuUploaded);
}
// END COMPLETED_CUBE_ELIGIBILITY
std::shared_ptr<const Resource> Storage(const NativeCubeTextureBacking& image){auto r=std::dynamic_pointer_cast<const Resource>(image.resource);Require(r&&r->storage&&r->storage->texture,"Original cube lacks its actual native allocation");return r;}
// An ordered predecessor is this immutable version's exact successful producer,
// not permission to consume any encoded cube. The runtime verifies its actual
// retirement after N's event, feedback and receipt, before publishing N+1.
void Readable(const NativeCubeTextureBacking& image,uint64_t submission,uint64_t predecessor=0){
 if(predecessor){
  Require(predecessor!=submission&&image.content==NativeTextureContent::ProducerVersion&&
   image.dependenciesSubmission.load(std::memory_order_acquire)==predecessor&&
   image.encodedSubmission.load(std::memory_order_acquire)==predecessor,
   "Ordered cube input lost its exact successfully encoded predecessor");
  return;
 }
 if(image.content==NativeTextureContent::AllocationOnly)return;
 Require(image.completed.load(std::memory_order_acquire)||(submission&&image.encodedSubmission.load(std::memory_order_acquire)==submission),"Original cube content has not executed before this source consumer");
}
void RequireCubePredecessorComplete158(const NativeCubeTextureBacking& image,uint64_t submission,uint64_t predecessor){
 Require(predecessor!=0,"Missing ordered cube predecessor identity");
 Readable(image,submission,predecessor);
 Require(image.completed.load(std::memory_order_acquire),"Ordered cube predecessor did not actually complete before successor submission/retirement");
}
uint64_t OrderCubePredecessor158(RuntimeLease& lease,const std::shared_ptr<const NativeCubeTextureBacking>& image,uint64_t submission){
 Require(image&&submission,"Cube predecessor ordering lacks its actual version/submission");
 if(image->content==NativeTextureContent::AllocationOnly||image->completed.load(std::memory_order_acquire))return 0;
 const auto dependencies=image->dependenciesSubmission.load(std::memory_order_acquire);
 const auto encoded=image->encodedSubmission.load(std::memory_order_acquire);
 if((dependencies&&dependencies!=submission)||(encoded&&encoded!=submission)){
  // A face whose copy began but whose real face/mip producer never finished
  // cannot be borrowed or replayed by a later submission.
  Require(image->content==NativeTextureContent::ProducerVersion&&dependencies&&dependencies==encoded&&
   image->resource&&image->storageGeneration&&image->contentVersion,
   "Cube predecessor has no complete encoded version/storage identity");
  const auto resource=Storage(*image);
  const auto texture=resource->storage->texture;
  const auto event=lease.PendingEventForSource(encoded);
  // The source is the immutable whole cube, including every face and mip it
  // publishes. Shared TexSubImage allocations and texture views stay serial.
  if(event&&image->kind!=NativeCubeTextureKind::Specular&&texture.device==lease.Device()&&
     texture.storageMode==MTLStorageModePrivate&&texture.textureType==MTLTextureTypeCube&&
     texture.sampleCount==1&&texture.arrayLength==1&&texture.width==image->size&&
     texture.height==image->size&&texture.mipmapLevelCount==image->levels&&
     !texture.parentTexture&&!texture.iosurface&&!texture.buffer&&!texture.heap){
   const auto generation=image->storageGeneration,version=image->contentVersion;
   if(lease.OrderGPUReadAfterSubmission(image.get(),encoded,event,
       [image,resource,texture,generation,version,submission,encoded]{
        Require(image->resource==resource&&resource->storage->texture==texture&&
         image->storageGeneration==generation&&image->contentVersion==version,
         "Ordered cube read lost its physical allocation or version");
        RequireCubePredecessorComplete158(*image,submission,encoded);
       },NativePriorRead::Cube))return encoded;
  }
  if(lease.OrderAfterPreviousSubmission(image.get(),[image,submission,encoded]{
   RequireCubePredecessorComplete158(*image,submission,encoded);
  },NativePriorRead::Cube))return encoded;
  // With recording overlap disabled, StageResources still retires N before
  // Begin. Keep the original strict read checks instead of an early CPU wait.
 }
 return 0;
}
bool CubeDependenciesAlreadyEncoded158(const NativeCubeTextureBacking& image,uint64_t submission,uint64_t predecessor){
 if(predecessor){Readable(image,submission,predecessor);return true;}
 if(image.content==NativeTextureContent::AllocationOnly||image.completed.load(std::memory_order_acquire))return true;
 const auto encoded=image.dependenciesSubmission.load(std::memory_order_acquire);
 if(encoded){Require(encoded==submission,"Original cube dependencies belong to another unretired submission");return true;}
 return false;
}
MTLSamplerAddressMode Address(unsigned value){switch(value){case 0x2901:return MTLSamplerAddressModeRepeat;case 0x812F:return MTLSamplerAddressModeClampToEdge;case 0x812D:return MTLSamplerAddressModeClampToBorderColor;default:throw std::runtime_error("Original cube addressing is not represented");}}
id<MTLSamplerState> Sampler(RuntimeLease& lease,const NativeTextureSampling& p){
 Require(!p.compareMode&&p.baseLevel==0&&p.maxLevel>=0&&p.lodBias==0&&p.anisotropy==1,"Original cube sampler requires its actual comparison/base/bias implementation");
 const auto mode = SamplerMode();
 const bool coldDescriptor = mode != CubeSamplerMode::Original;
 const bool indexed = mode == CubeSamplerMode::FilterStart;
 const bool census = cpuRecovery::Enabled();
 auto* cache=lease.CubeSamplers();
 if(coldDescriptor&&cache)if(auto sampler=cache->Find(p,indexed,census)){cpuRecovery::Record(cpuRecovery::P01,false,true,true);lease.Retain(sampler);return sampler;}
 auto* d=[MTLSamplerDescriptor new];d.supportArgumentBuffers=YES;
 if (census && d) SamplerCensus().descriptors.fetch_add(1, std::memory_order_relaxed);
 switch(p.minFilter){case 0x2600:d.minFilter=MTLSamplerMinMagFilterNearest;d.mipFilter=MTLSamplerMipFilterNotMipmapped;break;case 0x2601:d.minFilter=MTLSamplerMinMagFilterLinear;d.mipFilter=MTLSamplerMipFilterNotMipmapped;break;case 0x2700:d.minFilter=MTLSamplerMinMagFilterNearest;d.mipFilter=MTLSamplerMipFilterNearest;break;case 0x2701:d.minFilter=MTLSamplerMinMagFilterLinear;d.mipFilter=MTLSamplerMipFilterNearest;break;case 0x2702:d.minFilter=MTLSamplerMinMagFilterNearest;d.mipFilter=MTLSamplerMipFilterLinear;break;case 0x2703:d.minFilter=MTLSamplerMinMagFilterLinear;d.mipFilter=MTLSamplerMipFilterLinear;break;default:throw std::runtime_error("Original cube minification filter is invalid");}
 Require(p.magFilter==0x2600||p.magFilter==0x2601,"Original cube magnification filter is invalid");d.magFilter=p.magFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;
 d.sAddressMode=Address(p.wrapS);d.tAddressMode=Address(p.wrapT);d.rAddressMode=Address(p.wrapR);d.lodMinClamp=std::max(0.f,p.minLod);d.lodMaxClamp=std::min(float(p.maxLevel),p.maxLod);
 Require(p.borderColor==std::array<float,4>{0,0,0,0}||p.borderColor==std::array<float,4>{0,0,0,1}||p.borderColor==std::array<float,4>{1,1,1,1},"Original cube custom border requires its exact sampler");d.borderColor=p.borderColor[3]==0?MTLSamplerBorderColorTransparentBlack:p.borderColor[0]==1?MTLSamplerBorderColorOpaqueWhite:MTLSamplerBorderColorOpaqueBlack;
 if(!coldDescriptor&&cache)if(auto sampler=cache->Find(p,false,census)){cpuRecovery::Record(cpuRecovery::P01,true,false,true);lease.Retain(sampler);return sampler;}
 cpuRecovery::Record(cpuRecovery::P01,true,false,false);
 auto sampler=[lease.Device()newSamplerStateWithDescriptor:d];Require(sampler,"Cannot allocate original cube sampler");
 if (census) SamplerCensus().states.fetch_add(1, std::memory_order_relaxed);
 if(cache)cache->Remember(p,sampler,indexed || census);
 lease.Retain(sampler);return sampler;
}
}
std::shared_ptr<const NativeCubeTextureResource> AllocateNativeCubeTexture(RuntimeLease& lease,NativeCubeTextureKind kind,uint32_t size,uint32_t levels){
 Require(size&&size<=lease.Capabilities().maxTextureDimension2D&&levels,"Original cube allocation extent differs");uint32_t maximum=1;for(auto n=size;n>1;n/=2)++maximum;Require(levels<=maximum,"Original cube mip extent differs");auto r=std::make_shared<Resource>();
 r->storage=AcquireCubeStorage(lease,kind,size,levels);
 lease.AddAllocation(r->storage->texture);if(r->storage->depth)lease.AddAllocation(r->storage->depth);
 return r;
}
std::shared_ptr<const NativeCubeTextureResource> ReserveNativeCubeTextureForCapture(NativeCubeTextureKind kind,uint32_t size,uint32_t levels)
{
 Require([NSThread isMainThread],"Original cube capture reservation requires the engine main thread");
 const auto& runtime=SharedRuntime();const auto capabilities=runtime.Capabilities();
 Require(capabilities.directMetal4 && capabilities.unifiedMemory && runtime.Device()!=nil,
  "Original cube capture has no supported actual native device");
 auto resource=std::make_shared<Resource>();
 resource->storage=ReserveCubeStorage(runtime,kind,size,levels);
 // cpuUploaded remains false. Original specular bytes are uploaded only by
 // PrepareNativeCubeTexture under the retirement-gated RuntimeLease.
 return resource;
}
id<MTLTexture> NativeCubeTexture(const NativeCubeTextureBacking& image){return Storage(image)->storage->texture;}
id<MTLTexture> NativeCubeDepth(const NativeCubeTextureBacking& image){return Storage(image)->storage->depth;}
void AuthorizeCubeFaceOverwrite206(const NativeCubeTextureBacking& image,
 MTL4RenderPassDescriptor* pass,const NativeWorldAttachmentClear& clear,
 uint64_t sourceFrame,uint64_t submission)
{
 // Fail closed. Preparation has already validated the actual original clear.
 // Generic cube consumers never authorize a discard, and an already encoded
 // dependency keeps its original copy plan.
 if(!submission||!sourceFrame||image.sourceDrawFrame!=sourceFrame||
  image.kind!=NativeCubeTextureKind::Reflection||image.content!=NativeTextureContent::ProducerVersion||
  !image.requiresFaceDraw||image.initialMipmaps||image.sourceFace>=6||!image.prior||
  image.completed.load(std::memory_order_acquire)||image.dependenciesSubmission.load(std::memory_order_acquire)||
  image.encodedSubmission.load(std::memory_order_acquire)||!pass||
  clear.stage!=NativeWorldDrawStage::TerrainReflection||!clear.sequence||
  !(NativeInitialClearDiscardMask(clear,image.size,image.size)&ScreenAttachmentColor))return;
 auto resource=Storage(image);auto attachment=pass.colorAttachments[0];auto texture=resource->storage->texture;
 if(!texture||texture!=attachment.texture||texture==Storage(*image.prior)->storage->texture||
  texture.textureType!=MTLTextureTypeCube||texture.pixelFormat!=MTLPixelFormatRGBA8Unorm||
  texture.width!=image.size||texture.height!=image.size||texture.mipmapLevelCount!=image.levels||
  texture.sampleCount!=1||
  pass.renderTargetWidth!=image.size||pass.renderTargetHeight!=image.size||
  attachment.slice!=image.sourceFace||attachment.level||attachment.depthPlane||attachment.resolveTexture||
  attachment.loadAction!=MTLLoadActionLoad||attachment.storeAction!=MTLStoreActionStore)return;
 resource->overwriteSubmission206.store(submission,std::memory_order_release);
}
// Private, bounded successor witness. It holds only a QA buffer and weak
// original owners, never a source cube/storage or a new completion callback.
namespace terrainibloptic89 {
struct NextState {
 Key producer;
 std::weak_ptr<const NativeCubeTextureBacking> successor;
 uint64_t successorPtr=0,storageGeneration=0,contentVersion=0,context=0,submit=0,draw=0,job=0,request=0,sim=0;
 unsigned face=0,width=0,height=0; Physical color;
 uint64_t rowBytes=0,bytes=0;
 __strong id<MTLBuffer> raw=nil;
 std::mutex stateMutex;
 uint64_t issuedPrepared=0;
 bool readbackStarted=false,readbackEncoded=false,saved=false,failed=false;
};
namespace {
struct ProducerRegistry {
 std::mutex mutex;
 std::optional<Key> producer;
 std::weak_ptr<NextState> ticket;
 bool destinationClaimed=false;
};
ProducerRegistry& Registry(){static ProducerRegistry registry;return registry;}
using U=unsigned long long;
void NextContext(const char* why) noexcept {try{LOG("[TerrainIBLOptical89] event=next_context reason=%s",why);}catch(...) {}}
bool SameSuccessor(const NextState& q,const std::shared_ptr<const NativeCubeTextureBacking>& backing,Physical color,uint64_t context,uint64_t submission) noexcept {
 return backing&&q.successorPtr==Ptr(backing.get())&&!q.successor.owner_before(backing)&&!backing.owner_before(q.successor)&&
  q.storageGeneration==backing->storageGeneration&&q.contentVersion==backing->contentVersion&&q.draw==backing->sourceDrawFrame&&
  q.face==backing->sourceFace&&q.width==backing->size&&q.height==backing->size&&q.color==color&&q.context==context&&q.submit==submission;
}
// Actual preparation may construct multiple wrappers for the SAME incoming
// cube (sourceReflection/sourceFace and actual named image users). Share only
// this private QA buffer for that exact immutable destination/submission, so
// whichever original wrapper emits the genuine copy supplies the witness.
std::shared_ptr<NextState> PrepareNext(RuntimeLease& lease,const std::shared_ptr<const NativeCubeTextureBacking>& backing,
 const std::shared_ptr<const NativeCubeTextureBacking>& actualPrior,id<MTLTexture> source,id<MTLTexture> target,uint64_t submit) noexcept {
 if(!Path()||!backing||!actualPrior||!source||!target||!submit)return {};
 try {
  auto& r=Registry();std::lock_guard lock(r.mutex);
  if(!r.producer||!Valid(*r.producer))return {};
  const Key& key=*r.producer;
  const auto trace=CaptureNativeCPUPhaseContext().job;
  const auto context=Ptr(lease.ContextIdentity());
  const auto sourceRoot=Root(source),targetRoot=Root(target);
  if(!MatchesOwner(key,actualPrior)||sourceRoot!=key.colorRoot||sourceRoot!=Texture(source)||targetRoot!=Texture(target)||
     !targetRoot||targetRoot.ptr==sourceRoot.ptr||targetRoot.id==sourceRoot.id||source.device!=lease.Device()||target.device!=lease.Device()||
     context!=key.context||lease.SourceSubmission()!=submit||submit<=key.submit||!trace.job||!trace.request||trace.draw!=backing->sourceDrawFrame||
     trace.draw<=key.draw||trace.simulation<int64_t(key.sim)||trace.simulation>int64_t(key.sim+8)||
     backing->kind!=NativeCubeTextureKind::Reflection||backing->content!=NativeTextureContent::ProducerVersion||
     !backing->requiresFaceDraw||backing->initialMipmaps||backing->regenerateMipmaps||backing->sourceFace!=(key.face+1)%6||
     backing->storageGeneration!=key.storageGeneration||backing->contentVersion<=key.contentVersion||backing->size!=key.width||
     backing->levels!=actualPrior->levels||source.textureType!=MTLTextureTypeCube||target.textureType!=MTLTextureTypeCube||
     source.pixelFormat!=MTLPixelFormatRGBA8Unorm||target.pixelFormat!=MTLPixelFormatRGBA8Unorm||source.sampleCount!=1||target.sampleCount!=1||
     source.width!=key.width||source.height!=key.height||target.width!=key.width||target.height!=key.height||
     source.mipmapLevelCount!=backing->levels||target.mipmapLevelCount!=backing->levels||source.framebufferOnly||target.framebufferOnly||
     source.storageMode!=MTLStorageModePrivate||target.storageMode!=MTLStorageModePrivate||source.iosurface||target.iosurface||source.buffer||target.buffer)return {};
  if(auto existing=r.ticket.lock())return SameSuccessor(*existing,backing,targetRoot,context,submit)?existing:nullptr;
  // Never retry a discarded/failed proof or start a different destination.
  if(r.destinationClaimed)return {};r.destinationClaimed=true;
  const uint64_t row=uint64_t(key.width)*4,bytes=row*key.height;
  if(!row||row%256||!bytes||bytes>lease.Device().maxBufferLength||bytes>PhysicalCap){NextContext("extent");return {};}
  auto device=lease.Device();const auto recommended=device.recommendedMaxWorkingSetSize;const auto used=device.currentAllocatedSize;
  if(!recommended||used>recommended-recommended/10||bytes>recommended-used){NextContext("physical_budget");return {};}
  auto next=std::make_shared<NextState>();next->producer=key;next->successor=backing;
  next->successorPtr=Ptr(backing.get());next->storageGeneration=backing->storageGeneration;next->contentVersion=backing->contentVersion;
  next->context=context;next->submit=submit;next->draw=trace.draw;next->job=trace.job;next->request=trace.request;next->sim=uint64_t(trace.simulation);
  next->face=backing->sourceFace;next->width=key.width;next->height=key.height;next->color=targetRoot;next->rowBytes=row;next->bytes=bytes;
  next->raw=[device newBufferWithLength:bytes options:MTLResourceStorageModeShared];
  if(!next->raw||!next->raw.contents||next->raw.length!=bytes||!Charge(next->raw.allocatedSize)){NextContext("readback_alloc");return {};}
  std::memset(next->raw.contents,0xa5,size_t(bytes));
  // All QA allocations occur before the original lease commits residency.
  lease.AddAllocation(next->raw);r.ticket=next;return next;
 } catch(...){NextContext("prepare_exception");return {};}
}
// Fail closed, but preserve the stock branch and never force a retained copy.
void NoteNoNextCopy(const std::shared_ptr<NextState>& q,unsigned face,unsigned mip,const char* why) noexcept {
 if(!q||face!=q->producer.face||mip)return;
 try{std::lock_guard lock(q->stateMutex);if(!q->issuedPrepared&&!q->failed){q->failed=true;NextContext(why);}}catch(...) {}
}
// Called ONLY after the exact original copy has been issued, and AFTER the
// existing Preserve and content-cache skip tests. No inference from a hit.
void ObserveNextCopy(const std::shared_ptr<NextState>& q,const void* prepared,const std::shared_ptr<const NativeCubeTextureBacking>& prior,
 const std::shared_ptr<const NativeCubeTextureBacking>& backing,id<MTLTexture> source,id<MTLTexture> target,
 unsigned face,unsigned mip,uint64_t submission) noexcept {
 if(!q||face!=q->producer.face||mip)return;
 try{
  std::lock_guard lock(q->stateMutex);
  const auto trace=CaptureNativeCPUPhaseContext().job;
  if(q->failed||q->issuedPrepared||!prepared||!MatchesOwner(q->producer,prior)||
     prior->encodedSubmission.load(std::memory_order_acquire)!=q->producer.submit||Root(source)!=q->producer.colorRoot||
     !SameSuccessor(*q,backing,Root(target),q->context,submission)||trace.job!=q->job||trace.request!=q->request||trace.draw!=q->draw||trace.simulation!=int64_t(q->sim)){
   q->failed=true;NextContext("copy_identity");return;
  }
  q->issuedPrepared=Ptr(prepared);
 }catch(...){NextContext("copy_exception");}
}
// The existing copy encoder and its original publication have completed
// ENCODING. This private readback reads the just-copied target face ONLY;
// it writes no original cube/depth storage and adds no readiness callback.
void EncodeNextReadback(const std::shared_ptr<NextState>& q,const void* prepared,id<MTL4CommandBuffer> command,id<MTLTexture> target) {
 if(!q)return;id<MTL4ComputeCommandEncoder> encoder=nil;bool attemptedEnd=false;
 try{
  std::lock_guard lock(q->stateMutex);
  if(!q->issuedPrepared||q->issuedPrepared!=Ptr(prepared)||q->failed)return;
  if(q->readbackStarted||!command||!q->raw||Root(target)!=q->color){q->failed=true;NextContext("readback_identity");return;}
  q->readbackStarted=true;
  encoder=[command computeCommandEncoder];if(!encoder){q->failed=true;NextContext("readback_encoder");return;}
  [encoder barrierAfterQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
  [encoder copyFromTexture:target sourceSlice:q->producer.face sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
   sourceSize:MTLSizeMake(q->width,q->height,1) toBuffer:q->raw destinationOffset:0 destinationBytesPerRow:q->rowBytes destinationBytesPerImage:0];
  [encoder barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
  attemptedEnd=true;[encoder endEncoding];encoder=nil;q->readbackEncoded=true;
 }catch(...){if(encoder&&!attemptedEnd){@try{[encoder endEncoding];}@catch(NSException* ignored){(void)ignored;}}try{std::lock_guard lock(q->stateMutex);q->failed=true;}catch(...){}NextContext("readback_exception");throw std::runtime_error("IBL optic QA next readback encode aborted");}
}
// Write exactly once without replacing existing evidence. A short write or
// one missing file cannot qualify; no retries or independent GPU waits.
bool WriteExclusive(const char* basename,const void* value,size_t bytes) noexcept {
 try{
  if(!Path()||!value||!bytes)return false;const std::string path=std::string(Path())+'/'+basename;
  const int fd=open(path.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);if(fd<0)return false;
  const auto* ptr=static_cast<const uint8_t*>(value);size_t done=0;bool ok=true;
  while(done<bytes){const auto n=write(fd,ptr+done,bytes-done);if(n<0&&errno==EINTR)continue;if(n<=0){ok=false;break;}done+=size_t(n);}
  if(close(fd)!=0)ok=false;return ok&&done==bytes;
 }catch(...){return false;}
}
void SaveNext(const std::shared_ptr<NextState>& q,const void* prepared,const std::shared_ptr<const NativeCubeTextureBacking>& image,id<MTLTexture> texture,uint64_t submission) noexcept {
 if(!q)return;
 try{
  std::lock_guard lock(q->stateMutex);
  if(q->failed||q->saved||!q->readbackEncoded||q->issuedPrepared!=Ptr(prepared))return;
  if(!SameSuccessor(*q,image,Root(texture),q->context,submission)||!image->completed.load(std::memory_order_acquire)||
     image->encodedSubmission.load(std::memory_order_acquire)!=submission||!q->raw||!q->raw.contents||q->raw.length!=q->bytes){q->failed=true;NextContext("retire_identity");return;}
  const auto* pixels=static_cast<const uint8_t*>(q->raw.contents);
  if(std::all_of(pixels,pixels+q->bytes,[](uint8_t c){return c==0xa5;})){q->failed=true;NextContext("unwritten_readback");return;}
  // Original owner completion has succeeded at the same writer's real runtime
  // retirement. Report numeric/weak provenance, not a synthetic draw.
  const auto& k=q->producer;char text[4096];
  const int n=std::snprintf(text,sizeof(text),
   "producer_sim\tproducer_draw\tproducer_job\tproducer_request\tproducer_submit\tproducer_context\tproducer_backing\tproducer_storage_generation\tproducer_content_version\tproducer_face\tproducer_width\tproducer_height\tproducer_color_ptr\tproducer_color_resource\tsuccessor_sim\tsuccessor_draw\tsuccessor_job\tsuccessor_request\tsuccessor_submit\tsuccessor_context\tsuccessor_backing\tsuccessor_storage_generation\tsuccessor_content_version\tsuccessor_face\tsuccessor_color_ptr\tsuccessor_color_resource\tcopy_face\tcopy_level\tcopy_issued\treadback_encoded\tretired\trow_bytes\tbytes\n"
   "%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%u\t%u\t%u\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%llu\t%u\t%llu\t%llu\t%u\t0\t1\t1\t1\t%llu\t%llu\n",
   U(k.sim),U(k.draw),U(k.job),U(k.request),U(k.submit),U(k.context),U(k.backingPtr),U(k.storageGeneration),U(k.contentVersion),k.face,k.width,k.height,U(k.colorRoot.ptr),U(k.colorRoot.id),
   U(q->sim),U(q->draw),U(q->job),U(q->request),U(q->submit),U(q->context),U(q->successorPtr),U(q->storageGeneration),U(q->contentVersion),q->face,U(q->color.ptr),U(q->color.id),k.face,U(q->rowBytes),U(q->bytes));
  if(n<=0||size_t(n)>=sizeof(text)||!WriteExclusive("NextColor.bin",pixels,size_t(q->bytes))||!WriteExclusive("next.tsv",text,size_t(n))){q->failed=true;NextContext("write_failure");return;}
  q->saved=true;try{LOG("[TerrainIBLOptical89] event=next_retired producer_draw=%llu producer_submit=%llu successor_draw=%llu successor_submit=%llu face=%u bytes=%llu",U(k.draw),U(k.submit),U(q->draw),U(q->submit),k.face,U(q->bytes));}catch(...){}
 }catch(...){NextContext("retire_exception");}
}
} // private namespace
bool RegisterProducer(const Key& key) noexcept {
 if(!Path()||!Valid(key))return false;
 try{
  auto actual=key.backing.lock(); // temporary only, never stored strongly
  if(!MatchesOwner(key,actual)||Root(NativeCubeTexture(*actual))!=key.colorRoot||Root(NativeCubeDepth(*actual))!=key.depthRoot)return false;
  auto& r=Registry();std::lock_guard lock(r.mutex);if(r.producer)return false;
  r.producer=key;return true;
 }catch(...){return false;}
}
} // terrainibloptic89
struct PreparedCubeTexture::Impl {
 std::shared_ptr<const NativeCubeTextureBacking> image;
 std::shared_ptr<const Resource> storage;
 std::shared_ptr<PreparedCubeTexture> prior;
 __strong id<MTLSamplerState> sampler=nil;
 uint64_t submission=0,predecessor=0;
 bool completion=false;
 std::shared_ptr<terrainibloptic89::NextState> opticalNext; // QA buffer and weak identities only
};
PreparedCubeTexture::PreparedCubeTexture(std::unique_ptr<Impl> p):impl(std::move(p)){}
PreparedCubeTexture::~PreparedCubeTexture()=default;
std::shared_ptr<PreparedCubeTexture> PrepareNativeCubeTexture(RuntimeLease& lease,std::shared_ptr<const NativeCubeTextureBacking> image,const NativeTextureSampling& sampling,uint64_t submission,id<MTLSamplerState> actualSampler){
 Require(image&&submission,"Original cube prepare requires actual storage/submission identity");auto p=std::make_unique<PreparedCubeTexture::Impl>();p->image=std::move(image);p->storage=Storage(*p->image);p->submission=submission;
 RetainCubeStorage(lease,p->storage->storage);
 if(actualSampler){Require(actualSampler.device==lease.Device(),"Original cube sampler belongs to another actual device");lease.Retain(actualSampler);}
 p->sampler=actualSampler?actualSampler:Sampler(lease,sampling);lease.AddAllocation(p->storage->storage->texture);if(p->storage->storage->depth)lease.AddAllocation(p->storage->storage->depth);
 // Specular CPU bytes originate in CreateSpecularFace/Part, not a second
 // equation implementation. Only defined faces are uploaded; other storage
 // retains its original undefined allocation semantics.
 if(p->image->kind==NativeCubeTextureKind::Specular&&!p->storage->cpuUploaded){for(unsigned f=0;f<6;++f)if(const auto& pixels=p->image->specularFaces[f]){Require(pixels->size()==size_t(p->image->size)*p->image->size*4,"Original specular face byte extent differs");[p->storage->storage->texture replaceRegion:MTLRegionMake2D(0,0,p->image->size,p->image->size) mipmapLevel:0 slice:f withBytes:pixels->data() bytesPerRow:size_t(p->image->size)*4 bytesPerImage:0];}p->storage->cpuUploaded=true;p->image->completed.store(true,std::memory_order_release);}
 p->predecessor=OrderCubePredecessor158(lease,p->image,submission);
 // N owns its full dependency/completion graph. A borrowed N version only
 // retains the actual image/storage; it must never republish N's completion.
 if(!p->predecessor&&p->image->prior&&!p->image->completed.load(std::memory_order_acquire))
  p->prior=PrepareNativeCubeTexture(lease,p->image->prior,sampling,submission,actualSampler);
 if(p->prior&&terrainibloptic89::Path())p->opticalNext=terrainibloptic89::PrepareNext(lease,p->image,p->prior->impl->image,
  p->prior->impl->storage->storage->texture,p->storage->storage->texture,submission);
 return std::shared_ptr<PreparedCubeTexture>(new PreparedCubeTexture(std::move(p)));
}
SourceDependencyResult160 PreparedCubeTexture::InspectDependencies160()const{
 return {CubeDependenciesAlreadyEncoded158(*impl->image,impl->submission,impl->predecessor)?
  SourceDependencyWork160::NoCommands:SourceDependencyWork160::CommandsRequired,true};
}
void PreparedCubeTexture::EncodeDependencies(id<MTL4CommandBuffer> command){
 const auto& image=*impl->image;
 if(CubeDependenciesAlreadyEncoded158(image,impl->submission,impl->predecessor))return;
 Require(!image.IsInitialSky(),"Sky reflection sampled before its six original sky faces were encoded");
 Require(command&&impl->prior,"Original cube producer has no source storage dependency");
 impl->prior->EncodeDependencies(command);
 Readable(*impl->prior->impl->image,impl->submission,impl->prior->impl->predecessor);
 auto encoder=[command computeCommandEncoder];Require(encoder,"Cannot encode original cube storage copy");[encoder barrierAfterQueueStages:MTLStageFragment|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 auto source=impl->prior->impl->storage->storage->texture;auto target=impl->storage->storage->texture;Require(source.width==target.width&&source.mipmapLevelCount==target.mipmapLevelCount,"Original cube retained storage extent differs");
 // The new face is cleared before any legal read of this producer version.
 // On regeneration frames FinishReflection overwrites every lower mip before
 // encodedSubmission is published. Other faces/base levels keep their copies.
 const bool overwrite206=impl->storage->overwriteSubmission206.load(std::memory_order_acquire)==impl->submission;
 const bool track = ReuseReflectionCubeContents() && image.kind == NativeCubeTextureKind::Reflection;
 std::shared_ptr<const cubedelta220::Contents> desired, retired;
 std::shared_ptr<cubedelta220::Contents> result;
 if (track) {
  desired = impl->prior->impl->storage->EncodedContents();
  retired = impl->storage->storage->InvalidateContents();
  result = std::make_shared<cubedelta220::Contents>();
 }
 for (unsigned face = 0; face < 6; ++face) {
  for (unsigned mip = 0; mip < target.mipmapLevelCount; ++mip) {
   if (!PreserveCubeSubresource206(face, mip, image.sourceFace, overwrite206, image.regenerateMipmaps)) {
    if(impl->opticalNext)terrainibloptic89::NoteNoNextCopy(impl->opticalNext,face,mip,"stock_not_preserved");continue;
   }
   if (desired) cubedelta220::SetCopied(*result, *desired, face, mip);
   if (retired && desired && cubedelta220::CanSkipCopy(*desired, *retired, face, mip)) {
    if(impl->opticalNext)terrainibloptic89::NoteNoNextCopy(impl->opticalNext,face,mip,"stock_content_skip");continue;
   }
   auto size = std::max(NSUInteger(1),target.width >> mip);
   [encoder copyFromTexture:source sourceSlice:face sourceLevel:mip sourceOrigin:MTLOriginMake(0,0,0)
     sourceSize:MTLSizeMake(size,size,1) toTexture:target destinationSlice:face destinationLevel:mip destinationOrigin:MTLOriginMake(0,0,0)];
   if(impl->opticalNext)terrainibloptic89::ObserveNextCopy(impl->opticalNext,impl.get(),impl->prior->impl->image,impl->image,source,target,face,mip,impl->submission);
  }
 }
 if (image.initialMipmaps || (!image.requiresFaceDraw && image.regenerateMipmaps)) {
  [encoder generateMipmapsForTexture:target];
  if (track) cubedelta220::SetGeneratedMips(*result, image.levels, NextCubeWriteStamp());
 }
 [encoder barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment|MTLStageVertex|MTLStageDispatch visibilityOptions:MTL4VisibilityOptionDevice];
 [encoder endEncoding];
 if (track) impl->storage->RecordContents(impl->submission, std::move(result), image.requiresFaceDraw);
 image.dependenciesSubmission.store(impl->submission,std::memory_order_release);
 if (!image.requiresFaceDraw) image.encodedSubmission.store(impl->submission,std::memory_order_release);
 // Original encoder, content accounting, publication all remain intact.
 if(impl->opticalNext)terrainibloptic89::EncodeNextReadback(impl->opticalNext,impl.get(),command,target);
}
PreparedCubeTexture* PreparedCubeTexture::PendingInitialSky()
{
 const auto& image=*impl->image;
 if(impl->predecessor||image.completed.load(std::memory_order_acquire)||image.encodedSubmission.load(std::memory_order_acquire))return nullptr;
 if(image.IsInitialSky())return this;
 return impl->prior?impl->prior->PendingInitialSky():nullptr;
}
MTL4RenderPassDescriptor* PreparedCubeTexture::InitialSkyPass(unsigned face,MTLClearColor clear)const
{
 const auto& image=*impl->image;
 const auto& storage=*impl->storage->storage;
 Require(image.IsInitialSky()&&image.prior&&image.prior->content==NativeTextureContent::AllocationOnly&&
  !impl->predecessor&&!image.completed.load()&&!image.dependenciesSubmission.load()&&!image.encodedSubmission.load()&&
  face<6&&image.levels==1&&storage.texture.textureType==MTLTextureTypeCube&&storage.texture.mipmapLevelCount==1&&
  storage.texture.width==image.size&&storage.texture.height==image.size&&storage.depth&&storage.depth.width==image.size,
  "Invalid initial sky reflection target, face or producer state");
 auto* pass=[MTL4RenderPassDescriptor new];
 auto color=pass.colorAttachments[0];
 color.texture=storage.texture;color.slice=face;color.loadAction=MTLLoadActionClear;color.clearColor=clear;color.storeAction=MTLStoreActionStore;
 pass.depthAttachment.texture=storage.depth;pass.depthAttachment.loadAction=MTLLoadActionClear;
 pass.depthAttachment.clearDepth=1;pass.depthAttachment.storeAction=MTLStoreActionDontCare;
 pass.renderTargetWidth=pass.renderTargetHeight=image.size;
 return pass;
}
void PreparedCubeTexture::FinishInitialSky(id<MTL4CommandBuffer> command,unsigned faces)
{
 const auto& image=*impl->image;
 Require(command&&image.IsInitialSky()&&faces==0x3f&&!impl->predecessor&&!image.dependenciesSubmission.load()&&
  !image.encodedSubmission.load(),"Initial sky publication requires six stored independent faces");
 // Each render encoder has emitted its fragment-to-reader barrier and ended.
 // No prior image copy is needed: this complete producer overwrote every slice.
 image.dependenciesSubmission.store(impl->submission,std::memory_order_release);
 image.encodedSubmission.store(impl->submission,std::memory_order_release);
}
void PreparedCubeTexture::FinishReflection(id<MTL4CommandBuffer> command){
 const auto& image=*impl->image;Require(command&&!impl->predecessor&&image.requiresFaceDraw&&image.dependenciesSubmission.load(std::memory_order_acquire)==impl->submission&&!image.encodedSubmission.load(),"Original named cube face completion precedes its actual dependencies or is duplicated");
 auto encoder=[command computeCommandEncoder];Require(encoder,"Cannot finish original named cube face");[encoder barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];if(image.regenerateMipmaps)[encoder generateMipmapsForTexture:impl->storage->storage->texture];[encoder barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment|MTLStageVertex|MTLStageDispatch visibilityOptions:MTL4VisibilityOptionDevice];[encoder endEncoding];
 if (ReuseReflectionCubeContents() && image.kind == NativeCubeTextureKind::Reflection)
  impl->storage->FinishContents(image, impl->submission);
 image.encodedSubmission.store(impl->submission,std::memory_order_release);
}
void PreparedCubeTexture::DidComplete(){
 if(impl->completion)return;
 const auto& image=*impl->image;
 if(impl->predecessor){
  RequireCubePredecessorComplete158(image,impl->submission,impl->predecessor);
  impl->completion=true;return; // Local receipt only; N owns image completion/prior release.
 }
 Readable(image,impl->submission);
 if(impl->prior)impl->prior->DidComplete();
 if (ReuseReflectionCubeContents() && image.kind == NativeCubeTextureKind::Reflection &&
     image.encodedSubmission.load(std::memory_order_acquire) == impl->submission)
  impl->storage->RetireContents(impl->submission);
 if(image.content==NativeTextureContent::ProducerVersion)image.completed.store(true,std::memory_order_release);
 image.prior.reset();impl->completion=true;
 if(impl->opticalNext)terrainibloptic89::SaveNext(impl->opticalNext,impl.get(),impl->image,impl->storage->storage->texture,impl->submission);
}
CUSSourceImage PreparedCubeTexture::Image()const {
 CUSSourceImage out;out.texture=impl->storage->storage->texture;out.sampler=impl->sampler;out.owner=impl->image;auto image=impl->image;auto submission=impl->submission,predecessor=impl->predecessor;out.requireReadable=[image,submission,predecessor]{Readable(*image,submission,predecessor);};return out;
}
CUSSourceImage ResolveNativeCubeTexture(RuntimeLease& lease,const NativeCUSTextureBinding& binding,uint64_t submission,id<MTLSamplerState> actualSampler){
 Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object&&binding.object->target==NativeCUSTextureTarget::Cube,"Original cube binding is not an actual named cube");
 auto image=std::dynamic_pointer_cast<const NativeCubeTextureBacking>(binding.object->backing);
 Require(bool(image),"Original cube binding has another real producer");
 Require(submission,"Original cube prepare requires actual storage/submission identity");
 auto resource=Storage(*image);
 // Do not promote a producer/upload to eligibility during this call. Its first
 // preparation/completion remains original, and all subsequent calls recheck.
 const bool eligible=CompletedCubeReadEligible(*image,*resource,actualSampler!=nil);
 auto* receipts=eligible?lease.CompletedCubeReads():nullptr;
 const CompletedCubeLeaseReceipts::Key key{binding.object,resource,submission,
  reinterpret_cast<uintptr_t>((__bridge void*)actualSampler)};
 if(receipts)if(const auto* cached=receipts->Find(key)){
  // Preserve every original per-consumer storage pin, device validation,
  // sampler retention and allocation registration even when sharing wrappers.
  RetainCubeStorage(lease,resource->storage);
  Require(actualSampler.device==lease.Device(),"Original cube sampler belongs to another actual device");
  lease.Retain(actualSampler);
  lease.AddAllocation(resource->storage->texture);
  if(resource->storage->depth)lease.AddAllocation(resource->storage->depth);
  return *cached;
 }
 auto prepared=PrepareNativeCubeTexture(lease,std::move(image),binding.object->sampling,submission,actualSampler);
 auto out=prepared->Image();out.owner=prepared;
 out.encodeDependencies=[prepared](id<MTL4CommandBuffer> command){prepared->EncodeDependencies(command);};
 out.didComplete=[prepared]{prepared->DidComplete();};
 out.dependencyQuery160={prepared.get(),[](const void* context){return static_cast<const PreparedCubeTexture*>(context)->InspectDependencies160();}};
 if(receipts)receipts->Remember(key,out);
 return out;
}
} // namespace rendering::metal4
