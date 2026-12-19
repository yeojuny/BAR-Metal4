// Exact native emission receipt, not an estimate from Lua. Bound memory and
// emit once on ordinary process exit. No logging or allocation when off.
#include <fcntl.h>
#include <unistd.h>
#include <array>
#include <cstdlib>
#include <mutex>
#include <cstdio>
namespace rendering::metal4 {
namespace {
struct PiPSupportRow81 {
 uint64_t submit=0,source=0;
 unsigned mode=0,count=0,points=0,indexed=0,apply=0,rejected=0,roundedWidth=0;
 unsigned targetW=0,targetH=0,format=0,depth=0,stencil=0,samples=0,depthTest=0,depthWrite=0,stencilTest=0,frontMask=0,backMask=0;
 unsigned outerExactReplace=0,frontFunction=0,frontRead=0,frontFail=0,frontDepthFail=0,frontPass=0;
 unsigned backFunction=0,backRead=0,backFail=0,backDepthFail=0,backPass=0;
 int frontReference=0,backReference=0;
 unsigned noExit=0,shortDiamond=0;
 unsigned scX=0,scY=0,scW=0,scH=0;double vpX=0,vpY=0,vpW=0,vpH=0;float width=0;
};
struct PiPSupportProbe81 {
 std::mutex lock;std::array<PiPSupportRow81,16384> rows;
 unsigned used=0,overflow=0;
};
static PiPSupportProbe81*& PiPProbeStore81(){static PiPSupportProbe81* p=nullptr;return p;}
static const char* PiPProbePath81(){
 static const char* p=[](){const auto v=std::getenv("BAR_NATIVE_QA_PIP_SUPPORT_FILE");
  return v&&v[0]=='/'&&std::strlen(v)<=2048?v:nullptr;}();return p;
}
static void SavePiPProbe81() noexcept{
 const char* file=PiPProbePath81();auto* p=PiPProbeStore81();if(!file||!p)return;
 std::lock_guard guard(p->lock);const int fd=open(file,O_WRONLY|O_CREAT|O_EXCL,0600);if(fd<0)return;
 dprintf(fd,"source_submission,source_draw,mode,instances,vertices,indexed,applied,reject_bits,rounded_width,target_w,target_h,color_format,depth_format,stencil_format,samples,depth_test,depth_write,stencil_test,front_mask,back_mask,scissor_x,scissor_y,scissor_w,scissor_h,viewport_x,viewport_y,viewport_w,viewport_h,line_width,outer_exact_replace,front_compare,front_reference,front_read,front_fail,front_depth_fail,front_pass,back_compare,back_reference,back_read,back_fail,back_depth_fail,back_pass,no_exit,short_diamond,dropped_before_exit\n");
 for(unsigned i=0;i<p->used;++i){const auto& r=p->rows[i];
  dprintf(fd,"%llu,%llu,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%.9g,%.9g,%.9g,%.9g,%.9g,%u,%u,%d,%u,%u,%u,%u,%u,%d,%u,%u,%u,%u,%u,%u,%u\n",
    (unsigned long long)r.submit,(unsigned long long)r.source,r.mode,r.count,r.points,r.indexed,r.apply,r.rejected,r.roundedWidth,
    r.targetW,r.targetH,r.format,r.depth,r.stencil,r.samples,r.depthTest,r.depthWrite,r.stencilTest,r.frontMask,r.backMask,
    r.scX,r.scY,r.scW,r.scH,r.vpX,r.vpY,r.vpW,r.vpH,double(r.width),r.outerExactReplace,
    r.frontFunction,r.frontReference,r.frontRead,r.frontFail,r.frontDepthFail,r.frontPass,
    r.backFunction,r.backReference,r.backRead,r.backFail,r.backDepthFail,r.backPass,r.noExit,r.shortDiamond,p->overflow);
 }
 close(fd);
}
static void RecordPiPSupport81(const PiPSupportRow81& r){
 if(!r.submit)return;
 static const bool started=[](){PiPProbeStore81()=new PiPSupportProbe81;std::atexit(&SavePiPProbe81);return true;}();
 if(!started)return;
 auto* p=PiPProbeStore81();std::lock_guard guard(p->lock);
 if(p->used<p->rows.size())p->rows[p->used++]=r;else ++p->overflow;
}
struct BasicRefinementRow81 {
 uint64_t submit=0,source=0,sequence=0;
 unsigned count=0,points=0,mode=0,refined=0,samples=0,color=0,depth=0,stencil=0,targetW=0,targetH=0,indexed=0;
 float width=0;
};
struct BasicRefinementProbe81 {
 std::mutex lock;std::array<BasicRefinementRow81,32768> rows;
 unsigned used=0,overflow=0;
};
static BasicRefinementProbe81*& BasicRefinementStore81(){static BasicRefinementProbe81* p=nullptr;return p;}
static const char* BasicRefinementProbePath81(){
 static const char* p=[](){const auto v=std::getenv("BAR_NATIVE_QA_MINIMAP_ATTACK_REFINEMENT_FILE");
  return v&&v[0]=='/'&&std::strlen(v)<=2048?v:nullptr;}();return p;
}
static void SaveBasicRefinement81() noexcept{
 const char* file=BasicRefinementProbePath81();auto* p=BasicRefinementStore81();if(!file||!p)return;
 std::lock_guard guard(p->lock);const int fd=open(file,O_WRONLY|O_CREAT|O_EXCL,0600);if(fd<0)return;
 dprintf(fd,"source_submission,source_draw,sequence,instances,vertices,mode,refined,samples,color_format,depth_format,stencil_format,target_w,target_h,indexed,line_width,dropped_before_exit\n");
 for(unsigned i=0;i<p->used;++i){const auto& r=p->rows[i];
  dprintf(fd,"%llu,%llu,%llu,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%u,%.9g,%u\n",
   (unsigned long long)r.submit,(unsigned long long)r.source,(unsigned long long)r.sequence,r.count,r.points,r.mode,r.refined,
   r.samples,r.color,r.depth,r.stencil,r.targetW,r.targetH,r.indexed,double(r.width),p->overflow);
 }
 close(fd);
}
static void RecordBasicRefinement81(const BasicRefinementRow81& r){
 if(!r.submit)return;
 static const bool started=[](){BasicRefinementStore81()=new BasicRefinementProbe81;std::atexit(&SaveBasicRefinement81);return true;}();
 if(!started)return;
 auto* p=BasicRefinementStore81();std::lock_guard guard(p->lock);
 if(p->used<p->rows.size())p->rows[p->used++]=r;else ++p->overflow;
}

}
}
