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
local names={'Blue Hour','Golden Sunrise','Morning Mist','Mountain Sky','Clear Summer','Overcast','Stormy Sky','Golden Sunset','Starry Night'}
for i,name in ipairs(names) do
 local x=Schema.defaults().sky; x.Enabled=true; x.Yaw=(i-1)*20
 x.StarCount= name=='Starry Night' and 5000 or (name=='Blue Hour' and 2200 or 0)
 x.SunAngularSize=(name=='Golden Sunrise' or name=='Golden Sunset') and 16 or 11
 if name=='Overcast' or name=='Stormy Sky' then x.Sun=false; x.Moon=false end
 P.skies[#P.skies+1]={name=name,description='Рецепт небесных тел. Фототекстуры: добавь свои 6 Asset ID.',sky=x}
end
return P
