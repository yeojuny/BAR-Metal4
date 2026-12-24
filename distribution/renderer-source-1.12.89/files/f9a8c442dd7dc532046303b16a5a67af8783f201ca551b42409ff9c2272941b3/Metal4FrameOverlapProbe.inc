// Diagnostic only. No I/O on the render path; output is flushed at orderly exit.
#include <mach/mach_time.h>
#include <fcntl.h>
#include <unistd.h>
#include <array>
#include <string>
struct FrameOverlapSample {
 uint64_t frame=0,draw=0,event=0,predecessor=0,request=0,job=0,lease=0,submission=0,workerDraw=0;
 uint64_t sim=0,pendingAtSubmit=0;
 int64_t workerSim=0;
 double submit=0,returned=0,drain=0,eventDone=0,done=0,gpuStart=0,gpuEnd=0,drawableEnvelopeMs=0;
 bool ready=false,success=false;
 std::atomic<bool> complete{false};
};
static double FrameOverlapHostTime() {
 static const auto scale=[] {mach_timebase_info_data_t info;mach_timebase_info(&info);return double(info.numer)/info.denom/1e9;}();
 return double(mach_absolute_time())*scale;
}
struct FrameOverlapProbe {
 struct Window {uint64_t start=0,end=0,seen=0;size_t used=0;};
 std::string path;
 std::array<FrameOverlapSample,256> rows;
 std::array<Window,4> windows{};
 size_t used=0,num=0;
 unsigned stride=16,cap=32;
 bool valid=true;
 explicit FrameOverlapProbe(const char* p):path(p){
  const auto intValue=[](const char* name,unsigned defaultVal,unsigned max){
   const auto* value=std::getenv(name);if(!value||!*value)return defaultVal;
   unsigned n=0;for(const char* x=value;*x;++x){if(*x<'0'||*x>'9')return defaultVal;n=n*10+(*x-'0');if(n>max)return defaultVal;}
   return n?n:defaultVal;
  };
  stride=intValue("BAR_NATIVE_FRAME_OVERLAP_PROBE_STRIDE",16,128);
  cap=intValue("BAR_NATIVE_FRAME_OVERLAP_PROBE_CAP",32,64);
  const char* q=std::getenv("BAR_NATIVE_FRAME_OVERLAP_PROBE_WINDOWS");
  if(!q){windows[0].end=~uint64_t{0};num=1;return;}
  const auto read=[&](uint64_t& n){
   n=0;if(*q<'0'||*q>'9')return false;
   while(*q>='0'&&*q<='9'){n=n*10+(*q++-'0');if(n>10'000'000)return false;}return true;
  };
  while(*q&&num<windows.size()){
   auto& w=windows[num];
   if(!read(w.start)||*q++!=':'||!read(w.end)||w.end<w.start||(num&&w.start<=windows[num-1].end)){valid=false;return;}
   ++num;if(!*q)break;if(*q++!=','||!*q){valid=false;return;}
  }
  valid=num&&!*q;
 }
 FrameOverlapSample* Next(uint64_t sim) noexcept {
  if(!valid||used==rows.size())return nullptr;
  for(size_t i=0;i<num;++i){auto& w=windows[i];if(sim<w.start||sim>w.end)continue;
   if(w.used>=cap||(w.seen++%stride)!=0)return nullptr;
   ++w.used;return &rows[used++];
  }
  return nullptr;
 }
 void Flush() noexcept {
  const int fd=open(path.c_str(),O_WRONLY|O_CREAT|O_EXCL,0600);if(fd<0)return;
  dprintf(fd,"frame,sim,source_draw,event,predecessor,pending_count,request,job,lease,submission,worker_sim,worker_draw,drawable_envelope_ms,submit,returned,drain,event_done,done,gpu_start,gpu_end,event_ready_at_drain,success\n");
  for(size_t i=0;i<used;++i){const auto& r=rows[i];if(!r.complete.load(std::memory_order_acquire))continue;
   dprintf(fd,"%llu,%llu,%llu,%llu,%llu,%llu,%llu,%llu,%llu,%llu,%lld,%llu,%.6f,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f,%.9f,%d,%d\n",
    (unsigned long long)r.frame,(unsigned long long)r.sim,(unsigned long long)r.draw,(unsigned long long)r.event,
    (unsigned long long)r.predecessor,(unsigned long long)r.pendingAtSubmit,(unsigned long long)r.request,
    (unsigned long long)r.job,(unsigned long long)r.lease,(unsigned long long)r.submission,(long long)r.workerSim,
    (unsigned long long)r.workerDraw,r.drawableEnvelopeMs,r.submit,r.returned,r.drain,r.eventDone,r.done,r.gpuStart,r.gpuEnd,int(r.ready),int(r.success));}
  close(fd);
 }
};
static FrameOverlapProbe*& FrameOverlapProbeStorage(){static FrameOverlapProbe* value=nullptr;return value;}
static FrameOverlapSample* BeginFrameOverlapProbe(uint64_t sim) {
 static const char* path=std::getenv("BAR_NATIVE_FRAME_OVERLAP_PROBE_FILE");
 if(!path||path[0]!='/'||std::strlen(path)>2048)return nullptr;
 auto*& probe=FrameOverlapProbeStorage();
 if(!probe){probe=new FrameOverlapProbe(path);std::atexit([]{FrameOverlapProbeStorage()->Flush();});}
 return probe->Next(sim);
}
