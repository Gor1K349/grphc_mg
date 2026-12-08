local Schema=require(script.Parent.Schema)
local Config={}; Config.__index=Config
function Config.new(http,path)
 return setmetatable({http=http,presets={},skies={},last=nil,ui={},error=nil,path=path or 'VXNQR_VisualStudio_Classic_v1.json'},Config)
end
local function nameOK(name) return type(name)=='string' and #name>0 and #name<=100 end
function Config:decode(text)
 if type(text)~='string' or #text>524288 then return nil,'JSON должен быть не больше 512 КБ' end
 local ok,doc=pcall(function() return self.http:JSONDecode(text) end)
 if not ok or type(doc)~='table' then return nil,'Повреждённый JSON' end
 -- Version 0 was an unwrapped config; migrate through the same validator.
 if doc.version==nil and doc.lighting then doc={version=0,config=doc} end
 if doc.version~=0 and doc.version~=1 then return nil,'Версия формата не поддерживается' end
 local clean,err=Schema.validate(doc.config)
 if not clean then return nil,err end
 local name=doc.name or 'Imported'
 if not nameOK(name) then return nil,'Недопустимое имя' end
 if doc.description~=nil and (type(doc.description)~='string' or #doc.description>1000) then return nil,'Недопустимое описание' end
 return {version=1,name=name,description=doc.description or '',config=clean}
end
function Config:encode(config,name,description)
 return self.http:JSONEncode({version=1,name=name or 'Custom',description=description or '',config=config})
end
function Config:savePreset(name,description,config)
 if not nameOK(name) then return false,'Имя: от 1 до 100 символов' end
 local checked,err=self:decode(self:encode(config,name,description)); if not checked then return false,err end
 if not self.presets[name] then local count=0; for _ in pairs(self.presets) do count=count+1 end; if count>=64 then return false,'Лимит: 64 пресета' end end
 self.presets[name]=checked; return true
end
function Config:load(read)
 if type(read)~='function' then return false,'Файловое API недоступно: используй JSON-поле' end
 local ok,text=pcall(read,self.path); if not ok then return false,'Нет сохранённой сессии' end
 if type(text)~='string' or #text>4194304 then return false,'Сессия слишком большая' end
 local good,doc=pcall(function() return self.http:JSONDecode(text) end)
 if not good or type(doc)~='table' or doc.version~=1 then return false,'Повреждённая сессия' end
 local presets,skies={},{}
 if type(doc.presets)=='table' then
  local count=0
  for name,v in pairs(doc.presets) do
   count=count+1; if count>64 then break end
   local decoded=self:decode(self.http:JSONEncode(v)); if decoded and nameOK(name) then presets[name]=decoded end
  end
 end
 if type(doc.skies)=='table' then
  local count=0
  for name,v in pairs(doc.skies) do
   count=count+1; if count>32 then break end
   local clean=Schema.validate({sky=v}); if nameOK(name) and clean then skies[name]=clean.sky end
  end
 end
 self.presets=presets; self.skies=skies
 if type(doc.ui)=='table' then
  for _,key in ipairs({'x','y','w','h'}) do local v=doc.ui[key]; if type(v)=='number' and v==v and v>=0 and v<=10000 then self.ui[key]=v end end
 end
 if doc.last then local checked=Schema.validate(doc.last); if checked then self.last=checked end end
 return true
end
function Config:importSkies(text)
 if type(text)~='string' or #text>524288 then return false,'Слишком большой JSON' end
 local ok,doc=pcall(function() return self.http:JSONDecode(text) end)
 if not ok or type(doc)~='table' or doc.version~=1 or type(doc.skies)~='table' or #doc.skies>32 then return false,'Нужен manifest.json версии 1' end
 local imported={}; local count=0
 for _,entry in ipairs(doc.skies) do
  if type(entry)~='table' or not nameOK(entry.name) or type(entry.assetIds)~='table' then return false,'Повреждённая запись неба' end
  local values={Enabled=true}
  for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do
   local key='Skybox'..face; local id=entry.assetIds[key]
   if type(id)~='string' or id=='' or not Schema.asset(id) then return false,entry.name..': заполни все шесть Asset ID' end
   values[key]=id
  end
  local clean,err=Schema.validate({sky=values}); if not clean then return false,err end
  imported[entry.name]=clean.sky; count=count+1
 end
 local total=0; for key in pairs(self.skies) do if not imported[key] then total=total+1 end end
 if total+count>32 then return false,'Максимум 32 пользовательских неба' end
 for key,value in pairs(imported) do self.skies[key]=value end
 return true,'Импортировано небес: '..count
end
function Config:save(write,last,ui)
 if type(write)~='function' then return false,'Файловое API недоступно; JSON-экспорт работает' end
 local ok,err=pcall(function() write(self.path,self.http:JSONEncode({version=1,presets=self.presets,skies=self.skies,last=last,ui=ui})) end)
 if not ok then return false,tostring(err) end
 return true,'Сессия сохранена'
end
return Config
