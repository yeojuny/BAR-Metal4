/* GPL v2 or later. */
#pragma once
#include "Rendering/Backend/NativeMiniMapData.h"
#include "Rendering/Backend/NativeTerrainShadingWindow.h"

namespace rendering {
// Named-SMF exact partial producer only, never a normal minimap source.
// Full StandardShading sources retain NativeMiniMapBackground unchanged.
struct NativeTerrainShadingPartialSource {
 uint64_t writeRevision=0;
 std::shared_ptr<const ScreenTexture> base;
 NativeMiniMapLighting lighting;
 NativeTerrainShadingWindow heights;
};
struct NativeTerrainShadingCapture {
 std::shared_ptr<const NativeMiniMapBackground> full;
 std::shared_ptr<const NativeTerrainShadingPartialSource> partial;
};
}
