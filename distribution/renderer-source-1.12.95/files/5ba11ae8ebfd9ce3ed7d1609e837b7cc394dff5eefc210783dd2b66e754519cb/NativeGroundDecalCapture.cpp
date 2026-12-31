#include "PayloadJournal95.h"
#include "DriverBank89.h"
#include "GroundDecalCaptureObserver89.h" // chargedcapture89
#include <optional> // chargedcapture89
/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "NativeGroundDecalCapture.h"
#include "Rendering/Env/Decals/GroundDecal.h"
#include "Rendering/Env/Decals/GroundDecalHandler.h"
#include "Game/Camera.h"
#include "Map/ReadMap.h"
#include "Rendering/Common/UpdateList.h"
#include "Rendering/Env/SunLighting.h"
#include "Rendering/Env/WaterRendering.h"
#include "Rendering/Env/SkyLight.h"
#include "Rendering/Env/ISky.h"
#include "Rendering/GlobalRendering.h"
#include "Rendering/ShadowHandler.h"
#include "Rendering/Textures/Bitmap.h"
#include "Sim/Misc/GlobalSynced.h"
#include "System/Exceptions.h"
#include "System/FileSystem/FileSystem.h"
#include <cstring>
#include <limits>
#include <type_traits>

#include "DecalDriver89.h"
#include "DriverExactType89.h"
#include "OriginalTypeSource89.h"
#include "DecalCapacityChecked89.h"
#include <new>
#include "DriverMake89.inc"

namespace rendering {
namespace {
NativeGroundDecalImageProvider imageProvider;
std::atomic<uint64_t> nextRevision{1};
void Check(bool value, const char* message) { if (!value) throw content_error(message); }
}
void SetNativeGroundDecalImageProvider(NativeGroundDecalImageProvider provider) { imageProvider = std::move(provider); }
bool NativeGroundDecalReady() noexcept { return IsNativeGroundDecalConsumerAvailable() && bool(imageProvider); }
uint64_t NextNativeGroundDecalResourceRevision()
{
	const uint64_t value = nextRevision.fetch_add(1, std::memory_order_relaxed);
	Check(value != 0, "Original ground decal resource revision exhausted");
	return value;
}
std::shared_ptr<const WorldTexture> CaptureNativeGroundDecalBitmap(const CBitmap& image, const std::string& path)
{
	Check(!image.Empty() && !image.compressed && image.channels == 4 && image.dataType == 0x1401 && image.xsize > 0 && image.ysize > 0,
		"Original ground decal bitmap is not decoded RGBA8");
	const size_t width = image.xsize, height = image.ysize;
	Check(width <= 16384 && height <= 16384 && width * height * 4 <= size_t(std::numeric_limits<int32_t>::max()),
		"Original ground decal bitmap dimensions exceed valid payload arithmetic");
	const size_t count = width * height * 4;
	Check(image.GetRawMem() && image.GetMemSize() == count, "Original ground decal bitmap payload extent differs");
	auto output = std::make_shared<WorldTexture>(); output->sourcePath = path;
	WorldTextureMip mip{uint32_t(width), uint32_t(height), width * 4, {}};
	mip.bytes.assign(image.GetRawMem(), image.GetRawMem() + count);
	output->mips.push_back(std::move(mip));
	// Original atlas renders every output mip from source LOD0. No source mip
	// generation is needed by this consumer, and processed BMP alpha is kept.
	return output;
}
std::shared_ptr<const WorldTexture> CaptureNativeGroundDecalImage(const CBitmap& bitmap, const std::string& resolvedPath)
{
	if (FileSystem::GetExtensionLowerCase(resolvedPath) != "dds")
		return CaptureNativeGroundDecalBitmap(bitmap, resolvedPath);
	Check(NativeGroundDecalReady(), "Original ground decal DDS image provider unavailable");
	auto output = imageProvider(resolvedPath);
	Check(output && !output->mips.empty(), "Original ground decal DDS image is missing");
	return output; // Actual original decoder bytes; never HEADLESS CBitmap's dummy.
}

static_assert(std::is_trivially_copyable_v<GroundDecal> && std::is_trivially_copyable_v<NativeGroundDecalInstance>);
static_assert(sizeof(GroundDecal) == sizeof(NativeGroundDecalInstance));
#define CHECK_ATTRIBUTE(source, target) static_assert(offsetof(GroundDecal, source) == offsetof(NativeGroundDecalInstance, target))
CHECK_ATTRIBUTE(refHeight, forcedHeight); CHECK_ATTRIBUTE(posTL, posT); CHECK_ATTRIBUTE(posBR, posB);
CHECK_ATTRIBUTE(texMainOffsets, uvMain); CHECK_ATTRIBUTE(texNormOffsets, uvNorm);
CHECK_ATTRIBUTE(alpha, createParams1); CHECK_ATTRIBUTE(rot, createParams2); CHECK_ATTRIBUTE(createFrameMin, createParams3);
CHECK_ATTRIBUTE(forcedNormal, createParams4); CHECK_ATTRIBUTE(infoRep, createParams5); CHECK_ATTRIBUTE(userDefined, userDefined);
#undef CHECK_ATTRIBUTE

std::shared_ptr<const NativeGroundDecalInstances> NativeGroundDecalInstanceCapture::Capture(std::span<const GroundDecal> rows, UpdateList& updates)
{
 namespace cd89=rendering::metal4::chargeddirect89; // chargedcapture89
 namespace ca89=cd89::capture; // chargedcapture89
 std::optional<ca89::Observation> captureObsStore89; // chargedcapture89
 if(cd89::QA()&&gs&&globalRendering){auto d89=uint64_t(globalRendering->drawFrame),s89=uint64_t(gs->frameNum);if(s89>=295&&s89<=325)captureObsStore89.emplace(d89,s89);else ca89::Close(d89,s89);} // chargedcapture89
 auto* captureObs89=captureObsStore89&&bool(*captureObsStore89)?&*captureObsStore89:nullptr; // chargedcapture89
	Check(rows.size() == updates.Size(), "Original ground decal dirty flags differ from instance count");
	const auto previous=decaldriver89::Rows(snapshot);
 const bool replace=!snapshot || previous.size()!=rows.size();
 const bool payloadEnabled=payload95::Enabled();
 auto& journal=payload95::journal;
 const auto proof=(payloadEnabled&&groundDecals)?payload95::Match(this,&groundDecals->GetAllDecals(),rows.data(),rows.size()):payload95::SourceStamp{};
 const auto previousRevision=snapshot?snapshot->revision:0;

 if(captureObs89)captureObs89->SetPrior(snapshot,rows.size(),replace); // chargedcapture89
	if (!replace && !updates.NeedUpdate()) {
 if(payloadEnabled&&(!proof.Valid()||!journal.prior.Valid()||proof.epoch!=journal.prior.epoch||proof.key!=journal.prior.key||proof.raw!=journal.prior.raw)) journal.Reset();
 return snapshot;
 }
 if(captureObs89)captureObs89->changed=1; // chargedcapture89
	std::byte* writable=nullptr;
 const bool measure=driverbank89::Stats()&&decaldriver89::Enabled();
 driverbank89::sample={};
 if(decaldriver89::Enabled()&&driverbank89::Budget()&&groundDecals){
  const auto& live=groundDecals->GetAllDecals();
  if(live.size()==rows.size()&&live.data()==rows.data())driverbank89::sample.certified=live.capacity();
 }
 auto t0=measure?driverbank89::Time():0;
 if(captureObs89){cd89::brokerFacts={};captureObs89->make_begin_ns=ca89::Now();} // chargedcapture89
 auto output=decaldriver89::Make(rows.size(),globalRendering?std::max(globalRendering->msaaLevel,1):1,writable);
 if(captureObs89)captureObs89->MakeDone(writable!=nullptr); // chargedcapture89
 auto t1=measure?driverbank89::Time():0;
 if(captureObs89)captureObs89->object_begin_ns=ca89::Now(); // chargedcapture89
 if(!output)output=std::make_shared<NativeGroundDecalInstances>();
 auto& values=output->values;
 if(captureObs89){captureObs89->object_end_ns=ca89::Now();captureObs89->VectorBegin();} // chargedcapture89
 if(replace){if(!writable)values.resize(rows.size());}
 else if(!writable && !decaldriver89::Owner(snapshot)){values=snapshot->values;}
 else if(!writable){values.resize(rows.size());}
 if(captureObs89){captureObs89->vector_end_ns=ca89::Now();captureObs89->metadata_begin_ns=ca89::Now();} // chargedcapture89
 auto* dst=writable?writable:std::as_writable_bytes(std::span(values)).data();
 const auto* typeMeta=driverexacttype89::Enabled()&&writable?driverexacttype89::Meta(output):nullptr;
 const auto oldType=typeMeta?driverexacttype89::Get(snapshot):driverexacttype89::Evidence{};
 driverexacttype89::Result typed;
 // Only a currently scoped, exact native producer can certify the live type
 // descriptor. This has NO bearing on byte copies or dirty payload semantics.
 const auto* sourceProof=(typeMeta&&replace&&groundDecals)?originaltypesource89::Match(this,&groundDecals->GetAllDecals(),rows.data(),rows.size()):nullptr;
 if(captureObs89){captureObs89->metadata_end_ns=ca89::Now();captureObs89->type_meta=typeMeta!=nullptr;captureObs89->CopyBegin();} // chargedcapture89


 payload95::Edge edge;
 bool continuation=false,partial=false;
 size_t payloadWritten=0;
 const auto start95=(payloadEnabled&&payload95::Stats())?driverbank89::Time():0;
 const auto& bank95=driverbank89::sample;
 if(payloadEnabled&&replace&&journal.Chain(proof,previousRevision,previous.size())){
  edge.parent=previousRevision;edge.epoch=proof.epoch;edge.oldRows=previous.size();edge.newRows=rows.size();edge.good=true;
  // Retained-row ranges and the complete appended suffix. Reject malformed ranges;
  // this is the same dirty list as stock, from the independently scoped producer.
  for(auto range=updates.GetNext();range&&edge.good;range=updates.GetNext(range)){
   const auto [off,n]=updates.GetOffsetAndSize(*range);
   if(off>rows.size()||n>rows.size()-off){edge.good=false;break;}
   if(off<edge.oldRows)edge.good=edge.Add(off,std::min(n,edge.oldRows-off));
  }
  if(edge.good)edge.good=edge.Add(edge.oldRows,edge.newRows-edge.oldRows);
  continuation=edge.good;
 }
 // Only authenticated charged retired slots with an actual previous publication stamp.
 // Type-evidence fast path is retained exactly; all other type routes use stock full copy.
 bool oracleBad=false;
 if(continuation&&writable&&bank95.route==2&&bank95.oldIssued&&bank95.oldIssued==bank95.oldDone&&
    (!typeMeta||(sourceProof&&sourceProof->ev.known&&
        (sourceProof->ev.row==driverexacttype89::All||(sourceProof->ev.row<rows.size()&&!driverexacttype89::Core::Track(rows.data(),sourceProof->ev.row)))))){
  if(const auto* old=journal.Find(bank95.serial,bank95.uses,bank95.slot,bank95.cap,proof.epoch)){
   partial=journal.Replay(*old,edge,std::as_bytes(rows).data(),dst,payloadWritten);
   if(partial&&!payload95::provider.Current(proof)){partial=false;continuation=false;}
   if(partial&&payload95::Oracle()&&std::memcmp(dst,rows.data(),rows.size_bytes())!=0){
    oracleBad=true;partial=false;continuation=false;
    payload95::Note(proof.key,proof.vec,false,true);
   }
  }
 }
 if(replace){
  if(captureObs89)captureObs89->full_bytes=rows.size_bytes(); // chargedcapture89
  if(!rows.empty()){
   if(sourceProof&&sourceProof->ev.known&&
     (sourceProof->ev.row==driverexacttype89::All||(sourceProof->ev.row<rows.size()&&!driverexacttype89::Core::Track(rows.data(),sourceProof->ev.row)))){
    // Actual type mutations are certified at the original handler, so keep the
    // original single full memcpy; never omit payload writes. Mixed is also
    // directly witnessed from the live bytes before the synchronous copy.
    if(!partial) std::memcpy(dst,rows.data(),rows.size_bytes());typed.ev=sourceProof->ev;typed.route=5;
    typed.scanned=typed.ev.row==driverexacttype89::All?0:1;
   }else if(typeMeta)typed=driverexacttype89::Core::CopyAll(dst,rows.data(),rows.size(),oldType);
   else if(!partial) std::memcpy(dst,rows.data(),rows.size_bytes());
  }
  if(captureObs89)captureObs89->full_ns=ca89::Now()-captureObs89->copy_begin_ns; // chargedcapture89
 }else{
  if(typeMeta)typed=driverexacttype89::Core::SameBegin(oldType);
  const auto cloneT89=captureObs89?ca89::Now():0; // chargedcapture89
  if(writable||decaldriver89::Owner(snapshot))std::memcpy(dst,previous.data(),previous.size_bytes());
  if(captureObs89){if(writable||captureObs89->prior.driver){captureObs89->clone_bytes=previous.size_bytes();captureObs89->clone_ns=ca89::Now()-cloneT89;}captureObs89->dirty_begin_ns=ca89::Now();} // chargedcapture89
  for(auto range=updates.GetNext();range;range=updates.GetNext(range)){
   const auto [off,n]=updates.GetOffsetAndSize(*range);
   Check(off<=rows.size()&&n<=rows.size()-off,"Original ground decal dirty range exceeds instances");
   if(n)std::memcpy(dst+off*sizeof(GroundDecal),rows.data()+off,n*sizeof(GroundDecal));
   if(typeMeta)driverexacttype89::Core::Dirty(typed,dst,off,n);
   if(captureObs89)captureObs89->Span(off,n,dst,rows.data(),previous); // chargedcapture89
  }
  if(captureObs89)captureObs89->dirty_end_ns=ca89::Now(); // chargedcapture89
  if(typeMeta)driverexacttype89::Core::SameEnd(typed,dst,rows.size(),oldType);
 }
 if(captureObs89){captureObs89->copy_end_ns=ca89::Now();captureObs89->last_write_ns=captureObs89->copy_end_ns;captureObs89->revalidate_begin_ns=ca89::Now();} // chargedcapture89
 // Revalidate the exact source descriptor *after* the actual memcpy.
 // A concurrent or reentrant event cannot authorize publication of a stale
 // type proof. The private copied bytes still support a complete fallback.
 if(typed.route==5){
  auto* bank=originaltypesource89::Bank();
  if(!sourceProof||!bank||!bank->Current(*sourceProof)){
   typed.ev=driverexacttype89::Core::Scan(dst,0,rows.size(),typed.scanned);typed.route=4;
  }
 }
 if(captureObs89){captureObs89->revalidate_end_ns=ca89::Now();captureObs89->type_route=typed.route;captureObs89->type_known=typed.ev.known;captureObs89->type_all=typed.ev.known&&typed.ev.row==driverexacttype89::All;captureObs89->type_scanned=typed.scanned;captureObs89->OracleFinish(dst,rows.data(),previous);} // chargedcapture89
 const auto t2=measure?driverbank89::Time():0;
 // An independent QA comparison to the actual game producer, not the buffer itself.
 if(writable&&decaldriver89::QA()&&!rows.empty()){
  Check(!std::memcmp(rows.data(),dst,rows.size_bytes()),"Driver89 producer bytes differ from immutable snapshot");
  // QA only. Full independent oracle taken from GAME rows before publication.
  static uint32_t used=0;static std::weak_ptr<const NativeGroundDecalInstances> last;
  const auto f=gs->frameNum;
  const bool typedMixed=typeMeta&&driverexacttype89::QA()&&typed.ev.known&&typed.ev.row!=driverexacttype89::All;
  const bool typedRestored=typeMeta&&driverexacttype89::QA()&&typed.ev.known&&typed.ev.row==driverexacttype89::All;
  const int band=typedMixed&&f>=850&&f<=960&&!(used&(1u<<8))?8:typedRestored&&f>=1202&&(used&(1u<<8))&&!(used&(1u<<9))?9:driverbank89::sample.route==2&&f>=610&&f<=800&&!(used&(1u<<6))?6:driverbank89::sample.route==2&&f>=1202&&!(used&(1u<<7))?7:f>=1350?5:f>=1215?4:f>=1201?3:f>=1190?2:f>=1015?1:0;
  if(rows.size()>=2&&rows.size_bytes()<=400u*1024u*1024u&&!(used&(1u<<band))&&last.expired()){
   values.resize(rows.size());std::memcpy(values.data(),rows.data(),rows.size_bytes());
   used|=1u<<band;last=output;
  }
 }
 if(captureObs89)captureObs89->seal_begin_ns=ca89::Now(); // chargedcapture89
 output->revision = NextNativeGroundDecalResourceRevision();
 if(typeMeta){
  const bool sealed=driverexacttype89::Seal(output,typeMeta,typed.ev);
  // A source epoch invalidated by mutable exposure, GC or missing append can
  // be seeded from this *full live raw* copy. Same-size prior+dirty never seeds.
  bool seeded=false;
  if(sealed&&sourceProof&&typed.route!=5)seeded=originaltypesource89::Seed(*sourceProof,typed.ev);
  if(driverexacttype89::QA()&&originaltypesource89::Enabled())
   std::fprintf(stderr,"[DriverOriginalType89] f=%d rev=%llu n=%zu epoch=%llu seq=%llu stamp=%d sourceKnown=%d fast=%d reseed=%d replace=%d\n",gs->frameNum,(unsigned long long)output->revision,rows.size(),(unsigned long long)(sourceProof?sourceProof->epoch:0),(unsigned long long)(sourceProof?sourceProof->seq:0),int(bool(sourceProof)),int(sourceProof&&sourceProof->ev.known),int(typed.route==5),int(seeded),int(replace));

  if(driverexacttype89::QA()){
   size_t fullScanned=0;const auto full=driverexacttype89::Core::Scan(dst,0,rows.size(),fullScanned);
   const bool exact=sealed&&typed.ev.known&&((typed.ev.row==driverexacttype89::All)==(full.row==driverexacttype89::All));
   Check(exact,"Driver exact source type differs from original complete predicate");
   std::fprintf(stderr,"[DriverExactType89Source] f=%d rev=%llu n=%zu route=%u scanned=%zu known=%d all=%d fullAll=%d witness=%zu exact=%d\n",gs->frameNum,(unsigned long long)output->revision,rows.size(),typed.route,typed.scanned,int(sealed),int(typed.ev.row==driverexacttype89::All),int(full.row==driverexacttype89::All),typed.ev.row,int(exact));
  }
 }

 if(measure&&rows.size_bytes()>64u*1024u*1024u){auto& d=driverbank89::sample;
  std::fprintf(stderr,"[Driver89Cost] f=%d rev=%llu n=%zu logical=%zu cap=%zu serial=%llu uses=%llu oldIssued=%llu oldDone=%llu route=%d apiNs=%llu makeNs=%llu fillNs=%llu charged=%zu slot=%llu\n",gs->frameNum,(unsigned long long)output->revision,rows.size(),rows.size_bytes(),d.cap,(unsigned long long)d.serial,(unsigned long long)d.uses,(unsigned long long)d.oldIssued,(unsigned long long)d.oldDone,d.route,(unsigned long long)d.apiNS,(unsigned long long)(t1-t0),(unsigned long long)(t2-t1),driverbank89::charged.load(),(unsigned long long)d.slot);}
 
 if(payloadEnabled){
  const bool certified=replace&&!oracleBad&&proof.Valid()&&payload95::provider.Current(proof);
  if(certified){
   journal.Publish(proof,output->revision,edge,continuation);
   if(writable&&(bank95.route==1||bank95.route==2)&&bank95.serial&&bank95.slot)
    journal.Stamp({bank95.serial,bank95.uses,bank95.slot,output->revision,proof.epoch,rows.size(),bank95.cap});
  }else journal.Reset();
  if(payload95::Stats()&&gs&&gs->frameNum>=455&&gs->frameNum<=675)
   std::fprintf(stderr,"[PayloadJournal95] f=%d rows=%zu prev=%zu route=%d valid=%d chain=%d partial=%d oracleBad=%d bytes=%zu wrote=%zu spans=%zu epoch=%llu serial=%llu use=%llu ns=%llu\n",
    gs->frameNum,rows.size(),previous.size(),bank95.route,int(certified),int(continuation),int(partial),int(oracleBad),rows.size_bytes(),partial?payloadWritten:rows.size_bytes(),edge.count,(unsigned long long)proof.epoch,(unsigned long long)bank95.serial,(unsigned long long)bank95.uses,(unsigned long long)(driverbank89::Time()-start95));
 }
 if(captureObs89){captureObs89->seal_end_ns=ca89::Now();captureObs89->publish_begin_ns=ca89::Now();} // chargedcapture89
	snapshot = output;
 if(captureObs89){captureObs89->publish_end_ns=ca89::Now();captureObs89->reset_begin_ns=ca89::Now();} // chargedcapture89
	updates.ResetNeedUpdateAll(); // The immutable upload revision now owns every dirty byte.
 if(captureObs89){captureObs89->reset_end_ns=ca89::Now();captureObs89->Finish(output);} // chargedcapture89
	return snapshot;
}

std::shared_ptr<const NativeGroundDecalFrame> CaptureNativeGroundDecalState(
	std::shared_ptr<const NativeGroundDecalAtlas> atlas, std::shared_ptr<const NativeGroundDecalInstances> instances, bool highQuality)
{
	Check(NativeGroundDecalReady(), "Original ground decal producer outlived its paired consumer");
	auto frame = std::make_shared<NativeGroundDecalFrame>();
	frame->atlas = std::move(atlas); frame->instances = std::move(instances);
	frame->sourceDrawFrame = globalRendering->drawFrame;
	frame->viewProjection = std::to_array(camera->GetViewProjectionMatrix().m);
	frame->inverseViewProjection = std::to_array(camera->GetViewProjectionMatrixInverse().m);
	frame->zeroToOneDepth = globalRendering->supportClipSpaceControl;
	frame->viewport = {globalRendering->viewPosX, globalRendering->viewPosY, globalRendering->viewSizeX, globalRendering->viewSizeY};
	frame->mapDims = {float(mapDims.mapx * SQUARE_SIZE), float(mapDims.mapy * SQUARE_SIZE), 1.f / (mapDims.mapx * SQUARE_SIZE), 1.f / (mapDims.mapy * SQUARE_SIZE)};
	frame->mapDimsPO2 = {float(mapDims.pwr2mapx * SQUARE_SIZE), float(mapDims.pwr2mapy * SQUARE_SIZE), 1.f / (mapDims.pwr2mapx * SQUARE_SIZE), 1.f / (mapDims.pwr2mapy * SQUARE_SIZE)};
	const auto& ambient = sunLighting->groundAmbientColor;
	frame->groundAmbient = {ambient.x, ambient.y, ambient.z, sunLighting->groundShadowDensity};
	auto xyz = [](const auto& v) { return WorldVector3{v.x, v.y, v.z}; };
	frame->groundDiffuse = xyz(sunLighting->groundDiffuseColor);
	frame->sunDirection = xyz(ISky::GetSky()->GetLight()->GetLightDir());
	frame->shadows = shadowHandler.ShadowsLoaded();
	frame->shadow = std::to_array(CMatrix44f::Identity().m);
	if (frame->shadows) std::copy_n(shadowHandler.GetShadowMatrixRaw(), 16, frame->shadow.begin());
	frame->waterAbsorption = readMap->HasVisibleWater();
	if (frame->waterAbsorption) {
		frame->waterMin = xyz(waterRendering->minColor); frame->waterBase = xyz(waterRendering->baseColor); frame->waterAbsorb = xyz(waterRendering->absorb);
	}
	frame->adjustedFrame = std::max(gs->frameNum, 0) + globalRendering->timeOffset;
	frame->highQuality = highQuality;
	frame->sampleCount = std::max(globalRendering->msaaLevel, 1);
	ValidateNativeGroundDecalFrame(*frame);
	return frame;
}
std::shared_ptr<const NativeGroundDecalFrame> CaptureNativeGroundDecals()
{
	if (!globalRendering->drawGround || !IGroundDecalDrawer::GetDrawDecals()) return {};
	auto* handler = dynamic_cast<CGroundDecalHandler*>(groundDecals);
	Check(handler != nullptr, "Original ground decal enabled without its original handler");
	return handler->CaptureNativeFrame();
}
}
