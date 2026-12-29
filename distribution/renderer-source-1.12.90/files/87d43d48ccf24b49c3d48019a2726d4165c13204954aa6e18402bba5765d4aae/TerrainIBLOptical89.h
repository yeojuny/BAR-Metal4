/* Private, optional actual IBL-face optical observer. No public class ABI. */
#pragma once
#include "Rendering/Metal4/Metal4CubeTextureSource.h"
#include "Rendering/Backend/NativeCPUPhaseTrace.h"
#include <Metal/Metal.h>
#include <atomic>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <vector>
namespace rendering::metal4::terrainibloptic89 {
inline uint64_t Ptr(id value) noexcept { return reinterpret_cast<uintptr_t>((__bridge void*)value); }
inline uint64_t Ptr(const void* value) noexcept { return reinterpret_cast<uintptr_t>(value); }
struct Physical {
 uint64_t ptr=0,id=0;
 bool operator==(const Physical&) const=default;
 explicit operator bool() const noexcept {return ptr&&id;}
};
inline Physical Texture(id<MTLTexture> texture) noexcept {
 return {Ptr(texture),texture?texture.gpuResourceID._impl:0};
}
inline Physical Root(id<MTLTexture> texture) noexcept {
 for(unsigned i=0;i<16&&texture;++i){auto parent=texture.parentTexture;if(!parent)return Texture(texture);texture=parent;}
 return {};
}
inline const char* Path() noexcept {
 static const char* path=[] {const char* p=std::getenv("BAR_QA_TERRAIN_IBL_OPTIC89_DIR");return p&&p[0]=='/'&&std::strlen(p)<=1024?p:nullptr;}();
 return path;
}
inline constexpr uint64_t PhysicalCap=1024ULL*1024*1024;
inline std::atomic<uint64_t> chargedBytes{0};
inline bool Charge(uint64_t bytes) noexcept {
 if(!bytes)return false;
 auto prior=chargedBytes.load(std::memory_order_relaxed);
 do {if(prior>PhysicalCap||bytes>PhysicalCap-prior)return false;}
 while(!chargedBytes.compare_exchange_weak(prior,prior+bytes,std::memory_order_relaxed));
 return true;
}
// The caller invokes this only AFTER it has established a positive, actual
// selected reflection source. No face/camera/cadence is forced by the observer.
inline bool Claim(uint64_t sim,unsigned face) noexcept {
 if(!Path()||face!=3||sim<315||sim>325)return false;
 static std::atomic<bool> used{false};return !used.exchange(true,std::memory_order_relaxed);
}
struct Key {
 uint64_t sim=0,draw=0,job=0,request=0,submit=0,context=0,backingPtr=0,storageGeneration=0,contentVersion=0;
 unsigned face=0,width=0,height=0;
 Physical colorRoot,depthRoot;
 std::weak_ptr<const NativeCubeTextureBacking> backing;
};
inline bool Valid(const Key& k) noexcept {
 return k.sim>=315&&k.sim<=325&&k.draw&&k.job&&k.request&&k.submit&&k.context&&k.backingPtr&&k.storageGeneration&&k.contentVersion&&
  k.face==3&&k.width&&k.height==k.width&&k.width<=4096&&k.colorRoot&&k.depthRoot&&
  k.colorRoot.ptr!=k.depthRoot.ptr&&k.colorRoot.id!=k.depthRoot.id&&!k.backing.expired();
}
inline bool MatchesOwner(const Key& key,const std::shared_ptr<const NativeCubeTextureBacking>& owner) noexcept {
 return owner&&key.backingPtr==Ptr(owner.get())&&!key.backing.owner_before(owner)&&!owner.owner_before(key.backing)&&
  key.storageGeneration==owner->storageGeneration&&key.contentVersion==owner->contentVersion&&
  key.draw==owner->sourceDrawFrame&&key.face==owner->sourceFace&&key.width==owner->size&&key.height==owner->size&&
  owner->kind==NativeCubeTextureKind::Reflection&&owner->content==NativeTextureContent::ProducerVersion&&owner->requiresFaceDraw&&!owner->initialMipmaps&&!owner->regenerateMipmaps;
}
struct Bridge {
 void* self=nullptr;
 bool (*configure)(void*,MTL4RenderPassDescriptor*,const std::vector<uint64_t>&)=nullptr;
 bool (*seed)(void*,id<MTL4CommandBuffer>,MTL4RenderPassDescriptor*)=nullptr;
 bool (*finish)(void*,id<MTL4CommandBuffer>,MTL4RenderPassDescriptor*)=nullptr;
 explicit operator bool() const noexcept {return self!=nullptr;}
 void Reject() noexcept {*this={};}
 bool Configure(MTL4RenderPassDescriptor* pass,const std::vector<uint64_t>& order) const {
  return self&&configure&&configure(self,pass,order);
 }
 bool Seed(id<MTL4CommandBuffer> command,MTL4RenderPassDescriptor* pass) const {
  return self&&seed&&seed(self,command,pass);
 }
 bool Finish(id<MTL4CommandBuffer> command,MTL4RenderPassDescriptor* pass) const {
  return self&&finish&&finish(self,command,pass);
 }
};
struct Request {Bridge* output=nullptr;Key key;};
inline thread_local const Request* current=nullptr;
struct Scope {
 const Request* prior=nullptr;Request request;
 Scope(bool selected,Bridge& output,RuntimeLease& lease,const std::shared_ptr<const NativeCubeTextureBacking>& backing,
       MTL4RenderPassDescriptor* pass,uint64_t sim,uint64_t draw,unsigned face) noexcept : prior(current) {
  current=nullptr;
  if(!selected||!Path()||sim<315||sim>325||face!=3||!pass||!backing)return;
  try {
   const auto trace=CaptureNativeCPUPhaseContext().job;
   if(!trace.job||!trace.request||trace.draw!=draw||trace.simulation!=int64_t(sim)||
      !lease.SourceSubmission()||!lease.ContextIdentity()||backing->sourceDrawFrame!=draw||backing->sourceFace!=face||
      backing->kind!=NativeCubeTextureKind::Reflection||backing->content!=NativeTextureContent::ProducerVersion||!backing->requiresFaceDraw||backing->initialMipmaps||backing->regenerateMipmaps)return;
   const auto color=pass.colorAttachments[0];const auto depth=pass.depthAttachment;
   id<MTLTexture> ct=color.texture,dt=depth.texture;
   if(!ct||!dt||ct!=NativeCubeTexture(*backing)||dt!=NativeCubeDepth(*backing)||
      ct.device!=lease.Device()||dt.device!=lease.Device()||ct.textureType!=MTLTextureTypeCube||dt.textureType!=MTLTextureType2D||
      ct.pixelFormat!=MTLPixelFormatRGBA8Unorm||dt.pixelFormat!=MTLPixelFormatDepth32Float||ct.sampleCount!=1||dt.sampleCount!=1||
      ct.storageMode!=MTLStorageModePrivate||dt.storageMode!=MTLStorageModePrivate||ct.framebufferOnly||dt.framebufferOnly||
      ct.iosurface||dt.iosurface||ct.buffer||dt.buffer||!(ct.usage&MTLTextureUsageRenderTarget)||!(dt.usage&MTLTextureUsageRenderTarget)||
      color.slice!=face||color.level||color.depthPlane||color.resolveTexture||depth.slice||depth.level||depth.depthPlane||depth.resolveTexture||
      pass.stencilAttachment.texture||color.storeAction!=MTLStoreActionStore||depth.storeAction!=MTLStoreActionStore||
      color.loadAction!=MTLLoadActionLoad||depth.loadAction!=MTLLoadActionLoad||
      !backing->size||backing->size>4096||pass.renderTargetWidth!=backing->size||pass.renderTargetHeight!=backing->size||
      ct.width!=backing->size||ct.height!=backing->size||ct.mipmapLevelCount!=backing->levels||dt.width!=backing->size||dt.height!=backing->size)return;
   for(unsigned i=1;i<8;++i)if(pass.colorAttachments[i].texture)return;
   auto& k=request.key;k.sim=sim;k.draw=draw;k.job=trace.job;k.request=trace.request;k.submit=lease.SourceSubmission();k.context=Ptr(lease.ContextIdentity());
   k.backingPtr=Ptr(backing.get());k.storageGeneration=backing->storageGeneration;k.contentVersion=backing->contentVersion;
   k.face=face;k.width=k.height=backing->size;k.colorRoot=Root(ct);k.depthRoot=Root(dt);k.backing=backing;
   if(!Valid(k)||!MatchesOwner(k,backing)||k.colorRoot!=Texture(ct)||k.depthRoot!=Texture(dt))return;
   request.output=&output;current=&request;
  }catch(...){current=nullptr;}
 }
 ~Scope(){current=prior;}
 Scope(const Scope&)=delete;Scope& operator=(const Scope&)=delete;
};
// Defined only in the private cube implementation. The retained witness is
// weak plus numeric identities; no extra old cube backing or resource owner.
bool RegisterProducer(const Key&) noexcept;
} // namespace rendering::metal4::terrainibloptic89
