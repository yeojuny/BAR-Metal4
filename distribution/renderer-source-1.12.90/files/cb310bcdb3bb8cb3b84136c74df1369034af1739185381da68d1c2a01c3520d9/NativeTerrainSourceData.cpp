/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "NativeTerrainSourceData.h"
#include "TerrainRowAddress89.h"
#include "WorldFrameData.h"
#include "NativeSMFTextureData.h"
#include <cmath>
#include <set>
#include <stdexcept>
#include <array>
#include <cstdlib>
#include <cstring>
#include <type_traits>
#include <bit>
#include <atomic>
#include <chrono>
#include "System/Log/ILog.h"
#include "NativeCPUPhaseTrace.h"

namespace rendering {
namespace {
void Check(bool valid,const char* why){if(!valid)throw std::runtime_error(why);}
size_t Target(NativeCUSTextureTarget value){
	Check(value<NativeCUSTextureTarget::Count,"Original terrain texture target is invalid");return size_t(value);
}
void Object(const NativeCUSTextureObject& value,uint64_t context,NativeCUSTextureTarget target){
	Check(value.contextGeneration==context&&value.identity&&value.name&&value.version&&value.target==target&&!value.source.empty(),
		"Original terrain texture identity/lifetime differs");
	ValidateNativeTerrainSampling(value.sampling);
	if(value.backing)Check(value.backing->storageGeneration&&value.backing->contentVersion,
		"Original terrain backing has no immutable storage/content generation");
	if(value.image)Check(!value.image->mips.empty()&&value.image->mips.front().width==value.allocation.width&&
		value.image->mips.front().height==value.allocation.height&&value.image->mips.size()<=value.allocation.levels,
		"Original terrain retained image differs from its actual allocation");
}
}
// Original source capture repeats definition syntax checks at every uniform
// publication and square. Memoize only a successful complete identity proof;
// all live consumer checks below still run. No publication or GPU owner is held.
namespace {
bool TerrainDefinition232(){
 static const bool enabled=[] {const auto* p=std::getenv("BAR_NATIVE_TERRAIN_DEFINITION232");return p&&std::strcmp(p,"1")==0;}();return enabled;
}
struct TerrainDefinitionProof232 {
 NativeTerrainProgramIdentity identity;
 std::weak_ptr<const NativeTerrainProgramConsumer> owner;
 const NativeTerrainProgramConsumer* pointer=nullptr;
 uint64_t context=0,library=0;
};
struct TerrainDefinitionCache232 {std::array<TerrainDefinitionProof232,16> entries;size_t next=0;};
TerrainDefinitionCache232& DefinitionCache232(){static thread_local TerrainDefinitionCache232 cache;return cache;}
bool ReuseDefinition232(const NativeTerrainProgramIdentity& identity,
 const std::shared_ptr<const NativeTerrainProgramConsumer>& owner,uint64_t context){
 if(!owner||!context||owner->ContextGeneration()!=context)return false;
 const auto library=owner->LibraryGeneration();if(!library)return false;
 for(const auto& entry:DefinitionCache232().entries)
  if(entry.pointer==owner.get()&&entry.context==context&&entry.library==library&&
   !entry.owner.owner_before(owner)&&!owner.owner_before(entry.owner)&&entry.identity==identity)return true;
 return false;
}
void RememberDefinition232(const NativeTerrainProgramIdentity& identity,
 const std::shared_ptr<const NativeTerrainProgramConsumer>& owner,uint64_t context){
 // Build the potentially allocating value first. Failure must not damage a
 // previous certificate. The slot commit is explicitly nonthrowing.
 static_assert(std::is_nothrow_move_assignable_v<TerrainDefinitionProof232>);
 try{
  TerrainDefinitionProof232 next{identity,owner,owner.get(),context,owner->LibraryGeneration()};
  auto& cache=DefinitionCache232();cache.entries[cache.next]=std::move(next);cache.next=(cache.next+1)%cache.entries.size();
 }catch(const std::bad_alloc&){} // Optional acceleration; original validation already succeeded.
}
}
void ValidateNativeTerrainProgram(const NativeTerrainProgramIdentity& identity,
	const std::shared_ptr<const NativeTerrainProgramConsumer>& consumer,uint64_t context)
{
	Check(context&&identity.contextGeneration==context&&identity.originalProgram&&identity.originalProgramGeneration&&
		identity.sourceRevision&&!identity.originalName.empty()&&identity.vertexSourceHash&&identity.fragmentSourceHash,
		"Original terrain source program identity is missing or from another context");
	switch(identity.selection){
		case NativeTerrainProgramSelection::ForwardStandard:case NativeTerrainProgramSelection::ForwardAdvanced:
		case NativeTerrainProgramSelection::DeferredAdvanced:case NativeTerrainProgramSelection::LuaForward:
		case NativeTerrainProgramSelection::LuaDeferred:case NativeTerrainProgramSelection::CombinedAdvanced:
		case NativeTerrainProgramSelection::Border:case NativeTerrainProgramSelection::Composite:break;
		default:throw std::runtime_error("Original terrain selected an unknown shader variant");
	}
	const bool reuse232=TerrainDefinition232()&&ReuseDefinition232(identity,consumer,context);
 if(!reuse232){
	std::set<std::string> names;
	for(const auto& [name,value]:identity.defines){
		Check(!name.empty()&&name.find_first_not_of("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_")==std::string::npos&&
			name.find_first_of("0123456789")!=0&&names.insert(name).second&&value.find('\0')==std::string::npos,
			"Original terrain compile definitions are malformed or duplicated");
	}
 }
	Check(consumer&&consumer->ContextGeneration()==context&&consumer->LibraryGeneration(),
		"Original terrain has no actual same-context compiled terrain consumer");
	Check(consumer->Matches(identity),"Compiled terrain owner belongs to another original program/source generation");
	Check(consumer->Supports(identity),"Actual selected original terrain program variant is unsupported by its compiled consumer");
 if(TerrainDefinition232()&&!reuse232)RememberDefinition232(identity,consumer,context);
}
void ValidateNativeTerrainSampling(const NativeTextureSampling& sampling)
{
	for(float value:sampling.borderColor)Check(std::isfinite(value),"Original terrain border color is nonfinite");
	for(float value:{sampling.minLod,sampling.maxLod,sampling.lodBias,sampling.anisotropy})
		Check(std::isfinite(value),"Original terrain texture parameter is nonfinite");
	Check(sampling.anisotropy>=1&&sampling.baseLevel>=0&&sampling.maxLevel>=0,
		"Original terrain texture parameter is outside the original source domain");
}
namespace {
bool RowGroups89()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_QA_TERRAIN_ROW_GROUPS89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
bool RowOracle89()noexcept{static const bool on=[] {const char*p=std::getenv("BAR_QA_TERRAIN_ROW_ADDRESS_ORACLE89");return p&&p[0]=='1'&&p[1]=='\0';}();return on;}
#include "TerrainRowCost89.inc"
struct RowProofObservation89 {uint32_t missMask=0;uint64_t checks=0,oldHits=0,newHits=0,mismatches=0;};
struct RowGroupProbe89{
 uint64_t serial=0,dropped=0,logFailures=0,transition=0;bool closed=false,seen=false;RowGroupProbe89()noexcept{static std::atomic<uint64_t> next{0};serial=++next;}
 uint64_t draw=0,request=0,simulation=0,context=0,history=0,firstSequence=0,lastSequence=0,calls=0,changedRows=0,changedGroups4=0,changedGroups8=0,changedGroups16=0,unchangedTables=0,oracleChecks=0,oracleOld=0,oracleNew=0,oracleMismatch=0;unsigned records=0;
 void Flush()noexcept{
  if(calls&&records<64){++records;using U=unsigned long long;try{LOG("[TerrainRowGroups89] thread=%llu draw=%llu request=%llu sim=%llu context=%llu history=%llu first_sequence=%llu last_sequence=%llu calls=%llu validation_miss_rows=%llu validation_miss_groups4=%llu validation_miss_groups8=%llu validation_miss_groups16=%llu all_rows_proof_hit_tables=%llu oracle_checks=%llu oracle_old_hits=%llu oracle_new_hits=%llu oracle_mismatches=%llu transition=%llu record=%u",U(serial),U(draw),U(request),U(simulation),U(context),U(history),U(firstSequence),U(lastSequence),U(calls),U(changedRows),U(changedGroups4),U(changedGroups8),U(changedGroups16),U(unchangedTables),U(oracleChecks),U(oracleOld),U(oracleNew),U(oracleMismatch),U(transition),records);if(records==64)LOG("[TerrainRowGroups89] event=cap_reached thread=%llu records=64",U(serial));}catch(...){++logFailures;}}
  calls=changedRows=changedGroups4=changedGroups8=changedGroups16=unchangedTables=oracleChecks=oracleOld=oracleNew=oracleMismatch=0;
 }
 void Add(uint64_t d,uint64_t req,uint64_t sim,uint64_t c,uint64_t h,uint64_t seq,const RowProofObservation89& proof)noexcept{
  if(closed)return;if(records>=64){++dropped;return;}
  if(calls&&(draw!=d||request!=req||simulation!=sim||context!=c||history!=h||seq<lastSequence))Flush();
  if(closed)return;if(records>=64){++dropped;return;}
  if(!calls){transition=!seen?1u:((context!=c?2u:0u)|(history!=h?4u:0u)|(draw!=d?8u:0u)|(request!=req?16u:0u)|(seq<lastSequence?32u:0u));seen=true;draw=d;request=req;simulation=sim;context=c;history=h;firstSequence=seq;}
  lastSequence=seq;++calls;const auto mask=proof.missMask;changedRows+=std::popcount(mask);unchangedTables+=mask==0;oracleChecks+=proof.checks;oracleOld+=proof.oldHits;oracleNew+=proof.newHits;oracleMismatch+=proof.mismatches;
  for(unsigned i=0;i<32;i+=4)changedGroups4+=bool(mask&(0xfu<<i));
  for(unsigned i=0;i<32;i+=8)changedGroups8+=bool(mask&(0xffu<<i));
  for(unsigned i=0;i<32;i+=16)changedGroups16+=bool(mask&(0xffffu<<i));
 }
 void Close(uint64_t d,uint64_t req,uint64_t sim)noexcept{if(closed)return;Flush();closed=true;using U=unsigned long long;try{LOG("[TerrainRowGroups89] event=closed thread=%llu records=%u dropped_calls=%llu log_failures=%llu close_draw=%llu close_request=%llu close_sim=%llu",U(serial),records,U(dropped),U(logFailures),U(d),U(req),U(sim));}catch(...){++logFailures;}}
};
RowProofObservation89 ValidateTerrainImageTable(const NativeTerrainImageSnapshot::Table& units,uint64_t context,bool observe,bool oracle)
{static_assert(NativeCUSTextureHistory::Units==32);RowProofObservation89 result;
	// Bounded weak proofs: no prior row/content owner is retained by this cache.
 const bool rowReuse=RowAddressProduct89();
 static std::atomic<bool> rowRejected{false};
 struct Proof {std::weak_ptr<const NativeCUSTextureHistory::TargetState> owner;uint64_t context=0;uintptr_t address=0;};
 static thread_local std::array<Proof,NativeCUSTextureHistory::Units> proofs;
 for(size_t i=0;i<units.size();++i){
  const auto& row=units[i];Check(bool(row),"Original terrain image row lacks its capture owner");
  auto& proof=proofs[i];const auto& weak=proof.owner;
  const auto stock=[&]{return proof.context==context&&!weak.owner_before(row)&&!row.owner_before(weak)&&weak.lock().get()==row.get();};
  const auto candidate=[&]{return proof.context==context&&terrainrowaddress89::SameValidated(weak,proof.address,row);};
  bool hit=false;
  if(oracle){const bool a=stock(),b=candidate();++result.checks;result.oldHits+=a;result.newHits+=b;result.mismatches+=a!=b;if(a!=b)rowRejected.store(true,std::memory_order_relaxed);hit=a!=b?a:(rowReuse&&!rowRejected.load(std::memory_order_relaxed)?b:a);}
  else hit=rowReuse&&!rowRejected.load(std::memory_order_relaxed)?candidate():stock();
  if(hit)continue;
  if(observe)result.missMask|=uint32_t(1u)<<i;const auto& unit=*row;
  for(size_t target=0;target<unit.size();++target){
		const auto& binding=unit[target];
		switch(binding.knowledge){
			case NativeCUSBindingKnowledge::Unobserved:
				Check(!binding.object,"Unobserved terrain texture binding has a fabricated object");break;
			case NativeCUSBindingKnowledge::DefaultObject:
				Check(!binding.object,"Original terrain default-object binding has a named object");
				ValidateNativeTerrainSampling(binding.defaultSampling);break;
			case NativeCUSBindingKnowledge::BoundObject:
				Check(bool(binding.object),"Original terrain named binding lost its object owner");
				Object(*binding.object,context,NativeCUSTextureTarget(target));break;
			default:throw std::runtime_error("Original terrain binding knowledge is invalid");
		}
	}
  proof.owner=row;proof.context=context;if(rowReuse||RowOracle89())proof.address=reinterpret_cast<uintptr_t>(row.get());
 }
 return result;
}
}
NativeTerrainImageSnapshot CaptureNativeTerrainImages(const NativeTextureRegistry& registry,
 const NativeCUSTextureHistory& history,uint64_t frame)
{
 Check(registry.ContextGeneration()&&registry.MatchesHistory(history),"Terrain capture lacks the actual shared texture context");
 NativeTerrainImageSnapshot result;result.contextGeneration=registry.ContextGeneration();
 result.sourceDrawFrame=frame;result.eventSequence=history.Sequence();result.activeUnit=history.ActiveUnit();
 auto table=std::make_shared<NativeTerrainImageSnapshot::Table>(history.ResolvedRows());
 const bool anyRowDiag89=RowGroups89()||RowOracle89();const bool rowCost89=RowCost89();
 metal4::NativeCPUTraceIdentity groupIncoming89{};if(anyRowDiag89||rowCost89)groupIncoming89=metal4::CaptureNativeCPUPhaseContext().incoming;
 const bool groupObserve89=anyRowDiag89&&groupIncoming89.request&&groupIncoming89.draw==frame&&groupIncoming89.simulation>=300&&groupIncoming89.simulation<=340;
 RowCostProbe89* costProbe89=nullptr;
 if(rowCost89){static thread_local RowCostProbe89 probe;costProbe89=&probe;costProbe89->RetryLateFailure();}
 const bool costObserve89=costProbe89&&groupIncoming89.request&&groupIncoming89.draw==frame&&groupIncoming89.simulation>=300&&groupIncoming89.simulation<=310;
 const bool costOracle89=costProbe89&&RowAddressProduct89()&&groupIncoming89.request&&groupIncoming89.draw==frame&&groupIncoming89.simulation==311&&costProbe89->WantOracle(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation),result.contextGeneration,reinterpret_cast<uintptr_t>(&history),result.eventSequence);
 if(costObserve89)costProbe89->BeginCost(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation));
 const auto costStart89=costObserve89?std::chrono::steady_clock::now():std::chrono::steady_clock::time_point{};
 const auto rowChange89=[&]{
  try{return ValidateTerrainImageTable(*table,result.contextGeneration,groupObserve89||costObserve89||costOracle89,(RowOracle89()&&groupObserve89)||costOracle89);}
  catch(...){if(costProbe89)costProbe89->ValidationFailure(costObserve89,costOracle89);throw;}
 }();
 const auto costNS89=costObserve89?std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-costStart89).count():0;
 result.units=std::move(table);result.validatedContext=result.contextGeneration;
 ValidateNativeTerrainImages(result,registry.ContextGeneration(),frame);
 if(costProbe89){
  if(costObserve89)costProbe89->Add(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation),result.contextGeneration,reinterpret_cast<uintptr_t>(&history),result.eventSequence,rowChange89.missMask,costNS89);
  else if(groupIncoming89.request&&groupIncoming89.draw==frame&&groupIncoming89.simulation==311)costProbe89->Close(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation));
  else costProbe89->Flush();
  if(costOracle89)costProbe89->OracleAdd(result.eventSequence,rowChange89.missMask,rowChange89.checks,rowChange89.oldHits,rowChange89.newHits,rowChange89.mismatches);
  else if(groupIncoming89.request&&groupIncoming89.draw==frame)costProbe89->MaybeOracleFlush(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation));}
 if(anyRowDiag89){static thread_local RowGroupProbe89 probe;if(groupObserve89)probe.Add(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation),result.contextGeneration,reinterpret_cast<uintptr_t>(&history),result.eventSequence,rowChange89);else if(groupIncoming89.request&&groupIncoming89.draw==frame&&groupIncoming89.simulation==341)probe.Close(frame,groupIncoming89.request,uint64_t(groupIncoming89.simulation));else probe.Flush();}
 return result;
}
void ValidateNativeTerrainImages(const NativeTerrainImageSnapshot& snapshot,uint64_t context,uint64_t frame)
{
 Check(context&&snapshot.contextGeneration==context&&snapshot.sourceDrawFrame==frame&&snapshot.eventSequence&&
  snapshot.activeUnit&&*snapshot.activeUnit<NativeCUSTextureHistory::Units,
  "Original terrain image history lacks its actual context/frame/active unit");
 Check(snapshot.units&&snapshot.validatedContext==context,"Original terrain image table lacks its same-context capture proof");
}
const NativeCUSTextureBinding& RequireNativeTerrainImage(const NativeTerrainImageSnapshot& snapshot,unsigned unit,NativeCUSTextureTarget target)
{
	Check(snapshot.contextGeneration&&snapshot.eventSequence&&snapshot.activeUnit&&unit<snapshot.Units().size(),
		"Original terrain sampler lacks its actual captured context/history/unit");
	const auto& binding=(*snapshot.Units()[unit])[Target(target)];
	Check(binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&binding.object,
		"Original terrain sampled default/unobserved storage requires its actual supported image owner");
	Object(*binding.object,snapshot.contextGeneration,target);
	Check(binding.object->storage==NativeTextureStorageKnowledge::Published&&(binding.object->image||binding.object->backing),
		"Original terrain sampled image has no actual published source storage");
	return binding; // GLSL sampling is independent of fixed-function enable state.
}
void ValidateNativeTerrainSquareBacking(const NativeTerrainSquareBacking& backing)
{
	Check(backing.tiles&&backing.storageGeneration&&backing.contentVersion&&backing.content==NativeTextureContent::ProducerVersion,
		"Original terrain square lacks its actual retained tile/content owner");
	const auto& tiles=*backing.tiles;
	// Full payload/index validation belongs to the existing renderer Map owner
	// transition before UploadNativeSMFSquares, not each square publication.
	Check(tiles.gridWidth&&tiles.gridHeight&&tiles.gridWidth%NATIVE_SMF_TILES_PER_SQUARE==0&&
		tiles.gridHeight%NATIVE_SMF_TILES_PER_SQUARE==0&&backing.squareX<tiles.gridWidth/NATIVE_SMF_TILES_PER_SQUARE&&
		backing.squareZ<tiles.gridHeight/NATIVE_SMF_TILES_PER_SQUARE,
		"Original terrain square coordinates differ from the retained SMF tile grid");
	Check(backing.firstSourceMip<WorldTerrainTiles::MIP_TEXELS.size()&&backing.sourceMipCount&&
		backing.sourceMipCount<=WorldTerrainTiles::MIP_TEXELS.size()-backing.firstSourceMip,
		"Original terrain square source mip interval is invalid");
}
} // namespace rendering
