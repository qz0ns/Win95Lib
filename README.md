# Win95 UI Library (Luau)

A Windows 95 style UI library for Roblox, made for the [Lynx](https://getlynx.gg/docs) executor. It has no tabs or features of its own: you build everything from your script.

## Files

| File | What it is |
|---|---|
| `Library.lua` | the library itself (returns `Library`) |
| `example.lua` | a full example script, loads the library from GitHub |
| `README.md` | this guide |

## Loading from GitHub

1. Create a **public** GitHub repository and upload `Library.lua`, `example.lua` and `README.md`.
2. Open `Library.lua` on GitHub → **Raw**. The link looks like:
   `https://raw.githubusercontent.com/USER/REPO/main/Library.lua`
3. In your script:

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/USER/REPO/main/Library.lua"))()
local Window = Library:CreateWindow({ Title = "My Menu" })
```

Replace `USER` / `REPO` with your GitHub name and repository name. GitHub caches raw files for a few minutes, so after a push the new version may take a little time to load.

Loading from the Lynx workspace instead (put `Library.lua` in Settings → Client → Open Workspace):
```lua
local Library = loadfile("Library.lua")()
```

Notes:
- The library file by itself only returns a table: **the window appears only after `Library:CreateWindow(...)`**.
- The UI is placed in `gethui()`, so game scripts can't see it.
- Running the script again unloads the previous menu first.
- Works from **AutoExec** too: the library waits for `game.Loaded` by itself.

## Window, tabs, groups

```lua
local Window = Library:CreateWindow({
    Title = "My Menu",                -- window title
    Build = "Build:Dev",              -- right side of the status bar (the player name is on the left)
    ToggleKey = Enum.KeyCode.Insert,  -- show/hide key
    Size = Vector2.new(457, 423),     -- optional, minimum 390x292
})

local Main  = Window:AddTab("main")
local Left  = Main:AddGroup("aimbot", 1)   -- 1 = left column
local Right = Main:AddGroup("esp", 2)      -- 2 = right column
```

## Elements

```lua
-- Checkbox
local cb = Left:AddCheckbox({ Text = "enable", Default = false, Tooltip = "hint",
    Callback = function(v) print("enable", v) end })
-- Checkbox with a colour swatch on the right
Left:AddCheckbox({ Text = "boxes", Color = Color3.fromRGB(220, 50, 50) })

-- Slider (Decimals = 0 means whole numbers; to show "%", use Suffix = "%%")
Left:AddSlider({ Text = "fov", Min = 0, Max = 180, Default = 90, Decimals = 0, Callback = function(v) end })

-- Dropdown: single choice / multiple choice
Left:AddDropdown({ Text = "bone", Options = { "head", "chest" }, Default = "head", Callback = function(name) end })
Left:AddDropdown({ Text = "hitboxes", Multi = true, Options = { "head", "chest", "legs" },
    Default = { "head" }, Callback = function(list) end })

Left:AddListBox({ Options = { "a", "b", "c", "d", "e" }, Rows = 4, Callback = function(name) end })
Left:AddRadio({ Options = { "low", "medium", "high" }, Default = "medium", Callback = function(name) end })
Left:AddSpin({ Text = "gravity", Min = 0, Max = 2000, Step = 10, Default = 196, Callback = function(v) end })
Left:AddInput({ Default = "text", Callback = function(text) end })

Right:AddButton({ Text = "apply", FullWidth = true, Callback = function() end })
Right:AddLabel("some text")
Right:AddLink({ Text = "Website", Callback = function() end })
Right:AddSeparator()            -- plain line
Right:AddSeparator("section")   -- "section ----------"
local bar = Right:AddProgress({ Value = 0.4 })

local adv = Right:AddTree("advanced")   -- collapsible node, same methods as a group
adv:AddCheckbox({ Text = "jitter" })
```

Most elements return an object with `:Get()` and `:Set(value)`:
```lua
cb:Set(true)
print(cb:Get())
bar:Set(0.8)
```

## Binds

### Key names
- Keyboard: `Enum.KeyCode.F` or a string such as `"f"`, `"leftshift"`, `"delete"`.
- Mouse: `"mb2"` (right button), `"mb3"` (wheel button). The left button cannot be bound.
- `"-"` means unbound.

### Modes (`Mode`)
| Mode | Behaviour |
|---|---|
| `"Toggle"` | each press switches on / off |
| `"Hold"` | on while the key is held |
| `"Always"` | always on, no key needed |
| `"Press"` | fires on every press (`AddKeybind` and `AddBind` only) |

### 1. Checkbox with a bind
A key box appears to the right of the checkbox, and the key controls the checkbox.
```lua
local fly = Left:AddCheckbox({
    Text = "fly",
    Keybind = Enum.KeyCode.F,
    Mode = "Toggle",                                   -- default "Toggle"
    Callback = function(on) print("fly", on) end,     -- turned on / off
    BindChanged = function(key, mode) end,            -- key or mode changed
})
fly.Bind:SetMode("Hold")
print(fly.Bind:GetKey(), fly.Bind:IsActive())
```

### 2. Keybind row
```lua
local panic = Right:AddKeybind({
    Text = "panic key",
    Default = Enum.KeyCode.Delete,
    Mode = "Press",                                    -- default "Press"
    Callback = function(active) print("panic", active) end,
    Changed = function(key, mode) end,
})
```
In `Press` mode, `Callback(true)` runs on every press. In `Toggle`, `Hold` and `Always` modes, `Callback` receives the new state: `true` or `false`.

### 3. Code-only bind (no element in the menu)
```lua
local sprint = Window:AddBind({
    Name = "sprint",
    Key = Enum.KeyCode.LeftShift,
    Mode = "Hold",
    Callback = function(active)
        game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = active and 32 or 16
    end,
})
sprint:SetKey("mb3")
```

### Bind object methods
`:GetKey()`, `:SetKey(key)`, `:GetMode()`, `:SetMode(mode)`, `:IsActive()`.

### Managing binds inside the menu
- **Left-click** a key box, then press a key or mouse button (right button / wheel). `Esc` cancels.
- **Right-click** a key box to open a menu: `Toggle` / `Hold` / `Always` / `Press` (the current mode is checked) and `Clear` to unbind.
- Binds do not fire while you are typing in chat or in a text box.

### Keybind list
```lua
Window:SetKeybindList(true)
```
Opens a small separate Win95 "keybinds" window with every bound key: active binds are black, inactive ones gray. Drag it by the title bar.

## Cut / Copy / Paste / Properties

Right-click any element that has a value (checkbox, slider, list, text box, keyвЂ¦) to open the context menu:
- **Copy** (`Ctrl+C`) copies the value. If the executor supports `setclipboard`, it also goes to the system clipboard.
- **Cut** (`Ctrl+X`) copies the value and resets the element to its default (a text box is cleared).
- **Paste** (`Ctrl+V`) pastes into an element of the same type: a number into a slider or spin box, on/off into a checkbox, an option into a list with the same number of options. A text box accepts anything. If the type does not match, the item is disabled.
- **Properties** shows a window with the name, type, current value, default value, key and mode.

Shortcuts apply to the element under the mouse cursor.

## Config system

Configs are JSON files in the executor workspace: `<ConfigFolder>/<name>.json`.

### 1. Give elements a `Flag`
Only elements with a `Flag` are saved. Flags must be unique.
```lua
local Window = Library:CreateWindow({ Title = "My Menu", ConfigFolder = "MyMenu" })

Left:AddCheckbox({ Text = "fly", Flag = "fly", Keybind = Enum.KeyCode.F })   -- value + key + mode
Left:AddSlider({ Text = "speed", Flag = "speed", Min = 16, Max = 100, Default = 16 })
Left:AddDropdown({ Text = "mode", Flag = "mode", Options = { "a", "b" } })
Right:AddKeybind({ Text = "panic", Flag = "panic", Default = "delete" })    -- key + mode
Window:AddBind({ Name = "sprint", Flag = "sprint", Key = "leftshift", Mode = "Hold" })
```
Saved element types: checkbox, slider, dropdown (single and multi), listbox, radio, spin, input, keybind, `AddBind`.

### 2. Ready-made config tab
```lua
Window:AddConfigTab("config")
```
This adds a tab with:
- a name field;
- a list of saved configs (click one to put its name in the field);
- **save**, **load**, **delete**, **set autoload**, **refresh list** and **unload menu** buttons;
- a status line at the top.

### 3. From code
```lua
Window:SaveConfig("legit")          -- true / false, error
Window:LoadConfig("legit")          -- true / false, error ("not found", "bad json")
Window:DeleteConfig("legit")
print(Window:ListConfigs())         -- { "legit", "rage" }
Window:SetAutoLoad("legit")         -- remember a config to load on start
Window:LoadAutoLoad()               -- call after building all elements

local data = Window:GetConfig()     -- table of every flag
Window:ApplyConfig(data)            -- apply such a table
print(Library.Flags.speed:Get())    -- read any flagged element
Library.Flags.speed:Set(50)
```
Loading a config calls every element's `Callback`, so your features update right away.

**Important:** call `Window:LoadAutoLoad()` at the **end** of your script, after all elements with flags have been created.

Config names may only contain letters, digits, spaces, `-` and `_`.

## Updating lists

`AddDropdown` (single choice) and `AddListBox` return `:SetOptions(list)`:
```lua
local players = Left:AddListBox({ Options = {}, Rows = 6 })
local function refresh()
    local names = {}
    for _, p in ipairs(game.Players:GetPlayers()) do table.insert(names, p.Name) end
    players:SetOptions(names)
end
refresh()
```

## Unloading

The **X** button in the title bar fully unloads the menu. Unloading:
1. runs your `OnUnload` functions;
2. turns off active `AddKeybind` / `AddBind` binds (their `Callback(false)` is called);
3. disconnects all input connections;
4. destroys all GUI objects (window, popups, keybind list).

The **_** button only hides the window. Insert shows it again.

```lua
Window:OnUnload(function()
    -- undo your changes here
    local hum = game.Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 16 end
    connection:Disconnect()
end)

Window:Destroy()   -- unload from code (same as the X button)
```

Running the script again also unloads the old menu first, so you don't get two windows.

## Window
`Window:Toggle()`, `Window:SetVisible(false)`, `Window:Destroy()`, `Window:OnUnload(fn)`.

## Limitations
- Colour swatches only show a colour; there is no colour picker.
- Only one window is supported.
