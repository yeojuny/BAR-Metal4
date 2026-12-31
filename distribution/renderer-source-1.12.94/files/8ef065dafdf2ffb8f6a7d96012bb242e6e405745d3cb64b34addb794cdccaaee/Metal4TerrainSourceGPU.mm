#include "System/Log/ILog.h"
#include "Rendering/Backend/NativeTerrainMatrixMemo.h"
#include <cstdlib>
#include <cstring>
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "Metal4TerrainSourceGPU.h"
#include "TerrainWork89.h"
#include <dispatch/dispatch.h>
#include "TerrainTransportOnce89.h"
#include "TerrainGroupCPUCommon89.h"
#include "TerrainGroupCPUClean89.h"
#include "TerrainGroupCPUReflection89.h"
#include "TerrainIBLOptical89.h"
#include <cstdio>
#include "CommonPrepProbe89.h"
#include "CommonPrepDepth89.h"
#include "RenderOwnerCensus89.h"
#include <unordered_set>
#include <deque>
#include <set>
#include <bit>
#include "Metal4TerrainOwnerRoster.h"
#include "Metal4InterventionMath.h"
#include "Metal4RetiredArguments.h"
#include "Metal4SharedUploadPool.h"
#include "Metal4InterventionPools.h"
#include "Metal4TerrainSampling211.h"
#include "Metal4TerrainGeometryCache.inc"
#include "Rendering/Backend/NativePreparationTrace.h"
#include "Metal4TerrainUniformBatch.inc"
#include "Metal4ShadowTextureNative.h"
#include "NativeSMFCompositeOriginalSource.h"
#include "Metal4NativeEffectState.h"
#include "TerrainLexicalSmall89.h"
#include "NativeSMFTerrainOriginalSource.h"
#include "NativeSMFTerrainShaders.h"
#include <simd/simd.h>
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#endif
#include <algorithm>
#include <atomic>
#include <array>
#include <optional>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <limits>
#include <map>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string_view>
#include <tuple>
#include <utility>

namespace rendering::metal4 {
namespace {
bool OmitTrailingMipRegistration89()noexcept{
 static const bool on=[] {const char*p=std::getenv("BAR_LOCAL_TERRAIN_DUPLICATE_MIP_REGISTER89");const char*q=std::getenv("BAR_NATIVE_INTERVENTION_PERSISTENT_RESIDENCY");return p&&p[0]=='1'&&p[1]=='\0'&&!(q&&q[0]=='1'&&q[1]=='\0');}();return on;
}
struct UnsupportedSource : std::runtime_error { using std::runtime_error::runtime_error; };
uint64_t SourceHash(std::string_view bytes)
{
	uint64_t hash=14695981039346656037ULL;
	for(unsigned char byte:bytes)hash=(hash^byte)*1099511628211ULL;
	return hash;
}
using Definitions=std::map<std::string,std::string>;
Definitions ParseDefinitions(const NativeTerrainProgramRequest& request)
{
	Definitions result;
	std::istringstream input(request.rawDefinitions+"\n"+request.flagDefinitions);
	std::string line;
	while(std::getline(input,line)) {
		if(line.empty())continue;
		Require(line.starts_with("#define "),"Original terrain definition syntax is invalid");
		const auto split=line.find_first_of(" \t",8);
		const auto name=line.substr(8,split==std::string::npos?split:split-8);
		std::string value;
		if(split!=std::string::npos) {
			const auto start=line.find_first_not_of(" \t",split);
			if(start!=std::string::npos)value=line.substr(start);
		}
		Require(result.emplace(name,value).second,"Original terrain definitions contain a duplicate name");
	}
	const std::vector<std::pair<std::string,std::string>> actual(result.begin(),result.end());
	Require(actual==request.identity.defines,"Original terrain definition identity differs from actual source request");
	return result;
}
enum class ImageKind { Color2D, Cube, Shadow };
struct SamplerABI {std::string name;NativeTerrainUniformSlot slot;ImageKind kind=ImageKind::Color2D;};
struct Profile {
	bool border=false, deferred=false, combined=false, composite=false;
	bool MRT() const { return deferred||combined; }
	Definitions defines;
	std::vector<SamplerABI> fragment;
	std::map<std::string,NativeTerrainUniformValue> defaults;
	bool Has(const char* name)const{return defines.contains(name);}
	void Float(const char* name,unsigned rows,unsigned columns=1) {
		NativeTerrainUniformValue v;v.rows=rows;v.columns=columns;
		v.values=std::vector<float>(rows*columns,0.0f);defaults.emplace(name,std::move(v));
	}
	void Int(const char* name,unsigned rows=1) {
		NativeTerrainUniformValue v;v.rows=rows;v.values=std::vector<int32_t>(rows,0);defaults.emplace(name,std::move(v));
	}
	void Image(NativeTerrainUniformSlot slot,ImageKind kind=ImageKind::Color2D) {
  const char* name=NativeTerrainUniformNames[size_t(slot)];fragment.push_back({name,slot,kind});Int(name);
 }
};
void AddOriginalSurfaceABI(Profile& p,bool advanced)
{
	p.Int("texSquare",2);p.Int("heightMapTex");p.Float("specularTexGen",2);p.Image(NativeTerrainUniformSlot::diffuseTex);
	if(advanced){p.Image(NativeTerrainUniformSlot::normalsTex);p.Float("normalTexGen",2);
		if(!p.deferred){p.Float("lightDir",4);p.Float("groundAmbientColor",3);p.Float("groundDiffuseColor",3);}
		if(!p.Has("SMF_SPECULAR_LIGHTING")){p.Float("groundSpecularColor",3);if(!p.deferred)p.Float("groundSpecularExponent",1);}
		if((!p.deferred&&p.Has("SMF_SKY_REFLECTIONS"))||p.Has("SMF_PARALLAX_MAPPING"))p.Float("cameraPos",3);
	}else p.Image(NativeTerrainUniformSlot::shadingTex);
	if(p.Has("SMF_DETAIL_NORMAL_TEXTURE_SPLATTING")) {
		p.Image(NativeTerrainUniformSlot::splatDetailNormalTex1);p.Image(NativeTerrainUniformSlot::splatDetailNormalTex2);p.Image(NativeTerrainUniformSlot::splatDetailNormalTex3);p.Image(NativeTerrainUniformSlot::splatDetailNormalTex4);p.Image(NativeTerrainUniformSlot::splatDistrTex);
	}else if(p.Has("SMF_DETAIL_TEXTURE_SPLATTING")){p.Image(NativeTerrainUniformSlot::splatDetailTex);p.Image(NativeTerrainUniformSlot::splatDistrTex);}
	else p.Image(NativeTerrainUniformSlot::detailTex);
	if(p.Has("SMF_DETAIL_NORMAL_TEXTURE_SPLATTING")||p.Has("SMF_DETAIL_TEXTURE_SPLATTING")){p.Float("splatTexScales",4);p.Float("splatTexMults",4);}
	if(!p.deferred&&p.Has("HAVE_INFOTEX")){p.Image(NativeTerrainUniformSlot::infoTex);p.Float("infoTexGen",2);p.Float("infoTexIntensityMul",1);}
	if(p.Has("SMF_SPECULAR_LIGHTING"))p.Image(NativeTerrainUniformSlot::specularTex);
	if(!p.deferred&&p.Has("HAVE_SHADOWS")){p.Image(NativeTerrainUniformSlot::shadowTex,ImageKind::Shadow);p.Image(NativeTerrainUniformSlot::shadowColorTex);p.Float("shadowMat",4,4);p.Float("groundShadowDensity",1);}
	if(!p.deferred&&p.Has("SMF_WATER_ABSORPTION")){p.Float("mapHeights",2);p.Float("waterMinColor",3);p.Float("waterBaseColor",3);p.Float("waterAbsorbColor",3);}
	if(!p.deferred&&p.Has("SMF_SKY_REFLECTIONS")){p.Image(NativeTerrainUniformSlot::skyReflectTex,ImageKind::Cube);p.Image(NativeTerrainUniformSlot::skyReflectModTex);}
	if(p.Has("SMF_BLEND_NORMALS"))p.Image(NativeTerrainUniformSlot::blendNormalsTex);
	if(p.Has("SMF_LIGHT_EMISSION"))p.Image(NativeTerrainUniformSlot::lightEmissionTex);
	if(p.Has("SMF_PARALLAX_MAPPING"))p.Image(NativeTerrainUniformSlot::parallaxHeightTex);
	Require(p.fragment.size()<=16,"Actual SMF fragment sampler ABI exceeds Metal's per-stage sampler limit");
}
Profile OriginalProfile(const NativeTerrainProgramRequest& request)
{
	const auto& identity=request.identity;
	Require(identity.contextGeneration&&identity.originalProgram&&identity.originalProgramGeneration&&identity.sourceRevision,
		"Original terrain compile request lacks its source lifetime");
	Require(identity.vertexSourceHash==SourceHash(request.vertexSource)&&identity.fragmentSourceHash==SourceHash(request.fragmentSource),
		"Original terrain stage hash differs from retained source bytes");
	switch(identity.selection) {
		case NativeTerrainProgramSelection::ForwardStandard:case NativeTerrainProgramSelection::ForwardAdvanced:
		case NativeTerrainProgramSelection::DeferredAdvanced:case NativeTerrainProgramSelection::Border:break;
		case NativeTerrainProgramSelection::CombinedAdvanced:case NativeTerrainProgramSelection::Composite:break;
		case NativeTerrainProgramSelection::LuaForward:case NativeTerrainProgramSelection::LuaDeferred:
			throw UnsupportedSource("Original Lua terrain program requires its own observed source translation and compiled ABI");
		default:throw std::runtime_error("Original terrain program selection is invalid");
	}
	if(identity.selection==NativeTerrainProgramSelection::Composite){
		if(request.vertexSource!=smforiginal::COMPOSITE_VERTEX_SOURCE||request.fragmentSource!=smforiginal::COMPOSITE_FRAGMENT_SOURCE)
			throw UnsupportedSource("Original SMFComposite VFS source differs from the exact color/depth translation");
		if(!request.attributeBindings.empty()||(!request.outputBindings.empty()&&request.outputBindings!=std::vector<std::pair<std::string,uint32_t>>{{"fragColor",0}}))
			throw UnsupportedSource("Original SMFComposite built-in quad/output ABI differs");
		Profile p;p.composite=true;p.defines=ParseDefinitions(request);if(!p.defines.empty())throw UnsupportedSource("Modified original composite definitions require their actual source translation");
		p.Image(NativeTerrainUniformSlot::colorTex);p.Image(NativeTerrainUniformSlot::depthTex);return p;
	}
	if(identity.selection==NativeTerrainProgramSelection::Border) {
		if(request.vertexSource!=smforiginal::BORDER_VERTEX_SOURCE||request.fragmentSource!=smforiginal::BORDER_FRAGMENT_SOURCE)
			throw UnsupportedSource("Original SMF border VFS source differs from its exact supported translation");
		if(request.attributeBindings!=std::vector<std::pair<std::string,uint32_t>>{{"vertexCol",1},{"vertexPos",0}})
			throw UnsupportedSource("Original SMF border position/color attribute bindings differ from its actual ABI");
		if(!request.outputBindings.empty()&&request.outputBindings!=std::vector<std::pair<std::string,uint32_t>>{{"fragColor",0}})
			throw UnsupportedSource("Original SMF border output requires another actual target ABI");
		Profile border;border.border=true;border.defines=ParseDefinitions(request);
		if(!border.defines.empty())
			throw UnsupportedSource("Original SMF border has modified compile definitions requiring their own exact translation");
		border.Int("texSquare",2);border.Int("heightMapTex");border.Float("borderMinHeight",1);border.Float("mapSize",4);
		border.Image(NativeTerrainUniformSlot::diffuseTex);border.Image(NativeTerrainUniformSlot::detailsTex);
		return border;
	}
	if(request.vertexSource!=smforiginal::VERTEX_SOURCE||request.fragmentSource!=smforiginal::FRAGMENT_SOURCE)
		throw UnsupportedSource("Original SMF VFS source differs from the exact supported source; modified shaders require their own translation");
	if(request.attributeBindings!=std::vector<std::pair<std::string,uint32_t>>{{"vertexPos",0}})
		throw UnsupportedSource("Original SMF vertexPos attribute binding differs from its supported original ABI");
	Profile p;p.deferred=identity.selection==NativeTerrainProgramSelection::DeferredAdvanced;p.combined=identity.selection==NativeTerrainProgramSelection::CombinedAdvanced;p.defines=ParseDefinitions(request);
	const std::vector<std::pair<std::string,uint32_t>> output={{p.MRT()?"fragData":"fragColor",0}};
	if(!request.outputBindings.empty()&&request.outputBindings!=output)
		throw UnsupportedSource("Original SMF fragment output binding requires another actual target ABI");
	// The target GLSL uses defined(SMF_COMBINED_PASS), including value0.
	// Preserve that original selection and require its sixth-color producer.
	if(p.Has("SMF_COMBINED_PASS")!=p.combined)
		throw UnsupportedSource("Original combined SMF program and actual six-color definition disagree");
	if(p.Has("DEFERRED_MODE")!=p.deferred)
		throw UnsupportedSource("Original SMF selected owner and actual deferred output definition disagree");
	// These are the exact target GeometryBuffer attachment indices. Depth is
	// raster depth, not a color; the combined path owns optional color5.
	const Definitions deferredIndices={{"GBUFFER_NORMTEX_IDX","0"},{"GBUFFER_DIFFTEX_IDX","1"},
		{"GBUFFER_SPECTEX_IDX","2"},{"GBUFFER_EMITTEX_IDX","3"},{"GBUFFER_MISCTEX_IDX","4"},
		{"GBUFFER_COLORTEX_IDX","5"},{"GBUFFER_ZVALTEX_IDX","6"}};
	if(p.MRT())for(const auto& [name,value]:deferredIndices) {
		const auto found=p.defines.find(name);
		if(found==p.defines.end()||found->second!=value)
			throw UnsupportedSource("Original SMF deferred attachment definition differs from its actual MRT ABI: "+name);
	}
	const std::set<std::string> flags={"SMF_ADV_SHADING","SMF_VOID_WATER","SMF_VOID_GROUND","SMF_SPECULAR_LIGHTING",
		"SMF_DETAIL_TEXTURE_SPLATTING","SMF_DETAIL_NORMAL_TEXTURE_SPLATTING","SMF_DETAIL_NORMAL_DIFFUSE_ALPHA",
		"SMF_WATER_ABSORPTION","SMF_SKY_REFLECTIONS","SMF_BLEND_NORMALS","SMF_LIGHT_EMISSION",
		"SMF_PARALLAX_MAPPING","HAVE_SHADOWS","HAVE_INFOTEX","DEFERRED_MODE","SMF_COMBINED_PASS"};
	for(const auto& [name,value]:p.defines) {
		if(p.MRT()&&deferredIndices.contains(name))continue;
		if(name=="SMF_TEXSQUARE_SIZE"||name=="SMF_INTENSITY_MULT") {
			size_t used=0;float numeric=0;
			try{numeric=std::stof(value,&used);}catch(const std::exception&){throw UnsupportedSource("Original SMF numeric definition is not a supported literal: "+name);}
			if(used!=value.size()||!std::isfinite(numeric)||numeric<=0||value.find_first_not_of("0123456789.eE+-")!=std::string::npos)
				throw UnsupportedSource("Original SMF numeric definition is not a supported positive literal: "+name);
		} else if(!flags.contains(name)||(value!=""&&value!="0"&&value!="1")) {
			throw UnsupportedSource("Original SMF compile definition has no supported translation: "+name);
		}
	}
	if(!p.Has("SMF_TEXSQUARE_SIZE")||!p.Has("SMF_INTENSITY_MULT"))throw UnsupportedSource("Original SMF required compile constants are missing");
	const bool advanced=p.MRT()||identity.selection==NativeTerrainProgramSelection::ForwardAdvanced;
	if(p.Has("SMF_ADV_SHADING")!=advanced)throw UnsupportedSource("Original SMF selected owner and actual advanced define disagree");
	if(!advanced)for(const auto& [name,value]:p.defines) {
		if(flags.contains(name)&&name!="HAVE_INFOTEX")throw UnsupportedSource("Original standard SMF source has a nonstandard feature definition: "+name);
	}
	AddOriginalSurfaceABI(p,advanced);
	return p;
}
bool EnabledTerrainSplatExperiment(const char* name)
{
	const char* value=std::getenv(name);
	return value!=nullptr&&std::string_view(value)=="1";
}

bool TerrainCanonicalSurfacesRequested()
{
	static const bool enabled=EnabledTerrainSplatExperiment("BAR_NATIVE_SMF_FORWARD_CANONICAL_SURFACES");
	return enabled;
}

bool TerrainSplatSkipRequested()
{
	static const bool enabled=EnabledTerrainSplatExperiment("BAR_NATIVE_TERRAIN_SPLAT_SKIP_ZERO");
	return enabled;
}

bool TerrainSplatMaskRequested()
{
	static const bool enabled=EnabledTerrainSplatExperiment("BAR_NATIVE_TERRAIN_SPLAT_MASK");
	return enabled;
}

enum TerrainSplatShaderMode : unsigned { TerrainSplatSkipZero=1u, TerrainSplatWriteMask=2u };

void ConfigureTerrainSplatExperiment(std::string& source,const Profile& profile,unsigned splatMode)
{
	if(!splatMode)return;
	const bool skipZero=(splatMode&TerrainSplatSkipZero)!=0;
	const bool writeMask=(splatMode&TerrainSplatWriteMask)!=0;
	const auto replace=[&source](std::string_view needle,std::string_view replacement){
		Require(NativeSMFUnique211(source,needle),"Terrain splat experiment source contract changed");
		source.replace(source.find(needle),needle.size(),replacement);
	};
	using namespace smforiginal;
	const auto samples=skipZero?SPLAT_ZERO_SKIPPED_SAMPLES:SPLAT_ZERO_ORIGINAL_SAMPLES;
	replace(SPLAT_ZERO_ORIGINAL_SAMPLES,std::string(SPLAT_ZERO_QUAD_MASK)+"\t"+std::string(samples));
	if(writeMask) {
		const std::string marker(SPLAT_ZERO_MISC_OUTPUT);
		if(profile.deferred)replace("out.misc=float4(0);\n\t// Legacy",marker+"\n\t// Legacy");
		if(profile.combined)replace("out.misc=float4(0);out.forwardColor=",marker+"out.forwardColor=");
	}
}

std::string ShaderSource(const Profile& profile,uint32_t imageDepthMask,bool alphaTest193,
	SMFSamplerPolicy211 sampling211=SMFSamplerPolicy211::Generic,unsigned splatMode=0)
{
	std::ostringstream source;
	// Bit zero is the vertex height image; subsequent bits belong to the
	// fragment Color2D samplers. Cube and comparison samplers keep their types.
	uint32_t allowedDepthMask=profile.composite?0u:1u;
	for(size_t slot=0;slot<profile.fragment.size();++slot)
		if(profile.fragment[slot].kind==ImageKind::Color2D)allowedDepthMask|=uint32_t(1)<<(slot+1);
	Require((imageDepthMask&~allowedDepthMask)==0,"Original terrain image types exceed its sampler ABI");
	source<<"#define NATIVE_SMF_HEIGHT_DEPTH "<<(imageDepthMask&1u)<<'\n';
	source<<"#define NATIVE_SMF_ALPHA_TEST193 "<<unsigned(alphaTest193)<<'\n';
	if(profile.border)source<<"#define NATIVE_SMF_BORDER 1\n";
	if(profile.composite)source<<"#define NATIVE_SMF_COMPOSITE 1\n";
	for(const auto& [name,value]:profile.defines)source<<"#define "<<name<<' '<<value<<'\n';
	for(size_t slot=0;slot<profile.fragment.size();++slot){const auto& name=profile.fragment[slot].name;
		const bool depth=(imageDepthMask&(uint32_t(1)<<(slot+1)))!=0;
		source<<"#define SLOT_"<<name<<' '<<slot<<"\n#define TEX_"<<name<<' '<<slot*2<<'\n';
		source<<"#define TYPE_"<<name<<(depth?" depth2d<float>\n":" texture2d<float>\n")
			<<"#define IMAGE_"<<name<<' '<<slot*2+unsigned(depth)<<'\n';}
	source<<smforiginal::SHADERS;
	auto shaderSource=source.str();
	ConfigureTerrainSplatExperiment(shaderSource,profile,splatMode);
	if(sampling211==SMFSamplerPolicy211::Generic)return shaderSource;
	std::string helpers;
	for(const auto& abi:profile.fragment) {
		const bool color=abi.kind==ImageKind::Color2D;
		const bool normals=color&&abi.name=="normalsTex";
		const bool direct=color&&(sampling211==SMFSamplerPolicy211::Canonical||
			(sampling211==SMFSamplerPolicy211::CanonicalExceptShadowColor&&abi.name!="shadowColorTex"));
		const char* helper=normals?"SMFSampleNormals211":
			(direct?"SMFSampleIdentity211":"SMFSample2D");
		helpers+="#define NATIVE_SMF_SAMPLE211_"+abi.name+" "+helper+"\n";
	}
	auto specialized=NativeSMFSpecializeFragment211(std::move(shaderSource),helpers,sampling211);
	Require(bool(specialized),"Original terrain sampler specialization source contract changed");
	return std::move(*specialized);
}
MTLBlendOperation Equation(ScreenBlendEquation value)
{
	switch(value){case ScreenBlendEquation::Add:return MTLBlendOperationAdd;case ScreenBlendEquation::Subtract:return MTLBlendOperationSubtract;
		case ScreenBlendEquation::ReverseSubtract:return MTLBlendOperationReverseSubtract;case ScreenBlendEquation::Minimum:return MTLBlendOperationMin;
		case ScreenBlendEquation::Maximum:return MTLBlendOperationMax;}
	throw std::runtime_error("Original terrain blend equation is unsupported");
}
// Returns the actual target family, never a requested forward substitution.
bool RequireTarget(const CUSSourceTarget& target)
{
	Require(target.samples>=1&&target.samples<=32&&(target.samples&(target.samples-1))==0,"Original terrain requires a valid actual target sample count");
	const bool deferred=target.colors[1]!=MTLPixelFormatInvalid;
	if(deferred) {
		Require(target.samples==1,"Original deferred terrain remains its actual single-sample MRT target");
		Require(std::all_of(target.colors.begin(),target.colors.begin()+5,[](auto format){return format==MTLPixelFormatRGBA8Unorm;})&&
			(target.combinedColor==MTLPixelFormatInvalid||target.combinedColor==MTLPixelFormatRGBA8Unorm)&&
			target.depth==MTLPixelFormatDepth32Float&&target.stencil==MTLPixelFormatInvalid,
			"Original deferred terrain requires the actual five RGBA8 Map attachments and D32 depth without stencil");
		return true;
	}
	Require(target.combinedColor==MTLPixelFormatInvalid&&target.colors[0]!=MTLPixelFormatInvalid&&
		std::all_of(target.colors.begin()+1,target.colors.end(),[](auto format){return format==MTLPixelFormatInvalid;}),
		"Original forward terrain requires the actual single-color target");
	Require(target.depth==MTLPixelFormatDepth32Float||target.depth==MTLPixelFormatDepth32Float_Stencil8,
		"Original terrain target depth has no supported paired consumer");
	Require(target.stencil==MTLPixelFormatInvalid||target.stencil==MTLPixelFormatStencil8||target.stencil==MTLPixelFormatDepth32Float_Stencil8,
		"Original terrain target stencil has no supported paired consumer");
	return false;
}
auto TerrainPipelineKey(MTLMathMode mathMode,const CUSSourceTarget& target,unsigned sampleShading,
	const ScreenDrawState& surface,uint32_t imageDepthMask,bool validation,const std::array<bool,4>& combinedMask,
	SMFSamplerPolicy211 sampling211=SMFSamplerPolicy211::Generic,unsigned splatMode=0)
{
	const auto& blend=surface.blend;
	return std::tuple{mathMode,target.colors,target.combinedColor,target.depth,target.stencil,sampleShading,
		validation,imageDepthMask,blend.enabled,blend.sourceColor,blend.destinationColor,blend.sourceAlpha,
		blend.destinationAlpha,blend.colorEquation,blend.alphaEquation,surface.colorWrite,surface.alphaToCoverage,
		surface.alphaTest.enabled,combinedMask,sampling211,splatMode};
}
using TerrainPipelineKeyType=decltype(TerrainPipelineKey(MTLMathModeSafe,std::declval<const CUSSourceTarget&>(),0,
	std::declval<const ScreenDrawState&>(),0,false,std::declval<const std::array<bool,4>&>()));
// Same successful original key/owner/lease, lexical only, never cross Prepare.
struct TerrainPSOLexical89 {
 std::optional<TerrainPipelineKeyType> key;
 const void* program=nullptr;const RuntimeLease* lease=nullptr;const Runtime* context=nullptr;uint64_t submit=0;
 __strong id<MTLLibrary> library=nil;__strong id<MTLRenderPipelineState> state=nil;
 const void* observedLibrary=nullptr;unsigned samples=0;bool matched=false,reused=false;
 bool Match(const void* p,RuntimeLease& l,const TerrainPipelineKeyType& k,id<MTLLibrary> lib,unsigned count)const noexcept{
  return key&&*key==k&&program==p&&lease==&l&&context==l.ContextIdentity()&&submit==l.SourceSubmission()&&observedLibrary==(__bridge void*)lib&&samples==count;
 }
 void Save(const void* p,RuntimeLease& l,const TerrainPipelineKeyType& k,id<MTLLibrary> lib,id<MTLRenderPipelineState> v,unsigned count,bool enable){
  key=k;program=p;lease=&l;context=l.ContextIdentity();submit=l.SourceSubmission();observedLibrary=(__bridge void*)lib;samples=count;
  if(enable){library=lib;state=v;}
 }
};

class OriginalProgram final:public NativeTerrainProgramConsumer {
private:
	// Created only by the real compiler after its initial library and target PSO
	// succeed. Once this consumer escapes the factory, this owner never changes.
	// Source-side readiness must not inspect render-owned specialization maps.
	struct LinkCertificate {
		const uint64_t libraryGeneration;
		explicit LinkCertificate(uint64_t value):libraryGeneration(value){}
	};
	std::unique_ptr<const LinkCertificate> linkCertificate;
	friend class ::rendering::metal4::TerrainSourceGPU;
	void SealInitialLink() {
		Require(!linkCertificate,"Original terrain link certificate was already sealed");
		Require(library&&generation&&!pipelines.empty(),"Original terrain link certificate requires actual library and initial pipeline success");
		linkCertificate=std::make_unique<const LinkCertificate>(generation);
	}
public:
	const NativeTerrainProgramIdentity identity;
	const Profile profile;
	static int ColorSlot211(const Profile& p,std::string_view name) {
		for(size_t slot=0;slot<p.fragment.size();++slot)
			if(p.fragment[slot].kind==ImageKind::Color2D&&p.fragment[slot].name==name)return int(slot);
		return -1;
	}
	const int normalSlot211;
	const int shadowColorSlot211;
	const bool samplerSourceSupported211=NativeSMFSamplerSourceSupported211(smforiginal::SHADERS);
	const bool normalSplat=profile.Has("SMF_DETAIL_NORMAL_TEXTURE_SPLATTING");
	// Exact192 forward profiles, reconstructed from the selected original map,
	// shader flag producer and cached MVK stages. Do not generalize a cached
	// math policy to another feature combination or an unobserved family.
	static MTLMathMode MathMode195(const Profile& p) {
		if(InterventionFastMathEnabled())return MTLMathModeFast;
        static const bool deferredRelaxed=EnabledTerrainSplatExperiment("BAR_NATIVE_SMF_DEFERRED_RELAXED_REVISIT");
        if(deferredRelaxed&&p.deferred&&!p.border&&!p.composite){
            static const bool reported=[]{LOG("[PrecisionRevisit] Terrain deferred Relaxed");return true;}();
            (void)reported;
            return MTLMathModeRelaxed;
        }
        if(p.border||p.deferred||p.composite||p.combined)return MTLMathModeSafe;
		Definitions expected={{"SMF_TEXSQUARE_SIZE","1024.000000"},{"SMF_INTENSITY_MULT","0.823486"},
			{"SMF_ADV_SHADING",""},{"SMF_SPECULAR_LIGHTING",""},{"SMF_DETAIL_TEXTURE_SPLATTING",""},
			{"SMF_DETAIL_NORMAL_TEXTURE_SPLATTING",""},{"SMF_DETAIL_NORMAL_DIFFUSE_ALPHA",""},
			{"SMF_WATER_ABSORPTION",""},{"SMF_BLEND_NORMALS",""},{"HAVE_SHADOWS",""}};
		if(p.Has("HAVE_INFOTEX"))expected.emplace("HAVE_INFOTEX","");
		return p.defines==expected?MTLMathModeRelaxed:MTLMathModeSafe;
	}
	const MTLMathMode mathMode195;
	const uint64_t generation;
	const std::shared_ptr<const int> factory;
	__strong id<MTLLibrary> library=nil;
	mutable std::map<std::tuple<uint32_t,bool,MTLMathMode,SMFSamplerPolicy211,unsigned>,id<MTLLibrary>> imageLibraries;
	mutable std::map<TerrainPipelineKeyType,id<MTLRenderPipelineState>> pipelines;
	OriginalProgram(NativeTerrainProgramIdentity id,Profile p,uint64_t g,std::shared_ptr<const int> f):
		identity(std::move(id)),profile(std::move(p)),normalSlot211(ColorSlot211(profile,"normalsTex")),
		shadowColorSlot211(TerrainCanonicalSurfacesRequested()&&!profile.MRT()&&!profile.border&&!profile.composite
			?ColorSlot211(profile,"shadowColorTex"):-1),mathMode195(MathMode195(profile)),generation(g),factory(std::move(f)){}
	uint64_t ContextGeneration()const noexcept override{return identity.contextGeneration;}
	uint64_t LibraryGeneration()const noexcept override{return linkCertificate?linkCertificate->libraryGeneration:0;}
	bool HasImmutableDefinition()const noexcept override{return LibraryGeneration()!=0;}
	bool Matches(const NativeTerrainProgramIdentity& requested)const noexcept override{return identity==requested;}
	bool Supports(const NativeTerrainProgramIdentity& requested)const noexcept override {
		return Matches(requested)&&LibraryGeneration()!=0;
	}
 using ImageLibraryKey=std::tuple<uint32_t,bool,MTLMathMode,SMFSamplerPolicy211,unsigned>;
 struct PrewarmResult {__strong id<MTLLibrary> library=nil;std::atomic<bool> ready{false};};
 struct PrewarmEntry {__strong NSString* source=nil;__strong MTLCompileOptions* options=nil;std::shared_ptr<PrewarmResult> result;};
 mutable std::map<ImageLibraryKey,PrewarmEntry> prewarm;
 using SiblingSources=std::vector<std::pair<MTLMathMode,PrewarmEntry>>;
 static void QueueInfoSibling(RuntimeLease& lease,const OriginalProgram& original,unsigned samples,SiblingSources& cache)noexcept{
  const auto& p=original.profile;
  if(samples!=1||p.border||p.composite||p.combined||p.Has("HAVE_INFOTEX")||
     !p.Has("SMF_ADV_SHADING")||!p.Has("HAVE_SHADOWS")||!original.samplerSourceSupported211||
     [lease.Device() maximumConcurrentCompilationTaskCount]<5)return;
  try{
   Profile sibling=p;
   sibling.defines.emplace("HAVE_INFOTEX","");
   sibling.fragment.clear();sibling.defaults.clear();AddOriginalSurfaceABI(sibling,true);
   const auto math=MathMode195(sibling);
   const auto specialized=original.shadowColorSlot211>=0?SMFSamplerPolicy211::CanonicalExceptShadowColor:SMFSamplerPolicy211::Canonical;
   for(auto policy:{SMFSamplerPolicy211::Generic,specialized}){
    if(cache.size()>=4)return;
    auto source=VariantSourceFor(sibling,0,true,policy,0);
    if(std::any_of(cache.begin(),cache.end(),[&](const auto& e){return e.first==math&&[e.second.source isEqualToString:source];}))continue;
    auto options=VariantOptionsFor(math);
    auto cell=std::make_shared<PrewarmResult>();
    cache.emplace_back(math,PrewarmEntry{source,options,cell});
    [lease.Device() newLibraryWithSource:source options:options completionHandler:^(id<MTLLibrary> value,NSError*){
     cell->library=value;cell->ready.store(true,std::memory_order_release);
    }];
   }
  }catch(...){/* Only an optimization: original link and draw remain the fallback. */}
 }
 void AcceptSiblingSources(SiblingSources& cache)const{
  if(!profile.Has("HAVE_INFOTEX")||!profile.Has("HAVE_SHADOWS")||
    !profile.Has("SMF_ADV_SHADING")||profile.combined||profile.border||profile.composite)return;
  const auto specialized=shadowColorSlot211>=0?SMFSamplerPolicy211::CanonicalExceptShadowColor:SMFSamplerPolicy211::Canonical;
  for(auto policy:{SMFSamplerPolicy211::Generic,specialized}){
   auto source=VariantSource(0,true,policy,0);
   const auto it=std::find_if(cache.begin(),cache.end(),[&](const auto& e){return e.first==mathMode195&&[e.second.source isEqualToString:source];});
   if(it==cache.end())continue;
   const ImageLibraryKey key{0,true,mathMode195,policy,0};
   prewarm.insert_or_assign(key,it->second);
  }
 }
 static NSString* VariantSourceFor(const Profile& p,uint32_t mask,bool alpha,SMFSamplerPolicy211 sampling,unsigned splat){
  auto source=ShaderSource(p,mask,alpha,sampling,splat);
  return String(source);
 }
 NSString* VariantSource(uint32_t mask,bool alpha,SMFSamplerPolicy211 sampling,unsigned splat)const{return VariantSourceFor(profile,mask,alpha,sampling,splat);}
 static MTLCompileOptions* VariantOptionsFor(MTLMathMode math) {
  auto options=[MTLCompileOptions new];options.mathMode=math;
  options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ConfigureInterventionColorMath(options);return options;
 }
 MTLCompileOptions* VariantOptions()const{return VariantOptionsFor(mathMode195);}
 void QueueVariants(RuntimeLease& lease,unsigned samples,unsigned& requests)const noexcept {
  if(samples!=1||profile.border||profile.composite||profile.combined||
     !profile.Has("SMF_ADV_SHADING")||!profile.Has("HAVE_SHADOWS")||!samplerSourceSupported211||[lease.Device() maximumConcurrentCompilationTaskCount]<5)return;
  try{
   const auto specialized=shadowColorSlot211>=0?SMFSamplerPolicy211::CanonicalExceptShadowColor:SMFSamplerPolicy211::Canonical;
   for(auto policy:{SMFSamplerPolicy211::Generic,specialized}){
    if(requests>=8)return;
    const ImageLibraryKey key{0,true,mathMode195,policy,0};
    if(imageLibraries.contains(key)||prewarm.contains(key))continue;
    auto source=VariantSource(0,true,policy,0);auto opts=VariantOptions();auto cell=std::make_shared<PrewarmResult>();
    prewarm.emplace(key,PrewarmEntry{source,opts,cell});++requests;
    [lease.Device() newLibraryWithSource:source options:opts completionHandler:^(id<MTLLibrary> value,NSError*){
     cell->library=value;cell->ready.store(true,std::memory_order_release);
    }];
   }
  }catch(...){/* Optional hint only. The original draw owns compilation and fallback. */}
 }
	id<MTLLibrary> LibraryForImages(RuntimeLease& lease,uint32_t imageDepthMask,bool alphaTest193,double& milliseconds,
		SMFSamplerPolicy211 sampling211=SMFSamplerPolicy211::Generic,unsigned splatMode=0)const {
		// A disabled legacy alpha test has no discard in the original GL state.
		// Keep the enabled source intact and key both library and PSO by the
		// actual captured draw state, including non-default image types.
		if(imageDepthMask==0&&!alphaTest193&&sampling211==SMFSamplerPolicy211::Generic&&!splatMode)return library;
		const auto key=std::make_tuple(imageDepthMask,alphaTest193,mathMode195,sampling211,splatMode);
		if(auto found=imageLibraries.find(key);found!=imageLibraries.end())return found->second;
  const auto start=Clock::now();NSError* error=nil;
  auto source=VariantSource(imageDepthMask,alphaTest193,sampling211,splatMode);auto options=VariantOptions();
  id<MTLLibrary> selected=nil;
  if(auto ready=prewarm.find(key);ready!=prewarm.end()){
   const auto cell=ready->second.result;
   if(cell->ready.load(std::memory_order_acquire)&&cell->library&&cell->library.device==lease.Device()){
    selected=cell->library;
    lease.RegisterShaderSource(selected,ready->second.source,ready->second.options);
   }
   prewarm.erase(ready);
  }
  if(!selected)selected=lease.NewLibraryWithSource(source,options,&error);
		Require(selected!=nil,"Cannot compile original SMF terrain image-type library: "+Error(error));
		imageLibraries.emplace(key,selected);milliseconds+=Milliseconds(start);return selected;
	}
	id<MTLRenderPipelineState> Pipeline(RuntimeLease& lease,const CUSSourceTarget& target,
		const ScreenDrawState& surface,uint32_t imageDepthMask,bool validation,double& milliseconds,
		const std::array<bool,4>& combinedMask={true,true,true,true},
		SMFSamplerPolicy211 sampling211=SMFSamplerPolicy211::Generic,bool boundedSplatInputs=false,TerrainPSOLexical89* lexical89=nullptr)const {
		Require(RequireTarget(target)==profile.MRT()&&(!profile.combined||target.combinedColor==MTLPixelFormatRGBA8Unorm),"Original terrain program output family differs from the actual render target");
		Require([lease.Device() supportsTextureSampleCount:target.samples],"Original terrain target count is unsupported by its actual device");
		Require(library!=nil&&library.device==lease.Device(),"Original terrain PSO requested before its genuine same-device library");
		auto selectedLibrary=LibraryForImages(lease,imageDepthMask,surface.alphaTest.enabled,milliseconds);
		const auto& blend=surface.blend;
		unsigned splatMode=0;
		if(normalSplat&&target.samples==1){
			if(boundedSplatInputs)splatMode|=TerrainSplatSkipZero;
			if(profile.MRT()&&TerrainSplatMaskRequested())splatMode|=TerrainSplatWriteMask;
		}
		const auto key=TerrainPipelineKey(mathMode195,target,lease.SampleShadingKey(target.samples),surface,imageDepthMask,validation,combinedMask,sampling211,splatMode);
		if(lexical89){
   lexical89->matched=lexical89->Match(this,lease,key,selectedLibrary,target.samples);lexical89->reused=false;
   if(commonprep89::PSOReuse()&&lexical89->matched&&lexical89->library&&lexical89->library==selectedLibrary&&lexical89->state&&lexical89->state.device==lease.Device()){
    lease.ValidatePreparationMutation();
    lexical89->reused=true;return lexical89->state;
   }
  }
  if(auto found=pipelines.find(key);found!=pipelines.end()){lease.Retain(selectedLibrary);lease.Retain(found->second);
   if(lexical89)lexical89->Save(this,lease,key,selectedLibrary,found->second,target.samples,commonprep89::PSOReuse());return found->second;}
		// On cache hits, no specialized-library lookup or additional lease retain.
		// Each prepared Draw owns this OriginalProgram; its imageLibraries map
		// strongly owns the fragment library through completion/quarantine.
		auto fragmentLibrary=sampling211==SMFSamplerPolicy211::Generic&&!splatMode?selectedLibrary:
			LibraryForImages(lease,imageDepthMask,surface.alphaTest.enabled,milliseconds,sampling211,splatMode);
		const auto start=Clock::now();NSError* error=nil;
		auto descriptor=[MTL4RenderPipelineDescriptor new];
		auto vertex=[MTL4LibraryFunctionDescriptor new],fragment=[MTL4LibraryFunctionDescriptor new];
		vertex.library=selectedLibrary;fragment.library=fragmentLibrary;vertex.name=@"NativeSMFTerrainVertex";fragment.name=@"NativeSMFTerrainFragment";
		descriptor.vertexFunctionDescriptor=vertex;descriptor.fragmentFunctionDescriptor=fragment;
		descriptor.rasterSampleCount=target.samples;descriptor.alphaToCoverageState=surface.alphaToCoverage?MTL4AlphaToCoverageStateEnabled:MTL4AlphaToCoverageStateDisabled;descriptor.inputPrimitiveTopology=MTLPrimitiveTopologyClassTriangle;
		unsigned mask=0;for(unsigned c=0;c<4;++c)if(surface.colorWrite[c])mask|=MTLColorWriteMaskRed>>c;
		for(unsigned i=0;i<(profile.MRT()?5u:1u);++i) {
			auto attachment=descriptor.colorAttachments[i];attachment.pixelFormat=target.colors[i];
			attachment.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
			attachment.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);attachment.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
			attachment.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);attachment.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
			attachment.rgbBlendOperation=Equation(blend.colorEquation);attachment.alphaBlendOperation=Equation(blend.alphaEquation);
			attachment.writeMask=MTLColorWriteMask(mask);
		}
		if(target.combinedColor!=MTLPixelFormatInvalid){
			auto a=descriptor.colorAttachments[5];a.pixelFormat=target.combinedColor;
			a.blendingState=blend.enabled?MTL4BlendStateEnabled:MTL4BlendStateDisabled;
			a.sourceRGBBlendFactor=effectstate::Factor(blend.sourceColor);a.destinationRGBBlendFactor=effectstate::Factor(blend.destinationColor);
			a.sourceAlphaBlendFactor=effectstate::Factor(blend.sourceAlpha);a.destinationAlphaBlendFactor=effectstate::Factor(blend.destinationAlpha);
			a.rgbBlendOperation=Equation(blend.colorEquation);a.alphaBlendOperation=Equation(blend.alphaEquation);unsigned combinedBits=0;for(unsigned c=0;c<4;++c)if(combinedMask[c])combinedBits|=MTLColorWriteMaskRed>>c;
			a.writeMask=profile.combined?MTLColorWriteMask(combinedBits):MTLColorWriteMaskNone;
		}
		auto options=[MTL4PipelineOptions new];options.shaderValidation=ShaderValidationMode(validation);descriptor.options=options;
		auto pipeline=lease.NewRenderPipeline(descriptor,&error);
		Require(pipeline!=nil,"Cannot compile original SMF terrain pipeline: "+Error(error));
		pipelines.emplace(key,pipeline);lease.Retain(pipeline);lease.Retain(selectedLibrary);milliseconds+=Milliseconds(start);if(lexical89)lexical89->Save(this,lease,key,selectedLibrary,pipeline,target.samples,commonprep89::PSOReuse());return pipeline;
	}
};
struct alignas(16) ImageUniform {simd_uint4 flags,swizzle;simd_float4 parameters;};
struct alignas(16) Uniform {
	simd_float4x4 modelView,projection,modelViewInverse,shadowMat;
	simd_float4 texGen0,texGen1,cameraPos,lightDir,groundAmbient,groundDiffuse,groundSpecular;
	simd_float4 waterMin,waterBase,waterAbsorb,mapHeights,splatScales,splatMults,fogColor,fogParameters;
	simd_float4 clipEye[3],inheritedClip;
	simd_uint4 flags;
	simd_int4 texSquare;
	simd_float4 alpha;
	ImageUniform heightImage,images[16];
};
static_assert(sizeof(ImageUniform)==48&&alignof(Uniform)==16);
static_assert(offsetof(Uniform,heightImage)==608&&offsetof(Uniform,images)==656&&sizeof(Uniform)==1424);
// Uniform and sampler checks run for every terrain draw. Build the named
// diagnostic only when the original check fails.
void RequireNamedTerrainInput(bool condition,const char* message,const char* name)
{
	if(!condition)Require(false,std::string(message)+name);
}
const NativeTerrainUniformValue& Value(const NativeTerrainUniformSnapshot& uniforms,NativeTerrainUniformSlot slot,unsigned rows,unsigned columns=1)
{
	const char* name=NativeTerrainUniformNames[size_t(slot)];
	const auto* found=uniforms.Find(slot);
	RequireNamedTerrainInput(found!=nullptr,"Actual original terrain uniform is unobserved: ",name);
	const auto& value=*found;
	RequireNamedTerrainInput(value.rows==rows&&value.columns==columns&&value.count==1,
		"Actual original terrain uniform shape differs: ",name);
	return value;
}
simd_float4 Float(const NativeTerrainUniformSnapshot& uniforms,NativeTerrainUniformSlot slot,unsigned components)
{
 if(const auto* packed=uniforms.PackedFloat(slot,components)){
  simd_float4 result;for(unsigned i=0;i<4;++i)result[i]=(*packed)[i];return result;
 }
	const char* name=NativeTerrainUniformNames[size_t(slot)];
	const auto& value=Value(uniforms,slot,components);
	const auto* bytes=std::get_if<std::vector<float>>(&value.values);
	RequireNamedTerrainInput(bytes&&bytes->size()==components&&!value.transpose,"Actual original terrain float uniform type differs: ",name);
	simd_float4 result{};
	for(unsigned i=0;i<components;++i){Require(std::isfinite((*bytes)[i]),"Original terrain float uniform is nonfinite");result[i]=(*bytes)[i];}
	return result;
}
simd_int4 Int(const NativeTerrainUniformSnapshot& uniforms,NativeTerrainUniformSlot slot,unsigned components)
{
 if(const auto* packed=uniforms.PackedInt(slot,components)){
  simd_int4 result;for(unsigned i=0;i<4;++i)result[i]=(*packed)[i];return result;
 }
	const char* name=NativeTerrainUniformNames[size_t(slot)];
	const auto& value=Value(uniforms,slot,components);
	const auto* bytes=std::get_if<std::vector<int32_t>>(&value.values);
	RequireNamedTerrainInput(bytes&&bytes->size()==components&&!value.transpose,"Actual original terrain integer uniform type differs: ",name);
	simd_int4 result{};for(unsigned i=0;i<components;++i)result[i]=(*bytes)[i];return result;
}
simd_float4x4 Matrix(const float* source,bool transpose=false)
{
	simd_float4x4 result;
	for(unsigned c=0;c<4;++c)for(unsigned r=0;r<4;++r){const float value=source[transpose?r*4+c:c*4+r];
		Require(std::isfinite(value),"Original terrain matrix contains a nonfinite value");result.columns[c][r]=value;}
	return result;
}
simd_float4x4 Matrix(const NativeTerrainUniformSnapshot& uniforms,NativeTerrainUniformSlot slot)
{
 if(const auto* packed=uniforms.PackedMatrix(slot)){
  simd_float4x4 result;for(unsigned c=0;c<4;++c)for(unsigned r=0;r<4;++r)result.columns[c][r]=(*packed)[c*4+r];return result;
 }
	const auto& value=Value(uniforms,slot,4,4);const auto* bytes=std::get_if<std::vector<float>>(&value.values);
	Require(bytes&&bytes->size()==16,"Original terrain matrix uniform type differs");return Matrix(bytes->data(),value.transpose);
}
simd_float4 Vec(const std::array<float,4>& source)
{
	simd_float4 result;for(unsigned i=0;i<4;++i){Require(std::isfinite(source[i]),"Original terrain fixed-function state is nonfinite");result[i]=source[i];}return result;
}
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
// Ordinary terrain camera matrix byte transport only, no arithmetic.
static bool TryPackTerrainCameraNEON93(const float* source,simd_float4x4& out) noexcept
{
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
 const auto a=vld1q_f32(source),b=vld1q_f32(source+4),c=vld1q_f32(source+8),d=vld1q_f32(source+12);
 const auto mask=vdupq_n_u32(0x7f800000u);
 auto exceptional=[&](float32x4_t q){return vceqq_u32(vandq_u32(vreinterpretq_u32_f32(q),mask),mask);};
 if(vmaxvq_u32(vorrq_u32(vorrq_u32(exceptional(a),exceptional(b)),vorrq_u32(exceptional(c),exceptional(d)))))return false;
 static_assert(sizeof(simd_float4x4)==64);
 // Store bit-exact original column-major float bits without arithmetic.
 std::memcpy(&out,source,64);
 return true;
#else
 (void)source;(void)out;return false;
#endif
}
static bool TerrainCameraNEONEnabled93()
{
 static const bool enabled=[] {const auto* v=std::getenv("BAR_LOCAL_TERRAIN_CAMERA_NEON93");return v&&v[0]=='1'&&v[1]=='\0';}();
 return enabled;
}
#endif
Uniform DrawUniform(const NativeTerrainSquareDraw& draw,const Profile& profile,const CUSSourceTarget& target,
 NativeTerrainMatrixMemo<simd_float4x4>& inverseMemo)
{
	Require(draw.program.uniforms&&draw.program.uniforms->contextGeneration==draw.program.Identity().contextGeneration&&
		draw.program.uniforms->originalProgramGeneration==draw.program.Identity().originalProgramGeneration,
		"Original terrain draw uniform lifetime differs from its compiled program");
	const auto& source=*draw.program.uniforms;Uniform result{};
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
 if(TerrainCameraNEONEnabled93()){
  if(!TryPackTerrainCameraNEON93(draw.modelView.data(),result.modelView))result.modelView=Matrix(draw.modelView.data());
  if(!TryPackTerrainCameraNEON93(draw.projection.data(),result.projection))result.projection=Matrix(draw.projection.data());
 }else
#endif
 {
	result.modelView=Matrix(draw.modelView.data());result.projection=Matrix(draw.projection.data());
 }
	result.flags.x=(target.camera.clipDepth==ClipDepthConvention::MinusOneToOne?1u:0u)|(target.invertClipY?2u:0u);
	result.flags.z=draw.surface.alphaTest.enabled;result.flags.w=uint32_t(draw.surface.alphaTest.compare);
	Require(result.flags.w<=uint32_t(ScreenAlphaCompare::Always)&&std::isfinite(draw.surface.alphaTest.reference),"Original terrain alpha-test state is invalid");
	result.alpha.x=std::clamp(draw.surface.alphaTest.reference,0.0f,1.0f);
	if(profile.composite)return result;
	result.texSquare=Int(source,NativeTerrainUniformSlot::texSquare,2);
	if(profile.border) {
		result.texGen0=Float(source,NativeTerrainUniformSlot::mapSize,4);result.mapHeights.x=Float(source,NativeTerrainUniformSlot::borderMinHeight,1).x;
		Require(result.texGen0.x>0&&result.texGen0.y>0&&result.texGen0.z>0&&result.texGen0.w>0,
			"Original border mapSize cannot address its actual height map");
		// SMFBorderVertProg does not write gl_ClipVertex. Do not invent its value
		// when an actual legacy user plane would consume that undefined output.
		Require(std::none_of(draw.clipEnabled.begin(),draw.clipEnabled.end(),[](bool enabled){return enabled;})&&!draw.world.inheritedClipPlane,
			"Original SMF border with active user clipping requires its actual defined clip-vertex source");
	}else{
		result.texGen0=Float(source,NativeTerrainUniformSlot::specularTexGen,2);
		Require(result.texGen0.x>0&&result.texGen0.y>0,"Original terrain specularTexGen cannot address its actual map");
	}
	if(profile.Has("SMF_ADV_SHADING")) {
		const auto normal=Float(source,NativeTerrainUniformSlot::normalTexGen,2);result.texGen0.z=normal.x;result.texGen0.w=normal.y;
		if(!profile.Has("SMF_SPECULAR_LIGHTING")) {
			result.groundSpecular=Float(source,NativeTerrainUniformSlot::groundSpecularColor,3);
			if(!profile.deferred)result.groundSpecular.w=Float(source,NativeTerrainUniformSlot::groundSpecularExponent,1).x;
		}
		if((!profile.deferred&&profile.Has("SMF_SKY_REFLECTIONS"))||profile.Has("SMF_PARALLAX_MAPPING"))result.cameraPos=Float(source,NativeTerrainUniformSlot::cameraPos,3);
		if(!profile.deferred) {
			result.lightDir=Float(source,NativeTerrainUniformSlot::lightDir,4);result.groundAmbient=Float(source,NativeTerrainUniformSlot::groundAmbientColor,3);result.groundDiffuse=Float(source,NativeTerrainUniformSlot::groundDiffuseColor,3);
			result.modelViewInverse=inverseMemo.Get(std::span<const float,16>(draw.modelView.data(),16),[&]{
				const auto determinant=simd_determinant(result.modelView);
				Require(std::isfinite(determinant)&&determinant!=0,"Original terrain model-view inverse is undefined");
				const auto inverse=simd_inverse(result.modelView);
				for(auto column:inverse.columns)for(unsigned row=0;row<4;++row)Require(std::isfinite(column[row]),"Original terrain model-view inverse is nonfinite");
				return inverse;
			});
		}
	}
	if(!profile.deferred&&profile.Has("HAVE_INFOTEX")){result.texGen1=Float(source,NativeTerrainUniformSlot::infoTexGen,2);result.texGen1.z=Float(source,NativeTerrainUniformSlot::infoTexIntensityMul,1).x;}
	if(!profile.deferred&&profile.Has("HAVE_SHADOWS")){result.shadowMat=Matrix(source,NativeTerrainUniformSlot::shadowMat);result.mapHeights.z=Float(source,NativeTerrainUniformSlot::groundShadowDensity,1).x;}
	if(!profile.deferred&&profile.Has("SMF_WATER_ABSORPTION")){const auto heights=Float(source,NativeTerrainUniformSlot::mapHeights,2);result.mapHeights.x=heights.x;result.mapHeights.y=heights.y;
		result.waterMin=Float(source,NativeTerrainUniformSlot::waterMinColor,3);result.waterBase=Float(source,NativeTerrainUniformSlot::waterBaseColor,3);result.waterAbsorb=Float(source,NativeTerrainUniformSlot::waterAbsorbColor,3);}
	if(profile.Has("SMF_DETAIL_NORMAL_TEXTURE_SPLATTING")||profile.Has("SMF_DETAIL_TEXTURE_SPLATTING")){
		result.splatScales=Float(source,NativeTerrainUniformSlot::splatTexScales,4);result.splatMults=Float(source,NativeTerrainUniformSlot::splatTexMults,4);}
	if(!profile.deferred){result.fogColor=Vec(draw.fogColor);result.fogParameters=Vec(draw.fogParameters);}
	for(unsigned i=0;i<3;++i)if(draw.clipEnabled[i]){result.flags.y|=1u<<i;result.clipEye[i]=Vec(draw.clipEyeEquations[i]);}
	if(draw.world.inheritedClipPlane){result.flags.y|=8u;result.inheritedClip=Vec(*draw.world.inheritedClipPlane);}
	return result;
}
// C11 Ground only. The source frame already owns every published immutable
// draw and its slot values; the projection never owns a second source/texture.
struct TerrainCPUProjection89 {
 using Slot=NativeTerrainUniformSlot;
 static constexpr size_t Slots=size_t(Slot::Count);
 static_assert(Slots<=64);
 const NativeTerrainSquareDraw* first=nullptr;
 uint64_t mask=0,unitsSeen=0;
 std::array<const NativeTerrainUniformValue*,Slots> values{};
 std::array<int32_t,Slots> units{};
 Uniform base{};
 static constexpr uint64_t Bit(Slot slot){return uint64_t(1)<<size_t(slot);}
 static uint64_t Mask(const Profile& p){
  uint64_t m=Bit(Slot::specularTexGen)|Bit(Slot::heightMapTex);
  auto add=[&](Slot slot){m|=Bit(slot);};
  for(const auto& abi:p.fragment)add(abi.slot);
  if(p.Has("SMF_ADV_SHADING")){
   add(Slot::normalTexGen);
   if(!p.Has("SMF_SPECULAR_LIGHTING")){add(Slot::groundSpecularColor);if(!p.deferred)add(Slot::groundSpecularExponent);}
   if((!p.deferred&&p.Has("SMF_SKY_REFLECTIONS"))||p.Has("SMF_PARALLAX_MAPPING"))add(Slot::cameraPos);
   if(!p.deferred){add(Slot::lightDir);add(Slot::groundAmbientColor);add(Slot::groundDiffuseColor);}
  }
  if(!p.deferred&&p.Has("HAVE_INFOTEX")){add(Slot::infoTexGen);add(Slot::infoTexIntensityMul);}
  if(!p.deferred&&p.Has("HAVE_SHADOWS")){add(Slot::shadowMat);add(Slot::groundShadowDensity);}
  if(!p.deferred&&p.Has("SMF_WATER_ABSORPTION")){add(Slot::mapHeights);add(Slot::waterMinColor);add(Slot::waterBaseColor);add(Slot::waterAbsorbColor);}
  if(p.Has("SMF_DETAIL_NORMAL_TEXTURE_SPLATTING")||p.Has("SMF_DETAIL_TEXTURE_SPLATTING")){add(Slot::splatTexScales);add(Slot::splatTexMults);}
  return m&~Bit(Slot::texSquare);
 }
 template<size_t N> static bool Exact(const std::array<float,N>& a,const std::array<float,N>& b)noexcept{
  return std::memcmp(a.data(),b.data(),sizeof(float)*N)==0;
 }
 static bool ExactSource(const NativeTerrainSquareDraw& a,const NativeTerrainSquareDraw& b)noexcept{
  if(!terraintransport89::Owner(a.program.definition,b.program.definition)||
   a.deferred!=b.deferred||!Exact(a.modelView,b.modelView)||!Exact(a.projection,b.projection)||
   a.surface.alphaTest.enabled!=b.surface.alphaTest.enabled||a.surface.alphaTest.compare!=b.surface.alphaTest.compare||
   std::memcmp(&a.surface.alphaTest.reference,&b.surface.alphaTest.reference,sizeof(float))||
   a.clipEnabled!=b.clipEnabled||bool(a.world.inheritedClipPlane)!=bool(b.world.inheritedClipPlane))return false;
  if(!a.deferred&&(!Exact(a.fogColor,b.fogColor)||!Exact(a.fogParameters,b.fogParameters)))return false;
  for(size_t i=0;i<a.clipEnabled.size();++i)if(a.clipEnabled[i]&&!Exact(a.clipEyeEquations[i],b.clipEyeEquations[i]))return false;
  return !a.world.inheritedClipPlane||Exact(*a.world.inheritedClipPlane,*b.world.inheritedClipPlane);
 }
 bool Matches(const NativeTerrainSquareDraw& draw)const{
  if(!first||!draw.program.uniforms||!draw.program.uniforms->HasTexSquareOverride()||!ExactSource(*first,draw))return false;
  const auto& current=*draw.program.uniforms;
  if(current.contextGeneration!=draw.program.Identity().contextGeneration||current.originalProgramGeneration!=draw.program.Identity().originalProgramGeneration||!current.revision)return false;
  for(uint64_t bits=mask;bits;bits&=bits-1){const auto i=std::countr_zero(bits);if(current.Find(Slot(i))!=values[i]||!values[i])return false;}
  return true;
 }
 void Reset() noexcept {first=nullptr;mask=unitsSeen=0;}
 void Establish(const NativeTerrainSquareDraw& draw,const Profile& p,const Uniform& original){
  Reset();const auto m=Mask(p);const auto& current=*draw.program.uniforms;
  for(uint64_t bits=m;bits;bits&=bits-1){const auto i=std::countr_zero(bits);values[i]=current.Find(Slot(i));if(!values[i])return;}
  mask=m;base=original;first=&draw;
 }
 Uniform Project(const NativeTerrainSquareDraw& draw)const{
  Uniform result=base;result.texSquare=Int(*draw.program.uniforms,Slot::texSquare,2);return result;
 }
 static bool UnitsDisjoint(const NativeTerrainUniformSnapshot& source,const Profile& p)noexcept{
  std::array<bool,NativeCUSTextureHistory::Units> seen{};
  const auto add=[&](Slot slot){
   const auto* ints=source.PackedInt(slot,1);
   if(!ints||(*ints)[0]<0||unsigned((*ints)[0])>=seen.size()||seen[unsigned((*ints)[0])])return false;
   seen[unsigned((*ints)[0])]=true;return true;
  };
  if(!add(Slot::heightMapTex))return false;
  for(const auto& abi:p.fragment)if(!add(abi.slot))return false;
  return true;
 }
 int32_t Unit(const NativeTerrainUniformSnapshot& source,Slot slot,bool matched) {
  if(matched&&(unitsSeen&Bit(slot)))return units[size_t(slot)];
  const int32_t unit=Int(source,slot,1).x;
  if(first){units[size_t(slot)]=unit;unitsSeen|=Bit(slot);}return unit;
 }
};
// The existing RuntimeLease::CachedDepthState contains all original guards.
using TerrainDepthLexical89=commonprep89::DepthMemo;
struct TerrainCPUDepth89 {
 const NativeWorldDrawState* prior=nullptr;
 __strong MTLDepthStencilDescriptor* descriptor=nil;
 static bool Match(const NativeWorldDrawState& a,const NativeWorldDrawState& b)noexcept{
  return a.depthTest==b.depthTest&&a.depthWrite==b.depthWrite&&a.depthCompare==b.depthCompare&&a.stencilTest==b.stencilTest&&
   a.frontStencil==b.frontStencil&&a.backStencil==b.backStencil;
 }
 id<MTLDepthStencilState> Resolve(RuntimeLease& lease,const NativeWorldDrawState& state,MTLPixelFormat stencilFormat,bool& hit,TerrainDepthLexical89* lexical89=nullptr){
  hit=prior&&descriptor&&Match(*prior,state);
  if(!hit){
   const bool stencilEnabled=state.stencilTest&&stencilFormat!=MTLPixelFormatInvalid;
   if(stencilEnabled)Require(stencilFormat==MTLPixelFormatStencil8||stencilFormat==MTLPixelFormatDepth32Float_Stencil8,"Original effect stencil needs a real paired attachment");
   auto next=[MTLDepthStencilDescriptor new];next.depthCompareFunction=state.depthTest?effectstate::Compare(state.depthCompare):MTLCompareFunctionAlways;next.depthWriteEnabled=state.depthTest&&state.depthWrite;
   if(stencilEnabled)for(bool front:{true,false}){const auto& source=front?state.frontStencil:state.backStencil;auto face=[MTLStencilDescriptor new];face.stencilCompareFunction=effectstate::Compare(source.compare);face.stencilFailureOperation=effectstate::Operation(source.fail);face.depthFailureOperation=effectstate::Operation(source.depthFail);face.depthStencilPassOperation=effectstate::Operation(source.pass);face.readMask=source.readMask;face.writeMask=source.writeMask;if(front)next.frontFaceStencil=face;else next.backFaceStencil=face;}
   descriptor=next;prior=&state;
  }
  commonprep89::DepthCall hint89(lexical89,hit,stencilFormat);
  auto result=lease.CachedDepthState(descriptor);Require(result!=nil,"Cannot initialize original effect depth/stencil");
  return result;
 }
 void Reset()noexcept{prior=nullptr;descriptor=nil;}
};

// One actual prepared source owns all distinct records, stable logical indices
// and only the B matched compact leaf roster. No pointer into a movable vector.
struct TerrainCPUImages89 {
 static constexpr size_t Limit=17,NoIndex=std::numeric_limits<size_t>::max();
 struct List {
  bool active=false;size_t count=0;
  std::array<size_t,Limit> ids{};
  void Add(size_t i){Require(count<ids.size(),"Original compact terrain image roster exceeded actual ABI");ids[count++]=i;}
 };
 std::deque<CUSSourceImage> storage;
 std::vector<List> rows;
 explicit TerrainCPUImages89(size_t n):rows(n){}
 size_t Add(CUSSourceImage&& image){const size_t index=storage.size();storage.push_back(std::move(image));return index;}
 size_t Add(const CUSSourceImage& image){const size_t index=storage.size();storage.push_back(image);return index;}
 const CUSSourceImage& At(size_t index)const{Require(index<storage.size(),"Original terrain compact image identity is missing");return storage[index];}
};
struct TerrainCPUImageView89 {
 const std::vector<CUSSourceImage>& original;
 const TerrainCPUImages89* arena=nullptr;
 const TerrainCPUImages89::List* row=nullptr;
 bool Compact()const noexcept{return row&&row->active;}
 size_t size()const noexcept{return Compact()?row->count:original.size();}
 const CUSSourceImage& operator[](size_t i)const{if(!Compact())return original[i];Require(i<row->count&&arena,"Original compact terrain image slot is missing");return arena->At(row->ids[i]);}
 const CUSSourceImage& front()const{return (*this)[0];}
};
MTLSamplerAddressMode Wrap(unsigned value)
{
	switch(value){case 0x2901:return MTLSamplerAddressModeRepeat;case 0x8370:return MTLSamplerAddressModeMirrorRepeat;
		case 0x812F:return MTLSamplerAddressModeClampToEdge;case 0x812D:return MTLSamplerAddressModeClampToBorderColor;
		case 0x2900:throw std::runtime_error("Original terrain GL_CLAMP requires its exact half-border sampler; edge/border substitution is forbidden");}
	throw std::runtime_error("Original terrain texture wrapping mode is unsupported");
}
MTLCompareFunction TextureCompare(unsigned value)
{
	Require(value>=0x0200&&value<=0x0207,"Original terrain comparison function is invalid");
	return effectstate::Compare(ScreenAlphaCompare(value-0x0200));
}
bool Mipmapped(const NativeTextureSampling& state){return state.minFilter>=0x2700&&state.minFilter<=0x2703;}
id<MTLSamplerState> NewSampler(RuntimeLease& lease,const NativeTextureSampling& state,bool shadow)
{
	ValidateNativeTerrainSampling(state);
	Require(state.compareMode==(shadow?0x884eu:0u),"Original terrain sampler comparison mode does not match the active original sampler type");
	Require(state.minLod<=state.maxLod&&state.maxLod>=0,"Original terrain negative or inverted LOD range needs an exact unsupported sampler implementation");
	Require(state.anisotropy<=16&&std::floor(state.anisotropy)==state.anisotropy,"Original terrain anisotropy is not representable exactly by the native sampler");
	Require(state.magFilter==0x2600||state.magFilter==0x2601,"Original terrain magnification filter is invalid");
	auto descriptor=[MTLSamplerDescriptor new];
	switch(state.minFilter){
		case 0x2600:descriptor.minFilter=MTLSamplerMinMagFilterNearest;descriptor.mipFilter=MTLSamplerMipFilterNotMipmapped;break;
		case 0x2601:descriptor.minFilter=MTLSamplerMinMagFilterLinear;descriptor.mipFilter=MTLSamplerMipFilterNotMipmapped;break;
		case 0x2700:descriptor.minFilter=MTLSamplerMinMagFilterNearest;descriptor.mipFilter=MTLSamplerMipFilterNearest;break;
		case 0x2701:descriptor.minFilter=MTLSamplerMinMagFilterLinear;descriptor.mipFilter=MTLSamplerMipFilterNearest;break;
		case 0x2702:descriptor.minFilter=MTLSamplerMinMagFilterNearest;descriptor.mipFilter=MTLSamplerMipFilterLinear;break;
		case 0x2703:descriptor.minFilter=MTLSamplerMinMagFilterLinear;descriptor.mipFilter=MTLSamplerMipFilterLinear;break;
		default:throw std::runtime_error("Original terrain minification filter is invalid");
	}
	descriptor.magFilter=state.magFilter==0x2600?MTLSamplerMinMagFilterNearest:MTLSamplerMinMagFilterLinear;
	descriptor.sAddressMode=Wrap(state.wrapS);descriptor.tAddressMode=Wrap(state.wrapT);descriptor.rAddressMode=Wrap(state.wrapR);
	if(state.wrapS==0x812D||state.wrapT==0x812D||state.wrapR==0x812D){
		if(state.borderColor==std::array<float,4>{0,0,0,0})descriptor.borderColor=MTLSamplerBorderColorTransparentBlack;
		else if(state.borderColor==std::array<float,4>{0,0,0,1})descriptor.borderColor=MTLSamplerBorderColorOpaqueBlack;
		else if(state.borderColor==std::array<float,4>{1,1,1,1})descriptor.borderColor=MTLSamplerBorderColorOpaqueWhite;
		else throw std::runtime_error("Original terrain arbitrary border color requires its exact sampler implementation");
	}
	descriptor.normalizedCoordinates=YES;descriptor.lodMinClamp=std::max(0.0f,state.minLod);descriptor.lodMaxClamp=state.maxLod;
	descriptor.maxAnisotropy=NSUInteger(state.anisotropy);descriptor.supportArgumentBuffers=YES;
	if(shadow){Require(state.lodBias==0,"Original shadow sampler LOD bias requires its exact comparison sampling implementation");descriptor.compareFunction=TextureCompare(state.compareFunction);}
	auto sampler=[lease.Device()newSamplerStateWithDescriptor:descriptor];Require(sampler!=nil,"Cannot create actual original terrain sampler");return sampler;
}
void ImageParameters(ImageUniform& result,const NativeTextureSampling& sampling,const CUSSourceImage& image,bool explicitLod)
{
	Require(sampling.depthMode==0x1909||sampling.depthMode==0x1906||sampling.depthMode==0x8049||sampling.depthMode==0x1903,
		"Original terrain depth-texture mode is unsupported");
	result.flags={uint32_t(image.depthImage),uint32_t(image.flipV),sampling.depthMode,uint32_t(image.clampDepthCompare)};
	for(unsigned i=0;i<4;++i){const auto channel=sampling.swizzle[i];Require(channel==0||channel==1||(channel>=0x1903&&channel<=0x1906),"Original terrain texture swizzle is invalid");result.swizzle[i]=channel;}
	// textureLod ignores object LOD bias. Metal explicit levels also ignore its
	// sampler LOD clamps, so the vertex expression receives the original clamp.
	result.parameters={explicitLod?0.0f:sampling.lodBias,Mipmapped(sampling)?sampling.minLod:0.0f,Mipmapped(sampling)?sampling.maxLod:0.0f,0};
}
bool BoundedTerrainSplatSample(MTLPixelFormat format,bool depth,const NativeTextureSampling& sampling)
{
	// The original pipeline already rejects unknown filters, wraps, swizzles,
	// nonfinite sampler parameters, and unsupported Metal border colors. Limit
	// the optimization further to the normalized, unbiased sampler route.
	if(depth||sampling.compareMode!=0||sampling.lodBias!=0.0f||sampling.anisotropy!=1.0f)return false;
	if(sampling.wrapS==0x812D||sampling.wrapT==0x812D||sampling.wrapR==0x812D)return false;
	switch(format){
		case MTLPixelFormatRGBA8Unorm:case MTLPixelFormatRGBA8Unorm_sRGB:
		case MTLPixelFormatBGRA8Unorm:case MTLPixelFormatBGRA8Unorm_sRGB:
		case MTLPixelFormatBC1_RGBA:case MTLPixelFormatBC1_RGBA_sRGB:
		case MTLPixelFormatBC2_RGBA:case MTLPixelFormatBC2_RGBA_sRGB:
		case MTLPixelFormatBC3_RGBA:case MTLPixelFormatBC3_RGBA_sRGB:
			return true;
		default:return false;
	}
}
id<MTLTexture> MipView(RuntimeLease& lease,const NativeCUSTextureObject& object,id<MTLTexture> original,InterventionMipViews* cache)
{
	const auto& state=object.sampling;const auto& allocation=object.allocation;
	Require(original.width==allocation.width&&original.height==allocation.height&&original.mipmapLevelCount>=allocation.levels,
		"Original terrain image's physical level0 or retained mip allocation differs from its actual GL object");
	Require(allocation.levels&&allocation.levels<=32&&uint32_t(state.baseLevel)<allocation.levels&&state.maxLevel>=state.baseLevel,
		"Original terrain texture base/max levels describe incomplete source storage");
	const auto base=uint32_t(state.baseLevel);
	uint32_t last=base;
	if(Mipmapped(state)) {
		uint32_t size=std::max(allocation.width,allocation.height)>>base;
		while(size>1){size>>=1;++last;}
		last=std::min(last,uint32_t(state.maxLevel));
		Require(last<allocation.levels,"Original terrain mipmapped source is incomplete; no replacement pixels may be supplied");
	}
	const uint32_t count=last-base+1;
	if(base==0&&count==original.mipmapLevelCount)return original;
	const NSRange slices=NSMakeRange(0,original.textureType==MTLTextureTypeCube?6:1);
	// Preserve provider-owned original-format expansion (e.g. BC1_RGB alpha1)
	// across the mip view. This is distinct from the source GL texture swizzle,
	// which is still applied exactly once by the SMF sampling adapter.
	auto create=[&](){return [original newTextureViewWithPixelFormat:original.pixelFormat textureType:original.textureType levels:NSMakeRange(base,count) slices:slices swizzle:original.swizzle];};
	auto view=cache?cache->Acquire(original,base,count,create):create();
	Require(view!=nil,"Cannot retain exact original terrain base/max-level image view");lease.AddAllocation(view);return view;
}
NativePolygonMode PolygonMode(const NativeWorldDrawState& state)
{
	Require(state.cull<=NativeWorldCull::FrontAndBack&&state.frontPolygonMode<=NativePolygonMode::Fill&&state.backPolygonMode<=NativePolygonMode::Fill,
		"Original terrain culling/polygon state is invalid");
	if(state.cullEnabled&&state.cull==NativeWorldCull::Front)return state.backPolygonMode;
	if(state.cullEnabled&&state.cull==NativeWorldCull::Back)return state.frontPolygonMode;
	Require(state.frontPolygonMode==state.backPolygonMode,"Original terrain independent front/back polygon modes require separate native face draws");
	return state.frontPolygonMode;
}
// Exactly one per-unit entry in the current lexical source; slot and vertex/kind
// remain part of its key. A different real stock use invalidates that authority.
// Both row and object must retain their exact original shared owner.
// No cache survives Prepare, the source, or the lease.
struct TerrainTransportEntry89 {
 std::shared_ptr<const NativeCUSTextureHistory::TargetState> row;
 std::shared_ptr<const NativeCUSTextureObject> object;
 unsigned unit=0;
 NativeTerrainUniformSlot slot{};
 NativeCUSTextureTarget target{};
 ImageKind kind{};
 bool vertex=false;
 uint64_t generation=0;
 ImageUniform parameters{};
 CUSSourceImage image;
 size_t arenaIndex=TerrainCPUImages89::NoIndex;
 bool shadowLocal=false;
 const CUSSourceImage& Actual(const TerrainCPUImages89* arena)const{
  if(arenaIndex==TerrainCPUImages89::NoIndex)return image;
  Require(arena,"Certified terrain image lost its actual prepared arena");return arena->At(arenaIndex);
 }
 bool Match(const std::shared_ptr<const NativeCUSTextureHistory::TargetState>& r,const NativeCUSTextureBinding& b,unsigned u,
  NativeTerrainUniformSlot sl,NativeCUSTextureTarget t,ImageKind k,bool v,uint64_t g) const noexcept {
  return generation==g&&g&&unit==u&&slot==sl&&target==t&&kind==k&&vertex==v&&
   b.knowledge==NativeCUSBindingKnowledge::BoundObject&&b.object&&terraintransport89::Owner(row,r)&&
   terraintransport89::Owner(object,b.object);
 }
};
using TerrainTransportMemo89=std::array<std::optional<TerrainTransportEntry89>,NativeCUSTextureHistory::Units>;
// Reuse only the actual shadow result within one forward Prepare. Never hold
// a texture across frames. The original producer callbacks belong to the same
// backing and submission. RequireReadable still executes at each encoded use.
// The retired-argument pool continues to treat these as dynamic bindings.
static bool ReuseShadow89() noexcept {
 static const bool enabled=[] {
  auto* s=std::getenv("BAR_LOCAL_CPU_SHADOW89");
  return s&&std::strcmp(s,"1")==0;
 }();
 return enabled;
}
static bool ProvenShadow89(const NativeCUSTextureBinding& b,NativeTerrainUniformSlot slot,
 ImageKind kind,const CUSSourceImage& image,const terraintransport89::Scope& scope) {
 const bool depth=slot==NativeTerrainUniformSlot::shadowTex;
 if((!depth&&slot!=NativeTerrainUniformSlot::shadowColorTex)||
    kind!=(depth?ImageKind::Shadow:ImageKind::Color2D)||
    b.knowledge!=NativeCUSBindingKnowledge::BoundObject||!b.object||!b.object->backing||
    b.object->target!=NativeCUSTextureTarget::Image2D||b.object->contextGeneration!=scope.source->contextGeneration||
    !image.owner||!image.texture||!image.sampler||image.encodeDependencies||
    !image.requireReadable||!image.didComplete||image.depthImage!=depth||!image.flipV)return false;
 const auto& owner=b.object->backing;
 const auto* backing=dynamic_cast<const NativeShadowTextureBacking*>(owner.get());
 if(!backing||!backing->resource||
    backing->request.kind!=(depth?NativeShadowTextureKind::Depth:NativeShadowTextureKind::Color)||
    backing->operation!=(depth?NativeShadowTextureOperation::DepthPass:NativeShadowTextureOperation::ColorPass)||
    !terraintransport89::Owner(image.owner,std::shared_ptr<const NativeShadowTextureBacking>(owner,backing)))return false;
 return image.texture.device==scope.device&&image.sampler.device==scope.device&&
        image.texture==NativeShadowTextureImage(*backing);
}


} // namespace

namespace groundwork89 {
namespace {
int Mode() noexcept {
 static const int mode=[]{
  const char* p=std::getenv("BAR_LOCAL_CPU_TERRAIN89");
  return p&&*p&&!p[1]&&*p>='1'&&*p<='2'?int(*p-'0'):0;
 }();
 return mode;
}
struct Row {
 const OriginalProgram* original=nullptr;
 size_t uniform=0;
 simd_int4 texSquare{};
 std::array<int32_t,TerrainCPUImages89::Limit> unit{};
 bool hit=false,compact=false;
};
struct Pass {
 const NativeWaterGroundSourceFrame* source=nullptr;
 const CUSSourceTarget* target=nullptr;
 std::vector<Row> rows;
 std::vector<Uniform> base;
 bool valid=false;
 void Build() {
  if(!source||source->squares.size()<32||source->squares.size()>1024)return;
  // Compact eligibility is checked again at consumption. No runtime, PSO,
  // provider, argument table, encoder or texture access on the helper.
  const auto& input=*source;
  TerrainCPUProjection89 projection89;
  NativeTerrainMatrixMemo<simd_float4x4> inverseMemo;
  rows.resize(input.squares.size());
  uint64_t previous=0;
  for(size_t index=0;index<rows.size();++index){
   const auto& draw=input.squares[index];const auto& mesh=draw.Geometry();
   Require(input.drawEntered&&!(draw.border&&draw.deferred)&&
			(draw.deferred?input.deferredEntered:draw.border?input.borderEntered:draw.composite?input.compositeEntered:input.forwardEntered)&&
			draw.sequence>previous&&input.source.Contains(draw.sequence),
			"Original terrain submission does not belong to its entered deferred/forward/border source span");previous=draw.sequence;
		Require(draw.deferred==bool(input.deferred&&input.deferred->Contains(draw.sequence)),
			"Original terrain submission disagrees with its actual deferred source span");
		// One immutable frame retains both original passes. Each actual target
		// consumes only its own source submissions without renumbering ordinals.
		if(draw.deferred)continue;
		const size_t count=mesh.indexed?mesh.indices.size():mesh.positions.size();
		Require(count&&count<=size_t(INT32_MAX)&&count%3==0&&
			(mesh.indexed?draw.originalIndexCount==mesh.indices.size():draw.originalIndexCount==0)&&
			!mesh.positions.empty()&&mesh.positions.size()<=size_t(INT32_MAX),
			"Original terrain immutable geometry differs from its actual nonempty GL_TRIANGLES submission");
		Require(mesh.indexed||mesh.indices.empty(),"Original non-indexed terrain submission carries replacement indices");
		Require(draw.border?mesh.colors.size()==mesh.positions.size():mesh.colors.empty(),
			"Original terrain border color attribute differs from the submitted position stream");
		// Exact byte comparison against the validated immutable cache entry
		// reuses geometry validation; misses validate inside Acquire before upload.
		Require(draw.mesh==NativeTerrainMeshSource::Basic||draw.mesh==NativeTerrainMeshSource::ROAM||(draw.mesh==NativeTerrainMeshSource::Composite&&draw.composite),"Original terrain mesh provenance is unsupported");
		Require(bool(draw.program.definition),"Original terrain draw has no retained source definition");
		
   if(!draw.program.Consumer()||!draw.program.Consumer()->HasImmutableDefinition())return;
   ValidateNativeTerrainDefinition(*draw.program.definition,input.contextGeneration);
   ValidateNativeTerrainImages(draw.images,input.contextGeneration,input.sourceDrawFrame);
   auto& row=rows[index];
   const auto* original=dynamic_cast<const OriginalProgram*>(draw.program.Consumer().get());
   if(!original)return;
   row.original=original;
   const auto& profile=original->profile;
   if(draw.border!=profile.border||draw.composite!=profile.composite||draw.deferred!=profile.MRT()||
      profile.fragment.size()>=TerrainCPUImages89::Limit)return;
   const auto selection89=draw.program.Identity().selection;
  const bool possible89=!draw.border&&!draw.composite&&draw.program.uniforms&&draw.program.uniforms->HasTexSquareOverride()&&
   draw.program.uniforms->PackedInt(NativeTerrainUniformSlot::texSquare,2)&&
   (selection89==NativeTerrainProgramSelection::ForwardStandard||selection89==NativeTerrainProgramSelection::ForwardAdvanced||selection89==NativeTerrainProgramSelection::DeferredAdvanced)&&
   !original->profile.fragment.empty()&&original->profile.fragment.size()<TerrainCPUImages89::Limit;
  
   row.hit=possible89&&projection89.Matches(draw);
   row.compact=possible89&&(row.hit||TerrainCPUProjection89::UnitsDisjoint(*draw.program.uniforms,profile));
   if(!row.hit){
    base.push_back(DrawUniform(draw,profile,*target,inverseMemo));
    if(row.compact)projection89.Establish(draw,profile,base.back());
    else projection89.Reset();
   }else row.texSquare=Int(*draw.program.uniforms,NativeTerrainUniformSlot::texSquare,2);
   row.uniform=base.size()-1;
   const auto& uniforms=*draw.program.uniforms;
   auto save=[&](size_t index,NativeTerrainUniformSlot slot){
    row.unit[index]=row.compact?projection89.Unit(uniforms,slot,row.hit):Int(uniforms,slot,1).x;
   };
   if(!profile.composite)save(0,NativeTerrainUniformSlot::heightMapTex);
   size_t i=1;
   for(const auto& abi:profile.fragment)save(i++,abi.slot);
  }
  valid=true;
 }
};
}
struct Work;
static thread_local Work* active=nullptr;
struct Work {
 uint64_t draw=0;int64_t sim=0;
 Pass primary,cube;
 Work* previous=nullptr;
 dispatch_group_t group=nullptr;
 bool published=false;
 static void Run(void* p) noexcept {
  auto& w=*static_cast<Work*>(p);
  
  for(auto* pass:{&w.primary,&w.cube}){
   try{pass->Build();}catch(...){pass->valid=false;}
  }
 }
 const Pass* Find(const NativeWaterGroundSourceFrame* src,const CUSSourceTarget* target) const noexcept {
  for(auto* p:{&primary,&cube})if(p->valid&&p->source==src&&p->target==target&&src->sourceDrawFrame==draw)return p;
  return nullptr;
 }
};
Batch::Batch(bool enabled,uint64_t draw,int64_t sim,
 const NativeWaterGroundSourceFrame* primary,const CUSSourceTarget& screen,
 const NativeWaterGroundSourceFrame* reflection,const CUSSourceTarget& cube) noexcept {
 const int mode=Mode();
 if(!enabled||!mode||!primary||primary->squares.size()<32||primary->sourceDrawFrame!=draw)return;
 
 work.reset(new(std::nothrow) Work);
 if(!work)return;
 work->draw=draw;work->sim=sim;
 work->primary.source=primary;work->primary.target=&screen;
 work->cube.source=reflection;work->cube.target=&cube;
 if(mode==1){
  work->group=dispatch_group_create();
  if(!work->group){work.reset();return;}
  dispatch_group_async_f(work->group,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),work.get(),&Work::Run);
 }else Work::Run(work.get());
}
void Batch::Join() noexcept {
 if(!work||work->published)return;
 
 if(work->group)dispatch_group_wait(work->group,DISPATCH_TIME_FOREVER);
 work->previous=active;work->published=true;active=work.get();
}
Batch::~Batch() {
 if(!work)return;
 Join();
 active=work->previous;
}
} // namespace groundwork89

struct PreparedTerrainSource::Impl {
 RetiredArgumentOwners argumentOwners;
 uint64_t iblQA89Source=0; // iblretfrag89
 std::vector<std::shared_ptr<ScreenUploadStorage>> uniformOwners;
 std::unique_ptr<terrainuniform89::PayloadProof> uniformPayload89;
	struct Draw {
		uint64_t sequence=0;
		NativeWorldDrawState world;
		NativePolygonMode polygon=NativePolygonMode::Fill;
		std::optional<effectstate::Raster> raster;
		std::shared_ptr<const OriginalProgram> program;
		__strong id<MTLRenderPipelineState> pipeline=nil;
		__strong id<MTLDepthStencilState> depth=nil;
		__strong id<MTLBuffer> uniforms=nil;
		__strong id<MTL4ArgumentTable> fragment=nil;
		__strong id<MTL4ArgumentTable> vertex=nil;
		__strong id<MTLBuffer> positions=nil,colors=nil,indices=nil;
		uint32_t count=0;
		bool indexed=false;
		std::vector<CUSSourceImage> images;
  terrainretired89::GroupSlot* retiredGroupStamp89=nullptr;
  uint64_t iblQA89Packet=0;terrainretired89::GroupSlot* iblQA89Slot=nullptr; // iblretfrag89
	};
	std::shared_ptr<const NativeWaterGroundSourceFrame> source;
	std::vector<Draw> draws;
 std::unique_ptr<TerrainCPUImages89> arena89;
 terraincpu89::Receipt clean89;
 TerrainCPUImageView89 Images(size_t i)const{
  return {draws[i].images,arena89.get(),arena89?&arena89->rows[i]:nullptr};
 }
 TerrainOwnerRoster firstOwners; // Sealed after the final draw/image append.
	bool dependencyAttempted=false,dependencies=false,finished=false,completed=false;
	size_t encoded=0;
	uint32_t encodedDraws=0;
 // Optional typed reader witness belongs ONLY to an admitted late current
 // Ground payload proof. It never invokes a source dependency/reader, holds
 // neither the texture nor the backing strongly, and cannot affect binding.
 struct UniformShadowRead89 {
  struct Item {
   size_t drawIndex=0,imageIndex=0;
   uint64_t seq=0,object=0,objectIdentity=0,objectVersion=0,backing=0,resourceOwner=0;
   uint64_t storageGeneration=0,contentVersion=0,producerDraw=0,encodedAtRead=0;
   terrainibloptic89::Physical root,view;
   std::weak_ptr<const NativeShadowTextureBacking> weak;
   bool prepared=false,read=false,issued=false;
  };
  std::array<Item,2> items{};
  uint64_t draw=0,submit=0,context=0,generation=0,job=0,request=0;
  int64_t sim=0;unsigned role=0;
 };
 std::unique_ptr<UniformShadowRead89> uniformShadowRead89;
 void OpenUniformShadowReader89(RuntimeLease& lease,bool deferred)noexcept{
  if(!uniformPayload89)return;
  try{
   const auto t=CaptureNativeCPUPhaseContext().job;const auto draw=source->sourceDrawFrame;
   if(!t.job||!t.request||t.draw!=draw||t.simulation<315||t.simulation>325||!lease.SourceSubmission()||!lease.ContextIdentity())return;
   auto q=std::make_unique<UniformShadowRead89>();q->draw=draw;q->submit=lease.SourceSubmission();q->context=terrainibloptic89::Ptr(lease.ContextIdentity());
   q->generation=source->contextGeneration;q->job=t.job;q->request=t.request;q->sim=t.simulation;q->role=unsigned(deferred?terrainuniform89::Role::GroundDeferred:terrainuniform89::Role::GroundForward);
   uniformShadowRead89=std::move(q);
  }catch(...){}
 }
 void WitnessUniformShadowRead89(size_t n,const Draw& d,const TerrainCPUImageView89& images,const NativeTerrainSquareDraw& src,size_t fragmentOffset)noexcept{
  if(!uniformShadowRead89)return;
  auto& q=*uniformShadowRead89;namespace o=terrainibloptic89;
  try{
   if(!d.program||!d.raster||(d.world.cullEnabled&&d.world.cull==NativeWorldCull::FrontAndBack)||!src.program.uniforms)return;
   for(size_t i=0;i<d.program->profile.fragment.size();++i){
    const auto& abi=d.program->profile.fragment[i];const bool depth=abi.slot==NativeTerrainUniformSlot::shadowTex;
    if(!depth&&abi.slot!=NativeTerrainUniformSlot::shadowColorTex)continue;
    auto& w=q.items[depth?0:1];if(w.prepared)continue;
    if(depth?abi.kind!=ImageKind::Shadow:abi.kind!=ImageKind::Color2D)continue;
    const auto unit=Int(*src.program.uniforms,abi.slot,1).x;
    if(unit<0||size_t(unit)>=NativeCUSTextureHistory::Units||fragmentOffset+i>=images.size())continue;
    const auto& row=src.images.Units()[size_t(unit)];if(!row)continue;
    const auto& binding=(*row)[size_t(NativeCUSTextureTarget::Image2D)];
    if(binding.knowledge!=NativeCUSBindingKnowledge::BoundObject||!binding.object||binding.object->target!=NativeCUSTextureTarget::Image2D||
       binding.object->contextGeneration!=q.generation||!binding.object->identity||!binding.object->version||!binding.object->backing)continue;
    auto b=std::dynamic_pointer_cast<const NativeShadowTextureBacking>(binding.object->backing);const auto& image=images[fragmentOffset+i];
    if(!b||!b->resource||!b->storageGeneration||!b->contentVersion||b->content!=NativeTextureContent::ProducerVersion||
       b->sourceDrawFrame!=q.draw||b->request.kind!=(depth?NativeShadowTextureKind::Depth:NativeShadowTextureKind::Color)||
       b->operation!=(depth?NativeShadowTextureOperation::DepthPass:NativeShadowTextureOperation::ColorPass)||
       !image.owner||!terraintransport89::Owner(b,image.owner)||!image.requireReadable||!image.texture||image.depthImage!=depth)continue;
    const auto actual=NativeShadowTextureImage(*b);const auto root=o::Root(image.texture);const auto view=o::Texture(image.texture);
    if(!actual||!root||!view||root!=o::Texture(actual)||actual.device!=image.texture.device)continue;
    w.drawIndex=n;w.imageIndex=fragmentOffset+i;w.seq=d.sequence;w.object=o::Ptr(binding.object.get());w.objectIdentity=binding.object->identity;w.objectVersion=binding.object->version;
    w.backing=o::Ptr(b.get());w.resourceOwner=o::Ptr(b->resource.get());w.storageGeneration=b->storageGeneration;w.contentVersion=b->contentVersion;w.producerDraw=b->sourceDrawFrame;
    w.root=root;w.view=view;w.weak=b;w.prepared=true;
   }
  }catch(...){}
 }
 void MarkUniformShadowRead89(size_t n,size_t i,const CUSSourceImage& image)noexcept{
  if(!uniformShadowRead89)return;auto& q=*uniformShadowRead89;namespace o=terrainibloptic89;
  try{
   for(auto& w:q.items)if(w.prepared&&!w.read&&w.drawIndex==n&&w.imageIndex==i){
    auto b=w.weak.lock();if(!b||!terraintransport89::Owner(b,image.owner)||o::Ptr(b.get())!=w.backing||o::Ptr(b->resource.get())!=w.resourceOwner||
      b->sourceDrawFrame!=w.producerDraw||b->storageGeneration!=w.storageGeneration||b->contentVersion!=w.contentVersion||
      o::Texture(image.texture)!=w.view||o::Root(image.texture)!=w.root)continue;
    const auto encoded=b->encodedSubmission.load(std::memory_order_acquire);
    if(encoded!=q.submit)continue;w.encodedAtRead=encoded;w.read=true;
   }
  }catch(...){}
 }
 void MarkUniformShadowIssue89(size_t n)noexcept{
  if(!uniformShadowRead89)return;for(auto& w:uniformShadowRead89->items)if(w.read&&w.drawIndex==n)w.issued=true;
 }
 void RetireUniformShadowReader89()noexcept{
  if(!uniformShadowRead89)return;const auto& q=*uniformShadowRead89;namespace o=terrainibloptic89;
  for(unsigned k=0;k<q.items.size();++k){
   const auto& w=q.items[k];try{
    auto b=w.weak.lock();const bool ok=completed&&w.prepared&&w.read&&w.issued&&b&&
     o::Ptr(b.get())==w.backing&&o::Ptr(b->resource.get())==w.resourceOwner&&b->storageGeneration==w.storageGeneration&&b->contentVersion==w.contentVersion&&
     b->sourceDrawFrame==w.producerDraw&&b->encodedSubmission.load(std::memory_order_acquire)==q.submit&&b->completed.load(std::memory_order_acquire)&&
     o::Texture(NativeShadowTextureImage(*b))==w.root;
    using U=unsigned long long;
    LOG("[TerrainUniformShadowReader89] event=retire role=%u kind=%u draw=%llu sim=%lld job=%llu request=%llu submit=%llu context=%llu generation=%llu prepared=%u read=%u issued=%u exact=%u seq=%llu draw_index=%zu image_index=%zu object=%llu object_identity=%llu object_version=%llu backing=%llu resource_owner=%llu storage_generation=%llu content_version=%llu producer_draw=%llu encoded_at_read=%llu root=%llu root_id=%llu view=%llu view_id=%llu",
      q.role,k,U(q.draw),static_cast<long long>(q.sim),U(q.job),U(q.request),U(q.submit),U(q.context),U(q.generation),unsigned(w.prepared),unsigned(w.read),unsigned(w.issued),unsigned(ok),U(w.seq),w.drawIndex,w.imageIndex,U(w.object),U(w.objectIdentity),U(w.objectVersion),U(w.backing),U(w.resourceOwner),U(w.storageGeneration),U(w.contentVersion),U(w.producerDraw),U(w.encodedAtRead),U(w.root.ptr),U(w.root.id),U(w.view.ptr),U(w.view.id));
   }catch(...){}
  }
 }
#include "TerrainIBLProof89.inc"
};
PreparedTerrainSource::PreparedTerrainSource():impl(std::make_unique<Impl>()){}
PreparedTerrainSource::~PreparedTerrainSource()=default;
size_t PreparedTerrainSource::DrawCount()const{return impl->draws.size();}
uint32_t PreparedTerrainSource::EncodedDrawCount()const{return impl->encodedDraws;}
uint64_t PreparedTerrainSource::SequenceAt(size_t index)const
{
	Require(index<DrawCount(),"Original terrain ordered draw index exceeds source");return impl->draws[index].sequence;
}
void PreparedTerrainSource::EncodeDependencies(id<MTL4CommandBuffer> command)
{
	Require(command&&!impl->dependencyAttempted&&!impl->completed,"Original terrain dependencies are missing or repeated");
	impl->dependencyAttempted=true; // A failed encode may not be retried on a new command.
 for(const auto& [drawIndex,imageIndex]:impl->firstOwners){
  const auto& image=impl->Images(drawIndex)[imageIndex];
  if(image.encodeDependencies){image.encodeDependencies(command);if(impl->clean89.observe)++impl->clean89.row.depCallbacks;impl->MarkIBLDep89();}
 }
	impl->dependencies=true;
}
void PreparedTerrainSource::EncodeDraw(size_t index,id<MTL4RenderCommandEncoder> encoder)
{
	Require(encoder&&impl->dependencies&&!impl->finished&&!impl->completed&&index==impl->encoded&&index<DrawCount(),
		"Original terrain ordered draw is repeated/skipped or lacks its same-submission dependencies");
	const auto& draw=impl->draws[index];
 const bool iblObserving89=impl->IBLObserving89();uint64_t actualReads89=0;
	if(draw.raster&&(!draw.world.cullEnabled||draw.world.cull!=NativeWorldCull::FrontAndBack)) {
		if(!impl->arena89||!impl->arena89->rows[index].active){
   for(const auto& image:draw.images)if(image.requireReadable){image.requireReadable();if(impl->clean89.observe)++impl->clean89.row.readCallbacks;if(iblObserving89)++actualReads89;if(impl->uniformShadowRead89)impl->MarkUniformShadowRead89(index,size_t(&image-draw.images.data()),image);}
  }else{
   const auto view=impl->Images(index);for(size_t i=0;i<view.size();++i){const auto& image=view[i];if(image.requireReadable){image.requireReadable();if(impl->clean89.observe)++impl->clean89.row.readCallbacks;if(iblObserving89)++actualReads89;if(impl->uniformShadowRead89)impl->MarkUniformShadowRead89(index,i,image);}}
  }
		// Preserve every final state on each draw. No state is cached across draws.
		[encoder setViewport:draw.raster->viewport];
		[encoder setScissorRect:draw.raster->scissor];
		[encoder setFrontFacingWinding:MTLWindingCounterClockwise];
		[encoder setDepthBias:draw.world.polygonOffset?draw.world.offsetUnits:0 slopeScale:draw.world.polygonOffset?draw.world.offsetFactor:0 clamp:0];
		[encoder setStencilFrontReferenceValue:uint32_t(std::clamp(draw.world.frontStencil.reference,0,255)) backReferenceValue:uint32_t(std::clamp(draw.world.backStencil.reference,0,255))];
		[encoder setDepthClipMode:draw.world.depthClamp?MTLDepthClipModeClamp:MTLDepthClipModeClip];
		[encoder setCullMode:!draw.world.cullEnabled||draw.world.cull==NativeWorldCull::None?MTLCullModeNone:draw.world.cull==NativeWorldCull::Front?MTLCullModeFront:MTLCullModeBack];
		[encoder setTriangleFillMode:draw.polygon==NativePolygonMode::Line?MTLTriangleFillModeLines:MTLTriangleFillModeFill];
		[encoder setRenderPipelineState:draw.pipeline];[encoder setDepthStencilState:draw.depth];
		[encoder setArgumentTable:draw.fragment atStages:MTLRenderStageFragment];
		Require(impl->encodedDraws!=std::numeric_limits<uint32_t>::max(),"Original terrain actual encoded draw count overflow");
		[encoder setArgumentTable:draw.vertex atStages:MTLRenderStageVertex];
		// These are the original GL_TRIANGLES submits, each with one instance.
		if(draw.indexed)
			[encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:draw.count indexType:MTLIndexTypeUInt32 indexBuffer:draw.indices.gpuAddress indexBufferLength:draw.indices.length];
		else
			[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:draw.count instanceCount:1];
		++impl->encodedDraws;
  if(iblObserving89)impl->MarkIBLIssue89(index,actualReads89,encoder);
  if(impl->uniformPayload89)impl->uniformPayload89->Issue(index,draw.vertex,draw.fragment);
  if(impl->uniformShadowRead89)impl->MarkUniformShadowIssue89(index);
  if(draw.retiredGroupStamp89)draw.retiredGroupStamp89->Issued();
  if(impl->iblQA89Source){const auto now=iblretfrag89::Issue(impl->iblQA89Source,draw.iblQA89Packet,draw.sequence);if(draw.iblQA89Slot)draw.iblQA89Slot->QAIssued89(impl->iblQA89Source,draw.iblQA89Packet,draw.sequence,now);} // iblretfrag89
  if(impl->clean89.observe&&impl->arena89&&impl->arena89->rows[index].active)++impl->clean89.row.candidateIssued;
	}
	++impl->encoded;
}
void PreparedTerrainSource::FinishOrderedDraws()
{
	Require(impl->dependencies&&!impl->finished&&!impl->completed&&impl->encoded==DrawCount(),"Original terrain source list did not finish exactly once");impl->finished=true;
}
void PreparedTerrainSource::DidComplete()
{
	Require(impl->finished&&!impl->completed,"Original terrain retirement preceded its successful real submission");
 for(const auto& [drawIndex,imageIndex]:impl->firstOwners){
  const auto& image=impl->Images(drawIndex)[imageIndex];
  if(image.didComplete){image.didComplete();if(impl->clean89.observe)++impl->clean89.row.completeCallbacks;impl->MarkIBLComplete89();}
 }
	impl->completed=true;
 for(const auto& draw:impl->draws){ // iblretfrag89
  if(impl->iblQA89Source){const auto now=iblretfrag89::Retire(impl->iblQA89Source,draw.iblQA89Packet,draw.sequence);if(draw.iblQA89Slot)draw.iblQA89Slot->QACompleted89(impl->iblQA89Source,draw.iblQA89Packet,draw.sequence,now);} // iblretfrag89
  if(draw.retiredGroupStamp89)draw.retiredGroupStamp89->Complete(); // iblretfrag89
 } // iblretfrag89
 impl->clean89.Retire(impl->encoded,impl->encodedDraws);
 impl->SaveIBLOptic89();
 if(impl->uniformPayload89)impl->uniformPayload89->Retire();
 if(impl->uniformShadowRead89)impl->RetireUniformShadowReader89();
 if(impl->iblQA89Source)iblretfrag89::FinishRetire(impl->iblQA89Source,impl->encodedDraws); // iblretfrag89
}
// Same actual sampler state value and one preparation lease, independent of image owner.
struct TerrainSamplerLexical89 {
 std::optional<NativeTextureSampling> key;const void* impl=nullptr;const RuntimeLease* lease=nullptr;const Runtime* context=nullptr;uint64_t submit=0;bool shadow=false,matched=false,reused=false;__strong id<MTLSamplerState> state=nil;
 bool Match(const void* p,RuntimeLease& l,const NativeTextureSampling& k,bool sh)const noexcept{return key&&*key==k&&impl==p&&lease==&l&&context==l.ContextIdentity()&&submit==l.SourceSubmission()&&shadow==sh;}
 void Save(const void* p,RuntimeLease& l,const NativeTextureSampling& k,bool sh,id<MTLSamplerState> v,bool enable){key=k;impl=p;lease=&l;context=l.ContextIdentity();submit=l.SourceSubmission();shadow=sh;if(enable)state=v;}
};
struct TerrainSourceGPU::Impl {
 unsigned startupVariantRequests=0;
 OriginalProgram::SiblingSources siblingSources;
 terrainretired89::Pool argumentPool;
 ScreenUploadPool uniformPool;
 terrainuniform89::RetiredPool groundUniformRetired89;
 InterventionMipViews mipViews;
 TerrainGeometryCache geometryCache;
	std::shared_ptr<const int> factory=std::make_shared<const int>(0);
	uint64_t nextGeneration=0;
	std::vector<std::pair<NativeTextureSampling,id<MTLSamplerState>>> samplers;
	__strong id<MTLTexture> incompleteSplatImage=nil;
	uint32_t incompleteSplatReported=0;
	id<MTLTexture> IncompleteSplatImage(RuntimeLease& lease) {
		if(incompleteSplatImage==nil) {
			auto* descriptor=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:1 height:1 mipmapped:NO];
			descriptor.storageMode=MTLStorageModeShared;descriptor.usage=MTLTextureUsageShaderRead;
			incompleteSplatImage=[lease.Device() newTextureWithDescriptor:descriptor];
			Require(incompleteSplatImage!=nil,"Cannot create original incomplete DNTS sample resource");
			const uint8_t rgba[]={0,0,0,255};
			[incompleteSplatImage replaceRegion:MTLRegionMake2D(0,0,1,1) mipmapLevel:0 withBytes:rgba bytesPerRow:sizeof(rgba)];
		}
		lease.AddAllocation(incompleteSplatImage);
		return incompleteSplatImage;
	}
	id<MTLSamplerState> Sampler(RuntimeLease& lease,const NativeTextureSampling& state,bool shadow,TerrainSamplerLexical89* memo89=nullptr) {
		// compareMode distinguishes shadow/nonshadow entries; reject a type
		// mismatch before lookup so a cached sampler cannot bypass this check.
		Require(state.compareMode==(shadow?0x884eu:0u),"Original terrain sampler type and source compare mode disagree");
		if(memo89){memo89->matched=memo89->Match(this,lease,state,shadow);memo89->reused=false;
   if(commonprep89::SamplerReuse()&&memo89->matched&&memo89->state&&memo89->state.device==lease.Device()){
    lease.ValidatePreparationMutation();memo89->reused=true;return memo89->state;
   }}
  for(const auto& cached:samplers)if(cached.first==state){lease.Retain(cached.second);if(memo89)memo89->Save(this,lease,state,shadow,cached.second,commonprep89::SamplerReuse());return cached.second;}
		auto sampler=NewSampler(lease,state,shadow);samplers.emplace_back(state,sampler);lease.Retain(sampler);if(memo89)memo89->Save(this,lease,state,shadow,sampler,commonprep89::SamplerReuse());return sampler;
	}
};
TerrainSourceGPU::TerrainSourceGPU():impl(std::make_unique<Impl>()){}
TerrainSourceGPU::~TerrainSourceGPU()=default;
NativeTerrainProgramLink TerrainSourceGPU::CompileOriginalProgram(RuntimeLease& lease,const NativeTerrainProgramRequest& request,
	const CUSSourceTarget& target,bool validation,double& milliseconds)
{
	Profile profile;
	try{profile=OriginalProfile(request);}catch(const UnsupportedSource& unsupported){return {nullptr,unsupported.what(),{}};}
	Require(RequireTarget(target)==profile.MRT()&&(!profile.combined||target.combinedColor==MTLPixelFormatRGBA8Unorm),"Original terrain link target differs from its actual fragment output family");
	Require(impl->nextGeneration!=std::numeric_limits<uint64_t>::max(),"Original terrain library generation overflow");
	auto original=std::make_shared<OriginalProgram>(request.identity,std::move(profile),++impl->nextGeneration,impl->factory);
	const auto start=Clock::now();NSError* error=nil;
	auto options=[MTLCompileOptions new];options.mathMode=original->mathMode195;options.mathFloatingPointFunctions=MTLMathFloatingPointFunctionsPrecise;ConfigureInterventionColorMath(options);
 original->AcceptSiblingSources(impl->siblingSources);
 original->QueueVariants(lease,target.samples,impl->startupVariantRequests);
 OriginalProgram::QueueInfoSibling(lease,*original,target.samples,impl->siblingSources);
	original->library=lease.NewLibraryWithSource(String(ShaderSource(original->profile,0,false)),options,&error);
	Require(original->library!=nil,"Cannot compile actual original SMF terrain library: "+Error(error));
	milliseconds+=Milliseconds(start);
	ScreenDrawState initial;initial.blend.enabled=false;
	original->Pipeline(lease,target,initial,0,validation,milliseconds);
	original->SealInitialLink();
	ValidateNativeTerrainProgram(request.identity,original,request.identity.contextGeneration);
	return {original,{},original->profile.defaults};
}
std::shared_ptr<PreparedTerrainSource> TerrainSourceGPU::Prepare(RuntimeLease& lease,
	std::shared_ptr<const NativeWaterGroundSourceFrame> source,
	const CUSSourceTarget& target,const TerrainSourceImageProvider& provider,bool validation,double& milliseconds)
{
 std::optional<iblretfrag89::Scope> iblQA89Store; // iblretfrag89
 if(iblretfrag89::QA()&&source)iblQA89Store.emplace(lease,source->sourceDrawFrame,source->contextGeneration,unsigned(source->stage),source.get()); // iblretfrag89
 auto* iblQA89=iblQA89Store&&iblQA89Store->row?&*iblQA89Store:nullptr; // iblretfrag89
	const bool requested89=terraincpu89::Enabled();
 Require(source&&source->contextGeneration&&provider,"Original terrain source frame/provider is missing");
	Require(source->stage==NativeWorldDrawStage::Ground||source->stage==NativeWorldDrawStage::TerrainReflection||
		source->stage==NativeWorldDrawStage::WaterReflection||source->stage==NativeWorldDrawStage::WaterRefraction,
		"Original terrain source belongs to another actual ground draw stage");
	const bool deferred=RequireTarget(target);
	Require(source->deferredEntered==source->deferred.has_value(),"Original terrain deferred entry lacks its completed source span");
	if(source->deferred) {
		const auto& span=*source->deferred;
		Require(source->drawEntered&&source->stage==NativeWorldDrawStage::Ground&&span.begin<span.end&&
			source->source.begin<=span.begin&&span.end<=source->source.end,
			"Original Normal deferred span does not belong to its actual ground invocation");
	}
	Require(!deferred||source->deferredEntered,"Original deferred terrain target lacks an entered original deferred pass");
	Require(target.width&&target.height&&target.logicalWidth&&target.logicalHeight&&
		(target.camera.clipDepth==ClipDepthConvention::MinusOneToOne||target.camera.clipDepth==ClipDepthConvention::ZeroToOne),
		"Original terrain target viewport or actual clip convention is unobserved");
	auto prepared=std::shared_ptr<PreparedTerrainSource>(new PreparedTerrainSource);auto& out=*prepared->impl;out.source=std::move(source);
 auto* transport89=terraintransport89::current;
 if(transport89&&!transport89->Matches(&lease,out.source,&target))transport89=nullptr;
 std::optional<TerrainTransportMemo89> transportMemo89;
 if(transport89)transportMemo89.emplace();

	const auto uniformCount=std::count_if(out.source->squares.begin(),out.source->squares.end(),[&](const auto& draw){return draw.deferred==deferred;});
 owner89::Scope ownerScope89(&lease,out.source->sourceDrawFrame,reinterpret_cast<uintptr_t>(out.source.get()),reinterpret_cast<uintptr_t>(lease.ContextIdentity()),lease.SourceSubmission(),out.source->contextGeneration,unsigned(out.source->stage),deferred,uniformCount);
 terrainlex89::Scope lex89(out.source->sourceDrawFrame,reinterpret_cast<uintptr_t>(out.source.get()),reinterpret_cast<uintptr_t>(&lease),reinterpret_cast<uintptr_t>(lease.ContextIdentity()),lease.SourceSubmission(),out.source->contextGeneration,unsigned(out.source->stage),deferred,uniformCount);
 auto& clean89=out.clean89;
 auto commonProbe89=commonprep89::Probe::Open(out.source->sourceDrawFrame,lease.SourceSubmission(),unsigned(out.source->stage),UINT32_MAX,reinterpret_cast<uintptr_t>(out.source.get()),out.source->contextGeneration,out.source->stage==NativeWorldDrawStage::TerrainReflection,deferred,target.width,target.height,uniformCount);
 commonprep89::Scope commonScope89(commonProbe89.get());
 std::optional<TerrainPSOLexical89> psoLexical89;
 // PSO reuse was independently optically qualified only for actual Ground.
 // Product ON must not enter the unqualified cube/water roles. Product OFF
 // preserves stock diagnostic-only matching on any original role.
 const bool psoProduct89=commonprep89::PSOReuse();
 if((psoProduct89&&out.source->stage==NativeWorldDrawStage::Ground)||(!psoProduct89&&commonProbe89&&commonProbe89->state))psoLexical89.emplace();
 std::optional<TerrainDepthLexical89> depthLexical89;if(commonprep89::DepthReuse())depthLexical89.emplace();
 // Existing SAMPLER proof/benefit only admitted for original Ground deferred.
 // Product OFF preserves original diagnostic-only matching on every role.
 const bool samplerProduct89=commonprep89::SamplerReuse();
 std::optional<TerrainSamplerLexical89> samplerLexical89;
 if((samplerProduct89&&out.source->stage==NativeWorldDrawStage::Ground&&deferred)||(!samplerProduct89&&commonProbe89&&commonProbe89->sampler))samplerLexical89.emplace();
 const auto resolveSampler89=[&](const NativeTextureSampling& key,bool shadow){const auto start=commonprep89::Now(commonProbe89&&commonProbe89->sampler);auto result=impl->Sampler(lease,key,shadow,samplerLexical89?&*samplerLexical89:nullptr);
  if(commonProbe89&&commonProbe89->sampler){++commonProbe89->samplerCalls;commonProbe89->samplerMatch+=samplerLexical89&&samplerLexical89->matched;commonProbe89->samplerReuse+=samplerLexical89&&samplerLexical89->reused;commonProbe89->samplerNS+=commonprep89::NS(start);}return result;};
 // Exact same original product admission, only the diagnostic observer is
 // absent. Stock/unsupported scopes do not register a receipt.
 auto* iblScope89=terraincpuibl89::current;
 const bool iblArena89=requested89&&transport89&&!deferred&&uniformCount>0&&iblScope89&&iblScope89->Matches(lease,out.source,target);
 if(requested89&&transport89&&(out.source->stage==NativeWorldDrawStage::Ground||iblArena89)){
  clean89.Init(out.source->sourceDrawFrame,lease.SourceSubmission(),lease.ContextIdentity(),out.source.get(),out.source->contextGeneration,prepared.get(),deferred,target.width,target.height,target.samples,uniformCount,iblArena89,iblArena89&&iblScope89->ActiveWitness());
  if(!clean89.Known())clean89.Fallback("unknown");
  else{
   try{out.arena89=std::make_unique<TerrainCPUImages89>(size_t(uniformCount));}
   catch(const std::bad_alloc&){clean89.Fallback("alloc");}
   catch(const std::length_error&){clean89.Fallback("length");}
  }
 }
 if(iblArena89&&out.arena89)out.BeginIBLOptic89(lease,target,deferred);
 const bool iblActualArena89=iblArena89&&bool(out.arena89); // iblretfrag89
 if(iblQA89){const auto stage=out.source->stage;const auto role=stage==NativeWorldDrawStage::Ground?(deferred?iblretfrag89::GroundDeferred:iblretfrag89::GroundForward):stage==NativeWorldDrawStage::TerrainReflection?(iblActualArena89?iblretfrag89::IBLFace3:iblretfrag89::ReflectionOther):iblretfrag89::Other; // iblretfrag89
  const uint64_t face=stage==NativeWorldDrawStage::TerrainReflection&&iblScope89?iblScope89->face:UINT64_MAX; // iblretfrag89
  iblQA89->Shape(role,deferred,iblActualArena89,bool(transport89),bool(out.arena89),face,out.source->squares.size(),uniformCount,iblretfrag89::Ptr(prepared.get()),iblretfrag89::Ptr(&out),iblretfrag89::Ptr(&target),target.width,target.height,target.logicalWidth,target.logicalHeight,target.samples,unsigned(target.colors[0]),unsigned(target.depth),unsigned(target.stencil),unsigned(target.combinedColor));out.iblQA89Source=iblQA89->ordinal;} // iblretfrag89
 const bool groundLex89=out.source->stage==NativeWorldDrawStage::Ground;
 const bool reserveLex89=groundLex89&&terrainlex89::Reserve();
 const bool localShadow89=transport89&&out.arena89&&!deferred&&(groundLex89||iblArena89)&&ReuseShadow89();
 const bool viewportLex89=groundLex89&&terrainlex89::Viewport()&&!terrainlex89::viewportRejected.load(std::memory_order_relaxed);
 const bool rosterLex89=groundLex89&&terrainlex89::Roster()&&!terrainlex89::rosterRejected.load(std::memory_order_relaxed)&&!(commonProbe89&&commonProbe89->owner);
 lex89.reserveOn=reserveLex89;lex89.viewportOn=viewportLex89;lex89.rosterOn=rosterLex89;
 std::optional<terrainlex89::RasterMemo> rasterMemo89;if(viewportLex89||lex89.active)rasterMemo89.emplace();
 TerrainCPUProjection89 projection89;TerrainCPUDepth89 depth89;
	const bool reuse=InterventionPoolsEnabled();const bool reuseArguments=reuse||AdaptiveRetiredArguments::Enabled();
 const bool retiredCommon89=terrainretired89::Enabled()&&transport89&&out.source->stage==NativeWorldDrawStage::Ground;
 const bool iblRetiredProduct89=terrainretired89::Enabled()&&iblretfrag89::Product(); // iblretfrag89
 terrainretired89::LexicalGroups retiredGroups89;
 terrainretired89::Identity retiredIdentity89{};
 if(reuseArguments)impl->argumentPool.BeginBatch(lease,out.source->sourceDrawFrame,"terrain");
 if(reuse){impl->uniformPool.BeginBatch(lease.Device());impl->mipViews.Begin(lease);}
 // Independently bounded local Ground storage reuse only. Broad legacy
 // intervention pool/mip path remains above and wins unchanged when enabled.
 const auto uniformRole89=deferred?terrainuniform89::Role::GroundDeferred:terrainuniform89::Role::GroundForward;
 const bool uniformLocal89=!reuse&&groundLex89&&uniformCount>0&&terrainuniform89::Enabled(uniformRole89);
 std::optional<terrainuniform89::Observation> uniformObserve89;
 ScreenUploadPool* selectedUniformPool89=reuse?&impl->uniformPool:nullptr;
 if(!reuse&&groundLex89&&uniformCount>0){
  if(uniformLocal89||terrainuniform89::QA()){
   uniformObserve89.emplace(lease,uniformRole89,out.source->sourceDrawFrame,out.source->contextGeneration,uniformLocal89,&impl->groundUniformRetired89);
   selectedUniformPool89=uniformObserve89->BeginPool(out.source->sourceDrawFrame,out.source->contextGeneration);
  }
  static const bool uniformPayloadRequested89=terrainuniform89::Flag("BAR_QA_TERRAIN_UNIFORM_PAYLOAD89");
  if(uniformPayloadRequested89){
   out.uniformPayload89=terrainuniform89::PayloadProof::Open(lease,uniformRole89,out.source->sourceDrawFrame,out.source->contextGeneration,size_t(uniformCount),sizeof(Uniform),uniformLocal89);
   out.OpenUniformShadowReader89(lease,deferred);
  }
 }
 TerrainUniformBatch uniformBatch(lease,uniformCount,sizeof(Uniform),9,selectedUniformPool89,(reuse||uniformLocal89)?&out.uniformOwners:nullptr,
  uniformObserve89?&*uniformObserve89:nullptr,out.uniformPayload89.get());
	NativeTerrainMatrixMemo<simd_float4x4> inverseMemo;
 if(reserveLex89)terrainlex89::TryReserve(out.draws,size_t(uniformCount),lex89,true);
 const auto* work89=groundwork89::active;
 const auto* plan89=work89&&out.arena89&&!deferred ? work89->Find(out.source.get(),&target):nullptr;
	uint64_t previous=0;
	for(size_t index=0;index<out.source->squares.size();++index) {
		const auto& draw=out.source->squares[index];const auto& mesh=draw.Geometry();
		const auto* preview89=plan89?&plan89->rows[index]:nullptr;
  if(!preview89){
   Require(out.source->drawEntered&&!(draw.border&&draw.deferred)&&
			(draw.deferred?out.source->deferredEntered:draw.border?out.source->borderEntered:draw.composite?out.source->compositeEntered:out.source->forwardEntered)&&
			draw.sequence>previous&&out.source->source.Contains(draw.sequence),
			"Original terrain submission does not belong to its entered deferred/forward/border source span");previous=draw.sequence;
		Require(draw.deferred==bool(out.source->deferred&&out.source->deferred->Contains(draw.sequence)),
			"Original terrain submission disagrees with its actual deferred source span");
		// One immutable frame retains both original passes. Each actual target
		// consumes only its own source submissions without renumbering ordinals.
		if(draw.deferred!=deferred)continue;
		const size_t count=mesh.indexed?mesh.indices.size():mesh.positions.size();
		Require(count&&count<=size_t(INT32_MAX)&&count%3==0&&
			(mesh.indexed?draw.originalIndexCount==mesh.indices.size():draw.originalIndexCount==0)&&
			!mesh.positions.empty()&&mesh.positions.size()<=size_t(INT32_MAX),
			"Original terrain immutable geometry differs from its actual nonempty GL_TRIANGLES submission");
		Require(mesh.indexed||mesh.indices.empty(),"Original non-indexed terrain submission carries replacement indices");
		Require(draw.border?mesh.colors.size()==mesh.positions.size():mesh.colors.empty(),
			"Original terrain border color attribute differs from the submitted position stream");
		// Exact byte comparison against the validated immutable cache entry
		// reuses geometry validation; misses validate inside Acquire before upload.
		Require(draw.mesh==NativeTerrainMeshSource::Basic||draw.mesh==NativeTerrainMeshSource::ROAM||(draw.mesh==NativeTerrainMeshSource::Composite&&draw.composite),"Original terrain mesh provenance is unsupported");
		Require(bool(draw.program.definition),"Original terrain draw has no retained source definition");
		ValidateNativeTerrainDefinition(*draw.program.definition,out.source->contextGeneration);
		ValidateNativeTerrainImages(draw.images,out.source->contextGeneration,out.source->sourceDrawFrame);
  }else if(draw.deferred)continue;
  const size_t count=mesh.indexed?mesh.indices.size():mesh.positions.size();
		auto original=preview89?std::shared_ptr<const OriginalProgram>(draw.program.Consumer(),preview89->original):
     std::dynamic_pointer_cast<const OriginalProgram>(draw.program.Consumer());
		Require(original&&original->factory==impl->factory,"Original terrain draw does not retain this genuine terrain library/PSO owner");
		Require(draw.border==original->profile.border&&draw.composite==original->profile.composite&&draw.deferred==original->profile.MRT(),
			"Original terrain submission selected a different border/forward/deferred program family");
		PreparedTerrainSource::Impl::Draw ready;ready.sequence=draw.sequence;ready.program=original;ready.world=draw.world;
		ready.polygon=PolygonMode(draw.world);
		Require(ready.polygon!=NativePolygonMode::Point,"Original terrain polygon points need their actual native raster implementation");
		Require(ready.polygon!=NativePolygonMode::Line||(draw.world.lineWidth==1&&!draw.world.lineStipple),
			"Original terrain wide/stippled polygon lines require their exact native raster implementation");
		Require(draw.world.colorWrite==draw.surface.colorWrite,"Original terrain captured color-write owners disagree");
		Require(std::isfinite(draw.world.offsetFactor)&&std::isfinite(draw.world.offsetUnits),"Original terrain polygon offset is nonfinite");
		auto camera=target.camera;
		if(draw.surface.viewport){const auto& viewport=*draw.surface.viewport;
			Require(viewport.width<=uint32_t(INT32_MAX)&&viewport.height<=uint32_t(INT32_MAX),"Original terrain viewport exceeds source GLsizei");
			camera.viewport={viewport.x,viewport.y,int32_t(viewport.width),int32_t(viewport.height)};}
  if(rasterMemo89)ready.raster=terrainlex89::MapRaster(camera,target.width,target.height,target.logicalWidth,target.logicalHeight,draw.surface.scissor,*rasterMemo89,viewportLex89&&!terrainlex89::viewportRejected.load(std::memory_order_relaxed),lex89);
  else ready.raster=effectstate::Viewport(camera,target.width,target.height,target.logicalWidth,target.logicalHeight,draw.surface.scissor);
		bool numericHit89=false,compact89=false;
  if(preview89){numericHit89=preview89->hit;compact89=preview89->compact;}
  else{
   const auto selection89=draw.program.Identity().selection;
  const bool possible89=out.arena89&&!draw.border&&!draw.composite&&draw.program.uniforms&&draw.program.uniforms->HasTexSquareOverride()&&
   draw.program.uniforms->PackedInt(NativeTerrainUniformSlot::texSquare,2)&&
   (selection89==NativeTerrainProgramSelection::ForwardStandard||selection89==NativeTerrainProgramSelection::ForwardAdvanced||selection89==NativeTerrainProgramSelection::DeferredAdvanced)&&
   !original->profile.fragment.empty()&&original->profile.fragment.size()<TerrainCPUImages89::Limit;
  numericHit89=possible89&&projection89.Matches(draw);
  compact89=possible89&&(numericHit89||TerrainCPUProjection89::UnitsDisjoint(*draw.program.uniforms,original->profile));
  
  }
  if(iblQA89){iblQA89->Compact(compact89);iblQA89->ExpectedIssue(bool(ready.raster)&&(!ready.world.cullEnabled||ready.world.cull!=NativeWorldCull::FrontAndBack));} // iblretfrag89
  if(out.arena89)Require(out.draws.size()<out.arena89->rows.size(),"Original terrain compact row exceeds actual source count");
  TerrainCPUImages89::List* row89=out.arena89?&out.arena89->rows[out.draws.size()]:nullptr;
  if(row89)row89->active=compact89;
  if(clean89.observe&&compact89){++clean89.row.candidateDraws;++clean89.row.arenaDraws;}
  const auto depthTime89=commonprep89::Now(commonProbe89&&commonProbe89->state);bool depthMatched89=false;
  bool depthHit89=false;
  if(compact89){
   ready.depth=depth89.Resolve(lease,draw.world,target.stencil,depthHit89,depthLexical89?&*depthLexical89:nullptr);depthMatched89=depthHit89;
   if(clean89.observe){if(depthHit89)++clean89.row.depthHits;else ++clean89.row.depthFirst;}
  }else{depth89.Reset();if(depthLexical89)depthLexical89->Reset();ready.depth=effectstate::Depth(lease,draw.world,target.stencil);if(clean89.observe)++clean89.row.depthStock;}
  if(commonProbe89&&commonProbe89->state){++commonProbe89->depthCalls;commonProbe89->depthMatch+=depthMatched89;commonProbe89->depthReuse+=depthLexical89&&depthLexical89->reused;commonProbe89->depthNS+=commonprep89::NS(depthTime89);}
  Uniform uniforms=preview89?plan89->base[preview89->uniform]:
   (numericHit89?projection89.Project(draw):DrawUniform(draw,original->profile,target,inverseMemo));
  if(preview89&&numericHit89)uniforms.texSquare=preview89->texSquare;
  if(clean89.observe){if(numericHit89)++clean89.row.numericHits;else{++clean89.row.numericStockBuilds;if(compact89)++clean89.row.numericGroupFirst;}}
  if(!preview89){if(!compact89)projection89.Reset();else if(!numericHit89)projection89.Establish(draw,original->profile,uniforms);}
  const auto& uniformSource=*draw.program.uniforms;
  TerrainCPUImageView89 images89{ready.images,out.arena89.get(),row89};
  auto append89=[&](CUSSourceImage&& image){
   if(compact89){row89->Add(out.arena89->Add(std::move(image)));if(clean89.observe)++clean89.row.arenaUnique;}
   else{terrainlex89::Push(ready.images,std::move(image),lex89,false);if(clean89.observe)++clean89.row.stockImages;}
  };
  auto shared89=[&](size_t i,bool fresh){
   Require(compact89&&row89&&out.arena89,"Certified terrain image left its actual compact source");
   row89->Add(i);if(clean89.observe){if(fresh)++clean89.row.arenaUnique;else ++clean89.row.arenaShares;}
  };

		std::array<std::optional<ImageKind>,NativeCUSTextureHistory::Units> activeUnitTypes{};
		bool boundedSplatInputs=original->normalSplat&&TerrainSplatSkipRequested();
		if(boundedSplatInputs){
			for(unsigned i=0;i<4;++i)boundedSplatInputs&=std::abs(uniforms.splatScales[i])<=1024.0f;
		}
   // Only exact original ground fragment ABI and current C6 source authority.
   const bool iblRetiredPacket89=terrainretired89::AdmitIBL(iblRetiredProduct89,iblArena89,bool(out.arena89),compact89,deferred,out.source->stage==NativeWorldDrawStage::TerrainReflection); // iblretfrag89
   const bool retiredPacket89=(retiredCommon89||iblRetiredPacket89)&&!draw.border&&!draw.composite&&!original->profile.fragment.empty()&&original->profile.fragment.size()<=16; // iblretfrag89
   std::optional<terrainretired89::Certs> retiredCerts89;
   if(retiredPacket89)retiredCerts89.emplace();
   bool retiredAlias89=false;
		auto resolve=[&](NativeTerrainUniformSlot slot,ImageKind kind,ImageUniform& parameters,bool vertex){
   if(iblQA89)iblQA89->Image(); // iblretfrag89
			const char* name=NativeTerrainUniformNames[size_t(slot)];
			const int32_t unit=preview89?preview89->unit[images89.size()+size_t(original->profile.composite)]:
    (compact89?projection89.Unit(uniformSource,slot,numericHit89):Int(uniformSource,slot,1).x);
   if(clean89.observe)++clean89.row.imageResolveCalls;
   RequireNamedTerrainInput(unit>=0&&uint32_t(unit)<NativeCUSTextureHistory::Units,"Original terrain sampler unit is outside observed source history: ",name);
			auto& unitType=activeUnitTypes[unsigned(unit)];
    if(retiredCerts89&&unitType)retiredAlias89=true; // No same-unit alias may reuse earlier lexical cert.
			Require(!unitType||*unitType==kind,"Original terrain active samplers of different GL types alias one source unit");
			unitType=kind;
			const auto sourceTarget=kind==ImageKind::Cube?NativeCUSTextureTarget::Cube:NativeCUSTextureTarget::Image2D;
			const bool splatNormal=slot>=NativeTerrainUniformSlot::splatDetailNormalTex1&&slot<=NativeTerrainUniformSlot::splatDetailNormalTex4;
   const auto& observedRow=draw.images.Units()[unsigned(unit)];
   const auto& observed=(*observedRow)[size_t(sourceTarget)];
			// Map/DNTS may bind only a prefix of the four GLSL sampler2D inputs.
			// OpenGL 4.6 compatibility section 11.1.3.5 specifies RGBA=(0,0,0,1)
			// for a lookup from incomplete storage. This is a return value, not
			// map data; source swizzle, LOD, and border state do not modify it.
			// Do not use this route for unobserved, written, or real bindings.
			if(splatNormal&&kind==ImageKind::Color2D&&observed.knowledge==NativeCUSBindingKnowledge::DefaultObject&&
				observed.defaultStorageKnownEmpty&&!observed.object) {
    if(transport89){(*transportMemo89)[unsigned(unit)].reset();transport89->Next(unsigned(unit));}

				NativeTextureSampling constantSampling;
				constantSampling.minFilter=constantSampling.magFilter=0x2600; // NEAREST; no mips
				constantSampling.wrapS=constantSampling.wrapT=constantSampling.wrapR=0x812F; // CLAMP_TO_EDGE
				CUSSourceImage image{
					.texture=impl->IncompleteSplatImage(lease),
					.sampler=resolveSampler89(constantSampling,false),
					.owner=impl->factory,
				};
				ImageParameters(parameters,constantSampling,image,vertex);
				boundedSplatInputs=false;
				const uint32_t bit=1u<<(size_t(slot)-size_t(NativeTerrainUniformSlot::splatDetailNormalTex1));
				if(!(impl->incompleteSplatReported&bit)) {
					impl->incompleteSplatReported|=bit;
					LOG_L(L_INFO,"[NativeTerrain] %s (unit %d): observed incomplete default DNTS returns RGBA 0,0,0,1",name,unit);
				}
				append89(std::move(image));
    return;
			}
			RequireNamedTerrainInput(observed.knowledge==NativeCUSBindingKnowledge::BoundObject&&observed.object,
				"Original terrain sampler lacks supported observed source storage: ",name);
   __unsafe_unretained id<MTLTexture> raw89=nil;
   const auto stock89=[&](ImageUniform& actualParameters,bool& actualBounded)->CUSSourceImage {
			const auto& binding=RequireNativeTerrainImage(draw.images,unsigned(unit),sourceTarget);
			const auto& sampling=binding.object->sampling;
			auto sampler=resolveSampler89(sampling,kind==ImageKind::Shadow);
			auto image=provider(lease,binding,unsigned(unit),sampler);
    raw89=image.texture;
			RequireNamedTerrainInput(image.texture&&image.sampler==sampler&&image.owner,
				"Original terrain source image lost its exact sampler or retained owner: ",name);
			// Common image providers may establish synchronous upload completion
			// while resolving an owner. Planned producers carry requireReadable;
			// that optional callback is enforced immediately before actual draws.
			RequireNamedTerrainInput(image.texture.textureType==(kind==ImageKind::Cube?MTLTextureTypeCube:MTLTextureType2D),
				"Original terrain source image has the wrong physical texture type: ",name);
			if(kind==ImageKind::Cube)Require(!image.depthImage&&!image.flipV,"Original terrain reflection cube requires its actual color-cube coordinate convention");
			if(kind==ImageKind::Shadow)Require(image.depthImage&&sampling.swizzle==std::array<unsigned,4>{0x1903,0x1904,0x1905,0x1906},
				"Original terrain shadow comparison has unsupported depth storage/swizzle");
			ImageParameters(actualParameters,sampling,image,vertex);
			lease.AddAllocation(image.texture);image.texture=MipView(lease,*binding.object,image.texture,reuse?&impl->mipViews:nullptr);
   {owner89::Call repeat89(&lease);
    // The exact original allocation was already successfully registered
    // before MipView. Every actual new/cached view is itself registered
    // inside MipView before return; the identity cannot change here.
    if(OmitTrailingMipRegistration89()&&image.texture){
     try{lease.ValidatePreparationMutation();repeat89.Omitted();}
     catch(...){lease.AddAllocation(image.texture);} // original guard/message
    }else lease.AddAllocation(image.texture);
   }
			if(actualBounded&&slot>=NativeTerrainUniformSlot::splatDetailNormalTex1&&slot<=NativeTerrainUniformSlot::splatDetailNormalTex4)
				actualBounded=BoundedTerrainSplatSample(image.texture.pixelFormat,image.depthImage,sampling);
    return image;
   };
   // Product-OFF/unscoped calls stay on the full current C5 path.
   CUSSourceImage image;
   size_t sharedIndex89=TerrainCPUImages89::NoIndex;bool sharedFresh89=false;
   if(!transport89){
    image=stock89(parameters,boundedSplatInputs);
   }else{
    auto& entry=(*transportMemo89)[unsigned(unit)];
    const uint64_t gen=transport89->generation[unsigned(unit)];
    if(entry&&(!entry->shadowLocal||compact89)&&entry->Match(observedRow,observed,unsigned(unit),slot,sourceTarget,kind,vertex,gen)) {
     lease.ValidatePreparationMutation();
     parameters=entry->parameters;
     if(clean89.observe)++clean89.row.c6Hits;
     if(iblQA89)iblQA89->C6(true); // iblretfrag89
     const auto& actual89=entry->Actual(out.arena89.get());
     if(compact89){
      if(entry->arenaIndex==TerrainCPUImages89::NoIndex){
       entry->arenaIndex=out.arena89->Add(actual89);sharedFresh89=true;
      }
      sharedIndex89=entry->arenaIndex;
     }else image=actual89;
     // Keep the actual per-draw conditional: false never becomes true.
     if(boundedSplatInputs&&splatNormal)
      boundedSplatInputs=BoundedTerrainSplatSample(actual89.texture.pixelFormat,actual89.depthImage,observed.object->sampling);
    }else{
     // Only this unit's current lexical original authority can establish a
     // new entry. Never preserve a candidate across a real different use.
     entry.reset();
     const bool advance=transport89->Next(unsigned(unit));
     if(clean89.observe)++clean89.row.c6Misses;
     if(iblQA89)iblQA89->C6(false); // iblretfrag89
     image=stock89(parameters,boundedSplatInputs);
     // Strict no-op gate: a real MipView allocation, dynamic/non-C5 provider
     // or uncertified callback never qualifies, even if its samples match.
     const bool noView=terraintransport89::NoView(raw89,image.texture);
     const bool certified=advance&&noView&&kind==ImageKind::Color2D&&sourceTarget==NativeCUSTextureTarget::Image2D&&
      transport89->Certified(lease,observed,unsigned(unit),image);
     const bool shadow89=localShadow89&&!certified&&advance&&noView&&compact89&&!vertex&&
       sourceTarget==NativeCUSTextureTarget::Image2D&&ProvenShadow89(observed,slot,kind,image,*transport89);
     if(certified||shadow89){
      lease.ValidatePreparationMutation();
      if(compact89){
       // Actual resolved immutable result moves once to this source's arena.
       // No extra provider call, and no reference into a movable container.
       sharedIndex89=out.arena89->Add(std::move(image));sharedFresh89=true;
       entry.emplace(TerrainTransportEntry89{observedRow,observed.object,unsigned(unit),slot,sourceTarget,kind,vertex,
        transport89->generation[unsigned(unit)],parameters,CUSSourceImage{},sharedIndex89,shadow89});
      }else try{
       entry.emplace(TerrainTransportEntry89{observedRow,observed.object,unsigned(unit),slot,sourceTarget,kind,vertex,
        transport89->generation[unsigned(unit)],parameters,image
       });
      }catch(const std::bad_alloc&){entry.reset();}
     }
    }
    if(retiredCerts89&&!vertex&&slot!=NativeTerrainUniformSlot::diffuseTex&&entry&&!entry->shadowLocal){
     const auto i=images89.size()-1;
     if(i<retiredCerts89->size()&&entry->generation)(*retiredCerts89)[i]={entry->generation,unsigned(unit)};
     else retiredAlias89=true;
    }
   }
   if(sharedIndex89!=TerrainCPUImages89::NoIndex)shared89(sharedIndex89,sharedFresh89);
   else append89(std::move(image));
  };
		const size_t fragmentOffset=original->profile.composite?0:1;
  if(reserveLex89&&!compact89&&original->profile.fragment.size()<=std::numeric_limits<size_t>::max()-fragmentOffset)
   terrainlex89::TryReserve(ready.images,fragmentOffset+original->profile.fragment.size(),lex89,false);
		if(fragmentOffset)resolve(NativeTerrainUniformSlot::heightMapTex,ImageKind::Color2D,uniforms.heightImage,true);
		SMFSamplerSelection211 sampling211(original->samplerSourceSupported211,original->normalSlot211,
			target.samples==1?original->shadowColorSlot211:-1);
		for(size_t slot=0;slot<original->profile.fragment.size();++slot){
			const auto& abi=original->profile.fragment[slot];
			resolve(abi.slot,abi.kind,uniforms.images[slot],false);
			// Inspect the exact transport already resolved for this upload. No
			// second sampler walk, owner census, or source-string work per draw.
			if(abi.kind==ImageKind::Color2D)sampling211.ObserveColor(uniforms.images[slot],unsigned(slot));
		}
		// Select the shader ABI from the same resolved images used below for
		// argument bindings. Unselected color/depth resources are not declared.
		if(clean89.observe)clean89.row.logicalImages+=images89.size();
  Require(images89.size()==fragmentOffset+original->profile.fragment.size(),"Original compact terrain logical image count differs");
  uint32_t imageDepthMask=fragmentOffset&&images89.front().depthImage?1u:0u;
		for(size_t slot=0;slot<original->profile.fragment.size();++slot)
			if(original->profile.fragment[slot].kind==ImageKind::Color2D&&images89[slot+fragmentOffset].depthImage)
				imageDepthMask|=uint32_t(1)<<(slot+1);
		const auto psoTime89=commonprep89::Now(commonProbe89&&commonProbe89->state);
  ready.pipeline=original->Pipeline(lease,target,draw.surface,imageDepthMask,validation,milliseconds,draw.world.combinedColorWrite,sampling211.Select(),boundedSplatInputs,psoLexical89?&*psoLexical89:nullptr);
  if(commonProbe89&&commonProbe89->state){++commonProbe89->psoCalls;commonProbe89->psoMatch+=psoLexical89&&psoLexical89->matched;commonProbe89->psoReuse+=psoLexical89&&psoLexical89->reused;commonProbe89->psoNS+=commonprep89::NS(psoTime89);}
		const auto uniformSlice=uniformBatch.Upload(&uniforms,sizeof(uniforms));
		ready.uniforms=uniformSlice.buffer;
  const NSUInteger fragmentTextures=original->profile.fragment.size()*2,fragmentSamplers=original->profile.fragment.size();
  std::optional<iblretfrag89::Tap> iblTapStore89; // iblretfrag89
  if(iblQA89){const unsigned iblTag89=iblActualArena89?unsigned(terrainretired89::RoleTag::IBLFace3):groundLex89?unsigned(terrainretired89::RoleTag::Ground):iblretfrag89::UnknownTag;iblTapStore89.emplace(iblQA89,draw.sequence,iblTag89,unsigned(fragmentSamplers),terrainretired89::Active(unsigned(fragmentSamplers),imageDepthMask>>1));} // iblretfrag89
  auto* iblTapPtr89=iblTapStore89?&*iblTapStore89:nullptr; // iblretfrag89
   if(retiredPacket89){
    terrainretired89::CurrentGroup* group=nullptr;bool groupFresh=false;
    // The exact C6 transport unit generation + actual profile/active
    // mask/ordered fragment ABI determines the current lexical signature.
    auto setup89=[&](const auto& logicalImages){
     if(retiredCerts89&&!retiredAlias89)group=retiredGroups89.Find(original.get(),unsigned(original->profile.fragment.size()),imageDepthMask>>1,
       *retiredCerts89,logicalImages,fragmentOffset,groupFresh,iblRetiredPacket89?unsigned(terrainretired89::RoleTag::IBLFace3):unsigned(terrainretired89::RoleTag::Ground)); // iblretfrag89
     auto identity=retiredIdentity89;identity.seq=draw.sequence;
     return impl->argumentPool.Fragment(lease,unsigned(original->profile.fragment.size()),imageDepthMask>>1,
      ready.uniforms.gpuAddress+uniformSlice.offset,logicalImages,fragmentOffset,group,out.argumentOwners,ready.retiredGroupStamp89,identity,nullptr,iblTapPtr89,iblTapPtr89?&ready.iblQA89Slot:nullptr); // iblretfrag89
    };
    ready.fragment=compact89?setup89(images89):setup89(ready.images);
    Require(ready.fragment!=nil,"Cannot create compact original terrain fragment argument table");
   }else{
		const auto ownerBeforeFragment89=out.argumentOwners.size();
		ready.fragment=reuseArguments?impl->argumentPool.AcquireShape(lease,2,fragmentTextures,fragmentSamplers,out.argumentOwners,nullptr,uint64_t(1)<<1,iblTapPtr89,iblTapPtr89?&ready.iblQA89Slot:nullptr):lazyDescriptorWitness::Direct(lease.Device(),2,fragmentTextures,fragmentSamplers,"terrain");Require(ready.fragment!=nil,"Cannot create compact original terrain fragment argument table"); // iblretfrag89
		owner89::RepeatedArgumentRetain(lease,ready.fragment,out.argumentOwners,ownerBeforeFragment89,reuseArguments);const auto uniformAddress89=ready.uniforms.gpuAddress+uniformSlice.offset;[ready.fragment setAddress:uniformAddress89 atIndex:1];if(iblTapPtr89)iblTapPtr89->Uniform(uniformAddress89); // iblretfrag89
		for(size_t slot=0;slot<original->profile.fragment.size();++slot){const auto& image=images89[slot+fragmentOffset];const auto kind=original->profile.fragment[slot].kind;
			const auto textureSlot=slot*2+(kind==ImageKind::Color2D&&image.depthImage?1:0);
			[ready.fragment setTexture:image.texture.gpuResourceID atIndex:textureSlot];[ready.fragment setSamplerState:image.sampler.gpuResourceID atIndex:slot];if(iblTapPtr89){iblTapPtr89->SetT(unsigned(textureSlot));iblTapPtr89->SetS(unsigned(slot));}} // iblretfrag89
   }
  if(iblTapPtr89){iblTapPtr89->Finish(iblretfrag89::Ptr(ready.fragment));ready.iblQA89Packet=iblTapPtr89->ordinal;if(ready.iblQA89Slot)ready.iblQA89Slot->QAInstall89(iblTapPtr89->Current());else if(reuseArguments)iblretfrag89::Fail(iblQA89->row,iblretfrag89::Packet(ready.iblQA89Packet));} // iblretfrag89
  if(out.uniformPayload89)out.uniformPayload89->Bind(out.draws.size(),ready.uniforms,uniformSlice.offset,ready.fragment,2,1,ready.uniforms.gpuAddress+uniformSlice.offset);
		static_assert(sizeof(std::array<float,3>)==12&&sizeof(std::array<uint8_t,4>)==4);
		ready.indexed=mesh.indexed;ready.count=uint32_t(count);
		const auto geometry=impl->geometryCache.Acquire(lease,{draw.squareX,draw.squareZ,unsigned(draw.mesh),draw.border},mesh,draw.meshSnapshot);
		ready.positions=geometry.positions;
		Require(ready.positions!=nil,"Cannot retain original terrain position stream");lease.AddAllocation(ready.positions);
		if(draw.border){
			ready.colors=geometry.colors;
			Require(ready.colors!=nil,"Cannot retain original border normalized UByte color stream");lease.AddAllocation(ready.colors);
		}
		if(mesh.indexed){
			ready.indices=geometry.indices;
			Require(ready.indices!=nil,"Cannot retain original terrain index order");lease.AddAllocation(ready.indices);
		}
		const NSUInteger vertexBuffers=draw.border?3:2,vertexTextures=fragmentOffset?2:0,vertexSamplers=fragmentOffset?1:0;
		const auto ownerBeforeVertex89=out.argumentOwners.size();
		ready.vertex=reuseArguments?impl->argumentPool.AcquireShape(lease,vertexBuffers,vertexTextures,vertexSamplers,out.argumentOwners,nullptr,draw.border?7u:3u):lazyDescriptorWitness::Direct(lease.Device(),vertexBuffers,vertexTextures,vertexSamplers,"terrain");Require(ready.vertex!=nil,"Cannot create original terrain vertex argument table");owner89::RepeatedArgumentRetain(lease,ready.vertex,out.argumentOwners,ownerBeforeVertex89,reuseArguments);
		[ready.vertex setAddress:ready.positions.gpuAddress atIndex:0];[ready.vertex setAddress:ready.uniforms.gpuAddress+uniformSlice.offset atIndex:1];
  if(out.uniformPayload89)out.uniformPayload89->Bind(out.draws.size(),ready.uniforms,uniformSlice.offset,ready.vertex,1,1,ready.uniforms.gpuAddress+uniformSlice.offset);
		if(draw.border)[ready.vertex setAddress:ready.colors.gpuAddress atIndex:2];
		if(fragmentOffset){const auto& height=images89.front();[ready.vertex setTexture:height.texture.gpuResourceID atIndex:height.depthImage?1:0];[ready.vertex setSamplerState:height.sampler.gpuResourceID atIndex:0];}
  if(out.IBLObserving89())out.WitnessIBLDraw89(ready,images89,draw,compact89,numericHit89,depthHit89,uniformSlice.offset);
  if(out.uniformShadowRead89)out.WitnessUniformShadowRead89(out.draws.size(),ready,images89,draw,fragmentOffset);
		terrainlex89::Push(out.draws,std::move(ready),lex89,true);
	}
 // All image vectors are now final. Census allocation failure aborts Prepare;
 // neither GPU phase can observe a partially built first-owner roster.
 const auto firstTime89=commonprep89::Now(commonProbe89&&commonProbe89->owner);
 const auto rosterStart89=lex89.Now();
 bool firstHash89=false,highRoster89=false,highAttempt89=false;
 if(out.arena89&&rosterLex89){
  highAttempt89=true;highRoster89=terrainlex89::HighWaterRoster(out);
  if(!highRoster89)out.firstOwners.clear();
 }
 if(!out.arena89)out.firstOwners=BuildTerrainOwnerRoster(out.draws);
 if(out.arena89&&!firstHash89&&!highRoster89){
  std::set<const void*> seen;
  for(size_t draw=0;draw<out.draws.size();++draw){const auto view=out.Images(draw);for(size_t image=0;image<view.size();++image)
   if(seen.insert(view[image].owner.get()).second)out.firstOwners.emplace_back(draw,image);}
 }
 if(lex89.active){lex89.rosterNS=lex89.Elapsed(rosterStart89);lex89.rosterUsed=highRoster89;lex89.rosterFallback=highAttempt89&&!highRoster89;lex89.rosterOwners=out.firstOwners.size();terrainlex89::RosterOracle(out,lex89);}
 if(commonProbe89&&commonProbe89->owner){commonProbe89->firstNS=commonprep89::NS(firstTime89);commonProbe89->firstMode=out.arena89?(firstHash89?1:(false&&!iblArena89?2:0)):3;commonProbe89->firstOwners=out.firstOwners.size();for(size_t n=0;n<out.draws.size();++n)commonProbe89->firstImages+=out.Images(n).size();}
 clean89.Prepared(out.draws.size(),out.firstOwners.size(),out.arena89?out.arena89->storage.size():0);
 if(commonProbe89)commonProbe89->Report(out.draws.size());
 ownerScope89.Finish(out.draws.size());
 lex89.Finish(out.draws.size());
 out.PublishIBLOptic89(lease,target);
 if(iblQA89)iblQA89->Finish(out.draws.size()); // iblretfrag89
 return prepared;
}
} // namespace rendering::metal4
