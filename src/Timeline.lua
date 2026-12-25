local Schema=require(script.Parent.Schema)
local Presets=require(script.Parent.Presets)
local Timeline={}; Timeline.__index=Timeline
local function interpolate(a,b,t)
 if type(a)=='number' and type(b)=='number' then return a+(b-a)*t end
 if type(a)=='table' and type(b)=='table' then
  local out={}; for k,v in pairs(a) do out[k]=interpolate(v,b[k],t) end; return out
 end
 if t<0.5 then return Schema.clone(a) end
 return Schema.clone(b)
end
function Timeline.new(skies) return setmetatable({skies=skies or {},clock=6,elapsed=0,blendElapsed=0,acc=0,error=nil},Timeline) end
function Timeline:configure(c,category)
 local v=c.timeline
 if (not self.config or (v.Enabled and not self.config.timeline.Enabled) or (category=='timeline' and v.StartTime~=self.config.timeline.StartTime)) then self.clock=v.StartTime end
 if not self.config or (c.dynamics.Enabled and not self.config.dynamics.Enabled) or (category=='dynamics' and (c.dynamics.From~=self.config.dynamics.From or c.dynamics.To~=self.config.dynamics.To)) then self.blendElapsed=0 end
 if category=='dynamics' or not c.dynamics.Enabled then self.frame=nil end
 self.config=Schema.clone(c)
end
local phases={{6,8,'DawnMinutes'},{8,18,'DayMinutes'},{18,20,'DuskMinutes'},{20,30,'NightMinutes'}}
function Timeline:cycleSeconds(v)
 if v.DurationMode=='Total' then return v.CycleMinutes*60/v.Speed end
 return (v.DayMinutes+v.NightMinutes+v.DawnMinutes+v.DuskMinutes)*60/v.Speed
end
function Timeline:advance(dt,v)
 if v.Paused then return end
 local seconds=self:cycleSeconds(v)
 if v.RangeLoop then
  local span=(v.RangeEnd-v.RangeStart)%24
  local offset=(self.clock-v.RangeStart)%24
  if offset>=span then offset=0 end
  self.clock=(v.RangeStart+(offset+span*dt/seconds)%span)%24; return
 end
 local total=v.DayMinutes+v.NightMinutes+v.DawnMinutes+v.DuskMinutes
 local h=self.clock<6 and self.clock+24 or self.clock
 local phasePosition=0
 for _,p in ipairs(phases) do
  local duration=seconds*v[p[3]]/total
  if h>=p[1] and h<p[2] then phasePosition=phasePosition+(h-p[1])/(p[2]-p[1])*duration; break end
  phasePosition=phasePosition+duration
 end
 local position=(phasePosition+dt)%seconds
 for _,p in ipairs(phases) do
  local duration=seconds*v[p[3]]/total
  if position<duration then self.clock=(p[1]+(p[2]-p[1])*position/duration)%24; return end
  position=position-duration
 end
end
function Timeline:step(dt)
 local c=self.config; if not c then return end
 self.elapsed=self.elapsed+dt
 if c.timeline.Enabled then self:advance(dt,c.timeline) end
 local d=c.dynamics; self.error=nil
 if not d.Enabled then self.frame=nil; return nil end
 if d.Paused and self.frame then return nil end
 if not d.Paused then self.blendElapsed=self.blendElapsed+dt end
 self.acc=self.acc+dt
 if self.acc<1/d.UpdateHz then return nil end; self.acc=0
 local from,to=Presets.find(d.From),Presets.find(d.To)
 if not from or not to then self.error='Не найден динамический пресет: '..(not from and d.From or d.To); return nil end
 local phase=self.blendElapsed/(d.Minutes*60)
 local t=d.PingPong and (1-math.abs(phase%2-1)) or math.min(1,phase)
 t=t*t*(3-2*t); self.mix=t
 local out=Schema.clone(c)
 for _,id in ipairs({'atmosphere','clouds','fog','grading','water','post'}) do out[id]=interpolate(from.config[id],to.config[id],t) end
 if d.Lighting then
  out.lighting=interpolate(from.config.lighting,to.config.lighting,t)
  local a,b=from.config.lighting.ClockTime,to.config.lighting.ClockTime
  out.lighting.ClockTime=(a+((b-a+12)%24-12)*t)%24
 end
 if d.Weather then
  local byMode={}
  for _,pair in ipairs({{from.config,1-t},{to.config,t}}) do
   for _,id in ipairs({'weather','weather2','weather3'}) do
    local w=pair[1][id]; local weight=w.Enabled and pair[2] or 0
    if weight>0.001 then
     local entry=byMode[w.Mode]
     if not entry then entry=Schema.clone(w); entry.Intensity=0; byMode[w.Mode]=entry end
     entry.Intensity=math.min(1,entry.Intensity+w.Intensity*weight)
    end
   end
  end
  local entries={}; for _,w in pairs(byMode) do entries[#entries+1]=w end
  table.sort(entries,function(a,b) return a.Intensity>b.Intensity end)
  while #entries>3 do table.remove(entries) end
  table.sort(entries,function(a,b) return a.Mode<b.Mode end)
  for i,id in ipairs({'weather','weather2','weather3'}) do out[id]=entries[i] or Schema.clone(c[id]); if not entries[i] then out[id].Enabled=false end end
 end
 if d.Sky then
  local chosen=t<0.5 and from or to
  local selected=c.sky.KeepOnPreset and c.sky or self.skies[chosen.name]
  out.sky=Presets.skyFor(chosen,selected)
 end
 -- Spatial counters are discrete; mixed colours are kept as floats for rendering only.
 for _,key in ipairs({'Cells','Layers','Seed'}) do out.fog[key]=math.floor(out.fog[key]+0.5) end
 out.settings.Smooth=c.settings.Smooth; out.settings.Transition=1/d.UpdateHz
 self.frame=out; return out
end
Timeline.interpolate=interpolate
return Timeline
