function gadget:GetInfo()
 return {name="Local Equal400 deterministic scene",desc="Isolated QA-only fixture",author="local",layer=900498,enabled=true}
end
local scene=VFS.Include("LuaRules/Configs/Equal400Sync.lua")
local key="Equal400SyncReceiptV2"
if not gadgetHandler:IsSyncedCode() then
 local function relay(_,f,kind,bytes)
  if Script.LuaUI("Equal400SyncReceiptV2") then Script.LuaUI.Equal400SyncReceiptV2(f,kind,bytes) end
 end
 function gadget:Initialize() gadgetHandler:AddSyncAction(key,relay) end
 function gadget:Shutdown() gadgetHandler:RemoveSyncAction(key) end
 return
end
local S=Spring
local team=0
local ids,shields={},{}
local roster,packF32,packU32={},assert(VFS.PackF32),assert(VFS.PackU32)
local frames,background={},nil
local issued=false
local function def(n) return assert(UnitDefNames[n] or UnitDefNames[scene.alias[n]],"missing original UnitDef: "..n) end
local function init()
 assert(#scene.spots==200)
 local gaia=S.GetGaiaTeamID()
 assert(team~=gaia)
 local before=S.GetAllUnits();table.sort(before);assert(#before==2)
 local bg={packU32(#before)}
 for _,id in ipairs(before) do
  local x,y,z=S.GetUnitPosition(id)
  bg[#bg+1]=packU32(id)..packU32(assert(S.GetUnitDefID(id)))..packU32(S.GetUnitTeam(id))..packF32({x,y,z})
 end
 background=table.concat(bg);assert(#background==52)
 for index,p in ipairs(scene.spots) do
  local u=def(index<=174 and "legcomlvl3" or "armseer")
  local id=assert(S.CreateUnit(u.name,p[1],math.floor(S.GetGroundHeight(p[1],p[2])),p[2],0,team))
  assert(S.GetUnitDefID(id)==u.id and S.GetUnitTeam(id)==team)
  ids[#ids+1]=id
 end
 local fx,fz=math.floor(Game.mapSizeX*.47),math.floor(Game.mapSizeZ*.46)
 for k=0,3 do
  local x,z=fx-1120+k*180,fz+750
  shields[#shields+1]=assert(S.CreateUnit(def("armgate").name,x,math.floor(S.GetGroundHeight(x,z)),z,0,team))
 end
 table.sort(ids); table.sort(shields)
 -- Apply the original fixture's hold fire once, in synced, fixed frame order.
 assert(S.GiveOrderToUnitArray(ids,CMD.FIRE_STATE,{0},0)==200)
 for _,list in ipairs({ids,shields}) do
  for _,id in ipairs(list) do
   assert(S.GetUnitTeam(id)==team)
   roster[#roster+1]=id;roster[#roster+1]=assert(S.GetUnitDefID(id))
  end
 end
 S.Echo("[EQUAL400-SYNC-SPAWN]",142,200,4)
end
local function packFrame(f)
 local values={}
 for p=1,#roster,2 do
  local id=roster[p]
  assert(S.ValidUnitID(id) and not S.GetUnitIsDead(id) and S.GetUnitDefID(id)==roster[p+1] and S.GetUnitTeam(id)==team)
  local x,y,z=S.GetUnitPosition(id);local vx,vy,vz=S.GetUnitVelocity(id);local hd=S.GetUnitHeading(id)
  for _,v in ipairs({x,y,z,vx,vy,vz,hd}) do values[#values+1]=v end
 end
 assert(#values==204*7)
 frames[#frames+1]=packU32(f) .. assert(packF32(values))
end
function gadget:GameFrame(f)
 if f==142 then init() end
 if f>=300 and f<=1020 and f%30==0 then S.AddTeamResource(team,"energy",200000);S.AddTeamResource(team,"metal",200000) end
 if f==scene.move then
  assert(not issued and #ids==200)
  local x,z=scene.target[1],scene.target[2];local y=S.GetGroundHeight(x,z)
  assert(S.GiveOrderToUnitArray(ids,CMD.MOVE,{x,y,z},0)==200)
  issued=true
  S.Echo("[EQUAL400-SYNC-MOVE]",f,#ids,x,z)
 end
 if f==799 or f==801 then packFrame(f) end
 for k,p in ipairs(scene.phases) do
  if f>=p+6 and f<=p+61 then
   assert((k<=7 and not issued) or (k>7 and issued))
   packFrame(f)
   break
  end
 end
 -- Only publish receipts after the last render window (no sync action work while timing).
 if f==scene.receipt then
  assert(issued and #frames==786 and #roster==408 and background)
  SendToUnsynced(key,f,"background",background)
  SendToUnsynced(key,f,"roster",packU32(roster))
  SendToUnsynced(key,f,"trajectory",table.concat(frames))
  frames={}
 end
end
