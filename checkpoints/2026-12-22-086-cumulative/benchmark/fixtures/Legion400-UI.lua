function widget:GetInfo()
 return {name="Local stock .87 mixed 200 benchmark",handler=true,desc="Loaded cannon dose: PiP-only QA",author="local",layer=900499,enabled=true}
end
local S=Spring
local scene=VFS.Include("LuaRules/Configs/Equal400Sync.lua")
assert(S.GetConfigInt("QAPiPCannonLoadedDose",0)==1)
local units,member={},{}
local registry,aa,cannon,original,attack,active,anchor,contextAnchor
local tables,saved={} ,{}
local frames,receipts,prepost={},{},{}
local camSet,configured,setup,armed,done=false,false,false,false,false
local lastTime,lastDraw,lastTick,lastPhase
local function config(phase) return scene.doses[(phase-1)%7+1] end
local function receive(f,kind,bytes)
 assert(f==scene.receipt and not receipts[kind])
 assert(#bytes==(kind=="roster" and 408*4 or kind=="background" and 52 or kind=="trajectory" and (204*7+1)*4*(14*56+2) or -1))
 receipts[kind]=true
 local file=assert(io.open("LuaUI/Config/loaded-cannon-"..kind..".bin","wb"))
 assert(file:write(bytes));assert(file:close())
end
function widget:Initialize() assert(widgetHandler:RegisterGlobal(widget,"Equal400SyncReceiptV2",receive)) end
function widget:Shutdown() widgetHandler:DeregisterGlobal(widget,"Equal400SyncReceiptV2") end
local function selectSubject()
 assert(S.GetMyTeamID()==0 and not S.GetSpectatingState())
 for _,class in ipairs({{"legcomlvl3",174},{"armseer",26}}) do
  local u=assert(UnitDefNames[class[1]] or UnitDefNames[scene.alias[class[1]]])
  local ids=S.GetTeamUnitsByDefs(0,{u.id});assert(#ids==class[2])
  for _,id in ipairs(ids) do units[#units+1]=id;member[id]=class[1] end
 end
 table.sort(units);assert(#units==200);S.SelectUnitArray(units)
end
local function selection()
 local ids=S.GetSelectedUnits();table.sort(ids);assert(#ids==200)
 for i=1,200 do assert(ids[i]==units[i]) end
 return table.concat(ids,":")
end
local function pip()
 local m=assert(WG.minimap);assert(m.isPipMinimapActive and m.isPipMinimapActive()==true)
 return m
end
local function viewport()
 pip()
 local v={S.GetViewGeometry()};assert(v[1]==1920 and v[2]==1080)
 local x,y,z=S.GetCameraPosition();local dx,dy,dz=S.GetCameraDirection()
 return ("%.6f:%.6f:%.6f:%.7f:%.7f:%.7f"):format(x,y,z,dx,dy,dz)
end
local function roster()
 assert(aa.usedElements==174 and cannon.usedElements==174 and aa.numVertices==1024 and cannon.numVertices==128)
 local first={}
 local seen={}
 for j=1,174 do
  local id=aa.indextoUnitID[j]
  assert(id and member[id]=="legcomlvl3" and not seen[id] and cannon.indextoUnitID[j]==id)
  seen[id]=true
  assert(aa.indextoInstanceID[j]==3400000+id and cannon.indextoInstanceID[j]==4500000+id)
  assert(aa.instanceData[(j-1)*aa.instanceStep+4]==400 and cannon.instanceData[(j-1)*cannon.instanceStep+4]==400)
  if j<=128 then first[j]=id end
 end
 return first,table.concat(first,":")
end
local wrapped
local function install()
 assert(WG.attackrange and WG.attackrange.setCursorUnitRange)
 WG.attackrange.setCursorUnitRange(false)
 WG.attackrange.setShiftOnly(false)
 assert(not WG.attackrange.getCursorUnitRange() and not WG.attackrange.getShiftOnly())
 local u=assert(UnitDefNames.legcomlvl3)
 assert(not u.onOffable and not u.customParams.onoffname and not u.customParams.rangexpscale)
 local a,c=WeaponDefs[u.weapons[4].weaponDef],WeaponDefs[u.weapons[5].weaponDef]
 assert(a.name=="legcomlvl3_aa_missile" and a.type=="MissileLauncher" and a.range==400)
 assert(c.name=="legcomlvl3_botcannon" and c.type=="Cannon" and c.range==400)
 registry=assert(WG.VBOTableRegistry)
 for _,side in ipairs({"ally","enemy"}) do
  for _,cls in ipairs({"ground","cannon","AA","nano","lrpc"}) do
   tables[#tables+1]=assert(registry[side..cls.."_attackrange_gl4"])
  end
 end
 aa,cannon=assert(registry.allyAA_attackrange_gl4),assert(registry.allycannon_attackrange_gl4)
 attack=assert(widgetHandler:FindWidget("Attack Range GL4"))
 original=assert(attack.DrawWorld)
 wrapped=function(self,inMini,...)
  local a=active
  -- World and non-PiP calls are never filtered or given different inputs.
  if not a then return original(self,inMini,...) end
  if not inMini then a.world=a.world+1;return original(self,inMini,...) end
  if not pip().isDrawingInPip then a.nonpip=a.nonpip+1;return original(self,inMini,...) end
  assert(cannon.VAO==a.vc and cannon.usedElements==174)
  local before=cannon.usedElements
  cannon.usedElements=a.n -- Only this genuine allycannon VBO; other classes unchanged.
  local ok,message=pcall(original,self,inMini,...)
  cannon.usedElements=before
  if not ok then error(message) end
  a.mini=a.mini+1
 end
 attack.DrawWorld=wrapped
end
local function context()
 local o={}
 for _,v in ipairs(tables) do
  -- Whole untouched inventory, actual IDs/order at untimed boundaries.
  if v~=cannon then
   local s={}
   for j=1,v.usedElements do s[j]=assert(v.indextoInstanceID[j]) end
   o[#o+1]=v.myName.."="..v.usedElements.."@"..table.concat(s,":")
  end
 end
 return table.concat(o,"|")
end
local function check(i)
 assert(attack.DrawWorld==wrapped and not WG.attackrange.getCursorUnitRange() and not WG.attackrange.getShiftOnly())
 local donors,key=roster()
 assert(not anchor or key==anchor);anchor=key
 local c=context()
 assert(not contextAnchor or contextAnchor==c);contextAnchor=c
 local n=config(i)
 for j=1,n do assert(cannon.indextoUnitID[j]==donors[j]) end
 return key,selection(),viewport(),n,c
end
local function start(i,f)
 local b=scene.phases[i];assert(f>=b and f<=b+4,"missed pre-window setup")
 local key,sel,cam,n,c=check(i)
 active={i=i,first=f,n=n,key=key,sel=sel,cam=cam,c=c,vc=cannon.VAO,world=0,nonpip=0,mini=0}
end
local function finish(f)
 local a=assert(active);assert(f>=scene.phases[a.i]+62 and f<=scene.phases[a.i]+66,"missed post-window setup")
 local key,sel,cam,n,c=check(a.i)
 assert(key==a.key and sel==a.sel and cam==a.cam and cannon.VAO==a.vc and n==a.n and c==a.c)
 assert(a.mini>=12 and a.world>=12)
 assert(not prepost[a.i])
 prepost[a.i]=table.concat({a.i,a.first,f,n,a.mini,a.world,a.nonpip,cam,sel,key,c},",")
 active=nil
end
function widget:Update()
 local f=S.GetGameFrame()
 if f>=90 and not camSet then
  camSet=true;local fx,fz=math.floor(Game.mapSizeX*.47),math.floor(Game.mapSizeZ*.46)
  S.SetCameraState({name="spring",mode=2,px=fx-300,py=S.GetGroundHeight(fx,fz),pz=fz+80,dist=2650,rx=2.75,ry=0,rz=0,fov=45},0)
 end
 if f>=240 and not configured then configured=true;widgetHandler:ConfigureLayout("option minimappip 1") end
 if f>=265 and not setup then setup=true;selectSubject() end
 if f>=310 and not armed then armed=true;install() end
 if active and f>=scene.phases[active.i]+62 then finish(f) end
 if not active then
  for i,b in ipairs(scene.phases) do
   if f>=b and f<b+62 and not prepost[i] then start(i,f);break end
  end
 end
 if f>=scene.receipt+24 and not done then
  assert(receipts.roster and receipts.trajectory and receipts.background and #prepost==14)
  done=true
  for _,x in ipairs({{"windows",prepost},{"wall",frames}}) do
   local p=assert(io.open("LuaUI/Config/loaded-cannon-"..x[1]..".csv","w"))
   assert(p:write(table.concat(x[2],"\n"),"\n"));assert(p:close())
  end
  S.Echo("[CANNON-DOSE-DONE]", "full_original_PiP_scope=true", #prepost, #frames)
  S.SendCommands("quitforce")
 end
end
function widget:DrawScreen()
 local f=S.GetGameFrame();local d,g=S.GetDrawFrame();d=d+(g or 0)*65536
 if done or d==lastDraw then return end
 local t=(S.GetTimerMicros or S.GetTimer)()
 local p=active and active.i
 if p then
  local b=scene.phases[p]
  if lastPhase==p and lastTick>=b+6 and f<=b+61 then
   assert(f>=lastTick and #S.GetSelectedUnits()==200)
   frames[#frames+1]=("%d,%d,%d,%d,%.8f"):format(p,f,lastTick,d,S.DiffTimers(t,lastTime,true,S.GetTimerMicros~=nil))
  end
 end
 lastDraw,lastTick,lastTime,lastPhase=d,f,t,p
end
