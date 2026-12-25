-- Declarative editor and import contract. Deliberately uses ordinary client APIs only.
local S = {version = 1, groups = {}, order = {}}
local function group(id, title, note)
 local g = {id=id, title=title, note=note or '', fields={}}
 S.groups[id]=g; table.insert(S.order,id); return g
end
local function field(g,key,label,kind,default,a,b,step,note)
 local f={key=key,label=label,kind=kind,default=default,min=a,max=b,step=step,note=note}
 table.insert(g.fields,f); return f
end
local function n(g,k,l,d,a,b,s,note) return field(g,k,l,'number',d,a,b,s or 0.01,note) end
local function b(g,k,l,d,note) return field(g,k,l,'boolean',d,nil,nil,nil,note) end
local function c(g,k,l,d) return field(g,k,l,'color',d) end
local function t(g,k,l,d) return field(g,k,l,'string',d or '') end
local function e(g,k,l,d,options) local f=field(g,k,l,'enum',d); f.options=options end
local g=group('lighting','Глобальное освещение','Солнце и луна связаны со временем и широтой. Режим Realistic можно запросить в разделе «Тени». Доступность зависит от клиента.')
b(g,'Enabled','Управлять освещением',true)
n(g,'ClockTime','Время суток (часы)',6,0,23.983333,1/60)
b(g,'LockTime','Фиксировать время',false,'Явно удерживает только ClockTime. Может конфликтовать с игровым циклом суток.')
n(g,'Brightness','Яркость',2.2,0,10); n(g,'ExposureCompensation','Экспозиция',0.05,-3,3)
c(g,'Ambient','Свет в тени',{80,91,109}); c(g,'OutdoorAmbient','Наружный свет',{136,148,160})
c(g,'ColorShift_Top','Оттенок солнечного света',{255,224,177}); c(g,'ColorShift_Bottom','Нижний оттенок',{0,0,0})
n(g,'EnvironmentDiffuseScale','Рассеянный свет',0.8,0,1); n(g,'EnvironmentSpecularScale','Отражённый свет',1,0,1)
b(g,'AdaptExposure','Адаптация при входе в здание',false)
n(g,'InteriorLift','Осветление под крышей, EV',0.32,0,0.8)
n(g,'AdaptSpeed','Скорость адаптации',2,0.5,6,0.1)
n(g,'GeographicLatitude','Географическая широта',35,-90,90)
n(g,'Temperature','Температура света, K',6500,2000,12000,100,'Аппроксимация через ColorShift_Top, не спектральное освещение.')
for _,class in ipairs({'PointLight','SpotLight','SurfaceLight'}) do
 g=group(class,class,'Множители считаются от исходного значения. Цвет и расположение сохранены, пока переопределение цвета выключено.')
 b(g,'Enabled','Обрабатывать категорию',false); n(g,'Brightness','Множитель яркости',1,0,5)
 n(g,'Range','Множитель радиуса',1,0.1,3); b(g,'Shadows','Тени',true)
 b(g,'OverrideColor','Заменять цвет',false); c(g,'Color','Цвет света',{255,235,205})
 n(g,'Temperature','Температура, K',6500,2000,12000,100)
 if class~='PointLight' then n(g,'Angle','Угол',90,1,180,1) end
end
g=group('lightGlobal','Общие множители света','Применяются к категориям, у которых включена обработка.')
n(g,'Brightness','Общая интенсивность',1,0,3); n(g,'Range','Общий радиус',1,0.1,2)
g=group('shadows','Тени','Качество и расстояние теней определяет движок. CastShadow требует обработки объектов; включай категории при необходимости.')
b(g,'Enabled','Управлять глобальными тенями',true); b(g,'GlobalShadows','Солнечные тени',true)
b(g,'RequestRealistic','Запрашивать Realistic для теней ламп',false,'Меняет стиль всей сцены, если клиент разрешает. Режим игры вернётся при отключении.')
b(g,'CullLampShadows','Тени ламп только в зоне обзора',true,'Realistic · учитывает радиус света и запас по краям кадра. Движущиеся источники и исходные тени игры сохраняются.')
b(g,'Projected','Проекции от ламп в режиме Soft',false,'Локальная имитация на плоских поверхностях. Работает отдельно от нативных теней.')
n(g,'ProjectionStrength','Плотность проекций',0.42,0,0.85)
n(g,'ShadowSoftness','Мягкость',0.4,0,1)
b(g,'Artificial','Включать тени всех искусственных источников',false)
b(g,'Characters','Включать CastShadow персонажей',false); b(g,'Environment','Включать CastShadow окружения',false)
g=group('atmosphere','Атмосфера','Atmosphere и классический Fog не складываются как независимые объёмы. При включении дистанционного тумана Atmosphere временно отсоединяется.')
b(g,'Enabled','Настраивать атмосферу',true); n(g,'Density','Плотность',0.27,0,1)
n(g,'Offset','Смещение',0.1,-1,1); c(g,'Color','Цвет атмосферы',{199,218,230})
c(g,'Decay','Рассеивание',{112,132,157}); n(g,'Glare','Ореол солнца',0.15,0,10); n(g,'Haze','Дымка',1.2,0,10)
g=group('fog','Пространственный туман · имитация','Мягкие частицы над поверхностями с лучами вниз и проверкой крыши. Это не объёмное освещение; в сложных зданиях возможны ошибки.')
b(g,'Enabled','Приземный туман',false); b(g,'DistanceEnabled','Дистанционный Fog',false)
b(g,'LayerGround','Совмещать дистанционный и приземный туман',false)
n(g,'FogStart','Начало дистанционного тумана',100,0,5000,10); n(g,'FogEnd','Конец дистанционного тумана',1800,50,10000,10)
t(g,'Texture','Текстура приземного тумана · Asset ID'); c(g,'Color','Цвет тумана',{231,240,244}); n(g,'Density','Интенсивность',0.28,0,1)
n(g,'Height','Высота над поверхностью',2,0,20,0.5); n(g,'Thickness','Толщина слоя',5,1,25,0.5)
n(g,'Radius','Радиус тумана вокруг камеры',120,20,900,5); n(g,'CloudSize','Размер облаков',26,4,100,1)
n(g,'FarGrowth','Увеличение дальних облаков',0,0,2)
n(g,'ScanAbove','Высота начала поиска поверхности',45,10,180,1)
n(g,'SurfaceHeightLimit','Допустимый перепад высоты',120,20,400,1)
n(g,'NearClearance','Чистая зона у камеры, доля облака',0.33,0,2)
n(g,'EdgeFade','Ширина мягкого края',1,0.1,4)
n(g,'Irregularity','Неоднородность',0.5,0,1); n(g,'Softness','Плавность появления, с',2,0.2,5)
n(g,'Speed','Скорость движения',1.5,0,12); n(g,'Direction','Направление',40,0,360,1)
n(g,'Layers','Количество слоёв',2,1,4,1); n(g,'UpperIntensity','Интенсивность верхних слоёв',0.5,0,1)
n(g,'Cells','Облака тумана (бюджет)',32,4,140,1)
n(g,'CellsPerUpdate','Облака, проверяемые за проход',6,2,18,1)
g=group('sky','Небо','Готовые кубические карты и своё небо из шести Asset ID.')
b(g,'Enabled','Настраивать небо',false); b(g,'CelestialBodiesShown','Небесные тела',true)
e(g,'Horizon','Палитра неба','Off',{'Off','Indigo','Peach','Pearl','Slate','Midnight','Azure'})
b(g,'Sun','Показывать солнце',true); b(g,'Moon','Показывать луну',true)
n(g,'SunAngularSize','Размер солнца',11,0,60,0.5); n(g,'MoonAngularSize','Размер луны',11,0,60,0.5)
n(g,'StarCount','Количество звёзд',1500,0,5000,100); n(g,'Yaw','Поворот неба',0,0,360,1)
t(g,'SunTextureId','Текстура солнца'); t(g,'MoonTextureId','Текстура луны')
for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do t(g,'Skybox'..face,'Skybox'..face..' · Asset ID') end
g=group('clouds','Облака','Нативные облака Terrain. Их скорость и направление используют Workspace.GlobalWind; редактор его не меняет, поскольку он влияет на физику.')
b(g,'Enabled','Настраивать облака',true); b(g,'Visible','Показывать облака',true)
n(g,'Cover','Облачность',0.45,0,1); n(g,'Density','Плотность',0.55,0,1); c(g,'Color','Цвет облаков',{240,243,247})
g=group('grading','Цветокоррекция','Температура — RGB-аппроксимация. Раздельные кривые теней/средних тонов/светов и LUT недоступны через эти API.')
b(g,'Enabled','Цветокоррекция',true); n(g,'Intensity','Смешивание',1,0,1)
n(g,'Brightness','Яркость',0,-0.5,0.5); n(g,'Contrast','Контраст',0.08,-0.5,0.8)
n(g,'Saturation','Насыщенность',0.03,-1,1); c(g,'TintColor','Оттенок',{255,250,241})
n(g,'Temperature','Температура, K',6500,2000,12000,100)
b(g,'Tonemapping','Переопределять тональное отображение',false); e(g,'TonemapperPreset','Тональное отображение','Default',{'Default','Retro'})
g=group('post','Постобработка','Виньетка, зерно и экранные капли — декоративные UI-имитации. SunRays — экранный эффект, не объёмные лучи.')
b(g,'Bloom','Bloom',true); n(g,'BloomIntensity','Свечение',0.18,0,3); n(g,'BloomSize','Размер свечения',24,0,56,1); n(g,'BloomThreshold','Порог',1.3,0,5)
b(g,'SunRays','Экранные лучи солнца (Roblox)',true); n(g,'SunIntensity','Интенсивность экранных лучей',0.06,0,1); n(g,'SunSpread','Размах экранных лучей',0.75,0,1)
b(g,'DOF','Глубина резкости',false); n(g,'FocusDistance','Дистанция фокуса',80,0,500,1); n(g,'InFocusRadius','Радиус фокуса',60,0,500,1)
n(g,'NearIntensity','Ближнее размытие',0,0,1); n(g,'FarIntensity','Дальнее размытие',0.12,0,1)
b(g,'AutoFocus','Автофокус по центру кадра',false,'Работает при включённой глубине резкости. Дистанция фокуса используется, если луч ни во что не попал.')
n(g,'FocusSpeed','Скорость автофокуса',5,1,16,1)
b(g,'Blur','Общее размытие',false); n(g,'BlurSize','Размер размытия',2,0,56,1)
b(g,'MotionBlur','Motion Blur · при движении камеры',false,'Интенсивность общего размытия меняется по скорости камеры.')
n(g,'MotionBlurStrength','Сила Motion Blur',0.35,0,1)
b(g,'Vignette','Виньетка',false); n(g,'VignetteIntensity','Сила виньетки',0.2,0,0.8)
n(g,'VignetteRadius','Чистая область в центре',0.52,0.25,0.9)
b(g,'LensFlare','Блики от солнца',false); n(g,'LensFlareIntensity','Сила бликов',0.42,0,1)
b(g,'Grain','Зерно · имитация',false); n(g,'GrainIntensity','Интенсивность зерна',0.08,0,0.3)
e(g,'ScreenParticles','Частицы на экране','Off',{'Off','Petals','Leaves','Snow'})
n(g,'ScreenParticleIntensity','Плотность экранных частиц',0.50,0,1)
g=group('camera','Камера','Настраивается только угол обзора текущей камеры.')
b(g,'Enabled','Настраивать угол обзора',false); n(g,'FieldOfView','Угол обзора (FOV), °',70,1,120,1)
g=group('reflection','Отражения','Reflectance — отражение окружения; это не SSR, трассировка лучей или динамическое зеркало. Не заменяет PBR-карты.')
b(g,'Enabled','Обрабатывать материалы',false); n(g,'Reflectance','Reflectance',0.12,0,0.7)
b(g,'Metal','Металл',true); b(g,'Stone','Камень',false); b(g,'Gloss','Глянец / мокрые поверхности',false)
g=group('water','Вода','Только нативная вода Terrain. Вода, построенная игрой из MeshPart, этим модулем не меняется.')
b(g,'Enabled','Настраивать воду',false); c(g,'WaterColor','Цвет воды',{63,105,125})
n(g,'WaterTransparency','Прозрачность',0.35,0,1); n(g,'WaterReflectance','Отражения',0.65,0,1)
n(g,'WaterWaveSize','Размер волн',0.18,0,1); n(g,'WaterWaveSpeed','Скорость волн',12,0,100,1)
g=group('weather','Погода · декоративные частицы','Дождь, снег, пыль, листья и светлячки вокруг камеры. Проверка крыши приближённая. Дождь рисуется отдельными тонкими каплями. Свой Asset ID переключает слой обратно на частицы.')
b(g,'Enabled','Погода',false); e(g,'Mode','Тип','Rain',{'Rain','Snow','LightSnow','Dust','Leaves','Fireflies','Mist'})
n(g,'Intensity','Интенсивность',0.6,0,1); n(g,'Size','Размер',0.25,0.05,4)
n(g,'Rate','Частицы в секунду',160,0,500,1); n(g,'Speed','Скорость',24,0,80,1)
n(g,'Direction','Направление',0,0,360,1); n(g,'Wind','Ветер частиц',2,0,30)
c(g,'Color','Цвет частиц',{223,233,245}); n(g,'Opacity','Непрозрачность',0.45,0,1)
n(g,'Radius','Радиус погоды вокруг камеры',40,10,260,1); n(g,'RainNearBias','Концентрация дождя возле камеры',0.70,0.5,1.6); b(g,'ScreenDrops','Капли на экране · имитация',false)
b(g,'Lightning','Вспышки молний · имитация',false); n(g,'LightningInterval','Интервал молний, с',12,4,60,1)
t(g,'Texture','Своя текстура · Asset ID')
g=group('environment','Материалы и окружение','Влажность и иней — аппроксимация цвета/Reflectance по выбранным материалам, не замена текстур. PBR требует карт и авторинга SurfaceAppearance; редактор не генерирует детализацию.')
b(g,'Enabled','Визуальная обработка окружения',false); b(g,'Vegetation','Тонировать растительность',false)
c(g,'VegetationColor','Оттенок растительности',{111,145,91}); n(g,'VegetationBlend','Смешивание зелени',0.12,0,0.5)
b(g,'Frost','Иней · имитация',false); n(g,'FrostBlend','Смешивание инея',0.16,0,0.5)
g=group('cinematic','Мокрый город · JJS','Влажные пятна и блики ложатся на поверхность дороги. Блики используют цвет и направление ламп; это имитация отражения.')
b(g,'Enabled','Мокрое покрытие и блики от ламп',false)
n(g,'Wetness','Влажность покрытия',0.8,0,1)
n(g,'Radius','Радиус мокрого покрытия, studs',145,30,300,5)
n(g,'PuddleSize','Размер пятен, studs',14,3,30,1)
n(g,'GlintStrength','Сила бликов от ламп',0.9,0,1.5)
n(g,'GlintWidth','Ширина блика, studs',4,0.5,12,0.5)
n(g,'GlintLength','Длина блика, studs',18,2,40,1)
b(g,'Shelter','Учитывать навесы над дорогой',true)
b(g,'Ripples','Круги от дождя',false)
n(g,'RippleScale','Диаметр кругов',1.55,0.4,3.5,0.05)
n(g,'MaxGlints','Одновременные блики',12,1,24,1)
g=group('performance','Производительность','Профили меняют бюджет декоративных эффектов только по твоему выбору. Настройки Windows и качество графики Roblox не изменяются.')
e(g,'Profile','Профиль','Ultra',{'Maximum Visual Quality','Ultra','High','Balanced','Performance','Custom'})
n(g,'ParticleBudget','Максимум активных частиц (оценка)',1400,100,4000,50)
n(g,'UpdateHz','Обновление пространственных эффектов, Гц',8,2,20,1)
n(g,'WorldBatch','Объекты на проход',120,20,500,10)
g=group('settings','Настройки','RightShift — показать/скрыть. Скрытие сохраняет эффекты; Original временно отключает их; выход восстанавливает изменённые свойства и удаляет редактор.')
b(g,'Smooth','Плавные переходы',true); n(g,'Transition','Длительность перехода, с',0.65,0,4)
b(g,'ReplacePost','Временно отключать постэффекты игры',true)
t(g,'Hotkey','Клавиша интерфейса','RightShift'); b(g,'FileStorage','Сохранять JSON через файловое API, если доступно',true)
-- v1.1 additions preserve old keys and JSON version 1.
g=S.groups.lightGlobal; b(g,'Enabled','Обрабатывать все типы ламп общими множителями',true)
g=S.groups.shadows
b(g,'GradeShadows','Настраивать заполнение теней',false,'Регулирует цвет Ambient и диффузное заполнение. Настройка любого параметра заполнения включает этот блок.')
n(g,'Depth','Глубина теней · диффузный свет',0.35,0,1); n(g,'Darkness','Темнота теней · фоновый свет',0.25,0,0.95)
n(g,'Contrast','Контраст света / тени',0.25,0,1); c(g,'Tint','Оттенок теней',{135,158,195}); n(g,'TintStrength','Сила оттенка',0.25,0,1)
n(g,'Saturation','Насыщенность заполнения теней',1,0,2)
n(g,'OutdoorLift','Дополнительный свет на улице',0,0,0.45)
b(g,'SoftContrast','Усиливать контраст в режиме Soft',true,'Экранная коррекция затемняет тёмные области кадра, включая тени. Настройки геометрии теней остаются у Roblox.')
g=S.groups.reflection
n(g,'Specular','Блики окружения',1,0,1); b(g,'Wet','Имитация влажности',false)
b(g,'AutoWet','Намокание от дождя и высыхание',false); n(g,'WetAmount','Влажность вручную',0.65,0,1)
n(g,'WetReflectance','Отражения влажной поверхности',0.35,0,0.7); n(g,'WetDarkening','Потемнение влажной поверхности',0.14,0,0.4)
n(g,'WetSeconds','Время намокания, с',20,1,120,1); n(g,'DrySeconds','Время высыхания, с',120,5,600,1)
g=S.groups.fog
b(g,'UrbanSurfaces','Туман над дорогами / бетоном',true)
e(g,'Distribution','Распределение','Ground',{'Ground','Elevated','Mixed'})
n(g,'MinAltitude','Минимальная высота облаков над землёй',7,1,100,1)
n(g,'MaxAltitude','Максимальная высота облаков',25,2,150,1)
n(g,'Patchiness','Хаотичность распределения',0.65,0,1); n(g,'Seed','Зерно распределения',41,1,9999,1)
g=S.groups.sky
b(g,'KeepOnPreset','Сохранять выбранное небо при смене графического пресета',false)
b(g,'UseOriginalTextures','Сохранять текстуры игры вместо встроенного неба',false)
g=S.groups.weather
local modes={'Rain','Drizzle','Downpour','Thunderstorm','Snow','LightSnow','Snowfall','Blizzard','Dust','Sandstorm','Pollen','Leaves','Fireflies','Mist'}
for _,f in ipairs(g.fields) do if f.key=='Mode' then f.options=modes end end
n(g,'Lifetime','Время жизни частиц, с',4,0.5,10)
n(g,'Spread','Разброс движения',12,0,90,1); n(g,'Turbulence','Порывы ветра',0.3,0,1)
for i=2,3 do
 local layer=group('weather'..i,'Погода · слой '..i,'Независимый слой. Все слои делят общий бюджет частиц.')
 for _,f in ipairs(S.groups.weather.fields) do local copy={}; for k,v in pairs(f) do copy[k]=v end; table.insert(layer.fields,copy) end
end
g=group('emissive','Свечение → локальный свет','Neon, активные ParticleEmitter, Beam и Trail не дают реального света сами по себе. Создаём рядом декоративные PointLight. Burst-частицы без активного эмиттера определить точно нельзя.')
b(g,'Enabled','Освещать окружение от свечения',false); b(g,'Neon','Свет от Neon',true)
b(g,'Particles','Свет от частиц',true); b(g,'Beams','Свет от Beam / Trail',true)
n(g,'Brightness','Яркость добавленного света',1.6,0,8); n(g,'Range','Радиус света',18,2,60,1)
n(g,'Radius','Дальность обработки от камеры',120,20,250,5); n(g,'MaxLights','Бюджет дополнительных ламп',16,1,40,1)
b(g,'Shadows','Тени от добавленного света',true); n(g,'MaxShadowLights','Добавленные лампы с тенями',4,1,12,1); n(g,'UpdateHz','Частота обновления, Гц',8,2,20,1)
g=group('rays','Световые лучи · имитация','Полупрозрачные Beam с отсечением лучами по геометрии. Это не объёмное рассеивание и не карта теней; эффект может выглядеть плоским с некоторых ракурсов.')
e(g,'Horizon','Палитра неба','Off',{'Off','Indigo','Peach','Pearl','Slate','Midnight','Azure'})
b(g,'Sun','Пространственные солнечные лучи',false); b(g,'Moon','Пространственные лунные лучи',false); b(g,'Lights','Пространственные лучи ламп',false)
n(g,'Count','Бюджет лучей',18,2,48,1); n(g,'Length','Длина луча',45,5,120,1)
n(g,'Width','Ширина на конце',5,0.2,15); n(g,'Opacity','Непрозрачность',0.08,0,0.4)
n(g,'Radius','Область лучей солнца и луны',65,10,150,1); n(g,'UpdateHz','Обновление лучей, Гц',5,1,12,1)
c(g,'SunColor','Цвет солнечных лучей',{255,238,198}); n(g,'SunStrength','Сила солнечных лучей в 3D',1,0,2)
c(g,'MoonColor','Цвет лунных лучей',{177,204,255}); n(g,'MoonStrength','Сила лунных лучей в 3D',1,0,2)
n(g,'NearFade','Исчезновение около камеры',3,0,10)
g=group('timeline','День / ночь','Явно управляет ClockTime, пока включён. Пауза удерживает время. Длительности фаз доступны отдельно; скорость умножает ход времени.')
b(g,'Enabled','Циклическая смена времени',false); b(g,'Paused','Пауза времени',false)
e(g,'DurationMode','Длительность','Total',{'Total','Phases'})
n(g,'CycleMinutes','Полный цикл, минут',24,1,240,1); n(g,'DayMinutes','День, минут',12,0.1,120)
n(g,'NightMinutes','Ночь, минут',8,0.1,120); n(g,'DawnMinutes','Рассвет, минут',2,0.1,60); n(g,'DuskMinutes','Закат, минут',2,0.1,60)
n(g,'Speed','Скорость времени',1,0.05,20); n(g,'StartTime','Начальное время',6,0,23.983333,1/60)
b(g,'RangeLoop','Зациклить выбранный промежуток',false); n(g,'RangeStart','Начало промежутка',5,0,23.983333,1/60)
n(g,'RangeEnd','Конец промежутка',8,0,23.983333,1/60)
g=group('dynamics','Динамические пресеты','Плавное смешивание двух художественных пресетов. Текстуры Skybox переключаются в середине перехода: настоящий crossfade двух кубических небес обычный Sky не поддерживает.')
b(g,'Enabled','Анимация атмосферы и погоды',false); b(g,'Paused','Пауза перехода',false)
e(g,'From','Первый образ','Morning Serenity',{'Morning Serenity'}); e(g,'To','Второй образ','Golden Hour',{'Golden Hour'})
n(g,'Minutes','Длительность одного перехода, минут',3,0.1,60); b(g,'PingPong','Переход туда / обратно',true)
b(g,'Lighting','Менять освещение',true); b(g,'Sky','Переключать небо',true); b(g,'Weather','Менять погоду',true)
n(g,'UpdateHz','Обновление динамического образа, Гц',3,1,6,1)
-- Only the inactive values live here. The regular sliders always edit the active look.
g=group('hdr','HDR Contrast')
g.internal=true
b(g,'Enabled','HDR Contrast',false)
local switches={
 Protect={{'lighting','Brightness',2.05},{'lighting','ExposureCompensation',-0.32},
  {'lighting','EnvironmentSpecularScale',0.56},{'grading','Contrast',0.065}},
 Clear={{'atmosphere','Glare',0},{'post','Bloom',false},{'post','SunRays',false},
  {'post','Blur',false},{'post','MotionBlur',false},{'post','DOF',false},{'post','LensFlare',false}}
}
for _,mode in ipairs({'Protect','Clear'}) do
 b(g,mode,mode,false)
 for _,item in ipairs(switches[mode]) do
  for _,source in ipairs(S.groups[item[1]].fields) do
   if source.key==item[2] then
    field(g,source.key,source.label,source.kind,item[3],source.min,source.max,source.step)
    break
   end
  end
 end
end
function S.toggleHDR(cfg,mode)
 if not cfg.hdr.Enabled or not switches[mode] then return false end
 for _,item in ipairs(switches[mode]) do
  local group,key=cfg[item[1]],item[2]
  group[key],cfg.hdr[key]=cfg.hdr[key],group[key]
 end
 cfg.hdr[mode]=not cfg.hdr[mode]
 return true
end
function S.defaults()
 local out={}
 for _,id in ipairs(S.order) do out[id]={}; for _,f in ipairs(S.groups[id].fields) do
  local d=f.default; out[id][f.key]=type(d)=='table' and {d[1],d[2],d[3]} or d
 end end
 return out
end
function S.clone(v)
 if type(v)~='table' then return v end
 local o={}; for k,x in pairs(v) do o[k]=S.clone(x) end; return o
end
local function finite(v) return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge end
function S.asset(v)
 if v=='' then return '' end
 if v:match('^%d+$') then return 'rbxassetid://'..v end
 if v:match('^rbxassetid://%d+$') or v:match('^rbxasset://[%w_/%.-]+$') then return v end
 return nil
end
function S.validate(input)
 if type(input)~='table' then return nil,'Ожидался объект настроек' end
 local out=S.defaults()
 for id,values in pairs(input) do
  local g=S.groups[id]; if not g or type(values)~='table' then return nil,'Неизвестный раздел: '..tostring(id) end
  local known={}; for _,f in ipairs(g.fields) do known[f.key]=f end
  for key,v in pairs(values) do
   local f=known[key]; if not f then return nil,'Неизвестное поле: '..id..'.'..tostring(key) end
   local valid=false
   if f.kind=='number' then
    valid=finite(v) and v>=f.min and v<=f.max
    if valid and f.step==1 then valid=v%1==0 end
   elseif f.kind=='boolean' then valid=type(v)=='boolean'
   elseif f.kind=='string' then
    valid=type(v)=='string' and #v<=256
    if valid and (key:match('^Skybox') or key:match('Texture') or key=='Texture') then valid=S.asset(v)~=nil end
    if valid and key=='Hotkey' then
     valid=v:match('^[A-Za-z][A-Za-z0-9]*$')~=nil and v~='Unknown'
     if valid then local ok,keycode=pcall(function() return Enum.KeyCode[v] end); valid=ok and keycode~=nil end
    end
   elseif f.kind=='enum' then for _,x in ipairs(f.options) do if v==x then valid=true end end
    if id=='dynamics' and (key=='From' or key=='To') then valid=type(v)=='string' and #v>0 and #v<=100 end
   elseif f.kind=='color' then
    valid=type(v)=='table' and #v==3
    if valid then for k,x in pairs(v) do if type(k)~='number' or k<1 or k>3 or not finite(x) or x<0 or x>255 or x%1~=0 then valid=false end end end
   end
   if not valid then return nil,'Недопустимое значение: '..id..'.'..key end
   out[id][key]=S.clone(v)
  end
 end
 -- Recognize the original recipe in an older save without changing its appearance.
 if not input.hdr and out.lighting.ClockTime==15.25 and out.lighting.Brightness==2.75
  and out.lighting.ExposureCompensation==0.12 and out.grading.Contrast==0.21
  and out.post.BloomIntensity==0.58 and out.post.BloomSize==29 and out.post.BloomThreshold==1.12
  and out.shadows.GradeShadows and out.shadows.Depth==0.54 then out.hdr.Enabled=true end
 if out.fog.MinAltitude>out.fog.MaxAltitude then return nil,'Минимальная высота больше максимальной' end
 if out.timeline.RangeLoop and math.abs(out.timeline.RangeEnd-out.timeline.RangeStart)<1/120 then return nil,'Начало и конец промежутка должны различаться' end
 if out.fog.FogEnd<=out.fog.FogStart then return nil,'FogEnd должен быть больше FogStart' end
 return out
end
return S
