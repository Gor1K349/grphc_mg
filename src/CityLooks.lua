local Schema=require(script.Parent.Schema)
local CityLooks={}
local function color(hex)
 return {math.floor(hex/65536),math.floor(hex/256)%256,hex%256}
end
local function mist(c,density,tint)
 local f=c.fog
 f.Enabled=true; f.Color=color(tint); f.Density=density
 f.Radius=185; f.Cells=42; f.CellsPerUpdate=7; f.ScanAbove=12; f.SurfaceHeightLimit=25
 f.Height=0.85; f.Thickness=3; f.NearClearance=0.75; f.Patchiness=0.38
 f.CloudSize=30; f.FarGrowth=0.74; f.Speed=0.7; f.UpperIntensity=0.3
end
local function wet(c,strength,rain)
 local road=c.cinematic
 road.Enabled=true; road.Wetness=strength; road.GlintLength=21; road.GlintWidth=3.5
 road.GlintStrength=1.16; road.PuddleSize=15; road.MaxGlints=10; road.Ripples=rain~=nil
 if not rain then return end
 local w=c.weather
 w.Enabled=true; w.Mode=rain; w.Size=0.2; w.Intensity=0.78; w.Opacity=0.52
 w.Speed=30; w.Rate=270; w.Radius=28; w.Wind=6; w.Direction=34; w.Turbulence=0.35
 w.Color=color(0xCEE0F5)
end
local function build(base,name,sky,description,hour,sun,ev,shade,fill,key,air,decay,tint)
 local c=Schema.clone(base.config)
 local l,s,a,g,p=c.lighting,c.shadows,c.atmosphere,c.grading,c.post
 l.ClockTime=hour; l.Brightness=sun; l.ExposureCompensation=ev
 l.Ambient=color(shade); l.OutdoorAmbient=color(fill); l.ColorShift_Top=color(key)
 l.EnvironmentDiffuseScale=0.34; l.EnvironmentSpecularScale=0.82; l.AdaptExposure=true
 s.GradeShadows=true; s.SoftContrast=false; s.ShadowSoftness=0.24
 s.Depth=0.24; s.Darkness=0.11; s.Contrast=0.14; s.TintStrength=0.15
 s.Tint=color(0xAEC8FF); s.Saturation=1.08; s.OutdoorLift=0.03
 c.sky.Horizon=sky; c.sky.StarCount=0; c.sky.Yaw=hour>12 and 255 or 75
 c.sky.SunAngularSize=9; c.sky.MoonAngularSize=8
 a.Color=color(air); a.Decay=color(decay); a.Density=0.245; a.Haze=1.05; a.Glare=0.12
 c.clouds.Cover=0.22; c.clouds.Density=0.52; c.clouds.Color=color(air)
 g.TintColor=color(tint); g.Contrast=0.095; g.Saturation=0.035
 p.BloomIntensity=0.23; p.BloomSize=28; p.BloomThreshold=1.32; p.SunIntensity=0.048
 p.Vignette=true; p.VignetteIntensity=0.105; p.VignetteRadius=0.63
 return {name=name,description=description,config=c}
end
function CityLooks.append(presets)
 local base=presets.art[3]
 presets.featured={}
 local function add(...)
  local look=build(base,...)
  table.insert(presets.art,look)
  table.insert(presets.featured,look)
  return look.config
 end
 local c=add('Shibuya Blue','Indigo','Синий час после ливня. Тёплые фонари, влажный асфальт и дымка вдали.',
  18.22,1.96,0.25,0x617498,0x93A7C8,0xFFD8AB,0xC4D7F3,0xA68491,0xF5FAFF)
 c.sky.StarCount=950; c.atmosphere.Haze=1.35; c.clouds.Color=color(0xE9DFED)
 c.post.SunIntensity=0.024; c.post.BloomThreshold=1.18; c.grading.Contrast=0.075
 wet(c,0.79); mist(c,0.35,0x9AB8D7)
 c=add('Last Light','Peach','Персиковый закат, лиловые тени и контровой свет между домами.',
  17.36,2.62,0.06,0x726887,0xBCABB1,0xFFC184,0xF7D9CA,0xBA7D76,0xFFF7F2)
 c.sky.SunAngularSize=13; c.atmosphere.Glare=0.32; c.clouds.Color=color(0xF8D0C0)
 c.post.SunIntensity=0.084; c.post.LensFlare=true; c.post.LensFlareIntensity=0.14
 c.rays.Sun=true; c.rays.Count=12; c.rays.Opacity=0.042; c.rays.SunColor=color(0xFFCD96)
 c=add('Electric Midnight','Midnight','Тёмный индиго, цветной свет неона и отражения в мороси.',
  21.4,1.35,0.61,0x455776,0x687DA7,0xB4D5FF,0x8FA9DB,0x73577D,0xF4F6FF)
 c.sky.StarCount=4000; c.post.SunRays=false; c.atmosphere.Glare=0
 c.post.BloomThreshold=1.08; c.post.BloomIntensity=0.36; c.post.BloomSize=34
 c.grading.Saturation=0.11; c.grading.Contrast=0.065; c.lighting.InteriorLift=0.18
 wet(c,0.95,'Drizzle')
 local e=c.emissive
 e.Enabled=true; e.MaxLights=9; e.Radius=85; e.Range=13
 e.Brightness=1.28; e.UpdateHz=7; e.Shadows=false
 c=add('Silver Rain','Slate','Стальной свет перед грозой, косой дождь и круги на дороге.',
  15.7,1.38,0.23,0x667486,0x9FABBB,0xD5E4F8,0xBCD0DD,0x7E8D9C,0xF1F8FF)
 c.sky.Sun=false; c.post.SunRays=false; c.atmosphere.Glare=0; c.atmosphere.Haze=2.35
 c.grading.Saturation=-0.17; c.clouds.Cover=0.64; c.clouds.Density=0.79
 c.shadows.ShadowSoftness=0.86; c.atmosphere.Density=0.31
 wet(c,0.88,'Rain'); mist(c,0.3,0xAEC7D9)
 c=add('First Train','Pearl','Мягкое утро и стелющийся туман. Дальний план слегка вне фокуса.',
  6.58,2.34,0.105,0x697B8D,0xACB5BD,0xFFE2A6,0xE0E6EA,0xC5AB8D,0xFFFBF7)
 mist(c,0.44,0xE3E3D9); c.fog.Radius=225; c.clouds.Cover=0.17
 c.post.DOF=true; c.post.InFocusRadius=74; c.post.FocusDistance=46; c.post.FarIntensity=0.085
 c.grading.Contrast=0.055; c.post.SunIntensity=0.078; c.atmosphere.Haze=1.55
 c=add('Tokyo Clear','Azure','Ясный день, белые облака и резкие тени. Чистый кадр без затемнения краёв.',
  14.65,2.52,-0.055,0x687D93,0xA2B3C4,0xFFE8C7,0xCFDEF0,0xB9C7CD,0xFFFDF9)
 c.atmosphere.Density=0.195; c.atmosphere.Haze=0.55; c.clouds.Cover=0.27
 c.shadows.ShadowSoftness=0.13; c.post.BloomIntensity=0.12; c.post.SunIntensity=0.028
 c.post.Vignette=false; c.grading.Saturation=0.09; c.lighting.EnvironmentSpecularScale=0.69
 for _,p in ipairs(presets.featured) do
  table.insert(presets.skies,{name=p.config.sky.Horizon,sky=Schema.clone(p.config.sky),description=p.description})
 end
 presets.startup=presets.featured[1]
end
return CityLooks
