local Schema=require(script.Parent.Schema)
local Looks={}
function Looks.hdr()
 local cfg=Schema.defaults()
 local lighting=cfg.lighting
 lighting.ClockTime=15.25; lighting.Brightness=2.75; lighting.ExposureCompensation=0.12
 lighting.Ambient={86,95,114}; lighting.OutdoorAmbient={164,174,185}
 lighting.ColorShift_Top={255,231,195}; lighting.EnvironmentDiffuseScale=0.32
 lighting.EnvironmentSpecularScale=0.85
 local shadows=cfg.shadows
 shadows.GradeShadows=true; shadows.GlobalShadows=true; shadows.ShadowSoftness=0.05
 shadows.Characters=true; shadows.Environment=true
 shadows.Depth=0.54; shadows.Darkness=0.30; shadows.Contrast=0.30
 shadows.Tint={164,193,240}; shadows.TintStrength=0.32
 shadows.Saturation=1.28; shadows.OutdoorLift=0.10
 cfg.atmosphere.Density=0.23; cfg.atmosphere.Haze=0.62; cfg.atmosphere.Glare=0.21
 cfg.atmosphere.Color={205,219,232}; cfg.atmosphere.Decay={175,165,141}
 cfg.clouds.Cover=0.31; cfg.clouds.Density=0.58
 cfg.sky.Enabled=true; cfg.sky.StarCount=0
 for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do
  cfg.sky['Skybox'..face]='rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex'
 end
 cfg.grading.Contrast=0.21; cfg.grading.Saturation=0.17; cfg.grading.TintColor={255,250,240}
 cfg.post.BloomIntensity=0.58; cfg.post.BloomSize=29; cfg.post.BloomThreshold=1.12
 cfg.post.SunIntensity=0.075
 cfg.hdr.Enabled=true
 Schema.toggleHDR(cfg,'Protect')
 Schema.toggleHDR(cfg,'Clear')
 return {name='HDR Contrast',description='Глубокие холодные тени. Яркость белого и свечение переключаются отдельно под поиском.',config=cfg}
end

local filterRecipes={
 {'Clear Chrome','Нейтральный свет и плотный контраст.',{248,252,255},6500,0.22,0.04,0.015},
 {'Porcelain','Мягкий свет и приглушённые цвета.',{248,251,255},6700,-0.13,-0.28,0.05},
 {'Petrol','Холодный бирюзовый оттенок.',{181,231,244},6800,0.13,0.12,0.025},
 {'Rose Quartz','Мягкий розовый свет.',{255,220,235},6450,-0.07,0.05,0.05},
 {'Copper','Медный тон с тёплыми светами.',{255,221,189},6050,0.2,0.04,0.03},
 {'Ice Grey','Сдержанный холодный свет.',{216,241,255},7150,0.08,-0.39,0.04},
 {'Graphite','Глубокий чёрно-белый контраст.',{255,255,255},6500,0.26,-1,0.02},
 {'Paper','Светлый чёрно-белый образ.',{255,255,255},6500,-0.12,-1,0.07},
 {'Moss','Зелёный оттенок с приглушённой палитрой.',{218,241,196},6500,0.12,-0.17,0.03},
 {'Plum','Фиолетовый оттенок с мягкими тенями.',{239,215,255},6650,0.03,-0.04,0.035},
 {'High Chroma','Более насыщенные цвета.',{255,254,252},6500,0.09,0.35,0.01},
 {'Silver Screen','Холодные белые с умеренным контрастом.',{229,243,255},6800,0.17,-0.24,0.045},
 {'Washed Film','Мягкие переходы и бледные краски.',{255,246,229},6300,-0.17,-0.25,0.04},
}
function Looks.appendGrades(grades)
 for _,r in ipairs(filterRecipes) do
  local cfg=Schema.defaults().grading
  cfg.TintColor=r[3]; cfg.Temperature=r[4]; cfg.Contrast=r[5]; cfg.Saturation=r[6]; cfg.Brightness=r[7]
  grades[#grades+1]={name=r[1],description=r[2],config=cfg}
 end
end
return Looks
