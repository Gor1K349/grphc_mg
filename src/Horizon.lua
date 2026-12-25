-- Same spherical function on all six faces. Edges match tools/cubemap.cjs.
local Horizon={}
local palettes={
 -- Zenith, sky, rim, warm horizon, sunlit clouds, shaded clouds, coverage, noise offset.
 Indigo={{22,40,94},{78,124,186},{201,177,196},{255,189,143},{255,206,198},{77,94,150},0.43,1.3},
 Peach={{53,78,135},{155,155,183},{235,169,151},{255,218,136},{255,225,179},{121,106,148},0.58,3.9},
 Pearl={{67,111,159},{143,183,209},{226,223,211},{255,237,198},{252,245,227},{134,156,187},0.33,8.7},
 Slate={{49,67,92},{104,135,161},{175,190,204},{231,216,199},{208,222,234},{65,85,113},0.78,15.8},
 Midnight={{6,11,32},{18,34,71},{64,79,130},{129,102,146},{89,118,174},{15,25,57},0.34,29.4},
 Azure={{21,75,153},{72,156,227},{180,217,240},{252,247,219},{255,255,255},{154,181,218},0.48,11.9}
}
Horizon.names={'Indigo','Peach','Pearl','Slate','Midnight','Azure'}
Horizon.fields={'SkyboxBackContent','SkyboxDownContent','SkyboxFrontContent','SkyboxLeftContent','SkyboxRightContent','SkyboxUpContent'}
function Horizon.palette(name) return palettes[name] end
local function direction(face,u,v)
 if face==1 then return -u,-v,1 end
 if face==2 then return u,-1,-v end
 if face==3 then return u,-v,-1 end
 if face==4 then return -1,-v,-u end
 if face==5 then return 1,-v,u end
 return u,1,v
end
local function smooth(t)
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
local function channel(high,mid,rim,sun,lit,shade,low,upper,warm,cloud,light,below)
 local base=rim+(sun-rim)*warm
 base=base+(mid-base)*low
 base=base+(high-base)*upper
 return math.floor(math.clamp((base+(shade+(lit-shade)*light-base)*cloud)*below+0.5,0,255))
end
local function pixel(p,face,u,v)
 local x,y,z=direction(face,u,v)
 local inv=1/math.sqrt(x*x+y*y+z*z)
 x,y,z=x*inv,y*inv,z*inv
 local h=math.max(0,y)
 local low=smooth((h/0.39)^0.68)
 local upper=smooth((h-0.17)/0.78)
 local side=(1-z)*0.5
 local warm=side*side*math.exp(-h*7)
 local cloud,light=0,0
 if h>0.012 then
  local k=1.65/(h+0.13)
  local seed=p[8]
  local a,b=x*k+seed*1.71,z*k-seed*0.83
  local n=math.noise(a*0.56,b*0.88,seed)
  local detail=math.noise(a*1.7+n,b*2.5,seed+1)
  local wisps=math.noise(a*2.5,b*7+n*1.4,seed+4)
  local fine=math.noise(a*7+detail,b*11+wisps,seed-1)*smooth(h*6)
  local value=n+detail*0.39+wisps*0.14+fine*0.094+p[7]-0.54
  local bank=smooth((value+0.085)*3.4)
  local veil=smooth((wisps+detail*0.55-0.05)*2)*0.23
  cloud=(bank*0.87+veil*(1-bank))*smooth((h-0.012)*8)
  light=math.clamp(0.64+side*0.29-value*0.63+detail*0.22+fine*0.11,0,1)
 end
 local below=1-0.64*smooth(-y*1.7)
 local a,b,c,d,e,f=p[1],p[2],p[3],p[4],p[5],p[6]
 local r=channel(a[1],b[1],c[1],d[1],e[1],f[1],low,upper,warm,cloud,light,below)
 local g=channel(a[2],b[2],c[2],d[2],e[2],f[2],low,upper,warm,cloud,light,below)
 local blue=channel(a[3],b[3],c[3],d[3],e[3],f[3],low,upper,warm,cloud,light,below)
 return r+256*g+65536*blue+4278190080
end
function Horizon.sample(name,face,u,v) return pixel(palettes[name],face,u,v) end
function Horizon.release(job)
 if not job then return end
 for _,image in ipairs(job.images) do image:Destroy() end
 job.images={}; job.content={}; job.bytes=nil
end
function Horizon.start(name,quality)
 local size=quality=='Maximum Visual Quality' and 256 or (quality=='Ultra' and 192 or (quality=='Performance' and 96 or 128))
 return {name=name,quality=quality,size=size,images={},content={},face=1,row=0,state='building'}
end
local function advance(job)
 local n,face=job.size,job.face
 if not job.bytes then
  job.service=game:GetService('AssetService')
  job.size2=Vector2.new(n,n)
  job.bytes=buffer.create(n*n*4)
 end
 if not job.images[face] then
  job.images[face]=assert(job.service:CreateEditableImage({Size=job.size2}),'EditableImage unavailable')
 end
 local deadline=os.clock()+0.0014
 local cap=math.min(n,job.row+32)
 local p=palettes[job.name]
 repeat
  local row=job.row
  local v=2*row/(n-1)-1
  for col=0,n-1 do
   buffer.writeu32(job.bytes,(row*n+col)*4,pixel(p,face,2*col/(n-1)-1,v))
  end
  job.row=row+1
 until job.row>=cap or os.clock()>=deadline
 if job.row<n then return end
 local image=job.images[face]
 image:WritePixelsBuffer(Vector2.new(0,0),job.size2,job.bytes)
 job.content[face]=Content.fromObject(image)
 job.face=face+1; job.row=0
 if face==6 then job.bytes=nil; job.state='ready' end
end
function Horizon.step(job,sky)
 if job.state~='building' then return end
 local ok,err=pcall(function()
  if job.face==1 and job.row==0 then
   for _,key in ipairs(Horizon.fields) do assert(sky[key]~=nil,key) end
  end
  advance(job)
  if job.state=='ready' then
   -- Never show a partial sky. Scene restores all six URI fields if any write fails.
   for i,key in ipairs(Horizon.fields) do sky[key]=job.content[i] end
  end
 end)
 if not ok then
  job.reason=tostring(err); job.state='fallback'
  Horizon.release(job)
 end
end
return Horizon
