#pragma once
#include "Rendering/Backend/NativeOwnedScreenFrame.h"
namespace rendering::metal4::screenownedindex89 {
inline bool OwnedRoot(const ScreenFrameView& f,bool root,uint32_t first) noexcept {
 return root&&first==0&&f.storage&&f.drawList==&f.storage->root&&
  f.targetPasses.data()==f.storage->targets.data()&&f.targetPasses.size()==f.storage->targets.size();
}
inline bool Eligible(const ScreenFrameView& f,bool root,uint32_t first,RuntimeLease& lease) noexcept {
 return OwnedRoot(f,root,first)&&f.postprocess&&f.postprocess->serial&&f.postprocess->sourceDrawFrame&&
  lease.ContextIdentity()&&lease.SourceSubmission()&&!f.drawList->Indices().empty();
}
}
