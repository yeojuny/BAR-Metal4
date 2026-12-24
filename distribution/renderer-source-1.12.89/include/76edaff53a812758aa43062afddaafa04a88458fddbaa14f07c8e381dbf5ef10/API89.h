#pragma once
namespace rendering {struct NativeShadowTextureBacking;}
namespace rendering::metal4 {
class Runtime;
void BindShadowExtraCapture89(uint64_t registryEpoch) noexcept;
void ClearShadowExtra89(const Runtime*) noexcept;
#ifdef SHADOW_EXTRA_QA89
struct ShadowExtraWitness89 {
 uint64_t resource=0,texture=0,registryEpoch=0,session=0,reservation=0,priorReservation=0;
 uint64_t priorBacking=0,priorDraw=0,priorGeneration=0,priorVersion=0,priorSubmit=0,priorOperation=0;
};
bool ShadowExtraWitnessFor89(const NativeShadowTextureBacking&, ShadowExtraWitness89&) noexcept;
#endif
}
