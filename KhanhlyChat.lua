-- khanhlyHUB | Chat riêng trên client. Không gửi nội dung chat ra mạng.
local DELAY = 3
local Players,UIS=game:GetService("Players"),game:GetService("UserInputService")
local holder=Players.LocalPlayer:WaitForChild("PlayerGui")
local world=game:GetService("Workspace")
local Chat={}
-- Lệnh gọi không tham số cũng hoạt động, bot sẽ tự tìm API mỗi lần hỏi.
local host=...
local bound=type(host)=="table" and type(host.Attach)=="function"
local window=bound and host.Window
local owner=bound and holder:FindFirstChild("khanhlyHUB")
if bound and (not window or not owner) then return nil end
local previous=holder:FindFirstChild("KhanhlyChat")
if previous then previous:Destroy() end
local gui=Instance.new("ScreenGui")
gui.Name="KhanhlyChat"
gui.ResetOnSpawn=false
gui.DisplayOrder=40
gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=holder
local alive=true
local links={}
local memory={}
local function listen(signal,fn)
    table.insert(links,signal:Connect(fn))
end
local function cleanup()
    if not alive then return end
    alive=false
    if window and window.Chat==Chat then window.Chat=nil end
    for _,link in ipairs(links) do link:Disconnect() end
    table.clear(links)
    memory={}
end
listen(gui.Destroying,cleanup)
listen(gui:GetPropertyChangedSignal("Parent"),function() if not gui.Parent then cleanup() end end)
function Chat:Destroy()
    if not alive then return end
    cleanup()
    gui:Destroy()
end
local groups = {a="àáạảãâầấậẩẫăằắặẳẵÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ", e="èéẹẻẽêềếệểễÈÉẸẺẼÊỀẾỆỂỄ",
		i="ìíịỉĩÌÍỊỈĨ", o="òóọỏõôồốộổỗơờớợởỡÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ",
		u="ùúụủũưừứựửữÙÚỤỦŨƯỪỨỰỬỮ", y="ỳýỵỷỹỲÝỴỶỸ", d="đĐ"}
local plain = {}
for base,variants in pairs(groups) do
	for c in variants:gmatch(utf8.charpattern) do plain[c] = base end
end
local function fold(s)
	return (string.lower(s):gsub(utf8.charpattern,plain))
end
local function norm(s)
    return (fold(s):gsub("[^a-z0-9]+"," "):match("^%s*(.-)%s*$"))
end
local function has(s,token)
    return (" "..s.." "):find(" "..token.." ",1,true)~=nil
end
local function words(s)
    local set={}
    for w in s:gmatch("%S+") do set[w]=true end
    return set
end
local aliases={farming="farm",cay="farm",quest="nhiem vu",weapon="vu khi",sound="am thanh",
    volume="am luong",inventory="items",fruit="fruit",trai="fruit",setting="settings",
    language="ngon ngu",theme="chu de",music="nhac",features="chon nhieu"}
local stop=words("no tabs all server sever game co che do chuc nang gui toi minh ban vui long giup hay cho hoi hay khong nao voi duoc chua trong o la thi nhung gi tu khoa lien quan ve mot cai nut tab toggle tim kiem xem liet ke cac mo vao bat tat dang nay di nhe khanhlyhub the a me i is there any does have do you show find search list for please my in open go to button mode feature enable disable turn on off switch can it this that are and of")
local function expand(w) return aliases[w] or w end
local function parse(q)
    q=q:gsub("tu dong","auto"):gsub("cay cap","auto farm level"):gsub("may chu"," "):gsub("che do"," ")
    q=q:gsub("^di den ",""):gsub("^den tab ","")
    q=q:gsub("chuc nang"," "):gsub("kiem tra"," "):gsub("liet ke"," ")
    local parts={}
    for w in q:gmatch("%S+") do
        if not stop[w] then table.insert(parts,expand(w)) end
    end
    return table.concat(parts," ")
end
local function device()
    local hub=holder:FindFirstChild("khanhlyHUB")
    return hub and hub:GetAttribute("Ready") and hub:FindFirstChild("API") or nil
end
local function invoke(api,...)
    if not api or api~=device() then return false end
    local ok,data=pcall(api.Invoke,api,...)
    return ok and data or false
end
local function describe(r,en)
    local name=r.Kind=="tab" and ("Tab · "..r.Title) or r.Page.." › "..r.Title
    if r.On~=nil then name..=r.On and (en and " · ON" or " · Bật") or (en and " · OFF" or " · Tắt") end
    if r.Locked then name..=en and " · locked" or " · khóa" end
    return name
end
local function page(en)
    local lines={}
    local last=math.min(#memory.items,memory.start+5)
    for i=memory.start,last do table.insert(lines,i..". "..describe(memory.items[i],en)) end
    if last<#memory.items then table.insert(lines,en and "Type next for more." or "Gõ “tiếp” để xem thêm.") end
    return table.concat(lines,"\n")
end
local function same(a,b)
    return a and a.Tab==b.Tab and a.Id==b.Id and a.Title==b.Title
end
local function rank(r,key)
    local title,flag=norm(r.Title),norm((r.Flag or ""):gsub("(%l)(%u)","%1 %2"))
    if title==key or flag==key or norm(r.Flag or "")==key then return 100 end
    local direct=title.." "..flag
    local more=norm(r.Desc or "")
    local score=0
    for word in key:gmatch("%S+") do
        if has(direct,word) then score+=5
        elseif has(more,word) then score+=2
        elseif #word>=3 and direct:find(word,1,true) then score+=1
        elseif not has(norm(r.Page),word) then return 0 end
    end
    return math.min(90,score)
end
-- Chỉ kiểm tra nhân vật hoặc model 3D đã được tải trên máy khách.
local function scene(npc,term,en)
    local seen,names={},{}
    local skip={}
    for _,p in ipairs(Players:GetPlayers()) do if p.Character then skip[p.Character]=true end end
    for i,obj in ipairs(world:GetDescendants()) do
        if i%800==0 then task.wait() if not alive then return "" end end
        local m
        if npc and obj:IsA("Humanoid") and obj.Health>0 then m=obj.Parent
        elseif not npc and obj:IsA("Model") then m=obj end
        if m and m:IsA("Model") and not skip[m] and not seen[m] and m:IsDescendantOf(world)
            and not Players:GetPlayerFromCharacter(m) and norm(m.Name):find(term,1,true) then
            seen[m]=true
            table.insert(names,m.Name)
        end
    end
    table.sort(names)
    local n=#names
    return (npc and (en and "Possible NPCs" or "NPC ước tính") or "Model").." · "..n
        ..(en and " loaded locally" or " đã tải trên máy")
        ..(n>0 and ("\n"..table.concat(names,", ",1,math.min(n,12))..(n>12 and " …" or "")) or "")
end
local english=words("hello help how players player people many bots are is any there enable disable turn on off open find list search please show next tabbed does what go it switch count")
function Chat:Ask(raw)
    if not alive or type(raw)~="string" or #raw>900 or not utf8.len(raw) then return "Tin nhắn không hợp lệ." end
    local q=norm(raw)
    local en=false
    for w in q:gmatch("%S+") do if english[w] then en=true break end end
    local function tr(vi,eng) return en and eng or vi end
    if q=="" or q=="help" or q=="tro giup" or q=="hello" or q=="xin chao" then
        return tr("Thử “có farm không”, “bật âm thanh”, “tắt 2”, “bao nhiêu người chơi”, “có NPC nào không” hoặc “model cây”.",
        "Try “find farm”, “turn on sound”, “disable 2”, “how many players”, “list NPCs” or “model tree”.")
    end
    if has(q,"nguoi choi") or has(q,"nguoi") or q:find("player") or has(q,"people") or has(q,"online") then
        local n=#Players:GetPlayers()
        return tr("Máy chủ hiện có "..n.." người chơi.","Players in this server · "..n)
    end
    if q:find("npc") or has(q,"bot") or has(q,"bots") then return scene(true,"",en) end
    if has(q,"model") or has(q,"models") then
        local term=q:match("models? (.+)") or ""
        return scene(false,term:gsub(" khong$",""),en)
    end
    local api=device()
    if not api then return tr("Hãy mở khanhlyHUB trước.","Open khanhlyHUB first.") end
    if api~=memory.api then memory={api=api} end
    local catalog=invoke(api,"ChatCatalog")
    if type(catalog)~="table" then return tr("Cần bản KhanhlyHUB.lua có API tra cứu.","Use KhanhlyHUB.lua with the catalog API.") end
    if q=="tiep" or q=="next" then
        if not memory.items or memory.start+6>#memory.items then return tr("Đã hết kết quả.","No more results.") end
        memory.start+=6
        return page(en)
    end
    local state
    local cmd=q:gsub("^please ",""):gsub("^hay ",""):gsub("^giup minh ","")
    if not has(q,"chua") and not has(q,"hay") and not has(q,"never") and not (has(q,"bat") and has(q,"tat")) and not (has(q,"on") and has(q,"off")) and not raw:find("?",1,true) and not has(q,"khong") and not has(q,"not") and not has(q,"dung") and not has(q,"or")  then
        if cmd:match("^bat ") or cmd:match("^enable ") or cmd:match("^turn on ") or cmd:match("^switch on ") or cmd:match("^turn .+ on$") then state=true
        elseif cmd:match("^tat ") or cmd:match("^disable ") or cmd:match("^turn off ") or cmd:match("^switch off ") or cmd:match("^turn .+ off$") then state=false end
    end
    local key=parse(q)
    if key=="home" or q=="sanh" or q=="ve sanh" then
        if invoke(api,"SelectTab","Home") then return tr("Đã mở sảnh.","Opened Home.") end
        return tr("GUI đang bận.","GUI busy.")
    end
    local number=tonumber(key)
    local picked=number and memory.items and memory.items[number]
    if key=="" and (has(q,"it") or has(q,"no") or has(q,"do") or has(q,"nay")) then picked=memory.focus end
    local all=key=="" and (has(q,"tab") or has(q,"tabs"))
    local hits={}
    for i,r in ipairs(catalog) do
        local score=0
        if picked then score=same(picked,r) and 100 or 0
        elseif all then score=r.Kind=="tab" and 100 or 0
        elseif key~="" and not number then score=rank(r,key) end
        if score>0 then r.score=score r.order=i table.insert(hits,r) end
    end
    table.sort(hits,function(a,b) if a.score==b.score then return a.order<b.order end return a.score>b.score end)
    if #hits==0 then memory={api=api} return tr("Không tìm thấy từ ngữ đó trong GUI.","No matching GUI entry.") end
    memory.items,memory.start,memory.focus=hits,1,nil
    local first=hits[1]
    local unique=not hits[2] or first.score>hits[2].score
    local response=page(en)
    if state~=nil then
        local toggles={}
        for _,r in ipairs(hits) do if r.Kind=="toggle" then table.insert(toggles,r) end end
        first=toggles[1]
        if not first or first.score~=100 or (toggles[2] and toggles[2].score==100) then
            return response..tr("\nChưa đổi. Gõ “bật 2” hoặc “tắt 2” theo số công tắc.","\nUnchanged. Use “enable 2” or “disable 2” for a switch.")
        end
    elseif not unique or all then
        return response..tr("\nGõ số để mở mục.","\nType a number to open.")
    end
    memory.focus=first
    if first.Locked then return response end
    if not invoke(api,"ChatSelect",first.Tab,first.Flag,first.Id,state) then
        return response..tr("\nGUI đang bận hoặc mục đã thay đổi. Thử lại nhé.","\nGUI busy or changed. Try again.")
    end
    if state~=nil then
        first.On=invoke(api,"GetValue",first.Flag)
        return describe(first,en)
    end
    return tr("Đã mở ","Opened ")..first.Title.."\n"..response
end

-- Giao diện theo mẫu Gui2Lua. Ba nút lần lượt mở sảnh, thu nhỏ và xóa chat.
local at,xy,rgb=UDim2.fromOffset,Vector2.new,Color3.fromRGB
local white,ice,navy=rgb(245,252,255),rgb(147,227,230),rgb(18,38,47)
local function make(kind,parent,props)
    local o=Instance.new(kind)
    for k,v in pairs(props) do o[k]=v end
    o.Parent=parent
    return o
end
local function rect(parent,name,x,y,w,h,color,r,kind)
    local o=make(kind or "Frame",parent,{Name=name,Position=at(x,y),Size=at(w,h),
        BorderSizePixel=0,BackgroundColor3=color or white,BackgroundTransparency=color and 0 or 1})
    if r then make("UICorner",o,{CornerRadius=UDim.new(0,r)}) end
    if kind=="TextButton" or kind=="TextLabel" or kind=="TextBox" then
        o.Text,o.TextColor3,o.TextSize,o.Font="",white,15,Enum.Font.BuilderSansBold
    end
    return o
end
local root=rect(gui,"SafeArea",0,0,0,0)
root.Size=UDim2.fromScale(1,1)
local panel=rect(root,"Chat",0,0,376,510,rgb(36,52,64),18)
panel.BackgroundTransparency=.06
make("UIStroke",panel,{Color=ice,Transparency=.53,Thickness=1.5})
local bar=rect(panel,"Drag",0,0,0,60,navy,17)
bar.Size=UDim2.new(1,0,0,60)
bar.Active=true
make("UIGradient",bar,{Color=ColorSequence.new(rgb(41,76,84),rgb(15,32,40))})
local badge=rect(bar,"Title",-157,10,144,40,rgb(53,83,93),20,"TextLabel")
badge.Position=UDim2.new(1,-157,0,10)
badge.Text="chat bot"
local function dot(x,color,name)
    local b=rect(bar,name,x,10,37,40,nil,nil,"TextButton")
    rect(b,"Light",11,13,15,15,color,9)
    return b
end
local home=dot(6,rgb(62,227,143),"Home")
local mini=dot(43,rgb(255,216,62),"Minimize")
local clear=dot(80,rgb(255,94,99),"Clear")
local robot=rect(root,"Robot",0,0,52,39,white,13,"TextButton")
for _,x in ipairs({13,30}) do rect(robot,"Eye",x,11,9,15,rgb(35,87,166),3) end
for _,x in ipairs({-7,50}) do rect(robot,"Ear",x,17,9,18,white,5) end
local log=rect(panel,"Messages",10,66,0,0,nil,nil,"ScrollingFrame")
log.Size=UDim2.new(1,-20,1,-136)
log.ScrollBarThickness=3
log.ScrollBarImageColor3=ice
log.CanvasSize=at(0,0)
log.ScrollingDirection=Enum.ScrollingDirection.Y
log.ClipsDescendants=true
local line=rect(panel,"Composer",0,0,0,46,white,23)
line.Position,line.Size=UDim2.new(0,13,1,-59),UDim2.new(1,-26,0,46)
local inputBox=rect(line,"Query",15,0,0,46,nil,nil,"TextBox")
inputBox.Size=UDim2.new(1,-65,1,0)
inputBox.PlaceholderText="Hỏi về GUI, NPC…"
inputBox.TextColor3,inputBox.PlaceholderColor3=navy,rgb(86,106,121)
inputBox.ClearTextOnFocus=false
inputBox.TextXAlignment=Enum.TextXAlignment.Left
local send=rect(line,"Send",0,5,36,36,rgb(25,104,129),18,"TextButton")
send.Position=UDim2.new(1,-41,0,5)
send.Text,send.TextSize="↑",24
local messages={}
local width,height,x,y,drag,small
local function reflow()
    local cursor=7
    for _,m in ipairs(messages) do
        local maxWidth=math.floor((width-42)*.87)
        local sz=game:GetService("TextService"):GetTextSize(m.label.Text,15,m.label.Font,xy(maxWidth-26,100000))
        local w,h=math.min(maxWidth,math.max(52,sz.X+27)),math.max(40,sz.Y+24)
        m.box.Position=at(m.mine and width-30-w or 3,cursor)
        m.box.Size=at(w,h)
        cursor+=h+9
    end
    log.CanvasSize=at(0,cursor)
    log.CanvasPosition=xy(0,math.max(0,cursor-height+136))
end
local function layout()
    local size=root.AbsoluteSize
    local available=size.Y
    if UIS.OnScreenKeyboardVisible and UIS.OnScreenKeyboardSize then
        available=math.max(180,size.Y-UIS.OnScreenKeyboardSize.Y)
    end
    width,height=math.clamp(size.X-22,240,376),math.clamp(available-61,154,530)
    local px=math.clamp(x or size.X-width-18,5,math.max(5,size.X-width-5))
    local py=math.clamp(y or (available-height+40)/2,43,math.max(43,available-height-6))
    panel.Size,panel.Position=at(width,height),at(px,py)
    robot.Position=at(px+width-74,py-36)
    reflow()
end
layout()
listen(root:GetPropertyChangedSignal("AbsoluteSize"),layout)
for _,prop in ipairs({"OnScreenKeyboardVisible","OnScreenKeyboardSize"}) do
    pcall(function() listen(UIS:GetPropertyChangedSignal(prop),layout) end)
end
local function bubble(text,mine)
    if #messages>=40 then table.remove(messages,1).box:Destroy() end
    local box=rect(log,mine and "Me" or "Bot",0,0,0,0,mine and rgb(34,119,142) or rgb(213,230,233),14)
    local label=rect(box,"Text",12,8,0,0,nil,nil,"TextLabel")
    label.Size=UDim2.new(1,-24,1,-16)
    label.TextWrapped,label.TextXAlignment=true,Enum.TextXAlignment.Left
    label.TextColor3=mine and white or navy
    label.Font=Enum.Font.BuilderSans
    label.Text=text
    table.insert(messages,{box=box,label=label,mine=mine})
    reflow()
    return label
end
local busy,version=false,0
local function reset()
    version+=1
    busy=false
    send.Text="↑"
    memory={}
    for _,m in ipairs(messages) do m.box:Destroy() end
    table.clear(messages)
    inputBox.Text=""
    bubble("Chào bạn! Thử “có farm không?” hoặc “how many players?”")
    bubble("Xanh mở sảnh · Vàng thu nhỏ · Đỏ xóa chat\nGõ “trợ giúp” để xem lệnh.")
end
reset()
local function submit()
    local text=inputBox.Text:match("^%s*(.-)%s*$")
    if busy or text=="" then return end
    if #text>900 then bubble("Tin nhắn quá dài. Hãy viết ngắn hơn.") return end
    busy=true
    local token,original=version,device()
    inputBox.Text=""
    inputBox:ReleaseFocus()
    bubble(text,true)
    local pending=bubble("Đang kiểm tra…")
    send.Text="…"
    task.delay(DELAY,function()
        if not alive or token~=version then return end
        local ok,result
        if original and original~=device() then
            ok,result=true,"GUI đã thay đổi. Hãy gửi lại yêu cầu."
        else
            ok,result=pcall(Chat.Ask,Chat,text)
        end
        if not alive or token~=version then return end
        pending.Text=ok and result or "Chưa đọc được dữ liệu. Hãy thử lại."
        busy=false
        send.Text="↑"
        reflow()
    end)
end
local function minimize()
    small=not small
    panel.Visible=not small
    inputBox:ReleaseFocus()
end
mini.Activated:Connect(minimize)
robot.Activated:Connect(minimize)
clear.Activated:Connect(reset)
home.Activated:Connect(function()
    if invoke(device(),"SelectTab","Home") then
        if not small then minimize() end
    elseif not busy then bubble("Chưa thể mở sảnh khanhlyHUB.") end
end)
send.Activated:Connect(submit)
inputBox.FocusLost:Connect(function(enter) if enter then submit() end end)
bar.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
        drag={id=i,start=i.Position,x=panel.Position.X.Offset,y=panel.Position.Y.Offset}
    end
end)
listen(UIS.InputChanged,function(i)
    if not drag or not (drag.id==i or (drag.id.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then return end
    local delta=i.Position-drag.start
    x,y=drag.x+delta.X,drag.y+delta.Y
    panel.Position=at(math.clamp(x,5,math.max(5,root.AbsoluteSize.X-width-5)),math.clamp(y,43,math.max(43,root.AbsoluteSize.Y-height-6)))
    robot.Position=at(panel.Position.X.Offset+width-74,panel.Position.Y.Offset-36)
end)
listen(UIS.InputEnded,function(i) if drag and drag.id==i then drag=nil end end)
listen(UIS.WindowFocusReleased,function() drag=nil end)
if bound then
    window.Chat=Chat
    listen(owner.Destroying,function() Chat:Destroy() end)
end
return Chat
