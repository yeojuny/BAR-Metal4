/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#pragma once
#include "Rendering/Metal4/Metal4RuntimeNative.h"
#include <atomic>
#include <memory>
#ifdef RECOIL_METAL4_LIVE_SCENE
#include "System/Log/ILog.h"
#import <CommonCrypto/CommonDigest.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#endif


namespace rendering::metal4 {
// One immutable descriptor per actual program/variant key. A callback owns only
// its result cell (never the renderer or lease). On an early draw or compile
// error, discard the optional task and keep the original synchronous path.
class LoadingLibrary {
 struct Result { __strong id<MTLLibrary> library=nil;std::atomic<bool> ready{false}; };
 std::shared_ptr<Result> result;
 __strong id<MTL4CompilerTask> task=nil;
 __strong MTL4LibraryDescriptor* descriptor=nil;
 bool attempted=false;
 void Witness(const char* action,MTL4LibraryDescriptor* d) const noexcept {
#ifdef RECOIL_METAL4_LIVE_SCENE
  static const bool enabled=[]{auto* v=std::getenv("BAR_TEST_LOADING_LIBRARY_WITNESS");return v&&std::strcmp(v,"1")==0;}();
  if(!enabled||!d)return;
  const char* p=d.source.UTF8String;if(!p)return;
  unsigned char digest[CC_SHA256_DIGEST_LENGTH];char hex[17]{};
  CC_SHA256(p,static_cast<CC_LONG>(std::strlen(p)),digest);
  for(unsigned i=0;i<8;++i)std::snprintf(hex+i*2,3,"%02x",digest[i]);
  LOG("[LoadingLibrary] step=%s key=%s options=%u math=%d fp=%d name=%s",action,hex,unsigned(d.options!=nil),int(d.options.mathMode),int(d.options.mathFloatingPointFunctions),d.name.UTF8String);
#endif
 }

public:
 // Only accepted tasks can supply the descriptor's library. Let a sibling
 // warm-up retry if the compiler declined the task or finished with an error.
 bool PendingOrReady() const noexcept {
  return result && (!result->ready.load(std::memory_order_acquire) || result->library != nil);
 }
 template<class Make> void Queue(RuntimeLease& lease,Make&& make) noexcept {
  if(attempted)return;
  attempted=true;
  try {
   descriptor=make(); auto cell=std::make_shared<Result>();
   task=[lease.Compiler() newLibraryWithDescriptor:descriptor completionHandler:^(id<MTLLibrary> library,NSError*){
    cell->library=library;cell->ready.store(true,std::memory_order_release);
   }];
   if(task){result=std::move(cell);Witness("queued",descriptor);}else descriptor=nil;
  } catch(...) { task=nil;descriptor=nil; }
 }
 template<class Make> id<MTLLibrary> Consume(RuntimeLease& lease,Make&& make,NSError** error) {
  id<MTLLibrary> library=nil;
  if(result&&result->ready.load(std::memory_order_acquire))library=result->library;
  if(library&&library.device==lease.Device()){
   lease.RegisterShaderSource(library,descriptor);Witness("adopt",descriptor);
  }else{
   auto d=descriptor?:make();
   Witness(!attempted?"not_queued":result?"not_ready_or_failed":"not_started",d);
   library=lease.NewLibrary(d,error);
  }
  result.reset();task=nil;descriptor=nil;
  return library;
 }
};
}
