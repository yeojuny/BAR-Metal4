/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */
#include "NativeOpaqueModelCapture.h"
#include "Rendering/Backend/NativeVisibleShatterSource.h"
#include "Rendering/Env/Particles/ProjectileDrawer.h"
#include "Rendering/Models/3DModel.hpp"
#include "Rendering/Models/3DModelPiece.hpp"
#include "Rendering/Common/ModelDrawerHelpers.h"
#include "Rendering/WorldFrameCapture.h"
#include "Sim/Projectiles/Projectile.h"
#include "Game/Camera.h"
#include <algorithm>

#include "NativeWaterLuaCapture.h"
#include "Game/Game.h"
#include "Rendering/Units/UnitDrawer.h"
#include "Rendering/Features/FeatureDrawer.h"
#include "Rendering/GlobalRendering.h"
#include "Rendering/LuaObjectDrawer.h"
#include "Rendering/GL/GeometryBuffer.h"
#include "Rendering/Env/ISky.h"
#include "Rendering/Env/IWater.h"
#include "Rendering/Backend/NativeOriginalModelContext.h"
#include "Rendering/Textures/3DOTextureHandler.h"
#include "Rendering/Textures/S3OTextureHandler.h"
#include "Rendering/Backend/NativeWorldDrawRecorder.h"
#include "Rendering/Backend/NativeWorldDrawSequence.h"
#include "System/EventHandler.h"
#include "Sim/Misc/TeamHandler.h"
#include <stdexcept>

namespace rendering {
namespace {void Check(bool value,const char* why){if(!value)throw std::logic_error(why);}}

// Capture the actual visible DrawOpaque visitation while the original world
// stage is still active. No shadow path and no ordinary projectile Lua draw
// are replayed by this trial. Unknown inherited material state rejects it.
static std::shared_ptr<const NativeVisibleShatterFrame> CaptureVisibleShatterTrial(
 uint64_t frame,const WorldCamera& view,bool reflection,bool refraction,
 WorldFrameCapture& world,NativeTextureContext& textures,ui::NativeUIRecorder& recorder,
 const NativeOpaqueModelCallbacks& callbacks) {
 if(!NativeVisibleShatterTrialEnabled()||!projectileDrawer)return {};
 auto out=std::make_shared<NativeVisibleShatterFrame>();
 out->sourceDrawFrame=frame;out->contextGeneration=textures.Registry().ContextGeneration();
 out->reflection=reflection;out->refraction=refraction;
 auto reject=[&](std::string why){if(out->rejection.empty())out->rejection=std::move(why);};
 const auto publication=CurrentNativeShatterPublication();
 struct SourcePiece {
  std::shared_ptr<const WorldModel> model;
  NativeShatterPieceIdentity identity;
  size_t firstDraw=0,endDraw=0,serial=0;
  int type=-1,team=-1,texture=-1;
  bool teamChanged=false,textureChanged=false;
 };
 using EventKind=NativeVisibleProjectileEventKind;
 std::vector<SourcePiece> groups;std::vector<NativeVisibleProjectileEvent> events;int selectedType=-1;
 bool flying=false,binOpen=false;size_t visiblePieces=0;
 NativeVisibleProjectileVisitor visitor;
 visitor.beginType=[&](int type){if(selectedType!=-1||flying||binOpen)reject("Original visible projectile type scope nested");selectedType=type;events.push_back({EventKind::TypeBegin,type});};
 visitor.endType=[&](int type){if(type!=selectedType||flying||binOpen)reject("Original visible projectile type scope drifted");events.push_back({EventKind::TypeEnd,type});selectedType=-1;};
 visitor.beginBin=[&](int type,int bin){if(type!=selectedType||flying||binOpen)reject("Original visible projectile bin scope nested");binOpen=true;events.push_back({EventKind::BinBegin,type,bin});};
 visitor.endBin=[&]{if(!binOpen||flying)reject("Original visible projectile bin scope drifted");binOpen=false;events.push_back({EventKind::BinEnd});};
 visitor.ordinary=[&](const CProjectile* p,int type,int bin){
  if(!p||!p->model||p->model->type!=type||!binOpen||selectedType!=type){reject("Original ordinary projectile bin identity unavailable");return;}
  const auto kind=2*unsigned(p->weapon)+unsigned(p->piece);
  if(kind!=1&&kind!=2)return; // exact DrawProjectileModel switch no-op
  if(p->luaDraw)reject("Original ordinary projectile has an unobserved Lua callback; visible shatter trial held");
  (void)bin;
  out->ordinaryProjectiles.push_back(p->id);
  events.push_back({EventKind::OrdinaryTeam,type,static_cast<int>(p->GetTeamID())});
 };
 visitor.beginFlying=[&]{if(flying||binOpen)reject("Original visible flying scope nested");flying=true;events.push_back({EventKind::FlyingBegin,selectedType});};
 visitor.endFlying=[&]{if(!flying)reject("Original visible flying scope missing");flying=false;events.push_back({EventKind::FlyingEnd,selectedType});};
 visitor.flyingPiece=[&](const S3DModelPiece* piece,int team,int texture,bool teamChanged,bool textureChanged){
  SourcePiece p;p.firstDraw=p.endDraw=out->draws.size();p.serial=visiblePieces++;
  p.type=selectedType;p.team=team;p.texture=texture;p.teamChanged=teamChanged;p.textureChanged=textureChanged;
  groups.push_back(std::move(p));auto& dst=groups.back();
  events.push_back({EventKind::Piece,selectedType,-1,groups.size()-1});
  if(!flying||!piece||!piece->GetParentModel()){reject("Original visible flying piece lacks actual model owner");return;}
  const auto* model=piece->GetParentModel();
  const auto found=std::find(model->pieceObjects.begin(),model->pieceObjects.end(),piece);
  if(found==model->pieceObjects.end()||model->type!=selectedType){reject("Original visible flying piece has mismatching piece/type identity");return;}
  dst.identity={model,piece,model->id,size_t(found-model->pieceObjects.begin())};
  try {
   dst.model=world.CaptureModel(model);
   if(!dst.model||dst.identity.ordinal>=dst.model->pieces.size())
    reject("Original visible shatter lacks its exact immutable geometry owner");
  }catch(const std::exception& e){reject(e.what());}
 };
 visitor.split=[&](const CMatrix44f& matrix,uint32_t first,uint32_t count){
  if(!count)return; // original DrawShatterElements emits no zero draw
  if(groups.empty()||!flying){reject("Original visible split has no active piece");return;}
  auto& p=groups.back();
  if(!p.model)return;
  auto range=ResolveNativeShatterRange(publication,p.identity,first,count);
  if(!range){reject("Original visible shatter geometry requires native model index-range capture");return;}
  NativeVisibleShatterDraw draw;
  draw.slot={out->ordinaryProjectiles.size(),p.type,p.serial,p.endDraw-p.firstDraw};
  draw.geometry=std::move(*range);draw.identity=p.identity;draw.sourcePiece=p.identity.ordinal;
  draw.team=p.team;draw.textureBin=p.texture;
  std::copy_n(matrix.m,16,draw.transform.begin());
  if(!std::all_of(draw.transform.begin(),draw.transform.end(),[](float x){return std::isfinite(x);})){
   reject("Original visible shatter split transform is nonfinite");return;
  }
  out->draws.push_back(std::move(draw));p.endDraw=out->draws.size();
 };
 {
  NativeVisibleProjectileScope scope(visitor);
  projectileDrawer->DrawOpaque(reflection,refraction);
 }
 if(!visiblePieces)return {}; // no extra source state on an empty visible pass
 if(!out->rejection.empty())return out;
 if(!ValidateNativeVisibleProjectileEvents(events,MODELTYPE_3DO,MODELTYPE_CNT,groups.size(),out->ordinaryProjectiles.size())){
  reject("Original visible projectile material/team writer order is not representable");return out;
 }
 if(out->draws.empty())return {}; // every original split was zero
 std::vector<NativeVisibleShatterSlot> slots;
 for(const auto& d:out->draws)slots.push_back(d.slot);
 if(!ValidateNativeVisibleShatterOrder(out->ordinaryProjectiles,out->ordinaryProjectiles,slots)){
  reject("Original visible projectile/shatter order is not representable");return out;
 }
 // The ordinary visible DrawOpaque source has its own legacy Enable. Bind
 // only from the recorded real per-piece state changes, with no substitute
 // world-model shader or recreated shadow state.
 auto phase=std::make_shared<NativeEngineModelPhase>();phase->sourceDrawFrame=frame;phase->viewCamera=view;
 phase->drawReflection=reflection;phase->drawRefraction=refraction;
 const auto previousWorld=recorder.CurrentWorldState();
 const auto previousBlend=recorder.CurrentState().draw.blend;
 auto restore=[&]{
  recorder.SetBlend(previousBlend);
  recorder.UpdateWorldState([&](auto& s){s.depthTest=previousWorld.depthTest;s.depthWrite=previousWorld.depthWrite;},false);
  OriginalNativeModelContext().fogEnabled=false;
 };
 NativeEngineModelState state(textures,recorder,*callbacks.engine.clipState,callbacks.engine.disableOriginalProgram,callbacks.engine.requireOriginalProgram);
 try {
  auto blend=previousBlend;blend.enabled=false;recorder.SetBlend(blend);
  recorder.UpdateWorldState([](auto& s){s.depthTest=true;s.depthWrite=true;},false);
  ISky::GetSky()->SetupFog();
  state.Begin(true,CModelDrawerConcept::WireFrameModeRef(),view.view,callbacks.commonTextures(),
    [&]{return callbacks.engine.captureProgramEnable(false);});
  auto bind=[&](int type,int bin){
   std::array<uint64_t,2> names{};
   if(type==MODELTYPE_3DO)names={textureHandler3DO.GetAtlasTex1ID(),textureHandler3DO.GetAtlasTex2ID()};
   else{
    const auto* material=textureHandlerS3O.GetTexture(bin);
    if(!material)throw std::logic_error("Original visible projectile texture bin has no actual material owner");
    names={material->tex1,material->tex2};
   }
   std::array<std::shared_ptr<const NativeCUSTextureObject>,2> expected{};
   for(size_t i=0;i<2;++i)if(names[i]){
    expected[i]=textures.Registry().Find(names[i]);
    if(!expected[i]||expected[i]->contextGeneration!=out->contextGeneration)
     throw std::logic_error("Original visible projectile texture lacks its immutable registry owner");
   }
   state.BindModelTextures(names[0],names[1]);
   const auto actual=state.CurrentModelTextures();
   for(size_t i=0;i<2;++i){
    if(expected[i]){
     if(actual[i].knowledge!=NativeCUSBindingKnowledge::BoundObject||!actual[i].object||
        actual[i].object->identity!=expected[i]->identity||actual[i].object->version!=expected[i]->version)
      throw std::logic_error("Original visible projectile material transition lost its actual texture version");
    }else if(actual[i].knowledge!=NativeCUSBindingKnowledge::DefaultObject)
     throw std::logic_error("Original visible projectile default texture binding is unobserved");
   }
  };
  // DrawProjectileModel writes team color before its ordinary geometry, and
  // invalid teams intentionally retain the prior program value. Each nonempty
  // bin binds/unbinds even if no projectile passes its current view mask.
  // These original state writers matter for -1 texture/invalid-team shards.
  auto team=[&](int value){if(teamHandler.IsValidTeam(value)){const auto c=CModelDrawerHelper::GetTeamColor(value,1);state.SetTeamColor({c.x,c.y,c.z,c.w});}};
  for(const auto& event:events){
   switch(event.kind){
    case EventKind::TypeBegin:state.PushModelType(event.type==MODELTYPE_3DO);continue;
    case EventKind::TypeEnd:state.PopModelType(event.type==MODELTYPE_3DO);continue;
    case EventKind::BinBegin:bind(event.type,event.value);continue;
    case EventKind::BinEnd:state.BindModelTextures(0,0);continue;
    case EventKind::OrdinaryTeam:team(event.value);continue;
    case EventKind::FlyingBegin:state.PushModelType(true);continue;
    case EventKind::FlyingEnd:state.PopModelType(true);state.BindModelTextures(0,0);continue;
    case EventKind::Piece:break;
   }
   const auto& group=groups.at(event.piece);
   if(group.teamChanged)team(group.team);
   if(group.textureChanged)bind(group.type,group.texture);
   for(size_t i=group.firstDraw;i<group.endDraw;++i){
    const auto& split=out->draws[i];
    NativeEngineModelDraw d;d.shader=NativeEngineModelShader::Legacy;
    state.BeginObject(split.transform);state.CaptureDefaultDraw(d);state.EndObject();
    const auto surface=d.sourceSurface;d.raster={true,surface.viewport,surface.scissor};
    auto object=std::make_shared<NativeEngineModelObject>();
    object->owner=NativeEngineModelOwner::ProjectileShatter;object->model=group.model;
    object->team=group.team;object->modelType=group.type;object->textureBin=group.texture;
    object->world=split.transform;object->teamColor=d.program.team;
    object->pieces.resize(group.model->pieces.size());
    object->pieces[split.sourcePiece]={ui::IdentityMatrix(),true};
    d.object=std::move(object);
    for(const auto& binding:d.textures){
     if(binding.knowledge==NativeCUSBindingKnowledge::Unobserved||
        (binding.knowledge==NativeCUSBindingKnowledge::BoundObject&&
         (!binding.object||binding.object->contextGeneration!=out->contextGeneration)))
      throw std::logic_error("Original visible shatter inherited material is not source-observed");
    }
    if(d.sourceWorld.cullEnabled||!d.sourceWorld.depthTest||!d.sourceWorld.depthWrite||d.sourceSurface.blend.enabled)
     throw std::logic_error("Original visible shatter state disagrees with source DrawOpaque/FlyingPiece");
    ValidateNativeEngineModelDraw(d);d.sequence=NextNativeWorldDrawSequence();phase->beforeLua.push_back(std::move(d));
   }
  }
  state.End();restore();
  phase->engineObserved=true;phase->legacyObserved=true;
  // No legacy Lua material phase is fabricated for this source.
  out->phase=std::move(phase);out->admitted=out->phase->beforeLua.size()==out->draws.size();
  if(!out->admitted)reject("Original visible shatter state and source range count differ");
 }catch(const std::exception& e){state.Abort();restore();reject(e.what());}
 return out;
}

bool NativeOpaqueModelFrame::HasWriters()const noexcept{
	for(const auto& pass:passes)if(pass.mrt)return true;
	return false;
}
NativeOpaqueModelCapture::NativeOpaqueModelCapture(WorldFrameCapture& world,NativeCUSSourceCapture& source,
	NativeTextureContext& context,ui::NativeUIRecorder& ui):world(world),models(world),cus(source),textures(context),recorder(ui){}
std::shared_ptr<const NativeOpaqueModelFrame> NativeOpaqueModelCapture::Capture(uint64_t frame,
	const WorldCamera& actualView,const NativeOpaqueModelCallbacks& callbacks,bool drawReflection,bool drawRefraction)
{
	Check(callbacks.ready&&callbacks.ready()&&cus.Ready(),"Original model pass graph has an unconnected selected producer/consumer");
	Check(callbacks.commonTextures&&callbacks.engine.clipState&&callbacks.engine.captureProgramEnable&&callbacks.engine.requireOriginalProgram&&callbacks.engine.disableOriginalProgram&&callbacks.legacyMaterials&&callbacks.postDeferred,"Original opaque model callback owners are incomplete");
	Check(game&&!(drawReflection&&drawRefraction),"Original model source flags or game owner are invalid");
 const auto entryMode=game->GetDrawMode();
 Check(entryMode==(drawReflection?CGame::gameReflectionDraw:(drawRefraction?CGame::gameRefractionDraw:CGame::gameNormalDraw)),"Original opaque-model flags disagree with the actual entry draw mode");
 const auto& water=IWater::GetWater();
 Check(water&&water->DrawReflectionPass()==drawReflection&&water->DrawRefractionPass()==drawRefraction,"Original water flags have not been established at the actual source call");
	Check(recorder.IsWorldStage(),"Original model source callbacks require their actual world command scope");
	const auto* buffer=LuaObjectDrawer::GetGeometryBuffer();
	// These are the original stored producer predicates. The selected native
	// consumer uses this same source query; it does not rewrite HaveGL4/FBO.
	const bool deferredAllowed=!drawReflection&&!drawRefraction&&LuaObjectDrawer::NativeDrawDeferredEnabled()&&buffer&&buffer->Valid()&&CUnitDrawer::CanDrawDeferred();
	auto out=std::make_shared<NativeOpaqueModelFrame>();out->sourceDrawFrame=frame;out->drawReflection=drawReflection;out->drawRefraction=drawRefraction;
	std::shared_ptr<NativeCUSDeferredPhase> unpublishedPhase;
	const auto inheritedViewport=recorder.CurrentState().draw.viewport;
	Check(bool(inheritedViewport),"Original model source viewport has not been observed");
	try{
		for(const bool feature:{false,true}){
			const bool wantDeferred=feature?CFeatureDrawer::DrawDeferred():CUnitDrawer::DrawDeferred();
			const bool wantForward=feature?CFeatureDrawer::DrawForward():CUnitDrawer::DrawForward();
			const auto objectType=feature?LUAOBJ_FEATURE:LUAOBJ_UNIT;
			const bool legacy=(feature?featureDrawer->NativeImplementation():unitDrawer->NativeImplementation())!=ModelDrawerTypes::MODEL_DRAWER_GL4;
   // CModelDrawerBase::DrawImpl outer source writers precede BOTH selected
   // passes, even when sky drawing itself is disabled or no pass is selected.
   if(legacy){auto alpha=recorder.CurrentState().draw.alphaTest;alpha.enabled=true;recorder.SetAlphaTest(alpha);ISky::GetSky()->SetupFog();}
			for(const bool deferred:{true,false}){
				if(deferred?!(wantDeferred&&deferredAllowed):!wantForward)continue;
				NativeOpaqueModelPass pass;pass.sequence=NextNativeWorldDrawSequence();pass.feature=feature;pass.deferred=deferred;
				WorldCamera passView=actualView;
				if(deferred){
					game->SetDrawMode(CGame::gameDeferredDraw);
					passView.viewport={0,0,globalRendering->viewSizeX,globalRendering->viewSizeY};
					recorder.SetViewport({0,0,uint32_t(globalRendering->viewSizeX),uint32_t(globalRendering->viewSizeY)});
     // Original active SetDepthRange implementation writes clearDepth1 and
     // LEQUAL; reverse-Z is compiled out in the actual GeometryBuffer.
     recorder.SetOriginalClearDepth(1);
     recorder.UpdateWorldState([](auto& state){state.depthCompare=ScreenAlphaCompare::LessEqual;},false);
     const bool clear=LuaObjectDrawer::NativeDeferredClear(objectType);
     if(clear){
      recorder.SetOriginalClearColor({0,0,0,0});
      const auto state=recorder.CurrentWorldState();
      NativeWorldAttachmentClear packet;
      packet.sequence=NextNativeWorldDrawSequence();packet.stage=NativeWorldDrawStage::ModelDeferred;
      packet.mask=static_cast<ScreenAttachmentMask>(ScreenAttachmentColor|ScreenAttachmentDepth);
      packet.values=recorder.CurrentClearValues();packet.colorWrite=state.colorWrite;packet.depthWrite=state.depthWrite;
      packet.frontStencilWriteMask=state.frontStencil.writeMask;packet.scissor=recorder.CurrentState().draw.scissor;
      pass.initialClear=std::move(packet);
     }
     // Only the exact unmasked whole-target source clear can use loadAction.
     // A partial clear must load/COW the actual preceding six image versions.
     unpublishedPhase=OwnNativeCUSDeferredPhase([&]{return BeginNativeCUSDeferredPhase(textures.Registry(),textures.Geometry(NativeGeometryTextureRole::Models),frame,passView,feature,pass.FullInitialClear());});
				}
				std::shared_ptr<NativeEngineModelPhase> engine;
				// Per-object Lua callbacks can submit genuine CUS draws before a
				// default model/construction stage. Keep that same source frame
				// active through engine, the ONE whole gadget callback, and real
				// legacy material execution; never replay those callbacks later.
				pass.lua=cus.Capture(frame,[&]{
				NativeEngineModelState state(textures,recorder,*callbacks.engine.clipState,callbacks.engine.disableOriginalProgram,callbacks.engine.requireOriginalProgram);
				state.Begin(legacy,CModelDrawerConcept::WireFrameModeRef(),actualView.view,callbacks.commonTextures(),[&]{return callbacks.engine.captureProgramEnable(!legacy);});
				auto engineHooks=callbacks.engine;engineHooks.sourceState=&state;
				// Actual source texture binds and 3DO state transitions run once
				// in the visitor; no second history writer occurs at GPU Prepare.
				engineHooks.bindModelTextures=[&](int type,int bin){
					if(type==MODELTYPE_3DO){state.BindModelTextures(textureHandler3DO.GetAtlasTex1ID(),textureHandler3DO.GetAtlasTex2ID());return;}
					const auto* material=textureHandlerS3O.GetTexture(bin);
					Check(material!=nullptr,"Original model renderer texture bin has no S3O/ASS material");
					state.BindModelTextures(material->tex1,material->tex2);
				};
				engineHooks.currentModelTextures=[&]{return state.CurrentModelTextures();};
				engineHooks.currentRaster=[&]{const auto surface=recorder.CurrentState().draw;return NativeEngineModelRaster{true,surface.viewport,surface.scissor};};
				engineHooks.modelTypeScope=[&](int type,bool begin){
     if(begin){state.PushModelType(type==MODELTYPE_3DO);if(!legacy){if(teamHandler.IsValidTeam(0))state.SetTeamAlpha(1);state.SetColorMultiplier({1,1,1,1});}}
     else state.PopModelType(type==MODELTYPE_3DO);
    };
				engineHooks.setWireframe=[&](bool wire){state.SetWireframe(wire);};
				engine=models.BeforeLua(frame,passView,feature,engineHooks,drawReflection,drawRefraction);
				if(feature)featureDrawer->InvokeNativeOpaqueLua(deferred,drawReflection,drawRefraction);else unitDrawer->InvokeNativeOpaqueLua(deferred,drawReflection,drawRefraction);
				state.End();
				models.ObserveAfterLua(*engine,deferred);
				callbacks.legacyMaterials(*engine,deferred);
				});
				pass.engine=std::move(engine);
				if(deferred){
					FinishNativeCUSDeferredPhase(*unpublishedPhase,pass.lua);
					pass.mrt=std::move(unpublishedPhase);
     recorder.SetOriginalClearDepth(1);
     recorder.UpdateWorldState([](auto& state){state.depthCompare=ScreenAlphaCompare::LessEqual;},false);
					game->SetDrawMode(entryMode);
				}
				out->passes.push_back(std::move(pass));
				if(deferred){
					if(LuaObjectDrawer::NativeDeferredNotify(objectType)){
						out->passes.back().postDeferredSequence=NextNativeWorldDrawSequence();
      out->passes.back().postDeferredFixedFogEnabled=OriginalNativeModelContext().fogEnabled;
						callbacks.postDeferred(feature,[&]{if(feature)eventHandler.DrawFeaturesPostDeferred();else eventHandler.DrawUnitsPostDeferred();});
					}
					// Original LoadViewport is AFTER the PostDeferred callback.
					recorder.SetViewport({globalRendering->viewPosX,globalRendering->viewPosY,uint32_t(globalRendering->viewSizeX),uint32_t(globalRendering->viewSizeY)});
				}
			}
   if(legacy){
    const auto unit=textures.History().ActiveUnit();Check(bool(unit),"Original legacy DrawImpl cleanup has no observed active texture unit");
    textures.History().Enable(*unit,NativeCUSTextureTarget::Image2D,false);
    if(*unit<2)recorder.SyncObservedTextureBinding(*unit);
    OriginalNativeModelContext().fogEnabled=false; // glDisable preserves color/range.
   }
		}
	}catch(...){
		if(unpublishedPhase)CancelNativeCUSDeferredPhase(textures.Registry(),*unpublishedPhase);
		CancelNativeOpaqueModels(textures.Registry(),*out);
		game->SetDrawMode(entryMode);recorder.SetViewport(*inheritedViewport);throw;
	}
	out->endSequence=NextNativeWorldDrawSequence();
	out->visibleShatters=CaptureVisibleShatterTrial(frame,actualView,drawReflection,drawRefraction,world,textures,recorder,callbacks);
	return out;
}
std::shared_ptr<const NativeOpaqueModelFrame> NativeOpaqueModelCapture::CaptureAlpha(uint64_t frame,
	const WorldCamera& actualView,NativeWorldDrawStage stage,const NativeOpaqueModelCallbacks& callbacks,bool drawReflection,bool drawRefraction)
{
	Check(callbacks.ready&&callbacks.ready()&&cus.Ready()&&callbacks.commonTextures&&callbacks.engine.clipState&&callbacks.engine.captureProgramEnable&&callbacks.engine.requireOriginalProgram&&callbacks.engine.disableOriginalProgram&&callbacks.legacyMaterials,"Original alpha source graph lacks actual model/material/callback owners");
	Check(recorder.IsWorldStage()&&recorder.CurrentWorldStage()==stage,"Original alpha capture lost its actual world stage");
	Check(stage==NativeWorldDrawStage::AlphaBelowWater||stage==NativeWorldDrawStage::AlphaAboveWater||stage==NativeWorldDrawStage::AlphaAll||stage==NativeWorldDrawStage::WaterReflection||stage==NativeWorldDrawStage::WaterRefraction,"Original alpha source has another route");
	Check((stage==NativeWorldDrawStage::WaterReflection)==drawReflection&&(stage==NativeWorldDrawStage::WaterRefraction)==drawRefraction,"Original alpha source route disagrees with its original reflection/refraction arguments");
	auto out=std::make_shared<NativeOpaqueModelFrame>();out->sourceDrawFrame=frame;out->drawReflection=drawReflection;out->drawRefraction=drawRefraction;out->alphaStage=stage;
	std::optional<std::array<float,4>> clip;
	if(stage==NativeWorldDrawStage::AlphaBelowWater)clip=std::array<float,4>{0,-1,0,0};
	if(stage==NativeWorldDrawStage::AlphaAboveWater)clip=std::array<float,4>{0,1,0,0};
	// Original CWorldDrawer alpha entry, before unit and feature SetupAlphaDrawing.
	recorder.UpdateWorldState([](auto& state){state.depthCompare=ScreenAlphaCompare::LessEqual;},false);
	recorder.UpdateBlend([](auto& blend){blend.enabled=true;});
	for(const bool feature:{false,true}){
		NativeOpaqueModelPass pass;pass.sequence=NextNativeWorldDrawSequence();pass.feature=feature;
		const bool legacy=(feature?featureDrawer->NativeImplementation():unitDrawer->NativeImplementation())!=ModelDrawerTypes::MODEL_DRAWER_GL4;
		std::shared_ptr<NativeEngineModelPhase> engine;
		pass.luaEffects=CaptureNativeWaterLuaFrame([&]{
			pass.lua=cus.Capture(frame,[&]{
				NativeEngineModelState state(textures,recorder,*callbacks.engine.clipState,callbacks.engine.disableOriginalProgram,callbacks.engine.requireOriginalProgram);
				state.Begin(legacy,CModelDrawerConcept::WireFrameModeRef(),actualView.view,callbacks.commonTextures(),[&]{return callbacks.engine.captureProgramEnable(!legacy);},true);
				auto hooks=callbacks.engine;hooks.sourceState=&state;
				hooks.bindModelTextures=[&](int type,int bin){
					if(type==MODELTYPE_3DO){state.BindModelTextures(textureHandler3DO.GetAtlasTex1ID(),textureHandler3DO.GetAtlasTex2ID());return;}
					const auto* material=textureHandlerS3O.GetTexture(bin);Check(material!=nullptr,"Original alpha model texture bin lacks its actual S3O/ASS texture pair");state.BindModelTextures(material->tex1,material->tex2);
				};
				hooks.currentModelTextures=[&]{return state.CurrentModelTextures();};
				hooks.currentRaster=[&]{const auto surface=recorder.CurrentState().draw;return NativeEngineModelRaster{true,surface.viewport,surface.scissor};};
				hooks.modelTypeScope=[&](int type,bool begin){if(begin)state.PushModelType(type==MODELTYPE_3DO);else state.PopModelType(type==MODELTYPE_3DO);};
				hooks.setWireframe=[&](bool value){state.SetWireframe(value);};
				engine=models.BeforeAlphaLua(frame,actualView,feature,hooks,clip,drawReflection,drawRefraction);
				if(feature)featureDrawer->InvokeNativeAlphaLua(drawReflection,drawRefraction);else unitDrawer->InvokeNativeAlphaLua(drawReflection,drawRefraction);
				state.End();
				models.ObserveAfterLua(*engine,false);
				callbacks.legacyMaterials(*engine,false);
			});
		});
		pass.engine=std::move(engine);out->passes.push_back(std::move(pass));
	}
	out->endSequence=NextNativeWorldDrawSequence();return out;
}

} // namespace rendering
