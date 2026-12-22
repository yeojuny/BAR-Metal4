function widget:GetInfo()
 return {name="Local stock .87 mixed 200 benchmark",desc="Isolated draw-loop receipt on one shared real-map synthetic late-load fixture",author="local",layer=900499,enabled=true}
end
local S=Spring
local wantSelected=(S.GetConfigInt("QA200Selected",0)==1)
local wantPiP=(S.GetConfigInt("QA200PiP",0)==1)
local placement={target={4800,3088}, spots={{3710,2308},{3806,2308},{3902,2308},{3998,2308},{3614,2356},{3710,2356},{3806,2356},{3902,2356},{3998,2356},{4094,2356},{3470,2404},{3566,2404},{3662,2404},{3758,2404},{3854,2404},{3950,2404},{4046,2404},{4142,2404},{4238,2404},{3566,2452},{3662,2452},{3758,2452},{3854,2452},{3950,2452},{4046,2452},{4142,2452},{4238,2452},{3470,2500},{3566,2500},{3662,2500},{3758,2500},{3854,2500},{3950,2500},{4046,2500},{4142,2500},{4238,2500},{4334,2500},{3518,2548},{3614,2548},{3710,2548},{3806,2548},{3902,2548},{3998,2548},{4094,2548},{4190,2548},{4286,2548},{4382,2548},{3374,2596},{3470,2596},{3566,2596},{3662,2596},{3758,2596},{3854,2596},{3950,2596},{4046,2596},{4286,2596},{4382,2596},{3326,2644},{3422,2644},{3518,2644},{3614,2644},{3710,2644},{3806,2644},{3902,2644},{3998,2644},{4238,2644},{3278,2692},{3374,2692},{3470,2692},{3566,2692},{3662,2692},{3758,2692},{3854,2692},{3950,2692},{4094,2692},{3278,2740},{3374,2740},{3470,2740},{3566,2740},{3662,2740},{3758,2740},{3854,2740},{3950,2740},{4046,2740},{4142,2740},{3230,2788},{3326,2788},{3422,2788},{3518,2788},{3614,2788},{3710,2788},{3806,2788},{3902,2788},{3998,2788},{4094,2788},{3230,2836},{3326,2836},{3422,2836},{3518,2836},{3614,2836},{3710,2836},{3806,2836},{3902,2836},{3998,2836},{4094,2836},{4190,2836},{3326,2884},{3422,2884},{3518,2884},{3614,2884},{3710,2884},{3806,2884},{3902,2884},{3998,2884},{4094,2884},{4190,2884},{4286,2884},{3278,2932},{3374,2932},{3470,2932},{3566,2932},{3662,2932},{3758,2932},{3854,2932},{3950,2932},{4046,2932},{4142,2932},{4238,2932},{4334,2932},{3278,2980},{3374,2980},{3470,2980},{3566,2980},{3662,2980},{3758,2980},{3854,2980},{3950,2980},{4046,2980},{4142,2980},{4238,2980},{4334,2980},{4430,2980},{3326,3028},{3422,3028},{3518,3028},{3614,3028},{3710,3028},{3806,3028},{3902,3028},{3998,3028},{4094,3028},{4190,3028},{4286,3028},{4382,3028},{3374,3076},{3470,3076},{3566,3076},{3662,3076},{3758,3076},{3854,3076},{3950,3076},{4046,3076},{4142,3076},{4238,3076},{4334,3076},{3374,3124},{3470,3124},{3566,3124},{3758,3124},{3854,3124},{3950,3124},{4046,3124},{4142,3124},{4238,3124},{4334,3124},{3422,3172},{3518,3172},{3758,3172},{3854,3172},{3950,3172},{4046,3172},{4142,3172},{4238,3172},{3470,3220},{3566,3220},{3806,3220},{3902,3220},{3998,3220},{4094,3220},{4190,3220},{3518,3268},{3854,3268},{3950,3268},{4046,3268},{4142,3268},{3806,3316},{3902,3316},{3998,3316},{4094,3316},{3854,3364}}}
local alias={}
 alias["armstump"]="armada_stout"
 alias["armflash"]="armada_blitz"
 alias["armrock"]="armada_rocketeer"
 alias["armmart"]="armada_mauser"
 alias["armaak"]="armada_archangel"
 alias["armsam"]="armada_whistler"
 alias["armcv"]="armada_constructionvehicle"
 alias["armseer"]="armada_prophet"
 alias["armjam"]="armada_umbra"
 alias["armgate"]="armada_keeper"
local function unitDef(n) return UnitDefNames[n] or UnitDefNames[alias[n]] end
local function unitKey(n) return assert(unitDef(n),n).name end
local specs={{"armstump",48},{"armflash",40},{"armrock",24},{"armmart",40},{"armaak",16},{"armsam",14},{"armcv",10},{"armseer",6},{"armjam",2}}
local f0,fx,fz=0,0,0
local fixed,given,settled,boxAuth,moveSent,done=false,false,false,false,false,false
local units,member,defName,rows,eventRows,simRows={}, {}, {}, {}, {}, {}
local starts,past,begun,lastMove,arrival={}, {}, {}, {}, {}
local minFirst,maxFirst=nil,nil
local geom, realButtonFirst,realButtonLast,realButtonSeen,realHeldCount,proxyUsed,dragFinish,dragStable
local priorSelect,oldDraw,oldTime,lastMeasuredPhase
local targX,targZ
local maxMoving=0
local lastEnergyTick=-1
local timedShot={}
local proofPositions={}
local fullTrace=S.GetConfigInt("QALive400FullTrace",0)==1
local box
local function say(tag,...)
 S.Echo("["..tag.."]",...)
end
local function echoGeom(label)
 local w,h=S.GetViewGeometry()
 local sw,sh,x,y=S.GetScreenGeometry()
 local px,py,pw,ph,min=S.GetMiniMapGeometry()
 local a,b,c=S.GetCameraPosition();local d,e,f=S.GetCameraDirection()
 say("L400-GEOM",("label=%s render=%dx%d screen=%dx%d@%d,%d mini=%d,%d,%d,%d minimized=%s pos=%.3f,%.3f,%.3f dir=%.6f,%.6f,%.6f"):format(label,w,h,sw,sh,x,y,px,py,pw,ph,tostring(min),a,b,c,d,e,f))
 assert(w==1920 and h==1080,"fixture requires 1920×1080 render view")
end
local function hashPair(ids, usePos)
 local a,b=17,23
 for _,id in ipairs(ids) do
  local valid=S.ValidUnitID(id)
  local d=valid and S.GetUnitDefID(id) or 0
  local known=d and UnitDefs[d]
  local label=known and known.name or "none"
  for i=1,#label do a=(a*251+label:byte(i))%65521 end
  if usePos then
   local x,y,z=S.GetUnitPosition(id)
   if not x then return 0,0 end
   a=(a*251+math.floor(x*16+.5))%65521
   b=(b*241+math.floor(z*16+.5))%65519
  end
 end
 return a,b
end
local function selectedRoster()
 local s=S.GetSelectedUnits()
 table.sort(s)
 local group,extra=0,0
 for _,u in ipairs(s) do if member[u] then group=group+1 else extra=extra+1 end end
 return #s,group,extra
end
local function snapshot(f,name)
 if S.GetConfigInt("QALive400Capture",0)==1 and not timedShot[name] then
  timedShot[name]=true
  say("L400-SHOT","f="..f,"scope="..name)
  S.SendCommands("screenshot png")
 end
end
local function certify()
 local team=S.GetMyTeamID()
 local packed={}
 local radios,jams,shields,activeShield=0,0,0,0
 for _,spec in ipairs(specs) do
  local def=assert(unitDef(spec[1]),"missing stock factory type "..spec[1]);local a=S.GetTeamUnitsByDefs(team,{def.id})
  assert(#a==spec[2],spec[1].." actual "..#a.." expected "..spec[2])
  packed[#packed+1]=spec[1]..":"..#a
  for _,u in ipairs(a) do
   units[#units+1]=u;member[u]=true;defName[u]=spec[1]
   if (S.GetUnitSensorRadius(u,"radar") or 0)>0 and S.GetUnitIsActive(u) then radios=radios+1 end
   if (S.GetUnitSensorRadius(u,"radarJammer") or 0)>0 and S.GetUnitIsActive(u) then jams=jams+1 end
  end
 end
 local a=S.GetTeamUnitsByDefs(team,{assert(unitDef("armgate")).id})
 assert(#a==4 and #units==200,"counts")
 for _,u in ipairs(a) do
  shields=shields+1
  if S.GetUnitShieldState then
   local active,power=S.GetUnitShieldState(u)
   if active and (power or 0)>0 then activeShield=activeShield+1 end
  end
 end
 table.sort(units)
 local enemy=0
 for _,t in ipairs(S.GetTeamList()) do if t~=team and t~=S.GetGaiaTeamID() then enemy=enemy+#(S.GetTeamUnits(t) or {}) end end
 local a1,b1=hashPair(units,true)
 say("L400-ROSTER","n="..#units,"active_radars="..radios,"active_jammers="..jams,"static_shields="..shields,"charged_shields="..activeShield,
   "enemy_units="..enemy,"hashx="..a1,"hashz="..b1,"defs="..table.concat(packed,";"))
 assert(enemy<=1,"too many non-solo teams present")
 S.GiveOrderToUnitArray(units, CMD.FIRE_STATE, {0}, {})
 S.SelectUnitArray({})
end
local function detectBox()
 local l,b,r,t=1e6,1e6,-1,-1
 for _,u in ipairs(units) do
  local x,y,z=S.GetUnitPosition(u);local vx,vy,depth=S.WorldToScreenCoords(x,y,z)
  l=math.min(l,vx);r=math.max(r,vx);b=math.min(b,vy);t=math.max(t,vy)
 end
 l,b,r,t=math.floor(l-12),math.floor(b-12),math.ceil(r+12),math.ceil(t+12)
 assert(l>=465 and b>=110 and r<=1870 and t<=1040,"selected extent hits UI/out of view: "..table.concat({l,b,r,t},","))
 local a=S.GetUnitsInScreenRectangle(l,t,r,b,-2) or {}
 local n=0
 for _,u in ipairs(a) do if member[u] then n=n+1 end end
 assert(n==200 and #a==200,"actual rectangle not exactly 200: "..n.."/"..#a)
 return {l,b,r,t}
end
local function record(f)
 local moving,motion,visible,queued=0,0,0,0
 local nowHash,nowZ=hashPair(units,true)
 for _,u in ipairs(units) do
  local x,y,z=S.GetUnitPosition(u)
  if x and S.IsUnitInView(u) then visible=visible+1 end
  local q,p,t=S.GetUnitVelocity(u)
  local s=starts[u]
  if q and q*q+t*t>.008 then moving=moving+1 end
  if moveSent and x and s and ((x-s[1])^2+(z-s[2])^2)>4 then
   motion=motion+1
   if not begun[u] then begun[u]=f;minFirst=minFirst or f;maxFirst=f end
   if q and q*q+t*t>.008 then lastMove[u]=f end
  end
  if S.GetUnitCommandCount and (S.GetUnitCommandCount(u) or 0)>0 then queued=queued+1 end
 end
 maxMoving=math.max(moving,maxMoving)
 local all,inside,extra=selectedRoster()
 simRows[#simRows+1]=table.concat({f,visible,moving,motion,queued,all,inside,extra,nowHash,nowZ},",")
 if f%30==0 then say("L400-MOTION","f="..f,"visible="..visible,"moving="..moving,"everMoved="..motion,"sel="..inside,"extra="..extra,"h="..nowHash..":"..nowZ) end
end
function widget:Update()
 local f=S.GetGameFrame()
 if f>=90 and not fixed then
  fixed=true;S.SendCommands("cheat")
  fx,fz=math.floor(Game.mapSizeX*.47),math.floor(Game.mapSizeZ*.46)
  -- Overhead oblique; put formation away from the UI columns, preserving one camera.
  S.SetCameraState({name="spring",mode=2,px=fx-300,py=S.GetGroundHeight(fx,fz),pz=fz+80,dist=2650,rx=2.75,ry=0,rz=0,fov=45},0)
 end
 if f>=142 and not given then
  given=true
  local i=0
  for _,spec in ipairs(specs) do
   assert(unitDef(spec[1]),spec[1])
   for j=1,spec[2] do
    local spot=assert(placement.spots[i+1]);local x,z=spot[1],spot[2]
    S.SendCommands(("give 1 %s @%d,%d,%d"):format(unitKey(spec[1]),x,math.floor(S.GetGroundHeight(x,z)),z))
    i=i+1
   end
  end
  for i=0,3 do
   local x,z=fx-1120+i*180,fz+750
   S.SendCommands(("give 1 %s @%d,%d,%d"):format(unitKey("armgate"),x,math.floor(S.GetGroundHeight(x,z)),z))
  end
 end
 if f>=290 and not settled then
  settled=true;certify()
  local a=WG.attackrange
  say("L400-WIDGET","attack="..tostring(a~=nil),"shiftOnly="..tostring(a and a.getShiftOnly and a.getShiftOnly()),"cursor="..tostring(a and a.getCursorUnitRange and a.getCursorUnitRange()),"pipWG="..tostring(WG.pip_minimap~=nil))
  echoGeom("ready")
  say("L400-CONFIG", "water="..S.GetConfigInt("Water",-1),"shadows="..S.GetConfigInt("Shadows",-1),"shadowSize="..S.GetConfigInt("ShadowMapSize",-1),
       "shadowQuality="..S.GetConfigInt("ShadowQuality",-1),"msaa="..S.GetConfigInt("MSAALevel",-99),"observer="..tostring(fullTrace))
 end
 if settled and f>=295 and f%30==0 and f~=lastEnergyTick then
  lastEnergyTick=f
  S.SendCommands("atm 200000")
  if fullTrace and f%150==0 then
   local now,store,_,inflow=S.GetTeamResources(S.GetMyTeamID(),"energy")
   say("L400-ENERGY","sim="..f,"amount="..tostring(now),"storage="..tostring(store),"income="..tostring(inflow))
  end
 end
 if settled and f>=335 and ((fullTrace and (f%3==0 or moveSent)) or f%30==0 or f==339 or f==415 or f==500 or f==775) and widget.lastRec~=f then
  widget.lastRec=f;record(f)
 end
 if f>=450 and not boxAuth then
  boxAuth=true
  widgetHandler:ConfigureLayout("option minimappip "..(wantPiP and "1" or "0"))
 end
 if f>=575 and not geom then
  geom=true
  if WG.attackrange and WG.attackrange.setCursorUnitRange then WG.attackrange.setCursorUnitRange(false) end
  if wantSelected then S.SelectUnitArray(units) end
  local n,g,x=selectedRoster()
  assert(n==(wantSelected and 200 or 0) and n==g and x==0,"wrong selection")
  assert((WG.pip_minimap~=nil)==wantPiP,"wrong minimap: actual="..tostring(WG.pip_minimap~=nil).." expected="..tostring(wantPiP))
  say("L400-SELECTION","n="..n,"pip="..tostring(wantPiP))
 end
 if f>=512 and f<=517 then snapshot(f,"none") end
 if f>=772 and f<=778 then snapshot(f,"held") end
 if f>=800 and not moveSent then
  local all,inside,extra=selectedRoster();assert(all==(wantSelected and 200 or 0) and inside==all and extra==0,"movement actual roster")
  moveSent=true
  targX,targZ=placement.target[1],placement.target[2]
  for _,u in ipairs(units)do local x,y,z=S.GetUnitPosition(u);starts[u]={x,z} end
  S.GiveOrderToUnitArray(units,CMD.MOVE,{targX,S.GetGroundHeight(targX,targZ),targZ},{})
  say("L400-MOVE","f="..f,"n="..#units,"x="..targX,"z="..targZ)
 end
 if f>=1004 and f<=1009 then snapshot(f,"moving") end
 if f>=1090 and not done then
  done=true
  local q=assert(io.open("LuaUI/Config/live400-frames.csv","w"));q:write("phase,sim,draw,wall_ms\n");for _,a in ipairs(rows) do q:write(("%s,%d,%d,%.8f\n"):format(a[1],a[2],a[3],a[4])) end;q:close()
  q=assert(io.open("LuaUI/Config/live400-sim.csv","w"));q:write("sim,visible,moving,displaced,queued,selected,group,other,hash_x,hash_z\n"..table.concat(simRows,"\n").."\n");q:close()
  q=assert(io.open("LuaUI/Config/live400-motion.csv","w"));q:write("unit,def,first_displaced,last_moving\n")
  for _,u in ipairs(units) do q:write(table.concat({u,defName[u],begun[u] or "",lastMove[u] or ""},",").."\n") end;q:close()
  if fullTrace then
   q=assert(io.open("LuaUI/Config/live400-positions.csv","w"))
   q:write("sim,unit,def,x,y,z\n")
   for _,tick in ipairs({510,770,1002}) do if proofPositions[tick] then q:write(proofPositions[tick].."\n") end end
   q:close()
  end
  say("L400-DONE","frames="..#rows,"first_move="..tostring(minFirst),"last_onset="..tostring(maxFirst),"peak_moving="..maxMoving)
  S.SendCommands("quitforce")
 end
end
function widget:DrawScreen()
 if done or not settled then return end
 local f=S.GetGameFrame()
 local phase=f>=340 and f<=510 and "none" or f>=525 and f<=575 and "drag" or f>=600 and f<=770 and "held"
  or f>=800 and f<=830 and "startmove" or f>=832 and f<=1002 and "moving" or nil
 local d,b=S.GetDrawFrame(); d=d+(b or 0)*65536
 if not phase or d==oldDraw then return end
 local now=(S.GetTimerMicros or S.GetTimer)()
 if lastMeasuredPhase==phase and oldTime then
  rows[#rows+1]={phase,f,d,S.DiffTimers(now,oldTime,true,S.GetTimerMicros~=nil)}
 end
 oldTime,oldDraw,lastMeasuredPhase=now,d,phase
end
