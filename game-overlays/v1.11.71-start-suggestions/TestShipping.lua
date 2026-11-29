-- Offline application test: load the exact shipped / official Lua widget with
-- actual pinned BAR Base64 + JSON and LuaTeX's zlib. Stub only engine/widget calls.
local root = assert(arg[1], "pass ledger directory")
loadstring = loadstring or load
local function fromFixture(name, env)
	return assert(loadfile(root .. "/fixtures/" .. name, "t", env or _G))()
end
local json = fromFixture("json.lua")
local base64 = fromFixture("base64.lua")
local testData = {
	positions = {
		P1 = { x = 100, y = 200 },
		P2 = { x = 200, y = 300 },
		Base = { x = 150, y = 250 },
	},
	team = {
		{ playersPerTeam = 1, teamCount = 2, sides = {
			{ starts = { { spawnPoint = "P1", baseCenter = "Base", role = "front" } } },
			{ starts = { { spawnPoint = "P2", role = "air" } } },
		} },
	},
}
local supplied = base64.Encode(zlib.compress(json.encode(testData)))
local badJSON = base64.Encode(zlib.compress("{ invalid"))
local danglingPoint = base64.Encode(zlib.compress(json.encode({
	positions = testData.positions,
	team = { { playersPerTeam = 1, teamCount = 2, sides = { { starts = { { spawnPoint = "missing" } } } } } },
})))
local missingSchema = base64.Encode(zlib.compress(json.encode({ positions = testData.positions })))

local function check(widgetPath, payload, teamCount, expected)
	local logs, fonts, deletedFonts = {}, {}, {}
	local removals, decompressions = 0, 0
	local widget = {}
	local opts = { mapmetadata_startpos = payload, mapmetadata_startboxes_set = "kept", mapmetadata_startbox_override = "kept", other = "kept" }
	local tables = setmetatable({
		map = function(list, f)
			local result = {}
			for key, value in pairs(list) do result[key] = f(value) end
			return result
		end,
		toString = function() return "(topology)" end,
	}, { __index = table })
	local env = setmetatable({
		widget = widget,
		Game = { startPosType = 2 },
		Spring = {
			GetModOptions = function() return opts end,
			GetGaiaTeamID = function() return 999 end,
			GetTeamInfo = function(team) return team, 0, false, false, "", team end,
			GetAllyTeamList = function()
				local teams = { 999 }
				for team = 1, teamCount do teams[#teams + 1] = team end
				return teams
			end,
			GetTeamList = function(team)
				assert(expected ~= "api_error", "unrelated engine API failure")
				return { team }
			end,
			GetViewGeometry = function() return 1024, 768 end,
			GetConfigString = function(_, default) return default end,
			SetLogSectionFilterLevel = function() end,
			Log = function(_, level, msg) logs[#logs + 1] = { level, msg } end,
		},
		LOG = { INFO = "info", WARNING = "warning" },
		gl = {
			LoadFont = function()
				local handle = {}
				fonts[#fonts + 1] = handle
				return handle
			end,
			DeleteFont = function(handle)
				assert(handle ~= nil)
				deletedFonts[#deletedFonts + 1] = handle
			end,
		},
		VFS = { ZlibDecompress = function(bytes)
			decompressions = decompressions + 1
			local text = zlib.decompress(bytes)
			assert(type(text) == "string" and #text > 0, "Invalid zlib")
			return text
		end },
		Json = json,
		require = function(module)
			assert(module == "common/luaUtilities/base64")
			return base64
		end,
		table = tables,
		widgetHandler = { RemoveWidget = function()
			removals = removals + 1
			widget:Shutdown()
		end },
	}, { __index = _G })
	local inspector = fromFixture(widgetPath, env)
	if expected == "api_error" then
		local ok, err = pcall(widget.Initialize, widget)
		assert(not ok and err:find("unrelated engine API failure", 1, true) and #logs == 0 and #fonts == 0)
		return
	end
	widget:Initialize()
	local names = { absent = 0, empty = 0, valid = 2, unmatched = 0, corrupt = 0, baseline = 2 }
	assert(#fonts == names[expected], "unexpected font loads for " .. expected)
	assert(opts.mapmetadata_startpos == payload and opts.mapmetadata_startboxes_set == "kept" and
		opts.mapmetadata_startbox_override == "kept" and opts.other == "kept" and env.Game.startPosType == 2,
		"game or unrelated modoption was mutated")
	if expected == "valid" then
		assert(removals == 0 and decompressions == 1 and #deletedFonts == 0)
		local positions = inspector.getStartPositions()
		assert(#positions == 2 and positions[1][1].name == "P1" and positions[1][1].role == "front")
		assert(positions[1][1].spawnPoint.x == 100 and positions[1][1].spawnPoint.z == 200)
		assert(positions[1][1].baseCenter.x == 150 and positions[1][1].baseCenter.z == 250)
		assert(positions[2][1].role == "air" and positions[2][1].baseCenter == nil)
		widget:Shutdown()
		assert(#deletedFonts == 2 and deletedFonts[1] == fonts[1] and deletedFonts[2] == fonts[2])
	else
		assert(removals == 1 and #deletedFonts == #fonts and inspector.getStartPositions() == nil)
		if expected == "absent" or expected == "empty" or expected == "baseline" then
			assert(decompressions == 0)
		end
	end
	local warnings = {}
	for _, entry in ipairs(logs) do
		if entry[1] == env.LOG.WARNING then warnings[#warnings + 1] = entry[2] end
	end
	if expected == "corrupt" then
		assert(#warnings == 1 and warnings[1]:find("Invalid mapmetadata_startpos;", 1, true) == 1)
	elseif expected == "baseline" then
		assert(#warnings == 1 and warnings[1] == "No modoption start position data found")
	else
		assert(#warnings == 0)
	end
end

for _, source in ipairs({ "widget-release.lua" }) do
	check(source, nil, 2, "baseline")
end
for _, source in ipairs({ "widget-shipping-staged.lua" }) do
	check(source, nil, 2, "absent")
	check(source, "", 2, "empty")
	check(source, supplied, 2, "valid")
	check(source, supplied:gsub("=+$", ""), 2, "valid")
	check(source, supplied, 3, "unmatched")
	check(source, "AAAA", 2, "corrupt")
	check(source, badJSON, 2, "corrupt")
	check(source, danglingPoint, 2, "corrupt")
	check(source, missingSchema, 2, "corrupt")
	check(source, false, 2, "corrupt")
	check(source, supplied, 2, "api_error")
end
print("PASS: 1 exact shipping-base negative control + 11 shipping-patched widget initializer cases.")
