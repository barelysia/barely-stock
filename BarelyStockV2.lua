pcall(function()game:GetService("StarterGui"):SetCore("SendNotification",{Title="Barely Stock",Text="Loading GUI...",Duration=5})end)
local S,F,UI={},{},{}
S.version="ASTRA 1.13 V2 raidfix"
local CONFIG_URL="__STOCK_URL__"
local CONFIG_TOKEN="__STOCK_TOKEN__"
local INTERVAL_SECONDS=30
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")
local UserInputService=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local Stats=game:GetService("Stats")
local StarterGui=game:GetService("StarterGui")
local LocalPlayer=Players.LocalPlayer
local genv=(getgenv and getgenv())or _G
if genv.__BarelyStockCleanup then
pcall(genv.__BarelyStockCleanup)
end
local connections={}
function S.connect(a,c)
local b=a:Connect(c)
table.insert(connections,b)
return b
end
function S.notify(a,b)
pcall(function()
StarterGui:SetCore("SendNotification",{
Title=a,
Text=b,
Duration=5,
})
end)
end
local C={
window=Color3.fromRGB(10,10,10),
sidebar=Color3.fromRGB(13,13,13),
card=Color3.fromRGB(17,17,17),
cardAlt=Color3.fromRGB(30,30,32),
border=Color3.fromRGB(38,38,38),
text=Color3.fromRGB(242,242,242),
muted=Color3.fromRGB(138,138,138),
accent=Color3.fromRGB(242,242,242),
green=Color3.fromRGB(111,214,138),
red=Color3.fromRGB(255,110,110),
toggleOff=Color3.fromRGB(27,27,27),
knobOff=Color3.fromRGB(207,207,207),
}
local function new(a,d,b)
local c=Instance.new(a)
for f,e in pairs(d or{})do
c[f]=e
end
if b then
c.Parent=b
end
return c
end
function S.corner(a,b)
return new("UICorner",{CornerRadius=UDim.new(0,b or 10)},a)
end
function S.stroke(b,c,a)
return new("UIStroke",{
Color=c or C.border,
Thickness=a or 1,
ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
},b)
end
function S.label(b,e,f,h,a,c,g,d)
return new("TextLabel",{
Active=false,
BackgroundTransparency=1,
Size=f,
Position=h,
Text=e,
TextSize=a or 14,
TextColor3=c or C.text,
Font=g and Enum.Font.GothamBold or Enum.Font.GothamMedium,
TextXAlignment=d or Enum.TextXAlignment.Left,
TextYAlignment=Enum.TextYAlignment.Center,
TextTruncate=Enum.TextTruncate.AtEnd,
},b)
end
function S.card(b,c,d)
local a=new("Frame",{
BackgroundColor3=C.card,
BorderSizePixel=0,
Size=c,
Position=d,
},b)
S.corner(a,12)
S.stroke(a)
return a
end
function S.button(a,c,d,e)
local b=new("TextButton",{
BackgroundColor3=Color3.fromRGB(22,22,22),
BorderSizePixel=0,
Size=d,
Position=e,
Text=c,
TextSize=13,
TextColor3=Color3.fromRGB(232,232,232),
Font=Enum.Font.GothamMedium,
AutoButtonColor=true,
},a)
S.corner(b,8)
S.stroke(b)
return b
end
function S.cardHeader(a,b)
local c=new("Frame",{
BackgroundColor3=Color3.fromRGB(23,23,23),
BorderSizePixel=0,
Size=UDim2.new(1,0,0,48),
Position=UDim2.new(0,0,0,0),
},a)
S.corner(c,12)
new("Frame",{
BackgroundColor3=Color3.fromRGB(23,23,23),
BorderSizePixel=0,
Size=UDim2.new(1,0,0,14),
Position=UDim2.new(0,0,0,34),
},a)
S.label(a,b,UDim2.new(1,-36,0,48),
UDim2.new(0,18,0,0),14,C.text,true)
new("Frame",{
BackgroundColor3=Color3.fromRGB(42,42,42),
BorderSizePixel=0,
Size=UDim2.new(1,0,0,1),
Position=UDim2.new(0,0,0,48),
},a)
end
function S.statusBlock(b,y)
S.label(b,"Status",UDim2.new(1,-36,0,18),
UDim2.new(0,18,0,y),13,C.text,true)
local a=S.label(b,"Off",UDim2.new(1,-36,0,34),
UDim2.new(0,18,0,y+18),12,C.muted,false)
a.TextWrapped=true
a.TextYAlignment=Enum.TextYAlignment.Top
a.TextTruncate=Enum.TextTruncate.AtEnd
return a
end
UI.dropdownOverlay=nil
UI.dropdownPanel=nil
UI.dropdownList=nil
UI.stageName="boot"
function UI.stage(a)
UI.stageName=a
print("[Barely Hub] stage "..a)
end
function UI.fail(a)
print("[Barely Hub] ERROR "..tostring(a))
if UI.errorLabel then
UI.errorLabel.Text="[Barely Hub] Error: "..tostring(a)
UI.errorLabel.Visible=true
end
end
function UI.runStage(a,b)
UI.stage(a)
local c,d=pcall(b)
if not c then
UI.fail(a..": "..tostring(d))
end
return c
end
function UI.closeDropdown()
if UI.dropdownOverlay then
UI.dropdownOverlay.Visible=false
end
if UI.dropdownPanel then
UI.dropdownPanel.Visible=false
end
end
function UI.openDropdown(j,h,g,k)
if not UI.dropdownOverlay or not UI.dropdownPanel or not UI.dropdownList then
return
end
for _,a in ipairs(UI.dropdownList:GetChildren())do
if a:IsA("TextButton")then
a:Destroy()
end
end
local f=44
local a=math.min(#h*f,264)
local e=j.AbsolutePosition
local c=j.AbsoluteSize
local i=UI.dropdownOverlay.AbsoluteSize
local x=math.max(8,math.min(e.X,i.X-c.X-8))
local y=e.Y+c.Y+4
if y+a>i.Y-8 then
y=math.max(8,e.Y-a-4)
end
UI.dropdownPanel.Size=UDim2.new(0,c.X,0,a)
UI.dropdownPanel.Position=UDim2.new(0,x,0,y)
for l,b in ipairs(h)do
local d=b==g
local m=new("TextButton",{
BackgroundColor3=d and C.cardAlt or C.card,
BorderSizePixel=0,
Size=UDim2.new(1,0,0,f),
Text="   "..b..(d and"   (selected)"or""),
TextSize=13,
TextColor3=C.text,
Font=d and Enum.Font.GothamBold or Enum.Font.Gotham,
TextXAlignment=Enum.TextXAlignment.Left,
TextTruncate=Enum.TextTruncate.AtEnd,
AutoButtonColor=true,
ZIndex=92,
LayoutOrder=l,
},UI.dropdownList)
S.connect(m.MouseButton1Click,function()
UI.closeDropdown()
if k then
k(l,b)
end
end)
end
UI.dropdownList.CanvasPosition=Vector2.new(0,0)
UI.dropdownOverlay.Visible=true
UI.dropdownPanel.Visible=true
end
function UI.bindDropdown(f,b,c,e)
S.connect(f.MouseButton1Click,function()
local d=b()
if type(d)~="table"or#d==0 then
return
end
UI.openDropdown(f,d,c(),function(g,a)
f.Text="   "..a
if e then
e(g,a)
end
end)
end)
end
function S.field(a,b,d,y)
S.label(a,b,UDim2.new(1,-36,0,18),
UDim2.new(0,18,0,y),13,C.text,false)
local c=new("TextButton",{
BackgroundColor3=Color3.fromRGB(15,15,15),
BorderSizePixel=0,
Size=UDim2.new(1,-36,0,44),
Position=UDim2.new(0,18,0,y+22),
Text="   "..d,
TextSize=13,
TextColor3=C.text,
Font=Enum.Font.Gotham,
TextXAlignment=Enum.TextXAlignment.Left,
TextTruncate=Enum.TextTruncate.AtEnd,
AutoButtonColor=true,
},a)
S.corner(c,9)
S.stroke(c)
S.label(c,"\u{2304}",UDim2.new(0,24,1,0),UDim2.new(1,-30,0,0),
13,C.muted,true,Enum.TextXAlignment.Center)
return c
end
function S.note(a,d,y,b)
local c=S.label(a,d,UDim2.new(1,-36,0,b or 30),
UDim2.new(0,18,0,y),12,C.muted,false)
c.TextWrapped=true
c.TextYAlignment=Enum.TextYAlignment.Top
return c
end
function S.toggleRowLabel(a,b,y)
local c=S.label(a,b,UDim2.new(1,-118,0,36),
UDim2.new(0,18,0,y),14,C.text,false)
c.TextWrapped=true
c.TextTruncate=Enum.TextTruncate.AtEnd
end
function S.toggle(h,j,g,d)
local b=new("TextButton",{
BackgroundColor3=C.toggleOff,
BorderSizePixel=0,
Size=UDim2.new(0,68,0,30),
Position=j,
AnchorPoint=Vector2.new(1,0.5),
Text="",
AutoButtonColor=false,
ZIndex=5,
},h)
S.corner(b,15)
S.stroke(b,Color3.fromRGB(58,58,58))
local f=new("Frame",{
Active=false,
BackgroundColor3=C.knobOff,
BackgroundTransparency=0,
BorderSizePixel=0,
Size=UDim2.new(0,26,0,26),
Position=UDim2.new(0,2,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
ZIndex=7,
},b)
S.corner(f,13)
local a=S.label(b,"OFF",UDim2.new(0,32,1,0),
UDim2.new(1,-34,0,0),10,Color3.fromRGB(168,168,168),true,
Enum.TextXAlignment.Center)
a.ZIndex=8
a.TextTruncate=Enum.TextTruncate.None
local c=g and true or false
local function e()
if c then
b.BackgroundColor3=Color3.fromRGB(255,255,255)
f.BackgroundColor3=Color3.fromRGB(0,0,0)
f.BackgroundTransparency=0
f.Position=UDim2.new(1,-28,0.5,0)
a.Text="ON"
a.TextColor3=Color3.fromRGB(0,0,0)
a.Position=UDim2.new(0,2,0,0)
else
b.BackgroundColor3=C.toggleOff
f.BackgroundColor3=C.knobOff
f.BackgroundTransparency=0
f.Position=UDim2.new(0,2,0.5,0)
a.Text="OFF"
a.TextColor3=Color3.fromRGB(168,168,168)
a.Position=UDim2.new(1,-34,0,0)
end
end
e()
S.connect(b.MouseButton1Click,function()
c=not c
e()
if d then
d(c)
end
end)
return{
get=function()
return c
end,
set=function(i)
c=i and true or false
e()
end,
apply=function(i)
c=i and true or false
e()
if d then
d(c)
end
end,
}
end
function S.timeText()
local b,a=pcall(os.date,"%H:%M:%S")
if b and type(a)=="string"then
return a
end
return"now"
end
function S.compact(n)
n=tonumber(n)or 0
local a=math.abs(n)
if a>=1000000 then
return string.format("%.2fM",n/1000000)
elseif a>=1000 then
return string.format("%.2fK",n/1000)
end
return tostring(math.floor(n))
end
S.CURRENCY_FIELDS={
{"gems","Gems"},
{"paidGems","Paid Gems"},
{"ore","Ore"},
{"crestTokens","Crest Tokens"},
{"mythicTokens","Mythic Tokens"},
{"petEggs","Pet Eggs"},
{"beastEggs","Beast Eggs"},
{"reviveTokens","Revive Tokens"},
{"elemKeys","Element Keys"},
}
S.PET_NAMES={pet_queen="Cursed Queen",pet_bj_ten="Ten-Tails"}
S.SECRET_PETS={pet_queen=true,pet_bj_ten=true}
function S.prettify(d)
local a=tostring(d)
a=a:gsub("^pet_","")
a=a:gsub("^bj_","")
a=a:gsub("[_%-]"," ")
a=a:gsub("(%a)([%w']*)",function(b,c)
return b:upper()..c:lower()
end)
return a
end
function S.sumNumeric(a,c)
if type(a)=="number"then
return a
end
if type(a)=="table"and c>0 then
local b=0
for _,d in pairs(a)do
b=b+S.sumNumeric(d,c-1)
end
return b
end
return 0
end
function S.serialize(a,c)
local b=type(a)
if b=="number"or b=="string"or b=="boolean"then
return a
end
if b=="table"and c>0 then
local d={}
for f,e in pairs(a)do
d[tostring(f)]=S.serialize(e,c-1)
end
return d
end
return tostring(a)
end
S.cachedPlayerData=nil
S.cachedPets=nil
S.cachedIcons=nil
function S.getModules()
if not S.cachedPlayerData then
local b,a=pcall(function()
return require(ReplicatedStorage.Client.PlayerData)
end)
if b then
S.cachedPlayerData=a
end
end
if not S.cachedPets then
local b,a=pcall(function()
return require(ReplicatedStorage.Shared.Pets)
end)
if b then
S.cachedPets=a
end
end
if not S.cachedIcons then
S.cachedIcons={}
pcall(function()
local b=ReplicatedStorage:FindFirstChild("Images")
if not b then
return
end
for _,a in ipairs(b:GetChildren())do
if a:IsA("StringValue")and type(a.Value)=="string"
and a.Value:match("^rbxassetid://%d+$")then
S.cachedIcons[a.Name]=a.Value
end
end
for _,a in ipairs(b:GetDescendants())do
if a:IsA("StringValue")and type(a.Value)=="string"
and a.Value:match("^rbxassetid://%d+$")
and S.cachedIcons[a.Name]==nil then
S.cachedIcons[a.Name]=a.Value
end
end
end)
end
return S.cachedPlayerData,S.cachedPets,S.cachedIcons
end
function S.iconFor(d,f)
if not f then
return nil,nil
end
local e={
f,"hero_"..f,"char_"..f,"icon_"..f,
f.."_icon","pet_"..f,"gear_"..f,
}
local b,a=nil,nil
for _,g in ipairs(e)do
local c=d[g]
if c and c~=b then
if not b then
b=c
elseif not a then
a=c
end
end
end
return b,a
end
function S.assetIcon(a)
if type(a)=="number"and a>0 then
return"rbxassetid://"..tostring(math.floor(a))
end
if type(a)=="string"then
if a:match("^rbxassetid://%d+$")then
return a
end
if a:match("^%d+$")then
return"rbxassetid://"..a
end
end
return nil
end
function S.entryIcon(a)
if type(a)~="table"then
return nil
end
for _,c in ipairs({"icon","image","imageId","assetId","portrait","thumb","thumbnail"})do
local b=S.assetIcon(a[c])
if b then
return b
end
end
return nil
end
function S.getData()
local a=S.getModules()
if not a then
return nil
end
local c,b=pcall(a.Get)
if c and type(b)=="table"then
return b
end
return nil
end
function S.readInventory()
local g={
account=LocalPlayer.Name,
userId=LocalPlayer.UserId,
currencies={},
items={},
ts=os.time()*1000,
}
local l,n,d=S.getModules()
if not l then
return g
end
local t=os.clock()+30
while os.clock()<t do
local a,b=pcall(l.IsLoaded)
if a and b then
break
end
task.wait(0.25)
end
local c=S.getData()
if not c then
return g
end
local e={{},{},{},{},{},{}}
local h={}
pcall(function()
for _,a in ipairs(S.CURRENCY_FIELDS)do
local b=c[a[1]]
if type(b)=="number"then
g.currencies[a[2]]=b
end
end
end)
pcall(function()
if not n or type(n.SecretStacks)~="table"then
return
end
for b,a in pairs(n.SecretStacks)do
h[b]=true
if type(a)=="table"then
local f=0
local k=nil
if a.field and type(c[a.field])=="number"then
f=c[a.field]
else
local j,i=pcall(n.SecretStack,c,b)
if j then
if type(i)=="number"then
f=i
elseif type(i)=="table"then
f=S.sumNumeric(i,2)
k=S.serialize(i,2)
end
end
end
if f>0 then
local j,i=S.iconFor(d,b)
table.insert(e[1],{
name=S.prettify(a.name or b),
count=f,
rarity="Secret",
category="Heroes",
icon=j,
iconAlt=S.entryIcon(a)or i,
raw=k,
})
end
end
end
end)
pcall(function()
if type(c.petBag)~="table"then
return
end
local b={}
for _,a in pairs(c.petBag)do
if type(a)=="table"and type(a.k)=="string"then
b[a.k]=(b[a.k]or 0)+1
end
end
for a,i in pairs(b)do
if i>0 then
local k={source="petBag",instances=i}
if n then
local j,f=pcall(n.CopiesOf,c,a)
if j and type(f)=="table"then
k.copiesOf=#f
end
end
local j,f=S.iconFor(d,a)
table.insert(e[2],{
name=S.PET_NAMES[a]or S.prettify(a),
count=i,
rarity=S.SECRET_PETS[a]and"Secret"or nil,
category="Pets",
icon=j,
iconAlt=f,
raw=k,
})
end
end
end)
pcall(function()
if type(c.owned)~="table"then
return
end
for a in pairs(c.owned)do
if not h[a]then
local i=0
if type(c.dupes)=="table"and type(c.dupes[a])=="number"then
i=c.dupes[a]
end
local f,b=S.iconFor(d,a)
table.insert(e[3],{
name=S.prettify(a),
count=1+i,
category="Heroes",
icon=f,
iconAlt=b,
raw={source="owned"},
})
end
end
end)
pcall(function()
if type(c.scrolls)~="table"then
return
end
local a={
{"s","XP Scroll S"},
{"m","XP Scroll M"},
{"l","XP Scroll L"},
}
for _,f in ipairs(a)do
local b=c.scrolls[f[1]]
if type(b)=="number"and b>0 then
table.insert(e[4],{
name=f[2],
count=b,
category="Scrolls",
})
end
end
end)
pcall(function()
if type(c.ingr)~="table"then
return
end
for a,b in pairs(c.ingr)do
if type(b)=="number"and b>0 then
table.insert(e[5],{
name=S.prettify(a),
count=b,
category="Ingredients",
icon=d["ing_"..a],
})
end
end
end)
local m=false
pcall(function()
local i={}
local p={}
local function b(f)
if type(f)~="string"then
return nil
end
local j=f:lower()
for _,a in ipairs({"Divine","Secret","Limited","Mythic","Legendary","Epic","Rare"})do
if j:find(a:lower(),1,true)then
return a
end
end
return nil
end
local function j(y,k,o,q,v,f)
if type(y)~="string"or y==""or type(k)~="number"or k<=0 then
return
end
local r=y:gsub("^gear[_%-]","")
local w=S.prettify(r)
local x=w:lower()
local a=i[x]
if a then
a.count=a.count+k
if not a.rarity and o then a.rarity=o end
if q then a.limited=true end
if not a.icon and v then a.icon=v end
if not a.iconAlt and f then a.iconAlt=f end
else
local s,u=S.iconFor(d,r)
i[x]={
name=w,
count=k,
rarity=o,
category="Gear",
limited=q or nil,
icon=v or s,
iconAlt=f or u,
}
end
m=true
end
local eqMod=nil
pcall(function()
local sh=ReplicatedStorage:FindFirstChild("Shared")
local eq=sh and sh:FindFirstChild("Equip")
if eq then eqMod=require(eq) end
end)
local numRarity={[1]="Common",[2]="Rare",[3]="Epic",[4]="Legendary",[5]="Mythic",[6]="Limited",[7]="Secret",[8]="Divine"}
if type(c.gear)=="table"then
for _,a in pairs(c.gear)do
if type(a)=="table"and a.t~=nil then
local def=nil
if eqMod and type(eqMod.Def)=="function"then
local okDef,resDef=pcall(eqMod.Def,a.t)
if okDef and type(resDef)=="table"then def=resDef end
end
local rawName=(def and (def.name or def.key or def.id)) or tostring(a.t)
local rNum=tonumber(a.r) or (def and tonumber(def.r))
local rName=(rNum and numRarity[rNum]) or b(a.rarity) or b(rawName)
local isLim=(rNum==6) or a.limited==true or tostring(rawName):lower():find("limited",1,true)~=nil
local iconKey=tostring((def and (def.key or def.id)) or a.t):gsub("^gear[_%-]","")
local y,w=S.iconFor(d,iconKey)
j(tostring(rawName),1,rName,isLim,S.entryIcon(a) or y,w)
end
end
m=true
end
for _,k in pairs(i)do
table.insert(e[6],k)
end
end)
if not m then
local a={}
for b in pairs(c)do
if type(b)=="string"then
table.insert(a,b)
end
end
table.sort(a)
while#a>80 do
table.remove(a)
end
g.debug={gearFieldFound=false,playerDataKeys=a}
else
g.debug={gearFieldFound=true}
end
for _,f in ipairs(e)do
table.sort(f,function(a,b)
return a.name<b.name
end)
for _,a in ipairs(f)do
table.insert(g.items,a)
end
end
if type(F.attachTelemetry)=="function"then
local ok,err=pcall(F.attachTelemetry,g,c)
if not ok then g.telemetryError="Telemetry unavailable" warn("[Barely Monitor] telemetry generation failed") end
end
return g
end
if not LocalPlayer then
LocalPlayer=Players.PlayerAdded:Wait()
end
UI.guiParent=nil
pcall(function()
if gethui then
UI.guiParent=gethui()
end
end)
if not UI.guiParent then
UI.guiParent=LocalPlayer:WaitForChild("PlayerGui",10)
if not UI.guiParent then
pcall(function()
UI.guiParent=game:GetService("CoreGui")
end)
end
end
UI.previous=UI.guiParent:FindFirstChild("BarelyStockGui")
if UI.previous then
UI.previous:Destroy()
end
UI.gui=new("ScreenGui",{
Name="BarelyStockGui",
ResetOnSpawn=false,
DisplayOrder=50,
},UI.guiParent)
UI.dropdownOverlay=new("TextButton",{
BackgroundTransparency=1,
BorderSizePixel=0,
Size=UDim2.new(1,0,1,0),
Position=UDim2.new(0,0,0,0),
Text="",
AutoButtonColor=false,
Visible=false,
ZIndex=90,
},UI.gui)
S.connect(UI.dropdownOverlay.MouseButton1Click,UI.closeDropdown)
UI.dropdownPanel=new("Frame",{
BackgroundColor3=C.card,
BorderSizePixel=0,
Size=UDim2.new(0,220,0,160),
Position=UDim2.new(0,0,0,0),
Visible=false,
ZIndex=91,
ClipsDescendants=true,
},UI.gui)
S.corner(UI.dropdownPanel,10)
S.stroke(UI.dropdownPanel)
UI.dropdownList=new("ScrollingFrame",{
BackgroundTransparency=1,
BorderSizePixel=0,
Size=UDim2.new(1,0,1,0),
ScrollBarThickness=4,
ScrollBarImageColor3=Color3.fromRGB(51,51,51),
CanvasSize=UDim2.new(0,0,0,0),
AutomaticCanvasSize=Enum.AutomaticSize.Y,
ZIndex=91,
},UI.dropdownPanel)
new("UIListLayout",{
Padding=UDim.new(0,0),
SortOrder=Enum.SortOrder.LayoutOrder,
},UI.dropdownList)
UI.window=new("Frame",{
BackgroundColor3=C.window,
BorderSizePixel=0,
AnchorPoint=Vector2.new(0.5,0.5),
Position=UDim2.new(0.5,0,0.5,0),
Size=UDim2.new(0.74,0,0.87,0),
ClipsDescendants=true,
},UI.gui)
S.corner(UI.window,14)
S.stroke(UI.window)
new("UISizeConstraint",{
MaxSize=Vector2.new(1240,780),
MinSize=Vector2.new(560,420),
},UI.window)
UI.stage("shell")
UI.errorLabel=new("TextLabel",{
BackgroundColor3=Color3.fromRGB(40,10,10),
BorderSizePixel=0,
Size=UDim2.new(1,-40,0,64),
Position=UDim2.new(0,20,0,70),
Text="",
TextSize=13,
TextColor3=Color3.fromRGB(255,150,150),
Font=Enum.Font.Gotham,
TextWrapped=true,
TextXAlignment=Enum.TextXAlignment.Left,
TextYAlignment=Enum.TextYAlignment.Top,
Visible=false,
ZIndex=99,
},UI.window)
UI.reopen=new("TextButton",{
BackgroundColor3=Color3.fromRGB(0,0,0),
BorderSizePixel=0,
Size=UDim2.new(0,56,0,56),
Position=UDim2.new(0,16,0.42,0),
AnchorPoint=Vector2.new(0,0.5),
Text="",
AutoButtonColor=false,
Visible=true,
ZIndex=95,
},UI.gui)
S.corner(UI.reopen,18)
S.stroke(UI.reopen,Color3.fromRGB(207,207,207))
for _,a in ipairs({{-13,-13},{2,-13},{-13,2},{2,2}})do
local b=new("Frame",{
BackgroundColor3=Color3.fromRGB(255,255,255),
BorderSizePixel=0,
Size=UDim2.new(0,11,0,11),
Position=UDim2.new(0.5,a[1],0.5,a[2]),
ZIndex=96,
},UI.reopen)
S.corner(b,3)
end
UI.earlyConn=S.connect(UI.reopen.MouseButton1Click,function()
if UI.setMenuVisible then
UI.toggleMenu()
else
UI.window.Visible=not UI.window.Visible
end
end)
UI.watermarkBar=new("Frame",{
BackgroundColor3=Color3.fromRGB(0,0,0),
BackgroundTransparency=0.12,
BorderSizePixel=0,
Size=UDim2.new(0,230,0,22),
Position=UDim2.new(0,8,1,-30),
},UI.gui)
S.corner(UI.watermarkBar,8)
UI.watermark=S.label(UI.watermarkBar,"Barely Hub "..S.version.." | Anime Pixel Legends",
UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),10,
Color3.fromRGB(255,255,255),true,Enum.TextXAlignment.Center)
UI.sidebar=new("Frame",{
BackgroundColor3=C.sidebar,
BorderSizePixel=0,
Size=UDim2.new(0.19,0,1,0),
},UI.window)
new("Frame",{
BackgroundColor3=C.border,
BorderSizePixel=0,
Size=UDim2.new(0,1,1,0),
Position=UDim2.new(1,-1,0,0),
},UI.sidebar)
UI.runStage("brand-tabs",function()
UI.logoBox=new("Frame",{
BackgroundColor3=Color3.fromRGB(13,13,13),
BorderSizePixel=0,
Size=UDim2.new(0,20,0,20),
Position=UDim2.new(0,12,0,17),
},UI.sidebar)
S.corner(UI.logoBox,9)
S.stroke(UI.logoBox)
S.label(UI.logoBox,"\u{25C7}",UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),
16,C.text,true,Enum.TextXAlignment.Center)
UI.brandTitle=S.label(UI.sidebar,"Barely Hub",UDim2.new(1,-58,0,22),
UDim2.new(0,50,0,15),15,C.text,true)
UI.brandTitle.TextTruncate=Enum.TextTruncate.None
UI.brandTitle.TextScaled=true
new("UITextSizeConstraint",{MaxTextSize=15,MinTextSize=10},UI.brandTitle)
UI.brandSub=S.label(UI.sidebar,"by barelysia | "..S.version,UDim2.new(1,-58,0,16),
UDim2.new(0,50,0,37),10,C.muted,false)
UI.brandSub.TextTruncate=Enum.TextTruncate.None
UI.brandSub.TextScaled=true
new("UITextSizeConstraint",{MaxTextSize=10,MinTextSize=8},UI.brandSub)
UI.content=new("Frame",{
BackgroundTransparency=1,
Size=UDim2.new(0.81,0,1,0),
Position=UDim2.new(0.19,0,0,0),
},UI.window)
UI.titleGlyph=new("Frame",{
BackgroundColor3=C.accent,
BorderSizePixel=0,
Size=UDim2.new(0,5,0,22),
Position=UDim2.new(0,22,0,20),
Visible=false,
},UI.content)
S.corner(UI.titleGlyph,2)
UI.pageTitle=S.label(UI.content,"Home",UDim2.new(1,-110,0,34),
UDim2.new(0,20,0,15),20,C.text,true)
UI.hideButton=S.button(UI.content,"Hide",UDim2.new(0,64,0,36),
UDim2.new(1,-84,0,14))
UI.pages={}
UI.tabButtons={}
UI.activeTab="Home"
function UI.showTab(c)
UI.closeDropdown()
UI.activeTab=c
UI.pageTitle.Text=c
for a,b in pairs(UI.pages)do
b.Visible=a==c
end
for d,b in pairs(UI.tabButtons)do
local a=d==c
b.button.BackgroundColor3=a and C.cardAlt or Color3.fromRGB(13,13,13)
b.bar.Visible=a
b.text.TextColor3=a and C.text or C.muted
b.dot.BackgroundColor3=a and C.accent or C.muted
end
end
UI.tabNames={"Home","Farm","Profiles","Monitor","Settings"}
for c,a in ipairs(UI.tabNames)do
local b=new("TextButton",{
BackgroundColor3=Color3.fromRGB(13,13,13),
BorderSizePixel=0,
Size=UDim2.new(1,-20,0,42),
Position=UDim2.new(0,10,0,78+(c-1)*46),
Text="",
AutoButtonColor=false,
},UI.sidebar)
S.corner(b,8)
local d=new("Frame",{
BackgroundColor3=C.text,
BorderSizePixel=0,
Size=UDim2.new(0,3,0,18),
Position=UDim2.new(0,0,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
Visible=false,
},b)
S.corner(d,2)
local e=new("Frame",{
BackgroundColor3=C.muted,
BorderSizePixel=0,
Size=UDim2.new(0,0,0,0),
Position=UDim2.new(0,16,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
},b)
S.corner(e,4)
local f=S.label(b,a,UDim2.new(1,-28,1,0),
UDim2.new(0,16,0,0),13,C.muted,true)
UI.tabButtons[a]={button=b,bar=d,text=f,dot=e}
S.connect(b.MouseButton1Click,function()
UI.showTab(a)
end)
local g=new("Frame",{
BackgroundTransparency=1,
Size=UDim2.new(1,-40,1,-84),
Position=UDim2.new(0,20,0,64),
Visible=false,
},UI.content)
UI.pages[a]=g
end
end)
UI.runStage("chrome",function()
UI.accountChip=new("Frame",{
BackgroundColor3=C.card,
BorderSizePixel=0,
Size=UDim2.new(1,-20,0,52),
Position=UDim2.new(0,10,1,-64),
},UI.sidebar)
S.corner(UI.accountChip,10)
S.stroke(UI.accountChip)
UI.chipAvatar=new("ImageLabel",{
BackgroundColor3=C.cardAlt,
BorderSizePixel=0,
Size=UDim2.new(0,34,0,34),
Position=UDim2.new(0,9,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
Image="rbxthumb://type=AvatarHeadShot&id="..LocalPlayer.UserId.."&w=100&h=100",
},UI.accountChip)
S.corner(UI.chipAvatar,9)
S.label(UI.accountChip,LocalPlayer.Name,UDim2.new(1,-58,0,18),
UDim2.new(0,52,0,8),13,C.text,true)
S.label(UI.accountChip,"Anime Pixel Legends",UDim2.new(1,-58,0,15),
UDim2.new(0,52,0,28),11,C.muted,false)
function UI.makeDraggable(g,i,h,j)
local b=false
local c=nil
local a=nil
local d=0
S.connect(i.InputBegan,function(e)
if e.UserInputType==Enum.UserInputType.Touch
or e.UserInputType==Enum.UserInputType.MouseButton1 then
b=true
d=0
c=e.Position
local p=g.AbsolutePosition
g.AnchorPoint=Vector2.new(0,0)
g.Position=UDim2.new(0,p.X,0,p.Y)
a=g.Position
end
end)
S.connect(UserInputService.InputChanged,function(f)
if b and(f.UserInputType==Enum.UserInputType.Touch
or f.UserInputType==Enum.UserInputType.MouseMovement)then
local e=f.Position-c
d=math.max(d,math.abs(e.X)+math.abs(e.Y))
local x=a.X.Offset+e.X
local y=a.Y.Offset+e.Y
local cam=workspace.CurrentCamera
if cam then
local v=cam.ViewportSize
x=math.clamp(x,0,math.max(0,v.X-g.AbsoluteSize.X))
y=math.clamp(y,0,math.max(0,v.Y-g.AbsoluteSize.Y))
end
g.Position=UDim2.new(0,x,0,y)
end
end)
S.connect(UserInputService.InputEnded,function(e)
if b and(e.UserInputType==Enum.UserInputType.Touch
or e.UserInputType==Enum.UserInputType.MouseButton1)then
b=false
if d<10 then
if h then h() end
elseif j then
j()
end
end
end)
end
function UI.overlayPosFile()
return "BarelyStockProfiles/overlay-position.json"
end
function UI.saveOverlayPos()
pcall(function()
if not writefile then return end
if makefolder and isfolder and not isfolder("BarelyStockProfiles")then
makefolder("BarelyStockProfiles")
end
local cam=workspace.CurrentCamera
local v=cam and cam.ViewportSize or Vector2.new(1,1)
local function frac(o)
if not o then return nil end
return{x=o.AbsolutePosition.X/math.max(1,v.X),
y=o.AbsolutePosition.Y/math.max(1,v.Y)}
end
writefile(UI.overlayPosFile(),HttpService:JSONEncode({
pill=frac(UI.statusPill),
watermark=frac(UI.watermarkBar),
reopen=frac(UI.reopen),
}))
end)
end
function UI.loadOverlayPos()
pcall(function()
if not(readfile and isfile and isfile(UI.overlayPosFile()))then return end
local data=HttpService:JSONDecode(readfile(UI.overlayPosFile()))
local cam=workspace.CurrentCamera
local v=cam and cam.ViewportSize or Vector2.new(1,1)
local function apply(o,t)
if o and type(t)=="table" and type(t.x)=="number" and type(t.y)=="number" then
o.AnchorPoint=Vector2.new(0,0)
o.Position=UDim2.new(0,
math.clamp(t.x*v.X,0,math.max(0,v.X-o.AbsoluteSize.X)),
0,math.clamp(t.y*v.Y,0,math.max(0,v.Y-o.AbsoluteSize.Y)))
end
end
apply(UI.statusPill,data.pill)
apply(UI.watermarkBar,data.watermark)
apply(UI.reopen,data.reopen)
end)
end
UI.dragHandle=new("Frame",{
BackgroundTransparency=1,
Size=UDim2.new(1,-100,0,58),
Position=UDim2.new(0,0,0,0),
ZIndex=5,
},UI.content)
UI.makeDraggable(UI.window,UI.dragHandle)
UI.makeDraggable(UI.window,UI.sidebar)
UI.sessionStart=os.clock()
if not UI.reopen then
UI.reopen=new("TextButton",{
BackgroundColor3=Color3.fromRGB(0,0,0),
BorderSizePixel=0,
Size=UDim2.new(0,56,0,56),
Position=UDim2.new(0,16,0.42,0),
AnchorPoint=Vector2.new(0,0.5),
Text="",
AutoButtonColor=false,
Visible=true,
ZIndex=95,
},UI.gui)
S.corner(UI.reopen,18)
S.stroke(UI.reopen,Color3.fromRGB(207,207,207))
for _,a in ipairs({{-13,-13},{2,-13},{-13,2},{2,2}})do
local b=new("Frame",{
BackgroundColor3=Color3.fromRGB(255,255,255),
BorderSizePixel=0,
Size=UDim2.new(0,11,0,11),
Position=UDim2.new(0.5,a[1],0.5,a[2]),
ZIndex=96,
},UI.reopen)
S.corner(b,3)
end
end
UI.statusPill=new("TextButton",{
BackgroundColor3=Color3.fromRGB(0,0,0),
BorderSizePixel=0,
Size=UDim2.new(0,190,0,30),
Position=UDim2.new(0.5,0,0,14),
AnchorPoint=Vector2.new(0.5,0),
Text="",
AutoButtonColor=false,
Visible=false,
ZIndex=95,
},UI.gui)
S.corner(UI.statusPill,15)
S.stroke(UI.statusPill)
UI.pillBadge=new("Frame",{
BackgroundColor3=C.cardAlt,
BorderSizePixel=0,
Size=UDim2.new(0,30,0,30),
Position=UDim2.new(0,6,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
ZIndex=96,
},UI.statusPill)
S.corner(UI.pillBadge,10)
UI.pillBadgeText=S.label(UI.pillBadge,"B",UDim2.new(1,0,1,0),
UDim2.new(0,0,0,0),11,Color3.fromRGB(255,255,255),true,
Enum.TextXAlignment.Center)
UI.pillBadgeText.ZIndex=97
UI.pillTitle=S.label(UI.statusPill,"Barely Hub",UDim2.new(0,76,1,0),
UDim2.new(0,32,0,0),11,C.text,true)
UI.pillTitle.ZIndex=96
UI.pillDot=new("Frame",{
BackgroundColor3=C.green,
BorderSizePixel=0,
Size=UDim2.new(0,6,0,6),
Position=UDim2.new(0,112,0.5,0),
AnchorPoint=Vector2.new(0,0.5),
ZIndex=96,
},UI.statusPill)
S.corner(UI.pillDot,3)
UI.pillTimer=S.label(UI.statusPill,"00:00",UDim2.new(0,62,1,0),
UDim2.new(1,-70,0,0),11,C.muted,true,Enum.TextXAlignment.Right)
UI.pillTimer.ZIndex=96
function UI.updatePillTimer()
local a=math.max(0,math.floor(os.clock()
-(S.sessionStart or UI.sessionStart)))
if a>=3600 then
UI.pillTimer.Text=string.format("%d:%02d:%02d",
math.floor(a/3600),math.floor(a/60)%60,a%60)
else
UI.pillTimer.Text=string.format("%02d:%02d",
math.floor(a/60),a%60)
end
end
function UI.setMenuVisible(a)
UI.window.Visible=a
UI.statusPill.Visible=not a
if not a then
UI.updatePillTimer()
if not UI.pillTimerRunning then
UI.pillTimerRunning=true
task.spawn(function()
while UI.statusPill.Visible and S.alive~=false do
UI.updatePillTimer()
task.wait(1)
end
UI.pillTimerRunning=false
end)
end
end
end
function UI.toggleMenu()
UI.setMenuVisible(not UI.window.Visible)
end
if UI.earlyConn then
UI.earlyConn:Disconnect()
UI.earlyConn=nil
end
UI.makeDraggable(UI.reopen,UI.reopen,UI.toggleMenu,UI.saveOverlayPos)
UI.statusPill.Active=true
UI.pillBadge.Active=false
UI.pillDot.Active=false
UI.makeDraggable(UI.statusPill,UI.statusPill,function()
UI.setMenuVisible(true)
end,UI.saveOverlayPos)
if not UI.watermarkBar then
UI.watermarkBar=new("Frame",{
BackgroundColor3=Color3.fromRGB(0,0,0),
BackgroundTransparency=0.12,
BorderSizePixel=0,
Size=UDim2.new(0,230,0,22),
Position=UDim2.new(0,8,1,-30),
},UI.gui)
S.corner(UI.watermarkBar,8)
UI.watermark=S.label(UI.watermarkBar,"Barely Hub "..S.version.." | Anime Pixel Legends",
UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),10,
Color3.fromRGB(255,255,255),true,Enum.TextXAlignment.Center)
end
if UI.watermarkBar then
UI.watermarkBar.Active=true
if UI.watermark then UI.watermark.Active=false end
UI.makeDraggable(UI.watermarkBar,UI.watermarkBar,nil,UI.saveOverlayPos)
end
UI.loadOverlayPos()
S.connect(UI.hideButton.MouseButton1Click,function()
UI.setMenuVisible(false)
end)
end)
UI.runStage("home",function()
UI.home=UI.pages.Home
UI.homeScroll=new("ScrollingFrame",{
BackgroundTransparency=1,
BorderSizePixel=0,
Size=UDim2.new(1,0,1,0),
ScrollBarThickness=4,
ScrollBarImageColor3=Color3.fromRGB(51,51,51),
CanvasSize=UDim2.new(0,0,0,0),
AutomaticCanvasSize=Enum.AutomaticSize.Y,
},UI.home)
new("UIListLayout",{
Padding=UDim.new(0,12),
SortOrder=Enum.SortOrder.LayoutOrder,
},UI.homeScroll)
UI.accountCard=S.card(UI.homeScroll,UDim2.new(1,-8,0,148),UDim2.new(0,0,0,0))
UI.accountCard.LayoutOrder=1
UI.avatar=new("ImageLabel",{
BackgroundColor3=C.cardAlt,
BorderSizePixel=0,
Size=UDim2.new(0,52,0,52),
Position=UDim2.new(0,18,0,16),
Image="rbxthumb://type=AvatarHeadShot&id="..LocalPlayer.UserId.."&w=100&h=100",
},UI.accountCard)
S.corner(UI.avatar,26)
S.label(UI.accountCard,LocalPlayer.Name,UDim2.new(1,-220,0,26),
UDim2.new(0,84,0,18),19,C.text,true)
S.label(UI.accountCard,"Anime Pixel Legends",UDim2.new(1,-220,0,18),
UDim2.new(0,84,0,46),13,C.muted,false)
UI.sessionLabel=S.label(UI.accountCard,"0m 00s",UDim2.new(0,110,0,26),
UDim2.new(1,-128,0,18),18,C.text,true,Enum.TextXAlignment.Right)
S.label(UI.accountCard,"SESSION",UDim2.new(0,110,0,14),
UDim2.new(1,-128,0,46),10,C.muted,false,Enum.TextXAlignment.Right)
function UI.meter(a,b,c)
local f=S.label(a,"0",UDim2.new(0.5,-36,0,30),
UDim2.new(b,18,0,84),22,C.text,true)
S.label(a,c,UDim2.new(0.5,-36,0,14),
UDim2.new(b,18,0,114),10,C.muted,false)
local d=new("Frame",{
BackgroundColor3=C.toggleOff,
BorderSizePixel=0,
Size=UDim2.new(0.5,-36,0,3),
Position=UDim2.new(b,18,0,134),
},a)
S.corner(d,2)
local e=new("Frame",{
BackgroundColor3=C.green,
BorderSizePixel=0,
Size=UDim2.new(0,0,1,0),
},d)
S.corner(e,2)
return f,e
end
UI.fpsValue,UI.fpsFill=UI.meter(UI.accountCard,0,"FRAME RATE")
UI.pingValue,UI.pingFill=UI.meter(UI.accountCard,0.5,"PING")
UI.statsCard=S.card(UI.homeScroll,UDim2.new(1,-8,0,320),UDim2.new(0,0,0,0))
UI.statsCard.LayoutOrder=2
S.label(UI.statsCard,"Game stats",UDim2.new(1,-36,0,26),
UDim2.new(0,18,0,14),17,C.text,true)
UI.statDefs={
{"GEMS","gems"},
{"ORE","ore"},
{"CREST TOKENS","crestTokens"},
{"MYTHIC TOKENS","mythicTokens"},
{"PET EGGS","petEggs"},
{"BEAST EGGS","beastEggs"},
{"FIGHTERS","__fighters"},
{"BEST WAVE","best"},
}
UI.statLabels={}
for a,b in ipairs(UI.statDefs)do
local c=(a-1)%2
local d=math.floor((a-1)/2)
local x=UDim2.new(c*0.5,18,0,56+d*64)
S.label(UI.statsCard,b[1],UDim2.new(0.5,-36,0,14),x,10,C.muted,false)
UI.statLabels[b[2]]=S.label(UI.statsCard,"0",UDim2.new(0.5,-36,0,30),
UDim2.new(c*0.5,18,0,72+d*64),21,C.text,true)
end
function UI.refreshHome()
local b=S.getData()
if not b then
return
end
for _,c in ipairs(UI.statDefs)do
local a=nil
if c[2]=="__fighters"then
a=0
if type(b.owned)=="table"then
for _ in pairs(b.owned)do
a=a+1
end
end
else
a=b[c[2]]
end
UI.statLabels[c[2]].Text=S.compact(a or 0)
end
end
end)
UI.runStage("monitor",function()
UI.monitor=UI.pages.Monitor
UI.monitorCard=S.card(UI.monitor,UDim2.new(1,0,0,520),UDim2.new(0,0,0,0))
S.label(UI.monitorCard,"Dashboard Sync",UDim2.new(1,-36,0,26),
UDim2.new(0,18,0,14),17,C.text,true)
UI.monitorSite=S.label(UI.monitorCard,
"Auto-connects to barely-stock.miftahul-huda14045.workers.dev",
UDim2.new(1,-36,0,20),UDim2.new(0,18,0,42),12,C.muted,false)
S.label(UI.monitorCard,"Enable Monitoring",UDim2.new(1,-130,0,30),
UDim2.new(0,18,0,72),15,C.text,false)
UI.monitorStatus=S.label(UI.monitorCard,"Status: Waiting token",
UDim2.new(1,-36,0,20),UDim2.new(0,18,0,106),13,C.muted,false)
UI.monitorDetail=S.label(UI.monitorCard,"Account: "..LocalPlayer.Name.." | Last sync: never",
UDim2.new(1,-36,0,20),UDim2.new(0,18,0,128),12,C.muted,false)
S.label(UI.monitorCard,"Website URL",
UDim2.new(1,-36,0,18),UDim2.new(0,18,0,152),12,C.muted,false)
UI.urlBox=new("TextBox",{
BackgroundColor3=C.window,
BorderSizePixel=0,
Size=UDim2.new(1,-36,0,42),
Position=UDim2.new(0,18,0,174),
Text="https://barely-stock.miftahul-huda14045.workers.dev",
PlaceholderText="https://your-dashboard.workers.dev",
TextSize=13,
TextColor3=C.text,
PlaceholderColor3=C.muted,
Font=Enum.Font.Gotham,
TextXAlignment=Enum.TextXAlignment.Left,
ClearTextOnFocus=false,
},UI.monitorCard)
S.corner(UI.urlBox,10)
S.stroke(UI.urlBox)
S.label(UI.monitorCard,"Token (paste once, saved on this device)",
UDim2.new(1,-36,0,18),UDim2.new(0,18,0,228),12,C.muted,false)
UI.tokenBox=new("TextBox",{
BackgroundColor3=C.window,
BorderSizePixel=0,
Size=UDim2.new(1,-36,0,42),
Position=UDim2.new(0,18,0,250),
Text="",
PlaceholderText="Paste your STOCK_TOKEN",
TextSize=14,
TextColor3=C.text,
PlaceholderColor3=C.muted,
Font=Enum.Font.Gotham,
TextXAlignment=Enum.TextXAlignment.Left,
ClearTextOnFocus=false,
},UI.monitorCard)
S.corner(UI.tokenBox,10)
S.stroke(UI.tokenBox)
UI.monitorHelp=S.label(UI.monitorCard,
"Saved only on this device. Toggle on auto-connects every execute. With the key loadstring it connects by itself.",
UDim2.new(1,-36,0,44),UDim2.new(0,18,0,302),12,C.muted,false)
UI.monitorHelp.TextWrapped=true
UI.monitorHelp.TextYAlignment=Enum.TextYAlignment.Top
S.label(UI.monitorCard,"Interval: "..INTERVAL_SECONDS.." seconds, heartbeat at least every 60",
UDim2.new(1,-36,0,20),UDim2.new(0,18,0,350),13,C.muted,false)
UI.saveConnButton=S.button(UI.monitorCard,"Save Connection",
UDim2.new(0.5,-24,0,42),UDim2.new(0,18,0,378))
UI.sendNowButton=S.button(UI.monitorCard,"Send Now",
UDim2.new(0.5,-24,0,42),UDim2.new(0.5,6,0,378))
UI.openSiteButton=S.button(UI.monitorCard,"Open Dashboard",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,432))
S.req=(syn and syn.request)
or(http and http.request)
or http_request
or request
S.monitoring=false
S.monitorGen=0
S.lastSentJson=nil
S.lastSentAt=0
S.firstSendDone=false
S.monitorUrl="https://barely-stock.miftahul-huda14045.workers.dev"
if CONFIG_URL~=""and not CONFIG_URL:find("__STOCK",1,true)then
S.monitorUrl=CONFIG_URL:gsub("/+$","")
end
S.loaderToken=""
if CONFIG_TOKEN~=""and not CONFIG_TOKEN:find("__STOCK",1,true)then
S.loaderToken=CONFIG_TOKEN
end
function S.trimToken(a)
return(tostring(a or""):gsub("^%s+",""):gsub("%s+$",""))
end
S.monitorEnabled=nil
function S.connFile()
return "BarelyStockProfiles/monitor-connection.json"
end
function S.loadConnection()
local data=nil
pcall(function()
if isfile and readfile and isfile(S.connFile())then
data=HttpService:JSONDecode(readfile(S.connFile()))
end
end)
if type(data)=="table"then
if type(data.url)=="string"and data.url~=""then
S.monitorUrl=data.url:gsub("/+$","")
end
if type(data.enabled)=="boolean"then
S.monitorEnabled=data.enabled
end
if type(data.token)=="string"then
return S.trimToken(data.token)
end
end
local a=""
pcall(function()
if isfile and readfile and isfile("barely-hub-token.txt")then
a=readfile("barely-hub-token.txt")
end
end)
return S.trimToken(a)
end
function S.saveConnection()
local ok,err=pcall(function()
if not writefile then error("File API unavailable") end
if makefolder and isfolder and not isfolder("BarelyStockProfiles")then
makefolder("BarelyStockProfiles")
end
local tok=S.loaderToken~=""and S.loaderToken or S.trimToken(UI.tokenBox.Text)
if tok==""then tok=S.savedTokenCache or""end
writefile(S.connFile(),HttpService:JSONEncode({
url=S.monitorUrl,
token=tok,
enabled=S.monitoring and true or false,
}))
end)
if not ok then return false,"Cannot save connection on this device" end
return true
end
function S.savedToken()
if S.savedTokenCache==nil then
S.savedTokenCache=S.loadConnection()
end
return S.savedTokenCache
end
function S.saveToken(a)
a=S.trimToken(a)
if a==""then
return
end
S.savedTokenCache=a
S.saveConnection()
pcall(function()
if writefile then
writefile("barely-hub-token.txt",a)
end
end)
end
function S.currentToken()
if S.loaderToken~=""then
return S.loaderToken
end
local a=S.trimToken(UI.tokenBox.Text)
if a~=""then
return a
end
return S.savedToken()
end
function S.setStatus(b,a)
UI.monitorStatus.Text="Status: "..b
UI.monitorStatus.TextColor3=a or C.muted
end
function S.setDetail(a)
UI.monitorDetail.Text="Account: "..LocalPlayer.Name.." | Last sync: "..a
end
S.savedTokenCache=S.loadConnection()
UI.urlBox.Text=S.monitorUrl
if S.loaderToken~=""then
UI.tokenBox.Text=""
UI.tokenBox.PlaceholderText="Connected via key loadstring"
UI.tokenBox.TextEditable=false
UI.monitorHelp.Text="Token supplied by your key loadstring and saved on this device. Toggle on auto-connects every execute."
S.saveToken(S.loaderToken)
else
UI.tokenBox.Text=S.savedToken()
end
function S.sendOnce(f)
local generation=S.monitorGen
local h=S.currentToken()
if h==""then
S.setStatus("Waiting token",C.muted)
S.setDetail("never")
return false
end
S.saveToken(h)
if not S.req then
S.setStatus("No HTTP request function in this executor",C.red)
S.notify("Barely Hub","No HTTP request function found in this executor.")
return false
end
local j,c=pcall(S.readInventory)
if not j or type(c)~="table"then
S.setStatus("Error reading inventory",C.red)
return false
end
local e={}
for b,a in pairs(c)do
if b~="ts"then
e[b]=a
end
end
local b=HttpService:JSONEncode(e)
if not f and b==S.lastSentJson
and os.clock()-S.lastSentAt<60 then
S.setStatus("Connected",C.green)
S.setDetail(S.lastSentTime or "never")
return true
end
local bodyJson=HttpService:JSONEncode(c)
S.setStatus("Connecting... "..#bodyJson.." bytes",C.muted)
local reqCandidates={}
local seenReq={}
for _,fn in ipairs({request or false,http_request or false,(http and http.request)or false,(syn and syn.request)or false,S.req or false})do
if type(fn)=="function"and not seenReq[fn]then
seenReq[fn]=true
table.insert(reqCandidates,fn)
end
end
local i,a=false,"send timeout"
for _,fn in ipairs(reqCandidates)do
local done=false
local okRes,resRes=nil,nil
task.spawn(function()
okRes,resRes=pcall(fn,{
Url=S.monitorUrl.."/api/stock",
Method="POST",
Headers={
["Content-Type"]="application/json",
["x-stock-token"]=h,
},
Body=bodyJson,
})
done=true
end)
local waited=0
while not done and waited<8 do
task.wait(0.1)
waited=waited+0.1
end
if done then
i,a=okRes,resRes
break
end
end
if generation~=S.monitorGen or S.alive==false then return false end
if not i then
S.setStatus("Error: "..tostring(a),C.red)
S.notify("Barely Hub","Send failed. Check your connection.")
return false
end
local d=a and(a.StatusCode or a.Status)
if d==200 then
S.lastSentJson=b
S.lastSentAt=os.clock()
S.lastSentTime=S.timeText()
S.setStatus("Connected",C.green)
S.setDetail(S.timeText())
if not S.firstSendDone then
S.firstSendDone=true
S.notify("Barely Hub","Monitoring connected to your dashboard.")
end
return true
end
S.setStatus("Server replied "..tostring(d)..", check the token",C.red)
S.notify("Barely Hub","Server replied "..tostring(d)..". Check the token.")
return false
end
function S.setMonitoring(b)
S.monitoring=b and true or false
S.monitorEnabled=S.monitoring
S.saveConnection()
S.monitorGen=S.monitorGen+1
local g=S.monitorGen
if UI.monitorToggle then
UI.monitorToggle.set(S.monitoring)
end
if not S.monitoring then
S.setStatus(S.currentToken()==""and"Waiting token"or"Off",C.muted)
return
end
S.setStatus(S.currentToken()==""and"Waiting token"or"Connecting...",C.muted)
task.spawn(function()
while S.monitoring and S.monitorGen==g do
local ok=pcall(S.sendOnce,false)
if not ok and S.monitoring and S.monitorGen==g then
S.setStatus("Sync error, retrying next interval",C.red)
end
local a=0
while S.monitoring and S.monitorGen==g and a<INTERVAL_SECONDS do
task.wait(1)
a=a+1
end
end
end)
end
UI.monitorToggle=S.toggle(UI.monitorCard,UDim2.new(1,-18,0,87),false,
function(b)
S.setMonitoring(b)
end)
S.connect(UI.tokenBox.FocusLost,function()
local a=S.trimToken(UI.tokenBox.Text)
if a~=""then
S.saveToken(a)
if S.monitoring then
task.spawn(function()
S.sendOnce(true)
end)
else
S.setMonitoring(true)
end
end
end)
local function applyUrlBox()
local u=S.trimToken(UI.urlBox.Text):gsub("/+$","")
if u:match("^https?://")then
S.monitorUrl=u
UI.urlBox.Text=u
return true
end
UI.urlBox.Text=S.monitorUrl
return false
end
S.connect(UI.urlBox.FocusLost,function()
if applyUrlBox()then S.saveConnection()end
end)
S.connect(UI.saveConnButton.MouseButton1Click,function()
if not applyUrlBox()then
S.setStatus("Invalid website URL",C.red)
return
end
local a=S.trimToken(UI.tokenBox.Text)
if a~=""then S.saveToken(a)end
local saved,saveError=S.saveConnection()
if not saved then S.setStatus(saveError,C.red) return end
S.setStatus("Saved on this device",C.green)
S.notify("Barely Hub","Monitor connection saved on this device.")
if S.monitoring then
task.spawn(function()S.sendOnce(true)end)
end
end)
S.connect(UI.sendNowButton.MouseButton1Click,function()
task.spawn(function()
local ok=pcall(S.sendOnce,true)
if not ok then S.setStatus("Sync error, try Send Now again",C.red) end
end)
end)
S.connect(UI.openSiteButton.MouseButton1Click,function()
pcall(function()
game:GetService("GuiService"):OpenBrowserWindow(S.monitorUrl)
end)
S.setStatus("Dashboard: "..S.monitorUrl,C.muted)
end)
if S.currentToken()~=""and S.monitorEnabled~=false then
S.setMonitoring(true)
elseif S.currentToken()~=""then
S.setStatus("Off",C.muted)
else
S.setStatus("Waiting token",C.muted)
end
end)
UI.runStage("settings",function()
UI.settings=UI.pages.Settings
UI.settingsCard=S.card(UI.settings,UDim2.new(1,0,0,250),UDim2.new(0,0,0,0))
S.label(UI.settingsCard,"Menu",UDim2.new(1,-36,0,26),
UDim2.new(0,18,0,14),17,C.text,true)
S.label(UI.settingsCard,"Watermark",UDim2.new(1,-130,0,30),
UDim2.new(0,18,0,56),15,C.text,false)
UI.watermarkToggle=S.toggle(UI.settingsCard,UDim2.new(1,-18,0,71),true,
function(a)
UI.watermarkBar.Visible=a
end)
UI.hideMenuButton=S.button(UI.settingsCard,"Hide Menu",
UDim2.new(1,-36,0,44),UDim2.new(0,18,0,104))
UI.stopAllButton=S.button(UI.settingsCard,"Stop All",
UDim2.new(1,-36,0,44),UDim2.new(0,18,0,160))
S.label(UI.settingsCard,"Stop All ends monitoring and closes this GUI.",
UDim2.new(1,-36,0,20),UDim2.new(0,18,0,214),12,C.muted,false)
S.connect(UI.hideMenuButton.MouseButton1Click,function()
UI.setMenuVisible(false)
end)
S.alive=true
function S.cleanup()
S.alive=false
S.monitoring=false
for _,a in ipairs(connections)do
pcall(function()
a:Disconnect()
end)
end
connections={}
if UI.gui then
UI.gui:Destroy()
end
if genv.__BarelyStockCleanup==S.cleanup then
genv.__BarelyStockCleanup=nil
end
end
genv.__BarelyStockCleanup=S.cleanup
S.connect(UI.stopAllButton.MouseButton1Click,function()
S.notify("Barely Stock","Stopped. Execute again to reopen.")
S.cleanup()
end)
end)
UI.stage("farm")
UI.farmPage=UI.pages.Farm
UI.farmScroll=new("ScrollingFrame",{
BackgroundTransparency=1,
BorderSizePixel=0,
Size=UDim2.new(1,0,1,0),
ScrollBarThickness=4,
ScrollBarImageColor3=Color3.fromRGB(51,51,51),
CanvasSize=UDim2.new(0,0,0,0),
AutomaticCanvasSize=Enum.AutomaticSize.Y,
},UI.farmPage)
UI.farmLeft=new("Frame",{
BackgroundTransparency=1,
Size=UDim2.new(0.5,-6,0,0),
Position=UDim2.new(0,0,0,0),
AutomaticSize=Enum.AutomaticSize.Y,
},UI.farmScroll)
new("UIListLayout",{
Padding=UDim.new(0,12),
SortOrder=Enum.SortOrder.LayoutOrder,
},UI.farmLeft)
UI.farmRight=new("Frame",{
BackgroundTransparency=1,
Size=UDim2.new(0.5,-6,0,0),
Position=UDim2.new(0.5,6,0,0),
AutomaticSize=Enum.AutomaticSize.Y,
},UI.farmScroll)
new("UIListLayout",{
Padding=UDim.new(0,12),
SortOrder=Enum.SortOrder.LayoutOrder,
},UI.farmRight)
local farm={
battle=false,
storyMode=false,
raid=false,
claim=false,
hatch=false,
afk=false,
summon=false,
bestHeroes=false,
bestPet=false,
bestGear=false,
slot4="Tank",
recommended=false,
level80=false,
dupe5=false,
gear5=false,
crests=false,
crestMinR=3,
crestReserve=0,
crestRolls=0,
taiyaki=false,
taiyakiCooked=0,
taiyakiNote="",
secretActive=false,
secretQueued=false,
secretLastCheck=0,
secretLastTry=0,
secretRejects=0,
secretBackoffUntil=0,
diff=1,
raidDiff=1,
raidBoss="raid_gun",
raidBossIndex=1,
gemFloor=0,
bannerIndex=1,
summonPulls=0,
priority=false,
storyPlan="Progress",
storyDiffMode="Highest Unlocked",
storyChapter=0,
storyStageSel=0,
elemRush=false,
elemUseKeys=false,
elemBoss=nil,
elemBossIndex=1,
bossRush=false,
rushBoss=nil,
rushBossIndex=1,
rushBankAfter=0,
rushStarts=0,
worldBoss=false,
guildBoss=false,
secretBoss=false,
specials=false,
gearAbilities=false,
battleSpeed="Game Setting",
chapterRun=false,
runChapter=1,
runDiff=1,
runLimit=0,
chapterRuns=0,
waveFarm=false,
waveResetAfter=50,
arena=false,
arenaPower=100,
arenaLimit=20,
restAfterLosses=3,
restDuration=60,
retryDefeat=false,
useRevive=false,
keepRevives=0,
modeTeamMode="Story",
modeTeamSlot=0,
raidRotate=false,
raidPowerDiff=false,
losses=0,
restUntil=0,
recBackoffUntil=0,
recLastWins=nil,
recWinsAtRaid=nil,
recWasInRaid=false,
recFellCounted=false,
recSettled=false,
recFails=0,
recActivity="idle",
manualRaid=false,
gameAutoKillNote="",
leftRaidForStory=false,
lastAutoKillCheck=0,
waveExitAt=0,
waveExitTries=0,
waveNote="",
waveNoteAt=0,
storyBlockSince=0,
storyBlockKey="",
storyBlockLeaveAt=0,
bagFullUntil=0,
bagFullReason="",
crestPromptCheckedAt=0,
crestPromptNote="",
storyStartNote="",
lastStoryCaller="none",
lastStoryStage=0,
lastStoryBlocker="",
}
F.farmLoops={claim=false,hatch=false,afk=false,raid=false,summon=false,bestHeroes=false,bestPet=false,bestGear=false,level80=false,dupe5=false,gear5=false,crests=false,taiyaki=false,priority=false,elemRush=false,bossRush=false,worldBoss=false,guildBoss=false,secretBoss=false,specials=false,gearAbilities=false,chapterRun=false,waveFarm=false,arena=false,recovery=false}
UI.farmUiRefs={}
F.rankedHeroes,F.teamSize=nil,nil
F.farmLastRaidAttempt=0
UI.cardStatus={}
F.cardDetails={}
F.cardFlags={raid={"raid"},summon={"summon"},rewards={"claim","hatch"},equip={"bestHeroes","bestPet","bestGear"},upgrades={"level80","dupe5","gear5"},crests={"crests"},taiyaki={"taiyaki"},elem={"elemRush"},rush={"bossRush"},bosses={"worldBoss","guildBoss","secretBoss"},battle={"specials","gearAbilities"},chapter={"chapterRun"},wave={"waveFarm"},arena={"arena"},recovery={"retryDefeat","useRevive"},session={"battle","afk"}}
F.equipDetail=""
F.upgradeDetail=""
F.crestDetail=""
UI.farmCard=S.card(UI.farmLeft,UDim2.new(1,0,0,238),UDim2.new(0,0,0,0))
UI.farmCard.LayoutOrder=1
S.cardHeader(UI.farmCard,"Master")
UI.farmStatus=S.statusBlock(UI.farmCard,56)
S.toggleRowLabel(UI.farmCard,"Auto All",116)
S.note(UI.farmCard,"Summon and upgrades stay manual-only.",152,18)
UI.farmStopButton=S.button(UI.farmCard,"Stop All",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,180))
function F.setFarmStatus(a)
UI.farmStatus.Text=a.." ("..S.timeText()..")"
end
function F.farmSummary()
local a={}
if farm.battle then table.insert(a,"Battle")end
if farm.storyMode==true then
table.insert(a,"Story Next")
elseif farm.storyMode=="repeat"then
table.insert(a,"Story Repeat")
end
if farm.raid then table.insert(a,"Raid")end
if farm.claim then table.insert(a,"Claim")end
if farm.hatch then table.insert(a,"Hatch")end
if farm.afk then table.insert(a,"Anti AFK")end
if farm.summon then table.insert(a,"Summon x50")end
if farm.bestHeroes then table.insert(a,"Best Heroes")end
if farm.bestPet then table.insert(a,"Best Pet")end
if farm.bestGear then table.insert(a,"Best Gear")end
if farm.level80 then table.insert(a,"Level 80")end
if farm.dupe5 then table.insert(a,"Dupe All +5")end
if farm.gear5 then table.insert(a,"Gear +5")end
if farm.crests then table.insert(a,"Crests")end
if farm.priority then table.insert(a,"Priority")end
if farm.elemRush then table.insert(a,"Elem Rush")end
if farm.bossRush then table.insert(a,"Boss Rush")end
if farm.worldBoss then table.insert(a,"World Boss")end
if farm.guildBoss then table.insert(a,"Guild Boss")end
if farm.secretBoss then table.insert(a,"Secret Boss")end
if farm.specials then table.insert(a,"Specials")end
if farm.gearAbilities then table.insert(a,"Gear Abilities")end
if farm.chapterRun then table.insert(a,"Chapter Run")end
if farm.waveFarm then table.insert(a,"Wave Farm")end
if farm.arena then table.insert(a,"Arena")end
if#a==0 then
return"idle"
end
return table.concat(a,", ")
end
function F.refreshFarmStatus(b)
if b then
F.setFarmStatus(F.farmSummary().." | "..b)
else
F.setFarmStatus(F.farmSummary())
end
if UI.cardStatus.story then
UI.cardStatus.story.Text=(farm.recommended or farm.priority) and (farm.storyDriverNote or "Story driver waiting") or farm.storyMode==true and"Next stage"
or farm.storyMode=="repeat"and"Repeat stage"or"Off"
end
if UI.cardStatus.raid then
UI.cardStatus.raid.Text=farm.raid and"On"or"Off"
end
if UI.cardStatus.summon then
UI.cardStatus.summon.Text=farm.summon
and("On, "..farm.summonPulls.." pulls")or"Off"
end
if UI.cardStatus.rewards then
local a={}
if farm.claim then table.insert(a,"Claim")end
if farm.hatch then table.insert(a,"Hatch")end
UI.cardStatus.rewards.Text=#a>0 and table.concat(a,", ")or"Off"
end
if UI.cardStatus.equip then
local a={}
if farm.bestHeroes then table.insert(a,"Heroes")end
if farm.bestPet then table.insert(a,"Pet")end
if farm.bestGear then table.insert(a,"Gear")end
local c=#a>0 and table.concat(a,", ")or"Off"
if F.equipDetail~=""then
c=c.." | "..F.equipDetail
end
UI.cardStatus.equip.Text=c
end
if UI.cardStatus.upgrades then
local a={}
if farm.level80 then table.insert(a,"Level 80")end
if farm.dupe5 then table.insert(a,"Dupe All +5")end
if farm.gear5 then table.insert(a,"Gear +5")end
local c=#a>0 and table.concat(a,", ")or"Off"
if F.upgradeDetail~=""then
c=c.." | "..F.upgradeDetail
end
UI.cardStatus.upgrades.Text=c
end
if UI.cardStatus.crests then
local c=farm.crests and"On"or"Off"
if F.crestDetail and F.crestDetail~=""then
c=c.." | "..F.crestDetail
end
UI.cardStatus.crests.Text=c
end
if UI.cardStatus.priority then
UI.cardStatus.priority.Text=farm.priority and"First ready mode wins"or"Off"
end
if UI.cardStatus.elem then
UI.cardStatus.elem.Text=farm.elemRush and"On"or"Off"
end
if UI.cardStatus.rush then
UI.cardStatus.rush.Text=farm.bossRush
and("On, "..farm.rushStarts.." starts")or"Off"
end
if UI.cardStatus.bosses then
local a={}
if farm.worldBoss then table.insert(a,"World")end
if farm.guildBoss then table.insert(a,"Guild")end
if farm.secretBoss then table.insert(a,"Secret")end
UI.cardStatus.bosses.Text=#a>0 and table.concat(a,", ")or"Off"
end
if UI.cardStatus.battle then
local a={}
if farm.specials then table.insert(a,"Specials")end
if farm.gearAbilities then table.insert(a,"Gear Abilities")end
UI.cardStatus.battle.Text=#a>0 and table.concat(a,", ")or"Off"
end
if UI.cardStatus.chapter then
UI.cardStatus.chapter.Text=farm.chapterRun
and("On, "..farm.chapterRuns.." runs")or"Off"
end
if UI.cardStatus.wave then
UI.cardStatus.wave.Text=farm.waveFarm and"On"or"Off"
end
if UI.cardStatus.arena then
UI.cardStatus.arena.Text=farm.arena and"Arena closed, waiting"or"Off"
end
if UI.cardStatus.recovery then
local a={}
if farm.retryDefeat then table.insert(a,"Retry")end
if farm.useRevive then table.insert(a,"Revive Tokens")end
UI.cardStatus.recovery.Text=#a>0 and table.concat(a,", ")or"Off"
end
if UI.cardStatus.rotation then
local a={}
if farm.raidRotate then table.insert(a,"Rotate")end
if farm.raidPowerDiff then table.insert(a,"Power Diff")end
UI.cardStatus.rotation.Text=#a>0 and table.concat(a,", ")or"Off"
end
if UI.cardStatus.session then
local a={}
if farm.battle then table.insert(a,"Battle")end
if farm.afk then table.insert(a,"Anti AFK")end
UI.cardStatus.session.Text=#a>0 and table.concat(a,", ")or"Off"
end
for key,detail in pairs(F.cardDetails) do
local active=false
for _,flag in ipairs(F.cardFlags[key] or {}) do if farm[flag] then active=true break end end
if active and UI.cardStatus[key] then UI.cardStatus[key].Text=detail else F.cardDetails[key]=nil end
end
end
function F.setUpgradeStatus(a)
F.upgradeDetail=a
F.refreshFarmStatus(a)
end
function F.setEquipStatus(a)
F.equipDetail=a
F.refreshFarmStatus(a)
end
function F.getRemote(b)
local a=ReplicatedStorage:FindFirstChild("Remotes")
if not a then
return nil
end
return a:FindFirstChild(b)
end
function F.fireSetting(c,b)
local a=F.getRemote("Setting")
if not a then
return false,"Setting remote missing"
end
local e,d=pcall(function()
a:FireServer(c,b)
end)
return e,d
end
function F.clearStoryRepeatState()
local a=F.adapt and F.adapt() or nil
if a then a.farmStage=nil a.oneStarStage=nil a.oneStarAttempts=0 a.backoffUntil=0 a.backoffStartedAt=0 if a.pending then a.pending.repeatRun=false end end
end
function F.storyLockNote()
return "last story start: "..tostring(farm.lastStoryCaller or "none").." stage "..(farm.lastStoryStage and farm.lastStoryStage>0 and F.stageLabel(farm.lastStoryStage) or "-")..(farm.lastStoryBlocker~="" and " | blocked: "..farm.lastStoryBlocker or "")
end
function F.storyDriverStatus(message)
farm.storyDriverNote=message
F.setCardStatus("story",message)
if F.recommendedStatus then F.recommendedStatus() end
end
function F.lockStoryDriver(reason)
if not farm.recommended and not farm.priority then return false end
farm.storyPlan="Progress"
farm.storyMode=true
farm.storyChapter=0
farm.storyStageSel=0
farm.chapterRun=false
farm.waveFarm=false
farm.retryDefeat=false
if UI.storyModeButton then UI.storyModeButton.Text="   Next" end
if UI.storyPlanButton then UI.storyPlanButton.Text="   Progress" end
if UI.storyChapterButton then UI.storyChapterButton.Text="   Auto" end
if UI.storyStageButton then UI.storyStageButton.Text="   Auto" end
if UI.chapterToggle then UI.chapterToggle.set(false) end
if UI.waveToggle then UI.waveToggle.set(false) end
if UI.retryToggle then UI.retryToggle.set(false) end
F.clearStoryRepeatState()
return true
end
function F.blockStoryStarter(caller,stage)
if not farm.recommended and not farm.priority then return false end
if caller=="frontier-driver" then return false end
farm.lastStoryBlocker=tostring(caller).." tried stage "..tostring(stage or "?").." under Recommended, frontier-driver only"
F.lockStoryDriver(caller)
F.applyRecStoryAuto("blocked alternate starter")
F.refreshFarmStatus("BLOCKED story starter: "..farm.lastStoryBlocker.." | "..F.storyLockNote())
if F.recommendedStatus then F.recommendedStatus() end
return true
end
function F.storyAutoDesired(data)
if not farm.recommended and not farm.priority then return nil end
F.clearStoryRepeatState()
local _,_,_,_,finished=F.storyProgress(data)
if finished then return false end
return true
end
function F.applyRecStoryAuto(reason)
local desired=F.storyAutoDesired(S.getData())
if desired==nil then return nil end
local data=S.getData()
if data and data.storyAuto~=desired and os.clock()-(farm.storyAutoSentAt or -10)>=3 then
local ok,err=F.fireSetting("storyAuto",desired)
farm.storyAutoSentAt=os.clock()
if not ok then F.storyDriverStatus("AUTO NEXT setting failed: "..tostring(err)) end
end
F.lockStoryDriver(reason)
farm.storyAutoNote="Native AUTO NEXT | frontier "..F.stageLabel(F.frontierLock(data)).." | "..F.storyLockNote()
return desired
end
function F.killGameAutos(reason)
local data=S.getData()
local killed={}
local manualOK=farm.manualRaid and not farm.recommended and not farm.priority
if not manualOK then
F.fireSetting("raidAuto",false)
if data and data.raidAuto==true then table.insert(killed,"raidAuto") end
end
if farm.recommended or farm.priority then
local desired=F.applyRecStoryAuto(reason)
if desired==false and data and (data.storyAuto==true or data.storyAuto=="repeat") then table.insert(killed,"storyAuto") end
elseif farm.storyMode==false then
F.fireSetting("storyAuto",false)
if data and (data.storyAuto==true or data.storyAuto=="repeat") then table.insert(killed,"storyAuto") end
end
if #killed>0 then
farm.gameAutoKillNote="killed game "..table.concat(killed,"+").." ("..tostring(reason or "guard")..")"
F.refreshFarmStatus(farm.gameAutoKillNote)
if F.recommendedStatus then F.recommendedStatus() end
end
return killed
end
function F.leaveRaidForStory(reason)
if farm.leftRaidForStory then return false end
local readable,inRaid=F.inRaidNow()
if readable and inRaid then
farm.leftRaidForStory=true
local ok,res=F.invokeRemote("Raid","leave")
farm.recActivity="left raid, story first ("..tostring(reason or "gate closed")..")"
F.refreshFarmStatus("left raid for story: "..(ok and F.shortResult(res) or "leave failed"))
if F.recommendedStatus then F.recommendedStatus() end
return true
end
return false
end
function F.invokeRemote(d,...)
local a=F.getRemote(d)
if not a then
return false,d.." remote missing"
end
local e={...}
local b=select("#",...)
local f,c=pcall(function()
return a:InvokeServer(table.unpack(e,1,b))
end)
return f,c
end

function F.guiVisible(obj)
local cur=obj
while cur and cur~=game do
if cur:IsA("GuiObject") and not cur.Visible then return false end
cur=cur.Parent
end
return true
end
function F.storyResultVisible(kind)
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not pg then return false end
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextLabel") and not (UI.gui and obj:IsDescendantOf(UI.gui)) then
local visible=true
local parent=obj
while parent and parent~=pg do
if (parent:IsA("GuiObject") and not parent.Visible) or (parent:IsA("ScreenGui") and not parent.Enabled) then visible=false break end
parent=parent.Parent
end
if visible then
local text=string.upper(obj.Text or "")
local match=kind=="clear" and (string.find(text,"STAGE CLEAR",1,true) or text=="VICTORY" or string.find(text,"STAGE COMPLETE",1,true) or string.find(text,"YOU WIN",1,true))
or kind=="defeat" and (string.find(text,"TEAM FELL",1,true) or text=="DEFEAT" or string.find(text,"YOU DIED",1,true))
if match then return true,obj:GetFullName() end
end
end
end
return false
end
function F.storyBattleActive(data,forceFresh)
if not forceFresh and F.storyBattleCache and os.clock()-(F.storyBattleCache.at or 0)<1.5 then
return F.storyBattleCache.active,F.storyBattleCache.evidence
end
if F.storyResultVisible("clear") or F.storyResultVisible("defeat") then
F.storyBattleCache={at=os.clock(),active=false,evidence="result screen"}
return false,"result screen"
end
local active,evidence=false,""
pcall(function()
local sui=ReplicatedStorage:FindFirstChild("Client") and ReplicatedStorage.Client:FindFirstChild("StoryUI")
if sui then
local ok,mod=pcall(require,sui)
if ok and type(mod)=="table"then
for _,fn in ipairs({"InStory","IsInStory"})do
if type(mod[fn])=="function"then
local ok2,v=pcall(mod[fn])
if ok2 and v==true then active=true evidence="StoryUI."..fn break end
end
end
end
end
end)
if not active and type(data)=="table"then
if data.inStory==true or data.storyActive==true or data.inStoryBattle==true then
active=true evidence="data story flag"
end
end
F.storyBattleCache={at=os.clock(),active=active,evidence=evidence}
return active,evidence
end
function F.waveModeState(data,forceFresh)
if not forceFresh and F.waveCache and os.clock()-(F.waveCache.at or 0)<2 then
return F.waveCache.active,F.waveCache.waveNum,F.waveCache.evidence
end
local waveNum=data and tonumber(data.wave) or nil
local evidence=""
if data then
if data.waveActive==true or data.inWave==true or data.infinityActive==true or data.inInfinity==true then
evidence="data wave flag"
end
for _,key in ipairs({"mode","battleMode","currentMode","activity","state"}) do
local v=data[key]
if type(v)=="string" then
local low=string.lower(v)
if string.find(low,"infinity",1,true) or string.find(low,"wave",1,true) then evidence="data "..key.."="..v end
end
end
end
local sawWave,sawBest,sawBossIn,sawInfinity=false,false,false,false
pcall(function()
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not pg then return end
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextLabel") and F.guiVisible(obj) and not (UI.gui and obj:IsDescendantOf(UI.gui)) then
local txt=string.upper(obj.Text or "")
local n=string.match(txt,"^%s*WAVE%s+(%d+)")
if n then sawWave=true waveNum=tonumber(n) or waveNum end
if string.find(txt,"BEST",1,true) and string.match(txt,"%d+") then sawBest=true end
if string.find(txt,"BOSS IN",1,true) then sawBossIn=true end
if string.find(txt,"INFINITY",1,true) then sawInfinity=true end
end
end
end)
local active=evidence~="" or sawInfinity or (sawWave and (sawBest or sawBossIn))
if active and evidence=="" then
evidence=sawInfinity and "Infinity HUD" or "Wave HUD"
end
F.waveCache={at=os.clock(),active=active,waveNum=waveNum,evidence=evidence}
return active,waveNum,evidence
end
function F.clickGameLeaveButton()
local clicked=false
local wanted={leave=true,exit=true,quit=true,["give up"]=true,["leave battle"]=true,["leave wave"]=true,["exit wave"]=true,["leave infinity"]=true,["exit infinity"]=true,["back to lobby"]=true,["return to lobby"]=true,lobby=true}
pcall(function()
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not pg then return end
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextButton") and F.guiVisible(obj) and not (UI.gui and obj:IsDescendantOf(UI.gui)) then
local txt=string.lower(string.gsub(obj.Text or "","^%s*(.-)%s*$","%1"))
local name=string.lower(obj.Name or "")
if wanted[txt] or string.find(name,"leavewave",1,true) or string.find(name,"exitwave",1,true) or string.find(name,"leaveinfinity",1,true) then
if type(firesignal)=="function" then firesignal(obj.MouseButton1Click) clicked=true
elseif type(getconnections)=="function" then
for _,c in ipairs(getconnections(obj.MouseButton1Click)) do pcall(function() c:Fire() end) clicked=true end
end
if clicked then break end
end
end
end
end)
return clicked
end
function F.setWaveNote(msg)
farm.waveNote=msg
farm.waveNoteAt=os.clock()
farm.recActivity=msg
F.setCardStatus("wave",msg)
F.refreshFarmStatus(msg)
if F.recommendedStatus then F.recommendedStatus() end
end
function F.leaveWaveForStory(reason,force)
if farm.waveFarm then
F.setWaveNote("Infinity Wave kept: manual Wave Farming toggle is ON")
return false,"manual wave"
end
if not farm.recommended and not farm.priority then return false,"not recommended" end
local data=S.getData()
local inStory,storyEv=F.storyBattleActive(data,true)
if inStory then
return false,"story battle active ("..tostring(storyEv)..")"
end
local active,waveNum,evidence=F.waveModeState(data)
if not active then return false,"no wave" end
if not force and os.clock()-(farm.waveExitAt or 0)<20 then
return false,"wave exit throttled"
end
farm.waveExitAt=os.clock()
farm.waveExitTries=(farm.waveExitTries or 0)+1
local label="Infinity Wave"..(waveNum and (" "..waveNum) or "")
F.setWaveNote("Leaving "..label.." to start Story ("..tostring(reason or "Story First")..", "..evidence..")")
local attempts={}
local function tryRemote(name,action)
if F.getRemote(name) then
local ok,res=F.invokeRemote(name,action)
table.insert(attempts,name.." "..action.." "..(ok and F.shortResult(res) or "failed"))
task.wait(0.6)
end
end
tryRemote("Story","leave")
local still=F.waveModeState(S.getData(),true)
if still then tryRemote("Wave","leave") end
still=F.waveModeState(S.getData(),true)
if still then tryRemote("Battle","leave") end
still=F.waveModeState(S.getData(),true)
if still and F.clickGameLeaveButton() then
table.insert(attempts,"GUI leave button")
task.wait(0.8)
end
local afterActive,afterWave=F.waveModeState(S.getData(),true)
if afterActive then
F.setWaveNote("Still in Infinity Wave"..(afterWave and (" "..afterWave) or "")..", Story blocked, exit tried: "..table.concat(attempts,", ")..". Retrying soon")
return true,"still wave"
end
farm.storyBlockSince=0
farm.storyBlockKey=""
F.setWaveNote("Left "..label..", starting Story now")
return true,"left wave"
end
function F.nonStoryBlocker(data)
local waveActive,waveNum,evidence=F.waveModeState(data)
if waveActive then return "Infinity Wave"..(waveNum and (" "..waveNum) or ""),"wave",evidence end
local readable,inRaid=F.inRaidNow()
if readable and inRaid then return "Raid battle","raid","RaidUI.InRaid" end
return nil,nil,nil
end
function F.handleStoryBlocker(data,ready,secretOn)
if farm.storyNativeOwned then return nil end
if secretOn or ready then
farm.storyBlockSince=0
farm.storyBlockKey=""
return nil
end
if not farm.recommended and not farm.priority then return nil end
if farm.waveFarm then
local wa,wn=F.waveModeState(data)
if wa and os.clock()-(farm.waveNoteAt or 0)>60 then F.setWaveNote("Infinity Wave"..(wn and (" "..wn) or "").." kept: manual Wave Farming toggle is ON, Story will not force exit") end
return nil
end
local pending=F.adapt().pending
local blocker,kind,evidence=F.nonStoryBlocker(data)
if not blocker then
farm.storyBlockSince=0
farm.storyBlockKey=""
return nil
end
local now=os.clock()
if farm.storyBlockKey~=kind or farm.storyBlockSince==0 then
farm.storyBlockKey=kind
farm.storyBlockSince=now
end
local blockedFor=math.floor(now-farm.storyBlockSince)
if pending and pending.mode=="Story" then
local pendingFor=now-(pending.at or now)
if kind=="wave" and pendingFor<15 then
F.setWaveNote(blocker.." still showing, checking Story transition ("..math.floor(pendingFor).."s)")
return "waiting"
end
if kind=="wave" and pendingFor>=15 then
F.adaptCheck(data)
F.setWaveNote("Story battle pending "..math.floor(pendingFor).."s, frontier-driver will not restart same stage | "..F.storyLockNote())
return "waiting"
end
end
if pending and pending.mode~="Story" then
if blockedFor>=60 and now-(farm.storyBlockLeaveAt or 0)>=60 then
farm.storyBlockLeaveAt=now
if kind=="wave" then if F.resolveCrestPrompt then F.resolveCrestPrompt("Story blocked check",true) end
elseif kind=="raid" then F.leaveRaidForStory("non-Story battle blocked Story 60s") end
F.setWaveNote(blocker.." blocked Story for "..blockedFor.."s, leave attempted once")
return "blocked"
end
F.setWaveNote(blocker.." is active, Story waiting ("..blockedFor.."s, "..tostring(evidence)..")")
return "blocked"
end
if kind=="wave" then
farm.storyBlockSince=0
farm.storyBlockKey=""
return nil
end
if kind=="raid" then
F.leaveRaidForStory("Story First")
F.setWaveNote("Raid battle blocked Story, leaving raid to start Story")
return "blocked"
end
return nil
end
function F.waitWhile(c,a)
local b=0
while S.alive and farm[a]and b<c do
task.wait(1)
b=b+1
end
return S.alive and farm[a]
end
function F.claimAll()
local a={"all","daily","group","bonus","offline"}
local b=0
for _,c in ipairs(a)do
local d=F.invokeRemote("Claim",c)
if d then
b=b+1
end
task.wait(0.4+math.random()*0.6)
end
return b
end
function F.startClaimLoop()
if F.farmLoops.claim then
return
end
F.farmLoops.claim=true
task.spawn(function()
while S.alive and farm.claim do
local a=F.claimAll()
F.refreshFarmStatus("claimed "..a.." checks")
if not F.waitWhile(math.random(45,90),"claim")then
break
end
end
F.farmLoops.claim=false
end)
end
function F.startHatchLoop()
if F.farmLoops.hatch then
return
end
F.farmLoops.hatch=true
task.spawn(function()
while S.alive and farm.hatch do
if F.bagFullActive and F.bagFullActive() then
F.refreshFarmStatus("hatch paused, bag full: "..tostring(farm.bagFullReason))
if not F.waitWhile(30,"hatch") then break end
else
local d=S.getData()
local b=false
if d then
local f,a=pcall(function()
return require(ReplicatedStorage.Client.PetsUI)
end)
if f and type(a)=="table"then
local g=tonumber(d.petEggs)or 0
if g>0 and type(a.Hatch)=="function"then
local c=math.min(10,g)
local e=pcall(a.Hatch,c)
if e then
b=true
F.refreshFarmStatus("hatched "..c.." pet eggs")
end
end
local c=tonumber(d.beastEggs)or 0
if c>0 and type(a.HatchBeast)=="function"then
local e=math.min(10,c)
local h=pcall(a.HatchBeast,e)
if h then
b=true
F.refreshFarmStatus("hatched "..e.." beast eggs")
end
end
end
end
if not b then
F.refreshFarmStatus("no eggs to hatch")
end
end
if not F.waitWhile(math.random(20,40),"hatch")then
break
end
end
F.farmLoops.hatch=false
end)
end
function F.startAfkLoop()
if F.farmLoops.afk then
return
end
F.farmLoops.afk=true
task.spawn(function()
local a=game:GetService("VirtualUser")
while S.alive and farm.afk do
pcall(function()
a:CaptureController()
a:ClickButton2(Vector2.new())
end)
if not F.waitWhile(math.random(50,70),"afk")then
break
end
end
F.farmLoops.afk=false
end)
end

function F.ramenModule()
local ok,mod=pcall(function()return require(ReplicatedStorage.Shared.Ramen)end)
if ok and type(mod)=="table" then return mod end
return nil
end
function F.taiyakiStock(data)
local ramen=F.ramenModule()
if ramen and type(ramen.Food)=="function" then
local ok,v=pcall(ramen.Food,data,"taiyaki")
if ok and tonumber(v) then return tonumber(v) end
local ok2,v2=pcall(ramen.Food,"taiyaki",data)
if ok2 and tonumber(v2) then return tonumber(v2) end
end
if data and type(data.foods)=="table" then return tonumber(data.foods.taiyaki) or 0 end
return 0
end
function F.taiyakiNow(data)
local ramen=F.ramenModule()
local id,timeLeft=nil,nil
local function parse(a,b,c)
if type(a)=="table" then
id=a.id or a.foodId or a.mealId or a.food or a.meal or a.name
timeLeft=tonumber(a.timeLeft or a.left or a.remaining or a.secs or a.seconds or a.time or a.duration)
if type(id)=="table" then id=id.id or id.name end
elseif type(a)=="string" then id=a timeLeft=tonumber(b)
elseif tonumber(a) then timeLeft=tonumber(a) if type(b)=="string" then id=b elseif type(b)=="table" then id=b.id or b.name end end
if not timeLeft and tonumber(c) then timeLeft=tonumber(c) end
end
if ramen and type(ramen.Now)=="function" then
local ok,a,b,c=pcall(ramen.Now,data)
if ok then parse(a,b,c) end
if not id and not timeLeft then local ok2,a2,b2,c2=pcall(ramen.Now) if ok2 then parse(a2,b2,c2) end end
end
if data and (not id or not timeLeft) then
for _,k in ipairs({"food","eating","meal","currentFood","foodId","mealId","activeFood"}) do
local v=data[k]
if not id and type(v)=="string" then id=v elseif not id and type(v)=="table" then parse(v) end
end
for _,k in ipairs({"foodTime","foodLeft","foodTimeLeft","mealTime","eatingTime","buffTime"}) do
if not timeLeft and tonumber(data[k]) then timeLeft=tonumber(data[k]) end
end
end
if type(id)=="string" then id=string.lower(id) end
return id,timeLeft
end
function F.taiyakiMeal()
local ramen=F.ramenModule()
if ramen and type(ramen.MealById)=="table" then return ramen.MealById.taiyaki,ramen end
if ramen and type(ramen.Meals)=="table" then
for k,v in pairs(ramen.Meals) do if k=="taiyaki" or (type(v)=="table" and (v.id=="taiyaki" or string.lower(tostring(v.name or ""))=="taiyaki")) then return v,ramen end end
end
return nil,ramen
end
function F.taiyakiMissing(data)
local meal=F.taiyakiMeal()
local missing={}
if type(meal)~="table" then return missing end
local recipe=meal.ingredients or meal.cost or meal.costs or meal.needs or meal.recipe or meal.items
if type(recipe)~="table" then return missing end
local ingr=(data and type(data.ingr)=="table") and data.ingr or {}
for k,v in pairs(recipe) do
local id,count=nil,nil
if type(v)=="table" then id=v.id or v.ingredient or v.name count=tonumber(v.count or v.amount or v.qty or v.n) or 1
elseif type(k)=="string" then id=k count=tonumber(v) or 1 end
if id then
local have=tonumber(ingr[id]) or 0
if have<count then table.insert(missing,id.." "..have.."/"..count) end
end
end
table.sort(missing)
return missing
end
function F.taiyakiCanCook(data)
local meal,ramen=F.taiyakiMeal()
if not ramen then return false,0 end
local maxCook=nil
if type(ramen.MaxCook)=="function" then
for _,args in ipairs({{data,"taiyaki"},{"taiyaki",data},{data,meal},{meal,data}}) do
local ok,v=pcall(ramen.MaxCook,table.unpack(args))
if ok and tonumber(v) then maxCook=tonumber(v) break end
end
end
if type(ramen.CanCook)=="function" then
for _,args in ipairs({{data,"taiyaki"},{"taiyaki",data},{data,meal},{meal,data}}) do
local ok,v,v2=pcall(ramen.CanCook,table.unpack(args))
if ok and type(v)=="boolean" then return v,maxCook or (v and 5 or 0) end
if ok and tonumber(v) then return tonumber(v)>0,maxCook or tonumber(v) end
if ok and type(v2)=="boolean" then return v2,maxCook or 0 end
end
end
if maxCook then return maxCook>0,maxCook end
local missing=F.taiyakiMissing(data)
return #missing==0,5
end
function F.taiyakiTimeText(secs)
if not secs then return "unknown" end
secs=math.max(0,math.floor(secs))
return string.format("%dh %02dm",math.floor(secs/3600),math.floor((secs%3600)/60))
end
function F.taiyakiStatus(msg)
farm.taiyakiNote=msg
F.setCardStatus("taiyaki",msg)
end
function F.taiyakiCookNow()
local data=S.getData()
if not data then F.taiyakiStatus("Taiyaki: data not loaded") return false end
local stock=F.taiyakiStock(data)
local need=math.max(0,5-stock)
if need==0 then
local _,left=F.taiyakiNow(data)
F.taiyakiStatus("Taiyaki stock "..stock..", buff "..F.taiyakiTimeText(left).." left, cooked this session "..farm.taiyakiCooked)
return true
end
local can,maxCook=F.taiyakiCanCook(data)
if not can or (maxCook and maxCook<=0) then
local missing=F.taiyakiMissing(data)
F.taiyakiStatus("Taiyaki stock "..stock..", cannot cook, missing "..(#missing>0 and table.concat(missing,", ") or "ingredients")..", cooked this session "..farm.taiyakiCooked)
return false
end
local count=need
if maxCook and maxCook>0 then count=math.min(count,math.floor(maxCook)) end
local ok,res=F.invokeRemote("Ramen","cook","taiyaki",count)
task.wait(0.6)
local after=S.getData() or data
local newStock=F.taiyakiStock(after)
local cooked=math.max(0,newStock-stock)
if cooked>0 then farm.taiyakiCooked=farm.taiyakiCooked+cooked end
local _,left=F.taiyakiNow(after)
if ok and cooked>0 then
F.taiyakiStatus("Cooked "..cooked.." Taiyaki, stock "..newStock..", buff "..F.taiyakiTimeText(left).." left, cooked this session "..farm.taiyakiCooked)
return true
end
local missing=F.taiyakiMissing(after)
F.taiyakiStatus("Taiyaki cook rejected: "..F.shortResult(res)..", stock "..newStock..(#missing>0 and (", missing "..table.concat(missing,", ")) or ""))
return false
end
function F.taiyakiEatNow(force)
local data=S.getData()
if not data then F.taiyakiStatus("Taiyaki: data not loaded") return false end
local id,left=F.taiyakiNow(data)
local isTaiyaki=id and string.find(id,"taiyaki",1,true)
if id and not isTaiyaki and left and left>0 then
F.taiyakiStatus("Other food active ("..tostring(id)..", "..F.taiyakiTimeText(left).." left), not replacing it, Taiyaki stock "..F.taiyakiStock(data))
return false
end
local ramen=F.ramenModule()
local duration=(ramen and tonumber(ramen.Duration)) or 3600
local maxTime=(ramen and tonumber(ramen.MaxTime)) or duration*5
local current=(isTaiyaki and left) or 0
if not force and current>=4*3600 then
F.taiyakiStatus("Taiyaki buff "..F.taiyakiTimeText(current).." left, stock "..F.taiyakiStock(data)..", cooked this session "..farm.taiyakiCooked)
return true
end
local stock=F.taiyakiStock(data)
if stock<=0 then F.taiyakiCookNow() data=S.getData() or data stock=F.taiyakiStock(data) end
if stock<=0 then
F.taiyakiStatus("No Taiyaki stock to eat, buff "..F.taiyakiTimeText(current).." left")
return false
end
local count=math.ceil(math.max(0,maxTime-current)/duration)
count=math.max(1,math.min(count,stock,5))
local ok,res=F.invokeRemote("Ramen","eat","taiyaki",count)
task.wait(0.6)
local after=S.getData() or data
local newId,newLeft=F.taiyakiNow(after)
if ok then
F.taiyakiStatus("Ate "..count.." Taiyaki, buff "..F.taiyakiTimeText(newLeft or math.min(maxTime,current+count*duration)).." left, stock "..F.taiyakiStock(after)..", cooked this session "..farm.taiyakiCooked)
return true
end
F.taiyakiStatus("Taiyaki eat rejected: "..F.shortResult(res)..", stock "..F.taiyakiStock(after))
return false
end
function F.taiyakiCheck()
F.taiyakiCookNow()
F.taiyakiEatNow(false)
F.taiyakiCookNow()
end
function F.startTaiyakiLoop()
if F.farmLoops.taiyaki then return end
F.farmLoops.taiyaki=true
task.spawn(function()
while S.alive and farm.taiyaki do
F.featureCall("taiyaki",F.taiyakiCheck)
if not F.waitWhile(math.random(120,300),"taiyaki") then break end
end
F.farmLoops.taiyaki=false
end)
end
function F.shortResult(a)
if a==nil then
return"no reply"
end
if type(a)=="table"then
if type(a.msg)=="string"then
return a.msg:sub(1,60)
end
local b=0
for _ in pairs(a)do
b=b+1
end
return"table "..b.." entries"
end
return tostring(a):sub(1,60)
end
function F.raidBossList()
local a={"raid_gun"}
pcall(function()
local b=require(ReplicatedStorage.Shared.Raid)
if type(b.List)=="table"and#b.List>0 then
a={}
for _,c in ipairs(b.List)do
if type(c)=="string"then
table.insert(a,c)
end
end
if#a==0 then
a={"raid_gun"}
end
elseif type(b.BossKey)=="string"then
a={b.BossKey}
end
end)
return a
end
function F.inRaidNow()
local a,c=false,false
pcall(function()
local b=require(ReplicatedStorage.Client.RaidUI)
if type(b.InRaid)=="function"then
c=b.InRaid()==true
a=true
end
end)
return a,c
end
function F.startRaidOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before raid start",true) end
local gateOpen,gateReason=F.raidGateOpen()
if not gateOpen then
F.killGameAutos("raid gate closed")
farm.recActivity="Raid locked: "..gateReason
F.refreshFarmStatus("recommended bootstrap, raid locked: "..gateReason)
if F.recommendedStatus then F.recommendedStatus() end
return false,false
end
local adaptive=farm.recommended or farm.priority
if adaptive then
local rd=S.getData()
local boss,diff,ok,why=F.adaptRaidTarget(rd)
if not ok then
farm.recActivity=why
F.refreshFarmStatus("adaptive: "..why)
return false,false
end
farm.raidBoss=boss
farm.raidDiff=diff
F.adapt().reason=why
if UI.farmUiRefs.raidBossButton then UI.farmUiRefs.raidBossButton.Text="   "..boss end
if UI.farmUiRefs.raidDiffButton then UI.farmUiRefs.raidDiffButton.Text="   "..(F.raidDiffNames and F.raidDiffNames[diff] or diff) end
F.adaptBegin("Raid",boss,diff,rd)
farm.recActivity=F.adaptStatusText(rd)
end
if not adaptive and farm.raidRotate then
local a=F.raidBossList()
farm.raidBossIndex=farm.raidBossIndex%#a+1
farm.raidBoss=a[farm.raidBossIndex]
if UI.farmUiRefs.raidBossButton then
UI.farmUiRefs.raidBossButton.Text="   "..farm.raidBoss
end
end
if not adaptive and farm.raidPowerDiff then
local c=S.getData()
local b=F.rankedHeroes(c)
local a=0
for i=1,math.min(F.teamSize(c),#b)do
a=a+(b[i].power or 0)
end
if a>=20000 then
farm.raidDiff=3
elseif a>=5000 then
farm.raidDiff=2
else
farm.raidDiff=1
end
if UI.farmUiRefs.raidDiffButton then
local d={"NORMAL","NIGHTMARE","ABYSS"}
UI.farmUiRefs.raidDiffButton.Text="   "..d[farm.raidDiff]
end
end
F.farmLastRaidAttempt=os.clock()
local c,a=F.invokeRemote("Raid","create",farm.raidDiff,farm.raidBoss)
F.refreshFarmStatus("raid create "..farm.raidBoss.." diff "..farm.raidDiff
..": "..(c and F.shortResult(a)or("failed "..F.shortResult(a))))
task.wait(1.5+math.random()*1.5)
local gate2,reason2=F.raidGateOpen()
if not gate2 then
F.killGameAutos("raid gate closed before start")
F.invokeRemote("Raid","leave")
farm.recActivity="Raid blocked before start: "..reason2
F.refreshFarmStatus("raid blocked, story first: "..reason2)
if F.recommendedStatus then F.recommendedStatus() end
return false,false
end
local d,b=F.invokeRemote("Raid","start")
if d then
F.refreshFarmStatus("raid start sent: "..F.shortResult(b))
else
F.refreshFarmStatus("raid start failed: "..F.shortResult(b))
end
return c,d
end
function F.startRaidLoop()
if F.farmLoops.raid then
return
end
F.farmLoops.raid=true
task.spawn(function()
while S.alive and farm.raid do
local d,b=F.inRaidNow()
local a=os.clock()-F.farmLastRaidAttempt
local c=45
if d and not b and F.farmLastRaidAttempt>0 then
c=20
end
if b then
F.refreshFarmStatus("raid in progress")
elseif farm.recommended and not F.raidGateOpen() then
local _,gr=F.raidGateOpen()
F.refreshFarmStatus("story first, raid locked ("..gr..")")
elseif farm.priority then
elseif a>=c then
F.startRaidOnce()
end
if not F.waitWhile(math.random(15,30),"raid")then
break
end
end
F.farmLoops.raid=false
end)
end
function F.bannerList()
local b={{id=nil,name="Standard"}}
pcall(function()
local c=require(ReplicatedStorage.Shared.Defs)
if type(c.Banners)=="table"then
for _,a in ipairs(c.Banners)do
if type(a)=="table"and type(a.id)=="string"then
table.insert(b,{id=a.id,name=tostring(a.name or a.id)})
end
end
end
end)
return b
end
function F.summonResultNote(a)
if type(a)~="table"then
return F.shortResult(a)
end
if type(a.msg)=="string"then
return a.msg:sub(1,60)
end
local c,d=0,0
local function f(g,e)
if e>3 then
return
end
for _,b in pairs(g)do
if type(b)=="table"then
if type(b.rarity)=="number"then
c=c+1
if b.rarity>d then
d=b.rarity
end
end
if b.secret==true then
d=math.max(d,99)
end
f(b,e+1)
end
end
end
f(a,1)
if c>0 then
if d>=99 then
return c.." results, SECRET in results"
end
return c.." results, best rarity "..d
end
return F.shortResult(a)
end
function F.startSummonLoop()
if F.farmLoops.summon then
return
end
F.farmLoops.summon=true
task.spawn(function()
F.fireSetting("opt",{"skipSummon",true})
F.fireSetting("opt",{"hideSummon",true})
local b=0
while S.alive and farm.summon do
local j=S.getData()
local f=j and tonumber(j.gems)or nil
if F.bagFullActive and F.bagFullActive() then
F.refreshFarmStatus("summon paused, bag full: "..tostring(farm.bagFullReason))
if not F.waitWhile(30,"summon") then break end
elseif not f then
F.refreshFarmStatus("summon waiting for data")
if not F.waitWhile(10,"summon")then
break
end
elseif f<5000+farm.gemFloor then
if farm.recommended then
F.refreshFarmStatus("recommended: raid loop, gems "..f.." of 5000, summon spending active when ready")
if not F.waitWhile(45,"summon")then
break
end
else
farm.summon=false
if UI.summonToggle then
UI.summonToggle.set(false)
end
F.refreshFarmStatus("summon stopped, gems "..f
.." below "..(5000+farm.gemFloor))
break
end
elseif farm.recommended and not select(5,F.recPhase(j)) and F.recHasLegendaryCarry(j) then
F.refreshFarmStatus("bootstrap: saving gems, Legendary carry owned, raid locked until ready")
if not F.waitWhile(45,"summon")then
break
end
else
local d=F.bannerList()
local e=d[math.min(farm.bannerIndex,#d)]or d[1]
local c,g=nil,nil
pcall(function()
local a=require(ReplicatedStorage.Client.BannerUI)
if e.id==nil and type(a.FeaturedNow)=="function"then
c=a.FeaturedNow()
end
if type(a.TierId)=="function"then
g=a.TierId()
end
end)
local m,h=F.invokeRemote("Roll",50,e.id,nil,c,g)
if m then
b=0
farm.summonPulls=farm.summonPulls+1
local i=S.getData()
local l=i and tonumber(i.gems)or f-5000
F.refreshFarmStatus("summon x50 #"..farm.summonPulls.." "
..e.name..", gems left "..tostring(l)
..", "..F.summonResultNote(h))
local a=nil
pcall(function()
local k=require(ReplicatedStorage.Shared.Defs)
if type(k.SummonWait)=="function"then
a=tonumber(k.SummonWait(50))
end
end)
if not a or a<1 or a>120 then
a=math.random(10,15)
end
if not F.waitWhile(a+2+math.random()*3,"summon")then
break
end
else
b=b+1
F.refreshFarmStatus("summon failed ("..b.."/3): "
..F.shortResult(h))
if b>=3 then
farm.summon=false
if UI.summonToggle then
UI.summonToggle.set(false)
end
F.refreshFarmStatus("summon stopped after 3 errors")
break
end
if not F.waitWhile(math.random(30,60),"summon")then
break
end
end
end
end
F.farmLoops.summon=false
end)
end
UI.bestHeroToggle,UI.bestPetToggle,UI.bestGearToggle=nil,nil,nil
UI.level80Toggle,UI.dupe5Toggle,UI.gear5Toggle=nil,nil,nil
F.farmBusy={}
function F.requireModule(b)
local a=ReplicatedStorage
for c in string.gmatch(b,"[^%.]+")do
a=a and a:FindFirstChild(c)
end
if not a then
return nil
end
local d,c=pcall(require,a)
if d and type(c)=="table"then
return c
end
return nil
end
function F.responseReason(a)
if a==nil then return "no reply" end
if type(a)=="table" then
local parts={}
if a.ok~=nil then table.insert(parts,"ok="..tostring(a.ok)) end
for _,k in ipairs({"msg","message","error","reason","code","err"}) do
local v=a[k]
if v~=nil and tostring(v)~="" then table.insert(parts,k.."="..tostring(v):sub(1,120)) end
end
if #parts>0 then return table.concat(parts,", ") end
local n=0
for _ in pairs(a) do n=n+1 end
return "table "..n.." entries, no ok/msg fields"
end
return tostring(a):sub(1,120)
end
function F.responseState(b,a)
if not b then
return false,F.responseReason(a)
end
if type(a)=="table"then
if a.ok==false then
return false,F.responseReason(a)
end
if (type(a.msg)=="string" or type(a.message)=="string" or type(a.error)=="string") and a.ok~=true then
return false,F.responseReason(a)
end
end
return true,F.responseReason(a)
end
function F.isBagFullText(t)
local low=string.lower(tostring(t or ""))
return string.find(low,"bag full",1,true) or string.find(low,"bag is full",1,true) or string.find(low,"inventory full",1,true) or string.find(low,"storage full",1,true) or string.find(low,"bagcheck",1,true) or string.find(low,"not enough space",1,true) or string.find(low,"no space",1,true)
end
function F.markBagFull(reason)
farm.bagFullUntil=os.clock()+300
farm.bagFullReason=tostring(reason or "bag full")
local msg="BAG FULL: "..farm.bagFullReason..", summon and hatch paused 5 min, clear bag space"
farm.recActivity=msg
F.refreshFarmStatus(msg)
F.setCardStatus("story",msg)
if F.recommendedStatus then F.recommendedStatus() end
return msg
end
function F.bagFullActive()
return os.clock()<(farm.bagFullUntil or 0)
end
function F.heroLevel(a,b)
if a and type(a.lv)=="table"then
return tonumber(a.lv[b])or 1
end
return 1
end
function F.heroStars(a,b)
if a and type(a.dupes)=="table"then
return tonumber(a.dupes[b])or 0
end
return 0
end
F.roleKeywords={
tank={"phantomknight","phantom knight","purewhite","pure-white","thousandblades","thousand blades","guardianoverseer","guardian overseer","shieldhero","shield hero","dragonsaint","dragon saint","wrathshield","wrath shield","unbreakable"},
healer={"gangstar","silverprincess","silver princess","goddess","bankai","requiem","rejection","hairpin","healer","doctor","surgeon","medic","priest"},
support={"scientist","kingdomofscience","kingdom of science","whitehawk","white hawk","wingofdarkness","wing of darkness","dragonscurse","dragon's curse","sleighbeggy"},
}
function F.heroRole(heroId)
local Defs=F.requireModule("Shared.Defs")
local name=tostring(heroId)
local rarity=0
local found=nil
pcall(function()
local def=Defs and type(Defs.Chars)=="table" and Defs.Chars[heroId] or nil
if type(def)=="table" then
name=tostring(def.name or name)
if F.rarityValue then rarity=F.rarityValue(def.rarity or def.r) end
for _,field in ipairs({"role","class","type","job","position","kind"}) do
local v=def[field]
if type(v)=="string" then
local lv=string.lower(v)
if string.find(lv,"tank",1,true) then found="tank" break end
if string.find(lv,"heal",1,true) then found="healer" break end
if string.find(lv,"support",1,true) then found="support" break end
if string.find(lv,"dps",1,true) or string.find(lv,"damage",1,true) or string.find(lv,"fighter",1,true) or string.find(lv,"ranged",1,true) then found="dps" break end
end
end
end
end)
if found then return found,name,rarity end
local hay=string.lower(tostring(heroId).." "..name)
for _,role in ipairs({"tank","healer","support"}) do
for _,kw in ipairs(F.roleKeywords[role]) do
if string.find(hay,kw,1,true) then return role,name,rarity end
end
end
return "dps",name,rarity
end
function F.teamPower(data)
local total=0
if data and type(data.team)=="table" then
local ranked=F.rankedHeroes(data)
local byId={}
for _,h in ipairs(ranked) do byId[h.id]=h.power end
for _,id in ipairs(data.team) do total=total+(byId[id] or 0) end
end
return total
end
function F.storyProgress(data)
local cap=F.storyCap and F.storyCap() or 65
local done,nextStage=0,cap
local stars={}
if data and type(data.story)=="table" then
for k,v in pairs(data.story) do
local n=tonumber(k)
if n then stars[n]=tonumber(v) or 0 end
end
end
local highest=0
for i=1,cap do
if (stars[i] or 0)>0 then done=done+1 highest=i end
end
if highest>=cap then
nextStage=cap
for i=1,cap do if (stars[i] or 0)==0 then nextStage=i break end end
else
nextStage=highest+1
end
if done>=cap then nextStage=cap end
local pct=cap>0 and math.floor(done/cap*100+0.5) or 100
return done,cap,pct,nextStage,done>=cap,stars
end
function F.stageLabel(stage)
local per=F.perChapter and F.perChapter() or 5
local ch=math.floor((stage-1)/per)+1
local st=(stage-1)%per+1
return ch.."-"..st
end
function F.storyStarsAt(data,stage,diff)
local t=nil
if data then
if diff==4 then t=data.storyAbyss
elseif diff==3 then t=data.storyNight
elseif diff==2 then t=data.storyHard
else t=data.story end
end
if type(t)=="table" then return tonumber(t[stage]) or tonumber(t[tostring(stage)]) or 0 end
return 0
end
F.raidBossOrder={"raid_gun","rb_golem","rb_twin"}
F.raidBossNames={raid_gun="Arsenal Horror",rb_golem="Siege Golem",rb_twin="Twin Devils"}
function F.adaptRaidBosses()
local list={}
local seen={}
for _,id in ipairs(F.raidBossOrder) do seen[id]=true table.insert(list,id) end
for _,id in ipairs(F.raidBossList()) do
if not seen[id] then seen[id]=true table.insert(list,id) end
end
return list
end
function F.adapt()
if not farm.adapt then
farm.adapt={storyDiff=1,raidBossIdx=1,raidDiff=1,wins=0,deaths=0,storyWins=0,storyDeaths=0,raidWinsAt=0,raidDeaths=0,easyWins=0,farmStage=nil,oneStarStage=nil,oneStarAttempts=0,backoff={},backoffUntil=0,backoffStartedAt=0,clearLatch=false,frontierLock=0,deathStage=nil,deathAt=0,deathWhy="",lastWon=false,pending=nil,mode="Story",target="stage 1",diff=1,reason="story first",powerAtFail=0,hardKey=nil,lastClearSecs=0,lastClearStage=nil,lastClearAt=0}
end
return farm.adapt
end
function F.frontierLock(data)
local a=F.adapt()
local done,cap,pct,nextStage,finished=F.storyProgress(data)
local cand=finished and cap or nextStage
if cand>(a.frontierLock or 0) then a.frontierLock=cand end
if (a.frontierLock or 0)<1 then a.frontierLock=1 end
if a.frontierLock>cap then a.frontierLock=cap end
return a.frontierLock
end
function F.adaptKey(mode,target,diff)
return mode..":"..tostring(target)..":"..tostring(diff)
end
function F.adaptBackedOff(key)
local a=F.adapt()
local untilT=a.backoff[key] or 0
return os.clock()<untilT,math.max(0,math.ceil(untilT-os.clock()))
end
function F.teamFellVisible()
local fell=false
pcall(function()
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if pg then
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextLabel") and obj.Visible then
local t=string.upper(obj.Text or "")
if string.find(t,"YOUR TEAM FELL",1,true) or string.find(t,"TEAM FELL",1,true) or t=="DEFEAT" or string.find(t,"YOU DIED",1,true) then
fell=true
break
end
end
end
end
end)
return fell
end
function F.stageClearVisible()
local clear=false
pcall(function()
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if pg then
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextLabel") and obj.Visible then
local t=string.upper(obj.Text or "")
if string.find(t,"STAGE CLEAR",1,true) or t=="VICTORY" or string.find(t,"STAGE COMPLETE",1,true) or string.find(t,"YOU WIN",1,true) then clear=true break end
end
end
end
end)
return clear
end
function F.backoffLeft()
local a=F.adapt()
if not a.farmStage or not a.backoffStartedAt or a.backoffStartedAt<=0 then return 0 end
return math.max(0,math.ceil(600-(os.clock()-a.backoffStartedAt)))
end
function F.backoffExpired()
local a=F.adapt()
return a.farmStage~=nil and a.backoffStartedAt and a.backoffStartedAt>0 and (os.clock()-a.backoffStartedAt)>=600
end
function F.exitBackoff(data,why)
local a=F.adapt()
a.farmStage=nil
a.backoffUntil=0
a.backoffStartedAt=0
if a.hardKey then a.backoff[a.hardKey]=nil a.hardKey=nil end
a.reason="death backoff exit ("..tostring(why).."), clean wins "..(a.easyWins or 0).."/3, back to frontier "..F.stageLabel(F.frontierLock(data)).." manual drive"
if a.pending and a.pending.mode=="Story" then a.pending=nil end
if F.priorityLast then F.priorityLast.storyPriority=0 end
if farm.recommended and F.applyRecStoryAuto then F.applyRecStoryAuto("backoff exit, Next") end
farm.recActivity=F.adaptStatusText(data)
F.refreshFarmStatus("adaptive backoff exit: "..a.reason)
if F.recommendedStatus then F.recommendedStatus() end
end
function F.adaptStatusText(data)
local a=F.adapt()
local done,cap,pct,nextStage,finished=F.storyProgress(data)
local _,_,_,_,ready,reason=F.recPhase(data)
local lock=ready and "raid unlocked" or ("raid locked: "..reason)
local wd=""
if a.mode=="Raid" then wd=" W"..a.raidWinsAt.."/D"..a.raidDeaths
else wd=" W"..a.storyWins.."/D"..a.storyDeaths end
local fl=F.frontierLock(data)
local autoMode="native Next | "..F.storyLockNote()
return a.mode.." "..a.target.." diff "..a.diff..wd.." | story "..done.."/"..cap.." ("..pct.."%) frontier locked "..F.stageLabel(fl).." auto "..autoMode.." | "..lock.." | Next: "..a.reason
end
function F.adaptBegin(mode,target,diff,data)
local a=F.adapt()
a.mode=mode
a.target=mode=="Story" and ("stage "..target) or (F.raidBossNames[target] or tostring(target))
a.diff=diff
a.pending={mode=mode,target=target,diff=diff,at=os.clock(),stars=F.storyStarsAt(data,target,diff),wins=data and tonumber(data.raidWins) or 0,power=F.teamPower(data),wasInRaid=false,fellCounted=false,repeatRun=false,resultDecided=false}
if mode=="Raid" then
farm.recWinsAtRaid=a.pending.wins
farm.recFellCounted=false
end
end
function F.adaptWin(pending,data)
local a=F.adapt()
pending.resultDecided=true
local secs=math.floor(os.clock()-pending.at)
a.lastClearSecs=secs
if pending.mode=="Story" then a.lastClearStage=tonumber(pending.target) a.lastClearAt=os.clock() end
a.wins=a.wins+1
a.easyWins=a.easyWins+1
if pending.mode=="Story" then
a.lastWon=true
local capW=F.storyCap and F.storyCap() or 65
local tgt=tonumber(pending.target) or 0
local starsNow=F.storyStarsAt(data,tgt,pending.diff)
local wasFarm=false a.farmStage=nil a.oneStarStage=nil a.oneStarAttempts=0
a.storyWins=a.storyWins+1
if false then
a.farmStage=nil
a.backoffUntil=0
a.backoffStartedAt=0
if a.hardKey then a.backoff[a.hardKey]=nil a.hardKey=nil end
a.deathStage=nil
a.frontierLock=math.min(capW,math.max(a.frontierLock or 0,tgt+1))
a.reason=starsNow.."-star clear stage "..F.stageLabel(tgt).." cancels stale death backoff, frontier advances "..F.stageLabel(a.frontierLock)..", manual drive"
elseif wasFarm then
local powerNow=F.teamPower(data)
if a.easyWins>=3 or (a.powerAtFail>0 and powerNow>=a.powerAtFail*1.1) or F.backoffExpired() then
local why=a.easyWins>=3 and "3 clean wins" or (a.powerAtFail>0 and powerNow>=a.powerAtFail*1.1) and "power +10%" or "10 min hard cap"
a.farmStage=nil
a.backoffUntil=0
a.backoffStartedAt=0
if a.hardKey then a.backoff[a.hardKey]=nil a.hardKey=nil end
a.reason="death backoff done ("..why.."), clean wins "..a.easyWins.."/3, back to frontier "..F.stageLabel(F.frontierLock(data)).." manual drive"
else
a.reason="death backoff farm "..F.stageLabel(a.farmStage or tgt).." clean win "..a.easyWins.."/3, backoff "..math.ceil(F.backoffLeft()/60).."m left hard cap 10m, return frontier after 3 clean wins, power +10% or cap"
end
elseif starsNow==1 then
a.frontierLock=math.min(capW,math.max(a.frontierLock or 0,tgt+1))
a.reason="1-star win stage "..F.stageLabel(tgt).." diff "..pending.diff.." in "..secs.."s, Next frontier "..F.stageLabel(a.frontierLock).." anyway, manual drive"
if false then
if a.oneStarStage==tgt then a.oneStarAttempts=(a.oneStarAttempts or 0)+1 else a.oneStarStage=tgt a.oneStarAttempts=0 end
if a.oneStarAttempts<3 then
a.frontierLock=tgt
a.reason="1-star win stage "..F.stageLabel(tgt).." diff "..pending.diff.." in "..secs.."s, auto Repeat same stage attempt "..(a.oneStarAttempts+1).."/3 to improve stars/power, frontier locked "..F.stageLabel(tgt)
else
a.oneStarStage=nil
a.oneStarAttempts=0
a.frontierLock=math.min(capW,math.max(a.frontierLock or 0,tgt+1))
a.reason="1-star stage "..F.stageLabel(tgt).." still 1 star after 3 repeats, Next frontier "..F.stageLabel(a.frontierLock).." anyway"
end
end
else
if a.oneStarStage==tgt then a.oneStarStage=nil a.oneStarAttempts=0 end
a.frontierLock=math.min(capW,math.max(a.frontierLock or 0,tgt+1))
a.reason=(starsNow>=2 and starsNow.."-star win" or "won").." stage "..F.stageLabel(tgt).." diff "..pending.diff.." in "..secs.."s, Next frontier "..F.stageLabel(a.frontierLock)
end
if a.storyWins>=3 and a.storyDiff<4 then
local done,cap,_,_,finished=F.storyProgress(data)
if finished then
a.storyDiff=a.storyDiff+1
a.storyWins=0
a.reason="story done, difficulty up to "..a.storyDiff
end
end
else
a.raidWinsAt=a.raidWinsAt+1
farm.recSettled=true
farm.recBackoffUntil=0
a.reason="raid won in "..secs.."s, keep farming"
if a.raidWinsAt>=3 then
a.raidWinsAt=0
if a.raidDiff<3 then
a.raidDiff=a.raidDiff+1
a.reason="3 raid wins no death, difficulty up to "..(F.raidDiffNames and F.raidDiffNames[a.raidDiff] or a.raidDiff)
else
local bosses=F.adaptRaidBosses()
if a.raidBossIdx<#bosses then
a.raidBossIdx=a.raidBossIdx+1
a.raidDiff=1
a.reason="3 Abyss wins, next boss "..(F.raidBossNames[bosses[a.raidBossIdx]] or bosses[a.raidBossIdx]).." Normal"
end
end
end
end
if a.hardKey then
local power=F.teamPower(data)
if a.easyWins>=3 or (a.powerAtFail>0 and power>=a.powerAtFail*1.1) then
a.backoff[a.hardKey]=nil
a.hardKey=nil
a.easyWins=0
a.reason=a.reason..", harder target retry unlocked"
end
end
a.pending=nil
if pending.mode=="Story" then
if F.priorityLast then F.priorityLast.storyPriority=0 end
farm.storyRestartAt=os.clock()+8
a.reason=a.reason..", manual drive starts frontier in 8s"
end
farm.recActivity=F.adaptStatusText(data)
F.refreshFarmStatus("adaptive win: "..a.reason)
if F.recommendedStatus then F.recommendedStatus() end
end
function F.adaptDeath(pending,data,why)
local a=F.adapt()
pending.resultDecided=true
a.deathStage=tonumber(pending.target)
a.deathAt=os.clock()
a.deathWhy=tostring(why)
a.deaths=a.deaths+1
a.easyWins=0
local key=F.adaptKey(pending.mode,pending.target,pending.diff)
a.backoff[key]=os.clock()+600
a.hardKey=key
a.powerAtFail=F.teamPower(data)
if pending.mode=="Story" then
a.lastWon=false
a.backoffUntil=0
a.backoffStartedAt=0
a.farmStage=nil
a.storyDeaths=a.storyDeaths+1
a.storyWins=0
if a.storyDiff>1 then a.storyDiff=a.storyDiff-1 end
a.oneStarStage=nil
a.oneStarAttempts=0
local flD=F.frontierLock(data)
a.farmStage=nil
a.reason=why.." at stage "..F.stageLabel(tonumber(pending.target) or flD).." diff "..pending.diff..", manual drive restarts same frontier "..F.stageLabel(flD).." in 8s, game auto OFF, never backwards"
farm.storyRestartAt=os.clock()+8
if F.priorityLast then F.priorityLast.storyPriority=0 end
else
a.raidDeaths=a.raidDeaths+1
a.raidWinsAt=0
farm.recFails=(farm.recFails or 0)+1
farm.recBackoffUntil=os.clock()+600
if a.raidDiff>1 then
a.raidDiff=a.raidDiff-1
a.reason=why.." in raid, difficulty down to "..(F.raidDiffNames and F.raidDiffNames[a.raidDiff] or a.raidDiff)..", story farm meanwhile"
elseif a.raidBossIdx>1 then
a.raidBossIdx=a.raidBossIdx-1
a.reason=why.." in raid, easier boss "..(F.raidBossNames[F.adaptRaidBosses()[a.raidBossIdx]] or "").." Normal, story farm meanwhile"
else
a.reason=why.." at easiest raid, raid backoff 10 min, story farm to level and gear up"
end
end
a.pending=nil
farm.recActivity=F.adaptStatusText(data)
F.refreshFarmStatus("adaptive death: "..a.reason)
pcall(function() F.invokeRemote("Revive","giveup") end)
if F.recommendedStatus then F.recommendedStatus() end
end
function F.adaptCheck(data)
local a=F.adapt()
if (farm.recommended or farm.priority) and farm.storyNativeOwned then
F.frontierLock(data)
local _,_,_,_,finished=F.storyProgress(data)
local fell,path=F.storyResultVisible("defeat")
local clear,clearPath=F.storyResultVisible("clear")
local active,evidence=F.storyBattleActive(data,true)
if finished and not active then
if not clear and not fell and F.waveModeState(data,true) then
farm.storyNativeOwned=false
farm.storyNativeDefeated=false
farm.storyHubSeenAt=nil
F.storyDriverStatus("Story complete, returned to Infinity; Story driver finished")
else
F.storyDriverStatus("Story complete, waiting for result screen to close")
end
elseif fell then
farm.storyNativeDefeated=true
farm.storyHubSeenAt=nil
F.storyDriverStatus("Defeat visible: "..path..", waiting for Infinity hub")
elseif clear then
farm.storyHubSeenAt=nil
F.storyDriverStatus("Stage clear: "..clearPath..", native AUTO NEXT owns progression")
elseif active then
farm.storyHubSeenAt=nil
F.storyDriverStatus("Story active: "..evidence..", native AUTO NEXT owns progression")
elseif farm.storyNativeDefeated and F.waveModeState(data,true) then
farm.storyHubSeenAt=farm.storyHubSeenAt or os.clock()
if os.clock()-farm.storyHubSeenAt>=3 then
farm.storyNativeOwned=false
farm.storyNativeDefeated=false
farm.storyHubSeenAt=nil
farm.storyRestartAt=os.clock()+8
F.storyDriverStatus("Defeat ended in Infinity, restarting frontier "..F.stageLabel(F.frontierLock(data)).." after 8s")
end
else
F.storyDriverStatus("Native AUTO NEXT owns Story; waiting for battle/result evidence, no duplicate start")
end
return
end
if F.backoffExpired() then F.exitBackoff(data,"10 min hard cap") return end
local pending=a.pending
if not pending then return end
local fell=F.teamFellVisible()
if fell and not pending.fellCounted then
pending.fellCounted=true
F.adaptDeath(pending,data,"YOUR TEAM FELL")
return
end
local elapsed=os.clock()-pending.at
if pending.mode=="Story" then
local stars=F.storyStarsAt(data,pending.target,pending.diff)
local fl=F.frontierLock(data)
local clear=F.stageClearVisible()
local inStory,storyEv=F.storyBattleActive(data)
if inStory then pending.sawBattle=true pending.outSeenAt=nil end
if not clear then a.clearLatch=false end
if clear and not a.clearLatch and elapsed>5 then
a.clearLatch=true
F.adaptWin(pending,data)
elseif stars>pending.stars and elapsed>5 then
F.adaptWin(pending,data)
elseif elapsed>25 and not inStory and F.waveModeState(data) then
if not pending.outSeenAt then
pending.outSeenAt=os.clock()
elseif os.clock()-pending.outSeenAt>=3 then
if stars>=1 then
F.adaptWin(pending,data)
else
a.pending=nil
farm.storyRestartAt=os.clock()+8
a.reason="battle ended, back in Infinity, manual drive restarts frontier "..F.stageLabel(fl).." in 8s"
if F.priorityLast then F.priorityLast.storyPriority=0 end
end
end
elseif (not inStory and elapsed>180) or elapsed>360 then
a.pending=nil
farm.storyRestartAt=os.clock()+8
a.reason="no story result in "..math.floor(elapsed).."s, not counted as death, manual drive retries frontier "..F.stageLabel(fl).." in 8s"
if F.priorityLast then F.priorityLast.storyPriority=0 end
end
else
local wins=data and tonumber(data.raidWins) or pending.wins
if wins>pending.wins then
F.adaptWin(pending,data)
return
end
local readable,inRaid=F.inRaidNow()
if inRaid then pending.wasInRaid=true end
if pending.wasInRaid and readable and not inRaid and elapsed>20 then
a.pending=nil
a.reason="raid ended without win recorded, not counted as death (only TEAM FELL counts), retry"
elseif elapsed>300 then
a.pending=nil
a.reason="raid no result in 300s, not counted as death (only TEAM FELL counts), retry"
end
end
end
function F.adaptStoryTarget(data)
local a=F.adapt()
local done,cap,pct,nextStage,finished=F.storyProgress(data)
local stage=F.frontierLock(data)
if finished then stage=cap end
a.farmStage=nil a.oneStarStage=nil a.oneStarAttempts=0
local diff=a.storyDiff
if not finished then diff=1 end
return stage,1,finished and "story done" or "start frontier "..F.stageLabel(stage).." diff 1, then native AUTO NEXT"
end
function F.adaptRaidTarget(data)
local a=F.adapt()
local bosses=F.adaptRaidBosses()
a.raidBossIdx=math.max(1,math.min(a.raidBossIdx,#bosses))
local boss=bosses[a.raidBossIdx]
local key=F.adaptKey("Raid",boss,a.raidDiff)
local backed,left=F.adaptBackedOff(key)
if backed then return boss,a.raidDiff,false,"raid target backed off "..math.ceil(left/60).." min, story farm meanwhile" end
return boss,a.raidDiff,true,"raid "..(F.raidBossNames[boss] or boss).." "..(F.raidDiffNames and F.raidDiffNames[a.raidDiff] or a.raidDiff)..", wins "..a.raidWinsAt.."/3 to scale up"
end
function F.recStats(data)
local power=F.teamPower(data)
local minLv,avgLv,count=0,0,0
if data and type(data.team)=="table" and #data.team>0 then
minLv=999
local sum=0
for _,id in ipairs(data.team) do
local lv=F.heroLevel(data,id)
sum=sum+lv
count=count+1
if lv<minLv then minLv=lv end
end
avgLv=count>0 and math.floor(sum/count+0.5) or 0
if minLv==999 then minLv=0 end
end
local done,cap,pct,nextStage,finished=F.storyProgress(data)
local raidWins=data and tonumber(data.raidWins) or 0
local ready=finished or (power>=45000 and minLv>=60) or minLv>=80 or (raidWins>=25 and minLv>=60)
local reason="raid unlocked"
if not ready then
reason="story "..done.."/"..cap.." ("..pct.." percent) first, or power 45000 and min lv60, or min lv80, or 25 raid wins and min lv60, now power "..power.." min lv"..minLv
end
return power,minLv,avgLv,ready,reason
end
function F.recPhase(data)
local power,minLv,avgLv,ready,reason=F.recStats(data)
local done,cap,pct,nextStage,finished=F.storyProgress(data)
if os.clock()<(farm.recBackoffUntil or 0) and not finished then
return "Story First (raid backoff)",power,minLv,avgLv,false,reason
end
if not ready then
return "Phase 1 Story First",power,minLv,avgLv,false,reason
end
if farm.recSettled then
return "Phase 3 Settle",power,minLv,avgLv,true,reason
end
return "Phase 2 Raid Ready",power,minLv,avgLv,true,reason
end
function F.raidGateOpen()
if not farm.recommended and not farm.priority then return true,"manual" end
local _,_,_,_,ready,reason=F.recPhase(S.getData())
if ready and farm.recommended then
local _,_,ok,why=F.adaptRaidTarget(S.getData())
if not ok then return false,why end
end
return ready,reason
end
function F.recHasLegendaryCarry(data)
for _,h in ipairs(F.rankedHeroes(data)) do
if h.role=="dps" and (h.rarity or 0)>=5 then return true end
end
return false
end
F.rankedHeroes=function(d)
local c={}
if not d or type(d.owned)~="table"then
return c
end
local g=F.requireModule("Shared.Defs")
local j={}
local function e(a)
if type(a)~="string"or j[a]then
return
end
j[a]=true
local b=F.heroLevel(d,a)
local f=F.heroStars(d,a)
local h=b*100+f*1000
if g and type(g.Stats)=="function"then
local k,i=pcall(g.Stats,a,b,f)
if k and type(i)=="number"then
h=i
end
end
local role,heroName,rarity=F.heroRole(a)
table.insert(c,{id=a,power=h,level=b,stars=f,role=role,name=heroName,rarity=rarity})
end
for a in pairs(d.owned)do
e(a)
end
if type(d.team)=="table"then
for _,a in ipairs(d.team)do
e(a)
end
end
table.sort(c,function(a,b)
if a.power~=b.power then
return a.power>b.power
end
if (a.rarity or 0)~=(b.rarity or 0) then
return (a.rarity or 0)>(b.rarity or 0)
end
return a.id<b.id
end)
return c
end
F.teamSize=function(a)
local b=nil
pcall(function()
local c=F.requireModule("Shared.Defs")
if c and type(c.TeamSize)=="number"then
b=c.TeamSize
end
end)
if not b and a and type(a.team)=="table"and#a.team>0 then
b=#a.team
end
return math.max(1,math.min(8,tonumber(b)or 4))
end
function F.equipBestHeroes()
if F.farmBusy.heroes then
return
end
F.farmBusy.heroes=true
local d=S.getData()
local c=F.rankedHeroes(d)
if#c==0 then
F.refreshFarmStatus("best heroes: no owned heroes readable")
F.farmBusy.heroes=false
return
end
local g=math.min(F.teamSize(d),#c)
local used={}
local picks={}
local function pickRole(role)
for _,hero in ipairs(c) do
if not used[hero.id] and hero.role==role then
used[hero.id]=true
table.insert(picks,{id=hero.id,role=role})
return true
end
end
return false
end
local function pickBest(label)
for _,hero in ipairs(c) do
if not used[hero.id] then
used[hero.id]=true
table.insert(picks,{id=hero.id,role=label or hero.role})
return true
end
end
return false
end
if g>=1 and not pickRole("dps") then pickBest("dps") end
if g>=2 and not pickRole("support") then pickBest("support") end
if g>=3 and not pickRole("healer") then pickBest("healer") end
while #picks<g do
local done=false
if farm.slot4=="Tank" then done=pickRole("tank")
elseif farm.slot4=="Damage" then done=pickRole("dps") end
if not done and not pickBest() then break end
end
local a={}
local labels={}
for i,pick in ipairs(picks) do
a[i]=pick.id
labels[i]=pick.id.." ("..pick.role..")"
end
local b={}
if d and type(d.team)=="table"then
for i,e in ipairs(d.team)do
b[i]=e
end
end
local f=#b==#a
if f then
for i=1,#a do
if b[i]~=a[i]then
f=false
break
end
end
end
if f then
F.refreshFarmStatus("best heroes already equipped: "..table.concat(labels,", "))
else
local e=F.getRemote("SetTeam")
if not e then
F.refreshFarmStatus("best heroes failed: SetTeam remote missing")
else
local i,h=pcall(function()
e:FireServer(a)
end)
if i then
F.refreshFarmStatus("best heroes equipped: "..table.concat(labels,", "))
else
F.refreshFarmStatus("best heroes failed: "..tostring(h):sub(1,70))
end
end
end
F.farmBusy.heroes=false
end
F.rarityRank={
common=1,uncommon=2,rare=3,epic=4,legendary=5,
mythic=6,limited=7,secret=8,divine=9,
}
function F.rarityValue(a)
if type(a)=="number"then
return a
end
if type(a)=="string"then
return F.rarityRank[string.lower(a)]or 0
end
return 0
end
function F.rankedPets(e)
local c={}
if not e or type(e.petBag)~="table"then
return c
end
local f=F.requireModule("Shared.Pets")
for b,a in pairs(e.petBag)do
if type(a)=="table"and type(a.k)=="string"then
local d=0
local g=a.k
pcall(function()
local h=f and type(f.Defs)=="table"and f.Defs[a.k]or nil
if type(h)=="table"then
d=F.rarityValue(h.rarity)
g=tostring(h.name or g)
end
end)
table.insert(c,{
id=tostring(b),
key=a.k,
name=g,
rarity=d,
stars=tonumber(a.st)or 0,
})
end
end
table.sort(c,function(a,b)
if a.rarity~=b.rarity then
return a.rarity>b.rarity
end
if a.stars~=b.stars then
return a.stars>b.stars
end
return a.id<b.id
end)
return c
end
F.lastEquippedPetId=nil
function F.equipBestPet(d)
if F.farmBusy.pet then
return
end
F.farmBusy.pet=true
local e=S.getData()
local c=F.rankedPets(e)
if#c==0 then
F.refreshFarmStatus("best pet: no pets readable")
F.farmBusy.pet=false
return
end
local a=c[1]
if not d and(e.petId==a.id or F.lastEquippedPetId==a.id)then
F.refreshFarmStatus("best pet already equipped: "..a.name)
F.farmBusy.pet=false
return
end
local b=F.requireModule("Client.PetsUI")
if not b or type(b.Equip)~="function"then
F.refreshFarmStatus("best pet failed: PetsUI.Equip missing")
F.farmBusy.pet=false
return
end
local g,f=pcall(b.Equip,a.id)
if g then
F.lastEquippedPetId=a.id
F.refreshFarmStatus("best pet equipped: "..a.name.." ("..a.id..")")
else
F.refreshFarmStatus("best pet failed: "..tostring(f):sub(1,70))
end
F.farmBusy.pet=false
end
function F.gearEntries(f)
local c={}
if not f or type(f.gear)~="table"then
return c
end
local e=F.requireModule("Shared.Equip")
for a,b in pairs(f.gear)do
if type(b)=="table"then
local d=0
if type(b.s)=="table"then
for _,g in pairs(b.s)do
if type(g)=="number"then
d=d+g
end
end
end
local g=tostring(b.t or a)
if e and type(e.Def)=="function"and b.t then
local i,h=pcall(e.Def,b.t)
if i and type(h)=="table"and type(h.name)=="string"then
g=h.name
end
end
table.insert(c,{
id=a,
key=a,
item=b,
piece=b.t,
name=g,
rarity=F.rarityValue(b.r),
level=tonumber(b.l)or 0,
value=d,
stats=type(b.s)=="table" and b.s or {},
})
end
end
table.sort(c,function(a,b)
if a.rarity~=b.rarity then
return a.rarity>b.rarity
end
if a.level~=b.level then
return a.level>b.level
end
if a.value~=b.value then
return a.value>b.value
end
return tostring(a.id)<tostring(b.id)
end)
return c
end
function F.wornGear(j,g)
local f={}
local d={}
local c=false
local e=F.requireModule("Shared.Equip")
if e and type(e.Worn)=="function"then
local l,h=pcall(e.Worn,j,g)
if l and type(h)=="table"then
c=true
for k,b in pairs(h)do
local a=nil
if type(b)=="string"or type(b)=="number"then
a=b
elseif type(b)=="table"then
a=b.id or b.instanceId or b.key
end
if a~=nil then
d[tostring(a)]=true
local i=tonumber(k)
if i then
f[i]=tostring(a)
end
end
end
end
end
return f,d,c
end
F.gearWeights={
dps={atk=10,attack=10,crit=8,damage=8,dmg=8,power=4},
tank={hp=10,health=10,def=9,defense=9,dodge=7,shield=7},
healer={heal=12,healing=12,hp=5,health=5,energy=4},
support={energy=10,speed=8,hp=5,health=5,haste=8},
}
function F.gearScore(entry,role)
local weights=F.gearWeights[role] or F.gearWeights.dps
local score=(entry.rarity or 0)*100000+(entry.level or 0)*1000
if type(entry.stats)=="table" then
for key,value in pairs(entry.stats) do
if type(value)=="number" then
local lk=string.lower(tostring(key))
local w=weights[lk]
if not w then
for pattern,weight in pairs(weights) do
if string.find(lk,pattern,1,true) then w=weight break end
end
end
score=score+value*(w or 0.5)
end
end
end
return score
end
F.gearRejected={}
F.lastGearSignature=nil
function F.equipBestGear(n)
if F.farmBusy.gear then
return
end
F.farmBusy.gear=true
local e=S.getData()
local j=F.gearEntries(e)
if#j==0 then
F.setEquipStatus("best gear: no gear in bag readable")
F.farmBusy.gear=false
return
end
local d={}
if type(e.team)=="table"and#e.team>0 then
for _,a in ipairs(e.team)do
table.insert(d,a)
end
else
local a=F.rankedHeroes(e)
for i=1,math.min(F.teamSize(e),#a)do
table.insert(d,a[i].id)
end
end
if#d==0 then
F.setEquipStatus("best gear: no team heroes readable")
F.farmBusy.gear=false
return
end
local q={}
for _,a in ipairs(j)do
if not F.gearRejected[tostring(a.id)]then
table.insert(q,a)
end
end
local m={}
local taken={}
for _,b in ipairs(d)do
local role=F.heroRole(b)
local scored={}
for _,entry in ipairs(q)do
if not taken[tostring(entry.id)] then
table.insert(scored,{entry=entry,score=F.gearScore(entry,role)})
end
end
table.sort(scored,function(x,y)return x.score>y.score end)
for c=1,2 do
local pick=scored[c]
if pick then
taken[tostring(pick.entry.id)]=true
table.insert(m,{hero=b,slot=c,entry=pick.entry,role=role})
end
end
end
local c={}
for _,a in ipairs(m)do
table.insert(c,
a.hero..":"..a.slot..":"..tostring(a.entry.id))
end
local f=table.concat(c,"|")
if not n and f==F.lastGearSignature then
F.setEquipStatus("best gear already set, 2 per hero")
F.farmBusy.gear=false
return
end
local k,g,i=0,0,0
local b={}
for _,a in ipairs(m)do
local o,l=F.wornGear(S.getData()or e,a.hero)
if o[a.slot]==tostring(a.entry.id)
or l[tostring(a.entry.id)]then
g=g+1
else
local t,p=F.invokeRemote("Gear","equip",
a.hero,a.slot,a.entry.id)
local r,s=F.responseState(t,p)
if r then
k=k+1
b[a.hero]=(b[a.hero]or a.hero..": ")
..a.entry.name.." +"..a.entry.level..", "
F.setEquipStatus("gear "..a.entry.name.." +"..a.entry.level
.." on "..a.hero.." slot "..a.slot)
else
i=i+1
F.gearRejected[tostring(a.entry.id)]=true
F.setEquipStatus("gear equip rejected "..a.entry.name
.." on "..a.hero..": "..s)
end
task.wait(0.5+math.random()*0.8)
end
end
F.lastGearSignature=f
local a={}
for _,l in ipairs(d)do
if b[l]then
table.insert(a,(b[l]:gsub(", $","")))
end
end
F.setEquipStatus("best gear done: "..k.." equipped, "
..g.." already worn, "..i.." rejected"
..(#a>0 and(" | "..table.concat(a," | "))or""))
F.farmBusy.gear=false
end
function F.startEquipLoop(a,b)
if F.farmLoops[a]then
return
end
F.farmLoops[a]=true
task.spawn(function()
while S.alive and farm[a]do
local ok=F.featureCall("equip",b,false)
if not ok then
if a=="bestHeroes" then F.farmBusy.heroes=false
elseif a=="bestPet" then F.farmBusy.pet=false
elseif a=="bestGear" then F.farmBusy.gear=false end
end
if not F.waitWhile(math.random(60,120),a)then
break
end
end
F.farmLoops[a]=false
end)
end
function F.teamHeroIds(a)
local b={}
if a and type(a.team)=="table"and#a.team>0 then
for _,c in ipairs(a.team)do
table.insert(b,c)
end
else
local c=F.rankedHeroes(a)
for i=1,math.min(F.teamSize(a),#c)do
table.insert(b,c[i].id)
end
end
return b
end
function F.startLevel80Loop()
if F.farmLoops.level80 then
return
end
F.farmLoops.level80=true
task.spawn(function()
local blocked={}
local batchCap={}
local function scrollCounts(data)
local sc=type(data.scrolls)=="table"and data.scrolls or{}
return tonumber(sc.s)or 0,tonumber(sc.m)or 0,tonumber(sc.l)or 0
end
local function orderedTeam(data)
local deck=F.teamHeroIds(data)
local out,used={},{}
local function add(id) if id and not used[id] then used[id]=true table.insert(out,id) end end
for _,id in ipairs(deck) do if F.heroRole(id)=="dps" then add(id) break end end
for _,role in ipairs({"support","healer"}) do
for _,id in ipairs(deck) do if F.heroRole(id)==role then add(id) end end
end
for _,id in ipairs(deck) do add(id) end
return out,used
end
local function xpNeed(fromLv,target)
local need=nil
pcall(function()
local bal=F.requireModule("Shared.Balance")
if bal and type(bal.XpToNext)=="function" then
local total=0
for lv=fromLv,target-1 do
local ok,v=pcall(bal.XpToNext,lv)
if not ok or type(v)~="number" or v<=0 then total=nil break end
total=total+v
end
need=total
end
end)
return need
end
local function scrollXp(id)
local xp=nil
pcall(function()
local bal=F.requireModule("Shared.Balance")
local def=bal and type(bal.ScrollById)=="table" and bal.ScrollById[id] or nil
xp=def and tonumber(def.xp) or nil
end)
return xp
end
while S.alive and farm.level80 do
local data=S.getData()
if not data then
F.setUpgradeStatus("level 60/80 auto on, waiting for data")
if not F.waitWhile(10,"level80")then break end
else
local team,inTeam=orderedTeam(data)
local queue={}
for _,id in ipairs(team) do table.insert(queue,{id=id,team=true}) end
for _,h in ipairs(F.rankedHeroes(data)) do
if not inTeam[h.id] then table.insert(queue,{id=h.id,team=false}) end
end
local target=nil
local teamLeft=0
for _,q in ipairs(queue) do
if F.heroLevel(data,q.id)<80 then
if q.team then teamLeft=teamLeft+1 end
if not target and not blocked[q.id] then
if q.team or teamLeft==0 then target=q end
end
end
end
local sN,mN,lN=scrollCounts(data)
if not target then
farm.levelActivity=nil
if teamLeft==0 and sN+mN+lN==0 then
F.setUpgradeStatus("team all level 80, no scrolls left, auto stays on")
elseif teamLeft==0 then
F.setUpgradeStatus("all heroes level 80 or blocked, scrolls left s/m/l "..sN.."/"..mN.."/"..lN)
else
F.setUpgradeStatus("level 60/80 waiting, remaining team heroes blocked, retrying soon")
end
blocked={}
if not F.waitWhile(60,"level80")then break end
else
local id=target.id
local lv=F.heroLevel(data,id)
local _,heroName=F.heroRole(id)
local awakened=type(data.evo)=="table"and data.evo[id]==true
if lv>=60 and not awakened then
farm.levelActivity="awakening "..heroName.." at lv"..lv..", then scrolls to 80"
F.setUpgradeStatus("awakening "..heroName.." at level "..lv.."/60, then scrolls to 80")
local ok,res=F.invokeRemote("Evolve",id)
local _,msg=F.responseState(ok,res)
task.wait(1)
local after=S.getData()
if after and type(after.evo)=="table"and after.evo[id]==true then
F.setUpgradeStatus(heroName.." awakened at lv"..lv..", spending scrolls to 80")
else
blocked[id]=true
F.setUpgradeStatus("awaken "..heroName.." rejected: "..msg..", moving to next hero")
end
if not F.waitWhile(math.random(1,3),"level80")then break end
elseif sN+mN+lN<=0 then
farm.levelActivity=nil
F.setUpgradeStatus("level 60/80 auto on, no XP scrolls left, rechecking (team first when scrolls drop)")
if not F.waitWhile(45,"level80")then break end
else
local goal=(lv<60 and not awakened)and 60 or 80
local need=xpNeed(lv,goal)
local counts={s=sN,m=mN,l=lN}
local pick,batch=nil,nil
for _,sid in ipairs({"s","m","l"}) do
if counts[sid]>0 then
pick=sid
local xp=scrollXp(sid)
if need and xp and xp>0 then
batch=math.ceil(need/xp)
else
batch=25
end
batch=math.max(1,math.min(batch,counts[sid],200,batchCap[id..sid]or 200))
break
end
end
local before={s=sN,m=mN,l=lN}
farm.levelActivity="leveling "..(target.team and"team "or"")..heroName.." lv"..lv.." to "..goal.." with XP scrolls"
local ok,res=F.invokeRemote("Level","scroll",id,pick,batch)
local okState,msg=F.responseState(ok,res)
task.wait(1)
local after=S.getData()or data
local newLv=F.heroLevel(after,id)
local aS,aM,aL=scrollCounts(after)
local used=(before.s-aS)+(before.m-aM)+(before.l-aL)
if used>0 or newLv>lv then
batchCap[id..pick]=nil
F.setUpgradeStatus("level "..heroName.." "..lv.." to "..newLv.."/"..goal..", used "..used.." scroll "..string.upper(pick)..", left s/m/l "..aS.."/"..aM.."/"..aL)
else
local cap=math.max(1,math.floor(batch/2))
batchCap[id..pick]=cap
F.setUpgradeStatus("level "..heroName.." scroll rejected ("..msg.."), retrying smaller batch "..cap)
if batch<=1 then blocked[id]=true end
end
if not F.waitWhile(math.random(1,2),"level80")then break end
end
end
end
end
farm.levelActivity=nil
F.farmLoops.level80=false
end)
end
function F.dupeCopiesLeft(data,heroId)
if not data then return nil end
for _,field in ipairs({"copies","dupeCopies","heroCopies","shards","frags","fragments"}) do
local t=data[field]
if type(t)=="table" and tonumber(t[heroId])~=nil then
return tonumber(t[heroId]),field
end
end
return nil
end
function F.dupeReason(ok,res,before,after)
local _,msg=F.responseState(ok,res)
local text=tostring(msg or "")
if type(res)=="table" then
local parts={}
for _,k in ipairs({"msg","message","reason","error","err","code"}) do
if res[k]~=nil then table.insert(parts,tostring(k).."="..tostring(res[k])) end
end
if res.ok~=nil then table.insert(parts,"ok="..tostring(res.ok)) end
if #parts>0 then text=table.concat(parts,", ") end
end
local low=string.lower(text)
if string.find(low,"copy",1,true) or string.find(low,"copies",1,true) or string.find(low,"duplicate",1,true) or string.find(low,"not enough",1,true) or string.find(low,"insufficient",1,true) or string.find(low,"need",1,true) then
return "need duplicate copies: "..text:sub(1,80)
end
if after<=before then
return "no change +"..before.." to +"..after..", server said: "..text:sub(1,80)
end
return text:sub(1,80)
end
function F.startDupe5Loop()
if F.farmLoops.dupe5 then
return
end
F.farmLoops.dupe5=true
task.spawn(function()
while S.alive and farm.dupe5 do
local data=S.getData()
if not data then
F.setUpgradeStatus("dupe all +5 auto on, waiting for data")
if not F.waitWhile(10,"dupe5") then break end
else
local deck=F.teamHeroIds(data)
local ordered,used={},{}
local function addRole(role)
for _,id in ipairs(deck) do
if not used[id] and F.heroRole(id)==role then
used[id]=true
table.insert(ordered,id)
return
end
end
end
addRole("dps")
addRole("support")
addRole("healer")
for _,id in ipairs(deck) do
if not used[id] then used[id]=true table.insert(ordered,id) end
end
local rest={}
for _,h in ipairs(F.rankedHeroes(data)) do
if not used[h.id] then table.insert(rest,h) end
end
table.sort(rest,function(a,b)
if (a.rarity or 0)~=(b.rarity or 0) then return (a.rarity or 0)>(b.rarity or 0) end
if a.power~=b.power then return a.power>b.power end
return a.id<b.id
end)
for _,h in ipairs(rest) do used[h.id]=true table.insert(ordered,h.id) end
local totalHeroes=#ordered
local function dupeProgress()
local cur=S.getData() or data
local maxed=0
for _,id in ipairs(ordered) do if F.heroStars(cur,id)>=5 then maxed=maxed+1 end end
return maxed,totalHeroes
end
local remaining=0
local progressed=false
local blockedNotes={}
for _,heroId in ipairs(ordered) do
if not S.alive or not farm.dupe5 then break end
local guard=0
while S.alive and farm.dupe5 and guard<6 do
guard=guard+1
local cur=S.getData() or data
local before=F.heroStars(cur,heroId)
if before>=5 then break end
remaining=remaining+1
local _,heroName=F.heroRole(heroId)
local copies,copyField=F.dupeCopiesLeft(cur,heroId)
local copyText=copies~=nil and (", copies left "..copies.." ("..copyField..")") or ", copies not readable"
local maxedNow,totalNow=dupeProgress()
F.setUpgradeStatus("dupe all "..maxedNow.."/"..totalNow.." maxed, "..heroName.." +"..before.."/5, applying +1"..copyText)
local ok,res=F.invokeRemote("Level","dupe",heroId)
task.wait(1)
local afterData=S.getData()
local after=afterData and F.heroStars(afterData,heroId) or before
local via="Level dupe"
if after<=before then
local teamUI=F.requireModule("Client.TeamUI")
if teamUI and type(teamUI.ApplyDupe)=="function" then
local ok2,res2=pcall(teamUI.ApplyDupe,heroId)
task.wait(1)
local afterData2=S.getData()
local after2=afterData2 and F.heroStars(afterData2,heroId) or after
if after2>after then
after=after2
via="TeamUI.ApplyDupe"
else
ok,res=ok2,res2
end
end
end
if after>before then
progressed=true
local copiesAfter=F.dupeCopiesLeft(S.getData(),heroId)
local maxedAfter,totalAfter=dupeProgress()
F.setUpgradeStatus("dupe all "..maxedAfter.."/"..totalAfter.." maxed, "..heroName.." +"..before.." to +"..after.."/5 via "..via..(copiesAfter~=nil and (", copies left "..copiesAfter) or ""))
if after>=5 then break end
else
local reason=F.dupeReason(ok,res,before,after)
table.insert(blockedNotes,heroName.." +"..before.."/5 "..reason)
local maxedBlocked,totalBlocked=dupeProgress()
F.setUpgradeStatus("dupe all "..maxedBlocked.."/"..totalBlocked.." maxed, "..heroName.." +"..before.."/5 skipped, "..reason..copyText..", next hero, retry in 60s, toggle stays on")
break
end
if not F.waitWhile(math.random(1,2),"dupe5") then break end
end
end
if not S.alive or not farm.dupe5 then break end
local check=S.getData()
local left=0
if check then
for _,id in ipairs(ordered) do
if F.heroStars(check,id)<5 then left=left+1 end
end
end
if left==0 then
local maxedDone,totalDone=dupeProgress()
F.setUpgradeStatus("dupe all done, "..maxedDone.."/"..totalDone.." heroes maxed +5, auto stays on")
if not F.waitWhile(60,"dupe5") then break end
elseif not progressed then
F.setUpgradeStatus("dupe all waiting: "..table.concat(blockedNotes,"; "):sub(1,180)..", retry in 60s, toggle stays on")
if not F.waitWhile(60,"dupe5") then break end
else
if not F.waitWhile(math.random(1,2),"dupe5") then break end
end
end
end
F.farmLoops.dupe5=false
end)
end
function F.startGear5Loop()
if F.farmLoops.gear5 then
return
end
F.farmLoops.gear5=true
task.spawn(function()
local f={}
while S.alive and farm.gear5 do
local j=S.getData()
local d=F.gearEntries(j)
if#d==0 then
F.setUpgradeStatus("gear +5 auto on, no gear readable, rechecking")
if not F.waitWhile(60,"gear5")then break end
else
local g={}
local h=false
for _,b in ipairs(F.teamHeroIds(j))do
local _,c=F.wornGear(j,b)
for a in pairs(c)do
g[a]=true
h=true
end
end
local b={}
if h then
for _,a in ipairs(d)do
if g[tostring(a.id)]then
table.insert(b,a)
end
end
end
if#b==0 then
local a=math.min(#d,F.teamSize(j)*2)
for i=1,a do
table.insert(b,d[i])
end
end
local a=nil
local c=0
for _,e in ipairs(b)do
if e.level<5 then
c=c+1
if not f[tostring(e.id)]and not a then
a=e
end
end
end
if c==0 then
F.setUpgradeStatus("gear +5 done for equipped gear, auto stays on")
if not F.waitWhile(60,"gear5")then break end
elseif not a then
F.setUpgradeStatus("gear +5 auto on, upgrades rejected or funds missing, rechecking")
f={}
if not F.waitWhile(60,"gear5")then break end
else
F.setUpgradeStatus("gear "..a.name.." +"..a.level
.."/5, upgrading")
local n,k=F.invokeRemote("Gear","upgrade",a.id)
local l,m=F.responseState(n,k)
task.wait(1)
local e=a.level
for _,i in ipairs(F.gearEntries(S.getData()))do
if tostring(i.id)==tostring(a.id)then
e=i.level
break
end
end
if l and e>a.level then
F.setUpgradeStatus("gear "..a.name
.." +"..e.."/5")
else
f[tostring(a.id)]=true
F.setUpgradeStatus("gear "..a.name
.." upgrade blocked: "..m)
end
if not F.waitWhile(math.random(2,5),"gear5")then break end
end
end
end
F.farmLoops.gear5=false
end)
end

function F.setCrestStatus(a)
F.crestDetail=a
F.refreshFarmStatus(a)
end
function F.crestDef(id)
local m=F.requireModule("Shared.Crests")
if m and type(m.Defs)=="table" and type(id)=="string" then
local d=m.Defs[id]
if type(d)=="table" then return d end
end
return nil
end
function F.crestParse(v,depth)
depth=depth or 0
if depth>3 or v==nil then return nil end
if type(v)=="string" then
local d=F.crestDef(v)
if d then return {id=v,name=d.name or v,r=tonumber(d.r) or 0} end
return nil
end
if type(v)=="table" then
local id=v.id or v.crest or v.crestId or v.key
if type(id)=="string" then
local d=F.crestDef(id)
if d then return {id=id,name=d.name or id,r=tonumber(v.r or v.rarity) or tonumber(d.r) or 0} end
if tonumber(v.r or v.rarity) then return {id=id,name=tostring(v.name or id),r=tonumber(v.r or v.rarity)} end
end
for _,k in ipairs({"crest","result","rolled","new","data","item"}) do
local got=F.crestParse(v[k],depth+1)
if got then return got end
end
end
return nil
end
function F.currentCrest(data,heroId)
local m=F.requireModule("Shared.Crests")
if m and type(m.Of)=="function" then
local ok,res=pcall(m.Of,data,heroId)
if ok then
local got=F.crestParse(res)
if got then return got end
end
end
if data and type(data.crests)=="table" then
local got=F.crestParse(data.crests[heroId])
if got then return got end
end
return nil
end
function F.crestRoleFit(role,crest)
if not crest then return false end
if crest.r>=4 then return true end
if role=="dps" then return crest.id=="crest_drums" end
if role=="tank" then return crest.id=="crest_moon" or crest.id=="crest_dragon" end
return crest.id=="crest_twin" or crest.id=="crest_moon"
end
function F.crestRarityName(r)
return ({[0]="None",[1]="Rare",[2]="Epic",[3]="Legendary",[4]="Mythic",[5]="Secret"})[r or 0] or ("r"..tostring(r))
end
function F.crestChoose(role,crest,current)
if not crest then return "roll","no new crest readable" end
local oldR=current and current.r or 0
if crest.r>=3 then
if oldR>=4 and crest.r<oldR then return "old","old "..F.crestRarityName(oldR).." beats new "..F.crestRarityName(crest.r) end
return "new","new "..F.crestRarityName(crest.r).." is Legendary or above"
end
if crest.r>=2 and crest.r>oldR then return "new","new Epic beats old "..F.crestRarityName(oldR) end
if crest.r>=2 and crest.r==oldR and F.crestRoleFit(role,crest) and not (current and F.crestRoleFit(role,current)) then return "new","new Epic fits "..role.." better" end
if crest.r<oldR then return "old","old "..F.crestRarityName(oldR).." beats new "..F.crestRarityName(crest.r) end
if crest.r<2 and oldR<2 then return "roll","both below Epic, keep rolling" end
return "old","old "..F.crestRarityName(oldR).." kept over new "..F.crestRarityName(crest.r)
end
function F.crestAccept(role,crest,current)
local choice=F.crestChoose(role,crest,current)
return choice=="new"
end
function F.gameButtonText(obj)
local parts={}
if obj:IsA("TextButton") and obj.Text and obj.Text~="" then table.insert(parts,obj.Text) end
for _,d in ipairs(obj:GetDescendants()) do
if d:IsA("TextLabel") and d.Text and d.Text~="" then table.insert(parts,d.Text) end
end
return table.concat(parts," ")
end
function F.clickGameButton(obj)
local clicked=false
if type(firesignal)=="function" then
local ok=pcall(function() firesignal(obj.MouseButton1Click) end)
clicked=ok
end
if not clicked and type(getconnections)=="function" then
pcall(function()
for _,c in ipairs(getconnections(obj.MouseButton1Click)) do
pcall(function() c:Fire() end)
clicked=true
end
end)
end
return clicked
end
function F.scanCrestPrompt()
local promptText=""
local buttons={old=nil,new=nil}
local bagFull=false
pcall(function()
local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not pg then return end
for _,obj in ipairs(pg:GetDescendants()) do
if not (UI.gui and obj:IsDescendantOf(UI.gui)) then
if obj:IsA("TextLabel") and F.guiVisible(obj) then
local t=string.upper(obj.Text or "")
if string.find(t,"CREST",1,true) and (string.find(t,"KEEP OLD",1,true) or string.find(t,"EQUIP NEW",1,true) or string.find(t,"CHANGE",1,true) or string.find(t,"STILL WAITING",1,true)) then
promptText=promptText.." "..t
end
if F.isBagFullText and F.isBagFullText(t) then bagFull=true end
elseif (obj:IsA("TextButton") or obj:IsA("ImageButton")) and F.guiVisible(obj) then
local t=string.lower(F.gameButtonText(obj))
local name=string.lower(obj.Name or "")
if string.find(t,"keep old",1,true) or string.find(t,"take old",1,true) or t=="old" or string.find(name,"keepold",1,true) then
buttons.old=buttons.old or obj
elseif string.find(t,"equip new",1,true) or string.find(t,"take new",1,true) or string.find(t,"keep new",1,true) or t=="new" or string.find(name,"equipnew",1,true) then
buttons.new=buttons.new or obj
end
end
end
end
end)
local present=promptText~="" or (buttons.old~=nil and buttons.new~=nil)
return present,promptText,buttons,bagFull
end
function F.crestPromptDecision(promptText)
local t=string.upper(tostring(promptText or ""))
if string.find(t,"SECRET",1,true) then return "new","new Secret crest, Epic/Legend priority" end
if string.find(t,"MYTHIC",1,true) then return "new","new Mythic crest, Epic/Legend priority" end
if string.find(t,"LEGEND",1,true) then return "new","new Legendary crest, Epic/Legend priority" end
if string.find(t,"EPIC",1,true) then return "new","new Epic crest, Epic/Legend priority" end
if string.find(t,"COMMON",1,true) then return "old","new Common crest below Epic, keep old" end
if string.find(t,"RARE",1,true) then return "old","new Rare crest below Epic, keep old" end
return "old","crest rarity unreadable, keep old to avoid downgrade"
end
function F.crestPromptChoice(choice)
local present,_,buttons=F.scanCrestPrompt()
if not present then return false end
local btn=choice=="new" and buttons.new or buttons.old
if btn then return F.clickGameButton(btn) end
return false
end
function F.resolveCrestPrompt(reason,force)
if not force and os.clock()-(farm.crestPromptCheckedAt or 0)<2 then return false end
farm.crestPromptCheckedAt=os.clock()
local present,promptText,buttons,bagFull=F.scanCrestPrompt()
if bagFull and F.markBagFull and not F.bagFullActive() then
F.markBagFull("game GUI says bag full")
end
if not present then return false end
local choice,why=F.crestPromptDecision(promptText)
local btn=choice=="new" and buttons.new or buttons.old
local clicked=btn and F.clickGameButton(btn) or false
task.wait(0.6)
local still=F.scanCrestPrompt()
local via=clicked and "GUI button" or "no button found"
if still and choice=="new" then
local kok,kres=F.invokeRemote("Crest","keep")
local kgood,kmsg=F.responseState(kok,kres)
via=via..", Crest keep "..(kgood and "ok" or ("rejected: "..kmsg))
task.wait(0.6)
still=F.scanCrestPrompt()
end
local msg="resolved crest prompt ("..tostring(reason or "mode start").."): "..(choice=="new" and "EQUIP NEW" or "KEEP OLD")..", "..why..", via "..via..(still and ", prompt still showing" or ", prompt cleared")
farm.crestPromptNote=msg
farm.recActivity=msg
F.setCrestStatus(msg)
F.refreshFarmStatus(msg)
if F.recommendedStatus then F.recommendedStatus() end
return true,choice,still
end
function F.crestTeamOrder(data)
local ranked=F.rankedHeroes(data)
local byId={}
for _,h in ipairs(ranked) do byId[h.id]=h end
local order={}
local seen={}
local function add(id)
if id and not seen[id] and byId[id] then
seen[id]=true
table.insert(order,byId[id])
end
end
if data and type(data.team)=="table" then
for _,want in ipairs({"dps","support","healer","tank"}) do
for _,id in ipairs(data.team) do
local h=byId[id]
if h and h.role==want then add(id) end
end
end
for _,id in ipairs(data.team) do add(id) end
end
return order
end
function F.crestRollOnce(hero)
local data=S.getData()
local tokens=data and tonumber(data.crestTokens) or 0
if tokens<=farm.crestReserve then
F.setCrestStatus("crests paused, tokens "..tokens.." at reserve "..farm.crestReserve)
return false,"reserve"
end
if F.resolveCrestPrompt then F.resolveCrestPrompt("before crest roll",true) end
data=S.getData() or data
local current=F.currentCrest(data,hero.id)
local ok,res=F.invokeRemote("Crest","roll",hero.id)
local good,msg=F.responseState(ok,res)
if not good then
F.setCrestStatus("crest roll rejected for "..hero.name..": "..msg)
return false,msg
end
farm.crestRolls=farm.crestRolls+1
task.wait(0.5)
local rolled=nil
if type(res)=="table" then
rolled=F.crestParse(res.new) or F.crestParse(res.rolled) or F.crestParse(res.result)
local oldFromRes=F.crestParse(res.old) or F.crestParse(res.current) or F.crestParse(res.previous)
if oldFromRes then current=oldFromRes end
end
if not rolled then rolled=F.crestParse(res) end
if not rolled then
local fresh=S.getData()
rolled=F.currentCrest(fresh,hero.id)
if rolled and current and rolled.id==current.id then rolled=nil end
end
local left=(S.getData() and tonumber(S.getData().crestTokens)) or tokens-1
local choice,why=F.crestChoose(hero.role,rolled,current)
local oldText=current and (current.name.." "..F.crestRarityName(current.r)) or "none"
local newText=rolled and (rolled.name.." "..F.crestRarityName(rolled.r)) or "unknown"
if choice=="new" then
local prompted=F.crestPromptChoice("new")
local kgood,kmsg=true,"prompt"
if not prompted then
local kok,kres=F.invokeRemote("Crest","keep")
kgood,kmsg=F.responseState(kok,kres)
end
F.setCrestStatus(hero.name.." ("..hero.role..") took NEW "..newText.." over old "..oldText..", "..why..(kgood and""or", keep rejected: "..kmsg)..", rolls "..farm.crestRolls..", tokens "..left)
return kgood,kmsg
elseif choice=="old" then
F.crestPromptChoice("old")
F.setCrestStatus(hero.name.." ("..hero.role..") took OLD "..oldText.." over new "..newText..", "..why..", rolls "..farm.crestRolls..", tokens "..left)
return true,"old"
end
local dismissed=F.crestPromptChoice("old")
F.setCrestStatus(hero.name.." ("..hero.role..") rolled new "..newText.." vs old "..oldText..", "..why..(dismissed and ", prompt resolved KEEP OLD before reroll" or "")..", rolls "..farm.crestRolls..", tokens "..left)
return true,"reroll"
end
function F.startCrestsLoop()
if F.farmLoops.crests then return end
F.farmLoops.crests=true
task.spawn(function()
local errors=0
while S.alive and farm.crests do
local data=S.getData()
local tokens=data and tonumber(data.crestTokens) or 0
if tokens<=farm.crestReserve then
F.setCrestStatus("crests paused, tokens "..tokens.." at reserve "..farm.crestReserve..", rechecking")
if not F.waitWhile(60,"crests") then break end
else
local team=F.crestTeamOrder(data)
local target=nil
for _,hero in ipairs(team) do
local cur=F.currentCrest(data,hero.id)
if not (cur and cur.r>=farm.crestMinR and F.crestRoleFit(hero.role,cur)) then
target=hero
break
end
end
if not target then
F.setCrestStatus("crests done, team at minimum rarity, tokens "..tokens)
if not F.waitWhile(60,"crests") then break end
else
local cur=F.currentCrest(data,target.id)
F.setCrestStatus(target.name.." ("..target.role..") current "..(cur and (cur.name.." r"..cur.r) or "none")..", rolling, tokens "..tokens)
local ok,msg=F.crestRollOnce(target)
if ok then
errors=0
else
if msg=="reserve" then
if not F.waitWhile(60,"crests") then break end
else
errors=errors+1
if errors>=3 then
F.setCrestStatus("crests stopped after 3 errors: "..tostring(msg))
farm.crests=false
if UI.crestsToggle then UI.crestsToggle.set(false) end
break
end
end
end
if not F.waitWhile(1.5+math.random()*1.5,"crests") then break end
end
end
end
F.farmLoops.crests=false
end)
end
function F.setCardStatus(a,b)
if F.cardFlags[a] then F.cardDetails[a]=b end
if UI.cardStatus[a]then
UI.cardStatus[a].Text=b
end
end
function F.featureCall(card,action,...)
local ok,result=pcall(action,...)
if not ok then
F.setCardStatus(card,"Error: "..tostring(result).."; auto remains enabled, retrying on next check")
end
return ok,result
end
function F.fireEvent(c,...)
local a=F.getRemote(c)
if not a then
return false,c.." remote missing"
end
local d={...}
local b=select("#",...)
local f,e=pcall(function()
a:FireServer(table.unpack(d,1,b))
end)
return f,e
end
function F.resting()
return os.clock()<(farm.restUntil or 0)
end
function F.collectKeys(f,c,e,b)
if type(f)~="table"or c>2 then
return
end
for d,a in pairs(f)do
if type(a)=="table"then
local g=a.id or a.key
if type(g)=="string"and not b[g]then
b[g]=true
table.insert(e,g)
elseif type(d)=="string"and(a.name or a.hp or a.power)and not b[d]then
b[d]=true
table.insert(e,d)
else
F.collectKeys(a,c+1,e,b)
end
end
end
end
function F.moduleKeyList(c,a)
local b,d={},{}
local e=F.requireModule(c)
if e then
F.collectKeys(e,1,b,d)
end
table.sort(b)
if#b==0 then
return a
end
return b
end
function F.perChapter()
local b=5
pcall(function()
local a=F.requireModule("Shared.Story")
if a and type(a.PerChapter)=="number"and a.PerChapter>0 then
b=a.PerChapter
end
end)
return b
end
function F.storyCap()
local b=65
pcall(function()
local a=F.requireModule("Shared.Story")
if a and type(a.Count)=="number"and a.Count>0 then
b=a.Count
end
end)
return b
end
function F.storyDiffResolved(b)
if farm.storyDiffMode~="Highest Unlocked"then
return tonumber(farm.storyDiffMode)or farm.diff or 1
end
local function a(d)
if type(d)~="table"then
return false
end
for _,c in pairs(d)do
if(tonumber(c)or 0)>0 then
return true
end
end
return false
end
if b and a(b.storyAbyss)then
return 4
end
if b and a(b.storyNight)then
return 3
end
if b and a(b.storyHard)then
return 2
end
return 1
end
function F.storyTargetStage(d)
local c=F.storyCap()
if farm.recommended or farm.priority then return F.frontierLock(d) end
if farm.storyChapter>0 and farm.storyStageSel>0 then
return math.min(c,(farm.storyChapter-1)*F.perChapter()+farm.storyStageSel)
end
local a={}
if d and type(d.story)=="table"then
for f,b in pairs(d.story)do
local e=tonumber(f)
if e then
a[e]=tonumber(b)or 0
end
end
end
if farm.storyPlan=="Three-Star"then
local allClear=true
for b=1,c do if(a[b]or 0)==0 then allClear=false break end end
if allClear then
for b=1,c do
if(a[b]or 0)<3 then
return b
end
end
return c
end
end
if farm.storyPlan=="Repeat"then
local b=1
for e=1,c do
if(a[e]or 0)>0 then
b=e
end
end
return b
end
local highest=0
for b=1,c do
if(a[b]or 0)>0 then highest=b end
end
if highest>=c then
for b=1,c do if(a[b]or 0)==0 then return b end end
return c
end
return highest+1
end
function F.firstUnfinishedStage(data)
local cap=F.storyCap()
local highest=0
if data and type(data.story)=="table" then
for i=1,cap do
if (tonumber(data.story[i]) or tonumber(data.story[tostring(i)]) or 0)>0 then highest=i end
end
end
if highest>=cap then
if data and type(data.story)=="table" then
for i=1,cap do
if (tonumber(data.story[i]) or tonumber(data.story[tostring(i)]) or 0)==0 then return i end
end
end
return cap
end
return highest+1
end
function F.startStoryOnce(caller)
caller=caller or "manual-button"
if F.blockStoryStarter(caller,"frontier") then return false end
local c=S.getData()
local managed=farm.recommended or farm.priority
local _,_,_,_,finished=F.storyProgress(c)
if managed and finished then F.storyDriverStatus("Story complete; no frontier start needed") return false end
if managed and farm.storyNativeOwned then
F.storyDriverStatus("Native AUTO NEXT owns Story; duplicate start blocked")
return false
end
if not c then F.storyDriverStatus("Waiting for player data") return false end
if F.storyBattleActive then
local inStory,storyEv=F.storyBattleActive(c,true)
if inStory then
farm.recActivity="In Story battle ("..tostring(storyEv).."), waiting for stage finish"
if managed then farm.storyNativeOwned=true end
F.storyDriverStatus(farm.recActivity)
return false
end
end
local clear,clearPath=F.storyResultVisible("clear")
local fell,fellPath=F.storyResultVisible("defeat")
if clear or fell then
farm.recActivity="Result screen active, waiting before next Story stage"
if managed then farm.storyNativeOwned=true farm.storyNativeDefeated=fell and true or false end
F.storyDriverStatus(farm.recActivity..": "..tostring(clearPath or fellPath))
return false
end
local rRead,inRaidNow=F.inRaidNow()
if rRead and inRaidNow then
F.storyDriverStatus("Waiting: Raid battle active")
return false
end
if farm.recommended or farm.priority then
F.applyRecStoryAuto("manual drive start")
local confirmed=S.getData()
if not confirmed or confirmed.storyAuto~=true then F.storyDriverStatus("Waiting for game data to confirm AUTO NEXT") return false end
if F.adapt().pending then F.storyDriverStatus("Waiting: another mode has a pending battle") return false end
if os.clock()<(farm.storyRestartAt or 0) then F.storyDriverStatus("Waiting for frontier restart delay") return false end
if os.clock()-(farm.lastStoryStartAt or -10)<8 then F.storyDriverStatus("Waiting for Story start cooldown") return false end
farm.lastStoryStartAt=os.clock()
end
if managed and farm.storyStartBusy then F.storyDriverStatus("Story start request already in flight") return false end
if managed then farm.storyStartBusy=true end
if F.resolveCrestPrompt then F.resolveCrestPrompt("before Story start",true) end
c=S.getData()
local a=F.storyTargetStage(c)
local d=F.storyDiffResolved(c)
if farm.recommended or farm.priority then
local why
a,d,why=F.adaptStoryTarget(c)
F.adapt().reason=why
farm.storyDiffMode=tostring(d)
farm.diff=d
if UI.diffButton then UI.diffButton.Text="   "..d end
end
local function tryStart(stage,diff)
farm.lastStoryCaller=caller
farm.lastStoryStage=stage
F.storyDriverStatus("Sending Story start: "..F.stageLabel(stage).." diff "..diff)
local ok,res=F.invokeRemote("Story","start",stage,diff)
local good,msg=F.responseState(ok,res)
if managed and (res==false or res==nil) then good=false msg="unconfirmed reply: "..tostring(res) end
farm.storyStartNote="stage "..stage.." diff "..diff.." reply "..msg
return good,msg
end
local good,msg=tryStart(a,d)
if managed and msg=="unconfirmed reply: nil" then
farm.storyStartBusy=false
farm.storyNativeOwned=true
F.storyDriverStatus("Story start reply missing; waiting for battle/result evidence, no duplicate start")
return false
end
if not good and F.isBagFullText(msg) then F.markBagFull(msg) end
local usedStage,usedDiff=a,d
if not good and not managed then
if F.isBagFullText and F.isBagFullText(msg) then F.markBagFull(msg) end
if F.resolveCrestPrompt then F.resolveCrestPrompt("Story start rejected, retry",true) end
local retryStage=F.frontierLock(S.getData())
local good2,msg2=tryStart(retryStage,1)
if good2 then
good,msg,usedStage,usedDiff=true,msg2,retryStage,1
a,d=retryStage,1
else
msg="first try stage "..a.." diff "..d..": "..msg.." | retry stage "..retryStage.." diff 1: "..msg2
if F.isBagFullText and F.isBagFullText(msg2) then F.markBagFull(msg2) end
end
end
farm.storyStartBusy=false
if managed then
if good then
farm.storyNativeOwned=true
farm.storyNativeDefeated=false
farm.recActivity="Story start accepted, "..farm.storyStartNote..", waiting transition (Infinity HUD alone is not a blocker)"
else
F.adapt().pending=nil
F.adapt().reason="story start rejected by server: "..msg
farm.recActivity=F.adapt().reason
end
F.setCardStatus("story",F.adaptStatusText(S.getData()))
end
if good then
farm.storyBlockSince=0
farm.storyBlockKey=""
F.refreshFarmStatus("story start stage "..usedStage.." diff "..usedDiff.." accepted, server "..msg)
F.setCardStatus("story","Story stage "..usedStage.." diff "..usedDiff.." start accepted, server "..msg..", waiting transition")
else
F.refreshFarmStatus("story start rejected: "..msg)
F.setCardStatus("story","Story start rejected by server: "..msg)
if F.recommendedStatus then F.recommendedStatus() end
end
F.storyDriverStatus(good and ("Start accepted: "..F.stageLabel(usedStage)..", native AUTO NEXT owns progression") or ("Story start rejected: "..msg))
return good
end
function F.startElemOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before elem start",true) end
local c=S.getData()
local f=c and tonumber(c.elemKeys)or 0
if farm.elemUseKeys and f<=0 then
F.setCardStatus("elem","No elemental keys, waiting")
F.refreshFarmStatus("elem rush waiting for keys")
return false
end
local g=F.moduleKeyList("Shared.ElemRush",{})
local e=farm.elemBoss or g[1]
local h,a
if e then
h,a=F.invokeRemote("Elem","start",e)
else
h,a=F.invokeRemote("Elem","start")
end
local b,d=F.responseState(h,a)
F.setCardStatus("elem",b and("Started "..tostring(e or"default"))
or("Rejected: "..d))
F.refreshFarmStatus("elem rush "..(b and"started"or("rejected: "..d)))
return b
end
function F.startBossRushOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before boss rush start",true) end
local e=F.moduleKeyList("Shared.BossRush",{})
local c=farm.rushBoss or e[1]
local f,a
if c then
f,a=F.invokeRemote("Rush","start",c)
else
f,a=F.invokeRemote("Rush","start")
end
local b,d=F.responseState(f,a)
if b then
farm.rushStarts=farm.rushStarts+1
if farm.rushBankAfter>0 and farm.rushStarts>=farm.rushBankAfter then
F.invokeRemote("Rush","leave")
farm.rushStarts=0
F.setCardStatus("rush","Banked after boss, left rush")
F.refreshFarmStatus("boss rush banked and left")
return b
end
end
F.setCardStatus("rush",b and("Started "..tostring(c or"default")
..", "..farm.rushStarts.." starts")or("Rejected: "..d))
F.refreshFarmStatus("boss rush "..(b and"started"or("rejected: "..d)))
return b
end
function F.startWorldBossOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before world boss start",true) end
local c,b=F.invokeRemote("WorldBoss","view")
if c and type(b)=="table"then
local a=string.lower(tostring(b.state or b.status or""))
if a=="defeated"or a=="gone"or a=="closed"or b.defeated==true then
F.setCardStatus("bosses","World Boss "..(a~=""and a or"unavailable")..", waiting")
F.refreshFarmStatus("world boss unavailable, waiting")
return false
end
end
local f,d=F.invokeRemote("WorldBoss","fight")
local a,e=F.responseState(f,d)
F.setCardStatus("bosses",a and"World Boss fight joined"or("World Boss rejected: "..e))
F.refreshFarmStatus("world boss "..(a and"joined"or("rejected: "..e)))
return a
end
function F.secretBossCheck(force)
if not force and os.clock()-(farm.secretLastCheck or 0)<30 then
return farm.secretActive
end
farm.secretLastCheck=os.clock()
local active=false
local ok,res=F.invokeRemote("Secret","view")
if ok and type(res)=="table" then
local st=string.lower(tostring(res.state or res.status or ""))
if st=="active" or st=="available" or st=="open" or st=="fight" or res.active==true or res.available==true then
active=true
end
if st=="defeated" or st=="gone" or st=="closed" or st=="inactive" or res.defeated==true then
active=false
end
end
if not active then
pcall(function()
local pg=game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
if pg then
for _,obj in ipairs(pg:GetDescendants()) do
if obj:IsA("TextLabel") and obj.Visible then
local t=string.upper(obj.Text or "")
if string.find(t,"SECRET BOSS",1,true) and (string.find(t,"ACTIVE",1,true) or string.find(t,"AVAILABLE",1,true) or string.find(t,"APPEARED",1,true)) then
active=true
break
end
end
end
end
end)
end
farm.secretActive=active
if active then
F.setCardStatus("bosses","SECRET BOSS ACTIVE priority")
end
return active
end
function F.startSecretOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before secret boss start",true) end
if os.clock()<(farm.secretBackoffUntil or 0) then
F.setCardStatus("bosses","Secret Boss backoff, retry soon")
return false
end
local readable,inRaid=F.inRaidNow()
if readable and inRaid then
farm.secretQueued=true
F.setCardStatus("bosses","SECRET BOSS ACTIVE priority, queued after raid")
F.refreshFarmStatus("secret boss queued after raid")
return false
end
farm.secretQueued=false
farm.secretLastTry=os.clock()
local d,b=F.invokeRemote("Secret","fight")
local a,c=F.responseState(d,b)
if a then
farm.secretRejects=0
farm.secretActive=true
else
farm.secretRejects=(farm.secretRejects or 0)+1
if farm.secretRejects>=3 then
farm.secretBackoffUntil=os.clock()+120
farm.secretRejects=0
end
end
F.setCardStatus("bosses",a and"SECRET BOSS ACTIVE priority, fight joined"or("Secret Boss rejected: "..c))
F.refreshFarmStatus("secret boss "..(a and"joined"or("rejected: "..c)))
return a
end
F.guildRejects=0
function F.startGuildOnce()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before guild boss start",true) end
local d=S.getData()
if d and(d.guild==nil or d.guild==""or d.guild==false)then
F.setCardStatus("bosses","Guild Boss: no guild readable")
F.refreshFarmStatus("guild boss skipped, no guild")
return false
end
local e={{n=1},{"boss",n=1},{1,n=1}}
local a="rejected"
for _,c in ipairs(e)do
local h,b
if c[1]==nil then
h,b=F.invokeRemote("Guild","start")
else
h,b=F.invokeRemote("Guild","start",c[1])
end
local f,g=F.responseState(h,b)
if f then
F.guildRejects=0
F.setCardStatus("bosses","Guild Boss fight started")
F.refreshFarmStatus("guild boss started")
return true
end
a=g
task.wait(1+math.random())
end
F.guildRejects=F.guildRejects+1
F.setCardStatus("bosses","Guild Boss rejected ("..F.guildRejects
.."/3), start arg unverified: "..a)
F.refreshFarmStatus("guild boss rejected, arg unverified")
if F.guildRejects>=3 then
farm.guildBoss=false
if UI.farmUiRefs.guildToggle then
UI.farmUiRefs.guildToggle.set(false)
end
F.refreshFarmStatus("guild boss auto off after 3 rejections")
end
return false
end
function F.startChapterOnce()
if F.blockStoryStarter("chapter-speedrun",(farm.runChapter-1)*F.perChapter()+1) then return false end
if F.resolveCrestPrompt then F.resolveCrestPrompt("before chapter start",true) end
if farm.runLimit>0 and farm.chapterRuns>=farm.runLimit then
farm.chapterRun=false
if UI.farmUiRefs.chapterToggle then
UI.farmUiRefs.chapterToggle.set(false)
end
F.setCardStatus("chapter","Run limit reached, "..farm.chapterRuns.." runs")
F.refreshFarmStatus("chapter speedrun limit reached")
return false
end
local d=(farm.runChapter-1)*F.perChapter()+1
local e,b=F.invokeRemote("Story","run",d,farm.runDiff)
local a,c=F.responseState(e,b)
if a then
farm.chapterRuns=farm.chapterRuns+1
end
F.setCardStatus("chapter",a and("Chapter "..farm.runChapter
.." run "..farm.chapterRuns)or("Rejected: "..c))
F.refreshFarmStatus("chapter speedrun "..(a and("run "..farm.chapterRuns)
or("rejected: "..c)))
return a
end
function F.startModeLoop(a,b,c,d)
if F.farmLoops[a]then
return
end
F.farmLoops[a]=true
task.spawn(function()
while S.alive and farm[a]do
if not farm.priority and not F.resting()then
local cards={elemRush="elem",bossRush="rush",worldBoss="bosses",guildBoss="bosses",secretBoss="bosses",chapterRun="chapter"}
F.featureCall(cards[a] or a,function()
if F.resolveCrestPrompt then F.resolveCrestPrompt("before mode start",false) end
d()
end)
end
if not F.waitWhile(math.random(b,c),a)then
break
end
end
F.farmLoops[a]=false
end)
end
F.priorityModes={
{flag="secretBoss",label="Secret Boss",cooldown=45,action=function()F.startSecretOnce()end},
{flag="storyPriority",label="Story",cooldown=8,action=function()F.startStoryOnce("frontier-driver")end},
{flag="raid",label="Raid",cooldown=120,action=function()
local b,a=F.inRaidNow()
if not a then
F.startRaidOnce()
end
end},
{flag="worldBoss",label="World Boss",cooldown=240,action=function()F.startWorldBossOnce()end},
{flag="guildBoss",label="Guild Boss",cooldown=300,action=function()F.startGuildOnce()end},
{flag="elemRush",label="Elemental Rush",cooldown=180,action=function()F.startElemOnce()end},
{flag="bossRush",label="Boss Rush",cooldown=180,action=function()F.startBossRushOnce()end},
{flag="arena",label="Arena",cooldown=600,action=function()
F.setCardStatus("arena","Arena closed, waiting")
end},
{flag="chapterRun",label="Chapter Speedrun",cooldown=150,action=function()F.startChapterOnce()end},
}
F.priorityLast={}
function F.startPriorityLoop()
if F.farmLoops.priority then
return
end
F.farmLoops.priority=true
task.spawn(function()
while S.alive and farm.priority do
local tickOK,tickError=pcall(function()
local blockerState=nil
if F.resting()then
F.setCardStatus("priority","Resting after losses")
else
local a=nil
local secretOn=(farm.secretBoss or farm.recommended) and F.secretBossCheck(false)
local recReady=true
local pdata=S.getData()
if F.resolveCrestPrompt then F.resolveCrestPrompt("priority guard",false) end
F.adaptCheck(pdata)
F.applyRecStoryAuto("Mode Priority manual drive")
if farm.recommended or farm.priority then
local _,_,_,_,rdy=F.recPhase(pdata)
recReady=rdy
end
blockerState=F.handleStoryBlocker(pdata,recReady,secretOn)
local pending=F.adapt().pending
if farm.storyNativeOwned then pending={mode="Story"} end
for _,b in ipairs(F.priorityModes)do
local c=farm[b.flag]
if b.flag=="storyPriority"then
c=farm.recommended or farm.priority
end
if (farm.recommended or farm.priority) and b.flag=="chapterRun" then c=false end
if (farm.recommended or farm.priority) and not recReady and b.flag~="storyPriority" and b.flag~="secretBoss" then
c=false
end
if pending and b.flag~="secretBoss" then
c=false
end
if recReady and b.flag=="storyPriority" and farm.recommended then
local _,_,_,_,storyDone=F.storyProgress(pdata)
if storyDone then c=false end
end
if secretOn and b.flag~="secretBoss" then
c=false
end
if (blockerState=="blocked" or blockerState=="waiting") and b.flag~="secretBoss" then
c=false
end
if blockerState=="retry-story" and b.flag~="storyPriority" and b.flag~="secretBoss" then
c=false
end
if b.flag=="secretBoss" and not secretOn and not farm.secretBoss then
c=false
end
local cd=b.cooldown
if (farm.recommended or farm.priority) and b.flag=="storyPriority" then cd=8 end
local d=F.priorityLast[b.flag]or 0
if c and os.clock()-d>=cd then
a=b
break
end
end
if a then
F.priorityLast[a.flag]=os.clock()
F.setCardStatus("priority",a.flag=="secretBoss" and "SECRET BOSS ACTIVE priority" or (F.adaptStatusText(S.getData())))
F.refreshFarmStatus("priority: "..a.label)
local ok,err=pcall(a.action)
if not ok and a.flag=="storyPriority" then
farm.storyStartBusy=false
F.storyDriverStatus("Story driver error: "..tostring(err))
end
else
F.setCardStatus("priority",blockerState and farm.waveNote~="" and farm.waveNote or (pending and ("In battle: "..F.adaptStatusText(pdata)) or F.adaptStatusText(pdata)))
end
end
end)
if not tickOK then F.storyDriverStatus("Story coordinator error: "..tostring(tickError)) end
if not F.waitWhile(3,"priority")then
break
end
end
F.farmLoops.priority=false
end)
end
function F.startSpecialsLoop()
if F.farmLoops.specials then
return
end
F.farmLoops.specials=true
task.spawn(function()
while S.alive and farm.specials do
local a=S.getData()
if a and type(a.team)=="table"then
for _,b in ipairs(a.team)do
if not S.alive or not farm.specials then
break
end
F.fireEvent("Special",b)
task.wait(0.6+math.random()*0.8)
end
end
if not F.waitWhile(math.random(4,8),"specials")then
break
end
end
F.farmLoops.specials=false
end)
end
function F.startGearAbilitiesLoop()
if F.farmLoops.gearAbilities then
return
end
F.farmLoops.gearAbilities=true
task.spawn(function()
while S.alive and farm.gearAbilities do
local e=S.getData()
local b=0
for _,c in ipairs(F.teamHeroIds(e))do
local d=F.wornGear(e,c)
for f=1,2 do
local a=d[f]
if a then
F.fireEvent("GearAbility",a,f)
b=b+1
task.wait(0.6+math.random()*0.8)
end
end
end
if b==0 then
F.setCardStatus("battle","Gear abilities: no equipped gear readable")
end
if not F.waitWhile(math.random(6,12),"gearAbilities")then
break
end
end
F.farmLoops.gearAbilities=false
end)
end
function F.startWaveLoop()
if F.farmLoops.waveFarm then
return
end
F.farmLoops.waveFarm=true
task.spawn(function()
while S.alive and farm.waveFarm do
if F.blockStoryStarter("wave-farming","wave") then break end
F.fireSetting("opt",{"waveReset",farm.waveResetAfter})
local a=S.getData()
local b=a and tonumber(a.wave)or nil
F.setCardStatus("wave","Wave "..tostring(b or"?")
..", reset after "..farm.waveResetAfter)
if not F.waitWhile(math.random(20,40),"waveFarm")then
break
end
end
F.farmLoops.waveFarm=false
end)
end
function F.startArenaLoop()
if F.farmLoops.arena then
return
end
F.farmLoops.arena=true
task.spawn(function()
while S.alive and farm.arena do
local d,a=F.invokeRemote("Arena","view")
local b,c=F.responseState(d,a)
if b then
F.setCardStatus("arena","Arena state readable: "..c
..". Auto fight waits for opponents.")
else
F.setCardStatus("arena","Arena closed, waiting")
end
F.refreshFarmStatus("arena closed, waiting")
if not F.waitWhile(math.random(180,300),"arena")then
break
end
end
F.farmLoops.arena=false
end)
end
function F.revivePromptVisible()
local a=false
pcall(function()
local c=LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not c then
return
end
for _,b in ipairs(c:GetDescendants())do
if b:IsA("GuiObject")and b.Visible
and string.find(string.lower(b.Name),"revive",1,true)then
a=true
break
end
end
end)
return a
end
function F.startRecoveryLoop()
if F.farmLoops.recovery then
return
end
F.farmLoops.recovery=true
task.spawn(function()
local a=false
while S.alive and(farm.retryDefeat or farm.useRevive)do
local b=F.revivePromptVisible()
if b and not a then
farm.losses=farm.losses+1
local e=S.getData()
local c=e and tonumber(e.reviveTokens)or 0
if farm.useRevive and c>farm.keepRevives then
local h,d=F.invokeRemote("Revive","token")
local f,g=F.responseState(h,d)
F.setCardStatus("recovery",f and"Revive token used, "
..(c-1).." left"or("Revive rejected: "..g))
F.refreshFarmStatus("recovery revive token")
elseif farm.retryDefeat and (farm.recommended or farm.priority) then
F.blockStoryStarter("recovery-retry","defeat")
F.setCardStatus("recovery","Defeat detected, adaptive mode drops difficulty and switches target")
F.refreshFarmStatus("recovery adaptive switch, no same-fight retry")
elseif farm.retryDefeat then
local h,d=F.invokeRemote("Revive","again")
local f,g=F.responseState(h,d)
F.setCardStatus("recovery",f and"Retrying after defeat"
or("Retry rejected: "..g))
F.refreshFarmStatus("recovery retry")
end
if farm.restAfterLosses>0 and farm.losses>=farm.restAfterLosses then
farm.restUntil=os.clock()+farm.restDuration
farm.losses=0
F.setCardStatus("recovery","Resting "..farm.restDuration.."s after losses")
F.refreshFarmStatus("recovery resting")
end
elseif not b then
F.setCardStatus("recovery","Watching for defeat prompt, losses "
..farm.losses)
end
a=b
task.wait(3+math.random()*3)
end
F.farmLoops.recovery=false
end)
end
function F.applyModeTeam()
local c=S.getData()
if farm.modeTeamSlot==0 then
F.setCardStatus("modeTeams","Current team kept for "..farm.modeTeamMode)
F.refreshFarmStatus("mode team current")
return
end
local b=nil
if c and type(c.teams)=="table"then
local a=c.teams[farm.modeTeamSlot]or c.teams[tostring(farm.modeTeamSlot)]
if type(a)=="table"then
if type(a[1])=="string"then
b=a
elseif type(a.team)=="table"then
b=a.team
elseif type(a.heroes)=="table"then
b=a.heroes
end
end
end
if not b or#b==0 then
F.setCardStatus("modeTeams","Saved team "..farm.modeTeamSlot
.." structure unreadable, not applied")
F.refreshFarmStatus("mode team unreadable")
return
end
local d,a=F.fireEvent("SetTeam",b)
F.setCardStatus("modeTeams",d and("Applied team "..farm.modeTeamSlot
.." for "..farm.modeTeamMode)or("SetTeam failed: "..tostring(a):sub(1,50)))
F.refreshFarmStatus("mode team applied")
end
UI.battleToggle,UI.raidToggle,UI.claimToggle,UI.hatchToggle,UI.afkToggle=nil,nil,nil,nil,nil
function F.applyStoryMode(a,c)
if farm.recommended or farm.priority then
if a~=false then F.blockStoryStarter("story-auto-dropdown",tostring(a)) end
a=true
farm.storyPlan="Progress"
end
farm.storyMode=a
if UI.storyModeButton then
local b="Off"
if a==true then
b="Next"
elseif a=="repeat"then
b="Repeat"
end
UI.storyModeButton.Text="   "..b
end
if c then
local d,b=F.fireSetting("storyAuto",a)
if not d then
F.refreshFarmStatus("storyAuto failed: "..tostring(b):sub(1,60))
return
end
end
F.refreshFarmStatus()
end
UI.storyCard=S.card(UI.farmLeft,UDim2.new(1,0,0,504),UDim2.new(0,0,0,0))
UI.storyCard.LayoutOrder=4
S.cardHeader(UI.storyCard,"Story")
UI.cardStatus.story=S.statusBlock(UI.storyCard,56)
UI.storyModeButton=S.field(UI.storyCard,"Auto Story","Off",112)
UI.storyPlanButton=S.field(UI.storyCard,"Plan","Progress",178)
UI.diffButton=S.field(UI.storyCard,"Difficulty","Highest Unlocked",244)
UI.storyChapterButton=S.field(UI.storyCard,"Chapter","Auto",310)
UI.storyStageButton=S.field(UI.storyCard,"Stage","Auto",376)
UI.startStoryButton=S.button(UI.storyCard,"Start Story",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,446))
UI.bindDropdown(UI.storyModeButton,
function()return{"Off","Next","Repeat"}end,
function()
return farm.storyMode==true and"Next"
or farm.storyMode=="repeat"and"Repeat"or"Off"
end,
function(_,a)
if a=="Next"then
F.applyStoryMode(true,true)
elseif a=="Repeat"then
F.applyStoryMode("repeat",true)
else
F.applyStoryMode(false,true)
end
end)
UI.bindDropdown(UI.storyPlanButton,
function()return{"Progress","Repeat","Three-Star"}end,
function()return farm.storyPlan end,
function(_,a)
if farm.recommended or farm.priority then
if a~="Progress" then F.blockStoryStarter("story-plan-dropdown",a) end
a="Progress"
end
farm.storyPlan=a
if farm.storyPlan=="Repeat"and farm.storyMode==true then
F.applyStoryMode("repeat",true)
elseif farm.storyPlan~="Repeat"and farm.storyMode=="repeat"then
F.applyStoryMode(true,true)
end
F.refreshFarmStatus("story plan "..farm.storyPlan)
end)
UI.bindDropdown(UI.diffButton,
function()return{"Highest Unlocked","1","2","3","4"}end,
function()return farm.storyDiffMode end,
function(_,a)
farm.storyDiffMode=a
farm.diff=tonumber(farm.storyDiffMode)or farm.diff
end)
UI.bindDropdown(UI.storyChapterButton,
function()
local a={"Auto"}
for b=1,13 do
table.insert(a,tostring(b))
end
return a
end,
function()
return farm.storyChapter==0 and"Auto"or tostring(farm.storyChapter)
end,
function(_,a)
if (farm.recommended or farm.priority) and a~="Auto" then F.blockStoryStarter("story-chapter-selector",a) a="Auto" end
farm.storyChapter=a=="Auto"and 0
or(tonumber(a)or 0)
end)
UI.bindDropdown(UI.storyStageButton,
function()return{"Auto","1","2","3","4","5"}end,
function()
return farm.storyStageSel==0 and"Auto"or tostring(farm.storyStageSel)
end,
function(_,a)
if (farm.recommended or farm.priority) and a~="Auto" then F.blockStoryStarter("story-stage-selector",a) a="Auto" end
farm.storyStageSel=a=="Auto"and 0
or(tonumber(a)or 0)
end)
S.connect(UI.startStoryButton.MouseButton1Click,function()
task.spawn(function()F.startStoryOnce("manual-button")end)
end)
UI.raidCard=S.card(UI.farmLeft,UDim2.new(1,0,0,344),UDim2.new(0,0,0,0))
UI.raidCard.LayoutOrder=5
S.cardHeader(UI.raidCard,"Raid")
UI.cardStatus.raid=S.statusBlock(UI.raidCard,56)
S.toggleRowLabel(UI.raidCard,"Auto Raid",112)
UI.raidToggle=S.toggle(UI.raidCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.raid=a
farm.manualRaid=a and not farm.recommended and not farm.priority or false
if a and (farm.recommended or farm.priority) then
F.killGameAutos("manual raid blocked by story gate")
F.refreshFarmStatus("raid toggle noted, game raidAuto kept OFF, story gate controls raid")
if F.recommendedStatus then F.recommendedStatus() end
F.startRaidLoop()
return
end
if a then
F.startRaidLoop()
end
local c,b=F.fireSetting("raidAuto",a)
if not c then
F.refreshFarmStatus("raidAuto failed: "..tostring(b):sub(1,60))
else
F.refreshFarmStatus()
end
end)
UI.raidBossButton=S.field(UI.raidCard,"Boss","raid_gun",156)
UI.raidDiffButton=S.field(UI.raidCard,"Difficulty","NORMAL",222)
UI.farmUiRefs.raidBossButton=UI.raidBossButton
UI.farmUiRefs.raidDiffButton=UI.raidDiffButton
UI.startRaidButton=S.button(UI.raidCard,"Start Raid",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,288))
S.connect(UI.startRaidButton.MouseButton1Click,function()
task.spawn(function()
F.startRaidOnce()
end)
end)
UI.bindDropdown(UI.raidBossButton,
function()return F.raidBossList()end,
function()return farm.raidBoss end,
function(b,a)
farm.raidBossIndex=b
farm.raidBoss=a
end)
F.raidDiffNames={"NORMAL","NIGHTMARE","ABYSS"}
UI.bindDropdown(UI.raidDiffButton,
function()return F.raidDiffNames end,
function()return F.raidDiffNames[farm.raidDiff]end,
function(a)
farm.raidDiff=a
end)
UI.summonCard=S.card(UI.farmLeft,UDim2.new(1,0,0,330),UDim2.new(0,0,0,0))
UI.summonCard.LayoutOrder=8
S.cardHeader(UI.summonCard,"Summon")
UI.cardStatus.summon=S.statusBlock(UI.summonCard,56)
S.toggleRowLabel(UI.summonCard,"Auto Summon x50",112)
UI.summonToggle=S.toggle(UI.summonCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.summon=a
if a then
F.startSummonLoop()
end
F.refreshFarmStatus()
end)
UI.bannerButton=S.field(UI.summonCard,"Banner","Standard",156)
UI.gemFloorButton=S.field(UI.summonCard,"Gem Reserve","0",222)
S.note(UI.summonCard,"Spends 5000 gems per x50 pull, skip animation on. Auto All never enables it.",288,34)
UI.bindDropdown(UI.bannerButton,
function()
local a={}
for _,b in ipairs(F.bannerList())do
table.insert(a,b.name)
end
return a
end,
function()
local b=F.bannerList()
local a=b[farm.bannerIndex]
return a and a.name or"Standard"
end,
function(a)
farm.bannerIndex=a
end)
UI.bindDropdown(UI.gemFloorButton,
function()return{"0","5000","20000","50000"}end,
function()return tostring(farm.gemFloor)end,
function(_,a)
farm.gemFloor=tonumber(a)or 0
end)
UI.rewardsCard=S.card(UI.farmLeft,UDim2.new(1,0,0,282),UDim2.new(0,0,0,0))
UI.rewardsCard.LayoutOrder=9
S.cardHeader(UI.rewardsCard,"Rewards")
UI.cardStatus.rewards=S.statusBlock(UI.rewardsCard,56)
S.toggleRowLabel(UI.rewardsCard,"Auto Claim",112)
UI.claimToggle=S.toggle(UI.rewardsCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.claim=a
if a then
F.startClaimLoop()
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.rewardsCard,"Auto Hatch Eggs",156)
UI.hatchToggle=S.toggle(UI.rewardsCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.hatch=a
if a then
F.startHatchLoop()
end
F.refreshFarmStatus()
end)
UI.claimNowButton=S.button(UI.rewardsCard,"Claim Now",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,200))
S.note(UI.rewardsCard,"Auto Hatch consumes your pet and beast eggs.",250,18)
S.connect(UI.claimNowButton.MouseButton1Click,function()
task.spawn(function()
local a=F.claimAll()
F.refreshFarmStatus("claimed "..a.." checks")
end)
end)

UI.taiyakiCard=S.card(UI.farmRight,UDim2.new(1,0,0,282),UDim2.new(0,0,0,0))
UI.taiyakiCard.LayoutOrder=9
S.cardHeader(UI.taiyakiCard,"Taiyaki")
UI.cardStatus.taiyaki=S.statusBlock(UI.taiyakiCard,56)
S.toggleRowLabel(UI.taiyakiCard,"Auto Taiyaki",112)
UI.taiyakiToggle=S.toggle(UI.taiyakiCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.taiyaki=a
if a then
F.taiyakiStatus("Auto Taiyaki on, checking buff and stock")
F.startTaiyakiLoop()
else
F.taiyakiStatus("Auto Taiyaki off")
end
F.refreshFarmStatus()
end)
UI.taiyakiEatButton=S.button(UI.taiyakiCard,"Eat Taiyaki Now",
UDim2.new(0.5,-24,0,42),UDim2.new(0,18,0,156))
UI.taiyakiCookButton=S.button(UI.taiyakiCard,"Cook Taiyaki Now",
UDim2.new(0.5,-24,0,42),UDim2.new(0.5,6,0,156))
S.note(UI.taiyakiCard,"Keeps +10% gems buff stacked to 5 hours, cooks from ingredient stock to keep 5 Taiyaki ready. Never replaces a different food.",210,52)
S.connect(UI.taiyakiEatButton.MouseButton1Click,function()
task.spawn(function()F.taiyakiEatNow(true)end)
end)
S.connect(UI.taiyakiCookButton.MouseButton1Click,function()
task.spawn(F.taiyakiCookNow)
end)
UI.equipCard=S.card(UI.farmRight,UDim2.new(1,0,0,518),UDim2.new(0,0,0,0))
UI.equipCard.LayoutOrder=9
S.cardHeader(UI.equipCard,"Equip Best")
UI.cardStatus.equip=S.statusBlock(UI.equipCard,56)
S.toggleRowLabel(UI.equipCard,"Auto Best Heroes",112)
UI.bestHeroToggle=S.toggle(UI.equipCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.bestHeroes=a
if a then
F.startEquipLoop("bestHeroes",function()F.equipBestHeroes()end)
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.equipCard,"Auto Best Pet",156)
UI.bestPetToggle=S.toggle(UI.equipCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.bestPet=a
if a then
F.startEquipLoop("bestPet",F.equipBestPet)
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.equipCard,"Auto Best Gear",200)
UI.bestGearToggle=S.toggle(UI.equipCard,UDim2.new(1,-18,0,218),false,
function(a)
farm.bestGear=a
if a then
F.gearRejected={}
F.startEquipLoop("bestGear",F.equipBestGear)
end
F.refreshFarmStatus()
end)
UI.slot4Button=S.field(UI.equipCard,"Slot 4 Role","Tank",246)
UI.bindDropdown(UI.slot4Button,
function()return{"Tank","Damage","Best Power"}end,
function()return farm.slot4 end,
function(_,optionLabel)
farm.slot4=optionLabel
F.refreshFarmStatus("slot 4 role "..farm.slot4)
end)
UI.equipHeroesButton=S.button(UI.equipCard,"Equip Best Heroes Now",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,312))
UI.equipPetButton=S.button(UI.equipCard,"Equip Best Pet Now",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,364))
UI.equipGearButton=S.button(UI.equipCard,"Equip Best Gear Now",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,416))
S.note(UI.equipCard,"Team: DPS carry, support, healer, slot 4 choice. Gear scored by hero role, 2 pieces each.",468,42)
S.connect(UI.equipHeroesButton.MouseButton1Click,function()
task.spawn(F.equipBestHeroes)
end)
S.connect(UI.equipPetButton.MouseButton1Click,function()
task.spawn(function()
F.equipBestPet(true)
end)
end)
S.connect(UI.equipGearButton.MouseButton1Click,function()
task.spawn(function()
F.gearRejected={}
F.equipBestGear(true)
end)
end)
UI.upgradesCard=S.card(UI.farmRight,UDim2.new(1,0,0,306),UDim2.new(0,0,0,0))
UI.upgradesCard.LayoutOrder=10
S.cardHeader(UI.upgradesCard,"Upgrades")
UI.cardStatus.upgrades=S.statusBlock(UI.upgradesCard,56)
S.toggleRowLabel(UI.upgradesCard,"Auto Level 60/80, Spend All Scrolls",112)
UI.level80Toggle=S.toggle(UI.upgradesCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.level80=a
if a then
F.setUpgradeStatus("level 80 auto on, checking team")
F.startLevel80Loop()
else
F.setUpgradeStatus("level 80 auto off")
end
end)
S.toggleRowLabel(UI.upgradesCard,"Auto Dupe All +5",156)
UI.dupe5Toggle=S.toggle(UI.upgradesCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.dupe5=a
if a then
F.setUpgradeStatus("dupe all +5 auto on, team first then every owned hero")
F.startDupe5Loop()
else
F.setUpgradeStatus("dupe all +5 auto off")
end
end)
S.toggleRowLabel(UI.upgradesCard,"Auto Gear +5",200)
UI.gear5Toggle=S.toggle(UI.upgradesCard,UDim2.new(1,-18,0,218),false,
function(a)
farm.gear5=a
if a then
F.setUpgradeStatus("gear +5 auto on, checking equipped gear")
F.startGear5Loop()
else
F.setUpgradeStatus("gear +5 auto off")
end
end)
S.note(UI.upgradesCard,"Spends ALL XP scrolls, no reserve. Team deck first: carry, support, healer, slot 4, each to 60, awaken, then 80. Other heroes by power after team is 80.",246,42)
UI.crestsCard=S.card(UI.farmRight,UDim2.new(1,0,0,330),UDim2.new(0,0,0,0))
UI.crestsCard.LayoutOrder=11
S.cardHeader(UI.crestsCard,"Crests")
UI.cardStatus.crests=S.statusBlock(UI.crestsCard,56)
S.toggleRowLabel(UI.crestsCard,"Auto Crests",112)
UI.crestsToggle=S.toggle(UI.crestsCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.crests=a
if a then
F.setCrestStatus("crests auto on, checking team")
F.startCrestsLoop()
else
F.setCrestStatus("crests auto off")
end
end)
UI.crestMinButton=S.field(UI.crestsCard,"Minimum Rarity","Legendary",156)
UI.crestReserveButton=S.field(UI.crestsCard,"Token Reserve","0",222)
UI.bindDropdown(UI.crestMinButton,
function()return{"Epic","Legendary","Mythic","Secret"}end,
function()return farm.crestMinR>=5 and"Secret"or farm.crestMinR>=4 and"Mythic"or farm.crestMinR<=2 and"Epic"or"Legendary"end,
function(_,a)
farm.crestMinR=a=="Secret"and 5 or a=="Mythic"and 4 or a=="Epic"and 2 or 3
F.setCrestStatus("crest minimum "..a)
end)
UI.bindDropdown(UI.crestReserveButton,
function()return{"0","100","500"}end,
function()return tostring(farm.crestReserve)end,
function(_,a)
farm.crestReserve=tonumber(a)or 0
end)
UI.crestRollButton=S.button(UI.crestsCard,"Roll Crest for Carry",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,288))
S.connect(UI.crestRollButton.MouseButton1Click,function()
task.spawn(function()
local team=F.crestTeamOrder(S.getData())
if team[1] then
F.crestRollOnce(team[1])
else
F.setCrestStatus("crests: no team readable")
end
end)
end)
UI.sessionCard=S.card(UI.farmRight,UDim2.new(1,0,0,218),UDim2.new(0,0,0,0))
UI.sessionCard.LayoutOrder=12
S.cardHeader(UI.sessionCard,"Session")
UI.cardStatus.session=S.statusBlock(UI.sessionCard,56)
S.toggleRowLabel(UI.sessionCard,"Auto Battle",112)
UI.battleToggle=S.toggle(UI.sessionCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.battle=a
local c,b=F.fireSetting("auto",a)
if not c then
F.refreshFarmStatus("auto failed: "..tostring(b):sub(1,60))
else
F.refreshFarmStatus()
end
end)
S.toggleRowLabel(UI.sessionCard,"Anti AFK",156)
UI.afkToggle=S.toggle(UI.sessionCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.afk=a
if a then
F.startAfkLoop()
end
F.refreshFarmStatus()
end)
UI.cycleFields=UI.cycleFields or{}
function F.cycleField(g,e,b,y,d)
local f=1
local h=S.field(g,e,b[1],y)
UI.cycleFields[e]={button=h,options=b,set=function(v)
for i,o in ipairs(b)do
if o==v then
f=i
h.Text="   "..o
if d then d(o,i)end
return true
end
end
return false
end}
UI.bindDropdown(h,
function()return b end,
function()return b[f]end,
function(a,c)
f=a
if d then
d(c,a)
end
end)
return h
end
UI.priorityCard=S.card(UI.farmLeft,UDim2.new(1,0,0,226),UDim2.new(0,0,0,0))
UI.priorityCard.LayoutOrder=3
S.cardHeader(UI.priorityCard,"Mode Priority")
UI.cardStatus.priority=S.statusBlock(UI.priorityCard,56)
S.toggleRowLabel(UI.priorityCard,"First Ready Mode Wins",112)
UI.priorityToggle=S.toggle(UI.priorityCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.priority=a
if a then
farm.storyAutoOffSent=false
F.clearStoryRepeatState()
F.lockStoryDriver("Mode Priority on")
F.applyRecStoryAuto("Mode Priority on, norepeat")
F.startPriorityLoop()
end
F.refreshFarmStatus()
end)
S.note(UI.priorityCard,"Order: Secret Boss, Story first until done, then Raid and other modes. Infinity Wave is left automatically unless Wave Farming is manually ON.",156,58)
UI.elemCard=S.card(UI.farmLeft,UDim2.new(1,0,0,282),UDim2.new(0,0,0,0))
UI.elemCard.LayoutOrder=6
S.cardHeader(UI.elemCard,"Elemental Rush")
UI.cardStatus.elem=S.statusBlock(UI.elemCard,56)
S.toggleRowLabel(UI.elemCard,"Auto Elemental Rush",112)
UI.elemToggle=S.toggle(UI.elemCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.elemRush=a
if a then
F.startModeLoop("elemRush",90,180,F.startElemOnce)
end
F.refreshFarmStatus()
end)
UI.elemBossButton=S.field(UI.elemCard,"Boss","None",156)
UI.bindDropdown(UI.elemBossButton,
function()return F.moduleKeyList("Shared.ElemRush",{"None"})end,
function()return farm.elemBoss or"None"end,
function(b,a)
farm.elemBossIndex=b
farm.elemBoss=a~="None"and a or nil
end)
S.toggleRowLabel(UI.elemCard,"Use Elemental Keys",226)
UI.elemKeysToggle=S.toggle(UI.elemCard,UDim2.new(1,-18,0,244),false,
function(a)
farm.elemUseKeys=a
F.refreshFarmStatus()
end)
UI.rushCard=S.card(UI.farmLeft,UDim2.new(1,0,0,292),UDim2.new(0,0,0,0))
UI.rushCard.LayoutOrder=7
S.cardHeader(UI.rushCard,"Boss Rush")
UI.cardStatus.rush=S.statusBlock(UI.rushCard,56)
S.toggleRowLabel(UI.rushCard,"Auto Boss Rush",112)
UI.rushToggle=S.toggle(UI.rushCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.bossRush=a
F.fireSetting("opt",{"rushAuto",a})
if a then
F.startModeLoop("bossRush",90,180,F.startBossRushOnce)
end
F.refreshFarmStatus()
end)
UI.rushBossButton=S.field(UI.rushCard,"Boss","None",156)
UI.bindDropdown(UI.rushBossButton,
function()return F.moduleKeyList("Shared.BossRush",{"None"})end,
function()return farm.rushBoss or"None"end,
function(b,a)
farm.rushBossIndex=b
farm.rushBoss=a~="None"and a or nil
end)
F.cycleField(UI.rushCard,"Bank After Boss (0 = never)",{"0","1","3","5"},222,
function(a)
farm.rushBankAfter=tonumber(a)or 0
farm.rushStarts=0
end)
UI.bossesCard=S.card(UI.farmRight,UDim2.new(1,0,0,252),UDim2.new(0,0,0,0))
UI.bossesCard.LayoutOrder=1
S.cardHeader(UI.bossesCard,"Scheduled and Secret Bosses")
UI.cardStatus.bosses=S.statusBlock(UI.bossesCard,56)
S.toggleRowLabel(UI.bossesCard,"Auto World Boss",112)
UI.worldBossToggle=S.toggle(UI.bossesCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.worldBoss=a
if a then
F.startModeLoop("worldBoss",60,180,F.startWorldBossOnce)
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.bossesCard,"Auto Guild Boss",156)
UI.guildToggle=S.toggle(UI.bossesCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.guildBoss=a
F.guildRejects=0
if a then
F.startModeLoop("guildBoss",60,180,F.startGuildOnce)
end
F.refreshFarmStatus()
end)
UI.farmUiRefs.guildToggle=UI.guildToggle
S.toggleRowLabel(UI.bossesCard,"Auto Secret Boss",200)
UI.secretToggle=S.toggle(UI.bossesCard,UDim2.new(1,-18,0,218),false,
function(a)
farm.secretBoss=a
if a then
F.startModeLoop("secretBoss",30,60,function() if F.secretBossCheck(true) or farm.secretBoss then F.startSecretOnce() end end)
end
F.refreshFarmStatus()
end)
UI.battleCard=S.card(UI.farmRight,UDim2.new(1,0,0,270),UDim2.new(0,0,0,0))
UI.battleCard.LayoutOrder=2
S.cardHeader(UI.battleCard,"Battle Controls")
UI.cardStatus.battle=S.statusBlock(UI.battleCard,56)
S.toggleRowLabel(UI.battleCard,"Auto Specials",112)
UI.specialsToggle=S.toggle(UI.battleCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.specials=a
if a then
F.startSpecialsLoop()
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.battleCard,"Auto Gear Abilities",156)
UI.gearAbilitiesToggle=S.toggle(UI.battleCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.gearAbilities=a
if a then
F.startGearAbilitiesLoop()
end
F.refreshFarmStatus()
end)
F.cycleField(UI.battleCard,"Battle Speed",{"Game Setting","1","2","3"},200,
function(a)
farm.battleSpeed=a
if a~="Game Setting"then
local c,b=F.fireSetting("speed",tonumber(a))
if not c then
F.refreshFarmStatus("battle speed failed: "..tostring(b):sub(1,50))
else
F.refreshFarmStatus("battle speed "..a)
end
end
end)
UI.chapterCard=S.card(UI.farmRight,UDim2.new(1,0,0,358),UDim2.new(0,0,0,0))
UI.chapterCard.LayoutOrder=3
S.cardHeader(UI.chapterCard,"Chapter Speedruns")
UI.cardStatus.chapter=S.statusBlock(UI.chapterCard,56)
S.toggleRowLabel(UI.chapterCard,"Auto Chapter Speedruns",112)
UI.chapterToggle=S.toggle(UI.chapterCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.chapterRun=a
if a and F.blockStoryStarter("chapter-toggle","chapter") then a=false farm.chapterRun=false if UI.chapterToggle then UI.chapterToggle.set(false) end end
if a then
farm.chapterRuns=0
F.startModeLoop("chapterRun",60,120,F.startChapterOnce)
end
F.refreshFarmStatus()
end)
UI.farmUiRefs.chapterToggle=UI.chapterToggle
F.cycleField(UI.chapterCard,"Run Chapter",
{"1","2","3","4","5","6","7","8","9","10","11","12","13"},156,
function(a)
farm.runChapter=tonumber(a)or 1
end)
F.cycleField(UI.chapterCard,"Run Difficulty",{"1","2","3","4"},222,
function(a)
farm.runDiff=tonumber(a)or 1
end)
F.cycleField(UI.chapterCard,"Run Limit (0 = endless)",{"0","5","10","20"},288,
function(a)
farm.runLimit=tonumber(a)or 0
end)
UI.waveCard=S.card(UI.farmRight,UDim2.new(1,0,0,226),UDim2.new(0,0,0,0))
UI.waveCard.LayoutOrder=4
S.cardHeader(UI.waveCard,"Wave Farming")
UI.cardStatus.wave=S.statusBlock(UI.waveCard,56)
S.toggleRowLabel(UI.waveCard,"Wave Reset Farm",112)
UI.waveToggle=S.toggle(UI.waveCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.waveFarm=a
if a and F.blockStoryStarter("wave-toggle","wave") then a=false farm.waveFarm=false if UI.waveToggle then UI.waveToggle.set(false) end end
if a then
F.startWaveLoop()
else
F.fireSetting("opt",{"waveReset",0})
end
F.refreshFarmStatus()
end)
F.cycleField(UI.waveCard,"Reset After Wave",{"50","10","25","100"},156,
function(a)
farm.waveResetAfter=tonumber(a)or 50
end)
UI.arenaCard=S.card(UI.farmRight,UDim2.new(1,0,0,336),UDim2.new(0,0,0,0))
UI.arenaCard.LayoutOrder=5
S.cardHeader(UI.arenaCard,"Arena")
UI.cardStatus.arena=S.statusBlock(UI.arenaCard,56)
S.toggleRowLabel(UI.arenaCard,"Auto Arena",112)
UI.arenaToggle=S.toggle(UI.arenaCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.arena=a
if a then
F.startArenaLoop()
end
F.refreshFarmStatus()
end)
F.cycleField(UI.arenaCard,"Opponent Power (%)",{"100","50","75","125","150"},156,
function(a)
farm.arenaPower=tonumber(a)or 100
end)
F.cycleField(UI.arenaCard,"Session Fight Limit",{"20","5","10","50"},222,
function(a)
farm.arenaLimit=tonumber(a)or 20
end)
S.note(UI.arenaCard,"Arena is currently closed by the game. This automation waits and rechecks every few minutes.",288,36)
UI.recoveryCard=S.card(UI.farmRight,UDim2.new(1,0,0,402),UDim2.new(0,0,0,0))
UI.recoveryCard.LayoutOrder=6
S.cardHeader(UI.recoveryCard,"Recovery")
UI.cardStatus.recovery=S.statusBlock(UI.recoveryCard,56)
S.toggleRowLabel(UI.recoveryCard,"Auto Retry On Defeat",112)
UI.retryToggle=S.toggle(UI.recoveryCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.retryDefeat=a
if a and F.blockStoryStarter("recovery-toggle","defeat") then a=false farm.retryDefeat=false if UI.retryToggle then UI.retryToggle.set(false) end end
if a then
F.startRecoveryLoop()
end
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.recoveryCard,"Use Revive Tokens",156)
UI.reviveToggle=S.toggle(UI.recoveryCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.useRevive=a
if a then
F.startRecoveryLoop()
end
F.refreshFarmStatus()
end)
F.cycleField(UI.recoveryCard,"Keep Revives",{"0","5","10"},200,
function(a)
farm.keepRevives=tonumber(a)or 0
end)
F.cycleField(UI.recoveryCard,"Rest After Losses (0 = off)",{"3","0","5"},266,
function(a)
farm.restAfterLosses=tonumber(a)or 0
end)
F.cycleField(UI.recoveryCard,"Rest Duration (seconds)",{"60","30","120"},332,
function(a)
farm.restDuration=tonumber(a)or 60
end)
UI.modeTeamsCard=S.card(UI.farmRight,UDim2.new(1,0,0,304),UDim2.new(0,0,0,0))
UI.modeTeamsCard.LayoutOrder=7
S.cardHeader(UI.modeTeamsCard,"Mode Teams")
UI.cardStatus.modeTeams=S.statusBlock(UI.modeTeamsCard,56)
F.cycleField(UI.modeTeamsCard,"Mode",
{"Story","Raid","Boss Rush","Elemental Rush","World Boss","Arena"},112,
function(a)
farm.modeTeamMode=a
end)
F.cycleField(UI.modeTeamsCard,"Saved Team",{"Current","1","2","3","4"},178,
function(a)
farm.modeTeamSlot=a=="Current"and 0 or(tonumber(a)or 0)
end)
UI.applyTeamButton=S.button(UI.modeTeamsCard,"Apply Team",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,248))
S.connect(UI.applyTeamButton.MouseButton1Click,function()
task.spawn(F.applyModeTeam)
end)
UI.rotationCard=S.card(UI.farmRight,UDim2.new(1,0,0,248),UDim2.new(0,0,0,0))
UI.rotationCard.LayoutOrder=8
S.cardHeader(UI.rotationCard,"Raid Rotation")
UI.cardStatus.rotation=S.statusBlock(UI.rotationCard,56)
S.toggleRowLabel(UI.rotationCard,"Rotate Selected Raid Bosses",112)
UI.rotateToggle=S.toggle(UI.rotationCard,UDim2.new(1,-18,0,130),false,
function(a)
farm.raidRotate=a
F.refreshFarmStatus()
end)
S.toggleRowLabel(UI.rotationCard,"Choose Difficulty by Team Power",156)
UI.powerDiffToggle=S.toggle(UI.rotationCard,UDim2.new(1,-18,0,174),false,
function(a)
farm.raidPowerDiff=a
F.refreshFarmStatus()
end)
S.note(UI.rotationCard,"Rotation cycles the Raid boss each start. Power difficulty picks NORMAL, NIGHTMARE, or ABYSS from team power.",200,40)
UI.recommendedCard=S.card(UI.farmLeft,UDim2.new(1,0,0,336),UDim2.new(0,0,0,0))
UI.recommendedCard.LayoutOrder=2
S.cardHeader(UI.recommendedCard,"Recommended Setting | "..S.version)
UI.cardStatus.recommended=S.statusBlock(UI.recommendedCard,56)
UI.cardStatus.recommended.Size=UDim2.new(1,-36,0,66)
S.toggleRowLabel(UI.recommendedCard,"Recommended AFK Preset",146)
function F.recommendedStatus()
if not farm.recommended then
UI.cardStatus.recommended.Text=S.version.." Off. Story starts at the frontier, then native AUTO NEXT owns progression."
return
end
local data=S.getData()
local gems=data and tonumber(data.gems) or 0
local phase,power,minLv,avgLv,ready,reason=F.recPhase(data)
local activity=farm.secretActive and "SECRET BOSS ACTIVE priority" or ((farm.waveNote~="" and os.clock()-(farm.waveNoteAt or 0)<90) and farm.waveNote or F.adaptStatusText(data))
local nextStep
local backoffLeft=math.ceil((farm.recBackoffUntil or 0)-os.clock())
if backoffLeft>0 then
nextStep="raid retry in "..math.ceil(backoffLeft/60).." min after defeat, story farm easier target"
elseif not ready then
nextStep=(farm.waveNote~="" and os.clock()-(farm.waveNoteAt or 0)<90) and farm.waveNote or ("finish story first ("..reason..")")
elseif phase=="Phase 3 Settle" then
nextStep="raid loop, summon x50 at 5000 gems"
else
nextStep="raid easy to hard, 3 wins scale up, death scales down"
end
UI.cardStatus.recommended.Text=S.version.." | Story: "..(farm.storyDriverNote or "Waiting for driver").." | "..phase.." | power "..power.." lv min "..minLv.." avg "..avgLv.." | "..activity.." | Next: "..nextStep.." | gems "..gems.." pulls "..farm.summonPulls.." | "..(farm.taiyakiNote~="" and farm.taiyakiNote or "Auto Taiyaki +10% gems")..(farm.storyAutoNote and farm.storyAutoNote~="" and " | "..farm.storyAutoNote or "")..(farm.gameAutoKillNote~="" and " | "..farm.gameAutoKillNote or "")
end
function F.attachTelemetry(snap,data)
if type(snap)~="table"or type(data)~="table"then return end
snap.scriptVersion=S.version
local accLv=tonumber(data.level or data.playerLevel)
if accLv and accLv>0 then snap.level=math.floor(accLv) end
local phaseText,power,minLv,avgLv,ready=F.recPhase(data)
local done,cap,_,nextStage=F.storyProgress(data)
local a=F.adapt and F.adapt() or {}
local pKey="idle"
local sLine=""
if farm.secretActive then
pKey="secret_boss"
sLine=farm.secretQueued and "SECRET BOSS ACTIVE: queued right after current raid" or "SECRET BOSS ACTIVE: priority fight active"
elseif farm.recommended then
if ready or a.mode=="Raid"then
pKey="raid"
else
pKey="story"
end
sLine=F.adaptStatusText and F.adaptStatusText(data) or (farm.recActivity or phaseText or "")
elseif farm.raid then
pKey="raid"
sLine="Manual Raid Loop active"
elseif farm.storyMode then
pKey="story"
sLine="Manual Story Loop active"
elseif farm.summon then
pKey="summoning"
sLine="Auto Summon x50 active, "..tostring(farm.summonPulls or 0).." pulls"
else
sLine="Connected, AFK loops paused"
end
snap.phase=pKey
snap.statusLine=tostring(sLine):sub(1,220)
snap.power={team=math.floor(tonumber(power) or 0),minLevel=math.floor(tonumber(minLv) or 0),avgLevel=math.floor(tonumber(avgLv) or 0)}
snap.story={
frontier=tonumber(nextStage) or nil,
label=F.stageLabel and F.stageLabel(tonumber(nextStage) or 1) or nil,
cleared=tonumber(done) or 0,
totalStages=tonumber(cap) or 65,
autoMode=data.storyAuto==true and "next" or "off",
}
local bossNames={raid_gun="Arsenal Horror",raid_golem="Siege Golem",raid_twin="Twin Devils"}
local diffNames={"Normal","Nightmare","Abyss"}
snap.raid={
boss=bossNames[farm.raidBoss] or S.prettify(tostring(farm.raidBoss or "Arsenal Horror")),
difficulty=diffNames[farm.raidDiff or 1] or "Normal",
wins=tonumber(data.raidWins) or 0,
deaths=tonumber(a.raidDeaths) or 0,
}
snap.economy={
pullsSession=tonumber(farm.summonPulls) or 0,
gemsSpentSession=(tonumber(farm.summonPulls) or 0)*100,
}
local _,tLeft=F.taiyakiNow(data)
snap.buff={
taiyakiSeconds=math.max(0,math.floor(tonumber(tLeft) or 0)),
taiyakiStock=tonumber(F.taiyakiStock(data)) or 0,
}
if type(data.team)=="table"then
local roles={"DPS","Support","Healer",tostring(farm.slot4 or "Tank")}
local teamOut={}
for idx=1,math.min(4,#data.team)do
local hid=data.team[idx]
if type(hid)=="string"and hid~=""then
table.insert(teamOut,{
id=hid,
name=S.prettify(hid),
role=roles[idx] or "Slot",
level=type(data.lv)=="table"and tonumber(data.lv[hid]) or 1,
dupes=type(data.dupes)=="table"and tonumber(data.dupes[hid]) or 0,
awakened=type(data.evo)=="table"and (data.evo[hid]==true or (tonumber(data.evo[hid]) or 0)>0) or false,
})
end
end
if #teamOut>0 then snap.team=teamOut end
end
end
function F.gemsReady(data)
return data and (tonumber(data.gems) or 0)>=5000
end
function F.applyRecommended(state)
farm.recommended=state
if state then
local rd=S.getData()
farm.recLastWins=rd and tonumber(rd.raidWins) or 0
farm.recSettled=(farm.recLastWins or 0)>0
farm.recBackoffUntil=0
farm.recFails=0
farm.recWasInRaid=false
farm.adapt=nil
F.adapt()
farm.recActivity="Story first, leveling team to 60/80 with XP scrolls, raid locked until story done, 45000 power min lv60, min lv80, or 25 raid wins min lv60"
farm.manualRaid=false
farm.leftRaidForStory=false
farm.waveExitAt=0
farm.waveExitTries=0
farm.waveNote=""
farm.storyAutoOffSent=false
farm.storyAutoSentAt=nil
farm.storyDriverNote="Starting Story driver"
farm.storyRestartAt=0
farm.lastStoryStartAt=0
farm.storyBlockSince=0
farm.storyBlockKey=""
F.killGameAutos("Recommended on")
if not F.raidGateOpen() then F.leaveRaidForStory("Recommended on, gate closed") end
if F.resolveCrestPrompt then F.resolveCrestPrompt("Recommended on",true) end
end
farm.battle=state
if UI.battleToggle then UI.battleToggle.set(state) end
F.fireSetting("auto",state)
farm.storyPlan="Progress"
farm.storyMode=state and true or false
if UI.storyModeButton then UI.storyModeButton.Text=state and "   Next" or "   Off" end
if state then F.applyRecStoryAuto("Recommended on, manual drive") else F.fireSetting("storyAuto",false) farm.storyAutoNote="" farm.storyAutoOffSent=false end
farm.raid=state
if UI.raidToggle then UI.raidToggle.set(state) end
F.fireSetting("raidAuto",false)
if state then
farm.raidBoss="raid_gun"
farm.raidDiff=1
farm.storyDiffMode="1"
farm.diff=1
if UI.diffButton then UI.diffButton.Text="   1" end
farm.bannerIndex=math.max(1,#F.bannerList())
farm.gemFloor=0
if UI.raidBossButton then UI.raidBossButton.Text="   raid_gun" end
if UI.raidDiffButton then UI.raidDiffButton.Text="   NORMAL" end
if UI.bannerButton then local bl=F.bannerList() UI.bannerButton.Text="   "..(bl[farm.bannerIndex] and bl[farm.bannerIndex].name or "Standard") end
if UI.gemFloorButton then UI.gemFloorButton.Text="   0" end
F.startRaidLoop()
end
farm.priority=state
if UI.priorityToggle then UI.priorityToggle.set(state) end
if state then F.startPriorityLoop() end
farm.claim=state
if UI.claimToggle then UI.claimToggle.set(state) end
if state then F.startClaimLoop() end
farm.hatch=state
if UI.hatchToggle then UI.hatchToggle.set(state) end
if state then F.startHatchLoop() end
farm.afk=state
if UI.afkToggle then UI.afkToggle.set(state) end
if state then F.startAfkLoop() end
farm.bestHeroes=state
if UI.bestHeroToggle then UI.bestHeroToggle.set(state) end
if state then F.startEquipLoop("bestHeroes",function()F.equipBestHeroes()end) end
farm.bestPet=state
if UI.bestPetToggle then UI.bestPetToggle.set(state) end
if state then F.startEquipLoop("bestPet",F.equipBestPet) end
farm.bestGear=state
if UI.bestGearToggle then UI.bestGearToggle.set(state) end
if state then F.startEquipLoop("bestGear",F.equipBestGear) end
farm.level80=state
if UI.level80Toggle then UI.level80Toggle.set(state) end
if state then F.startLevel80Loop() end
farm.dupe5=state
if UI.dupe5Toggle then UI.dupe5Toggle.set(state) end
if state then F.startDupe5Loop() end
farm.gear5=state
if UI.gear5Toggle then UI.gear5Toggle.set(state) end
if state then F.startGear5Loop() end
if state then
farm.crests=false
if UI.crestsToggle then UI.crestsToggle.set(false) end
end
farm.secretBoss=state
if UI.secretToggle then UI.secretToggle.set(state) end
if state then F.startModeLoop("secretBoss",30,60,function() if F.secretBossCheck(true) or farm.secretBoss then F.startSecretOnce() end end) end
farm.retryDefeat=false
if UI.retryToggle then UI.retryToggle.set(false) end
farm.useRevive=false
if UI.reviveToggle then UI.reviveToggle.set(false) end
if state then F.startRecoveryLoop() end
farm.summon=state
if UI.summonToggle then UI.summonToggle.set(state) end
if state then F.startSummonLoop() end
farm.taiyaki=state
if UI.taiyakiToggle then UI.taiyakiToggle.set(state) end
if state then F.startTaiyakiLoop() end
if state then F.lockStoryDriver("Recommended on") end
F.recommendedStatus()
F.refreshFarmStatus(state and "Recommended preset ON, summon spending active, Auto Taiyaki on" or "Recommended preset off")
if state and not F.farmLoops.recommended then
F.farmLoops.recommended=true
task.spawn(function()
while S.alive and farm.recommended do
local data=S.getData()
local wins=data and tonumber(data.raidWins) or farm.recLastWins or 0
if farm.recLastWins~=nil and wins>farm.recLastWins then
farm.recSettled=true
farm.recBackoffUntil=0
farm.recFails=0
farm.recActivity="raid won, settle loop"
F.refreshFarmStatus("recommended: raid win recorded, Phase 3 Settle")
end
farm.recLastWins=wins
local readable,inRaid=F.inRaidNow()
if not inRaid then farm.leftRaidForStory=false end
if os.clock()-(farm.lastAutoKillCheck or 0)>=10 then
farm.lastAutoKillCheck=os.clock()
local gateNow=F.raidGateOpen()
local desiredAuto=F.storyAutoDesired(data)
F.killGameAutos("Recommended guard")
if not gateNow and inRaid then F.leaveRaidForStory("guard, gate closed") end
end
F.secretBossCheck(false)
if F.resolveCrestPrompt then F.resolveCrestPrompt("Recommended guard",false) end
local _,_,_,_,readyGuard=F.recPhase(data)
F.handleStoryBlocker(data,readyGuard,farm.secretActive)
F.adaptCheck(data)
local phase,_,_,_,_,ready=F.recPhase(data)
if farm.secretActive then
farm.recActivity="SECRET BOSS ACTIVE priority"
elseif F.adapt().pending then
farm.recActivity=F.adaptStatusText(data)
elseif not ready then
farm.recActivity=(farm.levelActivity or "leveling team").." | "..F.adaptStatusText(data)
elseif inRaid then
farm.recActivity="Raid in progress | "..F.adaptStatusText(data)
elseif F.gemsReady(data) then
farm.recActivity="summon x50 ready | "..F.adaptStatusText(data)
else
farm.recActivity=F.adaptStatusText(data)
end
farm.recWasInRaid=inRaid
F.recommendedStatus()
task.wait(3)
end
F.farmLoops.recommended=false
F.recommendedStatus()
end)
end
end
UI.recommendedToggle=S.toggle(UI.recommendedCard,UDim2.new(1,-18,0,164),false,
function(a)
F.applyRecommended(a)
end)
S.note(UI.recommendedCard,"Priority: Secret Boss first, then Story. Script starts the frontier once; native AUTO NEXT continues. After a visible defeat and return to Infinity, restart the same frontier, never backwards. Story driver reasons appear above. Raid locked until story done, 45000 power and min lv60, min lv80, or 25 raid wins and min lv60. Role team and gear, level 60 awaken 80, dupe all +5, gear +5, claim, hatch, anti AFK, summon x50 standard. Crests remain manual. Auto Taiyaki keeps the +10% gems buff.",190,132)
F.recommendedStatus()
UI.autoAllToggle=S.toggle(UI.farmCard,UDim2.new(1,-18,0,134),false,
function(a)
farm.battle=a
UI.battleToggle.set(a)
F.fireSetting("auto",a)
if farm.recommended or farm.priority then F.lockStoryDriver("Auto All") else F.applyStoryMode(a and true or false,true) end
farm.raid=a
UI.raidToggle.set(a)
if a then
F.startRaidLoop()
end
if farm.recommended then F.killGameAutos("Auto All under Recommended") F.applyRecStoryAuto("Auto All under Recommended") else F.fireSetting("raidAuto",a) end
farm.claim=a
UI.claimToggle.set(a)
if a then
F.startClaimLoop()
end
farm.hatch=a
UI.hatchToggle.set(a)
if a then
F.startHatchLoop()
end
farm.afk=a
UI.afkToggle.set(a)
if a then
F.startAfkLoop()
end
farm.bestHeroes=a
if UI.bestHeroToggle then UI.bestHeroToggle.set(a)end
if a then F.startEquipLoop("bestHeroes",function()F.equipBestHeroes()end)end
farm.bestPet=a
if UI.bestPetToggle then UI.bestPetToggle.set(a)end
if a then F.startEquipLoop("bestPet",F.equipBestPet)end
farm.bestGear=a
if UI.bestGearToggle then UI.bestGearToggle.set(a)end
if a then F.startEquipLoop("bestGear",F.equipBestGear)end
F.refreshFarmStatus(a and"Auto All on"or"Auto All off")
end)
S.connect(UI.farmStopButton.MouseButton1Click,function()
UI.autoAllToggle.set(false)
farm.recommended=false
if UI.recommendedToggle then UI.recommendedToggle.set(false) end
farm.battle=false
UI.battleToggle.set(false)
F.fireSetting("auto",false)
F.applyStoryMode(false,true)
farm.raid=false
UI.raidToggle.set(false)
F.fireSetting("raidAuto",false)
farm.claim=false
UI.claimToggle.set(false)
farm.hatch=false
UI.hatchToggle.set(false)
farm.afk=false
UI.afkToggle.set(false)
farm.summon=false
if UI.summonToggle then UI.summonToggle.set(false)end
farm.bestHeroes=false
if UI.bestHeroToggle then UI.bestHeroToggle.set(false)end
farm.bestPet=false
if UI.bestPetToggle then UI.bestPetToggle.set(false)end
farm.bestGear=false
if UI.bestGearToggle then UI.bestGearToggle.set(false)end
farm.level80=false
if UI.level80Toggle then UI.level80Toggle.set(false)end
farm.dupe5=false
if UI.dupe5Toggle then UI.dupe5Toggle.set(false)end
farm.gear5=false
if UI.gear5Toggle then UI.gear5Toggle.set(false)end
farm.crests=false
if UI.crestsToggle then UI.crestsToggle.set(false)end
farm.taiyaki=false
if UI.taiyakiToggle then UI.taiyakiToggle.set(false)end
farm.priority=false
UI.priorityToggle.set(false)
farm.elemRush=false
UI.elemToggle.set(false)
farm.elemUseKeys=false
UI.elemKeysToggle.set(false)
farm.bossRush=false
UI.rushToggle.set(false)
F.fireSetting("opt",{"rushAuto",false})
farm.worldBoss=false
UI.worldBossToggle.set(false)
farm.guildBoss=false
UI.guildToggle.set(false)
farm.secretBoss=false
UI.secretToggle.set(false)
farm.specials=false
UI.specialsToggle.set(false)
farm.gearAbilities=false
UI.gearAbilitiesToggle.set(false)
farm.chapterRun=false
UI.chapterToggle.set(false)
farm.waveFarm=false
UI.waveToggle.set(false)
F.fireSetting("opt",{"waveReset",0})
farm.arena=false
UI.arenaToggle.set(false)
farm.retryDefeat=false
UI.retryToggle.set(false)
farm.useRevive=false
UI.reviveToggle.set(false)
farm.raidRotate=false
UI.rotateToggle.set(false)
farm.raidPowerDiff=false
UI.powerDiffToggle.set(false)
farm.restUntil=0
F.equipDetail=""
F.upgradeDetail=""
UI.closeDropdown()
F.refreshFarmStatus("Stop All")
end)
task.spawn(function()
local a=S.getData()
if not a then
return
end
if a.auto==true then
farm.battle=true
UI.battleToggle.set(true)
end
farm.adapt=nil F.adapt() F.clearStoryRepeatState()
F.killGameAutos("script start, persisted game auto")
if a.raidAuto==true or a.storyAuto==true or a.storyAuto=="repeat" then
F.refreshFarmStatus("script start: "..S.version.." killed persisted game raidAuto/storyAuto, use Recommended or manual toggles")
end
F.refreshFarmStatus()
end)

UI.stage("profiles-groups")
F.profileDir="BarelyStockProfiles"
F.profileSelected=nil
F.profileAutoLoad=false
genv.__BarelyProfiles=genv.__BarelyProfiles or{profiles={},autoload=nil}
function F.profileFileOK()
return writefile and readfile and isfile
end
function F.profilePath(a)
return F.profileDir.."/"..a:gsub("[^%w%-_]","_")..".json"
end
function F.profileIndexPath()
return F.profileDir.."/index.json"
end
function F.profileEnsureDir()
if makefolder and isfolder then
pcall(function()
if not isfolder(F.profileDir)then makefolder(F.profileDir)end
end)
end
end
function F.profileNames()
local a={}
if F.profileFileOK()then
F.profileEnsureDir()
local ok,raw=pcall(readfile,F.profileIndexPath())
if ok and type(raw)=="string"and raw~=""then
local ok2,list=pcall(function()return HttpService:JSONDecode(raw)end)
if ok2 and type(list)=="table"then
for _,n in ipairs(list)do if type(n)=="string"then table.insert(a,n)end end
end
end
if #a==0 and listfiles then
local ok3,files=pcall(listfiles,F.profileDir)
if ok3 and type(files)=="table"then
for _,f in ipairs(files)do
local n=tostring(f):match("([^/\\]+)%.json$")
if n and n~="index"then table.insert(a,(n:gsub("_"," ")))end
end
end
end
else
for n in pairs(genv.__BarelyProfiles.profiles)do table.insert(a,n)end
end
table.sort(a)
return a
end
function F.profileWriteIndex(a)
if F.profileFileOK()then
F.profileEnsureDir()
pcall(writefile,F.profileIndexPath(),HttpService:JSONEncode(a))
end
end
function F.profileCapture(name)
local skip={summonPulls=true,rushStarts=true,chapterRuns=true,losses=true,restUntil=true,taiyakiCooked=true}
for _,key in ipairs({"storyNativeOwned","storyNativeDefeated","storyHubSeenAt","storyStartBusy","storyAutoSentAt","storyDriverNote","storyRestartAt","lastStoryStartAt"}) do skip[key]=true end
local data={}
for k,v in pairs(farm)do
if not skip[k]and(type(v)=="boolean"or type(v)=="string"or type(v)=="number")then
data[k]=v
end
end
data.elemBoss=farm.elemBoss or"None"
data.rushBoss=farm.rushBoss or"None"
return{name=name,version=1,farm=data,autoAll=UI.autoAllToggle and UI.autoAllToggle.get()or false,monitor=S.monitoring and true or false}
end
function F.profileSave(name)
name=tostring(name or""):gsub("^%s+",""):gsub("%s+$",""):sub(1,32)
if name==""then return false,"Enter a profile name first"end
local profile=F.profileCapture(name)
local json=HttpService:JSONEncode(profile)
if F.profileFileOK()then
F.profileEnsureDir()
local ok,err=pcall(writefile,F.profilePath(name),json)
if not ok then return false,"Save failed: "..tostring(err):sub(1,60)end
local names=F.profileNames()
local found=false
for _,n in ipairs(names)do if n==name then found=true end end
if not found then table.insert(names,name)end
table.sort(names)
F.profileWriteIndex(names)
else
genv.__BarelyProfiles.profiles[name]=json
end
F.profileSelected=name
return true,"Saved profile "..name..(F.profileFileOK()and""or" (memory only, file API unavailable)")
end
function F.profileRead(name)
local json=nil
if F.profileFileOK()then
local ok,raw=pcall(readfile,F.profilePath(name))
if ok then json=raw end
else
json=genv.__BarelyProfiles.profiles[name]
end
if type(json)~="string"or json==""then return nil end
local ok,data=pcall(function()return HttpService:JSONDecode(json)end)
if ok and type(data)=="table"and type(data.farm)=="table"then return data end
return nil
end
function F.profileDelete(name)
if not name then return false,"Select a profile first"end
if F.profileFileOK()then
if delfile then pcall(delfile,F.profilePath(name))end
local names={}
for _,n in ipairs(F.profileNames())do if n~=name then table.insert(names,n)end end
F.profileWriteIndex(names)
else
genv.__BarelyProfiles.profiles[name]=nil
end
if F.profileSelected==name then F.profileSelected=nil end
if F.profileAutoLoadName()==name then F.profileSetAutoLoad(nil)end
return true,"Deleted profile "..name
end
function F.profileAutoLoadName()
if F.profileFileOK()then
F.profileEnsureDir()
local ok,raw=pcall(readfile,F.profileDir.."/autoload.txt")
if ok and type(raw)=="string"then
raw=raw:gsub("^%s+",""):gsub("%s+$","")
if raw~=""then return raw end
end
return nil
end
return genv.__BarelyProfiles.autoload
end
function F.profileSetAutoLoad(name)
F.profileAutoLoad=name~=nil
if F.profileFileOK()then
F.profileEnsureDir()
if name then
pcall(writefile,F.profileDir.."/autoload.txt",name)
elseif delfile then
pcall(delfile,F.profileDir.."/autoload.txt")
else
pcall(writefile,F.profileDir.."/autoload.txt","")
end
else
genv.__BarelyProfiles.autoload=name
end
end
function F.profileApply(profile)
local d=profile.farm or{}
for _,key in ipairs({"storyNativeOwned","storyNativeDefeated","storyHubSeenAt","storyStartBusy","storyAutoSentAt","storyDriverNote","storyRestartAt","lastStoryStartAt"}) do d[key]=nil end
if d.recommended or d.priority or farm.recommended or farm.priority then
d.storyPlan="Progress" d.storyMode=false d.storyChapter=0 d.storyStageSel=0 d.chapterRun=false d.waveFarm=false d.retryDefeat=false
farm.lastStoryBlocker="profile story settings sanitized under Recommended"
end
local function tog(ref,val)
if ref and val~=nil and ref.get()~=(val and true or false)then ref.apply(val)end
end
tog(UI.recommendedToggle,d.recommended)
tog(UI.autoAllToggle,profile.autoAll)
for k,v in pairs(d)do
if type(v)=="string"or type(v)=="number"then farm[k]=v end
end
local function setText(btn,val)
if btn and val~=nil then btn.Text="   "..tostring(val)end
end
setText(UI.storyPlanButton,farm.storyPlan)
setText(UI.diffButton,farm.storyDiffMode)
setText(UI.storyChapterButton,farm.storyChapter==0 and"Auto"or farm.storyChapter)
setText(UI.storyStageButton,farm.storyStageSel==0 and"Auto"or farm.storyStageSel)
setText(UI.raidBossButton,farm.raidBoss)
setText(UI.raidDiffButton,F.raidDiffNames and F.raidDiffNames[farm.raidDiff]or farm.raidDiff)
local banners=F.bannerList()
setText(UI.bannerButton,banners[farm.bannerIndex]and banners[farm.bannerIndex].name or"Standard")
setText(UI.gemFloorButton,farm.gemFloor)
setText(UI.slot4Button,farm.slot4)
setText(UI.crestMinButton,farm.crestMinR>=5 and"Secret"or farm.crestMinR>=4 and"Mythic"or farm.crestMinR<=2 and"Epic"or"Legendary")
setText(UI.crestReserveButton,farm.crestReserve)
if farm.elemBoss=="None"then farm.elemBoss=nil end
if farm.rushBoss=="None"then farm.rushBoss=nil end
setText(UI.elemBossButton,farm.elemBoss or"None")
setText(UI.rushBossButton,farm.rushBoss or"None")
local cycleVals={
["Bank After Boss (0 = never)"]=tostring(farm.rushBankAfter),
["Battle Speed"]=farm.battleSpeed,
["Run Chapter"]=tostring(farm.runChapter),
["Run Difficulty"]=tostring(farm.runDiff),
["Run Limit (0 = endless)"]=tostring(farm.runLimit),
["Reset After Wave"]=tostring(farm.waveResetAfter),
["Opponent Power (%)"]=tostring(farm.arenaPower),
["Session Fight Limit"]=tostring(farm.arenaLimit),
["Keep Revives"]=tostring(farm.keepRevives),
["Rest After Losses (0 = off)"]=tostring(farm.restAfterLosses),
["Rest Duration (seconds)"]=tostring(farm.restDuration),
["Mode"]=farm.modeTeamMode,
["Saved Team"]=farm.modeTeamSlot==0 and"Current"or tostring(farm.modeTeamSlot),
}
for label,val in pairs(cycleVals)do
local ref=UI.cycleFields and UI.cycleFields[label]
if ref then ref.set(val)end
end
local map={
raid=UI.raidToggle,summon=UI.summonToggle,claim=UI.claimToggle,hatch=UI.hatchToggle,
bestHeroes=UI.bestHeroToggle,bestPet=UI.bestPetToggle,bestGear=UI.bestGearToggle,
level80=UI.level80Toggle,dupe5=UI.dupe5Toggle,gear5=UI.gear5Toggle,crests=UI.crestsToggle,battle=UI.battleToggle,
afk=UI.afkToggle,priority=UI.priorityToggle,elemRush=UI.elemToggle,elemUseKeys=UI.elemKeysToggle,
bossRush=UI.rushToggle,worldBoss=UI.worldBossToggle,guildBoss=UI.guildToggle,
secretBoss=UI.secretToggle,specials=UI.specialsToggle,gearAbilities=UI.gearAbilitiesToggle,
chapterRun=UI.chapterToggle,waveFarm=UI.waveToggle,arena=UI.arenaToggle,
retryDefeat=UI.retryToggle,useRevive=UI.reviveToggle,raidRotate=UI.rotateToggle,taiyaki=UI.taiyakiToggle,
raidPowerDiff=UI.powerDiffToggle,
}
for k,ref in pairs(map)do tog(ref,d[k])end
if farm.recommended then
farm.crests=false
if UI.crestsToggle then UI.crestsToggle.set(false) end
end
if d.storyMode~=nil and not farm.recommended and not farm.priority then F.applyStoryMode(d.storyMode,true)end
if farm.recommended or farm.priority then farm.storyAutoOffSent=false F.lockStoryDriver("profile loaded") F.applyRecStoryAuto("profile loaded, norepeat") end
if profile.monitor~=nil and S.setMonitoring then S.setMonitoring(profile.monitor)end
if farm.recommended or farm.priority then
farm.manualRaid=false
F.killGameAutos("profile loaded")
if not F.raidGateOpen() then F.leaveRaidForStory("profile loaded, gate closed") end
if F.resolveCrestPrompt then F.resolveCrestPrompt("profile loaded",true) end
end
F.refreshFarmStatus("profile loaded "..S.version)
end
function F.profileLoad(name)
if not name then return false,"Select a profile first"end
local profile=F.profileRead(name)
if not profile then return false,"Profile not found: "..name end
F.profileSelected=name
F.profileApply(profile)
return true,"Loaded profile "..name
end
UI.profilesPage=UI.pages.Profiles
UI.profilesScroll=new("ScrollingFrame",{
BackgroundTransparency=1,BorderSizePixel=0,Size=UDim2.new(1,0,1,0),
ScrollBarThickness=4,ScrollBarImageColor3=Color3.fromRGB(51,51,51),
CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
},UI.profilesPage)
UI.profilesCard=S.card(UI.profilesScroll,UDim2.new(1,-8,0,470),UDim2.new(0,0,0,0))
S.cardHeader(UI.profilesCard,"Profiles")
UI.cardStatus.profiles=S.statusBlock(UI.profilesCard,56)
S.label(UI.profilesCard,"Profile Name",UDim2.new(1,-36,0,18),UDim2.new(0,18,0,112),13,C.text,false)
UI.profileNameBox=new("TextBox",{
BackgroundColor3=Color3.fromRGB(15,15,15),BorderSizePixel=0,
Size=UDim2.new(1,-36,0,44),Position=UDim2.new(0,18,0,134),
Text="",PlaceholderText="   e.g. New Account AFK",TextSize=13,TextColor3=C.text,
PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,
ClearTextOnFocus=false,
},UI.profilesCard)
S.corner(UI.profileNameBox,9)
S.stroke(UI.profileNameBox)
UI.profileSaveButton=S.button(UI.profilesCard,"Save Current Settings",
UDim2.new(1,-36,0,42),UDim2.new(0,18,0,190))
UI.profilePickButton=S.field(UI.profilesCard,"Saved Profile","None",244)
UI.profileLoadButton=S.button(UI.profilesCard,"Load Profile",
UDim2.new(0.5,-24,0,42),UDim2.new(0,18,0,322))
UI.profileDeleteButton=S.button(UI.profilesCard,"Delete Profile",
UDim2.new(0.5,-24,0,42),UDim2.new(0.5,6,0,322))
S.toggleRowLabel(UI.profilesCard,"Auto Load on Start",376)
function F.profileStatus(msg)
if UI.cardStatus.profiles then UI.cardStatus.profiles.Text=msg end
end
function F.profileRefreshPick()
local names=F.profileNames()
if F.profileSelected and not table.find(names,F.profileSelected)then
F.profileSelected=names[1]
end
if not F.profileSelected then F.profileSelected=names[1]end
UI.profilePickButton.Text="   "..(F.profileSelected or"None")
UI.profileNameBox.Text=F.profileSelected or UI.profileNameBox.Text
return names
end
UI.bindDropdown(UI.profilePickButton,
function()
local names=F.profileNames()
if #names==0 then return{"None"}end
return names
end,
function()return F.profileSelected or"None"end,
function(_,a)
if a~="None"then
F.profileSelected=a
UI.profileNameBox.Text=a
F.profileStatus("Selected profile "..a)
end
end)
S.connect(UI.profileSaveButton.MouseButton1Click,function()
local ok,msg=F.profileSave(UI.profileNameBox.Text)
F.profileRefreshPick()
F.profileStatus(msg)
end)
S.connect(UI.profileLoadButton.MouseButton1Click,function()
local ok,msg=F.profileLoad(F.profileSelected)
F.profileStatus(msg)
end)
S.connect(UI.profileDeleteButton.MouseButton1Click,function()
local ok,msg=F.profileDelete(F.profileSelected)
F.profileRefreshPick()
if UI.profileAutoToggle then UI.profileAutoToggle.set(F.profileAutoLoadName()~=nil)end
F.profileStatus(msg)
end)
UI.profileAutoToggle=S.toggle(UI.profilesCard,UDim2.new(1,-18,0,394),false,
function(a)
if a then
if not F.profileSelected then
F.profileStatus("Save or select a profile first")
UI.profileAutoToggle.set(false)
return
end
F.profileSetAutoLoad(F.profileSelected)
F.profileStatus("Auto load on start: "..F.profileSelected)
else
F.profileSetAutoLoad(nil)
F.profileStatus("Auto load on start off")
end
end)
S.note(UI.profilesCard,"Profiles save every Farm toggle and dropdown, including Recommended Setting. Stored on this device in BarelyStockProfiles when file access is available.",420,42)
F.profileRefreshPick()
local autoName=F.profileAutoLoadName()
if autoName then
F.profileSelected=autoName
UI.profileAutoToggle.set(true)
F.profileRefreshPick()
F.profileStatus("Auto load on start: "..autoName)
else
F.profileStatus(F.profileFileOK()and"Off. Save a profile, then enable auto load."or"Off. File API unavailable, profiles stay in memory this session.")
end
function F.farmGroup(parent,title,cards,expanded,order)
local header=new("TextButton",{
BackgroundColor3=C.cardAlt,BorderSizePixel=0,Size=UDim2.new(1,0,0,40),
Text="",AutoButtonColor=false,LayoutOrder=order,
},parent)
S.corner(header,10)
S.stroke(header)
local label=S.label(header,title,UDim2.new(1,-60,1,0),UDim2.new(0,16,0,0),14,C.text,true)
label.TextTruncate=Enum.TextTruncate.None
local chev=S.label(header,expanded and"v"or">",UDim2.new(0,32,1,0),
UDim2.new(1,-40,0,0),14,C.muted,true,Enum.TextXAlignment.Center)
local state={open=expanded}
for i,card in ipairs(cards)do
card.Parent=parent
card.LayoutOrder=order+i
card.Visible=expanded
end
S.connect(header.MouseButton1Click,function()
state.open=not state.open
chev.Text=state.open and"v"or">"
for _,card in ipairs(cards)do card.Visible=state.open end
end)
return order+#cards+1
end
local leftOrder=1
leftOrder=F.farmGroup(UI.farmLeft,"Recommended",
{UI.farmCard,UI.recommendedCard},true,leftOrder)
leftOrder=F.farmGroup(UI.farmLeft,"Play Modes",
{UI.priorityCard,UI.storyCard,UI.raidCard,UI.rotationCard,UI.elemCard,UI.rushCard},true,leftOrder)
local rightOrder=1
rightOrder=F.farmGroup(UI.farmRight,"Play Modes (continued)",
{UI.bossesCard,UI.chapterCard,UI.waveCard,UI.arenaCard},true,rightOrder)
rightOrder=F.farmGroup(UI.farmRight,"Battle",
{UI.battleCard,UI.recoveryCard,UI.modeTeamsCard},false,rightOrder)
rightOrder=F.farmGroup(UI.farmRight,"Summon and Rewards",
{UI.summonCard,UI.rewardsCard,UI.taiyakiCard},false,rightOrder)
rightOrder=F.farmGroup(UI.farmRight,"Equip and Upgrades",
{UI.equipCard,UI.upgradesCard,UI.crestsCard},false,rightOrder)
rightOrder=F.farmGroup(UI.farmRight,"Session",
{UI.sessionCard},false,rightOrder)
if autoName then
task.spawn(function()
task.wait(2)
if not S.alive then return end
local ok,msg=F.profileLoad(autoName)
F.profileStatus(ok and("Auto-loaded profile "..autoName)or msg)
if ok then S.notify("Barely Hub","Profile loaded: "..autoName)end
end)
end

S.sessionStart=os.clock()
S.frameCount=0
S.fpsTimer=0
S.connect(RunService.RenderStepped,function(c)
S.frameCount=S.frameCount+1
S.fpsTimer=S.fpsTimer+c
if S.fpsTimer>=1 then
local d=math.floor(S.frameCount/S.fpsTimer+0.5)
UI.fpsValue.Text=tostring(d).." fps"
UI.fpsFill.Size=UDim2.new(math.clamp(d/60,0,1),0,1,0)
S.frameCount=0
S.fpsTimer=0
local a=nil
pcall(function()
a=Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
end)
if a then
a=math.floor(a+0.5)
UI.pingValue.Text=tostring(a).." ms"
UI.pingFill.Size=UDim2.new(math.clamp(1-a/300,0,1),0,1,0)
UI.pingFill.BackgroundColor3=a<100 and C.green or C.accent
end
local b=math.floor(os.clock()-S.sessionStart)
UI.sessionLabel.Text=string.format("%dm %02ds",
math.floor(b/60),b%60)
end
end)
task.spawn(function()
while S.alive do
UI.refreshHome()
task.wait(5)
end
end)
UI.stage("ready")
UI.showTab("Home")
task.spawn(UI.refreshHome)
S.notify("Barely Hub "..S.version,S.monitoring and"GUI loaded. Monitor auto-connecting to your dashboard."or"GUI loaded. Paste your token in Monitor once to auto-connect.")
print("[BarelyStock] "..S.version.." GUI loaded for "..LocalPlayer.Name)
