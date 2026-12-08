local Schema=require(script.Parent.Schema)
local P={art={},skies={},profiles={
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
 {'Morning Mist','Сиреневые облака', {570557514,570557775,570557559,570557620,570557672,570557727}},
 {'Mountain Sky','Горы и озеро', {6823523318,6823525702,6823482923,6823530023,6823531746,6823528533}},
 {'Clear Summer','Классическое небо Roblox'},
 {'Overcast','Пасмурное небо', {6563115135,6563115311,6563115135,6563115135,6563115135,6563114946}},
 {'Stormy Sky','Серый горизонт для грозы', {6444884337,6444884785,6444884337,6444884337,6444884337,6412503613}},
 {'Golden Sunset','Тёплый закат', {162001887,161998893,162001897,162001904,162001919,162001926}},
 {'Starry Night','Ночное небо', {12064107,12064152,12064121,12063984,12064115,12064131}},
}
for _,recipe in ipairs(skies) do
 local name,description,ids=recipe[1],recipe[2],recipe[3]
 local x=Schema.defaults().sky; x.Enabled=true
 x.StarCount=name=='Starry Night' and 4500 or (name=='Blue Hour' and 2200 or 0)
 x.SunAngularSize=(name=='Golden Sunrise' or name=='Golden Sunset') and 16 or 11
 if name=='Overcast' or name=='Stormy Sky' or name=='Starry Night' then x.CelestialBodiesShown=false end
 for i,face in ipairs(faces) do
  x['Skybox'..face]=ids and ('rbxassetid://'..ids[i]) or ('rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex')
 end
 P.skies[#P.skies+1]={name=name,description=description,sky=x}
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
for _,p in ipairs(P.art) do
 local cfg=p.config
 cfg.shadows.Artificial=true; cfg.shadows.Characters=true; cfg.shadows.Environment=true
 local time=cfg.lighting.ClockTime
 local mode=cfg.weather.Enabled and cfg.weather.Mode or nil
 local sky
 if mode=='Thunderstorm' then sky=7
 elseif time>=22 or time<5 then sky=9
 elseif mode=='Rain' or mode=='Drizzle' or mode=='Downpour' or cfg.clouds.Cover>=0.8 then sky=6
 elseif time<8 then sky=2
 elseif cfg.fog.Enabled then sky=3
 elseif time>=18 then sky=1
 elseif time>=16 then sky=8
 elseif p.name=='Mountain Serenity' then sky=4
 else sky=5 end
 cfg.sky=Schema.clone(P.skies[sky].sky)
end
P.names={}
for _,p in ipairs(P.art) do P.names[#P.names+1]=p.name end
for _,field in ipairs(Schema.groups.dynamics.fields) do if field.key=='From' or field.key=='To' then field.options=P.names end end
function P.find(name) for _,p in ipairs(P.art) do if p.name==name then return p end end end
return P
