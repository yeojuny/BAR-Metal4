/* GPL v2 or later. Private implementation included inside this sensor family.
 * A job owns only copied compiler inputs and Metal results, never a frame, draw,
 * lease, encoder, residency table or renderer pointer. The foreground never waits. */
enum class PackedPhase88 : unsigned { Library, Compute, Render, Ready, Failed, Cancelled };
struct PackedOptions88 {
 MTLPixelFormat color; unsigned samples; bool validation,alpha;
 ScreenBlendState blend; std::array<bool,4> mask;
};
struct PackedJob88 {
 std::atomic<PackedPhase88> phase{PackedPhase88::Library};
 std::mutex taskMutex;
 __strong id<MTL4CompilerTask> task=nil;
 __strong MTL4LibraryDescriptor* source=nil;
 __strong id<MTLLibrary> library=nil;
 __strong id<MTLComputePipelineState> compute=nil;
 __strong id<MTLRenderPipelineState> render=nil;
 bool Advance(PackedPhase88 from,PackedPhase88 to) {
  return phase.compare_exchange_strong(from,to,std::memory_order_acq_rel);
 }
 void Keep(id<MTL4CompilerTask> value,PackedPhase88 expected) {
  std::lock_guard<std::mutex> guard(taskMutex);
  if(phase.load(std::memory_order_acquire)==expected) task=value;
 }
 void Drop() {
  __attribute__((objc_precise_lifetime)) id<MTL4CompilerTask> tmp=nil;
  {std::lock_guard<std::mutex> guard(taskMutex);tmp=task;task=nil;}
 }
 void Fail(PackedPhase88 expected) {
  if(Advance(expected,PackedPhase88::Failed))Drop();
 }
};
inline dispatch_queue_t PackedQueue88(){
 static dispatch_queue_t q=dispatch_queue_create("bar.optional.world-sensor",
       dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));
 return q;
}
inline void QueuePacked88(std::shared_ptr<PackedJob88> j,id<MTL4Compiler> compiler,
                         id<MTLDevice> device,PackedOptions88 o) {
 using P=PackedPhase88;
 const auto q=PackedQueue88();
 dispatch_async(q,^{@autoreleasepool{try {
  if(j->phase.load(std::memory_order_acquire)!=P::Library)return;
  MTL4LibraryDescriptor* ld=LibraryDescriptor88(true);
  if(!ld){j->Fail(P::Library);return;}
  j->source=ld;
  auto lt=[compiler newLibraryWithDescriptor:ld completionHandler:^(id<MTLLibrary> lib,NSError* err){@autoreleasepool{try {
   if(j->phase.load(std::memory_order_acquire)!=P::Library)return;
   if(err||!lib||lib.device!=device||![lib.functionNames containsObject:@"OriginalSensor31657CircleVertex"]||
      ![lib.functionNames containsObject:@"OriginalSensor31657CircleFragment"]||
      ![lib.functionNames containsObject:@"Sensor31657InvariantProducer"]){j->Fail(P::Library);return;}
   j->library=lib;
   if(!j->Advance(P::Library,P::Compute))return;
   j->Drop();
   dispatch_async(q,^{@autoreleasepool{try {
    if(j->phase.load(std::memory_order_acquire)!=P::Compute)return;
    auto cd=ComputeDescriptor88(lib,o.validation);
    if(!cd){j->Fail(P::Compute);return;}
    auto ct=[compiler newComputePipelineStateWithDescriptor:cd compilerTaskOptions:nil completionHandler:^(id<MTLComputePipelineState> cp,NSError* ce){@autoreleasepool{try {
     if(j->phase.load(std::memory_order_acquire)!=P::Compute)return;
     if(ce||!cp||cp.device!=device||cp.maxTotalThreadsPerThreadgroup<64){j->Fail(P::Compute);return;}
     j->compute=cp;
     if(!j->Advance(P::Compute,P::Render))return;
     j->Drop();
     dispatch_async(q,^{@autoreleasepool{try {
      if(j->phase.load(std::memory_order_acquire)!=P::Render)return;
      auto rd=RenderDescriptor88(lib,o.color,o.samples,o.validation,o.alpha,o.blend,o.mask);
      if(!rd){j->Fail(P::Render);return;}
      auto rt=[compiler newRenderPipelineStateWithDescriptor:rd compilerTaskOptions:nil completionHandler:^(id<MTLRenderPipelineState> rp,NSError* re){@autoreleasepool{try {
       if(j->phase.load(std::memory_order_acquire)!=P::Render)return;
       if(re||!rp||rp.device!=device){j->Fail(P::Render);return;}
       j->render=rp;j->Advance(P::Render,P::Ready);j->Drop();
      }catch(...){j->Fail(P::Render);}}}];
      if(rt)j->Keep(rt,P::Render);else j->Fail(P::Render);
     }catch(...){j->Fail(P::Render);}}});
    }catch(...){j->Fail(P::Compute);}}}];
    if(ct)j->Keep(ct,P::Compute);else j->Fail(P::Compute);
   }catch(...){j->Fail(P::Compute);}}});
  }catch(...){j->Fail(P::Library);}}}];
  if(lt)j->Keep(lt,P::Library);else j->Fail(P::Library);
 }catch(...){j->Fail(P::Library);}}});
}
