local Schema=require(script.Parent.Schema)
local CityLooks=require(script.Parent.CityLooks)
local Looks=require(script.Parent.Looks)
local P={title='VISUAL STUDIO CLASSIC  /  1.2.0',storagePath='VXNQR_VisualStudio_Classic_v1.json',art={},skies={},profiles={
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
local names={'Blue Hour','Golden Sunrise','Morning Mist','Mountain Sky','Clear Summer','Overcast','Stormy Sky','Golden Sunset','Starry Night'}
for i,name in ipairs(names) do
 local x=Schema.defaults().sky; x.Enabled=true; x.Yaw=(i-1)*20
 x.StarCount= name=='Starry Night' and 5000 or (name=='Blue Hour' and 2200 or 0)
 x.SunAngularSize=(name=='Golden Sunrise' or name=='Golden Sunset') and 16 or 11
 if name=='Overcast' or name=='Stormy Sky' then x.Sun=false; x.Moon=false end
 P.skies[#P.skies+1]={name=name,description='Рецепт небесных тел. Фототекстуры: добавь свои 6 Asset ID.',sky=x}
end
-- These are real built-in Roblox textures, not fabricated published Asset IDs.
local faces={'Bk','Dn','Ft','Lf','Rt','Up'}
P.defaultSky={}
for _,face in ipairs(faces) do P.defaultSky['Skybox'..face]='rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex' end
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
-- Cloud settings are carried over from the 1.1.6 artwork of the same name.
local currentClouds={
 ['Nostalgic Twilight']={0.18,0.43,{224,210,198}},
 ['Melancholic Blue']={0.15,0.4,{211,228,245}},
 ['Blue Hour']={0.42,0.6808,{248,244,244}},
 ['Soft Blue Hour']={0.23,0.42,{237,211,224}},
 ['Nostalgic Dawn']={0.29,0.55,{234,201,178}},
 ['Melancholic Twilight']={0.3,0.57,{201,212,227}},
 ['Morning Serenity']={0.42,0.6808,{244,244,249}},
 ['Mountain Serenity']={0.41,0.74,{244,244,249}},
 ['Cinematic Realism']={0.42,0.6808,{244,244,249}},
 ['Golden Hour']={0.25,0.64,{246,244,247}},
 ['Silver Overcast']={0.79,0.808,{193,206,224}},
 ['Rainy Boulevard']={0.79,0.796,{193,206,224}},
 ['Amber Drizzle']={0.75,0.76,{193,206,224}},
 ['Thunderfront']={0.79,0.94,{145,159,184}},
 ['Moonlit Rain']={0.48,0.748,{179,196,219}},
 ['Urban Neon']={0.55,0.712,{193,206,224}},
 ['Winter Morning']={0.5,0.7,{244,244,249}},
 ['Snowfall Silence']={0.79,0.808,{193,206,224}},
 ['Arctic Blizzard']={0.79,0.82,{193,206,224}},
 ['Desert Noon']={0.12,0.6088,{244,244,249}},
 ['Sahara Veil']={0.65,0.736,{244,244,249}},
 ['Spring Pollen']={0.35,0.664,{244,244,249}},
 ['Autumn Gold']={0.4,0.676,{246,244,248}},
 ['Firefly Meadow']={0.25,0.64,{249,244,244}},
 ['Lavender Dusk']={0.5,0.7,{249,244,244}},
 ['Mist Islands']={0.55,0.712,{244,244,249}},
 ['Highland Shafts']={0.35,0.664,{244,244,249}},
 ['Midnight Silver']={0.3,0.652,{179,196,219}},
}
for _,p in ipairs(P.art) do
 local clouds=currentClouds[p.name]
 p.config.clouds.Cover=clouds[1]
 p.config.clouds.Density=clouds[2]
 p.config.clouds.Color=clouds[3]
 p.config.shadows.Artificial=true; p.config.shadows.Characters=true; p.config.shadows.Environment=true
 p.config.sky.Enabled=true
 p.config.sky.StarCount=(p.config.lighting.ClockTime>=20 or p.config.lighting.ClockTime<5) and 4500 or 300
 p.config.sky.Yaw=math.floor(p.config.lighting.ClockTime*15+0.5)%360
 for key,value in pairs(P.defaultSky) do p.config.sky[key]=value end
end
for _,p in ipairs(P.skies) do
 for key,value in pairs(P.defaultSky) do p.sky[key]=value end
 p.description='Встроенное небо Roblox; фотографические наборы требуют опубликованных Asset ID.'
end
P.grades={
 {name='Amber Film',description='Медовые света и мягкий контраст.',TintColor={255,230,197},Temperature=6000,Contrast=0.12,Saturation=-0.13,Brightness=0.02},
 {name='Silver Blue',description='Холодное серебро и приглушённые цвета.',TintColor={215,233,255},Temperature=7500,Contrast=0.16,Saturation=-0.28,Brightness=0.035},
}
for _,grade in ipairs(P.grades) do
 grade.config=Schema.defaults().grading
 for _,field in ipairs({'TintColor','Temperature','Contrast','Saturation','Brightness'}) do grade.config[field]=grade[field] end
end
P.art[#P.art+1]=Looks.hdr()
Looks.appendGrades(P.grades)
CityLooks.append(P)
P.names={}; for _,p in ipairs(P.art) do table.insert(P.names,p.name) end
for _,f in ipairs(Schema.groups.dynamics.fields) do if f.key=='From' or f.key=='To' then f.options=P.names end end
function P.find(name) for _,p in ipairs(P.art) do if p.name==name then return p end end end
function P.skyFor(preset,selected)
 return Schema.clone(selected or preset.config.sky)
end
return P
