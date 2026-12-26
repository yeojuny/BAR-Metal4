// A call-local hint, consumed by the existing RuntimeLease::CachedDepthState.
// No Runtime/RuntimeLease class layout, declaration or public ABI change.
#pragma once
#include <Metal/Metal.h>
#include <cstdint>
namespace rendering::metal4 {
class RuntimeLease;
class Runtime;
namespace commonprep89 {
struct DepthMemo {
 const RuntimeLease* lease=nullptr;const Runtime* context=nullptr;
 uint64_t submit=0,token=0;
 __strong MTLDepthStencilDescriptor* descriptor=nil;
 __strong id<MTLDepthStencilState> state=nil;
 MTLPixelFormat stencil=MTLPixelFormatInvalid;bool reused=false;
 void Reset() noexcept{lease=nullptr;context=nullptr;submit=token=0;descriptor=nil;state=nil;stencil=MTLPixelFormatInvalid;reused=false;}
};
struct DepthHint {DepthMemo* memo=nullptr;bool match=false;MTLPixelFormat stencil=MTLPixelFormatInvalid;};
DepthHint*& ActiveDepthHint89() noexcept;
struct DepthCall {
 DepthHint hint;DepthHint* previous=nullptr;bool active=false;
 DepthCall(DepthMemo* memo,bool match,MTLPixelFormat stencil)noexcept:hint{memo,match,stencil}{
  if(memo){active=true;memo->reused=false;auto& slot=ActiveDepthHint89();previous=slot;slot=&hint;}
 }
 ~DepthCall(){if(active)ActiveDepthHint89()=previous;}
 DepthCall(const DepthCall&)=delete;DepthCall& operator=(const DepthCall&)=delete;
};
}
}
