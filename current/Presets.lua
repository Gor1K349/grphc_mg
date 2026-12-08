local Schema=require(script.Parent.Schema)
local Looks=require(script.Parent.Looks)
local P={title='VISUAL STUDIO CURRENT  /  1.1.10',storagePath='VXNQR_VisualStudio_v1.json',art={},skies={},profiles={
 ['Maximum Visual Quality']={ParticleBudget=3000,UpdateHz=12,WorldBatch=200},
 Ultra={ParticleBudget=1800,UpdateHz=10,WorldBatch=160},High={ParticleBudget=1200,UpdateHz=8,WorldBatch=120},
 Balanced={ParticleBudget=700,UpdateHz=6,WorldBatch=90},Performance={ParticleBudget=300,UpdateHz=4,WorldBatch=60}}}
local recipes={
 {'Nostalgic Twilight','Синяя дымка, тёплые лучи и мягкий полумрак.',17.8,1.8,0.10,{78,96,127},{146,154,173},{255,208,156},0.31,1.8,-0.10,0.05,{248,246,255},0.09,0.28},
 {'Melancholic Blue','Прохладный рассеянный свет и приглушённые естественные цвета.',16.9,1.6,0.15,{82,99,126},{141,155,177},{208,222,255},0.34,2.5,-0.18,0.02,{237,246,255},0.025,0.34},
 {'Blue Hour','Пастельное небо, прохладные тени и читаемые сумерки.',18.35,1.7,0.28,{91,105,140},{140,153,182},{255,215,185},0.28,1.6,-0.05,0.04,{243,248,255},0.03,0.22},
 {'Soft Blue Hour','Уютный синий час с пониженным контрастом.',18.15,1.6,0.3,{103,112,143},{157,162,186},{255,222,201},0.26,1.9,-0.04,-0.03,{255,248,251},0.035,0.24},
 {'Nostalgic Dawn','Серо-синее утро с тёплым солнцем и низким туманом.',6.2,2.1,0.1,{91,104,127},{149,160,177},{255,211,156},0.29,1.6,-0.08,0.06,{255,248,239},0.08,0.32},
 {'Melancholic Twilight','Глубокие прохладные сумерки без потери деталей.',18.65,1.4,0.36,{88,102,132},{130,148,175},{228,220,244},0.32,2.0,-0.17,0.09,{241,248,255},0.02,0.25},
 {'Morning Serenity','Золотое солнце, прохладный воздух и белый туман над полями.',6.1,2.4,0.12,{88,107,123},{151,169,173},{255,219,153},0.25,1.1,0.08,0.08,{255,252,243},0.08,0.32},
 {'Mountain Serenity','Прохладные тени и серебристые блики горного озера.',15.8,2.3,0.02,{93,111,133},{155,171,187},{255,236,203},0.24,0.9,0.03,0.13,{250,252,255},0.045,0.12},
 {'Cinematic Realism','Естественное дневное освещение и мягкая атмосферная глубина.',14.2,2.5,0,{98,107,119},{157,167,177},{255,243,222},0.23,0.7,0.025,0.1,{255,253,248},0.045,0.14},
}
for _,r in ipairs(recipes) do
 local x=Schema.defaults(); x.lighting.ClockTime=r[3]; x.lighting.Brightness=r[4]; x.lighting.ExposureCompensation=r[5]
 x.lighting.Ambient=r[6]; x.lighting.OutdoorAmbient=r[7]; x.lighting.ColorShift_Top=r[8]
 x.atmosphere.Density=r[9]; x.atmosphere.Haze=r[10]; x.grading.Saturation=r[11]; x.grading.Contrast=r[12]
 x.grading.TintColor=r[13]; x.post.SunIntensity=r[14]; x.fog.Density=r[15]
 x.atmosphere.Color={196,213,229}; x.atmosphere.Decay={111,131,157}
 x.fog.Enabled=r[1]=='Morning Serenity' or r[1]=='Nostalgic Dawn'
 x.clouds.Cover=r[1]=='Mountain Serenity' and 0.6 or 0.42
 x.water.Enabled=r[1]=='Mountain Serenity'; x.water.WaterReflectance=0.72
 P.art[#P.art+1]={name=r[1],description=r[2],config=x}
end
local faces={'Bk','Dn','Ft','Lf','Rt','Up'}
-- Face IDs are in Bk, Dn, Ft, Lf, Rt, Up order.
-- https://github.com/GREATCX/skyboxes/blob/main/skyboxes.md
-- https://github.com/ZeroTrace-studio/rivals-script/blob/main/skyboxes.json
-- https://create.roblox.com/docs/tutorials/use-case-tutorials/lighting/enhance-indoor-environments
-- https://devforum.roblox.com/t/new-studio-template-baseplate-2021/1127446/184
-- https://devel.deploya.dev/developer.roblox.com/en-us/articles/dynamic-clouds
local skies={
 {'Blue Hour','Сумеречный горизонт', {264908339,264907909,264909420,264909758,264908886,264907379}},
 {'Golden Sunrise','Розовые облака на рассвете', {1417494030,1417494146,1417494253,1417494402,1417494499,1417494643}},
 {'Morning Mist','Светлая дымка', {6444884337,6444884785,6444884337,6444884337,6444884337,6412503613}},
 {'Mountain Sky','Горы и озеро', {6823523318,6823525702,6823482923,6823530023,6823531746,6823528533}},
 {'Clear Summer','Классическое небо Roblox'},
 {'Overcast','Пасмурное небо', {6563115135,6563115311,6563115135,6563115135,6563115135,6563114946}},
 {'Stormy Sky','Тёмный горизонт для грозы', {6563132747,6563132877,6563132747,6563132747,6563132747,6563132641}},
 {'Golden Sunset','Тёплый закат', {162001887,161998893,162001897,162001904,162001919,162001926}},
 {'Starry Night','Ночное небо', {12064107,12064152,12064121,12063984,12064115,12064131}},
}
local skyByName={}
for _,recipe in ipairs(skies) do
 local name,description,ids=recipe[1],recipe[2],recipe[3]
 local x=Schema.defaults().sky; x.Enabled=true
 x.StarCount=name=='Starry Night' and 4500 or (name=='Blue Hour' and 2200 or 0)
 x.SunAngularSize=(name=='Golden Sunrise' or name=='Golden Sunset') and 16 or 11
 if name=='Overcast' or name=='Stormy Sky' or name=='Starry Night' then x.CelestialBodiesShown=false end
 for i,face in ipairs(faces) do
  x['Skybox'..face]=ids and ('rbxassetid://'..ids[i]) or ('rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex')
 end
 P.skies[#P.skies+1]={name=name,description=description,sky=x}; skyByName[name]=x
end
local extra={
 {'Golden Hour',17.1,2.8,0.1,{111,99,89},{255,214,153},0.21,0.7,0.12,0.16,'',0.25},
 {'Silver Overcast',12,1.4,0.35,{124,136,148},{224,232,240},0.34,2.2,-0.12,0.02,'',0.95},
 {'Rainy Boulevard',16.5,1.4,0.2,{85,101,125},{204,220,237},0.36,2.8,-0.08,0.17,'Rain',0.9},
 {'Amber Drizzle',17.2,2.1,0.1,{104,101,122},{255,205,132},0.3,1.6,0.08,0.12,'Drizzle',0.75},
 {'Thunderfront',15.5,0.9,0.4,{69,81,106},{174,191,216},0.43,3.4,-0.2,0.22,'Thunderstorm',1},
 {'Moonlit Rain',0.4,1.1,0.65,{51,70,105},{166,193,241},0.28,2,-0.1,0.14,'Downpour',0.7},
 {'Urban Neon',21.2,1.2,0.5,{68,72,105},{215,196,255},0.22,1.3,0.12,0.24,'Drizzle',0.55},
 {'Winter Morning',8.2,2.3,0.2,{124,143,164},{255,237,213},0.28,1.4,-0.08,0.06,'LightSnow',0.5},
 {'Snowfall Silence',13,1.6,0.35,{142,153,168},{232,239,250},0.38,2.5,-0.22,0,'Snowfall',0.95},
 {'Arctic Blizzard',11,1.2,0.45,{142,164,184},{217,232,255},0.5,4,-0.25,0.08,'Blizzard',1},
 {'Desert Noon',12.5,3.2,-0.12,{139,121,100},{255,238,200},0.18,0.8,-0.06,0.23,'Dust',0.12},
 {'Sahara Veil',15.1,2.1,0.1,{144,113,83},{255,202,128},0.44,3.6,-0.04,0.1,'Sandstorm',0.65},
 {'Spring Pollen',9.1,2.5,0.1,{110,131,115},{255,241,201},0.22,0.9,0.1,0.04,'Pollen',0.35},
 {'Autumn Gold',16.7,2.4,0.05,{121,100,91},{255,205,137},0.27,1.3,0.06,0.15,'Leaves',0.4},
 {'Firefly Meadow',20.1,1.1,0.6,{60,87,101},{197,221,239},0.31,1.7,0.08,0.07,'Fireflies',0.25},
 {'Lavender Dusk',18.45,1.5,0.35,{109,103,141},{255,204,210},0.29,1.4,0.03,0.09,'',0.5},
 {'Mist Islands',7.4,2.2,0.18,{114,136,149},{255,232,188},0.33,2.2,-0.03,0.08,'Mist',0.55},
 {'Highland Shafts',8.1,2.9,0.08,{104,123,132},{255,227,163},0.24,1.1,0.04,0.19,'',0.35},
 {'Midnight Silver',1.5,1,0.75,{62,82,121},{185,211,255},0.25,1,-0.14,0.12,'',0.3},
}
for _,r in ipairs(extra) do
 local x=Schema.defaults(); local l=x.lighting
 l.ClockTime=r[2]; l.Brightness=r[3]; l.ExposureCompensation=r[4]; l.Ambient=r[5]; l.OutdoorAmbient={r[5][1]+20,r[5][2]+20,r[5][3]+20}; l.ColorShift_Top=r[6]
 x.atmosphere.Density=r[7]; x.atmosphere.Haze=r[8]; x.grading.Saturation=r[9]; x.grading.Contrast=r[10]; x.clouds.Cover=r[12]
 x.weather.Enabled=r[11]~=''; if x.weather.Enabled then x.weather.Mode=r[11] end
 x.reflection.Enabled=true; x.reflection.Stone=true; x.reflection.Gloss=true
 x.reflection.AutoWet=r[11]=='Rain' or r[11]=='Drizzle' or r[11]=='Downpour' or r[11]=='Thunderstorm'
 x.emissive.Enabled=r[1]=='Urban Neon' or r[1]=='Moonlit Rain' or r[1]=='Firefly Meadow'
 x.fog.Enabled=r[1]=='Mist Islands' or r[1]=='Firefly Meadow'; x.fog.Distribution=r[1]=='Mist Islands' and 'Mixed' or 'Ground'
 x.environment.Frost=r[11]=='Blizzard' or r[11]=='Snowfall'; x.environment.Enabled=x.environment.Frost
 x.post.SunIntensity=r[1]=='Highland Shafts' and 0.13 or 0.04; x.rays.Sun=r[1]=='Highland Shafts'
 x.shadows.Artificial=true; x.shadows.Characters=true; x.shadows.Environment=true
 if r[1]=='Thunderfront' then x.weather.Lightning=true; x.weather2.Enabled=true; x.weather2.Mode='Mist'; x.weather2.Intensity=0.2 end
 if r[1]=='Autumn Gold' then x.weather2.Enabled=true; x.weather2.Mode='Pollen'; x.weather2.Intensity=0.15 end
 P.art[#P.art+1]={name=r[1],description='Свет, облачность и '..(r[11]~='' and r[11] or 'атмосферная глубина')..' · редактируемый образ',config=x}
end
P.grades={
 {name='Amber Film',description='Медовые света и мягкий контраст.',TintColor={255,230,197},Temperature=6000,Contrast=0.12,Saturation=-0.13,Brightness=0.02},
 {name='Silver Blue',description='Холодное серебро и приглушённые цвета.',TintColor={215,233,255},Temperature=7500,Contrast=0.16,Saturation=-0.28,Brightness=0.035},
}
for i,grade in ipairs(P.grades) do
 local base=P.art[i==1 and 9 or 2].config
 local cfg=Schema.clone(base)
 cfg.grading=Schema.defaults().grading
 for _,field in ipairs({'TintColor','Temperature','Contrast','Saturation','Brightness'}) do cfg.grading[field]=grade[field] end
 grade.config=Schema.clone(cfg.grading)
 cfg.lighting.ClockTime=i==1 and 17.05 or 18.84
 cfg.lighting.Ambient=i==1 and {103,117,132} or {95,110,136}
 cfg.lighting.OutdoorAmbient=i==1 and {154,160,168} or {142,156,173}
 cfg.post.Vignette=true; cfg.post.VignetteIntensity=i==1 and 0.24 or 0.18
 P.art[#P.art+1]={name=grade.name,description=grade.description,config=cfg}
end
local referenceLooks={
 ['Soft Blue Hour']={
  sky='Golden Sunrise',
  config={
   lighting={ClockTime=18.45,Brightness=1.6,ExposureCompensation=0.16,Ambient={86,111,144},OutdoorAmbient={143,164,188},ColorShift_Top={255,190,181}},
   atmosphere={Color={183,198,231},Decay={234,167,168},Density=0.30,Haze=2.2,Glare=0.06},
   sky={Sun=false,Moon=false,StarCount=0},
   clouds={Cover=0.23,Density=0.42,Color={237,211,224}},
   grading={TintColor={237,245,255},Saturation=-0.08,Contrast=-0.05},
   post={SunRays=false,BloomIntensity=0.10},
  },
 },
 ['Nostalgic Dawn']={
  sky='Golden Sunset',
  config={
   lighting={ClockTime=6.28,Brightness=1.7,ExposureCompensation=0.13,Ambient={70,90,120},OutdoorAmbient={125,148,174},ColorShift_Top={255,184,121}},
   atmosphere={Color={178,197,225},Decay={240,160,119},Density=0.32,Haze=2.45,Glare=0.18},
   sky={SunAngularSize=7,Moon=false,StarCount=0},
   clouds={Cover=0.29,Density=0.55,Color={234,201,178}},
   fog={Enabled=true,Color={155,181,214},Density=0.52,Height=1.4,Thickness=6,Layers=3,UpperIntensity=0.32,CloudSize=37,Radius=135,Cells=38,Speed=0.55},
   grading={TintColor={239,244,255},Saturation=-0.14,Contrast=0.015},
   post={SunIntensity=0.09,SunSpread=0.66,BloomIntensity=0.14},
  },
 },
 ['Melancholic Twilight']={
  sky='Mountain Sky',
  config={
   lighting={ClockTime=18.78,Brightness=1.35,ExposureCompensation=0.24,Ambient={67,97,128},OutdoorAmbient={111,147,178},ColorShift_Top={179,204,238}},
   atmosphere={Color={166,192,218},Decay={110,145,187},Density=0.33,Haze=2.6,Glare=0.03},
   sky={Sun=false,Moon=false,StarCount=0},
   clouds={Cover=0.30,Density=0.57,Color={201,212,227}},
   fog={Enabled=true,Color={167,195,224},Density=0.48,Distribution='Mixed',Height=1.8,Thickness=7,MinAltitude=5,MaxAltitude=17,CloudSize=38,Radius=150,Cells=39,Speed=0.45},
   grading={TintColor={215,235,255},Saturation=-0.20,Contrast=0.055},
   post={SunRays=false,BloomIntensity=0.09},
   water={Enabled=true,WaterColor={74,113,147},WaterReflectance=0.72,WaterWaveSize=0.08,WaterWaveSpeed=7},
  },
 },
 ['Nostalgic Twilight']={
  sky='Clear Summer',
  config={
   lighting={ClockTime=17.42,Brightness=2.25,ExposureCompensation=0.12,Ambient={61,82,117},OutdoorAmbient={124,149,176},ColorShift_Top={255,187,115}},
   atmosphere={Color={163,192,224},Decay={232,155,105},Density=0.28,Haze=1.72,Glare=0.34},
   sky={SunAngularSize=9,Moon=false,StarCount=0},
   clouds={Cover=0.18,Density=0.43,Color={224,210,198}},
   fog={Enabled=true,Color={154,184,218},Density=0.39,Height=1.8,Thickness=7,CloudSize=34,Radius=128,Cells=32,Speed=0.55},
   grading={TintColor={237,245,255},Saturation=-0.07,Contrast=0.12},
   post={SunIntensity=0.16,SunSpread=0.73,LensFlare=true,LensFlareIntensity=0.29,BloomIntensity=0.18},
   rays={Sun=true,SunColor={255,210,154},Count=10,Length=55,Width=4,Opacity=0.055},
  },
 },
 ['Melancholic Blue']={
  sky='Clear Summer',
  config={
   lighting={ClockTime=15.78,Brightness=2.0,ExposureCompensation=0.20,Ambient={69,94,129},OutdoorAmbient={133,156,182},ColorShift_Top={214,234,255}},
   atmosphere={Color={172,202,229},Decay={105,151,192},Density=0.30,Haze=1.9,Glare=0.24},
   sky={CelestialBodiesShown=true,Sun=true,SunAngularSize=10.5,Moon=false,StarCount=0},
   clouds={Cover=0.15,Density=0.40,Color={211,228,245}},
   fog={Enabled=true,Color={156,191,224},Density=0.36,Height=1.8,Thickness=6,CloudSize=34,Radius=115,Cells=32,Speed=0.45},
   grading={TintColor={218,236,255},Saturation=-0.18,Contrast=0.07},
   post={SunIntensity=0.085,SunSpread=0.68,BloomIntensity=0.16},
  },
 },
}
local originalSkies={
 ['Blue Hour']='Blue Hour',
 ['Morning Serenity']='Golden Sunrise', ['Mountain Serenity']='Mountain Sky',
 ['Cinematic Realism']='Clear Summer',
}
for _,p in ipairs(P.art) do
 local cfg=p.config
 cfg.shadows.Artificial=true; cfg.shadows.Characters=true; cfg.shadows.Environment=true
 local time=cfg.lighting.ClockTime
 local mode=cfg.weather.Enabled and cfg.weather.Mode or nil
 local reference=referenceLooks[p.name]
 local sky=reference and reference.sky or originalSkies[p.name]
 if not sky then
  if mode=='Thunderstorm' then sky='Stormy Sky'
  elseif time>=22 or time<5 then sky='Starry Night'
  elseif mode=='Rain' or mode=='Drizzle' or mode=='Downpour' or cfg.clouds.Cover>=0.8 then sky='Overcast'
  elseif cfg.fog.Enabled then sky='Morning Mist'
  elseif time<8 then sky='Golden Sunrise'
  elseif time>=18 then sky='Blue Hour'
  elseif time>=16 then sky='Golden Sunset'
  else sky='Clear Summer' end
 end
 cfg.sky=Schema.clone(skyByName[sky])
 cfg.sky.Yaw=math.floor(time*15+0.5)%360
 local cloud=cfg.clouds
 local color=cfg.atmosphere.Color
 local dusk=math.clamp((time-16)/4,0,1)*math.clamp((22-time)/3,0,1)
 cloud.Density=math.clamp(0.58+cloud.Cover*0.24+(mode=='Thunderstorm' and 0.12 or 0),0,0.95)
 cloud.Color={math.floor(225+color[1]*0.1+dusk*7),math.floor(225+color[2]*0.09),math.floor(229+color[3]*0.09-dusk*9)}
 if sky=='Starry Night' then
  cloud.Color={179,196,219}; cloud.Cover=math.min(cloud.Cover,0.48)
 elseif sky=='Overcast' or sky=='Stormy Sky' then
  cloud.Color=sky=='Stormy Sky' and {145,159,184} or {193,206,224}
  cloud.Cover=math.min(cloud.Cover,0.79)
 elseif sky=='Mountain Sky' then
  cloud.Cover=0.41; cloud.Density=0.74
 end
 if reference then
  for group,values in pairs(reference.config) do
   for key,value in pairs(values) do cfg[group][key]=value end
  end
  cfg.sky.Yaw=math.floor(cfg.lighting.ClockTime*15+0.5)%360
 end
end
P.art[#P.art+1]=Looks.hdr()
Looks.appendGrades(P.grades)
P.names={}
for _,p in ipairs(P.art) do P.names[#P.names+1]=p.name end
for _,field in ipairs(Schema.groups.dynamics.fields) do if field.key=='From' or field.key=='To' then field.options=P.names end end
function P.find(name) for _,p in ipairs(P.art) do if p.name==name then return p end end end
function P.skyFor(preset,selected)
 local sky=Schema.clone(selected or preset.config.sky)
 if preset.name=='Melancholic Blue' then
  sky.Enabled=true; sky.CelestialBodiesShown=true; sky.Sun=true
  sky.SunAngularSize=preset.config.sky.SunAngularSize; sky.SunTextureId=''
 end
 return sky
end
return P
