-- Win95 UI Library (Luau)
-- Windows 95 style UI library for Roblox.
-- Usage: see README_LIB.md. local Lib = loadstring(...)() / require(module)

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
-- auto-execute can run before the game is loaded
if not game:IsLoaded() then game.Loaded:Wait() end
while not Players.LocalPlayer do Players.PlayerAdded:Wait() end

-- where to put the ScreenGuis: executor hidden UI -> CoreGui -> PlayerGui (Studio)
local playerGui
do
    local env = getfenv()
    local gethui = env.gethui
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and typeof(h) == "Instance" then playerGui = h end
    end
    if not playerGui and type(gethui) == "function" then
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok then playerGui = cg end
    end
    if not playerGui then
        playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    end
end

---------------------------------------------------------------------------
-- style
---------------------------------------------------------------------------
local RGB = Color3.fromRGB
local FACE = RGB(192, 192, 192)
local LIGHT = RGB(223, 223, 223)
local HL = RGB(255, 255, 255)
local SH = RGB(128, 128, 128)
local DK = RGB(0, 0, 0)
local FIELD = RGB(255, 255, 255)
local TEXT = RGB(0, 0, 0)
local NAVY = RGB(0, 0, 128)
local SELTEXT = RGB(255, 255, 255)
local LINK = RGB(0, 0, 200)
local TIPBG = RGB(255, 255, 225)

local FONT = Enum.Font.Arial
local TS = 14
local LH = 16
local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local MB1 = Enum.UserInputType.MouseButton1

local W, H = 457, 423
local MIN_W, MIN_H = 390, 292

---------------------------------------------------------------------------
-- state (filled by the public API at the bottom of the file)
---------------------------------------------------------------------------
local S = {}          -- value store: S[key] = value
local ALPHA = {}      -- optional swatch alpha per colour key
local FIRE = {}       -- FIRE[key] = function(rawValue) -> user callback
local PAGES, TABS = {}, {}
local TITLE = "Win95 Menu"
local STATUS_RIGHT = "Build:Dev"
local toggleKey = Enum.KeyCode.Insert

local uidN = 0
local function uid(prefix)
    uidN += 1
    return (prefix or "k") .. uidN
end
local function fire(key)
    local f = FIRE[key]
    if f then task.spawn(f, S[key]) end
end

---------------------------------------------------------------------------
-- primitives
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Win95Menu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 100
gui.Parent = playerGui

local ov = Instance.new("ScreenGui")
ov.Name = "Win95Overlay"
ov.ResetOnSpawn = false
ov.IgnoreGuiInset = true
ov.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ov.DisplayOrder = 101
ov.Parent = playerGui

local CONNS = {}      -- every global connection, disconnected on unload
local unloadAll       -- defined below the input handlers

-- re-running the script (Lynx keeps old threads alive) removes the previous menu first
do
    local env = getfenv()
    local genv = type(env.getgenv) == "function" and env.getgenv() or nil
    if genv then
        if type(genv.__Win95Cleanup) == "function" then pcall(genv.__Win95Cleanup) end
        genv.__Win95Cleanup = function()
            if unloadAll then unloadAll() else gui:Destroy() ov:Destroy() end
        end
    end
end

local Z = 0
local function new(class, parent, props)
    local o = Instance.new(class)
    Z += 1
    if o:IsA("GuiObject") then
        o.BorderSizePixel = 0
        o.ZIndex = Z
    end
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end

local function rect(p, x, y, w, h, col)
    if w <= 0 or h <= 0 then return nil end
    return new("Frame", p, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = col })
end

local function box(p, x, y, w, h, clip)
    return new("Frame", p, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, ClipsDescendants = clip or false,
    })
end

local function edge(p, x, y, w, h, tl, br)
    rect(p, x, y, w, 1, tl)
    rect(p, x, y, 1, h, tl)
    rect(p, x, y + h - 1, w, 1, br)
    rect(p, x + w - 1, y, 1, h, br)
end
local function raised(p, x, y, w, h) edge(p, x, y, w, h, HL, DK); edge(p, x + 1, y + 1, w - 2, h - 2, LIGHT, SH) end
local function pressed(p, x, y, w, h) edge(p, x, y, w, h, SH, HL); edge(p, x + 1, y + 1, w - 2, h - 2, DK, FACE) end
local function sunken(p, x, y, w, h) edge(p, x, y, w, h, SH, HL); edge(p, x + 1, y + 1, w - 2, h - 2, DK, LIGHT) end
local function etched(p, x, y, w, h) edge(p, x, y, w, h, SH, HL); edge(p, x + 1, y + 1, w - 2, h - 2, HL, SH) end

local widthCache = {}
local function textW(s)
    local v = widthCache[s]
    if not v then
        v = TextService:GetTextSize(s, TS, FONT, Vector2.new(10000, 100)).X
        widthCache[s] = v
    end
    return v
end

local function txt(p, x, y, s, col, w, align)
    return new("TextLabel", p, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w or (textW(s) + 2), LH),
        BackgroundTransparency = 1, Text = s, TextColor3 = col or TEXT, Font = FONT, TextSize = TS,
        TextXAlignment = align or LEFT, TextYAlignment = Enum.TextYAlignment.Center,
    })
end

-- pixel triangle: widths listed top->bottom, centred on pixel column cx
local function tri(p, cx, top, widths, col)
    for i, wd in ipairs(widths) do rect(p, cx - math.floor(wd / 2), top + i - 1, wd, 1, col) end
end

-- 1px dither using gradients, chunks of <= 10 px
local stippleCache = {}
local function stippleSeq(n, c0, c1, par)
    local key = n .. tostring(c0) .. tostring(c1) .. par
    if stippleCache[key] then return stippleCache[key] end
    local kps = {}
    for i = 0, n - 1 do
        local col = ((i + par) % 2 == 0) and c1 or c0
        local t0 = i / n
        local t1 = (i + 1) / n
        if i > 0 then t0 += 0.0005 end
        table.insert(kps, ColorSequenceKeypoint.new(t0, col))
        table.insert(kps, ColorSequenceKeypoint.new(i == n - 1 and 1 or t1, col))
    end
    local seq = ColorSequence.new(kps)
    stippleCache[key] = seq
    return seq
end
local function stipple(p, x, y, w, h, c0, c1)
    local holder = box(p, x, y, w, h)
    for row = 0, h - 1 do
        local cx = 0
        while cx < w do
            local n = math.min(10, w - cx)
            local f = rect(holder, cx, row, n, 1, HL)
            new("UIGradient", f, { Color = stippleSeq(n, c0, c1, (row + cx) % 2) })
            cx += n
        end
    end
    return holder
end

---------------------------------------------------------------------------
-- input plumbing
---------------------------------------------------------------------------
local pressId, blockedPress = 0, -1
local popup -- { frame, opener, onClose }
local dragFn -- called every frame while LMB held
local holdFn
local releaseFn -- called once when LMB released
local capture -- keybind capture { key, label }

local function mouse() return UIS:GetMouseLocation() end
local function inside(o, m)
    local p, s = o.AbsolutePosition, o.AbsoluteSize
    return m.X >= p.X and m.Y >= p.Y and m.X < p.X + s.X and m.Y < p.Y + s.Y
end
local function closePopup()
    if popup then
        local pp = popup
        popup = nil
        pp.frame:Destroy()
        if pp.onClose then pp.onClose() end
    end
end
local function blocked() return popup ~= nil or blockedPress == pressId or capture ~= nil end

local function hit(p, x, y, w, h, fn)
    local b = new("TextButton", p, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
    })
    if fn then
        b.MouseButton1Click:Connect(function()
            if blocked() then return end
            fn()
        end)
    end
    return b
end
local function onPress(obj, fn)
    obj.InputBegan:Connect(function(input)
        if input.UserInputType == MB1 and not blocked() then fn() end
    end)
end

-- tooltip
local tipFrame
local function hideTip() if tipFrame then tipFrame:Destroy() tipFrame = nil end end
local function showTip(text)
    hideTip()
    if popup then return end
    local m = mouse()
    local w, h = textW(text) + 8, LH + 4
    tipFrame = rect(ov, m.X + 14, m.Y + 18, w, h, TIPBG)
    edge(tipFrame, 0, 0, w, h, DK, DK)
    txt(tipFrame, 4, 2, text)
end
local function attachTip(obj, text)
    obj.MouseEnter:Connect(function() showTip(text) end)
    obj.MouseMoved:Connect(function() showTip(text) end)
    obj.MouseLeave:Connect(hideTip)
end

---------------------------------------------------------------------------
-- window state
---------------------------------------------------------------------------
local root, canvas, sbHolder
local winX, winY
local tab = 1
local scrollY = 0
local maxScroll, availH, contentHeight = 0, 0, 0
local setScroll
local checkVis, radioVis = {}, {}
local listTop = {}
local menuTitles = {}
local openMenuName
local buildAll, renderPage

local function regCheck(key, f)
    checkVis[key] = checkVis[key] or {}
    table.insert(checkVis[key], f)
end
local function setBool(key, v)
    S[key] = v
    fire(key)
    for _, f in ipairs(checkVis[key] or {}) do if f.Parent then f.Visible = v end end
end

---------------------------------------------------------------------------
-- bind system
--   key names: keyboard "f", "leftshift", ... ; mouse "mb2", "mb3"; unbound "-"
--   modes: "Toggle" | "Hold" | "Always" | "Press" (Press = fire on every press)
---------------------------------------------------------------------------
local BINDS = {}   -- { kb, label, boolKey?, cb?, active }
local MODE = {}    -- MODE[kbKey] = mode
local ctxTargets, kbTargets = {}, {}

local function bindActive(b)
    if b.boolKey then return S[b.boolKey] == true end
    return b.active == true
end

local bindListOn = false
local bindListFrame
local blX, blY = 12, 240
local function refreshBindList()
    if bindListFrame then bindListFrame:Destroy() bindListFrame = nil end
    if not bindListOn then return end
    local rows = {}
    for _, b in ipairs(BINDS) do
        if S[b.kb] ~= "-" or MODE[b.kb] == "Always" then table.insert(rows, b) end
    end
    local w = textW("keybinds") + 40
    for _, b in ipairs(rows) do
        w = math.max(w, textW(b.label) + textW("[" .. S[b.kb] .. "]") + 30)
    end
    local h = 3 + 18 + 2 + #rows * 16 + 4
    local f = rect(ov, blX, blY, w, h, FACE)
    bindListFrame = f
    raised(f, 0, 0, w, h)
    rect(f, 3, 3, w - 6, 18, NAVY)
    txt(f, 7, 4, "keybinds", HL)
    for i, b in ipairs(rows) do
        local on = bindActive(b)
        local y = 3 + 18 + 2 + (i - 1) * 16
        local col = on and TEXT or SH
        txt(f, 7, y, b.label, col)
        local k = MODE[b.kb] == "Always" and "always" or S[b.kb]
        txt(f, 0, y, "[" .. k .. "]", col, w - 7, RIGHT)
    end
    local drag = hit(f, 3, 3, w - 6, 18)
    onPress(drag, function()
        local m = mouse()
        local ox, oy = m.X - blX, m.Y - blY
        dragFn = function(mm)
            blX, blY = mm.X - ox, mm.Y - oy
            if bindListFrame then bindListFrame.Position = UDim2.fromOffset(blX, blY) end
        end
    end)
end

local function setActive(b, on)
    if b.boolKey then
        if S[b.boolKey] ~= on then setBool(b.boolKey, on) end
    elseif b.active ~= on then
        b.active = on
        if b.cb then task.spawn(b.cb, on) end
    end
    refreshBindList()
end

local function applyMode(b)
    if MODE[b.kb] == "Always" then setActive(b, true) end
end

local function handleBind(name, down)
    if not name then return end
    for _, b in ipairs(BINDS) do
        if S[b.kb] == name then
            local mode = MODE[b.kb] or "Toggle"
            if mode == "Hold" then
                setActive(b, down)
            elseif down then
                if mode == "Toggle" then
                    setActive(b, not bindActive(b))
                elseif mode == "Press" then
                    if b.boolKey then setBool(b.boolKey, not S[b.boolKey])
                    elseif b.cb then task.spawn(b.cb, true) end
                end
            end
        end
    end
end

local function inputName(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.Keyboard then return string.lower(input.KeyCode.Name) end
    if t == Enum.UserInputType.MouseButton2 then return "mb2" end
    if t == Enum.UserInputType.MouseButton3 then return "mb3" end
    return nil
end

---------------------------------------------------------------------------
-- clipboard (context menu Cut / Copy / Paste / Properties)
---------------------------------------------------------------------------
local CLIP -- { kind, value, n }

local function copyVal(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = x end
    return t
end

local function valueKey(it)
    if it.k == "kbl" then return it.kb end
    return it.key
end

local function valueKind(it)
    local k = it.k
    if k == "cb" or k == "ck" or k == "cc" or k == "cc2" then return "bool" end
    if k == "sl" or k == "sp" then return "number" end
    if k == "co" or k == "lb" or k == "rb" then return "index" end
    if k == "mc" then return "multi" end
    if k == "in" then return "text" end
    if k == "kbl" then return "key" end
    return nil
end

local function itemCount(it)
    if it.items then return #it.items end
    return it.count or 0
end

local function valueText(it, v)
    local kind = valueKind(it)
    if kind == "index" then
        return it.items and tostring(it.items[v + 1]) or tostring(it.opts and it.opts[v + 1] or v)
    elseif kind == "multi" then
        local out = {}
        for i, name in ipairs(it.items) do if v[i] then table.insert(out, name) end end
        return table.concat(out, ", ")
    elseif kind == "number" and it.fmt then
        return string.format(it.fmt, v)
    end
    return tostring(v)
end

local function setValue(it, v)
    local key = valueKey(it)
    if valueKind(it) == "bool" then
        setBool(key, v == true)
    else
        if it.k == "sl" or it.k == "sp" then
            v = math.clamp(tonumber(v) or 0, it.min, it.max)
            if it.int or it.k == "sp" then v = math.floor(v + 0.5) end
        end
        S[key] = copyVal(v)
        fire(key)
    end
    refreshBindList()
    renderPage()
end

local function sysClipboard(s)
    local env = getfenv()
    local f = env.setclipboard or env.toclipboard
    local syn = env.syn
    if not f and type(syn) == "table" then f = rawget(syn, "write_clipboard") end
    if f then pcall(f, s) end
end

local function canPaste(it)
    if not CLIP then return false end
    local kind = valueKind(it)
    if kind == "text" then return true end
    if CLIP.kind ~= kind then return false end
    if kind == "index" then return CLIP.value < itemCount(it) end
    if kind == "multi" then return CLIP.n == itemCount(it) end
    return true
end

local function doCopy(it)
    local v = S[valueKey(it)]
    CLIP = { kind = valueKind(it), value = copyVal(v), n = itemCount(it), text = valueText(it, v) }
    sysClipboard(CLIP.text)
end

local function doCut(it)
    doCopy(it)
    if valueKind(it) == "text" then setValue(it, "") else setValue(it, copyVal(it.def)) end
end

local function doPaste(it)
    if not canPaste(it) then return end
    if valueKind(it) == "text" then
        setValue(it, CLIP.kind == "text" and CLIP.value or CLIP.text)
    else
        setValue(it, copyVal(CLIP.value))
    end
end

---------------------------------------------------------------------------
-- widgets
---------------------------------------------------------------------------
local CHECK = { { 6 }, { 5, 6 }, { 0, 4, 5, 6 }, { 0, 1, 3, 4, 5 }, { 0, 1, 2, 3, 4 }, { 1, 2, 3 }, { 2 } }

local function drawCheckbox(p, x, y, label, key)
    rect(p, x, y, 13, 13, FIELD)
    sunken(p, x, y, 13, 13)
    local m = box(p, x + 3, y + 3, 7, 7)
    for r, cols in ipairs(CHECK) do
        for _, cc in ipairs(cols) do rect(m, cc, r - 1, 1, 1, TEXT) end
    end
    m.Visible = S[key] == true
    regCheck(key, m)
    txt(p, x + 18, y - 1, label)
    return hit(p, x, y, 18 + textW(label) + 2, 13, function() setBool(key, not S[key]) refreshBindList() end)
end

local function drawKeybind(p, x, y, kb)
    rect(p, x, y, 34, 14, FIELD)
    sunken(p, x, y, 34, 14)
    local l = txt(p, x, y - 1, S[kb], TEXT, 34, CENTER)
    if MODE[kb] == "Always" then l.Text = "on" end
    hit(p, x, y, 34, 14, function()
        capture = { key = kb, label = l }
        l.Text = "..."
    end)
    table.insert(kbTargets, { x = x, y = y, w = 34, h = 14, kb = kb })
end

local function drawSwatch(p, x, y, colKey)
    local a = ALPHA[colKey] or 1
    if a < 0.999 then
        local cb = box(p, x + 1, y + 1, 24, 12, true)
        rect(cb, 0, 0, 24, 12, RGB(170, 170, 170))
        for row = 0, 1 do
            for col = 0, 3 do
                if (row + col) % 2 == 1 then rect(cb, col * 6, row * 6, 6, 6, RGB(110, 110, 110)) end
            end
        end
    end
    local f = rect(p, x + 1, y + 1, 24, 12, S[colKey])
    f.BackgroundTransparency = 1 - a
    sunken(p, x, y, 26, 14)
end

local function drawThumb(th)
    rect(th, 0, 0, 11, 13, FACE)
    for k = 0, 5 do rect(th, k, 13 + k, 11 - 2 * k, 1, FACE) end
    rect(th, 0, 0, 11, 1, HL)
    rect(th, 0, 0, 1, 13, HL)
    rect(th, 1, 1, 9, 1, LIGHT)
    rect(th, 1, 1, 1, 12, LIGHT)
    rect(th, 10, 0, 1, 13, DK)
    rect(th, 9, 1, 1, 12, SH)
    for k = 0, 4 do rect(th, 9 - k, 13 + k, 1, 1, SH) end
    for k = 0, 5 do
        rect(th, k, 13 + k, 1, 1, HL)
        rect(th, 10 - k, 13 + k, 1, 1, DK)
    end
end

local function drawSlider(p, x, y, w, it)
    local function fmtv(v) return string.format(it.fmt, v) end
    txt(p, x, y, it.label)
    local vl = txt(p, x, y, fmtv(S[it.key]), TEXT, w, RIGHT)
    local ty = y + LH + 3
    rect(p, x, ty + 6, w, 1, SH)
    rect(p, x, ty + 7, w, 1, HL)
    local n = math.max(4, math.floor(w / 16))
    for i = 0, n do rect(p, math.floor(x + (w - 1) * i / n + 0.5), ty + 19, 1, 3, SH) end
    local th = box(p, 0, ty, 11, 19)
    drawThumb(th)
    local function place(t)
        th.Position = UDim2.fromOffset(math.floor(x + t * (w - 11) + 0.5), ty)
    end
    local span = it.max - it.min
    place(span ~= 0 and math.clamp((S[it.key] - it.min) / span, 0, 1) or 0)
    local hb = hit(p, x, ty, w, 22)
    onPress(hb, function()
        dragFn = function(m)
            local mx = m.X - p.AbsolutePosition.X
            local t = math.clamp((mx - (x + 5.5)) / (w - 11), 0, 1)
            local v = it.min + t * span
            if it.int then v = math.floor(v + 0.5) end
            if S[it.key] ~= v then S[it.key] = v fire(it.key) end
            vl.Text = fmtv(v)
            place(t)
        end
        dragFn(mouse())
    end)
    return hb
end

local function multiSummary(sel, items)
    local out = {}
    for i, name in ipairs(items) do if sel[i] then table.insert(out, name) end end
    return #out > 0 and table.concat(out, ", ") or "none"
end

local function openList(boxObj, items, multiSel, current, onPick)
    closePopup()
    local bp, bs = boxObj.AbsolutePosition, boxObj.AbsoluteSize
    local itemH = 18
    local n = #items
    local listH = itemH * n + 2
    local bodyTopAbs = root.AbsolutePosition.Y + 44
    local bodyBotAbs = root.AbsolutePosition.Y + H - 25
    local top = bp.Y + bs.Y
    if top + listH > bodyBotAbs and bp.Y - listH >= bodyTopAbs then top = bp.Y - listH end
    local f = rect(ov, bp.X, top, bs.X, listH, FIELD)
    edge(f, 0, 0, bs.X, listH, DK, DK)
    local rows = {}
    local hovered
    local function refresh()
        for i, r in ipairs(rows) do
            local navy, light
            if multiSel then
                navy = multiSel[i]
                light = not navy and i == hovered
            else
                navy = (hovered and i == hovered) or (not hovered and i == current())
            end
            r.bg.BackgroundTransparency = (navy or light) and 0 or 1
            r.bg.BackgroundColor3 = navy and NAVY or LIGHT
            r.t.TextColor3 = navy and SELTEXT or TEXT
        end
    end
    for i, name in ipairs(items) do
        local bg = rect(f, 2, 2 + itemH * (i - 1), bs.X - 4, itemH, NAVY)
        local t = txt(f, 5, 2 + itemH * (i - 1) + 1, name)
        local b = hit(f, 0, 2 + itemH * (i - 1), bs.X, itemH)
        b.MouseEnter:Connect(function() hovered = i refresh() end)
        b.MouseLeave:Connect(function() if hovered == i then hovered = nil refresh() end end)
        b.MouseButton1Click:Connect(function()
            onPick(i)
            if multiSel then refresh() else closePopup() end
        end)
        rows[i] = { bg = bg, t = t }
    end
    refresh()
    popup = { frame = f, opener = boxObj }
end

local function comboField(p, x, y, w, label)
    local by = y
    if label ~= "" then
        txt(p, x, y, label)
        by = y + LH + 2
    end
    rect(p, x, by, w, 20, FIELD)
    sunken(p, x, by, w, 20)
    local ax = x + w - 18
    rect(p, ax, by + 2, 16, 16, FACE)
    raised(p, ax, by + 2, 16, 16)
    tri(p, ax + 7, by + 2 + 6, { 7, 5, 3, 1 }, TEXT)
    return by, ax
end

local function drawCombo(p, x, y, w, it)
    local by = comboField(p, x, y, w, it.label)
    local t = txt(p, x + 5, by + 2, it.items[S[it.key] + 1] or "")
    t.Size = UDim2.fromOffset(w - 25, LH)
    local hb = hit(p, x, by, w, 20)
    hb.MouseButton1Click:Connect(function()
        if popup and popup.opener == hb then closePopup() return end
        if blocked() then return end
        openList(hb, it.items, nil, function() return S[it.key] + 1 end, function(i)
            S[it.key] = i - 1
            fire(it.key)
            t.Text = it.items[i]
        end)
    end)
    return hb
end

local function drawMulti(p, x, y, w, it)
    local by, ax = comboField(p, x, y, w, it.label)
    local clip = box(p, x + 4, by, ax - 1 - (x + 4), 20, true)
    local t = txt(clip, 1, 2, multiSummary(S[it.key], it.items), TEXT, 1000)
    local hb = hit(p, x, by, w, 20)
    hb.MouseButton1Click:Connect(function()
        if popup and popup.opener == hb then closePopup() return end
        if blocked() then return end
        openList(hb, it.items, S[it.key], nil, function(i)
            S[it.key][i] = not S[it.key][i]
            fire(it.key)
            t.Text = multiSummary(S[it.key], it.items)
        end)
    end)
    return hb
end

local function drawRadio(p, x, y, it)
    local o = rect(p, x, y, 13, 13, SH)
    new("UICorner", o, { CornerRadius = UDim.new(0.5, 0) })
    local i = rect(p, x + 1, y + 1, 11, 11, FIELD)
    new("UICorner", i, { CornerRadius = UDim.new(0.5, 0) })
    local d = rect(p, x + 4, y + 4, 5, 5, TEXT)
    new("UICorner", d, { CornerRadius = UDim.new(0.5, 0) })
    d.Visible = S[it.key] == it.idx
    radioVis[it.key] = radioVis[it.key] or {}
    radioVis[it.key][it.idx] = d
    txt(p, x + 18, y - 1, it.label)
    return hit(p, x, y, 18 + textW(it.label) + 2, 13, function()
        S[it.key] = it.idx
        fire(it.key)
        for idx, dot in pairs(radioVis[it.key]) do if dot.Parent then dot.Visible = idx == it.idx end end
    end)
end

local function drawListBox(p, x, y, w, it)
    local rowH = 17
    local h = rowH * it.rows + 4
    local count = #it.items
    local scrollable = count > it.rows
    local sbW = scrollable and 10 or 0
    local maxTop = scrollable and (count - it.rows) or 0
    local holder = box(p, x, y, w, h)
    local hb
    local function draw()
        for _, ch in ipairs(holder:GetChildren()) do ch:Destroy() end
        local top = math.clamp(listTop[it.id] or 0, 0, maxTop)
        listTop[it.id] = top
        rect(holder, 0, 0, w, h, FIELD)
        sunken(holder, 0, 0, w, h)
        local listR = w - 2 - sbW
        local clip = box(holder, 2, 2, listR - 2, h - 4, true)
        for row = 0, it.rows - 1 do
            local idx = top + row
            if idx >= count then break end
            local sel = idx == S[it.key]
            if sel then rect(clip, 0, row * rowH, listR - 2, rowH, NAVY) end
            txt(clip, 4, row * rowH + 0.5, it.items[idx + 1], sel and SELTEXT or TEXT)
            hit(clip, 0, row * rowH, listR - 2, rowH, function()
                if S[it.key] ~= idx then S[it.key] = idx fire(it.key) draw() end
            end)
        end
        if scrollable then
            local cx, cy, cw, ch = listR, 2, w - 2 - listR, h - 4
            local trackY, trackH = cy + cw, ch - cw * 2
            stipple(holder, cx, trackY, cw, trackH, HL, FACE)
            for _, up in ipairs({ true, false }) do
                local ay = up and cy or (cy + ch - cw)
                rect(holder, cx, ay, cw, cw, FACE)
                raised(holder, cx, ay, cw, cw)
                tri(holder, cx + 4, ay + 3, up and { 1, 3, 5 } or { 5, 3, 1 }, TEXT)
                hit(holder, cx, ay, cw, cw, function()
                    listTop[it.id] = (listTop[it.id] or 0) + (up and -1 or 1)
                    draw()
                end)
            end
            local thumbH = math.clamp(trackH * it.rows / count, 8, trackH)
            local thumbY = math.floor(trackY + (trackH - thumbH) * (maxTop > 0 and top / maxTop or 0) + 0.5)
            rect(holder, cx, thumbY, cw, thumbH, FACE)
            raised(holder, cx, thumbY, cw, thumbH)
            hit(holder, cx, trackY, cw, thumbY - trackY, function()
                listTop[it.id] = top - it.rows
                draw()
            end)
            hit(holder, cx, thumbY + thumbH, cw, trackY + trackH - thumbY - thumbH, function()
                listTop[it.id] = top + it.rows
                draw()
            end)
        end
    end
    draw()
    hb = holder
    holder.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseWheel and scrollable and not popup then
            listTop[it.id] = (listTop[it.id] or 0) - math.sign(input.Position.Z)
            draw()
        end
    end)
    return hb
end

local function drawSpin(p, x, y, w, it)
    txt(p, x, y + 2, it.label)
    local fa = x + w - 56
    local boxB = x + w - 15
    rect(p, fa, y, boxB - fa, 20, FIELD)
    sunken(p, fa, y, boxB - fa, 20)
    local vl = txt(p, fa, y + 2, tostring(S[it.key]), TEXT, boxB - 4 - fa, RIGHT)
    for _, up in ipairs({ true, false }) do
        local ay = up and y or y + 10
        local c0 = box(p, boxB, ay, 15, 10)
        rect(c0, 0, 0, 15, 10, FACE)
        local r = box(c0, 0, 0, 15, 10) raised(r, 0, 0, 15, 10)
        local pr = box(c0, 0, 0, 15, 10) pressed(pr, 0, 0, 15, 10) pr.Visible = false
        local arrow = box(c0, 0, 0, 15, 10)
        tri(arrow, 7, 3, up and { 1, 3, 5, 7 } or { 7, 5, 3, 1 }, TEXT)
        local b = hit(p, boxB, ay, 15, 10, function()
            S[it.key] = math.clamp(S[it.key] + (up and it.step or -it.step), it.min, it.max)
            vl.Text = tostring(S[it.key])
            fire(it.key)
        end)
        b.MouseButton1Down:Connect(function()
            if blocked() then return end
            pr.Visible, r.Visible = true, false
            arrow.Position = UDim2.fromOffset(1, 1)
        end)
        local function up_()
            pr.Visible, r.Visible = false, true
            arrow.Position = UDim2.fromOffset(0, 0)
        end
        b.MouseButton1Up:Connect(up_)
        b.MouseLeave:Connect(up_)
    end
end

local function drawInput(p, x, y, w, it)
    rect(p, x, y, w, 20, FIELD)
    sunken(p, x, y, w, 20)
    local clip = box(p, x + 4, y + 1, w - 6, 18, true)
    local tb = new("TextBox", clip, {
        Position = UDim2.fromOffset(0, 1), Size = UDim2.fromOffset(w - 6, LH), BackgroundTransparency = 1,
        Text = S[it.key], TextColor3 = TEXT, Font = FONT, TextSize = TS, TextXAlignment = LEFT,
        ClearTextOnFocus = false,
    })
    tb:GetPropertyChangedSignal("Text"):Connect(function() S[it.key] = tb.Text fire(it.key) end)
    return tb
end

local function drawProgress(p, x, y, w, frac)
    rect(p, x, y, w, 18, FIELD)
    sunken(p, x, y, w, 18)
    local fillRight = x + 3 + (w - 6) * math.clamp(frac, 0, 1)
    local bx = x + 3
    while bx + 7 <= fillRight do
        rect(p, math.floor(bx), y + 3, 7, 12, NAVY)
        bx += 9
    end
end

local function drawButton(p, x, y, w, it)
    local bw = it.full and w or (textW(it.label) + 18)
    local c0 = box(p, x, y, bw, 23)
    rect(c0, 0, 0, bw, 23, FACE)
    local r = box(c0, 0, 0, bw, 23) raised(r, 0, 0, bw, 23)
    local pr = box(c0, 0, 0, bw, 23) pressed(pr, 0, 0, bw, 23) pr.Visible = false
    local t = txt(c0, 0, 3, it.label, TEXT, bw, CENTER)
    local b = hit(p, x, y, bw, 23, function() if it.cb then task.spawn(it.cb) end end)
    b.MouseButton1Down:Connect(function()
        if blocked() then return end
        pr.Visible, r.Visible = true, false
        t.Position = UDim2.fromOffset(1, 4)
    end)
    local function release()
        pr.Visible, r.Visible = false, true
        t.Position = UDim2.fromOffset(0, 3)
    end
    b.MouseButton1Up:Connect(release)
    b.MouseLeave:Connect(release)
    return b, bw
end

local function drawTree(p, x, y, it)
    rect(p, x, y + 2, 9, 9, FIELD)
    edge(p, x, y + 2, 9, 9, SH, SH)
    rect(p, x + 2, y + 6, 5, 1, TEXT)
    if not S[it.id] then rect(p, x + 4, y + 4, 1, 5, TEXT) end
    txt(p, x + 14, y - 1, it.label)
    return hit(p, x, y, 14 + textW(it.label) + 2, 14, function()
        S[it.id] = not S[it.id]
        renderPage()
    end)
end

---------------------------------------------------------------------------
-- layout
---------------------------------------------------------------------------
local HEIGHTS = {
    cb = 14, ck = 14, cc = 14, cc2 = 14, rb = 14, lbl = 14, link = 14, kbl = 14, tree = 14,
    st = LH, sep = 7, sl = LH + 3 + 22, co = 20 + LH + 2, mc = 20 + LH + 2, sp = 20, ["in"] = 20, pb = 18, btn = 23,
}
local function itemH(it)
    if it.k == "lb" then return 17 * it.rows + 4 end
    return HEIGHTS[it.k] or 14
end
local function measure(items)
    local s = 0
    for _, it in ipairs(items) do
        if it.k ~= "tip" then
            s += itemH(it) + 4
            if it.k == "tree" and S[it.id] then s += measure(it.children) end
        end
    end
    return s
end

local function renderItems(p, items, x, y, w, right)
    local last
    for _, it in ipairs(items) do
        local k = it.k
        if k == "tip" then
            if last then attachTip(last, it.text) end
        else
            local h = itemH(it)
            local obj
            if k == "cb" then
                obj = drawCheckbox(p, x, y, it.label, it.key)
            elseif k == "ck" then
                obj = drawCheckbox(p, x, y, it.label, it.key)
                drawKeybind(p, right - 34, y, it.kb)
            elseif k == "cc" then
                obj = drawCheckbox(p, x, y, it.label, it.key)
                drawSwatch(p, right - 26, y, it.col)
            elseif k == "cc2" then
                obj = drawCheckbox(p, x, y, it.label, it.key)
                drawSwatch(p, right - 26 * 2 - 2, y, it.col1)
                drawSwatch(p, right - 26, y, it.col2)
            elseif k == "kbl" then
                txt(p, x, y, it.label)
                drawKeybind(p, right - 34, y, it.kb)
            elseif k == "sl" then
                obj = drawSlider(p, x, y, w, it)
            elseif k == "co" then
                obj = drawCombo(p, x, y, w, it)
            elseif k == "mc" then
                obj = drawMulti(p, x, y, w, it)
            elseif k == "st" then
                txt(p, x, y, it.label)
                local lx = x + textW(it.label) + 5
                rect(p, lx, y + 8, x + w - lx, 1, SH)
                rect(p, lx, y + 9, x + w - lx, 1, HL)
            elseif k == "sep" then
                rect(p, x, y + 3, w, 1, SH)
                rect(p, x, y + 4, w, 1, HL)
            elseif k == "lbl" then
                obj = txt(p, x, y, it.label)
            elseif k == "link" then
                txt(p, x, y, it.label, LINK)
                rect(p, x, y + LH - 1, textW(it.label), 1, LINK)
                obj = hit(p, x, y, textW(it.label), LH, function() if it.cb then task.spawn(it.cb) end end)
            elseif k == "rb" then
                obj = drawRadio(p, x, y, it)
            elseif k == "lb" then
                obj = drawListBox(p, x, y, w, it)
            elseif k == "sp" then
                drawSpin(p, x, y, w, it)
            elseif k == "in" then
                obj = drawInput(p, x, y, w, it)
            elseif k == "pb" then
                drawProgress(p, x, y, w, it.value)
            elseif k == "btn" then
                obj = drawButton(p, x, y, w, it)
            elseif k == "tree" then
                obj = drawTree(p, x, y, it)
            end
            last = obj
            if valueKind(it) then table.insert(ctxTargets, { x = x, y = y, w = w, h = h, it = it }) end
            y += h + 4
            if k == "tree" and S[it.id] then
                y = renderItems(p, it.children, x + 16, y, w - 16, right)
            end
        end
    end
    return y
end

---------------------------------------------------------------------------
-- scrollbar
---------------------------------------------------------------------------
local thumbFrame, thumbH, trackTop, trackH

function setScroll(v)
    scrollY = math.clamp(v, 0, maxScroll)
    if canvas then canvas.Position = UDim2.fromOffset(-4, -45 - math.floor(scrollY + 0.5)) end
    if thumbFrame then
        local frac = maxScroll > 0 and scrollY / maxScroll or 0
        thumbFrame.Position = UDim2.fromOffset(W - 21, math.floor(trackTop + (trackH - thumbH) * frac + 0.5))
    end
end

local function drawScrollbar()
    for _, ch in ipairs(sbHolder:GetChildren()) do ch:Destroy() end
    thumbFrame = nil
    if maxScroll <= 0 then return end
    local sx, sy, sh = W - 21, 46, (H - 27) - 46
    trackTop = sy + 16
    trackH = sh - 32
    stipple(sbHolder, sx, trackTop, 16, trackH, HL, FACE)
    for _, up in ipairs({ true, false }) do
        local ay = up and sy or (sy + sh - 16)
        local c0 = box(sbHolder, sx, ay, 16, 16)
        rect(c0, 0, 0, 16, 16, FACE)
        local r = box(c0, 0, 0, 16, 16) raised(r, 0, 0, 16, 16)
        local pr = box(c0, 0, 0, 16, 16) pressed(pr, 0, 0, 16, 16) pr.Visible = false
        local arrow = box(c0, 0, 0, 16, 16)
        tri(arrow, 7, 5, up and { 1, 3, 5, 7 } or { 7, 5, 3, 1 }, TEXT)
        local b = hit(sbHolder, sx, ay, 16, 16)
        onPress(b, function()
            pr.Visible, r.Visible = true, false
            arrow.Position = UDim2.fromOffset(1, 1)
            holdFn = function() setScroll(scrollY + (up and -4 or 4)) end
            dragFn = function(m)
                if not inside(b, m) then
                    pr.Visible, r.Visible = false, true
                    arrow.Position = UDim2.fromOffset(0, 0)
                end
            end
        end)
        b.InputEnded:Connect(function(input)
            if input.UserInputType == MB1 then
                pr.Visible, r.Visible = false, true
                arrow.Position = UDim2.fromOffset(0, 0)
            end
        end)
    end
    thumbH = math.clamp(trackH * availH / contentHeight, 16, trackH)
    thumbH = math.floor(thumbH + 0.5)
    thumbFrame = box(sbHolder, sx, trackTop, 16, thumbH)
    rect(thumbFrame, 0, 0, 16, thumbH, FACE)
    raised(thumbFrame, 0, 0, 16, thumbH)
    local trackHit = hit(sbHolder, sx, trackTop, 16, trackH)
    onPress(trackHit, function()
        local m = mouse()
        local ty = thumbFrame.AbsolutePosition.Y
        if m.Y >= ty and m.Y < ty + thumbH then
            local grab = m.Y - ty
            dragFn = function(mm)
                local base = root.AbsolutePosition.Y + trackTop
                local f = math.clamp((mm.Y - grab - base) / math.max(trackH - thumbH, 1), 0, 1)
                setScroll(f * maxScroll)
            end
        elseif m.Y < ty then
            setScroll(scrollY - availH * 0.9)
        else
            setScroll(scrollY + availH * 0.9)
        end
    end)
    setScroll(scrollY)
end

---------------------------------------------------------------------------
-- page render
---------------------------------------------------------------------------
function renderPage()
    closePopup()
    hideTip()
    for _, ch in ipairs(canvas:GetChildren()) do ch:Destroy() end
    checkVis, radioVis = {}, {}
    ctxTargets, kbTargets = {}, {}

    local groups = PAGES[tab] or {}
    local colH = { 4, 4 }
    for _, g in ipairs(groups) do colH[g.col] += measure(g.items) + 20 + 6 end
    contentHeight = math.max(colH[1], colH[2])
    availH = (H - 30) - 49
    maxScroll = math.max(0, contentHeight - availH)

    local contentMaxX = W - 8 - (maxScroll > 0 and 16 or 0)
    local totalW = contentMaxX - 8
    local gw = math.floor((totalW - 5) / 2)
    local colX = { 8, 8 + gw + 5 }
    local colY = { 53, 53 }

    for _, g in ipairs(groups) do
        local gx, gy = colX[g.col], colY[g.col]
        local gh = measure(g.items) + 20
        etched(canvas, gx, gy, gw, gh)
        local lw = textW(g.title)
        rect(canvas, gx + 5, gy - 1, lw + 4, 3, FACE)
        txt(canvas, gx + 7, gy - 7, g.title)
        renderItems(canvas, g.items, gx + 9, gy + 15, gw - 18, gx + gw - 9)
        colY[g.col] = gy + gh + 6
    end
    canvas.Size = UDim2.fromOffset(W, 45 + contentHeight + 80)
    drawScrollbar()
    setScroll(scrollY)
end

---------------------------------------------------------------------------
-- menus
---------------------------------------------------------------------------
local MENUS = {
    File = { { "New", 1, "Ctrl+N" }, { "Open...", 1, "Ctrl+O" }, { "Save", 1, "Ctrl+S" }, "-", { "Exit", 2, nil, act = "exit" } },
    Edit = { { "Undo", 1, "Ctrl+Z", disabled = true }, "-", { "Cut", 3, "Ctrl+X" }, { "Copy", 1, "Ctrl+C" }, { "Paste", 1, "Ctrl+V" } },
    View = { { "Toolbar", 1, nil, check = "viewToolbar" }, { "Status Bar", 1, nil, check = "viewStatusBar" } },
    Help = { { "About...", 1, nil } },
    Context = { { "Cut", 3, "Ctrl+X" }, { "Copy", 1, "Ctrl+C" }, { "Paste", 1, "Ctrl+V" }, "-", { "Properties", 2, nil } },
}

local function underline(p, x, y, s, idx, col)
    local x0 = textW(string.sub(s, 1, idx - 1))
    local x1 = textW(string.sub(s, 1, idx))
    rect(p, x + x0, y + LH - 1, x1 - x0, 1, col)
end

local function setTitleLit(name, lit)
    local t = menuTitles[name]
    if not t or not t.bg.Parent then return end
    t.bg.Visible = lit
    t.label.TextColor3 = lit and SELTEXT or TEXT
    t.ul.BackgroundColor3 = lit and SELTEXT or TEXT
end

local function openMenu(name, ax, ay, opener)
    closePopup()
    local items = type(name) == "table" and name or MENUS[name]
    local dw = 0
    local hgt = 3
    for _, e in ipairs(items) do
        if e == "-" then
            hgt += 7
        else
            local need = 20 + textW(e[1]) + (e[3] and (28 + textW(e[3])) or 0) + 12
            dw = math.max(dw, need)
            hgt += 18
        end
    end
    hgt += 3
    dw = math.max(dw, 40)
    local f = rect(ov, ax, ay, dw, hgt, FACE)
    raised(f, 0, 0, dw, hgt)
    local cy = 3
    for _, e in ipairs(items) do
        if e == "-" then
            rect(f, 3, cy + 3, dw - 6, 1, SH)
            rect(f, 3, cy + 4, dw - 6, 1, HL)
            cy += 7
        else
            local row = box(f, 0, cy, dw, 18)
            local bg = rect(row, 2, 0, dw - 4, 18, NAVY)
            bg.Visible = false
            local col = e.disabled and SH or TEXT
            local lbl = txt(row, 20, 1, e[1], col)
            local ul = box(row, 20, 1, 1, 1)
            underline(ul, 0, 0, e[1], e[2], col)
            local sc
            if e[3] then sc = txt(row, dw - textW(e[3]) - 10, 1, e[3], col) end
            local mark
            if e.check or e.checked ~= nil then
                mark = box(row, 6, 5, 8, 8)
                for k = 0, 2 do rect(mark, k, 3 + k, 1, 2, col) end
                for k = 0, 4 do rect(mark, 3 + k, 4 - k, 1, 2, col) end
                mark.Visible = e.checked == true or (e.check ~= nil and S[e.check] == true)
            end
            local function paint(hov)
                local cc = e.disabled and SH or (hov and SELTEXT or TEXT)
                bg.Visible = hov and not e.disabled
                lbl.TextColor3 = cc
                if sc then sc.TextColor3 = cc end
                for _, d in ipairs(ul:GetDescendants()) do if d:IsA("Frame") then d.BackgroundColor3 = cc end end
                if mark then for _, d in ipairs(mark:GetChildren()) do d.BackgroundColor3 = cc end end
            end
            local b = hit(row, 0, 0, dw, 18)
            b.MouseEnter:Connect(function() paint(true) end)
            b.MouseLeave:Connect(function() paint(false) end)
            b.MouseButton1Click:Connect(function()
                if e.disabled then return end
                if e.check then S[e.check] = not S[e.check] end
                closePopup()
                if e.fn then e.fn() end
                if e.act == "exit" then root.Visible = false end
            end)
            cy += 18
        end
    end
    popup = { frame = f, opener = opener, onClose = function()
        if openMenuName then setTitleLit(openMenuName, false) end
        openMenuName = nil
    end }
    if type(name) == "string" and menuTitles[name] then
        openMenuName = name
        setTitleLit(name, true)
    end
end

---------------------------------------------------------------------------
-- window chrome
---------------------------------------------------------------------------
local function drawIcon(p, x, y)
    local ic = box(p, x, y, 14, 14)
    rect(ic, 1, 0, 12, 10, FACE)
    edge(ic, 1, 0, 12, 10, HL, DK)
    rect(ic, 3, 2, 8, 6, RGB(0, 128, 128))
    edge(ic, 3, 2, 8, 6, SH, HL)
    rect(ic, 5, 10, 4, 1, DK)
    rect(ic, 0, 11, 14, 3, FACE)
    edge(ic, 0, 11, 14, 3, HL, DK)
end

local function titleButton(x, y, glyph, enabled, fn)
    local c0 = box(root, x, y, 16, 14)
    rect(c0, 0, 0, 16, 14, FACE)
    local r = box(c0, 0, 0, 16, 14) raised(r, 0, 0, 16, 14)
    local pr = box(c0, 0, 0, 16, 14) pressed(pr, 0, 0, 16, 14) pr.Visible = false
    local g = box(c0, 0, 0, 16, 14)
    local function drawGlyph(gp, cx, cy, col)
        if glyph == 0 then
            rect(gp, cx - 4, cy + 3, 6, 2, col)
        elseif glyph == 1 then
            edge(gp, cx - 4, cy - 4, 9, 9, col, col)
            rect(gp, cx - 4, cy - 4, 9, 2, col)
        else
            for t = -3, 3 do
                rect(gp, cx + t - 1, cy + t - 1, 2, 2, col)
                rect(gp, cx + t - 1, cy - t - 1, 2, 2, col)
            end
        end
    end
    if enabled then
        drawGlyph(g, 8, 7, TEXT)
    else
        drawGlyph(g, 9, 8, HL)
        drawGlyph(g, 8, 7, SH)
    end
    local b = hit(root, x, y, 16, 14)
    if enabled then
        b.MouseButton1Down:Connect(function()
            pr.Visible, r.Visible = true, false
            g.Position = UDim2.fromOffset(1, 1)
        end)
        local function rel()
            pr.Visible, r.Visible = false, true
            g.Position = UDim2.fromOffset(0, 0)
        end
        b.MouseButton1Up:Connect(rel)
        b.MouseLeave:Connect(rel)
        b.MouseButton1Click:Connect(function() if not blocked() then fn() end end)
    end
end

local function drawGrip(cx, cy)
    for i = 0, 2 do
        local o = i * 4
        for k = 0, o do
            local px, py = cx - 2 - o + k, cy - 2 - k
            rect(root, px - 1, py - 1, 1, 1, HL)
            rect(root, px, py - 1, 1, 1, SH)
            rect(root, px, py - 2, 1, 1, SH)
        end
    end
end

function buildAll()
    closePopup()
    hideTip()
    Z = 0
    if root then root:Destroy() end
    menuTitles = {}
    root = new("Frame", gui, {
        Position = UDim2.fromOffset(winX, winY), Size = UDim2.fromOffset(W, H), BackgroundColor3 = FACE,
    })
    raised(root, 0, 0, W, H)

    -- title bar
    rect(root, 3, 3, W - 6, 18, NAVY)
    drawIcon(root, 6, 5)
    txt(root, 24, 4, TITLE, HL)
    local closeX = W - 3 - 16 - 1
    local maxX = closeX - 16
    local minX = maxX - 16 - 1
    titleButton(closeX, 5, 2, true, function() unloadAll() end)
    titleButton(maxX, 5, 1, false)
    titleButton(minX, 5, 0, true, function() root.Visible = false end)
    local dragHit = hit(root, 3, 3, minX - 3, 18)
    onPress(dragHit, function()
        local m = mouse()
        local ox, oy = m.X - winX, m.Y - winY
        dragFn = function(mm)
            winX, winY = mm.X - ox, mm.Y - oy
            root.Position = UDim2.fromOffset(winX, winY)
        end
    end)

    -- body
    local bodyBottom = H - 25
    raised(root, 3, 44, W - 6, bodyBottom - 44)
    local clip = box(root, 4, 45, W - 8, bodyBottom - 1 - 45, true)
    canvas = box(clip, -4, -45, W, 2000)

    -- tabs
    local tx = 7
    for i, name in ipairs(TABS) do
        local w = textW(name) + 16
        local active = i == tab
        local top = active and 23 or 25
        local bot = active and 45 or 43
        rect(root, tx, top, w, bot - top, FACE)
        edge(root, tx, top, w, bot - top, HL, SH)
        rect(root, tx + w - 1, top, 1, bot - top, DK)
        if active then rect(root, tx + 1, 43, w - 2, 3, FACE) end
        txt(root, tx + 8, math.floor((top + bot) / 2 - LH / 2 + 0.5), name)
        hit(root, tx, top, w, bot - top, function()
            if tab ~= i then scrollY = 0 end
            tab = i
            buildAll()
        end)
        tx += w + 2
    end

    sbHolder = box(root, 0, 0, W, H)

    -- status bar
    sunken(root, 3, H - 23, W - 22, 20)
    local lp = Players.LocalPlayer
    txt(root, 8, H - 21, lp.DisplayName ~= "" and lp.DisplayName or lp.Name)
    local uid = STATUS_RIGHT
    txt(root, W - 19 - textW(uid) - 5, H - 21, uid)
    drawGrip(W - 3, H - 3)
    local grip = hit(root, W - 19, H - 19, 16, 16)
    onPress(grip, function()
        -- keep the cursor offset from the corner, rebuild at most ~30 times/sec
        local m0 = mouse()
        local offX, offY = (winX + W) - m0.X, (winY + H) - m0.Y
        local last, pendW, pendH = 0, W, H
        local function apply()
            if pendW ~= W or pendH ~= H then
                W, H = pendW, pendH
                buildAll()
            end
        end
        dragFn = function(m)
            pendW = math.max(MIN_W, math.floor(m.X + offX - winX))
            pendH = math.max(MIN_H, math.floor(m.Y + offY - winY))
            local now = os.clock()
            if now - last >= 0.033 then
                last = now
                apply()
            end
        end
        releaseFn = apply
    end)

    renderPage()
end

---------------------------------------------------------------------------
-- global input
---------------------------------------------------------------------------
local function overBody(m)
    local p = root.AbsolutePosition
    return m.X >= p.X + 3 and m.X < p.X + W - 3 and m.Y >= p.Y + 44 and m.Y < p.Y + H - 25
end

local function findTarget(list, m)
    if not canvas then return nil end
    local cp = canvas.AbsolutePosition
    local mx, my = m.X - cp.X, m.Y - cp.Y
    for _, t in ipairs(list) do
        if mx >= t.x and my >= t.y and mx < t.x + t.w and my < t.y + t.h then return t end
    end
    return nil
end

local function hoveredItem()
    if not (root and root.Visible) then return nil end
    local m = mouse()
    if not overBody(m) then return nil end
    local t = findTarget(ctxTargets, m)
    return t and t.it
end

-- Win95 message box (used by Properties)
local function msgBox(title, lines)
    closePopup()
    local w = textW(title) + 60
    for _, l in ipairs(lines) do w = math.max(w, textW(l) + 24) end
    w = math.max(w, 180)
    local h = 3 + 18 + 10 + #lines * 16 + 10 + 23 + 10
    local rp = root.AbsolutePosition
    local f = rect(ov, math.floor(rp.X + (W - w) / 2), math.floor(rp.Y + (H - h) / 2), w, h, FACE)
    raised(f, 0, 0, w, h)
    rect(f, 3, 3, w - 6, 18, NAVY)
    txt(f, 7, 4, title, HL)
    for i, l in ipairs(lines) do txt(f, 12, 3 + 18 + 10 + (i - 1) * 16, l) end
    local bw, by = 75, h - 10 - 23
    local bx = math.floor((w - bw) / 2)
    rect(f, bx, by, bw, 23, FACE)
    raised(f, bx, by, bw, 23)
    txt(f, bx, by + 3, "OK", TEXT, bw, CENTER)
    local ok = new("TextButton", f, {
        Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(bw, 23),
        BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
    })
    ok.MouseButton1Click:Connect(closePopup)
    popup = { frame = f }
end

local KIND_NAMES = {
    cb = "checkbox", ck = "checkbox + keybind", cc = "checkbox + colour", cc2 = "checkbox + colours",
    sl = "slider", sp = "spin", co = "dropdown", mc = "multi dropdown", lb = "listbox", rb = "radio",
    ["in"] = "input", kbl = "keybind",
}

local function openContext(it, m)
    local items = {
        { "Cut", 3, "Ctrl+X", disabled = it == nil, fn = function() doCut(it) end },
        { "Copy", 1, "Ctrl+C", disabled = it == nil, fn = function() doCopy(it) end },
        { "Paste", 1, "Ctrl+V", disabled = it == nil or not canPaste(it), fn = function() doPaste(it) end },
        "-",
        { "Properties", 2, nil, disabled = it == nil, fn = function()
            local key = valueKey(it)
            local lines = {
                "Name:  " .. (it.label ~= nil and it.label ~= "" and it.label or "(no label)"),
                "Type:  " .. (KIND_NAMES[it.k] or it.k),
                "Value:  " .. valueText(it, S[key]),
                "Default:  " .. valueText(it, it.def),
            }
            if it.kb then
                table.insert(lines, "Bind:  " .. S[it.kb] .. "  (" .. (MODE[it.kb] or "Toggle") .. ")")
            end
            msgBox("Properties", lines)
        end },
    }
    openMenu(items, m.X, m.Y, nil)
end

local function openModeMenu(kb, m)
    local cur = MODE[kb] or "Toggle"
    local b
    for _, x in ipairs(BINDS) do if x.kb == kb then b = x end end
    local function set(mode)
        return function()
            local was = MODE[kb]
            MODE[kb] = mode
            if was == "Always" and mode ~= "Always" and b then setActive(b, false) end
            if b then applyMode(b) end
            fire(kb)
            refreshBindList()
            renderPage()
        end
    end
    local items = {
        { "Toggle", 1, nil, checked = cur == "Toggle", fn = set("Toggle") },
        { "Hold", 1, nil, checked = cur == "Hold", fn = set("Hold") },
        { "Always", 1, nil, checked = cur == "Always", fn = set("Always") },
    }
    if b and not b.boolKey then
        table.insert(items, { "Press", 1, nil, checked = cur == "Press", fn = set("Press") })
    end
    table.insert(items, "-")
    table.insert(items, { "Clear", 2, nil, fn = function()
        S[kb] = "-"
        fire(kb)
        refreshBindList()
        renderPage()
    end })
    openMenu(items, m.X, m.Y, nil)
end

local function finishCapture(name)
    if name then
        S[capture.key] = name
        fire(capture.key)
    end
    capture.label.Text = S[capture.key]
    capture = nil
    refreshBindList()
end

CONNS[#CONNS + 1] = UIS.InputChanged:Connect(function(input)
    if not gui.Parent then return end
    if input.UserInputType == Enum.UserInputType.MouseWheel and root and root.Visible
        and maxScroll > 0 and not popup and overBody(mouse()) then
        setScroll(scrollY - input.Position.Z * 40)
    end
end)

CONNS[#CONNS + 1] = UIS.InputBegan:Connect(function(input, processed)
    if not gui.Parent then return end
    local t = input.UserInputType
    if t == MB1 then
        pressId += 1
        if popup then
            local m = mouse()
            if not inside(popup.frame, m) and not (popup.opener and inside(popup.opener, m)) then
                closePopup()
                blockedPress = pressId
            end
        end
        if capture then
            local m = mouse()
            if not inside(capture.label, m) then
                finishCapture(nil)
                blockedPress = pressId
            end
        end
    elseif t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
        if capture then
            finishCapture(inputName(input))
            return
        end
        local m = mouse()
        local overMenu = root and root.Visible and inside(root, m)
        if t == Enum.UserInputType.MouseButton2 and overMenu then
            if popup then closePopup() end
            if overBody(m) then
                local kt = findTarget(kbTargets, m)
                if kt then openModeMenu(kt.kb, m) else openContext(hoveredItem(), m) end
            end
            return
        end
        if not overMenu and not processed then handleBind(inputName(input), true) end
    elseif t == Enum.UserInputType.Keyboard then
        local kc = input.KeyCode
        if capture then
            finishCapture(kc ~= Enum.KeyCode.Escape and inputName(input) or nil)
            return
        end
        if kc == toggleKey and root then
            closePopup()
            hideTip()
            root.Visible = not root.Visible
            return
        end
        if kc == Enum.KeyCode.Escape and popup then closePopup() return end
        if processed then return end
        local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
        if ctrl and (kc == Enum.KeyCode.C or kc == Enum.KeyCode.V or kc == Enum.KeyCode.X) then
            local it = hoveredItem()
            if it then
                if kc == Enum.KeyCode.C then doCopy(it)
                elseif kc == Enum.KeyCode.V then doPaste(it)
                else doCut(it) end
                return
            end
        end
        handleBind(inputName(input), true)
    end
end)

CONNS[#CONNS + 1] = UIS.InputEnded:Connect(function(input)
    if not gui.Parent then return end
    local t = input.UserInputType
    if t == MB1 then
        dragFn = nil
        holdFn = nil
        if releaseFn then
            local f = releaseFn
            releaseFn = nil
            f()
        end
    elseif t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton2
        or t == Enum.UserInputType.MouseButton3 then
        handleBind(inputName(input), false)
    end
end)

CONNS[#CONNS + 1] = RunService.RenderStepped:Connect(function()
    if not gui.Parent then return end
    if dragFn then dragFn(mouse()) end
    if holdFn then holdFn() end
end)

---------------------------------------------------------------------------
-- public API
---------------------------------------------------------------------------
local UNLOAD_CBS = {}

-- full unload: user callbacks -> binds off -> disconnect everything -> destroy UI
function unloadAll()
    if not gui.Parent and not ov.Parent then return end
    closePopup()
    hideTip()
    capture = nil
    dragFn, holdFn, releaseFn = nil, nil, nil
    for _, f in ipairs(UNLOAD_CBS) do pcall(f) end
    for _, b in ipairs(BINDS) do
        if not b.boolKey and b.active then
            b.active = false
            if b.cb then pcall(b.cb, false) end
        end
    end
    for _, c in ipairs(CONNS) do pcall(function() c:Disconnect() end) end
    table.clear(CONNS)
    bindListOn = false
    if bindListFrame then bindListFrame:Destroy() bindListFrame = nil end
    gui:Destroy()
    ov:Destroy()
    root = nil
    local env = getfenv()
    local genv = type(env.getgenv) == "function" and env.getgenv() or nil
    if genv then genv.__Win95Cleanup = nil end
end

local Library = {}
local FLAGS = {}        -- FLAGS[flag] = control object (Get/Set)
Library.Flags = FLAGS

---------------------------------------------------------------------------
-- config system (writefile / readfile in the executor workspace)
---------------------------------------------------------------------------
local HttpService = game:GetService("HttpService")
local FS = getfenv()

local function fsOk()
    return type(FS.writefile) == "function" and type(FS.readfile) == "function"
        and type(FS.isfile) == "function" and type(FS.makefolder) == "function"
        and type(FS.isfolder) == "function"
end

local function cleanName(name)
    name = tostring(name or ""):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return name
end

local function installConfig(Window, folder)
    local function ensure()
        if not fsOk() then error("config: writefile/readfile are not available in this executor", 3) end
        if not FS.isfolder(folder) then FS.makefolder(folder) end
    end
    local function path(name) return folder .. "/" .. name .. ".json" end

    -- table with every flagged value (checkbox binds also store key + mode)
    function Window:GetConfig()
        local data = {}
        for flag, ctl in pairs(FLAGS) do
            local entry = { value = ctl.Get() }
            local bind = ctl.Bind or (ctl.GetMode and ctl)
            if bind then
                entry.key = bind.GetKey()
                entry.mode = bind.GetMode()
            end
            data[flag] = entry
        end
        return data
    end

    function Window:ApplyConfig(data)
        for flag, entry in pairs(data or {}) do
            local ctl = FLAGS[flag]
            if ctl and type(entry) == "table" then
                local bind = ctl.Bind or (ctl.GetMode and ctl)
                if bind then
                    if entry.key then bind:SetKey(entry.key) end
                    if entry.mode then bind:SetMode(entry.mode) end
                end
                if entry.value ~= nil and not (ctl.GetMode and not ctl.Bind) then
                    pcall(ctl.Set, ctl, entry.value)
                end
            end
        end
    end

    function Window:SaveConfig(name)
        name = cleanName(name)
        if name == "" then return false, "empty name" end
        ensure()
        FS.writefile(path(name), HttpService:JSONEncode(Window:GetConfig()))
        return true
    end

    function Window:LoadConfig(name)
        name = cleanName(name)
        ensure()
        if not FS.isfile(path(name)) then return false, "not found" end
        local ok, data = pcall(HttpService.JSONDecode, HttpService, FS.readfile(path(name)))
        if not ok then return false, "bad json" end
        Window:ApplyConfig(data)
        return true
    end

    function Window:DeleteConfig(name)
        name = cleanName(name)
        ensure()
        if FS.isfile(path(name)) and type(FS.delfile) == "function" then
            FS.delfile(path(name))
            return true
        end
        return false
    end

    function Window:ListConfigs()
        ensure()
        local out = {}
        if type(FS.listfiles) ~= "function" then return out end
        for _, p in ipairs(FS.listfiles(folder)) do
            local n = string.match(p, "([^/\\]+)%.json$")
            if n then table.insert(out, n) end
        end
        table.sort(out)
        return out
    end

    function Window:SetAutoLoad(name)
        ensure()
        FS.writefile(folder .. "/autoload.txt", cleanName(name))
    end

    function Window:LoadAutoLoad()
        if not fsOk() then return false end
        ensure()
        local p = folder .. "/autoload.txt"
        if not FS.isfile(p) then return false end
        return Window:LoadConfig(FS.readfile(p))
    end

    -- ready-made "config" tab: name box, list of saved configs, save / load / delete / autoload
    function Window:AddConfigTab(tabName)
        local tab = Window:AddTab(tabName or "config")
        local g = tab:AddGroup("configs", 1)
        local status = g:AddLabel("")
        local nameBox = g:AddInput({ Default = "default" })
        local list = g:AddListBox({ Options = {}, Rows = 6, Callback = function(n)
            if n then nameBox:Set(n) end
        end })
        local function refresh()
            local ok, names = pcall(Window.ListConfigs, Window)
            list:SetOptions(ok and names or {})
        end
        local function say(t) status:Set(t) end
        local a = tab:AddGroup("actions", 2)
        a:AddButton({ Text = "save", FullWidth = true, Callback = function()
            local ok, err = pcall(Window.SaveConfig, Window, nameBox:Get())
            say(ok and "saved: " .. nameBox:Get() or "error: " .. tostring(err))
            refresh()
        end })
        a:AddButton({ Text = "load", FullWidth = true, Callback = function()
            local ok, res = pcall(Window.LoadConfig, Window, nameBox:Get())
            say((ok and res) and "loaded: " .. nameBox:Get() or "load failed")
        end })
        a:AddButton({ Text = "delete", FullWidth = true, Callback = function()
            pcall(Window.DeleteConfig, Window, nameBox:Get())
            say("deleted: " .. nameBox:Get())
            refresh()
        end })
        a:AddButton({ Text = "set autoload", FullWidth = true, Callback = function()
            local ok = pcall(Window.SetAutoLoad, Window, nameBox:Get())
            say(ok and "autoload: " .. nameBox:Get() or "autoload failed")
        end })
        a:AddButton({ Text = "refresh list", FullWidth = true, Callback = refresh })
        a:AddSeparator()
        a:AddButton({ Text = "unload menu", FullWidth = true, Callback = unloadAll })
        refresh()
        return tab
    end
end

local dirty = false
local function invalidate()
    if not root or dirty then return end
    dirty = true
    task.defer(function()
        dirty = false
        if root then buildAll() end
    end)
end

local function keyName(k)
    if k == nil then return "-" end
    local s = typeof(k) == "EnumItem" and k.Name or tostring(k)
    s = string.lower(s)
    local n = string.match(s, "^mousebutton(%d)$")
    if n then return "mb" .. n end
    return s
end

local MODES = { Toggle = true, Hold = true, Always = true, Press = true }

-- register a bind and return its control object
local function newBind(kb, label, mode, boolKey, cb, changed)
    MODE[kb] = MODES[mode] and mode or (boolKey and "Toggle" or "Press")
    local b = { kb = kb, label = label or "", boolKey = boolKey, cb = cb, active = false }
    table.insert(BINDS, b)
    if changed then FIRE[kb] = function(v) changed(v, MODE[kb]) end end
    applyMode(b)
    refreshBindList()
    return {
        GetKey = function() return S[kb] end,
        SetKey = function(_, k) S[kb] = keyName(k) refreshBindList() invalidate() end,
        GetMode = function() return MODE[kb] end,
        SetMode = function(_, m)
            if not MODES[m] then return end
            local was = MODE[kb]
            MODE[kb] = m
            if was == "Always" and m ~= "Always" then setActive(b, false) end
            applyMode(b)
            refreshBindList()
            invalidate()
        end,
        IsActive = function() return bindActive(b) end,
        Get = function() return S[kb] end,
        Set = function(_, k) S[kb] = keyName(k) refreshBindList() invalidate() end,
    }
end

local function indexOf(list, v)
    for i, x in ipairs(list) do if x == v then return i end end
    return nil
end

local function makeContainer(items)
    local C = {}

    local function push(it, tooltip)
        local vk = valueKey(it)
        if vk ~= nil and it.def == nil then it.def = copyVal(S[vk]) end
        table.insert(items, it)
        if tooltip then table.insert(items, { k = "tip", text = tooltip }) end
        invalidate()
    end

    local function control(key, setter)
        return {
            Get = function() return S[key] end,
            Set = function(_, v) setter(v) fire(key) invalidate() end,
        }
    end

    -- Checkbox. Optional: Keybind = Enum.KeyCode.X / "x" (box on the right, key toggles it),
    -- Color = Color3 (swatch on the right).
    function C:AddCheckbox(o)
        local key = uid("cb")
        S[key] = o.Default == true
        if o.Callback then FIRE[key] = o.Callback end
        local it
        if o.Keybind ~= nil then
            local kb = uid("kb")
            S[kb] = keyName(o.Keybind)
            it = { k = "ck", label = o.Text or "", key = key, kb = kb }
            local bind = newBind(kb, o.Text, o.Mode or "Toggle", key, nil, o.BindChanged)
            push(it, o.Tooltip)
            local ctl = control(key, function(v) S[key] = v == true end)
            ctl.Bind = bind
            return ctl
        elseif o.Color then
            local ck = uid("col")
            S[ck] = o.Color
            it = { k = "cc", label = o.Text or "", key = key, col = ck }
        else
            it = { k = "cb", label = o.Text or "", key = key }
        end
        push(it, o.Tooltip)
        return control(key, function(v) S[key] = v == true end)
    end

    -- Slider. Decimals = 0 -> integer slider.
    function C:AddSlider(o)
        local key = uid("sl")
        local dec = o.Decimals or 0
        S[key] = o.Default or o.Min or 0
        if o.Callback then FIRE[key] = o.Callback end
        push({
            k = "sl", label = o.Text or "", key = key, min = o.Min or 0, max = o.Max or 100,
            int = dec == 0, fmt = "%." .. dec .. "f" .. (o.Suffix or ""),
        }, o.Tooltip)
        return control(key, function(v) S[key] = math.clamp(v, o.Min or 0, o.Max or 100) end)
    end

    -- Dropdown. Multi = true -> multi-select, Default = { "a", "b" }, callback gets a list.
    function C:AddDropdown(o)
        local key = uid("dd")
        local opts = table.clone(o.Options or {})
        if o.Multi then
            local sel = {}
            for _, name in ipairs(o.Default or {}) do
                local i = indexOf(opts, name)
                if i then sel[i] = true end
            end
            S[key] = sel
            if o.Callback then
                FIRE[key] = function(v)
                    local out = {}
                    for i, name in ipairs(opts) do if v[i] then table.insert(out, name) end end
                    o.Callback(out)
                end
            end
            push({ k = "mc", label = o.Text or "", key = key, items = opts }, o.Tooltip)
            return {
                Get = function()
                    local out = {}
                    for i, name in ipairs(opts) do if S[key][i] then table.insert(out, name) end end
                    return out
                end,
                Set = function(_, list)
                    local s = {}
                    for _, name in ipairs(list) do local i = indexOf(opts, name) if i then s[i] = true end end
                    S[key] = s
                    fire(key)
                    invalidate()
                end,
            }
        end
        S[key] = (indexOf(opts, o.Default) or 1) - 1
        if o.Callback then FIRE[key] = function(v) o.Callback(opts[v + 1]) end end
        push({ k = "co", label = o.Text or "", key = key, items = opts }, o.Tooltip)
        return {
            SetOptions = function(_, list)
                table.clear(opts)
                for i, v in ipairs(list) do opts[i] = v end
                S[key] = 0
                invalidate()
            end,
            Get = function() return opts[S[key] + 1] end,
            Set = function(_, name) S[key] = (indexOf(opts, name) or 1) - 1 fire(key) invalidate() end,
        }
    end

    function C:AddListBox(o)
        local key = uid("lb")
        local opts = table.clone(o.Options or {})
        S[key] = (indexOf(opts, o.Default) or 1) - 1
        if o.Callback then FIRE[key] = function(v) o.Callback(opts[v + 1]) end end
        push({ k = "lb", id = uid("lbs"), key = key, items = opts, rows = o.Rows or 4 }, o.Tooltip)
        return {
            SetOptions = function(_, list)
                table.clear(opts)
                for i, v in ipairs(list) do opts[i] = v end
                S[key] = 0
                invalidate()
            end,
            Get = function() return opts[S[key] + 1] end,
            Set = function(_, name) S[key] = (indexOf(opts, name) or 1) - 1 fire(key) invalidate() end,
        }
    end

    -- Radio group: one button per option, callback gets the chosen string.
    function C:AddRadio(o)
        local key = uid("rb")
        local opts = table.clone(o.Options or {})
        S[key] = (indexOf(opts, o.Default) or 1) - 1
        if o.Callback then FIRE[key] = function(v) o.Callback(opts[v + 1]) end end
        for i, name in ipairs(opts) do
            table.insert(items, { k = "rb", label = name, key = key, idx = i - 1, opts = opts, count = #opts, def = S[key] })
        end
        invalidate()
        return {
            Get = function() return opts[S[key] + 1] end,
            Set = function(_, name) S[key] = (indexOf(opts, name) or 1) - 1 fire(key) invalidate() end,
        }
    end

    function C:AddSpin(o)
        local key = uid("sp")
        S[key] = o.Default or o.Min or 0
        if o.Callback then FIRE[key] = o.Callback end
        push({ k = "sp", label = o.Text or "", key = key, min = o.Min or 0, max = o.Max or 100, step = o.Step or 1 }, o.Tooltip)
        return control(key, function(v) S[key] = math.clamp(v, o.Min or 0, o.Max or 100) end)
    end

    function C:AddInput(o)
        local key = uid("in")
        S[key] = o.Default or ""
        if o.Callback then FIRE[key] = o.Callback end
        push({ k = "in", key = key }, o.Tooltip)
        return control(key, function(v) S[key] = tostring(v) end)
    end

    -- Keybind row (label + key box). Callback fires when the key is pressed.
    function C:AddKeybind(o)
        local kb = uid("kb")
        S[kb] = keyName(o.Default)
        local bind = newBind(kb, o.Text, o.Mode or "Press", nil, o.Callback, o.Changed)
        push({ k = "kbl", label = o.Text or "", kb = kb }, o.Tooltip)
        return bind
    end

    function C:AddButton(o)
        push({ k = "btn", label = o.Text or "", full = o.FullWidth == true, cb = o.Callback }, o.Tooltip)
    end

    function C:AddLabel(text)
        local it = { k = "lbl", label = text }
        push(it)
        return { Set = function(_, t) it.label = t invalidate() end }
    end

    function C:AddLink(o)
        push({ k = "link", label = o.Text or "", cb = o.Callback }, o.Tooltip)
    end

    -- AddSeparator() -> line; AddSeparator("text") -> "text ------"
    function C:AddSeparator(text)
        push(text and { k = "st", label = text } or { k = "sep" })
    end

    function C:AddProgress(o)
        local it = { k = "pb", value = (o and o.Value) or 0 }
        push(it)
        return {
            Get = function() return it.value end,
            Set = function(_, v) it.value = math.clamp(v, 0, 1) invalidate() end,
        }
    end

    -- Collapsible tree node; returns a container with the same methods.
    function C:AddTree(text)
        local it = { k = "tree", label = text or "", id = uid("tree"), children = {} }
        push(it)
        return makeContainer(it.children)
    end

    -- Flag = "name" registers the element for the config system
    for _, name in ipairs({ "AddCheckbox", "AddSlider", "AddDropdown", "AddListBox", "AddRadio", "AddSpin", "AddInput", "AddKeybind" }) do
        local orig = C[name]
        C[name] = function(self, o)
            local ctl = orig(self, o)
            if type(o) == "table" and o.Flag and ctl then FLAGS[o.Flag] = ctl end
            return ctl
        end
    end

    return C
end

function Library:CreateWindow(o)
    o = o or {}
    TITLE = o.Title or TITLE
    STATUS_RIGHT = o.Build or STATUS_RIGHT
    if o.ToggleKey then toggleKey = o.ToggleKey end
    if o.Size then W, H = math.max(MIN_W, o.Size.X), math.max(MIN_H, o.Size.Y) end

    local screen = gui.AbsoluteSize
    for _ = 1, 30 do
        if screen.X >= 10 then break end
        task.wait()
        screen = gui.AbsoluteSize
    end
    if screen.X < 10 then
        local cam = workspace.CurrentCamera
        screen = cam and cam.ViewportSize or Vector2.new(1280, 720)
    end
    winX = math.floor((screen.X - W) / 2)
    winY = math.floor((screen.Y - H) / 2)
    buildAll()

    local Window = {}

    function Window:AddTab(name)
        table.insert(TABS, name)
        local groups = {}
        table.insert(PAGES, groups)
        invalidate()
        local Tab = {}
        -- Column = 1 (left) or 2 (right)
        function Tab:AddGroup(title, column)
            local g = { title = title or "", col = column == 2 and 2 or 1, items = {} }
            table.insert(groups, g)
            invalidate()
            return makeContainer(g.items)
        end
        return Tab
    end

    -- bind without any element in the menu (shown in the keybind list)
    function Window:AddBind(b)
        b = b or {}
        local kb = uid("kb")
        S[kb] = keyName(b.Key)
        local ctl = newBind(kb, b.Name or b.Text or "bind", b.Mode or "Toggle", nil, b.Callback, b.Changed)
        if b.Flag then FLAGS[b.Flag] = ctl end
        return ctl
    end

    -- floating Win95 "keybinds" window with all bound keys (active = black, inactive = gray)
    function Window:SetKeybindList(v)
        bindListOn = v == true
        refreshBindList()
    end

    function Window:SetVisible(v)
        if root then
            closePopup()
            hideTip()
            root.Visible = v
        end
    end

    function Window:Toggle()
        if root then Window:SetVisible(not root.Visible) end
    end

    function Window:Destroy()
        unloadAll()
    end

    -- runs when the menu is unloaded (X button, Window:Destroy, re-execute)
    function Window:OnUnload(fn)
        table.insert(UNLOAD_CBS, fn)
    end

    installConfig(Window, o.ConfigFolder or "Win95Menu")

    return Window
end

return Library
