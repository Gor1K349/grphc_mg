local D={}
local function read(o,k) local ok,v=pcall(function() return o[k] end); if ok then return v end end
function D.report(app)
 local scene=app.scene; local c=app.current; local L=app.services.Lighting; local lines={}
 local runtime=app.timeline.config or c; local spatial=app.spatial.config or c
 local function add(label,value) lines[#lines+1]=label..': '..tostring(value) end
 add('Редактор',app.enabled and 'включён' or 'Original')
 add('Текущее время игры',string.format('%.2f',L.ClockTime))
 local style=read(L,'LightingStyle'); local name=style and style.Name or 'недоступен для чтения'
 add('LightingStyle игры',name)
 if scene.styleRequested then add('Запрос Realistic',name=='Realistic' and 'принят' or (scene.styleError or 'стиль изменён игрой')) end
 if name~='Realistic' then add('Тени ламп','Видимость силуэтов от ламп зависит от LightingStyle, PrioritizeLightingQuality и качества клиента. Проверка: Тени → Проверить тень лампы · A/B.') end
 add('Проекции Soft',c.shadows.Projected and ('на экране '..app.projection.visible..' / 3') or 'выкл')
 add('GlobalShadows',read(L,'GlobalShadows')); add('Приоритет качества освещения',tostring(read(L,'PrioritizeLightingQuality')))
 local count,shadowed,casters=0,0,0
 for light in pairs(scene.lightIndex) do if light.Parent then count=count+1; if light.Enabled and light.Shadows then shadowed=shadowed+1 end end end
 for o in pairs(scene.index) do if o.Parent and o:IsA('BasePart') and o.CastShadow then casters=casters+1 end end
 add('Существующие лампы / с запросом теней',count..' / '..shadowed); add('CastShadow у объектов в индексе',casters)
 local emissiveShadowed=0
 for _,entry in ipairs(app.emission.pool) do
  if entry.light.Enabled and entry.light.Shadows then emissiveShadowed=emissiveShadowed+1 end
 end
 add('Лампы свечения / с запросом теней',#app.emission.pool..' / '..emissiveShadowed)
 if app.emission.config and app.emission.config.Enabled and #app.emission.pool==0 then add('Свечение','Подходящие активные источники поблизости ещё не обнаружены. Neon и эффект должны быть доступны клиенту.') end
 add('Солнечные лучи 3D',app.rays:summary('Sun')); add('Лунные лучи 3D',app.rays:summary('Moon'))
 add('Лучи ламп',app.rays:summary('Lights'))
 add('Отражения окружения',read(L,'EnvironmentSpecularScale'))
 add('Мокрый город',app.cinematic.config and string.format('пятен %d · бликов %d',app.cinematic.filmVisible,app.cinematic.glintsVisible) or 'выкл')
 add('Влажность',string.format('%.0f%%',scene.wetLevel*100))
 add('Отражения','Reflectance/блики окружения не отражают динамически весь мир; SSR/RT/зеркало отсутствуют')
 local sky=scene.nodes.sky
 if sky and sky.Parent==L then
  local builtin=true; for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do if not string.find(sky['Skybox'..face],'rbxasset://textures/sky/',1,true) then builtin=false end end
  local h=scene.horizon
  if h then
   add('Небо',h.name..' · '..h.state..' · '..h.size..' px')
   if h.reason then add('Резервное небо Roblox',h.reason) end
  else add('Небо',builtin and 'классические текстуры Roblox' or 'установлены грани по Asset ID') end
  local choice=scene.skySelection
  if choice and choice.state=='loading' then add('Выбранное небо','загрузка шести граней')
  elseif choice and choice.state=='fallback' then
   add('Выбранное небо','используется запасная карта Roblox')
   if choice.failed then add('Недоступные Asset ID',table.concat(choice.failed,', ')) end
   if choice.timedOut then add('Загрузка неба','истекло время ожидания') end
  end
  local ok,provider=pcall(function() return game:GetService('ContentProvider') end)
  if ok and provider and not h then
   for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do
    local good,status=pcall(function() return provider:GetAssetFetchStatus(sky['Skybox'..face]) end)
    add('Загрузка '..face,good and tostring(status) or 'статус загрузки недоступен')
   end
  end
 else add('Небо','настройка выключена; используется небо игры') end
 add('Дистанционный Fog',scene.fogManaged and 'включён' or 'выключен')
 add('Приземный слой',#app.spatial.fog>0 and ('частицы · '..spatial.fog.Distribution..' · ячеек '..#app.spatial.fog) or 'приземный выключен')
 add('Осадки под камерой',app.spatial.outdoors and 'открытое пространство' or 'крыша / ещё не проверено')
 local layers=0; for _ in pairs(app.spatial.weatherLayers) do layers=layers+1 end
 add('Погодные слои',layers..' / 3'); add('Частицы',app.spatial.estimated..' · оценка установившегося Rate × Lifetime')
 add('Цикл суток',runtime.timeline.Enabled and (runtime.timeline.Paused and 'пауза' or ('полный цикл '..string.format('%.1f',app.timeline:cycleSeconds(runtime.timeline)/60)..' мин')) or 'выключен')
 add('Динамические пресеты',runtime.dynamics.Enabled and (runtime.dynamics.From..' → '..runtime.dynamics.To) or 'выключены')
 if app.timeline.error then add('Ошибка перехода',app.timeline.error) end
 for key,message in pairs(scene.state.unsupported) do add('Недоступно '..key,message) end
 for key,message in pairs(app.faults) do add('Ошибка модуля '..key,message) end
 if next(scene.state.unsupported)==nil and next(app.faults)==nil then add('Ошибки записи API','не зарегистрированы; наличие эффекта в рендерере этим не подтверждается') end
 return lines
end
return D
