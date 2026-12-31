/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */

#include "Game/Camera.h"
#include "Game/CameraHandler.h"
#include "Game/Game.h"
#include "Map/BaseGroundDrawer.h"
#include "Map/Ground.h"
#include "Map/ReadMap.h"
#include "Map/MapInfo.h"
#include "Rendering/GlobalRendering.h"
#include "Rendering/Units/UnitDrawer.h"
#include "Rendering/GL/myGL.h"
#include "Rendering/Env/DebugCubeMapTexture.h"
#include "Rendering/Env/ISky.h"
#include "Rendering/Env/SunLighting.h"
#include "Rendering/Env/CubeMapHandler.h"
#include "System/Config/ConfigHandler.h"
#ifdef RECOIL_METAL4_LIVE_SCENE
#include "Rendering/Backend/NativeCubeTextureSource.h"
#include "Rendering/Backend/NativeUIRecorder.h"
#include "Rendering/Backend/NativeWorldDrawRecorder.h"
#include "Rendering/Backend/NativeOriginalModelContext.h"
#include "Rendering/Metal4/Metal4SceneBridge.h"
#endif

#include "System/Misc/TracyDefs.h"
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#include <cstdlib>
#endif

CONFIG(int, CubeTexSizeSpecular).defaultValue(128).minimumValue(1).description("The square resolution of each face of the specular cubemap.");
CONFIG(int, CubeTexSizeReflection).defaultValue(128).minimumValue(1).description("The square resolution of each face of the environment reflection cubemap.");
CONFIG(bool, CubeTexGenerateMipMaps).defaultValue(false).description("Generate mipmaps for the reflection and specular cubemap textures, useful for efficient subsampling and blurring.");

CubeMapHandler cubeMapHandler;


bool CubeMapHandler::Init() {
	RECOIL_DETAILED_TRACY_ZONE;
	envReflectionTexID = 0;
	skyReflectionTexID = 0;
	specularTexID = 0;

	specTexSize = configHandler->GetInt("CubeTexSizeSpecular");
	reflTexSize = configHandler->GetInt("CubeTexSizeReflection");

	specTexPartBuf.clear();
	specTexPartBuf.resize(specTexSize * 4, 0);
	specTexFaceBuf.clear();
	specTexFaceBuf.resize(specTexSize * specTexSize * 4, 0);

	currReflectionFace = 0;
	specularTexIter = 0;

	mapSkyReflections = (!mapInfo->smf.skyReflectModTexName.empty());
	generateMipMaps = configHandler->GetBool("CubeTexGenerateMipMaps");
#ifdef RECOIL_METAL4_LIVE_SCENE
	nativeTextureSource = rendering::OriginalNativeCubeTextures().Attached();
#endif

	{
#ifdef RECOIL_METAL4_LIVE_SCENE
		if (nativeTextureSource) specularTexID = rendering::OriginalNativeCubeTextures().Create(rendering::NativeCubeTextureKind::Specular, specTexSize, false);
		else
#endif
		{
		glGenTextures(1, &specularTexID);
		glBindTexture(GL_TEXTURE_CUBE_MAP, specularTexID);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

		}

		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_X, specTexSize, float3( 1,  1,  1), float3( 0, 0, -2), float3(0, -2,  0));
		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, specTexSize, float3(-1,  1, -1), float3( 0, 0,  2), float3(0, -2,  0));
		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, specTexSize, float3(-1,  1, -1), float3( 2, 0,  0), float3(0,  0,  2));
		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, specTexSize, float3(-1, -1,  1), float3( 2, 0,  0), float3(0,  0, -2));
		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, specTexSize, float3(-1,  1,  1), float3( 2, 0,  0), float3(0, -2,  0));
		CreateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, specTexSize, float3( 1,  1, -1), float3(-2, 0,  0), float3(0, -2,  0));
	}

#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) envReflectionTexID = rendering::OriginalNativeCubeTextures().Create(rendering::NativeCubeTextureKind::Reflection, reflTexSize, generateMipMaps);
	else
#endif
	{
		glGenTextures(1, &envReflectionTexID);
		glBindTexture(GL_TEXTURE_CUBE_MAP, envReflectionTexID);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MIN_FILTER, generateMipMaps? GL_LINEAR_MIPMAP_LINEAR: GL_LINEAR);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MAG_FILTER,                                           GL_LINEAR); // magnification doesn't use mips
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_X, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
	}

	if (generateMipMaps) {
#ifdef RECOIL_METAL4_LIVE_SCENE
		if (nativeTextureSource) rendering::OriginalNativeCubeTextures().GenerateInitialMipmaps(envReflectionTexID);
		else
#endif
		glGenerateMipmapEXT(GL_TEXTURE_CUBE_MAP);
	}

	if (mapSkyReflections) {
#ifdef RECOIL_METAL4_LIVE_SCENE
		if (nativeTextureSource) skyReflectionTexID = rendering::OriginalNativeCubeTextures().Create(rendering::NativeCubeTextureKind::SkyReflection, reflTexSize, false);
		else
#endif
		{
		glGenTextures(1, &skyReflectionTexID);
		glBindTexture(GL_TEXTURE_CUBE_MAP, skyReflectionTexID);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
		glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_X, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		glTexImage2D(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, 0, GL_RGBA8, reflTexSize, reflTexSize, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
		}
	}

#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) {
		// The registered allocator has already created the real color/depth
		// attachments. This does not change generic GL/FBO capabilities.
		rendering::OriginalNativeCubeTextures().Bind(0);
		return true;
	}
#endif
	glBindTexture(GL_TEXTURE_CUBE_MAP, 0);

	// reflectionCubeFBO is no-op constructed, has to be initialized manually
	reflectionCubeFBO.Init(false);

	if (reflectionCubeFBO.IsValid()) {
		reflectionCubeFBO.Bind();
		reflectionCubeFBO.CreateRenderBuffer(GL_DEPTH_ATTACHMENT_EXT, GL_DEPTH_COMPONENT, reflTexSize, reflTexSize);
		reflectionCubeFBO.Unbind();
		return true;
	}

	Free();
	return false;
}

void CubeMapHandler::Free() {
	RECOIL_DETAILED_TRACY_ZONE;
#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) {
		auto& source = rendering::OriginalNativeCubeTextures();
		source.Delete(specularTexID); source.Delete(envReflectionTexID); source.Delete(skyReflectionTexID);
		specularTexID = envReflectionTexID = skyReflectionTexID = 0;
		nativeTextureSource = false;
		reflectionCubeFBO.Kill();
		return;
	}
#endif
	if (specularTexID != 0) {
		glDeleteTextures(1, &specularTexID);
		specularTexID = 0;
	}
	if (envReflectionTexID != 0) {
		glDeleteTextures(1, &envReflectionTexID);
		envReflectionTexID = 0;
	}
	if (skyReflectionTexID != 0) {
		glDeleteTextures(1, &skyReflectionTexID);
		skyReflectionTexID = 0;
	}

	reflectionCubeFBO.Kill();
}



void CubeMapHandler::UpdateReflectionTexture()
{
	RECOIL_DETAILED_TRACY_ZONE;
#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) {
		auto& source = rendering::OriginalNativeCubeTextures();
		const auto nextFace = (currReflectionFace + 1) % (mapSkyReflections ? 12u : 6u);
		const auto update=source.AdvanceReflection(envReflectionTexID, skyReflectionTexID, currReflectionFace, generateMipMaps && nextFace == 0);
  rendering::NativeCubeReflectionCaptureRollback rollback(source);rollback.Capture(update);
  CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_X+currReflectionFace%6,currReflectionFace>=6);
  if (generateMipMaps && nextFace == 0) { source.Bind(envReflectionTexID); source.Bind(0); }
  currReflectionFace = nextFace;
  rollback.Release();
		return;
	}
#endif

	// NOTE:
	//   we unbind later in WorldDrawer::GenerateIBLTextures() to save render
	//   context switches (which are one of the slowest OpenGL operations!)
	//   together with VP restoration
	reflectionCubeFBO.Bind();

	switch (currReflectionFace) {
		case 0: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_X, false); } break;
		case 1: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, false); } break;
		case 2: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, false); } break;
		case 3: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, false); } break;
		case 4: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, false); } break;
		case 5: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, false); } break;
		default: {} break;
	}

	if (mapSkyReflections) {
		// draw only the sky (into its own cubemap) for SSMF
		// by reusing data from previous frame we could also
		// make terrain reflect itself, not just the sky
		switch (currReflectionFace) {
			case  6: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_X, true); } break;
			case  7: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, true); } break;
			case  8: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, true); } break;
			case  9: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, true); } break;
			case 10: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, true); } break;
			case 11: { CreateReflectionFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, true); } break;
			default: {} break;
		}

		currReflectionFace +=  1;
		currReflectionFace %= 12;
	} else {
		// touch the FBO at least once per frame
		currReflectionFace += 1;
		currReflectionFace %= 6;
	}

	if (generateMipMaps && currReflectionFace == 0) {
		glBindTexture(GL_TEXTURE_CUBE_MAP, envReflectionTexID);
		glGenerateMipmapEXT(GL_TEXTURE_CUBE_MAP);
		glBindTexture(GL_TEXTURE_CUBE_MAP, 0);
	}
}

void CubeMapHandler::CreateReflectionFace(unsigned int glFace, bool skyOnly)
{
	RECOIL_DETAILED_TRACY_ZONE;
#ifdef RECOIL_METAL4_LIVE_SCENE
 if(nativeTextureSource) {
  auto& recorder=rendering::ui::GetRecorder();auto& fixed=rendering::OriginalNativeModelContext();
  const auto priorFog=fixed.fog;const bool priorFogEnabled=fixed.fogEnabled;
  CCamera* prvCam=nullptr;const auto previousMode=game->GetDrawMode();
  recorder.PushAttrib(rendering::ui::Depth);
  try {
   const auto& sky=ISky::GetSky();recorder.SetOriginalClearColor({sky->fogColor.x,sky->fogColor.y,sky->fogColor.z,1});
   const auto clear=rendering::GetWorldDrawRecorder().RecordClear(rendering::NativeWorldDrawStage::TerrainReflection,
    static_cast<rendering::ScreenAttachmentMask>(rendering::ScreenAttachmentColor|rendering::ScreenAttachmentDepth),
    recorder.CurrentClearValues(),recorder.CurrentWorldState(),recorder.CurrentState().draw.scissor);
   recorder.UpdateWorldState([&](auto& state){state.depthWrite=!skyOnly;state.depthTest=!skyOnly;},false);
   prvCam=CCameraHandler::GetSetActiveCamera(CCamera::CAMTYPE_ENVMAP);
   CCamera* curCam=CCameraHandler::GetActiveCamera();
   const float3* fd=faceDirs[glFace-GL_TEXTURE_CUBE_MAP_POSITIVE_X];
   curCam->forward=fd[0];curCam->right=fd[1]*-1.0f;curCam->up=fd[2]*-1.0f;
   curCam->SetVFOV(90.0f);curCam->SetAspectRatio(1.0f);curCam->SetPos(prvCam->GetPos());
   curCam->UpdateLoadViewport(0,0,reflTexSize,reflTexSize);
   curCam->UpdateViewRange();curCam->UpdateMatrices(globalRendering->viewSizeX,globalRendering->viewSizeY,curCam->GetAspectRatio());
   curCam->UpdateFrustum();curCam->LoadMatrices();
   game->SetDrawMode(CGame::gameReflectionDraw);
   rendering::scene::CaptureOriginalTerrainReflectionFace(glFace-GL_TEXTURE_CUBE_MAP_POSITIVE_X,skyOnly,clear);
  }catch(...){
   game->SetDrawMode(previousMode);if(prvCam)CCameraHandler::SetActiveCamera(prvCam->GetCamType());
   recorder.PopAttrib();fixed.fog=priorFog;fixed.fogEnabled=priorFogEnabled;throw;
  }
  game->SetDrawMode(CGame::gameNormalDraw);CCameraHandler::SetActiveCamera(prvCam->GetCamType());
  recorder.PopAttrib();fixed.fog=priorFog;fixed.fogEnabled=priorFogEnabled;
  return;
 }
#endif

	reflectionCubeFBO.AttachTexture((skyOnly? skyReflectionTexID: envReflectionTexID), glFace);

	glPushAttrib(GL_FOG_BIT | GL_DEPTH_BUFFER_BIT);
	const auto& sky = ISky::GetSky();
	glClearColor(sky->fogColor.x, sky->fogColor.y, sky->fogColor.z, 1.0f);
	glClear(GL_DEPTH_BUFFER_BIT | GL_COLOR_BUFFER_BIT);

	if (!skyOnly) {
		glDepthMask(GL_TRUE);
		glEnable(GL_DEPTH_TEST);
	} else {
		// do not need depth-testing for the sky alone
		glDepthMask(GL_FALSE);
		glDisable(GL_DEPTH_TEST);
	}

	{
		CCamera* prvCam = CCameraHandler::GetSetActiveCamera(CCamera::CAMTYPE_ENVMAP);
		CCamera* curCam = CCameraHandler::GetActiveCamera();

		const float3* fd = faceDirs[glFace - GL_TEXTURE_CUBE_MAP_POSITIVE_X];

		// env-reflections are only correct when drawn from an inverted
		// perspective (meaning right becomes left and up becomes down)
		curCam->forward  = fd[0];
		curCam->right    = fd[1] * -1.0f;
		curCam->up       = fd[2] * -1.0f;

		// set vertical *and* horizontal FOV to 90 degrees
		curCam->SetVFOV(90.0f);
		curCam->SetAspectRatio(1.0f);
		curCam->SetPos(prvCam->GetPos());

		curCam->UpdateLoadViewport(0, 0, reflTexSize, reflTexSize);
		curCam->UpdateViewRange();
		curCam->UpdateMatrices(globalRendering->viewSizeX, globalRendering->viewSizeY, curCam->GetAspectRatio());
		curCam->UpdateFrustum();
		curCam->LoadMatrices();

		// generate the face
		game->SetDrawMode(CGame::gameReflectionDraw);

		if (!globalRendering->drawDebugCubeMap) {
			sky->Draw();
			if (!skyOnly)
				readMap->GetGroundDrawer()->Draw(DrawPass::TerrainReflection);
		}
		else {
			debugCubeMapTexture.Draw(glFace);
		}

		game->SetDrawMode(CGame::gameNormalDraw);


		CCameraHandler::SetActiveCamera(prvCam->GetCamType());
	}

	glPopAttrib();
}


void CubeMapHandler::UpdateSpecularTexture()
{
	RECOIL_DETAILED_TRACY_ZONE;

#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) rendering::OriginalNativeCubeTextures().Bind(specularTexID);
	else
#endif
	glBindTexture(GL_TEXTURE_CUBE_MAP, specularTexID);

	int specularTexRow = specularTexIter / 3; //FIXME WTF

	switch (specularTexIter % 3) {
		case 0: {
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_X, specTexSize, float3( 1,  1,  1), float3( 0, 0, -2), float3(0, -2,  0), specularTexRow, &specTexPartBuf[0]);
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_X, specTexSize, float3(-1,  1, -1), float3( 0, 0,  2), float3(0, -2,  0), specularTexRow, &specTexPartBuf[0]);
		} break;
		case 1: {
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Y, specTexSize, float3(-1,  1, -1), float3( 2, 0,  0), float3(0,  0,  2), specularTexRow, &specTexPartBuf[0]);
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Y, specTexSize, float3(-1, -1,  1), float3( 2, 0,  0), float3(0,  0, -2), specularTexRow, &specTexPartBuf[0]);
		} break;
		case 2: {
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_POSITIVE_Z, specTexSize, float3(-1,  1,  1), float3( 2, 0,  0), float3(0, -2,  0), specularTexRow, &specTexPartBuf[0]);
			UpdateSpecularFace(GL_TEXTURE_CUBE_MAP_NEGATIVE_Z, specTexSize, float3( 1,  1, -1), float3(-2, 0,  0), float3(0, -2,  0), specularTexRow, &specTexPartBuf[0]);
		} break;
	}

	// update one face of one row per frame
	specularTexIter += 1;
	specularTexIter %= (specTexSize * 3);
}

#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
namespace {
static bool CubeSpecularNEONEnabled93(){
 static const bool enabled=[] {const auto* v=std::getenv("BAR_LOCAL_CUBE_SPECULAR_NEON93");return v&&v[0]=='1'&&v[1]=='\0';}();
 return enabled;
}
static bool CubeSpecularCanonicalFace93(const float3& c,const float3& x,const float3& y) noexcept {
 constexpr float faces[6][9]={{1,1,1,0,0,-2,0,-2,0},{-1,1,-1,0,0,2,0,-2,0},{-1,1,-1,2,0,0,0,0,2},{-1,-1,1,2,0,0,0,0,-2},{-1,1,1,2,0,0,0,-2,0},{1,1,-1,-2,0,0,0,-2,0}};
 for(const auto& f:faces)if(c.x==f[0]&&c.y==f[1]&&c.z==f[2]&&x.x==f[3]&&x.y==f[4]&&x.z==f[5]&&y.x==f[6]&&y.y==f[7]&&y.z==f[8])return true;
 return false;
}
static void CubeSpecularDirections4NEON93(const float3& cdir,const float3& xdif,const float3& ydif,unsigned x,float row,float recip,float3* out) noexcept {
 const float xcoord[4]={float(x)+.5f,float(x+1)+.5f,float(x+2)+.5f,float(x+3)+.5f};
 const auto vx=vld1q_f32(xcoord);
 const auto v=[](float x){return vdupq_n_f32(x);};
 const auto m=[](float32x4_t x,float32x4_t y){return vmulq_f32(x,y);};
 const auto a=[](float32x4_t x,float32x4_t y){return vaddq_f32(x,y);};
 const auto d=[&](float c,float dx,float dy){return a(a(v(c),m(m(v(dx),vx),v(recip))),m(m(v(dy),v(row)),v(recip)));};
 auto xx=d(cdir.x,xdif.x,ydif.x),yy=d(cdir.y,xdif.y,ydif.y),zz=d(cdir.z,xdif.z,ydif.z);
 const auto sql=a(a(m(xx,xx),m(yy,yy)),m(zz,zz));
 const auto xh=m(v(.5f),sql);
 auto i=vsubq_s32(vdupq_n_s32(0x5f375a86),vshrq_n_s32(vreinterpretq_s32_f32(sql),1));
 auto q=vreinterpretq_f32_s32(i);
 q=m(q,vsubq_f32(v(1.5f),m(xh,m(q,q))));
 q=m(q,vsubq_f32(v(1.5f),m(xh,m(q,q))));
 q=vbslq_f32(vcgtq_f32(sql,v(1e-12f)),q,v(1.f));
 float xout[4],yout[4],zout[4];vst1q_f32(xout,m(xx,q));vst1q_f32(yout,m(yy,q));vst1q_f32(zout,m(zz,q));
 for(unsigned lane=0;lane<4;++lane)out[lane]=float3(xout[lane],yout[lane],zout[lane]);
}
}
#endif
void CubeMapHandler::CreateSpecularFacePart(
	unsigned int texType,
	unsigned int size,
	const float3& cdir,
	const float3& xdif,
	const float3& ydif,
	unsigned int y,
	unsigned char* buf
) {
	RECOIL_DETAILED_TRACY_ZONE;
	const auto& sky = ISky::GetSky();
#if defined(__APPLE__) && defined(__aarch64__) && defined(__ARM_NEON)
 if(CubeSpecularNEONEnabled93()&&size>=4&&size<=16384&&y<size&&CubeSpecularCanonicalFace93(cdir,xdif,ydif)){
  const float recip=1.0f/float(size),row=float(y)+.5f;
  unsigned x=0;
  for(;x+4<=size;){
   float3 dirs[4];
   CubeSpecularDirections4NEON93(cdir,xdif,ydif,x,row,recip,dirs);
   for(unsigned lane=0;lane<4;++lane,++x){
    const float3& dir=dirs[lane];
		const float dot  = std::max(0.0f, dir.dot(sky->GetLight()->GetLightDir()));
		const float spec = std::min(1.0f, std::pow(dot, sunLighting->specularExponent) + std::pow(dot, 3.0f) * 0.25f);

		buf[x * 4 + 0] = (sunLighting->modelSpecularColor.x * spec * 255);
		buf[x * 4 + 1] = (sunLighting->modelSpecularColor.y * spec * 255);
		buf[x * 4 + 2] = (sunLighting->modelSpecularColor.z * spec * 255);
		buf[x * 4 + 3] = 255;
   }
  }
  for(;x<size;++x){
   const float3 dir=(cdir+(xdif*(x+.5f))/size+(ydif*(y+.5f))/size).Normalize();
		const float dot  = std::max(0.0f, dir.dot(sky->GetLight()->GetLightDir()));
		const float spec = std::min(1.0f, std::pow(dot, sunLighting->specularExponent) + std::pow(dot, 3.0f) * 0.25f);

		buf[x * 4 + 0] = (sunLighting->modelSpecularColor.x * spec * 255);
		buf[x * 4 + 1] = (sunLighting->modelSpecularColor.y * spec * 255);
		buf[x * 4 + 2] = (sunLighting->modelSpecularColor.z * spec * 255);
		buf[x * 4 + 3] = 255;
  }
  return;
 }
#endif
	// TODO move to a shader
	for (int x = 0; x < size; ++x) {
		const float3 dir = (cdir + (xdif * (x + 0.5f)) / size + (ydif * (y + 0.5f)) / size).Normalize();
		const float dot  = std::max(0.0f, dir.dot(sky->GetLight()->GetLightDir()));
		const float spec = std::min(1.0f, std::pow(dot, sunLighting->specularExponent) + std::pow(dot, 3.0f) * 0.25f);

		buf[x * 4 + 0] = (sunLighting->modelSpecularColor.x * spec * 255);
		buf[x * 4 + 1] = (sunLighting->modelSpecularColor.y * spec * 255);
		buf[x * 4 + 2] = (sunLighting->modelSpecularColor.z * spec * 255);
		buf[x * 4 + 3] = 255;
	}
}

void CubeMapHandler::CreateSpecularFace(
	unsigned int texType,
	unsigned int size,
	const float3& cdir,
	const float3& xdif,
	const float3& ydif
) {
	RECOIL_DETAILED_TRACY_ZONE;
	for (int y = 0; y < size; ++y) {
		CreateSpecularFacePart(texType, size, cdir, xdif, ydif, y, &specTexFaceBuf[y * size * 4]);
	}

#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) {
		rendering::OriginalNativeCubeTextures().SpecularWrite(specularTexID, texType - GL_TEXTURE_CUBE_MAP_POSITIVE_X, 0, size, specTexFaceBuf);
		return;
	}
#endif
	//! note: no mipmaps, cubemap linear filtering is broken
	glTexImage2D(texType, 0, GL_RGBA8, size, size, 0, GL_RGBA, GL_UNSIGNED_BYTE, &specTexFaceBuf[0]);
}

void CubeMapHandler::UpdateSpecularFace(
	unsigned int texType,
	unsigned int size,
	const float3& cdir,
	const float3& xdif,
	const float3& ydif,
	unsigned int y,
	unsigned char* buf
) {
	RECOIL_DETAILED_TRACY_ZONE;
	CreateSpecularFacePart(texType, size, cdir, xdif, ydif, y, buf);

#ifdef RECOIL_METAL4_LIVE_SCENE
	if (nativeTextureSource) {
		rendering::OriginalNativeCubeTextures().SpecularWrite(specularTexID, texType - GL_TEXTURE_CUBE_MAP_POSITIVE_X, y, 1, std::span<const uint8_t>(buf, size_t(size) * 4));
		return;
	}
#endif
	glTexSubImage2D(texType, 0, 0, y, size, 1, GL_RGBA, GL_UNSIGNED_BYTE, buf);
}

