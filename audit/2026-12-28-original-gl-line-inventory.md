# Original OpenGL line primitive inventory — 2026-12-28

## Purpose and provenance

Three independent read-only reviews of the original BAR video game's graphical rendering source were performed. Each reviewer examined the same scope independently, rather than splitting the codebase. The aim was to distinguish line primitives from visually line-like filled shapes, polygon wireframe state, masks and shader-generated graphics. No gameplay or simulation behavior was changed or evaluated in this audit. No runtime draw frequency or performance claim follows from a static reference count.

Pinned original sources:

- [RecoilEngine — 01efdf43121dfd40d105649ef7eb89a8804662d9](https://github.com/beyond-all-reason/RecoilEngine/tree/01efdf43121dfd40d105649ef7eb89a8804662d9)
- [Beyond-All-Reason — a61703336e586233f242376ec3b7855d00855ff5](https://github.com/beyond-all-reason/Beyond-All-Reason/tree/a61703336e586233f242376ec3b7855d00855ff5)

## Independent results

| Reviewer | Recoil corpus | BAR corpus | Findings |
|---|---|---|---|
| A | 1,025 scoped graphics/UI files plus additional final-render token check | 1,091 files, exact blobs verified | 74 noncomment explicit line-mode references in Recoil; 262 in BAR; total 336 |
| B | 2,845 C/C++/Lua/GLSL text members | 1,328 graphics/UI/support files, all blob hashes verified | 273 wider lexical references in Recoil; 647 in BAR, including state, aliases, helpers and comments; 215 explicit BAR draw references, 45 ground-circle references, four polygon-wireframe activations |
| C | 571 scoped engine files | 1,079 files | 78 explicit line-token references in Recoil; 262 in BAR; total 340 |

The narrower explicit-token audits agree on BAR's 262 references; they differ by four Recoil references because their measured source scopes and filtering criteria differ. These are not 336–340 unique features, draw calls per frame, or GPU bottlenecks. The wider lexical scan preserves helper calls and state changes separately; its counts must not be added to the narrow totals.

## Graphical line families

The line numbers below refer to the pinned revisions, not the moving default branches.

| Family | Original graphical primitive or state | Representative source evidence |
|---|---|---|
| Generic ground-circle outlines | GL_LINE_LOOP | [glExtra.cpp:54,71](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/GL/glExtra.cpp#L54-L71); [LuaOpenGL.cpp:2190](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Lua/LuaOpenGL.cpp#L2190) |
| Generic wire sphere, cylinder, box | Indexed GL_LINES | [glExtra.cpp:354,369,406](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/GL/glExtra.cpp#L354-L406) |
| Shared line renderer and generic API mode dispatch | GL_LINES, GL_LINE_STRIP, GL_LINE_LOOP; adjacency accepted as a mode, not evidence of active adjacency draws | [LineDrawer.h:104–113](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/LineDrawer.h#L104-L113), [LineDrawer.cpp:70–81](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/LineDrawer.cpp#L70-L81), [LuaVAOImpl.cpp:207–211](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Lua/LuaVAOImpl.cpp#L207-L211) |
| Minimap and HUD graphics | Lines, strips, loops | [MiniMap.cpp:1328 onward](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Game/UI/MiniMap.cpp#L1328), [HUDDrawer.cpp:232–256](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/HUDDrawer.cpp#L232-L256) |
| Map annotations | GL_LINES | [InMapDrawView.cpp:205–210](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Rendering/InMapDrawView.cpp#L205-L210) |
| GUI borders | GL_LINE_LOOP, distinct from filled geometry | [GuiElement.cpp:137–161](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/aGui/GuiElement.cpp#L137-L161) |
| Statistics, profiling, graphs | Lines and strips; some visually line-like graph elements use triangles | [graph.lua:1376–1449](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Include/graph.lua#L1376-L1449), [dbg_frame_grapher.lua:380](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/dbg_frame_grapher.lua#L380) |
| PiP graphical overlay | Lines, strips, loops, plus separate polygon-line state | [gui_pip.lua:5040–5095](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_pip.lua#L5040-L5095) |
| Construction grid and blueprint outlines | GL_LINES and GL_LINE_STRIP | [gui_building_grid_gl4.lua:300](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_building_grid_gl4.lua#L300), [api_blueprint.lua:732–736](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/api_blueprint.lua#L732-L736) |
| Generic displayed field borders | GL_LINES; separate filled triangles | [reclaim_field_renderer_gl4.lua:583–588](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Include/reclaim_field_renderer_gl4.lua#L583-L588) |
| Map markers and editor gizmos | Dynamic GL_LINES / GL_LINE_STRIP | [gui_point_tracker.lua:296](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_point_tracker.lua#L296), [gizmo3d_gl4.lua:745](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Include/gizmo3d_gl4.lua#L745) |
| Selection outlines | Explicit line loop and separate polygon-wireframe state | [gui_selectionbox.lua:149–179](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_selectionbox.lua#L149-L179), [line loop at 334](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_selectionbox.lua#L334) |

Additional categories in the static inventory are ordinary game range **display outlines** (line loops, not their associated game computations), interface previews, world/debug drawings, editor and placement visualization, graph helper modes, and the general Lua graphics dispatch. Relevant editor files include cmd_terraform_brush, cmd_startpos_tool, cmd_clone_tool, cmd_decal_placer, cmd_feature_placer, cmd_grass_brush, cmd_light_placer, cmd_metal_brush, cmd_splat_painter, cmd_unit_placer, cmd_weather_brush, and the Rml terrain editor. These use various explicit lines, strips or loops.

### PiP qualification

The pinned BAR revision uses the large original `gui_pip.lua` rather than the newer split widget structure. Depending on how alias-mediated calls are counted, the independent reviews found 33–36 explicit line drawing references in the old PiP file, plus a ground-circle helper and separate polygon-line state. This is not proof that a particular outline appears inside the pane at runtime or that the Metal4 route has the same topology.

## Distinguish line-like graphics from line primitives

| Original source family | Actual original rendering form |
|---|---|
| Polygon wireframe | GL_LINE polygon mode: boundary rasterization rather than explicit line vertex submission |
| FlowUI rounded or filled decorative shapes | Quads or triangle fans, not necessarily line primitives |
| Outline shader | [Stencil and triangle strips](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gfx_outline_shader_gl4.lua#L700-L718) |
| Procedural diagonal-line effect | [Triangles](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gfx_fog_diaglines_gl4.lua#L246-L252) |
| Ground quad | [Triangle strip](https://github.com/beyond-all-reason/RecoilEngine/blob/01efdf43121dfd40d105649ef7eb89a8804662d9/rts/Lua/LuaOpenGL.cpp#L2274-L2297), distinct from ground circle |
| UI build-square visuals | [Triangle strips](https://github.com/beyond-all-reason/Beyond-All-Reason/blob/a61703336e586233f242376ec3b7855d00855ff5/luaui/Widgets/gui_buildsquare_gl4.lua#L2347-L2405) |
| Selectable visual geometry, team platters and several healthbar paths | Points, stencil and/or triangle strips; not necessarily line raster |

A filled rectangle normally requires triangles on Metal. An outline, polygon wireframe, and filled/masked surface are separate graphical contracts even when the resulting picture appears similar. A primitive classification alone does not prove that a different renderer preserves width, antialiasing, alpha, clipping, closure, or texture coordinates.

## Status and limits

- These are static, pinned-source inventories; dynamic dispatch and opaque/generated primitive modes may require additional evidence.
- The three reviewers did not run the game, edit engine code, or conduct a new benchmark.
- A separate existing Metal4 source audit found eight ordinary graphical input families mapping to six triangle-strip submission locations. Those locations did not fire in the recorded 98-frame ultra-view test; shared CPU line expansion also did not fire in a recorded 1,451-frame ordinary far-view test. Other combined batches were not individually attributable. This is not evidence that all line paths are inactive in general gameplay.
- The current Metal4 path for any particular original graphical primitive remains to be established independently, using exact version and runtime activation evidence. No blanket conversion, adoption or release is implied.
