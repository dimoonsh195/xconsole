import re

lua_code = r'''local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LogService = game:GetService("LogService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Debris = game:GetService("Debris")
local LocalPlayer = Players.LocalPlayer

-- ============ WORKSHOP PLUGINS (ONLY Xcode & LegacyConsole) ============
local WORKSHOP_PLUGINS = {
	{
		name = "Xcode",
		author = "dimoonsh",
		isVerified = true,
		isSystem = false,
		desc = "Built-in Lua code editor window. Write, clear, and execute scripts directly.",
		imageId = "90599253456267",
		commandsList = { "xcode / code — open Xcode editor", "pl.xcode.load / pl.xcode.unload" },
	},
	{
		name = "LegacyConsole",
		author = "dimoonsh",
		isVerified = true,
		isSystem = false,
		desc = "Switches console into classic retro sharp-edge legacy terminal style.",
		imageId = "18794851856",
		commandsList = { "legacy — toggle legacy style", "pl.legacyconsole.load / pl.legacyconsole.unload" },
	},
}

-- Empty default workshop libraries (Adaptive & IconLoader work silently built-in; custom libs still supported)
local WORKSHOP_LIBS = {}

-- ============ FONTS ============
local FONT_OPTIONS = {
	{ name = "Code",       enum = Enum.Font.Code },
	{ name = "RobotoMono", enum = Enum.Font.RobotoMono },
	{ name = "Gotham",     enum = Enum.Font.Gotham },
	{ name = "SourceSans", enum = Enum.Font.SourceSans },
	{ name = "Ubuntu",     enum = Enum.Font.Ubuntu },
	{ name = "Nunito",     enum = Enum.Font.Nunito },
}

local function resolveFontEnum(fontName)
	for _, f in ipairs(FONT_OPTIONS) do
		if f.name:lower() == tostring(fontName or ""):lower() then
			return f.enum, f.name
		end
	end
	return Enum.Font.Code, "Code"
end

-- ============ FORWARD DECLS (Fixes nil errors on plugin load/unload & UI) ============
local SaveBtn, LoadBtn, eventsTitleLabel, eventBoxes, eventLabels
local SettingsFrame, SettingsScroll, SettingsTitle, BackBtn
local WorkshopFrame, WorkshopBackBtn
local themeButtons, themeLabel, secretBtn, win10Btn
local fontDropdownBtn, fontListFrame, fontSizeLabel, sliderTrack, sliderFill, sliderKnob
local bgRow, bgBox, bgApplyBtn, bgLabel
local HideBtn, CloseBtn, ExtraIcon, SettingsBtn, PhoneIconBtn, WorkshopBtn
local filterPrintBtn, filterWarnBtn, filterErrorBtn, filterSuccessBtn, filterEchoBtn

local applyThemeToSettings, saveConfig, refreshThemeButtons, setupBind
local applyFontSettings, openCustomEditor
local loadPlugin, unloadPlugin, listPlugins
local loadLibrary, unloadLibrary, listLibs
local refreshWorkshop, refreshPluginsTab, refreshLibsTab

local isLoading = true
local premiumEnabled = false
local customBgId = ""
local currentDevice = "PC"
local currentFontName = "Code"
local currentFontSize = 14
local useFallbackText = false -- Default: asset = image

local showPrint, showWarn, showError, showSuccess, showEcho = true, true, true, true, true
local commands = {}
local SECRET = "100110101011000101"
local WIN10_THEME_ID = "13932338252"
eventBoxes = {}
eventLabels = {}
themeButtons = {}

local pluginCommands = {}
local loadedPlugins = {}
local pluginEventHooks = {}
local backupPlugins = {}
local customCommands = {}
local PLUGIN_EXT = ".xconr"

local loadedLibs = {}
local backupLibs = {}
local pendingPluginSettings = {}
local pendingLibSettings = {}
local CUSTOM_PLUGINS_DIR = "workspace/xcon_custom/plugins"
local CUSTOM_LIBS_DIR    = "workspace/xcon_custom/libs"

local function normName(name)
	return tostring(name or ""):lower():gsub("%s+", "")
end
local function slugify(name)
	return tostring(name):lower():gsub("[^%w_]+", "_"):sub(1, 32)
end
local function ensureDir(path)
	if isfolder and not isfolder(path) then
		pcall(makefolder, path)
	end
end

-- ============ THEMES ============
local THEMES = {
	default   = { background=Color3.fromRGB(15,15,15), header=Color3.fromRGB(25,25,25), input=Color3.fromRGB(30,30,30), log=Color3.fromRGB(10,10,10), accent=Color3.fromRGB(255,255,255), text=Color3.fromRGB(255,255,255), stroke=Color3.fromRGB(255,255,255) },
	winter    = { background=Color3.fromRGB(80,140,200), header=Color3.fromRGB(60,120,180), input=Color3.fromRGB(100,160,215), log=Color3.fromRGB(50,110,170), accent=Color3.fromRGB(220,240,255), text=Color3.fromRGB(240,250,255), stroke=Color3.fromRGB(180,220,255) },
	halloween = { background=Color3.fromRGB(45,28,15), header=Color3.fromRGB(60,38,20), input=Color3.fromRGB(55,35,18), log=Color3.fromRGB(35,20,10), accent=Color3.fromRGB(255,140,0), text=Color3.fromRGB(255,160,40), stroke=Color3.fromRGB(255,140,0) },
	[SECRET]  = { background=Color3.fromRGB(60,60,60), header=Color3.fromRGB(40,40,40), input=Color3.fromRGB(50,50,50), log=Color3.fromRGB(30,30,30), accent=Color3.fromRGB(220,220,220), text=Color3.fromRGB(235,235,235), stroke=Color3.fromRGB(140,140,140) },
	win10     = { background=Color3.fromRGB(20,20,20), header=Color3.fromRGB(35,35,35), input=Color3.fromRGB(45,45,45), log=Color3.fromRGB(15,15,15), accent=Color3.fromRGB(0,120,215), text=Color3.fromRGB(240,240,240), stroke=Color3.fromRGB(0,120,215) },
	custom    = { background=Color3.fromRGB(20,20,20), header=Color3.fromRGB(35,35,35), input=Color3.fromRGB(45,45,45), log=Color3.fromRGB(15,15,15), accent=Color3.fromRGB(255,255,255), text=Color3.fromRGB(240,240,240), stroke=Color3.fromRGB(255,255,255) },
}
local currentTheme = "default"

local function getThumb(id)
	local num = tostring(id):match("%d+")
	if not num then return "" end
	return "rbxthumb://type=Asset&id=" .. num .. "&w=768&h=432"
end
local function getIcon(id)
	local num = tostring(id):match("%d+")
	if not num then return "" end
	return "rbxthumb://type=Asset&id=" .. num .. "&w=150&h=150"
end

local CONFIG = { Font = Enum.Font.Code, MaxHistory = 50 }
local COLORS = {
	Error   = Color3.fromRGB(255, 100, 100),
	Success = Color3.fromRGB(100, 255, 100),
	Info    = Color3.fromRGB(255, 200, 100),
	Echo    = Color3.fromRGB(160, 160, 160),
	Default = Color3.fromRGB(255, 255, 255),
	Output  = Color3.fromRGB(200, 200, 255),
}

local commandHistory, historyIndex = {}, 0
local logConnection = nil
local binds, bindConns = {}, {}
local STATES = {
	flying=false, flyConn=nil, noclip=false, noclipConn=nil, esp=false, espConn=nil,
	swim=false, swimConn=nil, fling=false, flingConn=nil, infjump=false, infjumpConn=nil,
	spasm=false, spasmConn=nil, fullbright=false, fbBackup=nil, nofog=false, fogBackup=nil,
	velocityActive=false, velocityConn=nil, velocityCollideBackup=nil, velocitySpeedBackup=nil,
	events = { onKilled="", onDied="", onSpawn="", onExecute="", onJoin="", onDamage="", onLeave="" },
}

local originalWalkSpeed = nil
local speedCaptured = false
local consoleHidden = false
local CONFIG_FILE = "xconsole_config.json"

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok and cg then return cg end
	local ok2, pg = pcall(function() return LocalPlayer:WaitForChild("PlayerGui", 5) end)
	if ok2 and pg then return pg end
end

local guiParent = getGuiParent()
if not guiParent then return end
for _, name in ipairs({"SimpleConsole", "XcodeGui", "MainMenu"}) do
	if guiParent:FindFirstChild(name) then
		guiParent[name]:Destroy()
	end
end

-- ============ MAIN GUI ============
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SimpleConsole"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 5000
ScreenGui.Parent = guiParent

local ConsoleFrame = Instance.new("Frame")
ConsoleFrame.Size = UDim2.new(0, 620, 0, 370)
ConsoleFrame.Position = UDim2.new(0, 20, 0, 20)
ConsoleFrame.BackgroundColor3 = THEMES.default.background
ConsoleFrame.BackgroundTransparency = 0
ConsoleFrame.BorderSizePixel = 0
ConsoleFrame.Active = true
ConsoleFrame.Draggable = true
ConsoleFrame.Visible = false -- Stays hidden until loading finishes!
ConsoleFrame.Parent = ScreenGui
local consoleCorner = Instance.new("UICorner", ConsoleFrame)
consoleCorner.CornerRadius = UDim.new(0, 6)

local bgImage = Instance.new("ImageLabel")
bgImage.Size = UDim2.new(1, 0, 1, 0)
bgImage.BackgroundTransparency = 1
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ZIndex = 1
bgImage.Visible = false
bgImage.Parent = ConsoleFrame
Instance.new("UICorner", bgImage).CornerRadius = UDim.new(0, 6)

local stroke = Instance.new("UIStroke")
stroke.Color = THEMES.default.stroke
stroke.Thickness = 1
stroke.Transparency = 0.5
stroke.Parent = ConsoleFrame

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 30)
Header.BackgroundColor3 = THEMES.default.header
Header.BorderSizePixel = 0
Header.ZIndex = 2
Header.Parent = ConsoleFrame
local headerCorner = Instance.new("UICorner", Header)
headerCorner.CornerRadius = UDim.new(0, 6)

local Title = Instance.new("ImageButton")
Title.Size = UDim2.new(0, 26, 0, 26)
Title.Position = UDim2.new(0, 4, 0, 2)
Title.BackgroundTransparency = 1
Title.Image = getIcon(54479712)
Title.ScaleType = Enum.ScaleType.Fit
Title.ZIndex = 3
Title.Parent = Header

ExtraIcon = Instance.new("ImageButton")
ExtraIcon.Size = UDim2.new(0, 24, 0, 24)
ExtraIcon.Position = UDim2.new(1, -136, 0, 3)
ExtraIcon.BackgroundTransparency = 1
ExtraIcon.Image = getIcon(2484276650)
ExtraIcon.ScaleType = Enum.ScaleType.Fit
ExtraIcon.ZIndex = 3
ExtraIcon.Parent = Header

WorkshopBtn = Instance.new("ImageButton")
WorkshopBtn.Size = UDim2.new(0, 24, 0, 24)
WorkshopBtn.Position = UDim2.new(1, -110, 0, 3)
WorkshopBtn.BackgroundTransparency = 1
WorkshopBtn.Image = getIcon(11395780614)
WorkshopBtn.ScaleType = Enum.ScaleType.Fit
WorkshopBtn.ZIndex = 3
WorkshopBtn.Parent = Header

SettingsBtn = Instance.new("ImageButton")
SettingsBtn.Size = UDim2.new(0, 24, 0, 24)
SettingsBtn.Position = UDim2.new(1, -84, 0, 3)
SettingsBtn.BackgroundTransparency = 1
SettingsBtn.Image = getIcon(9405931596)
SettingsBtn.ScaleType = Enum.ScaleType.Fit
SettingsBtn.ZIndex = 3
SettingsBtn.Parent = Header

HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.new(0, 28, 0, 28)
HideBtn.Position = UDim2.new(1, -58, 0, 1)
HideBtn.BackgroundTransparency = 1
HideBtn.Text = ""
HideBtn.BorderSizePixel = 0
HideBtn.ZIndex = 3
HideBtn.Parent = Header

local HideDash = Instance.new("Frame")
HideDash.Size = UDim2.new(0, 16, 0, 3)
HideDash.Position = UDim2.new(0.5, -8, 0.5, -1.5)
HideDash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
HideDash.BorderSizePixel = 0
HideDash.ZIndex = 4
HideDash.Parent = HideBtn
Instance.new("UICorner", HideDash).CornerRadius = UDim.new(1, 0)

CloseBtn = Instance.new("ImageButton")
CloseBtn.Size = UDim2.new(0, 24, 0, 24)
CloseBtn.Position = UDim2.new(1, -28, 0, 3)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Image = getIcon(111716979356360)
CloseBtn.ScaleType = Enum.ScaleType.Fit
CloseBtn.ZIndex = 3
CloseBtn.Parent = Header

PhoneIconBtn = Instance.new("ImageButton")
PhoneIconBtn.Size = UDim2.new(0, 40, 0, 40)
PhoneIconBtn.Position = UDim2.new(0, 20, 0, 20)
PhoneIconBtn.BackgroundTransparency = 1
PhoneIconBtn.Image = getIcon(54479712)
PhoneIconBtn.ScaleType = Enum.ScaleType.Fit
PhoneIconBtn.Visible = false
PhoneIconBtn.ZIndex = 10
PhoneIconBtn.Parent = ScreenGui

PhoneIconBtn.MouseButton1Click:Connect(function()
	if isLoading then return end
	consoleHidden = false
	ConsoleFrame.Visible = true
	PhoneIconBtn.Visible = false
end)

local LogBg = Instance.new("Frame")
LogBg.Size = UDim2.new(1, -10, 1, -75)
LogBg.Position = UDim2.new(0, 5, 0, 35)
LogBg.BackgroundColor3 = THEMES.default.log
LogBg.BorderSizePixel = 0
LogBg.ZIndex = 1
LogBg.Parent = ConsoleFrame
Instance.new("UICorner", LogBg).CornerRadius = UDim.new(0, 4)

local LogFrame = Instance.new("ScrollingFrame")
LogFrame.Size = UDim2.new(1, -10, 1, -75)
LogFrame.Position = UDim2.new(0, 5, 0, 35)
LogFrame.BackgroundTransparency = 1
LogFrame.BorderSizePixel = 0
LogFrame.ClipsDescendants = true
LogFrame.ScrollBarThickness = 5
LogFrame.ScrollBarImageColor3 = THEMES.default.accent
LogFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
LogFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
LogFrame.ZIndex = 5
LogFrame.Parent = ConsoleFrame

local logPadding = Instance.new("UIPadding")
logPadding.PaddingTop = UDim.new(0, 4)
logPadding.PaddingBottom = UDim.new(0, 6)
logPadding.PaddingLeft = UDim.new(0, 4)
logPadding.PaddingRight = UDim.new(0, 6)
logPadding.Parent = LogFrame

local logLayout = Instance.new("UIListLayout")
logLayout.SortOrder = Enum.SortOrder.LayoutOrder
logLayout.Padding = UDim.new(0, 3)
logLayout.Parent = LogFrame

local InputFrame = Instance.new("Frame")
InputFrame.Size = UDim2.new(1, -10, 0, 30)
InputFrame.Position = UDim2.new(0, 5, 1, -35)
InputFrame.BackgroundColor3 = THEMES.default.input
InputFrame.BorderSizePixel = 0
InputFrame.ZIndex = 2
InputFrame.Parent = ConsoleFrame
Instance.new("UICorner", InputFrame).CornerRadius = UDim.new(0, 4)

local CommandBox = Instance.new("TextBox")
CommandBox.Size = UDim2.new(1, -12, 1, -6)
CommandBox.Position = UDim2.new(0, 6, 0, 3)
CommandBox.BackgroundTransparency = 1
CommandBox.Text = ""
CommandBox.PlaceholderText = "Enter command or Lua code..."
CommandBox.PlaceholderColor3 = Color3.fromRGB(110, 110, 110)
CommandBox.TextColor3 = THEMES.default.accent
CommandBox.Font = CONFIG.Font
CommandBox.TextSize = currentFontSize + 1
CommandBox.TextXAlignment = Enum.TextXAlignment.Left
CommandBox.ClearTextOnFocus = false
CommandBox.ZIndex = 3
CommandBox.Parent = InputFrame

local ResizeHandle = Instance.new("TextButton")
ResizeHandle.Size = UDim2.new(0, 16, 0, 16)
ResizeHandle.Position = UDim2.new(1, -16, 1, -16)
ResizeHandle.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
ResizeHandle.Text = "◢"
ResizeHandle.TextColor3 = Color3.fromRGB(160, 160, 160)
ResizeHandle.Font = CONFIG.Font
ResizeHandle.TextSize = 12
ResizeHandle.BorderSizePixel = 0
ResizeHandle.ZIndex = 5
ResizeHandle.Parent = ConsoleFrame
Instance.new("UICorner", ResizeHandle).CornerRadius = UDim.new(0, 4)

-- ============ CLEAN MULTILINE LOGGER (NO OVERLAPPING ERRORS!) ============
local logOrder = 0
local MAX_LOG_LINES = 250

local function pushLogLine(text, color)
	if not LogFrame or not LogFrame.Parent then return end
	local raw = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
	local lines = string.split(raw, "\n")

	for _, line in ipairs(lines) do
		if line ~= "" or #lines == 1 then
			logOrder += 1
			local label = Instance.new("TextLabel")
			label.Name = "LogLine"
			label.LayoutOrder = logOrder
			label.Size = UDim2.new(1, -6, 0, 0)
			label.AutomaticSize = Enum.AutomaticSize.Y
			label.BackgroundTransparency = 1
			label.Text = line
			label.TextColor3 = color
			label.Font = CONFIG.Font
			label.TextSize = currentFontSize
			label.TextWrapped = true
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextYAlignment = Enum.TextYAlignment.Top
			label.ZIndex = 6
			label.Parent = LogFrame
		end
	end

	local count = 0
	for _, c in ipairs(LogFrame:GetChildren()) do
		if c:IsA("TextLabel") then count += 1 end
	end
	if count > MAX_LOG_LINES then
		local toRemove = count - MAX_LOG_LINES
		for _, c in ipairs(LogFrame:GetChildren()) do
			if c:IsA("TextLabel") and toRemove > 0 then
				c:Destroy()
				toRemove -= 1
			end
		end
	end

	task.defer(function()
		if not LogFrame or not LogFrame.Parent then return end
		local h = logLayout.AbsoluteContentSize.Y + 14
		LogFrame.CanvasPosition = Vector2.new(0, math.max(0, h - LogFrame.AbsoluteWindowSize.Y))
	end)
end

local function log(text, colorType, force)
	if not force then
		if colorType == "Error" and not showError then return end
		if colorType == "Info" and not showWarn then return end
		if colorType == "Success" and not showSuccess then return end
		if colorType == "Echo" and not showEcho then return end
		if (not colorType or colorType == "Default" or colorType == "Output") and not showPrint then return end
	end
	local color = COLORS[colorType] or COLORS.Default
	local raw = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
	local first = true
	for _, line in ipairs(string.split(raw, "\n")) do
		if first then
			pushLogLine("> " .. line, color)
			first = false
		else
			pushLogLine("  " .. line, color)
		end
	end
end

local function getSystemLogData(mt)
	if mt == Enum.MessageType.MessageError then return "[ERROR]", COLORS.Error, "Error"
	elseif mt == Enum.MessageType.MessageWarning then return "[WARN]", COLORS.Info, "Info"
	elseif mt == Enum.MessageType.MessageInfo then return "[INFO]", COLORS.Output, "Output"
	else return "[OUTPUT]", COLORS.Output, "Output" end
end

if logConnection then logConnection:Disconnect() end
logConnection = LogService.MessageOut:Connect(function(message, messageType)
	if not ConsoleFrame or not ConsoleFrame.Parent then
		if logConnection then logConnection:Disconnect() end
		return
	end
	local prefix, color, cType = getSystemLogData(messageType)
	if cType == "Error" and not showError then return end
	if cType == "Info" and not showWarn then return end
	if (cType == "Output" or cType == "Default") and not showPrint then return end

	local raw = tostring(message or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
	local first = true
	for _, line in ipairs(string.split(raw, "\n")) do
		if line:match("%S") then
			if first then
				pushLogLine(prefix .. " " .. line, color)
				first = false
			else
				pushLogLine("    " .. line, color)
			end
		end
	end
end)

local function executeLua(code)
	if type(code) ~= "string" or code:match("^%s*$") then return end
	local fn, err = loadstring(code)
	if not fn then
		log("Lua compile error: " .. tostring(err), "Error")
		return
	end
	local ok, e = pcall(fn)
	if not ok then
		log("Lua runtime error: " .. tostring(e), "Error")
	end
end

local function getChar()
	local char = LocalPlayer.Character
	if not char then return end
	return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end

-- ============ APPLY FONT & SIZE EVERYWHERE ============
applyFontSettings = function(fontName, fontSize)
	local fontEnum, cleanName = resolveFontEnum(fontName or currentFontName)
	currentFontName = cleanName
	CONFIG.Font = fontEnum
	if fontSize then
		currentFontSize = math.clamp(math.floor(tonumber(fontSize) + 0.5), 10, 24)
	end

	CommandBox.Font = CONFIG.Font
	CommandBox.TextSize = math.clamp(currentFontSize + 1, 12, 22)

	for _, child in ipairs(LogFrame:GetChildren()) do
		if child:IsA("TextLabel") then
			child.Font = CONFIG.Font
			child.TextSize = currentFontSize
		end
	end
	if SettingsFrame then
		for _, obj in ipairs(SettingsFrame:GetDescendants()) do
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				obj.Font = CONFIG.Font
			end
		end
	end
	if WorkshopFrame then
		for _, obj in ipairs(WorkshopFrame:GetDescendants()) do
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				obj.Font = CONFIG.Font
			end
		end
	end
	if fontDropdownBtn then
		fontDropdownBtn.Text = "Font: " .. currentFontName .. "  v"
	end
	if fontSizeLabel then
		fontSizeLabel.Text = "Font Size: " .. tostring(currentFontSize) .. "px"
	end
	if sliderFill and sliderKnob then
		local pct = (currentFontSize - 10) / 14
		sliderFill.Size = UDim2.new(pct, 0, 1, 0)
		sliderKnob.Position = UDim2.new(pct, -7, 0.5, -7)
	end
end

local function applyFallback()
	local t = THEMES[currentTheme] or THEMES.default
	local function setBtn(btn, imgId, txt)
		if not btn then return end
		local txtLbl = btn:FindFirstChild("FallbackText")
		if useFallbackText then
			btn.Image = ""
			if not txtLbl then
				txtLbl = Instance.new("TextLabel")
				txtLbl.Name = "FallbackText"
				txtLbl.Size = UDim2.new(1, 0, 1, 0)
				txtLbl.BackgroundTransparency = 1
				txtLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				txtLbl.Font = CONFIG.Font
				txtLbl.TextSize = 13
				txtLbl.ZIndex = btn.ZIndex + 1
				txtLbl.Parent = btn
			end
			txtLbl.Text = txt
			btn.BackgroundColor3 = t.input
			btn.BackgroundTransparency = 0.5
		else
			btn.Image = getIcon(imgId)
			if txtLbl then txtLbl.Text = "" end
			btn.BackgroundTransparency = 1
		end
	end
	setBtn(Title, 54479712, ">_")
	setBtn(ExtraIcon, 2484276650, "E")
	setBtn(SettingsBtn, 9405931596, "S")
	setBtn(WorkshopBtn, 11395780614, "W")
	setBtn(CloseBtn, 111716979356360, "X")
	setBtn(BackBtn, 8674072445, "<")
	setBtn(WorkshopBackBtn, 8674072445, "<")
	setBtn(SettingsTitle, 9405931596, "S")
	setBtn(filterPrintBtn, 15000633149, "P")
	setBtn(filterWarnBtn, 18797417835, "W")
	setBtn(filterErrorBtn, 8511577150, "E")
	setBtn(filterSuccessBtn, 108191615793694, "S")
	setBtn(filterEchoBtn, 124871982298256, ">")
end

-- ============ BUILT-IN WORKING PLUGINS (Xcode & LegacyConsole) ============
local function runBuiltinPlugin(pluginName, api)
	local norm = normName(pluginName)

	if norm == "xcode" then
		local xcodeGui = nil
		local function openXcodeWindow()
			if xcodeGui and xcodeGui.Parent then
				xcodeGui.Enabled = not xcodeGui.Enabled
				return
			end
			local t = THEMES[currentTheme] or THEMES.default
			xcodeGui = Instance.new("ScreenGui")
			xcodeGui.Name = "XcodeGui"
			xcodeGui.ResetOnSpawn = false
			xcodeGui.DisplayOrder = 5100
			xcodeGui.Parent = guiParent

			local win = Instance.new("Frame")
			win.Size = UDim2.new(0, 480, 0, 310)
			win.Position = UDim2.new(0.5, -240, 0.5, -155)
			win.BackgroundColor3 = t.background
			win.BorderSizePixel = 0
			win.Active = true
			win.Draggable = true
			win.Parent = xcodeGui
			Instance.new("UICorner", win).CornerRadius = UDim.new(0, 6)
			local st = Instance.new("UIStroke", win)
			st.Color = t.stroke
			st.Transparency = 0.5

			local hdr = Instance.new("Frame", win)
			hdr.Size = UDim2.new(1, 0, 0, 28)
			hdr.BackgroundColor3 = t.header
			hdr.BorderSizePixel = 0
			Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 6)

			local lbl = Instance.new("TextLabel", hdr)
			lbl.Size = UDim2.new(1, -40, 1, 0)
			lbl.Position = UDim2.new(0, 10, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = "Xcode — Lua Editor"
			lbl.TextColor3 = t.text
			lbl.Font = CONFIG.Font
			lbl.TextSize = 14
			lbl.TextXAlignment = Enum.TextXAlignment.Left

			local xClose = Instance.new("TextButton", hdr)
			xClose.Size = UDim2.new(0, 26, 0, 24)
			xClose.Position = UDim2.new(1, -28, 0, 2)
			xClose.BackgroundTransparency = 1
			xClose.Text = "X"
			xClose.TextColor3 = Color3.fromRGB(255, 110, 110)
			xClose.Font = CONFIG.Font
			xClose.TextSize = 14
			xClose.MouseButton1Click:Connect(function()
				xcodeGui.Enabled = false
			end)

			local scroll = Instance.new("ScrollingFrame", win)
			scroll.Size = UDim2.new(1, -16, 1, -76)
			scroll.Position = UDim2.new(0, 8, 0, 34)
			scroll.BackgroundColor3 = t.log
			scroll.BorderSizePixel = 0
			scroll.ScrollBarThickness = 4
			scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 4)

			local box = Instance.new("TextBox", scroll)
			box.Size = UDim2.new(1, -8, 1, 0)
			box.AutomaticSize = Enum.AutomaticSize.Y
			box.Position = UDim2.new(0, 4, 0, 4)
			box.BackgroundTransparency = 1
			box.TextColor3 = t.text
			box.PlaceholderText = "-- Write Lua code here..."
			box.PlaceholderColor3 = Color3.fromRGB(110, 110, 110)
			box.Text = 'print("Hello from Xcode!")'
			box.Font = CONFIG.Font
			box.TextSize = currentFontSize
			box.TextXAlignment = Enum.TextXAlignment.Left
			box.TextYAlignment = Enum.TextYAlignment.Top
			box.MultiLine = true
			box.ClearTextOnFocus = false
			box.TextWrapped = true

			local runBtn = Instance.new("TextButton", win)
			runBtn.Size = UDim2.new(0, 100, 0, 28)
			runBtn.Position = UDim2.new(0, 8, 1, -34)
			runBtn.BackgroundColor3 = t.accent
			runBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
			runBtn.Text = "Run Code"
			runBtn.Font = CONFIG.Font
			runBtn.TextSize = 13
			runBtn.BorderSizePixel = 0
			Instance.new("UICorner", runBtn).CornerRadius = UDim.new(0, 4)
			runBtn.MouseButton1Click:Connect(function()
				api.executeLua(box.Text)
			end)

			local clrBtn = Instance.new("TextButton", win)
			clrBtn.Size = UDim2.new(0, 80, 0, 28)
			clrBtn.Position = UDim2.new(0, 116, 1, -34)
			clrBtn.BackgroundColor3 = t.input
			clrBtn.TextColor3 = t.text
			clrBtn.Text = "Clear"
			clrBtn.Font = CONFIG.Font
			clrBtn.TextSize = 13
			clrBtn.BorderSizePixel = 0
			Instance.new("UICorner", clrBtn).CornerRadius = UDim.new(0, 4)
			clrBtn.MouseButton1Click:Connect(function()
				box.Text = ""
			end)
		end

		api.registerCommand("xcode", openXcodeWindow, { "code" })
		openXcodeWindow()
		return {
			version = "1.0",
			commands = { "xcode", "code" },
			onUnload = function()
				if xcodeGui and xcodeGui.Parent then xcodeGui:Destroy() end
			end,
		}
	end

	if norm == "legacyconsole" then
		local active = false
		local saved = {
			cRad = consoleCorner.CornerRadius,
			hRad = headerCorner.CornerRadius,
		}
		local function applyLegacy(on)
			active = on
			if on then
				consoleCorner.CornerRadius = UDim.new(0, 0)
				headerCorner.CornerRadius = UDim.new(0, 0)
				ConsoleFrame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				Header.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
				LogBg.BackgroundColor3 = Color3.fromRGB(4, 4, 4)
				InputFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
				stroke.Color = Color3.fromRGB(0, 255, 100)
				CommandBox.TextColor3 = Color3.fromRGB(0, 255, 100)
			else
				consoleCorner.CornerRadius = saved.cRad
				headerCorner.CornerRadius = saved.hRad
				api.setTheme(currentTheme)
			end
		end
		api.registerCommand("legacy", function()
			applyLegacy(not active)
			api.log("Legacy mode: " .. (active and "ON" or "OFF"), "Success")
		end)
		applyLegacy(true)
		return {
			version = "1.0",
			commands = { "legacy" },
			onUnload = function()
				applyLegacy(false)
			end,
		}
	end

	return nil
end

-- ============ CUSTOM PLUGINS / LIBS STORAGE ============
local function readCustomList(dir, typ)
	ensureDir(dir)
	local out = {}
	if not (listfiles and isfile) then return out end
	local ok, files = pcall(listfiles, dir)
	if not ok or not files then return out end
	for _, f in ipairs(files) do
		if f:match("%.json$") then
			local ok2, raw = pcall(readfile, f)
			if ok2 and raw then
				local ok3, data = pcall(function() return HttpService:JSONDecode(raw) end)
				if ok3 and data and data.name then
					data.isCustom = true
					data.type = typ
					data._jsonPath = f
					data._luaPath = f:gsub("%.json$", ".lua")
					table.insert(out, data)
				end
			end
		end
	end
	return out
end

local function readCustomPlugins() return readCustomList(CUSTOM_PLUGINS_DIR, "plugin") end
local function readCustomLibs()    return readCustomList(CUSTOM_LIBS_DIR, "lib") end

local function saveCustomItem(typ, data, code, overwrite)
	local dir = (typ == "plugin") and CUSTOM_PLUGINS_DIR or CUSTOM_LIBS_DIR
	ensureDir(dir)
	local slug = slugify(data.name)
	if slug == "" then return false end
	for _, item in ipairs(readCustomList(dir, typ)) do
		if normName(item.name) == normName(data.name) and not overwrite then
			log("Custom " .. typ .. " already exists: " .. item.name, "Error")
			return false
		end
	end
	local jsonPath = dir .. "/" .. slug .. ".json"
	local luaPath  = dir .. "/" .. slug .. ".lua"
	data.isCustom = true
	data.type = typ
	if typ == "lib" then data.libId = slug end
	local ok1 = pcall(writefile, jsonPath, HttpService:JSONEncode(data))
	local ok2 = pcall(writefile, luaPath, code or "")
	if ok1 and ok2 then
		log("Custom " .. typ .. " saved: " .. data.name, "Success")
		return true
	end
	log("Failed to save custom " .. typ, "Error")
	return false
end

local function deleteCustomItem(typ, name)
	local dir = (typ == "plugin") and CUSTOM_PLUGINS_DIR or CUSTOM_LIBS_DIR
	local slug = slugify(name)
	local jsonPath = dir .. "/" .. slug .. ".json"
	local luaPath  = dir .. "/" .. slug .. ".lua"
	if isfile and isfile(jsonPath) then pcall(delfile, jsonPath) end
	if isfile and isfile(luaPath) then pcall(delfile, luaPath) end
	log("Custom " .. typ .. " deleted: " .. name, "Info")
end

-- ============ LIBRARY LOADER ============
loadLibrary = function(libId)
	libId = tostring(libId or ""):gsub("%.xconr$", ""):match("^%s*(.-)%s*$")
	if libId == "" then return false end
	local norm = normName(libId)
	for existing in pairs(loadedLibs) do
		if normName(existing) == norm then
			log("Library already loaded: " .. existing, "Info")
			return false
		end
	end

	local source = nil
	local customLua = CUSTOM_LIBS_DIR .. "/" .. slugify(libId) .. ".lua"
	if isfile and isfile(customLua) then
		local ok, raw = pcall(readfile, customLua)
		if ok and raw then source = raw end
	end
	if not source then
		local path = "workspace/xcon_libs/" .. libId .. ".xconr"
		if isfile and isfile(path) then
			local ok, raw = pcall(readfile, path)
			if ok and raw then source = raw end
		end
	end
	if not source then
		log("Library not found: " .. libId, "Error")
		return false
	end

	local fn, err = loadstring(source, "=lib_" .. libId)
	if not fn then
		log("Library compile error (" .. libId .. "): " .. tostring(err), "Error")
		return false
	end
	local ok2, lib = pcall(fn)
	if not ok2 then
		log("Library runtime error (" .. libId .. "): " .. tostring(lib), "Error")
		return false
	end

	loadedLibs[libId] = { meta = (type(lib) == "table" and lib) or { version = "1.0" }, api = lib, settings = {} }
	if pendingLibSettings[libId] then
		for k, v in pairs(pendingLibSettings[libId]) do loadedLibs[libId].settings[k] = v end
		pendingLibSettings[libId] = nil
	end
	log("Library loaded: " .. libId, "Success")
	return true
end

unloadLibrary = function(libId, skipBackup)
	libId = tostring(libId or ""):gsub("%.xconr$", ""):match("^%s*(.-)%s*$")
	local data = loadedLibs[libId]
	if not data then
		log("Library not loaded: " .. libId, "Error")
		return false
	end
	if data.meta and type(data.meta.onUnload) == "function" then
		pcall(data.meta.onUnload, data.api)
	end
	loadedLibs[libId] = nil
	if not skipBackup then table.insert(backupLibs, libId) end
	log("Library unloaded: " .. libId, "Info")
	return true
end

listLibs = function()
	local lines = {}
	for id, data in pairs(loadedLibs) do
		local v = (data.meta and data.meta.version) or "1.0"
		table.insert(lines, "  " .. id .. " v" .. tostring(v))
	end
	if #lines == 0 then
		log("No custom libraries loaded.", "Info")
		return
	end
	log("Loaded libraries:", "Info")
	for _, line in ipairs(lines) do log(line, "Default") end
end

-- ============ THEME APPLY ============
applyThemeToSettings = function(t)
	if not SettingsFrame then return end
	for _, obj in ipairs(SettingsFrame:GetDescendants()) do
		if obj:IsA("TextLabel") then
			obj.TextColor3 = t.text
		elseif obj:IsA("TextButton") then
			if obj ~= HideBtn then
				obj.TextColor3 = t.text
				obj.BackgroundColor3 = t.input
			end
		elseif obj:IsA("TextBox") then
			obj.TextColor3 = t.text
			obj.BackgroundColor3 = t.input
		end
	end
	for n, btn in pairs(themeButtons) do
		if currentTheme == n then
			btn.BackgroundColor3 = t.accent
			btn.TextColor3 = Color3.fromRGB(0, 0, 0)
		else
			btn.BackgroundColor3 = t.input
			btn.TextColor3 = t.text
		end
	end
	SettingsFrame.BackgroundColor3 = t.background
	SettingsFrame.BackgroundTransparency = 0
	if sliderFill then sliderFill.BackgroundColor3 = t.accent end
	if sliderKnob then sliderKnob.BackgroundColor3 = t.text end
	if WorkshopFrame then
		WorkshopFrame.BackgroundColor3 = t.background
	end
	applyFallback()
end

local function applyTheme(name)
	local t = THEMES[name]
	if not t then return end
	currentTheme = name
	ConsoleFrame.BackgroundColor3 = t.background
	Header.BackgroundColor3 = t.header
	InputFrame.BackgroundColor3 = t.input
	LogFrame.BackgroundColor3 = t.log
	LogBg.BackgroundColor3 = t.log
	CommandBox.TextColor3 = t.accent
	stroke.Color = t.stroke
	LogFrame.ScrollBarImageColor3 = t.accent
	SettingsFrame.BackgroundColor3 = t.background
	if name == SECRET then
		bgImage.Image = getThumb("5456915026")
		bgImage.Visible = true
		ConsoleFrame.BackgroundTransparency = 0.9
		LogBg.BackgroundTransparency = 0.55
		InputFrame.BackgroundTransparency = 0.45
		Header.BackgroundTransparency = 0.45
	elseif name == "win10" then
		bgImage.Image = getThumb(WIN10_THEME_ID)
		bgImage.Visible = true
		ConsoleFrame.BackgroundTransparency = 0.85
		LogBg.BackgroundTransparency = 0.5
		InputFrame.BackgroundTransparency = 0.4
		Header.BackgroundTransparency = 0.4
	elseif name == "custom" then
		bgImage.Image = getThumb(customBgId)
		bgImage.Visible = true
		ConsoleFrame.BackgroundTransparency = 0.85
		LogBg.BackgroundTransparency = 0.5
		InputFrame.BackgroundTransparency = 0.4
		Header.BackgroundTransparency = 0.4
	else
		bgImage.Visible = false
		ConsoleFrame.BackgroundTransparency = 0
		LogBg.BackgroundTransparency = 0
		InputFrame.BackgroundTransparency = 0
		Header.BackgroundTransparency = 0
	end
	SettingsFrame.BackgroundTransparency = 0
	applyThemeToSettings(t)
end

-- ============ SETTINGS FRAME ============
SettingsFrame = Instance.new("Frame")
SettingsFrame.Size = UDim2.new(1, 0, 1, 0)
SettingsFrame.BackgroundColor3 = THEMES.default.background
SettingsFrame.BorderSizePixel = 0
SettingsFrame.Visible = false
SettingsFrame.ZIndex = 10
SettingsFrame.Parent = ConsoleFrame
Instance.new("UICorner", SettingsFrame).CornerRadius = UDim.new(0, 6)

local function makeLabel(parent, text, y, size)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -20, 0, size or 20)
	l.Position = UDim2.new(0, 10, 0, y)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = THEMES.default.text
	l.Font = CONFIG.Font
	l.TextSize = 14
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.ZIndex = 11
	l.Parent = parent
	return l
end

local function makeButton(parent, text, x, y, w, h, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, h)
	b.Position = UDim2.new(0, x, 0, y)
	b.BackgroundColor3 = THEMES.default.input
	b.Text = text
	b.TextColor3 = THEMES.default.text
	b.Font = CONFIG.Font
	b.TextSize = 13
	b.BorderSizePixel = 0
	b.ZIndex = 12
	b.Parent = parent
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
	b.MouseButton1Click:Connect(cb)
	return b
end

SettingsScroll = Instance.new("ScrollingFrame")
SettingsScroll.Size = UDim2.new(1, -10, 1, -48)
SettingsScroll.Position = UDim2.new(0, 5, 0, 40)
SettingsScroll.BackgroundTransparency = 1
SettingsScroll.BorderSizePixel = 0
SettingsScroll.ScrollBarThickness = 4
SettingsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
SettingsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
SettingsScroll.ZIndex = 11
SettingsScroll.Parent = SettingsFrame

local settingsPad = Instance.new("UIPadding", SettingsScroll)
settingsPad.PaddingLeft = UDim.new(0, 8)
settingsPad.PaddingRight = UDim.new(0, 8)
settingsPad.PaddingBottom = UDim.new(0, 14)

local settingsLayout = Instance.new("UIListLayout")
settingsLayout.Padding = UDim.new(0, 8)
settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
settingsLayout.Parent = SettingsScroll

local settingOrder = 0
local function addSettingRow(widget)
	settingOrder += 1
	widget.LayoutOrder = settingOrder
	widget.Parent = SettingsScroll
end

SettingsTitle = Instance.new("ImageButton")
SettingsTitle.Size = UDim2.new(0, 26, 0, 26)
SettingsTitle.Position = UDim2.new(0, 8, 0, 7)
SettingsTitle.BackgroundTransparency = 1
SettingsTitle.Image = getIcon(9405931596)
SettingsTitle.ScaleType = Enum.ScaleType.Fit
SettingsTitle.ZIndex = 12
SettingsTitle.Parent = SettingsFrame

BackBtn = Instance.new("ImageButton")
BackBtn.Size = UDim2.new(0, 32, 0, 24)
BackBtn.Position = UDim2.new(1, -42, 0, 8)
BackBtn.BackgroundTransparency = 1
BackBtn.Image = getIcon(8674072445)
BackBtn.ScaleType = Enum.ScaleType.Fit
BackBtn.ZIndex = 12
BackBtn.Parent = SettingsFrame

local function openSettings()
	if WorkshopFrame then WorkshopFrame.Visible = false end
	SettingsFrame.Visible = true
	SettingsFrame.BackgroundTransparency = 1
	SettingsFrame.Position = UDim2.new(0, 0, 0, 16)
	HideBtn.Visible = false
	CloseBtn.Visible = false
	ExtraIcon.Visible = false
	SettingsBtn.Visible = false
	WorkshopBtn.Visible = false
	TweenService:Create(SettingsFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 0,
		Position = UDim2.new(0, 0, 0, 0),
	}):Play()
end

local function closeSettings()
	local tw = TweenService:Create(SettingsFrame, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 16),
	})
	tw:Play()
	tw.Completed:Once(function()
		SettingsFrame.Visible = false
		HideBtn.Visible = true
		CloseBtn.Visible = true
		ExtraIcon.Visible = true
		SettingsBtn.Visible = true
		WorkshopBtn.Visible = true
	end)
end
BackBtn.MouseButton1Click:Connect(closeSettings)

-- ============ WORKSHOP UI (ALIGNED CLEAN CARDS & BUTTONS) ============
WorkshopFrame = Instance.new("Frame")
WorkshopFrame.Size = UDim2.new(1, 0, 1, 0)
WorkshopFrame.BackgroundColor3 = THEMES.default.background
WorkshopFrame.BorderSizePixel = 0
WorkshopFrame.Visible = false
WorkshopFrame.ZIndex = 15
WorkshopFrame.Parent = ConsoleFrame
Instance.new("UICorner", WorkshopFrame).CornerRadius = UDim.new(0, 6)

local WorkshopHeader = Instance.new("Frame")
WorkshopHeader.Size = UDim2.new(1, -20, 0, 30)
WorkshopHeader.Position = UDim2.new(0, 10, 0, 6)
WorkshopHeader.BackgroundTransparency = 1
WorkshopHeader.ZIndex = 16
WorkshopHeader.Parent = WorkshopFrame

local WorkshopTitle = Instance.new("TextLabel")
WorkshopTitle.Size = UDim2.new(1, -50, 1, 0)
WorkshopTitle.BackgroundTransparency = 1
WorkshopTitle.Text = "WORKSHOP"
WorkshopTitle.TextColor3 = THEMES.default.text
WorkshopTitle.Font = CONFIG.Font
WorkshopTitle.TextSize = 18
WorkshopTitle.TextXAlignment = Enum.TextXAlignment.Left
WorkshopTitle.ZIndex = 16
WorkshopTitle.Parent = WorkshopHeader

WorkshopBackBtn = Instance.new("ImageButton")
WorkshopBackBtn.Size = UDim2.new(0, 32, 0, 24)
WorkshopBackBtn.AnchorPoint = Vector2.new(1, 0.5)
WorkshopBackBtn.Position = UDim2.new(1, 0, 0.5, 0)
WorkshopBackBtn.BackgroundTransparency = 1
WorkshopBackBtn.Image = getIcon(8674072445)
WorkshopBackBtn.ScaleType = Enum.ScaleType.Fit
WorkshopBackBtn.ZIndex = 16
WorkshopBackBtn.Parent = WorkshopHeader

local WorkshopTabBar = Instance.new("Frame")
WorkshopTabBar.Size = UDim2.new(1, -20, 0, 28)
WorkshopTabBar.Position = UDim2.new(0, 10, 0, 40)
WorkshopTabBar.BackgroundTransparency = 1
WorkshopTabBar.ZIndex = 16
WorkshopTabBar.Parent = WorkshopFrame

local tabBarLayout = Instance.new("UIListLayout", WorkshopTabBar)
tabBarLayout.FillDirection = Enum.FillDirection.Horizontal
tabBarLayout.Padding = UDim.new(0, 8)
tabBarLayout.VerticalAlignment = Enum.VerticalAlignment.Center

local function makeWorkshopTabBtn(text, active)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 100, 0, 26)
	b.BackgroundColor3 = active and THEMES.default.accent or THEMES.default.input
	b.Text = text
	b.TextColor3 = active and Color3.fromRGB(0, 0, 0) or THEMES.default.text
	b.Font = CONFIG.Font
	b.TextSize = 13
	b.BorderSizePixel = 0
	b.ZIndex = 17
	b.Parent = WorkshopTabBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
	return b
end

local WorkshopTabMain    = makeWorkshopTabBtn("Plugins", true)
local WorkshopTabPlugins = makeWorkshopTabBtn("Downloaded", false)
local WorkshopTabLibs    = makeWorkshopTabBtn("Libraries", false)

local function makeWorkshopScroll(visible)
	local sf = Instance.new("ScrollingFrame")
	sf.Size = UDim2.new(1, -20, 1, -78)
	sf.Position = UDim2.new(0, 10, 0, 72)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ClipsDescendants = true
	sf.ScrollBarThickness = 4
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new(0, 0, 0, 0)
	sf.Visible = visible
	sf.ZIndex = 16
	sf.Parent = WorkshopFrame
	local lay = Instance.new("UIListLayout", sf)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 8)
	return sf
end

local WorkshopScroll        = makeWorkshopScroll(true)
local WorkshopPluginsScroll = makeWorkshopScroll(false)
local WorkshopLibsScroll    = makeWorkshopScroll(false)

-- ============ WORKSHOP CARD BUILDER ============
local function buildWorkshopCard(parent, data, isLib)
	local t = THEMES[currentTheme] or THEMES.default
	local item = Instance.new("Frame")
	item.Size = UDim2.new(1, -6, 0, 78)
	item.BackgroundColor3 = t.input
	item.BackgroundTransparency = 0.25
	item.BorderSizePixel = 0
	item.ZIndex = 17
	item.Parent = parent
	Instance.new("UICorner", item).CornerRadius = UDim.new(0, 6)
	local cardStroke = Instance.new("UIStroke", item)
	cardStroke.Color = t.stroke
	cardStroke.Transparency = 0.85

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, 0, 0, 78)
	topRow.BackgroundTransparency = 1
	topRow.ZIndex = 18
	topRow.Parent = item

	local img = Instance.new("ImageButton")
	img.Size = UDim2.new(0, 56, 0, 56)
	img.AnchorPoint = Vector2.new(0, 0.5)
	img.Position = UDim2.new(0, 10, 0.5, 0)
	img.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
	img.BorderSizePixel = 0
	img.ZIndex = 18
	img.Parent = topRow
	Instance.new("UICorner", img).CornerRadius = UDim.new(0, 6)

	local imgLbl = Instance.new("TextLabel")
	imgLbl.Name = "FallbackText"
	imgLbl.Size = UDim2.new(1, 0, 1, 0)
	imgLbl.BackgroundTransparency = 1
	imgLbl.Text = ""
	imgLbl.TextColor3 = t.text
	imgLbl.Font = CONFIG.Font
	imgLbl.TextSize = 14
	imgLbl.ZIndex = 19
	imgLbl.Parent = img

	if useFallbackText or not data.imageId or data.imageId == "" then
		img.Image = ""
		imgLbl.Text = (data.name or "?"):sub(1, 2):upper()
	else
		img.Image = getIcon(data.imageId)
	end

	local infoBox = Instance.new("Frame")
	infoBox.Size = UDim2.new(1, -184, 1, -14)
	infoBox.Position = UDim2.new(0, 76, 0, 7)
	infoBox.BackgroundTransparency = 1
	infoBox.ZIndex = 18
	infoBox.Parent = topRow

	local badges = {}
	if data.isVerified then table.insert(badges, "Verified") end
	if data.isCustom then table.insert(badges, "Custom") end
	local badgeStr = #badges > 0 and (" [" .. table.concat(badges, " • ") .. "]") or ""

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, 0, 0, 20)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = tostring(data.name) .. badgeStr
	nameLbl.TextColor3 = t.text
	nameLbl.Font = CONFIG.Font
	nameLbl.TextSize = 15
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 18
	nameLbl.Parent = infoBox

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(1, 0, 0, 38)
	descLbl.Position = UDim2.new(0, 0, 0, 22)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = (data.desc or "") .. "  |  by " .. (data.author or "unknown")
	descLbl.TextColor3 = Color3.fromRGB(180, 180, 180)
	descLbl.Font = CONFIG.Font
	descLbl.TextSize = 12
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.ZIndex = 18
	descLbl.Parent = infoBox

	local btnBox = Instance.new("Frame")
	btnBox.Size = UDim2.new(0, 100, 0, 32)
	btnBox.AnchorPoint = Vector2.new(1, 0.5)
	btnBox.Position = UDim2.new(1, -10, 0.5, 0)
	btnBox.BackgroundTransparency = 1
	btnBox.ZIndex = 18
	btnBox.Parent = topRow

	local btnLayout = Instance.new("UIListLayout", btnBox)
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	btnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	btnLayout.Padding = UDim.new(0, 6)

	local function makeActionBtn(imgId, fallbackTxt)
		local b = Instance.new("ImageButton")
		b.Size = UDim2.new(0, 28, 0, 28)
		b.BackgroundColor3 = t.header
		b.BackgroundTransparency = 0.25
		b.BorderSizePixel = 0
		b.ScaleType = Enum.ScaleType.Fit
		b.ZIndex = 19
		b.Parent = btnBox
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		local l = Instance.new("TextLabel", b)
		l.Name = "FallbackText"
		l.Size = UDim2.new(1, 0, 1, 0)
		l.BackgroundTransparency = 1
		l.TextColor3 = t.text
		l.Font = CONFIG.Font
		l.TextSize = 12
		l.ZIndex = 20
		if useFallbackText then
			b.Image = ""
			l.Text = fallbackTxt
		else
			b.Image = getIcon(imgId)
			l.Text = ""
		end
		return b, l
	end

	local setBtn = makeActionBtn(6953992694, "?")
	setBtn.LayoutOrder = 1
	setBtn.MouseButton1Click:Connect(function()
		local existing = item:FindFirstChild("SettingsPanel")
		if existing then
			existing:Destroy()
			item.Size = UDim2.new(1, -6, 0, 78)
			return
		end
		item.Size = UDim2.new(1, -6, 0, 156)
		local panel = Instance.new("Frame")
		panel.Name = "SettingsPanel"
		panel.Size = UDim2.new(1, -20, 0, 68)
		panel.Position = UDim2.new(0, 10, 0, 80)
		panel.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
		panel.BackgroundTransparency = 0.15
		panel.BorderSizePixel = 0
		panel.ZIndex = 21
		panel.Parent = item
		Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 5)

		local lines = data.commandsList or { "No extra settings." }
		local lbl = Instance.new("TextLabel", panel)
		lbl.Size = UDim2.new(1, -16, 1, -10)
		lbl.Position = UDim2.new(0, 8, 0, 5)
		lbl.BackgroundTransparency = 1
		lbl.Text = "Commands:\n" .. table.concat(lines, "\n")
		lbl.TextColor3 = Color3.fromRGB(210, 210, 210)
		lbl.Font = CONFIG.Font
		lbl.TextSize = 12
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextYAlignment = Enum.TextYAlignment.Top
		lbl.ZIndex = 22
	end)

	local loadName = isLib and (data.libId or data.name) or data.name
	local stBtn, stLbl = makeActionBtn(8517323802, "PL")
	stBtn.LayoutOrder = 2

	local function updateBtnState()
		local isLoaded = isLib and (loadedLibs[loadName] ~= nil) or (not isLib and loadedPlugins[data.name] ~= nil)
		if isLoaded then
			if useFallbackText then
				stBtn.Image = ""
				stLbl.Text = "ST"
			else
				stBtn.Image = getIcon(14219414401)
				stLbl.Text = ""
			end
			stBtn.BackgroundColor3 = Color3.fromRGB(45, 90, 55)
		else
			if useFallbackText then
				stBtn.Image = ""
				stLbl.Text = "PL"
			else
				stBtn.Image = getIcon(8517323802)
				stLbl.Text = ""
			end
			stBtn.BackgroundColor3 = t.header
		end
	end
	updateBtnState()

	stBtn.MouseButton1Click:Connect(function()
		local isLoaded = isLib and (loadedLibs[loadName] ~= nil) or (not isLib and loadedPlugins[data.name] ~= nil)
		if isLoaded then
			if isLib then unloadLibrary(loadName) else unloadPlugin(data.name) end
		else
			if isLib then loadLibrary(loadName) else loadPlugin(data.name) end
		end
		if saveConfig then pcall(saveConfig) end
		updateBtnState()
		if isLib and refreshLibsTab then refreshLibsTab() end
	end)

	if data.isCustom then
		local delBtn = Instance.new("TextButton")
		delBtn.LayoutOrder = 3
		delBtn.Size = UDim2.new(0, 28, 0, 28)
		delBtn.BackgroundColor3 = Color3.fromRGB(185, 45, 45)
		delBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		delBtn.Text = "X"
		delBtn.Font = CONFIG.Font
		delBtn.TextSize = 12
		delBtn.BorderSizePixel = 0
		delBtn.ZIndex = 19
		delBtn.Parent = btnBox
		Instance.new("UICorner", delBtn).CornerRadius = UDim.new(0, 5)
		delBtn.MouseButton1Click:Connect(function()
			if isLib then
				if loadedLibs[loadName] then unloadLibrary(loadName, true) end
			else
				if loadedPlugins[data.name] then unloadPlugin(data.name, true) end
			end
			deleteCustomItem(isLib and "lib" or "plugin", data.name)
			if saveConfig then pcall(saveConfig) end
			if isLib then refreshLibsTab() else refreshWorkshop() end
		end)
	end

	return item
end

refreshWorkshop = function()
	for _, child in ipairs(WorkshopScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	local allPlugins = {}
	for _, p in ipairs(WORKSHOP_PLUGINS) do table.insert(allPlugins, p) end
	for _, p in ipairs(readCustomPlugins()) do table.insert(allPlugins, p) end
	for _, p in ipairs(allPlugins) do buildWorkshopCard(WorkshopScroll, p, false) end
end

refreshPluginsTab = function()
	for _, child in ipairs(WorkshopPluginsScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	local found = 0
	for name in pairs(loadedPlugins) do
		local info = nil
		for _, p in ipairs(WORKSHOP_PLUGINS) do if p.name == name then info = p; break end end
		if not info then for _, p in ipairs(readCustomPlugins()) do if p.name == name then info = p; break end end end
		buildWorkshopCard(WorkshopPluginsScroll, info or { name = name, author = "local", desc = "Active plugin" }, false)
		found += 1
	end
	if found == 0 then
		local empty = Instance.new("TextLabel", WorkshopPluginsScroll)
		empty.Size = UDim2.new(1, -10, 0, 36)
		empty.BackgroundTransparency = 1
		empty.Text = "No active plugins yet. Start Xcode or LegacyConsole in the Plugins tab."
		empty.TextColor3 = Color3.fromRGB(160, 160, 160)
		empty.Font = CONFIG.Font
		empty.TextSize = 13
		empty.ZIndex = 17
	end
end

refreshLibsTab = function()
	for _, child in ipairs(WorkshopLibsScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	local allLibs = {}
	for _, l in ipairs(WORKSHOP_LIBS) do table.insert(allLibs, l) end
	for _, l in ipairs(readCustomLibs()) do table.insert(allLibs, l) end
	if #allLibs == 0 then
		local empty = Instance.new("TextLabel", WorkshopLibsScroll)
		empty.Size = UDim2.new(1, -10, 0, 36)
		empty.BackgroundTransparency = 1
		empty.Text = "No workshop libraries. Add your own in Settings -> + Custom Library."
		empty.TextColor3 = Color3.fromRGB(160, 160, 160)
		empty.Font = CONFIG.Font
		empty.TextSize = 13
		empty.ZIndex = 17
	else
		for _, l in ipairs(allLibs) do buildWorkshopCard(WorkshopLibsScroll, l, true) end
	end
end

local function switchWorkshopTab(tab)
	WorkshopScroll.Visible = (tab == "main")
	WorkshopPluginsScroll.Visible = (tab == "plugins")
	WorkshopLibsScroll.Visible = (tab == "libs")
	local t = THEMES[currentTheme] or THEMES.default
	local function setActive(btn, active)
		btn.BackgroundColor3 = active and t.accent or t.input
		btn.TextColor3 = active and Color3.fromRGB(0, 0, 0) or t.text
	end
	setActive(WorkshopTabMain, tab == "main")
	setActive(WorkshopTabPlugins, tab == "plugins")
	setActive(WorkshopTabLibs, tab == "libs")
	if tab == "main" then refreshWorkshop()
	elseif tab == "plugins" then refreshPluginsTab()
	elseif tab == "libs" then refreshLibsTab() end
end

WorkshopTabMain.MouseButton1Click:Connect(function() switchWorkshopTab("main") end)
WorkshopTabPlugins.MouseButton1Click:Connect(function() switchWorkshopTab("plugins") end)
WorkshopTabLibs.MouseButton1Click:Connect(function() switchWorkshopTab("libs") end)
WorkshopBackBtn.MouseButton1Click:Connect(function()
	WorkshopFrame.Visible = false
	HideBtn.Visible = true
	CloseBtn.Visible = true
	ExtraIcon.Visible = true
	SettingsBtn.Visible = true
	WorkshopBtn.Visible = true
end)

local function openWorkshop()
	SettingsFrame.Visible = false
	WorkshopFrame.Visible = true
	HideBtn.Visible = false
	CloseBtn.Visible = false
	ExtraIcon.Visible = false
	SettingsBtn.Visible = false
	WorkshopBtn.Visible = false
	switchWorkshopTab("main")
end
WorkshopBtn.MouseButton1Click:Connect(openWorkshop)

-- ============ SETTINGS UI: THEME + FONT DROPDOWN + FONT SIZE SLIDER ============
local themeRow = Instance.new("Frame")
themeRow.Size = UDim2.new(1, 0, 0, 56)
themeRow.BackgroundTransparency = 1
themeRow.ZIndex = 11
themeLabel = makeLabel(themeRow, "Theme", 0, 18)
themeLabel.Position = UDim2.new(0, 0, 0, 0)

local tidx = 0
local themeNames = { default = "Default", winter = "Winter", halloween = "Halloween" }
for _, name in ipairs({"default", "winter", "halloween"}) do
	local b = makeButton(themeRow, themeNames[name], tidx * 108, 24, 100, 26, function()
		applyTheme(name)
		refreshThemeButtons()
		log("Theme set: " .. name, "Success")
		if saveConfig then pcall(saveConfig) end
	end)
	themeButtons[name] = b
	tidx += 1
end
secretBtn = makeButton(themeRow, "Code", tidx * 108, 24, 100, 26, function()
	if premiumEnabled then
		applyTheme(SECRET)
		refreshThemeButtons()
		log("Theme set: Code", "Success")
		if saveConfig then pcall(saveConfig) end
	end
end)
themeButtons[SECRET] = secretBtn
secretBtn.Visible = false

win10Btn = makeButton(themeRow, "Windows 10", (tidx + 1) * 108, 24, 100, 26, function()
	if premiumEnabled then
		applyTheme("win10")
		refreshThemeButtons()
		log("Theme set: Windows 10", "Success")
		if saveConfig then pcall(saveConfig) end
	end
end)
themeButtons["win10"] = win10Btn
win10Btn.Visible = false
addSettingRow(themeRow)

refreshThemeButtons = function()
	local t = THEMES[currentTheme] or THEMES.default
	for n, btn in pairs(themeButtons) do
		if currentTheme == n then
			btn.BackgroundColor3 = t.accent
			btn.TextColor3 = Color3.fromRGB(0, 0, 0)
		else
			btn.BackgroundColor3 = t.input
			btn.TextColor3 = t.text
		end
	end
end
refreshThemeButtons()

-- FONT DROPDOWN & FONT SIZE SLIDER
local fontRow = Instance.new("Frame")
fontRow.Size = UDim2.new(1, 0, 0, 64)
fontRow.BackgroundTransparency = 1
fontRow.ZIndex = 12

local fontTitleLbl = makeLabel(fontRow, "Font & Size", 0, 18)
fontTitleLbl.Position = UDim2.new(0, 0, 0, 0)

local fontExpanded = false
fontDropdownBtn = makeButton(fontRow, "Font: " .. currentFontName .. "  v", 0, 24, 190, 28, function()
	fontExpanded = not fontExpanded
	fontListFrame.Visible = fontExpanded
	fontRow.Size = UDim2.new(1, 0, 0, fontExpanded and (64 + #FONT_OPTIONS * 26 + 8) or 64)
	fontDropdownBtn.Text = "Font: " .. currentFontName .. (fontExpanded and "  ^" or "  v")
end)

fontListFrame = Instance.new("Frame")
fontListFrame.Size = UDim2.new(0, 190, 0, #FONT_OPTIONS * 26 + 4)
fontListFrame.Position = UDim2.new(0, 0, 0, 56)
fontListFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
fontListFrame.BorderSizePixel = 0
fontListFrame.Visible = false
fontListFrame.ZIndex = 20
fontListFrame.Parent = fontRow
Instance.new("UICorner", fontListFrame).CornerRadius = UDim.new(0, 4)
local flLayout = Instance.new("UIListLayout", fontListFrame)
flLayout.Padding = UDim.new(0, 2)

for _, fOpt in ipairs(FONT_OPTIONS) do
	local optBtn = Instance.new("TextButton")
	optBtn.Size = UDim2.new(1, -4, 0, 24)
	optBtn.BackgroundColor3 = THEMES.default.input
	optBtn.TextColor3 = THEMES.default.text
	optBtn.Text = fOpt.name
	optBtn.Font = fOpt.enum
	optBtn.TextSize = 13
	optBtn.BorderSizePixel = 0
	optBtn.ZIndex = 21
	optBtn.Parent = fontListFrame
	Instance.new("UICorner", optBtn).CornerRadius = UDim.new(0, 3)
	optBtn.MouseButton1Click:Connect(function()
		fontExpanded = false
		fontListFrame.Visible = false
		fontRow.Size = UDim2.new(1, 0, 0, 64)
		applyFontSettings(fOpt.name, currentFontSize)
		if saveConfig then pcall(saveConfig) end
		log("Font set: " .. fOpt.name, "Success")
	end)
end

fontSizeLabel = Instance.new("TextLabel")
fontSizeLabel.Size = UDim2.new(0, 190, 0, 18)
fontSizeLabel.Position = UDim2.new(0, 210, 0, 4)
fontSizeLabel.BackgroundTransparency = 1
fontSizeLabel.Text = "Font Size: " .. tostring(currentFontSize) .. "px"
fontSizeLabel.TextColor3 = THEMES.default.text
fontSizeLabel.Font = CONFIG.Font
fontSizeLabel.TextSize = 13
fontSizeLabel.TextXAlignment = Enum.TextXAlignment.Left
fontSizeLabel.ZIndex = 12
fontSizeLabel.Parent = fontRow

sliderTrack = Instance.new("TextButton")
sliderTrack.Size = UDim2.new(0, 210, 0, 8)
sliderTrack.Position = UDim2.new(0, 210, 0, 34)
sliderTrack.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
sliderTrack.Text = ""
sliderTrack.AutoButtonColor = false
sliderTrack.BorderSizePixel = 0
sliderTrack.ZIndex = 13
sliderTrack.Parent = fontRow
Instance.new("UICorner", sliderTrack).CornerRadius = UDim.new(1, 0)

sliderFill = Instance.new("Frame")
sliderFill.Size = UDim2.new((currentFontSize - 10) / 14, 0, 1, 0)
sliderFill.BackgroundColor3 = THEMES.default.accent
sliderFill.BorderSizePixel = 0
sliderFill.ZIndex = 14
sliderFill.Parent = sliderTrack
Instance.new("UICorner", sliderFill).CornerRadius = UDim.new(1, 0)

sliderKnob = Instance.new("Frame")
sliderKnob.Size = UDim2.new(0, 14, 0, 14)
sliderKnob.Position = UDim2.new((currentFontSize - 10) / 14, -7, 0.5, -7)
sliderKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
sliderKnob.BorderSizePixel = 0
sliderKnob.ZIndex = 15
sliderKnob.Parent = sliderTrack
Instance.new("UICorner", sliderKnob).CornerRadius = UDim.new(1, 0)

local draggingSlider = false
local function updateSliderFromX(absX)
	local rel = math.clamp((absX - sliderTrack.AbsolutePosition.X) / math.max(1, sliderTrack.AbsoluteSize.X), 0, 1)
	local newSize = math.floor(10 + rel * 14 + 0.5)
	if newSize ~= currentFontSize then
		applyFontSettings(currentFontName, newSize)
	end
end

sliderTrack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingSlider = true
		updateSliderFromX(input.Position.X)
	end
end)
UIS.InputChanged:Connect(function(input)
	if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		updateSliderFromX(input.Position.X)
	end
end)
UIS.InputEnded:Connect(function(input)
	if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		draggingSlider = false
		if saveConfig then pcall(saveConfig) end
	end
end)

addSettingRow(fontRow)

-- CONSOLE FILTER ROW
local filterRow = Instance.new("Frame")
filterRow.Size = UDim2.new(1, 0, 0, 68)
filterRow.BackgroundTransparency = 1
filterRow.ZIndex = 11
local filterLabel = makeLabel(filterRow, "Console Filter", 0, 18)
filterLabel.Position = UDim2.new(0, 0, 0, 0)

local function makeFilterBtn(imgId, x, toggleName)
	local btn = Instance.new("ImageButton")
	btn.Size = UDim2.new(0, 32, 0, 32)
	btn.Position = UDim2.new(0, x, 0, 26)
	btn.BackgroundTransparency = 1
	btn.Image = getIcon(imgId)
	btn.ScaleType = Enum.ScaleType.Fit
	btn.ZIndex = 12
	btn.Parent = filterRow

	local function refreshCol()
		local state = (toggleName == "print" and showPrint) or (toggleName == "warn" and showWarn)
			or (toggleName == "error" and showError) or (toggleName == "success" and showSuccess)
			or (toggleName == "echo" and showEcho)
		btn.ImageColor3 = state and Color3.new(1, 1, 1) or Color3.fromRGB(95, 95, 95)
	end
	refreshCol()

	btn.MouseButton1Click:Connect(function()
		if toggleName == "print" then showPrint = not showPrint
		elseif toggleName == "warn" then showWarn = not showWarn
		elseif toggleName == "error" then showError = not showError
		elseif toggleName == "success" then showSuccess = not showSuccess
		elseif toggleName == "echo" then showEcho = not showEcho end
		refreshCol()
		if saveConfig then pcall(saveConfig) end
	end)
	return btn
end

filterPrintBtn   = makeFilterBtn(15000633149, 0, "print")
filterWarnBtn    = makeFilterBtn(18797417835, 42, "warn")
filterErrorBtn   = makeFilterBtn(8511577150, 84, "error")
filterSuccessBtn = makeFilterBtn(108191615793694, 126, "success")
filterEchoBtn    = makeFilterBtn(124871982298256, 168, "echo")
addSettingRow(filterRow)

-- CUSTOM BACKGROUND ROW
bgRow = Instance.new("Frame")
bgRow.Size = UDim2.new(1, 0, 0, 56)
bgRow.BackgroundTransparency = 1
bgRow.ZIndex = 11
bgRow.Visible = false
bgLabel = makeLabel(bgRow, "Custom Background (Asset ID)", 0, 18)
bgLabel.Position = UDim2.new(0, 0, 0, 0)
bgBox = Instance.new("TextBox")
bgBox.Size = UDim2.new(0, 200, 0, 26)
bgBox.Position = UDim2.new(0, 0, 0, 22)
bgBox.BackgroundColor3 = THEMES.default.input
bgBox.TextColor3 = THEMES.default.text
bgBox.Font = CONFIG.Font
bgBox.TextSize = 13
bgBox.Text = ""
bgBox.PlaceholderText = "rbxassetid://..."
bgBox.ZIndex = 12
bgBox.Parent = bgRow
Instance.new("UICorner", bgBox).CornerRadius = UDim.new(0, 4)
bgApplyBtn = makeButton(bgRow, "Apply", 210, 22, 80, 26, function()
	if premiumEnabled and bgBox.Text ~= "" then
		customBgId = bgBox.Text:match("%d+") or bgBox.Text
		applyTheme("custom")
		refreshThemeButtons()
		log("Custom background applied", "Success")
		if saveConfig then pcall(saveConfig) end
	end
end)
addSettingRow(bgRow)

-- CONFIG SAVE / LOAD
local cfgRow = Instance.new("Frame")
cfgRow.Size = UDim2.new(1, 0, 0, 32)
cfgRow.BackgroundTransparency = 1
cfgRow.ZIndex = 11

saveConfig = function()
	if not writefile then return end
	local ok, err = pcall(function()
		local pluginList, libList = {}, {}
		local pluginSettings, libSettings = {}, {}
		for name, data in pairs(loadedPlugins) do
			table.insert(pluginList, name)
			if data.settings and next(data.settings) then pluginSettings[name] = data.settings end
		end
		for id, data in pairs(loadedLibs) do
			table.insert(libList, id)
			if data.settings and next(data.settings) then libSettings[id] = data.settings end
		end
		writefile(CONFIG_FILE, HttpService:JSONEncode({
			theme = currentTheme,
			font = currentFontName,
			fontSize = currentFontSize,
			assetMode = useFallbackText and "default" or "image",
			binds = binds,
			device = currentDevice,
			events = STATES.events,
			premium = premiumEnabled,
			customBg = customBgId,
			showPrint = showPrint,
			showWarn = showWarn,
			showError = showError,
			showSuccess = showSuccess,
			showEcho = showEcho,
			plugins = pluginList,
			pluginBackups = backupPlugins,
			libs = libList,
			libBackups = backupLibs,
			pluginSettings = pluginSettings,
			libSettings = libSettings,
			customCommands = customCommands,
		}))
	end)
	if not ok then log("Config save failed: " .. tostring(err), "Error") end
end

local function applyConfig(cfg)
	if type(cfg) ~= "table" then return end
	if cfg.assetMode == "default" then useFallbackText = true else useFallbackText = false end
	if cfg.font or cfg.fontSize then
		applyFontSettings(cfg.font or currentFontName, cfg.fontSize or currentFontSize)
	end
	if cfg.premium ~= nil then
		premiumEnabled = cfg.premium and true or false
		if secretBtn then secretBtn.Visible = premiumEnabled end
		if win10Btn then win10Btn.Visible = premiumEnabled end
		if bgRow then bgRow.Visible = premiumEnabled end
	end
	if cfg.customBg then
		customBgId = tostring(cfg.customBg)
		if bgBox then bgBox.Text = customBgId end
	end
	if cfg.showPrint ~= nil then showPrint = cfg.showPrint; filterPrintBtn.ImageColor3 = showPrint and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end
	if cfg.showWarn ~= nil then showWarn = cfg.showWarn; filterWarnBtn.ImageColor3 = showWarn and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end
	if cfg.showError ~= nil then showError = cfg.showError; filterErrorBtn.ImageColor3 = showError and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end
	if cfg.showSuccess ~= nil then showSuccess = cfg.showSuccess; filterSuccessBtn.ImageColor3 = showSuccess and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end
	if cfg.showEcho ~= nil then showEcho = cfg.showEcho; filterEchoBtn.ImageColor3 = showEcho and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end
	if type(cfg.customCommands) == "table" then
		customCommands = {}
		for k, v in pairs(cfg.customCommands) do customCommands[k] = v end
	end
	if type(cfg.pluginSettings) == "table" then
		for name, s in pairs(cfg.pluginSettings) do pendingPluginSettings[name] = s end
	end
	if type(cfg.libSettings) == "table" then
		for id, s in pairs(cfg.libSettings) do pendingLibSettings[id] = s end
	end
	if cfg.theme and THEMES[cfg.theme] then
		if not ((cfg.theme == SECRET or cfg.theme == "win10" or cfg.theme == "custom") and not premiumEnabled) then
			applyTheme(cfg.theme)
			if refreshThemeButtons then refreshThemeButtons() end
		end
	end
	if cfg.binds and setupBind then
		for k, v in pairs(cfg.binds) do setupBind(k, v) end
	end
	if cfg.events then
		for k, v in pairs(cfg.events) do
			if STATES.events[k] ~= nil then STATES.events[k] = v end
			if eventBoxes[k] then eventBoxes[k].Text = v end
		end
	end
	if type(cfg.libBackups) == "table" then backupLibs = cfg.libBackups end
	if type(cfg.pluginBackups) == "table" then backupPlugins = cfg.pluginBackups end
	if type(cfg.libs) == "table" then
		for _, id in ipairs(cfg.libs) do pcall(loadLibrary, id) end
	end
	if type(cfg.plugins) == "table" then
		for _, name in ipairs(cfg.plugins) do pcall(loadPlugin, name) end
	end
	applyFallback()
end

local function loadConfig()
	local ok, err = pcall(function()
		if isfile and isfile(CONFIG_FILE) then
			applyConfig(HttpService:JSONDecode(readfile(CONFIG_FILE)))
			log("Config loaded", "Success", true)
		end
	end)
	if not ok then log("Config load failed: " .. tostring(err), "Error") end
end

SaveBtn = makeButton(cfgRow, "Save config", 0, 0, 120, 26, function() saveConfig(); log("Config saved", "Success") end)
LoadBtn = makeButton(cfgRow, "Load config", 130, 0, 120, 26, loadConfig)
addSettingRow(cfgRow)

local customRow = Instance.new("Frame")
customRow.Size = UDim2.new(1, 0, 0, 32)
customRow.BackgroundTransparency = 1
customRow.ZIndex = 11
makeButton(customRow, "+ Custom Plugin", 0, 0, 140, 26, function() openCustomEditor("plugin") end)
makeButton(customRow, "+ Custom Library", 150, 0, 140, 26, function() openCustomEditor("lib") end)
addSettingRow(customRow)

eventsTitleLabel = makeLabel(SettingsScroll, "Events (command or Lua code)", 0, 20)
addSettingRow(eventsTitleLabel)
for _, evName in ipairs({"onKilled", "onDied", "onSpawn", "onExecute", "onJoin", "onDamage", "onLeave"}) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 44)
	row.BackgroundTransparency = 1
	row.ZIndex = 11
	local evLbl = makeLabel(row, evName, 0, 16)
	evLbl.Position = UDim2.new(0, 0, 0, 0)
	eventLabels[evName] = evLbl
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 22)
	box.Position = UDim2.new(0, 0, 0, 18)
	box.BackgroundColor3 = THEMES.default.input
	box.TextColor3 = THEMES.default.text
	box.Font = CONFIG.Font
	box.TextSize = 12
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Text = STATES.events[evName] or ""
	box.PlaceholderText = "command or lua code"
	box.ClearTextOnFocus = false
	box.ZIndex = 12
	box.Parent = row
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 3)
	box.FocusLost:Connect(function()
		STATES.events[evName] = box.Text
		if saveConfig then pcall(saveConfig) end
	end)
	eventBoxes[evName] = box
	addSettingRow(row)
end

openCustomEditor = function(typ)
	local Editor = Instance.new("Frame")
	Editor.Size = UDim2.new(1, 0, 1, 0)
	Editor.BackgroundColor3 = THEMES[currentTheme].background
	Editor.BorderSizePixel = 0
	Editor.ZIndex = 30
	Editor.Parent = ConsoleFrame
	Instance.new("UICorner", Editor).CornerRadius = UDim.new(0, 6)

	local title = Instance.new("TextLabel", Editor)
	title.Size = UDim2.new(1, -20, 0, 30)
	title.Position = UDim2.new(0, 10, 0, 5)
	title.BackgroundTransparency = 1
	title.Text = "Create Custom " .. (typ == "plugin" and "Plugin" or "Library")
	title.TextColor3 = THEMES[currentTheme].text
	title.Font = CONFIG.Font
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 31

	local function field(placeholder, y, height)
		local box = Instance.new("TextBox", Editor)
		box.Size = UDim2.new(1, -20, 0, height or 26)
		box.Position = UDim2.new(0, 10, 0, y)
		box.BackgroundColor3 = THEMES[currentTheme].input
		box.TextColor3 = THEMES[currentTheme].text
		box.PlaceholderText = placeholder
		box.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
		box.Font = CONFIG.Font
		box.TextSize = 13
		box.Text = ""
		box.ClearTextOnFocus = false
		box.ZIndex = 31
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
		return box
	end

	local nameBox   = field("Name", 40)
	local authorBox = field("Author", 72)
	local descBox   = field("Description", 104)
	local imgBox    = field("Image Asset ID (optional)", 136)
	local codeBox   = field("Lua code", 168, 150)
	codeBox.TextYAlignment = Enum.TextYAlignment.Top
	codeBox.MultiLine = true
	authorBox.Text = LocalPlayer.Name

	local saveB = makeButton(Editor, "Save", 10, 0, 100, 26, function()
		local nm = nameBox.Text:match("^%s*(.-)%s*$")
		if nm == "" or codeBox.Text:match("^%s*$") then
			log("Name and Code required", "Error")
			return
		end
		local data = {
			name = nm,
			author = authorBox.Text:match("^%s*(.-)%s*$"),
			desc = descBox.Text,
			imageId = imgBox.Text:match("%d+") or "",
			isVerified = false,
			isSystem = false,
		}
		if data.author == "" then data.author = LocalPlayer.Name end
		if saveCustomItem(typ, data, codeBox.Text) then
			Editor:Destroy()
			if typ == "plugin" then
				if WorkshopFrame and WorkshopFrame.Visible then refreshWorkshop() end
			else
				if WorkshopFrame and WorkshopFrame.Visible and refreshLibsTab then refreshLibsTab() end
			end
		end
	end)
	saveB.Position = UDim2.new(0, 10, 1, -34)
	saveB.ZIndex = 31

	local cancelB = makeButton(Editor, "Cancel", 120, 0, 100, 26, function() Editor:Destroy() end)
	cancelB.Position = UDim2.new(0, 120, 1, -34)
	cancelB.ZIndex = 31
end

-- ============ PLUGIN API ============
local function makePluginAPI(pluginName)
	local api = {}
	api.pluginName = pluginName
	api.version = "1.0"
	api._myHooks = {}

	api.log = function(text, colorType)
		log("[" .. pluginName .. "] " .. tostring(text), colorType or "Output")
	end

	api.registerCommand = function(name, fn, aliases)
		if type(name) ~= "string" or type(fn) ~= "function" then return false, "bad args" end
		commands[name] = function(args)
			local ok, e = pcall(fn, args or {})
			if not ok then log("[" .. pluginName .. "] error in " .. name .. ": " .. tostring(e), "Error") end
		end
		pluginCommands[name] = pluginName
		if aliases then
			for _, a in ipairs(aliases) do
				commands[a] = commands[name]
				pluginCommands[a] = pluginName
			end
		end
		return true
	end

	api.unregisterCommand = function(name)
		if pluginCommands[name] == pluginName then
			commands[name] = nil
			pluginCommands[name] = nil
			return true
		end
		return false
	end

	api.runCommand = function(name, args)
		local f = commands[name]
		if not f then return false, "no such command" end
		local ok, e = pcall(f, args or {})
		if not ok then api.log("runCommand error: " .. tostring(e), "Error") end
		return ok
	end

	api.executeLua = executeLua
	api.getChar = getChar
	api.getPlayer = function() return LocalPlayer end
	api.setTheme = function(name) applyTheme(name); if saveConfig then pcall(saveConfig) end end
	api.setSetting = function(key, value)
		local data = loadedPlugins[pluginName]
		if not data then return false end
		data.settings = data.settings or {}
		data.settings[tostring(key)] = value
		if saveConfig then pcall(saveConfig) end
		return true
	end
	api.getSetting = function(key, default)
		local data = loadedPlugins[pluginName]
		if not data or not data.settings then return default end
		local v = data.settings[tostring(key)]
		return v ~= nil and v or default
	end
	api.requireLib = function(libId)
		if loadedLibs[libId] then return loadedLibs[libId].api or loadedLibs[libId] end
		local ok = loadLibrary(libId)
		if ok and loadedLibs[libId] then return loadedLibs[libId].api or loadedLibs[libId] end
		return nil
	end
	api.hookEvent = function(evName, fn)
		if type(fn) ~= "function" then return false end
		pluginEventHooks[evName] = pluginEventHooks[evName] or {}
		table.insert(pluginEventHooks[evName], fn)
		table.insert(api._myHooks, { evName = evName, fn = fn })
		return true
	end
	api.ui = {
		screenGui = ScreenGui, consoleFrame = ConsoleFrame, consoleCorner = consoleCorner,
		header = Header, headerCorner = headerCorner, title = Title, logFrame = LogFrame,
		inputFrame = InputFrame, commandBox = CommandBox, settingsFrame = SettingsFrame,
		workshopFrame = WorkshopFrame, stroke = stroke, bgImage = bgImage, getIcon = getIcon, getThumb = getThumb,
	}
	return api
end

-- ============ LOAD / UNLOAD PLUGIN ============
loadPlugin = function(pluginName)
	pluginName = tostring(pluginName or ""):gsub("%.xconr$", ""):match("^%s*(.-)%s*$")
	if pluginName == "" then return false end
	local norm = normName(pluginName)

	for _, p in ipairs(WORKSHOP_PLUGINS) do
		if normName(p.name) == norm then
			pluginName = p.name
			break
		end
	end

	for existing in pairs(loadedPlugins) do
		if normName(existing) == norm then
			log("Plugin already loaded: " .. existing, "Info")
			return false
		end
	end

	local api = makePluginAPI(pluginName)

	local builtinMeta = runBuiltinPlugin(pluginName, api)
	if builtinMeta then
		loadedPlugins[pluginName] = { meta = builtinMeta, api = api, settings = {} }
		if pendingPluginSettings[pluginName] then
			for k, v in pairs(pendingPluginSettings[pluginName]) do loadedPlugins[pluginName].settings[k] = v end
			pendingPluginSettings[pluginName] = nil
		end
		log("Plugin loaded: " .. pluginName .. " v" .. tostring(builtinMeta.version or "1.0"), "Success")
		return true
	end

	local source = nil
	local customLua = CUSTOM_PLUGINS_DIR .. "/" .. slugify(pluginName) .. ".lua"
	if isfile and isfile(customLua) then
		local ok, raw = pcall(readfile, customLua)
		if ok and raw then source = raw end
	end
	if not source then
		local path = "workspace/" .. pluginName .. PLUGIN_EXT
		if isfile and isfile(path) then
			local ok, raw = pcall(readfile, path)
			if ok and raw then source = raw end
		end
	end
	if not source then
		log("Plugin not found: " .. pluginName, "Error")
		return false
	end

	local chunk, err = loadstring(source, "=" .. pluginName)
	if not chunk then
		log("Compile error in " .. pluginName .. ": " .. tostring(err), "Error")
		return false
	end
	local ok2, result = pcall(chunk, api)
	if not ok2 then
		log("Runtime error in " .. pluginName .. ": " .. tostring(result), "Error")
		return false
	end

	local meta = (type(result) == "table") and result or {}
	loadedPlugins[pluginName] = { meta = meta, api = api, settings = {} }
	log("Plugin loaded: " .. pluginName .. (meta.version and (" v" .. tostring(meta.version)) or ""), "Success")
	return true
end

unloadPlugin = function(pluginName, skipBackup)
	pluginName = tostring(pluginName or ""):gsub("%.xconr$", ""):match("^%s*(.-)%s*$")
	local norm = normName(pluginName)
	local realKey = nil
	for k in pairs(loadedPlugins) do
		if normName(k) == norm then realKey = k; break end
	end
	if not realKey then
		log("Plugin not loaded: " .. pluginName, "Error")
		return false
	end
	local data = loadedPlugins[realKey]
	for cmdName, owner in pairs(pluginCommands) do
		if owner == realKey then
			commands[cmdName] = nil
			pluginCommands[cmdName] = nil
		end
	end
	if data.meta and type(data.meta.onUnload) == "function" then
		pcall(data.meta.onUnload, data.api)
	end
	for _, h in ipairs(data.api._myHooks or {}) do
		local list = pluginEventHooks[h.evName]
		if list then
			for i = #list, 1, -1 do
				if list[i] == h.fn then table.remove(list, i) end
			end
		end
	end
	loadedPlugins[realKey] = nil
	if not skipBackup then table.insert(backupPlugins, realKey) end
	log("Plugin unloaded: " .. realKey, "Info")
	return true
end

listPlugins = function()
	local lines = {}
	for name, data in pairs(loadedPlugins) do
		table.insert(lines, "  " .. name .. " v" .. tostring((data.meta and data.meta.version) or "1.0"))
	end
	if #lines == 0 then
		log("No plugins loaded. Available: Xcode, LegacyConsole", "Info")
		return
	end
	log("Loaded plugins:", "Info")
	for _, line in ipairs(lines) do log(line, "Default") end
end

local function runEvent(name, ...)
	if pluginEventHooks[name] then
		for _, fn in ipairs(pluginEventHooks[name]) do pcall(fn, name, ...) end
	end
	local code = STATES.events[name]
	if not code or code == "" then return end
	local args = {}
	for w in code:gmatch("%S+") do table.insert(args, w) end
	if #args > 0 then
		local cmdName = args[1]:lower()
		table.remove(args, 1)
		local f = commands[cmdName]
		if f then
			local ok, e = pcall(f, args)
			if not ok then log("Event " .. name .. " error: " .. tostring(e), "Error") end
			return
		end
	end
	pcall(executeLua, code)
end

-- ============ SPEED / VELOCITY ============
local function captureOriginalSpeed()
	local _, hum = getChar()
	if hum and not speedCaptured then
		originalWalkSpeed = hum.WalkSpeed
		speedCaptured = true
	end
end

local function setVelocityActive(active)
	if active then
		if STATES.velocityActive then return end
		local char, hum = getChar()
		if not char or not hum then log("No character", "Error"); return end
		STATES.velocityActive = true
		STATES.velocitySpeedBackup = hum.WalkSpeed
		hum.WalkSpeed = 1
		STATES.velocityCollideBackup = {}
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then STATES.velocityCollideBackup[p] = p.CanCollide; p.CanCollide = false end
		end
		if STATES.velocityConn then STATES.velocityConn:Disconnect() end
		STATES.velocityConn = RunService.Stepped:Connect(function()
			local c, h = getChar()
			if not c or not h then return end
			h.WalkSpeed = 1
			for _, p in ipairs(c:GetDescendants()) do
				if p:IsA("BasePart") then p.CanCollide = false end
			end
		end)
		log("velocity: on", "Success")
	else
		if not STATES.velocityActive then return end
		STATES.velocityActive = false
		if STATES.velocityConn then STATES.velocityConn:Disconnect(); STATES.velocityConn = nil end
		local char, hum = getChar()
		if hum and STATES.velocitySpeedBackup then hum.WalkSpeed = STATES.velocitySpeedBackup end
		STATES.velocitySpeedBackup = nil
		if char and STATES.velocityCollideBackup then
			for p, state in pairs(STATES.velocityCollideBackup) do
				if p and p.Parent then pcall(function() p.CanCollide = state end) end
			end
			STATES.velocityCollideBackup = nil
		end
		log("velocity: off", "Info")
	end
end

-- ============ BIND ============
local function resolveKey(name)
	name = name:upper()
	local ok, kc = pcall(function() return Enum.KeyCode[name] end)
	return ok and kc or nil
end
local HOLD_COMMANDS = { velocity = true }

setupBind = function(keyName, cmdStr)
	local key = resolveKey(keyName)
	if not key then return false end
	binds[keyName] = cmdStr
	local parts = {}
	for w in cmdStr:gmatch("%S+") do table.insert(parts, w) end
	local cmdName = parts[1] and parts[1]:lower()
	local isHold = cmdName and HOLD_COMMANDS[cmdName]
	local old = bindConns[keyName]
	if old then
		if type(old) == "table" then
			for _, c in ipairs(old) do if c then c:Disconnect() end end
		else
			old:Disconnect()
		end
	end

	local beginConn = UIS.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == key then
			log("> " .. cmdStr, "Echo")
			if isHold and cmdName == "velocity" then
				setVelocityActive(true)
			else
				local aa = {}
				for w in cmdStr:gmatch("%S+") do table.insert(aa, w) end
				local cmd = aa[1] and aa[1]:lower()
				table.remove(aa, 1)
				runEvent("onExecute")
				local f = cmd and commands[cmd]
				if f then pcall(f, aa) else executeLua(cmdStr) end
			end
		end
	end)
	local endConn = nil
	if isHold then
		endConn = UIS.InputEnded:Connect(function(input)
			if input.KeyCode == key and cmdName == "velocity" then setVelocityActive(false) end
		end)
	end
	bindConns[keyName] = { beginConn, endConn }
	return true
end

SettingsBtn.MouseButton1Click:Connect(function()
	openSettings()
end)

-- ============ HELP COMMAND (ALL COMMANDS + AVAILABLE PLUGIN COMMANDS) ============
commands["help"] = function()
	local coreList = {}
	for cmdName in pairs(commands) do
		if not pluginCommands[cmdName] then
			table.insert(coreList, cmdName)
		end
	end
	table.sort(coreList)

	log("=== ALL CONSOLE COMMANDS (" .. tostring(#coreList) .. ") ===", "Info")
	for i = 1, #coreList, 6 do
		local row = {}
		for j = i, math.min(i + 5, #coreList) do
			table.insert(row, coreList[j])
		end
		log("  " .. table.concat(row, " | "), "Default")
	end

	log("=== SYSTEM PREFIXES ===", "Info")
	log("  pl.list | pl.<name>.load | pl.<name>.unload | pl.<name>.reload | pl.<name>.info", "Default")
	log("  lib.list | lib.<id>.load | lib.<id>.unload | lib.<id>.reload", "Default")

	log("=== AVAILABLE PLUGIN COMMANDS ===", "Info")
	for _, p in ipairs(WORKSHOP_PLUGINS) do
		local status = loadedPlugins[p.name] and "[LOADED]" or "[READY]"
		log("  " .. p.name .. " " .. status .. ": " .. table.concat(p.commandsList or {}, " | "), "Success")
	end

	local extra = {}
	for cmdName, owner in pairs(pluginCommands) do
		if owner ~= "Xcode" and owner ~= "LegacyConsole" then
			table.insert(extra, cmdName .. " (" .. owner .. ")")
		end
	end
	if #extra > 0 then
		table.sort(extra)
		log("  Custom plugin cmds: " .. table.concat(extra, " | "), "Success")
	end
end

commands["settings"] = function() openSettings() end
commands["workshop"] = function() openWorkshop() end
commands["unload"] = function()
	log("Console unloaded", "Success")
	if logConnection then logConnection:Disconnect(); logConnection = nil end
	ScreenGui:Destroy()
end
commands["exit"] = commands["unload"]

commands["asset"] = function(args)
	local sub = (args[1] or ""):lower()
	if sub == "image" then
		useFallbackText = false
		applyFallback()
		if saveConfig then pcall(saveConfig) end
		log("Asset mode: image", "Success")
	elseif sub == "default" then
		useFallbackText = true
		applyFallback()
		if saveConfig then pcall(saveConfig) end
		log("Asset mode: default", "Success")
	else
		log("Usage: asset <image|default>", "Error")
	end
end

commands["font"] = function(args)
	local fname = args[1]
	local fsize = tonumber(args[2])
	if not fname then
		local names = {}
		for _, f in ipairs(FONT_OPTIONS) do table.insert(names, f.name) end
		log("Usage: font <name> [size] | Available: " .. table.concat(names, ", "), "Info")
		return
	end
	applyFontSettings(fname, fsize or currentFontSize)
	if saveConfig then pcall(saveConfig) end
	log("Font updated: " .. currentFontName .. " (" .. currentFontSize .. "px)", "Success")
end

commands["settings.save"] = function() saveConfig(); log("Config saved", "Success") end
commands["settings.load"] = function() loadConfig() end
commands["settings.reset"] = function()
	if isfile and isfile(CONFIG_FILE) then
		pcall(delfile, CONFIG_FILE)
		log("Config reset. Reload console to apply.", "Success")
	else
		log("No config file", "Error")
	end
end
commands["settings.list"] = function()
	local plCount, lbCount = 0, 0
	for _ in pairs(loadedPlugins) do plCount += 1 end
	for _ in pairs(loadedLibs) do lbCount += 1 end
	log("=== Config ===", "Info")
	log("  Theme: " .. currentTheme .. " | Font: " .. currentFontName .. " (" .. currentFontSize .. "px)", "Default")
	log("  Asset: " .. (useFallbackText and "default" or "image") .. " | Device: " .. currentDevice, "Default")
	log("  Plugins loaded: " .. plCount .. " | Libs loaded: " .. lbCount, "Default")
end

commands["custom.plugin.new"] = function() openCustomEditor("plugin") end
commands["custom.lib.new"]    = function() openCustomEditor("lib") end
commands["custom.plugin.delete"] = function(args)
	local name = table.concat(args, " ")
	if name == "" then log("Usage: custom.plugin.delete <name>", "Error"); return end
	deleteCustomItem("plugin", name)
	if saveConfig then pcall(saveConfig) end
	if WorkshopFrame and WorkshopFrame.Visible then refreshWorkshop() end
end
commands["custom.lib.delete"] = function(args)
	local name = table.concat(args, " ")
	if name == "" then log("Usage: custom.lib.delete <name>", "Error"); return end
	deleteCustomItem("lib", name)
	if saveConfig then pcall(saveConfig) end
	if WorkshopFrame and WorkshopFrame.Visible and refreshLibsTab then refreshLibsTab() end
end

commands["theme"] = function(args)
	local name = args[1]
	if not name then log("Usage: theme <default|winter|halloween>", "Error"); return end
	name = name:lower()
	if name == "secret" or name == "code" then name = SECRET end
	if THEMES[name] then
		if (name == SECRET or name == "win10" or name == "custom") and not premiumEnabled then
			log("premium required", "Error")
			return
		end
		applyTheme(name)
		refreshThemeButtons()
		log("Theme set: " .. name, "Success")
		if saveConfig then pcall(saveConfig) end
	else
		log("Unknown theme: " .. name, "Error")
	end
end

commands["device"] = function(args)
	local name = args[1]
	if not name then log("Usage: device <pc|phone>", "Error"); return end
	name = name:lower()
	if name == "pc" then currentDevice = "PC"
	elseif name == "phone" then currentDevice = "Phone"
	else log("Unknown device", "Error"); return end
	if not isLoading then
		if currentDevice == "PC" then
			PhoneIconBtn.Visible = false
			consoleHidden = false
			ConsoleFrame.Visible = true
		elseif consoleHidden then
			ConsoleFrame.Visible = false
			PhoneIconBtn.Visible = true
		end
	end
	log("Device set: " .. name, "Success")
	if saveConfig then pcall(saveConfig) end
end

commands["filter"] = function(args)
	local ft = args[1] and args[1]:lower()
	local state = args[2] and args[2]:lower()
	if not ft then log("Usage: filter <print|warn|error|success|echo> [on|off]", "Error"); return end
	local val
	if state == nil then
		if ft == "print" then showPrint = not showPrint; val = showPrint
		elseif ft == "warn" then showWarn = not showWarn; val = showWarn
		elseif ft == "error" then showError = not showError; val = showError
		elseif ft == "success" then showSuccess = not showSuccess; val = showSuccess
		elseif ft == "echo" then showEcho = not showEcho; val = showEcho
		else log("Unknown filter", "Error"); return end
	else
		val = (state == "on" or state == "1" or state == "true")
		if ft == "print" then showPrint = val
		elseif ft == "warn" then showWarn = val
		elseif ft == "error" then showError = val
		elseif ft == "success" then showSuccess = val
		elseif ft == "echo" then showEcho = val
		else log("Unknown filter", "Error"); return end
	end
	local function ub(btn, isOn) if btn then btn.ImageColor3 = isOn and Color3.new(1,1,1) or Color3.fromRGB(95,95,95) end end
	ub(filterPrintBtn, showPrint); ub(filterWarnBtn, showWarn); ub(filterErrorBtn, showError); ub(filterSuccessBtn, showSuccess); ub(filterEchoBtn, showEcho)
	log(string.format("Filter %s: %s", ft, val and "on" or "off"), "Success")
	if saveConfig then pcall(saveConfig) end
end

commands["premium"] = function(args)
	local v = args[1]
	if v == "1" then
		premiumEnabled = true; secretBtn.Visible = true; win10Btn.Visible = true; bgRow.Visible = true
		log("Premium enabled.", "Success")
		if saveConfig then pcall(saveConfig) end
	elseif v == "0" then
		premiumEnabled = false; secretBtn.Visible = false; win10Btn.Visible = false; bgRow.Visible = false
		log("Premium disabled", "Info")
		if saveConfig then pcall(saveConfig) end
	else
		log("Usage: premium <0|1>", "Error")
	end
end

-- ============ MOVEMENT & UTILITY COMMANDS ============
local flyBV, flyBG
local function toggleFly(on)
	if on == STATES.flying then return end
	STATES.flying = on
	if STATES.flyConn then STATES.flyConn:Disconnect(); STATES.flyConn = nil end
	if flyBV then flyBV:Destroy(); flyBV = nil end
	if flyBG then flyBG:Destroy(); flyBG = nil end
	if on then
		local _, _, hrp = getChar()
		if not hrp then log("No character", "Error"); STATES.flying = false; return end
		flyBV = Instance.new("BodyVelocity"); flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5); flyBV.Velocity = Vector3.zero; flyBV.Parent = hrp
		flyBG = Instance.new("BodyGyro"); flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5); flyBG.P = 2000; flyBG.Parent = hrp
		STATES.flyConn = RunService.RenderStepped:Connect(function()
			local _, _, root = getChar()
			if not root or not flyBV or not flyBV.Parent then return end
			local cam = Workspace.CurrentCamera
			local move = Vector3.zero
			if UIS:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
			if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end
			flyBV.Velocity = move * 50
			flyBG.CFrame = cam.CFrame
		end)
	end
end

local function toggleNoclip(on)
	STATES.noclip = on
	if STATES.noclipConn then STATES.noclipConn:Disconnect(); STATES.noclipConn = nil end
	if on then
		STATES.noclipConn = RunService.Stepped:Connect(function()
			local char = LocalPlayer.Character
			if not char then return end
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end)
	else
		local char = LocalPlayer.Character
		if char then
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") then p.CanCollide = true end
			end
		end
	end
end

local espHighlights = {}
local function toggleESP(on)
	STATES.esp = on
	for _, h in pairs(espHighlights) do if h and h.Parent then h:Destroy() end end
	espHighlights = {}
	if on then
		local function addESP(plr)
			if plr == LocalPlayer then return end
			local function bind(char)
				if espHighlights[plr] and espHighlights[plr].Parent then return end
				local hl = Instance.new("Highlight")
				hl.FillColor = Color3.fromRGB(255, 0, 0)
				hl.OutlineColor = Color3.fromRGB(255, 255, 255)
				hl.FillTransparency = 0.5
				hl.OutlineTransparency = 0
				hl.Adornee = char
				hl.Parent = char
				espHighlights[plr] = hl
			end
			plr.CharacterAdded:Connect(bind)
			if plr.Character then bind(plr.Character) end
		end
		for _, p in ipairs(Players:GetPlayers()) do addESP(p) end
		if not STATES.espConn then STATES.espConn = Players.PlayerAdded:Connect(addESP) end
	elseif STATES.espConn then
		STATES.espConn:Disconnect(); STATES.espConn = nil
	end
end

local function toggleFullbright(on)
	if on then
		if not STATES.fbBackup then
			STATES.fbBackup = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows }
		end
		Lighting.Ambient = Color3.fromRGB(255, 255, 255)
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		Lighting.Brightness = 3
		Lighting.ClockTime = 12
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 1e6
		STATES.fullbright = true
	else
		if STATES.fbBackup then
			Lighting.Ambient = STATES.fbBackup.Ambient
			Lighting.OutdoorAmbient = STATES.fbBackup.OutdoorAmbient
			Lighting.Brightness = STATES.fbBackup.Brightness
			Lighting.ClockTime = STATES.fbBackup.ClockTime
			Lighting.FogEnd = STATES.fbBackup.FogEnd
			Lighting.GlobalShadows = STATES.fbBackup.GlobalShadows
			STATES.fbBackup = nil
		end
		STATES.fullbright = false
	end
end

local function toggleNofog(on)
	if on then
		if not STATES.fogBackup then STATES.fogBackup = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart } end
		Lighting.FogEnd = 1e6; Lighting.FogStart = 0; STATES.nofog = true
	else
		if STATES.fogBackup then Lighting.FogEnd = STATES.fogBackup.FogEnd; Lighting.FogStart = STATES.fogBackup.FogStart; STATES.fogBackup = nil end
		STATES.nofog = false
	end
end

commands["fly"]      = function() toggleFly(true); log("Fly enabled", "Success") end
commands["unfly"]    = function() toggleFly(false); log("Fly disabled", "Success") end
commands["noclip"]   = function() toggleNoclip(true); log("Noclip enabled", "Success") end
commands["clip"]     = function() toggleNoclip(false); log("Noclip disabled", "Success") end
commands["esp"]      = function() toggleESP(true); log("ESP enabled", "Success") end
commands["unesp"]    = function() toggleESP(false); log("ESP disabled", "Success") end
commands["fb"]       = function() toggleFullbright(true); log("Fullbright enabled", "Success") end
commands["unfb"]     = function() toggleFullbright(false); log("Fullbright disabled", "Success") end
commands["nofog"]    = function() toggleNofog(true); log("NoFog enabled", "Success") end
commands["fog"]      = function() toggleNofog(false); log("Fog restored", "Success") end
commands["sit"]      = function() local _, hum = getChar(); if hum then hum.Sit = true; log("Sitting...", "Success") end end
commands["ws"]       = function(args) local v = tonumber(args[1]); if not v then log("Usage: ws <value>", "Error"); return end; local _, hum = getChar(); if hum then hum.WalkSpeed = v; log("WalkSpeed set to " .. v, "Success") end end
commands["jp"]       = function(args) local v = tonumber(args[1]); if not v then log("Usage: jp <value>", "Error"); return end; local _, hum = getChar(); if hum then hum.UseJumpPower = true; hum.JumpPower = v; log("JumpPower set to " .. v, "Success") end end
commands["tppos"]    = function(args) local x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3]); if not (x and y and z) then log("Usage: tppos x y z", "Error"); return end; local _, _, hrp = getChar(); if hrp then hrp.CFrame = CFrame.new(x, y, z); log("Teleported to position", "Success") end end
commands["xyz"]      = function() local _, _, hrp = getChar(); if hrp then log(string.format("X=%.2f Y=%.2f Z=%.2f", hrp.Position.X, hrp.Position.Y, hrp.Position.Z), "Success") end end
commands["copypos"]  = function(args)
	local target = LocalPlayer
	if args[1] then
		local q = args[1]:lower()
		for _, p in ipairs(Players:GetPlayers()) do if p.Name:lower() == q or p.DisplayName:lower() == q then target = p; break end end
	end
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if hrp then log(string.format("Pos of %s: %.1f, %.1f, %.1f", target.Name, hrp.Position.X, hrp.Position.Y, hrp.Position.Z), "Success")
	else log("Player not found", "Error") end
end
commands["bind"] = function(args)
	if currentDevice == "Phone" then log("no access", "Error"); return end
	if #args < 1 then log("Usage: bind <key> <cmd> | bind list | bind clear", "Error"); return end
	local sub = args[1]:lower()
	if sub == "list" then
		log("Active binds:", "Info")
		local any = false
		for k, v in pairs(binds) do log("  " .. k .. " -> " .. v, "Default"); any = true end
		if not any then log("No active binds", "Info") end
		return
	elseif sub == "clear" then
		for _, c in pairs(bindConns) do
			if type(c) == "table" then for _, cc in ipairs(c) do if cc then cc:Disconnect() end end else c:Disconnect() end
		end
		binds = {}; bindConns = {}; log("All binds cleared", "Success")
		if saveConfig then pcall(saveConfig) end
		return
	end
	if #args < 2 then log("Usage: bind <key> <cmd>", "Error"); return end
	local cmdStr = table.concat(args, " ", 2)
	if not setupBind(args[1], cmdStr) then log("Unknown key: " .. args[1], "Error"); return end
	log(string.format("Bound [%s] -> %s", args[1]:upper(), cmdStr), "Success")
	if saveConfig then pcall(saveConfig) end
end
commands["velocity"] = function()
	if currentDevice == "PC" then log("Use: bind <key> velocity", "Error"); return end
	setVelocityActive(not STATES.velocityActive)
end
commands["serverinfo"] = function()
	log("Server info:", "Info")
	log("  PlaceId: " .. tostring(game.PlaceId), "Default")
	log("  JobId: " .. tostring(game.JobId), "Default")
	log("  Players: " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers, "Default")
	log("  Creator: " .. game.CreatorId .. " (" .. tostring(game.CreatorType) .. ")", "Default")
end
commands["info"] = commands["serverinfo"]
commands["creatorid"] = function() log("Creator ID: " .. tostring(game.CreatorId), "Success") end
commands["summon"] = function(args)
	local shape = (args[1] or "part"):lower()
	local map = { part=Enum.PartType.Block, block=Enum.PartType.Block, sphere=Enum.PartType.Ball, ball=Enum.PartType.Ball, cylinder=Enum.PartType.Cylinder, wedge=Enum.PartType.Wedge }
	local pt = map[shape]
	if not pt then log("Usage: summon <part|sphere|cylinder|wedge>", "Error"); return end
	local p = Instance.new("Part")
	p.Shape = pt; p.Size = Vector3.new(4, 4, 4)
	p.Position = LocalPlayer:GetMouse().Hit.Position + Vector3.new(0, 5, 0)
	p.Parent = Workspace
	log("Spawned " .. shape, "Success")
end
commands["clear"] = function()
	for _, c in ipairs(LogFrame:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	log("Log cleared", "Info")
end
commands["kickme"] = function(args) LocalPlayer:Kick(#args > 0 and table.concat(args, " ") or "No reason") end

local function tpToPlayer(args)
	if #args < 1 then
		log("Online players:", "Info")
		for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then log("  " .. p.Name, "Default") end end
		return
	end
	local q = table.concat(args, " "):lower()
	local target
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and (p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true)) then target = p; break end
	end
	if not target then log("Player not found", "Error"); return end
	local thrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	local _, _, myhrp = getChar()
	if thrp and myhrp then
		myhrp.CFrame = thrp.CFrame * CFrame.new(0, 2, 3)
		log("Teleported to " .. target.Name, "Success")
	end
end
commands["tp"] = tpToPlayer
commands["to"] = tpToPlayer
commands["goto"] = tpToPlayer

-- ============ HIDE / SHOW ============
local function setConsoleHidden(hidden)
	if isLoading then return end
	consoleHidden = hidden
	if currentDevice == "Phone" then
		ConsoleFrame.Visible = not hidden
		PhoneIconBtn.Visible = hidden
	else
		ConsoleFrame.Visible = not hidden
		PhoneIconBtn.Visible = false
	end
end
HideBtn.MouseButton1Click:Connect(function() setConsoleHidden(true) end)

UIS.InputBegan:Connect(function(input, gp)
	if input.KeyCode == Enum.KeyCode.RightControl then
		setConsoleHidden(not consoleHidden)
	end
	if UIS:GetFocusedTextBox() == CommandBox then
		if input.KeyCode == Enum.KeyCode.Up and #commandHistory > 0 then
			historyIndex = math.max(1, historyIndex - 1)
			CommandBox.Text = commandHistory[historyIndex]
			CommandBox.CursorPosition = #CommandBox.Text + 1
		elseif input.KeyCode == Enum.KeyCode.Down and #commandHistory > 0 then
			historyIndex = math.min(#commandHistory + 1, historyIndex + 1)
			CommandBox.Text = historyIndex <= #commandHistory and commandHistory[historyIndex] or ""
			CommandBox.CursorPosition = #CommandBox.Text + 1
		end
	end
end)

-- ============ COMMAND PARSER ============
local function handleCommand(text)
	local args = {}
	for w in text:gmatch("%S+") do table.insert(args, w) end
	if #args == 0 then return end
	local cmdName = args[1]:lower()
	table.remove(args, 1)
	log("> " .. text, "Echo")
	runEvent("onCommand", text)
	runEvent("onExecute")

	local handled = false
	local lc = cmdName

	if lc:match("^pl%..+%.info$") or lc:match("^pl%..+%.help$") then
		local name = lc:match("^pl%.(.+)%.[%a]+$")
		local p
		for _, pl in ipairs(WORKSHOP_PLUGINS) do if normName(pl.name) == normName(name) then p = pl; break end end
		if p then
			log("=== " .. p.name .. " ===", "Info")
			log("Author: " .. p.author, "Default")
			log("Desc: " .. p.desc, "Default")
			log("Commands: " .. table.concat(p.commandsList or {}, " | "), "Default")
		else
			log("Plugin info not found", "Error")
		end
		handled = true
	end

	if not handled and (lc == "pl" or lc == "pl.list") then
		listPlugins()
		handled = true
	elseif not handled and lc:sub(1, 3) == "pl." then
		local name, action = lc:match("^pl%.(.+)%.([%w_]+)$")
		if name and action then
			if action == "load" then loadPlugin(name)
			elseif action == "unload" then unloadPlugin(name)
			elseif action == "reload" then unloadPlugin(name, true); loadPlugin(name)
			else log("Unknown plugin action: " .. action, "Error") end
			if saveConfig then pcall(saveConfig) end
			if WorkshopFrame.Visible then refreshWorkshop() end
			handled = true
		end
	end

	if not handled and (lc == "lib" or lc == "lib.list") then
		listLibs()
		handled = true
	elseif not handled and lc:sub(1, 4) == "lib." then
		local name, action = lc:match("^lib%.(.+)%.([%w_]+)$")
		if name and action then
			if action == "load" then loadLibrary(name)
			elseif action == "unload" then unloadLibrary(name)
			elseif action == "reload" then unloadLibrary(name, true); loadLibrary(name)
			else log("Unknown library action: " .. action, "Error") end
			if saveConfig then pcall(saveConfig) end
			handled = true
		end
	end

	if not handled then
		local f = commands[cmdName]
		if f then
			local ok, e = pcall(f, args)
			if not ok then log("Error: " .. tostring(e), "Error") end
		else
			executeLua(text)
		end
	end
end

CommandBox.FocusLost:Connect(function(enterPressed)
	if not enterPressed then return end
	local text = CommandBox.Text
	if text == "" then return end
	CommandBox.Text = ""
	if #commandHistory == 0 or commandHistory[#commandHistory] ~= text then
		table.insert(commandHistory, text)
		if #commandHistory > CONFIG.MaxHistory then table.remove(commandHistory, 1) end
	end
	historyIndex = #commandHistory + 1
	handleCommand(text)
end)

-- ============ RESIZE ============
local resizing, startSize, startMouse = false, nil, nil
ResizeHandle.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		resizing = true
		startSize = ConsoleFrame.AbsoluteSize
		startMouse = input.Position
	end
end)
UIS.InputChanged:Connect(function(input)
	if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
		local d = input.Position - startMouse
		ConsoleFrame.Size = UDim2.new(0, math.max(360, startSize.X + d.X), 0, math.max(200, startSize.Y + d.Y))
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
end)

CloseBtn.MouseButton1Click:Connect(function()
	if logConnection then logConnection:Disconnect(); logConnection = nil end
	ScreenGui:Destroy()
end)

-- ============ LOADING SCREEN (CONSOLE APPEARS ONLY AFTER LOADING COMPLETES!) ============
local LoadingCard = Instance.new("Frame")
LoadingCard.Size = UDim2.new(0, 320, 0, 190)
LoadingCard.Position = UDim2.new(0.5, -160, 0.5, -95)
LoadingCard.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
LoadingCard.BackgroundTransparency = 0.06
LoadingCard.BorderSizePixel = 0
LoadingCard.ZIndex = 100
LoadingCard.Parent = ScreenGui
Instance.new("UICorner", LoadingCard).CornerRadius = UDim.new(0, 10)

local loadStroke = Instance.new("UIStroke", LoadingCard)
loadStroke.Color = Color3.fromRGB(255, 255, 255)
loadStroke.Thickness = 1.2
loadStroke.Transparency = 0.8

local loadTitle = Instance.new("TextLabel", LoadingCard)
loadTitle.Size = UDim2.new(1, 0, 0, 36)
loadTitle.Position = UDim2.new(0, 0, 0, 22)
loadTitle.BackgroundTransparency = 1
loadTitle.Text = "XCONSOLE"
loadTitle.Font = Enum.Font.Code
loadTitle.TextSize = 28
loadTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
loadTitle.TextTransparency = 1
loadTitle.ZIndex = 101

local loadSubtitle = Instance.new("TextLabel", LoadingCard)
loadSubtitle.Size = UDim2.new(1, 0, 0, 20)
loadSubtitle.Position = UDim2.new(0, 0, 0, 62)
loadSubtitle.BackgroundTransparency = 1
loadSubtitle.Text = "initializing..."
loadSubtitle.Font = Enum.Font.Code
loadSubtitle.TextSize = 15
loadSubtitle.TextColor3 = Color3.fromRGB(180, 180, 180)
loadSubtitle.TextTransparency = 1
loadSubtitle.ZIndex = 101

local loadVersion = Instance.new("TextLabel", LoadingCard)
loadVersion.Size = UDim2.new(1, 0, 0, 18)
loadVersion.Position = UDim2.new(0, 0, 0, 86)
loadVersion.BackgroundTransparency = 1
loadVersion.Text = "v 3.1.0"
loadVersion.Font = Enum.Font.Code
loadVersion.TextSize = 13
loadVersion.TextColor3 = Color3.fromRGB(120, 120, 120)
loadVersion.TextTransparency = 1
loadVersion.ZIndex = 101

local loadBarBg = Instance.new("Frame", LoadingCard)
loadBarBg.Size = UDim2.new(0, 240, 0, 4)
loadBarBg.Position = UDim2.new(0.5, -120, 0, 132)
loadBarBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
loadBarBg.BackgroundTransparency = 1
loadBarBg.BorderSizePixel = 0
loadBarBg.ZIndex = 101
Instance.new("UICorner", loadBarBg).CornerRadius = UDim.new(1, 0)

local loadBarFill = Instance.new("Frame", loadBarBg)
loadBarFill.Size = UDim2.new(0, 0, 1, 0)
loadBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
loadBarFill.BackgroundTransparency = 1
loadBarFill.BorderSizePixel = 0
loadBarFill.ZIndex = 102
Instance.new("UICorner", loadBarFill).CornerRadius = UDim.new(1, 0)

task.spawn(function()
	local tInfo = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(loadTitle, tInfo, { TextTransparency = 0 }):Play()
	task.wait(0.15)
	TweenService:Create(loadSubtitle, tInfo, { TextTransparency = 0 }):Play()
	task.wait(0.10)
	TweenService:Create(loadVersion, tInfo, { TextTransparency = 0 }):Play()
	task.wait(0.10)
	TweenService:Create(loadBarBg, tInfo, { BackgroundTransparency = 0.5 }):Play()
	TweenService:Create(loadBarFill, tInfo, { BackgroundTransparency = 0 }):Play()

	local function setProgress(pct, msg)
		if msg then loadSubtitle.Text = msg end
		TweenService:Create(loadBarFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
	end

	setProgress(0.15, "waiting for game...")
	local t0 = tick()
	while not game:IsLoaded() and tick() - t0 < 8 do task.wait(0.05) end

	setProgress(0.40, "waiting for player...")
	local t1 = tick()
	while (not LocalPlayer or not LocalPlayer.Character) and tick() - t1 < 5 do task.wait(0.05) end

	setProgress(0.65, "loading config & adaptive UI...")
	local isPhone = UIS.TouchEnabled and not UIS.KeyboardEnabled
	currentDevice = isPhone and "Phone" or "PC"
	if isPhone then
		ConsoleFrame.Size = UDim2.new(1, -20, 1, -40)
		ConsoleFrame.Position = UDim2.new(0, 10, 0, 30)
	end
	if isfile then pcall(loadConfig) end
	applyFontSettings(currentFontName, currentFontSize)
	applyFallback()

	setProgress(0.85, "finalizing...")
	if LocalPlayer.Character then
		pcall(function() LocalPlayer.Character:WaitForChild("Humanoid", 2) end)
	end
	captureOriginalSpeed()
	task.wait(0.25)

	setProgress(1.00, "ready")
	task.wait(0.30)

	local fadeInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(LoadingCard, fadeInfo, { BackgroundTransparency = 1, Position = LoadingCard.Position - UDim2.new(0, 0, 0, 14) }):Play()
	TweenService:Create(loadStroke, fadeInfo, { Transparency = 1 }):Play()
	TweenService:Create(loadTitle, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(loadSubtitle, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(loadVersion, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(loadBarBg, fadeInfo, { BackgroundTransparency = 1 }):Play()
	local lastFade = TweenService:Create(loadBarFill, fadeInfo, { BackgroundTransparency = 1 })
	lastFade:Play()
	lastFade.Completed:Wait()
	LoadingCard:Destroy()

	isLoading = false
	ConsoleFrame.Visible = true
	log("=== XCONSOLE READY (type 'help' for all commands) ===", "Success", true)
end)

game:BindToClose(function()
	if saveConfig then pcall(saveConfig) end
end)
'''

# Check Lua block balance properly (ignoring strings and comments, and handling single-line `if ... then ... end`)
def verify_lua(code):
    lines = code.splitlines()
    stack = []
    for lineno, line in enumerate(lines, 1):
        # Remove single-line comment outside strings
        clean = []
        in_str = None
        i = 0
        while i < len(line):
            ch = line[i]
            if in_str:
                if ch == '\\' and i + 1 < len(line):
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
                i += 1
                continue
            else:
                if ch in ('"', "'"):
                    in_str = ch
                    clean.append(' ')
                    i += 1
                    continue
                if ch == '-' and i + 1 < len(line) and line[i+1] == '-':
                    break
                clean.append(ch)
                i += 1
        s = "".join(clean)
        tokens = re.findall(r"\b(function|if|elseif|for|while|repeat|until|end)\b", s)
        for tok in tokens:
            if tok == "elseif":
                continue
            if tok in ("function", "if", "for", "while", "repeat"):
                stack.append((tok, lineno))
            elif tok == "end":
                assert stack and stack[-1][0] != "repeat", f"Extra end at line {lineno}: {line}"
                stack.pop()
            elif tok == "until":
                assert stack and stack[-1][0] == "repeat", f"Extra until at line {lineno}: {line}"
                stack.pop()
    assert not stack, f"Unclosed blocks: {stack}"
    return len(lines)

n = verify_lua(lua_code)
print(f"Verified! Clean Lua syntax balance across {n} lines.")

# Remove any leftover zip files in cwd, and export xconsole_v3_fixed.lua
for f in os.listdir("."):
    if f.endswith(".zip"):
        os.remove(f)

with open("xconsole_v3_fixed.lua", "w", encoding="utf-8") as f:
    f.write(lua_code)
print("Exported xconsole_v3_fixed.lua")
