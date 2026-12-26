#pragma once
// Private, lexical handshake between the original World provider and its
// actual TerrainSourceGPU invocation. No public data layout, persistent cache,
// cross-frame source, or additional GPU work.
#include "Rendering/Metal4/Metal4TerrainSourceGPU.h"
#include <array>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <memory>
namespace rendering::metal4::terraintransport89 {
inline bool Enabled() noexcept {
 static const bool on=[](){auto* f=std::getenv("BAR_NATIVE_TERRAIN_TRANSPORT_ONCE89");return f&&std::strcmp(f,"1")==0;}();
 return on;
}
template<class A,class B> inline bool Owner(const std::shared_ptr<A>& a,const std::shared_ptr<B>& b) noexcept {
 return static_cast<const void*>(a.get())==static_cast<const void*>(b.get())&&!a.owner_before(b)&&!b.owner_before(a);
}
inline bool SameImage(const CUSSourceImage& a,const CUSSourceImage& b) noexcept {
 return a.texture&&a.texture==b.texture&&a.sampler&&a.sampler==b.sampler&&a.owner&&Owner(a.owner,b.owner)&&
  a.flipV==b.flipV&&a.depthImage==b.depthImage&&a.clampDepthCompare==b.clampDepthCompare&&
  bool(a.encodeDependencies)==bool(b.encodeDependencies)&&bool(a.requireReadable)==bool(b.requireReadable)&&bool(a.didComplete)==bool(b.didComplete)&&
  a.dependencyQuery160.context==b.dependencyQuery160.context&&a.dependencyQuery160.read==b.dependencyQuery160.read&&
  Owner(a.completedModelProof,b.completedModelProof);
}
inline bool NoView(id<MTLTexture> raw,id<MTLTexture> final) noexcept {return raw&&raw==final;}
struct Scope;
inline thread_local Scope* current=nullptr;
struct Scope final {
 using Cert=bool(*)(void*,RuntimeLease&,const NativeCUSTextureBinding&,unsigned,id<MTLSamplerState>,const CUSSourceImage&);
 RuntimeLease* const lease;
 const std::shared_ptr<const NativeWaterGroundSourceFrame>& source;
 const CUSSourceTarget* const target;
 void* const provider;
 const Cert certify;
 const void* const context;
 const uint64_t submission;
 __strong id<MTLDevice> const device;
 Scope* const previous;
 bool armed;
 // Every actual stock use of this unit advances the upper authority. All
 // provider calls happen within this one lexical Terrain Prepare; no other
 // consumer can retain/restore the private certificate.
 std::array<uint64_t,NativeCUSTextureHistory::Units> generation{};
 Scope(RuntimeLease& l,const std::shared_ptr<const NativeWaterGroundSourceFrame>& s,const CUSSourceTarget& t,void* p,Cert c)
  :lease(&l),source(s),target(&t),provider(p),certify(c),context(Enabled()&&p?l.ContextIdentity():nullptr),submission(Enabled()&&p?l.SourceSubmission():0),
   device(Enabled()&&p?l.Device():nil),previous(current),armed(Enabled()&&s&&p&&c&&submission) {if(armed)current=this;}
 Scope(const Scope&)=delete;Scope& operator=(const Scope&)=delete;
 ~Scope(){Close();}
 void Close() noexcept {if(armed){if(current==this)current=previous;armed=false;}}
 bool Matches(RuntimeLease* l,const std::shared_ptr<const NativeWaterGroundSourceFrame>& s,const CUSSourceTarget* t)const noexcept {
  return armed&&current==this&&l&&l==lease&&t==target&&Owner(s,source)&&s&&l->ContextIdentity()==context&&l->SourceSubmission()==submission&&l->Device()==device;
 }
 bool Next(unsigned u) noexcept {
  if(generation[u]==std::numeric_limits<uint64_t>::max())return false;
  ++generation[u];return true;
 }
 bool Certified(RuntimeLease& l,const NativeCUSTextureBinding& b,unsigned u,const CUSSourceImage& actual)const {
  return armed&&current==this&&(&l==lease)&&generation[u]&&actual.texture&&actual.sampler&&actual.owner&&
   certify(provider,l,b,u,actual.sampler,actual);
 }
};
}
