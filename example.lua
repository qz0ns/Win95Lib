-- Example script. Replace USER / REPO with your GitHub name and repository.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/Library.lua"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local Window = Library:CreateWindow({
    Title = "My Menu",
    Build = "Build:Dev",
    ToggleKey = Enum.KeyCode.Insert,
    ConfigFolder = "MyMenu",
})

local function humanoid()
    local char = player.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

---------------------------------------------------------------- main
local Main = Window:AddTab("main")
local Move = Main:AddGroup("movement", 1)
local Other = Main:AddGroup("other", 2)

local speedOn = false
local speed = 16

Move:AddCheckbox({ Text = "walk speed", Flag = "speedOn", Keybind = Enum.KeyCode.V,
    Callback = function(v) speedOn = v end })
Move:AddSlider({ Text = "speed", Flag = "speed", Min = 16, Max = 100, Default = 32, Decimals = 0,
    Callback = function(v) speed = v end })
Move:AddSpin({ Text = "jump power", Flag = "jump", Min = 0, Max = 200, Step = 10, Default = 50,
    Callback = function(v)
        local h = humanoid()
        if h then h.UseJumpPower = true h.JumpPower = v end
    end })

local loop = RunService.Heartbeat:Connect(function()
    local h = humanoid()
    if h then h.WalkSpeed = speedOn and speed or 16 end
end)

local players = Other:AddListBox({ Flag = "target", Options = {}, Rows = 5,
    Callback = function(name) print("selected", name) end })
local function refreshPlayers()
    local names = {}
    for _, p in ipairs(Players:GetPlayers()) do table.insert(names, p.Name) end
    players:SetOptions(names)
end
refreshPlayers()
Other:AddButton({ Text = "refresh players", FullWidth = true, Callback = refreshPlayers })
Other:AddDropdown({ Text = "mode", Flag = "mode", Options = { "legit", "rage" }, Default = "legit" })
Other:AddKeybind({ Text = "print key", Flag = "printKey", Default = Enum.KeyCode.P,
    Callback = function() print("pressed!") end })

---------------------------------------------------------------- binds / config
Window:AddBind({ Name = "sprint", Flag = "sprint", Key = Enum.KeyCode.LeftShift, Mode = "Hold",
    Callback = function(active)
        local h = humanoid()
        if h then h.WalkSpeed = active and 40 or 16 end
    end })
Window:SetKeybindList(true)
Window:AddConfigTab("config")

---------------------------------------------------------------- unload
Window:OnUnload(function()
    loop:Disconnect()
    local h = humanoid()
    if h then h.WalkSpeed = 16 h.JumpPower = 50 end
end)

Window:LoadAutoLoad() -- last: loads the config chosen with "set autoload"
