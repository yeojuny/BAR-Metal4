#include "DriverBank89.h"
#include <sys/sysctl.h>
#include "DecalDriver89.h"
#include "DriverExactType89.h"
#include "GroundDecalAttribution89.h" // decalattr89
#include "GroundDecalChargedDirectObserver89.h" // chargeddirect89
#include "GroundDecalTypeCert89.h" // typecert89
#include <cstdio>
#include "DecalCapacityChecked89.h"
#include "Metal4GroundDecalDepthMapping.h"
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4GroundDecal.h"
#include "Metal4InterventionMath.h"
#include "NativeGroundDecalShaders.h"
#include "NativeGroundDecalExpiredTrackPrefix.h"
#include "Metal4GroundDecalIndexPolicyG01.h"
#include "System/Log/ILog.h"
#include <objc/runtime.h>
#include <atomic>
#include <bit>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <cstdlib>
#include <cstring>
#include <map>
#include <optional>
#include <tuple>
#include <utility>
#include <mutex>
#include "Rendering/Textures/Bitmap.h"
#include "fmt/format.h"

namespace rendering {
namespace {
struct DecalDumpRequest { uint64_t generation; std::string extension; };
std::atomic<bool> pendingDecalDump{false};
std::mutex decalDumpMutex;
std::optional<DecalDumpRequest> decalDump;
}
void RequestNativeGroundDecalAtlasDump(uint64_t generation,const std::string& extension)
{
	std::lock_guard lock(decalDumpMutex);
	if (decalDump) {
		LOG_L(L_WARNING, "[TextureAtlas] A Metal decal atlas export is already queued");
		return;
	}
	decalDump=DecalDumpRequest{generation,extension};
	pendingDecalDump.store(true,std::memory_order_release);
}
static std::optional<DecalDumpRequest> TakeNativeGroundDecalAtlasDump()
{
	if (!pendingDecalDump.load(std::memory_order_acquire)) return {};
	std::lock_guard lock(decalDumpMutex);
	pendingDecalDump.store(false,std::memory_order_release);
	return std::exchange(decalDump,std::nullopt);
}
void CancelNativeGroundDecalAtlasDump()
{
	if (TakeNativeGroundDecalAtlasDump()) {
		LOG_L(L_WARNING,"[TextureAtlas] Metal decal atlas export cancelled: no matching draw available");
	}
}
}

#include "Metal4CPURecoveryCensus.h"
namespace rendering::metal4 {
namespace {
id<MTLBuffer> Buffer(RuntimeLease& l,const void* p,size_t n,const char* label,bool optional=false){Require(p&&n,"Original decal buffer empty");auto b=[l.Device() newBufferWithBytes:p length:n options:MTLResourceStorageModeShared];if(optional&&!b)return nil;Require(b!=nil,"Cannot allocate original decal buffer");b.label=String(label);l.AddAllocation(b);return b;}
// Keep real allocator failure distinct from API size rejection. The old buffer
// helper retains/labels/registers the same immutable source bytes on success.
id<MTLBuffer> InstanceBuffer89(RuntimeLease& l,const void* p,size_t n,const char* label,bool optional=false) {
    if(!decalcapacity89::Enabled())return Buffer(l,p,n,label,optional);
    const size_t maximum=l.Device().maxBufferLength;
    if(!decalcapacity89::Fits(n,maximum)){
        if(optional)return nil;
        throw std::length_error(fmt::format("Original ground decal instance upload needs {} bytes; Metal device maxBufferLength is {}",n,maximum));
    }
    auto b=Buffer(l,p,n,label,true);
    if(!b&&!optional)throw std::runtime_error(fmt::format("Metal returned nil allocating {} bytes for original ground decal instances (device maxBufferLength {})",n,maximum));
    return b;
}
MTLPixelFormat Format(WorldTextureFormat f){switch(f){case WorldTextureFormat::RGBA8Unorm:return MTLPixelFormatRGBA8Unorm;case WorldTextureFormat::BGRA8Unorm:return MTLPixelFormatBGRA8Unorm;case WorldTextureFormat::BC1RGBA:return MTLPixelFormatBC1_RGBA;case WorldTextureFormat::BC2RGBA:return MTLPixelFormatBC2_RGBA;case WorldTextureFormat::BC3RGBA:return MTLPixelFormatBC3_RGBA;case WorldTextureFormat::BC4Unorm:return MTLPixelFormatBC4_RUnorm;case WorldTextureFormat::BC5Unorm:return MTLPixelFormatBC5_RGUnorm;case WorldTextureFormat::BC7RGBA:return MTLPixelFormatBC7_RGBAUnorm;case WorldTextureFormat::BC7RGBASRGB:return MTLPixelFormatBC7_RGBAUnorm_sRGB;}throw std::invalid_argument("Original decal source format unknown");}
id<MTL4ArgumentTable> Arguments(RuntimeLease& l,uint32_t buffers,uint32_t textures,uint32_t samplers){auto d=[MTL4ArgumentTableDescriptor new];d.maxBufferBindCount=buffers;d.maxTextureBindCount=textures;d.maxSamplerStateBindCount=samplers;d.initializeBindings=YES;auto a=[l.Device() newArgumentTableWithDescriptor:d error:nil];Require(a!=nil,"Cannot allocate original decal argument table");l.Retain(a);return a;}
struct AtlasResources {
	std::shared_ptr<const NativeGroundDecalAtlas> source;
	__strong id<MTLTexture> texture=nil;
	std::vector<id<MTLTexture>> inputs;
	__strong id<MTLBuffer> vertices=nil;
	std::vector<NativeGroundDecalAtlasDraw> draws;
	bool ready=false;
};
constexpr size_t DecalR8Small89=8u*1024u*1024u,DecalR8MaxSlot89=64u*1024u*1024u;
bool R8Enabled() {static const bool yes=[] {const char* v=std::getenv("BAR_R8_DECAL");return v==nullptr||*v==0||std::strcmp(v,"1")==0;}();return yes;}
bool R8Adaptive(){static const bool yes=[] {const char* v=std::getenv("BAR_R8_ADAPTIVE_POOL");return v==nullptr||*v==0||std::strcmp(v,"1")==0;}();return yes;}
bool R8Trace() {static const bool yes=[] {const char* v=std::getenv("BAR_R8_DECAL_TRACE");return v&&std::strcmp(v,"1")==0;}();return yes;}
struct InstanceResources {
	std::shared_ptr<const NativeGroundDecalInstances> source;
	GroundDecalExpiredTrackPrefix prefix;
 bool allTracks=false;bool exactTypeUsed89=false;decaldriver89::Epoch directEpoch;
	__strong id<MTLBuffer> buffer=nil;

	size_t Count() const noexcept {return decaldriver89::Rows(source).size()-prefix.rows;}
};
struct AtlasPassDraw {uint32_t page=0,level=0;__strong id<MTL4ArgumentTable> arguments=nil;};
struct alignas(16) AtlasUniforms {std::array<float,4> clamp{};std::array<uint32_t,4> flags{};};
const std::filesystem::path& CoverageDirectory()
{
    static const std::filesystem::path directory=[] {
        const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_COVERAGE_DIR");
        return value?std::filesystem::path(value):std::filesystem::path{};
    }();
    return directory;
}

constexpr unsigned coverageTypes=5;
constexpr unsigned coverageStages=2;
constexpr uint32_t coverageMagic=0x47444331u;
constexpr size_t trackPassCapacity=4194304;
constexpr std::array<const char*,3> diagnosticAttachments={"color","depth","stencil"};

bool DiscardRejected()
{
    static const bool enabled=[] {
        const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_DISCARD_REJECTED");
        return value && std::strcmp(value,"1")==0;
    }();
    return enabled;
}

bool TrackOnlyRequested()
{
 static const bool enabled=[] {const char* v=std::getenv("BAR_NATIVE_GROUND_DECAL_TRACK_ONLY");return !v||!*v||std::strcmp(v,"1")==0;}();
 return enabled&&!InterventionFastMathEnabled();
}
bool TrackOnlyCensus()
{
 static const bool diagnostic=std::getenv("BAR_NATIVE_GROUND_DECAL_PROJECTION_SAME_INPUT_DIR")!=nullptr;
 return TrackOnlyRequested()||diagnostic;
}
bool TrackMinimap(MTLPixelFormat f)
{
 return f==MTLPixelFormatBC1_RGBA||f==MTLPixelFormatRGBA8Unorm||f==MTLPixelFormatBGRA8Unorm;
}
bool SkipUnusedTerrainColor(uint32_t samples,MTLPixelFormat minimapFormat)
{
	static const bool enabled=[] {
		const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_SKIP_UNUSED_TERRAIN_COLOR");
		return value&&std::strcmp(value,"1")==0;
	}();
	return enabled&&samples==1&&!InterventionFastMathEnabled()&&
		(minimapFormat==MTLPixelFormatBC1_RGBA||minimapFormat==MTLPixelFormatRGBA8Unorm||
		 minimapFormat==MTLPixelFormatBGRA8Unorm);
}
bool TrimExpiredTrackPrefix(uint32_t samples)
{
	static const bool enabled=[] {
		const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_EXPIRED_TRACK_PREFIX");
		return value&&std::strcmp(value,"1")==0;
	}();
	return enabled&&samples==1&&!InterventionFastMathEnabled();
}

id<MTLTexture> WorldPositionsForDraw(RuntimeLease& lease,const NativeGroundDecalFrame& frame,
	const GroundDecalSceneImages& images,size_t instances)
{
	static const bool enabled=[] {
		const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_WORLD_POSITION_REUSE");
		return value && std::strcmp(value,"1")==0;
	}();
	if (!enabled || !instances || frame.sampleCount!=1 || frame.highQuality ||
	    InterventionFastMathEnabled() || !images.bottomAlignedTerrainSnapshotThisDraw)
		return nil;

	auto depth=images.terrainDepth.texture;
	const auto width=depth.width, height=depth.height;
	// Even origins and dimensions keep the raster's 2x2 derivative quads inside
	// the cache, including helper lanes at the outer attachment edges.
	const auto& map=images.fragmentToLogical;
	if ((width&1) || (height&1) || map[0]!=1 || map[1]!=-1 || map[2]!=0 || map[3]<float(height))
		return nil;

	// The terrain snapshot pool grants this image to one live draw at a time.
	// Its lease pins the storage until retirement, including failed submissions.
	// Associate only the allocation. Each draw regenerates every pixel from scratch.
	static char worldPositionsKey;
	id<MTLTexture> positions=objc_getAssociatedObject(depth,&worldPositionsKey);
	if (!positions) {
		auto td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Uint
			width:width height:height mipmapped:NO];
		td.storageMode=MTLStorageModePrivate;
		td.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite;
		positions=[lease.Device() newTextureWithDescriptor:td];
		if (!positions) return nil;
		positions.label=@"GroundDecal same-draw world positions";
		objc_setAssociatedObject(depth,&worldPositionsKey,positions,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	}
	lease.AddAllocation(positions);
	return positions;
}
}
struct PreparedGroundDecal::Impl {
 decalattrib89::Witness attribution89; // decalattr89
 chargeddirect89::Witness chargedWitness89; // chargeddirect89
 typecert89::Witness typeWitness89; // typecert89
 std::shared_ptr<driverbank89::Ticket> directTicketV3;bool directCompletedV3=false;
 __strong id<MTLBuffer> driverQARead=nil;
 uint64_t driverQAAddr=0,driverQARev=0;size_t driverQABytes=0;bool driverQABlit=false;bool actualTrackPipeline89=false;
	std::shared_ptr<const NativeGroundDecalFrame> frame;
	std::shared_ptr<AtlasResources> atlas;
	std::shared_ptr<InstanceResources> instances;
	__strong id<MTLRenderPipelineState> surfacePipeline=nil,atlasPipeline=nil;
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTL4ArgumentTable> arguments=nil;
	__strong id<MTLTexture> worldPositions=nil;
	__strong id<MTLComputePipelineState> worldPositionPipeline=nil;
	bool worldPositionsEncoded=false;
	// Immutable per-preparation upload, retained by this packet AND the lease.
	// Never mutated or cached; normal and failed-submission owners are unchanged.
	__strong id<MTLBuffer> indicesG01=nil;
    __strong id<MTLBuffer> coverageCounters=nil;
    __strong id<MTLBuffer> trackPasses=nil,trackPassCount=nil;
    std::array<id<MTLBuffer>,3> attachments{};
    std::array<uint32_t,2> attachmentExtent{};
    unsigned coverageTick=0;
    bool readbackEncoded=false;
    bool usedIndexedDraw=false;
	bool probeG01=false;
	unsigned probeReasonG01=0;
	struct DumpPlane {
		uint32_t page,level,width,height;
		size_t pitch;
		__strong id<MTLBuffer> buffer;
	};
	std::string dumpExtension;
	std::vector<DumpPlane> dumpPlanes;
	std::vector<AtlasPassDraw> atlasDraws;
	bool dependenciesEncoded=false,encoded=false;
};
PreparedGroundDecal::PreparedGroundDecal(std::unique_ptr<Impl> v):impl(std::move(v)){}
PreparedGroundDecal::~PreparedGroundDecal()=default;
id<MTLTexture> PreparedGroundDecal::Atlas()const{return impl->atlas->texture;}
uint32_t PreparedGroundDecal::AtlasDrawCount()const{return uint32_t(impl->atlasDraws.size());}
void PreparedGroundDecal::EncodeDependencies(id<MTL4CommandBuffer> command)
{
	Require(!impl->dependenciesEncoded,"Original decal atlas encoded twice");
	id<MTL4RenderCommandEncoder> e=nil;uint32_t page=~0u,level=~0u;
	for(const auto& d:impl->atlasDraws){
		if(d.page!=page||d.level!=level){if(e){[e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[e endEncoding];}page=d.page;level=d.level;
			auto pass=[MTL4RenderPassDescriptor new];auto a=pass.colorAttachments[0];a.texture=impl->atlas->texture;a.slice=page;a.level=level;a.loadAction=MTLLoadActionDontCare;a.storeAction=MTLStoreActionStore;
			e=[command renderCommandEncoderWithDescriptor:pass];Require(e!=nil,"Cannot encode original decal atlas page/mip");
			const auto w=std::max(1u,impl->atlas->source->width>>level),h=std::max(1u,impl->atlas->source->height>>level);
			[e setViewport:MTLViewport{0,0,double(w),double(h),0,1}];[e setScissorRect:MTLScissorRect{0,0,w,h}];
			[e setRenderPipelineState:impl->atlasPipeline];[e setDepthStencilState:impl->depth];[e setCullMode:MTLCullModeNone];[e setTriangleFillMode:MTLTriangleFillModeFill];[e setDepthBias:0 slopeScale:0 clamp:0];
		}
		[e setArgumentTable:d.arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
	}
	if(e){[e barrierAfterStages:MTLStageFragment beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[e endEncoding];}
	if (!impl->dumpPlanes.empty()) {
		auto copy=[command computeCommandEncoder];
		if (!copy) {
			LOG_L(L_WARNING,"[TextureAtlas] Cannot encode Metal decal atlas readback");
			impl->dumpPlanes.clear();
		} else {
			copy.label=@"Metal decal atlas dump";
			[copy barrierAfterQueueStages:MTLStageFragment beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
			for (const auto& plane:impl->dumpPlanes)
				[copy copyFromTexture:impl->atlas->texture sourceSlice:plane.page sourceLevel:plane.level
					sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(plane.width,plane.height,1)
					toBuffer:plane.buffer destinationOffset:0 destinationBytesPerRow:plane.pitch destinationBytesPerImage:0];
			[copy endEncoding];
		}
	}
	if(impl->driverQARead){
  Require(!impl->driverQABlit&&impl->driverQAAddr==impl->instances->buffer.gpuAddress,"Driver89 packet source changed");
  auto c=[command computeCommandEncoder];Require(c!=nil,"Driver89 proof encoder unavailable");
  const auto n=impl->driverQABytes;auto src=impl->instances->buffer,dst=impl->driverQARead;
  [c barrierAfterQueueStages:MTLStageVertex|MTLStageFragment|MTLStageDispatch|MTLStageBlit beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
  [c copyFromBuffer:src sourceOffset:0 toBuffer:dst destinationOffset:0 size:n];
  [c copyFromBuffer:src sourceOffset:n-384 toBuffer:dst destinationOffset:n size:192];
  [c barrierAfterStages:MTLStageBlit beforeQueueStages:MTLStageVertex|MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];[c endEncoding];impl->driverQABlit=true;
 }
 impl->dependenciesEncoded=true;
}
void PreparedGroundDecal::EncodeWorldPositions(id<MTL4CommandBuffer> command)
{
	if (!impl->worldPositions) return;
	Require(impl->dependenciesEncoded && !impl->worldPositionsEncoded,"GroundDecal world position encode order differs");
	auto compute=[command computeCommandEncoder];
	Require(compute!=nil,"Cannot encode GroundDecal world positions");
	compute.label=@"GroundDecal same-draw world positions";
	[compute barrierAfterQueueStages:MTLStageBlit beforeStages:MTLStageDispatch visibilityOptions:MTL4VisibilityOptionDevice];
	[compute setComputePipelineState:impl->worldPositionPipeline];
	[compute setArgumentTable:impl->arguments];
	[compute dispatchThreads:MTLSizeMake(impl->worldPositions.width,impl->worldPositions.height,1)
		threadsPerThreadgroup:MTLSizeMake(8,8,1)];
	[compute barrierAfterStages:MTLStageDispatch beforeQueueStages:MTLStageFragment visibilityOptions:MTL4VisibilityOptionDevice];
	[compute endEncoding];
	impl->worldPositionsEncoded=true;
}
void PreparedGroundDecal::Encode(id<MTL4RenderCommandEncoder> e)
{
	Require(impl->dependenciesEncoded&&!impl->encoded,"Original ground decal pass order differs");
	Require(!impl->worldPositions || impl->worldPositionsEncoded,"GroundDecal world positions are missing for this draw");
	[e setRenderPipelineState:impl->surfacePipeline];[e setDepthStencilState:impl->depth];[e setFrontFacingWinding:MTLWindingCounterClockwise];[e setCullMode:MTLCullModeBack];[e setDepthClipMode:MTLDepthClipModeClip];[e setTriangleFillMode:MTLTriangleFillModeFill];[e setDepthBias:0 slopeScale:0 clamp:0];
	[e setArgumentTable:impl->arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
	const auto count=impl->instances->Count();
	const bool indexed=impl->indicesG01&&[e respondsToSelector:@selector(drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferLength:instanceCount:baseVertex:baseInstance:)];
	if(count){
		if(indexed){
			// GPU address includes byte offset zero; count is in UInt16 elements,
			// length is in bytes. Preserve original vertex and instance origins.
			[e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:GroundDecalIndicesG01.size() indexType:MTLIndexTypeUInt16 indexBuffer:impl->indicesG01.gpuAddress indexBufferLength:impl->indicesG01.length instanceCount:count baseVertex:0 baseInstance:0];
		}else{
			[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:36 instanceCount:count];
		}
	}
	impl->usedIndexedDraw=indexed;
    impl->encoded=true;
 if(impl->attribution89.active)impl->attribution89.Issue(decalattrib89::Ptr(impl->instances->source.get()),impl->instances->source->revision,decalattrib89::Ptr(impl->instances->buffer),impl->instances->buffer.gpuAddress,impl->instances->buffer.length,count,decalattrib89::Ptr(impl->arguments),indexed); // decalattr89
 if(impl->chargedWitness89.active)impl->chargedWitness89.Issue(impl->instances->source,impl->instances->buffer,impl->arguments,count,impl->directTicketV3.get(),indexed); // chargeddirect89
 if(impl->typeWitness89.active)impl->typeWitness89.Issue(typecert89::Ptr(impl->instances->source.get()),impl->instances->source->revision,typecert89::Ptr(impl->instances->buffer),impl->instances->buffer.gpuAddress,impl->instances->buffer.length,count,typecert89::Ptr(impl->arguments),indexed); // typecert89
 if(driverexacttype89::QA()&&count){
  const auto& f=*impl->frame;const auto& i=*impl->instances;
  static std::atomic<uint64_t> last{0};auto was=last.load();const auto rev=f.instances->revision;
  if(was<rev&&last.compare_exchange_strong(was,rev)){
   const auto r=decaldriver89::Rows(f.instances);const auto full=!r.empty()&&r.allTracks();
   const bool owner=i.source==f.instances&&i.prefix.rows<=r.size()&&count==r.size()-i.prefix.rows;
   const auto ev=driverexacttype89::Get(f.instances);
   const bool exact=owner&&(!TrackOnlyCensus()||i.allTracks==full)&&(!i.exactTypeUsed89||(ev.known&&(ev.row==driverexacttype89::All)==full));
   Require(exact&&(!impl->actualTrackPipeline89||full),"Driver exact type draw predicate changed");
   std::fprintf(stderr,"[DriverExactType89Draw] sim=%.3f draw=%llu rev=%llu n=%zu count=%zu slot=%llu direct=%d used=%d known=%d all=%d fullAll=%d trackPipeline=%d owner=%d exact=%d encoded=1\n",double(f.adjustedFrame),(unsigned long long)f.sourceDrawFrame,(unsigned long long)rev,r.size(),size_t(count),(unsigned long long)i.buffer.gpuAddress,int(bool(i.directEpoch)),int(i.exactTypeUsed89),int(ev.known),int(i.allTracks),int(full),int(impl->actualTrackPipeline89),int(owner),int(exact));
  }
 }

    // Correctness-only, explicit opt-in. No GPU command, state or draw is added.
    // Compare actual submitted buffer contents to the same immutable frame's rows.
    static const bool bindQA=decalcapacity89::ExactlyOne(std::getenv("BAR_QA_GROUND_DECAL_CAPACITY_BIND89"));
    if(bindQA&&count){
        const auto& f=*impl->frame;
        static std::atomic<unsigned> sampled{0u};
        unsigned band=f.adjustedFrame>=1390?7:f.adjustedFrame>=1240?6:f.adjustedFrame>=1202?5:f.adjustedFrame>=1196?4:f.adjustedFrame>=1000?3:count>1000000?2:count>=500000?1:0;
        const unsigned bit=1u<<band;
        if(!(sampled.load(std::memory_order_relaxed)&bit)&&!(sampled.fetch_or(bit,std::memory_order_relaxed)&bit)){
            const auto r=decaldriver89::Rows(f.instances);
            const auto& i=*impl->instances;
            auto buf=i.buffer;
            const size_t bytes=count*sizeof(NativeGroundDecalInstance);
            const bool owner=(i.source==f.instances),extent=(i.prefix.rows<=r.size()&&r.size()-i.prefix.rows==count&&buf.length>=bytes);
            const bool exact=owner&&extent&&buf.contents&&std::memcmp(buf.contents,r.subspan(i.prefix.rows).data(),bytes)==0;
            // QA census only: contiguous eligible leading tracks, not arbitrary expired rows.
            // Exclude edges, exceptional FP, changed visibility/type, and a full extra game
            // frame past expiry. These numbers do not modify or remove a submitted row.
            size_t strictLeading=0;
            for(size_t idx=0;idx<r.size();++idx){ const auto x=r.row(idx);
                const float a=x.createParams1[0],decay=x.createParams1[1],last=x.createParams3[1];
                if((x.createParams5[0]&255u)!=3u||a!=1.f||x.createParams4[3]!=1.f||
                   !(decay>0.f&&std::isfinite(decay)&&std::isnormal(decay))||
                   !(last>=0.f&&last<0x1p24f)||!(f.adjustedFrame>=last&&f.adjustedFrame<0x1p24f)) break;
                const double age=double(f.adjustedFrame)-double(last);
                if(!((age-1.0)*double(decay)>double(a)))break;
                volatile float delta=f.adjustedFrame-last;
                volatile float mul=delta*decay;
                if(!(a-mul<0.f&&std::fma(-float(delta),decay,a)<0.f))break;
                ++strictLeading;
            }
            NativeGroundDecalInstance zero{};
            const bool lastNonzero=owner&&extent&&std::memcmp(r.subspan(r.size()-1).data(),&zero,sizeof(zero))!=0;
            std::fprintf(stderr,"[DecalCapacityBind89] band=%u source=%llu adjusted=%.3f rev=%llu raw=%zu prefix=%zu encoded=%zu bytes=%zu len=%zu indexed=%u owner=%u fullByteExact=%u lastNonzero=%u qaStrictLeading=%zu slot0=%llu\n",band,(unsigned long long)f.sourceDrawFrame,double(f.adjustedFrame),(unsigned long long)f.instances->revision,r.size(),i.prefix.rows,count,bytes,(size_t)buf.length,unsigned(indexed),unsigned(owner),unsigned(exact),unsigned(lastNonzero),strictLeading,(unsigned long long)buf.gpuAddress);
            Require(exact,"QA ground decal original instanced draw binding/byte parity failed");
        }
    }
	// At most one nonempty indexed and one nonempty fallback receipt. Clean
	// runs leave PROBE off: no counters, reason updates, or log formatting.
	if(impl->probeG01&&count){
		static std::atomic_flag reportedIndexed=ATOMIC_FLAG_INIT,reportedFallback=ATOMIC_FLAG_INIT;
		auto& reported=indexed?reportedIndexed:reportedFallback;
		if(!reported.test_and_set(std::memory_order_relaxed)){
			const unsigned reason=impl->indicesG01&&!indexed?5u:impl->probeReasonG01;
			LOG("[NativeGroundDecalIndexG01] source_frame=%llu indexed=%u index_count=%u unique_ids=%u index_bytes=%zu instances=%zu samples=%u reason=%u base_vertex=0 base_instance=0",
			 static_cast<unsigned long long>(impl->frame->sourceDrawFrame),unsigned(indexed),indexed?36u:0u,indexed?8u:36u,indexed?GroundDecalIndexBytesG01:0,count,impl->frame->sampleCount,reason);
		}
	}
}
bool PreparedGroundDecal::WantsDiagnosticReadback() const {return impl->coverageTick!=0;}
void PreparedGroundDecal::PrepareDiagnosticReadback(RuntimeLease& lease,size_t width,size_t height)
{
    Require(impl->coverageTick && !impl->attachmentExtent[0] && width && height,
        "GroundDecal diagnostic copy extent unavailable");
    impl->attachmentExtent={uint32_t(width),uint32_t(height)};
    for(size_t i=0;i<impl->attachments.size();++i) {
        const size_t rowBytes=width*(i==2?1u:4u);
        auto buffer=[lease.Device() newBufferWithLength:rowBytes*height options:MTLResourceStorageModeShared];
        Require(buffer!=nil,"Cannot allocate GroundDecal final output readback");
        impl->attachments[i]=buffer;
        lease.AddAllocation(buffer);
    }
}
void PreparedGroundDecal::EncodeDiagnosticReadback(id<MTL4CommandBuffer> command,
    id<MTLTexture> color,id<MTLTexture> depth,id<MTLTexture> stencil)
{
    Require(impl->encoded && !impl->readbackEncoded && impl->coverageTick,
            "GroundDecal diagnostic copy requires its actual draw");
    Require(color && depth && stencil && !color.framebufferOnly &&
        (color.pixelFormat==MTLPixelFormatBGRA8Unorm || color.pixelFormat==MTLPixelFormatBGRA8Unorm_sRGB ||
         color.pixelFormat==MTLPixelFormatRGBA8Unorm || color.pixelFormat==MTLPixelFormatRGBA8Unorm_sRGB) &&
        depth.pixelFormat==MTLPixelFormatDepth32Float && stencil.pixelFormat==MTLPixelFormatStencil8,
        "GroundDecal diagnostic attachment formats differ");
    auto copy=[command computeCommandEncoder];
    Require(copy!=nil,"Cannot encode GroundDecal final attachment copies");
    copy.label=@"GroundDecal final output diagnostic";
    [copy barrierAfterQueueStages:MTLStageFragment|MTLStageDispatch|MTLStageBlit
        beforeStages:MTLStageBlit visibilityOptions:MTL4VisibilityOptionDevice];
    Require(color.width==impl->attachmentExtent[0] && color.height==impl->attachmentExtent[1],
        "GroundDecal final color size differs from prepared readback");
    const std::array<id<MTLTexture>,3> textures={color,depth,stencil};
    for(size_t i=0;i<textures.size();++i) {
        const auto texture=textures[i];
        Require(texture.sampleCount==1 && texture.width==color.width && texture.height==color.height,
            "GroundDecal final attachment extent/sample count differs");
        const size_t rowBytes=texture.width*(i==2?1u:4u);
        auto buffer=impl->attachments[i];
        [copy copyFromTexture:texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
            sourceSize:MTLSizeMake(texture.width,texture.height,1) toBuffer:buffer destinationOffset:0
            destinationBytesPerRow:rowBytes destinationBytesPerImage:0];
    }
    [copy endEncoding];
    impl->readbackEncoded=true;
}
void PreparedGroundDecal::DidComplete()
{
    Require(impl->dependenciesEncoded&&impl->encoded,"Original ground decal cannot retire unencoded resources");
 if(impl->driverQARead){
  const size_t n=impl->driverQABytes;const auto& i=*impl->instances;
  Require(impl->driverQABlit&&i.source->revision==impl->driverQARev&&i.buffer.gpuAddress==impl->driverQAAddr&&i.source==impl->frame->instances&&i.Count()*192==n,"Driver89 completed slot/oracle/extent mismatch");
  auto* ref=reinterpret_cast<const uint8_t*>(i.source->values.data());auto* got=static_cast<const uint8_t*>(impl->driverQARead.contents);
  bool exact=!std::memcmp(ref,got,n),immutable=!std::memcmp(i.buffer.contents,ref,n),penult=!std::memcmp(ref+n-384,got+n,192);
  size_t omitted=0;for(size_t j=0;j<192;++j)omitted+=uint8_t(~ref[n-192+j])==got[n+192+j];
  std::fprintf(stderr,"[DecalDriver89GPU] sim=%.3f draw=%llu rev=%llu rows=%zu slot=%llu bytes=%zu direct=1 full=%d immutable=%d penult=%d omittedInverse=%zu complete=1\n",double(impl->frame->adjustedFrame),(unsigned long long)impl->frame->sourceDrawFrame,(unsigned long long)i.source->revision,n/192,(unsigned long long)i.buffer.gpuAddress,n,exact,immutable,penult,omitted);
  if(auto t=impl->directTicketV3)std::fprintf(stderr,"[Driver89GPUReuse] f=%.3f rev=%llu slot=%llu serial=%llu uses=%llu oldIssued=%llu oldDone=%llu cap=%zu logical=%zu complete=1\n",double(impl->frame->adjustedFrame),(unsigned long long)i.source->revision,(unsigned long long)i.buffer.gpuAddress,(unsigned long long)t->serial,(unsigned long long)t->uses,(unsigned long long)t->oldIssued,(unsigned long long)t->oldDone,(size_t)i.buffer.length,n);
  Require(exact&&immutable&&penult&&omitted==192,"Driver89 GPU slot/original game bytes or omission proof failed");
 }

 if(impl->directTicketV3){Require(!impl->directCompletedV3,"Repeated direct slot retirement");impl->directCompletedV3=true;auto old=impl->directTicketV3->done.fetch_add(1,std::memory_order_acq_rel);Require(old<impl->directTicketV3->issued.load(),"Unissued direct completion");}
    impl->atlas->ready=true;
	for (const auto& plane:impl->dumpPlanes) {
		try {
			const size_t row=size_t(plane.width)*4;
			CBitmap bitmap;
			bitmap.Alloc(plane.width,plane.height);
			const auto* data=static_cast<const uint8_t*>(plane.buffer.contents);
			for (size_t y=0;y<plane.height;++y)
				std::memcpy(bitmap.GetRawMem()+y*row,data+y*plane.pitch,row);
			const auto file=impl->atlas->source->pages>1
				? fmt::format("Decals_{}_{}.{}",plane.page,plane.level,impl->dumpExtension)
				: fmt::format("Decals_{}.{}",plane.level,impl->dumpExtension);
			if (bitmap.Save(file,false)) {
				LOG("[TextureAtlas] Wrote native atlas %s (%ux%u) generation=%llu",file.c_str(),plane.width,plane.height,
					static_cast<unsigned long long>(impl->atlas->source->generation));
			} else {
				LOG_L(L_WARNING,"[TextureAtlas] Could not write %s",file.c_str());
			}
		} catch (const std::exception& e) {
			LOG_L(L_WARNING,"[TextureAtlas] Metal decal atlas export failed: %s",e.what());
		}
	}
 if(impl->attribution89.active)impl->attribution89.Retire(decalattrib89::Ptr(impl->instances->source.get()),impl->instances->source->revision,decalattrib89::Ptr(impl->instances->buffer),impl->instances->buffer.gpuAddress,impl->instances->buffer.length,impl->instances->Count(),decalattrib89::Ptr(impl->arguments)); // decalattr89
 if(impl->chargedWitness89.active)impl->chargedWitness89.Retire(impl->instances->source,impl->instances->buffer,impl->arguments,impl->instances->Count(),impl->directTicketV3.get()); // chargeddirect89
 if(impl->typeWitness89.active)impl->typeWitness89.Retire(typecert89::Ptr(impl->instances->source.get()),impl->instances->source->revision,impl->instances->buffer,impl->instances->Count(),typecert89::Ptr(impl->arguments),decaldriver89::Rows(impl->instances->source)); // typecert89
    if (!impl->coverageCounters) return;

    const auto& frame=*impl->frame;
    const auto draw=frame.sourceDrawFrame;
    const auto instances=decaldriver89::Rows(impl->instances->source)
        .subspan(impl->instances->prefix.rows);
    std::array<uint32_t,coverageTypes> instanceCounts{};
    for(size_t idx=0;idx<instances.size();++idx){const auto instance=instances.row(idx);
        const uint32_t type=instance.createParams5[0]&0xFu;
        ++instanceCounts[type<coverageTypes?type:0];
    }
    const std::array<uint32_t,10> header={
        coverageMagic,uint32_t(frame.viewport[2]),uint32_t(frame.viewport[3]),impl->coverageTick,
        uint32_t(draw),uint32_t(draw>>32),uint32_t(instances.size()),uint32_t(frame.shadows),
        std::bit_cast<uint32_t>(frame.adjustedFrame),uint32_t(impl->usedIndexedDraw)
    };
    Require(impl->readbackEncoded,"GroundDecal final readback not encoded");
    const auto folder=CoverageDirectory();
    const auto suffix="-"+std::to_string(impl->coverageTick)+".bin";
    const auto writeBinary=[&](const std::string& name,const void* contents,size_t bytes) {
        std::ofstream stream(folder/(name+suffix),std::ios::binary|std::ios::trunc);
        stream.write(static_cast<const char*>(contents),bytes);
        stream.close();
        Require(stream.good(),"Cannot write GroundDecal diagnostic bytes");
    };
    const uint32_t passCount=*static_cast<const uint32_t*>(impl->trackPassCount.contents);
    if (impl->worldPositions) {
        uint64_t checked=0;
        const auto* counts=static_cast<const uint32_t*>(impl->coverageCounters.contents);
        for (size_t i=0;i<impl->coverageCounters.length/sizeof(*counts);i+=coverageStages)
            checked+=counts[i];
        const auto mismatches=static_cast<const uint32_t*>(impl->trackPassCount.contents)[1];
        LOG("[GroundDecalWorldPositionReuse] tick=%u source_draw=%llu width=%zu height=%zu dispatched=%u checked=%llu mismatches=%u",
            impl->coverageTick,static_cast<unsigned long long>(draw),size_t(impl->worldPositions.width),
            size_t(impl->worldPositions.height),unsigned(impl->worldPositionsEncoded),
            static_cast<unsigned long long>(checked),mismatches);
    }
    Require(passCount<=trackPassCapacity,"GroundDecal track pass record overflow");
    writeBinary("tracks",impl->trackPasses.contents,size_t(passCount)*sizeof(std::array<uint32_t,4>));
    for(size_t i=0;i<impl->attachments.size();++i)
        writeBinary(diagnosticAttachments[i],impl->attachments[i].contents,impl->attachments[i].length);
    writeBinary("extent",impl->attachmentExtent.data(),sizeof(impl->attachmentExtent));
    const auto path=folder/("coverage"+suffix);
    const auto temporary=path.string()+".tmp";
    std::ofstream file(temporary,std::ios::binary|std::ios::trunc);
    file.write(reinterpret_cast<const char*>(header.data()),sizeof(header));
    file.write(reinterpret_cast<const char*>(instanceCounts.data()),sizeof(instanceCounts));
    file.write(static_cast<const char*>(impl->coverageCounters.contents),impl->coverageCounters.length);
    file.close();
    Require(file.good(),"Cannot write ground decal coverage counter file");
    std::filesystem::rename(temporary,path);
    LOG("[GroundDecalCoverage] tick=%u source_draw=%llu adjusted_frame=%.6f instances=%zu indexed=%u",
        impl->coverageTick,static_cast<unsigned long long>(draw),frame.adjustedFrame,
        instances.size(),unsigned(impl->usedIndexedDraw));
}
struct alignas(16) GroundDecalPhysicalUniforms {
 NativeGroundDecalUniforms original;
 std::array<uint32_t,4> depthCrop;
 std::array<float,4> logicalOrigin;
};
static_assert(sizeof(GroundDecalPhysicalUniforms)==400);
namespace {
struct DriverBlock89 final:driverexacttype89::TypeBlock {
 std::shared_ptr<driverbank89::Charge> charge;
 std::shared_ptr<driverbank89::Ticket> ticket;
 __strong id<MTLBuffer> buffer;
 DriverBlock89(id<MTLBuffer> b,size_t logical,std::shared_ptr<driverbank89::Charge> c={},std::shared_ptr<driverbank89::Ticket> t={}):TypeBlock(b.contents,logical),charge(std::move(c)),ticket(std::move(t)),buffer(b){}
};
struct DriverBroker89 final:decaldriver89::Broker {
 struct Slot{
  std::shared_ptr<driverbank89::Charge> charge;
  __strong id<MTLBuffer> buf=nil;
  std::weak_ptr<const DriverBlock89> readers;
  std::shared_ptr<driverbank89::Ticket> ticket;
  uint64_t serial=0,uses=0;
  bool Free()const{return buf&&driverbank89::Reusable(readers,ticket);}
 };
 __strong id<MTLDevice> device;const void* const context;
 mutable std::vector<Slot> slots;mutable std::mutex mu;
 explicit DriverBroker89(RuntimeLease& l):device(l.Device()),context(l.ContextIdentity()){}
 void Trim()const{std::lock_guard lock(mu);std::erase_if(slots,[](const Slot&s){return s.Free();});}
 std::shared_ptr<const decaldriver89::BufferBlock> Allocate(size_t len,uint32_t samples)const override {
  @autoreleasepool {
   using namespace driverbank89;const size_t budget=Budget();
   const bool cqa89=chargeddirect89::QA(); // chargeddirect89
   auto* bf89=cqa89?&chargeddirect89::brokerFacts:nullptr; // chargeddirect89
   struct ChargeAfter89{chargeddirect89::BrokerFacts* p;~ChargeAfter89()noexcept{if(p)p->charge_after=driverbank89::charged.load(std::memory_order_relaxed);}} chargeAfter89{bf89}; // chargeddirect89
   if(cqa89){bf89->requested=len;bf89->budget=budget;bf89->certified=sample.certified;bf89->charge_before=charged.load(std::memory_order_relaxed);bf89->charge_after=bf89->charge_before;} // chargeddirect89
   if(!device||!device.hasUnifiedMemory||!decalcapacity89::Fits(len,device.maxBufferLength)||TrimExpiredTrackPrefix(samples))return {};
   const bool medium89=(chargeddirect89::Product()||cqa89)&&chargeddirect89::MediumAdaptive(R8Enabled(),R8Adaptive(),len,device.maxBufferLength); // chargeddirect89
   const bool chargedMedium89=medium89&&chargeddirect89::Product(); // chargeddirect89
   if(cqa89){bf89->medium=medium89;bf89->device_max=device.maxBufferLength;bf89->medium_no_uncharged=chargedMedium89;} // chargeddirect89
   if(!chargedMedium89) // chargeddirect89
   if(R8Enabled()&&len<=(R8Adaptive()?DecalR8MaxSlot89:DecalR8Small89)){if(budget)Trim();return {};}
   int level=0;size_t size=sizeof(level);
   const auto target=size_t(device.recommendedMaxWorkingSetSize),used=size_t(device.currentAllocatedSize);
   if(::sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&size,nullptr,0)||size!=sizeof(level)||level!=1||!target||used>=target||len>target-used){if(cqa89){bf89->pressure=level;bf89->working_set=target;bf89->allocated=used;}if(budget)Trim();return {};} // chargeddirect89
    if(cqa89){bf89->pressure=level;bf89->working_set=target;bf89->allocated=used;} // chargeddirect89
   auto allocate=[&](size_t n)->id<MTLBuffer>{
     auto t=(Stats()||cqa89)?Time():0;id<MTLBuffer> b=[device newBufferWithLength:n options:MTLResourceStorageModeShared]; // chargeddirect89
     if(t)sample.apiNS+=Time()-t;
     if(!b||b.device!=device||b.storageMode!=MTLStorageModeShared||b.length!=n||!b.contents)return nil;
     b.label=@"Original immutable driver-owned decal stream";return b;};
   const size_t lim=std::min(budget,target/64),n=len/sizeof(NativeGroundDecalInstance);
   if(cqa89)bf89->limit=lim; // chargeddirect89
   // Only the real source vector's spare rows; no count or visible-data gate.
   if(lim&&len<=lim&&sample.certified>=n&&sample.certified<=SIZE_MAX/sizeof(NativeGroundDecalInstance)){
    const auto slack=std::min(n/16,sample.certified-n);
    const auto want=std::min({(n+slack)*sizeof(NativeGroundDecalInstance),lim,size_t(device.maxBufferLength),target-used});
    if(cqa89)bf89->want=want; // chargeddirect89
    std::lock_guard lock(mu);
    // Stale owner must be unobservable to *all* CPU readers incl. captures/replay.
    // A failed/dropped packet with a ticket can never authorize reuse.
    Slot* best=nullptr;for(auto& s:slots)if(s.Free()&&s.buf.device==device&&s.buf.length>=len&&s.buf.length<=want&&(!best||s.buf.length<best->buf.length))best=&s;
    if(!best){
     std::erase_if(slots,[&](const Slot& s){return s.Free()&&(s.buf.length<len||s.buf.length>want);});
     auto charge=Charge::Take(want,lim);if(!charge&&want>len)charge=Charge::Take(len,lim);
     if(charge){auto b=allocate(charge->n);if(b){slots.emplace_back();best=&slots.back();best->charge=std::move(charge);best->buf=b;best->serial=++nextID;}}
    }
    if(best){
     auto t=std::make_shared<Ticket>();t->serial=best->serial;t->uses=best->uses+1;
     if(best->ticket){t->oldIssued=best->ticket->issued.load();t->oldDone=best->ticket->done.load();}
     auto block=std::make_shared<const DriverBlock89>(best->buf,len,best->charge,t);
     best->readers=block;best->ticket=t;best->uses=t->uses;
     if(cqa89){bf89->route=t->uses==1?1:2;bf89->physical=best->buf.length;bf89->serial=t->serial;bf89->uses=t->uses;bf89->old_issued=t->oldIssued;bf89->old_done=t->oldDone;bf89->slot=best->buf.gpuAddress;bf89->charge_after=charged.load(std::memory_order_relaxed);} // chargeddirect89
     sample.slot=best->buf.gpuAddress;sample.route=t->uses==1?1:2;sample.serial=t->serial;sample.uses=t->uses;sample.cap=best->buf.length;sample.oldIssued=t->oldIssued;sample.oldDone=t->oldDone;return block;
    }
   }
   // Same original requested allocation as v2 on budget miss (not a shared slab).
   if(chargedMedium89){if(cqa89)bf89->charge_after=charged.load(std::memory_order_relaxed);return {};} // chargeddirect89
   if(auto b=allocate(len)){sample.slot=b.gpuAddress;sample.route=3;sample.cap=len;if(cqa89){bf89->route=3;bf89->physical=b.length;bf89->slot=b.gpuAddress;bf89->charge_after=charged.load(std::memory_order_relaxed);}return std::make_shared<const DriverBlock89>(b,len);} // chargeddirect89
   return {};
  }
 }
};
id<MTLBuffer> DriverBuffer89(RuntimeLease& l,const decaldriver89::Snapshot& s,bool chargedOnly89=false) { // chargeddirect89
 auto* o=decaldriver89::Owner(s);if(!o||!o->rows||!s->revision||o->epoch!=decaldriver89::Current()||!DecalMatchesLease89(o->epoch,l))return nil;
 auto b=std::dynamic_pointer_cast<const DriverBlock89>(o->block);if(!b)return nil;
 id<MTLBuffer> out=b->buffer;const size_t n=o->rows*sizeof(NativeGroundDecalInstance);
 if(!out||out.device!=l.Device()||out.storageMode!=MTLStorageModeShared||out.contents!=o->raw||out.length<n||o->block->logical!=n||(!b->ticket&&out.length!=n))return nil;
 if(chargedOnly89){ // chargeddirect89
  const auto* e89=dynamic_cast<const DriverBroker89*>(o->epoch.get()); // chargeddirect89
  if(!e89)return nil; // chargeddirect89
  const chargeddirect89::BindingIdentity x89{chargeddirect89::Ptr(s.get()),chargeddirect89::Ptr(o),chargeddirect89::Ptr(decaldriver89::Owner(s)),chargeddirect89::Ptr(o->block.get()),chargeddirect89::Ptr(static_cast<const decaldriver89::BufferBlock*>(b.get())),chargeddirect89::Ptr(o->epoch.get()),chargeddirect89::Ptr(decaldriver89::Current().get()),chargeddirect89::Ptr(l.Device()),chargeddirect89::Ptr(out.device),chargeddirect89::Ptr(e89->context),chargeddirect89::Ptr(l.ContextIdentity()),chargeddirect89::Ptr(b->buffer),chargeddirect89::Ptr(out),chargeddirect89::Ptr(o->raw),chargeddirect89::Ptr(out.contents),s->revision,o->rows,n,size_t(out.length)}; // chargeddirect89
  if(!chargeddirect89::Bound(x89,b->charge,b->ticket))return nil; // chargeddirect89
 } // chargeddirect89
 return out; // existing per-lease AddAllocation(p->instances->buffer) still runs before recording
}
}
decaldriver89::Epoch MakeDecalDriverBroker89(RuntimeLease& l){
 if(!decaldriver89::Enabled()||!l.Device()||!l.Device().hasUnifiedMemory)return {};
 try{return std::make_shared<const DriverBroker89>(l);}catch(const std::bad_alloc&){return {};}
}
bool DecalMatchesLease89(const decaldriver89::Epoch& e,RuntimeLease& l)noexcept{
 auto* p=dynamic_cast<const DriverBroker89*>(e.get());return p&&p->device==l.Device()&&p->context==l.ContextIdentity();
}

struct GroundDecalGPU::Impl {
	using Key=std::tuple<MTLPixelFormat,MTLPixelFormat,MTLPixelFormat,bool,bool,uint32_t,bool,bool,bool,bool,bool,bool,bool,bool,bool,bool,bool>;
	using LibraryKey=std::tuple<bool,bool,bool,bool,bool,bool,bool,bool,bool,bool,bool,bool>;
	std::map<Key,id<MTLRenderPipelineState>> pipelines;
	std::array<id<MTLComputePipelineState>,2> worldPositionPipelines{};
	std::map<LibraryKey,id<MTLLibrary>> libraries;
	std::array<id<MTLSamplerState>,6> samplers{};
	__strong id<MTLDepthStencilState> depth=nil;
	__strong id<MTLBuffer> fixedIndices=nil;
	std::shared_ptr<AtlasResources> atlas;
	std::shared_ptr<InstanceResources> instances;
	// Old snapshots retain their allocations until every prepared frame retires.
	struct R8Slot {
		__strong id<MTLBuffer> buffer=nil;
		std::weak_ptr<InstanceResources> prepared;
		size_t validBytes=0;
  decalattrib89::SlotStamp attribution89{}; // decalattr89
  typecert89::Certificate typeCertificate89{}; // typecert89
  typecert89::Stamp typeStamp89{}; // typecert89
	};
	std::array<R8Slot,4> r8Slots{};
	uint64_t r8Frames=0,r8Unchanged=0,r8Partial=0,r8Full=0,r8Direct89=0,r8Written=0,r8BaseBytes=0,r8Ns=0;
 size_t r8PoolBytes=0,r8PoolPeak=0,r8MaxUpload=0;
 uint64_t r8Allocations=0,r8LargeReuse=0,r8LargePartial=0,r8PoolMiss=0;
	float lastInstanceAdjustedFrame=0.0f;
	unsigned lastCoverageTick=0;
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& l,MTLPixelFormat color,MTLPixelFormat depthFormat,MTLPixelFormat stencilFormat,bool atlas,bool high,uint32_t samples,bool validation,double& milliseconds,bool shadows=false,bool skipUnusedTerrainColor=false,bool countCoverage=false,bool reuseWorldPosition=false,
		std::optional<bool> coldAttenuationOverride=std::nullopt,bool trackOnly=false,bool physicalDepth=false){
        Require(!physicalDepth||(!atlas&&!reuseWorldPosition&&!countCoverage),"Ground decal physical depth mapping lost its distinct shader contract");
				static const bool coldGlow=[] {const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_EXACT_COLD_GLOW");return value && std::strcmp(value,"1")==0 && !InterventionFastMathEnabled();}();
		const bool exactColdGlow=coldGlow&&samples==1&&!atlas;
		static const bool coldAttenuationEnabled=[] {
			const char* value=std::getenv("BAR_NATIVE_GROUND_DECAL_EXACT_COLD_ATTENUATION");
			return value&&std::strcmp(value,"1")==0;
		}();
		const bool skipColdAttenuation=exactColdGlow&&!high&&coldAttenuationOverride.value_or(coldAttenuationEnabled);
		const bool discard=!atlas&&!high&&samples==1&&DiscardRejected();
		static const bool zeroAngleEnabled = [] {
			const char* value = std::getenv("BAR_NATIVE_GROUND_DECAL_ZERO_ANGLE");
			return value && std::strcmp(value, "1") == 0 && !InterventionFastMathEnabled();
		}();
		const bool zeroAngle = zeroAngleEnabled && !atlas && !high && samples == 1;
		static const bool trackEarlyRejectEnabled = [] {
			const char* value = std::getenv("BAR_NATIVE_GROUND_DECAL_TRACK_EARLY_REJECT");
			return value && std::strcmp(value, "1") == 0 && !InterventionFastMathEnabled();
		}();
		const bool trackEarlyReject = trackEarlyRejectEnabled && !atlas && !high && samples == 1;
		trackOnly=trackOnly&&!atlas&&!high&&samples==1&&!InterventionFastMathEnabled();
		const LibraryKey libraryKey{high,shadows,skipUnusedTerrainColor,exactColdGlow,countCoverage,discard,zeroAngle,reuseWorldPosition,skipColdAttenuation,trackEarlyReject,trackOnly,physicalDepth};
		const Key key{color,depthFormat,stencilFormat,atlas,high,l.SampleShadingKey(samples),validation,shadows,skipUnusedTerrainColor,exactColdGlow,countCoverage,zeroAngle,reuseWorldPosition,skipColdAttenuation,trackEarlyReject,trackOnly,physicalDepth};if(auto it=pipelines.find(key);it!=pipelines.end()){l.Retain(libraries.at(libraryKey));return it->second;}
		const auto start=Clock::now();auto it=libraries.find(libraryKey);NSError* error=nil;
		if(it==libraries.end()){auto o=[MTLCompileOptions new];o.mathMode=MTLMathModeSafe;o.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ConfigureInterventionColorMath(o);
			auto msl=NativeGroundDecalShaderSource(high,shadows,skipUnusedTerrainColor,zeroAngle,reuseWorldPosition);
            static const bool flatWrap = [] {
                const char* value = std::getenv("BAR_NATIVE_GROUND_DECAL_FLAT_WRAP");
                return value && std::strcmp(value, "1") == 0;
            }();
            if (flatWrap && !InterventionFastMathEnabled())
                msl.insert(0, "#define BAR_DIAG_GROUND_TRACK_WRAP_VERTEX 1\n");
			if(exactColdGlow)msl.insert(0,"#define BAR_GROUND_DECAL_EXACT_COLD_GLOW 1\n");
			if(skipColdAttenuation)msl.insert(0,"#define BAR_GROUND_DECAL_EXACT_COLD_ATTENUATION 1\n");
            if(discard)
                msl.insert(0,"#define BAR_GROUND_DECAL_DISCARD_REJECTED 1\n");
			if(countCoverage)msl.insert(0,"#define BAR_GROUND_DECAL_COVERAGE 1\n");
			if(trackOnly)msl.insert(0,"#define BAR_GROUND_DECAL_TRACK_ONLY 1\n");
            // Local experiment. The same immutable instance allocation is bound to both stages.
            static const bool material90 = []{
                const char* v = std::getenv("BAR_LOCAL_TRACK_MATERIAL90");
                return v && std::strcmp(v,"1")==0;
            }();
            if (material90 && trackOnly && !countCoverage) {
                msl.insert(0, "#define BAR_TRACK_MATERIAL90 1\n");
                LOG("[Material90] single sample track-only material lookup enabled");
            }
			if(trackEarlyReject)msl.insert(0,"#define BAR_GROUND_DECAL_TRACK_EARLY_REJECT 1\n");
            if(physicalDepth)msl.insert(0,"#define BAR_GROUND_DECAL_PHYSICAL_DEPTH 1\n");
			auto lib=l.NewLibraryWithSource(String(msl),o,&error);Require(lib!=nil,"Cannot compile original ground decal family: "+Error(error));it=libraries.emplace(libraryKey,lib).first;
			if(trackEarlyReject)
				LOG("[GroundDecalTrack] early_reject=1 world_position_reuse=%u coverage=%u",
					unsigned(reuseWorldPosition),unsigned(countCoverage));
		}
		l.Retain(it->second);
		if (reuseWorldPosition && !worldPositionPipelines[validation]) {
			auto function=[MTL4LibraryFunctionDescriptor new];
			function.library=it->second;
			function.name=@"GroundDecalBuildWorldPositions";
			auto desc=[MTL4ComputePipelineDescriptor new];
			desc.computeFunctionDescriptor=function;
			desc.options=[MTL4PipelineOptions new];
			desc.options.shaderValidation=ShaderValidationMode(validation);
			auto compute=[l.Compiler() newComputePipelineStateWithDescriptor:desc compilerTaskOptions:nil error:&error];
			Require(compute!=nil,"Cannot compile GroundDecal world position pipeline: "+Error(error));
			worldPositionPipelines[validation]=compute;
		}
		auto d=[MTL4RenderPipelineDescriptor new];auto v=[MTL4LibraryFunctionDescriptor new],f=[MTL4LibraryFunctionDescriptor new];v.library=f.library=it->second;v.name=atlas?@"GroundDecalAtlasVertex":@"GroundDecalVertex";f.name=atlas?@"GroundDecalAtlasFragment":@"GroundDecalFragment";
		// Metal4 retains depth/stencil formats on the real render pass. The
		// cache still records the consumer contract; no legacy MTL descriptor.
		d.vertexFunctionDescriptor=v;d.fragmentFunctionDescriptor=f;d.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;d.rasterSampleCount=samples;
		auto a=d.colorAttachments[0];a.pixelFormat=color;a.blendingState=atlas?MTL4BlendStateDisabled:MTL4BlendStateEnabled;
		a.rgbBlendOperation=a.alphaBlendOperation=MTLBlendOperationAdd;a.sourceRGBBlendFactor=a.sourceAlphaBlendFactor=MTLBlendFactorSourceAlpha;a.destinationRGBBlendFactor=a.destinationAlphaBlendFactor=MTLBlendFactorOneMinusSourceAlpha;
		auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);d.options=options;
		auto pipeline=l.NewRenderPipeline(d,&error);Require(pipeline!=nil,"Cannot compile original ground decal pipeline: "+Error(error));pipelines[key]=pipeline;milliseconds+=Milliseconds(start);return pipeline;
	}
};
GroundDecalGPU::GroundDecalGPU():impl(std::make_unique<Impl>()){}
GroundDecalGPU::~GroundDecalGPU()=default;
void GroundDecalGPU::ClearResources(){CancelNativeGroundDecalAtlasDump();impl->atlas.reset();impl->instances.reset();for(auto& slot:impl->r8Slots)slot={};impl->r8PoolBytes=0;impl->fixedIndices=nil;}
void GroundDecalGPU::Initialize(RuntimeLease& l,MTLPixelFormat color,MTLPixelFormat depthFormat,MTLPixelFormat stencilFormat,uint32_t samples,bool validation,double& milliseconds)
{
 Require(samples&&samples<=32&&(samples&(samples-1))==0&&[l.Device() supportsTextureSampleCount:samples],"Original ground decal initialization sample count invalid");
 impl->Pipeline(l,MTLPixelFormatRGBA8Unorm,MTLPixelFormatInvalid,MTLPixelFormatInvalid,true,false,1,validation,milliseconds);
 impl->Pipeline(l,color,depthFormat,stencilFormat,false,false,samples,validation,milliseconds);
 if(samples>1)impl->Pipeline(l,color,depthFormat,stencilFormat,false,true,samples,validation,milliseconds);
}
std::unique_ptr<PreparedGroundDecal> GroundDecalGPU::Prepare(RuntimeLease& l,std::shared_ptr<const NativeGroundDecalFrame> frame,
	const GroundDecalSceneImages& images,MTLPixelFormat color,MTLPixelFormat depthFormat,MTLPixelFormat stencilFormat,bool validation,double& milliseconds,GroundDecalTextureProvider textureProvider)
{
 const bool decalQA89=decalattrib89::Enabled(); // decalattr89
 decalattrib89::Identity decalKey89{}; // decalattr89
 std::optional<decalattrib89::Observation> decalStore89; // decalattr89
 if(decalQA89&&frame){decalKey89=decalattrib89::Key(l,frame->sourceDrawFrame);if(decalattrib89::Valid(decalKey89)&&decalKey89.sim>=295&&decalKey89.sim<=310)decalStore89.emplace(decalKey89);} // decalattr89
 auto* decalObs89=decalStore89&&bool(*decalStore89)?&*decalStore89:nullptr; // decalattr89
 if(decalObs89)decalObs89->leaf_begin_ns=decalattrib89::Now(); // decalattr89
 const bool chargeQA89=chargeddirect89::QA(); // chargeddirect89
 chargeddirect89::Identity chargeKey89{};std::optional<chargeddirect89::Observation> chargeStore89; // chargeddirect89
 if(chargeQA89&&frame){chargeKey89=chargeddirect89::Key(l,frame->sourceDrawFrame);if(chargeddirect89::Active(chargeKey89))chargeStore89.emplace(chargeKey89);} // chargeddirect89
 auto* chargeObs89=chargeStore89&&bool(*chargeStore89)?&*chargeStore89:nullptr; // chargeddirect89
 if(chargeObs89)chargeObs89->leaf_begin_ns=chargeddirect89::Now(); // chargeddirect89
 const bool typeProduct89=typecert89::Product(),typeQA89=typecert89::QA(),typeOracle89=typecert89::OracleQA(); // typecert89
 const bool typeMaintain89=typeProduct89||typeQA89||typeOracle89; // typecert89
 typecert89::Identity typeKey89{}; // typecert89
 std::optional<typecert89::Observation> typeStore89; // typecert89
 if((typeQA89||typeOracle89)&&frame){typeKey89=typecert89::Key(l,frame->sourceDrawFrame);if(typeQA89&&typecert89::Valid(typeKey89)&&typeKey89.sim>=295&&typeKey89.sim<=310)typeStore89.emplace(typeKey89);} // typecert89
 auto* typeObs89=typeStore89&&bool(*typeStore89)?&*typeStore89:nullptr; // typecert89
 if(typeObs89){typeObs89->enabled=typeProduct89;typeObs89->sticky=typecert89::rejected.load(std::memory_order_acquire);} // typecert89
 bool typeSourceEligible89=false,typeDeferred89=false,typeWasDeferred89=false,typeWould89=false,typeUsed89=false,typePositive89=false,typeMixed89=false,typeFullDone89=false,typeLate89=false,typeLatePre89=false,typeOracleAll89=false,typePriorAll89=false; // typecert89
 size_t typeSlot89=0; // typecert89
 uint64_t typeOverwriteBegin89=0,typeOverwriteEnd89=0; // typecert89
 typecert89::Certificate typePrior89{}; // typecert89
 typecert89::Stamp typePriorStamp89{}; // typecert89
 typecert89::Scan typeScan89{}; // typecert89
	Require(frame!=nullptr,"Original ground decal frame absent");ValidateNativeGroundDecalFrame(*frame);
 if(decalObs89){decalObs89->source_ptr=decalattrib89::Ptr(frame->instances.get());decalObs89->revision=frame->instances->revision;const auto rs89=decaldriver89::Rows(frame->instances);decalObs89->rows=rs89.size();decalObs89->row_bytes=sizeof(NativeGroundDecalInstance);decalObs89->logical_bytes=rs89.size_bytes();decalObs89->driver_owner=decaldriver89::Owner(frame->instances)!=nullptr;} // decalattr89
	Require(images.sourceDrawFrame==frame->sourceDrawFrame,"Original ground decal framebuffer is from another draw");
	const auto& h=images.height;const auto& n=images.normals;const auto& m=images.minimap;const auto& d=images.terrainDepth;
	Require(h.texture&&h.texture.pixelFormat==MTLPixelFormatR32Float&&n.texture&&n.texture.pixelFormat==MTLPixelFormatRG16Float&&m.texture,"Original ground decal terrain images are incomplete");
 const auto depthMapping=MatchGroundDecalDepthMapping(frame->viewport,images.logicalExtent,images.renderExtent,images.depthCrop);
 if(!depthMapping||!d.texture||d.texture.pixelFormat!=MTLPixelFormatDepth32Float||d.texture.width!=images.depthCrop[2]||d.texture.height!=images.depthCrop[3]||depthMapping->fragmentToLogical!=images.fragmentToLogical){
  const auto& v=frame->viewport;const auto& c=images.depthCrop;
  char detail[448];std::snprintf(detail,sizeof(detail),"Original ground decal requires unresampled current physical depth crop: logicalViewport=%d,%d,%d,%d logical=%u,%u render=%u,%u crop=%u,%u,%u,%u texture=%llu,%llu draw=%llu",v[0],v[1],v[2],v[3],images.logicalExtent[0],images.logicalExtent[1],images.renderExtent[0],images.renderExtent[1],c[0],c[1],c[2],c[3],(unsigned long long)d.texture.width,(unsigned long long)d.texture.height,(unsigned long long)frame->sourceDrawFrame);
  Require(false,detail);
 }
 const bool physicalDepth=!depthMapping->legacyExact;
 static const bool witness=[] {const char* v=std::getenv("BAR_METAL4_GROUND_DECAL_DEPTH_WITNESS");return v&&*v=='1';}();
 if(witness){
  static thread_local std::array<uint32_t,8> previous{};
  const auto& c=images.depthCrop;const std::array<uint32_t,8> state{images.logicalExtent[0],images.logicalExtent[1],images.renderExtent[0],images.renderExtent[1],c[0],c[1],c[2],c[3]};
  if(state!=previous){previous=state;LOG("[GroundDecalDepthMapping] draw=%llu frame=%g logical=%ux%u render=%ux%u crop=%u,%u,%u,%u texture=%llux%llu samples=%llu instances=%zu physical=%u",(unsigned long long)frame->sourceDrawFrame,frame->adjustedFrame,state[0],state[1],state[2],state[3],c[0],c[1],c[2],c[3],(unsigned long long)d.texture.width,(unsigned long long)d.texture.height,(unsigned long long)d.texture.sampleCount,decaldriver89::Rows(frame->instances).size(),unsigned(physicalDepth));}
 }
	Require(d.texture.sampleCount==(frame->highQuality?frame->sampleCount:1),"Original ground decal depth sampling differs from source");
	Require(!frame->shadows||(images.shadowDepth.texture&&images.shadowColor.texture),"Original ground decal shadow producer incomplete");
	auto p=std::make_unique<PreparedGroundDecal::Impl>();p->frame=frame;
    const auto& coverage=CoverageDirectory();
    if (!physicalDepth && !coverage.empty() && frame->sampleCount==1 && !frame->highQuality) {
        for (unsigned tick:{1200u,1590u}) {
            if (tick<=impl->lastCoverageTick || frame->adjustedFrame<float(tick) ||
                frame->adjustedFrame>=float(tick+1)) continue;
            std::ifstream request(coverage/("request-"+std::to_string(tick)));
            uint64_t minimumDraw=0;
            if (!(request>>minimumDraw) || frame->sourceDrawFrame<minimumDraw) continue;
            p->coverageTick=tick;
            impl->lastCoverageTick=tick;
            break;
        }
    }
	const bool skipUnusedTerrainColor=SkipUnusedTerrainColor(frame->sampleCount,m.texture.pixelFormat);
	if(!impl->depth){auto d=[MTLDepthStencilDescriptor new];d.depthCompareFunction=MTLCompareFunctionAlways;d.depthWriteEnabled=NO;impl->depth=[l.Device() newDepthStencilStateWithDescriptor:d];Require(impl->depth!=nil,"Cannot create original ground decal raster state");}p->depth=impl->depth;l.Retain(p->depth);
	for(size_t i=0;i<impl->samplers.size();++i){if(!impl->samplers[i]){auto s=[MTLSamplerDescriptor new];s.supportArgumentBuffers=YES;s.minFilter=(i<2)?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;s.magFilter=MTLSamplerMinMagFilterLinear;s.mipFilter=i==5?MTLSamplerMipFilterLinear:MTLSamplerMipFilterNotMipmapped;
			s.sAddressMode=s.tAddressMode=(i==3||i==4)?MTLSamplerAddressModeClampToBorderColor:MTLSamplerAddressModeClampToEdge;s.borderColor=MTLSamplerBorderColorOpaqueWhite;s.compareFunction=i==3?MTLCompareFunctionLessEqual:MTLCompareFunctionNever;
			impl->samplers[i]=[l.Device() newSamplerStateWithDescriptor:s];Require(impl->samplers[i]!=nil,"Cannot create original ground decal sampler");}l.Retain(impl->samplers[i]);}
	if(!impl->atlas||impl->atlas->source->generation!=frame->atlas->generation){ValidateNativeGroundDecalAtlas(*frame->atlas);auto a=std::make_shared<AtlasResources>();a->source=frame->atlas;a->draws=MakeNativeGroundDecalAtlasDraws(*a->source);
		auto td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:a->source->width height:a->source->height mipmapped:a->source->levels>1];td.textureType=MTLTextureType2DArray;td.arrayLength=a->source->pages;td.mipmapLevelCount=a->source->levels;td.storageMode=MTLStorageModePrivate;td.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;
		a->texture=[l.Device() newTextureWithDescriptor:td];Require(a->texture!=nil,"Cannot allocate original multipage ground decal atlas");
		for(const auto& source:a->source->sources){id<MTLTexture> image=nil;if(textureProvider)image=textureProvider(l,source);else{const auto& b=source->mips.front();auto td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:Format(source->format) width:b.width height:b.height mipmapped:NO];td.storageMode=MTLStorageModeShared;td.usage=MTLTextureUsageShaderRead;image=[l.Device() newTextureWithDescriptor:td];Require(image!=nil,"Cannot allocate original decal atlas source");[image replaceRegion:MTLRegionMake2D(0,0,b.width,b.height) mipmapLevel:0 withBytes:b.bytes.data() bytesPerRow:b.bytesPerRow];}
			Require(image!=nil,"Original decal shared image provider returned no image");a->inputs.push_back(image);}
		std::vector<NativeGroundDecalAtlasVertex> vertices;for(const auto& draw:a->draws)vertices.insert(vertices.end(),draw.vertices.begin(),draw.vertices.end());a->vertices=Buffer(l,vertices.data(),vertices.size()*sizeof(vertices[0]),"Original decal atlas snapped per-mip geometry");impl->atlas=a;
	}
	Require(impl->atlas->source==frame->atlas,"Original decal atlas changed within one generation");p->atlas=impl->atlas;l.AddAllocation(p->atlas->texture);l.AddAllocation(p->atlas->vertices);for(auto image:p->atlas->inputs)l.AddAllocation(image);
	if(!p->atlas->ready){p->atlasPipeline=impl->Pipeline(l,MTLPixelFormatRGBA8Unorm,MTLPixelFormatInvalid,MTLPixelFormatInvalid,true,false,1,validation,milliseconds);l.Retain(p->atlasPipeline);
		for(size_t i=0;i<p->atlas->draws.size();++i){const auto& draw=p->atlas->draws[i];const auto& src=*p->atlas->source->sources[draw.source];AtlasUniforms u{draw.sourceClamp,{src.flipV,0,0,0}};
			auto b=Buffer(l,&u,sizeof(u),"Original decal atlas source clamp");auto args=Arguments(l,2,1,1);[args setAddress:p->atlas->vertices.gpuAddress+i*6*sizeof(NativeGroundDecalAtlasVertex) atIndex:0];[args setAddress:b.gpuAddress atIndex:1];[args setTexture:p->atlas->inputs[draw.source].gpuResourceID atIndex:0];[args setSamplerState:impl->samplers[2].gpuResourceID atIndex:0];p->atlasDraws.push_back({draw.page,draw.level,args});}
	}
	if (const auto dump=TakeNativeGroundDecalAtlasDump()) {
		if (dump->generation!=p->atlas->source->generation) {
			LOG_L(L_WARNING,"[TextureAtlas] Metal decal atlas changed before export; retry the command");
		} else {
			p->dumpExtension=dump->extension;
			const auto& source=*p->atlas->source;
			bool allocated=true;
			for (uint32_t page=0;allocated&&page<source.pages;++page) {
				for (uint32_t level=0;level<source.levels;++level) {
					const uint32_t width=std::max(1u,source.width>>level),height=std::max(1u,source.height>>level);
					const size_t pitch=(size_t(width)*4+255)&~size_t(255);
					auto buffer=[l.Device() newBufferWithLength:pitch*height options:MTLResourceStorageModeShared];
					if (!buffer) {allocated=false;break;}
					p->dumpPlanes.push_back({page,level,width,height,pitch,buffer});
				}
			}
			if (!allocated) {
				LOG_L(L_WARNING,"[TextureAtlas] Cannot allocate Metal decal atlas readback");
				p->dumpPlanes.clear();
			} else {
				for (const auto& plane:p->dumpPlanes) l.AddAllocation(plane.buffer);
			}
		}
	}
	const bool trimTracks=TrimExpiredTrackPrefix(frame->sampleCount);
	const bool matchingUpload=impl->instances&&impl->instances->source==frame->instances&&
  (!impl->instances->directEpoch||(!trimTracks&&impl->instances->directEpoch==decaldriver89::Current()&&DecalMatchesLease89(impl->instances->directEpoch,l)));
	const bool rewound=matchingUpload&&frame->adjustedFrame<impl->lastInstanceAdjustedFrame;
	const bool validUpload=matchingUpload&&(impl->instances->prefix.rows==0||
		(trimTracks&&impl->instances->prefix.CanReuse(impl->lastInstanceAdjustedFrame,frame->adjustedFrame)));
	const bool r8=R8Enabled()&&!trimTracks;
	const bool r8Adaptive=r8&&R8Adaptive();
	const bool r8Trace=R8Trace();
 const bool chargeProduct89=chargeddirect89::Product(); // chargeddirect89
 if(chargeObs89){const auto cr89=decaldriver89::Rows(frame->instances);chargeObs89->enabled=chargeProduct89;chargeObs89->rows=cr89.size();chargeObs89->logical_bytes=cr89.size_bytes();chargeObs89->driver_owner=decaldriver89::Owner(frame->instances)!=nullptr;chargeObs89->medium=chargeddirect89::MediumAdaptive(r8,r8Adaptive,cr89.size_bytes(),l.Device().maxBufferLength);chargeObs89->matching=matchingUpload;chargeObs89->valid=validUpload;chargeObs89->rewound=rewound;chargeObs89->trim=trimTracks;chargeObs89->r8=r8;chargeObs89->adaptive=r8Adaptive;} // chargeddirect89
 if(decalObs89){decalObs89->matching=matchingUpload;decalObs89->valid=validUpload;decalObs89->rewound=rewound;decalObs89->trim=trimTracks;decalObs89->r8=r8;decalObs89->adaptive=r8Adaptive;} // decalattr89
	const auto r8T0=r8Trace?std::chrono::steady_clock::now():std::chrono::steady_clock::time_point{};
	size_t r8Bytes=0,r8BaseBytes=0;bool r8Recycled=false;
	if(!validUpload){
		auto upload=std::make_shared<InstanceResources>();
		upload->source=frame->instances;
		const auto rows=decaldriver89::Rows(frame->instances);
  const auto typeFullFallback89=[&](){ // typecert89
   const auto t89=(typeObs89||decalObs89)?typecert89::Now():0; // typecert89
   upload->allTracks=rows.allTracks();typeFullDone89=true;typeDeferred89=false; // typecert89
   if(t89){const auto ns89=typecert89::Now()-t89;if(typeObs89){++typeObs89->full_calls;typeObs89->full_ns+=ns89;}if(decalObs89)decalObs89->predicate_ns+=ns89;} // typecert89
  }; // typecert89
  const auto typeCheck89=[&](size_t off89,size_t len89){if(!typeUsed89||!typeScan89.all)return;const auto t89=typeObs89?typecert89::Now():0;typecert89::Check(typeScan89,rows,off89,len89);if(typeObs89)typeObs89->scan_ns+=typecert89::Now()-t89;}; // typecert89
if(TrackOnlyCensus()&&!rows.empty()){
   if(decalObs89){decalObs89->census=1;decalObs89->type_attempt=1;} // decalattr89
   const auto decalTypeT89=decalObs89?decalattrib89::Now():0; // decalattr89
   const auto evidence=driverexacttype89::Get(frame->instances);
   if(decalObs89){decalObs89->type_get_ns=decalattrib89::Now()-decalTypeT89;decalObs89->type_known=evidence.known;} // decalattr89
   upload->exactTypeUsed89=evidence.known;
   typeSourceEligible89=typeMaintain89&&!evidence.known&&!decaldriver89::Owner(frame->instances)&&!trimTracks&&!rewound&&r8&&r8Adaptive&&!rows.empty()&&rows.size_bytes()%typecert89::RowBytes==0; // typecert89
   typeDeferred89=typeProduct89&&typeSourceEligible89&&!typecert89::rejected.load(std::memory_order_acquire);typeWasDeferred89=typeDeferred89; // typecert89
   if(typeObs89)typeObs89->evidence_known=evidence.known; // typecert89
   const auto typeStockT89=typeObs89&&!typeDeferred89&&!evidence.known?typecert89::Now():0; // typecert89
   const auto decalPredT89=decalObs89?decalattrib89::Now():0; // decalattr89
   if(!typeDeferred89){ // typecert89
   upload->allTracks=evidence.known?evidence.row==driverexacttype89::All:rows.allTracks();
    if(!evidence.known){typeFullDone89=true;if(typeObs89){++typeObs89->full_calls;typeObs89->full_ns+=typecert89::Now()-typeStockT89;}} // typecert89
   } // typecert89
   if(decalObs89)decalObs89->predicate_ns=decalattrib89::Now()-decalPredT89; // decalattr89
   if(decalObs89&&typeDeferred89)decalObs89->predicate_ns=0; // typecert89
  }
  const NativeGroundDecalInstance empty{};
		GroundDecalExpiredTrackPrefix prefix{};
  if(trimTracks&&!rewound){
   if(!decaldriver89::Owner(frame->instances))prefix=FindGroundDecalExpiredTrackPrefix(frame->instances->values,frame->adjustedFrame);
   else{std::vector<NativeGroundDecalInstance> tmp(rows.size());if(!rows.empty())std::memcpy(tmp.data(),rows.data(),rows.size_bytes());prefix=FindGroundDecalExpiredTrackPrefix(tmp,frame->adjustedFrame);}
  }
		if(prefix.rows){
   const auto decalPrefixT89=decalObs89?decalattrib89::Now():0; // decalattr89
   if(decalObs89)decalObs89->prefix_attempt=1; // decalattr89
			const auto suffix=rows.subspan(prefix.rows);
			upload->buffer=InstanceBuffer89(l,suffix.empty()?&empty:suffix.data(),suffix.empty()?sizeof(empty):suffix.size_bytes(),
				"Original ground decal immutable instance revision",true);
			if(upload->buffer)upload->prefix=prefix;
   if(decalObs89){decalObs89->prefix_ns=decalattrib89::Now()-decalPrefixT89;if(upload->buffer)decalObs89->route=6;} // decalattr89
   if(chargeObs89&&upload->buffer){chargeObs89->route=6;chargeObs89->full_copy_bytes=suffix.empty()?sizeof(empty):suffix.size_bytes();} // chargeddirect89
		}
		r8BaseBytes=upload->buffer?upload->buffer.length:(rows.empty()?sizeof(empty):rows.size_bytes());
		// Allocate on demand, not four maximum-sized buffers up front.
		// The cap covers buffers owned by this pool, not the original
		// immutable allocations used by the unchanged fallback. Pending
		// frames pin their upload object; never modify or evict their slot.
		constexpr size_t MiB=1024*1024, smallLimit=DecalR8Small89, maxSlot=DecalR8MaxSlot89, budget=128*MiB;
		const size_t n=rows.size_bytes();
		if(r8Trace)impl->r8MaxUpload=std::max(impl->r8MaxUpload,n);
		const size_t bucket=n<=smallLimit?MiB/4:2*MiB;
		const bool poolEligible=r8&&n>=32*sizeof(NativeGroundDecalInstance)&&n<=(r8Adaptive?maxSlot:smallLimit)&&
            (!decalcapacity89::Enabled()||decalcapacity89::RoundedFits(n,bucket,l.Device().maxBufferLength));
  if(decalObs89)decalObs89->pool_eligible=poolEligible; // decalattr89
  const bool chargedMedium89=chargeProduct89&&!trimTracks&&!rewound&&chargeddirect89::MediumAdaptive(r8,r8Adaptive,n,l.Device().maxBufferLength); // chargeddirect89
  bool chargedPreferred89=false; // chargeddirect89
  if(chargedMedium89&&poolEligible&&!upload->buffer){if(auto direct=DriverBuffer89(l,frame->instances,true)){upload->buffer=direct;upload->directEpoch=decaldriver89::Current();chargedPreferred89=true;}} // chargeddirect89
  if(chargeObs89){chargeObs89->pool_eligible=poolEligible;chargeObs89->prefer=chargedPreferred89;if(chargedPreferred89)chargeObs89->route=7;} // chargeddirect89
  if(chargedPreferred89&&typeDeferred89)typeFullFallback89();
  if(!chargedPreferred89){ // chargeddirect89
		if(poolEligible){
			const size_t capacity=((n+bucket-1)/bucket)*bucket;
   if(decalObs89)decalObs89->capacity=capacity; // decalattr89
   if(chargeObs89)chargeObs89->capacity=capacity; // chargeddirect89
   const auto decalSearchT89=decalObs89?decalattrib89::Now():0; // decalattr89
			GroundDecalGPU::Impl::R8Slot* spare=nullptr;
			GroundDecalGPU::Impl::R8Slot* best=nullptr;
			for(auto& slot:impl->r8Slots){
    if(decalObs89)++decalObs89->searched; // decalattr89
    if(chargeObs89)++chargeObs89->searched; // chargeddirect89
				if(!slot.prepared.expired())continue;
    if(decalObs89)++decalObs89->expired; // decalattr89
    if(chargeObs89)++chargeObs89->expired; // chargeddirect89
				if(!spare||(!slot.buffer&&(!r8Adaptive||spare->buffer)))spare=&slot;
				if(slot.buffer&&slot.buffer.length>=n&&
				   (!best||slot.buffer.length<best->buffer.length))best=&slot;
			}
   if(decalObs89){decalObs89->slot_search_ns=decalattrib89::Now()-decalSearchT89;decalObs89->best_found=best!=nullptr;decalObs89->spare_found=spare!=nullptr;} // decalattr89
   if(chargeObs89){chargeObs89->best_found=best!=nullptr;chargeObs89->spare_found=spare!=nullptr;} // chargeddirect89
			const auto* src=reinterpret_cast<const unsigned char*>(rows.data());
			if(best){
    if(decalObs89){decalObs89->route=1;decalObs89->selected_slot=uint64_t(best-impl->r8Slots.data())+1;decalObs89->selected_expired=1;decalObs89->selected_buffer=decalattrib89::Ptr(best->buffer);decalObs89->selected_address=best->buffer.gpuAddress;decalObs89->selected_length=best->buffer.length;decalObs89->selected_valid_bytes=best->validBytes;decalObs89->prior=best->attribution89;} // decalattr89
    if(chargeObs89){chargeObs89->route=1;chargeObs89->selected_valid_bytes=best->validBytes;} // chargeddirect89
    if(typeMaintain89){ // typecert89
     const auto tg89=typeObs89?typecert89::Now():0; // typecert89
     typeSlot89=size_t(best-impl->r8Slots.data())+1;typePrior89=best->typeCertificate89;typePriorStamp89=best->typeStamp89; // typecert89
     typeWould89=typeSourceEligible89&&best->buffer.device==l.Device()&&best->buffer.storageMode==MTLStorageModeShared&&best->buffer.contents&&typecert89::Admissible(typePrior89,typecert89::Ptr(best->buffer),best->buffer.gpuAddress,best->buffer.length,best->validBytes,typecert89::Ptr(l.Device()),typecert89::Ptr(l.ContextIdentity())); // typecert89
     typeUsed89=typeDeferred89&&typeWould89&&!typecert89::rejected.load(std::memory_order_acquire); // typecert89
     typeLate89=typecert89::ClaimLate(typeKey89,typeWould89); // typecert89
     best->typeCertificate89={};best->typeStamp89={}; // typecert89
     if(typeObs89)typeObs89->guard_ns+=typecert89::Now()-tg89; // typecert89
    } // typecert89
    if(typeDeferred89&&!typeUsed89)typeFullFallback89(); // typecert89
				auto* dst=static_cast<unsigned char*>(best->buffer.contents);
				const size_t overlap=std::min(n,best->validBytes), stride=32*sizeof(NativeGroundDecalInstance);
				size_t changed=0;
    if(decalObs89){decalObs89->overlap=overlap;decalObs89->stride=stride;decalObs89->overlap_begin_ns=decalattrib89::Now();} // decalattr89
    if(chargeObs89)chargeObs89->overwrite_begin_ns=chargeddirect89::Now(); // chargeddirect89
    if(typeLate89)typeOverwriteBegin89=typecert89::Now(); // typecert89
				for(size_t i=0;i<overlap;i+=stride){
					const size_t len=std::min(stride,overlap-i);
     const bool decalCmpSample89=decalObs89&&(decalObs89->compare_chunks%128==0); // decalattr89
     const auto decalCmpT89=decalCmpSample89?decalattrib89::Now():0; // decalattr89
     const bool decalDifferent89=std::memcmp(dst+i,src+i,len)!=0; // decalattr89
     if(chargeObs89)chargeObs89->compare_bytes+=len; // chargeddirect89
     if(decalObs89){if(decalCmpSample89){decalObs89->cmp_sample_ns+=decalattrib89::Now()-decalCmpT89;++decalObs89->cmp_sample_calls;decalObs89->cmp_sample_bytes+=len;}++decalObs89->compare_chunks;decalObs89->compare_bytes+=len;if(decalDifferent89){if(!decalObs89->different_chunks)decalObs89->first_diff_offset=i;decalObs89->last_diff_end=i+len;++decalObs89->different_chunks;decalObs89->different_bytes+=len;}else{++decalObs89->equal_chunks;decalObs89->equal_bytes+=len;}} // decalattr89
     if(decalDifferent89){ // decalattr89
      const auto decalCopyT89=decalObs89?decalattrib89::Now():0; // decalattr89
      std::memcpy(dst+i,src+i,len);changed+=len; // decalattr89
      if(decalObs89){decalObs89->changed_copy_ns+=decalattrib89::Now()-decalCopyT89;++decalObs89->changed_copy_chunks;decalObs89->changed_copy_bytes+=len;} // decalattr89
      typeCheck89(i,len); // typecert89
     } // decalattr89
     if(typeObs89&&typeWould89&&!decalDifferent89)typeObs89->equal_rows+=len/typecert89::RowBytes; // typecert89
					if(changed>=n/4&&i+len<overlap){
      const auto decalRemainderT89=decalObs89?decalattrib89::Now():0; // decalattr89
						std::memcpy(dst+i+len,src+i+len,overlap-i-len);
      if(decalObs89){decalObs89->threshold_ns=decalattrib89::Now()-decalRemainderT89;decalObs89->threshold_bytes=overlap-i-len;} // decalattr89
      typeCheck89(i+len,overlap-i-len); // typecert89
						changed+=overlap-i-len;break;
					}
				}
    if(decalObs89)decalObs89->overlap_end_ns=decalattrib89::Now(); // decalattr89
    if(n>overlap){ // decalattr89
     const auto decalTailT89=decalObs89?decalattrib89::Now():0; // decalattr89
     std::memcpy(dst+overlap,src+overlap,n-overlap);changed+=n-overlap; // decalattr89
     if(decalObs89){decalObs89->tail_ns=decalattrib89::Now()-decalTailT89;decalObs89->tail_bytes=n-overlap;} // decalattr89
     typeCheck89(overlap,n-overlap); // typecert89
    } // decalattr89
    if(chargeObs89)chargeObs89->overwrite_end_ns=chargeddirect89::Now(); // chargeddirect89
    if(typeLate89)typeOverwriteEnd89=typecert89::Now(); // typecert89
    if(typeUsed89){if(typeScan89.all){upload->allTracks=true;typePositive89=true;typeDeferred89=false;}else{typeMixed89=true;typeFullFallback89();}} // typecert89
				r8Bytes=changed;r8Recycled=true;upload->buffer=best->buffer;
    if(chargeObs89)chargeObs89->changed_bytes=changed; // chargeddirect89
				best->validBytes=n;best->prepared=upload;
    if(decalQA89)best->attribution89={}; // decalattr89
    if(typeMaintain89&&typeSourceEligible89&&upload->allTracks&&(typeFullDone89||typePositive89)&&!typecert89::rejected.load(std::memory_order_acquire))best->typeCertificate89={typecert89::Ptr(frame->instances.get()),frame->instances->revision,typecert89::Ptr(best->buffer),best->buffer.gpuAddress,best->buffer.length,n,typecert89::Ptr(l.Device()),typecert89::Ptr(l.ContextIdentity()),true}; // typecert89
				if(r8Trace&&n>smallLimit){
					++impl->r8LargeReuse;
					if(changed<n)++impl->r8LargePartial;
				}
			}else if(spare&&!r8Adaptive){
    if(typeDeferred89)typeFullFallback89(); // typecert89
				// Fixed R8: match its original replacement and failure semantics.
    const auto decalAllocT89=decalObs89?decalattrib89::Now():0; // decalattr89
    if(decalObs89)decalObs89->alloc_attempt=1; // decalattr89
				auto buffer=[l.Device() newBufferWithLength:capacity options:MTLResourceStorageModeShared];
    if(decalObs89){decalObs89->alloc_ns=decalattrib89::Now()-decalAllocT89;decalObs89->alloc_success=bool(buffer);} // decalattr89
				if(buffer){
     const auto decalInitT89=decalObs89?decalattrib89::Now():0; // decalattr89
     if(typeMaintain89){spare->typeCertificate89={};spare->typeStamp89={};} // typecert89
					std::memcpy(buffer.contents,src,n);
     if(decalObs89){decalObs89->route=2;decalObs89->init_copy_ns=decalattrib89::Now()-decalInitT89;decalObs89->init_copy_bytes=n;} // decalattr89
     if(chargeObs89){chargeObs89->route=2;chargeObs89->init_copy_bytes=n;} // chargeddirect89
					buffer.label=String("R8 retired ground decal instance buffer");
					if(r8Trace)impl->r8PoolBytes-=spare->buffer.length;
					upload->buffer=buffer;spare->buffer=buffer;
					spare->validBytes=n;spare->prepared=upload;
     if(typeMaintain89){typeSlot89=size_t(spare-impl->r8Slots.data())+1;if(typeSourceEligible89&&upload->allTracks&&typeFullDone89&&!typecert89::rejected.load(std::memory_order_acquire))spare->typeCertificate89={typecert89::Ptr(frame->instances.get()),frame->instances->revision,typecert89::Ptr(spare->buffer),spare->buffer.gpuAddress,spare->buffer.length,n,typecert89::Ptr(l.Device()),typecert89::Ptr(l.ContextIdentity()),true};} // typecert89
     if(decalQA89)spare->attribution89={}; // decalattr89
					if(r8Trace){
						impl->r8PoolBytes+=capacity;
						impl->r8PoolPeak=std::max(impl->r8PoolPeak,impl->r8PoolBytes);
						++impl->r8Allocations;
					}
					r8Recycled=true;r8Bytes=n;
				}
			}else if(spare){
    if(typeDeferred89)typeFullFallback89(); // typecert89
				// Check whether reclaiming retired slots could make room,
				// before dropping any of them.
				size_t reclaimed=0;
				for(auto& slot:impl->r8Slots)
					if(slot.prepared.expired()&&slot.buffer)reclaimed+=slot.buffer.length;
				if(capacity<=budget-(impl->r8PoolBytes-reclaimed)){
					auto releaseRetired=[&](GroundDecalGPU::Impl::R8Slot& slot){
						if(!slot.buffer)return;
						impl->r8PoolBytes-=slot.buffer.length;slot={};
					};
					releaseRetired(*spare);
					for(auto& slot:impl->r8Slots){
						if(capacity<=budget-impl->r8PoolBytes)break;
						if(slot.prepared.expired())releaseRetired(slot);
					}
    const auto decalAllocT89=decalObs89?decalattrib89::Now():0; // decalattr89
    if(decalObs89)decalObs89->alloc_attempt=1; // decalattr89
					auto buffer=[l.Device() newBufferWithLength:capacity options:MTLResourceStorageModeShared];
    if(decalObs89){decalObs89->alloc_ns=decalattrib89::Now()-decalAllocT89;decalObs89->alloc_success=bool(buffer);} // decalattr89
					if(buffer){
     const auto decalInitT89=decalObs89?decalattrib89::Now():0; // decalattr89
     if(typeMaintain89){spare->typeCertificate89={};spare->typeStamp89={};} // typecert89
						std::memcpy(buffer.contents,src,n);
     if(decalObs89){decalObs89->route=3;decalObs89->init_copy_ns=decalattrib89::Now()-decalInitT89;decalObs89->init_copy_bytes=n;} // decalattr89
     if(chargeObs89){chargeObs89->route=3;chargeObs89->init_copy_bytes=n;} // chargeddirect89
						buffer.label=String("R8 adaptive retired ground decal instance buffer");
						upload->buffer=buffer;spare->buffer=buffer;
						spare->validBytes=n;spare->prepared=upload;
     if(typeMaintain89){typeSlot89=size_t(spare-impl->r8Slots.data())+1;if(typeSourceEligible89&&upload->allTracks&&typeFullDone89&&!typecert89::rejected.load(std::memory_order_acquire))spare->typeCertificate89={typecert89::Ptr(frame->instances.get()),frame->instances->revision,typecert89::Ptr(spare->buffer),spare->buffer.gpuAddress,spare->buffer.length,n,typecert89::Ptr(l.Device()),typecert89::Ptr(l.ContextIdentity()),true};} // typecert89
     if(decalQA89)spare->attribution89={}; // decalattr89
						impl->r8PoolBytes+=capacity;
						if(r8Trace){
							impl->r8PoolPeak=std::max(impl->r8PoolPeak,impl->r8PoolBytes);
							++impl->r8Allocations;
						}
						r8Recycled=true;r8Bytes=n;
					}
				}
			}
			if(r8Trace&&!r8Recycled)++impl->r8PoolMiss;
		}
  if(typeDeferred89)typeFullFallback89(); // typecert89
  } // chargeddirect89
  if(!chargedMedium89){ // chargeddirect89
  if(!upload->buffer&&!trimTracks&&!rows.empty()) {
   const auto decalDirectT89=decalObs89?decalattrib89::Now():0; // decalattr89
   if(decalObs89)decalObs89->direct_attempt=1; // decalattr89
   if(auto direct=DriverBuffer89(l,frame->instances)){upload->buffer=direct;upload->directEpoch=decaldriver89::Current();}
   if(decalObs89){decalObs89->direct_ns=decalattrib89::Now()-decalDirectT89;decalObs89->direct_success=bool(upload->directEpoch);if(upload->directEpoch)decalObs89->route=4;} // decalattr89
  }
   if(chargeObs89&&upload->directEpoch)chargeObs89->route=4; // chargeddirect89
  } // chargeddirect89
  const auto decalFullT89=(decalObs89&&!upload->buffer)?decalattrib89::Now():0; // decalattr89
  if(decalObs89&&!upload->buffer)decalObs89->full_attempt=1; // decalattr89
  if(chargeObs89&&!upload->buffer){chargeObs89->route=5;chargeObs89->full_copy_bytes=rows.empty()?sizeof(empty):rows.size_bytes();} // chargeddirect89
  if(!upload->buffer)
   upload->buffer=InstanceBuffer89(l,rows.empty()?&empty:rows.data(),rows.empty()?sizeof(empty):rows.size_bytes(),
				"Original ground decal immutable instance revision");
  if(decalObs89&&decalObs89->full_attempt){decalObs89->full_ns=decalattrib89::Now()-decalFullT89;decalObs89->route=5;} // decalattr89
		if(!r8Recycled)r8Bytes=upload->directEpoch?0:upload->buffer.length;
		impl->instances=std::move(upload);
	}
	if(r8Trace){
		++impl->r8Frames;
		if(validUpload)++impl->r8Unchanged;
		else if(r8Recycled&&r8Bytes<r8BaseBytes)++impl->r8Partial;
		else if(impl->instances->directEpoch)++impl->r8Direct89;else ++impl->r8Full;
		impl->r8Written+=r8Bytes;impl->r8BaseBytes+=r8BaseBytes;
		impl->r8Ns+=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-r8T0).count();
		if(impl->r8Frames<=2||impl->r8Frames%128==0)
			LOG("[R8Decal] enabled=%u sim=%.2f frames=%llu unchanged=%llu partial=%llu full=%llu written=%llu base=%llu prepare_ns=%llu",unsigned(r8),double(frame->adjustedFrame),static_cast<unsigned long long>(impl->r8Frames),static_cast<unsigned long long>(impl->r8Unchanged),static_cast<unsigned long long>(impl->r8Partial),static_cast<unsigned long long>(impl->r8Full),static_cast<unsigned long long>(impl->r8Written),static_cast<unsigned long long>(impl->r8BaseBytes),static_cast<unsigned long long>(impl->r8Ns));
	}
	if(r8Trace&&impl->r8Direct89&&(impl->r8Frames<=2||impl->r8Frames%128==0))LOG("[DecalDriver89] directBinds=%llu",(unsigned long long)impl->r8Direct89);
 if(r8Trace&&(impl->r8Frames<=2||impl->r8Frames%128==0))
  LOG("[R8Pool] adaptive=%u sim=%.2f frames=%llu live=%zu peak=%zu max_upload=%zu alloc=%llu large_reuse=%llu large_partial=%llu miss=%llu",unsigned(r8Adaptive),double(frame->adjustedFrame),static_cast<unsigned long long>(impl->r8Frames),impl->r8PoolBytes,impl->r8PoolPeak,impl->r8MaxUpload,static_cast<unsigned long long>(impl->r8Allocations),static_cast<unsigned long long>(impl->r8LargeReuse),static_cast<unsigned long long>(impl->r8LargePartial),static_cast<unsigned long long>(impl->r8PoolMiss));
	impl->lastInstanceAdjustedFrame=frame->adjustedFrame;
	p->instances=impl->instances;l.AddAllocation(p->instances->buffer);
 if(p->instances->directEpoch&&driverbank89::Budget()){
  auto* o=decaldriver89::Owner(p->instances->source);auto b=o?std::dynamic_pointer_cast<const DriverBlock89>(o->block):nullptr;
  if(b&&b->ticket){Require(b->buffer==p->instances->buffer&&o->epoch==p->instances->directEpoch,"Driver89 ticket identity mismatch");
   p->directTicketV3=b->ticket;p->directTicketV3->issued.fetch_add(1,std::memory_order_release);}
  if(chargeObs89&&b&&p->directTicketV3){chargeObs89->x.charge=b->charge?b->charge->n:0;chargeObs89->x.charged=chargeddirect89::Charged(b->charge,b->ticket,b->logical,p->instances->buffer.length);} // chargeddirect89
 }

 if(decaldriver89::QA()&&p->instances->directEpoch&&!p->instances->source->values.empty()){
  // Only one packet per changed source. 'values' is the independent game-side QA oracle.
  static std::atomic<uint64_t> last{0};auto& i=*p->instances;const auto rev=i.source->revision;
  auto was=last.load();if(was<rev&&last.compare_exchange_strong(was,rev)){
   const auto n=i.source->values.size()*sizeof(NativeGroundDecalInstance);
   Require(!i.prefix.rows&&n>=384&&n<=i.buffer.length&&decaldriver89::Owner(i.source)->block->logical==n&&i.buffer==DriverBuffer89(l,i.source),"Driver89 actual original slot and consumer differ");
   p->driverQARead=[l.Device() newBufferWithLength:n+384 options:MTLResourceStorageModeShared];
   Require(p->driverQARead&&p->driverQARead.contents,"Driver89 proof readback missing");
   l.AddAllocation(p->driverQARead);p->driverQAAddr=i.buffer.gpuAddress;p->driverQABytes=n;p->driverQARev=rev;
   auto* dst=static_cast<uint8_t*>(p->driverQARead.contents);
   const auto* ref=reinterpret_cast<const uint8_t*>(i.source->values.data());
   for(size_t j=0;j<192;++j){dst[n-192+j]=~ref[n-192+j];dst[n+j]=~ref[n-384+j];dst[n+192+j]=~ref[n-192+j];}
  }
 }

 if(chargeObs89&&chargeddirect89::Claim(chargeKey89,p->instances->source->revision,chargeObs89->medium)){ // chargeddirect89
  const auto lateRows89=decaldriver89::Rows(frame->instances);auto& co89=chargeObs89->x;co89.late=1;co89.oracle_all=lateRows89.allTracks();co89.literal_alias=lateRows89.data()==p->instances->buffer.contents; // chargeddirect89
  co89.pre_equal=p->instances->source==frame->instances&&p->instances->prefix.rows==0&&p->instances->Count()==lateRows89.size()&&chargeddirect89::Literal(lateRows89,p->instances->buffer); // chargeddirect89
 } // chargeddirect89
 if(typeLate89){ // typecert89
  const auto lr89=decaldriver89::Rows(frame->instances);typePriorAll89=p->instances->allTracks;typeOracleAll89=lr89.allTracks(); // typecert89
  typeLatePre89=p->instances->source==frame->instances&&p->instances->prefix.rows==0&&p->instances->Count()==lr89.size()&&typecert89::Literal(lr89,p->instances->buffer); // typecert89
  if(!typeLatePre89||typeOracleAll89!=typePriorAll89){typecert89::rejected.store(true,std::memory_order_release);p->instances->allTracks=typeOracleAll89;if(typeSlot89&&typeSlot89<=impl->r8Slots.size())impl->r8Slots[typeSlot89-1].typeCertificate89={};} // typecert89
 } // typecert89
	p->worldPositions=physicalDepth?nil:WorldPositionsForDraw(l,*frame,images,p->instances->Count());
	const bool trackOnlyEligible=p->instances->allTracks&&p->instances->Count()&&TrackMinimap(m.texture.pixelFormat)&&
    frame->sampleCount==1&&!frame->highQuality&&!InterventionFastMathEnabled();
 if(TrackOnlyRequested()&&trackOnlyEligible){
  static bool reported=false;if(!reported){reported=true;LOG("[GroundDecalTrackOnly] active instances=%zu",p->instances->Count());}
 }
 p->actualTrackPipeline89=TrackOnlyRequested()&&trackOnlyEligible;
 p->surfacePipeline=impl->Pipeline(l,color,depthFormat,stencilFormat,false,frame->highQuality,
		frame->sampleCount,validation,milliseconds,frame->shadows,skipUnusedTerrainColor,
		p->coverageTick!=0,p->worldPositions!=nil,std::nullopt,p->actualTrackPipeline89,physicalDepth);
	l.Retain(p->surfacePipeline);
	const std::array<GroundDecalSceneImage,6> sources={h,n,m,images.shadowDepth,images.shadowColor,d};uint32_t flips=0;
	for(size_t i=0;i<sources.size();++i){flips|=uint32_t(sources[i].flipV)<<i;if(sources[i].texture)l.AddAllocation(sources[i].texture);}
	const auto uniforms=MakeNativeGroundDecalUniforms(*frame,images.fragmentToLogical,flips);
 const GroundDecalPhysicalUniforms physical{uniforms,depthMapping->crop,depthMapping->logicalOrigin};
 auto ub=physicalDepth?Buffer(l,&physical,sizeof(physical),"Original ground decal matrix and physical depth crop"):Buffer(l,&uniforms,sizeof(uniforms),"Original ground decal matrices and material");p->arguments=Arguments(l,p->coverageTick?6:2,p->worldPositions?8:7,6);[p->arguments setAddress:p->instances->buffer.gpuAddress atIndex:0];[p->arguments setAddress:ub.gpuAddress atIndex:1];
 if(chargeObs89){auto& co89=chargeObs89->x;co89.actual_direct=bool(p->instances->directEpoch);co89.all_tracks=p->instances->allTracks;co89.exact_used=p->instances->exactTypeUsed89;co89.track_pipeline=p->actualTrackPipeline89;chargeObs89->prefix_rows=p->instances->prefix.rows; // chargeddirect89
  for(size_t si89=0;si89<impl->r8Slots.size();++si89){auto& ss89=impl->r8Slots[si89];if(ss89.buffer&&ss89.buffer==p->instances->buffer&&!ss89.prepared.owner_before(p->instances)&&!p->instances.owner_before(ss89.prepared)){co89.slot=si89+1;break;}} // chargeddirect89
  co89.Read(p->instances->source,p->instances->buffer,p->arguments,p->instances->Count(),p->directTicketV3.get()); // chargeddirect89
  co89.literal_alias=co89.source_raw&&co89.source_raw==co89.buffer_contents; // chargeddirect89
 } // chargeddirect89
 if(decalObs89){decalObs89->all_tracks=p->instances->allTracks;decalObs89->exact_used=p->instances->exactTypeUsed89;decalObs89->track_pipeline=p->actualTrackPipeline89;decalObs89->prefix_rows=p->instances->prefix.rows;decalObs89->bound_buffer=decalattrib89::Ptr(p->instances->buffer);decalObs89->bound_address=p->instances->buffer.gpuAddress;decalObs89->bound_length=p->instances->buffer.length;decalObs89->bound_count=p->instances->Count();decalObs89->bound_bytes=decalObs89->bound_count*sizeof(NativeGroundDecalInstance);decalObs89->argtable=decalattrib89::Ptr(p->arguments);} // decalattr89
 if(decalQA89){ // decalattr89
  for(size_t si89=0;si89<impl->r8Slots.size();++si89){auto& slot89=impl->r8Slots[si89]; // decalattr89
   if(!slot89.buffer||slot89.buffer!=p->instances->buffer||slot89.prepared.owner_before(p->instances)||p->instances.owner_before(slot89.prepared))continue; // decalattr89
   if(!decalObs89){slot89.attribution89={};break;} // decalattr89
   decalObs89->slot=si89+1;auto& stamp89=slot89.attribution89; // decalattr89
   if(!validUpload){stamp89={};stamp89.upload=decalKey89;} // decalattr89
   else if(stamp89.revision!=decalObs89->revision||stamp89.source_ptr!=decalObs89->source_ptr||stamp89.buffer!=decalObs89->bound_buffer||stamp89.address!=decalObs89->bound_address||stamp89.length!=decalObs89->bound_length||stamp89.valid_bytes!=slot89.validBytes)stamp89={}; // decalattr89
   stamp89.latest=decalKey89;stamp89.revision=decalObs89->revision;stamp89.source_ptr=decalObs89->source_ptr;stamp89.buffer=decalObs89->bound_buffer;stamp89.address=decalObs89->bound_address;stamp89.length=decalObs89->bound_length;stamp89.valid_bytes=slot89.validBytes;stamp89.all_tracks=decalObs89->all_tracks;stamp89.exact_used=decalObs89->exact_used;break; // decalattr89
  } // decalattr89
 } // decalattr89
 if(typeQA89||typeOracle89){ // typecert89
  const bool use89=typecert89::AdmitUse(typeKey89);auto& tw89=p->typeWitness89;bool cp89=false; // typecert89
  for(size_t si89=0;si89<impl->r8Slots.size();++si89){auto& slot89=impl->r8Slots[si89];if(!slot89.buffer||slot89.buffer!=p->instances->buffer||slot89.prepared.owner_before(p->instances)||p->instances.owner_before(slot89.prepared))continue; // typecert89
   typeSlot89=si89+1;cp89=slot89.typeCertificate89.positive; // typecert89
   if(use89){if(!validUpload)slot89.typeStamp89.upload=typeKey89;slot89.typeStamp89.latest=typeKey89;}else slot89.typeStamp89={};break; // typecert89
  } // typecert89
  if(typeObs89){typeObs89->slot=typeSlot89;typeObs89->new_positive=cp89;} // typecert89
  if(use89){tw89.active=true;tw89.key=typeKey89;tw89.source_ptr=typecert89::Ptr(p->instances->source.get());tw89.revision=p->instances->source->revision;tw89.slot=typeSlot89;tw89.buffer=typecert89::Ptr(p->instances->buffer);tw89.address=p->instances->buffer.gpuAddress;tw89.length=p->instances->buffer.length;tw89.count=p->instances->Count();tw89.bytes=tw89.count*typecert89::RowBytes;tw89.argtable=typecert89::Ptr(p->arguments);tw89.all_tracks=p->instances->allTracks;tw89.exact_used=p->instances->exactTypeUsed89;tw89.track_pipeline=p->actualTrackPipeline89;tw89.uploaded=!validUpload;tw89.cert_positive=cp89;tw89.late=typeLate89; // typecert89
   if(typeLate89){tw89.prior=typePrior89;tw89.priorStamp=typePriorStamp89;tw89.enabled=typeProduct89;tw89.would_eligible=typeWould89;tw89.used=typeUsed89;tw89.positive=typePositive89;tw89.mixed_fallback=typeMixed89;tw89.oracle_all=typeOracleAll89;tw89.prior_all=typePriorAll89;tw89.final_all=p->instances->allTracks;tw89.pre_equal=typeLatePre89;tw89.sticky=typecert89::rejected.load(std::memory_order_acquire);tw89.requested_rows=tw89.count;tw89.overwrite_begin_ns=typeOverwriteBegin89;tw89.overwrite_end_ns=typeOverwriteEnd89;} // typecert89
  } // typecert89
 } // typecert89
	if (p->worldPositions) {
		p->worldPositionPipeline=impl->worldPositionPipelines[validation];
		l.Retain(p->worldPositionPipeline);
		[p->arguments setTexture:p->worldPositions.gpuResourceID atIndex:7];
	}
    if (p->coverageTick) {
        const std::array<uint32_t,2> dimensions={uint32_t(frame->viewport[2]),uint32_t(frame->viewport[3])};
        const size_t count=(size_t(dimensions[0])*dimensions[1]*coverageTypes+1)*coverageStages;
        p->coverageCounters=[l.Device() newBufferWithLength:count*sizeof(uint32_t) options:MTLResourceStorageModeShared];
        Require(p->coverageCounters!=nil,"Cannot allocate ground decal coverage counters");
        std::memset(p->coverageCounters.contents,0,p->coverageCounters.length);
        l.AddAllocation(p->coverageCounters);
        const auto size=Buffer(l,dimensions.data(),sizeof(dimensions),"Ground decal coverage viewport");
        [p->arguments setAddress:p->coverageCounters.gpuAddress atIndex:2];
        [p->arguments setAddress:size.gpuAddress atIndex:3];
        p->trackPasses=[l.Device() newBufferWithLength:trackPassCapacity*sizeof(std::array<uint32_t,4>)
            options:MTLResourceStorageModeShared];
        const std::array<uint32_t,2> zero{};
        p->trackPassCount=Buffer(l,zero.data(),p->worldPositions?sizeof(zero):sizeof(uint32_t),"GroundDecal ordered track pass count");
        Require(p->trackPasses!=nil,"Cannot allocate GroundDecal track pass records");
        l.AddAllocation(p->trackPasses);
        [p->arguments setAddress:p->trackPasses.gpuAddress atIndex:4];
        [p->arguments setAddress:p->trackPassCount.gpuAddress atIndex:5];
    }
	for(size_t i=0;i<sources.size();++i)if(sources[i].texture)[p->arguments setTexture:sources[i].texture.gpuResourceID atIndex:i];[p->arguments setTexture:p->atlas->texture.gpuResourceID atIndex:6];for(size_t i=0;i<impl->samplers.size();++i)[p->arguments setSamplerState:impl->samplers[i].gpuResourceID atIndex:i];
	static const bool indexG01=[](){const char* v=std::getenv("BAR_NATIVE_GROUND_DECAL_INDEX_G01");return v&&std::strcmp(v,"1")==0;}();
	static const bool probeG01=[](){const char* v=std::getenv("BAR_NATIVE_GROUND_DECAL_INDEX_G01_PROBE");return v&&std::strcmp(v,"1")==0;}();
	p->probeG01=probeG01;
	if(probeG01)p->probeReasonG01=!indexG01?1u:frame->sampleCount!=1?2u:p->instances->Count()==0?3u:0u;
	if(GroundDecalIndexEligibleG01(indexG01,frame->sampleCount,p->instances->Count())){
		// Allocation nil is an optional optimization miss before encoding.
		// Lease/state failures still propagate: never hide a residency error.
  static const bool reuseFixedIndices=cpuRecovery::Trial("BAR_NATIVE_TRIAL_DECAL_FIXED_INDEX_REUSE");
  id<MTLBuffer> indices=nil;
  const bool reuse=reuseFixedIndices&&impl->fixedIndices!=nil&&impl->fixedIndices.device==l.Device()&&GroundDecalIndexBufferValidG01(impl->fixedIndices.gpuAddress,impl->fixedIndices.length);
  cpuRecovery::Record(cpuRecovery::DS2,!reuse,reuse,reuse);
  if(reuse){indices=impl->fixedIndices;l.AddAllocation(indices);}
  else indices=Buffer(l,GroundDecalIndicesG01.data(),GroundDecalIndexBytesG01,"Ground decal G01 immutable cube indices",true);
  if(indices&&GroundDecalIndexBufferValidG01(indices.gpuAddress,indices.length)){
   if(reuseFixedIndices)impl->fixedIndices=indices;
   p->indicesG01=indices;
  }
		else if(probeG01)p->probeReasonG01=4;
	}
 if(decalObs89){decalObs89->leaf_end_ns=decalattrib89::Now();auto& wa89=p->attribution89;wa89.key=decalKey89;wa89.source_ptr=decalObs89->source_ptr;wa89.revision=decalObs89->revision;wa89.slot=decalObs89->slot;wa89.buffer=decalObs89->bound_buffer;wa89.address=decalObs89->bound_address;wa89.length=decalObs89->bound_length;wa89.count=decalObs89->bound_count;wa89.bytes=decalObs89->bound_bytes;wa89.argtable=decalObs89->argtable;wa89.all_tracks=decalObs89->all_tracks;wa89.exact_used=decalObs89->exact_used;wa89.track_pipeline=decalObs89->track_pipeline;wa89.active=true;decalObs89->Finish();} // decalattr89
 else if(decalQA89)decalattrib89::Close(decalKey89); // decalattr89
 if(chargeObs89){chargeObs89->leaf_end_ns=chargeddirect89::Now();chargeObs89->Finish(p->chargedWitness89);} // chargeddirect89
 else if(chargeQA89)chargeddirect89::Close(chargeKey89); // chargeddirect89
 if(typeObs89){typeObs89->source_eligible=typeSourceEligible89;typeObs89->deferred=typeWasDeferred89;typeObs89->would_eligible=typeWould89;typeObs89->used=typeUsed89;typeObs89->positive=typePositive89;typeObs89->mixed_fallback=typeMixed89;typeObs89->scan_ranges=typeScan89.rangeCount;typeObs89->scan_rows=typeScan89.requestedRows;typeObs89->scan_proven_rows=typeScan89.provenRows;typeObs89->scan_unknown_false=typeScan89.unknownFalse;typeObs89->source_ptr=typecert89::Ptr(frame->instances.get());typeObs89->revision=frame->instances->revision;typeObs89->rows=decaldriver89::Rows(frame->instances).size();typeObs89->logical_bytes=typeObs89->rows*typecert89::RowBytes;typeObs89->route=decalObs89?decalObs89->route:0;typeObs89->prior=typePrior89;typeObs89->priorStamp=typePriorStamp89;typeObs89->final_all=p->instances->allTracks;typeObs89->exact_used=p->instances->exactTypeUsed89;typeObs89->track_pipeline=p->actualTrackPipeline89;typeObs89->Finish();} // typecert89
 else if(typeQA89)typecert89::Close(typeKey89); // typecert89
 if(p->typeWitness89.active){p->typeWitness89.Use();p->typeWitness89.Oracle();} // typecert89
 if(typeQA89||typeOracle89)typecert89::CloseUse(typeKey89); // typecert89
	return std::unique_ptr<PreparedGroundDecal>(new PreparedGroundDecal(std::move(p)));
}
}
