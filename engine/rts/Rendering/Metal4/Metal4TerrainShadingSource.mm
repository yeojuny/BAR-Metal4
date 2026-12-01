/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4TerrainShadingSource.h"
#include "Metal4MiniMapNative.h"
#include "Rendering/EngineBridge/NativeTerrainImagePublication.h"
#include <array>
#include <cstdlib>
#include <vector>
#include <optional>
#include <new>

namespace rendering::metal4 {
namespace {
struct Resource final:NativeTerrainShadingResource {
	__strong id<MTLTexture> texture=nil;
	uint64_t context=0,storage=0,revision=0;
	bool validation=false;
	mutable std::shared_ptr<PreparedMiniMap> plan;
	mutable std::vector<std::shared_ptr<PreparedMiniMap>> prefix;
	mutable std::shared_ptr<const Resource> prior;
	mutable std::shared_ptr<const NativeTerrainShadingBacking> priorSource;
	mutable uint64_t preparedSubmission=0,encodingSubmission=0,encodedSubmission=0;
	mutable bool completed=false;
};
// Another lease can hold an encoded, not-yet-completed named image. Use the
// runtime's normal retirement (including real event and feedback), never
// mutate the prior image or mark the work complete here.
void RetireForeignShadingIfPending(RuntimeLease& lease,const Resource& r,uint64_t submission)
{
	if(!r.completed&&r.encodingSubmission&&r.encodingSubmission!=submission&&lease.PreparingWhilePending())
		lease.RetirePreviousSubmission();
}
void Register(RuntimeLease& lease,const Resource& resource,uint64_t submission)
{
	Require(resource.texture&&submission,"Original shading version lacks its actual output/submission");
	lease.AddAllocation(resource.texture);
	RetireForeignShadingIfPending(lease,resource,submission);
	if(resource.completed)return;
	Require(!resource.encodingSubmission||resource.encodingSubmission==submission,
		"Original shading version belongs to another unretired submission");
	// A pre-Begin cancellation has not written pixels. Its unchanged prepared
	// plan can be re-registered; encoded work is retained and cannot be retried.
	resource.preparedSubmission=submission;
	Require(resource.plan!=nullptr,"Original shading version lost its pending producer");
	for(auto& p:resource.prefix)p->RegisterInfoResources(lease);
	resource.plan->RegisterInfoResources(lease);
	if(resource.prior)Register(lease,*resource.prior,submission);
}
std::shared_ptr<const Resource> Prepare(RuntimeLease& lease,MiniMapGPU& producer,
	const std::shared_ptr<const NativeTerrainShadingBacking>& source,uint64_t context,uint64_t submission,
	bool validation,double& shaderMs)
{
	Require(source&&bool(source->source)!=bool(source->partial)&&(source->partial||source->source->heights)&&source->originalReadMap&&source->originalProgram&&
		source->storageGeneration&&source->contentVersion&&source->originalWriteRevision&&
		source->content==NativeTextureContent::ProducerVersion,"Original shading version has no actual FBO write/input owner");
	if(source->resource){
		auto existing=std::dynamic_pointer_cast<const Resource>(source->resource);
		Require(existing&&existing->context==context&&existing->storage==source->storageGeneration&&existing->revision==source->originalWriteRevision&&existing->validation==validation,
			"Original shading version refers to another context/storage/write");
		Register(lease,*existing,submission);return existing;
	}
	auto resource=std::make_shared<Resource>();resource->context=context;resource->storage=source->storageGeneration;
	resource->validation=validation;
	resource->revision=source->originalWriteRevision;resource->preparedSubmission=submission;
	const auto width=source->partial?source->partial->heights.fullWidth:source->source->heights->width;
	const auto height=source->partial?source->partial->heights.fullHeight:source->source->heights->height;

 // Delayed, unpublished intermediate versions are recipes, not GPU images.
 // Do not update their resource/completion state: an independently held alias
 // can still resolve its exact older image, even later in this same lease.
 std::vector<const NativeTerrainShadingBacking*> inOrder;
 const auto full=[&](const NativeTerrainShadingBacking& node) {
  return node.writtenRect==std::array<int32_t,4>{0,0,int32_t(width),int32_t(height)};
 };
 const auto sameOwner=[&](const NativeTerrainShadingBacking& n) {
  return n.storageGeneration==source->storageGeneration&&n.originalReadMap==source->originalReadMap&&
   n.originalProgram==source->originalProgram&&n.contentVersion&&n.originalWriteRevision&&
   n.content==NativeTextureContent::ProducerVersion&&bool(n.source)!=bool(n.partial)&&(!n.source||n.source->heights)&&
   (n.partial?n.partial->heights.fullWidth:n.source->heights->width)==width&&
   (n.partial?n.partial->heights.fullHeight:n.source->heights->height)==height;
 };
 const char* compact=std::getenv("BAR_NATIVE_TERRAIN_SHADING_FLAT_PROBE");
 if(compact&&std::string_view(compact)=="1") {
  const auto* at=source.get();
  bool valid=false;
  for(unsigned steps=0;steps<4096;++steps){
   if(full(*at)){valid=true;break;}
   // Intermediate full-source allocations are intentionally not coalesced
   // until stock ownership and its input-cache behavior have been audited.
   if(!at->partial||!at->prior)break;
   const auto* p=at->prior.get();
   if(!sameOwner(*p)||p->originalWriteRevision+1!=at->originalWriteRevision)break;
   if(p->resource) {
    auto anchor=std::dynamic_pointer_cast<const Resource>(p->resource);
    if(anchor)RetireForeignShadingIfPending(lease,*anchor,submission);
    if(!anchor||!anchor->completed||anchor->context!=context||anchor->storage!=p->storageGeneration||
        anchor->revision!=p->originalWriteRevision||anchor->validation!=validation)break;
    resource->priorSource=at->prior;
    resource->prior=std::move(anchor);
    Register(lease,*resource->prior,submission);
    valid=true;break;
   }
   inOrder.push_back(p);at=p;
  }
  if(!valid)inOrder.clear();
  else if(!inOrder.empty()||resource->prior||full(*source))goto got_basis;
 }
 if(source->prior){
  Require(source->prior->storageGeneration==source->storageGeneration&&source->prior->originalReadMap==source->originalReadMap&&
   source->prior->originalWriteRevision+1==source->originalWriteRevision,
   "Original partial shading lost its immediately preceding image version");
  resource->priorSource=source->prior;
  resource->prior=Prepare(lease,producer,resource->priorSource,context,submission,validation,shaderMs);
 }
got_basis:
	Require(width&&height&&width<=lease.Capabilities().maxTextureDimension2D&&
		height<=lease.Capabilities().maxTextureDimension2D,"Original shading allocation exceeds actual device extent");
	auto descriptor=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
		width:width height:height mipmapped:NO];
	descriptor.storageMode=MTLStorageModePrivate;descriptor.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite|MTLTextureUsageRenderTarget;
	resource->texture=[lease.Device() newTextureWithDescriptor:descriptor];
	Require(resource->texture!=nil,"Cannot allocate retained original shading image version");lease.AddAllocation(resource->texture);
	// The initial allocation remains undefined outside its actual first write.
	// Subsequent versions inherit the previous output before this exact rect.
	const auto write=[&](const NativeTerrainShadingBacking& n) {
		return n.partial ?
			producer.PrepareShadingPartial(lease,n.partial,resource->texture,n.writtenRect,validation,shaderMs) :
			producer.PrepareShadingImage(lease,n.source,resource->texture,n.writtenRect,validation,shaderMs);
	};
	resource->prefix.reserve(inOrder.size());
	for(auto i=inOrder.rbegin();i!=inOrder.rend();++i)resource->prefix.push_back(write(**i));
	resource->plan=write(*source);
	source->resource=resource;return resource;
}
void Readable(const Resource& resource,uint64_t submission)
{
	Require(resource.completed||(submission&&resource.encodedSubmission==submission),
		"Original partial shading was sampled before its actual prior/copy/write dependencies");
}
void Encode(const Resource& resource,uint64_t submission,id<MTL4CommandBuffer> command)
{
	if(resource.completed)return;
	Require(command&&resource.preparedSubmission==submission,"Original shading dependencies lost their prepared common submission");
	if(resource.encodedSubmission){Require(resource.encodedSubmission==submission,"Original shading dependencies were encoded on another unretired submission");return;}
	Require(!resource.encodingSubmission,"Original shading dependency encoding failed after it began and cannot be replayed");
	resource.encodingSubmission=submission; // Any later exception is post-Begin, never a preparation cancellation.
	if(resource.prior){
		Encode(*resource.prior,submission,command);Readable(*resource.prior,submission);
		const auto prior=resource.prior->texture;const auto target=resource.texture;
		Require(prior.width==target.width&&prior.height==target.height&&prior.pixelFormat==target.pixelFormat,
			"Original partial shading prior allocation differs");
		auto encoder=[command computeCommandEncoder];Require(encoder!=nil,"Cannot preserve the original shading image outside its actual update rectangle");
		[encoder barrierAfterQueueStages:MTLStageFragment|MTLStageVertex|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
		[encoder copyFromTexture:prior sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
			sourceSize:MTLSizeMake(target.width,target.height,1) toTexture:target destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];
		[encoder barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch visibilityOptions:MTL4VisibilityOptionDevice];[encoder endEncoding];
	}
	Require(resource.plan!=nullptr,"Original partial shading has no actual write plan");
	for(auto& p:resource.prefix)p->EncodeDependencies(command);
	resource.plan->EncodeDependencies(command);resource.encodedSubmission=submission;
}
void Complete(const Resource& resource,const NativeTerrainShadingBacking& source,uint64_t submission)
{
	if(resource.completed)return;
	Require(resource.encodedSubmission==submission&&submission,"Original shading completion precedes its actual common write/retirement");
	if(resource.prior){Require(resource.priorSource!=nullptr,"Original shading prior input lifetime was lost");Complete(*resource.prior,*resource.priorSource,submission);}
	Require(resource.plan!=nullptr,"Original shading completion lost its producer owner");
	for(auto& p:resource.prefix)p->DidComplete();
	resource.plan->DidComplete();
	resource.completed=true;
	source.RetirePrior();resource.prior.reset();resource.priorSource.reset();resource.plan.reset();resource.prefix.clear();
}
struct Owner {
	std::shared_ptr<const NativeCUSTextureObject> object;
	std::shared_ptr<const NativeTerrainShadingBacking> source;
	std::shared_ptr<const Resource> resource;
	uint64_t submission=0;
};
}
// BEGIN TERRAIN_SHADING_LEASE_RECEIPTS
class TerrainShadingLeaseReceipts {
public:
 struct Key {
  std::shared_ptr<const NativeCUSTextureObject> object;
  std::shared_ptr<const NativeTerrainShadingBacking> source,priorSource;
  std::shared_ptr<const NativeTerrainShadingResource> resource,prior;
  std::shared_ptr<const void> plan;
  uintptr_t sampler=0,producer=0;
  uint64_t submission=0,prepared=0,encoding=0,encoded=0;
  bool validation=false,completed=false;
  bool operator==(const Key&)const=default;
 };
private:
 struct Entry{Key key;CUSSourceImage image;};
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
  catch(const std::bad_alloc&){/* Reuse is optional; preserve the resolved result. */}
 }
};
// END TERRAIN_SHADING_LEASE_RECEIPTS
TerrainShadingLeaseReceipts* RuntimeLease::TerrainShadingReads() noexcept {
 try{if(!terrainShadingReads)terrainShadingReads=std::make_shared<TerrainShadingLeaseReceipts>();}
 catch(const std::bad_alloc&){return nullptr;}
 return terrainShadingReads.get();
}
CUSSourceImage ResolveNativeTerrainShadingImage(RuntimeLease& lease,MiniMapGPU& producer,
	const NativeCUSTextureBinding& binding,uint64_t submission,id<MTLSamplerState> sampler,bool validation,double& shaderMs)
{
	Require(submission&&sampler&&binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object&&
		binding.object->contextGeneration&&binding.object->target==NativeCUSTextureTarget::Image2D,
		"Original shading bind has no actual named source/sampler/submission");
	auto source=std::dynamic_pointer_cast<const NativeTerrainShadingBacking>(binding.object->backing);
	Require(source&&source->storageGeneration==binding.object->identity&&source->contentVersion&&source->contentVersion<=binding.object->version&&
		binding.object->storage==NativeTextureStorageKnowledge::Published&&!binding.object->image&&
		binding.object->allocation.originalInternalFormat==0x8058&&binding.object->allocation.levels==1&&
		binding.object->allocation.depth==1&&binding.object->allocation.samples==1,
		"Original shading source differs from its actual logical storage/content");
	auto resource=Prepare(lease,producer,source,binding.object->contextGeneration,submission,validation,shaderMs);
	Require(resource->texture.device==lease.Device()&&sampler.device==lease.Device()&&
		resource->texture.width==binding.object->allocation.width&&resource->texture.height==binding.object->allocation.height,
		"Original shading physical extent differs from its actual allocation");
	lease.Retain(sampler);
 // Register/validation and recursive prior preparation above stay per-call.
 // Only the exact completed outer resolution may be reused within this lease.
 auto* receipts=lease.TerrainShadingReads();
 const TerrainShadingLeaseReceipts::Key key{binding.object,source,resource->priorSource,
  resource,resource->prior,resource->plan,reinterpret_cast<uintptr_t>((__bridge void*)sampler),
  reinterpret_cast<uintptr_t>(&producer),submission,resource->preparedSubmission,
  resource->encodingSubmission,resource->encodedSubmission,validation,resource->completed};
 if(receipts)if(const auto* image=receipts->Find(key))return *image;
	auto owner=std::make_shared<Owner>();owner->object=binding.object;owner->source=std::move(source);owner->resource=std::move(resource);owner->submission=submission;
	CUSSourceImage out;out.texture=owner->resource->texture;out.sampler=sampler;out.owner=owner;
	out.encodeDependencies=[owner](id<MTL4CommandBuffer> command){Encode(*owner->resource,owner->submission,command);};
	out.requireReadable=[owner]{Readable(*owner->resource,owner->submission);};
	out.didComplete=[owner]{Complete(*owner->resource,*owner->source,owner->submission);};
 if(receipts)receipts->Remember(key,out);
 return out;
}
}
