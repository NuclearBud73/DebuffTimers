-- English buff names, which can differ from the item names on 1.12.
local known={
 ["Well Fed"]=true,["Food Buff"]=true,["Rumsey Rum"]=true,
 ["Gordok Green Grog"]=true,["Runn Tum Tuber Surprise"]=true,
 ["Grilled Squid"]=true,["Nightfin Soup"]=true,["Dragonbreath Chili"]=true,
 ["Greater Arcane Elixir"]=true,["Arcane Elixir"]=true,
 ["Greater Agility"]=true,["Greater Intellect"]=true,["Greater Defense"]=true,
 ["Greater Strength"]=true,["Superior Defense"]=true,["Mongoose"]=true,
 ["Brute Force"]=true,["Mageblood Potion"]=true,["Mageblood"]=true,
 ["Juju Power"]=true,["Juju Might"]=true,["Juju Ember"]=true,
 ["Juju Chill"]=true,["Juju Guile"]=true,["Winterfall Firewater"]=true,
 ["Ground Scorpok Assay"]=true,["R.O.I.D.S."]=true,["Lung Juice Cocktail"]=true,
 ["Cerebral Cortex Compound"]=true,["Gizzard Gum"]=true,
 ["Supreme Power"]=true,["Distilled Wisdom"]=true,["Titans"]=true,
 ["Chromatic Resistance"]=true,["Frost Power"]=true,["Shadow Power"]=true,
 ["Greater Firepower"]=true,["Fire Power"]=true,["Demon Slaying"]=true,
 ["Spirit of Zanza"]=true,["Swiftness of Zanza"]=true,["Sheen of Zanza"]=true,
 ["Gift of Arthas"]=true,["Limited Invulnerability"]=true
}
-- Fallbacks for effects already active when the addon starts.
local defaults={
 Agility="Elixir of Agility", ["Greater Agility"]="Elixir of Greater Agility",
 ["Greater Intellect"]="Elixir of Greater Intellect",
 ["Greater Defense"]="Elixir of Greater Defense", ["Superior Defense"]="Elixir of Superior Defense",
 Mongoose="Elixir of the Mongoose", ["Brute Force"]="Elixir of Brute Force",
 Mageblood="Mageblood Potion", ["Supreme Power"]="Flask of Supreme Power",
 ["Distilled Wisdom"]="Flask of Distilled Wisdom", Titans="Flask of the Titans",
 ["Chromatic Resistance"]="Flask of Chromatic Resistance",
 ["Frost Power"]="Elixir of Frost Power", ["Shadow Power"]="Elixir of Shadow Power",
 ["Greater Firepower"]="Elixir of Greater Firepower", ["Fire Power"]="Elixir of Firepower",
 ["Demon Slaying"]="Elixir of Demonslaying"
}
-- Compare totals across all bags so moving or splitting a stack is harmless.
local function inventory()
 local items={}
 if not GetContainerItemLink then return items end
 for bag=0,4 do
  for slot=1,(GetContainerNumSlots(bag) or 0) do
   local link=GetContainerItemLink(bag,slot)
   if link then
    local _,_,name=string.find(link,"%[([^%]]+)%]")
    if name then
     local icon,count=GetContainerItemInfo(bag,slot)
     local item=items[name] or {count=0,icon=string.lower(icon or "")}
     item.count=item.count+(count or 1)
     items[name]=item
    end
   end
  end
 end
 return items
end
local function matchItem(recent,effect,slot,now)
 local icon=string.lower(GetPlayerBuffTexture(slot) or "")
 local match,best=nil,0
 for name,item in pairs(recent) do
  local score=0
  if now-item.at<=3 then
   if icon~="" and icon==item.icon then score=2 end
   if name==defaults[effect] or name==effect then score=score+4
   elseif (string.find(name,"Elixir") or string.find(name,"Flask") or string.find(name,"Scroll"))
    and string.find(name,effect,1,true) then score=score+1 end
  end
  if effect=="Well Fed" and string.find(item.icon,"inv_misc_food") then score=3 end
  if score>best then match=name best=score
  elseif score==best then match=nil end
 end
 return match
end
local function recognized(name,slot)
 local icon=string.lower(GetPlayerBuffTexture(slot) or "")
 return known[name] or defaults[name] or string.find(name,"^Flask of ") or string.find(name,"^Elixir of ")
  or string.find(name,"^Rumsey Rum ") or string.find(name," Protection Potion$")
  or string.find(name,"^Scroll of ") or string.find(icon,"inv_potion_")
end

function DebuffTimersConsumables(db,menu,pageSize,box,label,button,say,buffName)
 db.consumables=db.consumables or {choices={}}
 local settings=db.consumables
 local choices=settings.choices
 local api,active={},{}
 settings.itemNames=settings.itemNames or {}
 local items=settings.itemNames
 local function display(name) return items[name] or defaults[name] or name end
 local bags,recent,seen,dirty=nil,{},{},false
 if settings.enabled then bags=inventory() end
 function api.bagUpdate() dirty=true end
 local function scanBags(now)
  if dirty then
   dirty=false
   local nextBags=inventory()
   for name,item in pairs(bags) do
    local count=nextBags[name] and nextBags[name].count or 0
    if item.count-count==1 then recent[name]={at=now,icon=item.icon} end
   end
   bags=nextBags
  end
  for name,item in pairs(recent) do
   if now-item.at>16 then recent[name]=nil end
  end
 end
 local elapsed,inRaid,current=1,false,nil
 local check=CreateFrame("CheckButton","DebuffTimersConsumes",menu,"UICheckButtonTemplate")
 check:SetWidth(25) check:SetHeight(25)
 check:SetPoint("TOPLEFT",menu,"TOPLEFT",12,-9)
 check:SetChecked(settings.enabled or false)
 label(check,"GameFontHighlight",29,-6):SetText("Consumable reminders")

 local prompt=box("DebuffTimersConsumePrompt",340,94,155)
 prompt:SetFrameStrata("DIALOG")
 local question=label(prompt,"GameFontNormal",10,-10)
 question:SetWidth(320) question:SetHeight(40)
 local function updateQuestion()
  if current then
   question:SetText("Remind you to refresh "..display(current).." with "..settings.minutes.." min left?")
  end
 end
 label(menu,"GameFontNormal",15,-44):SetText("Warn at")
 local timeLabel=label(menu,"GameFontHighlight",104,-43)
 timeLabel:SetWidth(64) timeLabel:SetHeight(16)
 local function setMinutes(value)
  settings.minutes=math.max(1,math.min(60,math.floor(value)))
  timeLabel:SetText(settings.minutes.." min")
  updateQuestion()
  elapsed=1
 end
 button(menu,"-",74,-39,28,function() setMinutes(settings.minutes-1) end)
 button(menu,"+",170,-39,28,function() setMinutes(settings.minutes+1) end)
 button(menu,"5 min",204,-39,49,function() setMinutes(5) end)
 button(menu,"10 min",255,-39,52,function() setMinutes(10) end)
 setMinutes(tonumber(settings.minutes) or 5)
 local function notify(message)
  say(message)
  UIErrorsFrame:AddMessage(message,1,.8,.2,1,6)
 end
 local function list(automatic)
  local saved={}
  for name,watch in pairs(choices) do
   if watch then table.insert(saved,display(name)) end
  end
  table.sort(saved)
  if table.getn(saved)>0 then
   local message="Saved consumables: "..table.concat(saved,", ")
   if automatic then notify(message) else say(message) end
  elseif not automatic then say("No saved consumables.") end
 end
 function api.raid()
  local joined=GetNumRaidMembers()>0
  if joined and not inRaid and settings.enabled then list(true) end
  inRaid=joined
 end
 local function review()
  if current and (not active[current] or choices[current]~=nil) then
   prompt:Hide()
   current=nil
  end
  for name,buff in pairs(active) do
   if choices[name] then
    if buff.left<=settings.minutes*60 and not buff.warned then
     buff.warned=true
     notify("Refresh "..display(name).." ("..math.ceil(buff.left/60).." min or less left).")
    end
   elseif choices[name]==nil and not current then
    current=name
    updateQuestion()
    prompt:Show()
   end
  end
 end
 local page,rows=1,{}
 local heading=label(menu,"GameFontNormal",15,-71)
 local hint=label(menu,"GameFontHighlightSmall",15,-93)
 local empty=label(menu,"GameFontHighlight",15,-134)
 empty:SetText("No saved consumables yet.")
 local footer=-144-26*pageSize
 local previous,nextPage
 local counter=label(menu,"GameFontHighlight",62,footer-4)
 counter:SetWidth(82) counter:SetHeight(16)
 local function refreshList()
  local names,count={},0
  for name,watch in pairs(choices) do
   table.insert(names,name)
   if watch then count=count+1 end
  end
  table.sort(names,function(a,b)
   if display(a)==display(b) then return a<b end
   return display(a)<display(b)
  end)
  local total=table.getn(names)
  local pages=math.max(1,math.ceil(total/pageSize))
  page=math.max(1,math.min(page,pages))
  heading:SetText("Saved consumables   "..count.." of "..total.." selected")
  if not settings.enabled then hint:SetText("Reminders are off. Your selections are saved.")
  elseif total==0 then hint:SetText("Use a consumable to get a monitoring prompt.")
  else hint:SetText("Check to monitor. Click - to remove a buff.") end
  if total==0 then empty:Show() else empty:Hide() end
  for i,row in ipairs(rows) do
   row.key=names[(page-1)*pageSize+i]
   if row.key then
    row.title:SetText(display(row.key))
    row:SetChecked(choices[row.key])
    row:Show()
   else row:Hide() end
  end
  counter:SetText(page.." / "..pages)
  if page>1 then previous:Enable() else previous:Disable() end
  if page<pages then nextPage:Enable() else nextPage:Disable() end
 end
 local removed={}
 local function setChoice(name,watch)
  removed[name]=nil
  choices[name]=watch
  if watch==nil then items[name]=nil end
  if not watch then active[name]=nil end
  elapsed=1
  review()
  refreshList()
 end
 local function removeEntry(name)
  if not name then return end
  setChoice(name,nil)
  -- Ignore just the current application, including unchecked buffs.
  for i=0,31 do
   local slot=GetPlayerBuff(i,"HELPFUL")
   if not slot or slot<0 then break end
   if buffName(slot)==name then
    removed[name]=GetTime()+(GetPlayerBuffTimeLeft(slot) or 0)
    break
   end
  end
 end
 for i=1,pageSize do
  local row=CreateFrame("CheckButton","DebuffTimersConsumeRow"..i,menu,"UICheckButtonTemplate")
  row:SetWidth(25) row:SetHeight(25)
  row:SetPoint("TOPLEFT",menu,"TOPLEFT",12,-120-26*(i-1))
  row.title=label(row,"GameFontHighlight",29,-5)
  row.title:SetWidth(menu:GetWidth()-86) row.title:SetHeight(16)
  row.title:SetJustifyH("LEFT")
  row:SetScript("OnClick",function() setChoice(this.key,this:GetChecked() and true or false) end)
  row.remove=button(row,"-",menu:GetWidth()-52,-1,26,function() removeEntry(row.key) end)
  rows[i]=row
 end
 previous=button(menu,"<",14,footer,44,function() page=page-1 refreshList() end)
 nextPage=button(menu,">",148,footer,44,function() page=page+1 refreshList() end)
 refreshList()
 local function decide(watch)
  if not current then return end
  setChoice(current,watch)
 end
 button(prompt,"Monitor",54,-60,110,function() decide(true) end)
 button(prompt,"Ignore",176,-60,110,function() decide(false) end)
 local function enable(value)
  settings.enabled=value
  check:SetChecked(value)
  refreshList()
  if not value then
   active={}
   bags=nil recent={} seen={}
   review()
  else
   bags=inventory()
   elapsed=1
   inRaid=false
   api.raid()
  end
 end
 check:SetScript("OnClick",function() enable(this:GetChecked() and true or false) end)

 function api.command(msg)
  local _,_,action,name=string.find(msg,"^(%a+)%s+(.+)$")
  if msg=="on" or msg=="off" then enable(msg=="on")
  elseif action=="watch" or action=="ignore" or action=="forget" then
   if choices[name]==nil then
    for effect,item in pairs(items) do if item==name then name=effect break end end
    for effect,item in pairs(defaults) do if item==name then name=effect break end end
   end
   if action=="forget" then setChoice(name,nil)
   else setChoice(name,action=="watch") end
   if action=="watch" and not settings.enabled then enable(true) end
  else
   say("/dt consumes on | off | watch NAME | ignore NAME | forget NAME")
  end
  list(false)
 end

 function api.update(delta)
  if not settings.enabled then return end
  elapsed=elapsed+delta
  if elapsed<1 then return end
  elapsed=0
  api.raid()
  local now,found,stillRemoved=GetTime(),{},{}
  scanBags(now)
  local observed,changed={},false
  for i=0,31 do
   local slot=GetPlayerBuff(i,"HELPFUL")
   if not slot or slot<0 then break end
   local left=GetPlayerBuffTimeLeft(slot) or 0
   if left>0 then
    local name=buffName(slot)
    if name then
     local old=seen[name]
     local finish=now+left
     local started=old and finish<=old.finish+1 and old.started or now
     observed[name]={finish=finish,started=started}
     if now-started<=2 and next(recent) and (recognized(name,slot) or choices[name]~=nil) then
      local item=matchItem(recent,name,slot,now)
      if item then
       recent[item]=nil
       if items[name]~=item then items[name]=item changed=true end
      end
     end
    end
    if name and removed[name] and now+left<=removed[name]+1 then
     stillRemoved[name]=removed[name]
    elseif name and choices[name]~=false and (choices[name] or recognized(name,slot)) then
     local previous=active[name]
     local finish=now+left
     -- Only a new application resets a warning, even when the setting changes.
     local warned=previous and previous.warned and finish<=previous.finish+1
     found[name]={left=left,finish=finish,warned=warned}
    end
   end
  end
  removed=stillRemoved
  seen=observed
  if changed then refreshList() updateQuestion() end
  active=found
  review()
 end
 return api
end
