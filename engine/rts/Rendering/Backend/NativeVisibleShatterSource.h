/* This file is part of the Spring engine (GPL v2 or later, see LICENSE.html) */
#pragma once
#include "NativeVisibleShatterOrder.h"
#include "NativeShatterIndexRanges.h"
#include "NativeEngineShadowData.h"
#include "NativeS3OTextureSource.h"
#include <functional>
#include <cstdlib>
#include <stdexcept>
#include <string>
#include <type_traits>

class CProjectile;
struct S3DModelPiece;
struct CMatrix44f;

namespace rendering {
// Scope only the *visible* DrawOpaque visitor. The shadow scope and legacy
// GL draw never install this owner. Callbacks execute synchronously on the
// original source thread, so engine pointers are never retained as consumers.
struct NativeVisibleProjectileVisitor {
 std::function<void(int)> beginType,endType;
 std::function<void(int,int)> beginBin;
 std::function<void()> endBin;
 std::function<void(const CProjectile*,int,int)> ordinary;
 std::function<void()> beginFlying,endFlying;
 std::function<void(const S3DModelPiece*,int,int,bool,bool)> flyingPiece;
 std::function<void(const CMatrix44f&,uint32_t,uint32_t)> split;
};
inline thread_local NativeVisibleProjectileVisitor* activeVisibleProjectileVisitor=nullptr;
inline NativeVisibleProjectileVisitor* CurrentNativeVisibleProjectileVisitor(){return activeVisibleProjectileVisitor;}
class NativeVisibleProjectileScope {
public:
 explicit NativeVisibleProjectileScope(NativeVisibleProjectileVisitor& visitor){
  if(activeVisibleProjectileVisitor)throw std::logic_error("Nested native visible projectile source");
  activeVisibleProjectileVisitor=&visitor;
 }
 ~NativeVisibleProjectileScope(){activeVisibleProjectileVisitor=nullptr;}
 NativeVisibleProjectileScope(const NativeVisibleProjectileScope&)=delete;
 NativeVisibleProjectileScope& operator=(const NativeVisibleProjectileScope&)=delete;
};

struct NativeVisibleShatterDraw {
 NativeVisibleShatterSlot slot;
 NativeShatterRanges::DrawRange geometry;
 NativeShatterPieceIdentity identity;
 // Source transform *already* includes the original split interpolation and
 // rotation. Do not apply the parent bind pose or unit pose a second time.
 WorldMatrix transform{};
 size_t sourcePiece=0;
 int team=-1,textureBin=-1;
};
struct NativeVisibleShatterFrame {
 uint64_t sourceDrawFrame=0,contextGeneration=0;
 bool reflection=false,refraction=false,admitted=false;
 std::vector<int32_t> ordinaryProjectiles;
 std::vector<NativeVisibleShatterDraw> draws;
 // Each phase draw is a real legacy program/state publication, with a range
 // sidecar instead of the ordinary piece-local model index list.
 std::shared_ptr<const NativeEngineModelPhase> phase;
 std::string rejection;
};
inline bool NativeVisibleShatterTrialEnabled(){
 const char* value=std::getenv("BAR_NATIVE_VISIBLE_SHATTER_TRIAL");
 return value&&value[0]=='1'&&value[1]=='\0';
}
} // namespace rendering
