/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4Bloom.h"
#include "Metal4AttackMaskPreencode81.h"
#include "System/Log/ILog.h"
#include <cstdlib>
#include <atomic>
#include <array>
#include <span>
#include <filesystem>
#include <fstream>
#include "Metal4InterventionMath.h"
#include "Metal4TransientUpload177.h"
#include "Metal4RetiredArguments.h"
#include "NativeBloomShaders.h"
#include "Metal4DeferredColorNative.h"
#include "Rendering/Metal4/Metal4NativeEffectState.h"
#import <simd/simd.h>
#include <cstring>
#include <string_view>
#include <tuple>
#include <sstream>
#include <iomanip>
#include <map>
#include <set>
#include <algorithm>
#include <bit>
#include <locale>
#include <optional>
#include "Metal4CPURecoveryCensus.h"
// One holder is shared by preparation and the runtime completion/poison graph.
@interface M4BloomArgumentLifetime92 : NSObject {
 @public
 rendering::metal4::RetiredArgumentOwners slots;
}
@end
@implementation M4BloomArgumentLifetime92
@end
namespace rendering::metal4 {
namespace {
bool BloomPrecopyDAG94Enabled(){
 static const bool enabled=[] {const char* v=std::getenv("BAR_LOCAL_BLOOM_PRECOPY_DAG94");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
void BloomPrecopyDAG94Witness(bool admitted){
 static const bool enabled=[] {const char* v=std::getenv("BAR_LOCAL_BLOOM_PRECOPY_DAG94_WITNESS");return v&&std::strcmp(v,"1")==0;}();
 if(enabled){static std::atomic<unsigned> count{0};if(count.fetch_add(1,std::memory_order_relaxed)<16)
  LOG("[NativeBloomPrecopyDAG94] admitted=%u copies=%u",unsigned(admitted),admitted?3u:0u);}
}
struct Uniform {simd_float4 source,bright,temporal,alphaConfig;simd_uint4 flip,swizzle[4],depthMode;};static_assert(sizeof(Uniform)==160);
struct ImageState final:NativeBloomImageResource {std::weak_ptr<const NativeBloomImageVersion>owner;__strong id<MTLTexture>texture=nil;__strong id<MTLSamplerState>sampler=nil;std::shared_ptr<NativeBloomProducerState>producer;};
using ImageKey=std::pair<uint64_t,uint64_t>;
// A read owns the exact immutable logical version as well as its physical
// storage. Only this binding may admit an encoded, unretired predecessor.
struct BloomRead158 {
 std::shared_ptr<ImageState> image;
 std::shared_ptr<const NativeBloomImageVersion> version;
 uint64_t submission=0,predecessor=0;
 void RequireIdentity()const {
  Require(image&&version&&version->image&&version->generation&&version->image->identity&&
   image->owner.lock()==version&&version->Resource()==image&&
   image->producer&&image->producer==version->producer,
   "Bloom read lost its exact immutable version/storage/producer owner");
 }
 void RequireReadable()const {
  RequireIdentity();const auto& p=*image->producer;
  if(predecessor){
   Require(predecessor!=submission&&p.encoded&&p.submissionIdentity==predecessor,
    "Ordered Bloom read lost its exact successfully encoded predecessor");
   return;
  }
  Require(p.completed||(submission&&p.encoded&&p.submissionIdentity==submission),
   "Bloom immutable output is not readable before its real producer");
 }
 void RequirePreviousComplete()const {
  if(!predecessor)return;
  RequireReadable();
  Require(image->producer->completed,"Ordered Bloom predecessor did not actually complete before successor submission/retirement");
 }
};
BloomRead158 PrepareBloomRead158(RuntimeLease& lease,std::shared_ptr<ImageState> image,
 std::shared_ptr<const NativeBloomImageVersion> version,uint64_t submission){
 BloomRead158 read{std::move(image),std::move(version),submission,0};read.RequireIdentity();
 const auto& p=*read.image->producer;
 Require(!p.encoded||p.submissionIdentity,"Encoded Bloom version has no actual submitting owner");
 if(!p.completed&&p.submissionIdentity&&p.submissionIdentity!=submission){
  Require(submission&&p.encoded,"Bloom predecessor lacks a current consumer or complete encode attempt");
  auto ordered=read;ordered.predecessor=p.submissionIdentity;
  const auto event=lease.PendingEventForSource(ordered.predecessor);
  const auto texture=ordered.image->texture;
  const auto& logical=*ordered.version->image;
  // Local Bloom versions hold their private root until every consumer retires.
  // Imported or ambiguous storage retains the CPU completion boundary.
  if(event&&submission==lease.SourceSubmission()&&texture&&texture.device==lease.Device()&&
     texture.storageMode==MTLStorageModePrivate&&texture.textureType==MTLTextureType2D&&
     texture.width==logical.width&&texture.height==logical.height&&texture.sampleCount==1&&
     texture.arrayLength==1&&texture.mipmapLevelCount==1&&!texture.parentTexture&&
     !texture.iosurface&&!texture.buffer&&!texture.heap&&
     lease.OrderGPUReadAfterSubmission(read.version.get(),ordered.predecessor,event,[ordered,texture]{
      Require(ordered.image->texture==texture,"Ordered Bloom read lost its physical allocation");
      ordered.RequirePreviousComplete();
     },NativePriorRead::Bloom))
   return ordered;
  if(lease.OrderAfterPreviousSubmission(read.version.get(),[ordered]{ordered.RequirePreviousComplete();},NativePriorRead::Bloom))
   return ordered;
  // A single recording slot still retires N at StageResources before Begin.
  // No early wait is added here; unregistered reads retain the strict check.
 }
 return read;
}
ResolvedBloomImage ResolveBloomRead158(RuntimeLease& lease,const BloomRead158& read){
 lease.AddAllocation(read.image->texture);lease.Retain(read.image->sampler);
 return {read.image->texture,read.image->sampler,read.image,
  [read]{read.RequireReadable();},true,{}};
}
void RequireBloomWritable158(const ImageState& image){
 Require(image.producer&&!image.producer->completed&&!image.producer->encoded&&!image.producer->submissionIdentity,
  "Bloom output already belongs to an encoded/completed producer");
}

// Validate the captured original backing as well as the resolved DTO: texture
// names and a matching producer pointer alone do not identify an MRT attachment.
void ValidateModelColorInput(const NativeCUSTextureBinding& binding,ResolvedBloomImage& image,unsigned attachment,uint64_t submission)
{
 Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,"Bloom model color requires its captured original binding");
 auto backing=std::dynamic_pointer_cast<const NativeDeferredColorBacking>(binding.object->backing);
 Require(backing&&backing->Metadata().role==NativeGeometryTextureRole::Models&&backing->Metadata().attachment==attachment,"Bloom model color names the wrong original MRT role/attachment");
 const auto actual=GetDeferredColorBackingImage(*backing);
 Require(actual.producer&&actual.producer->role==ShieldDepthRole::ModelsOnly&&image.texture==actual.texture&&image.texture.pixelFormat==MTLPixelFormatRGBA8Unorm&&image.texture.textureType==MTLTextureType2D&&image.texture.sampleCount==1,"Bloom model color is not its actual RGBA8 MRT output");
 Require(image.deferredEpoch.actualProducer==actual.producer&&image.deferredEpoch.allocatedUndefined==(actual.producer->operation==ShieldDepthOperation::AllocationOnly),"Bloom model color resolver changed its actual producer epoch");
 Require(bool(image.requireReadable),"Bloom model color lacks actual encode-time readability");
 auto readable=std::move(image.requireReadable);
 image.requireReadable=[readable=std::move(readable),actual,submission]{readable();Require(IsDeferredColorReadable(actual,submission),"Bloom actual model color has not encoded or retired");};
}
void ValidateDepthInput(const NativeCUSTextureBinding& binding,ResolvedBloomImage& image,bool models,uint64_t submission)
{
 Require(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,"Bloom depth requires its captured original binding");
 auto backing=std::dynamic_pointer_cast<const NativeShieldDepthBacking>(binding.object->backing);
 const auto kind=models?NativeTextureBackingKind::ModelDepth:NativeTextureBackingKind::MapDepth;
 const auto role=models?ShieldDepthRole::ModelsOnly:ShieldDepthRole::TerrainOnly;
 Require(backing&&backing->Kind()==kind,"Bloom depth names the wrong original model/map attachment5");
 const auto actual=GetShieldDepthBackingImage(*backing);
 Require(actual.producer&&actual.role==role&&actual.producer->role==role&&image.texture==actual.texture&&image.texture.pixelFormat==MTLPixelFormatDepth32Float&&image.texture.textureType==MTLTextureType2D&&image.texture.sampleCount==1,"Bloom depth is not its actual independent D32F source");
 Require(image.deferredEpoch.actualProducer==actual.producer&&image.deferredEpoch.allocatedUndefined==(actual.producer->operation==ShieldDepthOperation::AllocationOnly),"Bloom depth resolver changed its actual producer epoch");
 Require(bool(image.requireReadable),"Bloom depth lacks actual encode-time readability");
 auto readable=std::move(image.requireReadable);
 image.requireReadable=[readable=std::move(readable),actual,submission]{readable();const auto& p=*actual.producer;Require(IsNativeShieldDepthReadable(p.encoded,p.completed,p.operation==ShieldDepthOperation::AllocationOnly,p.allocationVerified,p.submissionIdentity,submission),"Bloom actual depth has not encoded or retired");};
}
MTLPixelFormat ColorFormat(NativeBloomFormat format){switch(format){case NativeBloomFormat::RG11B10Float:return MTLPixelFormatRG11B10Float;case NativeBloomFormat::RGBA16Float:return MTLPixelFormatRGBA16Float;}throw std::runtime_error("Unknown original31657 Bloom HDR format");}
bool DepthFormat(MTLPixelFormat f){return f==MTLPixelFormatDepth32Float||f==MTLPixelFormatDepth16Unorm||f==MTLPixelFormatDepth32Float_Stencil8;}
id<MTLBuffer>Upload(RuntimeLease&l,const void*p,size_t n){Require(n&&n<=l.Device().maxBufferLength,"Bloom immutable buffer exceeds device capacity");auto b=[l.Device()newBufferWithBytes:p length:n options:MTLResourceStorageModeShared];Require(b!=nil,"Cannot allocate actual Bloom uniforms/vertices");l.AddAllocation(b);return b;}
std::string Defines(const NativeBloomDefines& d,unsigned depthMask,bool combine,const std::locale* locale=nullptr)
{
 std::ostringstream s;
 if (locale) s.imbue(*locale);
 s << std::setprecision(9) << "#define DEPTH_MASK " << depthMask << "\n";
 if (combine) s << "#define BLOOM_COMBINE 1\n";
 for (const auto& [key,value]: d) s << "#define " << key << ' ' << value << "\n";
 return s.str();
}

bool ReuseBloomPrepareDefinitions()
{
 static const bool enabled=[] {
  const char* value=std::getenv("BAR_NATIVE_BLOOM_PREPARE_DEFINE_REUSE");
  return value && std::strcmp(value,"1")==0;
 }();
 return enabled;
}

unsigned BloomPipelineKeyMode()
{
 static const unsigned mode=[] {
  const char* value=std::getenv("BAR_NATIVE_TRIAL_BLOOM_PIPELINE_KEY_VIEW");
  if (value && std::strcmp(value,"2")==0) return 2u;
  return value && std::strcmp(value,"1")==0 ? 1u : 0u;
 }();
 return mode;
}

void RecordBloomProfileLookup(bool reused)
{
 if (!cpuRecovery::Enabled()) return;
 struct Totals {
  std::atomic<unsigned long long> built{0}, saved{0};
  ~Totals() {
   const auto b=built.load(std::memory_order_relaxed), s=saved.load(std::memory_order_relaxed);
   std::fprintf(stderr,"[P07ProfileCensus] mode=%u requests=%llu built=%llu saved=%llu\n",
    BloomPipelineKeyMode(),b+s,b,s);
  }
 };
 static Totals counts;
 (reused ? counts.saved : counts.built).fetch_add(1,std::memory_order_relaxed);
}

struct BloomPrepareDefinitions {
 struct Entry { unsigned depthMask=0; bool combine=false; std::string text; };
 const NativeBloomDefines* previous=nullptr;
 std::locale locale;
 std::array<Entry,4> variants;
 std::size_t used=0;

 const std::string& Text(const NativeBloomDefines& input,unsigned depthMask,bool combine,std::string& scratch)
 {
  const std::locale current;
  const auto equalEntry=[](const auto& a,const auto& b) {
   return a.first==b.first && std::bit_cast<std::uint32_t>(a.second)==std::bit_cast<std::uint32_t>(b.second);
  };
  if (current!=locale || !previous ||
      (previous!=&input && !std::equal(previous->begin(),previous->end(),input.begin(),input.end(),equalEntry))) {
   previous=&input;
   locale=current;
   used=0;
  }
  for (std::size_t i=0;i<used;++i) {
   const auto& entry=variants[i];
   if (entry.depthMask==depthMask && entry.combine==combine) {
    [[maybe_unused]] static const bool reported=[&] {
     LOG("[NativeBloomPrepareDefineReuse] reused=1 depth_mask=%u combine=%u",depthMask,unsigned(combine));
     return true;
    }();
    return entry.text;
   }
  }
  scratch=Defines(input,depthMask,combine,&current);
  if (used==variants.size()) return scratch;
  auto& entry=variants[used++];
  entry={depthMask,combine,std::move(scratch)};
  return entry.text;
 }
};
NativeBloomDefines DefaultDefines(){return {{"VSX",64},{"VSY",48},{"HSX",32},{"HSY",24},{"IHSX",1.f/32},{"IHSY",1.f/24},{"PADX",0},{"PADY",0},{"DOWNSCALE",2},{"MIPCOUNT",5}};}
enum class DownsampleSwizzle : uint8_t { Unused, Generic, IdentityRGBA };

DownsampleSwizzle SelectDownsampleSwizzle(NativeBloomProgram program, bool clear, bool noop,
	unsigned depthMask, const simd_uint4& swizzle)
{
	if (program != NativeBloomProgram::Downsample || clear || noop) return DownsampleSwizzle::Unused;
	const bool identityRGBA = !(depthMask & 1u) &&
		swizzle[0] == 0x1903 && swizzle[1] == 0x1904 && swizzle[2] == 0x1905 && swizzle[3] == 0x1906;
	if (!identityRGBA) return DownsampleSwizzle::Generic;

	static const bool enabled = [] {
		const char* value = std::getenv("BAR_NATIVE_BLOOM_DOWNSAMPLE_IDENTITY_RGBA");
		return value && std::strcmp(value, "1") == 0;
	}();
	return enabled ? DownsampleSwizzle::IdentityRGBA : DownsampleSwizzle::Generic;
}

const char*Entry(NativeBloomProgram p,bool identityRGBA){switch(p){case NativeBloomProgram::Bright:return "BloomBright";case NativeBloomProgram::Downsample:return identityRGBA?"BloomDownsampleIdentityRGBA":"BloomDownsample";case NativeBloomProgram::Upsample:return "BloomUpsample";case NativeBloomProgram::FinalUpsample:return "BloomFinalUpsample";case NativeBloomProgram::Combine:return "BloomCombine";}throw std::runtime_error("Unknown Bloom program");}
std::vector<unsigned>InputUnits(const NativeBloomDraw&d){switch(d.program){case NativeBloomProgram::Bright:return{0,1,2,3};case NativeBloomProgram::FinalUpsample:return{0,1,2};default:return{0};}}
std::span<const unsigned> FixedInputUnits95(const NativeBloomDraw& d){
 static constexpr std::array<unsigned,4> bright{0,1,2,3};
 static constexpr std::array<unsigned,3> final{0,1,2};
 static constexpr std::array<unsigned,1> single{0};
 switch(d.program){case NativeBloomProgram::Bright:return bright;case NativeBloomProgram::FinalUpsample:return final;default:return single;}
}
bool FixedBloomInputUnits95Enabled(){
 static const bool enabled=[] {const char* v=std::getenv("BAR_LOCAL_EFFECT_FIXED_INPUT_UNITS95");return v&&std::strcmp(v,"1")==0;}();
 return enabled;
}
template<class F> void ForInputUnits95(const NativeBloomDraw& draw,F&& use){
 if(FixedBloomInputUnits95Enabled()){
  for(unsigned unit:FixedInputUnits95(draw))use(unit);
 }else{
  for(unsigned unit:InputUnits(draw))use(unit);
 }
}
uint64_t BlendKey(const ScreenBlendState&b,const std::array<bool,4>&m){return uint64_t(b.enabled)|uint64_t(b.sourceColor)<<1|uint64_t(b.destinationColor)<<5|uint64_t(b.sourceAlpha)<<9|uint64_t(b.destinationAlpha)<<13|uint64_t(m[0])<<17|uint64_t(m[1])<<18|uint64_t(m[2])<<19|uint64_t(m[3])<<20|uint64_t(b.colorEquation)<<21|uint64_t(b.alphaEquation)<<24;}
MTLBlendOperation Equation(ScreenBlendEquation e){switch(e){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}throw std::runtime_error("Unknown Bloom blend equation");}
}
struct PreparedBloom::Impl {
 __strong M4BloomArgumentLifetime92* argumentLifetime92=nil;
 __strong M4TransientUploadLifetime177* uploads177=nil;
 struct Draw {uint64_t sequence;__strong id<MTL4ArgumentTable>arguments;__strong id<MTLRenderPipelineState>pipeline;__strong id<MTLDepthStencilState>depth;__strong id<MTLTexture>color,z,stencil;std::shared_ptr<ImageState>output,previous;std::vector<ResolvedBloomImage>inputs;std::vector<BloomRead158>localInputs;BloomRead158 previousRead;NativeWorldDrawState world;effectstate::Raster raster;uint64_t submission=0;mutable bool encoded=false;mutable const void* precopyCommand94=nullptr;mutable const void* encodedCommand94=nullptr;bool noop=false,clear=false,copyPrevious=true;DownsampleSwizzle downsampleSwizzle=DownsampleSwizzle::Unused;std::array<float,4>clearColor{};};
 std::vector<Draw>draws;std::shared_ptr<const NativeBloomFrame>owner;
 bool TryPrecopyDAG94(size_t index,id<MTL4CommandBuffer> command)const;
};
bool PreparedBloom::Impl::TryPrecopyDAG94(size_t index,id<MTL4CommandBuffer> command)const {
 // Read-only admission. The exact original medium graph has one bright,
 // four downsample, three additive upscale, one temporal final and combine.
 // The global source sequence is shared across rendering families; require
 // adjacent ordinals, never just adjacency in this private family list.
 if(!command||!owner||owner->completed||draws.size()!=10||owner->draws.size()!=10||index!=5)return false;
 const auto& s=owner->draws;
 if(!s[0].sequence||s[0].sequence>UINT64_MAX-9)return false;
 for(unsigned i=0;i<10;++i){
  const auto kind=i==0?NativeBloomProgram::Bright:i<5?NativeBloomProgram::Downsample:i<8?NativeBloomProgram::Upsample:i==8?NativeBloomProgram::FinalUpsample:NativeBloomProgram::Combine;
  if(s[i].sequence!=s[0].sequence+i||draws[i].sequence!=s[i].sequence||s[i].program!=kind||s[i].clear)return false;
 }
 const uint64_t submission=draws[index].submission;
 if(!submission)return false;
 for(unsigned i=0;i<5;++i)if(!draws[i].encoded||draws[i].noop||draws[i].submission!=submission||draws[i].encodedCommand94!=(__bridge const void*)command)return false;
 // Validate exact immutable version + resource identity, not dimensions or
 // cached pointer alone. Sources are current-submission downsample outputs
 // already encoded; no earlier-submission or new CPU/event wait is needed.
 auto exact=[](const std::shared_ptr<ImageState>& image,const std::shared_ptr<const NativeBloomImageVersion>& version){
  return image&&version&&version->image&&version->generation&&version->image->identity&&
   image->owner.lock()==version&&version->Resource()==image&&image->producer&&image->producer==version->producer;
 };
 auto sameRead=[&](const BloomRead158& read,const std::shared_ptr<ImageState>& image,const std::shared_ptr<const NativeBloomImageVersion>& version){
  return exact(image,version)&&read.image==image&&read.version==version&&read.submission==submission&&!read.predecessor;
 };
 std::array<id<MTLTexture>,7> roots{};unsigned count=0;id<MTLDevice> device=draws[index].color.device;
 auto root=[&](id<MTLTexture> t){
  if(!t||!device||t.device!=device||t.storageMode!=MTLStorageModePrivate||
   t.textureType!=MTLTextureType2D||t.sampleCount!=1||t.arrayLength!=1||t.mipmapLevelCount!=1||
   (t.pixelFormat!=MTLPixelFormatRG11B10Float&&t.pixelFormat!=MTLPixelFormatRGBA16Float)||
   t.parentTexture||t.heap||t.iosurface||t.buffer||count==roots.size())return false;
  if(std::find(roots.begin(),roots.begin()+count,t)!=roots.begin()+count)return false;
  roots[count++]=t;return true;
 };
 auto made=[&](unsigned j){
  const auto& p=draws[j];return exact(p.output,s[j].output)&&p.output->texture==p.color&&
   p.output->producer->encoded&&p.output->producer->submissionIdentity==submission;
 };
 if(!made(4)||!root(draws[4].color))return false;
 for(unsigned j=5;j<8;++j){
  const auto& q=draws[j];const auto& current=s[j];const unsigned previousIndex=8-j;
  const auto& prior=draws[previousIndex];const auto& input=draws[j-1];
  if(!made(previousIndex)||!current.output||!current.previous||current.previous!=s[previousIndex].output||
   current.previous->image!=current.output->image||current.previous->generation>=current.output->generation||
   current.inputs[0].local!=s[j-1].output||!current.surface.blend.enabled)return false;
  if(q.encoded||q.precopyCommand94||q.noop||q.clear||!q.copyPrevious||q.submission!=submission||
   q.z||q.stencil||!exact(q.output,current.output)||q.color!=q.output->texture||
   q.output->producer->completed||q.output->producer->encoded||q.output->producer->submissionIdentity||
   q.previous!=prior.output||!sameRead(q.previousRead,q.previous,current.previous)||
   q.inputs.size()!=1||q.localInputs.size()!=1||!sameRead(q.localInputs[0],input.output,s[j-1].output)||
   q.inputs[0].texture!=input.color||!q.inputs[0].requireReadable)return false;
  if(q.previous->texture.width!=q.color.width||q.previous->texture.height!=q.color.height||
   q.previous->texture.pixelFormat!=q.color.pixelFormat||!root(q.previous->texture)||!root(q.color))return false;
 }
 // All candidate roots are independent, and all copy-source writes have
 // already been encoded. Preserve each full copy exactly, and keep the
 // original upscale passes/barriers in their source order.
 auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot preserve actual Bloom partial image contents");
 [copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 for(unsigned j=5;j<8;++j){const auto& d=draws[j];
  [copy copyFromTexture:d.previous->texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
   sourceSize:MTLSizeMake(d.color.width,d.color.height,1) toTexture:d.color destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];}
 [copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];
 // After mutation never fall back/re-encode; subsequent ordinary draws
 // verify command identity and retain all original per-draw read checks.
 for(unsigned j=5;j<8;++j)draws[j].precopyCommand94=(__bridge const void*)command;
 return true;
}
PreparedBloom::PreparedBloom():impl(std::make_unique<Impl>()){}PreparedBloom::~PreparedBloom()=default;size_t PreparedBloom::DrawCount()const{return impl->draws.size();}uint64_t PreparedBloom::SequenceAt(size_t i)const{return impl->draws.at(i).sequence;}
void PreparedBloom::EncodeDraw(size_t index,id<MTL4CommandBuffer>command)const{
 const auto&d=impl->draws.at(index);Require(command!=nil,"Bloom operation has no actual command buffer");Require(!d.encoded,"Bloom original operation was encoded twice");
 if(d.output)RequireBloomWritable158(*d.output);
 if(d.noop){
  if(d.previous)d.previousRead.RequireReadable();
  if(d.output&&d.previous){auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot retain original Bloom no-coverage image contents");[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[copy copyFromTexture:d.previous->texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(d.color.width,d.color.height,1) toTexture:d.color destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];}
  d.encoded=true;if(d.output){d.output->producer->submissionIdentity=d.submission;d.output->producer->encoded=true;}return;
 }
 for(auto&i:d.inputs)i.requireReadable();for(const auto& read:d.localInputs)read.RequireReadable();
 if(index==5&&BloomPrecopyDAG94Enabled()){
  const bool admitted=impl->TryPrecopyDAG94(index,command);
  BloomPrecopyDAG94Witness(admitted);
 }
 if(d.precopyCommand94)Require(d.precopyCommand94==(__bridge const void*)command,"Bloom precopy moved to another command buffer");
 if(d.output&&d.previous&&d.copyPrevious)d.previousRead.RequireReadable();
 if(d.output&&d.previous&&d.copyPrevious&&!d.precopyCommand94){auto copy=[command computeCommandEncoder];Require(copy!=nil,"Cannot preserve actual Bloom partial image contents");[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[copy copyFromTexture:d.previous->texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(d.color.width,d.color.height,1) toTexture:d.color destinationSlice:0 destinationLevel:0 destinationOrigin:MTLOriginMake(0,0,0)];[copy barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[copy endEncoding];}
 auto p=[MTL4RenderPassDescriptor new];p.defaultRasterSampleCount=d.color.sampleCount;p.renderTargetWidth=d.color.width;p.renderTargetHeight=d.color.height;p.colorAttachments[0].texture=d.color;p.colorAttachments[0].loadAction=d.output?(d.previous&&d.copyPrevious?MTLLoadActionLoad:MTLLoadActionDontCare):MTLLoadActionLoad;p.colorAttachments[0].storeAction=MTLStoreActionStore;
 if(d.z){p.depthAttachment.texture=d.z;p.depthAttachment.loadAction=MTLLoadActionLoad;p.depthAttachment.storeAction=MTLStoreActionStore;}
 if(d.stencil){p.stencilAttachment.texture=d.stencil;p.stencilAttachment.loadAction=MTLLoadActionLoad;p.stencilAttachment.storeAction=MTLStoreActionStore;}
 // This standalone encoder runs only BloomVertex, which reads the
 // CPU-uploaded rectangle and constants. Prior image writes are needed
 // by the fragment stage. Keep the shared encoder barrier unchanged.
 auto e=[command renderCommandEncoderWithDescriptor:p];Require(e!=nil,"Cannot encode actual Bloom render operation");[e barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];effectstate::RasterState(e,d.world,d.raster);[e setCullMode:d.world.cullEnabled?(d.world.cull==NativeWorldCull::Front?MTLCullModeFront:d.world.cull==NativeWorldCull::Back?MTLCullModeBack:MTLCullModeNone):MTLCullModeNone];[e setRenderPipelineState:d.pipeline];[e setDepthStencilState:d.depth];[e setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];[e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];[e endEncoding];d.encoded=true;if(index<5&&BloomPrecopyDAG94Enabled())d.encodedCommand94=(__bridge const void*)command;if(d.output){d.output->producer->submissionIdentity=d.submission;d.output->producer->encoded=true;}
 if (d.downsampleSwizzle != DownsampleSwizzle::Unused) {
  [[maybe_unused]] static const bool reported = [&] {
   LOG("[NativeBloomDownsampleSwizzle] route=%s sequence=%llu",
    d.downsampleSwizzle == DownsampleSwizzle::IdentityRGBA ? "identity_rgba" : "generic",
    static_cast<unsigned long long>(d.sequence));
   return true;
  }();
 }
}
bool PreparedBloom::CanEncodeSceneDraw(size_t index,MTL4RenderPassDescriptor* __unsafe_unretained p)const{
 return InspectSceneDraw(index,p)==SceneDrawRejection::Eligible;
}
bool PreparedBloom::CanStampAttackRetainV3(size_t index,uint64_t frame,uint64_t sequence,uint64_t submission,
 MTL4RenderPassDescriptor* __unsafe_unretained scene,std::initializer_list<id<MTLTexture>> writes) const {
 // Reuse the actual Bloom217 final Combine, same loaded main identities, and
 // owned local producer. This additionally excludes the moved mask roots.
 if(InspectSceneDraw(index,scene)!=SceneDrawRejection::Eligible||impl->owner->sourceDrawFrame!=frame||impl->owner->completed)return false;
 const auto& d=impl->draws[index];const auto& input=d.inputs[0];
 return d.sequence==sequence&&d.submission==submission&&input.owner&&input.requireReadable&&
  input.texture.textureType==MTLTextureType2D&&input.texture.storageMode==MTLStorageModePrivate&&
  attackMaskPreencode81::ExactReadRootV3(input.texture,d.color.device,writes);
}
PreparedBloom::SceneDrawRejection PreparedBloom::InspectSceneDraw(size_t index,MTL4RenderPassDescriptor* __unsafe_unretained p)const{
 using Reason=SceneDrawRejection;
 if(!p)return Reason::NoDescriptor;
 if(!impl->owner)return Reason::NoOwner;
 if(index>=impl->draws.size())return Reason::Index;
 if(index+1!=impl->draws.size())return Reason::NotFinal;
 if(impl->owner->draws.size()!=impl->draws.size())return Reason::SourceCount;
 const auto& d=impl->draws[index];const auto& source=impl->owner->draws[index];
 if(d.encoded)return Reason::AlreadyEncoded;
 if(d.noop)return Reason::NoRaster;
 if(d.clear)return Reason::Clear;
 if(d.output)return Reason::PreparedOutput;
 if(d.previous)return Reason::PreparedPrevious;
 if(source.output)return Reason::SourceOutput;
 if(source.previous)return Reason::SourcePrevious;
 if(source.program!=NativeBloomProgram::Combine)return Reason::Program;
 if(!source.inputs[0].local)return Reason::NonlocalInput;
 if(source.inputs[0].actual.object)return Reason::ExternalInput;
 if(d.inputs.size()!=1)return Reason::InputCount;
 if(d.localInputs.size()!=1)return Reason::LocalReadCount;
 if(d.localInputs[0].version!=source.inputs[0].local)return Reason::LocalVersion;
 id<MTLTexture> __unsafe_unretained input=d.inputs[0].texture;
 // The local provider allocates independent private roots, never views/heaps.
 // Check those actual roots too; a generic/custom main target cannot alias one.
 if(!input)return Reason::MissingInput;
 if(input.parentTexture)return Reason::InputView;
 if(input.buffer)return Reason::InputBuffer;
 if(input.heap)return Reason::InputHeap;
 if(input.storageMode!=MTLStorageModePrivate)return Reason::InputStorage;
 if(!d.color)return Reason::MissingColor;
 if(!d.z)return Reason::MissingDepth;
 if(!d.stencil)return Reason::MissingStencil;
 const auto independent=[&](id<MTLTexture> __unsafe_unretained texture){
  if(texture==input)return Reason::AttachmentAlias;
  if(texture.parentTexture)return Reason::AttachmentView;
  if(texture.buffer)return Reason::AttachmentBuffer;
  if(texture.textureType!=MTLTextureType2D)return Reason::AttachmentType;
  if(texture.sampleCount!=1)return Reason::AttachmentSamples;
  if(texture.width!=d.color.width||texture.height!=d.color.height)return Reason::AttachmentExtent;
  return Reason::Eligible;
 };
 if(const auto reason=independent(d.color);reason!=Reason::Eligible)return reason;
 if(const auto reason=independent(d.z);reason!=Reason::Eligible)return reason;
 if(const auto reason=independent(d.stencil);reason!=Reason::Eligible)return reason;
 if(p.defaultRasterSampleCount!=1)return Reason::PassSamples;
 if(p.renderTargetWidth!=d.color.width||p.renderTargetHeight!=d.color.height)return Reason::PassExtent;
 if(p.renderTargetArrayLength>1)return Reason::PassArray;
 if(p.imageblockSampleLength)return Reason::PassImageblock;
 if(p.threadgroupMemoryLength)return Reason::PassThreadgroup;
 if(p.tileWidth||p.tileHeight)return Reason::PassTile;
 if(p.rasterizationRateMap)return Reason::PassRasterRate;
 if(p.visibilityResultBuffer)return Reason::PassVisibility;
 if(p.supportColorAttachmentMapping)return Reason::PassColorMapping;
 if([p getSamplePositions:nullptr count:0])return Reason::PassSamplePositions;
 const auto matches=[](MTLRenderPassAttachmentDescriptor* __unsafe_unretained a,id<MTLTexture> __unsafe_unretained texture){
  return a.texture==texture&&!a.resolveTexture&&a.level==0&&a.slice==0&&a.depthPlane==0&&
   a.loadAction==MTLLoadActionLoad&&a.storeAction==MTLStoreActionStore;
 };
 if(!matches(p.colorAttachments[0],d.color))return Reason::ColorDescriptor;
 if(!matches(p.depthAttachment,d.z))return Reason::DepthDescriptor;
 if(!matches(p.stencilAttachment,d.stencil))return Reason::StencilDescriptor;
 for(NSUInteger i=1;i<8;++i)if(p.colorAttachments[i].texture||p.colorAttachments[i].resolveTexture)return Reason::ExtraColor;
 return Reason::Eligible;
}
void PreparedBloom::EncodeSceneDraw(size_t index,id<MTL4RenderCommandEncoder> __unsafe_unretained e)const{
 const auto& d=impl->draws.at(index);
 Require(e!=nil&&!d.encoded&&!d.noop&&!d.clear&&!d.output&&!d.previous,
  "Borrowed Bloom operation lost its inspected main draw or was encoded twice");
 // Same input checks, raster, bindings, draw and queue dependencies as EncodeDraw.
 // Queue barriers concern other encoders; same-pass safety belongs to admission.
 for(auto& i:d.inputs)i.requireReadable();for(const auto& read:d.localInputs)read.RequireReadable();
 [e barrierAfterQueueStages:MTLStageFragment|MTLStageBlit beforeStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
 effectstate::RasterState(e,d.world,d.raster);
 [e setCullMode:d.world.cullEnabled?(d.world.cull==NativeWorldCull::Front?MTLCullModeFront:d.world.cull==NativeWorldCull::Back?MTLCullModeBack:MTLCullModeNone):MTLCullModeNone];
 [e setRenderPipelineState:d.pipeline];[e setDepthStencilState:d.depth];
 [e setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
 [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
 [e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageFragment|MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
 d.encoded=true;
}
void PreparedBloom::DidComplete()const{
 // Validate the whole frame before publishing any retirement. A late missing
 // operation must not leave earlier outputs marked completed during rollback.
 for(const auto&d:impl->draws){Require(d.encoded,"Unencoded original Bloom operation cannot retire");if(d.output)Require(d.output->producer->encoded&&d.output->producer->submissionIdentity==d.submission,"Unencoded or unrelated Bloom output cannot retire");}
 // A borrowed read may only observe N's completion; it must never publish it.
 // Validate every borrowed owner before changing any of this frame's outputs.
 for(const auto& d:impl->draws){
  for(const auto& read:d.localInputs)read.RequirePreviousComplete();
  if(d.previousRead.image)d.previousRead.RequirePreviousComplete();
 }
 for(const auto&d:impl->draws)if(d.output)d.output->producer->completed=true;
 impl->owner->completed=true;
}
struct BloomGPU::Impl {
 TransientUploadPool177 uploads177{"bloom"};
 RetiredArguments argumentPool92;
 bool initialized=false;
 std::map<ImageKey,std::shared_ptr<ImageState>>images;
 std::vector<id<MTLTexture>> freeImages;
 std::map<std::pair<unsigned,unsigned>,id<MTLSamplerState>> samplers;
 void Recycle(){for(auto i=images.begin();i!=images.end();){auto& image=i->second;if(image.use_count()!=1||!image->owner.expired()||(image->producer->encoded&&!image->producer->completed)){++i;continue;}
  const bool aliased=std::any_of(images.begin(),images.end(),[&](const auto& other){return other.first!=i->first&&other.second->texture==image->texture;});
  if(!aliased&&std::find(freeImages.begin(),freeImages.end(),image->texture)==freeImages.end())freeImages.push_back(image->texture);i=images.erase(i);
 }}
 using ProgramState=std::tuple<unsigned,MTLPixelFormat,MTLPixelFormat,MTLPixelFormat,uint64_t,bool,bool,unsigned,bool,bool>;
 template<typename Text> struct ProgramKey {Text definitions;ProgramState state;};
 struct CompareProgramKeys {
  using is_transparent=void;
  template<typename X,typename Y> bool operator()(const ProgramKey<X>& a,const ProgramKey<Y>& b)const {
   return std::tuple<std::string_view,const ProgramState&>{a.definitions,a.state}<std::tuple<std::string_view,const ProgramState&>{b.definitions,b.state};
  }
 };
 using OwnedProgramKey=ProgramKey<std::string>;
 using PipelineMap=std::map<OwnedProgramKey,id<MTLRenderPipelineState>,CompareProgramKeys>;
 std::map<std::string,id<MTLLibrary>>libraries;
 PipelineMap pipelines;
 struct RecentProfile {
  const PipelineMap::value_type* node=nullptr;
  std::size_t baseSize=0;
  unsigned profile=0;

  bool Matches(const std::string& base,unsigned wantedProfile,const ProgramState& wantedState)const {
   return node && profile==wantedProfile && baseSize==base.size() &&
    node->first.state==wantedState && node->first.definitions.compare(0,baseSize,base)==0;
  }
 };
 // Nodes own the complete key and pipeline. This map only inserts, and node
 // addresses survive insertions. Clear these hints first if erasure is added.
 std::array<RecentProfile,static_cast<std::size_t>(NativeBloomProgram::Combine)+1> recentProfiles{};
 std::shared_ptr<ImageState>Image(RuntimeLease&l,std::shared_ptr<const NativeBloomImageVersion>v){Require(v&&v->image&&v->generation,"Missing actual Bloom image version");if(v->Resource()){auto image=std::dynamic_pointer_cast<const ImageState>(v->Resource());Require(image&&image->texture.device==l.Device()&&image->owner.lock()==v,"Original Bloom image resource belongs to another device/version");return std::const_pointer_cast<ImageState>(image);}ImageKey k{v->image->identity,v->generation};if(auto i=images.find(k);i!=images.end()){Require(i->second->owner.lock()==v,"Bloom image identity/generation reused by unrelated owner");return i->second;}auto r=std::make_shared<ImageState>();r->owner=v;r->producer=v->producer;auto&im=*v->image;Require(im.width&&im.height&&im.width<=l.Capabilities().maxTextureDimension2D&&im.height<=l.Capabilities().maxTextureDimension2D,"Bloom original FBO exceeds actual device limits");auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:ColorFormat(im.format) width:im.width height:im.height mipmapped:NO];d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;auto reusable=std::find_if(freeImages.begin(),freeImages.end(),[&](id<MTLTexture> texture){return texture.width==im.width&&texture.height==im.height&&texture.pixelFormat==ColorFormat(im.format);});if(reusable!=freeImages.end()){r->texture=*reusable;freeImages.erase(reusable);}else r->texture=[l.Device()newTextureWithDescriptor:d];Require(r->texture!=nil,"Cannot allocate actual Bloom FBO texture");const auto key=std::pair{im.sampling.minFilter,im.sampling.magFilter};if(auto cached=samplers.find(key);cached!=samplers.end())r->sampler=cached->second;else{auto s=[MTLSamplerDescriptor new];s.supportArgumentBuffers=YES;s.minFilter=im.sampling.minFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;s.magFilter=im.sampling.magFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;s.mipFilter=MTLSamplerMipFilterNotMipmapped;s.sAddressMode=s.tAddressMode=MTLSamplerAddressModeClampToEdge;r->sampler=[l.Device()newSamplerStateWithDescriptor:s];Require(r->sampler!=nil,"Cannot allocate actual Bloom sampler");samplers.emplace(key,r->sampler);}v->Fulfill(r);images.emplace(k,r);return r;}
 id<MTLRenderPipelineState>Pipeline(RuntimeLease&l,const NativeBloomDraw&draw,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,unsigned depthMask,bool validation,double&ms,unsigned samples,bool identityRGBA=false,BloomPrepareDefinitions* reuse=nullptr,unsigned directProfile=0){
 const bool combine=draw.program==NativeBloomProgram::Combine;
 std::string scratch;
 if (!reuse || draw.defines.empty()) {
  auto original=draw.defines.empty()?DefaultDefines():draw.defines;
  scratch=Defines(original,depthMask,combine);
 }
 const std::string& baseDefs=reuse && !draw.defines.empty()?reuse->Text(draw.defines,depthMask,combine,scratch):scratch;
 const unsigned keyMode=BloomPipelineKeyMode();
 const bool borrowDefinitions=keyMode!=0;
 const bool coverage=!draw.clear&&draw.world.alphaToCoverage;
 const ProgramState state{unsigned(draw.program),color,depth,stencil,BlendKey(draw.surface.blend,draw.world.colorWrite),draw.clear,validation,l.SampleShadingKey(samples),coverage,identityRGBA};
 const auto programIndex=static_cast<std::size_t>(draw.program);
 RecentProfile* recent=nullptr;
 if (keyMode==2 && directProfile && programIndex<recentProfiles.size()) {
  recent=&recentProfiles[programIndex];
  if (recent->Matches(baseDefs,directProfile,state)) {
   RecordBloomProfileLookup(true);
   cpuRecovery::Record(cpuRecovery::P07,false,true,true);
   return recent->node->second;
  }
 }
 std::string profiled;
 if (directProfile) {
  profiled=baseDefs+"#define NATIVE_BLOOM_IDENTITY_MASK "+std::to_string(directProfile&15u)+"\n#define NATIVE_BLOOM_FLIP_MASK "+std::to_string(directProfile>>4)+"\n";
  RecordBloomProfileLookup(false);
 }
 const std::string& defs=directProfile?profiled:baseDefs;
 if(borrowDefinitions)if(auto p=pipelines.find(ProgramKey<std::string_view>{defs,state});p!=pipelines.end()){
  if(recent)*recent={&*p,baseDefs.size(),directProfile};
  cpuRecovery::Record(cpuRecovery::P07,false,true,true);return p->second;
 }
 OwnedProgramKey key{defs,state};
 if(!borrowDefinitions)if(auto p=pipelines.find(key);p!=pipelines.end()){cpuRecovery::Record(cpuRecovery::P07,true,false,true);return p->second;}
 cpuRecovery::Record(cpuRecovery::P07,true,false,false);auto start=Clock::now();NSError*error=nil;id<MTLLibrary>library=nil;if(auto i=libraries.find(defs);i!=libraries.end())library=i->second;else{auto descriptor=[MTL4LibraryDescriptor new];descriptor.name=@"Exact31657 complete Bloom program family";descriptor.source=String(defs+bloom::SHADER);auto options=[MTLCompileOptions new];options.mathMode=MTLMathModeSafe;options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ConfigureInterventionColorMath(options);descriptor.options=options;library=l.NewLibrary(descriptor,&error);Require(library!=nil,"Cannot compile exact original Bloom shaders: "+Error(error));libraries.emplace(defs,library);}
 auto p=[MTL4RenderPipelineDescriptor new];p.rasterSampleCount=samples;p.alphaToCoverageState=coverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;auto v=[MTL4LibraryFunctionDescriptor new],f=[MTL4LibraryFunctionDescriptor new];v.library=f.library=library;v.name=@"BloomVertex";f.name=String(Entry(draw.program,identityRGBA));p.vertexFunctionDescriptor=v;p.fragmentFunctionDescriptor=f;p.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;auto a=p.colorAttachments[0];a.pixelFormat=color;auto b=draw.surface.blend;if(draw.clear)b.enabled=false;a.blendingState=b.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;a.sourceRGBBlendFactor=effectstate::Factor(b.sourceColor);a.destinationRGBBlendFactor=effectstate::Factor(b.destinationColor);a.sourceAlphaBlendFactor=effectstate::Factor(b.sourceAlpha);a.destinationAlphaBlendFactor=effectstate::Factor(b.destinationAlpha);a.rgbBlendOperation=Equation(b.colorEquation);a.alphaBlendOperation=Equation(b.alphaEquation);auto m=draw.world.colorWrite;a.writeMask=MTLColorWriteMask((m[0]?MTLColorWriteMaskRed:0)|(m[1]?MTLColorWriteMaskGreen:0)|(m[2]?MTLColorWriteMaskBlue:0)|(m[3]?MTLColorWriteMaskAlpha:0));auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);p.options=options;auto pipeline=l.NewRenderPipeline(p,&error);Require(pipeline!=nil,"Cannot compile exact Bloom actual attachment pipeline: "+Error(error));const auto inserted=pipelines.emplace(key,pipeline);
 if(recent)*recent={&*inserted.first,baseDefs.size(),directProfile};
 ms+=Milliseconds(start);return pipeline;}
};
BloomGPU::BloomGPU():impl(std::make_unique<Impl>()){}BloomGPU::~BloomGPU()=default;
void BloomGPU::Initialize(RuntimeLease&l,MTLPixelFormat color,MTLPixelFormat depth,MTLPixelFormat stencil,bool validation,double&ms,unsigned samples){NativeBloomDraw d;d.defines=DefaultDefines();for(auto hdr:{MTLPixelFormatRG11B10Float,MTLPixelFormatRGBA16Float})for(auto p:{NativeBloomProgram::Bright,NativeBloomProgram::Downsample,NativeBloomProgram::Upsample,NativeBloomProgram::FinalUpsample,NativeBloomProgram::Combine}){d.program=p;impl->Pipeline(l,d,p==NativeBloomProgram::Combine?color:hdr,p==NativeBloomProgram::Combine?depth:MTLPixelFormatInvalid,p==NativeBloomProgram::Combine?stencil:MTLPixelFormatInvalid,p==NativeBloomProgram::Bright?12u:0u,validation,ms,p==NativeBloomProgram::Combine?samples:1);}impl->initialized=true;}

bool BloomGPU::Initialized()const noexcept{return impl->initialized;}
void BloomGPU::ClearResources(){impl->uploads177.Clear();impl->images.clear();impl->freeImages.clear();impl->argumentPool92.Clear();}
ResolvedBloomImage BloomGPU::Resolve(RuntimeLease& l,std::shared_ptr<const NativeBloomImageVersion> version,uint64_t submission){
 auto image=impl->Image(l,version);
 return ResolveBloomRead158(l,PrepareBloomRead158(l,std::move(image),std::move(version),submission));
}
std::unique_ptr<PreparedBloom>BloomGPU::Prepare(RuntimeLease&l,std::shared_ptr<const NativeBloomFrame>frame,const WorldCamera&camera,uint32_t logicalWidth,uint32_t logicalHeight,id<MTLTexture>sceneColor,id<MTLTexture>sceneDepth,id<MTLTexture>sceneStencil,const BloomImageResolver&resolver,bool validation,double&ms,uint64_t submission){
 impl->Recycle();
 if(!frame||frame->draws.empty())return{};Require(submission!=0,"Bloom requires the common actual submission identity");Require(sceneColor!=nil,"Bloom final composite needs actual scene color");auto result=std::make_unique<PreparedBloom>();result->impl->owner=frame;
 impl->uploads177.BeginBatch(l.Device());
 impl->argumentPool92.BeginBatch(l);
 // Opt-in local descriptor only: the original pool/lease/holder lifetime is unchanged.
 static const bool hoistPrepareDescriptor95=[] {const char* v=std::getenv("BAR_LOCAL_EFFECT_PREPARE_DESCRIPTOR_HOIST95");return v&&std::strcmp(v,"1")==0;}();
 __strong MTL4ArgumentTableDescriptor* prepareDescriptor95=nil;
 auto canonicalPrepareDescriptor95=[](MTL4ArgumentTableDescriptor* value){return value&&value.initializeBindings&&!value.supportAttributeStrides&&value.maxBufferBindCount==2&&value.maxTextureBindCount==4&&value.maxSamplerStateBindCount==4;};
 auto upload177=[&](const void* bytes,size_t length){
  return UploadTransient177(l,impl->uploads177,result->impl->uploads177,bytes,length,
   [&]{return Upload(l,bytes,length);});
 };
 // One bounded, per-prepare immutable quad witness. No cross-frame or
 // context cache; the first original upload retains its full token/lease.
 // A byte mismatch always takes the original independent upload.
 static const bool reuseVertices94=[] {const char* v=std::getenv("BAR_LOCAL_BLOOM_VERTEX_REUSE94");return v&&v[0]=='1'&&v[1]=='\0';}();
 std::array<unsigned char,96> firstVertexBytes94;
 __strong id<MTLBuffer> firstVertexBuffer94=nil;
 auto uploadVertices94=[&](const auto& vertices)->id<MTLBuffer>{
  static_assert(sizeof(vertices)==96);
  if(!reuseVertices94)return upload177(vertices.data(),sizeof(vertices));
  if(firstVertexBuffer94&&std::memcmp(firstVertexBytes94.data(),vertices.data(),sizeof(vertices))==0){
   // Retain the original registration guard/dedup semantics at this draw.
   l.AddAllocation(firstVertexBuffer94);
   return firstVertexBuffer94;
  }
  auto vb=upload177(vertices.data(),sizeof(vertices));
  Require(vb!=nil,"Bloom immutable vertex upload returned nil");
  if(!firstVertexBuffer94){
   std::memcpy(firstVertexBytes94.data(),vertices.data(),sizeof(vertices));
   firstVertexBuffer94=vb;
  }
  return vb;
 };
 std::optional<BloomPrepareDefinitions> definitions;
 if (ReuseBloomPrepareDefinitions()) definitions.emplace();
uint64_t prior=0;
 for(auto&draw:frame->draws){ValidateNativeBloomDraw(draw);Require(draw.sequence>prior,"Bloom source operations out of order");prior=draw.sequence;PreparedBloom::Impl::Draw d{};d.sequence=draw.sequence;d.submission=submission;d.world=draw.world;Require(d.world.frontPolygonMode==NativePolygonMode::Fill&&d.world.backPolygonMode==NativePolygonMode::Fill,"Original Bloom non-fill raster consumer is not yet connected");d.clear=draw.clear;d.clearColor=draw.clearColor;d.color=sceneColor;d.z=sceneDepth;d.stencil=sceneStencil;
  if(draw.output){d.output=impl->Image(l,draw.output);RequireBloomWritable158(*d.output);d.color=d.output->texture;d.z=d.stencil=nil;d.world.depthTest=d.world.depthWrite=d.world.stencilTest=false;if(draw.previous)d.previous=impl->Image(l,draw.previous);}
  // These inputs are original immutable named images. Only the final output
  // uses the main sample count; do not resolve or replace named map/model depth.
  Require(d.color.sampleCount && [l.Device() supportsTextureSampleCount:d.color.sampleCount],"Bloom output sample count is unsupported");
  for(auto attachment:{d.z,d.stencil})if(attachment)Require(attachment.device==d.color.device&&
   attachment.width==d.color.width&&attachment.height==d.color.height&&attachment.sampleCount==d.color.sampleCount,
   "Bloom output depth/stencil differs from the actual color storage");
  auto original=camera;if(draw.surface.viewport){auto&v=*draw.surface.viewport;original.viewport={v.x,v.y,int32_t(v.width),int32_t(v.height)};}
  // Original RenderToTexture supplies the actual private image viewport;
  // the final combine retains the original main framebuffer viewport.
  auto scissor=draw.surface.scissor;if(scissor&&!scissor->windowCoordinates){scissor->x+=camera.viewport[0];scissor->y+=camera.viewport[1];scissor->windowCoordinates=true;}
  if(draw.clear)original.viewport={0,0,int32_t(d.color.width),int32_t(d.color.height)};
  auto raster=effectstate::Viewport(original,uint32_t(d.color.width),uint32_t(d.color.height),draw.output?uint32_t(d.color.width):logicalWidth,draw.output?uint32_t(d.color.height):logicalHeight,scissor);d.noop=!raster||(!draw.clear&&d.world.cullEnabled&&(d.world.cull==NativeWorldCull::FrontAndBack||(d.world.cull==NativeWorldCull::Front&&draw.vertices==MakeNativeBloomTexRect(-1,-1,1,1,0,0,1,1))));if(raster)d.raster=*raster;
  // Source no-coverage/cull-both has no fragment samples or writes. Retain
  // actual prior storage, including its undefined-storage state; no clear is invented.
  // Storage follows the immutable version; never replace an image already
  // retained by a later generic UI argument table.
  if(draw.output&&draw.clear){d.raster.viewport={0,0,double(d.color.width),double(d.color.height),0,1};d.world.depthTest=d.world.depthWrite=d.world.stencilTest=d.world.cullEnabled=false;}
  Uniform u{};u.source=simd_make_float4(draw.uniforms.sourceTexelSize[0],draw.uniforms.sourceTexelSize[1],draw.uniforms.filterRadius,0);u.bright=simd_make_float4(draw.uniforms.illuminationThreshold,draw.uniforms.kneeWidth,draw.uniforms.glowAmplifier,draw.uniforms.maxBrightContribution);u.temporal=simd_make_float4(draw.uniforms.historyMix,draw.uniforms.bloomNorm,float(draw.uniforms.debugDraw),camera.clipDepth==ClipDepthConvention::ZeroToOne?1:0);
  u.alphaConfig=simd_make_float4(draw.surface.alphaTest.enabled,draw.surface.alphaTest.reference,unsigned(draw.surface.alphaTest.compare),0);
  // A proved whole-attachment overwrite needs no old-image copy. Additive
  // upsampling, masks and partial/scissored coverage retain the real prior contents.
  const auto& v=d.raster.viewport;const auto& sc=d.raster.scissor;
  const auto expected=MakeNativeBloomTexRect(-1,-1,1,1,0,0,1,1);
  d.copyPrevious=!(draw.output&&!d.noop&&!draw.surface.blend.enabled&&!draw.surface.alphaTest.enabled&&!draw.world.alphaToCoverage&&draw.vertices==expected&&std::all_of(draw.world.colorWrite.begin(),draw.world.colorWrite.end(),[](bool x){return x;})&&v.originX==0&&v.originY==0&&v.width==d.color.width&&v.height==d.color.height&&sc.x==0&&sc.y==0&&sc.width==d.color.width&&sc.height==d.color.height);
  if(d.previous&&(d.noop||d.copyPrevious))
   d.previousRead=PrepareBloomRead158(l,d.previous,draw.previous,submission);
  MTL4ArgumentTableDescriptor* desc=nil;
  if(hoistPrepareDescriptor95&&canonicalPrepareDescriptor95(prepareDescriptor95))desc=prepareDescriptor95;
  else{
   desc=[MTL4ArgumentTableDescriptor new];desc.maxBufferBindCount=2;desc.maxTextureBindCount=desc.maxSamplerStateBindCount=4;desc.initializeBindings=YES;
   if(hoistPrepareDescriptor95&&canonicalPrepareDescriptor95(desc))prepareDescriptor95=desc;
  }
  NSError*error=nil;
  if(desc.initializeBindings&&!desc.supportAttributeStrides){
   if(!result->impl->argumentLifetime92){
    result->impl->argumentLifetime92=[M4BloomArgumentLifetime92 new];
    Require(result->impl->argumentLifetime92!=nil,"Cannot retain Bloom argument ownership");
    // The actual runtime retained graph must own the SAME holder before a
    // reusable slot is reserved. ObjC argument-table retention alone is not
    // sufficient to prevent pool-token recycling after feedback/failure.
    l.Retain(result->impl->argumentLifetime92);
   }
   d.arguments=impl->argumentPool92.Acquire(l,desc,result->impl->argumentLifetime92->slots,&error);
  }else{
   // Preserve original behavior for any noncanonical descriptor.
   d.arguments=[l.Device()newArgumentTableWithDescriptor:desc error:&error];
   Require(d.arguments!=nil,"Cannot allocate Bloom original texture table: "+Error(error));
   l.Retain(d.arguments);
  }
  unsigned depthMask=0;std::array<NativeDeferredPostprocessEpoch,3> modelEpochs;
  for(unsigned unit=0;unit<4;++unit){const auto&input=draw.inputs[unit];const auto&s=input.local?input.local->image->sampling:input.actual.object?input.actual.object->sampling:input.actual.defaultSampling;u.swizzle[unit]=simd_make_uint4(s.swizzle[0],s.swizzle[1],s.swizzle[2],s.swizzle[3]);u.depthMode[unit]=s.depthMode;}
  if(!draw.clear&&!d.noop)ForInputUnits95(draw,[&](unsigned unit){auto&input=draw.inputs[unit];ResolvedBloomImage image;if(input.local){
   auto read=PrepareBloomRead158(l,impl->Image(l,input.local),input.local,submission);
   image=ResolveBloomRead158(l,read);d.localInputs.push_back(std::move(read));
  }else{Require(bool(resolver),"Bloom genuine GBuffer/stencil resolver is not installed");image=resolver(l,input.actual);}
   // Original Bright sampler units: diffuse1, emission3, modeldepth5, mapdepth5.
   if(draw.program==NativeBloomProgram::Bright){Require(!input.local,"Bloom Bright GBuffer inputs cannot use private effect storage");if(unit<2)ValidateModelColorInput(input.actual,image,unit==0?1:3,submission);else ValidateDepthInput(input.actual,image,unit==2,submission);}
   Require(image.texture&&image.sampler&&image.owner,"Bloom actual sampler owner/image missing");Require(bool(image.requireReadable),"Bloom sampled image lacks its actual producer readability check");Require(image.texture.textureType==MTLTextureType2D,"Bloom original sampler2D cannot silently sample an unresolved multisample image");if(draw.program==NativeBloomProgram::Bright&&unit<3)modelEpochs[unit]=image.deferredEpoch;if(draw.program==NativeBloomProgram::Bright&&unit==3)Require(bool(image.deferredEpoch.actualProducer),"Bloom map depth lacks independent actual producer provenance");
   // Original31657 vertex shaders derive these flat values from textureSize(source,0).
   if(unit==0&&(draw.program==NativeBloomProgram::Downsample||draw.program==NativeBloomProgram::Upsample)){Require(image.texture.width&&image.texture.height,"Bloom source textureSize is empty");u.source.x=1.f/float(image.texture.width);u.source.y=1.f/float(image.texture.height);u.source.w=draw.program==NativeBloomProgram::Downsample&&image.texture.width==draw.defines.at("HSX")&&image.texture.height==draw.defines.at("HSY")?1.f:0.f;}
   if(DepthFormat(image.texture.pixelFormat))depthMask|=1u<<unit;if(image.flipV)u.flip.x|=1u<<unit;[d.arguments setTexture:image.texture.gpuResourceID atIndex:unit];[d.arguments setSamplerState:image.sampler.gpuResourceID atIndex:unit];l.AddAllocation(image.texture);l.Retain(image.sampler);d.inputs.push_back(std::move(image));});
  if(!draw.clear&&!d.noop&&draw.program==NativeBloomProgram::Bright)ValidateNativeDeferredModelEpochs(modelEpochs);
  d.downsampleSwizzle=SelectDownsampleSwizzle(draw.program,draw.clear,d.noop,depthMask,u.swizzle[0]);
  const bool combineDirect=draw.program==NativeBloomProgram::Combine;
  const bool upDirect=draw.program==NativeBloomProgram::Upsample||draw.program==NativeBloomProgram::FinalUpsample;
  unsigned directMask=0;
  if((combineDirect||upDirect)&&!d.clear&&!d.noop&&d.color.sampleCount==1&&!InterventionFastMathEnabled()){
   ForInputUnits95(draw,[&](unsigned unit){
    const auto sw=u.swizzle[unit];
    if(draw.inputs[unit].local&&!(depthMask&(1u<<unit))&&sw.x==0x1903u&&sw.y==0x1904u&&sw.z==0x1905u&&sw.w==0x1906u)directMask|=1u<<unit;
   });
  }
  const unsigned directProfile=directMask|((u.flip.x&directMask)<<4);
  static const unsigned selected=[](){const char* v=std::getenv("BAR_NATIVE_BLOOM_COLOR_VARIANT");if(!v||!*v)return 3u;return v&&std::strcmp(v,"1")==0?1u:v&&std::strcmp(v,"2")==0?2u:v&&std::strcmp(v,"3")==0?3u:0u;}();
  const unsigned active=directProfile&&((combineDirect&&(selected&1u))||(upDirect&&(selected&2u)))?directProfile:0u;
  if(active){static std::atomic<unsigned> reported{0};unsigned bit=1u<<unsigned(draw.program);if(!(reported.fetch_or(bit)&bit))LOG("[BloomColorVariant] active program=%u profile=%u",unsigned(draw.program),active);}

  auto vertices=draw.clear?MakeNativeBloomTexRect(-1,-1,1,1,0,0,1,1):draw.vertices;auto vb=uploadVertices94(vertices),ub=upload177(&u,sizeof(u));[d.arguments setAddress:ub.gpuAddress atIndex:0];[d.arguments setAddress:vb.gpuAddress atIndex:1];d.pipeline=impl->Pipeline(l,draw,d.color.pixelFormat,d.z?d.z.pixelFormat:MTLPixelFormatInvalid,d.stencil?d.stencil.pixelFormat:MTLPixelFormatInvalid,depthMask,validation,ms,unsigned(d.color.sampleCount),d.downsampleSwizzle==DownsampleSwizzle::IdentityRGBA,definitions?&*definitions:nullptr,active);d.depth=effectstate::Depth(l,d.world,d.stencil?d.stencil.pixelFormat:MTLPixelFormatInvalid);l.Retain(d.pipeline);l.AddAllocation(d.color);if(d.z)l.AddAllocation(d.z);if(d.stencil)l.AddAllocation(d.stencil);if(d.previous)l.AddAllocation(d.previous->texture);result->impl->draws.push_back(std::move(d));
 }
 return result;
}
}
