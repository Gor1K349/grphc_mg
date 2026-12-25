local Schema=require(script.Parent.Schema)
local Presets=require(script.Parent.Presets)
local Horizon=require(script.Parent.Horizon)
local ShadowProbe=require(script.Parent.ShadowProbe)
local UI={}; UI.__index=UI
local colors={bg=Color3.fromRGB(16,19,27),panel=Color3.fromRGB(24,29,40),field=Color3.fromRGB(34,41,55),text=Color3.fromRGB(230,236,247),muted=Color3.fromRGB(151,166,190),accent=Color3.fromRGB(119,185,218)}
local function make(class,props,parent)
 local o=Instance.new(class); for k,v in pairs(props or {}) do o[k]=v end; o.Parent=parent; return o
end
local function round(o,r) make('UICorner',{CornerRadius=UDim.new(0,r or 9)},o) end
local function label(parent,text,size)
 return make('TextLabel',{BackgroundTransparency=1,Text=text,TextColor3=colors.text,TextSize=size or 14,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,Size=UDim2.new(1,0,0,28)},parent)
end
function UI.new(app)
 local self=setmetatable({app=app,connections={},pageConnections={},popupConnections={},tab='home',search='',rows={},drag=nil,hidden=false,minimized=false},UI)
 local pg=app.services.Players.LocalPlayer:WaitForChild('PlayerGui')
 self.gui=make('ScreenGui',{Name='VXNQR_VisualStudio',ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=70,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},pg)
 self.decor=make('Frame',{Name='DecorativeOverlays',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=false,ZIndex=1},self.gui)
 self:createDecor()
 local saved=app.config.ui
 self.window=make('Frame',{Name='Editor',BackgroundColor3=colors.bg,BackgroundTransparency=0.05,Position=UDim2.fromOffset(saved.x or 80,saved.y or 70),Size=UDim2.fromOffset(saved.w or 930,saved.h or 670),ClipsDescendants=true,ZIndex=10},self.gui)
 round(self.window,14); make('UIStroke',{Color=Color3.fromRGB(64,85,107),Thickness=1,Transparency=0.2},self.window)
 make('UIGradient',{Color=ColorSequence.new(colors.panel,colors.bg),Rotation=35},self.window)
 self.top=make('Frame',{Size=UDim2.new(1,0,0,58),BackgroundColor3=colors.panel,BackgroundTransparency=0.1,Active=true},self.window)
 local title=label(self.top,Presets.title..' · JJS',16); title.Position=UDim2.fromOffset(20,10); title.Size=UDim2.new(1,-250,0,30); title.Font=Enum.Font.GothamBold
 local actions={{'—',function() self:toggleMinimize() end},{'□',function() self:toggleMaximize() end},{'×',function() self.app:quit() end}}
 for i,a in ipairs(actions) do
  local button=self:button(self.top,a[1],a[2],false)
  button.Size=UDim2.fromOffset(36,32); button.Position=UDim2.new(1,-(4-i)*42,0,12)
 end
 self.side=make('ScrollingFrame',{Position=UDim2.fromOffset(12,70),Size=UDim2.new(0,205,1,-122),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y},self.window)
 make('UIListLayout',{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder},self.side)
 self.tabs={}
 local tabs={{'home','Главная'},{'presets','Графические пресеты'},{'lighting','Глобальное освещение'},{'lights','Источники света'},{'shadows','Тени'},{'atmosphere','Атмосфера'},{'fog','Туман'},{'sky','Небо'},{'clouds','Облака'},{'grading','Цветокоррекция'},{'post','Постобработка'},{'reflection','Отражения'},{'cinematic','Мокрый город · JJS'},{'water','Вода'},{'weather','Погода'},{'environment','Материалы / окружение'},{'custom','Свои пресеты / JSON'},{'performance','Производительность'},{'settings','Настройки'}}
 for i,tab in ipairs(tabs) do
  local button=self:button(self.side,string.format('%02d  %s',i,tab[2]),function() self:show(tab[1]) end,false)
  button.LayoutOrder=i; button.TextSize=12; button.TextXAlignment=Enum.TextXAlignment.Left
  make('UIPadding',{PaddingLeft=UDim.new(0,10)},button); self.tabs[tab[1]]=button
 end
 self.find=make('TextBox',{PlaceholderText='Поиск по настройкам…',Text='',ClearTextOnFocus=false,TextColor3=colors.text,PlaceholderColor3=colors.muted,Font=Enum.Font.Gotham,TextSize=13,BackgroundColor3=colors.field,Position=UDim2.fromOffset(235,72),Size=UDim2.new(1,-255,0,36)},self.window); round(self.find)
 self.body=make('ScrollingFrame',{Position=UDim2.fromOffset(235,120),Size=UDim2.new(1,-255,1,-177),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,ScrollBarImageColor3=colors.accent,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y},self.window)
 self:createHDR()
 self.layout=make('UIListLayout',{Padding=UDim.new(0,9),SortOrder=Enum.SortOrder.LayoutOrder},self.body)
 make('UIPadding',{PaddingRight=UDim.new(0,8),PaddingBottom=UDim.new(0,18)},self.body)
 self.footer=label(self.window,'Готово · RightShift — скрыть / показать',12); self.footer.Position=UDim2.new(0,18,1,-42); self.footer.Size=UDim2.new(1,-180,0,30); self.footer.TextColor3=colors.muted
 self.compare=self:button(self.window,'Original / Enhanced',function() app:toggle() end,false)
 self.compare.Size=UDim2.fromOffset(160,30); self.compare.Position=UDim2.new(1,-178,1,-42); self.compare.TextSize=11
 self.grip=self:button(self.window,'◢',function() end,false); self.grip.Size=UDim2.fromOffset(22,22); self.grip.Position=UDim2.new(1,-24,1,-24)
 self:connect(self.top.InputBegan,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 and input.Position.X<self.top.AbsolutePosition.X+self.top.AbsoluteSize.X-135 then
   self.drag={kind='move',start=Vector2.new(input.Position.X,input.Position.Y),pos=self.window.AbsolutePosition}
  end
 end)
 self:connect(self.grip.InputBegan,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 then self.drag={kind='resize',start=Vector2.new(input.Position.X,input.Position.Y),size=self.window.AbsoluteSize} end end)
 self:connect(app.services.UserInputService.InputChanged,function(input)
  if input.UserInputType~=Enum.UserInputType.MouseMovement then return end
  local p=Vector2.new(input.Position.X,input.Position.Y)
  if self.drag then
   local d=p-self.drag.start
   if self.drag.kind=='move' then self.window.Position=UDim2.fromOffset(self.drag.pos.X+d.X,self.drag.pos.Y+d.Y)
   else self.window.Size=UDim2.fromOffset(self.drag.size.X+d.X,self.drag.size.Y+d.Y) end
   self:clamp()
  elseif self.slider then self.slider(p.X) end
 end)
 self:connect(app.services.UserInputService.InputEnded,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 then
   self.drag=nil
   if self.slider then local finish=self.sliderFinish; self.slider=nil; self.sliderFinish=nil; if finish then finish() end end
  end
 end)
 self:connect(app.services.UserInputService.InputBegan,function(input,processed)
  if processed or app.services.UserInputService:GetFocusedTextBox() then return end
  if input.KeyCode.Name==app.current.settings.Hotkey then self.hidden=not self.hidden; self.window.Visible=not self.hidden end
 end)
 self:connect(self.find:GetPropertyChangedSignal('Text'),function()
  self.search=self.find.Text
  self:show(self.search~='' and 'search' or self.tab)
 end)
 self:connect(self.gui:GetPropertyChangedSignal('AbsoluteSize'),function() self:clamp() end)
 self:clamp(); self:show('home'); return self
end
function UI:connect(signal,fn,page)
 local conn=signal:Connect(fn); table.insert(page=='popup' and self.popupConnections or (page and self.pageConnections or self.connections),conn); return conn
end
function UI:button(parent,text,fn,page)
 local b=make('TextButton',{Text=text,Font=Enum.Font.GothamMedium,TextSize=13,TextColor3=colors.text,BackgroundColor3=colors.field,AutoButtonColor=true,Size=UDim2.new(1,0,0,36)},parent); round(b,8)
 self:connect(b.Activated,function() local ok,err=pcall(fn); if not ok then self:status('Ошибка: '..tostring(err)) end end,page)
 self:connect(b.MouseEnter,function() if b.Parent then self.app.services.TweenService:Create(b,TweenInfo.new(0.12),{BackgroundColor3=(b:GetAttribute('RestColor') or colors.field):Lerp(colors.accent,0.18)}):Play() end end,page)
 self:connect(b.MouseLeave,function() if b.Parent then self.app.services.TweenService:Create(b,TweenInfo.new(0.12),{BackgroundColor3=b:GetAttribute('RestColor') or colors.field}):Play() end end,page)
 return b
end
function UI:createHDR()
 local panel=make('Frame',{Name='HDRContrast',Visible=false,BackgroundColor3=colors.panel,BorderSizePixel=0},self.window)
 round(panel)
 self.hdrPanel=panel
 local title=label(panel,'HDR Contrast',12)
 title.Position=UDim2.fromOffset(10,5); title.Size=UDim2.fromOffset(100,30); title.Font=Enum.Font.GothamBold
 self.hdrButtons={}
 for i,item in ipairs({{'Protect','Приглушить белое'},{'Clear','Без свечения'}}) do
  local mode,caption=item[1],item[2]
  local button=self:button(panel,caption,function()
   self.app:toggleHDR(mode)
   if self.search~='' then self:show('search')
   elseif self.tab=='lighting' or self.tab=='grading' or self.tab=='atmosphere' or self.tab=='post' then self:show(self.tab) end
   self:status(caption..(self.app.current.hdr[mode] and ' · включено' or ' · выключено'))
  end)
  button.Name=mode; button.TextSize=12; button.TextWrapped=true
  button.Position=UDim2.new((i-1)*0.5,i==1 and 110 or 55,0,5)
  button.Size=UDim2.new(0.5,-60,0,30)
  self.hdrButtons[mode]={button=button,caption=caption}
 end
end
function UI:syncHDR()
 local hdr=self.app.current.hdr
 local active=self.app.enabled and self.app.hdrActive and hdr.Enabled
 if active~=self.hdrActive then self.hdrActive=active; self:clamp() end
 if not active then return end
 for mode,item in pairs(self.hdrButtons) do
  local on=hdr[mode]
  if item.on~=on then
   item.on=on
   local b=item.button
   b.Text=item.caption..(on and '  ✓' or '')
   b.TextColor3=on and colors.bg or colors.muted
   b.BackgroundColor3=on and colors.accent or colors.field
   b:SetAttribute('RestColor',b.BackgroundColor3)
  end
 end
end
function UI:clearPopup()
 for _,conn in ipairs(self.popupConnections) do conn:Disconnect() end; self.popupConnections={}
 if self.popup then self.popup:Destroy(); self.popup=nil end
end
function UI:dropdown(anchor,options,selected,choose)
 self:clearPopup()
 local origin=self.window.AbsolutePosition; local pos=anchor.AbsolutePosition; local view=self.window.AbsoluteSize
 local width=math.min(300,view.X-30); local height=math.min(#options*36+10,240,view.Y-75)
 local x=math.clamp(pos.X-origin.X,12,math.max(12,view.X-width-12))
 local y=math.clamp(pos.Y-origin.Y+anchor.AbsoluteSize.Y+4,62,math.max(62,view.Y-height-12))
 local panel=make('ScrollingFrame',{BackgroundColor3=colors.panel,Size=UDim2.fromOffset(width,height),Position=UDim2.fromOffset(x,y),ZIndex=100,BorderSizePixel=0,ScrollBarThickness=4,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y},self.window)
 self.popup=panel; round(panel,9)
 make('UIListLayout',{Padding=UDim.new(0,2)},panel)
 make('UIPadding',{PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5),PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5)},panel)
 for _,option in ipairs(options) do
  local b=self:button(panel,(option==selected and '• ' or '')..option,function() self:clearPopup(); choose(option) end,'popup')
  b.ZIndex=101; b.Size=UDim2.new(1,-2,0,34)
 end
end
function UI:status(text) self.footer.Text=text; self.statusUntil=os.clock()+5 end
function UI:metrics(text) if not self.statusUntil or os.clock()>self.statusUntil then self.footer.Text=text end end
function UI:clamp()
 local view=self.gui.AbsoluteSize; if view.X<1 then return end
 local size=self.window.AbsoluteSize
 local width=math.min(math.max(size.X,math.min(650,view.X-16)),view.X-16)
 local height=self.minimized and 58 or math.min(math.max(size.Y,math.min(430,view.Y-16)),view.Y-16)
 local pos=self.window.AbsolutePosition
 self.window.Size=UDim2.fromOffset(width,height)
 self.window.Position=UDim2.fromOffset(math.clamp(pos.X,8,math.max(8,view.X-width-8)),math.clamp(pos.Y,8,math.max(8,view.Y-height-8)))
 -- Narrow windows retain a compact sidebar and usable content width.
 local sideWidth=width<760 and 165 or 205
 self.side.Size=UDim2.new(0,sideWidth,1,-122)
 local left=sideWidth+30
 self.find.Position=UDim2.fromOffset(left,72); self.find.Size=UDim2.new(1,-left-20,0,36)
 self.hdrPanel.Visible=self.hdrActive==true and not self.minimized
 self.hdrPanel.Position=UDim2.fromOffset(left,118); self.hdrPanel.Size=UDim2.new(1,-left-20,0,40)
 local inset=self.hdrActive and 50 or 0
 self.body.Position=UDim2.fromOffset(left,120+inset); self.body.Size=UDim2.new(1,-left-20,1,-177-inset)
end
function UI:toggleMinimize()
 self.minimized=not self.minimized
 if self.minimized then self.beforeHeight=self.window.AbsoluteSize.Y; self.window.Size=UDim2.fromOffset(self.window.AbsoluteSize.X,58)
 else self.window.Size=UDim2.fromOffset(self.window.AbsoluteSize.X,self.beforeHeight or 670) end
 self.side.Visible=not self.minimized; self.body.Visible=not self.minimized; self.find.Visible=not self.minimized
 self.footer.Visible=not self.minimized; self.compare.Visible=not self.minimized; self.grip.Visible=not self.minimized; self:clamp()
end
function UI:toggleMaximize()
 if self.minimized then self:toggleMinimize() end
 if self.beforeMax then self.window.Position=self.beforeMax.p; self.window.Size=self.beforeMax.s; self.beforeMax=nil
 else self.beforeMax={p=self.window.Position,s=self.window.Size}; local v=self.gui.AbsoluteSize; self.window.Position=UDim2.fromOffset(8,8); self.window.Size=UDim2.fromOffset(v.X-16,v.Y-16) end
 self:clamp()
end
function UI:uiState()
 local p=self.window.AbsolutePosition; local s=self.window.AbsoluteSize
 return {x=p.X,y=p.Y,w=s.X,h=self.minimized and (self.beforeHeight or 670) or s.Y}
end
function UI:clearPage()
 self:clearPopup()
 if self.slider then self.app:endGesture() end
 self.slider=nil; self.sliderFinish=nil
 for _,c in ipairs(self.pageConnections) do c:Disconnect() end; self.pageConnections={}
 for _,child in ipairs(self.body:GetChildren()) do if child:IsA('GuiObject') then child:Destroy() end end
 self.rows={}
end
function UI:text(text,size)
 local l=label(self.body,text,size); l.AutomaticSize=Enum.AutomaticSize.Y; l.Size=UDim2.new(1,-4,0,24); l.TextColor3=size and colors.text or colors.muted; return l
end
function UI:input(parent,text,placeholder,height)
 local input=make('TextBox',{Text=text or '',PlaceholderText=placeholder or '',ClearTextOnFocus=false,BackgroundColor3=colors.field,TextColor3=colors.text,PlaceholderColor3=colors.muted,Font=Enum.Font.Gotham,TextSize=13,TextXAlignment=Enum.TextXAlignment.Left,Size=UDim2.new(1,0,0,height or 36)},parent); round(input,7)
 make('UIPadding',{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,9)},input); return input
end
function UI:row(group,f)
 local value=self.app.current[group][f.key]
 local h=f.kind=='color' and 114 or (f.kind=='number' and 81 or 66)
 local card=make('Frame',{Size=UDim2.new(1,0,0,h),BackgroundColor3=colors.panel,BackgroundTransparency=0.2},self.body); round(card,9)
 local title=label(card,f.label,13); title.Position=UDim2.fromOffset(12,5); title.Size=UDim2.new(1,-24,0,25)
 if f.note then self:connect(card.MouseEnter,function() self:status(f.note) end,true) end
 local function set(v,immediate)
  local ok,err=self.app:edit(group,f.key,v,immediate)
  if not ok then self:status(err); return false end
  local grade=self.rows.shadowFillToggle
  if group=='shadows' and grade then
   local enabled=self.app.current.shadows.GradeShadows
   grade.Text=enabled and 'ВКЛ' or 'ВЫКЛ'
   grade.TextColor3=enabled and colors.accent or colors.muted
  end
  self:status(f.label..' · применено'); return true
 end
 if group=='shadows' and f.key=='ShadowSoftness' then
  local ok,style=pcall(function() return self.app.services.Lighting.LightingStyle end)
  if ok and style==Enum.LightingStyle.Soft then
   local note=label(card,'Смягчение краёв доступно в режиме Realistic.',12)
   note.Position=UDim2.fromOffset(12,30)
   note.Size=UDim2.new(1,-24,0,30)
   note.TextColor3=colors.muted
   return
  end
 end
 if f.kind=='boolean' then
  local button
  button=self:button(card,value and 'ВКЛ' or 'ВЫКЛ',function()
   local nextValue=not self.app.current[group][f.key]
   if set(nextValue) then
    if group=='shadows' and (f.key=='RequestRealistic' or f.key=='Projected') then self:show('shadows'); return end
    button.Text=nextValue and 'ВКЛ' or 'ВЫКЛ'
    button.TextColor3=nextValue and colors.accent or colors.muted
   end
  end,true)
  button.Position=UDim2.new(1,-94,0,29); button.Size=UDim2.fromOffset(80,28)
  button.TextColor3=value and colors.accent or colors.muted
  if group=='shadows' and f.key=='GradeShadows' then self.rows.shadowFillToggle=button end
 elseif f.kind=='enum' then
  local button
  button=self:button(card,tostring(value)..'  ▾',function()
   self:dropdown(button,f.options,self.app.current[group][f.key],function(option) if set(option) then button.Text=tostring(option)..'  ▾' end end)
  end,true)
  button.Position=UDim2.fromOffset(12,31); button.Size=UDim2.new(1,-24,0,28)
 elseif f.kind=='number' then
  local box=self:input(card,string.format('%.3f',value),'Число'); box.Position=UDim2.new(1,-112,0,4); box.Size=UDim2.fromOffset(99,28)
  title.Size=UDim2.new(1,-130,0,26)
  local track=make('TextButton',{Name=f.key..'Slider',Text='',AutoButtonColor=false,BackgroundColor3=colors.field,Position=UDim2.fromOffset(14,51),Size=UDim2.new(1,-28,0,7)},card); round(track,4)
  local fill=make('Frame',{BackgroundColor3=colors.accent,BorderSizePixel=0,Size=UDim2.fromScale((value-f.min)/(f.max-f.min),1)},track); round(fill,4)
  local knob=make('Frame',{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale((value-f.min)/(f.max-f.min),0.5),Size=UDim2.fromOffset(13,13),BackgroundColor3=colors.text,BorderSizePixel=0},track); round(knob,7)
  local pending=value
  local function paint(v) box.Text=string.format('%.3f',v); local a=(v-f.min)/(f.max-f.min); fill.Size=UDim2.fromScale(a,1); knob.Position=UDim2.fromScale(a,0.5) end
  self:connect(track.InputBegan,function(input)
   if input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
   self.app:beginGesture()
   local last=-math.huge
   local applied=self.app.current[group][f.key]
   local function applyPending()
    if pending~=applied or (group=='shadows' and self.app.shadowCompareOriginal) then
     if set(pending,true) then applied=pending end
    end
   end
   self.slider=function(x)
    local a=math.clamp((x-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X),0,1)
    pending=math.clamp(math.floor((f.min+a*(f.max-f.min))/f.step+0.5)*f.step,f.min,f.max)
    paint(pending)
    local now=os.clock()
    if now-last>0.065 then applyPending(); last=now end
   end
   self.sliderFinish=function() applyPending(); paint(self.app.current[group][f.key]); self.app:endGesture() end
   self.slider(input.Position.X)
  end,true)
  self:connect(box.FocusLost,function() local v=tonumber(box.Text); if v and set(v,true) then paint(v) else paint(self.app.current[group][f.key]) end end,true)
 elseif f.kind=='color' then
  local swatch=make('Frame',{Position=UDim2.fromOffset(12,34),Size=UDim2.fromOffset(32,28),BackgroundColor3=Color3.fromRGB(value[1],value[2],value[3])},card); round(swatch,6)
  local box=self:input(card,string.format('#%02X%02X%02X',value[1],value[2],value[3]),'#RRGGBB'); box.Position=UDim2.fromOffset(53,34); box.Size=UDim2.fromOffset(105,28)
  local rgbBox=self:input(card,table.concat(value,', '),'R, G, B'); rgbBox.Position=UDim2.fromOffset(167,34); rgbBox.Size=UDim2.new(1,-180,0,28)
  local function color(v) if set(v) then swatch.BackgroundColor3=Color3.fromRGB(v[1],v[2],v[3]); box.Text=string.format('#%02X%02X%02X',v[1],v[2],v[3]); rgbBox.Text=table.concat(v,', ') end end
  self:connect(box.FocusLost,function() local s=box.Text:gsub('#',''); if #s==6 and s:match('^%x+$') then color({tonumber(s:sub(1,2),16),tonumber(s:sub(3,4),16),tonumber(s:sub(5,6),16)}) else self:status('Нужен HEX #RRGGBB') end end,true)
  self:connect(rgbBox.FocusLost,function() local r,g,b=rgbBox.Text:match('^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*$'); if r then color({tonumber(r),tonumber(g),tonumber(b)}) else self:status('RGB: 0–255, 0–255, 0–255') end end,true)
  local palette={{255,255,255},{231,240,250},{191,213,237},{138,174,215},{255,235,203},{255,206,151},{147,178,128},{181,163,196},{95,108,133},{0,0,0}}
  for i,v in ipairs(palette) do local b=self:button(card,'',function() color(v) end,true); b.BackgroundColor3=Color3.fromRGB(v[1],v[2],v[3]); b:SetAttribute('RestColor',b.BackgroundColor3); b.Position=UDim2.fromOffset(12+(i-1)*27,77); b.Size=UDim2.fromOffset(22,22) end
 else
  local box=self:input(card,value,'Значение'); box.Position=UDim2.fromOffset(12,31); box.Size=UDim2.new(1,-24,0,28)
  self:connect(box.FocusLost,function() if not set(box.Text) then box.Text=self.app.current[group][f.key] end end,true)
 end
end
function UI:category(id)
 local g=Schema.groups[id]
 self:text(g.title,21); if g.note~='' then self:text(g.note) end
 self:button(self.body,'Сбросить раздел',function() self.app:reset(id); self:show(self.tab) end,true)
 for _,f in ipairs(g.fields) do self:row(id,f) end
end
local function sorted(t) local keys={}; for k in pairs(t) do table.insert(keys,k) end; table.sort(keys); return keys end
function UI:custom()
 self:text('Пользовательские пресеты',22)
 self:text('JSON содержит только данные. Сохранение с тем же именем обновляет пресет. Для копии укажи новое имя; категория импортирует только выбранный раздел.')
 local name=self:input(self.body,self.app.name or 'My preset','Имя')
 local desc=self:input(self.body,self.app.description or '','Описание')
 local category='Все разделы'
 local choose; choose=self:button(self.body,'Импорт: '..category,function()
  local options={'Все разделы'}; for _,id in ipairs(Schema.order) do if not Schema.groups[id].internal then table.insert(options,id) end end
  self:dropdown(choose,options,category,function(option) category=option; choose.Text='Импорт: '..category end)
 end,true)
 local text=self:input(self.body,'','Вставь JSON сюда',210); text.MultiLine=true; text.TextYAlignment=Enum.TextYAlignment.Top; text.TextWrapped=false; text.Font=Enum.Font.Code; text.TextSize=12
 self:button(self.body,'Экспорт текущих настроек → поле JSON',function() text.Text=self.app.config:encode(self.app.current,name.Text,desc.Text); text:CaptureFocus(); self:status('JSON готов: Ctrl+A, Ctrl+C') end,true)
 self:button(self.body,'Применить JSON из поля',function()
  local doc,err=self.app.config:decode(text.Text)
  if not doc then self:status(err); return end
  self.app:applyDocument(doc,category~='Все разделы' and category or nil); self:status('JSON применён')
 end,true)
 self:button(self.body,'Сохранить / обновить / создать копию',function()
  local ok,err=self.app.config:savePreset(name.Text,desc.Text,self.app.current)
  if ok then self.app:persist(); self:show('custom'); self:status('Пресет сохранён') else self:status(err) end
 end,true)
 self:button(self.body,'Создать с нуля',function() self.app:replace(Schema.defaults(),'New preset'); self:show('custom') end,true)
 if self.renameSource then self:text('Переименование: '..self.renameSource..' → имя из поля сверху')
  self:button(self.body,'Подтвердить переименование выбранного',function()
   local source=self.renameSource; local doc=self.app.config.presets[source]
   if doc then local ok,err=self.app.config:savePreset(name.Text,desc.Text,doc.config); if ok then if name.Text~=source then self.app.config.presets[source]=nil end; self.renameSource=nil; self.app:persist(); self:show('custom') else self:status(err) end end
  end,true)
 end
 for _,key in ipairs(sorted(self.app.config.presets)) do
  local doc=self.app.config.presets[key]; self:text(key..' · '..doc.description,15)
  self:button(self.body,'Применить '..key,function() self.app:applyDocument(doc,category~='Все разделы' and category or nil); self:show('custom') end,true)
  self:button(self.body,'Переименовать '..key,function() self.renameSource=key; self:show('custom') end,true)
  self:button(self.body,'Удалить '..key,function() self.app.config.presets[key]=nil; self.app:persist(); self:show('custom') end,true)
 end
end
local function paletteTile(card,name,width,height)
 local p=Horizon.palette(name)
 local tile=make('Frame',{Position=UDim2.fromOffset(8,8),Size=UDim2.fromOffset(width,height),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0},card)
 round(tile,5)
 local function rgb(i) return Color3.fromRGB(table.unpack(p[i])) end
 make('UIGradient',{Color=ColorSequence.new(rgb(1),rgb(4)),Rotation=82},tile)
 make('Frame',{Size=UDim2.new(1,0,0,3),Position=UDim2.new(0,0,1,-6),BackgroundColor3=rgb(5),BorderSizePixel=0,BackgroundTransparency=0.28},tile)
end
function UI:cityGallery()
 if not Presets.featured then return end
 for _,item in ipairs(Presets.featured) do
  local card=make('Frame',{Size=UDim2.new(1,0,0,82),BackgroundColor3=colors.panel},self.body); round(card,7)
  paletteTile(card,item.config.sky.Horizon,68,66)
  local b=self:button(card,item.name,function()
   self.app:art(item.name)
   self:status(item.name..(self.app.current.sky.KeepOnPreset and ' · сохранено ручное небо' or ''))
  end,true)
  b.Position=UDim2.fromOffset(86,7); b.Size=UDim2.new(1,-96,0,29)
  local text=label(card,item.description,12)
  text.Position=UDim2.fromOffset(88,37); text.Size=UDim2.new(1,-98,0,41); text.TextColor3=colors.muted
 end
end
function UI:skyLibrary()
 self:text('Skybox Studio',22)
 self:text('Выбор карточки закрепляет небо. Чтобы снова брать небо из графического пресета, отключи сохранение выбранного неба.')
 self.skyStatus=self:text('')
 self:button(self.body,'Брать небо из следующих пресетов',function()
  self.app:edit('sky','KeepOnPreset',false); self:show('sky')
 end,true)
 local all={}
 for _,x in ipairs(Presets.skies) do if x.sky.Horizon~='Off' then table.insert(all,x) end end
 for _,x in ipairs(Presets.skies) do if x.sky.Horizon=='Off' then table.insert(all,x) end end
 for _,name in ipairs(sorted(self.app.config.skies)) do table.insert(all,{name=name,sky=self.app.config.skies[name],custom=true,description='Пользовательское небо'}) end
 for _,x in ipairs(all) do
  local card=make('Frame',{Size=UDim2.new(1,0,0,86),BackgroundColor3=colors.panel},self.body); round(card)
  if x.sky.Horizon~='Off' then paletteTile(card,x.sky.Horizon,70,70)
  else make('ImageLabel',{Position=UDim2.fromOffset(8,8),Size=UDim2.fromOffset(70,70),BackgroundColor3=colors.field,Image=Schema.asset(x.sky.SkyboxFt)~='' and Schema.asset(x.sky.SkyboxFt) or 'rbxasset://textures/sky/sky512_ft.tex'},card) end
  local b=self:button(card,x.name,function() self.app:selectSky(x.sky); self:show('sky'); self:status(x.name..' · небо закреплено') end,true); b.Position=UDim2.fromOffset(90,8); b.Size=UDim2.new(1,-102,0,30)
  local l=label(card,x.description,11); l.TextColor3=colors.muted; l.Position=UDim2.fromOffset(90,42); l.Size=UDim2.new(1,-102,0,36)
 end
 local library=self:input(self.body,'','Вставь заполненный assets/skies/manifest.json',120); library.MultiLine=true; library.TextYAlignment=Enum.TextYAlignment.Top; library.Font=Enum.Font.Code; library.TextSize=11
 self:button(self.body,'Импортировать библиотеку Asset ID из manifest.json',function()
  local ok,message=self.app.config:importSkies(library.Text)
  if ok then self.app:persist(); self:show('sky') end
  self:status(message)
 end,true)
 local name=self:input(self.body,'My sky','Название неба')
 self:button(self.body,'Сохранить текущую конфигурацию неба',function()
  local count=0; for _ in pairs(self.app.config.skies) do count=count+1 end
  if #name.Text<1 or #name.Text>100 or (not self.app.config.skies[name.Text] and count>=32) then self:status('Имя: 1–100 символов, максимум 32 неба'); return end
  self.app.config.skies[name.Text]=Schema.clone(self.app.current.sky); self.app:persist(); self:show('sky')
 end,true)
 self:button(self.body,'Удалить пользовательское небо по имени',function() self.app.config.skies[name.Text]=nil; self.app:persist(); self:show('sky') end,true)
 self:text('Пустые грани используют классическое небо Roblox. Сгенерированные JPG требуют публикации в Roblox; пока Asset ID не импортированы, они в игру не загружаются.')
 self:category('sky')
end
function UI:show(tab)
 if self.app.dead then return end
 local pageKey=tab=='search' and ('search/'..self.search) or tab
 local position=self.body.CanvasPosition or Vector2.new(0,0)
 local keep=self.pageKey==pageKey and position.Y>0
 -- Keep the scroll range valid while replacing the rows of the same page.
 self.body.CanvasSize=keep and UDim2.fromOffset(0,position.Y+self.body.AbsoluteSize.Y) or UDim2.new()
 self:clearPage()
 self.body.CanvasPosition=keep and position or Vector2.new(0,0)
 self.releaseCanvas=keep
 self.pageKey=pageKey
 if tab~='search' then self.tab=tab end
 for key,button in pairs(self.tabs) do button.TextColor3=key==self.tab and colors.accent or colors.muted end
 if tab=='search' then
  self:text('Результаты поиска',22)
  local query=string.lower(self.search)
  for _,id in ipairs(Schema.order) do for _,f in ipairs(Schema.groups[id].fields) do
   if not Schema.groups[id].internal and string.find(string.lower(f.label..' '..f.key..' '..id),query,1,true) then self:row(id,f) end
  end end
 elseif tab=='home' then
  if Presets.featured then
   self:text('JJS   /   Classic     1.2.2',22)
   self:text('Выбери свет для города. '..self.app.current.settings.Hotkey..' скрывает окно. Для сравнения с игрой нажми Original.')
   if self.app.legacySession then
    self:button(self.body,'Вернуть настройки из Classic 1.1.10',function()
     self.app:replace(self.app.legacySession,'Classic 1.1.10'); self:show('home')
    end,true)
   end
   self:cityGallery()
  else
  self:text(#Presets.art..' художественных пресетов и отдельное небо. Начни с Morning Serenity, затем настрой картинку под свою карту.')
  end
  self:button(self.body,'HDR Contrast · чёткий',function() self.app:art('HDR Contrast'); self:show('home') end,true)
  self:button(self.body,'Применить Morning Serenity',function() self.app:art('Morning Serenity'); self:show('home') end,true)
  self:button(self.body,'Blue Hour · Мокрый город',function() self.app:applyWetCity(); self:show('cinematic') end,true)
  self:button(self.body,'Открыть графические пресеты',function() self:show('presets') end,true)
  self:button(self.body,'Скрыть окно · эффекты остаются',function() self.hidden=true; self.window.Visible=false end,true)
  self:button(self.body,'Original / Enhanced',function() self.app:toggle() end,true)
  self:button(self.body,'Отменить последнее изменение',function() self.app:undo(); self:show('home') end,true)
  self:button(self.body,'Сбросить все настройки',function() self.app:replace(Schema.defaults(),'Custom'); self:show('home') end,true)
  self:button(self.body,'Завершить и восстановить графику',function() self.app:quit() end,true)
  self:text('Статус совместимости',18)
  self:text('Обычный PlayerGui и клиентские свойства Roblox. Работа Potassium не проверена здесь. Закрытие редактора не устраняет риск от инжектора. Зерно, туман, погода и влажные поверхности — визуальные имитации.')
 elseif tab=='presets' then
  self:text('Графические пресеты',22)
  self:button(self.body,'Original / Vanilla',function() self.app:disable(); self:status('Исходная графика восстановлена') end,true)
  self:cityGallery()
  for i,p in ipairs(Presets.art) do
   if not Presets.featured or i<=#Presets.art-#Presets.featured then
   self:text(p.name,17); self:text(p.description)
   self:button(self.body,'Применить '..p.name,function() self.app:art(p.name); self:status(p.name..' применён') end,true)
   end
  end
 elseif tab=='lights' then for _,id in ipairs({'lightGlobal','PointLight','SpotLight','SurfaceLight','emissive'}) do self:category(id) end
 elseif tab=='custom' then self:custom()
 elseif tab=='sky' then self:skyLibrary()
 elseif Schema.groups[tab] then
  if tab=='shadows' then
   self:button(self.body,'Включить тени ламп · Realistic',function()
    local message=self.app:requestLampShadows()
    self:show('shadows'); self:status(message)
   end,true)
   self:button(self.body,'Вернуть стиль освещения игры',function()
    self.app:edit('shadows','RequestRealistic',false,true); self:show('shadows')
   end,true)
   self:button(self.body,self.app.current.shadows.Projected and 'Отключить проекции Soft' or 'Включить проекции Soft',function()
    self.app:edit('shadows','Projected',not self.app.current.shadows.Projected,true)
    self:show('shadows')
   end,true)
   self:button(self.body,'Сравнить FPS теней · 12 секунд',function()
    local _,message=self.app:measureLamps()
    self:status(message); self:updateShadowReadout()
   end,true)
   self.lampLabel=self:text('')
   self.styleLabel=self:text('')
   self.shadowLabel=self:text('')
   self:updateShadowReadout()
   self:button(self.body,'Применить весь пресет · HDR Contrast',function()
    self.app:art('HDR Contrast'); self:show('shadows')
    self:status('HDR Contrast · полный пресет применён')
   end,true)
   self:button(self.body,'Сравнить коррекцию теней · A/B',function()
    local _,message=self.app:compareShadows()
    self:updateShadowReadout(); self:status(message)
   end,true)
   self:button(self.body,'Настроить только тени · HDR Contrast',function()
    local values=Schema.clone(self.app.current.shadows)
    local hdr=Presets.find('HDR Contrast').config.shadows
    for _,key in ipairs({'Enabled','GlobalShadows','GradeShadows','ShadowSoftness','Depth','Darkness','Contrast','Tint','TintStrength','Saturation','OutdoorLift','SoftContrast'}) do
     values[key]=Schema.clone(hdr[key])
    end
    self.app:merge('shadows',values,true); self:show('shadows')
    self:status('HDR Contrast · коррекция теней применена')
   end,true)
   self:button(self.body,'Проверить тень лампы · A/B',function()
    if self.closeProbe then self.closeProbe() end
    self.closeProbe=ShadowProbe.open(self.gui,self.app.scene.folder,function()
     self.closeProbe=nil
     self.window.Visible=not self.hidden
    end)
    self.window.Visible=false
   end,true)
  end
  if tab=='grading' then
   for _,grade in ipairs(Presets.grades) do
    self:button(self.body,grade.name..' · '..grade.description,function()
     self.app:merge('grading',grade.config); self:show('grading'); self:status(grade.name..' · применён')
    end,true)
   end
  end
  if tab=='cinematic' then
   self:button(self.body,'Применить Blue Hour · Мокрый город',function() self.app:applyWetCity(); self:show('cinematic') end,true)
   self:button(self.body,'Настроить низкий туман',function() self:show('fog') end,true)
  end
  if tab=='fog' then
   self:button(self.body,'Расширить приземный туман',function()
    local fog=Schema.clone(self.app.current.fog)
    fog.Enabled=true; fog.LayerGround=true; fog.Radius=620; fog.Cells=80
    fog.CloudSize=math.max(36,fog.CloudSize); fog.FarGrowth=0.9
    self.app:merge('fog',fog,true); self:show('fog')
   end,true)
  end
  self:category(tab)
  if tab=='weather' then self:category('weather2'); self:category('weather3') end
  if tab=='environment' then
   self:text('Сцены',18)
   for _,name in ipairs({'Golden Hour','Winter Morning','Desert Noon','Urban Neon','Lavender Dusk','Midnight Silver'}) do
    self:button(self.body,name,function()
     self.app:applyScene(name); self:show('environment'); self:status(name..' · окружение применено')
    end,true)
   end
  end
  if tab=='post' then
   self:button(self.body,'Миниатюра · небольшой диапазон резкости',function()
    local post=Schema.clone(self.app.current.post)
    post.DOF=true; post.AutoFocus=false; post.FocusDistance=85; post.InFocusRadius=10
    post.NearIntensity=0.42; post.FarIntensity=0.66
    self.app:merge('post',post); self:show('post')
   end,true)
   self:category('camera'); self.rayLabel=self:text(''); self:updateRayReadout(); self:category('rays')
  end
  if tab=='shadows' then
   self:button(self.body,'Включить свет и тени от Neon, частиц и лучей',function()
    self.app:enableEmissiveShadows(); self:show('shadows')
   end,true)
   self:button(self.body,'Включить запрос теней ламп, персонажей и окружения',function()
    local values=Schema.clone(self.app.current.shadows); values.Enabled=true; values.GlobalShadows=true; values.Artificial=true; values.Characters=true; values.Environment=true
    self.app:merge('shadows',values); self:show('shadows'); self:status('Запрошены Shadows / CastShadow. Статус рендера: Производительность → Диагностика.')
   end,true)
  end
  if tab=='settings' then
   self:category('timeline'); self:category('dynamics')
   self:button(self.body,'Сохранить сессию сейчас',function() self.app:persist(true) end,true)
   self:button(self.body,'Отменить последнее изменение',function() self.app:undo(); self:show('settings') end,true)
  elseif tab=='performance' then
   self:text('FPS и время кадра показаны в строке состояния. Число частиц — верхняя оценка Rate × Lifetime; внутренний счётчик GPU недоступен.')
   self:text('Крупные слои прозрачного тумана и тени от множества ламп дороги для GPU. Качество не снижается автоматически.')
   self:button(self.body,'Измерить FPS и p95 · 10 секунд',function()
    local _,message=self.app:measureFrames(); self:status(message)
   end,true)
   if self.app.lastFrameMeasurement then self:text(self.app.lastFrameMeasurement) end
   self:text('Диагностика',20)
   self:button(self.body,'Обновить диагностику',function() self:show('performance') end,true)
   for _,line in ipairs(self.app:diagnostics()) do self:text(line) end
  end
 end
end
function UI:createDecor()
 self.vignette=make('Frame',{Name='Vignette',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false},self.decor)
 self.flare=make('Frame',{Name='SunFlare',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false},self.decor)
 self.flareSpots={}
 self.grain={}; self.drops={}; self.screenParticles={}
end
function UI:createGrain()
 for i=1,80 do
  self.grain[i]=make('Frame',{Size=UDim2.fromOffset(2,2),BorderSizePixel=0,BackgroundColor3=i%2==0 and Color3.new(1,1,1) or Color3.new(0,0,0),Visible=false},self.decor)
 end
end
function UI:createDrops()
 for i=1,12 do
  local f=make('Frame',{Size=UDim2.fromOffset(3,12+i%4*5),BackgroundColor3=colors.accent,BackgroundTransparency=0.82,BorderSizePixel=0,Visible=false},self.decor)
  round(f,5); self.drops[i]=f
 end
end
function UI:updateVignette(post,active)
 local layer=self.vignette
 local visible=active and post.Vignette and post.VignetteIntensity>0
 if layer.Visible~=visible then layer.Visible=visible end
 if not layer.Visible then return end
 if not self.vignetteRows then
  self.vignetteRows={}
  for i=1,48 do
   local strip=make('Frame',{Position=UDim2.fromScale(0,(i-1)/48),Size=UDim2.fromScale(1,1/48),BackgroundColor3=Color3.new(0,0,0),BorderSizePixel=0},layer)
   self.vignetteRows[i]=make('UIGradient',{},strip)
  end
 end
 local intensity=math.floor(post.VignetteIntensity*100+0.5)/100
 local radius=math.floor(post.VignetteRadius*100+0.5)/100
 if self.vignetteAmount==intensity and self.vignetteRadius==radius then return end
 self.vignetteAmount=intensity; self.vignetteRadius=radius
 for i,gradient in ipairs(self.vignetteRows) do
  local y=((i-0.5)/48-0.5)*2
  local keys={}
  for j=0,16 do
   local x=(j/16-0.5)*2
   local distance=math.sqrt(x*x+y*y)
   local strength=math.clamp((distance-radius)/(1.42-radius),0,1)
   strength=strength*strength*(3-2*strength)
   keys[#keys+1]=NumberSequenceKeypoint.new(j/16,1-intensity*strength)
  end
  gradient.Transparency=NumberSequence.new(keys)
 end
end
local flareSpots={
 {0,0.24,0.07,{255,177,104}}, {0,0.17,0.09,{255,185,114}}, {0,0.105,0.14,{255,211,155}},
 {0,0.055,0.21,{255,230,193}}, {0,0.021,0.36,{255,244,221}},
 {0.54,0.036,0.13,{191,209,248}}, {1.04,0.016,0.27,{255,222,174}}, {1.42,0.067,0.10,{181,216,224}},
}
function UI:updateFlare(dt,post,active)
 local layer=self.flare
 local camera=self.app.services.Workspace.CurrentCamera
 if not active or not post.LensFlare or not camera or post.LensFlareIntensity==0 then
  layer.Visible=false; self.flareAlpha=0; self.flareCheck=0; self.flareCamera=nil; return
 end
 local lighting=self.app.services.Lighting
 local sun=lighting:GetSunDirection()
 local sky=lighting:FindFirstChildOfClass('Sky')
 if sun.Y<=0 or (sky and (not sky.CelestialBodiesShown or sky.SunAngularSize<=0)) then
  layer.Visible=false; self.flareAlpha=0; return
 end
 local viewport=camera.ViewportSize
 if viewport.X<=0 or viewport.Y<=0 then layer.Visible=false; return end
 local origin=camera.CFrame.Position
 local point,onScreen=camera:WorldToViewportPoint(origin+sun*1000)
 if not onScreen or point.Z<=0 then layer.Visible=false; self.flareAlpha=0; return end
 local x,y=point.X/viewport.X,point.Y/viewport.Y
 self.flareCheck=(self.flareCamera==camera and self.flareCheck or 0)-dt
 self.flareCamera=camera
 if self.flareCheck<=0 then
  self.flareCheck=0.08
  self.flareVisible=self.app.services.Workspace:Raycast(origin,sun*1500,self.app.spatial:rayParams())==nil
 end
 local edge=math.clamp(math.min(x,y,1-x,1-y)*8,0,1)
 local target=self.flareVisible and post.LensFlareIntensity*edge*math.clamp(sun.Y*5,0,1) or 0
 self.flareAlpha=(self.flareAlpha or 0)+(target-(self.flareAlpha or 0))*(1-math.exp(-dt*18))
 layer.Visible=self.flareAlpha>0.015
 if not layer.Visible then return end
 local axis=math.min(viewport.X,viewport.Y)
 local resize=self.flareAxis~=axis; self.flareAxis=axis
 local move=self.flareX~=x or self.flareY~=y; self.flareX=x; self.flareY=y
 local fade=self.flareOpacity~=self.flareAlpha; self.flareOpacity=self.flareAlpha
 if not resize and not move and not fade then return end
 for i,spot in ipairs(flareSpots) do
  local f=self.flareSpots[i]
  if not f then
   f=make('Frame',{AnchorPoint=Vector2.new(0.5,0.5),BorderSizePixel=0,BackgroundColor3=Color3.fromRGB(table.unpack(spot[4]))},layer)
   make('UICorner',{CornerRadius=UDim.new(0.5,0)},f); self.flareSpots[i]=f
  end
  local size=axis*spot[2]
  if resize then f.Size=UDim2.fromOffset(size,size) end
  if move then f.Position=UDim2.fromScale(x+(0.5-x)*spot[1],y+(0.5-y)*spot[1]) end
  if fade then f.BackgroundTransparency=1-self.flareAlpha*spot[3] end
 end
end
local screenPalettes={
 Petals={{255,173,199},{246,192,218},{232,125,169}},
 Leaves={{231,162,86},{186,112,61},{201,134,75}},
 Snow={{225,241,255},{245,251,255},{194,223,242}},
}
function UI:updateScreenParticles(post,active)
 local palette=active and screenPalettes[post.ScreenParticles]
 local count=palette and math.floor(post.ScreenParticleIntensity*28+0.5) or 0
 if count==0 and not self.screenCount then return end
 local pool=self.screenParticles
 local changed=self.screenStyle~=post.ScreenParticles
 for i=1,count do
  local f=pool[i]
  if not f then
   f=make('Frame',{AnchorPoint=Vector2.new(0.5,0.5),BorderSizePixel=0,BackgroundTransparency=0.26,Active=false},self.decor)
   make('UICorner',{CornerRadius=UDim.new(0.45,0)},f)
   pool[i]=f
  end
  if changed or not f.Visible then
   local c=palette[(i-1)%#palette+1]
   f.BackgroundColor3=Color3.fromRGB(c[1],c[2],c[3])
   local size=3+i%5
   f.Size=UDim2.fromOffset(post.ScreenParticles=='Snow' and size or size*1.7,size)
   f.Visible=true
  end
  local t=self.decorClock
  local speed=(post.ScreenParticles=='Snow' and 0.075 or 0.12)*(0.8+(i%7)*0.1)
  local x=(i*0.61803)%1+math.sin(i*2.3+t*0.78)*0.045
  local y=(i*0.397+t*speed)%1.1-0.05
  f.Position=UDim2.fromScale(x,y)
  f.Rotation=post.ScreenParticles~='Snow' and (t*24+i*39)%360 or 0
 end
 for i=count+1,self.screenCount or 0 do pool[i].Visible=false end
 self.screenCount=count>0 and count or nil
 self.screenStyle=post.ScreenParticles
end
function UI:updateShadowReadout()
 local label=self.shadowLabel
 if not label or not label.Parent then return end
 local app=self.app
 local lighting=app.services.Lighting
 local ambient,outdoor=lighting.Ambient,lighting.OutdoorAmbient
 if self.styleLabel and self.styleLabel.Parent then
  local style=app.scene:styleName()
  local text='LightingStyle · '..style
  if app.scene.styleRequested and style~='Realistic' then text=text..' · Realistic не применён' end
  if style=='Soft' then
   text=text..(app.current.shadows.Projected and ' · проекций '..app.projection.visible or ' · доступны проекции')
  end
  if self.styleLabel.Text~=text then self.styleLabel.Text=text end
 end
 if self.lampLabel and self.lampLabel.Parent then
  local v=app.scene.visibility
  local info=''
  if app.enabled and app.scene.nativeCull then
   info=string.format('Вне кадра · приостановлены тени %d из %d ламп',v.culled,v.count)
  elseif not app.current.shadows.CullLampShadows then info='Оптимизация теней выключена' end
  self.lampLabel.Visible=info~='' or app.lampResult~=nil
  if app.lampResult then info=info..'\n'..app.lampResult end
  if self.lampLabel.Text~=info then self.lampLabel.Text=info end
 end
 local effect=app.scene.nodes.shadowContrast
 local function rgb(c)
  return string.format('%d/%d/%d',math.floor(c.R*255+0.5),math.floor(c.G*255+0.5),math.floor(c.B*255+0.5))
 end
 local mode
 if not app.enabled then mode='Original'
 elseif app.shadowCompareOriginal then mode='A · коррекция выключена для сравнения'
 elseif app.current.shadows.GradeShadows then
  mode=effect and effect.Enabled and 'B · заполнение + экранный контраст Soft' or 'B · заполнение Roblox'
 else mode='Коррекция теней выключена' end
 local text=string.format('%s\nСвет в тени RGB %s · снаружи %s · диффузный %.2f',mode,rgb(ambient),rgb(outdoor),lighting.EnvironmentDiffuseScale)
 if label.Text~=text then label.Text=text end
end
function UI:updateRayReadout()
 local label=self.rayLabel
 if not label or not label.Parent then return end
 local app=self.app; local rays=app.rays
 local sunRays=app.scene.nodes.rays
 local native='выкл'
 if app.enabled and sunRays and sunRays.Enabled then
  native=string.format('вкл · сила %.2f · размах %.2f',sunRays.Intensity or 0,sunRays.Spread or 0)
 end
 local text
 if app.enabled then
  text=string.format('Экранные лучи Roblox · %s\nСолнце 3D · %s   Луна 3D · %s',native,rays:summary('Sun'),rays:summary('Moon'))
 else text='Original · эффекты выключены' end
 if label.Text~=text then label.Text=text end
end
function UI:step(dt)
 if self.releaseCanvas then self.releaseCanvas=false; self.body.CanvasSize=UDim2.new() end
 if self.window.Visible and self.shadowLabel and self.shadowLabel.Parent then
  self.shadowReadoutClock=(self.shadowReadoutClock or 0)+dt
  if self.shadowReadoutClock>=0.16 then self.shadowReadoutClock=0; self:updateShadowReadout() end
 end
 if self.window.Visible and self.rayLabel and self.rayLabel.Parent then
  self.rayReadoutClock=(self.rayReadoutClock or 0)+dt
  if self.rayReadoutClock>=0.20 then self.rayReadoutClock=0; self:updateRayReadout() end
 end
 if self.window.Visible and self.skyStatus and self.skyStatus.Parent then
  local job=self.app.scene.skySelection
  local status=''
  if job and job.state=='loading' then status='Проверяется загрузка всех граней…'
  elseif job and job.state=='fallback' then status='Выбранная карта недоступна. Используется классическое небо Roblox.' end
  local h=self.app.scene.horizon
  if h and h.state=='building' then status=h.name..' · построение неба '..math.floor(((h.face-1)+h.row/h.size)*100/6)..'%'
  elseif h and h.state=='ready' then status=h.name..' · 6 граней по '..h.size..' × '..h.size
  elseif h then status='Клиент не поддержал EditableImage для неба. Включены текстуры Roblox.' end
  self.skyStatus.Visible=status~=''
  if self.skyStatus.Text~=status then self.skyStatus.Text=status end
 end
 self.decorClock=(self.decorClock or 0)+dt
 local c=self.app.current; local active=self.app.enabled
 local dynamic=self.app.timeline.frame
 local post=dynamic and dynamic.post or c.post
 local postActive=active and self.app.scene.postManaged
 if self.lastPost~=post or self.lastActive~=postActive then
  self:updateVignette(post,postActive)
  self.lastPost=post; self.lastActive=postActive
 end
 if postActive and post.LensFlare or self.flareCamera or self.flare.Visible then self:updateFlare(dt,post,postActive) end
 if self.screenCount or (postActive and post.ScreenParticles~='Off') then self:updateScreenParticles(post,postActive) end
 self.grainClock=(self.grainClock or 0)+dt
 if self.grainClock>=0.12 then
  self.grainClock=0
  local show=postActive and post.Grain
  if show then
   if #self.grain==0 then self:createGrain() end
   for _,f in ipairs(self.grain) do
    if not f.Visible then f.Visible=true end
    f.Position=UDim2.fromScale(math.random(),math.random())
    local transparency=1-post.GrainIntensity
    if f.BackgroundTransparency~=transparency then f.BackgroundTransparency=transparency end
   end
  elseif self.grainShown then
   for _,f in ipairs(self.grain) do f.Visible=false end
  end
  self.grainShown=show
 end
 local showDrops=active and self.app.spatial.screenRain and self.app.spatial.outdoors==true
 if showDrops then
  if #self.drops==0 then self:createDrops() end
  for i,f in ipairs(self.drops) do
   if not f.Visible then f.Visible=true end
   f.Position=UDim2.fromScale((i*0.61803)%1,(self.decorClock*0.17+i*0.312)%1)
  end
 elseif self.dropsShown then
  for _,f in ipairs(self.drops) do f.Visible=false end
 end
 self.dropsShown=showDrops
end
function UI:destroy()
 if self.closeProbe then self.closeProbe() end
 self:clearPage(); for _,c in ipairs(self.connections) do c:Disconnect() end; self.connections={}; self.gui:Destroy()
end
return UI
