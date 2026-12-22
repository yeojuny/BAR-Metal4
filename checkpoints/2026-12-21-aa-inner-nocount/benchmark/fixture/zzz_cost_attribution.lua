function widget:GetInfo() return {name="Local commander cost attribution",enabled=true,layer=900001,handler=true} end
local cam={name="spring",mode=2,px=4096,py=254.770629883,pz=3072,dist=2254.770507813,rx=2.75,ry=0,rz=0,fov=45}
-- Mirror all 2×3 cells across the same motion cycle.
local phases={"FULLS_A","FULLU_A","FULLU_B","FULLS_B"}
local useWorld,useMini,targetSel,attack=true,true,100,true
local group,rows,pof={}, {},{}
local fixed,given,done=false,false,false
local phase,last,prev=0,nil,nil
local startFrame=360
local fidelityOnly=Spring.GetConfigInt("AttackRangeQAFidelity",0)==1
local stride=110
local statList={}
local function printStatus(f,p)
 local x,y,z=Spring.GetCameraPosition()
 local dx,dy,dz=Spring.GetCameraDirection()
 local vis=0
 for _,id in ipairs(group) do if Spring.IsUnitInView(id) then vis=vis+1 end end
 Spring.Echo(("[ATTR] %s f=%d fps=%d models=%d selected=%d shadow=%d pos=%.3f,%.3f,%.3f dir=%.4f,%.4f,%.4f"):format(p,f,Spring.GetFPS(),vis,#Spring.GetSelectedUnits(),Spring.GetConfigInt("Shadows",-9),x,y,z,dx,dy,dz))
end


local counts={}
local callbacks={"DrawWorld","DrawWorldPreUnit","DrawInMiniMap","DrawInMiniMapBackground","DrawGenesis","DrawScreen"}
local related={"Attack Range GL4","Defense Range GL4","Sensor Ranges LOS","Sensor Ranges Radar","Sensor Ranges Sonar","Sensor Ranges Radar Preview","Sensor Ranges Jammer Preview","EMP + decloak range"}
local function witnessPhase(label)
 local present={}
 for name,val in pairs(counts) do present[#present+1]=("%s=%d/%d"):format(name,val[1],val[2]);val[1]=0;val[2]=0 end
 table.sort(present)
 Spring.Echo("[QA-RANGE-CALLBACKS] "..label.." "..table.concat(present,";"))
end
local function installHooks()
 for _,name in ipairs(related) do
  local w=assert(widgetHandler:FindWidget(name),"missing range widget " .. name)
  local found=0
  for _,cb in ipairs(callbacks) do
   local original=w[cb]
   if type(original)=="function" then
    found=found+1
    local v={0,0};counts[name.."/"..cb]=v
    local isAttack=name=="Attack Range GL4"
    local miniCB=cb:find("MiniMap")~=nil
    local nested=isAttack and cb=="DrawWorld"
    local mv={0,0}
    if nested then counts[name.."/DrawWorldMiniMap"]=mv end
    w[cb]=function(self,...)
     local fromMini=nested and (...)==true
     local isMini=miniCB or fromMini
     local counter=fromMini and mv or v
     local allowed=(isMini and useMini) or (not isMini and useWorld)
     if not allowed then counter[2]=counter[2]+1;return end
     counter[1]=counter[1]+1;return original(self,...)
    end
   end
  end
  assert(found>0,name)
 end
 local ar=assert(WG.attackrange);ar.setShiftOnly(false);ar.setCursorUnitRange(false)
end

function widget:Update()
 local f=Spring.GetGameFrame()
 if f>=95 and not fixed then
  fixed=true
  widgetHandler:ConfigureLayout("option minimappip " .. Spring.GetConfigInt("AttackRangeQAPiP",0))
  Spring.SendCommands("cheat")
  Spring.SetCameraState(cam,0)
 end
 if fixed then Spring.SetCameraState(cam,0) end
 if f>=165 and not given then
  given=true
  local x,z=math.floor(Game.mapSizeX*.55),math.floor(Game.mapSizeZ*.55)
  local n=#Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(),{UnitDefNames.armcom.id})
  for i=0,99-n do
   local xx,zz=x+(i%11-5)*98,z+(math.floor(i/11)-4)*98
   Spring.SendCommands(("give 1 armcom @%d,%d,%d"):format(xx,math.floor(Spring.GetGroundHeight(xx,zz)),zz))
  end
 end
 if f>=280 and #group==0 then
  group=Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(),{UnitDefNames.armcom.id})
  table.sort(group)
  assert(#group==100, "invalid fixture count "..#group)
  Spring.SelectUnitArray(group)
  installHooks()
 end
 if f>=310 and not widget.warmBoth then
  widget.warmBoth=true
 end
 if f==310 then
  for _,name in ipairs(Spring.GetProfilerRecordNames() or {}) do statList[#statList+1]=name end
 end
 if f>=315 and #group==100 then
  local k=math.floor((f-315)/110)
  if widget.lastMove~=k then
   widget.lastMove=k
   if not widget.anchors then
    widget.anchors={}
    for i,id in ipairs(group) do local x,y,z=Spring.GetUnitPosition(id);widget.anchors[i]={x,z} end
   end
   local sign=k%2==0 and 1 or -1
   for i,id in ipairs(group) do
    local a=widget.anchors[i];local nx=a[1]+sign*150;local nz=a[2]+sign*75
    Spring.GiveOrderToUnit(id,CMD.MOVE,{nx,Spring.GetGroundHeight(nx,nz),nz},{})
   end
  end
  if f%40==0 and widget.lastMovementReport~=f then
   widget.lastMovementReport=f
   local moving=0
   for _,id in ipairs(group) do local vx,vy,vz=Spring.GetUnitVelocity(id);if vx and vx*vx+vz*vz>.01 then moving=moving+1 end end
   Spring.Echo("[QA-TILE-MOTION]",f,moving)
  end
 end
 if f<startFrame or done then return end
 local i=math.floor((f-startFrame)/stride)+1
 if i>#phases then
  done=true
  local of=assert(io.open("attr.csv","w"));of:write(table.concat(rows,"\n"));of:close()
  local pf=assert(io.open("profiles.txt","w"));pf:write(table.concat(pof,"\n"));pf:close()
  witnessPhase("END"); Spring.Echo("[ATTR-DONE]",#rows);Spring.SendCommands("quitforce");return
 end
 local p=phases[i]
 WG.Selection84Phase=p
 local ap=WG.attackrange
 if ap and ap.setCursorUnitRange then ap.setCursorUnitRange(false) end
 local xx,yy,zz=Spring.GetCameraPosition()
 local dx,dy,dz=Spring.GetCameraDirection()
 if f%10==0 and widget.lastcamera~=f then
  widget.lastcamera=f
  Spring.Echo(("[ATTACK-CAMERA] %d %.3f %.3f %.3f %.5f %.5f %.5f"):format(f,xx,yy,zz,dx,dy,dz))
 end
 if i~=phase then
  phase=i; last=nil;prev=nil
  witnessPhase(p)
  local mode=p:match("^[^_]+")
  targetSel=mode:sub(-1)=="U" and 0 or 100
  if #Spring.GetSelectedUnits()~=targetSel then Spring.SelectUnitArray(targetSel==0 and {} or group) end
  assert(#Spring.GetSelectedUnits()==targetSel and #group==100,"selection changed")
  attack=mode~="NOATTACK"
  useWorld=mode~="NONE" and mode~="MINI"
  useMini=mode~="NONE" and mode~="WORLD"
  printStatus(f,p)
  local api=WG.attackrange
  local mx,my,lb,mb,rb,off=Spring.GetMouseState()
  local _,ctrl,_,shift=Spring.GetModKeyState()
  local hit,id=Spring.TraceScreenRay(mx,my,false)
  local nqueue=0
  for _,id in ipairs(group) do nqueue=nqueue+(Spring.GetUnitCommands(id,0) or 0) end
  local active=Spring.GetActiveCommand()
  assert(nqueue>=65 and not shift and not ctrl and not (active and active>0),"command/Shift contaminate fixture")
  Spring.Echo(("[QA-ALL-STATE] phase=%s world=%s mini=%s selected=%d queue=%d active=%d shift=%s ctrl=%s pip=%s cfg=%d"):format(p,tostring(useWorld),tostring(useMini),#Spring.GetSelectedUnits(),nqueue,active or 0,tostring(shift),tostring(ctrl),tostring(WG.pip_minimap~=nil),Spring.GetConfigInt("QACmd100DrawSelectedSensorRanges",-1)))
  Spring.Echo(("[ATTACK-QA-WITNESS] phase=%s sim=%d attack_widget=%s shift_only=%s cursor_range=%s cursor_unit=%s mouse=%d,%d off=%s modifiers=%s,%s pip=%s msaa=%d"):format(p,f,tostring(widgetHandler:FindWidget("Attack Range GL4")~=nil),tostring(api and api.getShiftOnly()),tostring(api and api.getCursorUnitRange()),tostring(hit=="unit" and id or nil),mx,my,tostring(off),tostring(shift),tostring(ctrl),tostring(WG.pip_minimap~=nil),Spring.GetConfigInt("MSAALevel",-99)))
  local w,h=Spring.GetViewGeometry()
  local sw,sh,sx,sy=Spring.GetScreenGeometry()
  Spring.Echo(("[BACKEND-GEOMETRY] %s render=%dx%d screen=%dx%d@%d,%d"):format(p,w,h,sw,sh,sx,sy))
  assert(w==1920 and h==1080 and sw==1920 and sh==1080,"mismatched 1080p")


 end
 local localF=(f-startFrame)%stride
 if fidelityOnly and localF>=115 and localF<140 and not widget["shot_"..p] then widget["shot_"..p]=true; Spring.SendCommands("screenshot png") end
 if localF>=25 and localF<=81 and (not widget.laststat or f-widget.laststat>=11) then
  widget.laststat=f
  local totals={}
  for _,name in ipairs(statList) do
   local _,curr,_,pct=Spring.GetProfilerTimeRecord(name,false)
   if curr and pct and (curr>.005 or pct>.01) then totals[#totals+1]=("%s=%.3f/%.3f"):format(name,curr,pct) end
  end
  pof[#pof+1]=p.." "..f.." "..table.concat(totals,"|")
 end
end
function widget:DrawScreen()
 local f=Spring.GetGameFrame()
 if not phases[phase] or f<startFrame or done or (f-startFrame)%stride<26 or (f-startFrame)%stride>=85 then prev,last=nil,nil;return end
 local a,b=Spring.GetDrawFrame();local d=a+(b or 0)*65536
 if last==d then return end
 assert(Spring.GetSelectedUnitsCount()==targetSel,"selection drift during sample")
 local t=Spring.GetTimerMicros()
 if prev then rows[#rows+1]=("%s,%d,%d,%.8f"):format(phases[phase],f,d,Spring.DiffTimers(t,prev,true,true)) end
 prev,last=t,d
end

function widget:GameFrame(f)
 if f==301 or f==512 or f==631 or f==752 then
  local rad,son=0,0
  for _,id in ipairs(group) do
   if Spring.GetUnitIsActive(id) and Spring.IsUnitInView(id) then
    if (Spring.GetUnitSensorRadius(id,"radar") or 0)>0 then rad=rad+1 end
    if (Spring.GetUnitSensorRadius(id,"sonar") or 0)>0 then son=son+1 end
   end
  end
  Spring.Echo("[BACKEND-SYNC]",f,Spring.GetPrevFrameSyncChecksum and Spring.GetPrevFrameSyncChecksum() or "unsupported",rad,son)
 end
end
