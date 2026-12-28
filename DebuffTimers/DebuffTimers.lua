local f=CreateFrame("Frame","DebuffTimersDriver",UIParent)
local db,class,unit,menu,window
local ready=false
local spells,byName,bars,checks={},{},{},{}
local elapsed,combo,comboTime=0,0,-10
local function say(s) DEFAULT_CHAT_FRAME:AddMessage("|cff52dfccDebuff Timers|r  "..s) end
local active,pending={},{}
local auraEvents=false
local function normalize(id)
 if type(id)~="string" or id=="" then return nil end
 local key=string.gsub(string.lower(id),"^0x","")
 key=string.gsub(key,"^0+","")
 if key~="" then return key end
end
local function guid(token)
 local _,id=UnitExists(token)
 return normalize(id) or (UnitGUID and normalize(UnitGUID(token)))
end
local function add(n,d,ranks,selfOnly)
 local x={name=n,seconds=d,ranks=ranks,selfOnly=selfOnly}
 table.insert(spells,x)
 byName[n]=x
end
local talents,nextTalentCheck={},0
local chills={Frostbolt=true,["Cone of Cold"]=true,["Improved Blizzard"]=true,
 ["Frost Armor"]=true,["Ice Armor"]=true}
local function updateTalents()

 nextTalentCheck=GetTime()+5
 local found={}
 for tab=1,3 do
  for i=1,(GetNumTalents(tab) or 0) do
   local name,_,_,_,rank=GetTalentInfo(tab,i)
   if name and rank and rank>0 then found[name]=rank end
  end
 end
 talents=found
end
local function learn()
 updateTalents()
 for _,x in ipairs(spells) do x.rank=nil end
 local i=1
 while true do
  local n,r=GetSpellName(i,BOOKTYPE_SPELL)
  if not n then break end
  local x=byName[n]
  if x and r then
   local _,_,num=string.find(r,"(%d+)")
   if num then x.rank=math.max(x.rank or 0,tonumber(num)) end
  end
  i=i+1
 end
end
local trapTime,shortSting={},-1
local affliction={Corruption=true,["Curse of Agony"]=true,["Siphon Life"]=true}
local function duration(x,n)
 local name=x.name
 local base=x.ranks[x.rank] or x.seconds
 if name=="Bash" or n=="Pounce" then
  return (name=="Bash" and base or 2)+0.5*(talents["Brutal Impact"] or 0)
 end
 if name=="Demoralizing Shout" then return base*(1+0.12*(talents["Booming Voice"] or 0)) end
 if name=="Gouge" then return base+0.5*(talents["Improved Gouge"] or 0) end
 if name=="Shadow Word: Pain" then return base+3*(talents["Improved Shadow Word: Pain"] or 0) end
 if name=="Judgement of Light" or name=="Judgement of Wisdom" then
  return base+10*(talents["Lasting Judgement"] or 0)
 end
 if name=="Freezing Trap" or name=="Frost Trap" then
  if n=="Frost Trap Effect" then base=5 end
  local bonus=10*(talents["Trap Mastery"] or 0)
  local age=trapTime[name] and GetTime()-trapTime[name]
  if age and age>=5 and age<=60 then
   local rank=talents["Planning Ahead"] or 0
   bonus=bonus+(rank==2 and 25 or 13*rank)
  end
  trapTime[name]=nil
  return base*(1+bonus/100)
 end
 if name=="Serpent Sting" and GetTime()<=shortSting and talents["Stinging Nettle"] then
  shortSting=-1
  return base*0.2*talents["Stinging Nettle"]
 end
 if affliction[name] and talents["Rapid Deterioration"] then
  return base/(1+0.03*talents["Rapid Deterioration"])
 end

 if n=="Pounce Bleed" then return 18 end
 if n=="Counterspell - Silenced" then return 4 end
 if n=="Spell Lock" then return 3 end
 if n=="Chastise" then return 2 end

 if n=="Rip" or n=="Rupture" or n=="Kidney Shot" then
  local points=5
  if GetTime()-comboTime<1.5 then points=combo end
  if n=="Kidney Shot" then return base-5+points end
  if n=="Rip" then return 8+2*points end
  local rank=talents["Taste for Blood"] or 0
  return 6+2*points+(rank==2 and 6 or 4*rank)
 end
 if class=="MAGE" and chills[x.name] then return base+(talents.Permafrost or 0) end
 return base
end
local aliases={
 ["Deep Wound"]="Deep Wounds",["Concussion"]="Totemic Slam",
 ["Exploit Vulnerability"]="Mark for Death",["Feral Charge Effect"]="Feral Charge",
 ["Immolation Trap Effect"]="Immolation Trap",
 ["Pounce Bleed"]="Pounce",["Freezing Trap Effect"]="Freezing Trap",
 ["Frost Trap Aura"]="Frost Trap",["Frost Trap Effect"]="Frost Trap",
 ["Counterspell - Silenced"]="Counterspell",["Blackout Stun"]="Blackout",
 ["Impact Stun"]="Impact",["Piercing Shots Bleed"]="Piercing Shots"
}
local function selected(n,icon)
 if class=="MAGE" and n=="Chilled" then
  -- Blizzard and armor share the English aura name but use distinct textures.
  if string.find(string.lower(icon),"spell_frost_icestorm",1,true) then
   if db.on["Improved Blizzard"] then return byName["Improved Blizzard"] end
   return
  end
 end
 if db.on[n] and byName[n] and not byName[n].selfOnly then return byName[n] end
 if string.find(n,"^Deadly Poison [IV]+$") and db.on["Deadly Poison"] then return byName["Deadly Poison"] end
 if string.find(n,"^Corrosive Poison [IV]+$") and db.on["Corrosive Poison"] then return byName["Corrosive Poison"] end
 local key=aliases[n]
 if n=="Chilled" then key=db.on["Ice Armor"] and "Ice Armor" or "Frost Armor" end
 if n=="Faerie Fire" then key="Faerie Fire (Feral)" end
 if key and db.on[key] then return byName[key] end
end
local tip=CreateFrame("GameTooltip","DebuffTimersScan",UIParent,"GameTooltipTemplate")
local function read(i)
 tip:SetOwner(UIParent,"ANCHOR_NONE")
 tip:ClearLines()
 tip:SetUnitDebuff("target",i)
 local n=DebuffTimersScanTextLeft1:GetText()
 tip:Hide()
 return n
end
-- Player auras supply their own remaining time, including talent modifiers.
local playerEffects={}
local function playerBuffName(slot)
 tip:SetOwner(UIParent,"ANCHOR_NONE")
 tip:ClearLines()
 tip:SetPlayerBuff(slot)
 local name=DebuffTimersScanTextLeft1:GetText()
 tip:Hide()
 return name
end
local function scanPlayer()
 local wanted=false
 for _,x in ipairs(spells) do
  if x.selfOnly and db.on[x.name] then wanted=true break end
 end
 if not wanted then return end
 for _,b in pairs(playerEffects) do b.seen=false end
 local now=GetTime()
 for i=0,31 do
  local slot=GetPlayerBuff(i,"HELPFUL")
  if not slot or slot<0 then break end
  local name=playerBuffName(slot)
  local x=byName[name]
  if x and x.selfOnly and db.on[name] then
   local left=GetPlayerBuffTimeLeft(slot) or 0
   local b=playerEffects[name]
   local count=math.max(1,GetPlayerBuffApplications and GetPlayerBuffApplications(slot) or 1)
   if not b or b.finish<=now or left>b.left+0.25 or count>b.count then
    b={d=math.max(left,0.1)}
    playerEffects[name]=b
   end
   b.seen=true b.left=left b.finish=now+left b.count=count
   b.icon=GetPlayerBuffTexture(slot)
  end
 end
 for name,b in pairs(playerEffects) do if not b.seen then playerEffects[name]=nil end end
end

-- A finisher's combat line and combo update may arrive in either order.
local bite,lastCP,spent,spentAt=nil,0,0,-10
local function observeCP(cp,now)
 if cp<lastCP then spent=lastCP spentAt=now end
 lastCP=cp
end
local function beginBite(now)
 if not active.Rake and not active.Rip then return end
 local rank=0
 for i=1,GetNumTalents(2) do
  local name,_,_,_,points=GetTalentInfo(2,i)
  if name=="Carnage" then rank=points or 0 break end
 end
 if rank==0 then return end
 local cp=GetComboPoints() or 0
 observeCP(cp,now)
 local before=cp
 if now-spentAt<0.45 then before=spent end
 bite={time=now,points=before,guaranteed=rank>=2 and before==5,
       Rake=active.Rake,Rip=active.Rip,zero=cp==0}
end
local function checkBite(cp,now)
 if not bite then return end
 if now-bite.time>0.55 then bite=nil return end
 if cp==0 then bite.zero=true end
 -- A returned point is evidence only after a spend. Avoid counting a
 -- one-point Bite's unchanged pre-hit point as a proc.
 if bite.guaranteed or (cp==1 and (bite.points>1 or bite.zero)) then
  for _,key in ipairs({"Rake","Rip"}) do
   local b=active[key]
   if b and b==bite[key] and b.seen then
    b.finish=bite.time+b.d
    b.dismissed=nil
   end
  end
  bite=nil
 end
end
local harvestAt,ownHarvest
-- Only the selected unit feeds render(). Park absolute deadlines by GUID,
-- including casts received just before the next 100 ms tooltip scan.
local parked,currentID={},nil
local function parkTarget()
 if not currentID then return end
 local now=GetTime()
 for k,p in pairs(pending) do
  if p.source and now-p.at<=1.5 then
   p.seconds=p.seconds or duration(byName[k],p.source)
   p.parked=true
  else
   pending[k]=nil
  end
 end
 if next(active) or next(pending) then
  parked[currentID]={bars=active,casts=pending}
 end
end
local function pruneTargets(now)
 for id,state in pairs(parked) do
  for k,b in pairs(state.bars) do
   if b.finish<=now or not db.on[k] then state.bars[k]=nil end
  end
  for k,p in pairs(state.casts) do
   if p.at+p.seconds<=now or not db.on[k] then state.casts[k]=nil end
  end
  if not next(state.bars) and not next(state.casts) then parked[id]=nil end
 end
end
-- A tooltip identifies the effect, never the caster. Require an application
-- on this target before admitting a visible aura to the timer list.
local function auraCast(id,caster,target,ms)
 caster=normalize(caster)
 target=normalize(target)
 if not caster or not target then return end
 local mine=caster==guid("player")
 local away=parked[target]
 if target~=currentID and not away and not mine then return end
 local name,_,icon
 if SpellInfo then name,_,icon=SpellInfo(id) end
 if not name and GetSpellRecField then name=GetSpellRecField(id,"name") end
 if not name then return end
 if name=="Dark Harvest" and target==currentID then ownHarvest=mine end
 local x=selected(name,icon or "")
 if not x then return end
 -- A projectile can land after the player has already switched targets.
 if target~=currentID and not away then
  away={bars={},casts={}}
  parked[target]=away
 end
 local k=x.name
 local timers=away and away.bars or active
 local casts=away and away.casts or pending
 if timers[k] and timers[k].lock then return end
 if mine then
  ms=tonumber(ms)
  local now=GetTime()
  local seconds=ms and ms>0 and ms/1000 or nil
  if away then
   seconds=seconds or (timers[k] and timers[k].d) or x.ranks[x.rank] or x.seconds
  end
  casts[k]={at=now,seconds=seconds,source=name,parked=away~=nil}
 elseif timers[k] or casts[k] then
  -- A shared aura can change hands without disappearing between scans.
  timers[k]=nil casts[k]=nil
 end
end
local function reset()
 currentID=nil
 ownHarvest=nil
 harvestAt=nil
 shortSting=-1
 bite=nil lastCP=0 spentAt=-10
 active={} pending={} comboTime=-10 unit=nil
end
local function scan()
 scanPlayer()
 local id=guid("target")
 if id~=currentID then parkTarget() reset() end
 if not UnitExists("target") or UnitIsDeadOrGhost("target") or not UnitCanAttack("player","target") then
  if id then parked[id]=nil end
  reset() return
 end
 currentID=id
 local state=parked[id]
 if state then
  active=state.bars pending=state.casts parked[id]=nil
 end
 unit=UnitName("target")
 local now=GetTime()
 local cp=GetComboPoints() or 0
 if class=="DRUID" then observeCP(cp,now) end
 if cp and cp>0 then combo=cp comboTime=now end
 for _,b in pairs(active) do b.seen=false end
 local harvesting=false
 for i=1,64 do
  local icon,count=UnitDebuff("target",i)
  if not icon then break end
  local n=read(i)
  if class=="WARLOCK" and n=="Dark Harvest" and ownHarvest then harvesting=true end
  local x=n and selected(n,icon)
  if x then
   local k=x.name
   local b=active[k]
   count=math.max(1,count or 1)
   local p=pending[k]
   if p and now-p.at>(p.parked and p.seconds or 1.5) then pending[k]=nil p=nil end
   if p and p.source=="Pounce Bleed" and n=="Pounce" then
    -- Wait for the bleed slot.
   elseif b and b.source=="Pounce Bleed" and n=="Pounce" then
    -- The longer bleed takes priority over the initial stun.
   elseif (p or (b and b.source==n)) and (not b or (not b.lock and not b.seen)) then
    if p then
     local d=p.seconds or duration(x,n)
     if bite and b and b==bite[k] and now-bite.time<=0.55 then d=b.d end
     b={finish=p.at+d,d=d,source=n}
     active[k]=b
    end
    pending[k]=nil
    b.icon=icon b.count=count b.seen=true
   end
  end
 end
 for k,p in pairs(pending) do
  -- On return, validate a parked cast once against the current aura list.
  p.parked=nil
  if now-p.at>1.5 then pending[k]=nil end
 end
 for k,b in pairs(active) do
  if b.finish<=now or (not b.lock and not b.seen) then active[k]=nil end
 end
 if not harvesting and harvestAt then ownHarvest=nil end
 if harvesting and harvestAt then
  -- During the visible channel, each tick interval is 70% of normal.
  for k in pairs(affliction) do
   local b=active[k]
   if b and b.finish-b.d<=harvestAt then
    b.finish=b.finish-math.min(0.5,now-harvestAt)*(1/0.7-1)
   end
  end
 end
 harvestAt=harvesting and now or nil
 checkBite(cp,now)
end
local function label(p,font,x,y)
 local l=p:CreateFontString(nil,"OVERLAY",font)
 l:SetPoint("TOPLEFT",p,"TOPLEFT",x,y)
 return l
end
local function box(name,w,h,y)
 local p=CreateFrame("Frame",name,UIParent)
 p:SetWidth(w) p:SetHeight(h)
 p:SetPoint("CENTER",UIParent,"CENTER",0,y)
 p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
 p:SetBackdropColor(.035,.055,.085,.94)
 p:EnableMouse(true) p:SetMovable(true) p:RegisterForDrag("LeftButton")
 p:SetScript("OnDragStart",function() this:StartMoving() end)
 p:SetScript("OnDragStop",function() this:StopMovingOrSizing() if this.SetUserPlaced then pcall(this.SetUserPlaced,this,true) end end)
 p:Hide()
 return p
end
local function button(p,s,x,y,w,fn)
 local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
 b:SetWidth(w) b:SetHeight(22) b:SetPoint("TOPLEFT",p,"TOPLEFT",x,y)
 b:SetText(s) b:SetScript("OnClick",fn)
 return b
end
local options
local function toggle()
 if options:IsShown() then options:Hide() else options:Show() end
end
local previewStart,testButton
local samples={
 {name="Sunder Armor",d=30,offset=8,count=3,icon="Interface\\Icons\\Ability_Warrior_Sunder"},
 {name="Rend",d=21,offset=10,count=1,icon="Interface\\Icons\\Ability_Gouge"},
 {name="Moonfire",d=18,offset=15,count=1,icon="Interface\\Icons\\Spell_Nature_StarFall"}
}
-- Shorten names first so the stack count stays visible.
local function fitTitle(bar,name,count)
 local full=name..count
 if bar.lastTitle==full then return end
 bar.lastTitle=full
 local title=bar.title
 title:SetText(full)
 if title:GetStringWidth()<=bar.room then return end
 for i=string.len(name)-1,1,-1 do
  local c=string.byte(name,i+1)
  if c<128 or c>=192 then
   title:SetText(string.sub(name,1,i)..".."..count)
   if title:GetStringWidth()<=bar.room then return end
  end
 end
 title:SetText(count)
end
local warning,setup
local warningSize,dragging,previewCleared
-- Both frames grow down from a per-character top-center anchor.
local movingTimer,restoreNextFrame
local function place(frame,x,y,relative,defaultY)
 frame:ClearAllPoints()
 if type(x)=="number" and type(y)=="number" then
  frame:SetPoint("TOP",UIParent,"TOP",x,y)
 else
  frame:SetPoint("TOP",UIParent,relative,0,defaultY)
 end
end
local function placeWarning()
 if not dragging then place(warning,db.warnX,db.warnY,"TOP",-90) end
end
local function placeTimer()
 if not movingTimer then place(window,db.timerX,db.timerY,"CENTER",-130) end
end
local function saveDrag(frame,key)
 -- Capture before the client changes the anchor at drag end.
 local x,y=frame:GetCenter(),frame:GetTop()
 local cx,top=UIParent:GetCenter(),UIParent:GetTop()
 frame:StopMovingOrSizing()
 -- Only dragged frames may be user-placed. Saved offsets own the layout.
 if frame.SetUserPlaced then pcall(frame.SetUserPlaced,frame,false) end
 if x and y and cx and top then
  db[key.."X"]=x-cx
  db[key.."Y"]=y-top
 end
end
local function startDrag()
 if db.warnLocked or arg1~="LeftButton" or dragging then return end
 dragging=true
 warning:StartMoving()
end
local function finishDrag()
 if not dragging then return end
 dragging=nil
 saveDrag(warning,"warn")
 placeWarning()
end
local function startTimerDrag()
 if db.locked or movingTimer then return end
 movingTimer=true
 window:StartMoving()
end
local function finishTimerDrag()
 if not movingTimer then return end
 movingTimer=nil
 saveDrag(window,"timer")
 placeTimer()
end
local function lockWarning(locked)
 finishDrag()
 db.warnLocked=locked and true or false
 warning:SetMovable(not db.warnLocked)
 warning:EnableMouse(not db.warnLocked)
end
local function resetWarning()
 finishDrag()
 db.warnX=nil db.warnY=nil
 previewCleared=nil
 placeWarning()
end
local function clearWarnings()
 if previewStart then previewCleared=true end
 for _,b in ipairs(warning.current) do b.dismissed=true end
 warning.current={}
 warning:Hide()
end
local function createWarning()
 warning=CreateFrame("Frame","DebuffTimersWarning",UIParent)
 warning:SetFrameStrata("HIGH")
 warning:SetWidth(350)
 warning:SetHeight(62)
 if warning.SetClampedToScreen then warning:SetClampedToScreen(true) end
 placeWarning()
 warning:SetScript("OnMouseDown",startDrag)
 warning:SetScript("OnMouseUp",function()
  if arg1=="LeftButton" then finishDrag() end
 end)
 warning:SetScript("OnHide",finishDrag)
 lockWarning(db.warnLocked)
 warning:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
 warning:SetBackdropColor(.16,.04,.025,.94)
 warning.current={}
 warning.heading=label(warning,"GameFontNormalLarge",12,-9)
 warning.body=label(warning,"GameFontHighlight",12,-36)
 warning.body:SetJustifyH("LEFT")
 local clear=button(warning,"Clear",0,-5,62,clearWarnings)
 clear:ClearAllPoints()
 clear:SetPoint("TOPRIGHT",warning,"TOPRIGHT",-6,-5)
 warning:Hide()
end
local function render()
 if not ready then return end
 local lines={}
 warning.current={}
 local k=0
 local now=GetTime()
 local list=previewStart and samples or spells
 for _,x in ipairs(list) do
  local b=active[x.name]
  if x.selfOnly then b=playerEffects[x.name] end
  if previewStart then
   b=x
   local cycle=math.floor((now-previewStart+x.offset)/x.d)
   if b.cycle~=cycle then b.dismissed=nil b.cycle=cycle end
   b.finish=previewStart+(cycle+1)*x.d-x.offset
  end
  if b and (previewStart or db.on[x.name]) and b.finish>now and (b.icon or b.lock) then
   k=k+1
   local bar=bars[k]
   local left=b.finish-now
   bar:SetMinMaxValues(0,b.d) bar:SetValue(left)
   if left<=5 and not b.dismissed then
    table.insert(warning.current,b)
    table.insert(lines,x.name.."  |cffffb45c"..math.ceil(left).."s|r")
   end
   if left<=5 then bar:SetStatusBarColor(.77,.24,.13)
   else bar:SetStatusBarColor(.045,.44,.41) end
   bar.icon:SetTexture(b.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
   local count=""
   if b.count>1 or x.name=="Sunder Armor" or x.name=="Fire Vulnerability" or x.name=="Winter's Chill" then count="  x"..b.count end
   fitTitle(bar,x.name,count)
   bar.time:SetText(string.format("%.1fs",left))
   bar:Show()
  end
 end
 for i=k+1,table.getn(bars) do bars[i]:Hide() end
 if table.getn(lines)>0 then previewCleared=nil end
 if previewStart and not previewCleared and table.getn(lines)==0 then
  table.insert(lines,db.warnLocked and "Position locked" or "Drag to move")
 end
 if table.getn(lines)>0 then
  local title=previewStart and "Test - Expiring soon" or "Expiring soon"
  if db.warnSize<80 then title=previewStart and "Test" or "Alert" end
  warning.heading:SetText(title)
  warning.body:SetText(table.concat(lines,"\n"))
  if not dragging then warning:SetHeight(45+math.max(17*table.getn(lines),warning.body:GetHeight() or 0)) end
  warning:Show()
 else warning:Hide() end
 if k>0 or (db.pin and not db.locked) then
  window.title:SetText(previewStart and "Test timers" or unit and UnitName("target") or k>0 and UnitName("player") or "Debuff Timers")
  window:SetHeight((db.locked and 6 or 32)+26*k) window:Show()
 else window:Hide() end
end
local function stopTest()
 if not previewStart then return end
 previewStart=nil
 testButton:SetText("Test")
 render()
end
local function toggleTest()
 if previewStart then stopTest() return end
 if UnitAffectingCombat("player") then say("Test timers are available out of combat.") return end
 for _,x in ipairs(samples) do x.dismissed=nil end
 previewCleared=nil
 previewStart=GetTime()
 testButton:SetText("Stop")
 render()
end
local sizeLabel
local function resize(percent)
 db.size=math.max(50,math.min(150,math.floor(tonumber(percent) or 75)))
 local width=math.floor(282*db.size/100+0.5)
 window:SetWidth(width)
 window.title:SetWidth(width-84)
 for _,bar in ipairs(bars) do
  bar:SetWidth(width-40)
  bar.room=width-98
  bar.lastTitle=nil
 end
 render()
 sizeLabel:SetText("Timer  "..db.size.."%")
end
local function lockWindow(locked)
 finishTimerDrag()
 db.locked=locked and true or false
 window:EnableMouse(not db.locked)
 window:SetMovable(not db.locked)
 if db.locked then
  window.title:Hide()
  setup:Hide()
 else
  window.title:Show()
  setup:Show()
 end
 for i,bar in ipairs(bars) do
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT",window,"TOPLEFT",32,-3-26*(db.locked and i-1 or i))
 end
 render()
end
local function resizeWarning(value)
 finishDrag()
 db.warnSize=math.max(50,math.min(150,math.floor(tonumber(value) or 100)))
 local width=math.floor(350*db.warnSize/100+0.5)
 warning:SetWidth(width)
 warning.body:SetWidth(width-24)
 warningSize:SetText("Warning  "..db.warnSize.."%")
 placeWarning()
 render()
end
local function backgroundRow(frame,key,title,y,r,g,b)
 local c=db[key] or {r,g,b,.94}
 db[key]=c
 local toggleAlpha
 local function apply()
  frame:SetBackdropColor(c[1],c[2],c[3],c[4])
  if c[4]>0 then c.previous=c[4] end
  toggleAlpha:SetText(c[4]==0 and "Restore" or "Transparent")
 end
 local function choose()
  local picker=ColorPickerFrame
  if picker:IsShown() then return end
  local old={c[1],c[2],c[3],c[4],c.previous}
  local function change()
   c[1],c[2],c[3]=picker:GetColorRGB()
   c[4]=1-OpacitySliderFrame:GetValue()
   apply()
  end
  picker.hasOpacity=true
  picker.opacity=1-old[4]
  picker.func=function() end
  picker.opacityFunc=picker.func
  picker:SetColorRGB(old[1],old[2],old[3])
  picker.cancelFunc=function()
   c[1],c[2],c[3],c[4],c.previous=old[1],old[2],old[3],old[4],old[5]
   apply()
  end
  picker:Show()
  picker.func=change
  picker.opacityFunc=change
 end
 button(menu,title,13,y,124,choose)
 toggleAlpha=button(menu,"Transparent",140,y,102,function()
  if c[4]==0 then c[4]=c.previous or .94 else c[4]=0 end
  apply()
 end)
 button(menu,"Reset",245,y,62,function()
  c[1],c[2],c[3],c[4]=r,g,b,.94
  apply()
 end)
 apply()
end
-- The current watch list stays in db.on for compatibility with 2.0.
-- Only inactive profiles live in db.profiles, so saved tables never alias.
local profileLabel,editor
local function names()
 local list={db.profile}
 for n in pairs(db.profiles) do table.insert(list,n) end
 table.sort(list)
 return list
end
local function findProfile(name)
 for _,v in ipairs(names()) do
  if string.lower(v)==string.lower(name) then return v end
 end
end
local function showProfile()
 profileLabel:SetText(db.profile)
 for _,c in ipairs(checks) do c:SetChecked(db.on[c.key] or false) end
 -- Keep live countdowns for common selections, including dismissed warnings.
 pruneTargets(GetTime())
 for k in pairs(active) do if not db.on[k] then active[k]=nil end end
 for k in pairs(playerEffects) do if not db.on[k] then playerEffects[k]=nil end end
 pending={}
 updateTalents()
 scan()
 render()
 editor:Hide()
end
local function switchProfile(n,discard)
 if not n or n==db.profile or not db.profiles[n] then return end
 if not discard then db.profiles[db.profile]=db.on end
 db.profile=n
 db.on=db.profiles[n]
 db.profiles[n]=nil
 showProfile()
end
local function cycle(step)
 local list=names()
 if table.getn(list)==1 then editor:Show() return end
 for i,n in ipairs(list) do
  if n==db.profile then
   local nextIndex=i+step
   if nextIndex<1 then nextIndex=table.getn(list) end
   if nextIndex>table.getn(list) then nextIndex=1 end
   switchProfile(list[nextIndex])
   return
  end
 end
end
local function profileUI()
 button(menu,"<",12,-37,26,function() cycle(-1) end)
 profileLabel=label(menu,"GameFontHighlight",43,-42)
 profileLabel:SetWidth(144) profileLabel:SetHeight(16)
 profileLabel:SetText(db.profile)
 button(menu,">",192,-37,26,function() cycle(1) end)
 button(menu,"Profiles",222,-37,86,function() editor:Show() end)
 editor=box("DebuffTimersProfiles",340,185,0)
 editor:SetFrameStrata("FULLSCREEN_DIALOG")
 table.insert(UISpecialFrames,"DebuffTimersProfiles")
 local title=label(editor,"GameFontNormalLarge",14,-12)
 label(editor,"GameFontHighlightSmall",15,-41):SetText("Enter a name, then create, copy or rename.")
 local input=CreateFrame("EditBox","DebuffTimersProfileName",editor,"InputBoxTemplate")
 input:SetWidth(292) input:SetHeight(24)
 input:SetPoint("TOPLEFT",editor,"TOPLEFT",22,-61)
 input:SetAutoFocus(false)
 input:SetMaxLetters(20)
 input:SetScript("OnEscapePressed",function() editor:Hide() end)
 local hint=label(editor,"GameFontHighlightSmall",15,-126)
 local confirm
 local function open()
  confirm=nil
  title:SetText("Profile  |cff64dfcc"..db.profile.."|r")
  hint:SetText("New starts empty. Copy keeps your selections.")
  input:SetText("")
  input:SetFocus()
 end
 editor:SetScript("OnShow",open)
 editor:SetScript("OnHide",function() input:ClearFocus() confirm=nil end)
 local function save(mode)
  confirm=nil
  local n=string.gsub(input:GetText(),"^%s*(.-)%s*$","%1")
  if n=="" or string.find(n,"[|%c]") then hint:SetText("Enter a valid profile name.") return end
  local existing=findProfile(n)
  if existing and not (mode=="rename" and existing==db.profile) then
   hint:SetText("This name is already in use.") return
  end
  if mode=="rename" then db.profile=n showProfile() return end
  local selection={}
  if mode=="copy" then
   for k,v in pairs(db.on) do selection[k]=v end
  end
  db.profiles[n]=selection
  switchProfile(n)
 end
 button(editor,"New",13,-94,94,function() save("new") end)
 button(editor,"Copy",115,-94,100,function() save("copy") end)
 button(editor,"Rename",223,-94,103,function() save("rename") end)
 button(editor,"Delete",13,-151,94,function()
  local other=next(db.profiles)
  if not other then hint:SetText("Keep at least one profile.") return end
  if confirm~=db.profile then
   confirm=db.profile
   hint:SetText("Click Delete again to delete the active profile.") return
  end
  local list=names()
  switchProfile(list[1]==db.profile and list[2] or list[1],true)
 end)
 button(editor,"Close",223,-151,103,function() editor:Hide() end)
end
local consumables
-- Keep each builder below the vanilla client's limit of 32 upvalues.
local function buildTimerWindow()
 window=box("DebuffTimersWindow",282,32,-130)
 window:SetScript("OnDragStart",startTimerDrag)
 window:SetScript("OnDragStop",finishTimerDrag)
 window:SetScript("OnHide",finishTimerDrag)
 window.title=label(window,"GameFontNormal",9,-9)
 window.title:SetWidth(200) window.title:SetHeight(16) window.title:SetJustifyH("LEFT")
 placeTimer()
 createWarning()
 setup=button(window,"Setup",0,-4,65,toggle)
 setup:ClearAllPoints()
 setup:SetPoint("TOPRIGHT",window,"TOPRIGHT",-6,-4)
end
local function buildTabs(useColumns,rows)
 options=box("DebuffTimersOptions",useColumns and 460 or 320,336+26*rows,70)
 options:SetFrameStrata("DIALOG")
 options:ClearAllPoints()
 options:SetPoint("CENTER",UIParent,"CENTER",-225,0)
 if options.SetClampedToScreen then options:SetClampedToScreen(true) end
 local function page()
  local p=CreateFrame("Frame",nil,options)
  p:SetPoint("TOPLEFT",options,"TOPLEFT",0,-29)
  p:SetPoint("BOTTOMRIGHT",options,"BOTTOMRIGHT",0,0)
  return p
 end
 menu=page()
 local consumes=page()
 local timersTab,consumesTab
 local function selectTab(showConsumes)
  if showConsumes then
   menu:Hide() consumes:Show()
   timersTab:Enable() consumesTab:Disable()
  else
   consumes:Hide() menu:Show()
   consumesTab:Enable() timersTab:Disable()
  end
 end
 timersTab=button(options,"Timers",12,-6,144,function() selectTab(false) end)
 consumesTab=button(options,"Consumables",160,-6,148,function() selectTab(true) end)
 selectTab(false)
 table.insert(UISpecialFrames,"DebuffTimersOptions")
 return consumes
end
local function buildTimerControls(useColumns,rows)
 testButton=button(menu,"Test",250,-9,58,toggleTest)
 menu:SetScript("OnHide",function() editor:Hide() stopTest() end)
 label(menu,"GameFontNormalLarge",14,-13):SetText("Debuff Timers  |cff64dfcc"..class.."|r")
 profileUI()
 for i,x in ipairs(spells) do
  local c=CreateFrame("CheckButton","DebuffTimerCheck"..i,menu,"UICheckButtonTemplate")
  local col,row=12,i
  if useColumns and i>rows then col=228 row=i-rows end
  c:SetWidth(25) c:SetHeight(25) c:SetPoint("TOPLEFT",menu,"TOPLEFT",col,-41-26*row)
  c.key=x.name
  c:SetChecked(db.on[x.name])
  c:SetScript("OnClick",function() db.on[this.key]=this:GetChecked() and true or false end)
  label(c,"GameFontHighlight",29,-6):SetText(x.selfOnly and (x.name.." (self)") or x.name)
  checks[i]=c
 end
 for i=1,math.max(table.getn(spells),table.getn(samples)) do
  local b=CreateFrame("StatusBar",nil,window)
  b:SetWidth(242) b:SetHeight(23) b:SetPoint("TOPLEFT",window,"TOPLEFT",32,-3-26*i)
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  b.icon=b:CreateTexture(nil,"ARTWORK") b.icon:SetWidth(23) b.icon:SetHeight(23)
  b.icon:SetPoint("RIGHT",b,"LEFT",-2,0)
  b.title=label(b,"GameFontHighlight",5,-5)
  b.time=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  b.time:SetPoint("RIGHT",b,"RIGHT",-4,0)
  b.time:SetJustifyH("RIGHT")
  bars[i]=b
 end
 local y=-71-26*rows
 local lock=CreateFrame("CheckButton","DebuffTimersLock",menu,"UICheckButtonTemplate")
 lock:SetWidth(25) lock:SetHeight(25)
 lock:SetPoint("TOPLEFT",menu,"TOPLEFT",12,y)
 lock:SetChecked(db.locked or false)
 label(lock,"GameFontHighlight",29,-6):SetText("Lock timer window and hide header")
 lock:SetScript("OnClick",function() lockWindow(this:GetChecked()) end)
 y=y-28
 local alertLock=CreateFrame("CheckButton","DebuffTimersWarningLock",menu,"UICheckButtonTemplate")
 alertLock:SetWidth(25) alertLock:SetHeight(25)
 alertLock:SetPoint("TOPLEFT",menu,"TOPLEFT",12,y)
 alertLock:SetChecked(db.warnLocked)
 label(alertLock,"GameFontHighlight",29,-6):SetText("Lock warning window")
 alertLock:SetScript("OnClick",function() lockWarning(this:GetChecked()) end)
 button(menu,"Reset Position",192,y,114,resetWarning)
 y=y-29
 warningSize=label(menu,"GameFontNormal",14,y-5)
 button(menu,"-",126,y,26,function() resizeWarning(db.warnSize-5) end)
 button(menu,"50%",154,y,40,function() resizeWarning(50) end)
 button(menu,"75%",196,y,40,function() resizeWarning(75) end)
 button(menu,"100%",238,y,43,function() resizeWarning(100) end)
 button(menu,"+",283,y,25,function() resizeWarning(db.warnSize+5) end)
 resizeWarning(db.warnSize)
 y=y-29
 sizeLabel=label(menu,"GameFontNormal",14,y-5)
 button(menu,"-",126,y,26,function() resize(db.size-5) end)
 button(menu,"50%",154,y,40,function() resize(50) end)
 button(menu,"75%",196,y,40,function() resize(75) end)
 button(menu,"100%",238,y,43,function() resize(100) end)
 button(menu,"+",283,y,25,function() resize(db.size+5) end)
 if window.SetClampedToScreen then window:SetClampedToScreen(true) end
 resize(db.size)
 lockWindow(db.locked)
 y=y-32
 local function all(v)
  for _,c in ipairs(checks) do db.on[c.key]=v c:SetChecked(v) end
 end
 button(menu,"All",14,y,54,function() all(true) end)
 button(menu,"None",72,y,56,function() all(false) end)
 button(menu,"Pin / hide idle",132,y,110,function() db.pin=not db.pin end)
 button(menu,"Done",246,y,60,toggle)
 label(menu,"GameFontNormal",15,y-31):SetText("Background color and opacity")
 backgroundRow(window,"timerBG","Timer color",y-49,.035,.055,.085)
 backgroundRow(warning,"warningBG","Warning color",y-74,.16,.04,.025)
end
local function ui()
 buildTimerWindow()
 local rows=table.getn(spells)
 local useColumns=rows>11
 if useColumns then rows=math.ceil(rows/2) end
 local consumes=buildTabs(useColumns,rows)
 buildTimerControls(useColumns,rows)
 consumables=DebuffTimersConsumables(db,consumes,rows+5,box,label,button,say,playerBuffName)
 button(consumes,"Done",246,-274-26*rows,60,toggle)
end
local function capacity()
 return 32
end
local function command(msg)
 if msg=="consumes" or string.find(msg,"^consumes%s") then
  consumables.command(string.gsub(msg,"^consumes%s*",""))
  return
 end
 local _,_,requested=string.find(msg,"^profile%s+(.+)$")
 if msg=="profile" then say("Profiles  "..table.concat(names(),", ").."  |  Active  "..db.profile) return end
 if requested then
  local match=findProfile(requested)
  if match then switchProfile(match) say("Active profile  "..db.profile)
  else say("Unknown profile. Use /dt to create one.") end
  return
 end
 local _,_,width=string.find(msg,"^warning%s+(%d+)%%?%s*$")
 if width then resizeWarning(width) return end
 msg=string.gsub(msg,"^width%s+","size ")
 local _,_,percent=string.find(msg,"^size%s+(%d+)%%?%s*$")
 if percent then
  resize(percent)
  say("Width "..db.size.."%")
  return
 end
 local _,_,secs,n=string.find(msg,"^add (%d+) (.+)$")
 if secs then
  local total=0
  for _,r in ipairs(DebuffTimerData) do if r[1]==class then total=total+1 end end
  for k in pairs(db.custom) do if not byName[k] or table.getn(byName[k].ranks)==0 then total=total+1 end end
  if tonumber(secs)<1 or tonumber(secs)>600 or string.len(n)>26 or byName[n] or total>=capacity() then
   say("Use a new name up to 26 characters and 1-600 seconds. Maximum "..capacity().." rows.") return
  end
  db.custom[n]=tonumber(secs) db.on[n]=true
  say("Added "..n..". Use /reload to update the menu.") return
 end
 local _,_,remove=string.find(msg,"^remove (.+)$")
 if remove and db.custom[remove] then
  for _,watch in pairs(db.profiles) do watch[remove]=nil end
  db.custom[remove]=nil db.on[remove]=nil say("Removed. Use /reload.") return
 end
 toggle()
end
local function init()
 local _,token=UnitClass("player")
 class=token
 DebuffTimersDB=DebuffTimersDB or {on={},custom={},pin=true}
 db=DebuffTimersDB
 db.on=db.on or {}
 db.custom=db.custom or {}
 db.profile=db.profile or "Default"
 db.profiles=db.profiles or {}
 for _,r in ipairs(DebuffTimerData) do
  if r[1]==class then add(r[2],r[3],r[4],r[5]) end
 end
 for n,d in pairs(db.custom) do
  if not byName[n] and table.getn(spells)<capacity() then add(n,d,{}) end
 end
 ui()
 SLASH_DEBUFFTIMERS1="/dt" SLASH_DEBUFFTIMERS2="/debufftimers"
 SlashCmdList.DEBUFFTIMERS=command
 learn()
 local ok,v=pcall(GetCVar,"NP_EnableAuraCastEvents")
 if ok and tostring(v)=="1" and (SpellInfo or GetSpellRecField) and guid("player") then
  f:RegisterEvent("AURA_CAST_ON_OTHER")
  auraEvents=true
 end
 ready=true
 render()
 if not db.started then db.started=true options:Show() end
 say("Use /dt for "..class.." timers.")
end
-- Without aura events, inferred refreshes require a previously owned aura.
local fireHits={Fireball=true,Pyroblast=true,Scorch=true,["Fire Blast"]=true,
 ["Blast Wave"]=true,Flamestrike=true}
local frostHits={Frostbolt=true,["Frost Nova"]=true,["Cone of Cold"]=true,
 Blizzard=true,Icicles=true}
local function refresh(key,now)
 if db.on[key] and active[key] and not pending[key] then pending[key]={at=now} end
end
local function mageHit(msg,now)
 if event~="CHAT_MSG_SPELL_SELF_DAMAGE" then
  if talents["Improved Blizzard"] and string.find(msg,unit.." suffers ",1,true)==1
   and string.find(msg," from your Blizzard.",1,true) then
   refresh("Improved Blizzard",now)
   if talents["Winter's Chill"]==5 then refresh("Winter's Chill",now) end
  end
  return
 end
 local _,_,spell,verb,target=string.find(msg,"^Your (.-) (hits) (.-) for ")
 if not spell then _,_,spell,verb,target=string.find(msg,"^Your (.-) (crits) (.-) for ") end
 if target~=unit or (verb~="hits" and verb~="crits") then return end
 if spell=="Fireball" or spell=="Pyroblast" or spell=="Frostbolt" or spell=="Cone of Cold" then
  refresh(spell,now)
 end
 if talents.Ignite and verb=="crits" and fireHits[spell] then refresh("Ignite",now) end
 if spell=="Blizzard" and talents["Improved Blizzard"] then refresh("Improved Blizzard",now) end
 -- Lower ranks are probabilistic. Wait for a stack or explicit aura message.
 if talents["Winter's Chill"]==5 and frostHits[spell] then refresh("Winter's Chill",now) end
 if talents["Fire Vulnerability"]==3 and (spell=="Fire Blast" or spell=="Scorch") then
  refresh("Fire Vulnerability",now)
 end
end
local judgements={"Judgement of Light","Judgement of Wisdom","Judgement of Justice","Judgement of the Crusader"}
local function classHit(msg,now)
 local _,_,spell,verb,target=string.find(msg,"^Your (.-) (hits) (.-) for ")
 if not spell then _,_,spell,verb,target=string.find(msg,"^Your (.-) (crits) (.-) for ") end
 local melee=false
 if event=="CHAT_MSG_COMBAT_SELF_HITS" then
  if string.find(msg,"You hit "..unit.." for ",1,true)==1 then verb="hits"
  elseif string.find(msg,"You crit "..unit.." for ",1,true)==1 then verb="crits"
  else return end
  melee=true
 elseif event~="CHAT_MSG_SPELL_SELF_DAMAGE" or target~=unit or (verb~="hits" and verb~="crits") then
  return
 end
 if class=="SHAMAN" and spell=="Molten Blast" then refresh("Flame Shock",now) end
 if class=="HUNTER" then
  if talents["Piercing Shots"] and verb=="crits" and
   (spell=="Aimed Shot" or spell=="Steady Shot" or spell=="Multi-Shot") then
   refresh("Piercing Shots",now)
  end
  if talents["Stinging Nettle"] and
    (spell=="Mongoose Bite" or spell=="Explosive Trap" or spell=="Immolation Trap") then
   shortSting=now+0.5
   refresh("Serpent Sting",now)
  end
 end
 if class=="WARRIOR" and talents["Deep Wounds"] and verb=="crits" and (melee or string.find(msg,"Physical",1,true) or not string.find(msg," damage",1,true)) then refresh("Deep Wounds",now) end
 if class=="PALADIN" and (melee or spell=="Crusader Strike" or spell=="Holy Strike") then
  for _,key in ipairs(judgements) do refresh(key,now) end
 end
 if class=="PRIEST" and talents["Shadow Weaving"] and
  (spell=="Mind Blast" or spell=="Mind Flay" or spell=="Shadow Word: Pain") then
  refresh("Shadow Weaving",now)
 end
end
-- A combat message may refresh an existing effect but cannot create a visible aura.
local function combat(msg)
 if class=="HUNTER" and talents["Stinging Nettle"] and unit and msg and
   string.find(msg,unit.." suffers ",1,true)==1 and
   (string.find(msg," from your Immolation Trap.",1,true) or string.find(msg," from your Explosive Trap.",1,true)) then
  if not active["Serpent Sting"] then shortSting=GetTime()+0.5 end
 end
 if class=="HUNTER" and msg and (event=="CHAT_MSG_SPELL_SELF_BUFF" or event=="CHAT_MSG_SPELL_SELF_DAMAGE") then
  local _,_,trap=string.find(msg,"^You perform (.- Trap)")
  if not trap then _,_,trap=string.find(msg,"^You cast (.- Trap)") end
  if trap=="Freezing Trap" or trap=="Frost Trap" then trapTime[trap]=GetTime() end
 end
 if not unit or not msg or not string.find(msg,unit,1,true) then return end
 local now=GetTime()
 if not auraEvents then
  if class=="MAGE" then mageHit(msg,now) else classHit(msg,now) end
 end
 if class=="DRUID" and event=="CHAT_MSG_SPELL_SELF_DAMAGE" then
  if string.find(msg,"Your Ferocious Bite hits "..unit.." for ",1,true)==1
   or string.find(msg,"Your Ferocious Bite crits "..unit.." for ",1,true)==1 then
   beginBite(now)
  end
 end
 if (event=="CHAT_MSG_SPELL_SELF_DAMAGE" or event=="CHAT_MSG_SPELL_PET_DAMAGE")
  and string.find(msg,"interrupt "..unit.."'s ",1,true) then
  local k=event=="CHAT_MSG_SPELL_PET_DAMAGE" and "Spell Lock" or "Counterspell"
  local x=byName[k]
  if x and db.on[k] then
   local d=x.seconds
   active[k]={lock=true,d=d,finish=now+d,count=1}
  end
  return
 end
 if auraEvents or (event~="CHAT_MSG_SPELL_SELF_DAMAGE" and event~="CHAT_MSG_SPELL_SELF_BUFF") then return end
 -- Plain 1.12 has no caster on "is afflicted by" lines.
 for k,on in pairs(db.on) do
  if on and (msg=="You perform "..k.." on "..unit.."."
   or msg=="You cast "..k.." on "..unit.."."
   or string.find(msg,"Your "..k.." hits "..unit.." for ",1,true)==1
   or string.find(msg,"Your "..k.." crits "..unit.." for ",1,true)==1) then
   pending[k]={at=now}
  end
 end
end
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("RAID_ROSTER_UPDATE")
f:RegisterEvent("BAG_UPDATE")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("CHARACTER_POINTS_CHANGED")
f:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS")
f:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF")
f:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE")
f:RegisterEvent("CHAT_MSG_SPELL_PET_DAMAGE")
f:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE")
f:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_DAMAGE")
f:SetScript("OnEvent",function()
 if event=="PLAYER_LOGIN" then if not ready then init() end return end
 if not ready then return end
 if event=="RAID_ROSTER_UPDATE" then consumables.raid()
 elseif event=="BAG_UPDATE" then consumables.bagUpdate()
 elseif event=="AURA_CAST_ON_OTHER" then auraCast(arg1,arg2,arg3,arg8)
 elseif event=="PLAYER_ENTERING_WORLD" then parked={} reset() restoreNextFrame=true
 elseif event=="PLAYER_LOGOUT" then finishTimerDrag() finishDrag()
 elseif event=="PLAYER_REGEN_DISABLED" then stopTest()
 elseif event=="PLAYER_TARGET_CHANGED" then
  if not currentID then reset() end
  scan() render()
 elseif event=="SPELLS_CHANGED" then learn()
 elseif event=="CHARACTER_POINTS_CHANGED" then updateTalents()
 else combat(arg1) end
end)
f:SetScript("OnUpdate",function()
 if not ready then return end
 if restoreNextFrame then
  restoreNextFrame=nil
  placeTimer()
  placeWarning()
 end
 elapsed=elapsed+arg1
 if consumables then consumables.update(arg1) end
 if elapsed>=0.1 then
  elapsed=0
  if GetTime()>=nextTalentCheck then updateTalents() pruneTargets(GetTime()) end
  scan()
  render()
 end
end)

