-- SPDX-License-Identifier: GPL-2.0-or-later
-- Selected31657 source producer. This staged adapter is inactive until every
-- original program/pass and global texture-history writer is connected.
if gadgetHandler:IsSyncedCode() then return false end
local path = "LuaRules/Gadgets/cus_gl4.lua"
if not Platform or Platform.renderBackend ~= "Metal4" then
 local raw = assert(VFS.LoadFile(path, VFS.ZIP_ONLY))
 local fn = assert(loadstring(raw, "@" .. path .. " [archive]"))
 setfenv(fn, getfenv(1))
 return fn()
end
local family = assert(gl.NativeCUSSource, "Native CUS source family unavailable")
assert(family.Available(), "Original CUS program/pass/resource consumers are not all connected")
local context = family.CreateContext()
local parent = getfenv(1)
local env = setmetatable({}, {__index=parent})
local privateGL = setmetatable({}, {__index=gl})
local privateVFS = setmetatable({}, {__index=VFS})
env.gl, env.VFS = privateGL, privateVFS
for _, name in ipairs({"GetVBO", "GetVAO", "CreateShader", "GetShaderLog",
 "GetActiveUniforms", "GetUniformLocation", "UseShader", "DeleteShader",
 "Uniform", "UniformInt", "Texture", "DeleteTexture", "ColorMask",
 "DepthMask", "DepthTest", "Culling", "Blending", "ClipDistance",
 "SetUnitBufferUniforms"}) do
 privateGL[name] = context[name]
end
privateGL.NativeCUSSourceReady = context.Ready
privateVFS.LoadFile = function(file, modes)
 return family.LoadSource(file, modes)
end
privateVFS.Include = function(file, customEnv, modes)
 local source = family.LoadSource(file, modes or VFS.ZIP)
 local fn = assert(loadstring(source, "@" .. file))
 setfenv(fn, customEnv or env)
 return fn()
end
privateGL.LuaShader = privateVFS.Include("modules/graphics/luashader.lua")
context.SetBinResolver(function(kind, id)
 local defID
 if kind == 0 then defID = Spring.GetUnitDefID(id)
 elseif kind == 1 then defID = -assert(Spring.GetFeatureDefID(id))
 elseif kind == 2 then defID = id
 else error("Unknown original CUS object kind") end
 return assert(GG.CUSGL4.GetUniformBinID(defID))
end)
-- Original31657 init.lua require is uncached Include, including on reload.
-- Keep the actual calling environment and actual archive-first Include default;
-- every dependency still crosses this family's observed source identity loader.
env.require = function(file, customEnv, modes)
 if customEnv == nil then
  local ok, callerEnv = pcall(getfenv, 3)
  if not ok then error("require(" .. file .. "): called as a tail call", 2) end
  customEnv = callerEnv
 end
 return privateVFS.Include(file .. ".lua", customEnv, modes)
end
local raw = family.LoadSource(path, VFS.ZIP_ONLY)
local adapted = family.PrepareSource(raw)
local function once(from, to)
 local i, j = string.find(adapted, from, 1, true)
 assert(i and not string.find(adapted, from, j+1, true), "Unexpected CUS startup source shape")
 adapted = string.sub(adapted,1,i-1) .. to .. string.sub(adapted,j+1)
end
once('local function initBinsAndTextures()', [=[local canonicalArmNormal = "unittextures/arm_normal.dds"
local aliasArmNormal = "unittextures/Arm_normal.dds"
local useCanonicalArmNormal = VFS.FileExists(canonicalArmNormal, VFS.ZIP_ONLY)
 and not VFS.FileExists(canonicalArmNormal, VFS.RAW_ONLY)
 and not VFS.FileExists(aliasArmNormal, VFS.RAW_ONLY)
local function resolvedNormalPath(path)
 if useCanonicalArmNormal and path == aliasArmNormal then return canonicalArmNormal end
 return path
end
local function initBinsAndTextures()]=])
once('local normalTex = GetNormal(nil, featureDef)', 'local normalTex = resolvedNormalPath(GetNormal(nil, featureDef))')
once('local normalTex = GetNormal(unitDef, nil)', 'local normalTex = resolvedNormalPath(GetNormal(unitDef, nil))')
local fn = assert(loadstring(adapted, "@" .. path .. " [native source]"))
setfenv(fn, env)
local result = fn()
local originalInfo = gadget.GetInfo
function gadget:GetInfo()
 local info = originalInfo(self)
 -- This family has its own strict readiness test; it does not grant generic
 -- GL4 or change Platform.glHaveGL4 for the engine or any other gadget.
 info.depends = nil
 return info
end
return result
