/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4ShadowTextureNative.h"
#include <array>
#include <cstdlib>
#include <new>
#include <sys/sysctl.h>
#include <dispatch/dispatch.h>
#include "ShadowExtraPolicy89.h"
#include "API89.h"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <vector>

// Keep the C++ physical owner in the lease's existing completion/poison graph.
@interface M4ShadowStorageLifetime : NSObject {
@public
	std::shared_ptr<const void> owner;
}
@end
@implementation M4ShadowStorageLifetime
@end

namespace rendering::metal4 {
namespace {
struct Resource final:NativeShadowTextureResource {__strong id<MTLTexture> texture=nil;NativeShadowTextureRequest request;};
struct ShadowStoragePool {
	struct Slot {const Runtime* context=nullptr;std::shared_ptr<const Resource> owner;uint64_t bytes=0;};
	std::mutex mutex;
	std::vector<Slot> slots;
	uint64_t bytes=0;
	static constexpr uint64_t MaxBytes=uint64_t{256}<<20;
	static constexpr size_t MaxSlots=8;
};
#include "ShadowExtra89.inc"
ShadowStoragePool& ShadowPool(){static ShadowStoragePool pool;return pool;}
std::shared_ptr<const Resource> AcquireShadowStorage(const Runtime& runtime,const NativeShadowTextureRequest& request,MTLTextureDescriptor* descriptor,bool mainCapture)
{
	auto& pool=ShadowPool();std::lock_guard<std::mutex> lock(pool.mutex);
	const auto* context=&runtime;
 ShadowExtraAttempt89 extra(runtime,request,mainCapture);
	for(const auto& slot:pool.slots){
		const auto& prior=slot.owner->request;
		// The pool must be the ONLY C++ owner: no old logical backing, prepared
		// frame, source history or completion/poison graph may still refer to it.
		if(slot.owner.use_count()==1&&slot.context==context&&slot.owner->texture.device==runtime.Device()&&
			prior.kind==request.kind&&prior.size==request.size&&prior.originalFormat==request.originalFormat&&prior.colored==request.colored)
			return slot.owner;
	}
	if(auto cached=extra.TryReuse(pool,runtime,request,descriptor,false))return cached;
 extra.BeforeAllocation();
 auto resource=std::make_shared<Resource>();resource->request=request;resource->texture=[runtime.Device()newTextureWithDescriptor:descriptor];
	extra.AfterAllocation();
 Require(resource->texture!=nil,"Cannot allocate actual original named shadow storage");
	const uint64_t bytes=resource->texture.allocatedSize;
	if(bytes<=ShadowStoragePool::MaxBytes){
		for(auto it=pool.slots.begin();it!=pool.slots.end()&&
			(pool.slots.size()>=ShadowStoragePool::MaxSlots||pool.bytes>ShadowStoragePool::MaxBytes-bytes);){
			if(it->owner.use_count()==1){pool.bytes-=it->bytes;it=pool.slots.erase(it);}else ++it;
		}
		if(pool.slots.size()<ShadowStoragePool::MaxSlots&&pool.bytes<=ShadowStoragePool::MaxBytes-bytes){
   extra.BeforeBaseInsert(pool.slots.size());pool.slots.push_back({context,resource,bytes});pool.bytes+=bytes;
  }else if(pool.slots.size()<ShadowStoragePool::MaxSlots&&pool.bytes>ShadowStoragePool::MaxBytes-bytes)
   extra.Promote(pool,runtime,request,descriptor,resource,bytes);
	}
	return resource;
}
MTLSamplerAddressMode Address(unsigned v)
{
	switch(v){case 0x2901:return MTLSamplerAddressModeRepeat;case 0x812F:return MTLSamplerAddressModeClampToEdge;
		case 0x812D:return MTLSamplerAddressModeClampToBorderColor;default:throw std::runtime_error("Original shadow addressing has no exact native sampler");}
}
bool Readable(const NativeShadowTextureBacking& backing,uint64_t submission)
{
	return backing.completed.load()||(submission&&backing.encodedSubmission.load()==submission);
}
}
void BindShadowExtraCapture89(uint64_t registryEpoch) noexcept {
 if(auto* s=ShadowExtraState()){std::lock_guard<std::mutex> lock(s->mutex);
  s->Clear();s->context=nullptr;s->registryEpoch=registryEpoch;
  if(s->session==UINT64_MAX||!registryEpoch){s->attached=false;return;}
  ++s->session;s->attached=true;
 }
}
void ClearShadowExtra89(const Runtime* context) noexcept {
 if(auto* s=ShadowExtraState()){std::lock_guard<std::mutex> lock(s->mutex);if(s->context==context)s->Clear();}
}
static std::shared_ptr<const Resource> AllocateShadowStorage(const Runtime& runtime,const NativeShadowTextureRequest& request,bool mainCapture)
{
	Require(request.size&&request.size<=runtime.Capabilities().maxTextureDimension2D,"Original shadow size exceeds actual native allocation bounds");
	MTLPixelFormat format;
	if(request.kind==NativeShadowTextureKind::Depth){
		Require(request.originalFormat==0x81A5||request.originalFormat==0x81A6||request.originalFormat==0x8CAC,
			"Original shadow depth request has no supported native storage mapping");
		// Accepted Apple donor mapping: retain the requested D24 identity while
		// allocating real D32Float. Fixed32 remains unsupported; it has a
		// finer fixed grid near one than binary32 can represent.
		format=request.originalFormat==0x81A5?MTLPixelFormatDepth16Unorm:MTLPixelFormatDepth32Float;
	}else{
		Require(request.originalFormat==(request.colored?0x8051u:0x8229u),"Original shadow RGB8/R8 format differs");
		format=request.colored?MTLPixelFormatRGBA8Unorm:MTLPixelFormatR8Unorm;
	}
	auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:request.size height:request.size mipmapped:NO];
	d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageShaderRead|MTLTextureUsageRenderTarget|MTLTextureUsagePixelFormatView;
	// The validated RGB8/R8 color roots only have same-format RGB1/RRR1 views.
	// Keep the existing view usage for every depth request.
	if(request.kind==NativeShadowTextureKind::Color)
		d.usage=MTLTextureUsageShaderRead|MTLTextureUsageRenderTarget;
	auto resource=AcquireShadowStorage(runtime,request,d,mainCapture);
	Require(resource->texture!=nil,"Cannot allocate actual original named shadow storage");
	return resource;
}
std::shared_ptr<const NativeShadowTextureResource> AllocateNativeShadowTexture(RuntimeLease& lease,const NativeShadowTextureRequest& request)
{
 auto resource=AllocateShadowStorage(*lease.ContextIdentity(),request,false);
 auto lifetime=[M4ShadowStorageLifetime new];lifetime->owner=resource;lease.Retain(lifetime);
 lease.AddAllocation(resource->texture);return resource;
}
std::shared_ptr<const NativeShadowTextureResource> ReserveNativeShadowTextureForCapture(const NativeShadowTextureRequest& request)
{
 Require([NSThread isMainThread],"Original shadow capture reservation requires the engine main thread");
 const auto& runtime=SharedRuntime();const auto capabilities=runtime.Capabilities();
 Require(capabilities.directMetal4 && capabilities.unifiedMemory && runtime.Device()!=nil,
  "Original shadow capture has no supported actual native device");
 // No command allocator, residency set, argument table, texture contents or
 // completion state is touched here. Pool-only use_count==1 excludes every
 // captured, submitted and quarantined source owner. Otherwise use new storage.
 // The actual producer/consumer registers residency and retains its source graph
 // under RuntimeLease before any GPU write; a poisoned runtime still rejects it.
 return AllocateShadowStorage(runtime,request,true);
}
id<MTLTexture> NativeShadowTextureImage(const NativeShadowTextureBacking& backing)
{
	auto resource=std::dynamic_pointer_cast<const Resource>(backing.resource);
	Require(resource&&resource->texture&&resource->request.kind==backing.request.kind&&resource->request.size==backing.request.size&&resource->request.originalFormat==backing.request.originalFormat,
		"Original shadow backing has no matching real native resource");return resource->texture;
}
std::vector<uint8_t> ReadCompletedNativeShadowRGBA(const NativeShadowTextureBacking& backing)
{
	// Caller retains this exact backing throughout. Its production retired
	// on the Metal 4 queue before the readback on this temporary blit queue.
	Require([NSThread isMainThread] && backing.completed.load(std::memory_order_acquire),
		"Cannot read an unfinished Metal shadow map");
	@autoreleasepool {
		auto src = NativeShadowTextureImage(backing);
		const auto format = src.pixelFormat;
		const bool u16 = format == MTLPixelFormatDepth16Unorm;
		const bool f32 = format == MTLPixelFormatDepth32Float;
		const bool r8 = format == MTLPixelFormatR8Unorm;
		const bool rgba = format == MTLPixelFormatRGBA8Unorm;
		Require((u16 || f32 || r8 || rgba) && src.textureType == MTLTextureType2D && src.sampleCount == 1,
			"Unsupported Metal shadow export format");
		const size_t width = src.width, height = src.height;
		const size_t bytesPerPixel = u16 ? 2 : r8 ? 1 : 4;
		const size_t pitch = (width * bytesPerPixel + 255) & ~size_t(255);
		auto buffer = [src.device newBufferWithLength:pitch * height options:MTLResourceStorageModeShared];
		auto queue = [src.device newCommandQueue];
		auto command = [queue commandBuffer];
		auto copy = [command blitCommandEncoder];
		Require(buffer && copy, "Cannot allocate Metal shadow readback");
		[copy copyFromTexture:src sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0)
			sourceSize:MTLSizeMake(width, height, 1) toBuffer:buffer destinationOffset:0
			destinationBytesPerRow:pitch destinationBytesPerImage:pitch * height];
		[copy endEncoding];
		[command commit];
		[command waitUntilCompleted];
		Require(command.status == MTLCommandBufferStatusCompleted, "Metal shadow readback copy failed");
		const auto* raw = static_cast<const uint8_t*>(buffer.contents);
		std::vector<uint8_t> pixels(width * height * 4);
		for (size_t y = 0; y < height; ++y) {
			for (size_t x = 0; x < width; ++x) {
				const auto* in = raw + y * pitch + x * bytesPerPixel;
				auto* out = pixels.data() + (y * width + x) * 4;
				if (rgba) {
					std::memcpy(out, in, 3);
				} else {
					uint8_t gray = in[0];
					if (u16) {
						uint16_t depth;
						std::memcpy(&depth, in, sizeof(depth));
						gray = uint8_t((unsigned(depth) + 128) / 257);
					} else if (f32) {
						float depth;
						std::memcpy(&depth, in, sizeof(depth));
						gray = std::isfinite(depth) ? uint8_t(std::lround(std::clamp(depth, 0.f, 1.f) * 255.f)) : 0;
					}
					out[0] = out[1] = out[2] = gray;
				}
				out[3] = 255;
			}
		}
		return pixels;
	}
}
NativeShadowDepthStorage QueryNativeShadowDepthStorage(const NativeShadowTextureBacking& backing)
{
	Require(backing.request.kind==NativeShadowTextureKind::Depth,"Original shadow depth query received a color owner");
	const auto texture=NativeShadowTextureImage(backing);
	Require(texture.textureType==MTLTextureType2D&&texture.width==backing.request.size&&texture.height==backing.request.size&&texture.sampleCount==1,"Original shadow depth storage differs from its actual allocation");
	NativeShadowDepthStorage result;result.requestedGLInternalFormat=backing.request.originalFormat;result.actualMetalPixelFormat=texture.pixelFormat;
	if(texture.pixelFormat==MTLPixelFormatDepth16Unorm){
		Require(backing.request.originalFormat==0x81A5,"Original D16 storage has another requested depth format");
		result.actualComponentType=NativeShadowDepthComponent::UNorm;result.actualComponentStorageBits=16;result.exactRequestedFixedPointEncoding=true;
	}else{
		Require(texture.pixelFormat==MTLPixelFormatDepth32Float&&(backing.request.originalFormat==0x81A6||backing.request.originalFormat==0x8CAC),"Original shadow request/storage tuple is unsupported");
		result.actualComponentType=NativeShadowDepthComponent::Float;result.actualComponentStorageBits=32;
	}
	return result;
}
bool CheckNativeShadowFramebuffer(const NativeShadowTextureBacking& depth,const NativeShadowTextureBacking& color)
{
	auto d=NativeShadowTextureImage(depth),c=NativeShadowTextureImage(color);
	return depth.request.kind==NativeShadowTextureKind::Depth&&color.request.kind==NativeShadowTextureKind::Color&&d.width==c.width&&d.height==c.height&&d.sampleCount==1&&c.sampleCount==1&&
		(d.pixelFormat==MTLPixelFormatDepth16Unorm||d.pixelFormat==MTLPixelFormatDepth32Float)&&
		c.pixelFormat==(color.request.colored?MTLPixelFormatRGBA8Unorm:MTLPixelFormatR8Unorm);
}
void MarkNativeShadowTextureEncoded(const NativeShadowTextureBacking& backing,uint64_t submission)
{
	Require(submission&&!backing.completed.load(),"Original shadow completion state or submission identity differs");
	uint64_t expected=0;
	Require(backing.encodedSubmission.compare_exchange_strong(expected,submission)||expected==submission,"Original shadow version was encoded by another submission");
 ShadowExtraMark89(backing,submission,false);
}
void CompleteNativeShadowTexture(const NativeShadowTextureBacking& backing)
{
	Require(backing.encodedSubmission.load()!=0,"Cannot complete original shadow content before its real producer executed");backing.completed=true;
 ShadowExtraMark89(backing,backing.encodedSubmission.load(std::memory_order_acquire),true);
}
void EncodeNativeShadowInitialClear(const std::shared_ptr<const NativeShadowTextureBacking>& backing,
	id<MTL4CommandBuffer> command,uint64_t submission)
{
	Require(backing&&command&&submission,"Original shadow initialization has no actual shared command");
	if(Readable(*backing,submission))return;
	Require(backing->operation==NativeShadowTextureOperation::InitialClear,"Original shadow geometry must execute at its source pass, not as a consumer clear");
	// The caller registered this actual allocation during Prepare, before
	// the common lease committed residency. Encoding cannot add resources.
	auto texture=NativeShadowTextureImage(*backing);
	auto p=[MTL4RenderPassDescriptor new];p.renderTargetWidth=p.renderTargetHeight=backing->request.size;
	if(backing->request.kind==NativeShadowTextureKind::Depth){p.depthAttachment.texture=texture;p.depthAttachment.loadAction=MTLLoadActionClear;p.depthAttachment.storeAction=MTLStoreActionStore;p.depthAttachment.clearDepth=1;}
	else {p.colorAttachments[0].texture=texture;p.colorAttachments[0].loadAction=MTLLoadActionClear;p.colorAttachments[0].storeAction=MTLStoreActionStore;p.colorAttachments[0].clearColor=MTLClearColorMake(1,1,1,0);}
	auto e=[command renderCommandEncoderWithDescriptor:p];Require(e!=nil,"Cannot encode original shadow initial clear");
	[e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[e endEncoding];MarkNativeShadowTextureEncoded(*backing,submission);
}
CUSSourceImage ResolveNativeShadowTexture(RuntimeLease& lease,const NativeCUSTextureBinding& binding,uint64_t submission,id<MTLSamplerState> actualSampler)
{
	Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,"Original shadow lookup did not bind a real object");
	auto backing=std::dynamic_pointer_cast<const NativeShadowTextureBacking>(binding.object->backing);Require(bool(backing),"Binding is not the original shadow resource");
	const auto& p=binding.object->sampling;const bool depth=backing->request.kind==NativeShadowTextureKind::Depth;
	id<MTLSamplerState> sampler=actualSampler;
	if(actualSampler)Require(actualSampler.device==lease.Device(),"Original shadow sampler belongs to another actual device");
	else{
	Require(p.baseLevel==0&&p.maxLevel>=0&&p.minLod<=0&&p.maxLod>=0&&p.lodBias==0&&p.anisotropy==1&&
		(p.minFilter==0x2600||p.minFilter==0x2601)&&(p.magFilter==0x2600||p.magFilter==0x2601)&&
		(p.compareMode==0||(depth&&p.compareMode==0x884E&&p.compareFunction==0x0203)),"Original shadow sampling requires an unimplemented exact state");
	Require(p.borderColor==std::array<float,4>{1,1,1,1}||p.borderColor==std::array<float,4>{0,0,0,0}||p.borderColor==std::array<float,4>{0,0,0,1},"Original shadow border color is not representable exactly");
	auto d=[MTLSamplerDescriptor new];d.supportArgumentBuffers=YES;d.minFilter=p.minFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;
	d.magFilter=p.magFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;d.mipFilter=MTLSamplerMipFilterNotMipmapped;
	d.sAddressMode=Address(p.wrapS);d.tAddressMode=Address(p.wrapT);d.rAddressMode=Address(p.wrapR);
	d.borderColor=p.borderColor[3]==0?MTLSamplerBorderColorTransparentBlack:p.borderColor[0]==1?MTLSamplerBorderColorOpaqueWhite:MTLSamplerBorderColorOpaqueBlack;
	d.compareFunction=p.compareMode?MTLCompareFunctionLessEqual:MTLCompareFunctionNever;
	sampler=[lease.Device()newSamplerStateWithDescriptor:d];Require(sampler!=nil,"Cannot create original shadow sampler");
	}
	auto texture=NativeShadowTextureImage(*backing);lease.AddAllocation(texture);lease.Retain(sampler);
	CUSSourceImage out;out.texture=texture;out.sampler=sampler;out.owner=backing;out.flipV=true;out.depthImage=depth;
	if(depth){const auto storage=QueryNativeShadowDepthStorage(*backing);out.clampDepthCompare=storage.requestedGLInternalFormat==0x81A5||storage.requestedGLInternalFormat==0x81A6;}
	if(backing->operation==NativeShadowTextureOperation::InitialClear)
		out.encodeDependencies=[backing,submission](id<MTL4CommandBuffer> command){EncodeNativeShadowInitialClear(backing,command,submission);};
	out.requireReadable=[backing,submission]{Require(Readable(*backing,submission),"Original shadow content has not been encoded in this actual submit or retired earlier");};
	out.didComplete=[backing]{if(backing->encodedSubmission.load())CompleteNativeShadowTexture(*backing);};return out;
}
} // namespace rendering::metal4
