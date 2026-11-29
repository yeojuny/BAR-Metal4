-- Execute the exact old and new discovery functions with the pinned package's
-- real file inventory. This is not a full LuaUI or game run.
local path = assert(arg[1]); local inventory = dofile(path .. "/inventory.lua")
local declared = {}; for _, n in ipairs(inventory.modules) do declared[n] = true end
local function read(name)
  if fixtureFiles then return assert(fixtureFiles[name]) end
  local f = assert(io.open(path .. "/" .. name, "rb"))
  local s = f:read("*a"); f:close(); return s
end
-- Confirm the native adapter's debug source range using the same Lua parser.
local function verifyCallerRange(name, first, last)
  local lines={}
  for l in (read(name).."\n"):gmatch("(.-)\n") do lines[#lines+1]=l end
  assert(lines[first]:find("function widgetHandler:LoadWidget(",1,true)==1)
  local snippet=string.rep("\n",first-2).."local widgetHandler={}\n"..table.concat(lines,"\n",first,last).."\nreturn widgetHandler.LoadWidget"
  local compile=assert((loadstring or load)(snippet,"@"..name))
  local info=debug.getinfo(compile(),"S")
  assert(info.linedefined==first and info.lastlinedefined==last)
end
verifyCallerRange("barwidgets.original.lua",1269,1443)
verifyCallerRange("barwidgets.candidate.lua",1307,1481)
local function extract(name)
  local s=read(name)
  local first=assert(s:find("local zipOnly = {",1,true))
  local last=assert(s:find("-- Catches absolutely",first,true))
  return s:sub(first,last-1).."\nreturn loadWidgetFiles\n"
end
local function run(name, mode, rawPaths, changed)
  local looked, logs, active = {}, {}, {}
  local paths = rawPaths or inventory.paths
  local env=setmetatable({}, {__index=_G})
  env.vfsRaw="raw"
  env.vfsLoadFile=function(file,mode)
    local p=file:lower():gsub("\\","/")
    return (changed and changed[p]) and ("changed:"..p) or p
  end
  env.VFS={CalculateHash=function(text,method)
    assert(method==1); return inventory.hashes[text]
  end}
  env.vfsDirList=function(folder,pattern,vfs)
    local out={}
    folder=folder:lower():gsub("\\","/")
    for _, file in ipairs(paths) do
      local canonical=file:lower():gsub("\\","/")
      if canonical:sub(1,#folder)==folder and not canonical:sub(#folder+1):find("/",1,true) then
        out[#out+1]=file
      end
    end
    return out
  end
  env.vfsSubDirs=function(folder)
    local out, seen = {}, {}
    folder=folder:lower():gsub("\\","/")
    for _,file in ipairs(paths) do
      local canonical=file:lower():gsub("\\","/")
      if canonical:sub(1,#folder)==folder then
        local sub=canonical:sub(#folder+1):match("^([^/]+/)")
        if sub and not seen[sub] then seen[sub]=true;out[#out+1]=folder..sub end
      end
    end
    table.sort(out); return out
  end
  env.tableAppend=function(dst,src)for _,v in ipairs(src)do dst[#dst+1]=v end end
  env.tableInsert=table.insert;env.unsortedWidgets=active;env.Yield=function()end
  env.spEcho=function(s)logs[#logs+1]=s end
  env.widgetHandler={LoadWidget=function(self,p,zip)
    looked[#looked+1]=p
    -- Every unknown file still goes through the real discovery call.
    if declared[p:lower():gsub("\\","/")] or p:find("unknown_bad",1,true) then return nil end
    return p
  end}
  local compile
  if setfenv and loadstring then
    compile=assert(loadstring(extract(name),"fixture"))
    setfenv(compile,env)
  else compile=assert(load(extract(name),"fixture", "t",env)) end
  local func=compile()
  func("luaui/widgets/",mode);func("luaui/rmlwidgets/",mode)
  return looked,logs,active
end
local function equal(a,b)
  assert(#a==#b,string.format("LENGTH %d != %d",#a,#b))
  for i=1,#a do assert(a[i]==b[i],tostring(i)..": "..tostring(a[i]).." != "..tostring(b[i])) end
end
local old=run("barwidgets.original.lua","zip")
local got,logs=run("barwidgets.candidate.lua","zip")
local expected, missing={},{}
for _,p in ipairs(old) do
  if declared[p] then missing[#missing+1]=p else expected[#expected+1]=p end
end
equal(got,expected);assert(#missing==26 and #logs==26)
local r1=run("barwidgets.original.lua","raw")
local r2=run("barwidgets.candidate.lua","raw")
equal(r1,r2)
-- Exact path normalization and no prefix/basename-wide skip. Unknown files and
-- similarly named raw widgets retain the original validation path.
local sample={"LuaUI\\Widgets\\cmd_terraform_brush_png.lua",
  "luaui/widgets/unknown_bad.lua","luaui/widgets/sub/cmd_terraform_brush_png.lua",
  "luaui/widgets/widget_selector.lua"}
local z1=run("barwidgets.original.lua","zip",sample)
local z2,zlog=run("barwidgets.candidate.lua","zip",sample)
assert(#z1==4 and #z2==3 and #zlog==1)
assert(z2[1]=="luaui/widgets/unknown_bad.lua")
assert(z2[2]=="luaui/widgets/widget_selector.lua")
assert(z2[3]=="luaui/widgets/sub/cmd_terraform_brush_png.lua")
local changed=run("barwidgets.candidate.lua","zip",sample,{["luaui/widgets/cmd_terraform_brush_png.lua"]=true})
equal(changed,z1)
local u1=run("barwidgets.original.lua","raw",sample)
local u2=run("barwidgets.candidate.lua","raw",sample);equal(u1,u2)
assert(#u1==3)
print(string.format("PASS: actual ZIP inventory %d discovery calls -> %d; %d library evaluations eliminated; raw unchanged (%d), unknown/selector/order preserved.\n",#old,#got,#missing,#r1))
