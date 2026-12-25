local Lamp={}
local up=Vector3.new(0,1,0)
local faces={Front=Vector3.new(0,0,-1),Back=Vector3.new(0,0,1),Top=up,Bottom=-up,Left=Vector3.new(-1,0,0),Right=Vector3.new(1,0,0)}
function Lamp.frame(lamp)
 if not lamp.Parent then return end
 local parent=lamp.Parent
 if parent:IsA('Attachment') then return parent.WorldPosition,parent.WorldCFrame,parent.Parent end
 if not parent:IsA('BasePart') then return end
 local cf=parent.CFrame
 if lamp:IsA('PointLight') then return cf.Position,cf,parent end
 local n=faces[lamp.Face.Name]
 if not n then return end
 local size=parent.Size
 return cf:PointToWorldSpace(Vector3.new(n.X*size.X,n.Y*size.Y,n.Z*size.Z)*0.5),cf,parent
end
function Lamp.weight(lamp,frame,toRoad)
 if lamp:IsA('PointLight') then return 1 end
 local axis=frame:VectorToWorldSpace(faces[lamp.Face.Name] or faces.Front)
 local limit=math.cos(math.rad(lamp.Angle)*0.5)
 local t=math.clamp((axis:Dot(toRoad.Unit)-limit)/math.max(1e-6,math.min(1-limit,0.16)),0,1)
 return t*t*(3-2*t)
end
return Lamp
