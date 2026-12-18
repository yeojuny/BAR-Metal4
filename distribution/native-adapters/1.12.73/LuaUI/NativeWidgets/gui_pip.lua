-- SPDX-License-Identifier: GPL-2.0-or-later
-- Execute the exact original PiP widget with its private native program family.
-- Unsynced rendering only; original state, images and NoGS invocations remain.
local archivePath = "LuaUI/Widgets/gui_pip.lua"
local expectedSourceSHA512 = "6b1a2d46cacd17f95a703c56b2e77b150fa00b2b793d1218a032f8b06aadf0e43ec597d837f19924f3a6bf43f2557ee47e8baaacbabb217532e0d86ce57a531d"
local environment = getfenv and getfenv(1) or _ENV
local native = Platform and Platform.renderBackend == "Metal4"
local source, rawSource
if native then
	if type(gl.LoadOriginalRendererSource) ~= "function" then error("[BAR Metal4] Original renderer source loader unavailable") end
	rawSource, source = gl.LoadOriginalRendererSource(archivePath)
else
	source = VFS.LoadFile(archivePath, VFS.ZIP_ONLY)
end
if type(source) ~= "string" then
	error("[BAR Metal4] Original archive PiP widget is unavailable")
end

if native then
	local sourceSHA512 = VFS.CalculateHash(rawSource, 1)
	if sourceSHA512 ~= expectedSourceSHA512 then
		error("[BAR Metal4] PiP native adapter requires review: original source identity changed")
	end
	if type(gl.NativeMiniMapStateRevision) ~= "function" then
		error("[BAR Metal4] Native minimap state revision is unavailable")
	end
	local function replaceOnce(original, replacement)
		local first, last = string.find(source, original, 1, true)
		if not first or string.find(source, original, last + 1, true) then
			error("[BAR Metal4] Verified PiP ownership adapter anchor is not unique")
		end
		source = string.sub(source, 1, first - 1) .. replacement .. string.sub(source, last + 1)
	end

	if not gl.NativePiP or not gl.NativePiP.Available() then
		error("[BAR Metal4] Original PiP complete native consumer is unavailable")
	end
	local privateGL = setmetatable(gl.NativePiP.CreateContext(), {__index = gl})
	privateGL.LuaShader = {isGeometryShaderSupported = false}
	privateGL.Uniform = privateGL.UniformFloat
	environment = setmetatable({gl = privateGL}, {__index = environment})
	-- Mark only the original forwarded DrawInMiniMap invocation. Its outer
	-- pcall and original viewport/matrix cleanup keep their existing behavior.
	replaceOnce("pcall(drawFunc, w, minimapWidth, minimapHeight)",
		"pcall(gl.RunMiniMapCallback, drawFunc, w, minimapWidth, minimapHeight)")
	-- BAR-AppleSilicon-App thread-06ai found this original command-queue flush
	-- missing its NoGS branch. Keep current31657 four-corner topology here.
	replaceOnce("\t\t\t\tGL4SetPrimUniforms(c.shader, c.uniformLocs)\n"
		.. "\t\t\t\tc.vao:DrawArrays(GL.POINTS, c.count)\n\t\t\t\tgl.UseShader(0)\n",
		"\t\t\t\tGL4SetPrimUniforms(c.shader, c.uniformLocs)\n"
		.. "\t\t\t\tif gl4Prim.useGeometryShader then\n\t\t\t\t\tc.vao:DrawArrays(GL.POINTS, c.count)\n"
		.. "\t\t\t\telse\n\t\t\t\t\tc.vao:DrawArrays(GL.TRIANGLE_STRIP, 4, 0, c.count)\n\t\t\t\tend\n\t\t\t\tgl.UseShader(0)\n")

	-- Follow real state writes, including PiP's later reacquisition. A same-value
	-- true written by ordinary Minimap is a new owner, not PiP's old claim.
	local findFrom, acquisitions = 1, 0
	while true do
		local first, last = string.find(source, "gl.SlaveMiniMap(true)", findFrom, true)
		if not first then break end
		source = string.sub(source, 1, first - 1) .. "nativePiP.acquire()" .. string.sub(source, last + 1)
		findFrom = first + #"nativePiP.acquire()"
		acquisitions = acquisitions + 1
	end
	if acquisitions ~= 6 then error("[BAR Metal4] Verified PiP acquisition count changed") end

	replaceOnce("\tWG.minimap = {}\n",
		"\tWG.minimap = {}\n\tnativePiP.minimapAPI = WG.minimap\n")
	replaceOnce('\tWG["pip" .. pipNumber] = {}\n',
		'\tWG["pip" .. pipNumber] = {}\n\tnativePiP.pipAPI = WG["pip" .. pipNumber]\n')
	replaceOnce("\t\tWG.pip_minimap = pipApi\n",
		"\t\tWG.pip_minimap = pipApi\n\t\tnativePiP.minimapAlias = WG.pip_minimap\n")

	replaceOnce("\t-- Restore minimap if we were in minimap mode\n\tif isMinimapMode then\n",
		"\t-- Restore only state actually acquired and still owned by this PiP.\n"
		.. "\tif isMinimapMode then\n\t\tif nativePiP.owns() then\n")
	replaceOnce("\t\t-- Re-enable the gui_minimap widget if it exists\n",
		"\t\telse\n"
		.. "\t\t\tSpring.Echo('[BAR Metal4] Original PiP cleanup: unacquired or transferred minimap state preserved')\n"
		.. "\t\tend\n"
		.. "\t\t-- Preserve the original request even when Initialize failed before acquisition.\n"
		.. "\t\t-- Re-enable the gui_minimap widget if it exists\n")

	replaceOnce('\tWG["pip" .. pipNumber] = nil\n\tif isMinimapMode then\n\t\tWG.pip_minimap = nil\n\t\tWG.minimap = nil\n\tend\n',
		"\tif nativePiP.pipAPI ~= nil and WG['pip'..pipNumber] == nativePiP.pipAPI then\n"
		.. "\t\tWG['pip'..pipNumber] = nil\n\tend\n"
		.. "\tif isMinimapMode then\n"
		.. "\t\tif nativePiP.minimapAlias ~= nil and WG.pip_minimap == nativePiP.minimapAlias then\n"
		.. "\t\t\tWG.pip_minimap = nil\n\t\tend\n"
		.. "\t\tif nativePiP.minimapAPI ~= nil and WG['minimap'] == nativePiP.minimapAPI then\n"
		.. "\t\t\tWG['minimap'] = nil\n\t\tend\n\tend\n"
		.. "\tnativePiP.lease, nativePiP.pipAPI, nativePiP.minimapAPI, nativePiP.minimapAlias = nil, nil, nil, nil\n")

	source = [[
local nativePiP = {}
function nativePiP.acquire()
	local _, expected = gl.NativeMiniMapStateRevision()
	gl.SlaveMiniMap(true)
	local current = gl.NativeMiniMapStateRevision()
	-- Reentrant callbacks can transfer ownership before the setter returns.
	nativePiP.lease = expected ~= nil and current == expected and current or nil
end
function nativePiP.owns()
	return nativePiP.lease ~= nil and gl.NativeMiniMapStateRevision() == nativePiP.lease
end
]] .. source
	Spring.Echo("[BAR Metal4] Original PiP: exact native programs, original NoGS invocations, and verified minimap ownership")
end

local compile = loadstring or load
local chunk, loadError = compile(source, "@" .. archivePath .. " [native PiP adapter]")
if not chunk then error(loadError) end
if setfenv then setfenv(chunk, environment) end
return chunk()
