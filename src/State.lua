-- Ownership-aware reversible writes. Yield to a newer game change.
local State={}; State.__index=State
function State.new()
 return setmetatable({records={},tweens={},unsupported={},alive=true},State)
end
local function read(o,k) return pcall(function() return o[k] end) end
function State:base(o,k)
 local r=self.records[o] and self.records[o][k]
 if r then return r.base end
 local ok,v=read(o,k); if ok then return v end
 return nil
end
function State:write(o,k,value,seconds)
 if not o or value==nil or not self.alive then return false end
 local fields=self.records[o]
 local r=fields and fields[k]
 local ok,current=read(o,k)
 if not ok then self.unsupported[o.ClassName..'.'..k]=tostring(current); return false end
 if not r then
  if current==value then return true,false end
  if not fields then fields={}; self.records[o]=fields end
  r={base=current}; fields[k]=r
  local connected,conn=pcall(function() return o:GetPropertyChangedSignal(k):Connect(function()
   if r.writing then return end
   local good,newValue=read(o,k)
   if good and newValue~=r.last then r.base=newValue; r.last=nil; self.tweens[r]=nil end
  end) end)
  if connected then r.conn=conn end
 elseif r.last~=nil and current~=r.last then
  r.base=current; r.last=nil; self.tweens[r]=nil
 end
 if current==value then self.tweens[r]=nil; return true end
 local ty=typeof(value)
 if seconds and seconds>0 and (ty=='number' or ty=='Color3' or ty=='Vector3') and typeof(current)==ty then
  self.tweens[r]={object=o,key=k,start=current,target=value,time=0,duration=seconds}
  return true
 end
 self.tweens[r]=nil; r.writing=true
 local good,err=pcall(function() o[k]=value end)
 if good then local _,actual=read(o,k); r.last=actual else self.unsupported[o.ClassName..'.'..k]=tostring(err) end
 r.writing=false; return good
end
function State:step(dt)
 for r,tw in pairs(self.tweens) do
  local o,k=tw.object,tw.key
  local ok,current=read(o,k)
  if not ok or (r.last~=nil and current~=r.last) then
   if ok then r.base=current end; r.last=nil; self.tweens[r]=nil
  else
   tw.time=math.min(tw.time+dt,tw.duration)
   local a=tw.time/tw.duration; a=a*a*(3-2*a)
   local value
   if typeof(tw.target)=='number' then value=tw.start+(tw.target-tw.start)*a else value=tw.start:Lerp(tw.target,a) end
   r.writing=true
   local good,err=pcall(function() o[k]=value end)
   if good then local _,v=read(o,k); r.last=v
   else self.tweens[r]=nil; self.unsupported[o.ClassName..'.'..k]=tostring(err) end
   r.writing=false
   if tw.time>=tw.duration then self.tweens[r]=nil end
  end
 end
end
function State:release(o,k)
 local fields=self.records[o]; if not fields then return end
 local r=fields[k]; if not r then return end
 self.tweens[r]=nil
 local ok,current=read(o,k)
 if r.conn then r.conn:Disconnect() end
 if ok and r.last~=nil and current==r.last and current~=r.base then pcall(function() o[k]=r.base end) end
 fields[k]=nil
 if next(fields)==nil then self.records[o]=nil end
end
function State:releaseObject(o)
 local fields=self.records[o]; if not fields then return end
 local keys={}; for k in pairs(fields) do table.insert(keys,k) end
 for _,k in ipairs(keys) do self:release(o,k) end
end
function State:restore()
 local objects={}; for o in pairs(self.records) do table.insert(objects,o) end
 for _,o in ipairs(objects) do self:releaseObject(o) end
end
return State
