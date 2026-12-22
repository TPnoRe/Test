local ElumiaUI = {
	Options = {},
	Folder = "ElumiasTest",
	GetService = function(service)
		local svc
		local ok = pcall(function() svc = game:GetService(service) end)
		if not ok or not svc then
			pcall(function() svc = game:FindService(service) end)
		end
		if svc and cloneref then
			local ok2, cloned = pcall(cloneref, svc)
			if ok2 and cloned then return cloned end
		end
		return svc
	end
}

-- UI signals can resume in the thread that refreshed a control's options.
-- Keep this library's callbacks in UI context without changing Roblox's globals.
local UIThread = {
	get = getthreadidentity or get_thread_identity or getidentity or (syn and syn.get_thread_identity),
	set = setthreadidentity or set_thread_identity or setidentity or (syn and syn.set_thread_identity),
}
function UIThread.callback(callback)
	if type(callback) ~= "function" then return callback end
	return function(...)
		local previous, changed
		if type(UIThread.get) == "function" and type(UIThread.set) == "function" then
			local ok, identity = pcall(UIThread.get)
			if ok and type(identity) == "number" then
				previous = identity
				if identity ~= 8 then
					local set, reason = pcall(UIThread.set, 8)
					if not set then error("UI context unavailable: " .. tostring(reason), 0) end
					changed = true
				end
			end
		end
		local result = table.pack(xpcall(callback, function(reason)
			return debug and type(debug.traceback) == "function" and debug.traceback(tostring(reason), 2) or tostring(reason)
		end, ...))
		if changed then
			local restored, reason = pcall(UIThread.set, previous)
			if not restored then error("Could not restore UI thread context: " .. tostring(reason), 0) end
		end
		if not result[1] then error(result[2], 0) end
		return table.unpack(result, 2, result.n)
	end
end

local nativeTask = task
local task = setmetatable({
	spawn = function(callback, ...) return nativeTask.spawn(UIThread.callback(callback), ...) end,
	defer = function(callback, ...) return nativeTask.defer(UIThread.callback(callback), ...) end,
	delay = function(seconds, callback, ...) return nativeTask.delay(seconds, UIThread.callback(callback), ...) end,
}, {__index = nativeTask})

local TweenService = ElumiaUI.GetService("TweenService")
local RunService = ElumiaUI.GetService("RunService")
local HttpService = ElumiaUI.GetService("HttpService")
local ContentProvider = ElumiaUI.GetService("ContentProvider")
local UserInputService = ElumiaUI.GetService("UserInputService")
local Lighting = ElumiaUI.GetService("Lighting")
local Players = ElumiaUI.GetService("Players")
local Workspace = ElumiaUI.GetService("Workspace")

local isStudio = RunService:IsStudio()
local LocalPlayer = Players.LocalPlayer

local windowState
local acrylicBlur
local hasGlobalSetting

local tabIndex = 0
local unloaded = false

local searchRegistry = {}

local function _sd(fn)
	return function(...)
		local args = {...}
		task.spawn(function() fn(table.unpack(args)) end)
	end
end

local assets = {
	interFont = "rbxassetid://12187365364",
	userInfoBlurred = "rbxassetid://18824089198",
	toggleBackground = "rbxassetid://18772190202",
	togglerHead = "rbxassetid://18772309008",
	buttonImage = "rbxassetid://10709791437",
	searchIcon = "rbxassetid://86737463322606",
	colorWheel = "rbxassetid://2849458409",
	colorTarget = "rbxassetid://73265255323268",
	grid = "rbxassetid://121484455191370",
	globe = "rbxassetid://108952102602834",
	transform = "rbxassetid://90336395745819",
	dropdown = "rbxassetid://18865373378",
	sliderbar = "rbxassetid://18772615246",
	sliderhead = "rbxassetid://18772834246",
}

local Themes = {
	["Dark"] = {
		base         = Color3.fromRGB(13,  13,  13),
		baseTrans    = 0.04,
		acrylicTint  = "Institutional white",
		acrylicTrans = 0.98,
		stroke       = Color3.fromRGB(255, 255, 255),
		searchBg     = Color3.fromRGB(18,  18,  18),
		strokeTrans  = 0.80,
		gradientStart= 0.72,
	},
	["Void"] = {
		base         = Color3.fromRGB(10,  6,   22),
		baseTrans    = 0.05,
		acrylicTint  = "Alder",
		acrylicTrans = 0.96,
		stroke       = Color3.fromRGB(160, 80,  255),
		searchBg     = Color3.fromRGB(14,  9,   32),
		strokeTrans  = 0.52,
		gradientStart= 0.22,
	},
	["Ocean"] = {
		base         = Color3.fromRGB(4,   18,  34),
		baseTrans    = 0.07,
		acrylicTint  = "Bright blue",
		acrylicTrans = 0.94,
		stroke       = Color3.fromRGB(0,   215, 235),
		searchBg     = Color3.fromRGB(6,   24,  44),
		strokeTrans  = 0.54,
		gradientStart= 0.24,
	},
	["Ember"] = {
		base         = Color3.fromRGB(26,  5,   3),
		baseTrans    = 0.06,
		acrylicTint  = "Bright red",
		acrylicTrans = 0.93,
		stroke       = Color3.fromRGB(255, 60,  20),
		searchBg     = Color3.fromRGB(34,  7,   4),
		strokeTrans  = 0.48,
		gradientStart= 0.20,
	},
	["Forest"] = {
		base         = Color3.fromRGB(4,   20,  8),
		baseTrans    = 0.07,
		acrylicTint  = "Bright green",
		acrylicTrans = 0.93,
		stroke       = Color3.fromRGB(30,  240, 100),
		searchBg     = Color3.fromRGB(6,   26,  12),
		strokeTrans  = 0.54,
		gradientStart= 0.24,
	},
	["Rose"] = {
		base         = Color3.fromRGB(28,  4,   18),
		baseTrans    = 0.06,
		acrylicTint  = "Hot pink",
		acrylicTrans = 0.92,
		stroke       = Color3.fromRGB(255, 50,  160),
		searchBg     = Color3.fromRGB(36,  6,   24),
		strokeTrans  = 0.50,
		gradientStart= 0.22,
	},
	["Gold"] = {
		base         = Color3.fromRGB(22,  14,  2),
		baseTrans    = 0.06,
		acrylicTint  = "Bright yellow",
		acrylicTrans = 0.94,
		stroke       = Color3.fromRGB(255, 200, 20),
		searchBg     = Color3.fromRGB(28,  20,  3),
		strokeTrans  = 0.50,
		gradientStart= 0.22,
	},
	["Halloween"] = {
		base         = Color3.fromRGB(18, 13, 10),
		baseTrans    = 0.06,
		acrylicTint  = "Bright orange",
		acrylicTrans = 0.96,
		stroke       = Color3.fromRGB(255, 132, 47),
		searchBg     = Color3.fromRGB(33, 24, 17),
		strokeTrans  = 0.52,
		gradientStart= 0.30,
		panel        = Color3.fromRGB(37, 28, 22),
		text         = Color3.fromRGB(255, 242, 226),
		accent       = Color3.fromRGB(255, 132, 47),
	},
	["Arctic"] = {
		base         = Color3.fromRGB(7,   14,  30),
		baseTrans    = 0.04,
		acrylicTint  = "Medium blue",
		acrylicTrans = 0.95,
		stroke       = Color3.fromRGB(150, 210, 255),
		searchBg     = Color3.fromRGB(10,  18,  40),
		strokeTrans  = 0.60,
		gradientStart= 0.34,
	},
}

local function resolveTheme(Settings)
	if type(Settings.Theme) == "table" then
		local t = Settings.Theme
		return {
			base         = t.base         or Themes["Dark"].base,
			baseTrans    = t.baseTrans    or Themes["Dark"].baseTrans,
			acrylicTint  = t.acrylicTint  or Themes["Dark"].acrylicTint,
			acrylicTrans = t.acrylicTrans or Themes["Dark"].acrylicTrans,
			stroke       = t.stroke       or Themes["Dark"].stroke,
			searchBg     = t.searchBg     or Themes["Dark"].searchBg,
			strokeTrans  = t.strokeTrans  or Themes["Dark"].strokeTrans,
			gradientStart= t.gradientStart or Themes["Dark"].gradientStart,
			panel        = t.panel,
			text         = t.text,
			accent       = t.accent,
			accentEnd    = t.accentEnd,
			gradients    = t.gradients,
			wallpaper    = t.wallpaper,
			icon         = t.icon,
			wallpaperDim = t.wallpaperDim,
			wallpaperZoom = t.wallpaperZoom,
			wallpaperX   = t.wallpaperX,
			wallpaperY   = t.wallpaperY,
			sidebar      = t.sidebar,
			header       = t.header,
			pattern      = t.pattern,
			patternStrength = t.patternStrength,
			weatherMode  = t.weatherMode,
			weatherIcon  = t.weatherIcon,
			weatherCount = t.weatherCount,
			weatherSize  = t.weatherSize,
		}
	end
	local name = (type(Settings.Theme) == "string") and Settings.Theme or "Dark"
	return Themes[name] or Themes["Dark"]
end

do
	local accents = {
		Dark = {"A1B1C5", "D9E4F0"},
		Void = {"B695FF", "7289FA"},
		Ocean = {"65DADF", "6F9EFF"},
		Ember = {"FF725E", "FFBD74"},
		Forest = {"6ADBB1", "C5E985"},
		Rose = {"F794CC", "BD92F6"},
		Gold = {"FFD27B", "F4955E"},
		Arctic = {"97CDFF", "A9ADF7"},
		Halloween = {"FF842F", "FFC36A"},
	}
	for name, pair in pairs(accents) do
		Themes[name].accent = Color3.fromHex(pair[1])
		Themes[name].accentEnd = Color3.fromHex(pair[2])
	end

	for name, colors in pairs({
		Afterglow = {"1D1524", "2C2033", "FFB0AE", "D9A9FF", "FFF2F8"},
		["Tidal Glass"] = {"0B2025", "153239", "75E5CC", "6EADE9", "EDF9F7"},
		["Copper Circuit"] = {"1C1916", "2B2420", "EBA16F", "EFCE92", "F9F0E6"},
	}) do
		local theme = table.clone(Themes.Dark)
		theme.base = Color3.fromHex(colors[1])
		theme.panel = Color3.fromHex(colors[2])
		theme.accent = Color3.fromHex(colors[3])
		theme.accentEnd = Color3.fromHex(colors[4])
		theme.text = Color3.fromHex(colors[5])
		theme.stroke = theme.accent
		theme.searchBg = theme.panel
		Themes[name] = theme
	end

	for name, look in pairs({
		Afterglow = {sidebar = "281B32", header = "3B2540", pattern = "Diagonal", strength = 0.15},
		["Tidal Glass"] = {sidebar = "0D2930", header = "1B4650", pattern = "Stripes", strength = 0.17},
		["Copper Circuit"] = {sidebar = "30231B", header = "443021", pattern = "Grid", strength = 0.20},
		Halloween = {sidebar = "241711", header = "392216", pattern = "Diagonal", strength = 0.17},
		Void = {sidebar = "150D26", header = "1D143B", pattern = "Grid", strength = 0.12},
	}) do
		local theme = Themes[name]
		theme.sidebar = Color3.fromHex(look.sidebar)
		theme.header = Color3.fromHex(look.header)
		theme.pattern = look.pattern
		theme.patternStrength = look.strength
	end
end

ElumiaUI.Themes = Themes

local lucide = {
	module = nil,
	ready = false,
	pending = {},
}

local function directImage(value)
	if type(value) == "number" then
		return "rbxassetid://" .. tostring(value)
	end
	if type(value) ~= "string" then
		return nil
	end
	if value:match("^%d+$") then
		return "rbxassetid://" .. value
	end
	if value:match("^rbxasset") or value:match("^https?://") then
		return value
	end
	return nil
end

local function setTabIcon(image, value)
	local source = directImage(value)
	if source then
		image.Image = source
		image.Visible = true
		return
	end
	if type(value) ~= "string" or value == "" then
		return
	end
	if lucide.module then
		local ok = pcall(lucide.module.SetIcon, lucide.module, image, value)
		image.Visible = ok and image.Image ~= ""
	elseif not lucide.ready then
		table.insert(lucide.pending, { image = image, name = value })
	end
end

task.spawn(function()
	local ok, source = pcall(game.HttpGet, game, "https://raw.githubusercontent.com/dvorfkar6-lab/uis/main/Icons.luau")
	local module
	if ok and type(source) == "string" and type(loadstring) == "function" then
		local compiledOk, compiled = pcall(loadstring, source)
		if compiledOk and type(compiled) == "function" then
			local moduleOk, result = pcall(compiled)
			if moduleOk and type(result) == "table" and type(result.SetIcon) == "function" then
				module = result
			end
		end
	end
	lucide.module = module
	lucide.ready = true
	for _, request in ipairs(lucide.pending) do
		if module and request.image and request.image.Parent then
			local applied = pcall(module.SetIcon, module, request.image, request.name)
			request.image.Visible = applied and request.image.Image ~= ""
		end
	end
	lucide.pending = {}
end)

local function GetGui(preferredParent)
	local GUI_NAME = "__ElumiaUIGui"
	local function destroyExisting(parent)
		if not parent then return end
		local existing = parent:FindFirstChild(GUI_NAME)
		if existing then pcall(function() existing:Destroy() end) end
	end
	local newGui = Instance.new("ScreenGui")
	newGui.Name = GUI_NAME
	newGui.ScreenInsets = Enum.ScreenInsets.None
	newGui.ResetOnSpawn = false
	newGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	newGui.DisplayOrder = 2147483647

	local function safeGetCoreGui()
		local cg
		pcall(function() cg = game:GetService("CoreGui") end)
		if not cg then pcall(function() cg = game:FindService("CoreGui") end) end
		return cg
	end

	local parentCandidates = {
		{ "gethui",         function() return typeof(gethui) == "function" and gethui() or nil end },
		{ "get_hidden_gui", function() return typeof(get_hidden_gui) == "function" and get_hidden_gui() or nil end },
		{ "CoreGui",        function() return safeGetCoreGui() end },
		{ "PlayerGui",      function()
			local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			if not pg then pcall(function() pg = LocalPlayer:WaitForChild("PlayerGui", 5) end) end
			return pg
		end },
	}
	-- An explicit PlayerGui parent avoids protected CoreGui/hidden-GUI access
	-- requirements for callers whose input threads only have game UI access.
	local playerGuiParent = typeof(preferredParent) == "Instance" and preferredParent:IsA("PlayerGui")
	if playerGuiParent then
		parentCandidates = {{ "PlayerGui", function() return preferredParent end }}
	end

	pcall(function()
		if playerGuiParent then return end
		if syn and typeof(syn.protect_gui) == "function" then
			syn.protect_gui(newGui)
		elseif typeof(protectgui) == "function" then
			protectgui(newGui)
		end
	end)

	local function trySetParent(getParent)
		local ok, parent = pcall(getParent)
		if not ok or not parent then return false end
		destroyExisting(parent)
		pcall(function() newGui.Parent = parent end)
		if newGui.Parent == nil then return false end
		local inGame = false
		pcall(function() inGame = newGui:IsDescendantOf(game) end)
		if not inGame then
			pcall(function() newGui.Parent = nil end)
			return false
		end
		return true
	end

	local attached = false
	for _ = 1, 30 do
		for _, candidate in ipairs(parentCandidates) do
			if trySetParent(candidate[2]) then
				attached = true
				break
			end
		end
		if attached then break end
		task.wait(0.1)
	end

	newGui:GetPropertyChangedSignal("Parent"):Connect(UIThread.callback(function()
		if newGui.Parent == nil and not unloaded then
			for _, candidate in ipairs(parentCandidates) do
				if trySetParent(candidate[2]) then break end
			end
		end
	end))

	return newGui
end

local function Tween(instance, tweeninfo, propertytable)
	local ok, tween = pcall(TweenService.Create, TweenService, instance, tweeninfo, propertytable)
	if ok and tween then return tween end

	local completed = {}
	function completed:Wait()
		return Enum.PlaybackState.Completed
	end
	function completed:Connect(callback)
		if type(callback) == "function" then task.defer(callback, Enum.PlaybackState.Completed) end
		return { Disconnect = function() end }
	end

	local fallback = { Completed = completed }
	function fallback:Play()
		for property, value in pairs(propertytable or {}) do
			pcall(function() instance[property] = value end)
		end
	end
	function fallback:Cancel() end
	return fallback
end

local ThemeEditor = {
	presets = {"Dark", "Afterglow", "Tidal Glass", "Copper Circuit", "Halloween", "Void", "Ocean", "Ember", "Forest", "Rose", "Gold", "Arctic"},
	colors = {
		{ key = "base", label = "Background" },
		{ key = "panel", label = "Panels" },
		{ key = "sidebar", label = "Sidebar" },
		{ key = "header", label = "Header" },
		{ key = "text", label = "Text" },
		{ key = "accent", label = "Accent" },
		{ key = "accentEnd", label = "Accent Blend" },
	},
	white = Color3.fromRGB(255, 255, 255),
	defaultIcon = "rbxassetid://139436994731049",
	patterns = {"None", "Diagonal", "Stripes", "Grid"},
	weatherModes = {"Off", "Petals", "Rain", "Snow", "Custom"},
	adjustments = {
		{key = "wallpaperDim", label = "Wallpaper Dim", default = 0.70, min = 0, max = 1},
		{key = "wallpaperZoom", label = "Zoom", default = 1, min = 1, max = 2.5},
		{key = "wallpaperX", label = "Pan Left/Right", default = 0, min = -1, max = 1},
		{key = "wallpaperY", label = "Pan Up/Down", default = 0, min = -1, max = 1},
		{key = "weatherCount", label = "Weather Amount", default = 14, min = 4, max = 24, weather = true},
		{key = "weatherSize", label = "Weather Size", default = 16, min = 8, max = 28, weather = true},
		{key = "patternStrength", label = "Pattern Strength", default = 0.16, min = 0, max = 0.6},
	},
}

function ThemeEditor.cleanName(value)
	if type(value) ~= "string" then return nil end
	local name = value:match("^%s*(.-)%s*$")
	if #name == 0 or #name > 24 or not name:match("^[%w _%-]+$") then return nil end
	for _, preset in ipairs(ThemeEditor.presets) do
		if preset:lower() == name:lower() then return nil end
	end
	return name
end

function ThemeEditor.imageAsset(value)
	if type(value) ~= "string" or #value > 2048 then return nil end
	local url = value:match("^%s*(.-)%s*$")
	local id = url:match("^rbxassetid://(%d+)$") or url:match("^(%d+)$")
		or url:match("^rbxthumb://type=Asset&id=(%d+)&w=%d+&h=%d+$")
	local host, path = url:match("^https://([^/%?#%s]+)(/[^%s]*)$")
	if host then
		host = host:lower()
		if host == "www.roblox.com" or host == "roblox.com" then
			id = path:match("^/asset/?%?id=(%d+)") or path:match("^/library/(%d+)")
				or path:match("^/catalog/(%d+)")
		elseif host == "create.roblox.com" then
			id = path:match("^/store/asset/(%d+)")
		elseif host == "assetdelivery.roblox.com" then
			id = path:match("^/v1/asset/?%?id=(%d+)")
		end
	end
	if id and id:find("[1-9]") then return "rbxassetid://" .. id end
end

function ThemeEditor.readTheme(entry, preset)
	if type(entry) ~= "table" or type(entry.colors) ~= "table" then return nil end
	local theme = preset and table.clone(preset) or {}
	for _, field in ipairs(ThemeEditor.colors) do
		local hex = entry.colors[field.key]
		if type(hex) == "string" and hex:match("^%x%x%x%x%x%x$") then
			theme[field.key] = Color3.fromHex(hex)
		end
	end
	if not (theme.base and theme.panel and theme.text and theme.accent) then return nil end

	theme.gradients = entry.gradients ~= false
	theme.wallpaper = ThemeEditor.imageAsset(entry.wallpaper)
	theme.icon = ThemeEditor.imageAsset(entry.icon)
	theme.pattern = entry.pattern
	theme.weatherMode = entry.weatherMode
	theme.weatherIcon = ThemeEditor.imageAsset(entry.weatherIcon)
	for _, field in ipairs(ThemeEditor.adjustments) do
		theme[field.key] = entry[field.key]
	end
	return ThemeEditor.preview(theme)
end

function ThemeEditor.readThemes(raw)
	local themes = {}
	if type(raw) ~= "table" then return themes end
	local names = {}
	for name in pairs(raw) do
		if ThemeEditor.cleanName(name) == name then names[#names + 1] = name end
	end
	table.sort(names)
	local used = {}
	local count = 0
	for _, name in ipairs(names) do
		if count == 32 then break end
		local key = name:lower()
		if not used[key] then
			local theme = ThemeEditor.readTheme(raw[name])
			if theme then
				themes[name] = theme
				used[key] = true
				count += 1
			end
		end
	end
	return themes
end

function ThemeEditor.writeTheme(theme)
	local colors = {}
	for _, field in ipairs(ThemeEditor.colors) do
		colors[field.key] = theme[field.key]:ToHex()
	end
	local data = {
		colors = colors,
		gradients = theme.gradients,
		wallpaper = ThemeEditor.imageAsset(theme.wallpaper),
		icon = ThemeEditor.imageAsset(theme.icon),
		pattern = theme.pattern,
		weatherMode = theme.weatherMode,
		weatherIcon = ThemeEditor.imageAsset(theme.weatherIcon),
	}
	for _, field in ipairs(ThemeEditor.adjustments) do
		data[field.key] = theme[field.key]
	end
	return data
end

function ThemeEditor.writeThemes(themes)
	local data = {}
	for name, theme in pairs(themes) do
		data[name] = ThemeEditor.writeTheme(theme)
	end
	return data
end

function ThemeEditor.shareName(value)
	local name = type(value) == "string" and value:match("^%s*(.-)%s*$") or "Shared Theme"
	name = name:gsub("[^%w _%-]", ""):sub(1, 24)
	if name == "" then name = "Shared Theme" end
	if not ThemeEditor.cleanName(name) then name = name:sub(1, 17) .. " Shared" end
	return name
end

function ThemeEditor.readShared(text)
	if type(text) ~= "string" then return nil, "Paste theme JSON or a public file link." end
	text = text:match("^%s*(.-)%s*$")
	local url = text:match("^%[[^%]]*%]%((https?://.-)%)$") or text:match("^<(https?://.-)>$") or text
	if url:match("^https?://") then
		url = url:gsub("\\&", "&"):gsub("&amp;", "&")
		if #url > 4096 or url:find("[%s%c]") then return nil, "That file link is invalid." end
		local owner, repository, path = url:match("^https?://github%.com/([^/]+)/([^/]+)/blob/(.+)$")
		if not path then owner, repository, path = url:match("^https?://github%.com/([^/]+)/([^/]+)/raw/(.+)$") end
		if path then url = "https://raw.githubusercontent.com/" .. owner .. "/" .. repository .. "/" .. path end
		local user, gist = url:match("^https?://gist%.github%.com/([^/]+)/([%w]+)/*$")
		if gist then url = "https://gist.githubusercontent.com/" .. user .. "/" .. gist .. "/raw" end
		local sender = request or http_request or (syn and syn.request) or (http and http.request)
		local ok, response
		if type(sender) == "function" then
			ok, response = pcall(sender, {Url = url, Method = "GET", Timeout = 20})
			local code = ok and type(response) == "table" and tonumber(response.StatusCode or response.Status)
			if not code or code < 200 or code >= 300 or response.Success == false or type(response.Body) ~= "string" then
				return nil, "Couldn't download that theme. Renew expired Discord links and use the file's download URL."
			end
			text = response.Body
		else
			ok, response = pcall(function() return game:HttpGet(url) end)
			if not ok or type(response) ~= "string" then return nil, "Couldn't download that theme." end
			text = response
		end
	end
	if #text > 65536 then return nil, "The theme file is too large (64 KB maximum)." end
	text = text:gsub("^\239\187\191", ""):match("^%s*(.-)%s*$")
	text = text:match("^```[%w_-]*%s*\n(.-)\n```$") or text
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" or data.Type ~= "ElumiaTheme" or data.Version ~= 1
		or type(data.Name) ~= "string" or not ThemeEditor.readTheme(data.Theme) then
		return nil, "That isn't a supported ElumiaUI theme file."
	end
	return data
end

function ThemeEditor.buildSharing(section, state, window)
	local function notify(message) window:Notify({Title = "Themes", Description = message, Duration = 5}) end
	local busy = false
	section:Label({Text = "Save named presets in Theme Workshop. Sharing exports your current appearance, including wallpaper and weather."})
	section:Button({Name = "Export Theme (Copy JSON)", Callback = function()
		local json, reason = window:ExportTheme()
		if not json then notify(reason); return end
		local copy = setclipboard or toclipboard
		if type(copy) ~= "function" then notify("Clipboard access is unavailable."); return end
		local ok = pcall(copy, json)
		notify(ok and "Theme JSON copied." or "Couldn't copy the theme.")
	end})
	section:Button({Name = "Export Theme via Webhook", Callback = function()
		if busy then return end
		local json, reason = window:ExportTheme()
		if not json then notify(reason); return end
		if type(state.shareExporter) ~= "function" then notify("This script hasn't connected theme webhook export."); return end
		busy = true
		task.spawn(function()
			local ok, sent, message = pcall(state.shareExporter, ThemeEditor.shareName(state.selected), json)
			busy = false
			if not state.base.Parent then return end
			notify(ok and sent and "Theme file sent to your webhook." or ok and message or "Couldn't export the theme.")
		end)
	end})
	local input = section:Input({Name = "Import Theme JSON or Link", Placeholder = "Paste JSON or a file download link", CharacterLimit = 65536})
	section:Button({Name = "Import Theme", Callback = function()
		if busy then return end
		local text = input:GetInput()
		busy = true
		task.spawn(function()
			local ok, data, reason = pcall(ThemeEditor.readShared, text)
			if not state.base.Parent then busy = false; return end
			if not ok or not data then busy = false; notify(ok and reason or "Couldn't read that theme."); return end
			local imported, message = window:ImportTheme(data)
			busy = false
			notify(imported and ("Imported " .. imported .. ".") or message)
		end)
	end})
end

function ThemeEditor.isGlobalFlag(flag)
	return type(flag) == "string" and flag:sub(1, 11) == "__elumiaUI_"
end

function ThemeEditor.palette(theme)
	local ink = theme.text or Color3.fromRGB(241, 242, 248)
	local accent = theme.accent or theme.stroke
	local panel = theme.panel or theme.base:Lerp(ink, 0.065)
	return {
		ink = ink,
		accent = accent,
		accentEnd = theme.accentEnd or accent:Lerp(ink, 0.28),
		panel = panel,
		sidebar = theme.sidebar or theme.base:Lerp(panel, 0.45),
		header = theme.header or panel:Lerp(accent, 0.13),
		field = panel:Lerp(ink, 0.055),
		hover = panel:Lerp(accent, 0.21),
		line = panel:Lerp(ink, 0.16),
		track = panel:Lerp(ink, 0.22),
	}
end

function ThemeEditor.makeDraft(theme)
	local draft = table.clone(theme)
	local palette = ThemeEditor.palette(theme)
	draft.panel = palette.panel
	draft.sidebar = palette.sidebar
	draft.header = palette.header
	draft.text = palette.ink
	draft.accent = palette.accent
	draft.accentEnd = palette.accentEnd
	draft.gradients = theme.gradients ~= false
	draft.pattern = table.find(ThemeEditor.patterns, theme.pattern) and theme.pattern or "None"
	draft.weatherMode = table.find(ThemeEditor.weatherModes, theme.weatherMode) and theme.weatherMode or "Off"
	draft.weatherIcon = ThemeEditor.imageAsset(theme.weatherIcon)
	for _, field in ipairs(ThemeEditor.adjustments) do
		local value = theme[field.key]
		draft[field.key] = type(value) == "number" and value == value and math.clamp(value, field.min, field.max) or field.default
	end
	return draft
end

function ThemeEditor.preview(draft)
	local theme = ThemeEditor.makeDraft(draft)
	theme.stroke = theme.accent
	theme.searchBg = theme.panel
	theme.baseTrans = theme.baseTrans or Themes.Dark.baseTrans
	theme.acrylicTint = theme.acrylicTint or Themes.Dark.acrylicTint
	theme.acrylicTrans = theme.acrylicTrans or Themes.Dark.acrylicTrans
	theme.strokeTrans = theme.strokeTrans or Themes.Halloween.strokeTrans
	theme.gradientStart = theme.gradientStart or Themes.Halloween.gradientStart
	return theme
end

function ThemeEditor.preloadImage(source, isCurrent, callback, parent)
	local finished = false
	local cleanup
	local function finish(asset, message)
		if finished then return end
		finished = true
		if cleanup then cleanup() end
		if isCurrent() then callback(asset, message) end
	end

	local asset = ThemeEditor.imageAsset(source)
	if not asset then
		finish(nil, "Enter a Roblox image or decal ID or link.")
		return
	end

	task.delay(18, function() finish(nil, "Roblox took too long to load this image.") end)
	task.spawn(function()
		local id = asset:match("^rbxassetid://(%d+)$")
		local loadError = "Roblox could not load this asset. Check that it is an approved image or decal you can access."

		local function attempt(uri, allowThumbnail)
			if finished or not isCurrent() then return end

			local candidate = Instance.new("ImageLabel")
			candidate.Name = "ThemeImageCheck"
			candidate.BackgroundTransparency = 1
			candidate.ImageTransparency = 1
			candidate.Size = UDim2.fromOffset(1, 1)
			candidate.Image = uri
			candidate.Parent = parent

			local active = true
			local loadedConnection
			local function discard()
				active = false
				if loadedConnection then loadedConnection:Disconnect() end
				candidate:Destroy()
			end
			cleanup = discard

			local function settle(loaded)
				if not active then return end
				cleanup = nil
				discard()
				if not isCurrent() then return end
				if loaded then
					finish(uri)
				elseif allowThumbnail then
					local ok, info = pcall(function()
						local marketplace = ElumiaUI.GetService("MarketplaceService")
						return marketplace:GetProductInfoAsync(tonumber(id), Enum.InfoType.Asset)
					end)
					if not isCurrent() or finished then return end
					local assetType = ok and type(info) == "table" and info.AssetTypeId
					if assetType == Enum.AssetType.Decal.Value or assetType == Enum.AssetType.Image.Value then
						attempt("rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420", false)
					else
						finish(nil, assetType and "This asset is not a Roblox decal or image." or loadError)
					end
				else
					finish(nil, loadError)
				end
			end

			loadedConnection = candidate:GetPropertyChangedSignal("IsLoaded"):Connect(UIThread.callback(function()
				if candidate.IsLoaded then settle(true) end
			end))
			task.delay(5, function()
				if active then settle(candidate.IsLoaded) end
			end)

			if candidate.IsLoaded then
				settle(true)
				return
			end
			local status
			pcall(ContentProvider.PreloadAsync, ContentProvider, {candidate}, function(_, result)
				status = result
			end)
			if not active then return end
			if status == Enum.AssetFetchStatus.Success or candidate.IsLoaded then
				settle(true)
			elseif status == Enum.AssetFetchStatus.Failure then
				settle(false)
			end
		end

		attempt(asset, true)
	end)
end

function ThemeEditor.applyWallpaper(state, source, report)
	local image = state.wallpaper
	if source == state.wallpaperSource and (not report or image.Image ~= "") then
		if report then report() end
		return
	end
	state.wallpaperSource = source
	state.wallpaperRequest += 1
	local request = state.wallpaperRequest
	image.Image = ""
	image.Visible = false
	if not source then return end

	ThemeEditor.preloadImage(source, function()
		return state.wallpaperRequest == request and image.Parent ~= nil
	end, function(asset, message)
		if asset then
			image.Image = asset
			image.Visible = true
		end
		ThemeEditor.updateBackdrop(state)
		if report then report(not asset and (message or "Could not load the wallpaper.") or nil) end
	end, state.base)
end

function ThemeEditor.applyIcon(state, source, report)
	if source == state.iconSource and (not report or state.iconAsset) then
		if report then report() end
		return
	end
	state.iconSource = source
	state.iconRequest += 1
	local request = state.iconRequest

	local function show(asset)
		state.iconAsset = asset
		local image = asset or ThemeEditor.defaultIcon
		if state.headerIcon then state.headerIcon.Image = image end
		if state.minimizedIcon then state.minimizedIcon.Image = image end
		if state.watermarkIcon then state.watermarkIcon.Image = image end
	end

	if not source or not report then show(nil) end
	if not source then return end
	state.iconAsset = nil
	ThemeEditor.preloadImage(source, function()
		return state.iconRequest == request and state.wallpaper.Parent ~= nil
	end, function(asset, message)
		if asset then show(asset) end
		if report then report(not asset and (message or "Could not load the icon.") or nil) end
	end, state.base)
end

function ThemeEditor.paintGlow(object, color)
	local halo = object:FindFirstChild("ControlGlow")
	if not color then
		if halo then halo.Visible = false end
		return
	end

	if not halo then
		halo = Instance.new("Frame")
		halo.Name = "ControlGlow"
		halo.Size = UDim2.fromScale(1, 1)
		halo.BackgroundTransparency = 1
		halo.BorderSizePixel = 0
		halo.ZIndex = 0

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = halo

		for index, transparency in ipairs({0.62, 0.82, 0.93}) do
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 2 + (index - 1) * 4
			stroke.Transparency = transparency
			stroke.Parent = halo
		end
		halo.Parent = object
	end

	for _, stroke in ipairs(halo:GetChildren()) do
		if stroke:IsA("UIStroke") then stroke.Color = color end
	end
	halo.Visible = true
end

function ThemeEditor.gradient(object, startColor, endColor, enabled)
	local gradient = object:FindFirstChild("PaletteBlend")
	if enabled then
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Name = "PaletteBlend"
			gradient.Parent = object
		end
		gradient.Color = ColorSequence.new(startColor, endColor)
	end
	if gradient then gradient.Enabled = enabled end
end

local activeTweens = setmetatable({}, { __mode = "k" })
function ThemeEditor.animate(state, object, info, properties)
	local prev = activeTweens[object]
	if prev then
		activeTweens[object] = nil
		pcall(prev.Cancel, prev)
	end
	if state.reduceMotion then
		for property, value in pairs(properties) do object[property] = value end
	else
		local tw = Tween(object, info, properties)
		activeTweens[object] = tw
		tw:Play()
	end
end

function ThemeEditor.windowTransparency(theme, acrylic)
	return acrylic and math.clamp(theme.baseTrans + 0.27, 0, 0.75) or 0
end

function ThemeEditor.setAcrylic(state, enabled)
	state.acrylic = enabled == true
	for object, kind in pairs(state.styles) do
		if object.Parent and (kind == "sidebar" or kind == "panel" or kind == "field" or kind == "action") then
			ThemeEditor.style(state, object, kind)
		end
	end
end

function ThemeEditor.style(state, object, kind, hovered)
	local palette = state.palette
	if kind == "toggle" or kind == "slider" then
		local enabled = kind == "slider" or object:GetAttribute("ElumiaUIEnabled") == true
		local blend = enabled and state.theme.gradients ~= false
		local accent = enabled and palette.accent or palette.track
		ThemeEditor.gradient(object, palette.accent, palette.accentEnd, blend)
		if kind == "toggle" then
			local highlight = state.hovered[object] == true
			local target = blend and (highlight and Color3.fromRGB(245, 245, 255) or ThemeEditor.white)
				or (highlight and accent:Lerp(palette.ink, 0.2) or accent)
			local outline = object:FindFirstChild("ToggleOutline")
			if outline then
				outline.Color = palette.accent
				local transparency = highlight and 0.25 or 1
				if hovered then
					ThemeEditor.animate(state, outline, TweenInfo.new(0.13, Enum.EasingStyle.Quad), {Transparency = transparency})
				else
					outline.Transparency = transparency
				end
			end
			object.ImageColor3 = target
			local head = object:FindFirstChild("TogglerHead")
			if head then
				head.ImageColor3 = enabled and Color3.fromRGB(27, 26, 32) or palette.ink
			end
		else
			object.BackgroundColor3 = blend and ThemeEditor.white or accent
			object.Visible = object.Size.X.Scale > 0
		end
		ThemeEditor.paintGlow(object, state.controlGlow and enabled and palette.accent)
	elseif kind == "text" then
		object.TextColor3 = object.Name == "Checkmark" and palette.accent or palette.ink
		if object:IsA("TextBox") then object.PlaceholderColor3 = palette.ink:Lerp(palette.panel, 0.33) end
	elseif kind == "icon" or kind == "track" then
		object.ImageColor3 = kind == "icon" and palette.accent or palette.track
	elseif kind == "line" then
		if object:IsA("UIStroke") then
			object.Color = palette.line
		else
			object.BackgroundColor3 = palette.line
		end
	elseif kind == "brandRing" then
		local blend = state.theme.gradients ~= false
		object.Color = blend and ThemeEditor.white or palette.accent
		ThemeEditor.gradient(object, palette.accent, palette.accentEnd, blend)
	elseif kind == "windowWash" then
		object.BackgroundColor3 = palette.header
		object.BackgroundTransparency = state.theme.gradients == false and 1 or 0.76
	elseif kind == "sidebar" or kind == "panel" then
		object.BackgroundColor3 = palette[kind]
		if state.acrylic then
			object.BackgroundTransparency = kind == "panel" and 0.57 or 0.64
		else
			object.BackgroundTransparency = state.theme.wallpaper and 0.28 or 0.10
		end
	elseif kind == "addonPanel" then
		object.BackgroundColor3 = palette.panel
		object.BackgroundTransparency = 0.08
	elseif kind == "mark" then
		object.BackgroundColor3 = palette.accent
	elseif kind == "field" or kind == "action" or kind == "option" then
		local isFocused = object:IsA("TextBox") and object:IsFocused()
		local isHovered = state.hovered[object] == true or isFocused
		local color = isHovered and palette.hover or palette.field
		local fieldTransparency = state.acrylic and 0.36 or 0.12
		local transparency = kind == "option" and (isHovered and 0.05 or 1) or fieldTransparency
		local stroke = object:FindFirstChildWhichIsA("UIStroke")
		if object:IsA("TextBox") then
			object.TextColor3 = palette.ink
			object.PlaceholderColor3 = palette.ink:Lerp(palette.panel, 0.33)
		elseif object:IsA("TextButton") and kind == "action" then
			object.TextColor3 = palette.ink
		end
		local transition = state.transitions[object]
		if transition then transition:Cancel() end
		if hovered and not state.reduceMotion then
			transition = Tween(object, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
				BackgroundColor3 = color,
				BackgroundTransparency = transparency,
			})
			state.transitions[object] = transition
			transition:Play()
		else
			state.transitions[object] = nil
			object.BackgroundColor3 = color
			object.BackgroundTransparency = transparency
		end
		if stroke then stroke.Color = isHovered and palette.accent or palette.line end
	elseif kind == "navigation" then
		object.BackgroundColor3 = palette.sidebar:Lerp(palette.accent, 0.34)
		local stroke = object:FindFirstChildWhichIsA("UIStroke")
		if stroke then stroke.Color = palette.accent end
	end
end

function ThemeEditor.motion(state, button, surface, kind, press)
	button.AutoButtonColor = false
	if kind then
		ThemeEditor.bind(state, surface, kind)
		button.MouseEnter:Connect(UIThread.callback(function()
			state.hovered[surface] = true
			ThemeEditor.style(state, surface, kind, true)
		end))
		button.MouseLeave:Connect(UIThread.callback(function()
			state.hovered[surface] = nil
			ThemeEditor.style(state, surface, kind, true)
		end))
	end
	if not press then return end

	local scale = Instance.new("UIScale")
	scale.Parent = surface
	button.Activated:Connect(UIThread.callback(function()
		if state.reduceMotion then return end
		scale.Scale = 0.97
		Tween(scale, TweenInfo.new(0.18, Enum.EasingStyle.Quart), {Scale = 1}):Play()
	end))
end

function ThemeEditor.frame(parent, name, radius)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

function ThemeEditor.backdrop(parent, radius)
	local clip = Instance.new("Frame")
	clip.Name = "ThemeBackdrop"
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.Position = UDim2.fromOffset(5, 5)
	clip.Size = UDim2.new(1, -10, 1, -10)
	clip.ZIndex = 0
	clip.Parent = parent

	local wallpaperMask = Instance.new("CanvasGroup")
	wallpaperMask.Name = "WallpaperMask"
	wallpaperMask.BackgroundTransparency = 1
	wallpaperMask.BorderSizePixel = 0
	wallpaperMask.Size = UDim2.fromScale(1, 1)
	wallpaperMask.ZIndex = 0
	wallpaperMask.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = wallpaperMask
	wallpaperMask.Parent = clip

	local image = Instance.new("ImageLabel")
	image.Name = "Wallpaper"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Crop
	image.Visible = false
	image.ZIndex = 0
	image.Parent = wallpaperMask

	local pattern = Instance.new("Frame")
	pattern.Name = "Pattern"
	pattern.Size = UDim2.fromScale(1, 1)
	pattern.BackgroundTransparency = 1
	pattern.BorderSizePixel = 0
	pattern.ZIndex = 0
	pattern.Parent = clip
	return image, pattern
end

function ThemeEditor.layoutWallpaper(image, theme)
	local zoom = theme.wallpaperZoom
	local travel = (zoom - 1) / 2
	image.Size = UDim2.fromScale(zoom, zoom)
	image.Position = UDim2.fromScale(0.5 + travel * theme.wallpaperX, 0.5 + travel * theme.wallpaperY)
	image.ImageTransparency = theme.wallpaperDim
	image.Parent.Visible = image.Visible
end

function ThemeEditor.drawPattern(container, theme, color)
	local name = theme.pattern
	local redraw = container:GetAttribute("Pattern") ~= name
	if redraw then
		container:ClearAllChildren()
		container:SetAttribute("Pattern", name)
		local function line(x, y, width, height, angle)
			local mark = Instance.new("Frame")
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = UDim2.fromScale(x, y)
			mark.Size = UDim2.new(width, width == 0 and 1 or 0, height, height == 0 and 1 or 0)
			mark.Rotation = angle
			mark.BorderSizePixel = 0
			mark.ZIndex = 0
			mark.Parent = container
		end
		if name ~= "None" then
			for index = 0, 18 do
				local step = index / 18
				if name == "Diagonal" then
					line(-0.5 + 2 * step, 0.5, 2.25, 0, -26)
				else
					line(0.5, step, 1, 0, 0)
					if name == "Grid" then line(step, 0.5, 0, 1, 0) end
				end
			end
		end
	end
	container.Visible = name ~= "None" and theme.patternStrength > 0
	if not redraw and container:GetAttribute("PatternColor") == color
		and container:GetAttribute("PatternStrength") == theme.patternStrength then return end
	container:SetAttribute("PatternColor", color)
	container:SetAttribute("PatternStrength", theme.patternStrength)
	for _, mark in ipairs(container:GetChildren()) do
		mark.BackgroundColor3 = color
		mark.BackgroundTransparency = 1 - theme.patternStrength
	end
end

function ThemeEditor.createSample(state, parent)
	local frame = ThemeEditor.frame(parent, "ThemePreview", 10)
	frame.Size = UDim2.new(1, 0, 0, 100)
	frame.LayoutOrder = -2
	frame.ClipsDescendants = true
	local image, pattern = ThemeEditor.backdrop(frame, 5)

	local panel = ThemeEditor.frame(frame, "SamplePanel", 8)
	panel.Position = UDim2.fromOffset(12, 39)
	panel.Size = UDim2.new(1, -24, 0, 49)
	panel.ZIndex = 1
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = panel

	local sampleText = Instance.new("TextLabel")
	sampleText.Name = "PreviewTitle"
	sampleText.Position = UDim2.fromOffset(13, 9)
	sampleText.Size = UDim2.new(1, -26, 0, 24)
	sampleText.BackgroundTransparency = 1
	sampleText.TextXAlignment = Enum.TextXAlignment.Left
	sampleText.Text = "Live Preview"
	sampleText.TextSize = 16
	sampleText.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
	sampleText.ZIndex = 1
	sampleText.Parent = frame

	local toggle = ThemeEditor.frame(panel, "Toggle", 9)
	toggle.Position = UDim2.fromOffset(9, 8)
	toggle.Size = UDim2.fromOffset(35, 18)
	local knob = ThemeEditor.frame(toggle, "Knob", 6)
	knob.Position = UDim2.fromOffset(18, 3)
	knob.Size = UDim2.fromOffset(12, 12)
	knob.BackgroundColor3 = Color3.fromRGB(28, 27, 33)

	local button = ThemeEditor.frame(panel, "Button", 6)
	button.Position = UDim2.new(1, -9, 0, 8)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Size = UDim2.fromOffset(58, 18)
	local buttonText = Instance.new("TextLabel")
	buttonText.Name = "SampleAction"
	buttonText.Size = UDim2.fromScale(1, 1)
	buttonText.BackgroundTransparency = 1
	buttonText.Text = "Button"
	buttonText.TextSize = 11
	buttonText.FontFace = Font.new(assets.interFont)
	buttonText.Parent = button

	local track = ThemeEditor.frame(panel, "Track", 2)
	track.Position = UDim2.fromOffset(9, 34)
	track.Size = UDim2.new(1, -18, 0, 5)
	local fill = ThemeEditor.frame(track, "Fill", 2)
	fill.Size = UDim2.fromScale(0.62, 1)

	state.renderSample = function(theme, palette)
		frame.BackgroundColor3 = palette.header
		sampleText.TextColor3 = palette.ink
		panel.BackgroundColor3 = palette.panel
		panel.BackgroundTransparency = state.wallpaper.Visible and 0.24 or 0.04
		border.Color = palette.line
		button.BackgroundColor3 = palette.hover
		buttonText.TextColor3 = palette.ink
		track.BackgroundColor3 = palette.track
		local blend = theme.gradients ~= false
		toggle.BackgroundColor3 = blend and ThemeEditor.white or palette.accent
		fill.BackgroundColor3 = toggle.BackgroundColor3
		ThemeEditor.gradient(toggle, palette.accent, palette.accentEnd, blend)
		ThemeEditor.gradient(fill, palette.accent, palette.accentEnd, blend)
		image.Image = state.wallpaper.Image
		image.Visible = state.wallpaper.Visible
		ThemeEditor.layoutWallpaper(image, theme)
		ThemeEditor.drawPattern(pattern, theme, palette.accentEnd)
	end
	ThemeEditor.updateBackdrop(state)
end

function ThemeEditor.updateWeatherAnimation(state)
	local weather = state.weather
	local theme = state.backdropTheme
	if not weather or not theme or weather.disposed then return end

	local mode = theme.weatherMode
	local asset = weather.asset
	local active = mode ~= "Off" and (mode ~= "Custom" or asset ~= nil)
		and state.base.Visible and (not weather.screen or weather.screen.Enabled)
		and not state.reduceMotion and not state.resizing
	weather.layer.Visible = active
	if not active then
		if weather.render then
			weather.render:Disconnect()
			weather.render = nil
		end
		return
	end

	local count = math.round(theme.weatherCount)
	local size = theme.weatherSize
	local accent = state.palette.accent
	local secondary = state.palette.accentEnd
	local pool = weather.pool
	if weather.mode ~= mode or weather.count ~= count or weather.size ~= size
		or weather.accent ~= accent or weather.secondary ~= secondary or weather.renderedAsset ~= asset then
		weather.mode, weather.count, weather.size = mode, count, size
		weather.accent, weather.secondary, weather.renderedAsset = accent, secondary, asset

		for index = #pool + 1, count do
			local particle = Instance.new("ImageLabel")
			particle.Name = "WeatherIcon"
			particle.AnchorPoint = Vector2.new(0.5, 0.5)
			particle.BorderSizePixel = 0
			particle.ScaleType = Enum.ScaleType.Fit
			particle.Parent = weather.layer
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = particle
			pool[index] = {gui = particle, corner = corner, x = 0.06 + math.random() * 0.88, y = math.random(), variance = math.random()}
		end
		for index, particle in ipairs(pool) do
			local gui = particle.gui
			gui.Visible = index <= count
			if gui.Visible then
				local width = size * (0.66 + particle.variance * 0.34)
				local height = width
				if mode == "Rain" then
					width, height = math.max(2, width * 0.16), height * 1.15
				elseif mode == "Snow" then
					width, height = width * 0.4, height * 0.4
				elseif mode == "Petals" then
					height = height * 0.55
				end
				gui.Size = UDim2.fromOffset(width, height)
				particle.corner.CornerRadius = UDim.new(mode == "Custom" and 0 or 0.5, 0)
				gui.Rotation = mode == "Petals" and particle.variance * 100 - 50 or 0
				gui.Position = UDim2.fromScale(particle.x, particle.y)
				gui.BackgroundColor3 = accent:Lerp(secondary, particle.variance)
				gui.BackgroundTransparency = mode == "Custom" and 1 or 0.34
				gui.Image = mode == "Custom" and asset or ""
				gui.ImageTransparency = 0.26
			end
		end
	end

	if weather.render then return end
	local elapsed = 0
	weather.render = RunService.RenderStepped:Connect(UIThread.callback(function(dt)
		elapsed += dt
		if elapsed < 1 / 30 then return end
		local step = math.min(elapsed, 0.1)
		elapsed = 0
		local rain = weather.mode == "Rain"
		local speed = rain and 0.48 or 0.10
		for index = 1, weather.count do
			local particle = pool[index]
			particle.y += step * speed * (0.65 + particle.variance * 0.7)
			if particle.y > 1.07 then
				particle.y = -0.07
				particle.x = 0.06 + math.random() * 0.88
			end
			local sway = rain and 0 or math.sin(particle.y * 8 + particle.variance * 6.28) * 0.035
			particle.gui.Position = UDim2.fromScale(particle.x + sway, particle.y)
		end
	end))
end

function ThemeEditor.applyWeatherIcon(state, source, report)
	local weather = state.weather
	if source == weather.source and (not report or weather.asset) then
		if report then report() end
		return
	end
	weather.source = source
	weather.asset = nil
	weather.request += 1
	local request = weather.request
	if not source then return end

	ThemeEditor.preloadImage(source, function()
		return not weather.disposed and weather.request == request and weather.layer.Parent ~= nil
	end, function(asset, message)
		weather.asset = asset
		if report then report(not asset and (message or "Could not load the weather icon.") or nil) end
		ThemeEditor.updateWeatherAnimation(state)
	end, state.base)
end

function ThemeEditor.updateBackdrop(state, draft)
	local theme = draft or state.backdropTheme
	if not theme then return end
	state.backdropTheme = theme
	local palette = state.palette
	ThemeEditor.layoutWallpaper(state.wallpaper, theme)
	ThemeEditor.drawPattern(state.pattern, theme, palette.accentEnd)
	if theme.weatherMode == "Custom" then
		ThemeEditor.applyWeatherIcon(state, state.pendingWeatherIcon or theme.weatherIcon)
	else
		ThemeEditor.applyWeatherIcon(state, nil)
	end
	ThemeEditor.updateWeatherAnimation(state)
	if state.renderSample then state.renderSample(theme, palette) end
end

function ThemeEditor.addDiscordFooter(state, parent)
	local button = Instance.new("TextButton")
	button.Name = "DiscordFooter"
	button.Text = ""
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.fromScale(0, 1)
	button.Size = UDim2.new(1, 0, 0, 44)
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Transparency = 0.3
	outline.Parent = button
	ThemeEditor.motion(state, button, button, "action", true)

	local icon = Instance.new("Frame")
	icon.Name = "DiscordIcon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 12, 0.5, 0)
	icon.Size = UDim2.fromOffset(24, 18)
	icon.BackgroundTransparency = 1
	icon.Parent = button

	local glyph = {
		".......##......##.......",
		"....################....",
		"...##################...",
		"..####################..",
		"..####################..",
		".######################.",
		".######################.",
		".######################.",
		"######....####....######",
		"######....####....######",
		"######....####....######",
		"######....####....######",
		"########################",
		"########################",
		"########################",
		".######..######..######.",
		"...####..........####...",
		".....#............#.....",
	}
	for row, pixels in ipairs(glyph) do
		for x, strip in pixels:gmatch("()(#+)") do
			local fill = Instance.new("Frame")
			fill.Position = UDim2.fromOffset(x - 1, row - 1)
			fill.Size = UDim2.fromOffset(#strip, 1)
			fill.BorderSizePixel = 0
			fill.BackgroundColor3 = ThemeEditor.white
			fill.Parent = icon
		end
	end

	local label = Instance.new("TextLabel")
	label.Name = "DiscordLabel"
	label.Text = "Discord Invite"
	label.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
	label.TextSize = 13
	label.TextColor3 = ThemeEditor.white
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(45, 0)
	label.Size = UDim2.new(1, -77, 1, 0)
	label.Parent = button

	for _, offset in ipairs({0, 4}) do
		local square = ThemeEditor.frame(button, "CopyOutline", 2)
		square.BackgroundTransparency = 1
		square.Position = UDim2.new(1, -24 + offset, 0.5, -7 + offset)
		square.Size = UDim2.fromOffset(9, 9)
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Transparency = offset == 0 and 0.45 or 0.16
		edge.Parent = square
		ThemeEditor.bind(state, edge, "brandRing")
	end

	local status = false
	button.Activated:Connect(UIThread.callback(function()
		if status then return end
		status = true
		local clipboard = type(setclipboard) == "function" and setclipboard or toclipboard
		local ok, result = pcall(clipboard, "https://discord.gg/ElumiaUI")
		label.Text = ok and result ~= false and "Invite copied" or "Copy unavailable"
		task.delay(1.5, function()
			if not button.Parent then return end
			label.Text = "Discord Invite"
			status = false
		end)
	end))
end

function ThemeEditor.resizeDimensions(viewport, origin, scale, startSize, delta)
	local maxWidth = math.max(1, math.min(1280, math.floor((viewport.X - origin.X - 8) / scale)))
	local maxHeight = math.max(1, math.min(900, math.floor((viewport.Y - origin.Y - 8) / scale)))
	return Vector2.new(
		math.clamp(math.round(startSize.X + delta.X / scale), math.min(600, maxWidth), maxWidth),
		math.clamp(math.round(startSize.Y + delta.Y / scale), math.min(400, maxHeight), maxHeight)
	)
end

function ThemeEditor.addResizeGrip(state, base, getViewport, applySize, save)
	local grip = Instance.new("TextButton")
	grip.Name = "ResizeGrip"
	grip.Text = ""
	grip.Active = true
	grip.AnchorPoint = Vector2.new(1, 1)
	grip.Position = UDim2.new(1, -5, 1, -5)
	grip.Size = UDim2.fromOffset(30, 30)
	grip.BackgroundTransparency = 1
	grip.BorderSizePixel = 0
	grip.ZIndex = 8
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = grip
	for row = 0, 2 do
		for column = 0, row do
			local dot = ThemeEditor.frame(grip, "GripDot", 2)
			dot.Size = UDim2.fromOffset(3, 3)
			dot.Position = UDim2.fromOffset(20 - column * 5, 10 + row * 5)
			dot.ZIndex = grip.ZIndex + 1
			ThemeEditor.bind(state, dot, "mark")
		end
	end
	grip.Parent = base
	state.resizeGrip = grip
	ThemeEditor.motion(state, grip, grip, "option", false)

	local drag
	local function update()
		if not drag or not drag.pointer or not base.Visible then return end
		local delta = drag.pointer - drag.start
		if not drag.target and delta.Magnitude < 3 then return end
		local size = ThemeEditor.resizeDimensions(getViewport(), drag.origin, drag.scale, drag.size, delta)
		if size == (drag.target or drag.size) then return end
		drag.target = size
		applySize(size, drag.origin, drag.scale)
	end

	local function finish()
		if not drag then return end
		local previous = drag
		drag = nil
		state.resizing = nil
		ThemeEditor.updateWeatherAnimation(state)
		if previous.render then previous.render:Disconnect() end
		if previous.target then save() end
	end

	grip.InputBegan:Connect(UIThread.callback(function(input)
		local kind = input.UserInputType
		if drag or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then return end
		local scale = base.BaseUIScale.Scale
		if scale <= 0 or base.AbsoluteSize.X <= 0 then return end
		drag = {
			input = input,
			touch = kind == Enum.UserInputType.Touch,
			start = input.Position,
			origin = base.AbsolutePosition - base.Parent.AbsolutePosition,
			size = base.AbsoluteSize / scale,
			scale = scale,
		}
		state.resizing = true
		ThemeEditor.updateWeatherAnimation(state)
	end))
	local moved = UserInputService.InputChanged:Connect(UIThread.callback(function(input)
		if not drag then return end
		if drag.touch and input ~= drag.input then return end
		if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		drag.pointer = input.Position
		if not drag.render then drag.render = RunService.RenderStepped:Connect(UIThread.callback(update)) end
	end))
	local ended = UserInputService.InputEnded:Connect(UIThread.callback(function(input)
		if not drag then return end
		if drag.touch and input ~= drag.input then return end
		if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if input.UserInputState ~= Enum.UserInputState.Cancel then
			if drag.touch then drag.pointer = input.Position end
			update()
		end
		finish()
	end))
	base:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(function()
		if not base.Visible then finish() end
	end))
	base.Destroying:Connect(UIThread.callback(function()
		if drag and drag.render then drag.render:Disconnect() end
		moved:Disconnect()
		ended:Disconnect()
	end))
end

function ThemeEditor.dragOverlay(root, widget, save, activate)
	widget.Active = true

	local function place(x, y)
		local area = root.AbsoluteSize
		local size = widget.AbsoluteSize
		if area.X <= 0 or area.Y <= 0 or size.X <= 0 or size.Y <= 0 then return end

		local margin = 8
		local minX = math.min(margin, math.max(0, area.X - size.X))
		local minY = math.min(margin, math.max(0, area.Y - size.Y))
		local left = math.clamp(x, minX, math.max(minX, area.X - size.X - margin))
		local top = math.clamp(y, minY, math.max(minY, area.Y - size.Y - margin))
		if widget.Position.X.Offset ~= left or widget.Position.Y.Offset ~= top then
			widget.Position = UDim2.fromOffset(left, top)
		end
	end

	local function clamp()
		if not widget.Parent then return end
		place(widget.Position.X.Offset, widget.Position.Y.Offset)
	end

	local drag, touchPress
	local suppressClick = false
	widget.InputBegan:Connect(UIThread.callback(function(input)
		local kind = input.UserInputType
		if drag or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then return end
		drag = {
			input = input,
			touch = kind == Enum.UserInputType.Touch,
			start = input.Position,
			position = widget.Position,
		}
		touchPress = drag.touch and input or nil
		suppressClick = false
	end))
	local moved = UserInputService.InputChanged:Connect(UIThread.callback(function(input)
		if not drag or not widget.Visible then return end
		if drag.touch and input ~= drag.input then return end
		if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		local delta = input.Position - drag.start
		if not suppressClick and delta.Magnitude < 5 then return end
		suppressClick = true
		place(drag.position.X.Offset + delta.X, drag.position.Y.Offset + delta.Y)
	end))
	local ended = UserInputService.InputEnded:Connect(UIThread.callback(function(input)
		if not drag then return end
		if drag.touch and input ~= drag.input then return end
		if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local start = drag.position
		drag = nil
		local position = widget.Position
		if suppressClick and position ~= start then
			save(position.X.Offset, position.Y.Offset)
		end
	end))

	if activate then
		widget.Activated:Connect(UIThread.callback(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.Touch and input ~= touchPress then return end
			local pointer = kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
			if not pointer or not suppressClick then activate() end
		end))
	end
	local changed = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(clamp))
	widget:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(clamp))
	widget.Destroying:Connect(UIThread.callback(function()
		moved:Disconnect()
		ended:Disconnect()
		changed:Disconnect()
	end))
	task.defer(clamp)
	return clamp
end

function ThemeEditor.bouncePage(state, page, reopening)
	local current = state.pageMotion
	if current then
		current.tween:Cancel()
		current.page.Position = UDim2.fromOffset(0, 0)
		state.pageMotion = nil
	end
	if not page or state.reduceMotion then return end

	page.Position = UDim2.fromOffset(0, reopening and 7 or 16)
	local easing = reopening and Enum.EasingStyle.Quad or Enum.EasingStyle.Back
	local duration = reopening and 0.14 or 0.24
	local tween = Tween(page, TweenInfo.new(duration, easing, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 0),
	})
	state.pageMotion = {page = page, tween = tween}
	tween:Play()
end

function ThemeEditor.windowControls(state, disabled)
	local frame = Instance.new("Frame")
	frame.Name = "WindowControls"
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -14, 0.5, 0)
	frame.Size = UDim2.fromOffset(0, 30)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = 3

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local buttons = {}
	for index, entry in ipairs({{"Minimize", "−"}, {"Exit", "×"}}) do
		local name, label = entry[1], entry[2]
		local button = Instance.new("TextButton")
		button.Name = name
		button.Text = label
		button.TextSize = 20
		button.TextColor3 = ThemeEditor.white
		button.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
		button.Size = UDim2.fromOffset(30, 30)
		button.LayoutOrder = index
		button.ZIndex = 3
		button.BorderSizePixel = 0
		button.Visible = not disabled or table.find(disabled, name) == nil
		button.Parent = frame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 7)
		corner.Parent = button
		ThemeEditor.motion(state, button, button, "action", true)
		buttons[name] = button
	end
	return frame, buttons.Minimize, buttons.Exit
end

function ThemeEditor.swatches(parent, palette)
	local strip = ThemeEditor.frame(parent, "PalettePreview", 4)
	strip.Size = UDim2.fromOffset(42, 16)
	strip.BackgroundColor3 = palette.sidebar
	for index, color in ipairs({palette.header, palette.accent, palette.accentEnd}) do
		local chip = ThemeEditor.frame(strip, "Swatch", 3)
		chip.Position = UDim2.fromOffset(2 + (index - 1) * 13, 2)
		chip.Size = UDim2.fromOffset(12, 12)
		chip.BackgroundColor3 = color
	end
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = palette.line
	border.Parent = strip
	return strip
end

function ThemeEditor.setControlGlow(state, enabled)
	state.controlGlow = enabled == true
	for object, kind in pairs(state.styles) do
		if object.Parent and (kind == "toggle" or kind == "slider") then
			ThemeEditor.style(state, object, kind)
		end
	end
end

function ThemeEditor.bind(state, object, kind)
	local previous = object:GetAttribute("ElumiaUIThemeRole")
	object:SetAttribute("ElumiaUIThemeRole", kind)
	state.styles[object] = kind
	ThemeEditor.style(state, object, kind)
	if previous ~= kind and kind == "field" and object:IsA("TextBox") then
		local function refresh()
			ThemeEditor.style(state, object, kind, true)
		end
		object.Focused:Connect(UIThread.callback(refresh))
		object.FocusLost:Connect(UIThread.callback(refresh))
	end
end

function ThemeEditor.trackText(state, object)
	if state.styles[object] then return end
	local kind = object:GetAttribute("ElumiaUIThemeRole")
	if kind then
		ThemeEditor.bind(state, object, kind)
	elseif (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox"))
		and object.TextColor3 == ThemeEditor.white then
		ThemeEditor.bind(state, object, "text")
	end
end

function ThemeEditor.apply(state, theme, report)
	state.theme = theme
	state.palette = ThemeEditor.palette(theme)
	for object, kind in pairs(state.styles) do
		if object.Parent then ThemeEditor.style(state, object, kind) end
	end
	state.backdropTheme = ThemeEditor.makeDraft(theme)
	ThemeEditor.applyWallpaper(state, theme.wallpaper, report)
	ThemeEditor.applyIcon(state, theme.icon)
	ThemeEditor.updateBackdrop(state)
end

function ThemeEditor.create(base, theme, root)
	local wallpaper, pattern = ThemeEditor.backdrop(base, 9)
	root = root or base
	local weatherLayer = Instance.new("Frame")
	weatherLayer.Name = "WeatherLayer"
	weatherLayer.BackgroundTransparency = 1
	weatherLayer.BorderSizePixel = 0
	weatherLayer.Position = UDim2.fromOffset(9, 0)
	weatherLayer.Size = UDim2.new(1, -18, 1, 0)
	weatherLayer.ClipsDescendants = true
	weatherLayer.Visible = false
	weatherLayer.ZIndex = 0
	weatherLayer.Parent = pattern.Parent

	local state = {
		base = base,
		theme = theme,
		wallpaper = wallpaper,
		pattern = pattern,
		weather = {
			layer = weatherLayer,
			screen = root:IsA("ScreenGui") and root or nil,
			request = 0,
			pool = {},
		},
		palette = ThemeEditor.palette(theme),
		wallpaperRequest = 0,
		iconRequest = 0,
		custom = {},
		overlayPositions = {},
		styles = {},
		hovered = setmetatable({}, {__mode = "k"}),
		transitions = setmetatable({}, {__mode = "kv"}),
	}
	root.DescendantAdded:Connect(UIThread.callback(function(object)
		ThemeEditor.trackText(state, object)
	end))
	root.DescendantRemoving:Connect(UIThread.callback(function(object)
		state.styles[object] = nil
		state.hovered[object] = nil
		local transition = state.transitions[object]
		if transition then transition:Cancel() end
		state.transitions[object] = nil
	end))
	local function updateWeather()
		ThemeEditor.updateWeatherAnimation(state)
	end
	base:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(updateWeather))
	if state.weather.screen then
		state.weather.screen:GetPropertyChangedSignal("Enabled"):Connect(UIThread.callback(updateWeather))
	end
	base.Destroying:Connect(UIThread.callback(function()
		state.weather.disposed = true
		if state.weather.render then
			state.weather.render:Disconnect()
			state.weather.render = nil
		end
	end))
	ThemeEditor.updateBackdrop(state, ThemeEditor.makeDraft(theme))
	ThemeEditor.applyWallpaper(state, theme.wallpaper)
	ThemeEditor.applyIcon(state, theme.icon)
	return state
end

function ThemeEditor.refreshOptions(state)
	local dropdown = state.dropdown
	if not dropdown then return end
	local names = {}
	for name in pairs(state.custom) do names[#names + 1] = name end
	table.sort(names)
	local options = table.clone(ThemeEditor.presets)
	for _, name in ipairs(names) do options[#options + 1] = name end
	dropdown:ClearOptions()
	dropdown:InsertOptions(options)
end

function ThemeEditor.remember(state, window, save, debounce)
	state.draftEdited = true
	if state.draftSave then
		task.cancel(state.draftSave)
		state.draftSave = nil
	end
	local function persist()
		state.draftSave = nil
		if not save() and not state.themeSaveWarning then
			state.themeSaveWarning = true
			window:Notify({Title = "Themes", Description = "Could not save this appearance to the device.", Duration = 4})
		end
	end
	if debounce then
		state.draftSave = task.delay(0.3, persist)
	else
		persist()
	end
end

function ThemeEditor.build(section, state, window, save)
	local function notify(message)
		window:Notify({Title = "Themes", Description = message, Duration = 4})
	end
	local function remember(debounce)
		ThemeEditor.remember(state, window, save, debounce)
	end
	local name = section:Input({Name = "Theme Name", Placeholder = "Name", CharacterLimit = 24})
	local pickers = {}
	local function preview()
		local theme = ThemeEditor.preview(state.draft)
		theme.wallpaper = state.pendingWallpaper or theme.wallpaper
		theme.icon = state.pendingIcon or theme.icon
		window:SetTheme(theme)
	end
	for _, field in ipairs(ThemeEditor.colors) do
		local key = field.key
		pickers[key] = section:Colorpicker({
			Name = field.label,
			Default = state.draft[key],
			Callback = function(color)
				state.draft[key] = color
				preview()
				remember(true)
			end,
		})
	end
	local gradients = section:Toggle({
		Name = "Color Blends",
		Default = state.draft.gradients,
		Callback = function(enabled)
			if state.draft.gradients == enabled then return end
			state.draft.gradients = enabled
			preview()
			remember(false)
		end,
	})
	local wallpaper = section:Input({Name = "Wallpaper", Placeholder = "Roblox image or decal ID", CharacterLimit = 2048})
	local adjustments = {}
	local function slider(field)
		local key = field.key
		adjustments[key] = section:Slider({
			Name = field.label,
			Default = state.draft[key],
			Minimum = field.min,
			Maximum = field.max,
			Precision = 2,
			Callback = function(value)
				state.draft[key] = value
				ThemeEditor.updateBackdrop(state, state.draft)
				remember(true)
			end,
		})
	end
	for _, field in ipairs(ThemeEditor.adjustments) do
		if not field.weather and field.key ~= "patternStrength" then slider(field) end
	end
	section:Button({Name = "Reset Framing", Callback = function()
		state.draft.wallpaperZoom = 1
		state.draft.wallpaperX = 0
		state.draft.wallpaperY = 0
		adjustments.wallpaperZoom:UpdateValue(1)
		adjustments.wallpaperX:UpdateValue(0)
		adjustments.wallpaperY:UpdateValue(0)
		ThemeEditor.updateBackdrop(state, state.draft)
		remember(false)
	end})
	section:Button({Name = "Apply Wallpaper", Callback = function()
		local source = ThemeEditor.imageAsset(wallpaper:GetInput())
		if not source then
			notify("Enter a Roblox image or decal ID or link.")
			return
		end
		state.pendingWallpaper = source
		local theme = ThemeEditor.preview(state.draft)
		theme.wallpaper = source
		theme.icon = state.pendingIcon or theme.icon
		window:SetTheme(theme, function(message)
			if state.pendingWallpaper ~= source then return end
			state.pendingWallpaper = nil
			if message then
				preview()
				notify(message)
			else
				state.draft.wallpaper = source
				remember(false)
			end
		end)
	end})
	section:Button({Name = "Clear Wallpaper", Callback = function()
		wallpaper:UpdateText("")
		state.pendingWallpaper = nil
		state.draft.wallpaper = nil
		preview()
		remember(false)
	end})
	local pattern = section:Dropdown({
		Name = "Pattern",
		Options = table.clone(ThemeEditor.patterns),
		Default = table.find(ThemeEditor.patterns, state.draft.pattern),
		Required = true,
		Callback = function(value)
			if not value or state.draft.pattern == value then return end
			state.draft.pattern = value
			ThemeEditor.updateBackdrop(state, state.draft)
			remember(false)
		end,
	})
	slider(ThemeEditor.adjustments[#ThemeEditor.adjustments])
	local icon = section:Input({Name = "Hub Icon", Placeholder = "Roblox image or decal ID", CharacterLimit = 2048})
	section:Button({Name = "Apply Hub Icon", Callback = function()
		local source = ThemeEditor.imageAsset(icon:GetInput())
		if not source then
			notify("Enter a Roblox image or decal ID or link.")
			return
		end
		state.pendingIcon = source
		ThemeEditor.applyIcon(state, source, function(message)
			if state.pendingIcon ~= source then return end
			state.pendingIcon = nil
			if message then
				preview()
				notify(message)
			else
				state.draft.icon = source
				remember(false)
			end
		end)
	end})
	section:Button({Name = "Reset Hub Icon", Callback = function()
		state.pendingIcon = nil
		state.draft.icon = nil
		icon:UpdateText("")
		ThemeEditor.applyIcon(state, nil)
		remember(false)
	end})
	section:Button({Name = "Save Theme", Callback = function()
		if state.pendingWallpaper or state.pendingIcon or state.pendingWeatherIcon then
			notify("Wait for the theme images to load.")
			return
		end
		local selected = ThemeEditor.cleanName(name:GetInput())
		if not selected then
			notify("Use a new name with letters, numbers, spaces, hyphens or underscores.")
			return
		end
		local count = 0
		for existing in pairs(state.custom) do
			if existing:lower() == selected:lower() then selected = existing end
			count += 1
		end
		if count >= 32 and not state.custom[selected] then
			notify("Delete a theme to make room for another.")
			return
		end
		state.custom[selected] = ThemeEditor.preview(state.draft)
		state.updatingDropdown = true
		ThemeEditor.refreshOptions(state)
		state.dropdown:UpdateSelection(selected)
		state.updatingDropdown = false
		if not save() then notify("Could not save your theme to this device.") end
	end})
	section:Button({Name = "Delete Theme", Callback = function()
		if not state.custom[state.selected] then
			notify("Choose a saved theme first.")
			return
		end
		state.custom[state.selected] = nil
		state.updatingDropdown = true
		ThemeEditor.refreshOptions(state)
		state.dropdown:UpdateSelection("Dark")
		state.updatingDropdown = false
		if not save() then notify("Could not update saved themes on this device.") end
	end})
	state.refreshEditor = function()
		name:UpdateText(state.custom[state.selected] and state.selected or "")
		wallpaper:UpdateText(state.draft.wallpaper or "")
		icon:UpdateText(state.draft.icon or "")
		for key, adjustment in pairs(adjustments) do
			adjustment:UpdateValue(state.draft[key])
		end
		pattern:UpdateSelection(state.draft.pattern)
		if gradients:GetState() ~= state.draft.gradients then gradients:UpdateState(state.draft.gradients) end
		for key, picker in pairs(pickers) do
			picker:SetColor(state.draft[key], true)
		end
	end
	state.refreshEditor()
end

function ThemeEditor.buildWeather(section, state, window, save)
	local function notify(message)
		window:Notify({Title = "Weather", Description = message, Duration = 4})
	end
	local function apply(debounce)
		ThemeEditor.updateBackdrop(state, state.draft)
		ThemeEditor.remember(state, window, save, debounce)
	end

	local custom = {}
	local function showCustom(mode)
		for _, control in ipairs(custom) do control:SetVisibility(mode == "Custom") end
	end

	local mode = section:Dropdown({
		Name = "Effect",
		Options = table.clone(ThemeEditor.weatherModes),
		Default = table.find(ThemeEditor.weatherModes, state.draft.weatherMode),
		Required = true,
		Callback = function(value)
			showCustom(value)
			if not value or state.draft.weatherMode == value then return end
			state.pendingWeatherIcon = nil
			state.draft.weatherMode = value
			apply(false)
		end,
	})

	local sliders = {}
	for _, field in ipairs(ThemeEditor.adjustments) do
		if field.weather then
			local key = field.key
			sliders[key] = section:Slider({
				Name = field.label,
				Minimum = field.min,
				Maximum = field.max,
				Default = state.draft[key],
				DisplayMethod = "Round",
				Precision = 0,
				Callback = function(value)
					state.draft[key] = math.round(value)
					apply(true)
				end,
			})
		end
	end

	local icon = section:Input({Name = "Weather Icon", Placeholder = "Roblox image or decal ID", CharacterLimit = 2048})
	custom[1] = icon
	custom[2] = section:Button({Name = "Apply Weather Icon", Callback = function()
		local source = ThemeEditor.imageAsset(icon:GetInput())
		if not source then
			notify("Enter a Roblox image or decal ID or link.")
			return
		end
		state.pendingWeatherIcon = source
		ThemeEditor.applyWeatherIcon(state, source, function(message)
			if state.pendingWeatherIcon ~= source then return end
			state.pendingWeatherIcon = nil
			if message then
				ThemeEditor.updateBackdrop(state, state.draft)
				notify(message)
			else
				state.draft.weatherIcon = source
				apply(false)
			end
		end)
		ThemeEditor.updateWeatherAnimation(state)
	end})
	custom[3] = section:Button({Name = "Clear Weather Icon", Callback = function()
		state.pendingWeatherIcon = nil
		state.draft.weatherIcon = nil
		icon:UpdateText("")
		apply(false)
	end})

	state.refreshWeather = function()
		mode:UpdateSelection(state.draft.weatherMode)
		icon:UpdateText(state.draft.weatherIcon or "")
		for key, slider in pairs(sliders) do
			slider:UpdateValue(state.draft[key])
		end
	end
	state.refreshWeather()
end

function ElumiaUI:Window(Settings)
	local WindowFunctions = {Settings = Settings}
	local disableAutoExecute = Settings.DisableAutoExecute == true or Settings.disableAutoExecute == true
	local disableAutoRejoin = Settings.DisableAutoRejoin == true or Settings.disableAutoRejoin == true
	local ownerAttribute = type(Settings.OwnerAttribute) == "string" and Settings.OwnerAttribute ~= "" and Settings.OwnerAttribute or nil
	if Settings.AcrylicBlur ~= nil then
		acrylicBlur = Settings.AcrylicBlur
	else
		acrylicBlur = true
	end

	local _autoExecEnabled  = false
	local _autoExecQueued   = false
	if disableAutoExecute then
		getgenv().__ELUMIAUI_AUTOEXEC_ENABLED = false
	end
	local _AUTO_EXEC_LOADER = [[
getgenv().__ELUMIAUI_AUTOEXEC_QUEUED = nil
if getgenv().__ELUMIAUI_AUTOEXEC_ENABLED ~= false then
	task.wait(2)
	loadstring(game:HttpGet("https://raw.githubusercontent.com/ElumiaUI/ElumiaUI/refs/heads/main/loader"))()
end]]

	local function _autoExecQueueFunction()
		if type(queue_on_teleport) == "function" then return queue_on_teleport end
		if type(getgenv) == "function" then
			local g = getgenv()
			if type(g.queue_on_teleport) == "function" then return g.queue_on_teleport end
		end
		return nil
	end

	local function _autoExecApply(enabled)
		_autoExecEnabled = enabled
		getgenv().__ELUMIAUI_AUTOEXEC_ENABLED = _autoExecEnabled
		if not _autoExecEnabled then return end
		if _autoExecQueued or (getgenv().__ELUMIAUI_AUTOEXEC_QUEUED == true) then return end
		local queueFn = _autoExecQueueFunction()
		if not queueFn then
			WindowFunctions:Notify({
				Title = "Auto Execute",
				Description = "Your executor does not expose queue_on_teleport.",
			})
			return
		end
		local ok, err = pcall(queueFn, _AUTO_EXEC_LOADER)
		if ok then
			_autoExecQueued = true
			getgenv().__ELUMIAUI_AUTOEXEC_QUEUED = true
		else
			WindowFunctions:Notify({
				Title = "Auto Execute",
				Description = "Failed to queue loader: " .. tostring(err),
			})
		end
	end

	local _autoRejoinEnabled  = false
	local _autoRejoinConn     = nil

	local function _findRejoinServer()
		local hs = ElumiaUI.GetService("HttpService")
		local tp = ElumiaUI.GetService("TeleportService")
		local cursor = ""
		for _ = 1, 5 do
			local url = "https://games.roblox.com/v1/games/"
				.. tostring(game.PlaceId)
				.. "/servers/Public?sortOrder=Asc&limit=100"
			if cursor ~= "" then
				url = url .. "&cursor=" .. hs:UrlEncode(cursor)
			end
			local ok, resp = pcall(function()
				return game:HttpGet(url)
			end)
			local body = ok and resp
			if type(body) == "string" then
				local dok, data = pcall(hs.JSONDecode, hs, body)
				if dok and type(data) == "table" and type(data.data) == "table" then
					for _, srv in ipairs(data.data) do
						if type(srv) == "table"
							and type(srv.id) == "string"
							and srv.id ~= game.JobId
							and tonumber(srv.playing)
							and tonumber(srv.maxPlayers)
							and tonumber(srv.playing) < tonumber(srv.maxPlayers)
						then
							return srv.id
						end
					end
					cursor = type(data.nextPageCursor) == "string" and data.nextPageCursor or ""
					if cursor == "" then break end
				end
			end
			task.wait(0.5)
		end
	end

	local _rejoinInProgress = false
	local function _doRejoin()
		if _rejoinInProgress then return end
		_rejoinInProgress = true
		task.wait(0.4)
		local tp = ElumiaUI.GetService("TeleportService")
		local lp = ElumiaUI.GetService("Players").LocalPlayer
		local serverId = _findRejoinServer()
		if serverId then
			local ok = pcall(tp.TeleportToPlaceInstance, tp, game.PlaceId, serverId, lp)
			if ok then return end
		end
		local ok2 = pcall(tp.Teleport, tp, game.PlaceId, lp)
		if not ok2 then
			_rejoinInProgress = false
		end
	end

	local function _autoRejoinApply(enabled)
		if disableAutoRejoin then
			_autoRejoinEnabled = false
			if _autoRejoinConn then
				_autoRejoinConn:Disconnect()
				_autoRejoinConn = nil
			end
			return
		end
		_autoRejoinEnabled = enabled
		if _autoRejoinConn then
			_autoRejoinConn:Disconnect()
			_autoRejoinConn = nil
		end
		if not _autoRejoinEnabled then return end
		local cg
		pcall(function() cg = game:GetService("CoreGui") end)
		if not cg then return end
		_autoRejoinConn = cg.DescendantAdded:Connect(UIThread.callback(function(desc)
			if desc.Name == "ErrorPrompt" and _autoRejoinEnabled then
				task.wait(0.15)
				task.spawn(_doRejoin)
			end
		end))
	end

	local theme = resolveTheme(Settings)

	local elumiaUI = GetGui(Settings.GuiParent)
	if ownerAttribute then
		pcall(function() elumiaUI:SetAttribute(ownerAttribute, true) end)
	end

	local notifications = Instance.new("Frame")
	notifications.Name = "Notifications"
	notifications.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	notifications.BackgroundTransparency = 1
	notifications.BorderColor3 = Color3.fromRGB(0, 0, 0)
	notifications.BorderSizePixel = 0
	notifications.Size = UDim2.fromScale(1, 1)
	notifications.Parent = elumiaUI
	notifications.ZIndex = 2

	local notificationsUIListLayout = Instance.new("UIListLayout")
	notificationsUIListLayout.Name = "NotificationsUIListLayout"
	notificationsUIListLayout.Padding = UDim.new(0, 10)
	notificationsUIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	notificationsUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	notificationsUIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	notificationsUIListLayout.Parent = notifications

	local notificationsUIPadding = Instance.new("UIPadding")
	notificationsUIPadding.Name = "NotificationsUIPadding"
	notificationsUIPadding.PaddingBottom = UDim.new(0, 10)
	notificationsUIPadding.PaddingLeft = UDim.new(0, 10)
	notificationsUIPadding.PaddingRight = UDim.new(0, 10)
	notificationsUIPadding.PaddingTop = UDim.new(0, 10)
	notificationsUIPadding.Parent = notifications

	local base = Instance.new("Frame")
	base.Name = "Base"
	base.Active = true
	base.ClipsDescendants = true
	base.AnchorPoint = Vector2.new(0.5, 0.5)
	base.BackgroundColor3 = theme.base
	base.BackgroundTransparency = ThemeEditor.windowTransparency(theme, acrylicBlur)
	base.BorderColor3 = Color3.fromRGB(0, 0, 0)
	base.BorderSizePixel = 0
	base.Position = UDim2.fromScale(0.5, 0.5)
	local _windowBaseSize = Settings.Size or UDim2.fromOffset(740, 560)
	base.Size = _windowBaseSize

	local baseUIScale = Instance.new("UIScale")
	baseUIScale.Name = "BaseUIScale"
	baseUIScale.Parent = base
	local _manualScale = false
	local _viewportConnection = nil
	local compactGui = nil

	local function getViewportSize()
		local camera = Workspace and Workspace.CurrentCamera
		return camera and camera.ViewportSize or Vector2.new(1280, 720)
	end

	local function calculateAutomaticScale()
		local viewport = getViewportSize()
		local width = _windowBaseSize.X.Offset > 0 and _windowBaseSize.X.Offset or 740
		local height = _windowBaseSize.Y.Offset > 0 and _windowBaseSize.Y.Offset or 560
		local horizontalMargin = UserInputService.TouchEnabled and 24 or 40
		local verticalMargin = UserInputService.TouchEnabled and 36 or 56
		return math.clamp(math.min(
			(viewport.X - horizontalMargin) / width,
			(viewport.Y - verticalMargin) / height,
			1
		), 0.5, 1)
	end

	local _appliedScale = calculateAutomaticScale()
	baseUIScale.Scale = _appliedScale

	local function clampWindowToViewport()
		local viewport = getViewportSize()
		local width = (_windowBaseSize.X.Offset > 0 and _windowBaseSize.X.Offset or 740) * _appliedScale
		local height = (_windowBaseSize.Y.Offset > 0 and _windowBaseSize.Y.Offset or 560) * _appliedScale
		local halfWidth, halfHeight = width / 2, height / 2
		local margin = 8
		local currentCenter = base.AbsolutePosition - elumiaUI.AbsolutePosition + base.AbsoluteSize / 2
		if currentCenter.X == 0 and currentCenter.Y == 0 then
			currentCenter = viewport / 2
		end
		local minX, maxX = halfWidth + margin, viewport.X - halfWidth - margin
		local minY, maxY = halfHeight + margin, viewport.Y - halfHeight - margin
		local x = minX > maxX and viewport.X / 2 or math.clamp(currentCenter.X, minX, maxX)
		local y = minY > maxY and viewport.Y / 2 or math.clamp(currentCenter.Y, minY, maxY)
		base.Position = UDim2.fromOffset(x, y)
	end

	local function applyAutomaticScale()
		if _manualScale then return end
		_appliedScale = calculateAutomaticScale()
		baseUIScale.Scale = _appliedScale
		task.defer(clampWindowToViewport)
	end

	local baseUICorner = Instance.new("UICorner")
	baseUICorner.Name = "BaseUICorner"
	baseUICorner.CornerRadius = UDim.new(0, 14)
	baseUICorner.Parent = base

	local baseUIStroke = Instance.new("UIStroke")
	baseUIStroke.Name = "BaseUIStroke"
	baseUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	baseUIStroke.Color = theme.stroke
	baseUIStroke.Transparency = theme.strokeTrans or 0.80
	baseUIStroke.Parent = base

	local baseGradientFrame = Instance.new("Frame")
	baseGradientFrame.Name = "BaseGradientFrame"
	baseGradientFrame.Size = UDim2.fromScale(1, 1)
	baseGradientFrame.BorderSizePixel = 0
	baseGradientFrame.ZIndex = 0
	baseGradientFrame.Parent = base

	local baseGradientCorner = Instance.new("UICorner")
	baseGradientCorner.CornerRadius = UDim.new(0, 14)
	baseGradientCorner.Parent = baseGradientFrame

	local baseGradient = Instance.new("UIGradient")
	baseGradient.Name = "BaseGradient"
	baseGradient.Rotation = 38
	baseGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,    theme.gradientStart or 0.72),
		NumberSequenceKeypoint.new(0.50, 1),
		NumberSequenceKeypoint.new(1,    1),
	})
	baseGradient.Parent = baseGradientFrame

	local appearance = ThemeEditor.create(base, theme, elumiaUI)
	appearance.acrylic = acrylicBlur == true
	ThemeEditor.bind(appearance, baseGradientFrame, "windowWash")
	local sidebar = Instance.new("Frame")
	sidebar.Name = "Sidebar"
	sidebar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	sidebar.BackgroundTransparency = 1
	sidebar.BorderColor3 = Color3.fromRGB(0, 0, 0)
	sidebar.BorderSizePixel = 0
	sidebar.Position = UDim2.fromScale(-3.52e-08, 4.69e-08)
	sidebar.Size = UDim2.fromScale(0.26, 1)
	ThemeEditor.bind(appearance, sidebar, "sidebar")
	do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = baseUICorner.CornerRadius
		corner.Parent = sidebar
	end

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.AnchorPoint = Vector2.new(1, 0)
	divider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	divider.BackgroundTransparency = 0.9
	divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
	divider.BorderSizePixel = 0
	divider.Position = UDim2.fromScale(1, 0)
	divider.Size = UDim2.new(0, 1, 1, 0)
	divider.Parent = sidebar

	local dividerInteract = Instance.new("TextButton")
	dividerInteract.Name = "DividerInteract"
	dividerInteract.AnchorPoint = Vector2.new(0.5, 0)
	dividerInteract.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	dividerInteract.BackgroundTransparency = 1
	dividerInteract.BorderColor3 = Color3.fromRGB(0, 0, 0)
	dividerInteract.BorderSizePixel = 0
	dividerInteract.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
	dividerInteract.Position = UDim2.fromScale(0.5, 0)
	dividerInteract.Size = UDim2.new(1, 6, 1, 0)
	dividerInteract.Text = ""
	dividerInteract.TextColor3 = Color3.fromRGB(0, 0, 0)
	dividerInteract.TextSize = 14
	dividerInteract.Parent = divider

	local windowControls, minimize, exit = ThemeEditor.windowControls(appearance, Settings.DisabledWindowControls)

	local information = Instance.new("Frame")
	information.Name = "Information"
	information.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	information.BackgroundTransparency = 1
	information.BorderColor3 = Color3.fromRGB(0, 0, 0)
	information.BorderSizePixel = 0
	information.Position = UDim2.fromOffset(0, 0)
	information.Size = UDim2.new(1, 0, 0, 63)

	local divider2 = Instance.new("Frame")
	divider2.Name = "Divider"
	divider2.AnchorPoint = Vector2.new(0, 1)
	divider2.BackgroundTransparency = 0.42
	divider2.BorderColor3 = Color3.fromRGB(0, 0, 0)
	divider2.BorderSizePixel = 0
	divider2.Position = UDim2.fromScale(0, 1)
	divider2.Size = UDim2.new(1, 0, 0, 1)
	divider2.Parent = information
	ThemeEditor.bind(appearance, divider2, "line")

	local informationHolder = Instance.new("Frame")
	informationHolder.Name = "InformationHolder"
	informationHolder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	informationHolder.BackgroundTransparency = 1
	informationHolder.BorderColor3 = Color3.fromRGB(0, 0, 0)
	informationHolder.BorderSizePixel = 0
	informationHolder.Position = UDim2.fromOffset(8, 6)
	informationHolder.Size = UDim2.new(1, -16, 1, -13)
	ThemeEditor.bind(appearance, informationHolder, "panel")
	do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = informationHolder
	end

	local informationHolderUIPadding = Instance.new("UIPadding")
	informationHolderUIPadding.Name = "InformationHolderUIPadding"
	informationHolderUIPadding.PaddingLeft = UDim.new(0, 7)
	informationHolderUIPadding.PaddingRight = UDim.new(0, 5)
	informationHolderUIPadding.Parent = informationHolder

	local headerRow = Instance.new("Frame")
	headerRow.Name = "HeaderRow"
	headerRow.BackgroundTransparency = 1
	headerRow.BorderSizePixel = 0
	headerRow.Size = UDim2.fromScale(1, 1)

	local headerRowLayout = Instance.new("UIListLayout")
	headerRowLayout.FillDirection = Enum.FillDirection.Horizontal
	headerRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	headerRowLayout.Padding = UDim.new(0, 8)
	headerRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	headerRowLayout.Parent = headerRow

	local elumiasLogo = Instance.new("ImageButton")
	elumiasLogo.Name = "ElumiasLogo"
	elumiasLogo.AutoButtonColor = false
	elumiasLogo.Active = true
	elumiasLogo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	elumiasLogo.BackgroundTransparency = 1
	elumiasLogo.BorderSizePixel = 0
	elumiasLogo.Size = UDim2.fromOffset(41, 41)
	elumiasLogo.Image = appearance.iconAsset or ThemeEditor.defaultIcon
	elumiasLogo.ImageTransparency = 1
	elumiasLogo.ScaleType = Enum.ScaleType.Crop
	appearance.headerIcon = elumiasLogo
	elumiasLogo.LayoutOrder = 0

	local elumiasLogoLabel = Instance.new("TextLabel")
	elumiasLogoLabel.Name = "LogoLabel"
	elumiasLogoLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	elumiasLogoLabel.Position = UDim2.fromScale(0.5, 0.5)
	elumiasLogoLabel.Size = UDim2.fromScale(0.92, 0.92)
	elumiasLogoLabel.BackgroundTransparency = 1
	elumiasLogoLabel.Font = Enum.Font.GothamBold
	elumiasLogoLabel.Text = "Elumias"
	elumiasLogoLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	elumiasLogoLabel.TextSize = 10
	elumiasLogoLabel.ZIndex = elumiasLogo.ZIndex + 1
	elumiasLogoLabel.Parent = elumiasLogo

	local elumiasLogoCorner = Instance.new("UICorner")
	elumiasLogoCorner.CornerRadius = UDim.new(1, 0)
	elumiasLogoCorner.Parent = elumiasLogo

	local elumiasLogoStroke = Instance.new("UIStroke")
	elumiasLogoStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	elumiasLogoStroke.Thickness = 1.5
	elumiasLogoStroke.Transparency = 0.16
	elumiasLogoStroke.Parent = elumiasLogo
	ThemeEditor.bind(appearance, elumiasLogoStroke, "brandRing")

	elumiasLogo.Parent = headerRow

	local headerTextStack = Instance.new("Frame")
	headerTextStack.Name = "HeaderTextStack"
	headerTextStack.BackgroundTransparency = 1
	headerTextStack.BorderSizePixel = 0
	headerTextStack.LayoutOrder = 1
	headerTextStack.Size = UDim2.new(1, -49, 0, 0)
	headerTextStack.AutomaticSize = Enum.AutomaticSize.Y

	local headerTextLayout = Instance.new("UIListLayout")
	headerTextLayout.Padding = UDim.new(0, 1)
	headerTextLayout.SortOrder = Enum.SortOrder.LayoutOrder
	headerTextLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	headerTextLayout.Parent = headerTextStack

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	title.Text = "Elumia"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 19
	title.TextTransparency = 0.05
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Top
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.BackgroundTransparency = 1
	title.BorderSizePixel = 0
	title.LayoutOrder = 0
	title.Size = UDim2.new(1, 0, 0, 0)
	title.Parent = headerTextStack

	local gameTitle = Instance.new("TextLabel")
	gameTitle.Name = "GameTitle"
	gameTitle.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
	gameTitle.Text = Settings.Title or ""
	gameTitle.TextColor3 = ThemeEditor.white
	gameTitle.TextSize = 11
	gameTitle.TextTransparency = 0.28
	gameTitle.TextTruncate = Enum.TextTruncate.AtEnd
	gameTitle.TextXAlignment = Enum.TextXAlignment.Left
	gameTitle.BackgroundTransparency = 1
	gameTitle.LayoutOrder = 1
	gameTitle.Size = UDim2.new(1, 0, 0, 15)
	gameTitle.Visible = gameTitle.Text ~= ""
	gameTitle.Parent = headerTextStack

	headerTextStack.Parent = headerRow
	headerRow.Parent = informationHolder
	informationHolder.Parent = information
	information.Parent = sidebar

	local sidebarGroup = Instance.new("Frame")
	sidebarGroup.Name = "SidebarGroup"
	sidebarGroup.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	sidebarGroup.BackgroundTransparency = 1
	sidebarGroup.BorderColor3 = Color3.fromRGB(0, 0, 0)
	sidebarGroup.BorderSizePixel = 0
	sidebarGroup.Position = UDim2.fromOffset(0, 63)
	sidebarGroup.Size = UDim2.new(1, 0, 1, -63)

	local sidebarGroupUIPadding = Instance.new("UIPadding")
	sidebarGroupUIPadding.Name = "SidebarGroupUIPadding"
	sidebarGroupUIPadding.PaddingLeft = UDim.new(0, 10)
	sidebarGroupUIPadding.PaddingRight = UDim.new(0, 10)
	sidebarGroupUIPadding.PaddingTop = UDim.new(0, 10)
	sidebarGroupUIPadding.PaddingBottom = UDim.new(0, 10)
	sidebarGroupUIPadding.Parent = sidebarGroup

	local tabSwitchers = Instance.new("Frame")
	tabSwitchers.Name = "TabSwitchers"
	tabSwitchers.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	tabSwitchers.BackgroundTransparency = 1
	tabSwitchers.BorderColor3 = Color3.fromRGB(0, 0, 0)
	tabSwitchers.BorderSizePixel = 0
	tabSwitchers.Size = UDim2.new(1, 0, 1, -52)

	local tabSwitchersScrollingFrame = Instance.new("ScrollingFrame")
	tabSwitchersScrollingFrame.Name = "TabSwitchersScrollingFrame"
	tabSwitchersScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tabSwitchersScrollingFrame.BottomImage = ""
	tabSwitchersScrollingFrame.CanvasSize = UDim2.new()
	tabSwitchersScrollingFrame.ScrollBarImageTransparency = 0.8
	tabSwitchersScrollingFrame.ScrollBarThickness = 1
	tabSwitchersScrollingFrame.TopImage = ""
	tabSwitchersScrollingFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	tabSwitchersScrollingFrame.BackgroundTransparency = 1
	tabSwitchersScrollingFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	tabSwitchersScrollingFrame.BorderSizePixel = 0
	tabSwitchersScrollingFrame.Size = UDim2.fromScale(1, 1)

	local tabSwitchersScrollingFrameUIListLayout = Instance.new("UIListLayout")
	tabSwitchersScrollingFrameUIListLayout.Name = "TabSwitchersScrollingFrameUIListLayout"
	tabSwitchersScrollingFrameUIListLayout.Padding = UDim.new(0, 17)
	tabSwitchersScrollingFrameUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabSwitchersScrollingFrameUIListLayout.Parent = tabSwitchersScrollingFrame

	local tabSwitchersScrollingFrameUIPadding = Instance.new("UIPadding")
	tabSwitchersScrollingFrameUIPadding.Name = "TabSwitchersScrollingFrameUIPadding"
	tabSwitchersScrollingFrameUIPadding.PaddingTop = UDim.new(0, 2)
	tabSwitchersScrollingFrameUIPadding.Parent = tabSwitchersScrollingFrame

	tabSwitchersScrollingFrame.Parent = tabSwitchers
	tabSwitchers.Parent = sidebarGroup

	ThemeEditor.addDiscordFooter(appearance, sidebarGroup)

	local keyTimerInfoLabel
	local settingsTabFunctions = nil
	local content


	function WindowFunctions:GetSettingsTab()
		return settingsTabFunctions
	end
	sidebarGroup.Parent = sidebar
	sidebar.Parent = base

	content = Instance.new("Frame")
	content.Name = "Content"
	content.AnchorPoint = Vector2.new(1, 0)
	content.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	content.BackgroundTransparency = 1
	content.BorderColor3 = Color3.fromRGB(0, 0, 0)
	content.BorderSizePixel = 0
	content.Position = UDim2.fromScale(1, 4.69e-08)
	content.Size = UDim2.fromScale(0.74, 1)

	local resizingContent = false
	local initialMouseX, initialSidebarWidth

	local TweenSettings = {
		DefaultTransparency = 0.9,
		HoverTransparency = 0.85,

		EasingStyle = Enum.EasingStyle.Sine
	}

	local function ChangeState(State)
		Tween(divider, TweenInfo.new(0.2, TweenSettings.EasingStyle), {
			BackgroundTransparency = State == "Idle" and TweenSettings.DefaultTransparency or TweenSettings.HoverTransparency
		}):Play()
	end

	dividerInteract.MouseEnter:Connect(UIThread.callback(function()
		ChangeState("Hover")
	end))
	dividerInteract.MouseLeave:Connect(UIThread.callback(function()
		ChangeState("Idle")
	end))

	dividerInteract.MouseButton1Down:Connect(UIThread.callback(function()
		resizingContent = true
		initialMouseX = UserInputService:GetMouseLocation().X
		initialSidebarWidth = sidebar.AbsoluteSize.X
	end))

	UserInputService.InputEnded:Connect(UIThread.callback(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and resizingContent then
			resizingContent = false
			if appearance.sidebarRatio and appearance.persistUI then appearance.persistUI() end
		end
	end))

	UserInputService.InputChanged:Connect(UIThread.callback(function(input)
		if resizingContent and input.UserInputType == Enum.UserInputType.MouseMovement then
			if type(initialMouseX) ~= "number" or type(initialSidebarWidth) ~= "number" then
				resizingContent = false
				return
			end
			local width = base.AbsoluteSize.X
			if width <= 0 then return end
			local delta = UserInputService:GetMouseLocation().X - initialMouseX
			local fraction = (initialSidebarWidth + delta) / width
			local ratio = math.abs(fraction - 0.26) < 0.02 and 0.26 or math.clamp(fraction, 0.20, 0.38)
			if sidebar.Size.X.Scale == ratio then return end
			appearance.sidebarRatio = ratio

			sidebar.Size = UDim2.fromScale(ratio, 1)
			content.Size = UDim2.fromScale(1 - ratio, 1)
		end
	end))

	local topbar = Instance.new("Frame")
	topbar.Name = "Topbar"
	topbar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topbar.BackgroundTransparency = 1
	topbar.BorderColor3 = Color3.fromRGB(0, 0, 0)
	topbar.BorderSizePixel = 0
	topbar.Size = UDim2.new(1, 0, 0, 63)

	local divider4 = Instance.new("Frame")
	divider4.Name = "Divider"
	divider4.AnchorPoint = Vector2.new(0, 1)
	divider4.BackgroundTransparency = 0.42
	divider4.BorderColor3 = Color3.fromRGB(0, 0, 0)
	divider4.BorderSizePixel = 0
	divider4.Position = UDim2.fromScale(0, 1)
	divider4.Size = UDim2.new(1, 0, 0, 1)
	divider4.Parent = topbar
	ThemeEditor.bind(appearance, divider4, "line")

	local elements = Instance.new("Frame")
	elements.Name = "Elements"
	elements.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	elements.BackgroundTransparency = 1
	elements.BorderColor3 = Color3.fromRGB(0, 0, 0)
	elements.BorderSizePixel = 0
	elements.Size = UDim2.fromScale(1, 1)

	local uIPadding2 = Instance.new("UIPadding")
	uIPadding2.Name = "UIPadding"
	uIPadding2.PaddingLeft = UDim.new(0, 20)
	uIPadding2.PaddingRight = UDim.new(0, 20)
	uIPadding2.Parent = elements

	local moveIcon = Instance.new("ImageButton")
	moveIcon.Name = "MoveIcon"
	moveIcon.Image = assets.transform
	moveIcon.ImageTransparency = 0.7
	moveIcon.AnchorPoint = Vector2.new(1, 0.5)
	moveIcon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	moveIcon.BackgroundTransparency = 1
	moveIcon.BorderColor3 = Color3.fromRGB(0, 0, 0)
	moveIcon.BorderSizePixel = 0
	moveIcon.Position = UDim2.new(1, -221, 0.5, 0)
	moveIcon.Size = UDim2.fromOffset(15, 15)
	moveIcon.Parent = elements
	moveIcon.Visible = Settings.DragStyle == 1

	local interact = Instance.new("TextButton")
	interact.Name = "Interact"
	interact.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
	interact.Text = ""
	interact.TextColor3 = Color3.fromRGB(0, 0, 0)
	interact.TextSize = 14
	interact.AnchorPoint = Vector2.new(0.5, 0.5)
	interact.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	interact.BackgroundTransparency = 1
	interact.BorderColor3 = Color3.fromRGB(0, 0, 0)
	interact.BorderSizePixel = 0
	interact.Position = UDim2.fromScale(0.5, 0.5)
	interact.Size = UDim2.fromOffset(40, 40)
	interact.Parent = moveIcon

	local function ChangemoveIconState(State)
		if State == "Default" then
			Tween(moveIcon, TweenInfo.new(0.2, Enum.EasingStyle.Sine), {
				ImageTransparency = 0.7
			}):Play()
		elseif State == "Hover" then
			Tween(moveIcon, TweenInfo.new(0.2, Enum.EasingStyle.Sine), {
				ImageTransparency = 0.4
			}):Play()
		end
	end

	interact.MouseEnter:Connect(UIThread.callback(function()
		ChangemoveIconState("Hover")
	end))
	interact.MouseLeave:Connect(UIThread.callback(function()
		ChangemoveIconState("Default")
	end))

	do
		local moveHandle = Settings.DragStyle == 1 and interact or base
		local drag
		local function contains(widget, point)
			if not widget or not widget.Visible then return false end
			local start = widget.AbsolutePosition
			local size = widget.AbsoluteSize
			return point.X >= start.X and point.X <= start.X + size.X
				and point.Y >= start.Y and point.Y <= start.Y + size.Y
		end

		local function startDrag(input)
			local kind = input.UserInputType
			if drag or appearance.resizing or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then return end
			local point = input.Position
			if contains(appearance.resizeGrip, point) then return end
			local touch = kind == Enum.UserInputType.Touch
			if touch then
				if not contains(topbar, point) and not contains(information, point) then return end
				if contains(appearance.searchBox, point) or contains(windowControls, point) or contains(elumiasLogo, point) then return end
			end

			drag = {input = input, touch = touch, start = point, position = base.Position}
		end

		moveHandle.InputBegan:Connect(UIThread.callback(startDrag))
		if moveHandle ~= base then
			base.InputBegan:Connect(UIThread.callback(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then startDrag(input) end
			end))
		end
		local moved = UserInputService.InputChanged:Connect(UIThread.callback(function(input)
			if not drag or appearance.resizing or not base.Visible then return end
			if drag.touch and input ~= drag.input then return end
			if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
			local delta = input.Position - drag.start
			if not drag.moved and delta.Magnitude < (drag.touch and 7 or 3) then return end
			drag.moved = true
			local start = drag.position
			base.Position = UDim2.new(start.X.Scale, start.X.Offset + delta.X, start.Y.Scale, start.Y.Offset + delta.Y)
		end))
		local ended = UserInputService.InputEnded:Connect(UIThread.callback(function(input)
			if not drag then return end
			if drag.touch and input ~= drag.input then return end
			if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			local finished = drag
			drag = nil
			if finished.moved then
				task.defer(function()
					if not base.Parent then return end
					if finished.touch then clampWindowToViewport() end
					appearance.windowMoved = true
					if appearance.persistUI then appearance.persistUI() end
				end)
			end
		end))
		base:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(function()
			if not base.Visible then drag = nil end
		end))
		base.Destroying:Connect(UIThread.callback(function()
			moved:Disconnect()
			ended:Disconnect()
		end))
	end

	local currentTab = Instance.new("TextLabel")
	currentTab.Name = "CurrentTab"
	currentTab.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	currentTab.RichText = true
	currentTab.Text = ""
	currentTab.RichText = true
	currentTab.TextColor3 = Color3.fromRGB(255, 255, 255)
	currentTab.TextSize = 23
	currentTab.TextTransparency = 0.04
	currentTab.TextTruncate = Enum.TextTruncate.AtEnd
	currentTab.TextXAlignment = Enum.TextXAlignment.Left
	currentTab.TextYAlignment = Enum.TextYAlignment.Top
	currentTab.AnchorPoint = Vector2.new(0, 0.5)
	currentTab.AutomaticSize = Enum.AutomaticSize.Y
	currentTab.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	currentTab.BackgroundTransparency = 1
	currentTab.BorderColor3 = Color3.fromRGB(0, 0, 0)
	currentTab.BorderSizePixel = 0
	currentTab.Position = UDim2.fromScale(0, 0.5)
	currentTab.Size = UDim2.new(1, Settings.DragStyle == 1 and -246 or -218, 0, 0)
	currentTab.Parent = elements

	local searchContainer = Instance.new("Frame")
	searchContainer.Name = "SearchContainer"
	searchContainer.AnchorPoint = Vector2.new(1, 0.5)
	searchContainer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	searchContainer.BackgroundTransparency = 0.95
	searchContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
	searchContainer.BorderSizePixel = 0
	searchContainer.Position = UDim2.new(1, -68, 0.5, 0)
	searchContainer.Size = UDim2.fromOffset(134, 32)
	searchContainer.Parent = elements
	appearance.searchBox = searchContainer

	local searchContainerUICorner = Instance.new("UICorner")
	searchContainerUICorner.CornerRadius = UDim.new(0, 8)
	searchContainerUICorner.Parent = searchContainer

	local searchContainerUIStroke = Instance.new("UIStroke")
	searchContainerUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	searchContainerUIStroke.Color = Color3.fromRGB(255, 255, 255)
	searchContainerUIStroke.Transparency = 0.82
	searchContainerUIStroke.Parent = searchContainer
	ThemeEditor.bind(appearance, searchContainer, "field")

	local searchIcon = Instance.new("ImageLabel")
	searchIcon.Image = assets.searchIcon
	searchIcon.ImageColor3 = Color3.fromRGB(158, 158, 158)
	searchIcon.AnchorPoint = Vector2.new(0, 0.5)
	searchIcon.BackgroundTransparency = 1
	searchIcon.BorderSizePixel = 0
	searchIcon.Position = UDim2.new(0, 7, 0.5, 0)
	searchIcon.Size = UDim2.fromOffset(13, 13)
	searchIcon.Parent = searchContainer
	ThemeEditor.bind(appearance, searchIcon, "icon")

	local searchInput = Instance.new("TextBox")
	searchInput.Name = "SearchInput"
	searchInput.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
	searchInput.PlaceholderText = "Search..."
	searchInput.PlaceholderColor3 = Color3.fromRGB(112, 112, 112)
	searchInput.Text = ""
	searchInput.TextColor3 = Color3.fromRGB(218, 218, 218)
	searchInput.TextSize = 13
	searchInput.TextXAlignment = Enum.TextXAlignment.Left
	searchInput.BackgroundTransparency = 1
	searchInput.BorderSizePixel = 0
	searchInput.ClearTextOnFocus = false
	searchInput.AnchorPoint = Vector2.new(0, 0.5)
	searchInput.Position = UDim2.new(0, 27, 0.5, 0)
	searchInput.Size = UDim2.new(1, -33, 1, 0)
	searchInput.Parent = searchContainer
	ThemeEditor.bind(appearance, searchInput, "text")
	searchInput.Focused:Connect(UIThread.callback(function()
		searchContainerUIStroke.Color = appearance.palette.accent
	end))
	searchInput.FocusLost:Connect(UIThread.callback(function()
		searchContainerUIStroke.Color = appearance.palette.line
	end))

	local searchResults = Instance.new("Frame")
	searchResults.Name = "SearchResults"
	searchResults.AnchorPoint = Vector2.new(1, 0)
	searchResults.BackgroundColor3 = theme.searchBg
	searchResults.BackgroundTransparency = 0.02
	searchResults.BorderSizePixel = 0
	searchResults.Position = UDim2.new(1, -88, 0, 64)
	searchResults.Size = UDim2.fromOffset(215, 0)
	searchResults.AutomaticSize = Enum.AutomaticSize.Y
	searchResults.Visible = false
	searchResults.ZIndex = 50
	searchResults.ClipsDescendants = true
	searchResults.Parent = content

	local searchResultsUICorner = Instance.new("UICorner")
	searchResultsUICorner.CornerRadius = UDim.new(0, 10)
	searchResultsUICorner.Parent = searchResults

	local searchResultsUIStroke = Instance.new("UIStroke")
	searchResultsUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	searchResultsUIStroke.Color = Color3.fromRGB(255, 255, 255)
	searchResultsUIStroke.Transparency = 0.84
	searchResultsUIStroke.Parent = searchResults
	ThemeEditor.bind(appearance, searchResultsUIStroke, "line")

	local searchResultsUIPadding = Instance.new("UIPadding")
	searchResultsUIPadding.PaddingTop = UDim.new(0, 8)
	searchResultsUIPadding.PaddingBottom = UDim.new(0, 8)
	searchResultsUIPadding.Parent = searchResults

	local searchResultsLayout = Instance.new("UIListLayout")
	searchResultsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	searchResultsLayout.Parent = searchResults

	local searchEmptyLabel = Instance.new("TextLabel")
	searchEmptyLabel.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
	searchEmptyLabel.Text = "No results found"
	searchEmptyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	searchEmptyLabel.TextSize = 13
	searchEmptyLabel.TextTransparency = 0.55
	searchEmptyLabel.TextXAlignment = Enum.TextXAlignment.Center
	searchEmptyLabel.BackgroundTransparency = 1
	searchEmptyLabel.BorderSizePixel = 0
	searchEmptyLabel.Size = UDim2.new(1, 0, 0, 30)
	searchEmptyLabel.ZIndex = 51
	searchEmptyLabel.Visible = false
	searchEmptyLabel.Parent = searchResults

	local activeFlashId = 0
	local flashHighlights = {}

	local function restoreHighlights()
		for _, h in pairs(flashHighlights) do
			if h.obj and h.obj.Parent then
				h.obj.TextTransparency = h.origTransparency
				h.obj.TextColor3 = h.origColor
			end
		end
		flashHighlights = {}
	end

	local function clearResultEntries()
		for _, child in pairs(searchResults:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		searchEmptyLabel.Visible = false
	end

	local function closeResults()
		searchResults.Visible = false
		clearResultEntries()
	end

	local function navigateTo(entry)
		closeResults()
		searchInput.Text = ""
		if entry.tabSelectFunc then
			entry.tabSelectFunc()
		end
		local revealed = entry.revealFunc and entry.revealFunc()
		if revealed then task.wait() end
		if entry.scrollFrame and entry.element then
			task.wait()
			local elem = entry.element
			local sf = entry.scrollFrame
			local relY = elem.AbsolutePosition.Y - sf.AbsolutePosition.Y + sf.CanvasPosition.Y
			local targetY = math.clamp(relY - sf.AbsoluteSize.Y / 3, 0, math.max(0, sf.AbsoluteCanvasSize.Y - sf.AbsoluteSize.Y))
			sf.CanvasPosition = Vector2.new(0, targetY)

			activeFlashId = activeFlashId + 1
			local thisFlash = activeFlashId
			restoreHighlights()

			local toFlash = {}
			for _, child in pairs(elem:GetDescendants()) do
				if (child:IsA("TextLabel") or child:IsA("TextButton")) and child.TextTransparency < 0.9 then
					table.insert(toFlash, {obj = child, origTransparency = child.TextTransparency, origColor = child.TextColor3})
				end
			end
			flashHighlights = toFlash

			local function setFlash(bright)
				if thisFlash ~= activeFlashId then return end
				for _, h in pairs(toFlash) do
					if h.obj and h.obj.Parent then
						h.obj.TextTransparency = bright and 0 or h.origTransparency
						h.obj.TextColor3 = bright and Color3.fromRGB(255, 65, 65) or h.origColor
					end
				end
			end

			task.spawn(function()
				for _ = 1, 5 do
					setFlash(true)
					task.wait(0.5)
					setFlash(false)
					task.wait(0.5)
				end
				if thisFlash == activeFlashId then
					restoreHighlights()
				end
			end)
		end
	end

	local function runSearch(query)
		clearResultEntries()
		if query == "" then
			searchResults.Visible = false
			return
		end

		local q = query:lower()
		local matches = {}
		for _, entry in ipairs(searchRegistry) do
			if tostring(entry.name):lower():find(q, 1, true) then
				table.insert(matches, entry)
				if #matches >= 8 then break end
			end
		end

		if #matches == 0 then
			searchEmptyLabel.Visible = true
			searchResults.Visible = true
			return
		end

		for i, entry in ipairs(matches) do
			local btn = Instance.new("TextButton")
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			btn.BackgroundTransparency = 1
			btn.BorderSizePixel = 0
			btn.Size = UDim2.new(1, 0, 0, 0)
			btn.AutomaticSize = Enum.AutomaticSize.Y
			btn.LayoutOrder = i
			btn.ZIndex = 51

			local btnPadding = Instance.new("UIPadding")
			btnPadding.PaddingLeft = UDim.new(0, 14)
			btnPadding.PaddingRight = UDim.new(0, 14)
			btnPadding.PaddingTop = UDim.new(0, 7)
			btnPadding.PaddingBottom = UDim.new(0, 7)
			btnPadding.Parent = btn

			local label = Instance.new("TextLabel")
			label.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
			label.Text = tostring(entry.name) .. "  ·  " .. tostring(entry.tabName or "")
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.TextSize = 13
			label.TextTransparency = 0.35
			label.TextWrapped = true
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.BackgroundTransparency = 1
			label.BorderSizePixel = 0
			label.Size = UDim2.new(1, 0, 0, 0)
			label.AutomaticSize = Enum.AutomaticSize.Y
			label.ZIndex = 51
			label.Parent = btn

			btn.MouseEnter:Connect(UIThread.callback(function()
				label.TextTransparency = 0.02
				btn.BackgroundTransparency = 0.9
			end))
			btn.MouseLeave:Connect(UIThread.callback(function()
				label.TextTransparency = 0.35
				btn.BackgroundTransparency = 1
			end))

			local clicked = false
			btn.InputBegan:Connect(UIThread.callback(function(input)
				if clicked then return end
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					clicked = true
					navigateTo(entry)
				end
			end))

			btn.Parent = searchResults
		end

		searchResults.Visible = true
	end

	local searchFocused = false

	searchInput:GetPropertyChangedSignal("Text"):Connect(UIThread.callback(function()
		runSearch(searchInput.Text)
	end))

	searchInput.Focused:Connect(UIThread.callback(function()
		searchFocused = true
		if searchInput.Text ~= "" then
			runSearch(searchInput.Text)
		end
	end))

	searchInput.FocusLost:Connect(UIThread.callback(function()
		searchFocused = false
		task.wait(0.18)
		if not searchFocused then
			closeResults()
		end
	end))

	elements.Parent = topbar

	topbar.Parent = content
	windowControls.Parent = topbar

	content.Parent = base

	local globalSettings = Instance.new("Frame")
	globalSettings.Name = "GlobalSettings"
	globalSettings.AutomaticSize = Enum.AutomaticSize.XY
	globalSettings.BackgroundColor3 = theme.base
	globalSettings.BorderColor3 = Color3.fromRGB(0, 0, 0)
	globalSettings.BorderSizePixel = 0
	globalSettings.Position = UDim2.fromScale(0.298, 0.104)

	local globalSettingsUIStroke = Instance.new("UIStroke")
	globalSettingsUIStroke.Name = "GlobalSettingsUIStroke"
	globalSettingsUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	globalSettingsUIStroke.Color = theme.stroke
	globalSettingsUIStroke.Transparency = 0.82
	globalSettingsUIStroke.Parent = globalSettings

	local globalSettingsUICorner = Instance.new("UICorner")
	globalSettingsUICorner.Name = "GlobalSettingsUICorner"
	globalSettingsUICorner.CornerRadius = UDim.new(0, 10)
	globalSettingsUICorner.Parent = globalSettings

	local globalSettingsUIPadding = Instance.new("UIPadding")
	globalSettingsUIPadding.Name = "GlobalSettingsUIPadding"
	globalSettingsUIPadding.PaddingBottom = UDim.new(0, 10)
	globalSettingsUIPadding.PaddingTop = UDim.new(0, 10)
	globalSettingsUIPadding.Parent = globalSettings

	local globalSettingsUIListLayout = Instance.new("UIListLayout")
	globalSettingsUIListLayout.Name = "GlobalSettingsUIListLayout"
	globalSettingsUIListLayout.Padding = UDim.new(0, 5)
	globalSettingsUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	globalSettingsUIListLayout.Parent = globalSettings

	local globalSettingsUIScale = Instance.new("UIScale")
	globalSettingsUIScale.Name = "GlobalSettingsUIScale"
	globalSettingsUIScale.Scale = 1e-07
	globalSettingsUIScale.Parent = globalSettings
	globalSettings.Parent = base
	base.Parent = elumiaUI

	function WindowFunctions:UpdateTitle(NewTitle)
		title.Text = NewTitle
	end

	local hovering
	local toggled = globalSettingsUIScale.Scale == 1 and true or false
	local function toggle()
		if not toggled then
			local intween = Tween(globalSettingsUIScale, TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Scale = 1
			})
			intween:Play()
			intween.Completed:Wait()
			toggled = true
		elseif toggled then
			local outtween = Tween(globalSettingsUIScale, TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Scale = 0
			})
			outtween:Play()
			outtween.Completed:Wait()
			toggled = false
		end
	end
	globalSettings.MouseEnter:Connect(UIThread.callback(function()
		hovering = true
	end))
	globalSettings.MouseLeave:Connect(UIThread.callback(function()
		hovering = false
	end))
	UserInputService.InputEnded:Connect(UIThread.callback(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 and toggled and not hovering then
			toggle()
		end
	end))

	local BlurTarget = base

	local HS = HttpService
	local camera = workspace.CurrentCamera
	local MTREL = "Glass"
	local binds = {}
	local wedgeguid = HS:GenerateGUID(true)

	local DepthOfField

	for _,v in pairs(Lighting:GetChildren()) do
		if not v:IsA("DepthOfFieldEffect") and v:HasTag(".") then
			DepthOfField = Instance.new('DepthOfFieldEffect')
			DepthOfField.FarIntensity = 0
			DepthOfField.FocusDistance = 51.6
			DepthOfField.InFocusRadius = 50
			DepthOfField.NearIntensity = 1
			DepthOfField.Name = HS:GenerateGUID(true)
			DepthOfField:AddTag(".")
		elseif v:IsA("DepthOfFieldEffect") and v:HasTag(".") then
			DepthOfField = v
		end
	end

	if not DepthOfField then
		DepthOfField = Instance.new('DepthOfFieldEffect')
		DepthOfField.FarIntensity = 0
		DepthOfField.FocusDistance = 51.6
		DepthOfField.InFocusRadius = 50
		DepthOfField.NearIntensity = 1
		DepthOfField.Name = HS:GenerateGUID(true)
		DepthOfField:AddTag(".")
	end

	local frame = Instance.new('Frame')
	frame.Parent = BlurTarget
	frame.Size = UDim2.new(0.97, 0, 0.97, 0)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Name = HS:GenerateGUID(true)

	do
		local function IsNotNaN(x)
			return x == x
		end
		local continue = IsNotNaN(camera:ScreenPointToRay(0,0).Origin.x)
		while not continue do
			RunService.RenderStepped:Wait()
			continue = IsNotNaN(camera:ScreenPointToRay(0,0).Origin.x)
		end
	end

	local DrawQuad; do
		local acos, max, pi, sqrt = math.acos, math.max, math.pi, math.sqrt
		local sz = 0.2

		local function DrawTriangle(v1, v2, v3, p0, p1)
			local s1 = (v1 - v2).magnitude
			local s2 = (v2 - v3).magnitude
			local s3 = (v3 - v1).magnitude
			local smax = max(s1, s2, s3)
			local A, B, C
			if s1 == smax then
				A, B, C = v1, v2, v3
			elseif s2 == smax then
				A, B, C = v2, v3, v1
			elseif s3 == smax then
				A, B, C = v3, v1, v2
			end

			local para = ( (B-A).x*(C-A).x + (B-A).y*(C-A).y + (B-A).z*(C-A).z ) / (A-B).magnitude
			local perp = sqrt((C-A).magnitude^2 - para*para)
			local dif_para = (A - B).magnitude - para

			local st = CFrame.new(B, A)
			local za = CFrame.Angles(pi/2,0,0)

			local cf0 = st

			local Top_Look = (cf0 * za).lookVector
			local Mid_Point = A + CFrame.new(A, B).lookVector * para
			local Needed_Look = CFrame.new(Mid_Point, C).lookVector
			local dot = Top_Look.x*Needed_Look.x + Top_Look.y*Needed_Look.y + Top_Look.z*Needed_Look.z

			local ac = CFrame.Angles(0, 0, acos(dot))

			cf0 = cf0 * ac
			if ((cf0 * za).lookVector - Needed_Look).magnitude > 0.01 then
				cf0 = cf0 * CFrame.Angles(0, 0, -2*acos(dot))
			end
			cf0 = cf0 * CFrame.new(0, perp/2, -(dif_para + para/2))

			local cf1 = st * ac * CFrame.Angles(0, pi, 0)
			if ((cf1 * za).lookVector - Needed_Look).magnitude > 0.01 then
				cf1 = cf1 * CFrame.Angles(0, 0, 2*acos(dot))
			end
			cf1 = cf1 * CFrame.new(0, perp/2, dif_para/2)

			if not p0 then
				p0 = Instance.new('Part')
				p0.FormFactor = 'Custom'
				p0.TopSurface = 0
				p0.BottomSurface = 0
				p0.Anchored = true
				p0.CanCollide = false
				p0.CastShadow = false
				p0.Material = MTREL
				p0.Size = Vector3.new(sz, sz, sz)
				p0.Name = HS:GenerateGUID(true)
				local mesh = Instance.new('SpecialMesh', p0)
				mesh.MeshType = 2
				mesh.Name = wedgeguid
			end
			p0[wedgeguid].Scale = Vector3.new(0, perp/sz, para/sz)
			p0.CFrame = cf0

			if not p1 then
				p1 = p0:clone()
			end
			p1[wedgeguid].Scale = Vector3.new(0, perp/sz, dif_para/sz)
			p1.CFrame = cf1

			return p0, p1
		end

		function DrawQuad(v1, v2, v3, v4, parts)
			parts[1], parts[2] = DrawTriangle(v1, v2, v3, parts[1], parts[2])
			parts[3], parts[4] = DrawTriangle(v3, v2, v4, parts[3], parts[4])
		end
	end

	if binds[frame] then
		return binds[frame].parts
	end

	local parts = {}

	local parents = {}
	do
		local function add(child)
			if child:IsA'GuiObject' then
				parents[#parents + 1] = child
				add(child.Parent)
			end
		end
		add(frame)
	end

	local function IsVisible(instance)
		while instance do
			if instance:IsA("GuiObject") then
				if not instance.Visible then
					return false
				end
			elseif instance:IsA("ScreenGui") then
				if not instance.Enabled then
					return false
				end
				break
			end
			instance = instance.Parent
		end
		return true
	end

	local function UpdateOrientation(fetchProps)
		local liveCamera = workspace.CurrentCamera
		if not liveCamera or not liveCamera.Parent then return end

		if not IsVisible(frame) or not acrylicBlur or unloaded then
			for _, pt in pairs(parts) do
				if pt.Parent then pt.Parent = nil end
			end
			DepthOfField.Enabled = false
			DepthOfField.Parent = nil
			return
		end
		if frame.AbsoluteSize.X <= 0 or frame.AbsoluteSize.Y <= 0 then return end
		if not DepthOfField.Parent then
			DepthOfField.Parent = Lighting
		end
		if not DepthOfField.Enabled then DepthOfField.Enabled = true end
		local applyMaterial = fetchProps == true or not parts[1] or parts[1].Parent ~= liveCamera
		local zIndex = 1 - 0.05*frame.ZIndex

		local tl, br = frame.AbsolutePosition, frame.AbsolutePosition + frame.AbsoluteSize
		local tr, bl = Vector2.new(br.x, tl.y), Vector2.new(tl.x, br.y)
		do
			local rot = 0;
			for _, v in ipairs(parents) do
				rot = rot + v.Rotation
			end
			if rot ~= 0 and rot%180 ~= 0 then
				local mid = tl:lerp(br, 0.5)
				local s, c = math.sin(math.rad(rot)), math.cos(math.rad(rot))
				local vec = tl
				tl = Vector2.new(c*(tl.x - mid.x) - s*(tl.y - mid.y), s*(tl.x - mid.x) + c*(tl.y - mid.y)) + mid
				tr = Vector2.new(c*(tr.x - mid.x) - s*(tr.y - mid.y), s*(tr.x - mid.x) + c*(tr.y - mid.y)) + mid
				bl = Vector2.new(c*(bl.x - mid.x) - s*(bl.y - mid.y), s*(bl.x - mid.x) + c*(bl.y - mid.y)) + mid
				br = Vector2.new(c*(br.x - mid.x) - s*(br.y - mid.y), s*(br.x - mid.x) + c*(br.y - mid.y)) + mid
			end
		end
		DrawQuad(
			liveCamera:ScreenPointToRay(tl.x, tl.y, zIndex).Origin,
			liveCamera:ScreenPointToRay(tr.x, tr.y, zIndex).Origin,
			liveCamera:ScreenPointToRay(bl.x, bl.y, zIndex).Origin,
			liveCamera:ScreenPointToRay(br.x, br.y, zIndex).Origin,
			parts
		)
		if applyMaterial then
			local tint = BrickColor.new(theme.acrylicTint)
			local transparency = appearance.acrylicTransparency or theme.acrylicTrans
			for _, pt in pairs(parts) do
				pt.Transparency = transparency
				pt.BrickColor = tint
				pt.Parent = liveCamera
			end
		end
	end

	UpdateOrientation(true)

	do
		local render = RunService.RenderStepped:Connect(UIThread.callback(function() UpdateOrientation(false) end))
		elumiaUI.Destroying:Connect(UIThread.callback(function()
			render:Disconnect()
			for _, part in pairs(parts) do part:Destroy() end
			DepthOfField.Enabled = false
			DepthOfField.Parent = nil
		end))
	end

	function WindowFunctions:SetTheme(newTheme, wallpaperReport)
		local t = resolveTheme({ Theme = appearance.custom[newTheme] or newTheme })
		theme = t

		base.BackgroundColor3       = t.base
		base.BackgroundTransparency = ThemeEditor.windowTransparency(t, acrylicBlur)
		baseUIStroke.Color          = t.stroke
		baseUIStroke.Transparency   = t.strokeTrans or 0.80

		if baseGradient then
			baseGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0,    t.gradientStart or 0.72),
				NumberSequenceKeypoint.new(0.50, 1),
				NumberSequenceKeypoint.new(1,    1),
			})
		end

		globalSettings.BackgroundColor3 = t.base
		globalSettingsUIStroke.Color     = t.stroke

		searchResults.BackgroundColor3 = t.searchBg
		ThemeEditor.apply(appearance, t, wallpaperReport)

		if appearance.paintOverlay then appearance.paintOverlay() end

		UpdateOrientation(true)
	end

	function WindowFunctions:GlobalSetting(Settings)
		hasGlobalSetting = true
		local GlobalSettingFunctions = {}
		local globalSetting = Instance.new("TextButton")
		globalSetting.Name = "GlobalSetting"
		globalSetting.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
		globalSetting.Text = ""
		globalSetting.TextColor3 = Color3.fromRGB(0, 0, 0)
		globalSetting.TextSize = 14
		globalSetting.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		globalSetting.BackgroundTransparency = 1
		globalSetting.BorderColor3 = Color3.fromRGB(0, 0, 0)
		globalSetting.BorderSizePixel = 0
		globalSetting.Size = UDim2.fromOffset(200, 30)

		local globalSettingToggleUIPadding = Instance.new("UIPadding")
		globalSettingToggleUIPadding.Name = "GlobalSettingToggleUIPadding"
		globalSettingToggleUIPadding.PaddingLeft = UDim.new(0, 15)
		globalSettingToggleUIPadding.Parent = globalSetting

		local settingName = Instance.new("TextLabel")
		settingName.Name = "SettingName"
		settingName.FontFace = Font.new(assets.interFont)
		settingName.Text = Settings.Name
		settingName.RichText = true
		settingName.TextColor3 = Color3.fromRGB(255, 255, 255)
		settingName.TextSize = 13
		settingName.TextTransparency = 0.5
		settingName.TextTruncate = Enum.TextTruncate.SplitWord
		settingName.TextXAlignment = Enum.TextXAlignment.Left
		settingName.TextYAlignment = Enum.TextYAlignment.Top
		settingName.AnchorPoint = Vector2.new(0, 0.5)
		settingName.AutomaticSize = Enum.AutomaticSize.Y
		settingName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		settingName.BackgroundTransparency = 1
		settingName.BorderColor3 = Color3.fromRGB(0, 0, 0)
		settingName.BorderSizePixel = 0
		settingName.Position = UDim2.fromScale(1.3e-07, 0.5)
		settingName.Size = UDim2.new(1,-40,0,0)
		settingName.Parent = globalSetting

		local globalSettingToggleUIListLayout = Instance.new("UIListLayout")
		globalSettingToggleUIListLayout.Name = "GlobalSettingToggleUIListLayout"
		globalSettingToggleUIListLayout.Padding = UDim.new(0, 10)
		globalSettingToggleUIListLayout.FillDirection = Enum.FillDirection.Horizontal
		globalSettingToggleUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		globalSettingToggleUIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		globalSettingToggleUIListLayout.Parent = globalSetting

		local checkmark = Instance.new("TextLabel")
		checkmark.Name = "Checkmark"
		checkmark.FontFace = Font.new(
			assets.interFont,
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		)
		checkmark.Text = "✓"
		checkmark.TextColor3 = Color3.fromRGB(255, 255, 255)
		checkmark.TextSize = 13
		checkmark.TextTransparency = 1
		checkmark.TextXAlignment = Enum.TextXAlignment.Left
		checkmark.TextYAlignment = Enum.TextYAlignment.Top
		checkmark.AnchorPoint = Vector2.new(0, 0.5)
		checkmark.AutomaticSize = Enum.AutomaticSize.Y
		checkmark.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		checkmark.BackgroundTransparency = 1
		checkmark.BorderColor3 = Color3.fromRGB(0, 0, 0)
		checkmark.BorderSizePixel = 0
		checkmark.LayoutOrder = -1
		checkmark.Position = UDim2.fromScale(1.3e-07, 0.5)
		checkmark.Size = UDim2.fromOffset(-10, 0)
		checkmark.Parent = globalSetting

		globalSetting.Parent = globalSettings

		local tweensettings = {
			duration = 0.2,
			easingStyle = Enum.EasingStyle.Quint,
			transparencyIn = 0.2,
			transparencyOut = 0.5,
			checkSizeIncrease = 12,
			checkSizeDecrease = -globalSettingToggleUIListLayout.Padding.Offset,
			waitTime = 1
		}

		local tweens = {
			checkIn = Tween(checkmark, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle), {
				Size = UDim2.new(checkmark.Size.X.Scale, tweensettings.checkSizeIncrease, checkmark.Size.Y.Scale, checkmark.Size.Y.Offset)
			}),
			checkOut = Tween(checkmark, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle),{
				Size = UDim2.new(checkmark.Size.X.Scale, tweensettings.checkSizeDecrease, checkmark.Size.Y.Scale, checkmark.Size.Y.Offset)
			}),
			nameIn = Tween(settingName, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle),{
				TextTransparency = tweensettings.transparencyIn
			}),
			nameOut = Tween(settingName, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle),{
				TextTransparency = tweensettings.transparencyOut
			})
		}

		local function Toggle(State)
			if not State then
				tweens.checkOut:Play()
				tweens.nameOut:Play()
				checkmark:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(function()
					if checkmark.AbsoluteSize.X <= 0 then
						checkmark.TextTransparency = 1
					end
				end))
			else
				tweens.checkIn:Play()
				tweens.nameIn:Play()
				checkmark:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(function()
					if checkmark.AbsoluteSize.X > 0 then
						checkmark.TextTransparency = 0
					end
				end))
			end
		end

		local toggled = Settings.Default
		Toggle(toggled)

		globalSetting.MouseButton1Click:Connect(UIThread.callback(_sd(function()
			toggled = not toggled
			Toggle(toggled)
			if Settings.Callback then
				Settings.Callback(toggled)
			end
		end)))

		function GlobalSettingFunctions:UpdateName(NewName)
			settingName.Text = NewName
		end

		function GlobalSettingFunctions:UpdateState(NewState)
			Toggle(NewState)
			toggled = NewState
		end

		return GlobalSettingFunctions
	end

	function WindowFunctions:TabGroup()
		local SectionFunctions = {}

		local tabGroup = Instance.new("Frame")
		tabGroup.Name = "Section"
		tabGroup.AutomaticSize = Enum.AutomaticSize.Y
		tabGroup.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		tabGroup.BackgroundTransparency = 1
		tabGroup.BorderColor3 = Color3.fromRGB(0, 0, 0)
		tabGroup.BorderSizePixel = 0
		tabGroup.Size = UDim2.fromScale(1, 0)

		local divider3 = Instance.new("Frame")
		divider3.Name = "Divider"
		divider3.AnchorPoint = Vector2.new(0.5, 1)
		divider3.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		divider3.BackgroundTransparency = 0.9
		divider3.BorderColor3 = Color3.fromRGB(0, 0, 0)
		divider3.BorderSizePixel = 0
		divider3.Position = UDim2.fromScale(0.5, 1)
		divider3.Size = UDim2.new(1, -21, 0, 1)
		divider3.Parent = tabGroup

		local sectionTabSwitchers = Instance.new("Frame")
		sectionTabSwitchers.Name = "SectionTabSwitchers"
		sectionTabSwitchers.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		sectionTabSwitchers.BackgroundTransparency = 1
		sectionTabSwitchers.BorderColor3 = Color3.fromRGB(0, 0, 0)
		sectionTabSwitchers.BorderSizePixel = 0
		sectionTabSwitchers.Size = UDim2.fromScale(1, 1)

		local uIListLayout1 = Instance.new("UIListLayout")
		uIListLayout1.Name = "UIListLayout"
		uIListLayout1.Padding = UDim.new(0, 5)
		uIListLayout1.HorizontalAlignment = Enum.HorizontalAlignment.Center
		uIListLayout1.SortOrder = Enum.SortOrder.LayoutOrder
		uIListLayout1.Parent = sectionTabSwitchers

		local uIPadding1 = Instance.new("UIPadding")
		uIPadding1.Name = "UIPadding"
		uIPadding1.PaddingBottom = UDim.new(0, 15)
		uIPadding1.Parent = sectionTabSwitchers

		sectionTabSwitchers.Parent = tabGroup
		tabGroup.Parent = tabSwitchersScrollingFrame

		function SectionFunctions:Tab(Settings)
			local TabFunctions = {Settings = Settings}

			local tabContext = { name = Settings.Name, selectFunc = nil, scrollFrame = nil }

			local tabSwitcher = Instance.new("TextButton")
			tabSwitcher.Name = "TabSwitcher"
			tabSwitcher.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
			tabSwitcher.Text = ""
			tabSwitcher.TextColor3 = Color3.fromRGB(0, 0, 0)
			tabSwitcher.TextSize = 14
			tabSwitcher.AutoButtonColor = false
			tabSwitcher.AnchorPoint = Vector2.new(0.5, 0)
			tabSwitcher.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			tabSwitcher.BackgroundTransparency = 1
			tabSwitcher.BorderColor3 = Color3.fromRGB(0, 0, 0)
			tabSwitcher.BorderSizePixel = 0
			tabSwitcher.Position = UDim2.fromScale(0.5, 0)
			tabSwitcher.Size = UDim2.new(1, -21, 0, 40)

			tabIndex += 1
			tabSwitcher.LayoutOrder = tabIndex

			local tabSwitcherUICorner = Instance.new("UICorner")
			tabSwitcherUICorner.Name = "TabSwitcherUICorner"
			tabSwitcherUICorner.Parent = tabSwitcher

			local tabSwitcherUIStroke = Instance.new("UIStroke")
			tabSwitcherUIStroke.Name = "TabSwitcherUIStroke"
			tabSwitcherUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			tabSwitcherUIStroke.Color = Color3.fromRGB(255, 255, 255)
			tabSwitcherUIStroke.Transparency = 1
			tabSwitcherUIStroke.Parent = tabSwitcher

			local tabSwitcherUIListLayout = Instance.new("UIListLayout")
			tabSwitcherUIListLayout.Name = "TabSwitcherUIListLayout"
			tabSwitcherUIListLayout.Padding = UDim.new(0, 9)
			tabSwitcherUIListLayout.FillDirection = Enum.FillDirection.Horizontal
			tabSwitcherUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			tabSwitcherUIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			tabSwitcherUIListLayout.Parent = tabSwitcher

			local tabImage
			local tabIcon = Settings.Icon or Settings.Image

			if tabIcon then
				tabImage = Instance.new("ImageLabel")
				tabImage.Name = "TabImage"
				tabImage.ImageTransparency = 0.5
				tabImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				tabImage.BackgroundTransparency = 1
				tabImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
				tabImage.BorderSizePixel = 0
				tabImage.Size = UDim2.fromOffset(18, 18)
				tabImage.Visible = false
				tabImage.Parent = tabSwitcher
				setTabIcon(tabImage, tabIcon)
				ThemeEditor.bind(appearance, tabImage, "icon")
			end

			local tabSwitcherName = Instance.new("TextLabel")
			tabSwitcherName.Name = "TabSwitcherName"
			tabSwitcherName.FontFace = Font.new(
				assets.interFont,
				Enum.FontWeight.Medium,
				Enum.FontStyle.Normal
			)
			tabSwitcherName.Text = Settings.Name
			tabSwitcherName.RichText = true
			tabSwitcherName.TextColor3 = Color3.fromRGB(255, 255, 255)
			tabSwitcherName.TextSize = 14
			tabSwitcherName.TextTransparency = 0.24
			tabSwitcherName.TextTruncate = Enum.TextTruncate.AtEnd
			tabSwitcherName.TextXAlignment = Enum.TextXAlignment.Left
			tabSwitcherName.TextYAlignment = Enum.TextYAlignment.Top
			tabSwitcherName.AutomaticSize = Enum.AutomaticSize.Y
			tabSwitcherName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			tabSwitcherName.BackgroundTransparency = 1
			tabSwitcherName.BorderColor3 = Color3.fromRGB(0, 0, 0)
			tabSwitcherName.BorderSizePixel = 0
			tabSwitcherName.Size = UDim2.new(1, tabImage and -28 or 0, 0, 0)
			tabSwitcherName.Parent = tabSwitcher
			tabSwitcherName.LayoutOrder = 1

			local tabSwitcherUIPadding = Instance.new("UIPadding")
			tabSwitcherUIPadding.Name = "TabSwitcherUIPadding"
			tabSwitcherUIPadding.PaddingLeft = UDim.new(0, 13)
			tabSwitcherUIPadding.PaddingRight = UDim.new(0, 10)
			tabSwitcherUIPadding.PaddingTop = UDim.new(0, 1)
			tabSwitcherUIPadding.Parent = tabSwitcher

			tabSwitcher.Parent = sectionTabSwitchers
			ThemeEditor.bind(appearance, tabSwitcher, "navigation")
			tabSwitcher.MouseEnter:Connect(UIThread.callback(function()
				if appearance.activeTab ~= tabSwitcher then
					ThemeEditor.animate(appearance, tabSwitcher, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {BackgroundTransparency = 0.52})
				end
			end))
			tabSwitcher.MouseLeave:Connect(UIThread.callback(function()
				if appearance.activeTab ~= tabSwitcher then
					ThemeEditor.animate(appearance, tabSwitcher, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {BackgroundTransparency = 1})
				end
			end))

			local elements1 = Instance.new("Frame")
			elements1.Name = "Elements"
			elements1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			elements1.BackgroundTransparency = 1
			elements1.BorderColor3 = Color3.fromRGB(0, 0, 0)
			elements1.BorderSizePixel = 0
			elements1.Position = UDim2.fromOffset(0, 63)
			elements1.Size = UDim2.new(1, 0, 1, -63)
			elements1.ClipsDescendants = true
			elements1.Visible = false

			local elementsUIPadding = Instance.new("UIPadding")
			elementsUIPadding.Name = "ElementsUIPadding"
			elementsUIPadding.PaddingRight = UDim.new(0, 5)
			elementsUIPadding.PaddingTop = UDim.new(0, 10)
			elementsUIPadding.PaddingBottom = UDim.new(0, 10)
			elementsUIPadding.Parent = elements1

			local elementsScrolling = Instance.new("ScrollingFrame")
			elementsScrolling.Name = "ElementsScrolling"
			elementsScrolling.AutomaticCanvasSize = Enum.AutomaticSize.Y
			elementsScrolling.BottomImage = ""
			elementsScrolling.CanvasSize = UDim2.new()
			elementsScrolling.ScrollBarImageTransparency = 0.5
			elementsScrolling.ScrollBarThickness = 1
			elementsScrolling.TopImage = ""
			elementsScrolling.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			elementsScrolling.BackgroundTransparency = 1
			elementsScrolling.BorderColor3 = Color3.fromRGB(0, 0, 0)
			elementsScrolling.BorderSizePixel = 0
			elementsScrolling.Size = UDim2.fromScale(1, 1)
			elementsScrolling.ClipsDescendants = false

			local elementsScrollingUIPadding = Instance.new("UIPadding")
			elementsScrollingUIPadding.Name = "ElementsScrollingUIPadding"
			elementsScrollingUIPadding.PaddingBottom = UDim.new(0, 5)
			elementsScrollingUIPadding.PaddingLeft = UDim.new(0, 11)
			elementsScrollingUIPadding.PaddingRight = UDim.new(0, 3)
			elementsScrollingUIPadding.PaddingTop = UDim.new(0, 5)
			elementsScrollingUIPadding.Parent = elementsScrolling

			local elementsScrollingUIListLayout = Instance.new("UIListLayout")
			elementsScrollingUIListLayout.Name = "ElementsScrollingUIListLayout"
			elementsScrollingUIListLayout.Padding = UDim.new(0, 15)
			elementsScrollingUIListLayout.FillDirection = Enum.FillDirection.Vertical
			elementsScrollingUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			elementsScrollingUIListLayout.Parent = elementsScrolling

			local center = Instance.new("Frame")
			center.Name = "Center"
			center.AutomaticSize = Enum.AutomaticSize.Y
			center.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			center.BackgroundTransparency = 1
			center.BorderColor3 = Color3.fromRGB(0, 0, 0)
			center.BorderSizePixel = 0
			center.LayoutOrder = 0
			center.Size = UDim2.new(1, 0, 0, 0)
			center.Visible = false

			local centerUIListLayout = Instance.new("UIListLayout")
			centerUIListLayout.Name = "CenterUIListLayout"
			centerUIListLayout.Padding = UDim.new(0, 15)
			centerUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			centerUIListLayout.Parent = center

			center.Parent = elementsScrolling

			local sidesContainer = Instance.new("Frame")
			sidesContainer.Name = "SidesContainer"
			sidesContainer.AutomaticSize = Enum.AutomaticSize.Y
			sidesContainer.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			sidesContainer.BackgroundTransparency = 1
			sidesContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
			sidesContainer.BorderSizePixel = 0
			sidesContainer.LayoutOrder = 1
			sidesContainer.Size = UDim2.new(1, 0, 0, 0)

			local sidesContainerUIListLayout = Instance.new("UIListLayout")
			sidesContainerUIListLayout.Name = "SidesContainerUIListLayout"
			sidesContainerUIListLayout.Padding = UDim.new(0, 10)
			sidesContainerUIListLayout.FillDirection = Enum.FillDirection.Horizontal
			sidesContainerUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			sidesContainerUIListLayout.Parent = sidesContainer

			sidesContainer.Parent = elementsScrolling

			local left = Instance.new("Frame")
			left.Name = "Left"
			left.AutomaticSize = Enum.AutomaticSize.Y
			left.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			left.BackgroundTransparency = 1
			left.BorderColor3 = Color3.fromRGB(0, 0, 0)
			left.BorderSizePixel = 0
			left.LayoutOrder = 0
			left.Size = UDim2.new(0.5, -5, 0, 0)

			local leftUIListLayout = Instance.new("UIListLayout")
			leftUIListLayout.Name = "LeftUIListLayout"
			leftUIListLayout.Padding = UDim.new(0, 15)
			leftUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			leftUIListLayout.Parent = left

			left.Parent = sidesContainer

			local right = Instance.new("Frame")
			right.Name = "Right"
			right.AutomaticSize = Enum.AutomaticSize.Y
			right.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			right.BackgroundTransparency = 1
			right.BorderColor3 = Color3.fromRGB(0, 0, 0)
			right.BorderSizePixel = 0
			right.LayoutOrder = 1
			right.Size = UDim2.new(0.5, -5, 0, 0)

			local rightUIListLayout = Instance.new("UIListLayout")
			rightUIListLayout.Name = "RightUIListLayout"
			rightUIListLayout.Padding = UDim.new(0, 15)
			rightUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			rightUIListLayout.Parent = right

			right.Parent = sidesContainer

			local bottom = Instance.new("Frame")
			bottom.Name = "Bottom"
			bottom.AutomaticSize = Enum.AutomaticSize.Y
			bottom.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			bottom.BackgroundTransparency = 1
			bottom.BorderColor3 = Color3.fromRGB(0, 0, 0)
			bottom.BorderSizePixel = 0
			bottom.LayoutOrder = 2
			bottom.Size = UDim2.new(1, 0, 0, 0)
			bottom.Visible = false

			local bottomUIListLayout = Instance.new("UIListLayout")
			bottomUIListLayout.Name = "BottomUIListLayout"
			bottomUIListLayout.Padding = UDim.new(0, 15)
			bottomUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			bottomUIListLayout.Parent = bottom

			bottom.Parent = elementsScrolling

			elementsScrolling.Parent = elements1

			tabContext.scrollFrame = elementsScrolling

			function TabFunctions:Section(Settings, parentSection)
				Settings = Settings or {}
				local SectionFunctions = { Settings = Settings }
				local buildAddon
				local sectionTitle = tostring(Settings.Name or Settings.Title or "Section")
				local sectionOuter = Instance.new("Frame")
				sectionOuter.Name = "Section"
				sectionOuter.AutomaticSize = Enum.AutomaticSize.Y
				sectionOuter.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				sectionOuter.BackgroundTransparency = 0.98
				sectionOuter.BorderColor3 = Color3.fromRGB(0, 0, 0)
				sectionOuter.BorderSizePixel = 0
				sectionOuter.Position = UDim2.fromScale(0, 6.78e-08)
				sectionOuter.Size = UDim2.fromScale(1, 0)
				sectionOuter.ClipsDescendants = true
				ThemeEditor.bind(appearance, sectionOuter, "panel")

				if parentSection then
					sectionOuter.Parent = parentSection.content
				elseif Settings.Side == "Left" then
					sectionOuter.Parent = left
				elseif Settings.Side == "Right" then
					sectionOuter.Parent = right
				elseif Settings.Side == "Center" then
					center.Visible = true
					sectionOuter.Parent = center
				elseif Settings.Side == "Bottom" then
					bottom.Visible = true
					sectionOuter.Parent = bottom
				else
					sectionOuter.Parent = left
				end

				local sectionUICorner = Instance.new("UICorner")
				sectionUICorner.Name = "SectionUICorner"
				sectionUICorner.Parent = sectionOuter
				sectionUICorner.CornerRadius = UDim.new(0, 12)

				local sectionUIStroke = Instance.new("UIStroke")
				sectionUIStroke.Name = "SectionUIStroke"
				sectionUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				sectionUIStroke.Color = Color3.fromRGB(255, 255, 255)
				sectionUIStroke.Transparency = 0.95
				sectionUIStroke.Parent = sectionOuter
				sectionUIStroke.Transparency = 0.21
				ThemeEditor.bind(appearance, sectionUIStroke, "line")

				local sectionOuterLayout = Instance.new("UIListLayout")
				sectionOuterLayout.Name = "SectionUIListLayout"
				sectionOuterLayout.Padding = UDim.new(0, 10)
				sectionOuterLayout.SortOrder = Enum.SortOrder.LayoutOrder
				sectionOuterLayout.Parent = sectionOuter

				local sectionUIPadding = Instance.new("UIPadding")
				sectionUIPadding.Name = "SectionUIPadding"
				sectionUIPadding.PaddingBottom = UDim.new(0, 14)
				sectionUIPadding.PaddingLeft = UDim.new(0, 13)
				sectionUIPadding.PaddingRight = UDim.new(0, 13)
				sectionUIPadding.PaddingTop = UDim.new(0, 14)
				sectionUIPadding.Parent = sectionOuter

				local section = sectionOuter
				local collapsed = false
				local revealForSearch = nil

				if Settings.Collapsible then
					local sectionHeader = Instance.new("TextButton")
					sectionHeader.Name = "SectionHeader"
					sectionHeader.Text = ""
					sectionHeader.AutoButtonColor = false
					sectionHeader.BackgroundTransparency = 1
					sectionHeader.BorderSizePixel = 0
					sectionHeader.Size = UDim2.new(1, 0, 0, 24)
					sectionHeader.LayoutOrder = -1
					sectionHeader.Parent = sectionOuter

					local sectionHeaderTitle = Instance.new("TextLabel")
					sectionHeaderTitle.Name = "SectionHeaderTitle"
					sectionHeaderTitle.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					sectionHeaderTitle.Text = sectionTitle
					sectionHeaderTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
					sectionHeaderTitle.TextSize = 14
					sectionHeaderTitle.TextTransparency = 0.04
					sectionHeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
					sectionHeaderTitle.BackgroundTransparency = 1
					sectionHeaderTitle.BorderSizePixel = 0
					sectionHeaderTitle.Size = UDim2.new(1, -28, 1, 0)
					sectionHeaderTitle.Parent = sectionHeader

					local sectionArrow = Instance.new("TextLabel")
					sectionArrow.Name = "SectionArrow"
					sectionArrow.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
					sectionArrow.Text = ">"
					sectionArrow.TextColor3 = Color3.fromRGB(255, 255, 255)
					sectionArrow.TextSize = 16
					sectionArrow.TextTransparency = 0.35
					sectionArrow.TextXAlignment = Enum.TextXAlignment.Right
					sectionArrow.BackgroundTransparency = 1
					sectionArrow.BorderSizePixel = 0
					sectionArrow.Position = UDim2.new(1, -18, 0, 0)
					sectionArrow.Size = UDim2.fromOffset(18, 24)
					sectionArrow.Parent = sectionHeader
					ThemeEditor.motion(appearance, sectionHeader, sectionHeader, nil, true)

					section = Instance.new("Frame")
					section.Name = "SectionContent"
					section.AutomaticSize = Enum.AutomaticSize.Y
					section.BackgroundTransparency = 1
					section.BorderSizePixel = 0
					section.Size = UDim2.new(1, 0, 0, 0)
					section.LayoutOrder = 0
					section.Parent = sectionOuter

					local sectionContentLayout = Instance.new("UIListLayout")
					sectionContentLayout.Name = "SectionContentLayout"
					sectionContentLayout.Padding = UDim.new(0, 10)
					sectionContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
					sectionContentLayout.Parent = section

					local function applyCollapsed(state, animated)
						collapsed = state == true
						section.Visible = not collapsed
						local rotation = collapsed and 0 or 90
						if animated then
							Tween(sectionArrow, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								Rotation = rotation,
							}):Play()
						else
							sectionArrow.Rotation = rotation
						end
						if not collapsed and type(Settings.OnExpand) == "function" then Settings.OnExpand() end
					end

					sectionHeader.MouseEnter:Connect(UIThread.callback(function()
						sectionHeaderTitle.TextTransparency = 0
						sectionArrow.TextTransparency = 0.15
					end))
					sectionHeader.MouseLeave:Connect(UIThread.callback(function()
						sectionHeaderTitle.TextTransparency = 0.04
						sectionArrow.TextTransparency = 0.35
					end))
					sectionHeader.MouseButton1Click:Connect(UIThread.callback(function()
						applyCollapsed(not collapsed, true)
					end))

					function SectionFunctions:SetCollapsed(state)
						applyCollapsed(state, true)
					end
					function SectionFunctions:GetCollapsed()
						return collapsed
					end
					function SectionFunctions:UpdateName(name)
						sectionTitle = tostring(name or "Section")
						sectionHeaderTitle.Text = sectionTitle
					end

					revealForSearch = function()
						local wasCollapsed = collapsed
						if wasCollapsed then applyCollapsed(false, false) end
						return wasCollapsed
					end
					applyCollapsed(Settings.Collapsed == true, false)
				end

				if Settings.ThemePreview then ThemeEditor.createSample(appearance, section) end

				local function revealSection()
					local ancestor = parentSection and parentSection.reveal and parentSection.reveal() or false
					local own = revealForSearch and revealForSearch() or false
					return ancestor or own
				end

				function SectionFunctions:Section(childSettings)
					return TabFunctions:Section(childSettings, {content = section, reveal = revealSection})
				end

				local function registerElement(name, element)
					if not name or name == "" then return end
					table.insert(searchRegistry, {
						name = tostring(name),
						tabName = tabContext.name,
						element = element,
						tabSelectFunc = function() if tabContext.selectFunc then tabContext.selectFunc() end end,
						scrollFrame = tabContext.scrollFrame,
						revealFunc = revealSection,
					})
				end

				if Settings.Collapsible then
					registerElement(sectionTitle, sectionOuter)
				end

				function SectionFunctions:Button(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local ButtonFunctions = {Settings = Settings}
					local button = Instance.new("Frame")
					button.Name = "Button"
					button.AutomaticSize = Enum.AutomaticSize.Y
					button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					button.BackgroundTransparency = 1
					button.BorderColor3 = Color3.fromRGB(0, 0, 0)
					button.BorderSizePixel = 0
					button.Size = UDim2.new(1, 0, 0, 38)
					button.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = button
					end

					local buttonInteract = Instance.new("TextButton")
					buttonInteract.Name = "ButtonInteract"
					buttonInteract.FontFace = Font.new(assets.interFont)
					buttonInteract.RichText = true
					buttonInteract.TextColor3 = Color3.fromRGB(255, 255, 255)
					buttonInteract.TextSize = 13
					buttonInteract.TextTransparency = 0.10
					buttonInteract.TextTruncate = Enum.TextTruncate.AtEnd
					buttonInteract.TextXAlignment = Enum.TextXAlignment.Left
					buttonInteract.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					buttonInteract.BackgroundTransparency = 1
					buttonInteract.BorderColor3 = Color3.fromRGB(0, 0, 0)
					buttonInteract.BorderSizePixel = 0
					buttonInteract.Size = UDim2.fromScale(1, 1)
					do
						local padding = Instance.new("UIPadding")
						padding.PaddingLeft = UDim.new(0, 12)
						padding.PaddingRight = UDim.new(0, 34)
						padding.Parent = buttonInteract
					end
					buttonInteract.Parent = button
					buttonInteract.Text = ButtonFunctions.Settings.Name

					local buttonImage = Instance.new("ImageLabel")
					buttonImage.Name = "ButtonImage"
					buttonImage.Image = assets.buttonImage
					buttonImage.ImageTransparency = 0.22
					buttonImage.AnchorPoint = Vector2.new(1, 0.5)
					buttonImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					buttonImage.BackgroundTransparency = 1
					buttonImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
					buttonImage.BorderSizePixel = 0
					buttonImage.Position = UDim2.new(1, -12, 0.5, 0)
					buttonImage.Size = UDim2.fromOffset(15, 15)
					buttonImage.Parent = button

					do
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(0, 8)
						corner.Parent = button
						local outline = Instance.new("UIStroke")
						outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						outline.Transparency = 0.24
						outline.Parent = button
					end
					ThemeEditor.bind(appearance, buttonImage, "icon")
					ThemeEditor.motion(appearance, buttonInteract, button, "action", true)

					local function Callback()
						if ButtonFunctions.Settings.Callback then
							ButtonFunctions.Settings.Callback()
						end
					end

					buttonInteract.MouseButton1Click:Connect(UIThread.callback(Callback))
					function ButtonFunctions:UpdateName(Name)
						buttonInteract.Text = Name
					end
					function ButtonFunctions:SetVisibility(State)
						button.Visible = State
					end

					registerElement(Settings.Name, button)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = ButtonFunctions
					end
					function ButtonFunctions:CreateAddon()
						return buildAddon(button)
					end
					return ButtonFunctions
				end

				local function bindElementDescription(element, settings)
				    local description, padding
				    local function update(text)
				        text = type(text) == "string" and text or ""
				        settings.Description = text
				        local visible = text:find("%S") ~= nil
				        if visible and not description then
				            local row = Instance.new("Frame")
				            row.Name = "ControlRow"
				            row.BackgroundTransparency = 1
				            row.BorderSizePixel = 0
				            row.Size = UDim2.new(1, 0, 0, 38)
				            row.AutomaticSize = Enum.AutomaticSize.Y
				            row.LayoutOrder = 0
				            for _, child in ipairs(element:GetChildren()) do
				                if child:IsA("GuiObject") then
				                    child.Parent = row
				                    if child.Name == "ToggleName" or child.Name == "SliderName" then
				                        child.AnchorPoint = Vector2.new(0, 0)
				                        child.Position = UDim2.fromOffset(0, 11)
				                    elseif child.Name == "Toggle" then
				                        child.Position = UDim2.new(1, 0, 0, 19)
				                    elseif child.Name == "SliderElements" then
				                        child.Size = UDim2.new(1, 0, 0, 38)
				                    end
				                end
				            end
				            row.Parent = element
				            local layout = Instance.new("UIListLayout")
				            layout.FillDirection = Enum.FillDirection.Vertical
				            layout.SortOrder = Enum.SortOrder.LayoutOrder
				            layout.Parent = element
				            padding = Instance.new("UIPadding")
				            padding.Name = "DescriptionPadding"
				            padding.Parent = element
				            description = Instance.new("TextLabel")
				            description.Name = "ElementDescription"
				            description.BackgroundTransparency = 1
				            description.BorderSizePixel = 0
				            description.FontFace = Font.new(assets.interFont)
				            description.TextSize = 12
				            description.TextColor3 = Color3.fromRGB(155, 155, 155)
				            description.TextTransparency = 0.05
				            description.TextWrapped = true
				            description.TextXAlignment = Enum.TextXAlignment.Left
				            description.TextYAlignment = Enum.TextYAlignment.Top
				            description.AutomaticSize = Enum.AutomaticSize.Y
				            description.Size = UDim2.new(1, 0, 0, 0)
				            description.LayoutOrder = 1
				            description.Parent = element
				        end
				        if description then
				            description.Text = text
				            description.Visible = visible
				            padding.PaddingBottom = UDim.new(0, visible and 6 or 0)
				        end
				    end
				    update(settings.Description)
				    return update
				end

				buildAddon = function(row)
					local addons = {}

					local addonGuiParent = elumiaUI.Parent
					if not addonGuiParent then
						pcall(function() addonGuiParent = game:GetService("CoreGui") end)
					end
					if not addonGuiParent then
						addonGuiParent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
					end

					local MainGUI = addonGuiParent and addonGuiParent:FindFirstChild("ElumiaUIAddon")
					if not MainGUI then
						MainGUI = Instance.new("ScreenGui")
						MainGUI.Name = "ElumiaUIAddon"
						MainGUI.ScreenInsets = Enum.ScreenInsets.None
						MainGUI.ResetOnSpawn = false
						MainGUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
						MainGUI.DisplayOrder = 2147483647
						local uiScale = Instance.new("UIScale")
						uiScale.Scale = baseUIScale.Scale or 1
						uiScale.Parent = MainGUI
						baseUIScale.Changed:Connect(UIThread.callback(function()
							if uiScale.Parent then uiScale.Scale = baseUIScale.Scale end
						end))
						MainGUI.Parent = addonGuiParent
					end

					local togglerObj = row:FindFirstChild("Toggle", true)
					local rowPadding = row:FindFirstChildOfClass("UIPadding")
					local iconParent = row
					local iconPos

					if togglerObj and togglerObj:IsA("GuiObject") and togglerObj.Parent then
						iconParent = togglerObj.Parent
						local switchW = (togglerObj.Size.X.Offset > 0) and togglerObj.Size.X.Offset or 40
						iconPos = UDim2.new(1, -(switchW + 8), 0.5, 0)
					else
						if rowPadding then
							rowPadding.PaddingRight = UDim.new(0, rowPadding.PaddingRight.Offset + 24)
						else
							rowPadding = Instance.new("UIPadding")
							rowPadding.Name = "AddonPadding"
							rowPadding.PaddingRight = UDim.new(0, 24)
							rowPadding.Parent = row
						end
						if row:FindFirstChildOfClass("UIListLayout") then
							local holder = Instance.new("Frame")
							holder.Name = "AddonHolder"
							holder.BackgroundTransparency = 1
							holder.BorderSizePixel = 0
							holder.Size = UDim2.new(1, 0, 0, 0)
							holder.LayoutOrder = -1
							holder.Parent = row
							iconParent = holder
						end
						iconPos = UDim2.new(1, rowPadding.PaddingRight.Offset - 2, 0.5, 0)
					end

					local toggle2 = Instance.new("ImageButton")
					toggle2.Name = "AddonToggle"
					toggle2.Image = "rbxassetid://10734950309"
					toggle2.ImageColor3 = Color3.fromRGB(120, 120, 120)
					toggle2.AutoButtonColor = false
					toggle2.AnchorPoint = Vector2.new(1, 0.5)
					toggle2.BackgroundTransparency = 1
					toggle2.BorderSizePixel = 0
					toggle2.Position = iconPos
					toggle2.Size = UDim2.fromOffset(21, 18)
					toggle2.Parent = iconParent
					toggle2.ZIndex = 999

					local MainFrame = Instance.new("ScrollingFrame")
					MainFrame.Name = "AddonsFrame"
					MainFrame.AutomaticSize = Enum.AutomaticSize.None
					MainFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
					MainFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
					MainFrame.ScrollingDirection = Enum.ScrollingDirection.Y
					MainFrame.ScrollBarThickness = 4
					MainFrame.ScrollBarImageColor3 = Color3.fromRGB(220, 220, 220)
					MainFrame.ScrollBarImageTransparency = 0.45
					MainFrame.ClipsDescendants = true
					MainFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					MainFrame.BackgroundTransparency = 0.2
					MainFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
					MainFrame.BorderSizePixel = 0
					MainFrame.Active = true
					MainFrame.Parent = MainGUI
					MainFrame.ZIndex = 999
					ThemeEditor.bind(appearance, MainFrame, "addonPanel")

					MainFrame.DescendantAdded:Connect(UIThread.callback(function(cc)
						if cc:IsA("GuiObject") then
							cc.ZIndex = 1005
						end
					end))

					local globalSettingsUIStroke = Instance.new("UIStroke")
					globalSettingsUIStroke.Name = "GlobalSettingsUIStroke"
					globalSettingsUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					globalSettingsUIStroke.Transparency = 0.9
					globalSettingsUIStroke.Parent = MainFrame
					ThemeEditor.bind(appearance, globalSettingsUIStroke, "line")

					local globalSettingsUICorner = Instance.new("UICorner")
					globalSettingsUICorner.Name = "GlobalSettingsUICorner"
					globalSettingsUICorner.CornerRadius = UDim.new(0, 10)
					globalSettingsUICorner.Parent = MainFrame

					local globalSettingsUIPadding = Instance.new("UIPadding")
					globalSettingsUIPadding.Name = "GlobalSettingsUIPadding"
					globalSettingsUIPadding.PaddingBottom = UDim.new(0, 20)
					globalSettingsUIPadding.PaddingTop = UDim.new(0, 22)
					globalSettingsUIPadding.PaddingLeft = UDim.new(0, 25)
					globalSettingsUIPadding.PaddingRight = UDim.new(0, 20)
					globalSettingsUIPadding.Parent = MainFrame

					local globalSettingsUIListLayout = Instance.new("UIListLayout")
					globalSettingsUIListLayout.Name = "GlobalSettingsUIListLayout"
					globalSettingsUIListLayout.Padding = UDim.new(0, 5)
					globalSettingsUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					globalSettingsUIListLayout.Parent = MainFrame

					local globalSettingsUIScale = Instance.new("UIScale")
					globalSettingsUIScale.Name = "UIScale"
					globalSettingsUIScale.Scale = 1e-07
					globalSettingsUIScale.Parent = MainFrame

					local addonOpen = false
					local function updateFramePosition()
						if not MainFrame.Parent then return end
						local screenSize = MainGUI.AbsoluteSize
						if not screenSize or screenSize.X <= 0 or screenSize.Y <= 0 then return end
						local uiScaleObj = MainGUI:FindFirstChildOfClass("UIScale")
						local scaleVal = (uiScaleObj and uiScaleObj.Scale > 0) and uiScaleObj.Scale or 1
						local viewW = screenSize.X / scaleVal
						local viewH = screenSize.Y / scaleVal
						local btnX = toggle2.AbsolutePosition.X / scaleVal
						local btnY = toggle2.AbsolutePosition.Y / scaleVal
						local btnW = toggle2.AbsoluteSize.X / scaleVal
						local margin = 8
						local posX = math.floor(btnX + btnW + 8)
						local availW = math.floor(viewW - posX - margin)
						local panelW = math.min(385, math.max(200, availW))
						local padY = globalSettingsUIPadding.PaddingTop.Offset + globalSettingsUIPadding.PaddingBottom.Offset
						local contentH = math.ceil((globalSettingsUIListLayout.AbsoluteContentSize.Y / scaleVal) + padY + 6)
						local maxH = math.max(160, math.floor(viewH - 24))
						local panelH = math.clamp(contentH, 60, maxH)
						MainFrame.Size = UDim2.fromOffset(panelW, panelH)
						local posY = math.clamp(btnY, margin, math.max(margin, viewH - panelH - margin))
						MainFrame.Position = UDim2.fromOffset(posX, math.floor(posY))
					end
					baseUIScale.Changed:Connect(UIThread.callback(function()
						if addonOpen then task.defer(updateFramePosition) end
					end))
					MainGUI:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(function()
						if addonOpen then updateFramePosition() end
					end))
					globalSettingsUIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(UIThread.callback(function()
						if addonOpen then updateFramePosition() end
					end))

					local scrollParent = toggle2:FindFirstAncestorWhichIsA("ScrollingFrame")
					local function isOutOfFrame()
						local anc = toggle2
						while anc and anc ~= base.Parent do
							if anc:IsA("GuiObject") and not anc.Visible then
								return true
							end
							anc = anc.Parent
						end
						if toggle2.AbsoluteSize.X <= 0 or toggle2.AbsoluteSize.Y <= 0 then return true end
						local buttonPos = toggle2.AbsolutePosition
						local buttonSize = toggle2.AbsoluteSize
						local function outside(box)
							if not box or not box:IsA("GuiObject") then return false end
							local bp = box.AbsolutePosition
							local bs = box.AbsoluteSize
							return buttonPos.Y + buttonSize.Y <= bp.Y
								or buttonPos.Y >= bp.Y + bs.Y
								or buttonPos.X + buttonSize.X <= bp.X
								or buttonPos.X >= bp.X + bs.X
						end
						if outside(base) then return true end
						if scrollParent and outside(scrollParent) then return true end
						return false
					end

					local function setAddonOpen(open)
						addonOpen = open == true
						globalSettingsUIScale.Scale = addonOpen and 1 or 1e-07
						if addonOpen then
							task.defer(function()
								if MainFrame.Parent then updateFramePosition() end
							end)
						end
					end

					local function refreshAddonFrame()
						updateFramePosition()
						local out = false
						local ok, result = pcall(isOutOfFrame)
						if ok then out = result end
						if out and addonOpen then setAddonOpen(false) end
					end

					updateFramePosition()

					toggle2:GetPropertyChangedSignal("AbsolutePosition"):Connect(UIThread.callback(refreshAddonFrame))
					toggle2:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(refreshAddonFrame))
					MainFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(updateFramePosition))
					base:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(function()
						if not base.Visible and addonOpen then setAddonOpen(false) end
					end))
					do
						local anc = toggle2
						while anc and anc ~= base do
							if anc:IsA("GuiObject") then
								anc:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(function()
									if addonOpen and isOutOfFrame() then
										setAddonOpen(false)
									end
								end))
							end
							anc = anc.Parent
						end
					end
					if scrollParent then
						scrollParent:GetPropertyChangedSignal("CanvasPosition"):Connect(UIThread.callback(refreshAddonFrame))
					end
					toggle2.AncestryChanged:Connect(UIThread.callback(function()
						if toggle2.Parent then return end
						setAddonOpen(false)
						if MainFrame.Parent then MainFrame:Destroy() end
						local remaining = 0
						for _, child in ipairs(MainGUI:GetChildren()) do
							if child:IsA("Frame") and child.Parent then remaining += 1 end
						end
						if remaining == 0 and MainGUI.Parent then MainGUI:Destroy() end
					end))

					toggle2.MouseEnter:Connect(UIThread.callback(function()
						toggle2.ImageColor3 = Color3.fromRGB(209, 209, 209)
					end))
					toggle2.MouseLeave:Connect(UIThread.callback(function()
						toggle2.ImageColor3 = Color3.fromRGB(120, 120, 120)
					end))
					toggle2.MouseButton1Click:Connect(UIThread.callback(function()
						setAddonOpen(not addonOpen)
					end))

					elumiaUI.Destroying:Connect(UIThread.callback(function()
						if MainGUI.Parent then MainGUI:Destroy() end
					end))

					addons.addons = MainFrame

					setmetatable(addons, { __index = SectionFunctions })

					return addons
				end

				function SectionFunctions:Toggle(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local ToggleFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Toggle" }
					local toggle = Instance.new("Frame")
					toggle.Name = "Toggle"
					toggle.AutomaticSize = Enum.AutomaticSize.Y
					toggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					toggle.BackgroundTransparency = 1
					toggle.BorderColor3 = Color3.fromRGB(0, 0, 0)
					toggle.BorderSizePixel = 0
					toggle.Size = UDim2.new(1, 0, 0, 38)
					toggle.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = toggle
					end

					local toggleName = Instance.new("TextLabel")
					toggleName.Name = "ToggleName"
					toggleName.FontFace = Font.new(assets.interFont)
					toggleName.Text = ToggleFunctions.Settings.Name
					toggleName.RichText = true
					toggleName.TextColor3 = Color3.fromRGB(255, 255, 255)
					toggleName.TextSize = 13
					toggleName.TextTransparency = 0.12
					toggleName.TextWrapped = true
					toggleName.TextTruncate = Enum.TextTruncate.None
					toggleName.TextXAlignment = Enum.TextXAlignment.Left
					toggleName.TextYAlignment = Enum.TextYAlignment.Top
					toggleName.AnchorPoint = Vector2.new(0, 0.5)
					toggleName.AutomaticSize = Enum.AutomaticSize.Y
					toggleName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					toggleName.BackgroundTransparency = 1
					toggleName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					toggleName.BorderSizePixel = 0
					toggleName.Position = UDim2.fromScale(0, 0.5)
					toggleName.Size = UDim2.new(1, -50, 0, 0)
					toggleName.Parent = toggle

					local toggle1 = Instance.new("ImageButton")
					toggle1.Name = "Toggle"
					toggle1.Image = assets.toggleBackground
					toggle1.ImageColor3 = Color3.fromRGB(87, 86, 86)
					toggle1.AutoButtonColor = false
					toggle1.AnchorPoint = Vector2.new(1, 0.5)
					toggle1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					toggle1.BackgroundTransparency = 1
					toggle1.BorderColor3 = Color3.fromRGB(0, 0, 0)
					toggle1.BorderSizePixel = 0
					toggle1.Position = UDim2.fromScale(1, 0.5)
					toggle1.Size = UDim2.fromOffset(41, 21)
					toggle1.ImageTransparency = 0.5

					local toggleUIPadding = Instance.new("UIPadding")
					toggleUIPadding.Name = "ToggleUIPadding"
					toggleUIPadding.PaddingBottom = UDim.new(0, 1)
					toggleUIPadding.PaddingLeft = UDim.new(0, -2)
					toggleUIPadding.PaddingRight = UDim.new(0, 3)
					toggleUIPadding.PaddingTop = UDim.new(0, 1)
					toggleUIPadding.Parent = toggle1

					local togglerHead = Instance.new("ImageLabel")
					togglerHead.Name = "TogglerHead"
					togglerHead.Image = assets.togglerHead
					togglerHead.ImageColor3 = Color3.fromRGB(255, 255, 255)
					togglerHead.AnchorPoint = Vector2.new(1, 0.5)
					togglerHead.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					togglerHead.BackgroundTransparency = 1
					togglerHead.BorderColor3 = Color3.fromRGB(0, 0, 0)
					togglerHead.BorderSizePixel = 0
					togglerHead.Position = UDim2.fromScale(0.5, 0.5)
					togglerHead.Size = UDim2.fromOffset(15, 15)
					togglerHead.ZIndex = 2
					togglerHead.Parent = toggle1
					togglerHead.ImageTransparency = 0.8

					toggle1.Parent = toggle
					do
						local outline = Instance.new("UIStroke")
						outline.Name = "ToggleOutline"
						outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						outline.Transparency = 1
						outline.Parent = toggle1
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(0.5, 0)
						corner.Parent = toggle1
					end

					local toggle1Transparency = {Enabled = 0, Disabled = 0.07}
					local togglerHeadTransparency = {Enabled = 0, Disabled = 0.16}

					local TweenSettings = {
						Info = TweenInfo.new(0.15, Enum.EasingStyle.Quad),

						EnabledPosition = UDim2.new(1, 0, 0.5, 0),
						DisabledPosition = UDim2.new(0, 18, 0.5, 0),
					}

					local togglebool = ToggleFunctions.Settings.Default

					local function NewState(State, callback)
						local transparencyValues = State and {toggle1Transparency.Enabled, togglerHeadTransparency.Enabled}
							or {toggle1Transparency.Disabled, togglerHeadTransparency.Disabled}
						local position = State and TweenSettings.EnabledPosition or TweenSettings.DisabledPosition

						ThemeEditor.animate(appearance, toggle1, TweenSettings.Info, {
							ImageTransparency = transparencyValues[1],
						})
						ThemeEditor.animate(appearance, togglerHead, TweenSettings.Info, {
							ImageTransparency = transparencyValues[2],
							Position = position,
						})

						ToggleFunctions.State = State
						toggle1:SetAttribute("ElumiaUIEnabled", State == true)
						ThemeEditor.style(appearance, toggle1, "toggle")
						if callback then
							callback(togglebool)
						end
					end

					NewState(togglebool)
					ThemeEditor.motion(appearance, toggle1, toggle1, "toggle", true)

					local function Toggle()
						togglebool = not togglebool
						NewState(togglebool, ToggleFunctions.Settings.Callback)
					end

					toggle1.MouseButton1Click:Connect(UIThread.callback(Toggle))

					function ToggleFunctions:Toggle()
						Toggle()
					end
					function ToggleFunctions:UpdateState(State)
						togglebool = State
						NewState(togglebool, ToggleFunctions.Settings.Callback)
					end
					function ToggleFunctions:GetState()
						return togglebool
					end
					function ToggleFunctions:UpdateName(Name)
						toggleName.Text = Name
					end
					function ToggleFunctions:SetVisibility(State)
						toggle.Visible = State
					end

					local updateDescription = bindElementDescription(toggle, ToggleFunctions.Settings)
					function ToggleFunctions:UpdateDescription(text) updateDescription(text) end

					registerElement(Settings.Name, toggle)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = ToggleFunctions
					end
					function ToggleFunctions:CreateAddon()
						return buildAddon(toggle)
					end
					return ToggleFunctions
				end

				function SectionFunctions:Slider(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					Settings.Minimum = Settings.Minimum or Settings.Min
					Settings.Maximum = Settings.Maximum or Settings.Max
					local SliderFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Slider" }
					local slider = Instance.new("Frame")
					slider.Name = "Slider"
					slider.AutomaticSize = Enum.AutomaticSize.Y
					slider.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					slider.BackgroundTransparency = 1
					slider.BorderColor3 = Color3.fromRGB(0, 0, 0)
					slider.BorderSizePixel = 0
					slider.Size = UDim2.new(1, 0, 0, 38)
					slider.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = slider
					end

					local sliderName = Instance.new("TextLabel")
					sliderName.Name = "SliderName"
					sliderName.FontFace = Font.new(assets.interFont)
					sliderName.Text = SliderFunctions.Settings.Name
					sliderName.RichText = true
					sliderName.TextColor3 = Color3.fromRGB(255, 255, 255)
					sliderName.TextSize = 12
					sliderName.TextTransparency = 0.12
					sliderName.TextWrapped = true
					sliderName.TextXAlignment = Enum.TextXAlignment.Left
					sliderName.TextYAlignment = Enum.TextYAlignment.Top
					sliderName.AnchorPoint = Vector2.new(0, 0.5)
					sliderName.AutomaticSize = Enum.AutomaticSize.Y
					sliderName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					sliderName.BackgroundTransparency = 1
					sliderName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					sliderName.BorderSizePixel = 0
					sliderName.Position = UDim2.fromScale(0, 0.5)
					sliderName.Size = UDim2.new(0.35, 0, 0, 0)
					sliderName.Parent = slider

					local sliderElements = Instance.new("Frame")
					sliderElements.Name = "SliderElements"
					sliderElements.AnchorPoint = Vector2.new(1, 0)
					sliderElements.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					sliderElements.BackgroundTransparency = 1
					sliderElements.BorderColor3 = Color3.fromRGB(0, 0, 0)
					sliderElements.BorderSizePixel = 0
					sliderElements.Position = UDim2.fromScale(1, 0)
					sliderElements.Size = UDim2.fromScale(1, 1)

					local sliderValue = Instance.new("TextBox")
					sliderValue.Name = "SliderValue"
					sliderValue.FontFace = Font.new(assets.interFont)
					sliderValue.TextColor3 = Color3.fromRGB(255, 255, 255)
					sliderValue.TextSize = 12
					sliderValue.TextTransparency = 0.1
					sliderValue.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					sliderValue.BackgroundTransparency = 0.95
					sliderValue.BorderColor3 = Color3.fromRGB(0, 0, 0)
					sliderValue.BorderSizePixel = 0
					local function makeStepBtn(name, labelText, layoutOrder)
						local btn = Instance.new("TextButton")
						btn.Name = name
						btn.AutoButtonColor = true
						btn.FontFace = Font.new(assets.interFont)
						btn.Text = labelText
						btn.TextColor3 = Color3.fromRGB(255, 255, 255)
						btn.TextSize = 13
						btn.TextTransparency = 0.1
						btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						btn.BackgroundTransparency = 0.94
						btn.BorderSizePixel = 0
						btn.LayoutOrder = layoutOrder
						btn.Size = UDim2.fromOffset(20, 22)

						local c = Instance.new("UICorner")
						c.CornerRadius = UDim.new(0, 4)
						c.Parent = btn

						local s = Instance.new("UIStroke")
						s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						s.Color = Color3.fromRGB(255, 255, 255)
						s.Transparency = 0.9
						s.Parent = btn

						btn.Parent = sliderElements
						ThemeEditor.bind(appearance, btn, "field")
						return btn
					end

					local decBtn = makeStepBtn("SliderDec", "<", 1)

					sliderValue.LayoutOrder = 2
					sliderValue.Position = UDim2.fromScale(-0.0789, 0.171)
					sliderValue.Size = UDim2.fromOffset(38, 22)
					sliderValue.ClipsDescendants = true

					local sliderValueUICorner = Instance.new("UICorner")
					sliderValueUICorner.Name = "SliderValueUICorner"
					sliderValueUICorner.CornerRadius = UDim.new(0, 4)
					sliderValueUICorner.Parent = sliderValue

					local sliderValueUIStroke = Instance.new("UIStroke")
					sliderValueUIStroke.Name = "SliderValueUIStroke"
					sliderValueUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					sliderValueUIStroke.Color = Color3.fromRGB(255, 255, 255)
					sliderValueUIStroke.Transparency = 0.9
					sliderValueUIStroke.Parent = sliderValue

					local sliderValueUIPadding = Instance.new("UIPadding")
					sliderValueUIPadding.Name = "SliderValueUIPadding"
					sliderValueUIPadding.PaddingLeft = UDim.new(0, 2)
					sliderValueUIPadding.PaddingRight = UDim.new(0, 2)
					sliderValueUIPadding.Parent = sliderValue

					sliderValue.Parent = sliderElements
					ThemeEditor.bind(appearance, sliderValue, "field")
					do
						local sanitizingNum = false
						local allowNeg = (tonumber(Settings.Minimum) or 0) < 0
						local allowDec = (tonumber(Settings.Precision) or 0) > 0
						sliderValue:GetPropertyChangedSignal("Text"):Connect(function()
							if sanitizingNum or not sliderValue:IsFocused() then return end
							local raw = sliderValue.Text
							local pat = allowNeg and (allowDec and "[^%d%.%-]" or "[^%d%-]") or (allowDec and "[^%d%.]" or "[^%d]")
							local cleaned = string.gsub(raw, pat, "")
							if cleaned ~= raw then
								sanitizingNum = true
								sliderValue.Text = cleaned
								sanitizingNum = false
							end
						end)
					end

					local incBtn = makeStepBtn("SliderInc", ">", 3)

					local sliderElementsUIListLayout = Instance.new("UIListLayout")
					sliderElementsUIListLayout.Name = "SliderElementsUIListLayout"
					sliderElementsUIListLayout.Padding = UDim.new(0, 6)
					sliderElementsUIListLayout.FillDirection = Enum.FillDirection.Horizontal
					sliderElementsUIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
					sliderElementsUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					sliderElementsUIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
					sliderElementsUIListLayout.Parent = sliderElements

					local sliderBar = Instance.new("ImageLabel")
					sliderBar.Name = "SliderBar"
					sliderBar.Image = assets.sliderbar
					sliderBar.ImageColor3 = Color3.fromRGB(87, 86, 86)
					sliderBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					sliderBar.BackgroundTransparency = 1
					sliderBar.BorderColor3 = Color3.fromRGB(0, 0, 0)
					sliderBar.BorderSizePixel = 0
					sliderBar.Position = UDim2.fromScale(0.219, 0.457)
					sliderBar.Size = UDim2.fromOffset(88, 5)

					local fill = Instance.new("Frame")
					fill.Name = "SliderFill"
					fill.Size = UDim2.fromScale(0, 1)
					fill.BorderSizePixel = 0
					fill.Parent = sliderBar
					ThemeEditor.bind(appearance, sliderBar, "track")
					do
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(1, 0)
						corner.Parent = fill
					end
					ThemeEditor.bind(appearance, fill, "slider")

					local sliderHead = Instance.new("ImageButton")
					sliderHead.Name = "SliderHead"
					sliderHead.Image = assets.sliderhead
					sliderHead.AnchorPoint = Vector2.new(0.5, 0.5)
					sliderHead.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					sliderHead.BackgroundTransparency = 1
					sliderHead.BorderColor3 = Color3.fromRGB(0, 0, 0)
					sliderHead.BorderSizePixel = 0
					sliderHead.Position = UDim2.fromScale(1, 0.5)
					sliderHead.Size = UDim2.fromOffset(12, 12)
					sliderHead.Parent = sliderBar
					ThemeEditor.bind(appearance, sliderHead, "icon")

					sliderBar.Parent = sliderElements

					local sliderElementsUIPadding = Instance.new("UIPadding")
					sliderElementsUIPadding.Name = "SliderElementsUIPadding"
					sliderElementsUIPadding.PaddingTop = UDim.new(0, 3)
					sliderElementsUIPadding.Parent = sliderElements

					sliderElements.Parent = slider

					local dragging = false

					local DisplayMethods = {
						Hundredths = function(sliderValue)
							return string.format("%.2f", sliderValue)
						end,
						Tenths = function(sliderValue)
							return string.format("%.1f", sliderValue)
						end,
						Round = function(sliderValue, precision)
							if precision then
								return string.format("%." .. precision .. "f", sliderValue)
							else
								return tostring(math.round(sliderValue))
							end
						end,
						Degrees = function(sliderValue, precision)
							local formattedValue = precision and string.format("%." .. precision .. "f", sliderValue) or tostring(sliderValue)
							return formattedValue .. "°"
						end,
						Percent = function(sliderValue, precision)
							local percentage = (sliderValue - SliderFunctions.Settings.Minimum) / (SliderFunctions.Settings.Maximum - SliderFunctions.Settings.Minimum) * 100
							return precision and string.format("%." .. precision .. "f", percentage) .. "%" or tostring(math.round(percentage)) .. "%"
						end,
						Value = function(sliderValue, precision)
							return precision and string.format("%." .. precision .. "f", sliderValue) or tostring(sliderValue)
						end
					}

					local ValueDisplayMethod = DisplayMethods[SliderFunctions.Settings.DisplayMethod] or DisplayMethods.Value
					local finalValue

					local function SetValue(val, ignorecallback)
						local posXScale

						if typeof(val) == "Instance" then
							local input = val
							posXScale = math.clamp((input.Position.X - sliderBar.AbsolutePosition.X) / sliderBar.AbsoluteSize.X, 0, 1)
						else
							local value = val
							posXScale = (value - SliderFunctions.Settings.Minimum) / (SliderFunctions.Settings.Maximum - SliderFunctions.Settings.Minimum)
						end

						local pos = UDim2.new(posXScale, 0, 0.5, 0)
						sliderHead.Position = pos
						fill.Size = UDim2.fromScale(math.clamp(posXScale, 0, 1), 1)
						fill.Visible = posXScale > 0

						finalValue = posXScale * (SliderFunctions.Settings.Maximum - SliderFunctions.Settings.Minimum) + SliderFunctions.Settings.Minimum

						sliderValue.Text = (SliderFunctions.Settings.Prefix or "") .. ValueDisplayMethod(finalValue, SliderFunctions.Settings.Precision) .. (SliderFunctions.Settings.Suffix or "")

						if not ignorecallback then
							task.spawn(function()
								if SliderFunctions.Settings.Callback then
									SliderFunctions.Settings.Callback(finalValue)
								end
							end)
						end

						SliderFunctions.Value = finalValue
					end

					SetValue(SliderFunctions.Settings.Default, true)

					sliderHead.InputBegan:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							dragging = true
							SetValue(input)
						end
					end))

					sliderHead.InputEnded:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							dragging = false
							if SliderFunctions.Settings.onInputComplete then
								SliderFunctions.Settings.onInputComplete(finalValue)
							end
						end
					end))

					sliderValue.FocusLost:Connect(UIThread.callback(function(enterPressed)
						local inputText = sliderValue.Text
						local value, isPercent = inputText:match("^(%-?%d+%.?%d*)(%%?)$")

						if value then
							value = tonumber(value)
							isPercent = isPercent == "%"

							if isPercent then
								value = SliderFunctions.Settings.Minimum + (value / 100) * (SliderFunctions.Settings.Maximum - SliderFunctions.Settings.Minimum)
							end

							local newValue = math.clamp(value, SliderFunctions.Settings.Minimum, SliderFunctions.Settings.Maximum)
							SetValue(newValue)
						else
							sliderValue.Text = ValueDisplayMethod(sliderValue)
						end

						if SliderFunctions.Settings.onInputComplete then
							SliderFunctions.Settings.onInputComplete(finalValue)
						end
					end))

					UserInputService.InputChanged:Connect(UIThread.callback(function(input)
						if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
							SetValue(input)
						end
					end))

					local function nudgeSlider(delta)
						local step = tonumber(SliderFunctions.Settings.Increment)
						if not step or step <= 0 then
							local prec = tonumber(SliderFunctions.Settings.Precision) or 0
							step = 10 ^ (-prec)
						end
						if not step or step <= 0 then step = 1 end
						local minV = tonumber(SliderFunctions.Settings.Minimum) or 0
						local maxV = tonumber(SliderFunctions.Settings.Maximum) or 100
						local curV = tonumber(finalValue) or minV
						local nextVal = math.clamp(curV + (delta * step), minV, maxV)
						SetValue(nextVal)
						if SliderFunctions.Settings.onInputComplete then
							SliderFunctions.Settings.onInputComplete(finalValue)
						end
					end

					decBtn.MouseButton1Click:Connect(UIThread.callback(function()
						nudgeSlider(-1)
					end))
					incBtn.MouseButton1Click:Connect(UIThread.callback(function()
						nudgeSlider(1)
					end))

					local function updateSliderBarSize()
						local padding = sliderElementsUIListLayout.Padding.Offset
						local sliderValueWidth = sliderValue.AbsoluteSize.X
						local decW = decBtn.AbsoluteSize.X
						local incW = incBtn.AbsoluteSize.X
						local sliderNameWidth = sliderName.AbsoluteSize.X
						local totalWidth = sliderElements.AbsoluteSize.X

						local newBarWidth = math.max(48, math.round((totalWidth - (padding * 3) - sliderValueWidth - decW - incW - sliderNameWidth - 10) / baseUIScale.Scale))
						if sliderBar.Size.X.Offset ~= newBarWidth then
							sliderBar.Size = UDim2.new(sliderBar.Size.X.Scale, newBarWidth, sliderBar.Size.Y.Scale, sliderBar.Size.Y.Offset)
						end
					end

					updateSliderBarSize()

					sliderName:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(updateSliderBarSize))
					section:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(updateSliderBarSize))

					function SliderFunctions:UpdateName(Name)
						sliderName.Text = Name
					end
					function SliderFunctions:SetVisibility(State)
						slider.Visible = State
					end
					function SliderFunctions:UpdateValue(Value)
						SetValue(tonumber(Value), true)
					end
					function SliderFunctions:GetValue()
						return finalValue
					end

					local updateDescription = bindElementDescription(slider, SliderFunctions.Settings)
					function SliderFunctions:UpdateDescription(text) updateDescription(text) end

					registerElement(Settings.Name, slider)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = SliderFunctions
					end
					function SliderFunctions:CreateAddon()
						return buildAddon(slider)
					end
					return SliderFunctions
				end

				function SectionFunctions:Input(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local InputFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Input" }
					local input = Instance.new("Frame")
					input.Name = "Input"
					input.AutomaticSize = Enum.AutomaticSize.Y
					input.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					input.BackgroundTransparency = 1
					input.BorderColor3 = Color3.fromRGB(0, 0, 0)
					input.BorderSizePixel = 0
					input.Size = UDim2.new(1, 0, 0, 38)
					input.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = input
					end

					local inputName = Instance.new("TextLabel")
					inputName.Name = "InputName"
					inputName.FontFace = Font.new(assets.interFont)
					inputName.Text = InputFunctions.Settings.Name
					inputName.RichText = true
					inputName.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName.TextSize = 13
					inputName.TextTransparency = 0.12
					inputName.TextTruncate = Enum.TextTruncate.AtEnd
					inputName.TextXAlignment = Enum.TextXAlignment.Left
					inputName.TextYAlignment = Enum.TextYAlignment.Top
					inputName.AnchorPoint = Vector2.new(0, 0.5)
					inputName.AutomaticSize = Enum.AutomaticSize.XY
					inputName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName.BackgroundTransparency = 1
					inputName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName.BorderSizePixel = 0
					inputName.Position = UDim2.fromScale(0, 0.5)
					inputName.Parent = input

					local inputBox = Instance.new("TextBox")
					inputBox.Name = "InputBox"
					inputBox.FontFace = Font.new(assets.interFont)
					inputBox.Text = "Hello world!"
					inputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox.TextSize = 12
					inputBox.TextTransparency = 0.1
					inputBox.AnchorPoint = Vector2.new(1, 0.5)
					inputBox.AutomaticSize = Enum.AutomaticSize.X
					inputBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox.BackgroundTransparency = 0.95
					inputBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox.BorderSizePixel = 0
					inputBox.ClipsDescendants = true
					inputBox.LayoutOrder = 1
					inputBox.Position = UDim2.fromScale(1, 0.5)
					inputBox.Size = UDim2.fromOffset(21, 21)
					inputBox.TextXAlignment = Enum.TextXAlignment.Right

					local inputBoxUICorner = Instance.new("UICorner")
					inputBoxUICorner.Name = "InputBoxUICorner"
					inputBoxUICorner.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner.Parent = inputBox

					local inputBoxUIStroke = Instance.new("UIStroke")
					inputBoxUIStroke.Name = "InputBoxUIStroke"
					inputBoxUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke.Transparency = 0.9
					inputBoxUIStroke.Parent = inputBox

					local inputBoxUIPadding = Instance.new("UIPadding")
					inputBoxUIPadding.Name = "InputBoxUIPadding"
					inputBoxUIPadding.PaddingLeft = UDim.new(0, 5)
					inputBoxUIPadding.PaddingRight = UDim.new(0, 5)
					inputBoxUIPadding.Parent = inputBox

					local inputBoxUISizeConstraint = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint.Parent = inputBox

					inputBox.Parent = input
					ThemeEditor.bind(appearance, inputBox, "field")

					local Input = input
					local InputBox = inputBox
					local InputName = inputName
					local Constraint = inputBoxUISizeConstraint

					local function applyCharacterLimit(value)
						if InputFunctions.Settings.CharacterLimit then
							return value:sub(1, InputFunctions.Settings.CharacterLimit)
						end
						return value
					end

					local CharacterSubs = {
						All = function(value)
							return applyCharacterLimit(value)
						end,
						Numeric = function(value)
							local result = value:match("^%-?%d*$") and value or value:gsub("[^%d-]", ""):gsub("(%-)", function(match, pos)
								return pos == 1 and match or ""
							end)
							return applyCharacterLimit(result)
						end,
						Alphabetic = function(value)
							return applyCharacterLimit(value:gsub("[^a-zA-Z ]", ""))
						end,
						AlphaNumeric = function(value)
							return applyCharacterLimit(value:gsub("[^a-zA-Z0-9]", ""))
						end,
					}

					local AcceptedCharacters

					if type(InputFunctions.Settings.AcceptedCharacters) == "function" then
						AcceptedCharacters = InputFunctions.Settings.AcceptedCharacters
					else
						AcceptedCharacters = CharacterSubs[InputFunctions.Settings.AcceptedCharacters] or CharacterSubs.All
					end

					InputBox.AutomaticSize = Enum.AutomaticSize.X

					local function checkSize()
						local nameWidth = InputName.AbsoluteSize.X
						local totalWidth = Input.AbsoluteSize.X

						local maxWidth = (totalWidth - nameWidth - 20) / baseUIScale.Scale
						Constraint.MaxSize = Vector2.new(maxWidth, 9e9)
					end

					checkSize()
					InputName:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(checkSize))

					InputBox.FocusLost:Connect(UIThread.callback(function()
						local inputText = InputBox.Text
						local filteredText = AcceptedCharacters(inputText)
						InputBox.Text = filteredText
						task.spawn(function()
							if InputFunctions.Settings.Callback then
								InputFunctions.Settings.Callback(filteredText)
							end
						end)
					end))
					InputBox.Text = InputFunctions.Settings.Default or ""
					InputBox.PlaceholderText = InputFunctions.Settings.Placeholder or ""

					InputBox:GetPropertyChangedSignal("Text"):Connect(UIThread.callback(function()
						InputBox.Text = AcceptedCharacters(InputBox.Text)
						if InputFunctions.Settings.onChanged then
							InputFunctions.Settings.onChanged(InputBox.Text)
						end
						InputFunctions.Text = InputBox.Text
					end))

					function InputFunctions:UpdateName(Name)
						inputName.Text = Name
					end
					function InputFunctions:SetVisibility(State)
						input.Visible = State
					end
					function InputFunctions:GetInput()
						return InputBox.Text
					end
					function InputFunctions:UpdatePlaceholder(Placeholder)
						inputBox.PlaceholderText = Placeholder
					end
					function InputFunctions:UpdateText(Text, ignoreCallback)
						local filteredText = AcceptedCharacters(Text)
						InputBox.Text = filteredText
						InputFunctions.Text = filteredText
						if ignoreCallback then return end
						task.spawn(function()
							if InputFunctions.Settings.Callback then
								InputFunctions.Settings.Callback(filteredText)
							end
						end)
					end

					registerElement(Settings.Name, input)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = InputFunctions
					end
					function InputFunctions:CreateAddon()
						return buildAddon(input)
					end
					return InputFunctions
				end

				function SectionFunctions:Keybind(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local KeybindFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Keybind" }
					local keybind = Instance.new("Frame")
					keybind.Name = "Keybind"
					keybind.AutomaticSize = Enum.AutomaticSize.Y
					keybind.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					keybind.BackgroundTransparency = 1
					keybind.BorderColor3 = Color3.fromRGB(0, 0, 0)
					keybind.BorderSizePixel = 0
					keybind.Size = UDim2.new(1, 0, 0, 38)
					keybind.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = keybind
					end

					local keybindName = Instance.new("TextLabel")
					keybindName.Name = "KeybindName"
					keybindName.FontFace = Font.new(assets.interFont)
					keybindName.Text = KeybindFunctions.Settings.Name
					keybindName.RichText = true
					keybindName.TextColor3 = Color3.fromRGB(255, 255, 255)
					keybindName.TextSize = 13
					keybindName.TextTransparency = 0.12
					keybindName.TextTruncate = Enum.TextTruncate.AtEnd
					keybindName.TextXAlignment = Enum.TextXAlignment.Left
					keybindName.TextYAlignment = Enum.TextYAlignment.Top
					keybindName.AnchorPoint = Vector2.new(0, 0.5)
					keybindName.AutomaticSize = Enum.AutomaticSize.XY
					keybindName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					keybindName.BackgroundTransparency = 1
					keybindName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					keybindName.BorderSizePixel = 0
					keybindName.Position = UDim2.fromScale(0, 0.5)
					keybindName.Parent = keybind

					local binderBox = Instance.new("TextBox")
					binderBox.Name = "BinderBox"
					binderBox.CursorPosition = -1
					binderBox.FontFace = Font.new(assets.interFont)
					binderBox.PlaceholderText = "..."
					binderBox.Text = ""
					binderBox.TextColor3 = Color3.fromRGB(255, 255, 255)
					binderBox.TextSize = 12
					binderBox.TextTransparency = 0.1
					binderBox.AnchorPoint = Vector2.new(1, 0.5)
					binderBox.AutomaticSize = Enum.AutomaticSize.X
					binderBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					binderBox.BackgroundTransparency = 0.95
					binderBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
					binderBox.BorderSizePixel = 0
					binderBox.ClipsDescendants = true
					binderBox.LayoutOrder = 1
					binderBox.Position = UDim2.fromScale(1, 0.5)
					binderBox.Size = UDim2.fromOffset(21, 21)

					local binderBoxUICorner = Instance.new("UICorner")
					binderBoxUICorner.Name = "BinderBoxUICorner"
					binderBoxUICorner.CornerRadius = UDim.new(0, 4)
					binderBoxUICorner.Parent = binderBox

					local binderBoxUIStroke = Instance.new("UIStroke")
					binderBoxUIStroke.Name = "BinderBoxUIStroke"
					binderBoxUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					binderBoxUIStroke.Color = Color3.fromRGB(255, 255, 255)
					binderBoxUIStroke.Transparency = 0.9
					binderBoxUIStroke.Parent = binderBox

					local binderBoxUIPadding = Instance.new("UIPadding")
					binderBoxUIPadding.Name = "BinderBoxUIPadding"
					binderBoxUIPadding.PaddingLeft = UDim.new(0, 5)
					binderBoxUIPadding.PaddingRight = UDim.new(0, 5)
					binderBoxUIPadding.Parent = binderBox

					local binderBoxUISizeConstraint = Instance.new("UISizeConstraint")
					binderBoxUISizeConstraint.Name = "BinderBoxUISizeConstraint"
					binderBoxUISizeConstraint.Parent = binderBox

					binderBox.Parent = keybind
					ThemeEditor.bind(appearance, binderBox, "field")

					local focused
					local isBinding = false
					local reset = false
					local binded = KeybindFunctions.Settings.Default

					local function resetFocusState()
						focused = false
						isBinding = false
						binderBox:ReleaseFocus()
					end

					if binded then
						binderBox.Text = binded.Name
					end

					binderBox.Focused:Connect(UIThread.callback(function()
						focused = true
					end))

					binderBox.FocusLost:Connect(UIThread.callback(function()
						focused = false
					end))

					UserInputService.InputBegan:Connect(UIThread.callback(function(inp)
						if focused and not isBinding then
							isBinding = true

							local Event
							Event = UserInputService.InputBegan:Connect(UIThread.callback(function(input)
								if KeybindFunctions.Settings.Blacklist and (table.find(KeybindFunctions.KeybindFunctions.Settings.Blacklist, input.KeyCode) or table.find(KeybindFunctions.Settings.Blacklist, input.UserInputType)) then
									binderBox:ReleaseFocus()
									resetFocusState()
									Event:Disconnect()
									return
								end

								if input.UserInputType == Enum.UserInputType.Keyboard then
									binded = input.KeyCode
									binderBox.Text = input.KeyCode.Name
								elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
									binded = input.UserInputType
									binderBox.Text = input.UserInputType.Name
								end

								if KeybindFunctions.Settings.onBinded then
									KeybindFunctions.Settings.onBinded(binded)
								end
								reset = true
								resetFocusState()
								Event:Disconnect()
							end))
						else
							if not reset and (inp.KeyCode == binded or inp.UserInputType == binded) then
								if KeybindFunctions.Settings.Callback then
									KeybindFunctions.Settings.Callback(binded)
								end
								if KeybindFunctions.Settings.onBindHeld then
									KeybindFunctions.Settings.onBindHeld(true, binded)
								end
							else
								reset = false
							end
						end
					end))

					UserInputService.InputEnded:Connect(UIThread.callback(function(inp)
						if not focused and not isBinding then
							if inp.KeyCode == binded or inp.UserInputType == binded then
								if Settings.onBindHeld then
									Settings.onBindHeld(false, binded)
								end
							end
						end
					end))

					function KeybindFunctions:Bind(Key)
						binded = Key
						binderBox.Text = Key.Name
					end

					function KeybindFunctions:Unbind()
						binded = nil
						binderBox.Text = ""
					end

					function KeybindFunctions:GetBind()
						return binded
					end

					function KeybindFunctions:UpdateName(Name)
						keybindName = Name
					end

					function KeybindFunctions:SetVisibility(State)
						keybind.Visible = State
					end

					registerElement(Settings.Name, keybind)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = KeybindFunctions
					end

					function KeybindFunctions:CreateAddon()
						return buildAddon(keybind)
					end
					return KeybindFunctions
				end

				function SectionFunctions:Dropdown(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local DropdownFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Dropdown" }
					local Selected = {}
					local OptionObjs = {}
					local dropped = false
					local selectionRevision = 0
					local materializeOptions, releaseOptions, materializing

					local dropdown = Instance.new("Frame")
					dropdown.Name = "Dropdown"
					dropdown.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					dropdown.BackgroundTransparency = 0.985
					dropdown.BorderColor3 = Color3.fromRGB(0, 0, 0)
					dropdown.BorderSizePixel = 0
					dropdown.Size = UDim2.new(1, 0, 0, 38)
					dropdown.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = dropdown
					end
					dropdown.ClipsDescendants = true
					dropdown.AutomaticSize = Enum.AutomaticSize.None

					local dropdownUIPadding = Instance.new("UIPadding")
					dropdownUIPadding.Name = "DropdownUIPadding"
					dropdownUIPadding.PaddingLeft = UDim.new(0, 15)
					dropdownUIPadding.PaddingRight = UDim.new(0, 15)
					dropdownUIPadding.Parent = dropdown

					local interact = Instance.new("TextButton")
					interact.Name = "Interact"
					interact.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
					interact.Text = ""
					interact.TextColor3 = Color3.fromRGB(0, 0, 0)
					interact.TextSize = 14
					interact.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					interact.BackgroundTransparency = 1
					interact.BorderColor3 = Color3.fromRGB(0, 0, 0)
					interact.BorderSizePixel = 0
					interact.Size = UDim2.new(1, 0, 0, 38)
					interact.Parent = dropdown

					local dropdownName = Instance.new("TextLabel")
					dropdownName.Name = "DropdownName"
					dropdownName.FontFace = Font.new(assets.interFont)
					dropdownName.Text = Settings.Default and (DropdownFunctions.Settings.Name .. " • " .. table.concat(Selected, ", ")) or (DropdownFunctions.Settings.Name .. "...")
					dropdownName.RichText = true
					dropdownName.TextColor3 = Color3.fromRGB(255, 255, 255)
					dropdownName.TextSize = 13
					dropdownName.TextTransparency = 0.12
					dropdownName.TextWrapped = true
					dropdownName.TextTruncate = Enum.TextTruncate.None
					dropdownName.TextXAlignment = Enum.TextXAlignment.Left
					dropdownName.AutomaticSize = Enum.AutomaticSize.Y
					dropdownName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					dropdownName.BackgroundTransparency = 1
					dropdownName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					dropdownName.BorderSizePixel = 0
					dropdownName.Size = UDim2.new(1, -20, 0, 0)
					dropdownName.Parent = dropdown

					local dropdownNamePadding = Instance.new("UIPadding")
					dropdownNamePadding.PaddingTop = UDim.new(0, 12)
					dropdownNamePadding.PaddingBottom = UDim.new(0, 12)
					dropdownNamePadding.Parent = dropdownName

					local dropdownUIStroke = Instance.new("UIStroke")
					dropdownUIStroke.Name = "DropdownUIStroke"
					dropdownUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					dropdownUIStroke.Color = Color3.fromRGB(255, 255, 255)
					dropdownUIStroke.Transparency = 0.35
					dropdownUIStroke.Parent = dropdown

					local dropdownUICorner = Instance.new("UICorner")
					dropdownUICorner.Name = "DropdownUICorner"
					dropdownUICorner.CornerRadius = UDim.new(0, 8)
					dropdownUICorner.Parent = dropdown

					local dropdownImage = Instance.new("ImageLabel")
					dropdownImage.Name = "DropdownImage"
					dropdownImage.Image = assets.dropdown
					dropdownImage.ImageTransparency = 0.5
					dropdownImage.AnchorPoint = Vector2.new(1, 0)
					dropdownImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					dropdownImage.BackgroundTransparency = 1
					dropdownImage.BorderColor3 = Color3.fromRGB(0, 0, 0)
					dropdownImage.BorderSizePixel = 0
					dropdownImage.Position = UDim2.new(1, 0, 0, 12)
					dropdownImage.Size = UDim2.fromOffset(14, 14)
					dropdownImage.Parent = dropdown
					ThemeEditor.bind(appearance, dropdownImage, "icon")
					ThemeEditor.motion(appearance, interact, dropdown, "field", false)

					local selectedPreview, previewedName
					local function refreshPreview()
						if not Settings.PreviewPalette or previewedName == Selected[1] then return end
						previewedName = Selected[1]
						if selectedPreview then selectedPreview:Destroy() end
						local palette = previewedName and Settings.PreviewPalette(previewedName)
						selectedPreview = palette and ThemeEditor.swatches(dropdown, palette) or nil
						if selectedPreview then
							selectedPreview.AnchorPoint = Vector2.new(1, 0)
							selectedPreview.Position = UDim2.new(1, -22, 0, 11)
						end
					end

					if Settings.PreviewPalette then
						dropdownName.Size = UDim2.new(1, -72, 0, 0)
						dropdownName.FontFace = Font.new(assets.interFont, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
						refreshPreview()
					end

					local MIN_HEADER_H = 38
					local MAX_LIST_H = Settings.PreviewPalette and 225 or 148
					local function HEADER_H()
						local labelH = dropdownName.AbsoluteSize.Y
						return math.max(labelH > 0 and labelH or MIN_HEADER_H, MIN_HEADER_H)
					end

					local dropdownFrame = Instance.new("ScrollingFrame")
					dropdownFrame.Name = "DropdownFrame"
					dropdownFrame.Parent = dropdown
					dropdownFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					dropdownFrame.BackgroundTransparency = 1
					dropdownFrame.BorderSizePixel = 0
					dropdownFrame.ClipsDescendants = true
					dropdownFrame.Position = UDim2.new(0, 0, 0, HEADER_H())
					dropdownFrame.Size = UDim2.new(1, 0, 1, -HEADER_H())
					dropdownFrame.Visible = false
					dropdownFrame.Active = true
					dropdownFrame.ZIndex = 2
					dropdownFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
					dropdownFrame.CanvasSize = UDim2.new()
					dropdownFrame.ScrollBarThickness = 3
					dropdownFrame.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
					dropdownFrame.ScrollBarImageTransparency = 0.6
					dropdownFrame.TopImage = ""
					dropdownFrame.BottomImage = ""

					local function updateHeaderLayout()
						local h = HEADER_H()
						interact.Size = UDim2.new(1, 0, 0, h)
						dropdownFrame.Position = UDim2.new(0, 0, 0, h)
						dropdownFrame.Size = UDim2.new(1, 0, 1, -h)
						if not dropped then
							dropdown.Size = UDim2.new(1, 0, 0, h)
						end
					end
					dropdownName:GetPropertyChangedSignal("AbsoluteSize"):Connect(UIThread.callback(updateHeaderLayout))
					updateHeaderLayout()

					local dropdownFrameUIPadding = Instance.new("UIPadding")
					dropdownFrameUIPadding.Name = "DropdownFrameUIPadding"
					dropdownFrameUIPadding.PaddingTop = UDim.new(0, 0)
					dropdownFrameUIPadding.PaddingBottom = UDim.new(0, 10)
					dropdownFrameUIPadding.Parent = dropdownFrame

					local dropdownFrameUIListLayout = Instance.new("UIListLayout")
					dropdownFrameUIListLayout.Name = "DropdownFrameUIListLayout"
					dropdownFrameUIListLayout.Padding = UDim.new(0, 5)
					dropdownFrameUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					dropdownFrameUIListLayout.Parent = dropdownFrame

					local search = Instance.new("Frame")
					search.Name = "Search"
					search.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					search.BackgroundTransparency = 0.95
					search.BorderColor3 = Color3.fromRGB(0, 0, 0)
					search.BorderSizePixel = 0
					search.LayoutOrder = -1
					search.Size = UDim2.new(1, 0, 0, 30)
					search.Parent = dropdownFrame
					search.Visible = DropdownFunctions.Settings.Search

					local sectionUICorner = Instance.new("UICorner")
					sectionUICorner.Name = "SectionUICorner"
					sectionUICorner.Parent = search

					local searchIcon = Instance.new("ImageLabel")
					searchIcon.Name = "SearchIcon"
					searchIcon.Image = assets.searchIcon
					searchIcon.ImageColor3 = Color3.fromRGB(180, 180, 180)
					searchIcon.AnchorPoint = Vector2.new(0, 0.5)
					searchIcon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					searchIcon.BackgroundTransparency = 1
					searchIcon.BorderColor3 = Color3.fromRGB(0, 0, 0)
					searchIcon.BorderSizePixel = 0
					searchIcon.Position = UDim2.fromScale(0, 0.5)
					searchIcon.Size = UDim2.fromOffset(12, 12)
					searchIcon.Parent = search

					local uIPadding = Instance.new("UIPadding")
					uIPadding.Name = "UIPadding"
					uIPadding.PaddingLeft = UDim.new(0, 15)
					uIPadding.Parent = search

					local searchBox = Instance.new("TextBox")
					searchBox.Name = "SearchBox"
					searchBox.CursorPosition = -1
					searchBox.FontFace = Font.new(
						assets.interFont,
						Enum.FontWeight.Medium,
						Enum.FontStyle.Normal
					)
					searchBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
					searchBox.PlaceholderText = "Search..."
					searchBox.Text = ""
					searchBox.TextColor3 = Color3.fromRGB(200, 200, 200)
					searchBox.TextSize = 14
					searchBox.TextXAlignment = Enum.TextXAlignment.Left
					searchBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					searchBox.BackgroundTransparency = 1
					searchBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
					searchBox.BorderSizePixel = 0
					searchBox.Size = UDim2.fromScale(1, 1)

					local function CalculateDropdownSize()
						local totalHeight = 0
						local visibleCount = 0
						local padding = dropdownFrameUIPadding.PaddingTop.Offset + dropdownFrameUIPadding.PaddingBottom.Offset

						for _, v in pairs(dropdownFrame:GetChildren()) do
							if not v:IsA("UIComponent") and v.Visible then
								totalHeight += Settings.Lazy and v.Size.Y.Offset or v.AbsoluteSize.Y
								visibleCount += 1
							end
						end

						local spacing = dropdownFrameUIListLayout.Padding.Offset * math.max(visibleCount - 1, 0)
						local listHeight = math.min(totalHeight + spacing + padding, MAX_LIST_H)
						return HEADER_H() + listHeight
					end

					local function findOption()
						local searchTerm = searchBox.Text:lower()

						for name, v in pairs(OptionObjs) do
							local optionText = tostring(name):lower()
							local isVisible = optionText:find(searchTerm, 1, true) ~= nil

							if v.Button and v.Button.Visible ~= isVisible then
								v.Button.Visible = isVisible
							end
						end

						dropdown.Size = UDim2.new(1, 0, 0, CalculateDropdownSize())
					end

					searchBox:GetPropertyChangedSignal("Text"):Connect(UIThread.callback(findOption))

					local uIPadding1 = Instance.new("UIPadding")
					uIPadding1.Name = "UIPadding"
					uIPadding1.PaddingLeft = UDim.new(0, 23)
					uIPadding1.Parent = searchBox

					searchBox.Parent = search
					ThemeEditor.bind(appearance, search, "field")
					ThemeEditor.bind(appearance, searchBox, "text")
					ThemeEditor.bind(appearance, searchIcon, "icon")

					local tweensettings = {
						duration = 0.2,
						easingStyle = Enum.EasingStyle.Quint,
						transparencyIn = 0.06,
						transparencyOut = 0.29,
						checkSizeIncrease = 12,
						checkSizeDecrease = -10,
						waitTime = 1
					}

					local function paintOption(option, selected)
                        if not option or not option.Button then return end
                        local checkmark, label = option.Checkmark, option.NameLabel
                        Tween(checkmark, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle), {
                            Size = UDim2.new(checkmark.Size.X.Scale, selected and tweensettings.checkSizeIncrease or tweensettings.checkSizeDecrease,
                                checkmark.Size.Y.Scale, checkmark.Size.Y.Offset)
                        }):Play()
                        Tween(label, TweenInfo.new(tweensettings.duration, tweensettings.easingStyle), {
                            TextTransparency = selected and tweensettings.transparencyIn or tweensettings.transparencyOut
                        }):Play()
                        checkmark.TextTransparency = selected and 0 or 1
                    end

                    local function Toggle(optionName, State)
                        local option = OptionObjs[optionName]
                        if not option then return end
                        if State then
                            if Settings.Multi then
                                if not table.find(Selected, optionName) then table.insert(Selected, optionName) end
                            else
                                for name, other in pairs(OptionObjs) do
                                    if name ~= optionName then paintOption(other, false) end
                                end
                                Selected = {optionName}
                            end
                        else
                            local index = table.find(Selected, optionName)
                            if index then table.remove(Selected, index) end
                        end
                        paintOption(option, State)
                        DropdownFunctions.Value = Settings.Multi and table.clone(Selected) or Selected[1]
                        dropdownName.Text = #Selected > 0 and (Settings.Name .. " • " .. table.concat(Selected, ", ")) or (Settings.Name .. "...")
                        refreshPreview()
                    end

					local db = false

					local function ToggleDropdown()
						if db then return end
						db = true
						local isDropdownOpen = not dropped
						if isDropdownOpen and materializeOptions then materializeOptions() end
						local targetSize = isDropdownOpen and UDim2.new(1, 0, 0, CalculateDropdownSize()) or UDim2.new(1, 0, 0, HEADER_H())

						local dropTween = Tween(dropdown, TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
							Size = targetSize
						})
						local iconTween = Tween(dropdownImage, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Rotation = isDropdownOpen and -90 or 0
						})

						-- Connect before playing, including when reduced motion finishes immediately.
						local completed
						completed = dropTween.Completed:Connect(UIThread.callback(function()
							if completed then completed:Disconnect() end
							if not isDropdownOpen then
                                dropdownFrame.Visible = false
                                if releaseOptions then releaseOptions() end
                            end
							db = false
						end))
						dropped = isDropdownOpen
						if isDropdownOpen then dropdownFrame.Visible = true end
						dropTween:Play()
						iconTween:Play()
					end

					interact.Activated:Connect(UIThread.callback(ToggleDropdown))

					local function addOption(i, v, createRow)
                        local existing = OptionObjs[v]
                        if existing and (existing.Button or not createRow) then return end
                        if not existing then OptionObjs[v] = {Index = i} end
                        if Settings.Lazy and not dropped and not createRow and not materializing then return end
						local option = Instance.new("TextButton")
						option.Name = "Option"
						option.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
						option.Text = ""
						option.TextColor3 = Color3.fromRGB(0, 0, 0)
						option.TextSize = 14
						option.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						option.BackgroundTransparency = 1
						option.BorderColor3 = Color3.fromRGB(0, 0, 0)
						option.BorderSizePixel = 0
						option.Size = UDim2.new(1, 0, 0, 30)
						option.LayoutOrder = i
						do
							local corner = Instance.new("UICorner")
							corner.CornerRadius = UDim.new(0, 6)
							corner.Parent = option
						end
						ThemeEditor.motion(appearance, option, option, "option", false)

						local optionUIPadding = Instance.new("UIPadding")
						optionUIPadding.Name = "OptionUIPadding"
						optionUIPadding.PaddingLeft = UDim.new(0, 15)
						optionUIPadding.Parent = option

						local optionName = Instance.new("TextLabel")
						optionName.Name = "OptionName"
						optionName.FontFace = Font.new(assets.interFont)
						optionName.Text = (type(v) == "table") and tostring(v.Name or v.Title or v.Text or v.Label or v.Value or v[1] or "") or tostring(v)
						optionName.RichText = true
						optionName.TextColor3 = Color3.fromRGB(255, 255, 255)
						optionName.TextSize = 13
						optionName.TextTransparency = 0.29
						optionName.TextTruncate = Enum.TextTruncate.AtEnd
						optionName.TextXAlignment = Enum.TextXAlignment.Left
						optionName.TextYAlignment = Enum.TextYAlignment.Top
						optionName.AnchorPoint = Vector2.new(0, 0.5)
						optionName.AutomaticSize = Enum.AutomaticSize.XY
						optionName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						optionName.BackgroundTransparency = 1
						optionName.BorderColor3 = Color3.fromRGB(0, 0, 0)
						optionName.BorderSizePixel = 0
						optionName.Position = UDim2.fromScale(1.3e-07, 0.5)
						optionName.Parent = option
						if Settings.PreviewPalette then
							local palette = Settings.PreviewPalette(v)
							if palette then
								local strip = ThemeEditor.swatches(option, palette)
								strip.LayoutOrder = 0
								optionName.LayoutOrder = 1
								optionName.AutomaticSize = Enum.AutomaticSize.Y
								optionName.Size = UDim2.new(1, -84, 0, 0)
							end
						end

						local optionUIListLayout = Instance.new("UIListLayout")
						optionUIListLayout.Name = "OptionUIListLayout"
						optionUIListLayout.Padding = UDim.new(0, 10)
						optionUIListLayout.FillDirection = Enum.FillDirection.Horizontal
						optionUIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
						optionUIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
						optionUIListLayout.Parent = option

						local checkmark = Instance.new("TextLabel")
						checkmark.Name = "Checkmark"
						checkmark.FontFace = Font.new(assets.interFont)
						checkmark.Text = "✓"
						checkmark.TextColor3 = Color3.fromRGB(255, 255, 255)
						checkmark.TextSize = 13
						checkmark.TextTransparency = 1
						checkmark.TextXAlignment = Enum.TextXAlignment.Left
						checkmark.TextYAlignment = Enum.TextYAlignment.Top
						checkmark.AnchorPoint = Vector2.new(0, 0.5)
						checkmark.AutomaticSize = Enum.AutomaticSize.Y
						checkmark.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						checkmark.BackgroundTransparency = 1
						checkmark.BorderColor3 = Color3.fromRGB(0, 0, 0)
						checkmark.BorderSizePixel = 0
						checkmark.LayoutOrder = -1
						checkmark.Position = UDim2.fromScale(1.3e-07, 0.5)
						checkmark.Size = UDim2.fromOffset(-10, 0)
						checkmark.Parent = option

						option.Visible = tostring(v):lower():find(searchBox.Text:lower(), 1, true) ~= nil
						option.Parent = dropdownFrame

						dropdownFrame.Parent = dropdown
						OptionObjs[v] = {
							Index = i,
							Button = option,
							NameLabel = optionName,
							Checkmark = checkmark
						}

						Toggle(v, table.find(Selected, v) ~= nil)

						local optionData = OptionObjs[v]
						local option = optionData.Button

						option.Activated:Connect(UIThread.callback(function()
							if OptionObjs[v] ~= optionData then return end
							local isSelected = table.find(Selected, v) and true or false
							local newSelected = not isSelected

							if DropdownFunctions.Settings.Required and not newSelected and #Selected <= 1 then
								return
							end

							Toggle(v, newSelected)

							selectionRevision = selectionRevision + 1
							local revision, callback = selectionRevision, Settings.Callback
							local result = Selected[1]
							if Settings.Multi then
								result = {}
								for _, name in ipairs(Selected) do result[name] = true end
							end
							task.spawn(function()
								if revision == selectionRevision and callback then callback(result) end
							end)
						end))

						if dropped then
							dropdown.Size = UDim2.new(1, 0, 0, CalculateDropdownSize())
						end
					end

                    materializeOptions = function()
                        if not Settings.Lazy then return end
                        materializing = true
                        -- Snapshot metadata because addOption replaces records with live rows.
                        local pending = {}
                        for name, data in pairs(OptionObjs) do
                            if not data.Button then pending[#pending + 1] = {name = name, index = data.Index} end
                        end
                        table.sort(pending, function(a, b) return a.index < b.index end)
                        local sliceAt = os.clock()
                        for _, data in ipairs(pending) do
                            local current = OptionObjs[data.name]
                            if current and not current.Button and current.Index == data.index then
                                addOption(data.index, data.name, true)
                            end
                            if type(task.wait) == "function" and os.clock() - sliceAt >= 0.006 then
                                task.wait()
                                sliceAt = os.clock()
                                if not dropdown.Parent then materializing = false; return end
                            end
                        end
                        local searchTerm = searchBox.Text:lower()
                        for name, data in pairs(OptionObjs) do
                            if data.Button then data.Button.Visible = tostring(name):lower():find(searchTerm, 1, true) ~= nil end
                        end
                        materializing = false
                    end

                    releaseOptions = function()
                        if not Settings.Lazy then return end
                        local pending, sliceAt = {}, os.clock()
                        for name, data in pairs(OptionObjs) do
                            if data.Button then pending[#pending + 1] = {name = name, data = data} end
                        end
                        for _, entry in ipairs(pending) do
                            if OptionObjs[entry.name] == entry.data then
                                entry.data.Button:Destroy()
                                OptionObjs[entry.name] = {Index = entry.data.Index}
                            end
                            if type(task.wait) == "function" and os.clock() - sliceAt >= 0.006 then
                                task.wait()
                                sliceAt = os.clock()
                            end
                        end
                    end

					if DropdownFunctions.Settings.Options then
						for i, v in pairs(DropdownFunctions.Settings.Options) do
							addOption(i, v)
						end
					end

					function DropdownFunctions:UpdateName(New)
						dropdownName.Text = New
					end
					function DropdownFunctions:SetVisibility(State)
						dropdown.Visible = State
					end
					function DropdownFunctions:UpdateSelection(newSelection, silent)
					    if newSelection == nil then return end
					    -- Copy before clearing: callers may pass this dropdown's own Value table.
					    local selectedOptions, seen = {}, {}
					    local function add(value)
					        if type(value) == "number" then
					            for name, data in pairs(OptionObjs) do
					                if data.Index == value then value = name; break end
					            end
					        end
					        if OptionObjs[value] and not seen[value] then
					            selectedOptions[#selectedOptions + 1], seen[value] = value, true
					        end
					    end
					    if type(newSelection) == "table" then
					        for _, value in ipairs(newSelection) do add(value) end
					        for name, state in pairs(newSelection) do
					            if type(name) == "string" and state == true then add(name) end
					        end
					    else
					        add(newSelection)
					    end
					    if Settings.Required and #selectedOptions == 0 then
					        for _, name in ipairs(Selected) do add(name) end
					        if #selectedOptions == 0 then
					            local first, index
					            for name, data in pairs(OptionObjs) do
					                if not index or data.Index < index then first, index = name, data.Index end
					            end
					            if first then add(first) end
					        end
					    end
					    if not Settings.Multi and #selectedOptions > 1 then selectedOptions = {selectedOptions[1]} end
					    selectionRevision = selectionRevision + 1
					    for name in pairs(OptionObjs) do Toggle(name, false) end
					    for _, name in ipairs(selectedOptions) do Toggle(name, true) end
					    DropdownFunctions.Value = Settings.Multi and table.clone(Selected) or Selected[1]
					    dropdownName.Text = #Selected > 0 and (Settings.Name .. " • " .. table.concat(Selected, ", ")) or (Settings.Name .. "...")
					    refreshPreview()
					    if not silent and Settings.Callback then
					        if Settings.Multi then
					            local result = {}
					            for _, name in ipairs(Selected) do result[name] = true end
					            Settings.Callback(result)
					        else
					            Settings.Callback(Selected[1])
					        end
					    end
					end
					function DropdownFunctions:InsertOptions(newOptions)
						if not newOptions then return end
						local nextIndex = 0
						for _, data in pairs(OptionObjs) do nextIndex = math.max(nextIndex, data.Index) end
						for _, value in pairs(newOptions) do
							if not OptionObjs[value] then
								nextIndex = nextIndex + 1
								addOption(nextIndex, value)
							end
						end
						local options = {}
						for name, data in pairs(OptionObjs) do options[#options + 1] = {name = name, index = data.Index} end
						table.sort(options, function(a,b) return a.index < b.index end)
						DropdownFunctions.Settings.Options = {}
						for _, option in ipairs(options) do table.insert(DropdownFunctions.Settings.Options, option.name) end
					end
					function DropdownFunctions:ClearOptions()
						selectionRevision = selectionRevision + 1
						for _, optionData in pairs(OptionObjs) do
							if optionData.Button then optionData.Button:Destroy() end
						end
						OptionObjs = {}
						Selected = {}
						DropdownFunctions.Settings.Options = {}
						DropdownFunctions.Value = Settings.Multi and {} or nil
						dropdownName.Text = Settings.Name .. "..."
						refreshPreview()

						if dropped then
							dropdown.Size = UDim2.new(1, 0, 0, CalculateDropdownSize())
						end
					end
					function DropdownFunctions:GetOptions()
						local optionsStatus = {}

						for option, data in pairs(OptionObjs) do
							local isSelected = table.find(Selected, option) and true or false
							optionsStatus[option] = isSelected
						end

						return optionsStatus
					end

					function DropdownFunctions:RemoveOptions(remove)
						if not remove then return end
						for _, optionName in ipairs(remove) do
							local optionData = OptionObjs[optionName]

							if optionData then
								for i = #Selected, 1, -1 do
									if Selected[i] == optionName then
										table.remove(Selected, i)
									end
								end

								if optionData.Button then optionData.Button:Destroy() end

								OptionObjs[optionName] = nil
							end
						end

						self:UpdateSelection(Selected, true)

						if dropped then
							dropdown.Size = UDim2.new(1, 0, 0, CalculateDropdownSize())
						end
					end
					function DropdownFunctions:IsOption(optionName)
						if not optionName then return end
						return OptionObjs[optionName] ~= nil
					end

					function DropdownFunctions:IsOpen()
						return dropped or Settings.Lazy == true and db
					end
					DropdownFunctions:UpdateSelection(Settings.Default or {}, true)
					registerElement(Settings.Name, dropdown)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = DropdownFunctions
					end

					for key, method in pairs(DropdownFunctions) do
						if type(method) == "function" then DropdownFunctions[key] = UIThread.callback(method) end
					end
					function DropdownFunctions:CreateAddon()
						return buildAddon(dropdown)
					end
					return DropdownFunctions
				end

				function SectionFunctions:Colorpicker(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local ColorpickerFunctions = { Settings = Settings, IgnoreConfig = false, Class = "Colorpicker" }

					local isAlpha = ColorpickerFunctions.Settings.Alpha and true or false
					ColorpickerFunctions.Color = ColorpickerFunctions.Settings.Default
					ColorpickerFunctions.Alpha = isAlpha and ColorpickerFunctions.Settings.Alpha

					local colorpicker = Instance.new("Frame")
					colorpicker.Name = "Colorpicker"
					colorpicker.AutomaticSize = Enum.AutomaticSize.Y
					colorpicker.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					colorpicker.BackgroundTransparency = 1
					colorpicker.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorpicker.BorderSizePixel = 0
					colorpicker.Size = UDim2.new(1, 0, 0, 38)
					colorpicker.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = colorpicker
					end

					local colorpickerName = Instance.new("TextLabel")
					colorpickerName.Name = "KeybindName"
					colorpickerName.FontFace = Font.new(assets.interFont)
					colorpickerName.Text = Settings.Name
					colorpickerName.TextColor3 = Color3.fromRGB(255, 255, 255)
					colorpickerName.TextSize = 13
					colorpickerName.TextTransparency = 0.12
					colorpickerName.RichText = true
					colorpickerName.TextTruncate = Enum.TextTruncate.AtEnd
					colorpickerName.TextXAlignment = Enum.TextXAlignment.Left
					colorpickerName.TextYAlignment = Enum.TextYAlignment.Top
					colorpickerName.AnchorPoint = Vector2.new(0, 0.5)
					colorpickerName.AutomaticSize = Enum.AutomaticSize.XY
					colorpickerName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					colorpickerName.BackgroundTransparency = 1
					colorpickerName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorpickerName.BorderSizePixel = 0
					colorpickerName.Position = UDim2.fromScale(0, 0.5)
					colorpickerName.Parent = colorpicker

					local colorCbg = Instance.new("ImageLabel")
					colorCbg.Name = "NewColor"
					colorCbg.Image = assets.grid
					colorCbg.ScaleType = Enum.ScaleType.Tile
					colorCbg.TileSize = UDim2.fromOffset(500, 500)
					colorCbg.AnchorPoint = Vector2.new(1, 0.5)
					colorCbg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					colorCbg.BackgroundTransparency = 1
					colorCbg.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorCbg.BorderSizePixel = 0
					colorCbg.Position = UDim2.fromScale(1, 0.5)
					colorCbg.Size = UDim2.fromOffset(21, 21)

					local colorC = Instance.new("Frame")
					colorC.Name = "Color"
					colorC.AnchorPoint = Vector2.new(0.5, 0.5)
					colorC.BackgroundColor3 = ColorpickerFunctions.Color
					colorC.BorderSizePixel = 0
					colorC.Position = UDim2.fromScale(0.5, 0.5)
					colorC.Size = UDim2.fromScale(1, 1)
					colorC.BackgroundTransparency = ColorpickerFunctions.Alpha or 0

					local uICorner = Instance.new("UICorner")
					uICorner.Name = "UICorner"
					uICorner.CornerRadius = UDim.new(0, 6)
					uICorner.Parent = colorC

					local interact = Instance.new("TextButton")
					interact.Name = "Interact"
					interact.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
					interact.Text = ""
					interact.TextColor3 = Color3.fromRGB(0, 0, 0)
					interact.TextSize = 14
					interact.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					interact.BackgroundTransparency = 1
					interact.BorderColor3 = Color3.fromRGB(0, 0, 0)
					interact.BorderSizePixel = 0
					interact.Size = UDim2.fromScale(1, 1)
					interact.Parent = colorC

					colorC.Parent = colorCbg

					local uICorner1 = Instance.new("UICorner")
					uICorner1.Name = "UICorner"
					uICorner1.CornerRadius = UDim.new(0, 8)
					uICorner1.Parent = colorCbg

					colorCbg.Parent = colorpicker

					local colorPicker = Instance.new("Frame")
					colorPicker.Name = "ColorPicker"
					colorPicker.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					colorPicker.BackgroundTransparency = 0.5
					colorPicker.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorPicker.BorderSizePixel = 0
					colorPicker.Size = UDim2.fromScale(1, 1)
					colorPicker.Visible = false

					local baseUICorner = Instance.new("UICorner")
					baseUICorner.Name = "BaseUICorner"
					baseUICorner.CornerRadius = UDim.new(0, 10)
					baseUICorner.Parent = colorPicker

					local prompt = Instance.new("Frame")
					prompt.Name = "Prompt"
					prompt.AnchorPoint = Vector2.new(0.5, 0.5)
					prompt.AutomaticSize = Enum.AutomaticSize.Y
					prompt.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
					prompt.BorderColor3 = Color3.fromRGB(0, 0, 0)
					prompt.BorderSizePixel = 0
					prompt.Position = UDim2.fromScale(0.5, 0.5)
					prompt.Size = UDim2.fromOffset(420, 0)

					local promptUIScale = Instance.new("UIScale")
					promptUIScale.Name = "BaseUIScale"
					promptUIScale.Parent = prompt
					promptUIScale.Scale = 0.95

					local globalSettingsUIStroke = Instance.new("UIStroke")
					globalSettingsUIStroke.Name = "GlobalSettingsUIStroke"
					globalSettingsUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					globalSettingsUIStroke.Color = Color3.fromRGB(255, 255, 255)
					globalSettingsUIStroke.Transparency = 0.9
					globalSettingsUIStroke.Parent = prompt

					local globalSettingsUICorner = Instance.new("UICorner")
					globalSettingsUICorner.Name = "GlobalSettingsUICorner"
					globalSettingsUICorner.CornerRadius = UDim.new(0, 10)
					globalSettingsUICorner.Parent = prompt

					local uIListLayout = Instance.new("UIListLayout")
					uIListLayout.Name = "UIListLayout"
					uIListLayout.Padding = UDim.new(0, 10)
					uIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
					uIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout.Parent = prompt

					local colorOptions = Instance.new("Frame")
					colorOptions.Name = "ColorOptions"
					colorOptions.AutomaticSize = Enum.AutomaticSize.XY
					colorOptions.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					colorOptions.BackgroundTransparency = 1
					colorOptions.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorOptions.BorderSizePixel = 0
					colorOptions.LayoutOrder = 1
					colorOptions.Size = UDim2.fromScale(1, 0)

					local value = Instance.new("TextButton")
					value.Name = "Value"
					value.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json")
					value.Text = ""
					value.TextColor3 = Color3.fromRGB(0, 0, 0)
					value.TextSize = 14
					value.AutoButtonColor = false
					value.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					value.BorderColor3 = Color3.fromRGB(0, 0, 0)
					value.BorderSizePixel = 0
					value.LayoutOrder = 1
					value.Position = UDim2.fromScale(0.092, 0.886)
					value.Size = UDim2.new(1, 0, 0, 15)

					local uIGradient = Instance.new("UIGradient")
					uIGradient.Name = "UIGradient"
					uIGradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 0, 0)),
					})
					uIGradient.Parent = value

					local slide = Instance.new("Frame")
					slide.Name = "Slide"
					slide.AnchorPoint = Vector2.new(0, 0.5)
					slide.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					slide.BorderColor3 = Color3.fromRGB(27, 42, 53)
					slide.BorderSizePixel = 0
					slide.Position = UDim2.fromScale(0, 0.5)
					slide.Size = UDim2.new(0, 13, 1, 8)

					local uICorner = Instance.new("UICorner")
					uICorner.Name = "UICorner"
					uICorner.CornerRadius = UDim.new(1, 0)
					uICorner.Parent = slide

					local uIStroke = Instance.new("UIStroke")
					uIStroke.Name = "UIStroke"
					uIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					uIStroke.Transparency = 0.5
					uIStroke.Parent = slide

					slide.Parent = value

					local uICorner1 = Instance.new("UICorner")
					uICorner1.Name = "UICorner"
					uICorner1.CornerRadius = UDim.new(0, 6)
					uICorner1.Parent = value

					local uIStroke1 = Instance.new("UIStroke")
					uIStroke1.Name = "UIStroke"
					uIStroke1.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					uIStroke1.Color = Color3.fromRGB(255, 255, 255)
					uIStroke1.Transparency = 0.9

					local uIGradient1 = Instance.new("UIGradient")
					uIGradient1.Name = "UIGradient"
					uIGradient1.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 0, 0)),
					})
					uIGradient1.Rotation = 180
					uIGradient1.Parent = uIStroke1

					uIStroke1.Parent = value

					value.Parent = colorOptions

					local uIListLayout1 = Instance.new("UIListLayout")
					uIListLayout1.Name = "UIListLayout"
					uIListLayout1.Padding = UDim.new(0, 25)
					uIListLayout1.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout1.Parent = colorOptions

					local wheel = Instance.new("Frame")
					wheel.Name = "Wheel"
					wheel.AutomaticSize = Enum.AutomaticSize.Y
					wheel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					wheel.BackgroundTransparency = 1
					wheel.BorderColor3 = Color3.fromRGB(0, 0, 0)
					wheel.BorderSizePixel = 0
					wheel.Size = UDim2.new(1, 0, 0, 100)

					local wheel1 = Instance.new("ImageButton")
					wheel1.Name = "Wheel"
					wheel1.Image = assets.colorWheel
					wheel1.AutoButtonColor = false
					wheel1.Active = false
					wheel1.BackgroundColor3 = Color3.fromRGB(248, 248, 248)
					wheel1.BackgroundTransparency = 1
					wheel1.BorderColor3 = Color3.fromRGB(27, 42, 53)
					wheel1.Selectable = false
					wheel1.Size = UDim2.fromOffset(220, 220)
					wheel1.SizeConstraint = Enum.SizeConstraint.RelativeYY

					local target = Instance.new("ImageLabel")
					target.Name = "Target"
					target.Image = assets.colorTarget
					target.ImageColor3 = Color3.fromRGB(0, 0, 0)
					target.AnchorPoint = Vector2.new(0.5, 0.5)
					target.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					target.BackgroundTransparency = 1
					target.BorderColor3 = Color3.fromRGB(27, 42, 53)
					target.Position = UDim2.fromScale(0.5, 0.5)
					target.Size = UDim2.fromOffset(22, 22)
					target.SizeConstraint = Enum.SizeConstraint.RelativeYY
					target.Parent = wheel1

					wheel1.Parent = wheel

					local inputs = Instance.new("Frame")
					inputs.Name = "Inputs"
					inputs.AnchorPoint = Vector2.new(1, 0.5)
					inputs.AutomaticSize = Enum.AutomaticSize.XY
					inputs.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputs.BackgroundTransparency = 1
					inputs.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputs.BorderSizePixel = 0
					inputs.LayoutOrder = 1
					inputs.Position = UDim2.fromScale(1, 0.5)

					local uIListLayout2 = Instance.new("UIListLayout")
					uIListLayout2.Name = "UIListLayout"
					uIListLayout2.Padding = UDim.new(0, 5)
					uIListLayout2.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout2.Parent = inputs

					local red = Instance.new("Frame")
					red.Name = "Red"
					red.AutomaticSize = Enum.AutomaticSize.XY
					red.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					red.BackgroundTransparency = 1
					red.BorderColor3 = Color3.fromRGB(0, 0, 0)
					red.BorderSizePixel = 0
					red.LayoutOrder = 1
					red.Size = UDim2.fromOffset(0, 38)

					local inputName = Instance.new("TextLabel")
					inputName.Name = "InputName"
					inputName.FontFace = Font.new(assets.interFont)
					inputName.Text = "Red"
					inputName.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName.TextSize = 13
					inputName.TextTransparency = 0.5
					inputName.TextTruncate = Enum.TextTruncate.AtEnd
					inputName.TextXAlignment = Enum.TextXAlignment.Left
					inputName.TextYAlignment = Enum.TextYAlignment.Top
					inputName.AnchorPoint = Vector2.new(0, 0.5)
					inputName.AutomaticSize = Enum.AutomaticSize.XY
					inputName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName.BackgroundTransparency = 1
					inputName.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName.BorderSizePixel = 0
					inputName.LayoutOrder = 2
					inputName.Position = UDim2.fromScale(0, 0.5)
					inputName.Parent = red

					local uIListLayout3 = Instance.new("UIListLayout")
					uIListLayout3.Name = "UIListLayout"
					uIListLayout3.Padding = UDim.new(0, 15)
					uIListLayout3.FillDirection = Enum.FillDirection.Horizontal
					uIListLayout3.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout3.VerticalAlignment = Enum.VerticalAlignment.Center
					uIListLayout3.Parent = red

					local inputBox = Instance.new("TextBox")
					inputBox.Name = "InputBox"
					inputBox.ClearTextOnFocus = false
					inputBox.CursorPosition = -1
					inputBox.FontFace = Font.new(assets.interFont)
					inputBox.Text = "255"
					inputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox.TextSize = 12
					inputBox.TextTransparency = 0.1
					inputBox.TextXAlignment = Enum.TextXAlignment.Left
					inputBox.AnchorPoint = Vector2.new(1, 0.5)
					inputBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox.BackgroundTransparency = 0.95
					inputBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox.BorderSizePixel = 0
					inputBox.ClipsDescendants = true
					inputBox.LayoutOrder = 1
					inputBox.Position = UDim2.fromScale(1, 0.5)
					inputBox.Size = UDim2.fromOffset(75, 25)

					local inputBoxUICorner = Instance.new("UICorner")
					inputBoxUICorner.Name = "InputBoxUICorner"
					inputBoxUICorner.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner.Parent = inputBox

					local inputBoxUIStroke = Instance.new("UIStroke")
					inputBoxUIStroke.Name = "InputBoxUIStroke"
					inputBoxUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke.Transparency = 0.9
					inputBoxUIStroke.Parent = inputBox

					local inputBoxUISizeConstraint = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint.Parent = inputBox

					local inputBoxUIPadding = Instance.new("UIPadding")
					inputBoxUIPadding.Name = "InputBoxUIPadding"
					inputBoxUIPadding.PaddingLeft = UDim.new(0, 8)
					inputBoxUIPadding.PaddingRight = UDim.new(0, 10)
					inputBoxUIPadding.Parent = inputBox

					inputBox.Parent = red

					red.Parent = inputs

					local green = Instance.new("Frame")
					green.Name = "Green"
					green.AutomaticSize = Enum.AutomaticSize.XY
					green.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					green.BackgroundTransparency = 1
					green.BorderColor3 = Color3.fromRGB(0, 0, 0)
					green.BorderSizePixel = 0
					green.LayoutOrder = 2
					green.Size = UDim2.fromOffset(0, 38)

					local inputName1 = Instance.new("TextLabel")
					inputName1.Name = "InputName"
					inputName1.FontFace = Font.new(assets.interFont)
					inputName1.Text = "Green"
					inputName1.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName1.TextSize = 13
					inputName1.TextTransparency = 0.5
					inputName1.TextTruncate = Enum.TextTruncate.AtEnd
					inputName1.TextXAlignment = Enum.TextXAlignment.Left
					inputName1.TextYAlignment = Enum.TextYAlignment.Top
					inputName1.AnchorPoint = Vector2.new(0, 0.5)
					inputName1.AutomaticSize = Enum.AutomaticSize.XY
					inputName1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName1.BackgroundTransparency = 1
					inputName1.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName1.BorderSizePixel = 0
					inputName1.LayoutOrder = 2
					inputName1.Position = UDim2.fromScale(0, 0.5)
					inputName1.Parent = green

					local uIListLayout4 = Instance.new("UIListLayout")
					uIListLayout4.Name = "UIListLayout"
					uIListLayout4.Padding = UDim.new(0, 15)
					uIListLayout4.FillDirection = Enum.FillDirection.Horizontal
					uIListLayout4.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout4.VerticalAlignment = Enum.VerticalAlignment.Center
					uIListLayout4.Parent = green

					local inputBox1 = Instance.new("TextBox")
					inputBox1.Name = "InputBox"
					inputBox1.ClearTextOnFocus = false
					inputBox1.FontFace = Font.new(assets.interFont)
					inputBox1.Text = "255"
					inputBox1.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox1.TextSize = 12
					inputBox1.TextTransparency = 0.1
					inputBox1.TextXAlignment = Enum.TextXAlignment.Left
					inputBox1.AnchorPoint = Vector2.new(1, 0.5)
					inputBox1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox1.BackgroundTransparency = 0.95
					inputBox1.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox1.BorderSizePixel = 0
					inputBox1.ClipsDescendants = true
					inputBox1.LayoutOrder = 1
					inputBox1.Position = UDim2.fromScale(1, 0.5)
					inputBox1.Size = UDim2.fromOffset(75, 25)

					local inputBoxUICorner1 = Instance.new("UICorner")
					inputBoxUICorner1.Name = "InputBoxUICorner"
					inputBoxUICorner1.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner1.Parent = inputBox1

					local inputBoxUIStroke1 = Instance.new("UIStroke")
					inputBoxUIStroke1.Name = "InputBoxUIStroke"
					inputBoxUIStroke1.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke1.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke1.Transparency = 0.9
					inputBoxUIStroke1.Parent = inputBox1

					local inputBoxUISizeConstraint1 = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint1.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint1.Parent = inputBox1

					local inputBoxUIPadding1 = Instance.new("UIPadding")
					inputBoxUIPadding1.Name = "InputBoxUIPadding"
					inputBoxUIPadding1.PaddingLeft = UDim.new(0, 8)
					inputBoxUIPadding1.PaddingRight = UDim.new(0, 10)
					inputBoxUIPadding1.Parent = inputBox1

					inputBox1.Parent = green

					green.Parent = inputs

					local blue = Instance.new("Frame")
					blue.Name = "Blue"
					blue.AutomaticSize = Enum.AutomaticSize.XY
					blue.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					blue.BackgroundTransparency = 1
					blue.BorderColor3 = Color3.fromRGB(0, 0, 0)
					blue.BorderSizePixel = 0
					blue.LayoutOrder = 3
					blue.Size = UDim2.fromOffset(0, 38)

					local inputName2 = Instance.new("TextLabel")
					inputName2.Name = "InputName"
					inputName2.FontFace = Font.new(assets.interFont)
					inputName2.Text = "Blue"
					inputName2.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName2.TextSize = 13
					inputName2.TextTransparency = 0.5
					inputName2.TextTruncate = Enum.TextTruncate.AtEnd
					inputName2.TextXAlignment = Enum.TextXAlignment.Left
					inputName2.TextYAlignment = Enum.TextYAlignment.Top
					inputName2.AnchorPoint = Vector2.new(0, 0.5)
					inputName2.AutomaticSize = Enum.AutomaticSize.XY
					inputName2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName2.BackgroundTransparency = 1
					inputName2.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName2.BorderSizePixel = 0
					inputName2.LayoutOrder = 2
					inputName2.Position = UDim2.fromScale(0, 0.5)
					inputName2.Parent = blue

					local uIListLayout5 = Instance.new("UIListLayout")
					uIListLayout5.Name = "UIListLayout"
					uIListLayout5.Padding = UDim.new(0, 15)
					uIListLayout5.FillDirection = Enum.FillDirection.Horizontal
					uIListLayout5.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout5.VerticalAlignment = Enum.VerticalAlignment.Center
					uIListLayout5.Parent = blue

					local inputBox2 = Instance.new("TextBox")
					inputBox2.Name = "InputBox"
					inputBox2.ClearTextOnFocus = false
					inputBox2.FontFace = Font.new(assets.interFont)
					inputBox2.Text = "255"
					inputBox2.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox2.TextSize = 12
					inputBox2.TextTransparency = 0.1
					inputBox2.TextXAlignment = Enum.TextXAlignment.Left
					inputBox2.AnchorPoint = Vector2.new(1, 0.5)
					inputBox2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox2.BackgroundTransparency = 0.95
					inputBox2.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox2.BorderSizePixel = 0
					inputBox2.ClipsDescendants = true
					inputBox2.LayoutOrder = 1
					inputBox2.Position = UDim2.fromScale(1, 0.5)
					inputBox2.Size = UDim2.fromOffset(75, 25)

					local inputBoxUICorner2 = Instance.new("UICorner")
					inputBoxUICorner2.Name = "InputBoxUICorner"
					inputBoxUICorner2.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner2.Parent = inputBox2

					local inputBoxUIStroke2 = Instance.new("UIStroke")
					inputBoxUIStroke2.Name = "InputBoxUIStroke"
					inputBoxUIStroke2.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke2.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke2.Transparency = 0.9
					inputBoxUIStroke2.Parent = inputBox2

					local inputBoxUISizeConstraint2 = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint2.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint2.Parent = inputBox2

					local inputBoxUIPadding2 = Instance.new("UIPadding")
					inputBoxUIPadding2.Name = "InputBoxUIPadding"
					inputBoxUIPadding2.PaddingLeft = UDim.new(0, 8)
					inputBoxUIPadding2.PaddingRight = UDim.new(0, 10)
					inputBoxUIPadding2.Parent = inputBox2

					inputBox2.Parent = blue

					blue.Parent = inputs

					local alpha = Instance.new("Frame")
					alpha.Name = "Alpha"
					alpha.AutomaticSize = Enum.AutomaticSize.XY
					alpha.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					alpha.BackgroundTransparency = 1
					alpha.BorderColor3 = Color3.fromRGB(0, 0, 0)
					alpha.BorderSizePixel = 0
					alpha.LayoutOrder = 4
					alpha.Size = UDim2.fromOffset(0, 38)
					alpha.Visible = isAlpha

					local inputName3 = Instance.new("TextLabel")
					inputName3.Name = "InputName"
					inputName3.FontFace = Font.new(assets.interFont)
					inputName3.Text = "Alpha"
					inputName3.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName3.TextSize = 13
					inputName3.TextTransparency = 0.5
					inputName3.TextTruncate = Enum.TextTruncate.AtEnd
					inputName3.TextXAlignment = Enum.TextXAlignment.Left
					inputName3.TextYAlignment = Enum.TextYAlignment.Top
					inputName3.AnchorPoint = Vector2.new(0, 0.5)
					inputName3.AutomaticSize = Enum.AutomaticSize.XY
					inputName3.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName3.BackgroundTransparency = 1
					inputName3.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName3.BorderSizePixel = 0
					inputName3.LayoutOrder = 2
					inputName3.Position = UDim2.fromScale(0, 0.5)
					inputName3.Parent = alpha

					local uIListLayout6 = Instance.new("UIListLayout")
					uIListLayout6.Name = "UIListLayout"
					uIListLayout6.Padding = UDim.new(0, 15)
					uIListLayout6.FillDirection = Enum.FillDirection.Horizontal
					uIListLayout6.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout6.VerticalAlignment = Enum.VerticalAlignment.Center
					uIListLayout6.Parent = alpha

					local inputBox3 = Instance.new("TextBox")
					inputBox3.Name = "InputBox"
					inputBox3.ClearTextOnFocus = false
					inputBox3.FontFace = Font.new(assets.interFont)
					inputBox3.Text = "0"
					inputBox3.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox3.TextSize = 12
					inputBox3.TextTransparency = 0.1
					inputBox3.TextXAlignment = Enum.TextXAlignment.Left
					inputBox3.AnchorPoint = Vector2.new(1, 0.5)
					inputBox3.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox3.BackgroundTransparency = 0.95
					inputBox3.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox3.BorderSizePixel = 0
					inputBox3.ClipsDescendants = true
					inputBox3.LayoutOrder = 1
					inputBox3.Position = UDim2.fromScale(1, 0.5)
					inputBox3.Size = UDim2.fromOffset(75, 25)

					local inputBoxUICorner3 = Instance.new("UICorner")
					inputBoxUICorner3.Name = "InputBoxUICorner"
					inputBoxUICorner3.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner3.Parent = inputBox3

					local inputBoxUIStroke3 = Instance.new("UIStroke")
					inputBoxUIStroke3.Name = "InputBoxUIStroke"
					inputBoxUIStroke3.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke3.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke3.Transparency = 0.9
					inputBoxUIStroke3.Parent = inputBox3

					local inputBoxUISizeConstraint3 = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint3.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint3.Parent = inputBox3

					local inputBoxUIPadding3 = Instance.new("UIPadding")
					inputBoxUIPadding3.Name = "InputBoxUIPadding"
					inputBoxUIPadding3.PaddingLeft = UDim.new(0, 8)
					inputBoxUIPadding3.PaddingRight = UDim.new(0, 10)
					inputBoxUIPadding3.Parent = inputBox3

					inputBox3.Parent = alpha

					alpha.Parent = inputs

					local hex = Instance.new("Frame")
					hex.Name = "Hex"
					hex.AutomaticSize = Enum.AutomaticSize.XY
					hex.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					hex.BackgroundTransparency = 1
					hex.BorderColor3 = Color3.fromRGB(0, 0, 0)
					hex.BorderSizePixel = 0
					hex.Size = UDim2.fromOffset(0, 38)

					local inputName4 = Instance.new("TextLabel")
					inputName4.Name = "InputName"
					inputName4.FontFace = Font.new(assets.interFont)
					inputName4.Text = "Hex"
					inputName4.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputName4.TextSize = 13
					inputName4.TextTransparency = 0.5
					inputName4.TextTruncate = Enum.TextTruncate.AtEnd
					inputName4.TextXAlignment = Enum.TextXAlignment.Left
					inputName4.TextYAlignment = Enum.TextYAlignment.Top
					inputName4.AnchorPoint = Vector2.new(0, 0.5)
					inputName4.AutomaticSize = Enum.AutomaticSize.XY
					inputName4.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputName4.BackgroundTransparency = 1
					inputName4.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputName4.BorderSizePixel = 0
					inputName4.LayoutOrder = 2
					inputName4.Position = UDim2.fromScale(0, 0.5)
					inputName4.Parent = hex

					local uIListLayout7 = Instance.new("UIListLayout")
					uIListLayout7.Name = "UIListLayout"
					uIListLayout7.Padding = UDim.new(0, 15)
					uIListLayout7.FillDirection = Enum.FillDirection.Horizontal
					uIListLayout7.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout7.VerticalAlignment = Enum.VerticalAlignment.Center
					uIListLayout7.Parent = hex

					local inputBox4 = Instance.new("TextBox")
					inputBox4.Name = "InputBox"
					inputBox4.ClearTextOnFocus = false
					inputBox4.CursorPosition = -1
					inputBox4.FontFace = Font.new(assets.interFont)
					inputBox4.Text = "255"
					inputBox4.TextColor3 = Color3.fromRGB(255, 255, 255)
					inputBox4.TextSize = 12
					inputBox4.TextTransparency = 0.1
					inputBox4.TextXAlignment = Enum.TextXAlignment.Left
					inputBox4.AnchorPoint = Vector2.new(1, 0.5)
					inputBox4.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inputBox4.BackgroundTransparency = 0.95
					inputBox4.BorderColor3 = Color3.fromRGB(0, 0, 0)
					inputBox4.BorderSizePixel = 0
					inputBox4.ClipsDescendants = true
					inputBox4.LayoutOrder = 1
					inputBox4.Position = UDim2.fromScale(1, 0.5)
					inputBox4.Size = UDim2.fromOffset(75, 25)

					local inputBoxUICorner4 = Instance.new("UICorner")
					inputBoxUICorner4.Name = "InputBoxUICorner"
					inputBoxUICorner4.CornerRadius = UDim.new(0, 4)
					inputBoxUICorner4.Parent = inputBox4

					local inputBoxUIStroke4 = Instance.new("UIStroke")
					inputBoxUIStroke4.Name = "InputBoxUIStroke"
					inputBoxUIStroke4.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					inputBoxUIStroke4.Color = Color3.fromRGB(255, 255, 255)
					inputBoxUIStroke4.Transparency = 0.9
					inputBoxUIStroke4.Parent = inputBox4

					local inputBoxUISizeConstraint4 = Instance.new("UISizeConstraint")
					inputBoxUISizeConstraint4.Name = "InputBoxUISizeConstraint"
					inputBoxUISizeConstraint4.Parent = inputBox4

					local inputBoxUIPadding4 = Instance.new("UIPadding")
					inputBoxUIPadding4.Name = "InputBoxUIPadding"
					inputBoxUIPadding4.PaddingLeft = UDim.new(0, 8)
					inputBoxUIPadding4.PaddingRight = UDim.new(0, 10)
					inputBoxUIPadding4.Parent = inputBox4

					inputBox4.Parent = hex

					hex.Parent = inputs

					inputs.Parent = wheel

					local uIPadding = Instance.new("UIPadding")
					uIPadding.Name = "UIPadding"
					uIPadding.PaddingRight = UDim.new(0, 5)
					uIPadding.Parent = wheel

					wheel.Parent = colorOptions

					local colorWells = Instance.new("Frame")
					colorWells.Name = "ColorWells"
					colorWells.AutomaticSize = Enum.AutomaticSize.Y
					colorWells.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					colorWells.BackgroundTransparency = 1
					colorWells.BorderColor3 = Color3.fromRGB(0, 0, 0)
					colorWells.BorderSizePixel = 0
					colorWells.LayoutOrder = 2
					colorWells.Size = UDim2.fromScale(1, 0)

					local uIGridLayout = Instance.new("UIGridLayout")
					uIGridLayout.Name = "UIGridLayout"
					uIGridLayout.CellPadding = UDim2.fromOffset(10, 0)
					uIGridLayout.CellSize = UDim2.new(0.5, -5, 0, 30)
					uIGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
					uIGridLayout.Parent = colorWells

					local newColor = Instance.new("ImageLabel")
					newColor.Name = "NewColor"
					newColor.Image = assets.grid
					newColor.ScaleType = Enum.ScaleType.Tile
					newColor.TileSize = UDim2.fromOffset(500, 500)
					newColor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					newColor.BackgroundTransparency = 1
					newColor.BorderColor3 = Color3.fromRGB(0, 0, 0)
					newColor.BorderSizePixel = 0
					newColor.Size = UDim2.fromOffset(100, 100)

					local uICorner2 = Instance.new("UICorner")
					uICorner2.Name = "UICorner"
					uICorner2.Parent = newColor

					local color = Instance.new("Frame")
					color.Name = "Color"
					color.AnchorPoint = Vector2.new(0.5, 0.5)
					color.BorderColor3 = Color3.fromRGB(27, 42, 53)
					color.BorderSizePixel = 0
					color.Position = UDim2.fromScale(0.5, 0.5)
					color.Size = UDim2.new(1, 1, 1, 1)

					local uICorner3 = Instance.new("UICorner")
					uICorner3.Name = "UICorner"
					uICorner3.Parent = color

					color.Parent = newColor

					newColor.Parent = colorWells

					local oldColor = Instance.new("ImageLabel")
					oldColor.Name = "OldColor"
					oldColor.Image = assets.grid
					oldColor.ScaleType = Enum.ScaleType.Tile
					oldColor.TileSize = UDim2.fromOffset(500, 500)
					oldColor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					oldColor.BackgroundTransparency = 1
					oldColor.BorderColor3 = Color3.fromRGB(0, 0, 0)
					oldColor.BorderSizePixel = 0
					oldColor.LayoutOrder = 1
					oldColor.Size = UDim2.fromOffset(100, 100)

					local uICorner4 = Instance.new("UICorner")
					uICorner4.Name = "UICorner"
					uICorner4.Parent = oldColor

					local color1 = Instance.new("Frame")
					color1.Name = "Color"
					color1.AnchorPoint = Vector2.new(0.5, 0.5)
					color1.BorderColor3 = Color3.fromRGB(27, 42, 53)
					color1.BorderSizePixel = 0
					color1.Position = UDim2.fromScale(0.5, 0.5)
					color1.Size = UDim2.new(1, 1, 1, 1)

					local uICorner5 = Instance.new("UICorner")
					uICorner5.Name = "UICorner"
					uICorner5.Parent = color1

					color1.Parent = oldColor

					oldColor.Parent = colorWells

					colorWells.Parent = colorOptions

					colorOptions.Parent = prompt

					local interactions = Instance.new("Frame")
					interactions.Name = "Interactions"
					interactions.AutomaticSize = Enum.AutomaticSize.Y
					interactions.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					interactions.BackgroundTransparency = 1
					interactions.BorderColor3 = Color3.fromRGB(0, 0, 0)
					interactions.BorderSizePixel = 0
					interactions.LayoutOrder = 2
					interactions.Size = UDim2.fromScale(1, 0)

					local uIListLayout8 = Instance.new("UIListLayout")
					uIListLayout8.Name = "UIListLayout"
					uIListLayout8.Padding = UDim.new(0, 10)
					uIListLayout8.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout8.Parent = interactions

					local confirm = Instance.new("TextButton")
					confirm.Name = "Confirm"
					confirm.FontFace = Font.new(
						"rbxassetid://12187365364",
						Enum.FontWeight.Medium,
						Enum.FontStyle.Normal
					)
					confirm.Text = "Confirm"
					confirm.TextColor3 = Color3.fromRGB(255, 255, 255)
					confirm.TextSize = 15
					confirm.TextTransparency = 0.5
					confirm.TextTruncate = Enum.TextTruncate.AtEnd
					confirm.AutoButtonColor = false
					confirm.AutomaticSize = Enum.AutomaticSize.Y
					confirm.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
					confirm.BorderColor3 = Color3.fromRGB(0, 0, 0)
					confirm.BorderSizePixel = 0
					confirm.Size = UDim2.fromScale(1, 0)

					local uIPadding1 = Instance.new("UIPadding")
					uIPadding1.Name = "UIPadding"
					uIPadding1.PaddingBottom = UDim.new(0, 9)
					uIPadding1.PaddingLeft = UDim.new(0, 10)
					uIPadding1.PaddingRight = UDim.new(0, 10)
					uIPadding1.PaddingTop = UDim.new(0, 9)
					uIPadding1.Parent = confirm

					local baseUICorner = Instance.new("UICorner")
					baseUICorner.Name = "BaseUICorner"
					baseUICorner.CornerRadius = UDim.new(0, 10)
					baseUICorner.Parent = confirm

					confirm.Parent = interactions

					local cancel = Instance.new("TextButton")
					cancel.Name = "Cancel"
					cancel.FontFace = Font.new(
						"rbxassetid://12187365364",
						Enum.FontWeight.Medium,
						Enum.FontStyle.Normal
					)
					cancel.Text = "Cancel"
					cancel.TextColor3 = Color3.fromRGB(255, 255, 255)
					cancel.TextSize = 15
					cancel.TextTransparency = 0.5
					cancel.TextTruncate = Enum.TextTruncate.AtEnd
					cancel.AutoButtonColor = false
					cancel.AutomaticSize = Enum.AutomaticSize.Y
					cancel.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
					cancel.BorderColor3 = Color3.fromRGB(0, 0, 0)
					cancel.BorderSizePixel = 0
					cancel.Size = UDim2.fromScale(1, 0)

					local baseUICorner1 = Instance.new("UICorner")
					baseUICorner1.Name = "BaseUICorner"
					baseUICorner1.CornerRadius = UDim.new(0, 10)
					baseUICorner1.Parent = cancel

					local uIPadding2 = Instance.new("UIPadding")
					uIPadding2.Name = "UIPadding"
					uIPadding2.PaddingBottom = UDim.new(0, 9)
					uIPadding2.PaddingLeft = UDim.new(0, 10)
					uIPadding2.PaddingRight = UDim.new(0, 10)
					uIPadding2.PaddingTop = UDim.new(0, 9)
					uIPadding2.Parent = cancel

					cancel.Parent = interactions

					local uIPadding3 = Instance.new("UIPadding")
					uIPadding3.Name = "UIPadding"
					uIPadding3.PaddingTop = UDim.new(0, 10)
					uIPadding3.Parent = interactions

					interactions.Parent = prompt

					local globalSettingsUIPadding = Instance.new("UIPadding")
					globalSettingsUIPadding.Name = "GlobalSettingsUIPadding"
					globalSettingsUIPadding.PaddingBottom = UDim.new(0, 20)
					globalSettingsUIPadding.PaddingLeft = UDim.new(0, 20)
					globalSettingsUIPadding.PaddingRight = UDim.new(0, 20)
					globalSettingsUIPadding.PaddingTop = UDim.new(0, 20)
					globalSettingsUIPadding.Parent = prompt

					local paragraph = Instance.new("Frame")
					paragraph.Name = "Paragraph"
					paragraph.AutomaticSize = Enum.AutomaticSize.Y
					paragraph.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					paragraph.BackgroundTransparency = 1
					paragraph.BorderColor3 = Color3.fromRGB(0, 0, 0)
					paragraph.BorderSizePixel = 0
					paragraph.Size = UDim2.fromScale(1, 0)

					local paragraphHeader = Instance.new("TextLabel")
					paragraphHeader.Name = "ParagraphHeader"
					paragraphHeader.FontFace = Font.new(
						"rbxassetid://12187365364",
						Enum.FontWeight.SemiBold,
						Enum.FontStyle.Normal
					)
					paragraphHeader.RichText = true
					paragraphHeader.Text = ColorpickerFunctions.Settings.Name
					paragraphHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
					paragraphHeader.TextSize = 18
					paragraphHeader.TextTransparency = 0.4
					paragraphHeader.TextWrapped = true
					paragraphHeader.TextYAlignment = Enum.TextYAlignment.Top
					paragraphHeader.AutomaticSize = Enum.AutomaticSize.XY
					paragraphHeader.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					paragraphHeader.BackgroundTransparency = 1
					paragraphHeader.BorderColor3 = Color3.fromRGB(0, 0, 0)
					paragraphHeader.BorderSizePixel = 0
					paragraphHeader.Size = UDim2.fromScale(1, 0)
					paragraphHeader.Parent = paragraph

					local uIListLayout9 = Instance.new("UIListLayout")
					uIListLayout9.Name = "UIListLayout"
					uIListLayout9.Padding = UDim.new(0, 15)
					uIListLayout9.HorizontalAlignment = Enum.HorizontalAlignment.Center
					uIListLayout9.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout9.Parent = paragraph

					local uIPadding4 = Instance.new("UIPadding")
					uIPadding4.Name = "UIPadding"
					uIPadding4.PaddingBottom = UDim.new(0, 15)
					uIPadding4.Parent = paragraph

					local line = Instance.new("Frame")
					line.Name = "Line"
					line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					line.BackgroundTransparency = 0.9
					line.BorderColor3 = Color3.fromRGB(0, 0, 0)
					line.BorderSizePixel = 0
					line.LayoutOrder = 1
					line.Size = UDim2.new(1, 0, 0, 1)
					line.Parent = paragraph

					paragraph.Parent = prompt

					prompt.Parent = colorPicker
					ThemeEditor.bind(appearance, prompt, "panel")
					ThemeEditor.bind(appearance, globalSettingsUIStroke, "line")

					colorPicker.Parent = base

					local fromHSV, fromRGB, v2, udim2 = Color3.fromHSV, Color3.fromRGB, Vector2.new, UDim2.new

					local wheel = wheel1
					local ring = target
					local slider = value
					local colour = color

					local modifierInputs = {
						Hex = hex.InputBox,
						Red = red.InputBox,
						Green = green.InputBox,
						Blue = blue.InputBox,
						Alpha = alpha.InputBox
					}

					local Mouse = LocalPlayer:GetMouse()

					local WheelDown, SlideDown = false, false
					local hue, saturation, value = 0, 0, 1

					local function toPolar(v)
						return math.atan2(v.y, v.x), v.magnitude
					end

					local function radToDeg(x)
						return ((x + math.pi) / (2 * math.pi)) * 360
					end

					local function degToRad(degrees)
						return degrees * (math.pi / 180)
					end

					local function hexToRGB(hex)
						hex = hex:gsub("#","")
						if #hex ~= 6 then return 0, 0, 0 end
						local r = tonumber(hex:sub(1, 2), 16) or 0
						local g = tonumber(hex:sub(3, 4), 16) or 0
						local b = tonumber(hex:sub(5, 6), 16) or 0
						return r, g, b
					end

					local function clampInput(value, min, max)
						local num = tonumber(value)
						if num then
							return math.clamp(num, min, max)
						end
						return min
					end

					local function update()
						local c = fromHSV(hue, saturation, value)
						colour.BackgroundColor3 = c
						colour.BackgroundTransparency = clampInput(modifierInputs.Alpha.Text, 0, 1)

						modifierInputs.Red.Text = tostring(math.floor(c.r * 255 + 0.5))
						modifierInputs.Green.Text = tostring(math.floor(c.g * 255 + 0.5))
						modifierInputs.Blue.Text = tostring(math.floor(c.b * 255 + 0.5))
						modifierInputs.Alpha.Text = clampInput(modifierInputs.Alpha.Text, 0, 1)

						local hexColor = string.format("#%02X%02X%02X",
							math.floor(c.r * 255 + 0.5),
							math.floor(c.g * 255 + 0.5),
							math.floor(c.b * 255 + 0.5))
						modifierInputs.Hex.Text = hexColor
					end

					local function UpdateSlide(iX)
						local rY = iX - slider.AbsolutePosition.X
						local cY = math.clamp(rY, 0, slider.AbsoluteSize.X - slide.AbsoluteSize.X)
						slide.Position = udim2(0, cY, 0.5, 0)
						value = 1 - (cY / (slider.AbsoluteSize.X - slide.AbsoluteSize.X))
						update()
					end

					local function UpdateRing(iX, iY)
						local r = wheel.AbsoluteSize.x / 2
						local d = v2(iX, iY) - wheel.AbsolutePosition - wheel.AbsoluteSize / 2

						if d:Dot(d) > r * r then
							d = d.unit * r
						end

						ring.Position = udim2(0.5, d.x, 0.5, d.y)
						local phi, len = toPolar(d * v2(1, -1))
						hue, saturation = radToDeg(phi) / 360, math.clamp(len / r, 0, 1)
						slider.BackgroundColor3 = fromHSV(hue, saturation, 1)
						update()
					end

					local function UpdateSlideFromValue(value)
						local cY = (1 - value) * (slider.AbsoluteSize.X - slide.AbsoluteSize.X)
						slide.Position = UDim2.new(0, cY, 0.5, 0)
					end

					local function UpdateRingFromHSV(hue, saturation)
						local r = wheel.AbsoluteSize.X / 2
						local phi = degToRad(hue * 360)
						local len = saturation * r
						local x = len * math.cos(phi)
						local y = len * math.sin(phi)

						ring.Position = UDim2.new(0.5, -x, 0.5, y)
						slider.BackgroundColor3 = fromHSV(hue, saturation, 1)
					end

					local function updateFromRGB()
						local r = clampInput(modifierInputs.Red.Text, 0, 255)
						local g = clampInput(modifierInputs.Green.Text, 0, 255)
						local b = clampInput(modifierInputs.Blue.Text, 0, 255)
						modifierInputs.Red.Text = r
						modifierInputs.Green.Text = g
						modifierInputs.Blue.Text = b

						hue, saturation, value = Color3.fromRGB(r, g, b):ToHSV()

						UpdateSlideFromValue(value)
						UpdateRingFromHSV(hue, saturation)
						update()
					end

					local function updateFromHex()
						local hex = modifierInputs.Hex.Text
						local r, g, b = hexToRGB(hex)

						r = clampInput(r, 0, 255)
						g = clampInput(g, 0, 255)
						b = clampInput(b, 0, 255)

						modifierInputs.Red.Text = r
						modifierInputs.Green.Text = g
						modifierInputs.Blue.Text = b

						hue, saturation, value = Color3.fromRGB(r, g, b):ToHSV()
						UpdateSlideFromValue(value)
						UpdateRingFromHSV(hue, saturation)
						update()
					end

					local function updateFromSettings()
						local r = math.floor(ColorpickerFunctions.Color.R * 255 + 0.5)
						local g = math.floor(ColorpickerFunctions.Color.G * 255 + 0.5)
						local b = math.floor(ColorpickerFunctions.Color.B * 255 + 0.5)
						modifierInputs.Red.Text = r
						modifierInputs.Green.Text = g
						modifierInputs.Blue.Text = b
						modifierInputs.Alpha.Text = isAlpha and ColorpickerFunctions.Alpha or 0

						local hexColor = string.format("#%02X%02X%02X", r,g,b)
						modifierInputs.Hex.Text = hexColor

						hue, saturation, value = Color3.fromRGB(r, g, b):ToHSV()

						color1.BackgroundColor3 = ColorpickerFunctions.Color
						color1.BackgroundTransparency = isAlpha and ColorpickerFunctions.Alpha or 0

						colour.BackgroundColor3 = Color3.fromRGB(r,g,b)
						colour.BackgroundTransparency = isAlpha and ColorpickerFunctions.Alpha or 0

						UpdateSlideFromValue(value)
						UpdateRingFromHSV(hue, saturation)
					end

					wheel.InputBegan:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							WheelDown = true
							UpdateRing(Mouse.X, Mouse.Y)
						end
					end))

					slider.InputBegan:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							SlideDown = true
							UpdateSlide(Mouse.X)
						end
					end))

					slider.InputEnded:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							SlideDown = false
						end
					end))

					wheel.InputEnded:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
							WheelDown = false
						end
					end))

					UserInputService.InputChanged:Connect(UIThread.callback(function(input)
						if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
							if SlideDown then
								UpdateSlide(Mouse.X)
							elseif WheelDown then
								UpdateRing(Mouse.X, Mouse.Y)
							end
						end
					end))

					local function onFocusEnter(instance)
						local placeholder = instance.Text
						instance.Text = ""
						instance.PlaceholderText = placeholder
					end

					modifierInputs.Hex.FocusLost:Connect(UIThread.callback(updateFromHex))
					modifierInputs.Red.FocusLost:Connect(UIThread.callback(updateFromRGB))
					modifierInputs.Green.FocusLost:Connect(UIThread.callback(updateFromRGB))
					modifierInputs.Blue.FocusLost:Connect(UIThread.callback(updateFromRGB))
					modifierInputs.Alpha.FocusLost:Connect(UIThread.callback(update))

					modifierInputs.Hex.Focused:Connect(UIThread.callback(function()
						onFocusEnter(modifierInputs.Hex)
					end))
					modifierInputs.Red.Focused:Connect(UIThread.callback(function()
						onFocusEnter(modifierInputs.Red)
					end))
					modifierInputs.Green.Focused:Connect(UIThread.callback(function()
						onFocusEnter(modifierInputs.Green)
					end))
					modifierInputs.Blue.Focused:Connect(UIThread.callback(function()
						onFocusEnter(modifierInputs.Blue)
					end))
					modifierInputs.Alpha.Focused:Connect(UIThread.callback(function()
						onFocusEnter(modifierInputs.Alpha)
					end))

					local function makeCanvas()
						local ColorPickerCanvas = Instance.new("CanvasGroup")
						ColorPickerCanvas.Name = "ColorPickerCanvas"
						ColorPickerCanvas.BackgroundTransparency = 1
						ColorPickerCanvas.BorderSizePixel = 0
						ColorPickerCanvas.Size = UDim2.fromScale(1, 1)
						ColorPickerCanvas.ZIndex = 5
						ColorPickerCanvas.GroupTransparency = 1
						ColorPickerCanvas.Parent = base
						ColorPickerCanvas.Visible = false
						return ColorPickerCanvas
					end

					local function transition(isIn)
						local canvas = makeCanvas()
						local tweenTransparency = isIn and 0 or 1
						local tweenScale = isIn and 1 or 0.95
						local stateTransparency = isIn and 1 or 0
						local tweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Sine)
						local canvasTween = Tween(canvas, tweenInfo, { GroupTransparency = tweenTransparency })
						local scaleTween = Tween(promptUIScale, tweenInfo, { Scale = tweenScale })

						colorPicker.Visible = true
						colorPicker.Parent = canvas
						canvas.Visible = true
						canvas.GroupTransparency = stateTransparency
						canvasTween:Play()
						scaleTween:Play()
						canvasTween.Completed:Wait()

						if not isIn then
							colorPicker.Visible = false
							canvas.Visible = false
						end

						colorPicker.Parent = base
						canvas:Destroy()
					end

					local function colorpickerIn()
						transition(true)
					end

					local function colorpickerOut()
						transition(false)
					end

					interact.MouseButton1Click:Connect(UIThread.callback(colorpickerIn))

					cancel.MouseButton1Click:Connect(UIThread.callback(colorpickerOut))
					confirm.MouseButton1Click:Connect(UIThread.callback(function()
						colorpickerOut()
						local c = fromHSV(hue, saturation, value)
						ColorpickerFunctions.Color = Color3.fromRGB(c.r * 255, c.g * 255, c.b * 255)
						ColorpickerFunctions.Alpha = isAlpha and clampInput(modifierInputs.Alpha.Text, 0, 1)

						color1.BackgroundColor3 = ColorpickerFunctions.Color
						color1.BackgroundTransparency = isAlpha and ColorpickerFunctions.Alpha or 0

						colorC.BackgroundColor3 = ColorpickerFunctions.Color
						colorC.BackgroundTransparency = isAlpha and ColorpickerFunctions.Alpha or 0

						if ColorpickerFunctions.Settings.Callback then
							task.spawn(function()
								ColorpickerFunctions.Settings.Callback(ColorpickerFunctions.Color, isAlpha and ColorpickerFunctions.Alpha)
							end)
						end
					end))

					updateFromSettings()

					function ColorpickerFunctions:UpdateName(New)
						colorpickerName.Text = New
					end
					function ColorpickerFunctions:SetVisibility(State)
						colorpicker.Visible = State
					end

					function ColorpickerFunctions:SetColor(color3, ignoreCallback)
						ColorpickerFunctions.Color = color3
						colorC.BackgroundColor3 = color3

						local r = math.floor(ColorpickerFunctions.Color.R * 255 + 0.5)
						local g = math.floor(ColorpickerFunctions.Color.G * 255 + 0.5)
						local b = math.floor(ColorpickerFunctions.Color.B * 255 + 0.5)
						modifierInputs.Red.Text = r
						modifierInputs.Green.Text = g
						modifierInputs.Blue.Text = b

						local hexColor = string.format("#%02X%02X%02X", r,g,b)
						modifierInputs.Hex.Text = hexColor

						hue, saturation, value = Color3.fromRGB(r, g, b):ToHSV()

						color1.BackgroundColor3 = ColorpickerFunctions.Color
						colour.BackgroundColor3 = Color3.fromRGB(r,g,b)

						UpdateSlideFromValue(value)
						UpdateRingFromHSV(hue, saturation)

						if not ignoreCallback and ColorpickerFunctions.Settings.Callback then
							task.spawn(function()
								ColorpickerFunctions.Settings.Callback(ColorpickerFunctions.Color, isAlpha and ColorpickerFunctions.Alpha)
							end)
						end
					end

					function ColorpickerFunctions:SetAlpha(alpha)
						ColorpickerFunctions.Alpha = alpha
						colorC.Transparency = alpha
						updateFromSettings()
					end

					registerElement(Settings.Name, colorpicker)

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = ColorpickerFunctions
					end
					function ColorpickerFunctions:CreateAddon()
						return buildAddon(colorpicker)
					end
					return ColorpickerFunctions
				end

				function SectionFunctions:Header(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local HeaderFunctions = {Settings = Settings}

					local header = Instance.new("Frame")
					header.Name = "Header"
					header.AutomaticSize = Enum.AutomaticSize.Y
					header.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					header.BackgroundTransparency = 1
					header.BorderColor3 = Color3.fromRGB(0, 0, 0)
					header.BorderSizePixel = 0
					header.LayoutOrder = 0
					header.Size = UDim2.fromScale(1, 0)
					header.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = header
					end

					local uIPadding = Instance.new("UIPadding")
					uIPadding.Name = "UIPadding"
					uIPadding.PaddingBottom = UDim.new(0, 5)
					uIPadding.Parent = header

					local headerText = Instance.new("TextLabel")
					headerText.Name = "HeaderText"
					headerText.FontFace = Font.new(
						assets.interFont,
						Enum.FontWeight.Medium,
						Enum.FontStyle.Normal
					)
					headerText.RichText = true
					headerText.Text = HeaderFunctions.Settings.Text or HeaderFunctions.Settings.Name
					headerText.TextColor3 = Color3.fromRGB(255, 255, 255)
					headerText.TextSize = 16
					headerText.TextTransparency = 0.3
					headerText.TextWrapped = true
					headerText.TextXAlignment = Enum.TextXAlignment.Left
					headerText.AutomaticSize = Enum.AutomaticSize.Y
					headerText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					headerText.BackgroundTransparency = 1
					headerText.BorderColor3 = Color3.fromRGB(0, 0, 0)
					headerText.BorderSizePixel = 0
					headerText.Size = UDim2.fromScale(1, 0)
					headerText.Parent = header

					function HeaderFunctions:UpdateName(New)
						headerText.Text = New
					end
					function HeaderFunctions:SetVisibility(State)
						header.Visible = State
					end

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = HeaderFunctions
					end
					function HeaderFunctions:CreateAddon()
						return buildAddon(header)
					end
					return HeaderFunctions
				end

				function SectionFunctions:Label(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local LabelFunctions = {Settings = Settings}

					local label = Instance.new("Frame")
					label.Name = "Label"
					label.AutomaticSize = Enum.AutomaticSize.Y
					label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					label.BackgroundTransparency = 1
					label.BorderColor3 = Color3.fromRGB(0, 0, 0)
					label.BorderSizePixel = 0
					label.Size = UDim2.new(1, 0, 0, 38)
					label.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = label
					end

					local labelText = Instance.new("TextLabel")
					labelText.Name = "LabelText"
					labelText.FontFace = Font.new(assets.interFont)
					labelText.RichText = true
					labelText.Text = LabelFunctions.Settings.Text or LabelFunctions.Settings.Name
					labelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					labelText.TextSize = 13
					labelText.TextTransparency = 0.5
					labelText.TextWrapped = true
					labelText.TextXAlignment = Enum.TextXAlignment.Left
					labelText.AutomaticSize = Enum.AutomaticSize.Y
					labelText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					labelText.BackgroundTransparency = 1
					labelText.BorderColor3 = Color3.fromRGB(0, 0, 0)
					labelText.BorderSizePixel = 0
					labelText.Size = UDim2.fromScale(1, 1)
					labelText.Parent = label

					function LabelFunctions:UpdateName(New)
						labelText.Text = New
					end
					function LabelFunctions:SetVisibility(State)
						label.Visible = State
					end

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = LabelFunctions
					end
					function LabelFunctions:CreateAddon()
						return buildAddon(label)
					end
					return LabelFunctions
				end

				function SectionFunctions:SubLabel(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local SubLabelFunctions = {Settings = Settings}

					local subLabel = Instance.new("Frame")
					subLabel.Name = "SubLabel"
					subLabel.AutomaticSize = Enum.AutomaticSize.Y
					subLabel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					subLabel.BackgroundTransparency = 1
					subLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
					subLabel.BorderSizePixel = 0
					subLabel.Size = UDim2.new(1, 0, 0, 0)
					subLabel.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = subLabel
					end

					local subLabelText = Instance.new("TextLabel")
					subLabelText.Name = "SubLabelText"
					subLabelText.FontFace = Font.new(assets.interFont)
					subLabelText.RichText = true
					subLabelText.Text = SubLabelFunctions.Settings.Text or SubLabelFunctions.Settings.Name
					subLabelText.TextColor3 = Color3.fromRGB(255, 255, 255)
					subLabelText.TextSize = 12
					subLabelText.TextTransparency = 0.7
					subLabelText.TextWrapped = true
					subLabelText.TextXAlignment = Enum.TextXAlignment.Left
					subLabelText.AutomaticSize = Enum.AutomaticSize.Y
					subLabelText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					subLabelText.BackgroundTransparency = 1
					subLabelText.BorderColor3 = Color3.fromRGB(0, 0, 0)
					subLabelText.BorderSizePixel = 0
					subLabelText.Size = UDim2.fromScale(1, 1)
					subLabelText.Parent = subLabel

					function SubLabelFunctions:UpdateName(New)
						subLabelText.Text = New
					end
					function SubLabelFunctions:SetVisibility(State)
						subLabel.Visible = State
					end

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = SubLabelFunctions
					end
					function SubLabelFunctions:CreateAddon()
						return buildAddon(subLabel)
					end
					return SubLabelFunctions
				end

				function SectionFunctions:Paragraph(Settings, Flag)
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local ParagraphFunctions = {Settings = Settings}

					local paragraph = Instance.new("Frame")
					paragraph.Name = "Paragraph"
					paragraph.AutomaticSize = Enum.AutomaticSize.Y
					paragraph.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					paragraph.BackgroundTransparency = 1
					paragraph.BorderColor3 = Color3.fromRGB(0, 0, 0)
					paragraph.BorderSizePixel = 0
					paragraph.Size = UDim2.new(1, 0, 0, 38)
					paragraph.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = paragraph
					end

					local paragraphHeader = Instance.new("TextLabel")
					paragraphHeader.Name = "ParagraphHeader"
					paragraphHeader.FontFace = Font.new(
						assets.interFont,
						Enum.FontWeight.Medium,
						Enum.FontStyle.Normal
					)
					paragraphHeader.RichText = true
					paragraphHeader.Text = ParagraphFunctions.Settings.Header
					paragraphHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
					paragraphHeader.TextSize = 15
					paragraphHeader.TextTransparency = 0.4
					paragraphHeader.TextWrapped = true
					paragraphHeader.TextXAlignment = Enum.TextXAlignment.Left
					paragraphHeader.AutomaticSize = Enum.AutomaticSize.Y
					paragraphHeader.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					paragraphHeader.BackgroundTransparency = 1
					paragraphHeader.BorderColor3 = Color3.fromRGB(0, 0, 0)
					paragraphHeader.BorderSizePixel = 0
					paragraphHeader.Size = UDim2.fromScale(1, 0)
					paragraphHeader.Parent = paragraph

					local uIListLayout = Instance.new("UIListLayout")
					uIListLayout.Name = "UIListLayout"
					uIListLayout.Padding = UDim.new(0, 5)
					uIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout.Parent = paragraph

					local paragraphBody = Instance.new("TextLabel")
					paragraphBody.Name = "ParagraphBody"
					paragraphBody.FontFace = Font.new(assets.interFont)
					paragraphBody.RichText = true
					paragraphBody.Text = ParagraphFunctions.Settings.Body
					paragraphBody.TextColor3 = Color3.fromRGB(255, 255, 255)
					paragraphBody.TextSize = 13
					paragraphBody.TextTransparency = 0.5
					paragraphBody.TextWrapped = true
					paragraphBody.TextXAlignment = Enum.TextXAlignment.Left
					paragraphBody.AutomaticSize = Enum.AutomaticSize.Y
					paragraphBody.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					paragraphBody.BackgroundTransparency = 1
					paragraphBody.BorderColor3 = Color3.fromRGB(0, 0, 0)
					paragraphBody.BorderSizePixel = 0
					paragraphBody.LayoutOrder = 1
					paragraphBody.Size = UDim2.fromScale(1, 0)
					paragraphBody.Parent = paragraph

					function ParagraphFunctions:UpdateHeader(New)
						paragraphHeader.Text = New
					end
					function ParagraphFunctions:UpdateBody(New)
						paragraphBody.Text = New
					end
					function ParagraphFunctions:SetVisibility(State)
						paragraph.Visible = State
					end

					if Flag and not isAddon then
						ElumiaUI.Options[Flag] = ParagraphFunctions
					end
					function ParagraphFunctions:CreateAddon()
						return buildAddon(paragraph)
					end
					return ParagraphFunctions
				end

				function SectionFunctions:Divider()
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local DividerFunctions = {}

					local divider = Instance.new("Frame")
					divider.Name = "Divider"
					divider.AnchorPoint = Vector2.new(0, 1)
					divider.AutomaticSize = Enum.AutomaticSize.Y
					divider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					divider.BackgroundTransparency = 1
					divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
					divider.BorderSizePixel = 0
					divider.Position = UDim2.fromScale(0, 1)
					divider.Size = UDim2.new(1, 0, 0, 1)
					divider.Parent = section
					if isAddon then
						local addonWidthConstraint = Instance.new("UISizeConstraint")
						addonWidthConstraint.MinSize = Vector2.new(180, 0)
						addonWidthConstraint.MaxSize = Vector2.new(340, 100000)
						addonWidthConstraint.Parent = divider
					end

					local uIPadding = Instance.new("UIPadding")
					uIPadding.Name = "UIPadding"
					uIPadding.PaddingBottom = UDim.new(0, 8)
					uIPadding.PaddingTop = UDim.new(0, 8)
					uIPadding.Parent = divider

					local uIListLayout = Instance.new("UIListLayout")
					uIListLayout.Name = "UIListLayout"
					uIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
					uIListLayout.Parent = divider

					local line = Instance.new("Frame")
					line.Name = "Line"
					line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					line.BackgroundTransparency = 0.9
					line.BorderColor3 = Color3.fromRGB(0, 0, 0)
					line.BorderSizePixel = 0
					line.Size = UDim2.new(1, 0, 0, 1)
					line.Parent = divider

					function DividerFunctions:Remove()
						divider:Destroy()
					end
					function DividerFunctions:SetVisibility(State)
						divider.Visible = State
					end

					function DividerFunctions:CreateAddon()
						return buildAddon(divider)
					end
					return DividerFunctions
				end

				function SectionFunctions:Spacer()
					local isAddon = type(self) == "table" and self.addons ~= nil
					local section = isAddon and self.addons or (type(self) == "table" and self.section) or section
					local registerElement = isAddon and function() end or registerElement
					local SpacerFunctions = {}

					local spacer = Instance.new("Frame")
					spacer.Name = "Spacer"
					spacer.AnchorPoint = Vector2.new(0, 1)
					spacer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					spacer.BackgroundTransparency = 1
					spacer.BorderColor3 = Color3.fromRGB(0, 0, 0)
					spacer.BorderSizePixel = 0
					spacer.Position = UDim2.fromScale(0, 1)
					spacer.Parent = section

					function SpacerFunctions:Remove()
						spacer:Destroy()
					end
					function SpacerFunctions:SetVisibility(State)
						spacer.Visible = State
					end

					function SpacerFunctions:CreateAddon()
						return buildAddon(spacer)
					end
					return SpacerFunctions
				end

				SectionFunctions.section = section
				return SectionFunctions
			end

			local function paintSelection(active)
				local fade = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
				ThemeEditor.animate(appearance, tabSwitcher, fade, {BackgroundTransparency = active and 0.16 or 1})
				tabSwitcherUIStroke.Transparency = active and 0.56 or 1
				tabSwitcherName.TextTransparency = active and 0.02 or 0.24
				if tabImage then tabImage.ImageTransparency = active and 0.02 or 0.34 end
				elements1.Visible = active
			end

			local function SelectCurrentTab(instant)
				appearance.settingsFallback = nil
				if appearance.activeTab == tabSwitcher then
					currentTab.Text = Settings.Name
					return
				end

				if appearance.clearSelection then appearance.clearSelection(false) end
				appearance.activeTab = tabSwitcher
				appearance.activePage = elementsScrolling
				appearance.clearSelection = paintSelection
				currentTab.Text = Settings.Name
				paintSelection(true)
				ThemeEditor.bouncePage(appearance, not instant and elementsScrolling or nil)
			end

			tabContext.selectFunc = function() SelectCurrentTab(true) end

			tabSwitcher.MouseButton1Click:Connect(UIThread.callback(function()
				SelectCurrentTab()
			end))

			function TabFunctions:Select()
				SelectCurrentTab()
			end

			function TabFunctions:InsertConfigSection(Side)
				local configSection = TabFunctions:Section({ Side = "Left" })

				if isStudio then
					configSection:Label({Text = "Config system unavailable. (Environment isStudio)"})
					return "Config system unavailable."
				end

				local inputPath = nil
				local selectedConfig = nil

				configSection:Input({
					Name = "Config Name",
					Placeholder = "Name",
					AcceptedCharacters = "All",
					Callback = function(input)
						inputPath = input
					end,
				})

				local configSelection = configSection:Dropdown({
					Name = "Select Config",
					Multi = false,
					Required = false,
					Options = ElumiaUI:RefreshConfigList(),
					Callback = function(Value)
						selectedConfig = Value
					end,
				})

				configSection:Button({
					Name = "Create Config",
					Callback = function()
						if not inputPath or string.gsub(inputPath, " ", "") == "" then
							WindowFunctions:Notify({
								Title = "Interface",
								Description = "Config name cannot be empty."
							})
							return
						end

						local success, returned = ElumiaUI:SaveConfig(inputPath)
						if not success then
							WindowFunctions:Notify({
								Title = "Interface",
								Description = "Unable to save config, return error: " .. returned
							})
						end

						WindowFunctions:Notify({
							Title = "Interface",
							Description = string.format("Created config %q", inputPath),
						})

						configSelection:ClearOptions()
						configSelection:InsertOptions(ElumiaUI:RefreshConfigList())
					end,
				})

				configSection:Button({
					Name = "Load Config",
					Callback = function()
						local success, returned = ElumiaUI:LoadConfig(configSelection.Value)
						if not success then
							WindowFunctions:Notify({
								Title = "Interface",
								Description = "Unable to load config, return error: " .. returned
							})
							return
						end

						WindowFunctions:Notify({
							Title = "Interface",
							Description = string.format("Loaded config %q", configSelection.Value),
						})
					end,
				})

				configSection:Button({
					Name = "Overwrite Config",
					Callback = function()
						local success, returned = ElumiaUI:SaveConfig(configSelection.Value)
						if not success then
							WindowFunctions:Notify({
								Title = "Interface",
								Description = "Unable to overwrite config, return error: " .. returned
							})
							return
						end

						WindowFunctions:Notify({
							Title = "Interface",
							Description = string.format("Overwrote config %q", configSelection.Value),
						})
					end,
				})

				configSection:Button({
					Name = "Refresh Config List",
					Callback = function()
						configSelection:ClearOptions()
						configSelection:InsertOptions(ElumiaUI:RefreshConfigList())
					end,
				})

				local autoloadLabel

				configSection:Button({
					Name = "Set as autoload",
					Callback = function()
						local name = configSelection.Value
						writefile(ElumiaUI.Folder .. "/settings/autoload.txt", name)
						autoloadLabel:UpdateName("Autoload config: " .. name)
						WindowFunctions:Notify({
							Title = "Interface",
							Description = string.format("Set %q as autoload", name),
						})
					end,
				})

				autoloadLabel = configSection:Label({Text = "Autoload config: None"})

				if isfile(ElumiaUI.Folder .. "/settings/autoload.txt") then
					local name = readfile(ElumiaUI.Folder .. "/settings/autoload.txt")
					autoloadLabel:UpdateName("Autoload config: " .. name)
				end
			end

			elements1.Parent = content
			if not appearance.activeTab or appearance.settingsFallback then
				SelectCurrentTab(true)
			end

			return TabFunctions
		end

		return SectionFunctions
	end
	local GLOBAL_UI_PATH = "ElumiaUI/ui_settings.json"

	local _isLoadingUISettings = false

	local function CaptureUISettings()
		local data = { objects = {}, customThemes = ThemeEditor.writeThemes(appearance.custom) }
		if appearance.draftEdited then
			data.activeAppearance = ThemeEditor.writeTheme(appearance.draft)
		end
		if appearance.windowMoved then
			local position = base.Position
			data.windowPosition = {
				xScale = position.X.Scale, xOffset = position.X.Offset,
				yScale = position.Y.Scale, yOffset = position.Y.Offset,
			}
		end
		data.sidebarRatio = appearance.sidebarRatio
		if appearance.resizedSize then
			data.windowSize = {width = appearance.resizedSize.X, height = appearance.resizedSize.Y}
		end
		if next(appearance.overlayPositions) then
			data.overlayPositions = appearance.overlayPositions
		end
		local opt
		if appearance.selected then
			table.insert(data.objects, { type="Dropdown", flag="__elumiaUI_theme", value=appearance.selected })
		end
		if _manualScale then
			table.insert(data.objects, { type="Input", flag="__elumiaUI_uiscale", value=tostring(_appliedScale) })
		end
		opt = ElumiaUI.Options["__elumiaUI_autohide"]
		if opt then table.insert(data.objects, { type="Toggle", flag="__elumiaUI_autohide", state=opt.State or false }) end
		opt = ElumiaUI.Options["__elumiaUI_acrylicblur"]
		if opt then table.insert(data.objects, { type="Toggle", flag="__elumiaUI_acrylicblur", state=opt.State or false }) end
		table.insert(data.objects, { type="Toggle", flag="__elumiaUI_controlglow", state=appearance.controlGlow == true })
		table.insert(data.objects, { type="Toggle", flag="__elumiaUI_reducemotion", state=appearance.reduceMotion == true })
		table.insert(data.objects, { type="Toggle", flag="__elumiaUI_watermark", state=appearance.watermark == true })
		opt = ElumiaUI.Options["__elumiaUI_togglekey"]
		if opt then
			local bind = opt:GetBind()
			table.insert(data.objects, { type="Keybind", flag="__elumiaUI_togglekey", bind=(typeof(bind)=="EnumItem" and bind.Name) or nil })
		end
		opt = ElumiaUI.Options["__elumiaUI_autoexecute"]
		if opt and not disableAutoExecute then table.insert(data.objects, { type="Toggle", flag="__elumiaUI_autoexecute", state=opt.State or false }) end
		opt = ElumiaUI.Options["__elumiaUI_autorejoin"]
		if opt then table.insert(data.objects, { type="Toggle", flag="__elumiaUI_autorejoin", state=opt.State or false }) end
		return data
	end

	function WindowFunctions:GetUISettings()
		return CaptureUISettings()
	end

	local function SaveGlobalUISettings()
		if _isLoadingUISettings then return end
		local data = CaptureUISettings()
		if type(Settings.OnUISettingsChanged) == "function" then
			Settings.OnUISettingsChanged(data)
		end
		if isStudio or type(writefile) ~= "function" then return false end
		if type(isfolder) == "function" and type(makefolder) == "function" then
			local ok, exists = pcall(isfolder, "ElumiaUI")
			if ok and not exists then pcall(makefolder, "ElumiaUI") end
		end
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
		if not ok then return false end
		local saved, result = pcall(writefile, GLOBAL_UI_PATH, encoded)
		return saved and result ~= false
	end

	appearance.persistUI = SaveGlobalUISettings

	local function LoadGlobalUISettings()
		local decoded = Settings.UISettings
		if type(decoded) ~= "table" then
			if type(readfile) ~= "function" then return end
			local raw
			local readOk = pcall(function() raw = readfile(GLOBAL_UI_PATH) end)
			if not readOk or type(raw) ~= "string" or raw == "" then return end
			local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
			if not ok or type(data) ~= "table" then return end
			decoded = data
		end
		if type(decoded.windowSize) == "table" then
			local width, height = tonumber(decoded.windowSize.width), tonumber(decoded.windowSize.height)
			if width and width == width and height and height == height then
				appearance.resizedSize = Vector2.new(math.clamp(width, 600, 1280), math.clamp(height, 400, 900))
				WindowFunctions:SetSize(UDim2.fromOffset(appearance.resizedSize.X, appearance.resizedSize.Y))
			end
		end
		if type(decoded.windowPosition) == "table" then
			local position = decoded.windowPosition
			local sx, ox = tonumber(position.xScale), tonumber(position.xOffset)
			local sy, oy = tonumber(position.yScale), tonumber(position.yOffset)
			if sx and math.abs(sx) < math.huge and ox and math.abs(ox) < math.huge
				and sy and math.abs(sy) < math.huge and oy and math.abs(oy) < math.huge then
				base.Position = UDim2.new(sx, ox, sy, oy)
				appearance.windowMoved = true
				task.defer(clampWindowToViewport)
			end
		end
		local ratio = tonumber(decoded.sidebarRatio)
		if ratio and ratio == ratio then
			appearance.sidebarRatio = math.clamp(ratio, 0.20, 0.38)
			sidebar.Size = UDim2.fromScale(appearance.sidebarRatio, 1)
			content.Size = UDim2.fromScale(1 - appearance.sidebarRatio, 1)
		end
		if type(decoded.overlayPositions) == "table" then
			for _, key in ipairs({"circle", "watermark"}) do
				local position = decoded.overlayPositions[key]
				if type(position) == "table" then
					local x, y = tonumber(position.x), tonumber(position.y)
					if x and math.abs(x) < math.huge and y and math.abs(y) < math.huge then
						appearance.overlayPositions[key] = {x = x, y = y}
					end
				end
			end
		end
		appearance.custom = ThemeEditor.readThemes(decoded.customThemes)
		if next(appearance.custom) then ThemeEditor.refreshOptions(appearance) end
		local loaders = {
			Dropdown = function(o)
				local option = ElumiaUI.Options[o.flag]
				if not option or not o.value then return end
				if o.flag ~= "__elumiaUI_theme" or option:IsOption(o.value) then option:UpdateSelection(o.value) end
			end,
			Slider   = function(o) if ElumiaUI.Options[o.flag] and o.value then ElumiaUI.Options[o.flag]:UpdateValue(tonumber(o.value) or o.value) end end,
			Input = function(o)
				if o.flag ~= "__elumiaUI_uiscale" then return end
				local scale = tonumber(o.value)
				if not scale or scale ~= scale then return end
				scale = math.clamp(scale, 0.5, 2.0)
				WindowFunctions:SetScale(scale)
				local option = ElumiaUI.Options[o.flag]
				if option then option:UpdateText(tostring(scale), true) end
			end,
			Toggle   = function(o) if ElumiaUI.Options[o.flag] and o.state ~= nil then ElumiaUI.Options[o.flag]:UpdateState(o.state) end end,
			Keybind  = function(o) if ElumiaUI.Options[o.flag] and o.bind   then ElumiaUI.Options[o.flag]:Bind(Enum.KeyCode[o.bind]) end end,
		}
		local loaded = {}
		local objects = type(decoded.objects) == "table" and decoded.objects or {}
		for _, o in pairs(objects) do
			if type(o) == "table" and ThemeEditor.isGlobalFlag(o.flag) and loaders[o.type] then
				if pcall(loaders[o.type], o) then loaded[o.flag] = true end
			end
		end
		local restored = ThemeEditor.readTheme(decoded.activeAppearance, theme)
		if restored then
			appearance.draft = ThemeEditor.makeDraft(restored)
			appearance.draftEdited = true
			WindowFunctions:SetTheme(restored)
			if appearance.refreshEditor then appearance.refreshEditor() end
			if appearance.refreshWeather then appearance.refreshWeather() end
		end
		local blurOpt = ElumiaUI.Options["__elumiaUI_acrylicblur"]
		if loaded["__elumiaUI_acrylicblur"] and blurOpt then
			pcall(function() WindowFunctions:SetAcrylicBlurState(blurOpt.State) end)
		end
		local keybindOpt = ElumiaUI.Options["__elumiaUI_togglekey"]
		if loaded["__elumiaUI_togglekey"] and keybindOpt then
			local bind = keybindOpt:GetBind()
			if typeof(bind) == "EnumItem" then
				pcall(function() WindowFunctions:SetKeybind(bind) end)
			end
		end
		local aeOpt = ElumiaUI.Options["__elumiaUI_autoexecute"]
		if not disableAutoExecute and loaded["__elumiaUI_autoexecute"] and aeOpt then
			pcall(function() _autoExecApply(aeOpt.State == true) end)
		end
		local arOpt = ElumiaUI.Options["__elumiaUI_autorejoin"]
		if loaded["__elumiaUI_autorejoin"] and arOpt then
			pcall(function() _autoRejoinApply(arOpt.State == true) end)
		end
	end

	local MenuKeybind = Settings.Keybind or Enum.KeyCode.RightControl

	do
		appearance.selected = type(Settings.Theme) == "string" and Themes[Settings.Theme] and Settings.Theme
			or (type(Settings.Theme) ~= "table" and "Dark" or nil)
		appearance.draft = ThemeEditor.makeDraft(theme)

		function WindowFunctions:SetThemeShareHandler(exporter)
			appearance.shareExporter = type(exporter) == "function" and exporter or nil
		end
		function WindowFunctions:ExportTheme(name)
			if appearance.pendingWallpaper or appearance.pendingIcon or appearance.pendingWeatherIcon then return nil, "Wait for the theme images to load." end
			local data = {Type = "ElumiaTheme", Version = 1, Name = ThemeEditor.shareName(name or appearance.selected),
				Theme = ThemeEditor.writeTheme(ThemeEditor.preview(appearance.draft))}
			local ok, json = pcall(HttpService.JSONEncode, HttpService, data)
			if not ok then return nil, "Couldn't encode the theme." end
			return json
		end
		function WindowFunctions:ImportTheme(data)
			if type(data) ~= "table" or data.Type ~= "ElumiaTheme" or data.Version ~= 1 then return nil, "Unsupported theme format." end
			local imported = ThemeEditor.readTheme(data.Theme)
			if not imported or type(data.Name) ~= "string" then return nil, "Invalid theme appearance." end
			local count, used = 0, {}
			for name in pairs(appearance.custom) do count += 1; used[name:lower()] = true end
			if count >= 32 then return nil, "Delete a saved theme to make room for another." end
			local base = ThemeEditor.shareName(data.Name)
			local name, suffix = base, 1
			while used[name:lower()] do suffix += 1; name = base:sub(1, 20) .. " " .. suffix end
			if appearance.draftSave then task.cancel(appearance.draftSave); appearance.draftSave = nil end
			appearance.pendingWallpaper, appearance.pendingIcon, appearance.pendingWeatherIcon = nil, nil, nil
			appearance.custom[name], appearance.selected, appearance.draftEdited = imported, name, nil
			appearance.draft = ThemeEditor.makeDraft(imported)
			WindowFunctions:SetTheme(imported)
			appearance.updatingDropdown = true
			ThemeEditor.refreshOptions(appearance); appearance.dropdown:UpdateSelection(name)
			appearance.updatingDropdown = false
			if appearance.refreshEditor then appearance.refreshEditor() end
			if appearance.refreshWeather then appearance.refreshWeather() end
			if not SaveGlobalUISettings() then return nil, "Theme applied, but couldn't save it to this device." end
			return name
		end

		local tg = WindowFunctions:TabGroup()
		local settingsTab = tg:Tab({ Name = "UI Settings", Icon = "settings" })
		settingsTabFunctions = settingsTab
		WindowFunctions._settingsTab = settingsTab
		appearance.settingsFallback = true

		local themeSection = settingsTab:Section({ Name = "Appearance", Side = "Left", Collapsible = true })
		appearance.dropdown = themeSection:Dropdown({
			Name = "Preset",
			Search = true,
			Required = true,
			PreviewPalette = function(name)
				local theme = appearance.custom[name] or Themes[name]
				return theme and ThemeEditor.palette(theme)
			end,
			Options = table.clone(ThemeEditor.presets),
			Default = table.find(ThemeEditor.presets, appearance.selected),
			Callback = function(value)
				if not value or not (Themes[value] or appearance.custom[value]) then return end
				appearance.selected = value
				appearance.pendingWallpaper = nil
				appearance.pendingIcon = nil
				appearance.pendingWeatherIcon = nil
				appearance.draftEdited = nil
				if appearance.draftSave then
					task.cancel(appearance.draftSave)
					appearance.draftSave = nil
				end
				WindowFunctions:SetTheme(value)
				appearance.draft = ThemeEditor.makeDraft(theme)
				if appearance.refreshEditor then appearance.refreshEditor() end
				if appearance.refreshWeather then appearance.refreshWeather() end
				if not appearance.updatingDropdown then SaveGlobalUISettings() end
			end,
		}, "__elumiaUI_theme")
		appearance.dropdown.IgnoreConfig = true
		ThemeEditor.buildSharing(settingsTab:Section({Name = "Theme Sharing", Side = "Left", Collapsible = true}), appearance, WindowFunctions)

		do
			local editor
			editor = settingsTab:Section({Name = "Theme Workshop", Side = "Right", Collapsible = true, Collapsed = true, ThemePreview = true,
				OnExpand = function()
					if appearance.refreshEditor then return end
					ThemeEditor.build(editor, appearance, WindowFunctions, SaveGlobalUISettings)
				end,
			})
		end

		do
			local weatherSection
			weatherSection = settingsTab:Section({Name = "Weather", Side = "Right", Collapsible = true, Collapsed = true,
				OnExpand = function()
					if appearance.refreshWeather then return end
					ThemeEditor.buildWeather(weatherSection, appearance, WindowFunctions, SaveGlobalUISettings)
				end,
			})
		end

		local keySection = settingsTab:Section({ Name = "Key", Side = "Left" })

		keyTimerInfoLabel = keySection:Label({ Text = "Access: Free" })

		keySection:Button({
			Name = "Refresh",
			Description = "Update the time of your saved key.",
			Callback = function()
				local savedKey = nil
				if type(isfile) == "function" and type(readfile) == "function" then
					local KEY_FILE = "ElumiaUI/savedkey.txt"
					local ok, exists = pcall(isfile, KEY_FILE)
					if ok and exists then
						local okR, value = pcall(readfile, KEY_FILE)
						if okR and type(value) == "string" then
							value = value:match("^%s*(.-)%s*$") or ""
							if value ~= "" then savedKey = value end
						end
					end
				end

				if not savedKey then
					WindowFunctions:Notify({
						Title = "Key",
						Description = "No saved key found.",
					})
					return
				end

				task.spawn(function()
				local lastExpiresAt, lastTier = WindowFunctions:GetKeyTimer()
					local api2 = getgenv().__ElumiaUIApi
					if type(api2) ~= "table" or type(api2.check_key) ~= "function" then
					if lastExpiresAt ~= nil then
						WindowFunctions:SetKeyTimer(lastExpiresAt, lastTier)
							WindowFunctions:Notify({
								Title = "Key",
								Description = "Timer refreshed.",
							})
						else
							WindowFunctions:Notify({
								Title = "Key",
								Description = "Nothing to refresh yet.",
							})
						end
						return
					end

					local ok, status = pcall(function()
						return api2.check_key(savedKey)
					end)

					if not ok or type(status) ~= "table" then
						WindowFunctions:Notify({
							Title = "Key",
							Description = "Refresh failed — couldn't reach auth server.",
						})
						return
					end

					if status.code == "KEY_VALID" then
					local expiresAt = status.expires_at or status.expiry or status.expire or lastExpiresAt
					local tier = status.tier or lastTier
						WindowFunctions:SetKeyTimer(expiresAt, tier)
						WindowFunctions:Notify({
							Title = "Key",
							Description = "Timer updated.",
						})
					elseif status.code == "KEY_EXPIRED" then
					WindowFunctions:SetKeyTimer(0, lastTier)
						WindowFunctions:Notify({
							Title = "Key",
							Description = "Your key has expired.",
						})
					else
						WindowFunctions:Notify({
							Title = "Key",
							Description = "Refresh failed: " .. tostring(status.code or "unknown"),
						})
					end
				end)
			end,
		})

		keySection:Button({
			Name = "Delete Saved Key",
			Description = "Removes your currently saved key (You'll be prompted to enter a key on next execution).",
			Callback = function()
				local KEY_FILE = "ElumiaUI/savedkey.txt"
				local deleted = false

				if type(delfile) == "function" then
					if type(isfile) == "function" then
						local ok, exists = pcall(isfile, KEY_FILE)
						if ok and exists then
							pcall(delfile, KEY_FILE)
							deleted = true
						end
					else
						pcall(delfile, KEY_FILE)
						deleted = true
					end
				end

				if deleted then
					WindowFunctions:Notify({
						Title = "Key",
						Description = "Saved key deleted. You'll be prompted on next execution.",
					})
				else
					WindowFunctions:Notify({
						Title = "Key",
						Description = "No saved key to delete.",
					})
				end
			end,
		})

		local displaySection = settingsTab:Section({ Name = "Display", Side = "Right" })
		WindowFunctions._settingsMainSection = displaySection
		local automaticScaleText = string.format("%.2f", _appliedScale):gsub("0+$", ""):gsub("%.$", "")
		displaySection:Input({
			Name = "UI Scale",
			Default = automaticScaleText,
			CharacterLimit = 4,
			AcceptedCharacters = function(value)
				local cleaned = value:gsub("[^%d%.]", "")
				local dotCount = 0
				cleaned = cleaned:gsub("%.", function()
					dotCount = dotCount + 1
					return dotCount == 1 and "." or ""
				end)
				return cleaned:sub(1, 4)
			end,
			Callback = function(value)
				local n = tonumber(value)
				if n then
					WindowFunctions:SetScale(math.clamp(n, 0.5, 2.0))
				end
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_uiscale")
		displaySection:Toggle({
			Name = "Auto-hide",
			Default = false,
			Callback = function(state)
				if state then
					task.defer(function()
						if _isLoadingUISettings then task.wait(0.25) end
						local option = ElumiaUI.Options["__elumiaUI_autohide"]
						if option and option.State then
							WindowFunctions:SetState(false)
						end
					end)
				end
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_autohide")
		displaySection:Toggle({
			Name = "Acrylic Blur",
			Default = acrylicBlur,
			Callback = function(state)
				WindowFunctions:SetAcrylicBlurState(state)
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_acrylicblur")
		displaySection:Toggle({
			Name = "Control Glow",
			Default = false,
			Callback = function(state)
				ThemeEditor.setControlGlow(appearance, state)
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_controlglow").IgnoreConfig = true
		displaySection:Toggle({
			Name = "Reduce Control Motion",
			Default = false,
			Callback = function(state)
				appearance.reduceMotion = state == true
				if state then ThemeEditor.bouncePage(appearance) end
				ThemeEditor.updateWeatherAnimation(appearance)
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_reducemotion").IgnoreConfig = true
		displaySection:Toggle({
			Name = "Watermark",
			Default = false,
			Callback = function(state)
				appearance.watermark = state == true
				if appearance.showWatermark then appearance.showWatermark() end
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_watermark").IgnoreConfig = true

		local automationSection = settingsTab:Section({ Name = "Automation", Side = "Left" })
		if not disableAutoExecute then
			automationSection:Toggle({
				Name = "Auto Execute",
				Description = "Re-runs the loader automatically on teleport.",
				Default = false,
				Callback = function(state)
					_autoExecApply(state)
					SaveGlobalUISettings()
				end,
			}, "__elumiaUI_autoexecute")
		end
		if not disableAutoRejoin then
			automationSection:Toggle({
				Name = "Auto Rejoin",
				Description = "Automatically rejoins a server on disconnect.",
				Default = false,
				Callback = function(state)
					_autoRejoinApply(state)
					SaveGlobalUISettings()
				end,
			}, "__elumiaUI_autorejoin")
		end

		displaySection:Keybind({
			Name = "Minimize Bind",
			Default = MenuKeybind,
			Callback = function(key)
				MenuKeybind = key
				WindowFunctions:SetKeybind(key)
				SaveGlobalUISettings()
			end,
		}, "__elumiaUI_togglekey")

	end

	function WindowFunctions:Notify(Settings)
		local NotificationFunctions = {}

		local notification = Instance.new("Frame")
		notification.Name = "Notification"
		notification.AnchorPoint = Vector2.new(0.5, 0.5)
		notification.AutomaticSize = Enum.AutomaticSize.Y
		notification.BackgroundColor3 = theme.base
		notification.BackgroundTransparency = acrylicBlur and theme.baseTrans or 0
		notification.BorderColor3 = Color3.fromRGB(0, 0, 0)
		notification.BorderSizePixel = 0
		notification.Position = UDim2.fromScale(0.5, 0.5)
		notification.Size = UDim2.fromOffset(Settings.SizeX or 250, 0)

		notification.Parent = notifications

		local notificationUIStroke = Instance.new("UIStroke")
		notificationUIStroke.Name = "NotificationUIStroke"
		notificationUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		notificationUIStroke.Color = theme.stroke
		notificationUIStroke.Transparency = theme.strokeTrans or 0.80
		notificationUIStroke.Parent = notification
		ThemeEditor.bind(appearance, notification, "panel")
		ThemeEditor.bind(appearance, notificationUIStroke, "line")

		local notificationUICorner = Instance.new("UICorner")
		notificationUICorner.Name = "NotificationUICorner"
		notificationUICorner.CornerRadius = UDim.new(0, 10)
		notificationUICorner.Parent = notification

		local notifGradientFrame = Instance.new("Frame")
		notifGradientFrame.Name = "NotifGradientFrame"
		notifGradientFrame.Size = UDim2.fromScale(1, 1)
		notifGradientFrame.BackgroundColor3 = theme.stroke
		notifGradientFrame.BackgroundTransparency = 1
		notifGradientFrame.BorderSizePixel = 0
		notifGradientFrame.ZIndex = 0
		notifGradientFrame.Parent = notification

		local notifGradientCorner = Instance.new("UICorner")
		notifGradientCorner.CornerRadius = UDim.new(0, 10)
		notifGradientCorner.Parent = notifGradientFrame

		local notifGradient = Instance.new("UIGradient")
		notifGradient.Rotation = 135
		notifGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0,    theme.gradientStart or 0.72),
			NumberSequenceKeypoint.new(0.50, 1),
			NumberSequenceKeypoint.new(1,    1),
		})
		notifGradient.Parent = notifGradientFrame

		local notificationUIScale = Instance.new("UIScale")
		notificationUIScale.Name = "NotificationUIScale"
		notificationUIScale.Parent = notification
		notificationUIScale.Scale = 0

		local notificationInformation = Instance.new("Frame")
		notificationInformation.Name = "NotificationInformation"
		notificationInformation.AutomaticSize = Enum.AutomaticSize.Y
		notificationInformation.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		notificationInformation.BackgroundTransparency = 1
		notificationInformation.BorderColor3 = Color3.fromRGB(0, 0, 0)
		notificationInformation.BorderSizePixel = 0
		notificationInformation.Size = UDim2.fromScale(1, 1)

		local notificationTitle = Instance.new("TextLabel")
		notificationTitle.Name = "NotificationTitle"
		notificationTitle.FontFace = Font.new(
			assets.interFont,
			Enum.FontWeight.SemiBold,
			Enum.FontStyle.Normal
		)
		notificationTitle.RichText = true
		notificationTitle.Text = Settings.Title
		notificationTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
		notificationTitle.TextSize = 13
		notificationTitle.TextTransparency = 0.2
		notificationTitle.TextTruncate = Enum.TextTruncate.SplitWord
		notificationTitle.TextXAlignment = Enum.TextXAlignment.Left
		notificationTitle.TextYAlignment = Enum.TextYAlignment.Top
		notificationTitle.AutomaticSize = Enum.AutomaticSize.XY
		notificationTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		notificationTitle.BackgroundTransparency = 1
		notificationTitle.BorderColor3 = Color3.fromRGB(0, 0, 0)
		notificationTitle.BorderSizePixel = 0
		notificationTitle.Size = UDim2.new(1, -12, 0, 0)

		local notificationTitleUIPadding = Instance.new("UIPadding")
		notificationTitleUIPadding.Name = "NotificationTitleUIPadding"
		notificationTitleUIPadding.PaddingRight = UDim.new(0, 25)
		notificationTitleUIPadding.Parent = notificationTitle

		notificationTitle.Parent = notificationInformation

		local notificationDescription = Instance.new("TextLabel")
		notificationDescription.Name = "NotificationDescription"
		notificationDescription.FontFace = Font.new(
			assets.interFont,
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		)
		notificationDescription.Text = tostring(Settings.Description or Settings.Content or "")
		notificationDescription.TextColor3 = Color3.fromRGB(255, 255, 255)
		notificationDescription.TextSize = 11
		notificationDescription.TextTransparency = 0.5
		notificationDescription.TextWrapped = true
		notificationDescription.RichText = true
		notificationDescription.TextXAlignment = Enum.TextXAlignment.Left
		notificationDescription.TextYAlignment = Enum.TextYAlignment.Top
		notificationDescription.AutomaticSize = Enum.AutomaticSize.XY
		notificationDescription.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		notificationDescription.BackgroundTransparency = 1
		notificationDescription.BorderColor3 = Color3.fromRGB(0, 0, 0)
		notificationDescription.BorderSizePixel = 0
		notificationDescription.Size = UDim2.new(1, -12, 0, 0)

		local notificationDescriptionUIPadding = Instance.new("UIPadding")
		notificationDescriptionUIPadding.Name = "NotificationDescriptionUIPadding"
		notificationDescriptionUIPadding.PaddingRight = UDim.new(0, 25)
		notificationDescriptionUIPadding.PaddingTop = UDim.new(0, 17)
		notificationDescriptionUIPadding.Parent = notificationDescription

		notificationDescription.Parent = notificationInformation

		local notificationUIPadding = Instance.new("UIPadding")
		notificationUIPadding.Name = "NotificationUIPadding"
		notificationUIPadding.PaddingBottom = UDim.new(0, 12)
		notificationUIPadding.PaddingLeft = UDim.new(0, 10)
		notificationUIPadding.PaddingRight = UDim.new(0, 10)
		notificationUIPadding.PaddingTop = UDim.new(0, 10)
		notificationUIPadding.Parent = notificationInformation

		notificationInformation.Parent = notification

		local notificationControls = Instance.new("Frame")
		notificationControls.Name = "NotificationControls"
		notificationControls.AutomaticSize = Enum.AutomaticSize.Y
		notificationControls.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		notificationControls.BackgroundTransparency = 1
		notificationControls.BorderColor3 = Color3.fromRGB(0, 0, 0)
		notificationControls.BorderSizePixel = 0
		notificationControls.Size = UDim2.fromScale(1, 1)

		local interactable = Instance.new("TextButton")
		interactable.Name = "Interactable"
		interactable.FontFace = Font.new(assets.interFont)
		interactable.Text = "✓"
		interactable.TextColor3 = Color3.fromRGB(255, 255, 255)
		interactable.TextSize = 17
		interactable.TextTransparency = 0.2
		interactable.AnchorPoint = Vector2.new(1, 0.5)
		interactable.AutomaticSize = Enum.AutomaticSize.XY
		interactable.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		interactable.BackgroundTransparency = 1
		interactable.BorderColor3 = Color3.fromRGB(0, 0, 0)
		interactable.BorderSizePixel = 0
		interactable.LayoutOrder = 1
		interactable.Position = UDim2.fromScale(1, 0.5)
		interactable.Parent = notificationControls

		local uIPadding = Instance.new("UIPadding")
		uIPadding.Name = "UIPadding"
		uIPadding.PaddingBottom = UDim.new(0, 6)
		uIPadding.PaddingRight = UDim.new(0, 13)
		uIPadding.PaddingTop = UDim.new(0, 6)
		uIPadding.Parent = notificationControls

		notificationControls.Parent = notification

		local tweens = {
			In = Tween(notificationUIScale, TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Scale = Settings.Scale or 1
			}),
			Out = Tween(notificationUIScale, TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Scale = 0
			}),
		}

		local styles = {
			None = function() interactable:Destroy() end,
			Confirm = function() interactable.Text = "✓" end,
			Cancel = function() interactable.Text = "✗" end
		}

		local style = styles[Settings.Style] or function() interactable:Destroy() end
		style()

		if interactable then
			interactable.MouseButton1Click:Connect(UIThread.callback(function()
				NotificationFunctions:Cancel()
				if Settings.Callback then
					task.spawn(Settings.Callback)
				end
			end))
		end

		local AnimateNotification = task.spawn(function()
			tweens.In:Play()

			Settings.Lifetime = Settings.Lifetime or 3

			if Settings.Lifetime ~= 0 then
				task.wait(Settings.Lifetime)

				local out = tweens.Out
				out:Play()
				out.Completed:Wait()
				notification:Destroy()
			end
		end)

		function NotificationFunctions:UpdateTitle(New)
			notificationTitle.Text = New
		end

		function NotificationFunctions:UpdateDescription(New)
			notificationDescription.Text = New
		end

		function NotificationFunctions:Resize(X)
			local targ = X or 250
			notification.Size = UDim2.fromOffset(targ, 0)
		end

		function NotificationFunctions:Cancel()
			task.cancel(AnimateNotification)

			local out = tweens.Out
			out:Play()
			out.Completed:Wait()
			notification:Destroy()
		end

		return NotificationFunctions
	end

	function WindowFunctions:Dialog(Settings)
		local DialogFunctions = {}

		local dialogCanvas = Instance.new("CanvasGroup")
		dialogCanvas.Name = "DialogCanvas"
		dialogCanvas.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		dialogCanvas.BackgroundTransparency = 1
		dialogCanvas.BorderColor3 = Color3.fromRGB(0, 0, 0)
		dialogCanvas.BorderSizePixel = 0
		dialogCanvas.Size = UDim2.fromScale(1, 1)
		dialogCanvas.GroupTransparency = 1
		dialogCanvas.Parent = base

		local dialog = Instance.new("Frame")
		dialog.Name = "Dialog"
		dialog.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		dialog.BackgroundTransparency = 0.5
		dialog.BorderColor3 = Color3.fromRGB(0, 0, 0)
		dialog.BorderSizePixel = 0
		dialog.Size = UDim2.fromScale(1, 1)

		local dialogUICorner = Instance.new("UICorner")
		dialogUICorner.Name = "BaseUICorner"
		dialogUICorner.CornerRadius = UDim.new(0, 10)
		dialogUICorner.Parent = dialog

		local prompt = Instance.new("Frame")
		prompt.Name = "Prompt"
		prompt.AnchorPoint = Vector2.new(0.5, 0.5)
		prompt.AutomaticSize = Enum.AutomaticSize.Y
		prompt.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
		prompt.BorderColor3 = Color3.fromRGB(0, 0, 0)
		prompt.BorderSizePixel = 0
		prompt.Position = UDim2.fromScale(0.5, 0.5)
		prompt.Size = UDim2.fromOffset(280, 0)

		local promptUIScale = Instance.new("UIScale")
		promptUIScale.Name = "BaseUIScale"
		promptUIScale.Parent = prompt
		promptUIScale.Scale = 0.95

		local globalSettingsUIStroke = Instance.new("UIStroke")
		globalSettingsUIStroke.Name = "GlobalSettingsUIStroke"
		globalSettingsUIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		globalSettingsUIStroke.Color = Color3.fromRGB(255, 255, 255)
		globalSettingsUIStroke.Transparency = 0.9
		globalSettingsUIStroke.Parent = prompt

		local globalSettingsUICorner = Instance.new("UICorner")
		globalSettingsUICorner.Name = "GlobalSettingsUICorner"
		globalSettingsUICorner.CornerRadius = UDim.new(0, 10)
		globalSettingsUICorner.Parent = prompt

		local globalSettingsUIPadding = Instance.new("UIPadding")
		globalSettingsUIPadding.Name = "GlobalSettingsUIPadding"
		globalSettingsUIPadding.PaddingBottom = UDim.new(0, 20)
		globalSettingsUIPadding.PaddingLeft = UDim.new(0, 20)
		globalSettingsUIPadding.PaddingRight = UDim.new(0, 20)
		globalSettingsUIPadding.PaddingTop = UDim.new(0, 20)
		globalSettingsUIPadding.Parent = prompt

		local paragraph = Instance.new("Frame")
		paragraph.Name = "Paragraph"
		paragraph.AutomaticSize = Enum.AutomaticSize.Y
		paragraph.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		paragraph.BackgroundTransparency = 1
		paragraph.BorderColor3 = Color3.fromRGB(0, 0, 0)
		paragraph.BorderSizePixel = 0
		paragraph.Size = UDim2.new(1, 0, 0, 38)

		local paragraphHeader = Instance.new("TextLabel")
		paragraphHeader.Name = "ParagraphHeader"
		paragraphHeader.FontFace = Font.new(
			assets.interFont,
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		)
		paragraphHeader.RichText = true
		paragraphHeader.Text = Settings.Title
		paragraphHeader.TextColor3 = Color3.fromRGB(255, 255, 255)
		paragraphHeader.TextSize = 18
		paragraphHeader.TextTransparency = 0.4
		paragraphHeader.TextWrapped = true
		paragraphHeader.AutomaticSize = Enum.AutomaticSize.Y
		paragraphHeader.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		paragraphHeader.BackgroundTransparency = 1
		paragraphHeader.BorderColor3 = Color3.fromRGB(0, 0, 0)
		paragraphHeader.BorderSizePixel = 0
		paragraphHeader.Size = UDim2.fromScale(1, 0)
		paragraphHeader.Parent = paragraph

		local uIListLayout = Instance.new("UIListLayout")
		uIListLayout.Name = "UIListLayout"
		uIListLayout.Padding = UDim.new(0, 15)
		uIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		uIListLayout.Parent = paragraph

		local paragraphBody = Instance.new("TextLabel")
		paragraphBody.Name = "ParagraphBody"
		paragraphBody.FontFace = Font.new(assets.interFont)
		paragraphBody.RichText = true
		paragraphBody.Text = Settings.Description
		paragraphBody.TextColor3 = Color3.fromRGB(255, 255, 255)
		paragraphBody.TextSize = 14
		paragraphBody.TextTransparency = 0.5
		paragraphBody.TextWrapped = true
		paragraphBody.AutomaticSize = Enum.AutomaticSize.Y
		paragraphBody.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		paragraphBody.BackgroundTransparency = 1
		paragraphBody.BorderColor3 = Color3.fromRGB(0, 0, 0)
		paragraphBody.BorderSizePixel = 0
		paragraphBody.LayoutOrder = 1
		paragraphBody.Size = UDim2.fromScale(1, 0)
		paragraphBody.Parent = paragraph

		paragraph.Parent = prompt

		local interactions = Instance.new("Frame")
		interactions.Name = "Interactions"
		interactions.AutomaticSize = Enum.AutomaticSize.Y
		interactions.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		interactions.BackgroundTransparency = 1
		interactions.BorderColor3 = Color3.fromRGB(0, 0, 0)
		interactions.BorderSizePixel = 0
		interactions.LayoutOrder = 1
		interactions.Size = UDim2.fromScale(1, 0)

		local uIListLayout1 = Instance.new("UIListLayout")
		uIListLayout1.Name = "UIListLayout"
		uIListLayout1.Padding = UDim.new(0, 10)
		uIListLayout1.SortOrder = Enum.SortOrder.LayoutOrder
		uIListLayout1.Parent = interactions

		local uIPadding = Instance.new("UIPadding")
		uIPadding.Name = "UIPadding"
		uIPadding.PaddingTop = UDim.new(0, 20)
		uIPadding.Parent = interactions

		interactions.Parent = prompt

		local uIListLayout2 = Instance.new("UIListLayout")
		uIListLayout2.Name = "UIListLayout"
		uIListLayout2.SortOrder = Enum.SortOrder.LayoutOrder
		uIListLayout2.Parent = prompt

		prompt.Parent = dialog
		ThemeEditor.bind(appearance, prompt, "panel")
		ThemeEditor.bind(appearance, globalSettingsUIStroke, "line")

		dialog.Parent = dialogCanvas

		local canvasIn = Tween(dialogCanvas, TweenInfo.new(0.1, Enum.EasingStyle.Sine), { GroupTransparency = 0 })
		local canvasOut = Tween(dialogCanvas, TweenInfo.new(0.1, Enum.EasingStyle.Sine), { GroupTransparency = 1 })

		local scaleIn = Tween(promptUIScale, TweenInfo.new(0.1, Enum.EasingStyle.Sine), { Scale = 1 })
		local scaleOut = Tween(promptUIScale, TweenInfo.new(0.1, Enum.EasingStyle.Sine), { Scale = 0.95 })

		local function dialogIn()
			canvasIn:Play()
			scaleIn:Play()
			canvasIn.Completed:Wait()
			dialog.Parent = base
		end

		local function dialogOut()
			if not dialog.Parent then return end
			dialog.Parent = dialogCanvas
			canvasOut:Play()
			scaleOut:Play()
			canvasOut.Completed:Wait()
			dialogCanvas:Destroy()
		end

		for _, v in pairs(Settings.Buttons) do
			local button = Instance.new("TextButton")
			button.Name = "Button"
			button.FontFace = Font.new(assets.interFont)
			button.Text = v.Name
			button.TextColor3 = Color3.fromRGB(255, 255, 255)
			button.TextSize = 15
			button.TextTransparency = 0.5
			button.TextTruncate = Enum.TextTruncate.AtEnd
			button.AutoButtonColor = false
			button.AutomaticSize = Enum.AutomaticSize.Y
			button.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
			button.BorderColor3 = Color3.fromRGB(0, 0, 0)
			button.BorderSizePixel = 0
			button.Size = UDim2.fromScale(1, 0)

			local uIPadding1 = Instance.new("UIPadding")
			uIPadding1.Name = "UIPadding"
			uIPadding1.PaddingBottom = UDim.new(0, 9)
			uIPadding1.PaddingLeft = UDim.new(0, 10)
			uIPadding1.PaddingRight = UDim.new(0, 10)
			uIPadding1.PaddingTop = UDim.new(0, 9)
			uIPadding1.Parent = button

			local baseUICorner1 = Instance.new("UICorner")
			baseUICorner1.Name = "BaseUICorner"
			baseUICorner1.CornerRadius = UDim.new(0, 10)
			baseUICorner1.Parent = button

			button.Parent = interactions

			local TweenSettings = {
				DefaultTransparency = 0,
				DefaultTransparency2 = 0.5,
				HoverTransparency = 0.3,
				HoverTransparency2 = 0.6,

				EasingStyle = Enum.EasingStyle.Sine
			}

			local function ChangeState(State)
				if State == "Idle" then
					Tween(button, TweenInfo.new(0.2, TweenSettings.EasingStyle), {
						BackgroundTransparency = TweenSettings.DefaultTransparency,
						TextTransparency = TweenSettings.DefaultTransparency2
					}):Play()
				elseif State == "Hover" then
					Tween(button, TweenInfo.new(0.2, TweenSettings.EasingStyle), {
						BackgroundTransparency = TweenSettings.HoverTransparency,
						TextTransparency = TweenSettings.HoverTransparency2
					}):Play()
				end
			end

			button.MouseButton1Click:Connect(UIThread.callback(function()
				if dialogCanvas.GroupTransparency ~= 0 then return end
				if v.Callback then
					v.Callback()
				end

				dialogOut()
			end))

			button.MouseEnter:Connect(UIThread.callback(function()
				ChangeState("Hover")
			end))
			button.MouseLeave:Connect(UIThread.callback(function()
				ChangeState("Idle")
			end))
		end

		dialogIn()

		function DialogFunctions:UpdateTitle(New)
			paragraphHeader.Text = New
		end
		function DialogFunctions:UpdateDescription(New)
			paragraphBody.Text = New
		end

		function DialogFunctions:Cancel()
			dialogOut()
		end

		return DialogFunctions
	end

	function WindowFunctions:SetNotificationsState(State)
		notifications.Visible = State
	end

	function WindowFunctions:GetNotificationsState(State)
		return notifications.Visible
	end

	function WindowFunctions:SetState(State)
		if windowState == State then return end
		windowState = State
		base.Visible = State
		local page = State and not appearance.resizing and appearance.activePage or nil
		ThemeEditor.bouncePage(appearance, page, true)
	end

	function WindowFunctions:GetState()
		return windowState
	end

	function WindowFunctions:GetCurrentTab()
		return currentTab.Text
	end

	function WindowFunctions:IsTabSelected(name)
		return windowState == true and currentTab.Text == tostring(name)
	end

	local onUnloadCallback

	function WindowFunctions:Unload()
		if appearance.draftSave then
			task.cancel(appearance.draftSave)
			appearance.draftSave = nil
			SaveGlobalUISettings()
		end
		if _keyTimerConn then
			_keyTimerConn:Disconnect()
			_keyTimerConn = nil
		end
		if onUnloadCallback then
			onUnloadCallback()
		end
		if _viewportConnection then
			_viewportConnection:Disconnect()
			_viewportConnection = nil
		end
		if compactGui then
			pcall(function() compactGui:Destroy() end)
			compactGui = nil
		end
		elumiaUI:Destroy()
		unloaded = true
	end

	function WindowFunctions.onUnloaded(callback)
		onUnloadCallback = callback
	end

	local function ToggleMenu()
		WindowFunctions:SetState(not WindowFunctions:GetState())
	end

	UserInputService.InputEnded:Connect(UIThread.callback(function(inp, gpe)
		if gpe then return end
		if inp.KeyCode == MenuKeybind then
			ToggleMenu()
		end
	end))

	minimize.MouseButton1Click:Connect(UIThread.callback(ToggleMenu))

	elumiasLogo.MouseButton1Click:Connect(UIThread.callback(ToggleMenu))
	exit.MouseButton1Click:Connect(UIThread.callback(function()
		WindowFunctions:Dialog({
			Title = Settings.Title,
			Description = "Are you sure you want to exit the menu? You will lose any unsaved configurations.",
			Buttons = {
				{
					Name = "Confirm",
					Callback = function()
						WindowFunctions:Unload()
					end,
				},
				{
					Name = "Cancel"
				}
			}
		})
	end))

	function WindowFunctions:SetKeybind(Keycode)
		MenuKeybind = Keycode
	end

	function WindowFunctions:SetAcrylicBlurState(State)
		acrylicBlur = State
		base.BackgroundTransparency = ThemeEditor.windowTransparency(theme, State)
		ThemeEditor.setAcrylic(appearance, State)
		if appearance.paintOverlay then appearance.paintOverlay() end
		UpdateOrientation(true)
	end

	function WindowFunctions:GetAcrylicBlurState()
		return acrylicBlur
	end

	function WindowFunctions:SetAcrylicTransparency(value)
		if value == nil then
			appearance.acrylicTransparency = nil
		else
			local n = tonumber(value)
			if n then
				appearance.acrylicTransparency = math.clamp(n, 0, 1)
			end
		end
		UpdateOrientation(true)
	end

	function WindowFunctions:GetAcrylicTransparency()
		return appearance.acrylicTransparency
	end

	local function _SetUserInfoState(State)
		elumiasLogo.Visible = true
		gameTitle.Text = Settings.Title or ""
		gameTitle.Visible = gameTitle.Text ~= ""
	end

	local showUserInfo
	if Settings.ShowUserInfo ~= nil then
		showUserInfo = Settings.ShowUserInfo
	else
		showUserInfo = true
	end

	_SetUserInfoState(showUserInfo)

	function WindowFunctions:SetUserInfoState(State)
		_SetUserInfoState(State)
	end
	function WindowFunctions:GetUserInfoState(State)
		return showUserInfo
	end

	function WindowFunctions:SetSize(Size)
		_windowBaseSize = Size
		base.Size = Size
		applyAutomaticScale()
		task.defer(clampWindowToViewport)
	end
	function WindowFunctions:GetSize(Size)
		return base.Size
	end

	function WindowFunctions:SetScale(Scale)
		_manualScale = true
		baseUIScale.Scale = Scale
		_appliedScale = Scale
		task.defer(clampWindowToViewport)
	end
	function WindowFunctions:GetScale()
		return _appliedScale
	end

	_isLoadingUISettings = true
	ThemeEditor.apply(appearance, theme)
	windowState = true
	LoadGlobalUISettings()
	_isLoadingUISettings = false
	applyAutomaticScale()
	ThemeEditor.addResizeGrip(appearance, base, getViewportSize, function(size, origin, scale)
		appearance.resizedSize = size
		_windowBaseSize = UDim2.fromOffset(size.X, size.Y)
		appearance.windowMoved = true
		base.Size = _windowBaseSize
		base.Position = UDim2.fromOffset(origin.X + size.X * scale / 2, origin.Y + size.Y * scale / 2)
	end, SaveGlobalUISettings)

	local _keyTimerConn = nil
	local _lastKeyExpiresAt = nil
	local _lastKeyTier = nil

	function WindowFunctions:SetKeyTimer(expiresAt, tier)
	_lastKeyExpiresAt = expiresAt
	_lastKeyTier = tier
	if _keyTimerConn then
		_keyTimerConn:Disconnect()
		_keyTimerConn = nil
	end

	local access = tier == "Premium" and "Premium" or "Free"
	local prefix = "Access: " .. access
	if expiresAt == nil or expiresAt == "" then
		keyTimerInfoLabel:UpdateName(prefix)
		return
	end

	local function parseCompact(value)
		if type(value) ~= "string" then
			return nil
		end

		local month, day, year, hour, minute =
			value:match("^(%d+)/(%d+)/(%d+)_(%d+):(%d+)$")

		if not month then
			return nil
		end

		year = tonumber(year)

		if year < 100 then
			year = 2000 + year
		end

		return os.time({
			year = year,
			month = tonumber(month),
			day = tonumber(day),
			hour = tonumber(hour),
			min = tonumber(minute),
			sec = 0
		})
	end

	local function parseISO(value)
		if type(value) ~= "string" then
			return nil
		end

		local year, month, day, hour, minute, second =
			value:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):([%d%.]+)")

		if not year then
			return nil
		end

		return os.time({
			year = tonumber(year),
			month = tonumber(month),
			day = tonumber(day),
			hour = tonumber(hour),
			min = tonumber(minute),
			sec = math.floor(tonumber(second))
		})
	end

	local expiry

	if type(expiresAt) == "number" then
		if expiresAt == 0
			or expiresAt == -1
			or expiresAt == math.huge
		then
			keyTimerInfoLabel:UpdateName(prefix)
			return
		end

		expiry = expiresAt
	elseif type(expiresAt) == "string" then
		expiry = parseCompact(expiresAt) or parseISO(expiresAt)
	end

	if not expiry then
		keyTimerInfoLabel:UpdateName("Key expiry unavailable")
		return
	end

	local function formatRemaining(seconds)
		seconds = math.floor(seconds)

		if seconds <= 0 then
			return "Key expired"
		end

		local days = math.floor(seconds / 86400)
		local hours = math.floor((seconds % 86400) / 3600)
		local minutes = math.floor((seconds % 3600) / 60)
		local secs = seconds % 60

		if days > 0 then
			return string.format("%s · %dd %dh left", prefix, days, hours)
		elseif hours > 0 then
			return string.format("%s · %dh %dm left", prefix, hours, minutes)
		else
			return string.format("%s · %dm %ds left", prefix, minutes, secs)
		end
	end


	local lastDisplayedSecond

	local function updateTimer()
		local remaining = expiry - os.time()
		local currentSecond = math.floor(remaining)

		if currentSecond ~= lastDisplayedSecond then
			lastDisplayedSecond = currentSecond
			keyTimerInfoLabel:UpdateName(formatRemaining(remaining))
		end

		if remaining <= 0 and _keyTimerConn then
			_keyTimerConn:Disconnect()
			_keyTimerConn = nil
		end
	end

	updateTimer()
	_keyTimerConn = RunService.Heartbeat:Connect(UIThread.callback(updateTimer))
	end
	function WindowFunctions:GetKeyTimer()
		return _lastKeyExpiresAt, _lastKeyTier
	end
	local ClassParser = {
		["Toggle"] = {
			Save = function(Flag, data)
				return {
					type = "Toggle",
					flag = Flag,
					state = data.State or false
				}
			end,
			Load = function(Flag, data)
				if ElumiaUI.Options[Flag] and type(data.state) == "boolean" then
					ElumiaUI.Options[Flag]:UpdateState(data.state)
				end
			end
		},
		["Slider"] = {
			Save = function(Flag, data)
				return {
					type = "Slider",
					flag = Flag,
					value = (data.Value and tostring(data.Value)) or false
				}
			end,
			Load = function(Flag, data)
				if ElumiaUI.Options[Flag] and data.value then
					ElumiaUI.Options[Flag]:UpdateValue(data.value)
				end
			end
		},
		["Input"] = {
			Save = function(Flag, data)
				return {
					type = "Input",
					flag = Flag,
					text = data.Text
				}
			end,
			Load = function(Flag, data)
				if ElumiaUI.Options[Flag] and data.text and type(data.text) == "string" then
					ElumiaUI.Options[Flag]:UpdateText(data.text)
				end
			end
		},
		["Keybind"] = {
			Save = function(Flag, data)
				return {
					type = "Keybind",
					flag = Flag,
					bind = (typeof(data.Bind) == "EnumItem" and data.Bind.Name) or nil
				}
			end,
			Load = function(Flag, data)
				if ElumiaUI.Options[Flag] and data.bind then
					ElumiaUI.Options[Flag]:Bind(Enum.KeyCode[data.bind])
				end
			end
		},
		["Dropdown"] = {
			Save = function(Flag, data)
				return {
					type = "Dropdown",
					flag = Flag,
					value = data.Value
				}
			end,
			Load = function(Flag, data)
				if ElumiaUI.Options[Flag] and data.value then
					ElumiaUI.Options[Flag]:UpdateSelection(data.value)
				end
			end
		},
		["Colorpicker"] = {
			Save = function(Flag, data)
				local function Color3ToHex(color)
					return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
				end

				return {
					type = "Colorpicker",
					flag = Flag,
					color = Color3ToHex(data.Color) or nil,
					alpha = data.Alpha
				}
			end,
			Load = function(Flag, data)
				local function HexToColor3(hex)
					local r = tonumber(hex:sub(2, 3), 16) / 255
					local g = tonumber(hex:sub(4, 5), 16) / 255
					local b = tonumber(hex:sub(6, 7), 16) / 255
					return Color3.new(r, g, b)
				end

				if ElumiaUI.Options[Flag] and data.color then
					ElumiaUI.Options[Flag]:SetColor(HexToColor3(data.color))
					if data.alpha then
						ElumiaUI.Options[Flag]:SetAlpha(data.alpha)
					end
				end
			end
		}
	}

	local function BuildFolderTree()
		if isStudio or not (isfolder and makefolder) then return "Config system unavailable." end

		local paths = {
			ElumiaUI.Folder,
			ElumiaUI.Folder .. "/settings"
		}

		for i = 1, #paths do
			local str = paths[i]
			if not isfolder(str) then
				makefolder(str)
			end
		end
	end


	function ElumiaUI:LoadAutoLoadConfig()
		if isStudio or not (isfile and readfile) then return "Config system unavailable." end

		if isfile(ElumiaUI.Folder .. "/settings/autoload.txt") then
			local name = readfile(ElumiaUI.Folder .. "/settings/autoload.txt")

			local suc, err = ElumiaUI:LoadConfig(name)
			if not suc then
				WindowFunctions:Notify({
					Title = "Interface",
					Description = "Error loading autoload config: " .. err
				})
			end

			WindowFunctions:Notify({
				Title = "Interface",
				Description = string.format("Autoloaded config: %q", name),
			})
		end
	end

	function ElumiaUI:SetFolder(Folder)
		if isStudio then return "Config system unavailable." end

		ElumiaUI.Folder = Folder;
		BuildFolderTree()
	end

	function ElumiaUI:SaveConfig(Path)
		if isStudio or not writefile then return "Config system unavailable." end

		if (not Path) then
			return false, "Please select a config file."
		end

		local fullPath = ElumiaUI.Folder .. "/settings/" .. Path .. ".json"

		local data = {
			objects = {}
		}

		local preserved = {}
		if type(self.PreserveConfigFlag) == "function" and isfile and readfile and isfile(fullPath) then
			local ok, previous = pcall(function()
				return HttpService:JSONDecode(readfile(fullPath))
			end)
			if ok and type(previous) == "table" and type(previous.objects) == "table" then
				for _, option in pairs(previous.objects) do
					if type(option) == "table" and type(option.flag) == "string" and self.PreserveConfigFlag(option.flag) then
						preserved[option.flag] = option
					end
				end
			end
		end

		for flag, option in next, ElumiaUI.Options do
			if not ClassParser[option.Class] then continue end
			if option.IgnoreConfig or ThemeEditor.isGlobalFlag(flag) then continue end

			table.insert(data.objects, preserved[flag] or ClassParser[option.Class].Save(flag, option))
		end

		local success, encoded = pcall(HttpService.JSONEncode, HttpService, data)
		if not success then
			return false, "Unable to encode into JSON data"
		end

		writefile(fullPath, encoded)
		return true
	end

	function ElumiaUI:LoadConfig(Path, checkpoint)
		if isStudio or not (isfile and readfile) then return "Config system unavailable." end

		if (not Path) then
			return false, "Please select a config file."
		end

		local file = ElumiaUI.Folder .. "/settings/" .. Path .. ".json"
		if not isfile(file) then return false, "Invalid file" end

		local success, decoded = pcall(HttpService.JSONDecode, HttpService, readfile(file))
		if not success then return false, "Unable to decode JSON data." end

		for _, option in next, decoded.objects do
			if ClassParser[option.type] and not ThemeEditor.isGlobalFlag(option.flag) then
				if type(checkpoint) == "function" then
					checkpoint()
					local ok, err = pcall(ClassParser[option.type].Load, option.flag, option)
					if not ok then warn("ElumiaUI config:", option.flag, err) end
				else
					task.spawn(function()
						ClassParser[option.type].Load(option.flag, option)
					end)
				end
			end
		end

		return true
	end

	function ElumiaUI:RefreshConfigList()
		if isStudio or not (isfolder and listfiles) then return "Config system unavailable." end

		local list = (isfolder(ElumiaUI.Folder) and isfolder(ElumiaUI.Folder .. "/settings")) and listfiles(ElumiaUI.Folder .. "/settings") or {}

		local out = {}
		for i = 1, #list do
			local file = list[i]
			if file:sub(-5) == ".json" then
				local pos = file:find(".json", 1, true)
				local start = pos

				local char = file:sub(pos, pos)
				while char ~= "/" and char ~= "\\" and char ~= "" do
					pos = pos - 1
					char = file:sub(pos, pos)
				end

				if char == "/" or char == "\\" then
					local name = file:sub(pos + 1, start - 1)
					if name ~= "options" then
						table.insert(out, name)
					end
				end
			end
		end

		return out
	end

	elumiaUI.Enabled = false

	local assetList = {}
	for _, assetId in pairs(assets) do
		table.insert(assetList, assetId)
	end

	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync(assetList) end)
	end)
	elumiaUI.Enabled = true

	(function()
		compactGui = Instance.new("ScreenGui")
		compactGui.Name = "ElumiaUIOverlay"
		if ownerAttribute then
			pcall(function() compactGui:SetAttribute(ownerAttribute, true) end)
		end
		compactGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		compactGui.ResetOnSpawn = false
		compactGui.DisplayOrder = 2147483647
		pcall(function() compactGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling end)

		local guiParent = elumiaUI.Parent
		if not guiParent then
			pcall(function() guiParent = game:GetService("CoreGui") end)
		end
		compactGui.Parent = guiParent
		elumiaUI.Destroying:Connect(UIThread.callback(function()
			if compactGui then compactGui:Destroy() end
		end))

		local circleToggle = Instance.new("ImageButton")
		circleToggle.Name = "CircleToggle"
		circleToggle.Active = true
		circleToggle.AutoButtonColor = false
		circleToggle.BackgroundColor3 = theme.base
		circleToggle.BackgroundTransparency = 0
		circleToggle.BorderSizePixel = 0
		circleToggle.Position = UDim2.fromOffset(14, 64)
		circleToggle.Size = UDim2.fromOffset(52, 52)
		circleToggle.Image = ""
		circleToggle.ImageTransparency = 1
		circleToggle.ZIndex = 10020
		circleToggle.Parent = compactGui

		local circleCorner = Instance.new("UICorner")
		circleCorner.CornerRadius = UDim.new(1, 0)
		circleCorner.Parent = circleToggle

		local circleIcon = Instance.new("ImageLabel")
		circleIcon.Name = "HubIcon"
		circleIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		circleIcon.Position = UDim2.fromScale(0.5, 0.5)
		circleIcon.Size = UDim2.fromScale(0.77, 0.77)
		circleIcon.BackgroundTransparency = 1
		circleIcon.ScaleType = Enum.ScaleType.Crop
		circleIcon.Image = appearance.iconAsset or ThemeEditor.defaultIcon
		circleIcon.Visible = false
		circleIcon.ZIndex = circleToggle.ZIndex + 1
		circleIcon.Parent = circleToggle
		appearance.minimizedIcon = circleIcon
		circleCorner:Clone().Parent = circleIcon

		local circleLabel = Instance.new("TextLabel")
		circleLabel.Name = "HubLabel"
		circleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		circleLabel.Position = UDim2.fromScale(0.5, 0.5)
		circleLabel.Size = UDim2.fromScale(0.92, 0.92)
		circleLabel.BackgroundTransparency = 1
		circleLabel.Font = Enum.Font.GothamBold
		circleLabel.Text = "Elumias"
		circleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		circleLabel.TextSize = 11
		circleLabel.ZIndex = circleToggle.ZIndex + 2
		circleLabel.Parent = circleToggle

		local circleStroke = Instance.new("UIStroke")
		circleStroke.Name = "CircleStroke"
		circleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		circleStroke.Color = ThemeEditor.white
		circleStroke.Thickness = 2
		circleStroke.Transparency = 0.14
		circleStroke.Parent = circleToggle
		local ring = Instance.new("UIGradient")
		ring.Rotation = 35
		ring.Parent = circleStroke

		local circleShadow = Instance.new("ImageLabel")
		circleShadow.Name = "Shadow"
		circleShadow.BackgroundTransparency = 1
		circleShadow.Position = UDim2.new(0, -12, 0, -12)
		circleShadow.Size = UDim2.new(1, 24, 1, 24)
		circleShadow.Image = "rbxassetid://6014261993"
		circleShadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
		circleShadow.ImageTransparency = 0.42
		circleShadow.ScaleType = Enum.ScaleType.Slice
		circleShadow.SliceCenter = Rect.new(49, 49, 450, 450)
		circleShadow.ZIndex = circleToggle.ZIndex - 1
		circleShadow.Parent = circleToggle

		local function bindOverlayDrag(widget, key, callback)
			local saved = appearance.overlayPositions[key]
			if saved then widget.Position = UDim2.fromOffset(saved.x, saved.y) end
			return ThemeEditor.dragOverlay(compactGui, widget, function(x, y)
				appearance.overlayPositions[key] = {x = x, y = y}
				SaveGlobalUISettings()
			end, callback)
		end

		WindowFunctions._ClampCircleToggle = bindOverlayDrag(circleToggle, "circle", ToggleMenu)
		circleToggle.MouseEnter:Connect(UIThread.callback(function()
			ThemeEditor.animate(appearance, circleStroke, TweenInfo.new(0.13), {Thickness = 3, Transparency = 0})
			ThemeEditor.animate(appearance, circleIcon, TweenInfo.new(0.13), {Size = UDim2.fromScale(0.83, 0.83)})
		end))
		circleToggle.MouseLeave:Connect(UIThread.callback(function()
			ThemeEditor.animate(appearance, circleStroke, TweenInfo.new(0.13), {Thickness = 2, Transparency = 0.14})
			ThemeEditor.animate(appearance, circleIcon, TweenInfo.new(0.13), {Size = UDim2.fromScale(0.77, 0.77)})
		end))
		WindowFunctions.LogoToggleButton = circleToggle
		local function syncCircleVisibility()
			circleToggle.Visible = not (base and base.Visible)
		end
		syncCircleVisibility()
		if base then
			base:GetPropertyChangedSignal("Visible"):Connect(UIThread.callback(syncCircleVisibility))
		end

		local compactBar = ThemeEditor.frame(compactGui, "Watermark", 9)
		compactBar.Position = UDim2.fromOffset(14, 12)
		compactBar.Size = UDim2.new(1, -28, 0, 36)
		local widthLimit = Instance.new("UISizeConstraint")
		widthLimit.MaxSize = Vector2.new(270, 36)
		widthLimit.Parent = compactBar
		bindOverlayDrag(compactBar, "watermark")
		local border = Instance.new("UIStroke")
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Parent = compactBar
		local watermarkIcon = circleIcon:Clone()
		watermarkIcon.Position = UDim2.new(0, 18, 0.5, 0)
		watermarkIcon.Size = UDim2.fromOffset(24, 24)
		watermarkIcon.Parent = compactBar
		appearance.watermarkIcon = watermarkIcon

		local function label(text, left, width, bold)
			local item = Instance.new("TextLabel")
			item.BackgroundTransparency = 1
			item.Position = UDim2.fromOffset(left, 0)
			item.Size = width
			item.Text = text
			item.FontFace = Font.new(assets.interFont, bold and Enum.FontWeight.Bold or Enum.FontWeight.Medium, Enum.FontStyle.Normal)
			item.TextSize = bold and 14 or 12
			item.TextXAlignment = Enum.TextXAlignment.Left
			item.TextTruncate = Enum.TextTruncate.AtEnd
			item.Parent = compactBar
			return item
		end

		local brand = label("Elumia", 38, UDim2.fromOffset(58, 36), true)
		local stats = label("-- FPS  ·  -- ms", 104, UDim2.new(1, -112, 0, 36), false)
		local separator = ThemeEditor.frame(compactBar, "Divider", 1)
		separator.Position = UDim2.fromOffset(96, 9)
		separator.Size = UDim2.fromOffset(1, 18)

		appearance.paintOverlay = function()
			local palette = appearance.palette
			local blends = theme.gradients ~= false
			circleToggle.BackgroundColor3 = palette.sidebar
			circleStroke.Color = blends and ThemeEditor.white or palette.accent
			ring.Color = ColorSequence.new(palette.accent, palette.accentEnd)
			ring.Enabled = blends
			compactBar.BackgroundColor3 = palette.sidebar
			compactBar.BackgroundTransparency = acrylicBlur and 0.23 or 0.06
			border.Color = palette.accent
			border.Transparency = 0.52
			separator.BackgroundColor3 = palette.line
			brand.TextColor3 = palette.ink
			stats.TextColor3 = palette.ink:Lerp(palette.sidebar, 0.25)
		end

		local sample
		appearance.showWatermark = function()
			compactBar.Visible = appearance.watermark == true
			if sample then
				sample:Disconnect()
				sample = nil
			end
			if not compactBar.Visible then return end
			local frames, elapsed = 0, 0
			sample = RunService.RenderStepped:Connect(UIThread.callback(function(deltaTime)
				frames += 1
				elapsed += deltaTime
				if elapsed < 0.5 then return end
				local fps = math.round(frames / elapsed)
				local ok, ping = pcall(LocalPlayer.GetNetworkPing, LocalPlayer)
				local latency = ok and type(ping) == "number" and tostring(math.round(ping * 1000)) or "--"
				local time = DateTime.now():FormatLocalTime("HH:mm", "en-us")
				stats.Text = string.format("%d FPS  ·  %s ms  ·  %s", fps, latency, time)
				frames, elapsed = 0, 0
			end))
		end
		compactGui.Destroying:Connect(UIThread.callback(function()
			if sample then sample:Disconnect() end
		end))
		appearance.paintOverlay()
		appearance.showWatermark()

		WindowFunctions.CompactTopbarGui = compactGui
		WindowFunctions.LogoToggleGui = compactGui
	end)()

	local camera = Workspace and Workspace.CurrentCamera
	if camera then
		_viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(UIThread.callback(function()
			applyAutomaticScale()
			task.defer(clampWindowToViewport)
		end))
	end

	return WindowFunctions
end

-- ============================================================================
-- ELUMIA COMPATIBILITY ADAPTER (CreateWindow / Notify / BuildApp)
-- ============================================================================
function ElumiaUI:Notify(opts)
	local w = self._ActiveWindow
	if w and type(w.Notify) == "function" then
		return w:Notify({
			Title = tostring((opts and opts.Title) or "Elumia"),
			Description = tostring((opts and (opts.Description or opts.Content)) or ""),
			Duration = tonumber(opts and opts.Duration) or 4,
		})
	end
end

function ElumiaUI:CreateWindow(opts)
	opts = type(opts) == "table" and opts or {}
	local rawWin = ElumiaUI:Window({
		Title = tostring(opts.Title or ("Anime Adventures • " .. tostring(opts.Subtitle or "v7.3.2"))),
		Subtitle = tostring(opts.Subtitle or "v7.3.1"),
		Size = opts.Size or UDim2.fromOffset(768, 500),
		DragStyle = 2,
		DisabledWindowControls = {},
		ShowUserInfo = true,
		Keybind = opts.ToggleKey or Enum.KeyCode.RightShift,
		AcrylicBlur = true,
		DisableAutoExecute = true,
		DisableAutoRejoin = true,
		OwnerAttribute = "AA_Test_Owner",
	})
	ElumiaUI._ActiveWindow = rawWin

	local currentTabGroup = nil
	local function ensureTabGroup()
		if not currentTabGroup then
			currentTabGroup = rawWin:TabGroup()
		end
		return currentTabGroup
	end

	local function makeSectionWrapper(rawSection, defaultSide)
		local sec = {
			_raw = rawSection,
			Frame = nil,
		}
		pcall(function()
			sec.Frame = Instance.new("Frame")
			sec.Frame.Visible = true
		end)

		local function makeControlWrapper(rawCtrl, kind)
			local ctrl = { _raw = rawCtrl }
			function ctrl:SetVisible(v)
				if rawCtrl and type(rawCtrl.SetVisible) == "function" then
					pcall(rawCtrl.SetVisible, rawCtrl, v == true)
				elseif rawCtrl and type(rawCtrl.SetVisibility) == "function" then
					pcall(rawCtrl.SetVisibility, rawCtrl, v == true)
				end
			end
			function ctrl:CreateAddon()
				if rawCtrl and type(rawCtrl.CreateAddon) == "function" then
					return rawCtrl:CreateAddon()
				end
				return nil
			end
			if kind == "Toggle" then
				function ctrl:Set(v)
					if rawCtrl and type(rawCtrl.UpdateState) == "function" then pcall(rawCtrl.UpdateState, rawCtrl, v == true) end
				end
				ctrl.SetValue = ctrl.Set
			elseif kind == "Slider" then
				function ctrl:Set(v)
					if rawCtrl and type(rawCtrl.UpdateValue) == "function" then pcall(rawCtrl.UpdateValue, rawCtrl, tonumber(v) or 0) end
				end
				ctrl.SetValue = ctrl.Set
			elseif kind == "Dropdown" then
				function ctrl:Set(v)
					if rawCtrl and type(rawCtrl.UpdateSelection) == "function" then pcall(rawCtrl.UpdateSelection, rawCtrl, v) end
				end
				ctrl.SetValue = ctrl.Set
				function ctrl:SetValues(list, newDefault)
					if type(list) ~= "table" then return end
					local normalized = {}
					for _, item in ipairs(list) do
						if type(item) == "string" then
							table.insert(normalized, item)
						elseif type(item) == "table" then
							table.insert(normalized, tostring(item.Name or item.Title or item.Text or item.Label or item.Value or item[1] or ""))
						else
							table.insert(normalized, tostring(item))
						end
					end
					if rawCtrl and type(rawCtrl.ClearOptions) == "function" then pcall(rawCtrl.ClearOptions, rawCtrl) end
					if rawCtrl and type(rawCtrl.InsertOptions) == "function" then pcall(rawCtrl.InsertOptions, rawCtrl, normalized) end
					if newDefault ~= nil and rawCtrl and type(rawCtrl.UpdateSelection) == "function" then
						pcall(rawCtrl.UpdateSelection, rawCtrl, newDefault)
					end
				end
				ctrl.SetOptions = ctrl.SetValues
				ctrl.Refresh = ctrl.SetValues
			elseif kind == "Input" then
				function ctrl:Set(v)
					if rawCtrl and type(rawCtrl.UpdateText) == "function" then pcall(rawCtrl.UpdateText, rawCtrl, tostring(v or "")) end
				end
				ctrl.SetValue = ctrl.Set
				ctrl.SetText = ctrl.Set
			elseif kind == "Paragraph" then
				function ctrl:Set(title, body)
					if type(title) == "table" then
						local t = title.Title or title.Header
						local b = title.Content or title.Body
						if t ~= nil and rawCtrl and type(rawCtrl.UpdateHeader) == "function" then pcall(rawCtrl.UpdateHeader, rawCtrl, tostring(t)) end
						if b ~= nil and rawCtrl and type(rawCtrl.UpdateBody) == "function" then pcall(rawCtrl.UpdateBody, rawCtrl, tostring(b)) end
					elseif body ~= nil then
						if rawCtrl and type(rawCtrl.UpdateHeader) == "function" then pcall(rawCtrl.UpdateHeader, rawCtrl, tostring(title or "")) end
						if rawCtrl and type(rawCtrl.UpdateBody) == "function" then pcall(rawCtrl.UpdateBody, rawCtrl, tostring(body or "")) end
					elseif title ~= nil then
						if rawCtrl and type(rawCtrl.UpdateBody) == "function" then pcall(rawCtrl.UpdateBody, rawCtrl, tostring(title)) end
					end
				end
				function ctrl:SetTitle(t)
					if rawCtrl and type(rawCtrl.UpdateHeader) == "function" then pcall(rawCtrl.UpdateHeader, rawCtrl, tostring(t or "")) end
				end
				function ctrl:SetDesc(d)
					if rawCtrl and type(rawCtrl.UpdateBody) == "function" then pcall(rawCtrl.UpdateBody, rawCtrl, tostring(d or "")) end
				end
				ctrl.SetContent = ctrl.SetDesc
			end
			return ctrl
		end

		function sec:AddToggle(o)
			o = type(o) == "table" and o or {}
			local raw = rawSection:Toggle({
				Name = tostring(o.Title or o.Name or "Toggle"),
				Description = o.Description,
				Default = o.Default == true,
				IgnoreConfig = true,
				Callback = function(v)
					if type(o.Callback) == "function" then o.Callback(v == true) end
				end,
			})
			return makeControlWrapper(raw, "Toggle")
		end

		function sec:AddSlider(o)
			o = type(o) == "table" and o or {}
			local minV = tonumber(o.Min or o.Minimum) or 0
			local maxV = tonumber(o.Max or o.Maximum) or 100
			local inc = tonumber(o.Increment or o.Precision)
			local precision = 0
			if inc and inc < 1 and inc > 0 then
				precision = math.max(1, math.ceil(-math.log10(inc)))
			end
			local raw = rawSection:Slider({
				Name = tostring(o.Title or o.Name or "Slider"),
				Description = o.Description,
				Default = tonumber(o.Default) or minV,
				Minimum = minV,
				Maximum = maxV,
				Precision = precision,
				IgnoreConfig = true,
				Callback = function(v)
					if type(o.Callback) == "function" then o.Callback(tonumber(v) or minV) end
				end,
			})
			return makeControlWrapper(raw, "Slider")
		end

		function sec:AddDropdown(o)
			o = type(o) == "table" and o or {}
			local rawOptions = o.Options or o.Values or {}
			local options = {}
			for _, item in ipairs(rawOptions) do
				if type(item) == "string" then
					table.insert(options, item)
				elseif type(item) == "table" then
					table.insert(options, tostring(item.Name or item.Title or item.Text or item.Label or item.Value or item[1] or ""))
				else
					table.insert(options, tostring(item))
				end
			end
			local raw = rawSection:Dropdown({
				Name = tostring(o.Title or o.Name or "Dropdown"),
				Description = o.Description,
				Options = options,
				Default = o.Default,
				Multi = o.Multi == true,
				Search = o.Search == true,
				IgnoreConfig = true,
				Callback = function(v)
					if type(o.Callback) == "function" then o.Callback(v) end
				end,
			})
			return makeControlWrapper(raw, "Dropdown")
		end

		function sec:AddButton(o)
			o = type(o) == "table" and o or {}
			local raw = rawSection:Button({
				Name = tostring(o.Title or o.Name or "Button"),
				Description = o.Description,
				Callback = function()
					if type(o.Callback) == "function" then o.Callback() end
				end,
			})
			return makeControlWrapper(raw, "Button")
		end

		function sec:AddInput(o)
			o = type(o) == "table" and o or {}
			local raw = rawSection:Input({
				Name = tostring(o.Title or o.Name or "Input"),
				Description = o.Description,
				Default = tostring(o.Default or ""),
				Placeholder = tostring(o.Placeholder or ""),
				IgnoreConfig = true,
				Callback = function(v)
					if type(o.Callback) == "function" then o.Callback(tostring(v or "")) end
				end,
			})
			return makeControlWrapper(raw, "Input")
		end

		function sec:AddParagraph(o)
			o = type(o) == "table" and o or {}
			local raw = rawSection:Paragraph({
				Header = tostring(o.Title or o.Header or ""),
				Body = tostring(o.Content or o.Body or ""),
			})
			return makeControlWrapper(raw, "Paragraph")
		end

		return sec
	end

	local win = { _raw = rawWin }

	function win:AddTabCategory(_name)
		currentTabGroup = rawWin:TabGroup()
		return currentTabGroup
	end

	function win:AddTab(o)
		o = type(o) == "table" and o or {}
		local grp = ensureTabGroup()
		local rawTab = grp:Tab({
			Name = tostring(o.Title or o.Name or "Tab"),
			Image = o.Icon or "",
		})
		local tab = { _raw = rawTab }
		local function makeColumn(side)
			local col = {}
			function col:AddSection(so)
				so = type(so) == "table" and so or {}
				local headerText = tostring(so.Title or so.Name or "Section")
				local rawSec = rawTab:Section({
					Side = so.Side or side,
					Header = headerText,
				})
				if headerText ~= "" and rawSec and type(rawSec.Header) == "function" then
					pcall(rawSec.Header, rawSec, { Name = headerText })
				end
				return makeSectionWrapper(rawSec, side)
			end
			return col
		end
		function tab:AddSection(so)
			so = type(so) == "table" and so or {}
			local side = so.Side or "Left"
			local headerText = tostring(so.Title or so.Name or "Section")
			local rawSec = rawTab:Section({
				Side = side,
				Header = headerText,
			})
			if headerText ~= "" and rawSec and type(rawSec.Header) == "function" then
				pcall(rawSec.Header, rawSec, { Name = headerText })
			end
			return makeSectionWrapper(rawSec, side)
		end
		function tab:AddTwoColumns()
			return makeColumn("Left"), makeColumn("Right")
		end
		return tab
	end

	function win:GetSettingsTab()
		local rawTab = rawWin and rawWin._settingsTab
		if not rawTab then return nil end
		local tab = { _raw = rawTab }
		local function makeColumn(side)
			local col = {}
			function col:AddSection(so)
				so = type(so) == "table" and so or {}
				local headerText = tostring(so.Title or so.Name or "Section")
				local rawSec = rawTab:Section({
					Side = so.Side or side,
					Header = headerText,
				})
				if headerText ~= "" and rawSec and type(rawSec.Header) == "function" then
					pcall(rawSec.Header, rawSec, { Name = headerText })
				end
				return makeSectionWrapper(rawSec, side)
			end
			return col
		end
		function tab:AddSection(so)
			so = type(so) == "table" and so or {}
			local side = so.Side or "Right"
			local headerText = tostring(so.Title or so.Name or "Section")
			local rawSec = rawTab:Section({
				Side = side,
				Header = headerText,
			})
			if headerText ~= "" and rawSec and type(rawSec.Header) == "function" then
				pcall(rawSec.Header, rawSec, { Name = headerText })
			end
			return makeSectionWrapper(rawSec, side)
		end
		function tab:AddTwoColumns()
			return makeColumn("Left"), makeColumn("Right")
		end
		return tab
	end

	function win:GetSettingsMainSection()
		local rawSec = rawWin and rawWin._settingsMainSection
		if not rawSec then return nil end
		return makeSectionWrapper(rawSec, "Right")
	end

	function win:SetVisible(vis)
		if rawWin and type(rawWin.SetState) == "function" then
			rawWin:SetState(vis == true)
		end
	end

	function win:Notify(o)
		o = type(o) == "table" and o or {}
		if rawWin and type(rawWin.Notify) == "function" then
			return rawWin:Notify({
				Title = tostring(o.Title or "Elumia"),
				Description = tostring(o.Description or o.Content or ""),
				Duration = tonumber(o.Duration) or 4,
			})
		end
	end

	function win:Unload()
		if ElumiaUI._ActiveWindow == rawWin then
			ElumiaUI._ActiveWindow = nil
		end
		if rawWin and type(rawWin.Unload) == "function" then
			rawWin:Unload()
		end
	end

	return win
end

function ElumiaUI.BuildApp(ctx)
	local UI = ElumiaUI
	if type(ElumiaUI.SetFolder) == "function" then pcall(ElumiaUI.SetFolder, ElumiaUI, "ElumiasTest") end
	local Services = ctx.Services
	local Env = ctx.Env
	local Lifecycle = ctx.Lifecycle
	local Signals = ctx.Signals
	local GameEnv = ctx.GameEnv
	local GameCatalog = ctx.GameCatalog
	local Inventory = ctx.Inventory
	local State = ctx.State
	local ConfigStore = ctx.ConfigStore
	local WebhookService = ctx.WebhookService
	local ServerPartyService = ctx.ServerPartyService
	local MiscService = ctx.MiscService
	local SummonService = ctx.SummonService
	local LobbyService = ctx.LobbyService
	local SummerShopService = ctx.SummerShopService
	local LobbyUiRefs = ctx.LobbyUiRefs
	local AutoPlayVisuals = ctx.AutoPlayVisuals
	local MacroService = ctx.MacroService
	local AAAutoPlayRuntime = ctx.AutoPlayRuntime
	local MatchSession = ctx.MatchSession
	local AbilityController = ctx.AbilityController
	local SupportController = ctx.SupportController
	local MatchLifecycle = ctx.MatchLifecycle
	local destroyOwnedScreenGuis = ctx.destroyOwnedScreenGuis

	if type(destroyOwnedScreenGuis) == "function" then
		pcall(destroyOwnedScreenGuis)
	end

	local Window = UI:CreateWindow({
		Title = "Anime Adventures • " .. tostring(ctx.Version or "v7.3.2"),
		Subtitle = tostring(ctx.Version or "v7.0.0"),
		ToggleKey = (MiscService and MiscService.ToggleKeyName and Enum.KeyCode[MiscService.ToggleKeyName]) or Enum.KeyCode.RightShift,
	})

	if MiscService then
		MiscService.WindowVisibleCallback = function(vis)
			pcall(function() Window:SetVisible(vis == true) end)
		end
	end
	if AutoPlayVisuals then
		AutoPlayVisuals.WindowVisibleCallback = function(vis)
			pcall(function() Window:SetVisible(vis == true) end)
		end
	end

	-- ========================================================================
	-- 1. CATEGORY: COMBAT
	-- ========================================================================
	Window:AddTabCategory("COMBAT")
	local autoPlayTab = Window:AddTab({ Title = "Auto Play" })
	local cardsSkillsTab = Window:AddTab({ Title = "Cards & Skills" })
	local dungeonTab = Window:AddTab({ Title = "Dungeon" })
	local unitSlotsTab = Window:AddTab({ Title = "Unit Slots" })
	local shopTab = Window:AddTab({ Title = "Shop" })

	-- 1A. Auto Play Tab
	do
		local ap = State.AutoPlayState
		-- ------------------------------------------------------------------------------------
		-- TAB: AUTO PLAY
		-- ------------------------------------------------------------------------------------
		local apLeft, apRight = autoPlayTab:AddTwoColumns()

		local secPost = apLeft:AddSection({ Title = "หลังจบด่าน (Post-Match)", LayoutOrder = 3 })
		local POST_MATCH_OPTS = { "None", "Next", "Replay", "Back to Lobby" }
		local postMatchToggleApi = secPost:AddToggle({
			Title = "หลังจบด่านอัตโนมัติ (Post-Match)",
			Description = "ตั้งค่าลำดับการทำงานหลังจบด่านใน Add-on (กดเฟืองหน้าสวิตช์)",
			Default = (ap.PostMatchEnabled == true),
			Callback = function(v)
				ap.PostMatchEnabled = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		do
			local postAddon = postMatchToggleApi and postMatchToggleApi:CreateAddon()
			if postAddon and type(postAddon.Dropdown) == "function" then
				for i = 1, 3 do
					local idx = i
					postAddon:Dropdown({
						Name = "ลำดับที่ " .. tostring(idx),
						Options = POST_MATCH_OPTS,
						Default = ap.PostMatchOrder[idx] or "None",
						IgnoreConfig = true,
						Callback = function(v)
							ap.PostMatchOrder[idx] = tostring(v)
							ConfigStore.MarkDirty()
						end,
					})
				end
			end
		end

		local secPlace = apLeft:AddSection({ Title = "Auto Place", LayoutOrder = 1 })
		pcall(function() secPlace.Frame:SetAttribute("ElumiaKeepGroup", "AutoPlaceMacro") end)
		local apStatusPara = secPlace:AddParagraph({
			Title = "Stats (Real-Time)",
			Content = "Loading status...",
		})
		MatchLifecycle.AutoPlayStatusCallback = function(title, body)
			local waveTxt, cashTxt = "-", "-"
			pcall(function() waveTxt = tostring(GameEnv.GetWaveNumber()) end)
			pcall(function() cashTxt = tostring(math.floor(GameEnv.GetCash())) end)
			local detail = tostring(body or "")
			if detail == "" then detail = tostring(title or "") end
			local stepNum, cleanDetail = string.match(detail, "^Macro Step (%d+):%s*(.+)$")
			if cleanDetail then
				detail = cleanDetail
			end
			local hdrTitle = "Stats (Real-Time)"
			pcall(function()
				if MacroService and MacroService.IsEnabledForCurrentMode and MacroService.IsEnabledForCurrentMode() then
					local mm = (MacroService.DetectCurrentMatchMode and MacroService.DetectCurrentMatchMode()) or (MatchSession and MatchSession.ModeKey) or State.LobbyState.Mode or "Default"
					if stepNum then
						hdrTitle = string.format("Stats (Real-Time) [Macro: %s Macro Step %s]", tostring(mm), tostring(stepNum))
					else
						hdrTitle = string.format("Stats (Real-Time) [Macro: %s]", tostring(mm))
					end
				end
			end)
			local line
			if string.find(detail, "¥", 1, true) then
				line = string.format("[Wave %s | %s]", waveTxt, detail)
			else
				line = string.format("[Wave %s | Cash %s¥ | %s]", waveTxt, cashTxt, detail)
			end
			State.AutoPlayStatus = hdrTitle .. " => " .. line
			pcall(function()
				apStatusPara:Set(hdrTitle, line)
			end)
		end

		-- ไอคอนไอเทมจริงจากเกม: โคลน ViewportFrame จากแผง Defenses/ร้าน ArenaShop, ไม่ได้ให้ใช้ภาพ asset จากข้อมูลไอเทมแทน
		local function findAssetIdInTable(t, depth)
			if type(t) ~= "table" or depth > 2 then return nil end
			for _, v in pairs(t) do
				if type(v) == "string" and string.find(v, "rbxassetid://", 1, true) then return v end
				if type(v) == "table" then
					local f = findAssetIdInTable(v, depth + 1)
					if f then return f end
				end
			end
			return nil
		end
		local function cloneItemViewFromNode(node)
			if not node then return nil end
			if node:IsA("ViewportFrame") then return node:Clone() end
			for _, d in ipairs(node:GetDescendants()) do
				if d:IsA("ViewportFrame") then
					local hasModel = false
					for _, x in ipairs(d:GetDescendants()) do
						if x:IsA("Model") then hasModel = true; break end
					end
					if hasModel then return d:Clone() end
				end
			end
			return nil
		end
		local function applyItemIcon(iconParent, letterLbl, itemId)
			if not iconParent then return end
			local cloned = nil
			pcall(function()
				local guiSvc = GameCatalog.GetGUIService()
				local panel = guiSvc and guiSvc.defenses_panel_ui
				local sf = panel and panel.slot_frames
				if type(sf) == "table" then
					for _, e in pairs(sf) do
						if e and e.d and e.d.item_id == itemId and e.frame then
							cloned = cloneItemViewFromNode(e.frame)
							if cloned then break end
						end
					end
				end
			end)
			if not cloned then
				pcall(function()
					local lp0 = Services.LocalPlayer
					local pg0 = lp0 and lp0:FindFirstChildOfClass("PlayerGui")
					local shopGui = pg0 and pg0:FindFirstChild("ArenaShop")
					local named = shopGui and shopGui:FindFirstChild(itemId, true)
					if named then cloned = cloneItemViewFromNode(named) end
				end)
			end
			if cloned then
				cloned.Size = UDim2.new(1, 0, 1, 0)
				if cloned:IsA("ViewportFrame") then cloned.BackgroundTransparency = 1 end
				cloned.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
				return
			end
			local asset = nil
			pcall(function()
				local items = GameCatalog.GetItems()
				local it = items and items[itemId]
				if type(it) == "table" then
					asset = it.override_item_model or findAssetIdInTable(it, 0)
				end
			end)
			if asset and string.find(tostring(asset), "rbxassetid://", 1, true) then
				local img = Instance.new("ImageLabel")
				img.Name = "ItemImg"
				img.Size = UDim2.new(1, 0, 1, 0)
				img.BackgroundTransparency = 1
				img.Image = asset
				img.ScaleType = Enum.ScaleType.Fit
				img.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
			end
		end

		-- ไอคอนไอเทมจริงจากเกม: โคลน ViewportFrame จากแผง Defenses/ร้าน ArenaShop, ไม่ได้ให้ใช้ภาพ asset จากข้อมูลไอเทมแทน
		local function findAssetIdInTable(t, depth)
			if type(t) ~= "table" or depth > 2 then return nil end
			for _, v in pairs(t) do
				if type(v) == "string" and string.find(v, "rbxassetid://", 1, true) then return v end
				if type(v) == "table" then
					local f = findAssetIdInTable(v, depth + 1)
					if f then return f end
				end
			end
			return nil
		end
		local function cloneItemViewFromNode(node)
			if not node then return nil end
			if node:IsA("ViewportFrame") then return node:Clone() end
			for _, d in ipairs(node:GetDescendants()) do
				if d:IsA("ViewportFrame") then
					local hasModel = false
					for _, x in ipairs(d:GetDescendants()) do
						if x:IsA("Model") then hasModel = true; break end
					end
					if hasModel then return d:Clone() end
				end
			end
			return nil
		end
		local function applyItemIcon(iconParent, letterLbl, itemId)
			if not iconParent then return end
			local cloned = nil
			pcall(function()
				local guiSvc = GameCatalog.GetGUIService()
				local panel = guiSvc and guiSvc.defenses_panel_ui
				local sf = panel and panel.slot_frames
				if type(sf) == "table" then
					for _, e in pairs(sf) do
						if e and e.d and e.d.item_id == itemId and e.frame then
							cloned = cloneItemViewFromNode(e.frame)
							if cloned then break end
						end
					end
				end
			end)
			if not cloned then
				pcall(function()
					local lp0 = Services.LocalPlayer
					local pg0 = lp0 and lp0:FindFirstChildOfClass("PlayerGui")
					local shopGui = pg0 and pg0:FindFirstChild("ArenaShop")
					local named = shopGui and shopGui:FindFirstChild(itemId, true)
					if named then cloned = cloneItemViewFromNode(named) end
				end)
			end
			if cloned then
				cloned.Size = UDim2.new(1, 0, 1, 0)
				if cloned:IsA("ViewportFrame") then cloned.BackgroundTransparency = 1 end
				cloned.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
				return
			end
			local asset = nil
			pcall(function()
				local items = GameCatalog.GetItems()
				local it = items and items[itemId]
				if type(it) == "table" then
					asset = it.override_item_model or findAssetIdInTable(it, 0)
				end
			end)
			if asset and string.find(tostring(asset), "rbxassetid://", 1, true) then
				local img = Instance.new("ImageLabel")
				img.Name = "ItemImg"
				img.Size = UDim2.new(1, 0, 1, 0)
				img.BackgroundTransparency = 1
				img.Image = asset
				img.ScaleType = Enum.ScaleType.Fit
				img.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
			end
		end

		-- ไอคอนไอเทมจริงจากเกม: โคลน ViewportFrame จากแผง Defenses/ร้าน ArenaShop, ไม่ได้ให้ใช้ภาพ asset จากข้อมูลไอเทมแทน
		local function findAssetIdInTable(t, depth)
			if type(t) ~= "table" or depth > 2 then return nil end
			for _, v in pairs(t) do
				if type(v) == "string" and string.find(v, "rbxassetid://", 1, true) then return v end
				if type(v) == "table" then
					local f = findAssetIdInTable(v, depth + 1)
					if f then return f end
				end
			end
			return nil
		end
		local function cloneItemViewFromNode(node)
			if not node then return nil end
			if node:IsA("ViewportFrame") then return node:Clone() end
			for _, d in ipairs(node:GetDescendants()) do
				if d:IsA("ViewportFrame") then
					local hasModel = false
					for _, x in ipairs(d:GetDescendants()) do
						if x:IsA("Model") then hasModel = true; break end
					end
					if hasModel then return d:Clone() end
				end
			end
			return nil
		end
		local function applyItemIcon(iconParent, letterLbl, itemId)
			if not iconParent then return end
			local cloned = nil
			pcall(function()
				local guiSvc = GameCatalog.GetGUIService()
				local panel = guiSvc and guiSvc.defenses_panel_ui
				local sf = panel and panel.slot_frames
				if type(sf) == "table" then
					for _, e in pairs(sf) do
						if e and e.d and e.d.item_id == itemId and e.frame then
							cloned = cloneItemViewFromNode(e.frame)
							if cloned then break end
						end
					end
				end
			end)
			if not cloned then
				pcall(function()
					local lp0 = Services.LocalPlayer
					local pg0 = lp0 and lp0:FindFirstChildOfClass("PlayerGui")
					local shopGui = pg0 and pg0:FindFirstChild("ArenaShop")
					local named = shopGui and shopGui:FindFirstChild(itemId, true)
					if named then cloned = cloneItemViewFromNode(named) end
				end)
			end
			if cloned then
				cloned.Size = UDim2.new(1, 0, 1, 0)
				if cloned:IsA("ViewportFrame") then cloned.BackgroundTransparency = 1 end
				cloned.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
				return
			end
			local asset = nil
			pcall(function()
				local items = GameCatalog.GetItems()
				local it = items and items[itemId]
				if type(it) == "table" then
					asset = it.override_item_model or findAssetIdInTable(it, 0)
				end
			end)
			if asset and string.find(tostring(asset), "rbxassetid://", 1, true) then
				local img = Instance.new("ImageLabel")
				img.Name = "ItemImg"
				img.Size = UDim2.new(1, 0, 1, 0)
				img.BackgroundTransparency = 1
				img.Image = asset
				img.ScaleType = Enum.ScaleType.Fit
				img.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
			end
		end

		-- ไอคอนไอเทมจริงจากเกม: โคลน ViewportFrame จากแผง Defenses/ร้าน ArenaShop, ไม่ได้ให้ใช้ภาพ asset จากข้อมูลไอเทมแทน
		local function findAssetIdInTable(t, depth)
			if type(t) ~= "table" or depth > 2 then return nil end
			for _, v in pairs(t) do
				if type(v) == "string" and string.find(v, "rbxassetid://", 1, true) then return v end
				if type(v) == "table" then
					local f = findAssetIdInTable(v, depth + 1)
					if f then return f end
				end
			end
			return nil
		end
		local function cloneItemViewFromNode(node)
			if not node then return nil end
			if node:IsA("ViewportFrame") then return node:Clone() end
			for _, d in ipairs(node:GetDescendants()) do
				if d:IsA("ViewportFrame") then
					local hasModel = false
					for _, x in ipairs(d:GetDescendants()) do
						if x:IsA("Model") then hasModel = true; break end
					end
					if hasModel then return d:Clone() end
				end
			end
			return nil
		end
		local function applyItemIcon(iconParent, letterLbl, itemId)
			if not iconParent then return end
			local cloned = nil
			pcall(function()
				local guiSvc = GameCatalog.GetGUIService()
				local panel = guiSvc and guiSvc.defenses_panel_ui
				local sf = panel and panel.slot_frames
				if type(sf) == "table" then
					for _, e in pairs(sf) do
						if e and e.d and e.d.item_id == itemId and e.frame then
							cloned = cloneItemViewFromNode(e.frame)
							if cloned then break end
						end
					end
				end
			end)
			if not cloned then
				pcall(function()
					local lp0 = Services.LocalPlayer
					local pg0 = lp0 and lp0:FindFirstChildOfClass("PlayerGui")
					local shopGui = pg0 and pg0:FindFirstChild("ArenaShop")
					local named = shopGui and shopGui:FindFirstChild(itemId, true)
					if named then cloned = cloneItemViewFromNode(named) end
				end)
			end
			if cloned then
				cloned.Size = UDim2.new(1, 0, 1, 0)
				if cloned:IsA("ViewportFrame") then cloned.BackgroundTransparency = 1 end
				cloned.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
				return
			end
			local asset = nil
			pcall(function()
				local items = GameCatalog.GetItems()
				local it = items and items[itemId]
				if type(it) == "table" then
					asset = it.override_item_model or findAssetIdInTable(it, 0)
				end
			end)
			if asset and string.find(tostring(asset), "rbxassetid://", 1, true) then
				local img = Instance.new("ImageLabel")
				img.Name = "ItemImg"
				img.Size = UDim2.new(1, 0, 1, 0)
				img.BackgroundTransparency = 1
				img.Image = asset
				img.ScaleType = Enum.ScaleType.Fit
				img.Parent = iconParent
				if letterLbl then letterLbl.Visible = false end
			end
		end

		-- ===== หน้าต่างตั้งค่า Auto Stadium Shop (เลือกไอเทมที่จะซื้อ + ช่วงเวลาซื้อ) =====
		local stadiumShopPopupGui = nil
		local STADIUM_SHOP_DEFENSE_ITEMS = {
			{ id = "arena_wall", name = "Wall" },
			{ id = "arena_barricade", name = "Crusader Decoy" },
			{ id = "arena_mine", name = "Pumpkin Mine" },
			{ id = "arena_air_cannon", name = "Air Cannon" },
			{ id = "arena_lighthouse", name = "Lighthouse" },
			{ id = "arena_gum_cannon", name = "Gum Cannon" },
		}
		local STADIUM_SHOP_DEFENSE_MAP = {}
		for _, defItem in ipairs(STADIUM_SHOP_DEFENSE_ITEMS) do
			STADIUM_SHOP_DEFENSE_MAP[defItem.id] = defItem
		end
		local function ensureStadiumShopOrder()
			local validSet = {}
			for _, defItem in ipairs(STADIUM_SHOP_DEFENSE_ITEMS) do validSet[defItem.id] = true end
			local out = {}
			local seen = {}
			local cur = State.LobbyState and State.LobbyState.StadiumShopOrder
			if type(cur) == "table" then
				for _, id in ipairs(cur) do
					if type(id) == "string" and validSet[id] and not seen[id] then
						seen[id] = true
						table.insert(out, id)
					end
				end
			end
			for _, defItem in ipairs(STADIUM_SHOP_DEFENSE_ITEMS) do
				if not seen[defItem.id] then
					seen[defItem.id] = true
					table.insert(out, defItem.id)
				end
			end
			if State.LobbyState then
				State.LobbyState.StadiumShopOrder = out
			end
			return out
		end
		local function stadiumShopUiTickets()
			local sess = Inventory.GetSession()
			if sess and sess.inventory and type(sess.inventory.get_number_of_owned_item) == "function" then
				local ok, n = pcall(function() return sess.inventory:get_number_of_owned_item("arena_ticket") end)
				if ok and tonumber(n) ~= nil then return math.floor(tonumber(n)) end
			end
			local items = Inventory.GetNormalItems()
			return math.floor(tonumber(items and items["arena_ticket"]) or 0)
		end
		local function stadiumShopUiInfo(itemId)
			-- ข้อความสถานะ Lv/ราคาถัดไป/ล็อก จากข้อมูลเกมจริง (อ่านอย่างเดียว ไม่ได้ซื้ออะไรตอนเปิดหน้าต่าง)
			local colGold = Color3.fromRGB(250, 204, 21)
			local colOrange = Color3.fromRGB(251, 146, 60)
			local colRed = Color3.fromRGB(248, 113, 113)
			local colGreen = Color3.fromRGB(74, 222, 128)
			local pd = Inventory.GetProfileData()
			local ha = pd and pd._heavens_arena
			if type(ha) ~= "table" then return "ไม่มีข้อมูล Heaven's Stadium", colRed end
			local core = nil
			pcall(function() core = GameCatalog.GetHeavensArenaCore() end)
			if not core then return "โหลดข้อมูลร้านไม่ได้", colRed end
			local ok, txt, col = pcall(function()
				if itemId == "arena_max_health" then
					local lvl = core.max_health_level(ha)
					local price = core.max_health_price(lvl)
					if price == nil then return string.format("Lv. %d (ตันแล้ว)", lvl), colGreen end
					return string.format("Lv. %d → %s Tickets", lvl, tostring(price)), colGold
				end
				local unlocked = true
				if type(core.defense_unlocked) == "function" then unlocked = core.defense_unlocked(ha, itemId) == true end
				local lvl = core.defense_level(ha, itemId)
				if not unlocked then
					local fl = nil
					if type(core.defense_unlock_floor) == "function" then fl = core.defense_unlock_floor(itemId) end
					return string.format("ล็อกอยู่ (ปลดที่ Floor %s)", tostring(fl or "?")), colRed
				end
				local price = core.defense_upgrade_price(itemId, lvl)
				if price == nil then return string.format("Lv. %d (ตันแล้ว)", lvl), colGreen end
				local avFloor = nil
				if type(core.available_shop_upgrades) == "function" then
					local okAv, resAv = pcall(core.available_shop_upgrades, ha, 999999999)
					if okAv and type(resAv) == "table" and type(resAv.by_item) == "table" then
						avFloor = resAv.by_item
					end
				end
				if avFloor and avFloor[itemId] ~= true then
					local needFl = nil
					if type(core.defense_level_floor) == "function" then
						local okFl, flVal = pcall(core.defense_level_floor, itemId, lvl + 1)
						if okFl then needFl = flVal end
					end
					return string.format("Lv. %d · ล็อก (ต้องผ่าน Floor %s)", lvl, tostring(needFl or "?")), colOrange
				end
				return string.format("Lv. %d → %s Tickets", lvl, tostring(price)), colGold
			end)
			if ok and txt then return txt, col or colGold end
			return "Lv. ?", colGold
		end
		local function closeStadiumShopPopup()
			if stadiumShopPopupGui then
				pcall(function() stadiumShopPopupGui:Destroy() end)
				stadiumShopPopupGui = nil
			end
		end
		local function openStadiumShopPopup()
			if type(setthreadidentity) == "function" then setthreadidentity(8) end
			closeStadiumShopPopup()
			local hui = type(gethui) == "function" and gethui() or nil
			local cg = game:GetService("CoreGui")
			local lp = Services.LocalPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			local hubGui = (hui and hui:FindFirstChild("LuminaUI_ElumiaHub")) or (cg and cg:FindFirstChild("LuminaUI_ElumiaHub"))
			pcall(function()
				for _, gName in ipairs({ "__AA_StadiumShopPopup", "__AA_DefensePopup", "__AA_MacroSetupPopup", "ElumiaDungeonManagerUI" }) do
					local gh = hubGui and hubGui:FindFirstChild(gName); if gh then gh:Destroy() end
					local g0 = hui and hui:FindFirstChild(gName); if g0 then g0:Destroy() end
					local g1 = cg and cg:FindFirstChild(gName); if g1 then g1:Destroy() end
					local g2 = pg and pg:FindFirstChild(gName); if g2 then g2:Destroy() end
				end
			end)
			local gui
			if hubGui then
				local ov = Instance.new("Frame")
				ov.Name = "__AA_StadiumShopPopup"
				ov.Size = UDim2.new(1, 0, 1, 0)
				ov.BackgroundTransparency = 1
				ov.ZIndex = 200
				ov.Parent = hubGui
				gui = ov
			else
				local targetParent = hui or cg or pg
				if not targetParent then return end
				local sg = Instance.new("ScreenGui")
				sg.Name = "__AA_StadiumShopPopup"
				sg.ResetOnSpawn = false
				sg.DisplayOrder = 2147483645
				sg.IgnoreGuiInset = true
				sg.ZIndexBehavior = Enum.ZIndexBehavior.Global
				if not pcall(function() sg.Parent = targetParent end) and pg then sg.Parent = pg end
				gui = sg
			end
			stadiumShopPopupGui = gui
			pcall(function() Lifecycle.TrackInstance(gui) end)
			local dim = Instance.new("TextButton")
			dim.Name = "Dim"
			dim.Size = UDim2.new(1, 0, 1, 0)
			dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			dim.BackgroundTransparency = 0.45
			dim.BorderSizePixel = 0
			dim.Text = ""
			dim.AutoButtonColor = false
			dim.Active = true
			dim.Modal = true
			dim.Parent = gui
			local PANEL_W, PANEL_H = 436, 488
			local camMob = workspace.CurrentCamera
			local vpMob = camMob and camMob.ViewportSize or Vector2.new(800, 600)
			local mobScale = math.clamp(math.min((vpMob.X - 24) / PANEL_W, (vpMob.Y - 28) / PANEL_H), 0.55, 0.92)
			local panelShadow = Instance.new("Frame")
			panelShadow.Name = "PanelShadow"
			panelShadow.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
			panelShadow.Position = UDim2.new(0.5, 6, 0.5, 10)
			panelShadow.AnchorPoint = Vector2.new(0.5, 0.5)
			panelShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			panelShadow.BackgroundTransparency = 0.45
			panelShadow.BorderSizePixel = 0
			panelShadow.Parent = gui
			local psScale = Instance.new("UIScale"); psScale.Scale = mobScale; psScale.Parent = panelShadow
			local psCorner = Instance.new("UICorner")
			psCorner.CornerRadius = UDim.new(0, 10)
			psCorner.Parent = panelShadow
			local panel = Instance.new("Frame")
			panel.Name = "Panel"
			panel.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
			panel.Position = UDim2.new(0.5, 0, 0.5, 0)
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
			panel.BorderSizePixel = 0
			panel.Active = true
			panel.Parent = gui
			local pScale = Instance.new("UIScale"); pScale.Scale = mobScale; pScale.Parent = panel
			local pCorner = Instance.new("UICorner")
			pCorner.CornerRadius = UDim.new(0, 10)
			pCorner.Parent = panel
			local pStroke = Instance.new("UIStroke")
			pStroke.Color = Color3.fromRGB(58, 66, 92)
			pStroke.Thickness = 1.2
			pStroke.Transparency = 0
			pStroke.Parent = panel
			local function mkLbl(x, y, w, h, text, size, color, alignX)
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(0, w, 0, h)
				l.Position = UDim2.new(0, x, 0, y)
				l.BackgroundTransparency = 1
				l.Font = Enum.Font.GothamBold
				l.TextSize = size
				l.TextColor3 = color
				l.TextXAlignment = alignX or Enum.TextXAlignment.Left
				l.TextTruncate = Enum.TextTruncate.AtEnd
				l.Text = text
				l.Parent = panel
				return l
			end
			local function mkBtn(x, y, w, h, text, bg, txtSize)
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(0, w, 0, h)
				b.Position = UDim2.new(0, x, 0, y)
				b.BackgroundColor3 = bg
				b.Text = text
				b.Font = Enum.Font.GothamBold
				b.TextSize = txtSize or 13
				b.TextColor3 = Color3.fromRGB(255, 255, 255)
				b.AutoButtonColor = true
				b.Parent = panel
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0, 6)
				bc.Parent = b
				local bs = Instance.new("UIStroke")
				bs.Color = Color3.fromRGB(48, 54, 74)
				bs.Transparency = 0
				bs.Thickness = 1
				bs.Parent = b
				return b
			end
			mkLbl(16, 5, 270, 20, "Stadium Shop — ตั้งค่าการซื้อ", 14, Color3.fromRGB(240, 244, 255))
			local ticketsLbl = mkLbl(16, 25, 320, 13, "Tickets คงเหลือ: -", 11, Color3.fromRGB(165, 205, 255))
			local closeBtn = mkBtn(PANEL_W - 44, 7, 28, 28, "X", Color3.fromRGB(160, 45, 55))
			closeBtn.Activated:Connect(closeStadiumShopPopup)
			-- สวิตช์เปิด/ปิดระบบ (ตัวเดียวกับสวิตช์ในหน้า Auto Play)
			mkLbl(16, 44, 230, 22, "เปิดใช้ Auto Stadium Shop", 13, Color3.fromRGB(235, 240, 255))
			local masterBtn = mkBtn(PANEL_W - 70, 46, 54, 26, "ปิด", Color3.fromRGB(62, 68, 86))
			local refreshStadiumShopPopup = nil
			-- ช่วงเวลาที่ซื้อ
			mkLbl(16, 78, 280, 16, "ซื้อของช่วงไหน", 13, Color3.fromRGB(255, 255, 255))
			local timingBtns = {}
			local timingDefs = {
				{ value = "BeforeVote", label = "ก่อน Vote Start" },
				{ value = "AfterMatch", label = "หลังจบแมตช์ ก่อน Next" },
				{ value = "Both", label = "ทั้งสองช่วง" },
			}
			local timingW = math.floor((PANEL_W - 32 - 16) / 3)
			for i, def in ipairs(timingDefs) do
				local b = mkBtn(16 + (i - 1) * (timingW + 8), 94, timingW, 30, def.label, Color3.fromRGB(52, 58, 82), 11)
				local val = def.value
				b.Activated:Connect(function()
					State.LobbyState.StadiumShopTiming = val
					ConfigStore.MarkDirty()
					refreshStadiumShopPopup()
				end)
				timingBtns[val] = b
			end
			-- รายการไอเทมป้องกัน (จัดลำดับ 1→6 ได้) + Max Health สำรองด้านล่าง
			mkLbl(16, 134, PANEL_W - 32, 16, "ไอเทมป้องกัน (เน้นซื้อตามลำดับ 1→6)", 13, Color3.fromRGB(255, 255, 255))
			mkLbl(16, 150, PANEL_W - 32, 14, "ระบบจะเก็บตั๋วซื้อตามลำดับ · ถ้าติดล็อกชั้นจะข้ามไปชิ้นถัดไป", 11, Color3.fromRGB(160, 170, 195))
			local defRowRefs = {}
			local DEFENSE_START_Y = 170
			local DEFENSE_STEP_Y = 31
			for _, itemId in ipairs(ensureStadiumShopOrder()) do
				local item = STADIUM_SHOP_DEFENSE_MAP[itemId]
				if item then
					local rowFrame = Instance.new("Frame")
					rowFrame.Name = "ShopRow_" .. itemId
					rowFrame.Size = UDim2.new(1, -32, 0, 28)
					rowFrame.Position = UDim2.new(0, 16, 0, DEFENSE_START_Y)
					rowFrame.BackgroundTransparency = 1
					rowFrame.Parent = panel

					local function mkRowLbl(x, y, w, h, text, size, color, alignX)
						local l = Instance.new("TextLabel")
						l.Size = UDim2.new(0, w, 0, h)
						l.Position = UDim2.new(0, x, 0, y)
						l.BackgroundTransparency = 1
						l.Font = Enum.Font.GothamBold
						l.TextSize = size
						l.TextColor3 = color
						l.TextXAlignment = alignX or Enum.TextXAlignment.Left
						l.TextTruncate = Enum.TextTruncate.AtEnd
						l.Text = text
						l.Parent = rowFrame
						return l
					end
					local function mkRowBtn(x, y, w, h, text, bg, txtSize)
						local b = Instance.new("TextButton")
						b.Size = UDim2.new(0, w, 0, h)
						b.Position = UDim2.new(0, x, 0, y)
						b.BackgroundColor3 = bg
						b.Text = text
						b.Font = Enum.Font.GothamBold
						b.TextSize = txtSize or 12
						b.TextColor3 = Color3.fromRGB(255, 255, 255)
						b.AutoButtonColor = true
						b.Parent = rowFrame
						local bc = Instance.new("UICorner")
						bc.CornerRadius = UDim.new(0, 4)
						bc.Parent = b
						return b
					end

					local rankLbl = mkRowLbl(0, 4, 24, 20, "-", 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Center)
					local upBtn = mkRowBtn(26, 2, 22, 24, "▲", Color3.fromRGB(52, 58, 82), 10)
					local downBtn = mkRowBtn(50, 2, 22, 24, "▼", Color3.fromRGB(52, 58, 82), 10)
					local checkBtn = mkRowBtn(76, 2, 24, 24, "", Color3.fromRGB(82, 88, 105), 14)

					local shopIconFrame = Instance.new("Frame")
					shopIconFrame.Size = UDim2.new(0, 24, 0, 24)
					shopIconFrame.Position = UDim2.new(0, 105, 0, 2)
					shopIconFrame.BackgroundColor3 = Color3.fromRGB(44, 48, 68)
					shopIconFrame.BorderSizePixel = 0
					shopIconFrame.Parent = rowFrame
					local shopIconCorner = Instance.new("UICorner")
					shopIconCorner.CornerRadius = UDim.new(0, 6)
					shopIconCorner.Parent = shopIconFrame
					local shopIconLetter = Instance.new("TextLabel")
					shopIconLetter.Size = UDim2.new(1, 0, 1, 0)
					shopIconLetter.BackgroundTransparency = 1
					shopIconLetter.Text = string.sub(item.name, 1, 1)
					shopIconLetter.Font = Enum.Font.GothamBold
					shopIconLetter.TextSize = 12
					shopIconLetter.TextColor3 = Color3.fromRGB(255, 255, 255)
					shopIconLetter.Parent = shopIconFrame
					applyItemIcon(shopIconFrame, shopIconLetter, itemId)

					mkRowLbl(134, 4, 102, 20, item.name, 12, Color3.fromRGB(255, 255, 255))
					local infoLbl = mkRowLbl(238, 4, (PANEL_W - 32) - 238, 20, "-", 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Right)

					checkBtn.Activated:Connect(function()
						if type(State.LobbyState.StadiumShopItems) ~= "table" then State.LobbyState.StadiumShopItems = {} end
						State.LobbyState.StadiumShopItems[itemId] = not (State.LobbyState.StadiumShopItems[itemId] == true)
						ConfigStore.MarkDirty()
						refreshStadiumShopPopup()
					end)
					upBtn.Activated:Connect(function()
						local ord = ensureStadiumShopOrder()
						local idx = table.find(ord, itemId)
						if idx and idx > 1 then
							ord[idx], ord[idx - 1] = ord[idx - 1], ord[idx]
							State.LobbyState.StadiumShopOrder = ord
							ConfigStore.MarkDirty()
							refreshStadiumShopPopup()
						end
					end)
					downBtn.Activated:Connect(function()
						local ord = ensureStadiumShopOrder()
						local idx = table.find(ord, itemId)
						if idx and idx < #ord then
							ord[idx], ord[idx + 1] = ord[idx + 1], ord[idx]
							State.LobbyState.StadiumShopOrder = ord
							ConfigStore.MarkDirty()
							refreshStadiumShopPopup()
						end
					end)

					defRowRefs[itemId] = {
						rowFrame = rowFrame,
						rankLbl = rankLbl,
						upBtn = upBtn,
						downBtn = downBtn,
						checkBtn = checkBtn,
						infoLbl = infoLbl,
					}
				end
			end

			-- เส้นคั่น + Max Health (ตัวสำรองเมื่อด้านบนติดล็อกชั้น / ตันหมด)
			local divY = DEFENSE_START_Y + (6 * DEFENSE_STEP_Y) + 4
			local divLine = Instance.new("Frame")
			divLine.Size = UDim2.new(1, -32, 0, 1)
			divLine.Position = UDim2.new(0, 16, 0, divY)
			divLine.BackgroundColor3 = Color3.fromRGB(70, 80, 110)
			divLine.BackgroundTransparency = 0.35
			divLine.BorderSizePixel = 0
			divLine.Parent = panel

			mkLbl(16, divY + 7, PANEL_W - 32, 15, "ตัวสำรองเมื่อด้านบนติดล็อกชั้น / ตันหมด", 11, Color3.fromRGB(160, 170, 195))
			local mhY = divY + 26
			local mhCheckBtn = mkBtn(16, mhY + 2, 24, 24, "", Color3.fromRGB(82, 88, 105), 14)
			mhCheckBtn.Activated:Connect(function()
				if type(State.LobbyState.StadiumShopItems) ~= "table" then State.LobbyState.StadiumShopItems = {} end
				State.LobbyState.StadiumShopItems["arena_max_health"] = not (State.LobbyState.StadiumShopItems["arena_max_health"] == true)
				ConfigStore.MarkDirty()
				refreshStadiumShopPopup()
			end)
			local mhIconFrame = Instance.new("Frame")
			mhIconFrame.Size = UDim2.new(0, 24, 0, 24)
			mhIconFrame.Position = UDim2.new(0, 46, 0, mhY + 2)
			mhIconFrame.BackgroundColor3 = Color3.fromRGB(44, 48, 68)
			mhIconFrame.BorderSizePixel = 0
			mhIconFrame.Parent = panel
			local mhIconCorner = Instance.new("UICorner")
			mhIconCorner.CornerRadius = UDim.new(0, 6)
			mhIconCorner.Parent = mhIconFrame
			local mhIconLetter = Instance.new("TextLabel")
			mhIconLetter.Size = UDim2.new(1, 0, 1, 0)
			mhIconLetter.BackgroundTransparency = 1
			mhIconLetter.Text = "M"
			mhIconLetter.Font = Enum.Font.GothamBold
			mhIconLetter.TextSize = 12
			mhIconLetter.TextColor3 = Color3.fromRGB(255, 255, 255)
			mhIconLetter.Parent = mhIconFrame
			applyItemIcon(mhIconFrame, mhIconLetter, "arena_max_health")
			mkLbl(76, mhY + 4, 110, 20, "Max Health", 12, Color3.fromRGB(255, 255, 255))
			local mhInfoLbl = mkLbl(188, mhY + 4, PANEL_W - 188 - 16, 20, "-", 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Right)

			local refreshBtn = mkBtn(16, PANEL_H - 42, math.floor((PANEL_W - 40) / 2), 32, "รีเฟรชข้อมูล", Color3.fromRGB(44, 50, 68))
			local doneBtn = mkBtn(16 + math.floor((PANEL_W - 40) / 2) + 8, PANEL_H - 42, math.floor((PANEL_W - 40) / 2), 32, "ปิด", Color3.fromRGB(56, 108, 224))
			refreshBtn.Activated:Connect(function() refreshStadiumShopPopup() end)
			doneBtn.Activated:Connect(closeStadiumShopPopup)
			refreshStadiumShopPopup = function()
				if not (stadiumShopPopupGui and stadiumShopPopupGui.Parent) then return end
				ticketsLbl.Text = string.format("Tickets คงเหลือ: %s  •  Heaven's Stadium", tostring(stadiumShopUiTickets()))
				local masterOn = State.LobbyState.AutoStadiumShop == true
				masterBtn.Text = masterOn and "เปิด" or "ปิด"
				masterBtn.BackgroundColor3 = masterOn and Color3.fromRGB(36, 168, 108) or Color3.fromRGB(62, 68, 86)
				local curTiming = State.LobbyState.StadiumShopTiming or "BeforeVote"
				for val, b in pairs(timingBtns) do
					b.BackgroundColor3 = (val == curTiming) and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(28, 32, 46)
				end
				if type(State.LobbyState.StadiumShopItems) ~= "table" then State.LobbyState.StadiumShopItems = {} end
				local ord = ensureStadiumShopOrder()
				local activeRank = 0
				for posIdx, itemId in ipairs(ord) do
					local refs = defRowRefs[itemId]
					if refs then
						refs.rowFrame.Position = UDim2.new(0, 16, 0, DEFENSE_START_Y + (posIdx - 1) * DEFENSE_STEP_Y)
						local on = State.LobbyState.StadiumShopItems[itemId] == true
						if on then
							activeRank += 1
							refs.rankLbl.Text = "#" .. tostring(activeRank)
							refs.rankLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
						else
							refs.rankLbl.Text = "-"
							refs.rankLbl.TextColor3 = Color3.fromRGB(110, 120, 145)
						end
						refs.upBtn.BackgroundColor3 = (posIdx > 1) and Color3.fromRGB(52, 58, 82) or Color3.fromRGB(34, 38, 52)
						refs.downBtn.BackgroundColor3 = (posIdx < #ord) and Color3.fromRGB(52, 58, 82) or Color3.fromRGB(34, 38, 52)
						refs.checkBtn.Text = on and "✓" or ""
						refs.checkBtn.BackgroundColor3 = on and Color3.fromRGB(34, 197, 94) or Color3.fromRGB(82, 88, 105)
						local infoTxt, infoCol = stadiumShopUiInfo(itemId)
						refs.infoLbl.Text = infoTxt
						refs.infoLbl.TextColor3 = infoCol
					end
				end
				local mhOn = State.LobbyState.StadiumShopItems["arena_max_health"] == true
				mhCheckBtn.Text = mhOn and "✓" or ""
				mhCheckBtn.BackgroundColor3 = mhOn and Color3.fromRGB(34, 197, 94) or Color3.fromRGB(82, 88, 105)
				local mhTxt, mhCol = stadiumShopUiInfo("arena_max_health")
				mhInfoLbl.Text = mhTxt
				mhInfoLbl.TextColor3 = mhCol
			end
			masterBtn.Activated:Connect(function()
				State.LobbyState.AutoStadiumShop = not (State.LobbyState.AutoStadiumShop == true)
				ConfigStore.MarkDirty()
				refreshStadiumShopPopup()
			end)
			refreshStadiumShopPopup()
		end

		-- ===== หน้าต่างตั้งค่า Auto Defense (Heaven's Stadium): จำนวนที่วาง / % เลน / จุดที่จิ้มเอง =====
		local defensePopupGui = nil
		local defensePickConn = nil
		local defensePickItemId = nil
		local refreshDefensePopup = nil
		local autoDefenseToggleApi = nil
		local function syncAutoDefenseToggle()
			if autoDefenseToggleApi then
				pcall(function() autoDefenseToggleApi:Set(State.LobbyState.AutoDefenses == true, true) end)
			end
		end
		local DEFENSE_UI_ITEMS = {
			{ id = "arena_wall", name = "Wall" },
			{ id = "arena_barricade", name = "Crusader Decoy" },
			{ id = "arena_mine", name = "Pumpkin Mine" },
			{ id = "arena_air_cannon", name = "Air Cannon" },
			{ id = "arena_gum_cannon", name = "Gum Cannon" },
			{ id = "arena_lighthouse", name = "Lighthouse" },
		}
		local DEFENSE_UI_MAP = {}
		for _, defItem in ipairs(DEFENSE_UI_ITEMS) do
			DEFENSE_UI_MAP[defItem.id] = defItem
		end
		local function ensureDefenseOrder()
			local validSet = {}
			for _, defItem in ipairs(DEFENSE_UI_ITEMS) do validSet[defItem.id] = true end
			local out = {}
			local seen = {}
			local cur = State.LobbyState and State.LobbyState.DefenseOrder
			if type(cur) == "table" then
				for _, id in ipairs(cur) do
					if type(id) == "string" and validSet[id] and not seen[id] then
						seen[id] = true
						table.insert(out, id)
					end
				end
			end
			for _, defItem in ipairs(DEFENSE_UI_ITEMS) do
				if not seen[defItem.id] then
					seen[defItem.id] = true
					table.insert(out, defItem.id)
				end
			end
			if State.LobbyState then
				State.LobbyState.DefenseOrder = out
			end
			return out
		end
		local function defUiCfg(itemId)
			if type(State.LobbyState.DefenseConfigs) ~= "table" then State.LobbyState.DefenseConfigs = {} end
			local c = State.LobbyState.DefenseConfigs[itemId]
			if type(c) ~= "table" then
				c = { Count = 0, ZonePct = 50, Spots = {} }
				State.LobbyState.DefenseConfigs[itemId] = c
			end
			if type(c.Spots) ~= "table" then c.Spots = {} end
			return c
		end
		local function defUiEntry(itemId)
			local panel = nil
			pcall(function()
				local gs = GameCatalog.GetGUIService()
				panel = gs and gs.defenses_panel_ui or nil
			end)
			local sf = panel and panel.slot_frames
			if type(sf) ~= "table" then return nil end
			for _, entry in pairs(sf) do
				local d = entry and entry.d
				if d and d.item_id == itemId then return d end
			end
			return nil
		end
		local function defUiCap(itemId)
			local d = defUiEntry(itemId)
			if not d then return nil end
			if itemId == "arena_wall" then return tonumber(d.count) end
			return tonumber(d.item_cap) or tonumber(d.cap)
		end
		local function defUiInfo(itemId)
			local d = defUiEntry(itemId)
			if not d then return "เปิดใน Heaven's Stadium เพื่อดูข้อมูลสด" end
			if itemId == "arena_wall" then
				return string.format("คงเหลือ %s ชิ้น", tostring(d.count or 0))
			end
			if d.arena_locked == true then
				return string.format("ล็อกอยู่ (ปลดที่ Floor %s)", tostring(d.unlock_floor or "?"))
			end
			return string.format("Lv.%s • วางแล้ว %s/%s", tostring(d.def_level or 1), tostring(d.item_used or 0), tostring(d.item_cap or d.cap or "?"))
		end
		-- ป้ายแสดงจุดที่ตั้งไว้ในโลกเกม (แทนการแจ้งพิกัดเป็นตัวเลข)
		local DEFENSE_UI_COLORS = {
			arena_wall = Color3.fromRGB(249, 115, 22),
			arena_barricade = Color3.fromRGB(59, 130, 246),
			arena_mine = Color3.fromRGB(34, 197, 94),
			arena_air_cannon = Color3.fromRGB(168, 85, 247),
			arena_gum_cannon = Color3.fromRGB(239, 68, 68),
			arena_lighthouse = Color3.fromRGB(250, 204, 21),
		}
		local function clearDefenseMarkers()
			local f = workspace:FindFirstChild("__AA_DefenseSpots")
			if f then pcall(function() f:Destroy() end) end
		end
		local function refreshDefenseMarkers()
			clearDefenseMarkers()
			local folder = Instance.new("Folder")
			folder.Name = "__AA_DefenseSpots"
			folder.Parent = workspace
			pcall(function() Lifecycle.TrackInstance(folder) end)
			for _, defItem in ipairs(DEFENSE_UI_ITEMS) do
				local cfgM = defUiCfg(defItem.id)
				local spotColor = DEFENSE_UI_COLORS[defItem.id] or Color3.fromRGB(255, 255, 255)
				if type(cfgM.Spots) == "table" then
					for idx, pt in ipairs(cfgM.Spots) do
						if type(pt) == "table" and tonumber(pt.x) and tonumber(pt.y) and tonumber(pt.z) then
							local part = Instance.new("Part")
							part.Name = "__AA_DefenseSpot"
							part.Size = Vector3.new(1, 1, 1)
							part.Transparency = 1
							part.Anchored = true
							part.CanCollide = false
							part.CanQuery = false
							part.CanTouch = false
							part.CastShadow = false
							part.CFrame = CFrame.new(tonumber(pt.x), tonumber(pt.y), tonumber(pt.z))
							part.Parent = folder
							local gui = Instance.new("BillboardGui")
							gui.Name = "__AA_DefenseSpotLabel"
							gui.Size = UDim2.new(7, 0, 1.3, 0)
							gui.AlwaysOnTop = true
							gui.Parent = part
							local lbl = Instance.new("TextLabel")
							lbl.Name = "__AA_DefenseSpotText"
							lbl.Size = UDim2.new(1, 0, 1, 0)
							lbl.BackgroundTransparency = 0.15
							lbl.BackgroundColor3 = Color3.fromRGB(18, 18, 26)
							lbl.Font = Enum.Font.GothamBold
							lbl.TextSize = 14
							lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
							lbl.TextStrokeTransparency = 0.25
							lbl.Text = string.format("%s #%d", defItem.name, idx)
							lbl.Parent = gui
							local corner = Instance.new("UICorner")
							corner.CornerRadius = UDim.new(0, 6)
							corner.Parent = lbl
							local stroke = Instance.new("UIStroke")
							stroke.Thickness = 1
							stroke.Color = spotColor
							stroke.Transparency = 0.4
							stroke.Parent = lbl
						end
					end
				end
			end
		end
		local function stopDefensePicking()
			if defensePickConn then
				pcall(function() defensePickConn:Disconnect() end)
				defensePickConn = nil
			end
			defensePickItemId = nil
		end
		local function closeDefensePopup(keepPicker)
			if not keepPicker then
				stopDefensePicking()
				clearDefenseMarkers()
			end
			if defensePopupGui then
				pcall(function() defensePopupGui:Destroy() end)
				defensePopupGui = nil
			end
		end
		local function openDefensePopup()
			if type(setthreadidentity) == "function" then setthreadidentity(8) end
			closeDefensePopup()
			local hui = type(gethui) == "function" and gethui() or nil
			local cg = game:GetService("CoreGui")
			local lp = Services.LocalPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			local hubGui = (hui and hui:FindFirstChild("LuminaUI_ElumiaHub")) or (cg and cg:FindFirstChild("LuminaUI_ElumiaHub"))
			pcall(function()
				for _, gName in ipairs({ "__AA_StadiumShopPopup", "__AA_DefensePopup", "__AA_MacroSetupPopup", "ElumiaDungeonManagerUI" }) do
					local gh = hubGui and hubGui:FindFirstChild(gName); if gh then gh:Destroy() end
					local g0 = hui and hui:FindFirstChild(gName); if g0 then g0:Destroy() end
					local g1 = cg and cg:FindFirstChild(gName); if g1 then g1:Destroy() end
					local g2 = pg and pg:FindFirstChild(gName); if g2 then g2:Destroy() end
				end
			end)
			local gui
			if hubGui then
				local ov = Instance.new("Frame")
				ov.Name = "__AA_DefensePopup"
				ov.Size = UDim2.new(1, 0, 1, 0)
				ov.BackgroundTransparency = 1
				ov.ZIndex = 200
				ov.Parent = hubGui
				gui = ov
			else
				local targetParent = hui or cg or pg
				if not targetParent then return end
				local sg = Instance.new("ScreenGui")
				sg.Name = "__AA_DefensePopup"
				sg.ResetOnSpawn = false
				sg.DisplayOrder = 2147483645
				sg.IgnoreGuiInset = true
				sg.ZIndexBehavior = Enum.ZIndexBehavior.Global
				if not pcall(function() sg.Parent = targetParent end) and pg then sg.Parent = pg end
				gui = sg
			end
			defensePopupGui = gui
			pcall(function() Lifecycle.TrackInstance(gui) end)
			local dim = Instance.new("TextButton")
			dim.Name = "Dim"
			dim.Size = UDim2.new(1, 0, 1, 0)
			dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			dim.BackgroundTransparency = 0.45
			dim.BorderSizePixel = 0
			dim.Text = ""
			dim.AutoButtonColor = false
			dim.Active = true
			dim.Modal = true
			dim.Parent = gui
			local PANEL_W, PANEL_H = 476, 490
			local camMob = workspace.CurrentCamera
			local vpMob = camMob and camMob.ViewportSize or Vector2.new(800, 600)
			local mobScale = math.clamp(math.min((vpMob.X - 24) / PANEL_W, (vpMob.Y - 28) / PANEL_H), 0.55, 0.92)
			local panelShadow = Instance.new("Frame")
			panelShadow.Name = "PanelShadow"
			panelShadow.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
			panelShadow.Position = UDim2.new(0.5, 6, 0.5, 10)
			panelShadow.AnchorPoint = Vector2.new(0.5, 0.5)
			panelShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			panelShadow.BackgroundTransparency = 0.45
			panelShadow.BorderSizePixel = 0
			panelShadow.Parent = gui
			local psScale = Instance.new("UIScale"); psScale.Scale = mobScale; psScale.Parent = panelShadow
			local psCorner = Instance.new("UICorner")
			psCorner.CornerRadius = UDim.new(0, 10)
			psCorner.Parent = panelShadow
			local panel = Instance.new("Frame")
			panel.Name = "Panel"
			panel.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
			panel.Position = UDim2.new(0.5, 0, 0.5, 0)
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
			panel.BorderSizePixel = 0
			panel.Active = true
			panel.Parent = gui
			local pScale = Instance.new("UIScale"); pScale.Scale = mobScale; pScale.Parent = panel
			local pCorner = Instance.new("UICorner")
			pCorner.CornerRadius = UDim.new(0, 10)
			pCorner.Parent = panel
			local pStroke = Instance.new("UIStroke")
			pStroke.Color = Color3.fromRGB(58, 66, 92)
			pStroke.Thickness = 1.2
			pStroke.Transparency = 0
			pStroke.Parent = panel
			local function mkLbl(x, y, w, h, text, size, color, alignX)
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(0, w, 0, h)
				l.Position = UDim2.new(0, x, 0, y)
				l.BackgroundTransparency = 1
				l.Font = Enum.Font.GothamBold
				l.TextSize = size
				l.TextColor3 = color
				l.TextXAlignment = alignX or Enum.TextXAlignment.Left
				l.TextTruncate = Enum.TextTruncate.AtEnd
				l.Text = text
				l.Parent = panel
				return l
			end
			local function mkBtn(x, y, w, h, text, bg, txtSize)
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(0, w, 0, h)
				b.Position = UDim2.new(0, x, 0, y)
				b.BackgroundColor3 = bg
				b.Text = text
				b.Font = Enum.Font.GothamBold
				b.TextSize = txtSize or 13
				b.TextColor3 = Color3.fromRGB(255, 255, 255)
				b.AutoButtonColor = true
				b.Parent = panel
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0, 6)
				bc.Parent = b
				local bs = Instance.new("UIStroke")
				bs.Color = Color3.fromRGB(48, 54, 74)
				bs.Transparency = 0
				bs.Thickness = 1
				bs.Parent = b
				return b
			end
			mkLbl(16, 5, 320, 20, "Defense — ตั้งค่าการวางอัตโนมัติ", 14, Color3.fromRGB(240, 244, 255))
			mkLbl(16, 25, 340, 13, "Heaven's Stadium • จำนวน 0 = ไม่วางชนิดนั้น", 11, Color3.fromRGB(150, 160, 185))
			local closeBtn = mkBtn(PANEL_W - 44, 7, 28, 28, "X", Color3.fromRGB(160, 45, 55))
			closeBtn.Activated:Connect(closeDefensePopup)
			mkLbl(16, 44, 240, 22, "เปิดใช้ Auto Defense", 13, Color3.fromRGB(235, 240, 255))
			local masterBtn = mkBtn(PANEL_W - 70, 46, 54, 26, "ปิด", Color3.fromRGB(62, 68, 86))
			local pickHintLbl = mkLbl(16, 74, PANEL_W - 32, 14, "จิ้มจุด: กดปุ่มจิ้มจุดของชนิดนั้น แล้วคลิกที่พื้น 1 ครั้ง = ปักและจบเลย (คลิกขวา/Esc ยกเลิก)", 11, Color3.fromRGB(165, 205, 255))
			local function startDefensePicking(itemId, itemName)
				stopDefensePicking()
				defensePickItemId = itemId
				pcall(function() pickHintLbl.Text = "กำลังจิ้มจุดของ " .. itemName .. " — คลิกที่พื้น 1 ครั้ง = ปักและจบเลย (คลิกขวา/Esc ยกเลิก)" end)
				local UISDef = game:GetService("UserInputService")
				defensePickConn = UISDef.InputBegan:Connect(function(input, gpe)
					if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Escape then
						local finishCfg = defUiCfg(itemId)
						stopDefensePicking()
						pcall(function()
							Window:Notify({
								Title = "จิ้มจุด " .. itemName .. " เสร็จ",
								Content = string.format("ปักไว้ทั้งหมด %d จุด • ตั้งวาง %d ตัว", #finishCfg.Spots, math.floor(tonumber(finishCfg.Count) or 0)),
								Type = "Success",
								Duration = 4,
							})
						end)
						if not defensePopupGui then openDefensePopup() end
						return
					end
					if gpe or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
					local cam = workspace.CurrentCamera
					if not cam then return end
					local mp = UISDef:GetMouseLocation()
					local ray = cam:ViewportPointToRay(mp.X, mp.Y)
					local targets = {}
					local terr = workspace:FindFirstChild("_terrain")
					if terr then table.insert(targets, terr) end
					local roadF = workspace:FindFirstChild("_road")
					if roadF then table.insert(targets, roadF) end
					if #targets == 0 then return end
					local prm = RaycastParams.new()
					prm.FilterType = Enum.RaycastFilterType.Include
					prm.FilterDescendantsInstances = targets
					prm.IgnoreWater = true
					local res = workspace:Raycast(ray.Origin, ray.Direction * 500, prm)
					if res and defensePickItemId then
						local cfgPick = defUiCfg(defensePickItemId)
						if #cfgPick.Spots < 20 then
							table.insert(cfgPick.Spots, { x = res.Position.X, y = res.Position.Y, z = res.Position.Z })
							-- ปักจุดแล้วให้จำนวนวางอย่างน้อยเท่าจำนวนจุด จะได้ไม่ต้องกลับไปกด + เพิ่มเอง
							if (tonumber(cfgPick.Count) or 0) < #cfgPick.Spots then cfgPick.Count = #cfgPick.Spots end
							State.LobbyState.AutoDefenses = true
							ConfigStore.MarkDirty()
							pcall(function()
								Window:Notify({
									Title = "ปักจุด " .. itemName .. " แล้ว",
									Content = string.format("จุดที่ %d • ตั้งวาง %d ตัว (ดูป้ายจุดในเกมได้เลย)", #cfgPick.Spots, math.floor(tonumber(cfgPick.Count) or 0)),
									Type = "Success",
									Duration = 4,
								})
							end)
							-- ปักครบหนึ่งจุด = จบการจิ้มทันที เปิดหน้าต่าง Defense คืน (UI หลักยังคงซ่อนอยู่)
							stopDefensePicking()
							if not defensePopupGui then openDefensePopup() end
							return
						end
						if refreshDefensePopup then refreshDefensePopup() end
					end
				end)
			end
			local rowRefs = {}
			local DEF_ROW_START_Y = 98
			local DEF_ROW_STEP_Y = 58
			for defRowIdx, itemId in ipairs(ensureDefenseOrder()) do
				local defItem = DEFENSE_UI_MAP[itemId]
				if defItem then
					local rowBg = Instance.new("Frame")
					rowBg.Name = "DefRow_" .. itemId
					rowBg.Size = UDim2.new(0, PANEL_W - 32, 0, 54)
					rowBg.Position = UDim2.new(0, 16, 0, DEF_ROW_START_Y + (defRowIdx - 1) * DEF_ROW_STEP_Y)
					rowBg.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
					rowBg.BorderSizePixel = 0
					rowBg.Parent = panel
					local rowCorner = Instance.new("UICorner")
					rowCorner.CornerRadius = UDim.new(0, 8)
					rowCorner.Parent = rowBg
					local rowStroke = Instance.new("UIStroke")
					rowStroke.Color = Color3.fromRGB(40, 46, 64)
					rowStroke.Thickness = 1
					rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					rowStroke.Parent = rowBg
					local rowAccent = Instance.new("Frame")
					rowAccent.Size = UDim2.new(0, 4, 0, 42)
					rowAccent.Position = UDim2.new(0, 3, 0, 6)
					rowAccent.BackgroundColor3 = DEFENSE_UI_COLORS[itemId] or Color3.fromRGB(255, 255, 255)
					rowAccent.BorderSizePixel = 0
					rowAccent.Parent = rowBg
					local rowAccentCorner = Instance.new("UICorner")
					rowAccentCorner.CornerRadius = UDim.new(0, 2)
					rowAccentCorner.Parent = rowAccent

					local function mkRowLbl(x, y, w, h, text, size, color, alignX)
						local l = Instance.new("TextLabel")
						l.Size = UDim2.new(0, w, 0, h)
						l.Position = UDim2.new(0, x, 0, y)
						l.BackgroundTransparency = 1
						l.Font = Enum.Font.GothamBold
						l.TextSize = size
						l.TextColor3 = color
						l.TextXAlignment = alignX or Enum.TextXAlignment.Left
						l.TextTruncate = Enum.TextTruncate.AtEnd
						l.Text = text
						l.Parent = rowBg
						return l
					end
					local function mkRowBtn(x, y, w, h, text, bg, txtSize)
						local b = Instance.new("TextButton")
						b.Size = UDim2.new(0, w, 0, h)
						b.Position = UDim2.new(0, x, 0, y)
						b.BackgroundColor3 = bg
						b.Text = text
						b.Font = Enum.Font.GothamBold
						b.TextSize = txtSize or 12
						b.TextColor3 = Color3.fromRGB(255, 255, 255)
						b.AutoButtonColor = true
						b.Parent = rowBg
						local bc = Instance.new("UICorner")
						bc.CornerRadius = UDim.new(0, 4)
						bc.Parent = b
						return b
					end

					local rankLbl = mkRowLbl(9, 5, 20, 20, "#" .. tostring(defRowIdx), 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Center)
					local upBtn = mkRowBtn(31, 4, 20, 22, "▲", Color3.fromRGB(52, 58, 82), 10)
					local downBtn = mkRowBtn(53, 4, 20, 22, "▼", Color3.fromRGB(52, 58, 82), 10)

					local defIconFrame = Instance.new("Frame")
					defIconFrame.Size = UDim2.new(0, 24, 0, 24)
					defIconFrame.Position = UDim2.new(0, 77, 0, 3)
					defIconFrame.BackgroundColor3 = Color3.fromRGB(44, 48, 68)
					defIconFrame.BorderSizePixel = 0
					defIconFrame.Parent = rowBg
					local defIconCorner = Instance.new("UICorner")
					defIconCorner.CornerRadius = UDim.new(0, 6)
					defIconCorner.Parent = defIconFrame
					local defIconLetter = Instance.new("TextLabel")
					defIconLetter.Size = UDim2.new(1, 0, 1, 0)
					defIconLetter.BackgroundTransparency = 1
					defIconLetter.Text = string.sub(defItem.name, 1, 1)
					defIconLetter.Font = Enum.Font.GothamBold
					defIconLetter.TextSize = 12
					defIconLetter.TextColor3 = Color3.fromRGB(255, 255, 255)
					defIconLetter.Parent = defIconFrame
					applyItemIcon(defIconFrame, defIconLetter, itemId)

					mkRowLbl(106, 5, 114, 20, defItem.name, 12, Color3.fromRGB(255, 255, 255))
					local modeBtn = mkRowBtn(222, 4, 58, 22, "Auto", Color3.fromRGB(37, 99, 235), 11)
					local infoLbl = mkRowLbl(284, 5, (PANEL_W - 32) - 292, 20, "-", 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Right)

					mkRowLbl(32, 29, 28, 20, "วาง:", 11, Color3.fromRGB(200, 210, 235))
					local countMinus = mkRowBtn(62, 28, 22, 22, "-", Color3.fromRGB(52, 58, 82), 14)
					local countLbl = mkRowLbl(86, 29, 28, 20, "0", 13, Color3.fromRGB(255, 255, 255), Enum.TextXAlignment.Center)
					local countPlus = mkRowBtn(116, 28, 22, 22, "+", Color3.fromRGB(52, 58, 82), 14)

					mkRowLbl(146, 29, 28, 20, "เลน:", 11, Color3.fromRGB(200, 210, 235))
					local pctMinus = mkRowBtn(176, 28, 22, 22, "-", Color3.fromRGB(52, 58, 82), 14)
					local pctLbl = mkRowLbl(200, 29, 36, 20, "50%", 12, Color3.fromRGB(255, 255, 255), Enum.TextXAlignment.Center)
					local pctPlus = mkRowBtn(238, 28, 22, 22, "+", Color3.fromRGB(52, 58, 82), 14)

					local spotBtn = mkRowBtn(272, 28, 80, 22, "จิ้มจุด(0)", Color3.fromRGB(14, 116, 144), 11)
					local clearBtn = mkRowBtn(356, 28, 80, 22, "ล้างจุด", Color3.fromRGB(120, 30, 40), 11)

					upBtn.Activated:Connect(function()
						local ord = ensureDefenseOrder()
						local idx = table.find(ord, itemId)
						if idx and idx > 1 then
							ord[idx], ord[idx - 1] = ord[idx - 1], ord[idx]
							State.LobbyState.DefenseOrder = ord
							ConfigStore.MarkDirty()
							if refreshDefensePopup then refreshDefensePopup() end
						end
					end)
					downBtn.Activated:Connect(function()
						local ord = ensureDefenseOrder()
						local idx = table.find(ord, itemId)
						if idx and idx < #ord then
							ord[idx], ord[idx + 1] = ord[idx + 1], ord[idx]
							State.LobbyState.DefenseOrder = ord
							ConfigStore.MarkDirty()
							if refreshDefensePopup then refreshDefensePopup() end
						end
					end)
					modeBtn.Activated:Connect(function()
						local c = defUiCfg(itemId)
						local curM = c.Mode or "Auto"
						if curM == "Auto" then
							c.Mode = "Zone"
						elseif curM == "Zone" then
							c.Mode = "Custom"
						else
							c.Mode = "Auto"
						end
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
					end)
					countMinus.Activated:Connect(function()
						local c = defUiCfg(itemId)
						c.Count = math.clamp((tonumber(c.Count) or 0) - 1, 0, 20)
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
					end)
					countPlus.Activated:Connect(function()
						local c = defUiCfg(itemId)
						c.Count = math.clamp((tonumber(c.Count) or 0) + 1, 0, 20)
						if c.Count > 0 then State.LobbyState.AutoDefenses = true end
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
					end)
					pctMinus.Activated:Connect(function()
						local c = defUiCfg(itemId)
						c.ZonePct = math.clamp((tonumber(c.ZonePct) or 50) - 10, 0, 100)
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
					end)
					pctPlus.Activated:Connect(function()
						local c = defUiCfg(itemId)
						c.ZonePct = math.clamp((tonumber(c.ZonePct) or 50) + 10, 0, 100)
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
					end)
					spotBtn.Activated:Connect(function()
						startDefensePicking(itemId, defItem.name)
						closeDefensePopup(true)
						pcall(function() Window:SetVisible(false) end)
					end)
					clearBtn.Activated:Connect(function()
						local c = defUiCfg(itemId)
						c.Spots = {}
						ConfigStore.MarkDirty()
						if refreshDefensePopup then refreshDefensePopup() end
						refreshDefenseMarkers()
					end)
					rowRefs[itemId] = {
						rowBg = rowBg,
						rankLbl = rankLbl,
						upBtn = upBtn,
						downBtn = downBtn,
						modeBtn = modeBtn,
						countLbl = countLbl,
						pctLbl = pctLbl,
						spotBtn = spotBtn,
						infoLbl = infoLbl,
					}
				end
			end
			local fullBtn = mkBtn(16, PANEL_H - 44, 140, 32, "เต็มทุกชนิด", Color3.fromRGB(36, 142, 94), 12)
			local clearAllBtn = mkBtn(164, PANEL_H - 44, 140, 32, "ล้างทั้งหมด (0)", Color3.fromRGB(44, 50, 68), 12)
			local doneBtn = mkBtn(312, PANEL_H - 44, 148, 32, "ปิด", Color3.fromRGB(56, 108, 224))
			fullBtn.Activated:Connect(function()
				for _, defItem in ipairs(DEFENSE_UI_ITEMS) do
					local capN = defUiCap(defItem.id)
					if capN then
						local c = defUiCfg(defItem.id)
						c.Count = math.clamp(math.floor(capN), 0, 20)
					end
				end
				State.LobbyState.AutoDefenses = true
				ConfigStore.MarkDirty()
				if refreshDefensePopup then refreshDefensePopup() end
			end)
			clearAllBtn.Activated:Connect(function()
				for _, defItem in ipairs(DEFENSE_UI_ITEMS) do
					defUiCfg(defItem.id).Count = 0
				end
				ConfigStore.MarkDirty()
				if refreshDefensePopup then refreshDefensePopup() end
			end)
			doneBtn.Activated:Connect(function() closeDefensePopup() end)
			refreshDefensePopup = function()
				if not (defensePopupGui and defensePopupGui.Parent) then return end
				syncAutoDefenseToggle()
				local masterOn = State.LobbyState.AutoDefenses == true
				masterBtn.Text = masterOn and "เปิด" or "ปิด"
				masterBtn.BackgroundColor3 = masterOn and Color3.fromRGB(36, 168, 108) or Color3.fromRGB(62, 68, 86)
				local anyCount = false
				local ord = ensureDefenseOrder()
				for posIdx, itemId in ipairs(ord) do
					local refs = rowRefs[itemId]
					if refs then
						local c = defUiCfg(itemId)
						if (tonumber(c.Count) or 0) > 0 then anyCount = true end
						refs.rowBg.Position = UDim2.new(0, 16, 0, DEF_ROW_START_Y + (posIdx - 1) * DEF_ROW_STEP_Y)
						refs.rowBg.BackgroundColor3 = (posIdx % 2 == 0) and Color3.fromRGB(35, 39, 56) or Color3.fromRGB(28, 31, 46)
						refs.rankLbl.Text = "#" .. tostring(posIdx)
						refs.upBtn.BackgroundColor3 = (posIdx > 1) and Color3.fromRGB(52, 58, 82) or Color3.fromRGB(34, 38, 52)
						refs.downBtn.BackgroundColor3 = (posIdx < #ord) and Color3.fromRGB(52, 58, 82) or Color3.fromRGB(34, 38, 52)
						local curM = (c.Mode == "Funnel" or c.Mode == "Zone" or c.Mode == "Custom") and c.Mode or "Auto"
						refs.modeBtn.Text = curM
						if curM == "Custom" then
							refs.modeBtn.BackgroundColor3 = Color3.fromRGB(180, 83, 9)
						elseif curM == "Zone" then
							refs.modeBtn.BackgroundColor3 = Color3.fromRGB(14, 116, 144)
						else
							refs.modeBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
						end
						refs.countLbl.Text = tostring(math.floor(tonumber(c.Count) or 0))
						refs.pctLbl.Text = tostring(math.floor(tonumber(c.ZonePct) or 50)) .. "%"
						refs.spotBtn.Text = "จิ้มจุด(" .. tostring(#c.Spots) .. ")"
						refs.infoLbl.Text = defUiInfo(itemId)
					end
				end
				if anyCount and not masterOn then
					pickHintLbl.Text = "ตั้งจำนวนวางไว้แล้วแต่ยังไม่ได้เปิดใช้ — กดปุ่ม เปิดใช้ Auto Defense ด้านบน"
					pickHintLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
				elseif not defensePickItemId then
					pickHintLbl.Text = "จิ้มจุด: กดปุ่มจิ้มจุดของชนิดนั้น แล้วคลิกที่พื้น 1 ครั้ง = ปักและจบเลย (คลิกขวา/Esc ยกเลิก)"
					pickHintLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
				end
			end
			masterBtn.Activated:Connect(function()
				State.LobbyState.AutoDefenses = not (State.LobbyState.AutoDefenses == true)
				ConfigStore.MarkDirty()
				if refreshDefensePopup then refreshDefensePopup() end
			end)
			refreshDefensePopup()
			refreshDefenseMarkers()
		end

		local autoPlaceTog, autoUpgradeTog
		autoPlaceTog = secPlace:AddToggle({
			Title = "Auto Place (วางอัตโนมัติ)",
			Default = ap.AutoPlace == true,
			Callback = function(v)
				ap.AutoPlace = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secPlace:AddToggle({
			Title = "Auto Start (กด Start ครั้งเดียว)",
			Description = "เป็นเจ้าของห้องในล็อบบี้แล้วกดเริ่มแมตช์ให้ครั้งเดียวต่อห้อง สำเร็จแล้วไม่กดซ้ำ (กดพลาดเกิน 10 วิค่อยกดใหม่)",
			Default = State.LobbyState.AutoStart == true,
			Callback = function(v)
				State.LobbyState.AutoStart = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		local shopLeft, shopRight = shopTab:AddTwoColumns()
		local secStadium = shopLeft:AddSection({ Title = "Heaven's Stadium (Shop & Defense)", LayoutOrder = 1 })
		local stadiumShopToggleApi = secStadium:AddToggle({
			Title = "Auto Stadium Shop (ซื้อของในร้านอัตโนมัติ)",
			Description = "ใช้ Tickets ซื้อเฉพาะไอเทมที่ติ๊กไว้ใน Add-on (กดเฟืองหน้าสวิตช์)",
			Default = State.LobbyState.AutoStadiumShop == true,
			Callback = function(v)
				State.LobbyState.AutoStadiumShop = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		do
			local shopAddon = stadiumShopToggleApi and stadiumShopToggleApi:CreateAddon()
			if shopAddon and type(shopAddon.Dropdown) == "function" then
				local SHOP_TIMINGS = { "BeforeVote", "AfterMatch", "Both" }
				shopAddon:Dropdown({
					Name = "ช่วงเวลาซื้อ",
					Options = SHOP_TIMINGS,
					Default = tostring(State.LobbyState.StadiumShopTiming or "BeforeVote"),
					IgnoreConfig = true,
					Callback = function(v)
						State.LobbyState.StadiumShopTiming = tostring(v or "BeforeVote")
						ConfigStore.MarkDirty()
					end,
				})
				local shopItemsList = {
					{ id = "arena_wall", name = "Wall" },
					{ id = "arena_barricade", name = "Crusader Decoy" },
					{ id = "arena_mine", name = "Pumpkin Mine" },
					{ id = "arena_air_cannon", name = "Air Cannon" },
					{ id = "arena_lighthouse", name = "Lighthouse" },
					{ id = "arena_gum_cannon", name = "Gum Cannon" },
					{ id = "arena_max_health", name = "Max Health" },
				}
				if type(State.LobbyState.StadiumShopItems) ~= "table" then
					State.LobbyState.StadiumShopItems = {}
				end
				local shopNames = {}
				local shopNameToId = {}
				local defaultSelected = {}
				for _, item in ipairs(shopItemsList) do
					table.insert(shopNames, item.name)
					shopNameToId[item.name] = item.id
					if State.LobbyState.StadiumShopItems[item.id] == true then
						table.insert(defaultSelected, item.name)
					end
				end
				shopAddon:Dropdown({
					Name = "ไอเทมที่จะซื้อ",
					Options = shopNames,
					Default = defaultSelected,
					Multi = true,
					IgnoreConfig = true,
					Callback = function(selected)
						local newMap = {}
						if type(selected) == "table" then
							for k, v in pairs(selected) do
								if v == true and type(k) == "string" and shopNameToId[k] then
									newMap[shopNameToId[k]] = true
								elseif type(v) == "string" and shopNameToId[v] then
									newMap[shopNameToId[v]] = true
								end
							end
						end
						State.LobbyState.StadiumShopItems = newMap
						ConfigStore.MarkDirty()
					end,
				})
			end
		end

		autoDefenseToggleApi = secStadium:AddToggle({
			Title = "Auto Defense (วาง Defense อัตโนมัติ)",
			Description = "วาง Defense ใน Heaven's Stadium ตามค่าที่ตั้งใน Add-on (กดเฟืองหน้าสวิตช์)",
			Default = State.LobbyState.AutoDefenses == true,
			Callback = function(v)
				State.LobbyState.AutoDefenses = (v == true)
				ConfigStore.MarkDirty()
				if refreshDefensePopup then refreshDefensePopup() end
			end,
		})
		do
			local defAddon = autoDefenseToggleApi and autoDefenseToggleApi:CreateAddon()
			if defAddon and type(defAddon.Dropdown) == "function" then
				local defNameToId = {}
				local defNames = {}
				for _, item in ipairs(DEFENSE_UI_ITEMS) do
					table.insert(defNames, item.name)
					defNameToId[item.name] = item.id
				end
				local selDefId = DEFENSE_UI_ITEMS[1].id
				local syncingDefUi = false
				local defSummaryPara, defModeDd, defCountSl, defZoneSl, defClearBtn

				local function formatDefSummary()
					local lines = {}
					for _, item in ipairs(DEFENSE_UI_ITEMS) do
						local c = defUiCfg(item.id)
						local cnt = tonumber(c.Count) or 0
						if cnt > 0 then
							local m = (c.Mode == "Funnel" or c.Mode == "Zone" or c.Mode == "Custom") and c.Mode or "Auto"
							local extra = (m == "Zone") and (" " .. tostring(math.floor(tonumber(c.ZonePct) or 50)) .. "%")
								or ((m == "Custom") and (" " .. tostring(#c.Spots) .. " จุด") or "")
							table.insert(lines, string.format("• %s: x%d (%s%s)", item.name, cnt, m, extra))
						end
					end
					if #lines == 0 then
						return "ยังไม่ได้ตั้งจำนวนวาง Defense"
					end
					return table.concat(lines, "\n")
				end

				local function syncDefControls()
					local c = defUiCfg(selDefId)
					local m = (c.Mode == "Funnel" or c.Mode == "Zone" or c.Mode == "Custom") and c.Mode or "Auto"
					syncingDefUi = true
					pcall(function()
						if defModeDd and type(defModeDd.UpdateSelection) == "function" then defModeDd:UpdateSelection(m) end
						if defCountSl and type(defCountSl.UpdateValue) == "function" then defCountSl:UpdateValue(tonumber(c.Count) or 0) end
						if defZoneSl then
							if type(defZoneSl.SetVisibility) == "function" then defZoneSl:SetVisibility(m == "Zone") end
							if type(defZoneSl.UpdateValue) == "function" then defZoneSl:UpdateValue(tonumber(c.ZonePct) or 50) end
						end
						if defClearBtn and type(defClearBtn.SetVisibility) == "function" then
							defClearBtn:SetVisibility(m == "Custom")
						end
						if defSummaryPara and type(defSummaryPara.UpdateBody) == "function" then
							defSummaryPara:UpdateBody(formatDefSummary())
						end
					end)
					syncingDefUi = false
				end

				if type(defAddon.Paragraph) == "function" then
					defSummaryPara = defAddon:Paragraph({
						Header = "สรุปการวาง Defense",
						Body = formatDefSummary(),
					})
				end
				defAddon:Dropdown({
					Name = "เลือก Defense",
					Options = defNames,
					Default = defNames[1],
					IgnoreConfig = true,
					Callback = function(v)
						selDefId = defNameToId[tostring(v)] or DEFENSE_UI_ITEMS[1].id
						syncDefControls()
					end,
				})
				defModeDd = defAddon:Dropdown({
					Name = "โหมดวาง",
					Options = { "Auto", "Funnel", "Zone", "Custom" },
					Default = "Auto",
					IgnoreConfig = true,
					Callback = function(v)
						if syncingDefUi then return end
						local c = defUiCfg(selDefId)
						c.Mode = tostring(v or "Auto")
						ConfigStore.MarkDirty()
						syncDefControls()
					end,
				})
				if type(defAddon.Slider) == "function" then
					defCountSl = defAddon:Slider({
						Name = "จำนวนที่วาง",
						Default = 0,
						Minimum = 0,
						Maximum = 10,
						Precision = 0,
						IgnoreConfig = true,
						Callback = function(v)
							if syncingDefUi then return end
							local c = defUiCfg(selDefId)
							c.Count = math.clamp(math.floor((tonumber(v) or 0) + 0.5), 0, 10)
							ConfigStore.MarkDirty()
							if defSummaryPara and type(defSummaryPara.UpdateBody) == "function" then
								pcall(defSummaryPara.UpdateBody, defSummaryPara, formatDefSummary())
							end
						end,
					})
					defZoneSl = defAddon:Slider({
						Name = "ระยะ Zone %",
						Default = 50,
						Minimum = 0,
						Maximum = 100,
						Precision = 0,
						IgnoreConfig = true,
						Callback = function(v)
							if syncingDefUi then return end
							local c = defUiCfg(selDefId)
							c.ZonePct = math.clamp(math.floor((tonumber(v) or 50) + 0.5), 0, 100)
							ConfigStore.MarkDirty()
							if defSummaryPara and type(defSummaryPara.UpdateBody) == "function" then
								pcall(defSummaryPara.UpdateBody, defSummaryPara, formatDefSummary())
							end
						end,
					})
				end
				if type(defAddon.Button) == "function" then
					defClearBtn = defAddon:Button({
						Name = "ล้างจุด Custom",
						Callback = function()
							local c = defUiCfg(selDefId)
							c.Spots = {}
							ConfigStore.MarkDirty()
							syncDefControls()
						end,
					})
				end
				if type(defAddon.Divider) == "function" then defAddon:Divider() end
				defAddon:Dropdown({
					Name = "Boosts (Extra Rewards) อัตโนมัติ",
					Description = "หน้าต่างใช้ Boosts ก่อนเริ่มรัน: เลือกให้กดใช้ทุกครั้ง / ไม่ใช้ทุกครั้ง / ถามเองไม่จัดการ",
					Options = { "ถามเอง (ไม่จัดการ)", "ใช้ Boosts ทุกครั้ง", "ไม่ใช้ทุกครั้ง" },
					Default = (State.LobbyState.BoostMode == "Use" and "ใช้ Boosts ทุกครั้ง") or (State.LobbyState.BoostMode == "Skip" and "ไม่ใช้ทุกครั้ง") or "ถามเอง (ไม่จัดการ)",
					IgnoreConfig = true,
					Callback = function(v)
						if v == "ใช้ Boosts ทุกครั้ง" then
							State.LobbyState.BoostMode = "Use"
						elseif v == "ไม่ใช้ทุกครั้ง" then
							State.LobbyState.BoostMode = "Skip"
						else
							State.LobbyState.BoostMode = "Manual"
						end
						ConfigStore.MarkDirty()
					end,
				})
				syncDefControls()
			end
		end

		local secSummerShop = shopRight:AddSection({ Title = "Summer Event Shop", LayoutOrder = 1 })
		local summerRefreshFn = nil
		local summerShopToggleApi = secSummerShop:AddToggle({
			Title = "Auto Summer Shop (ซื้อของร้านค้าอีเว้น Summer)",
			Description = "ซื้อ Trait Reroll / ของจาก Traveling Merchant (Summer) และ Summer Market (ตั้งค่าที่เฟืองหน้าสวิตช์)",
			Default = State.LobbyState.AutoSummerShop == true,
			Callback = function(v)
				State.LobbyState.AutoSummerShop = (v == true)
				ConfigStore.MarkDirty()
				if v == true and SummerShopService and type(SummerShopService.BuySelectedOnce) == "function" then
					task.spawn(function()
						pcall(SummerShopService.BuySelectedOnce)
						if summerRefreshFn then pcall(summerRefreshFn) end
					end)
				end
			end,
		})
		do
			local sumAddon = summerShopToggleApi and summerShopToggleApi:CreateAddon()
			if sumAddon and type(sumAddon.Dropdown) == "function" then
				local statusPara
				local merchDd
				local merchLabelToKey = {}
				local lastMerchSig = ""

				local function getSummaryText()
					if SummerShopService and type(SummerShopService.GetStatusSummary) == "function" then
						local ok, txt = pcall(SummerShopService.GetStatusSummary)
						if ok and type(txt) == "string" then
							return txt
						end
					end
					return "ไม่พบ SummerShopService"
				end
				local function refreshStatusPara()
					if statusPara and type(statusPara.UpdateBody) == "function" then
						pcall(statusPara.UpdateBody, statusPara, getSummaryText())
					end
				end

				local function buildMerchantOptions()
					local opts = {}
					local defSel = {}
					table.clear(merchLabelToKey)
					if type(State.LobbyState.SummerMerchantItems) ~= "table" then
						State.LobbyState.SummerMerchantItems = {}
					end
					local merchCat = {}
					if SummerShopService and type(SummerShopService.GetMerchantCatalog) == "function" then
						local okM, resM = pcall(SummerShopService.GetMerchantCatalog)
						if okM and type(resM) == "table" then
							merchCat = resM
						end
					end
					if #merchCat == 0 then
						table.insert(opts, "(รอข้อมูลร้านอัตโนมัติใน Lobby)")
					else
						for _, entry in ipairs(merchCat) do
							local label = string.format("%s (%d %s | เหลือ %s)", tostring(entry.name), tonumber(entry.costAmount) or 0, tostring(entry.costId or ""), tostring(entry.remaining))
							table.insert(opts, label)
							merchLabelToKey[label] = entry.key
							if State.LobbyState.SummerMerchantItems[entry.key] == true then
								table.insert(defSel, label)
							end
						end
					end
					return opts, defSel
				end

				local function refreshAllUi()
					local newOpts, newDef = buildMerchantOptions()
					local sig = table.concat(newOpts, "\x1f")
					if merchDd and sig ~= lastMerchSig then
						lastMerchSig = sig
						if type(merchDd.SetValues) == "function" then
							pcall(merchDd.SetValues, merchDd, newOpts, newDef)
						elseif type(merchDd.UpdateOptions) == "function" then
							pcall(merchDd.UpdateOptions, merchDd, newOpts)
						end
					end
					refreshStatusPara()
				end
				summerRefreshFn = refreshAllUi

				if type(sumAddon.Paragraph) == "function" then
					statusPara = sumAddon:Paragraph({
						Header = "สถานะร้านค้า Summer",
						Body = getSummaryText(),
					})
				end

				local initMerchOpts, initMerchDef = buildMerchantOptions()
				lastMerchSig = table.concat(initMerchOpts, "\x1f")
				merchDd = sumAddon:Dropdown({
					Name = "เลือกไอเทม Traveling Merchant (Summer)",
					Options = initMerchOpts,
					Default = initMerchDef,
					Multi = true,
					IgnoreConfig = true,
					Callback = function(selected)
						local newMap = {}
						if type(selected) == "table" then
							for k, v in pairs(selected) do
								if v == true and type(k) == "string" and merchLabelToKey[k] then
									newMap[merchLabelToKey[k]] = true
								elseif type(v) == "string" and merchLabelToKey[v] then
									newMap[merchLabelToKey[v]] = true
								end
							end
						end
						State.LobbyState.SummerMerchantItems = newMap
						ConfigStore.MarkDirty()
						refreshStatusPara()
					end,
				})

				local catalog = {}
				if SummerShopService and type(SummerShopService.GetCatalog) == "function" then
					local okC, resC = pcall(SummerShopService.GetCatalog)
					if okC and type(resC) == "table" then
						catalog = resC
					end
				end
				if #catalog == 0 then
					catalog = {
						{ id = "capsule_summer2", name = "Sunny Star", cost = 150 },
						{ id = "aqua_staff", name = "Lotus Scepter", cost = 5000 },
						{ id = "darkness_sword", name = "Crusader Sword", cost = 5000 },
						{ id = "ishmael_hat", name = "Captain's Hat", cost = 5000 },
						{ id = "marco_belt", name = "Phoenix Belt", cost = 5000 },
						{ id = "megumin_staff", name = "Staff of Explosions", cost = 5000 },
						{ id = "enel_drums", name = "Raijin Drums", cost = 5000 },
					}
				end
				if type(State.LobbyState.SummerShopItems) ~= "table" then
					State.LobbyState.SummerShopItems = {}
				end
				local optionLabels = {}
				local labelToId = {}
				local defaultSelected = {}
				for _, item in ipairs(catalog) do
					local label = string.format("%s (%d)", tostring(item.name or item.id), tonumber(item.cost) or 0)
					table.insert(optionLabels, label)
					labelToId[label] = item.id
					if State.LobbyState.SummerShopItems[item.id] == true then
						table.insert(defaultSelected, label)
					end
				end

				sumAddon:Dropdown({
					Name = "เลือกไอเทม Summer Market",
					Options = optionLabels,
					Default = defaultSelected,
					Multi = true,
					IgnoreConfig = true,
					Callback = function(selected)
						local newMap = {}
						if type(selected) == "table" then
							for k, v in pairs(selected) do
								if v == true and type(k) == "string" and labelToId[k] then
									newMap[labelToId[k]] = true
								elseif type(v) == "string" and labelToId[v] then
									newMap[labelToId[v]] = true
								end
							end
						end
						State.LobbyState.SummerShopItems = newMap
						ConfigStore.MarkDirty()
						refreshStatusPara()
					end,
				})

				sumAddon:Dropdown({
					Name = "จำนวนซื้อต่อครั้ง (Sunny Star)",
					Options = { "1", "10", "100" },
					Default = tostring(tonumber(State.LobbyState.SummerShopBuyAmount) or 1),
					IgnoreConfig = true,
					Callback = function(v)
						local n = tonumber(v) or 1
						if n ~= 1 and n ~= 10 and n ~= 100 then n = 1 end
						State.LobbyState.SummerShopBuyAmount = n
						ConfigStore.MarkDirty()
						refreshStatusPara()
					end,
				})

				if type(sumAddon.Button) == "function" then
					sumAddon:Button({
						Name = "ซื้อไอเทมที่เลือกตอนนี้เลย",
						Callback = function()
							if SummerShopService and type(SummerShopService.BuySelectedOnce) == "function" then
								task.spawn(function()
									local okB, bought, skipped, msg = pcall(SummerShopService.BuySelectedOnce)
									refreshAllUi()
									if okB then
										Window:Notify({
											Title = "Summer Event Shop",
											Content = tostring(msg or string.format("ซื้อสำเร็จ %d / ข้าม %d", tonumber(bought) or 0, tonumber(skipped) or 0)),
											Duration = 5,
										})
									end
								end)
							end
						end,
					})
				end

				-- Subscribe to live updates & auto-refresh on startup
				if SummerShopService then
					if type(SummerShopService.OnChanged) == "function" then
						local unsub = SummerShopService.OnChanged(refreshAllUi)
						if Lifecycle and type(Lifecycle.OnCleanup) == "function" and type(unsub) == "function" then
							Lifecycle.OnCleanup(unsub)
						end
					end
					if type(SummerShopService.RefreshMerchantShop) == "function" then
						task.spawn(function()
							pcall(SummerShopService.RefreshMerchantShop)
							refreshAllUi()
						end)
					end
				end
			end
		end

		secPlace:AddSlider({
			Title = "Auto Place เริ่ม Wave ที่",
			Min = 1,
			Max = 100,
			Increment = 1,
			Rounding = 0,
			Default = tonumber(ap.AutoPlaceWave) or 1,
			Callback = function(v)
				ap.AutoPlaceWave = math.clamp(math.floor((tonumber(v) or 1) + 0.5), 1, 999)
				ConfigStore.MarkDirty()
			end,
		})

		autoUpgradeTog = secPlace:AddToggle({
			Title = "Auto Upgrade (อัปเกรดอัตโนมัติ)",
			Default = ap.AutoUpgrade == true,
			Callback = function(v)
				ap.AutoUpgrade = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secPlace:AddToggle({
			Title = "Auto Sell Farm Last Wave",
			Description = "ขายฟาร์มทั้งหมดในเวฟสุดท้ายของด่าน",
			Default = ap.AutoSellFarmLastWave == true,
			Callback = function(v)
				ap.AutoSellFarmLastWave = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		local secRed = apRight:AddSection({ Title = "วางบนถนน (Red Zone)", LayoutOrder = 3 })
		secRed:AddToggle({
			Title = "วางบนถนนได้ (ตอนวางเอง)",
			Description = "เปิด = ข้ามข้อห้ามวางบนถนนเวลาวางด้วยมือ",
			Default = ap.PlaceInRedZone == true,
			Callback = function(v)
				ap.PlaceInRedZone = (v == true)
				ConfigStore.MarkDirty()
				pcall(function() Signals.ZoneChanged:Fire() end)
			end,
		})

		if MacroService and State.MacroState then
			local mc = State.MacroState
			local secMacro = apLeft:AddSection({ Title = "Macro (ลำดับวาง/อัปเอง)", LayoutOrder = 2 })
			pcall(function() secMacro.Frame:SetAttribute("ElumiaKeepGroup", "AutoPlaceMacro") end)
			MacroService.StatusCallback = nil
			local function refreshMacroSummary() end

			local macroHeadSwitchRefresh = nil
			local macroEnableToggleApi = nil
			macroEnableToggleApi = secMacro:AddToggle({
				Title = "ใช้ Macro",
				Description = "เล่นตามลำดับวาง/อัปเกรดที่ตั้งไว้แทนการวางอัตโนมัติปกติ",
				Default = mc.Enabled == true,
				Callback = function(v)
					mc.Enabled = (v == true)
					MacroService.ResetPlayback()
					ConfigStore.MarkDirty()
					refreshMacroSummary()
					if macroHeadSwitchRefresh then pcall(macroHeadSwitchRefresh) end
				end,
			})
			local macroAddon = macroEnableToggleApi and macroEnableToggleApi:CreateAddon()
			if macroAddon and type(macroAddon.Toggle) == "function" then
				macroAddon:Toggle({
					Name = "วนลำดับเมื่อจบ (Loop)",
					Default = mc.Loop == true,
					IgnoreConfig = true,
					Callback = function(v)
						mc.Loop = (v == true)
						ConfigStore.MarkDirty()
					end,
				})
				macroAddon:Toggle({
					Name = "จบลำดับแล้วเล่นต่อเอง",
					Description = "เมื่อเล่น Macro ครบทุกขั้นแล้ว ให้ Auto Place/Upgrade ทำงานต่ออัตโนมัติ",
					Default = mc.ContinueAutoPlay == true,
					IgnoreConfig = true,
					Callback = function(v)
						mc.ContinueAutoPlay = (v == true)
						if v == true then
							ap.AutoPlace = true
							ap.AutoUpgrade = true
							if autoPlaceTog and autoPlaceTog.Set then pcall(autoPlaceTog.Set, autoPlaceTog, true) end
							if autoUpgradeTog and autoUpgradeTog.Set then pcall(autoUpgradeTog.Set, autoUpgradeTog, true) end
						end
						ConfigStore.MarkDirty()
					end,
				})
			end

			-- ===== หน้าต่างตั้งค่า Macro (แบบ backup128: แก้ลำดับขั้น วาง/อัป/ขาย ราย Slot + ตัวที่ + Lv + จุด Custom) =====
		local zs = setmetatable({}, {
			__index = function(_, k)
				if k == "MacroEnabled" then return mc.Enabled end
				if k == "MacroLoop" then return mc.Loop end
				if k == "MacroPlayOn" then return mc.ContinueAutoPlay end
				if k == "MacroSteps" then
					local em = mc.EditMode
					if type(em) == "string" and em ~= "" and em ~= "Default" then
						mc.StepsByMode = mc.StepsByMode or {}
						mc.StepsByMode[em] = mc.StepsByMode[em] or {}
						return mc.StepsByMode[em]
					end
					return mc.Steps
				end
				return ap[k]
			end,
			__newindex = function(_, k, v)
				if k == "MacroEnabled" then
					local em = mc.EditMode
					if type(em) == "string" and em ~= "" and em ~= "Default" then
						mc.EnabledByMode = mc.EnabledByMode or {}
						mc.EnabledByMode[em] = (v == true)
						return
					end
					mc.Enabled = v
					return
				end
				if k == "MacroLoop" then mc.Loop = v; return end
				if k == "MacroPlayOn" then mc.ContinueAutoPlay = v; return end
				if k == "MacroSteps" then
					local em = mc.EditMode
					if type(em) == "string" and em ~= "" and em ~= "Default" then
						mc.StepsByMode = mc.StepsByMode or {}
						mc.StepsByMode[em] = v or {}
						return
					end
					mc.Steps = v or {}
					return
				end
				ap[k] = v
			end,
		})
		local zoneSelVals = { GroundZonePct = ap.GroundZonePct or 50, HillZonePct = ap.HillZonePct or 50, FarmZonePct = ap.FarmZonePct or 100 }
		local macroPopupGui = nil
		local activeSliderDrag = nil
		local UISMacro = game:GetService("UserInputService")
		UISMacro.InputChanged:Connect(function(input)
			if activeSliderDrag and input.UserInputType == Enum.UserInputType.MouseMovement then
				activeSliderDrag.update(input.Position.X)
			end
		end)
		UISMacro.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				activeSliderDrag = nil
			end
		end)
		local macroMainHidden = false
		local function setMainWindowVisible(vis)
			if type(Window) == "table" and type(Window.SetVisible) == "function" then
				pcall(function() Window:SetVisible(vis) end)
			end
		end
		local macroSelSlot, macroSelCopy, macroSelAct, macroSelLvl = 1, 1, "place", 1
		local function macroCostScale()
			local df = workspace:FindFirstChild("_DATA")
			if not df then return 1 end
			local lm = df:FindFirstChild("LevelModifiers")
			local pcs = lm and lm:FindFirstChild("player_cost_scale")
			if not pcs then
				local gm = df:FindFirstChild("GameModifiers")
				pcs = gm and gm:FindFirstChild("player_cost_scale")
			end
			local scale = (pcs and tonumber(pcs.Value)) or 1
			local lp0 = Services.LocalPlayer
			local neg = lp0 and tonumber(lp0:GetAttribute("_negate_high_cost")) or 0
			if neg > 0 then scale = math.min(scale, 1) end
			return math.max(0, scale)
		end
		local function macroStepCost(stp)
			local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(stp.slot)]
			if not inf then return 0 end
			local scale = macroCostScale()
			if stp.act == "upg" then
				local total = 0
				local target = math.clamp(math.floor(tonumber(stp.lvl) or 1), 1, 99)
				if type(inf.upgrades) == "table" then
					for lv = 1, math.min(target, #inf.upgrades) do
						total += (tonumber(inf.upgrades[lv].cost) or 0) * scale
					end
				end
				return total
			end
			return (tonumber(inf.cost) or 0) * scale
		end
		local function macroUnitLabel(slot)
			local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slot)]
			if inf then return string.format("Slot %d — %s", slot, tostring(inf.name or inf.id)) end
			return string.format("Slot %d (ว่าง)", slot)
		end
		local function selMaxLvl()
			local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(macroSelSlot)]
			local m = inf and type(inf.upgrades) == "table" and #inf.upgrades or 0
			return math.max(1, m)
		end
		local SLOT_COLORS = {
			Color3.fromRGB(249, 115, 22),
			Color3.fromRGB(59, 130, 246),
			Color3.fromRGB(34, 197, 94),
			Color3.fromRGB(168, 85, 247),
			Color3.fromRGB(239, 68, 68),
			Color3.fromRGB(20, 184, 166),
		}
		local function closeMacroPopup()
			activeSliderDrag = nil
			macroHeadSwitchRefresh = nil
			macroMainHidden = false
			if macroPopupGui then
				pcall(function() macroPopupGui:Destroy() end)
				macroPopupGui = nil
			end
		end
		local function openMacroPopup()
			if type(setthreadidentity) == "function" then setthreadidentity(8) end
			closeMacroPopup()
			local hui = type(gethui) == "function" and gethui() or nil
			local cg = game:GetService("CoreGui")
			local lp = Services.LocalPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			local hubGui = (hui and hui:FindFirstChild("LuminaUI_ElumiaHub")) or (cg and cg:FindFirstChild("LuminaUI_ElumiaHub"))
			pcall(function()
				for _, gName in ipairs({ "__AA_StadiumShopPopup", "__AA_DefensePopup", "__AA_MacroSetupPopup", "ElumiaDungeonManagerUI" }) do
					local gh = hubGui and hubGui:FindFirstChild(gName); if gh then gh:Destroy() end
					local g0 = hui and hui:FindFirstChild(gName); if g0 then g0:Destroy() end
					local g1 = cg and cg:FindFirstChild(gName); if g1 then g1:Destroy() end
					local g2 = pg and pg:FindFirstChild(gName); if g2 then g2:Destroy() end
				end
			end)
			zoneSelVals = { GroundZonePct = ap.GroundZonePct or 50, HillZonePct = ap.HillZonePct or 50, FarmZonePct = ap.FarmZonePct or 100 }
			local gui
			if hubGui then
				local ov = Instance.new("Frame")
				ov.Name = "__AA_MacroSetupPopup"
				ov.Size = UDim2.new(1, 0, 1, 0)
				ov.BackgroundTransparency = 1
				ov.ZIndex = 200
				ov.Parent = hubGui
				gui = ov
			else
				local targetParent = hui or cg or pg
				if not targetParent then return end
				local sg = Instance.new("ScreenGui")
				sg.Name = "__AA_MacroSetupPopup"
				sg.ResetOnSpawn = false
				sg.DisplayOrder = 2147483645
				sg.IgnoreGuiInset = true
				sg.ZIndexBehavior = Enum.ZIndexBehavior.Global
				if not pcall(function() sg.Parent = targetParent end) and pg then sg.Parent = pg end
				gui = sg
			end
			macroPopupGui = gui
			pcall(function() Lifecycle.TrackInstance(gui) end)
			local dim = Instance.new("TextButton")
			dim.Name = "Dim"
			dim.Size = UDim2.new(1, 0, 1, 0)
			dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			dim.BackgroundTransparency = 0.45
			dim.BorderSizePixel = 0
			dim.Text = ""
			dim.AutoButtonColor = false
			dim.Active = true
			dim.Modal = true
			dim.Parent = gui
			local camMob = workspace.CurrentCamera
			local vpMob = camMob and camMob.ViewportSize or Vector2.new(800, 600)
			local mobScale = math.clamp(math.min((vpMob.X - 24) / 440, (vpMob.Y - 28) / 492), 0.55, 0.92)
			local panelShadow = Instance.new("Frame")
			panelShadow.Name = "PanelShadow"
			panelShadow.Size = UDim2.new(0, 440, 0, 492)
			panelShadow.Position = UDim2.new(0.5, 6, 0.5, 10)
			panelShadow.AnchorPoint = Vector2.new(0.5, 0.5)
			panelShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			panelShadow.BackgroundTransparency = 0.45
			panelShadow.BorderSizePixel = 0
			panelShadow.Parent = gui
			local psScale = Instance.new("UIScale"); psScale.Scale = mobScale; psScale.Parent = panelShadow
			local psCorner = Instance.new("UICorner")
			psCorner.CornerRadius = UDim.new(0, 14)
			psCorner.Parent = panelShadow
			local panel = Instance.new("Frame")
			panel.Name = "Panel"
			panel.Size = UDim2.new(0, 440, 0, 492)
			panel.Position = UDim2.new(0.5, 0, 0.5, 0)
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.BackgroundColor3 = Color3.fromRGB(13, 13, 13)
			panel.BackgroundTransparency = 0.06
			panel.BorderSizePixel = 0
			panel.Active = true
			panel.Parent = gui
			pcall(function() gui:SetAttribute("AA_Test_Owner", true) end)
			local pScale = Instance.new("UIScale"); pScale.Scale = mobScale; pScale.Parent = panel
			local pCorner = Instance.new("UICorner")
			pCorner.CornerRadius = UDim.new(0, 12)
			pCorner.Parent = panel
			local pStroke = Instance.new("UIStroke")
			pStroke.Color = Color3.fromRGB(255, 255, 255)
			pStroke.Thickness = 1
			pStroke.Transparency = 0.82
			pStroke.Parent = panel
			local function mkBtn(parent, x, y, w, h, text, bg)
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(0, w, 0, h)
				b.Position = UDim2.new(0, x, 0, y)
				b.BackgroundColor3 = bg
				b.Text = text
				b.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				b.TextSize = 13
				b.TextColor3 = Color3.fromRGB(255, 255, 255)
				b.AutoButtonColor = true
				b.Parent = parent
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0, 8)
				bc.Parent = b
				local bs = Instance.new("UIStroke")
				bs.Color = Color3.fromRGB(255, 255, 255)
				bs.Transparency = 0.86
				bs.Thickness = 1
				bs.Parent = b
				return b
			end
			local function mkSwitch(parent, x, y, w, h, getState, onToggle)
				local bg = Instance.new("TextButton")
				bg.Size = UDim2.new(0, w, 0, h)
				bg.Position = UDim2.new(0, x, 0, y)
				bg.AutoButtonColor = false
				bg.Text = ""
				bg.Parent = parent
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0.5, 0)
				bc.Parent = bg
				local knob = Instance.new("Frame")
				knob.Size = UDim2.new(0, h - 6, 0, h - 6)
				knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				knob.Parent = bg
				local kc = Instance.new("UICorner")
				kc.CornerRadius = UDim.new(0.5, 0)
				kc.Parent = knob
				local function refresh()
					local on = getState() == true
					bg.BackgroundColor3 = on and Color3.fromRGB(36, 168, 108) or Color3.fromRGB(62, 68, 86)
					knob.Position = UDim2.new(0, on and (w - h + 2) or 3, 0, 3)
				end
				bg.Activated:Connect(function()
					onToggle()
					refresh()
				end)
				refresh()
				return refresh, bg
			end
			local catalogCache = nil
			local function findAssetId(t, depth)
				if type(t) ~= "table" or depth > 2 then return nil end
				for _, v in pairs(t) do
					if type(v) == "string" and string.find(v, "rbxassetid://", 1, true) then return v end
				end
				for _, v in pairs(t) do
					if type(v) == "table" then
						local f = findAssetId(v, depth + 1)
						if f then return f end
					end
				end
				return nil
			end
			local function unitImageFor(info)
				if not info then return nil end
				local direct = findAssetId(info.raw, 0) or findAssetId(info, 0)
				if direct then return direct end
				if GameCatalog and type(GameCatalog.GetUnits) == "function" then
					if not catalogCache then
						local okU, catalog = pcall(function() return GameCatalog.GetUnits() end)
						if okU and type(catalog) == "table" then catalogCache = catalog end
					end
					if catalogCache then
						local entry = catalogCache[info.id] or catalogCache[string.lower(tostring(info.id))]
						if type(entry) == "table" then return findAssetId(entry, 0) end
					end
				end
				return nil
			end
			-- รูปยูนิตจริง: โคลน ViewportFrame จากการ์ดในแถบวางของเกม (spawn_units) ถ้ามีโมเดลอยู่ข้างใน
			local function hotbarViewForSlot(slot)
				local lp2 = Services.LocalPlayer
				local pg2 = lp2 and lp2:FindFirstChildOfClass("PlayerGui")
				local su = pg2 and pg2:FindFirstChild("spawn_units")
				local lives = su and su:FindFirstChild("Lives")
				local frame1 = lives and lives:FindFirstChild("Frame")
				local unitsF = frame1 and frame1:FindFirstChild("Units")
				local btn = unitsF and unitsF:FindFirstChild(tostring(slot))
				local main = btn and btn:FindFirstChild("Main")
				return main and main:FindFirstChild("View") or nil
			end
			local function applyUnitIcon(iconParent, letterLbl, info, slot)
				if slot then
					local view = hotbarViewForSlot(slot)
					if view and view:IsA("ViewportFrame") then
						local hasModel = false
						for _, d in ipairs(view:GetDescendants()) do
							if d:IsA("Model") then hasModel = true; break end
						end
						if hasModel then
							local clone = view:Clone()
							clone.Size = UDim2.new(1, 0, 1, 0)
							clone.BackgroundTransparency = 1
							clone.Parent = iconParent
							if letterLbl then letterLbl.Visible = false end
							return
						end
					end
				end
				local asset = unitImageFor(info)
				if asset then
					local img = Instance.new("ImageLabel")
					img.Name = "UnitImg"
					img.Size = UDim2.new(1, 0, 1, 0)
					img.BackgroundTransparency = 1
					img.Image = asset
					img.ScaleType = Enum.ScaleType.Fit
					img.Parent = iconParent
					if letterLbl then letterLbl.Visible = false end
				end
			end
			local title = Instance.new("TextLabel")
			title.Name = "Title"
			title.Size = UDim2.new(0, 220, 0, 24)
			title.Position = UDim2.new(0, 16, 0, 10)
			title.BackgroundTransparency = 1
			title.Text = "Macro"
			title.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
			title.TextSize = 17
			title.TextColor3 = Color3.fromRGB(255, 255, 255)
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.Parent = panel
			local sub = Instance.new("TextLabel")
			sub.Name = "Sub"
			sub.Size = UDim2.new(0, 220, 0, 16)
			sub.Position = UDim2.new(0, 16, 0, 36)
			sub.BackgroundTransparency = 1
			sub.Text = "บอทวาง/อัปตามลำดับขั้นในแมตช์"
			sub.Font = Enum.Font.Gotham
			sub.TextSize = 11
			sub.TextColor3 = Color3.fromRGB(180, 188, 205)
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.Parent = panel
			local function refreshModeHeader()
				local curM = tostring(mc.EditMode or "Default")
				local cnt = type(zs.MacroSteps) == "table" and #zs.MacroSteps or 0
				sub.Text = "โหมด: " .. curM .. " (" .. tostring(cnt) .. " ขั้น)"
			end
			macroHeadSwitchRefresh = nil
			local closeBtn = mkBtn(panel, 388, 9, 36, 36, "X", Color3.fromRGB(185, 28, 28))
			closeBtn.Activated:Connect(function() closeMacroPopup() end)
			local editingIdx, rebuildSteps, refreshTeamTiles, refreshEditorMode, updateCopyLabel, refreshLvlColor = nil, nil, nil, nil, nil, nil
			local modeBtn = mkBtn(panel, 100, 12, 272, 26, "โหมด: " .. tostring(mc.EditMode or "Default") .. " v", Color3.fromRGB(36, 44, 66))
			modeBtn.Name = "MacroModeSelect"
			modeBtn.TextSize = 12
			local modeDrop = Instance.new("ScrollingFrame")
			modeDrop.Name = "MacroModeDropdown"
			modeDrop.Size = UDim2.new(0, 272, 0, 220)
			modeDrop.Position = UDim2.new(0, 100, 0, 40)
			modeDrop.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
			modeDrop.BorderSizePixel = 0
			modeDrop.ScrollBarThickness = 4
			modeDrop.CanvasSize = UDim2.new(0, 0, 0, 0)
			modeDrop.AutomaticCanvasSize = Enum.AutomaticSize.Y
			modeDrop.Visible = false
			modeDrop.ZIndex = 60
			modeDrop.Parent = panel
			local mdCorner = Instance.new("UICorner")
			mdCorner.CornerRadius = UDim.new(0, 8)
			mdCorner.Parent = modeDrop
			local mdStroke = Instance.new("UIStroke")
			mdStroke.Color = Color3.fromRGB(70, 95, 160)
			mdStroke.Thickness = 1
			mdStroke.Parent = modeDrop
			local mdLayout = Instance.new("UIListLayout")
			mdLayout.Padding = UDim.new(0, 2)
			mdLayout.Parent = modeDrop
			local mdPad = Instance.new("UIPadding")
			mdPad.PaddingTop = UDim.new(0, 4)
			mdPad.PaddingBottom = UDim.new(0, 4)
			mdPad.PaddingLeft = UDim.new(0, 4)
			mdPad.PaddingRight = UDim.new(0, 4)
			mdPad.Parent = modeDrop
			local modeChoices = mc.Modes or { "Default", "Story", "Infinite", "Legend Stage", "Raid", "Event", "Challenge", "Infinity Tower", "Misty Tower", "Portal", "Heaven's Stadium", "Dungeon" }
			for idxM, mName in ipairs(modeChoices) do
				local opt = Instance.new("TextButton")
				opt.Name = "Opt_" .. tostring(idxM)
				opt.Size = UDim2.new(1, 0, 0, 26)
				opt.BackgroundColor3 = (mc.EditMode == mName) and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(30, 35, 50)
				opt.Text = mName
				opt.Font = Enum.Font.GothamSemibold
				opt.TextSize = 11
				opt.TextColor3 = Color3.fromRGB(240, 244, 255)
				opt.AutoButtonColor = false
				opt.BorderSizePixel = 0
				opt.LayoutOrder = idxM
				opt.ZIndex = 61
				opt.Parent = modeDrop
				local oc = Instance.new("UICorner")
				oc.CornerRadius = UDim.new(0, 5)
				oc.Parent = opt
				opt.Activated:Connect(function()
					mc.EditMode = mName
					editingIdx = nil
					modeBtn.Text = "โหมด: " .. mName .. " v"
					modeDrop.Visible = false
					ConfigStore.MarkDirty()
					refreshModeHeader()
					if MacroService and MacroService.ResetPlayback then pcall(MacroService.ResetPlayback) end
					if rebuildSteps then rebuildSteps() end
					if refreshMacroSummary then refreshMacroSummary() end
					if refreshTeamTiles then refreshTeamTiles() end
					if refreshEditorMode then refreshEditorMode() end
					if updateCopyLabel then updateCopyLabel() end
					if refreshLvlColor then refreshLvlColor() end
				end)
			end
			local autoMode = (MacroService and MacroService.DetectCurrentMatchMode and MacroService.DetectCurrentMatchMode())
				or (State and State.LobbyState and State.LobbyState.Mode)
			if type(autoMode) == "string" and autoMode ~= "" then
				for _, mOpt in ipairs(modeChoices) do
					if mOpt == autoMode then
						mc.EditMode = autoMode
						modeBtn.Text = "โหมด: " .. autoMode .. " v"
						break
					end
				end
			end
			refreshModeHeader()
			modeBtn.Activated:Connect(function()
				modeDrop.Visible = not modeDrop.Visible
				if modeDrop.Visible then
					for _, ch in ipairs(modeDrop:GetChildren()) do
						if ch:IsA("TextButton") then
							ch.BackgroundColor3 = (ch.Text == (mc.EditMode or "Default")) and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(30, 35, 50)
						end
					end
				end
			end)
			-- แถบแท็บแบบsegmented: ลำดับ | ตำแหน่งวาง | สกิล
			local tabBar = Instance.new("Frame")
			tabBar.Name = "TabBar"
			tabBar.Size = UDim2.new(0, 412, 0, 34)
			tabBar.Position = UDim2.new(0, 14, 0, 62)
			tabBar.BackgroundColor3 = Color3.fromRGB(22, 25, 36)
			tabBar.BorderSizePixel = 0
			tabBar.Parent = panel
			local tbCorner = Instance.new("UICorner")
			tbCorner.CornerRadius = UDim.new(0, 8)
			tbCorner.Parent = tabBar
			local function makeTabBtn(x, text, isActive)
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(0, 128, 0, 28)
				b.Position = UDim2.new(0, x, 0, 3)
				b.BackgroundColor3 = isActive and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(28, 32, 46)
				b.Text = text
				b.Font = Enum.Font.GothamBold
				b.TextSize = 13
				b.TextColor3 = isActive and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 185, 210)
				b.AutoButtonColor = false
				b.BorderSizePixel = 0
				b.Parent = tabBar
				local bc3 = Instance.new("UICorner")
				bc3.CornerRadius = UDim.new(0, 6)
				bc3.Parent = b
				return b
			end
			local seqTabBtn = makeTabBtn(8, "ลำดับ 0", true)
			seqTabBtn.Name = "SeqTabHit"
			local posTabBtn = makeTabBtn(142, "ตำแหน่งวาง", false)
			posTabBtn.Name = "PosTabHit"
			local skillTabBtn = makeTabBtn(276, "สกิล", false)
			skillTabBtn.Name = "SkillTabHit"
			local tabCountLbl = seqTabBtn
			local posTabLbl = posTabBtn
			local listFrame = Instance.new("ScrollingFrame")
			listFrame.Name = "StepList"
			listFrame.Size = UDim2.new(1, -28, 0, 216)
			listFrame.Position = UDim2.new(0, 14, 0, 104)
			listFrame.BackgroundTransparency = 1
			listFrame.BorderSizePixel = 0
			listFrame.ScrollBarThickness = 8
			listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
			listFrame.Parent = panel
			local listPad = Instance.new("UIPadding")
			listPad.PaddingLeft = UDim.new(0, 7)
			listPad.PaddingRight = UDim.new(0, 7)
			listPad.PaddingTop = UDim.new(0, 7)
			listPad.PaddingBottom = UDim.new(0, 7)
			listPad.Parent = listFrame
			local listLayout = Instance.new("UIListLayout")
			listLayout.Padding = UDim.new(0, 5)
			listLayout.SortOrder = Enum.SortOrder.LayoutOrder
			listLayout.Parent = listFrame
			listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			-- หน้า "ตำแหน่งวาง": แผนที่ตัวอย่างเส้นทางเดียว + สไลเดอร์ % ฟาร์ม/ตัวพื้น/ตัวเนิน (ผูก ZoneState % เดิม)
			local posPage = Instance.new("Frame")
			posPage.Name = "PosPage"
			posPage.Position = UDim2.new(0, 14, 0, 104)
			posPage.Size = UDim2.new(0, 412, 0, 380)
			posPage.BackgroundTransparency = 1
			posPage.BorderSizePixel = 0
			posPage.Visible = false
			posPage.Parent = panel
			local mapFrame = Instance.new("Frame")
			mapFrame.Name = "MapPreview"
			mapFrame.Size = UDim2.new(1, 0, 0, 200)
			mapFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
			mapFrame.BorderSizePixel = 0
			mapFrame.ClipsDescendants = true
			mapFrame.Parent = posPage
			local mc0 = Instance.new("UICorner")
			mc0.CornerRadius = UDim.new(0, 8)
			mc0.Parent = mapFrame
			local function lanePointsLocal()
				local bases = workspace:FindFirstChild("_BASES")
				local pve = bases and bases:FindFirstChild("pve")
				local lanes = pve and pve:FindFirstChild("LANES")
				local lane1 = lanes and lanes:FindFirstChild("1")
				if not lane1 then return {} end
				local byNum = {}
				local maxN = 0
				for _, ch in ipairs(lane1:GetChildren()) do
					local n = tonumber(ch.Name)
					local pos = nil
					if ch:IsA("BasePart") then
						pos = ch.Position
					elseif ch:IsA("Model") then
						local okp, pv = pcall(function() return ch:GetPivot() end)
						if okp then pos = pv.Position end
					end
					if n and pos then
						byNum[n] = pos
						maxN = math.max(maxN, n)
					end
				end
				local pts2 = {}
				for i = 1, maxN do
					if byNum[i] then table.insert(pts2, byNum[i]) end
				end
				return pts2
			end
			local lanePts2 = lanePointsLocal()
			local laneCum, laneTotal = { 0 }, 0
			for i = 2, #lanePts2 do
				laneTotal += (lanePts2[i] - lanePts2[i - 1]).Magnitude
				laneCum[i] = laneTotal
			end
			local function laneAtFracLocal(frac)
				if #lanePts2 == 0 then return nil end
				if #lanePts2 == 1 then return lanePts2[1] end
				local target = math.clamp(frac, 0, 1) * laneTotal
				for i = 2, #lanePts2 do
					if laneCum[i] >= target then
						local seg = laneCum[i] - laneCum[i - 1]
						return lanePts2[i - 1]:Lerp(lanePts2[i], seg > 0 and (target - laneCum[i - 1]) / seg or 0)
					end
				end
				return lanePts2[#lanePts2]
			end
			local mapMinX, mapMaxX, mapMinZ, mapMaxZ = math.huge, -math.huge, math.huge, -math.huge
			for _, p in ipairs(lanePts2) do
				mapMinX = math.min(mapMinX, p.X)
				mapMaxX = math.max(mapMaxX, p.X)
				mapMinZ = math.min(mapMinZ, p.Z)
				mapMaxZ = math.max(mapMaxZ, p.Z)
			end
			local function normMapPos(world)
				-- สเกลเท่ากันสองแกนและกลับแกน Z ให้ตรงมุมมองจากด้านบนของเกม (เหนือ = -Z)
				local rangeX = math.max(mapMaxX - mapMinX, 1)
				local rangeZ = math.max(mapMaxZ - mapMinZ, 1)
				local sc = math.min(372 / rangeX, 168 / rangeZ)
				local cxW, czW = (mapMinX + mapMaxX) / 2, (mapMinZ + mapMaxZ) / 2
				return 0.5 + (world.X - cxW) * sc / 412, 0.5 - (world.Z - czW) * sc / 200
			end
			-- พยายามใช้มินิแมพจริงจากเกม (Minimap/Main/Panel โคลนทั้งก้อน ซ่อนเลเยอร์ตัวละคร/ระยะออก)
			local clonedPaths = nil
			local mapCloneOk = false
			local pathsPosAt = nil
			-- ใช้มินิแมพโคลนเป็นพื้นหลัง แต่เส้นทางที่วาดทับจะอยู่ชั้นบนสุดของ Panel โคลน (ดู clonedPaths ด้านล่าง)
			do
				local okClone, clonedPanel = pcall(function()
					local pg2 = Services.LocalPlayer and Services.LocalPlayer:FindFirstChildOfClass("PlayerGui")
					local mm2 = pg2 and pg2:FindFirstChild("Minimap")
					local panel0 = mm2 and mm2:FindFirstChild("Main") and mm2.Main:FindFirstChild("Panel")
					if not panel0 then return nil end
					local clone = panel0:Clone()
					for _, d in ipairs(clone:GetDescendants()) do
						if d:IsA("LocalScript") or d:IsA("Script") or d:IsA("UIStroke") then d:Destroy() end
					end
					local mk0 = clone:FindFirstChild("Markers", true)
					if mk0 then mk0.Visible = false end
					local rl0 = clone:FindFirstChild("RangeLayer", true)
					if rl0 then rl0.Visible = false end
					local paths0 = clone:FindFirstChild("Paths", true)
					if paths0 then paths0.Visible = true end
					local origW = math.max(1, panel0.AbsoluteSize.X)
					local origH = math.max(1, panel0.AbsoluteSize.Y)
					if origW < 10 or origH < 10 then
						clone:Destroy()
						return nil
					end
					-- ยืดมินิแมพเต็มกรอบของเราแบบยืดตามแกน: คูณ offset ของทุก GuiObject ในโคลนตามอัตราส่วนกว้าง/สูงใหม่
					local fxScale, fyScale = 412 / origW, 200 / origH
					for _, d in ipairs(clone:GetDescendants()) do
						if d:IsA("GuiObject") then
							local sz = d.Size
							d.Size = UDim2.new(sz.X.Scale, sz.X.Offset * fxScale, sz.Y.Scale, sz.Y.Offset * fyScale)
							local ps = d.Position
							d.Position = UDim2.new(ps.X.Scale, ps.X.Offset * fxScale, ps.Y.Scale, ps.Y.Offset * fyScale)
						end
					end
					clone.Size = UDim2.new(1, 0, 1, 0)
					clone.Position = UDim2.new(0, 0, 0, 0)
					clone.AnchorPoint = Vector2.new(0, 0)
					clone.Parent = mapFrame
					return clone
				end)
				if okClone and clonedPanel then
					mapCloneOk = true
					local pathsFrame = clonedPanel:FindFirstChild("Paths", true)
					local guiKids = {}
					if pathsFrame then
						for _, ch in ipairs(pathsFrame:GetChildren()) do
							if ch:IsA("GuiObject") then table.insert(guiKids, ch) end
						end
					end
					local jointKids = {}
					for _, ch in ipairs(guiKids) do
						if ch.Name == "Joint" then table.insert(jointKids, ch) end
					end
					local pathKids = (#jointKids >= 2) and jointKids or guiKids
					-- ด่านที่ไม่มี Joint/lane แบบปกติ (เช่น Heaven's Stadium แบบ laneless): เรียงชิ้นเส้นทางใต้ ArenaRoutes เองจากกึ่งกลาง (ฐาน) ไล่ไปตามชิ้นที่ใกล้ที่สุด
					local routesFrame = pathsFrame and pathsFrame:FindFirstChild("ArenaRoutes", true) or nil
					if routesFrame and #jointKids < 8 then
						local centers = {}
						for _, ch in ipairs(routesFrame:GetChildren()) do
							if ch:IsA("GuiObject") then
								table.insert(centers, Vector2.new(ch.Position.X.Scale, ch.Position.Y.Scale))
							end
						end
						if #centers >= 2 then
							local remaining = {}
							for _, c in ipairs(centers) do table.insert(remaining, c) end
							local chain = {}
							local curP = Vector2.new(0.5, 0.5)
							while #remaining > 0 do
								local bestIdx, bestD = nil, math.huge
								for ri, c in ipairs(remaining) do
									local d = (c - curP).Magnitude
									if d < bestD then bestD = d; bestIdx = ri end
								end
								local nxtP = table.remove(remaining, bestIdx)
								table.insert(chain, nxtP)
								curP = nxtP
							end
							-- หัวห่วงโซ่เริ่มที่กึ่งกลาง (ฐาน) ให้กลับทิศเพื่อให้ 0% = ประตูเกิดฝั่งไกลสุด และ 100% = ฐาน
							-- ห่วงโซ่เริ่มจากฐาน (กึ่งกลาง) ให้กลับทิศ: 0% = ประตูเกิดฝั่งไกลสุด, 100% = ฐาน
							do
								local revChain = {}
								for ci = #chain, 1, -1 do table.insert(revChain, chain[ci]) end
								chain = revChain
							end
							local chainCum = { 0 }
							local chainTotal = 0
							for ci = 2, #chain do
								chainTotal += (chain[ci] - chain[ci - 1]).Magnitude
								chainCum[ci] = chainTotal
							end
							if chainTotal > 0 then
								clonedPaths = routesFrame
								pathsPosAt = function(frac)
									local target = math.clamp(frac, 0, 1) * chainTotal
									for ci = 2, #chain do
										if chainCum[ci] >= target then
											local segLen = chainCum[ci] - chainCum[ci - 1]
											local t = segLen > 0 and (target - chainCum[ci - 1]) / segLen or 0
											local pp = chain[ci - 1]:Lerp(chain[ci], t)
											return pp.X, pp.Y
										end
									end
									local lastP = chain[#chain]
									return lastP.X, lastP.Y
								end
								pathKids = {}
								for _, ch in ipairs(routesFrame:GetChildren()) do
									if ch:IsA("GuiObject") then table.insert(pathKids, ch) end
								end
							end
						end
					end
					if pathsFrame and #pathKids >= 8 then
						-- วาดเส้นทางเองทับรูปแผนที่จริง (เลเยอร์ Paths ของเกมถูกซ่อนไว้แล้ว กันท่อนเส้นยืดเพี้ยน)
						clonedPaths = clonedPaths or pathsFrame
						if not pathsPosAt then
						pathsPosAt = function(frac)
							local n = #pathKids
							if n == 0 then return nil, nil end
							local f = math.clamp(frac, 0, 1) * (n - 1)
							local i1 = math.floor(f) + 1
							local i2 = math.min(n, i1 + 1)
							local t = f - math.floor(f)
							local p1, p2 = pathKids[i1].Position, pathKids[i2].Position
							return p1.X.Scale + (p2.X.Scale - p1.X.Scale) * t, p1.Y.Scale + (p2.Y.Scale - p1.Y.Scale) * t
						end
						end
						-- ซูมมินิแมพโคลนรอบจุดกึ่งกลางเส้นทางให้แนวเส้นทางเต็มกรอบ (เฉพาะโหมดโคลน)
						do
							local jMinX, jMaxX, jMinY, jMaxY = math.huge, -math.huge, math.huge, -math.huge
							for _, k in ipairs(pathKids) do
								jMinX = math.min(jMinX, k.Position.X.Scale)
								jMaxX = math.max(jMaxX, k.Position.X.Scale)
								jMinY = math.min(jMinY, k.Position.Y.Scale)
								jMaxY = math.max(jMaxY, k.Position.Y.Scale)
							end
							local jw = math.max(0.01, (jMaxX - jMinX) * 412)
							local jh = math.max(0.01, (jMaxY - jMinY) * 200)
							local zoom = math.clamp(math.min((412 * 0.92) / jw, (200 * 0.84) / jh), 1, 2.4)
							if false and zoom > 1.02 then
								local cxP, cyP = (jMinX + jMaxX) / 2, (jMinY + jMaxY) / 2
								clonedPanel.AnchorPoint = Vector2.new(cxP, cyP)
								clonedPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
								local zs2 = Instance.new("UIScale")
								zs2.Scale = zoom
								zs2.Parent = clonedPanel
							end
						end
						for i = 0, 159 do
							local ax0, ay0 = pathsPosAt(i / 160)
							local bx0, by0 = pathsPosAt((i + 1) / 160)
							if ax0 and bx0 then
								local dxs, dys = (bx0 - ax0) * 371, (by0 - ay0) * 180
								local segLen = math.sqrt(dxs * dxs + dys * dys)
								if segLen > 1 then
									local segO = Instance.new("Frame")
									segO.Name = "PathSegOutline"
									segO.Size = UDim2.new(0, segLen + 3, 0, 5)
									segO.AnchorPoint = Vector2.new(0, 0.5)
									segO.Position = UDim2.new(ax0, 0, ay0, 0)
									segO.BackgroundColor3 = Color3.fromRGB(21, 101, 52)
									segO.BorderSizePixel = 0
									segO.Rotation = math.deg(math.atan2(dys, dxs))
									segO.ZIndex = 60
									segO.Parent = clonedPaths
									local sco = Instance.new("UICorner")
									sco.CornerRadius = UDim.new(0.5, 0)
									sco.Parent = segO
									local seg = Instance.new("Frame")
									seg.Name = "PathSeg"
									seg.Size = UDim2.new(0, segLen + 3, 0, 3)
									seg.AnchorPoint = Vector2.new(0, 0.5)
									seg.Position = UDim2.new(ax0, 0, ay0, 0)
									seg.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
									seg.BorderSizePixel = 0
									seg.Rotation = math.deg(math.atan2(dys, dxs))
									seg.ZIndex = 61
									seg.Parent = clonedPaths
									local sc0 = Instance.new("UICorner")
									sc0.CornerRadius = UDim.new(0.5, 0)
									sc0.Parent = seg
								end
							end
						end
						-- ลูกศรชี้ทิศเดินมอนไปทางฐานเรา กระจายตามระยะเส้น (สุ่มตัวอย่างจากพิกัดเส้นทางเกม)
						for i = 4, 75, 8 do
							local frac = i / 79
							local sx0, sy0 = pathsPosAt(frac)
							local bx0, by0 = pathsPosAt(math.max(0, frac - 0.03))
							local fx0, fy0 = pathsPosAt(math.min(1, frac + 0.03))
							if sx0 and bx0 and fx0 then
								local dxs, dys = (fx0 - bx0) * 371, (fy0 - by0) * 180
								local chev = Instance.new("TextLabel")
								chev.Name = "PathChevron"
								chev.Size = UDim2.new(0, 18, 0, 18)
								chev.AnchorPoint = Vector2.new(0.5, 0.5)
								chev.Position = UDim2.new(sx0, 0, sy0, 0)
								chev.BackgroundTransparency = 1
								chev.Text = ">"
								chev.Font = Enum.Font.GothamBold
								chev.TextSize = 16
								chev.TextColor3 = Color3.fromRGB(255, 255, 255)
								chev.TextStrokeTransparency = 0.4
								chev.Rotation = math.deg(math.atan2(dys, dxs))
								chev.ZIndex = 62
								chev.Parent = clonedPaths
							end
						end
						local function cloneMarker(frac, color, labelText)
							local sx, sy = pathsPosAt(frac)
							if not sx then return end
							local m = Instance.new("Frame")
							m.Size = UDim2.new(0, 16, 0, 16)
							m.AnchorPoint = Vector2.new(0.5, 0.5)
							m.Position = UDim2.new(sx, 0, sy, 0)
							m.BackgroundColor3 = color
							m.BorderSizePixel = 0
							m.ZIndex = 70
							m.Parent = clonedPaths
							local mc9 = Instance.new("UICorner")
							mc9.CornerRadius = UDim.new(0, 4)
							mc9.Parent = m
							local inner = Instance.new("Frame")
							inner.Name = "MarkerInner"
							inner.Size = UDim2.new(0, 7, 0, 7)
							inner.AnchorPoint = Vector2.new(0.5, 0.5)
							inner.Position = UDim2.new(0.5, 0, 0.5, 0)
							inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
							inner.BorderSizePixel = 0
							inner.ZIndex = 4
							inner.Parent = m
							local ic9 = Instance.new("UICorner")
							ic9.CornerRadius = UDim.new(0.5, 0)
							ic9.Parent = inner
							local toRight = sx < 0.5
							local lab = Instance.new("TextLabel")
							lab.Name = "MarkerLabel"
							lab.Size = UDim2.new(0, 56, 0, 16)
							lab.AnchorPoint = Vector2.new(0.5, sy < 0.78 and 0 or 1)
							lab.Position = UDim2.new(math.clamp(sx, 0.07, 0.93), 0, sy, sy < 0.78 and 14 or -14)
							lab.BackgroundTransparency = 1
							lab.Text = labelText
							lab.Font = Enum.Font.GothamBold
							lab.TextSize = 11
							lab.TextColor3 = Color3.fromRGB(255, 255, 255)
							lab.TextStrokeTransparency = 0.25
							lab.TextXAlignment = Enum.TextXAlignment.Center
							lab.ZIndex = 71
							lab.Parent = clonedPaths
						end
						cloneMarker(0, Color3.fromRGB(239, 68, 68), "มอนเกิด")
						cloneMarker(1, Color3.fromRGB(59, 130, 246), "ฐานเรา")
					end
				end
			end
			-- mapCloneOk ตั้งไว้ตอนโคลน Panel มินิแมพสำเร็จแล้ว (ใช้ภาพจริงแม้เลเยอร์ Paths จะวางจุดทับไม่ได้)
			if not mapCloneOk and #lanePts2 >= 2 then
				-- เส้นทางมอน: ท่อนเส้นต่อกันจากข้อมูลเลน + ลูกศรชี้ทิศเดินมอนไปทางฐานเรา (ปลายเส้นแรก = จุดเกิดมอน, ปลายสุดท้าย = ฐานเรา)
				for i = 0, 159 do
					local w1 = laneAtFracLocal(i / 160)
					local w2 = laneAtFracLocal((i + 1) / 160)
					if w1 and w2 then
						local ax, ay = normMapPos(w1)
						local bx, by = normMapPos(w2)
						local dxs, dys = (bx - ax) * 412, (by - ay) * 200
						local segLen = math.sqrt(dxs * dxs + dys * dys)
						if segLen > 1 then
							local segO = Instance.new("Frame")
							segO.Name = "PathSegOutline"
							segO.Size = UDim2.new(0, segLen + 3, 0, 5)
							segO.AnchorPoint = Vector2.new(0, 0.5)
							segO.Position = UDim2.new(ax, 0, ay, 0)
							segO.BackgroundColor3 = Color3.fromRGB(21, 101, 52)
							segO.BorderSizePixel = 0
							segO.Rotation = math.deg(math.atan2(dys, dxs))
							segO.ZIndex = 60
							segO.Parent = mapFrame
							local sco1 = Instance.new("UICorner")
							sco1.CornerRadius = UDim.new(0.5, 0)
							sco1.Parent = segO
							local seg = Instance.new("Frame")
							seg.Name = "PathSeg"
							seg.Size = UDim2.new(0, segLen + 3, 0, 3)
							seg.AnchorPoint = Vector2.new(0, 0.5)
							seg.Position = UDim2.new(ax, 0, ay, 0)
							seg.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
							seg.BorderSizePixel = 0
							seg.Rotation = math.deg(math.atan2(dys, dxs))
							seg.ZIndex = 61
							seg.Parent = mapFrame
							local sc1 = Instance.new("UICorner")
							sc1.CornerRadius = UDim.new(0.5, 0)
							sc1.Parent = seg
						end
					end
				end
				for i = 4, 75, 8 do
					local frac = i / 79
					local wp = laneAtFracLocal(frac)
					local wpBack = laneAtFracLocal(math.max(0, frac - 0.03))
					local wpFwd = laneAtFracLocal(math.min(1, frac + 0.03))
					if wp and wpBack and wpFwd then
						local nx, ny = normMapPos(wp)
						local bx, by = normMapPos(wpBack)
						local fx, fy = normMapPos(wpFwd)
						local dxs, dys = (fx - bx) * 412, (fy - by) * 200
						local chev = Instance.new("TextLabel")
						chev.Name = "PathChevron"
						chev.Size = UDim2.new(0, 18, 0, 18)
						chev.AnchorPoint = Vector2.new(0.5, 0.5)
						chev.Position = UDim2.new(nx, 0, ny, 0)
						chev.BackgroundTransparency = 1
						chev.Text = ">"
						chev.Font = Enum.Font.GothamBold
						chev.TextSize = 16
						chev.TextColor3 = Color3.fromRGB(255, 255, 255)
						chev.TextStrokeTransparency = 0.4
						chev.Rotation = math.deg(math.atan2(dys, dxs))
						chev.ZIndex = 62
						chev.Parent = mapFrame
					end
				end
				local function mapMarker(world, color, circular, labelText)
					local nx, ny = normMapPos(world)
					local m = Instance.new("Frame")
					m.Size = UDim2.new(0, 16, 0, 16)
					m.AnchorPoint = Vector2.new(0.5, 0.5)
					m.Position = UDim2.new(nx, 0, ny, 0)
					m.BackgroundColor3 = color
					m.BorderSizePixel = 0
					m.ZIndex = 70
					m.Parent = mapFrame
					local mc2 = Instance.new("UICorner")
					mc2.CornerRadius = circular and UDim.new(0.5, 0) or UDim.new(0, 4)
					mc2.Parent = m
					local inner = Instance.new("Frame")
					inner.Name = "MarkerInner"
					inner.Size = UDim2.new(0, 7, 0, 7)
					inner.AnchorPoint = Vector2.new(0.5, 0.5)
					inner.Position = UDim2.new(0.5, 0, 0.5, 0)
					inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					inner.BorderSizePixel = 0
					inner.ZIndex = 4
					inner.Parent = m
					local ic9 = Instance.new("UICorner")
					ic9.CornerRadius = UDim.new(0.5, 0)
					ic9.Parent = inner
					if labelText then
						local toRight = nx < 0.5
						local lab = Instance.new("TextLabel")
						lab.Name = "MarkerLabel"
						lab.Size = UDim2.new(0, 56, 0, 16)
						lab.AnchorPoint = Vector2.new(0.5, ny < 0.78 and 0 or 1)
						lab.Position = UDim2.new(math.clamp(nx, 0.07, 0.93), 0, ny, ny < 0.78 and 14 or -14)
						lab.BackgroundTransparency = 1
						lab.Text = labelText
						lab.Font = Enum.Font.GothamBold
						lab.TextSize = 11
						lab.TextColor3 = Color3.fromRGB(255, 255, 255)
						lab.TextStrokeTransparency = 0.25
						lab.TextXAlignment = Enum.TextXAlignment.Center
						lab.ZIndex = 71
						lab.Parent = mapFrame
					end
					return m
				end
				mapMarker(lanePts2[1], Color3.fromRGB(239, 68, 68), false, "มอนเกิด")
				mapMarker(lanePts2[#lanePts2], Color3.fromRGB(59, 130, 246), false, "ฐานเรา")
			end
			if not mapCloneOk and #lanePts2 < 2 then
				local noDataLbl = Instance.new("TextLabel")
				noDataLbl.Name = "NoMapData"
				noDataLbl.Size = UDim2.new(1, -32, 0, 20)
				noDataLbl.Position = UDim2.new(0.5, 0, 0.5, 0)
				noDataLbl.AnchorPoint = Vector2.new(0.5, 0.5)
				noDataLbl.BackgroundTransparency = 1
				noDataLbl.Text = "เข้าแมตช์ก่อนเพื่อดูตัวอย่างเส้นทาง"
				noDataLbl.Font = Enum.Font.Gotham
				noDataLbl.TextSize = 12
				noDataLbl.TextColor3 = Color3.fromRGB(150, 158, 175)
				noDataLbl.Parent = mapFrame
			end
			local function posDot(color, circular)
				local m = Instance.new("Frame")
				m.Size = UDim2.new(0, 14, 0, 14)
				m.AnchorPoint = Vector2.new(0.5, 0.5)
				m.BackgroundColor3 = color
				m.BorderSizePixel = 0
				m.ZIndex = 70
				m.Parent = (clonedPaths and pathsPosAt and clonedPaths) or mapFrame
				local mc3 = Instance.new("UICorner")
				mc3.CornerRadius = circular and UDim.new(0.5, 0) or UDim.new(0, 4)
				mc3.Parent = m
				return m
			end
			local farmDot = posDot(Color3.fromRGB(234, 179, 8), true)
			local groundDot = posDot(Color3.fromRGB(34, 197, 94), false)
			local hillDot = Instance.new("Frame")
			hillDot.Name = "HillDot"
			hillDot.Size = UDim2.new(0, 12, 0, 12)
			hillDot.AnchorPoint = Vector2.new(0.5, 0.5)
			hillDot.Rotation = 45
			hillDot.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
			hillDot.BorderSizePixel = 0
			hillDot.ZIndex = 70
			hillDot.Parent = (clonedPaths and pathsPosAt and clonedPaths) or mapFrame
			local function refreshMapDots()
				local function placeAt(dotObj, pct, dyPx)
					if clonedPaths and pathsPosAt then
						local sx, sy = pathsPosAt((tonumber(pct) or 50) / 100)
						if sx then
							dotObj.Position = UDim2.new(sx, 0, sy, dyPx or 0)
						end
						return
					end
					local wp = laneAtFracLocal((tonumber(pct) or 50) / 100)
					if wp then
						local nx, ny = normMapPos(wp)
						dotObj.Position = UDim2.new(nx, 0, ny, dyPx or 0)
					end
				end
				placeAt(farmDot, zoneSelVals.FarmZonePct, 0)
				placeAt(groundDot, zoneSelVals.GroundZonePct, 13)
				placeAt(hillDot, zoneSelVals.HillZonePct, -13)
			end
			refreshMapDots()
			local farmSetLocal = { speedwagon = true, bulma = true, nami_evolved = true }
			local kindCounts = { farm = 0, ground = 0, hill = 0 }
			for sIdx = 1, 6 do
				local infK = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(sIdx)]
				if infK then
					if infK.hill == true then
						kindCounts.hill += 1
					elseif farmSetLocal[infK.id] then
						kindCounts.farm += 1
					else
						kindCounts.ground += 1
					end
				end
			end
			local function makePosSlider(y, dotColor, nameText, countN, getPct, setPct)
				local dot = Instance.new("Frame")
				dot.Name = "PosDotIcon"
				dot.Size = UDim2.new(0, 10, 0, 10)
				dot.Position = UDim2.new(0, 2, 0, y + 4)
				dot.BackgroundColor3 = dotColor
				dot.BorderSizePixel = 0
				dot.Parent = posPage
				local dc4 = Instance.new("UICorner")
				dc4.CornerRadius = UDim.new(0.5, 0)
				dc4.Parent = dot
				local nameLbl = Instance.new("TextLabel")
				nameLbl.Size = UDim2.new(0, 70, 0, 18)
				nameLbl.Position = UDim2.new(0, 18, 0, y)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Text = nameText
				nameLbl.Font = Enum.Font.GothamBold
				nameLbl.TextSize = 13
				nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				nameLbl.TextXAlignment = Enum.TextXAlignment.Left
				nameLbl.Parent = posPage
				local countLbl = Instance.new("TextLabel")
				countLbl.Size = UDim2.new(0, 150, 0, 16)
				countLbl.Position = UDim2.new(0, 92, 0, y + 1)
				countLbl.BackgroundTransparency = 1
				countLbl.Text = tostring(countN) .. " ตัวในทีมนี้"
				countLbl.Font = Enum.Font.Gotham
				countLbl.TextSize = 11
				countLbl.TextColor3 = Color3.fromRGB(150, 158, 175)
				countLbl.TextXAlignment = Enum.TextXAlignment.Left
				countLbl.Parent = posPage
				local pctLbl = Instance.new("TextLabel")
				pctLbl.Size = UDim2.new(0, 60, 0, 18)
				pctLbl.Position = UDim2.new(1, -68, 0, y)
				pctLbl.BackgroundTransparency = 1
				pctLbl.Font = Enum.Font.GothamBold
				pctLbl.TextSize = 13
				pctLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				pctLbl.TextXAlignment = Enum.TextXAlignment.Right
				pctLbl.Parent = posPage
				local trackBtn = Instance.new("TextButton")
				trackBtn.Name = "PosTrack"
				trackBtn.Size = UDim2.new(1, 0, 0, 14)
				trackBtn.Position = UDim2.new(0, 0, 0, y + 24)
				trackBtn.BackgroundColor3 = Color3.fromRGB(52, 56, 72)
				trackBtn.BorderSizePixel = 0
				trackBtn.Text = ""
				trackBtn.AutoButtonColor = false
				trackBtn.Parent = posPage
				local tc4 = Instance.new("UICorner")
				tc4.CornerRadius = UDim.new(0, 7)
				tc4.Parent = trackBtn
				local fill = Instance.new("Frame")
				fill.Name = "Fill"
				fill.Size = UDim2.new(0, 0, 1, 0)
				fill.BackgroundColor3 = dotColor
				fill.BorderSizePixel = 0
				fill.Parent = trackBtn
				local fc4 = Instance.new("UICorner")
				fc4.CornerRadius = UDim.new(0, 7)
				fc4.Parent = fill
				local thumb = Instance.new("Frame")
				thumb.Name = "Thumb"
				thumb.Size = UDim2.new(0, 18, 0, 22)
				thumb.AnchorPoint = Vector2.new(0.5, 0.5)
				thumb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				thumb.BorderSizePixel = 0
				thumb.ZIndex = 2
				thumb.Parent = trackBtn
				local thc = Instance.new("UICorner")
				thc.CornerRadius = UDim.new(0.5, 0)
				thc.Parent = thumb
				local function refreshSlider()
					local p = math.clamp(math.floor(tonumber(getPct()) or 0), 0, 100)
					pctLbl.Text = tostring(p) .. "%"
					fill.Size = UDim2.new(p / 100, 0, 1, 0)
					thumb.Position = UDim2.new(p / 100, 0, 0.5, 0)
				end
				local function setFromX(absX)
					local trackW = trackBtn.AbsoluteSize.X
					local p = trackW > 0 and math.clamp((absX - trackBtn.AbsolutePosition.X) / trackW, 0, 1) or 0
					setPct(math.floor(p * 100 + 0.5))
					refreshSlider()
					refreshMapDots()
				end
				trackBtn.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						activeSliderDrag = { update = setFromX }
						setFromX(input.Position.X)
					end
				end)
				refreshSlider()
			end
			makePosSlider(220, Color3.fromRGB(234, 179, 8), "ฟาร์ม", kindCounts.farm, function() return zoneSelVals.FarmZonePct end, function(p)
				zoneSelVals.FarmZonePct = p
				zs.FarmZonePct = p
				ConfigStore.MarkDirty()
				if MatchSession and MatchSession.SaveCurrentStageZone then MatchSession.SaveCurrentStageZone() end
			end)
			makePosSlider(268, Color3.fromRGB(34, 197, 94), "ตัวพื้น", kindCounts.ground, function() return zoneSelVals.GroundZonePct end, function(p)
				zoneSelVals.GroundZonePct = p
				zs.GroundZonePct = p
				ConfigStore.MarkDirty()
				if MatchSession and MatchSession.SaveCurrentStageZone then MatchSession.SaveCurrentStageZone() end
			end)
			makePosSlider(316, Color3.fromRGB(59, 130, 246), "ตัวเนิน", kindCounts.hill, function() return zoneSelVals.HillZonePct end, function(p)
				zoneSelVals.HillZonePct = p
				zs.HillZonePct = p
				ConfigStore.MarkDirty()
				if MatchSession and MatchSession.SaveCurrentStageZone then MatchSession.SaveCurrentStageZone() end
			end)
			local posHintLbl = Instance.new("TextLabel")
			posHintLbl.Name = "PosHintLbl"
			posHintLbl.Size = UDim2.new(1, -4, 0, 16)
			posHintLbl.Position = UDim2.new(0, 2, 0, 362)
			posHintLbl.BackgroundTransparency = 1
			posHintLbl.Text = "จุดสีบอกตำแหน่งวางคร่าว ๆ บนเส้นทาง — ปรับ % ด้านล่างได้เลย"
			posHintLbl.Font = Enum.Font.Gotham
			posHintLbl.TextSize = 11
			posHintLbl.TextColor3 = Color3.fromRGB(150, 158, 175)
			posHintLbl.TextXAlignment = Enum.TextXAlignment.Left
			posHintLbl.Parent = posPage
			-- หน้า "สกิล": ข้อมูลแยกต่างหากจากลำดับ Macro (ปรับค่าที่แท็บสกิลหลักของ Hub)
			local skillPage = Instance.new("Frame")
			skillPage.Name = "SkillPage"
			skillPage.Position = UDim2.new(0, 14, 0, 104)
			skillPage.Size = UDim2.new(0, 412, 0, 376)
			skillPage.BackgroundTransparency = 1
			skillPage.BorderSizePixel = 0
			skillPage.Visible = false
			skillPage.Parent = panel
			local skillTitleLbl = Instance.new("TextLabel")
			skillTitleLbl.Name = "SkillTitleLbl"
			skillTitleLbl.Size = UDim2.new(1, -4, 0, 20)
			skillTitleLbl.Position = UDim2.new(0, 2, 0, 6)
			skillTitleLbl.BackgroundTransparency = 1
			skillTitleLbl.Text = "ตั้งค่าสกิลอัตโนมัติ"
			skillTitleLbl.Font = Enum.Font.GothamBold
			skillTitleLbl.TextSize = 15
			skillTitleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			skillTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
			skillTitleLbl.Parent = skillPage
			local skillScroll = Instance.new("ScrollingFrame")
			skillScroll.Name = "SkillScroll"
			skillScroll.Size = UDim2.new(1, 0, 0, 340)
			skillScroll.Position = UDim2.new(0, 0, 0, 30)
			skillScroll.BackgroundTransparency = 1
			skillScroll.BorderSizePixel = 0
			skillScroll.ScrollBarThickness = 6
			skillScroll.CanvasSize = UDim2.new(0, 0, 0, 380)
			skillScroll.Parent = skillPage
			-- โหมดแก้ขั้น: nil = เพิ่มขั้นใหม่, ตัวเลข = กำลังแก้ขั้นนั้นผ่านแถบตั้งขั้นด้านล่างที่เดียว (ไม่มีแถบแก้ซ้ำในแถว)
			editingIdx = nil
			refreshTeamTiles = nil
			local makeDropdown = nil
			refreshEditorMode = nil
			rebuildSteps = nil
			local function scrollRowIntoView(idx)
				task.defer(function()
					if not listFrame.Parent then return end
					for _, ch in ipairs(listFrame:GetChildren()) do
						if ch.Name == "MacroStepRow" and ch.LayoutOrder == idx then
							local viewTop = listFrame.CanvasPosition.Y
							local viewH = listFrame.AbsoluteSize.Y
							local rowTop = viewTop + (ch.AbsolutePosition.Y - listFrame.AbsolutePosition.Y)
							local rowBottom = rowTop + ch.AbsoluteSize.Y
							if rowTop < viewTop + 4 then
								listFrame.CanvasPosition = Vector2.new(0, math.max(0, rowTop - 4))
							elseif rowBottom > viewTop + viewH - 4 then
								listFrame.CanvasPosition = Vector2.new(0, math.max(0, rowBottom - viewH + 4))
							end
							break
						end
					end
				end)
			end
			local function touchEditedStep()
				ConfigStore.MarkDirty()
				if MacroService.OnStepsEdited then
					MacroService.OnStepsEdited()
				else
					MacroService.ResetPlayback()
				end
				rebuildSteps()
				refreshMacroSummary()
				if refreshTeamTiles then refreshTeamTiles() end
				if refreshEditorMode then refreshEditorMode() end
			end
			-- จัดเลข copy ของขั้นวางใหม่เรียงตามลำดับขั้นปัจจุบันต่อ Slot (ใช้หลังลบ/สลับ/เปลี่ยนตัว)
			local function renormalizeMacroCopiesForSlots(slotSet)
				local counters = {}
				for _, stp in ipairs(zs.MacroSteps or {}) do
					if stp.act == "place" and (not slotSet or slotSet[stp.slot]) then
						counters[stp.slot] = (counters[stp.slot] or 0) + 1
						stp.copy = counters[stp.slot]
					end
				end
			end
			rebuildSteps = function()
				for _, ch in ipairs(listFrame:GetChildren()) do
					if ch:IsA("Frame") or ch:IsA("TextLabel") then
						ch:Destroy()
					end
				end
				local stepsNow = zs.MacroSteps or {}
				tabCountLbl.Text = "ลำดับ " .. tostring(#stepsNow)
				if editingIdx and not stepsNow[editingIdx] then editingIdx = nil end
				if #stepsNow == 0 then
					local card = Instance.new("Frame")
					card.Name = "EmptySteps"
					card.Size = UDim2.new(0, 300, 0, 118)
					card.LayoutOrder = 1
					card.BackgroundColor3 = Color3.fromRGB(30, 32, 46)
					card.BorderSizePixel = 0
					card.Parent = listFrame
					local cardCorner = Instance.new("UICorner")
					cardCorner.CornerRadius = UDim.new(0, 12)
					cardCorner.Parent = card
					local cardStroke = Instance.new("UIStroke")
					cardStroke.Color = Color3.fromRGB(70, 76, 95)
					cardStroke.Transparency = 0.5
					cardStroke.Thickness = 1
					cardStroke.Parent = card
					local plusBadge = Instance.new("Frame")
					plusBadge.Size = UDim2.new(0, 40, 0, 40)
					plusBadge.Position = UDim2.new(0.5, -20, 0, 10)
					plusBadge.BackgroundColor3 = Color3.fromRGB(249, 115, 22)
					plusBadge.BorderSizePixel = 0
					plusBadge.Parent = card
					local plusCorner = Instance.new("UICorner")
					plusCorner.CornerRadius = UDim.new(0.5, 0)
					plusCorner.Parent = plusBadge
					local plusLbl = Instance.new("TextLabel")
					plusLbl.Size = UDim2.new(1, 0, 1, 0)
					plusLbl.BackgroundTransparency = 1
					plusLbl.Text = "+"
					plusLbl.Font = Enum.Font.GothamBold
					plusLbl.TextSize = 24
					plusLbl.TextColor3 = Color3.fromRGB(28, 16, 8)
					plusLbl.Parent = plusBadge
					local cardTitle = Instance.new("TextLabel")
					cardTitle.Size = UDim2.new(1, -16, 0, 18)
					cardTitle.Position = UDim2.new(0, 8, 0, 56)
					cardTitle.BackgroundTransparency = 1
					cardTitle.Text = "ยังไม่มีขั้นในลำดับ"
					cardTitle.Font = Enum.Font.GothamBold
					cardTitle.TextSize = 14
					cardTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
					cardTitle.TextXAlignment = Enum.TextXAlignment.Center
					cardTitle.Parent = card
					local cardHint = Instance.new("TextLabel")
					cardHint.Size = UDim2.new(1, -16, 0, 32)
					cardHint.Position = UDim2.new(0, 8, 0, 78)
					cardHint.BackgroundTransparency = 1
					cardHint.Text = "แตะการ์ดยูนิตด้านล่างเพื่อเลือก Slot" .. string.char(10) .. "แล้วกดปุ่มเพิ่มขั้น"
					cardHint.Font = Enum.Font.Gotham
					cardHint.TextSize = 11
					cardHint.TextColor3 = Color3.fromRGB(150, 158, 175)
					cardHint.TextXAlignment = Enum.TextXAlignment.Center
					cardHint.TextWrapped = true
					cardHint.Parent = card
				else
					local cum = 0
					for i, stp in ipairs(stepsNow) do
						local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(stp.slot)]
						local nm = (inf and (inf.name or inf.id)) or ("Slot" .. tostring(stp.slot))
						local c = macroStepCost(stp)
						cum += c
						local isEditing = (editingIdx == i)
						local row = Instance.new("Frame")
						row.Name = "MacroStepRow"
						row.Size = UDim2.new(1, 0, 0, 36)
						row.LayoutOrder = i
						row.BackgroundColor3 = (i % 2 == 0) and Color3.fromRGB(38, 41, 58) or Color3.fromRGB(33, 35, 50)
						row.BorderSizePixel = 0
						row.Parent = listFrame
						local rc = Instance.new("UICorner")
						rc.CornerRadius = UDim.new(0, 10)
						rc.Parent = row
						local rst = Instance.new("UIStroke")
						rst.Color = isEditing and Color3.fromRGB(249, 115, 22) or Color3.fromRGB(70, 76, 95)
						rst.Thickness = isEditing and 2 or 1
						rst.Transparency = isEditing and 0 or 0.6
						rst.Parent = row
						local badge = Instance.new("Frame")
						badge.Size = UDim2.new(0, 20, 0, 20)
						badge.Position = UDim2.new(0, 7, 0, 8)
						badge.BackgroundColor3 = Color3.fromRGB(249, 115, 22)
						badge.BorderSizePixel = 0
						badge.Parent = row
						local bc2 = Instance.new("UICorner")
						bc2.CornerRadius = UDim.new(0.5, 0)
						bc2.Parent = badge
						local badgeLbl = Instance.new("TextLabel")
						badgeLbl.Size = UDim2.new(1, 0, 1, 0)
						badgeLbl.BackgroundTransparency = 1
						badgeLbl.Text = tostring(i)
						badgeLbl.Font = Enum.Font.GothamBold
						badgeLbl.TextSize = 12
						badgeLbl.TextColor3 = Color3.fromRGB(28, 16, 8)
						badgeLbl.Parent = badge
						local icon = Instance.new("Frame")
						icon.Size = UDim2.new(0, 28, 0, 28)
						icon.Position = UDim2.new(0, 34, 0, 4)
						icon.BackgroundColor3 = SLOT_COLORS[((stp.slot or 1) - 1) % 6 + 1]
						icon.BorderSizePixel = 0
						icon.Parent = row
						local ic = Instance.new("UICorner")
						ic.CornerRadius = UDim.new(0, 8)
						ic.Parent = icon
						local iconLbl = Instance.new("TextLabel")
						iconLbl.Size = UDim2.new(1, 0, 1, 0)
						iconLbl.BackgroundTransparency = 1
						iconLbl.Text = string.sub(tostring(nm), 1, 1)
						iconLbl.Font = Enum.Font.GothamBold
						iconLbl.TextSize = 13
						iconLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
						iconLbl.Parent = icon
						applyUnitIcon(icon, iconLbl, inf, stp.slot)
						local line1 = Instance.new("TextLabel")
						line1.Size = UDim2.new(0, 150, 0, 16)
						line1.Position = UDim2.new(0, 68, 0, 2)
						line1.BackgroundTransparency = 1
						line1.Text = ((stp.act == "upg") and "อัป " or "วาง ") .. tostring(nm)
						line1.Font = Enum.Font.GothamBold
						line1.TextSize = 12
						line1.TextColor3 = Color3.fromRGB(255, 255, 255)
						line1.TextXAlignment = Enum.TextXAlignment.Left
						line1.TextTruncate = Enum.TextTruncate.AtEnd
						line1.Parent = row
						local line2 = Instance.new("TextLabel")
						line2.Size = UDim2.new(0, 150, 0, 13)
						line2.Position = UDim2.new(0, 68, 0, 19)
						line2.BackgroundTransparency = 1
						if stp.act == "upg" then
							line2.Text = string.format("ตัวที่ %d · อัปถึง Lv.%s", stp.copy or 1, tostring(stp.lvl or "?"))
						else
							line2.Text = string.format("ตัวที่ %d", stp.copy or 1)
						end
						line2.Font = Enum.Font.Gotham
						line2.TextSize = 10
						line2.TextColor3 = Color3.fromRGB(150, 158, 175)
						line2.TextXAlignment = Enum.TextXAlignment.Left
						line2.Parent = row
						local costLbl = Instance.new("TextLabel")
						costLbl.Name = "CostLbl"
						costLbl.Size = UDim2.new(0, 124, 0, 16)
						costLbl.Position = UDim2.new(0, 196, 0, 3)
						costLbl.BackgroundTransparency = 1
						costLbl.Text = c > 0 and string.format("%s¥", tostring(math.floor(c))) or "—"
						costLbl.Font = Enum.Font.GothamBold
						costLbl.TextSize = 12
						costLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
						costLbl.TextXAlignment = Enum.TextXAlignment.Right
						costLbl.Parent = row
						local cumLbl = Instance.new("TextLabel")
						cumLbl.Name = "CumLbl"
						cumLbl.Size = UDim2.new(0, 124, 0, 13)
						cumLbl.Position = UDim2.new(0, 196, 0, 19)
						cumLbl.BackgroundTransparency = 1
						cumLbl.Text = string.format("รวม %s¥", tostring(math.floor(cum)))
						cumLbl.Font = Enum.Font.Gotham
						cumLbl.TextSize = 10
						cumLbl.TextColor3 = Color3.fromRGB(150, 158, 175)
						cumLbl.TextXAlignment = Enum.TextXAlignment.Right
						cumLbl.Parent = row
						local capturedIdx = i
						local delBtn = mkBtn(row, 362, 4, 28, 28, "X", Color3.fromRGB(185, 28, 28))
						delBtn.TextSize = 13
						delBtn.ZIndex = 4
						delBtn.Activated:Connect(function()
							table.remove(zs.MacroSteps, capturedIdx)
							if editingIdx then
								if editingIdx == capturedIdx then
									editingIdx = nil
								elseif editingIdx > capturedIdx then
									editingIdx -= 1
								end
							end
							renormalizeMacroCopiesForSlots(nil)
							touchEditedStep()
						end)
						-- ปุ่มเลื่อนลำดับขึ้น/ลง (สลับขั้นกับขั้นข้างๆ)
						local function swapStepTo(newIdx)
							local stepsList = zs.MacroSteps
							if not stepsList or newIdx < 1 or newIdx > #stepsList or newIdx == capturedIdx then return end
							stepsList[capturedIdx], stepsList[newIdx] = stepsList[newIdx], stepsList[capturedIdx]
							if editingIdx == capturedIdx then
								editingIdx = newIdx
							elseif editingIdx == newIdx then
								editingIdx = capturedIdx
							end
							renormalizeMacroCopiesForSlots(nil)
							touchEditedStep()
							scrollRowIntoView(newIdx)
						end
						-- ปุ่มเลื่อนขึ้น/ลงแสดงเฉพาะแถวที่กรอบส้ม (กำลังแก้ไข) เท่านั้น
						if isEditing then
							local isFirstStep = (capturedIdx == 1)
							local isLastStep = (capturedIdx == #stepsNow)
							local upBtn = mkBtn(row, 330, 2, 26, 15, "^", isFirstStep and Color3.fromRGB(52, 56, 72) or Color3.fromRGB(59, 130, 246))
							upBtn.TextSize = 12
							upBtn.ZIndex = 4
							upBtn.Activated:Connect(function() swapStepTo(capturedIdx - 1) end)
							local downBtn = mkBtn(row, 330, 19, 26, 15, "v", isLastStep and Color3.fromRGB(52, 56, 72) or Color3.fromRGB(59, 130, 246))
							downBtn.TextSize = 12
							downBtn.ZIndex = 4
							downBtn.Activated:Connect(function() swapStepTo(capturedIdx + 1) end)
						end
						local rowHit = Instance.new("TextButton")
						rowHit.Name = "RowHit"
						rowHit.Size = UDim2.new(1, -40, 1, 0)
						rowHit.Position = UDim2.new(0, 0, 0, 0)
						rowHit.BackgroundTransparency = 1
						rowHit.Text = ""
						rowHit.AutoButtonColor = false
						rowHit.ZIndex = 3
						rowHit.Parent = row
						rowHit.Activated:Connect(function()
							if editingIdx == capturedIdx then
								editingIdx = nil
							else
								editingIdx = capturedIdx
							end
							rebuildSteps()
							if refreshEditorMode then refreshEditorMode() end
							if editingIdx then scrollRowIntoView(capturedIdx) end
						end)
					end
				end
				-- ความสูงเนื้อหาจากจำนวนขั้นตรง ๆ (แถวสูง 36 ห่าง 5) ให้เลื่อนเห็นครบทุกขั้น
				local contentH = 14 + (#stepsNow * 36) + math.max(0, #stepsNow - 1) * 5
				listFrame.CanvasSize = UDim2.new(0, 0, 0, math.max(216, contentH))
			end
			local editorBar = Instance.new("Frame")
			editorBar.Name = "EditorBar"
			editorBar.Size = UDim2.new(1, -28, 0, 76)
			editorBar.Position = UDim2.new(0, 14, 0, 328)
			editorBar.BackgroundColor3 = Color3.fromRGB(36, 38, 54)
			editorBar.BorderSizePixel = 0
			editorBar.Parent = panel
			local ebCorner = Instance.new("UICorner")
			ebCorner.CornerRadius = UDim.new(0, 10)
			ebCorner.Parent = editorBar
			local editorRefreshers = {}
			local openDropdownFrame = nil
			local openDropdownOwner = nil
			local function closeDropdown()
				if openDropdownFrame then
					pcall(function() openDropdownFrame:Destroy() end)
					openDropdownFrame = nil
				end
				openDropdownOwner = nil
			end
			local function refreshEditorAll()
				for _, fn in ipairs(editorRefreshers) do
					pcall(fn)
				end
			end
			local lvlBtn = nil
			refreshLvlColor = function()
				if lvlBtn then
					local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
					local isUpg = false
					if stpNow then
						isUpg = (stpNow.act == "upg")
					else
						isUpg = (macroSelAct == "upg")
					end
					lvlBtn.Visible = isUpg
					lvlBtn.TextColor3 = isUpg and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(130, 138, 155)
				end
			end
			makeDropdown = function(parent, x, y, w, h, getText, getOptions, onSelect)
				local btn = mkBtn(parent, x, y, w, h, getText() .. " v", Color3.fromRGB(52, 56, 72))
				btn.TextSize = 12
				btn.TextXAlignment = Enum.TextXAlignment.Left
				local pad = Instance.new("UIPadding")
				pad.PaddingLeft = UDim.new(0, 8)
				pad.Parent = btn
				local function refreshBtn()
					btn.Text = getText() .. " v"
				end
				table.insert(editorRefreshers, refreshBtn)
				btn.Activated:Connect(function()
					if openDropdownOwner == btn then
						closeDropdown()
						return
					end
					closeDropdown()
					local opts = getOptions()
					local listH = math.min(#opts * 26 + 8, 170)
					local frame = Instance.new("Frame")
					frame.Name = "DropdownList"
					frame.Size = UDim2.new(0, w, 0, listH)
					local relX = math.max(0, btn.AbsolutePosition.X - panel.AbsolutePosition.X)
					local relY = btn.AbsolutePosition.Y - panel.AbsolutePosition.Y
					local frameY = relY + btn.AbsoluteSize.Y + 2
					if relY + btn.AbsoluteSize.Y + listH > panel.AbsoluteSize.Y - 8 then
						frameY = relY - listH - 2
					end
					frame.Position = UDim2.new(0, relX, 0, frameY)
					frame.ClipsDescendants = false
					frame.BackgroundColor3 = Color3.fromRGB(32, 32, 45)
					frame.BorderSizePixel = 0
					frame.ZIndex = 20
					frame.Parent = panel
					local fc = Instance.new("UICorner")
					fc.CornerRadius = UDim.new(0, 6)
					fc.Parent = frame
					local fst = Instance.new("UIStroke")
					fst.Color = Color3.fromRGB(249, 115, 22)
					fst.Thickness = 1
					fst.Transparency = 0.4
					fst.Parent = frame
					local scroll = Instance.new("ScrollingFrame")
					scroll.Size = UDim2.new(1, 0, 1, 0)
					scroll.BackgroundTransparency = 1
					scroll.BorderSizePixel = 0
					scroll.ScrollBarThickness = 5
					scroll.CanvasSize = UDim2.new(0, 0, 0, math.max(listH, #opts * 26 + 8))
					scroll.ZIndex = 21
					scroll.Parent = frame
					local slayout = Instance.new("UIListLayout")
					slayout.Padding = UDim.new(0, 2)
					slayout.SortOrder = Enum.SortOrder.LayoutOrder
					slayout.Parent = scroll
					local spad = Instance.new("UIPadding")
					spad.PaddingTop = UDim.new(0, 4)
					spad.PaddingBottom = UDim.new(0, 4)
					spad.Parent = scroll
					for oi, opt in ipairs(opts) do
						local ob = Instance.new("TextButton")
						ob.Name = "Opt" .. tostring(oi)
						ob.Size = UDim2.new(1, -8, 0, 24)
						ob.LayoutOrder = oi
						ob.BackgroundColor3 = Color3.fromRGB(44, 46, 64)
						ob.BorderSizePixel = 0
						ob.Text = opt.text
						ob.Font = Enum.Font.GothamBold
						ob.TextSize = 12
						ob.TextColor3 = Color3.fromRGB(240, 244, 255)
						ob.AutoButtonColor = true
						ob.ZIndex = 22
						ob.Parent = scroll
						local oc = Instance.new("UICorner")
						oc.CornerRadius = UDim.new(0, 5)
						oc.Parent = ob
						local capturedVal = opt.value
						ob.Activated:Connect(function()
							onSelect(capturedVal)
							refreshBtn()
							closeDropdown()
						end)
					end
					openDropdownFrame = frame
					openDropdownOwner = btn
				end)
				return btn
			end
						local editorIcon = Instance.new("Frame")
			editorIcon.Name = "EditorUnitIcon"
			editorIcon.Size = UDim2.new(0, 26, 0, 26)
			editorIcon.Position = UDim2.new(0, 10, 0, 4)
			editorIcon.BackgroundColor3 = SLOT_COLORS[macroSelSlot]
			editorIcon.BorderSizePixel = 0
			editorIcon.Parent = editorBar
			local eiCorner = Instance.new("UICorner")
			eiCorner.CornerRadius = UDim.new(0, 7)
			eiCorner.Parent = editorIcon
			local editorIconLbl = Instance.new("TextLabel")
			editorIconLbl.Size = UDim2.new(1, 0, 1, 0)
			editorIconLbl.BackgroundTransparency = 1
			editorIconLbl.Font = Enum.Font.GothamBold
			editorIconLbl.TextSize = 13
			editorIconLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			editorIconLbl.Text = "?"
			editorIconLbl.Parent = editorIcon
			local modeLbl = Instance.new("TextLabel")
			modeLbl.Name = "EditModeLbl"
			modeLbl.Size = UDim2.new(0, 190, 0, 20)
			modeLbl.Position = UDim2.new(0, 42, 0, 6)
			modeLbl.BackgroundTransparency = 1
			modeLbl.Text = "ขั้นใหม่ — แตะยูนิตด้านล่างเพื่อเลือก Slot"
			modeLbl.Font = Enum.Font.GothamBold
			modeLbl.TextSize = 11
			modeLbl.TextColor3 = Color3.fromRGB(200, 206, 220)
			modeLbl.TextXAlignment = Enum.TextXAlignment.Left
			modeLbl.TextTruncate = Enum.TextTruncate.AtEnd
			modeLbl.Parent = editorBar
			local function macroCopyCapForSlot(slotNow)
				local infC = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slotNow)]
				local spawnCap = (infC and tonumber(infC.spawn_cap)) or 5
				local cfgC = State.SlotConfigs and State.SlotConfigs[slotNow]
				local mpC = tonumber(cfgC and cfgC.MaxPlace) or 0
				local capC = spawnCap
				if mpC > 0 then capC = math.min(capC, mpC) end
				return math.max(1, math.floor(capC))
			end
			local function nextPlaceCopyForSlot(slotNow)
				local n = 0
				for _, s in ipairs(zs.MacroSteps or {}) do
					if s.act == "place" and s.slot == slotNow then n += 1 end
				end
				return math.min(macroCopyCapForSlot(slotNow), n + 1)
			end
			local function nextUpgradeCopyForSlot(slotNow, targetLvl)
				local cap = math.max(1, macroCopyCapForSlot(slotNow))
				local maxLvlByCopy = {}
				for _, s in ipairs(zs.MacroSteps or {}) do
					if s.slot == slotNow and s.act == "upg" then
						local c = s.copy or 1
						local lv = tonumber(s.lvl) or 1
						if lv > (maxLvlByCopy[c] or 0) then
							maxLvlByCopy[c] = lv
						end
					end
				end
				local wantLv = tonumber(targetLvl) or 1
				for c = 1, cap do
					if (maxLvlByCopy[c] or 0) < wantLv then
						return c
					end
				end
				return nil
			end
			local copyLbl = Instance.new("TextLabel")
			copyLbl.Size = UDim2.new(0, 124, 0, 26)
			copyLbl.Position = UDim2.new(0, 10, 0, 42)
			copyLbl.BackgroundColor3 = Color3.fromRGB(52, 56, 72)
			copyLbl.BorderSizePixel = 0
			copyLbl.Font = Enum.Font.GothamBold
			copyLbl.TextSize = 12
			copyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			copyLbl.Text = "ตัวที่ 1"
			copyLbl.Parent = editorBar
			local copyCorner = Instance.new("UICorner")
			copyCorner.CornerRadius = UDim.new(0, 8)
			copyCorner.Parent = copyLbl
			updateCopyLabel = function()
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				local n
				if stpNow then
					n = stpNow.copy or 1
				elseif macroSelAct == "upg" then
					n = nextUpgradeCopyForSlot(macroSelSlot, macroSelLvl)
				else
					n = nextPlaceCopyForSlot(macroSelSlot)
				end
				if n == nil then
					copyLbl.Text = "ครบ cap (" .. tostring(macroCopyCapForSlot(macroSelSlot)) .. " ตัว)"
				else
					copyLbl.Text = "ตัวที่ " .. tostring(n)
				end
				return n
			end
			makeDropdown(editorBar, 142, 42, 124, 26, function()
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				if stpNow then
					return (stpNow.act == "upg") and "อัปเกรด" or "วาง"
				end
				return (macroSelAct == "upg") and "อัปเกรด" or "วาง"
			end, function()
				return { { value = "place", text = "วาง" }, { value = "upg", text = "อัปเกรด" } }
			end, function(v)
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				if stpNow then
					stpNow.act = v
					if v == "upg" and not stpNow.lvl then stpNow.lvl = 1 end
					touchEditedStep()
				else
					macroSelAct = v; if refreshTeamTiles then refreshTeamTiles() end
					refreshLvlColor()
					updateCopyLabel()
				end
			end)
			lvlBtn = makeDropdown(editorBar, 274, 42, 128, 26, function()
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				return "Lv." .. tostring(stpNow and (stpNow.lvl or 1) or macroSelLvl)
			end, function()
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				local maxLvNow = selMaxLvl()
				if stpNow then
					local infNow = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(stpNow.slot)]
					maxLvNow = math.max(1, (infNow and type(infNow.upgrades) == "table") and #infNow.upgrades or 1)
				end
				local o = {}
				for lv = 1, maxLvNow do
					table.insert(o, { value = lv, text = "Lv." .. tostring(lv) })
				end
				return o
			end, function(v)
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				if stpNow then
					stpNow.lvl = v
					touchEditedStep()
				else
					macroSelLvl = v
				end
			end)
			refreshLvlColor()
			local addBtn = mkBtn(editorBar, 292, 4, 110, 30, "＋ เพิ่มขั้น", Color3.fromRGB(22, 163, 74))
			addBtn.TextSize = 12
			addBtn.Activated:Connect(function()
				if macroSelAct == "place" then
					-- กันเพิ่มขั้นวางเกิน max ของยูนิตนั้น: เทียบจำนวนขั้นวางในแผนอย่างเดียว ไม่สนว่าวางในสนามไปแล้วกี่ตัว
					local inf2 = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(macroSelSlot)]
					if inf2 then
						local planned2 = 0
						for _, stp2 in ipairs(zs.MacroSteps or {}) do
							if stp2.act == "place" and stp2.slot == macroSelSlot then planned2 += 1 end
						end
						local cfg4 = State.SlotConfigs and State.SlotConfigs[macroSelSlot]
						local mp4 = tonumber(cfg4 and cfg4.MaxPlace) or 0
						local cap4 = (mp4 == 0) and (tonumber(inf2.spawn_cap) or 5) or mp4
						local sc4 = tonumber(inf2.spawn_cap)
						if sc4 then cap4 = math.min(cap4, sc4) end
						if cap4 > 0 and planned2 >= cap4 then
							pcall(function()
								Window:Notify({
									Title = "เพิ่มขั้นไม่ได้",
									Content = string.format("Slot %d (%s) วางครบ cap %d ตัวแล้ว", macroSelSlot, tostring(inf2.name or inf2.id), cap4),
									Type = "Warning",
									Duration = 3,
								})
							end)
							return
						end
					end
				end
				local autoCopy
				if macroSelAct == "upg" then
					autoCopy = nextUpgradeCopyForSlot(macroSelSlot, macroSelLvl)
					if autoCopy == nil then
						pcall(function()
							Window:Notify({
								Title = "เพิ่มขั้นไม่ได้",
								Content = string.format("Slot %d อัปถึง Lv.%d ครบ cap %d ตัวแล้ว", macroSelSlot, macroSelLvl, macroCopyCapForSlot(macroSelSlot)),
								Type = "Warning",
								Duration = 3,
							})
						end)
						return
					end
				else
					autoCopy = nextPlaceCopyForSlot(macroSelSlot)
				end
				local step = { act = macroSelAct, slot = macroSelSlot, copy = autoCopy }
				if macroSelAct == "upg" then
					step.lvl = macroSelLvl
				end
				do
					local infS = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(macroSelSlot)]
					if infS then
						step.unitName = infS.name or infS.id
						step.unitId = infS.id
					end
				end
				table.insert(zs.MacroSteps, step)
				ConfigStore.MarkDirty()
				if MacroService.OnStepsEdited then
					MacroService.OnStepsEdited()
				else
					MacroService.ResetPlayback()
				end
				rebuildSteps()
				task.defer(function()
					if listFrame.Parent then
						listFrame.CanvasPosition = Vector2.new(0, 99999)
					end
				end)
				refreshMacroSummary()
				if refreshTeamTiles then refreshTeamTiles() end
				if refreshEditorMode then refreshEditorMode() end
			end)
			local delStepBtn = mkBtn(editorBar, 206, 5, 96, 28, "ลบขั้นนี้", Color3.fromRGB(185, 28, 28))
			delStepBtn.TextSize = 12
			delStepBtn.Visible = false
			delStepBtn.Activated:Connect(function()
				if editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] then
					table.remove(zs.MacroSteps, editingIdx)
					editingIdx = nil
					renormalizeMacroCopiesForSlots(nil)
					touchEditedStep()
				end
			end)
			local doneStepBtn = mkBtn(editorBar, 310, 5, 92, 28, "เสร็จ", Color3.fromRGB(22, 163, 74))
			doneStepBtn.TextSize = 12
			doneStepBtn.Visible = false
			doneStepBtn.Activated:Connect(function()
				editingIdx = nil
				rebuildSteps()
				if refreshEditorMode then refreshEditorMode() end
			end)
			refreshEditorMode = function()
				local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
				if stpNow then
					modeLbl.Text = "กำลังแก้ขั้นที่ " .. tostring(editingIdx) .. ": " .. macroUnitLabel(stpNow.slot)
					editorIcon.Visible = false
					modeLbl.Position = UDim2.new(0, 10, 0, 6)
					modeLbl.Size = UDim2.new(0, 190, 0, 20)
					addBtn.Visible = false
					delStepBtn.Visible = true
					doneStepBtn.Visible = true
				else
					modeLbl.Text = "ขั้นใหม่ · " .. macroUnitLabel(macroSelSlot)
					editorIcon.Visible = true
					modeLbl.Position = UDim2.new(0, 42, 0, 6)
					modeLbl.Size = UDim2.new(0, 242, 0, 20)
					addBtn.Visible = true
					delStepBtn.Visible = false
					doneStepBtn.Visible = false
				end
								do
					local iconSlot = stpNow and stpNow.slot or macroSelSlot
					editorIcon.BackgroundColor3 = SLOT_COLORS[((iconSlot or 1) - 1) % 6 + 1]
					for _, ch in ipairs(editorIcon:GetChildren()) do
						if ch:IsA("ViewportFrame") or ch:IsA("ImageLabel") then ch:Destroy() end
					end
					editorIconLbl.Visible = true
					editorIconLbl.Text = "?"
					local infI = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(iconSlot)]
					if infI then
						editorIconLbl.Text = string.sub(tostring(infI.name or infI.id), 1, 1)
						applyUnitIcon(editorIcon, editorIconLbl, infI, iconSlot)
					end
				end
				if refreshTeamTiles then refreshTeamTiles() end
				refreshEditorAll()
				refreshLvlColor()
				updateCopyLabel()
			end
			refreshEditorMode()
			-- ตั้งค่าสกิลในแท็บสกิล: ผูกกับ SmartAbilityState ชุดเดียวกับหน้าต่างหลัก (ค่ากลาง + กฎรายตัว)
			local saState = State.SmartAbilityState
			local saTriggerOptions = { "Enemy in Range", "Wave", "Cooldown" }
			local saTargetOptions = { "Any (Mob + Boss)", "Boss Only", "Normal Only" }
			local function saRuleOf(info)
				if info and info.id then return saState.UnitRules[info.id] end
				return nil
			end
			local function saEffectiveEnabled(info, slot)
				local rule = saRuleOf(info)
				if rule and rule.Enabled == true then return true end
				local cfg = State.SlotConfigs and State.SlotConfigs[slot]
				return cfg ~= nil and cfg.AutoAbility == true
			end
			local function saEnsureRule(info, slot)
				local rule = saRuleOf(info)
				if not rule then
					rule = { Enabled = saEffectiveEnabled(info, slot), SkillId = "", SkillName = "", TriggerMode = saState.TriggerMode, EnemyTarget = saState.TargetType, Wave = 0 }
					saState.UnitRules[info.id] = rule
				end
				return rule
			end
			local function saTextLbl(parent, x, y, w, text, size)
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(0, w, 0, 18)
				l.Position = UDim2.new(0, x, 0, y)
				l.BackgroundTransparency = 1
				l.Text = text
				l.Font = Enum.Font.GothamBold
				l.TextSize = size or 12
				l.TextColor3 = Color3.fromRGB(200, 206, 220)
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.Parent = parent
				return l
			end
			saTextLbl(skillScroll, 2, 8, 120, "ทริกเกอร์หลัก", 12)
			makeDropdown(skillScroll, 126, 4, 200, 26, function()
				return saState.TriggerMode
			end, function()
				local o = {}
				for _, v in ipairs(saTriggerOptions) do table.insert(o, { value = v, text = v }) end
				return o
			end, function(v)
				saState.TriggerMode = v
				ConfigStore.MarkDirty()
			end)
			saTextLbl(skillScroll, 2, 40, 120, "เป้าหมายหลัก", 12)
			makeDropdown(skillScroll, 126, 36, 200, 26, function()
				return saState.TargetType
			end, function()
				local o = {}
				for _, v in ipairs(saTargetOptions) do table.insert(o, { value = v, text = v }) end
				return o
			end, function(v)
				saState.TargetType = v
				ConfigStore.MarkDirty()
			end)
			saTextLbl(skillScroll, 2, 72, 120, "เริ่มใช้ตั้งแต่ Wave", 12)
			saTextLbl(skillScroll, 242, 72, 150, "0 = ทุกเวฟ", 11)
			local saWaveMinus = mkBtn(skillScroll, 126, 68, 26, 26, "-", Color3.fromRGB(58, 62, 84))
			local saWaveVal = Instance.new("TextLabel")
			saWaveVal.Size = UDim2.new(0, 52, 0, 26)
			saWaveVal.Position = UDim2.new(0, 154, 0, 68)
			saWaveVal.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
			saWaveVal.BorderSizePixel = 0
			saWaveVal.Font = Enum.Font.GothamBold
			saWaveVal.TextSize = 12
			saWaveVal.TextColor3 = Color3.fromRGB(255, 255, 255)
			saWaveVal.Text = tostring(saState.MinWave or 0)
			saWaveVal.Parent = skillScroll
			local saWaveValCorner = Instance.new("UICorner")
			saWaveValCorner.CornerRadius = UDim.new(0, 6)
			saWaveValCorner.Parent = saWaveVal
			local saWavePlus = mkBtn(skillScroll, 208, 68, 26, 26, "+", Color3.fromRGB(58, 62, 84))
			local function saRefreshWave()
				saWaveVal.Text = tostring(saState.MinWave or 0)
			end
			saWaveMinus.Activated:Connect(function()
				saState.MinWave = math.clamp((saState.MinWave or 0) - 1, 0, 100)
				ConfigStore.MarkDirty()
				saRefreshWave()
			end)
			saWavePlus.Activated:Connect(function()
				saState.MinWave = math.clamp((saState.MinWave or 0) + 1, 0, 100)
				ConfigStore.MarkDirty()
				saRefreshWave()
			end)
			saTextLbl(skillScroll, 2, 106, 360, "รายตัว — เปิด/ปิดสกิล และโหมดทริกเกอร์ของยูนิตนั้น", 12)
			local saRowY = 132
			local saEqCount = 0
			for slot = 1, 6 do
				local infS = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slot)]
				if infS then
					saEqCount += 1
					local capturedInfo = infS
					local capturedSlot = slot
					local row = Instance.new("Frame")
					row.Name = "SkillUnitRow"
					row.Size = UDim2.new(1, -6, 0, 36)
					row.Position = UDim2.new(0, 3, 0, saRowY)
					row.BackgroundColor3 = Color3.fromRGB(34, 36, 52)
					row.BorderSizePixel = 0
					row.Parent = skillScroll
					local rowCorner = Instance.new("UICorner")
					rowCorner.CornerRadius = UDim.new(0, 10)
					rowCorner.Parent = row
					local iconS = Instance.new("Frame")
					iconS.Size = UDim2.new(0, 24, 0, 24)
					iconS.Position = UDim2.new(0, 6, 0, 6)
					iconS.BackgroundColor3 = SLOT_COLORS[slot]
					iconS.BorderSizePixel = 0
					iconS.Parent = row
					local iconCorner = Instance.new("UICorner")
					iconCorner.CornerRadius = UDim.new(0, 6)
					iconCorner.Parent = iconS
					local iconLblS = Instance.new("TextLabel")
					iconLblS.Size = UDim2.new(1, 0, 1, 0)
					iconLblS.BackgroundTransparency = 1
					iconLblS.Text = string.sub(tostring(infS.name or infS.id), 1, 1)
					iconLblS.Font = Enum.Font.GothamBold
					iconLblS.TextSize = 12
					iconLblS.TextColor3 = Color3.fromRGB(255, 255, 255)
					iconLblS.Parent = iconS
					applyUnitIcon(iconS, iconLblS, infS, slot)
					local nameS = Instance.new("TextLabel")
					nameS.Size = UDim2.new(0, 118, 0, 15)
					nameS.Position = UDim2.new(0, 36, 0, 3)
					nameS.BackgroundTransparency = 1
					nameS.Text = tostring(infS.name or infS.id)
					nameS.Font = Enum.Font.GothamBold
					nameS.TextSize = 11
					nameS.TextColor3 = Color3.fromRGB(255, 255, 255)
					nameS.TextXAlignment = Enum.TextXAlignment.Left
					nameS.TextTruncate = Enum.TextTruncate.AtEnd
					nameS.Parent = row
					local modeS = Instance.new("TextLabel")
					modeS.Size = UDim2.new(0, 118, 0, 12)
					modeS.Position = UDim2.new(0, 36, 0, 19)
					modeS.BackgroundTransparency = 1
					modeS.Font = Enum.Font.Gotham
					modeS.TextSize = 9
					modeS.TextColor3 = Color3.fromRGB(150, 158, 175)
					modeS.TextXAlignment = Enum.TextXAlignment.Left
					modeS.Parent = row
					local function saRefreshRow()
						local ruleNow = saRuleOf(capturedInfo)
						modeS.Text = ruleNow and ("โหมด: " .. tostring(ruleNow.TriggerMode)) or "ใช้ค่ากลาง"
					end
					local modeBtnS = mkBtn(row, 160, 5, 132, 26, "", Color3.fromRGB(52, 56, 72))
					modeBtnS.TextSize = 11
					local function saRefreshModeBtn()
						local ruleNow = saRuleOf(capturedInfo)
						modeBtnS.Text = ((ruleNow and ruleNow.TriggerMode) or saState.TriggerMode) .. " v"
						saRefreshRow()
					end
					modeBtnS.Activated:Connect(function()
						local ruleNow = saEnsureRule(capturedInfo, capturedSlot)
						local cur = ruleNow.TriggerMode
						local nxt = saTriggerOptions[1]
						for i, v in ipairs(saTriggerOptions) do
							if v == cur then
								nxt = saTriggerOptions[(i % #saTriggerOptions) + 1]
								break
							end
						end
						ruleNow.TriggerMode = nxt
						ConfigStore.MarkDirty()
						saRefreshModeBtn()
					end)
					mkSwitch(row, 300, 5, 48, 26, function()
						return saEffectiveEnabled(capturedInfo, capturedSlot)
					end, function()
						local newVal = not saEffectiveEnabled(capturedInfo, capturedSlot)
						local cfgNow = State.SlotConfigs and State.SlotConfigs[capturedSlot]
						if cfgNow then cfgNow.AutoAbility = newVal end
						local ruleNow = saEnsureRule(capturedInfo, capturedSlot)
						ruleNow.Enabled = newVal
						ConfigStore.MarkDirty()
					end)
					saRefreshModeBtn()
					saRowY += 42
				end
			end
			if saEqCount == 0 then
				saTextLbl(skillScroll, 2, 140, 380, "ไม่มีข้อมูลยูนิตที่ติดตั้ง — เข้าแมตช์ก่อน", 12)
				saEqCount = 1
			end
			skillScroll.CanvasSize = UDim2.new(0, 0, 0, math.max(266, saRowY + 12))
			-- (สวิตช์เล่นต่อเองย้ายไปหน้าต่างหลักส่วน Macro แล้ว ไม่แสดงในป็อบอัปนี้)
			local teamTitle = Instance.new("TextLabel")
			teamTitle.Name = "TeamTitle"
			teamTitle.Size = UDim2.new(1, -28, 0, 15)
			teamTitle.Position = UDim2.new(0, 14, 0, 412)
			teamTitle.BackgroundTransparency = 1
			teamTitle.Text = "ตัวละครที่ติดตั้ง — แตะเพื่อเลือก Slot"
			teamTitle.Font = Enum.Font.GothamBold
			teamTitle.TextSize = 11
			teamTitle.TextColor3 = Color3.fromRGB(210, 216, 230)
			teamTitle.TextXAlignment = Enum.TextXAlignment.Left
			teamTitle.Parent = panel
			local teamTiles = {}
			refreshTeamTiles = function()
				local plannedBySlot = {}
				local plannedMaxLvlBySlot = {}
				for _, stp in ipairs(zs.MacroSteps or {}) do
					if stp.act == "upg" then
						local lvNow = tonumber(stp.lvl) or 1
						if lvNow > (plannedMaxLvlBySlot[stp.slot] or 0) then
							plannedMaxLvlBySlot[stp.slot] = lvNow
						end
					elseif stp.act == "place" then
						plannedBySlot[stp.slot] = (plannedBySlot[stp.slot] or 0) + 1
					end
				end
				for slot = 1, 6 do
					local t = teamTiles[slot]
					if t then
						local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slot)]
						local mine = 0
						if inf and inf.uuid then
							local uf3 = workspace:FindFirstChild("_UNITS")
							if uf3 then
								for _, u in ipairs(uf3:GetChildren()) do
									local s3 = u:FindFirstChild("_stats")
									local pu3 = s3 and s3:FindFirstChild("parent_unit")
									local isMin3 = pu3 and pu3:IsA("ObjectValue") and pu3.Value ~= nil
									local uu3 = s3 and s3:FindFirstChild("uuid")
									if not isMin3 and uu3 and tostring(uu3.Value) == tostring(inf.uuid) then
										mine += 1
									end
								end
							end
						end
						local cap3 = 0
						if inf then
							local cfg3 = State.SlotConfigs and State.SlotConfigs[slot]
							local mp3 = tonumber(cfg3 and cfg3.MaxPlace) or 0
							cap3 = (mp3 == 0) and (tonumber(inf.spawn_cap) or 5) or mp3
							local sc3 = tonumber(inf.spawn_cap)
							if sc3 then cap3 = math.min(cap3, sc3) end
							if cap3 < 0 then cap3 = 0 end
						end
						local planned = plannedBySlot[slot] or 0
						local remaining = math.max(0, cap3 - planned)
						local maxLvl3 = math.max(1, (inf and type(inf.upgrades) == "table") and #inf.upgrades or 1)
						local stpDisp = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
						local dispIsUpg = false
						if stpDisp then
							dispIsUpg = (stpDisp.act == "upg")
						else
							dispIsUpg = (macroSelAct == "upg")
						end
						t.countLbl.Text = dispIsUpg and string.format("อัปเกรด %d/%d", plannedMaxLvlBySlot[slot] or 0, maxLvl3) or string.format("วาง %d/%d", remaining, cap3)
						local selNow = (macroSelSlot == slot)
						t.stroke.Color = selNow and Color3.fromRGB(249, 115, 22) or Color3.fromRGB(70, 76, 95)
						t.stroke.Thickness = selNow and 2 or 1
						t.frame.BackgroundColor3 = selNow and Color3.fromRGB(52, 54, 72) or Color3.fromRGB(32, 32, 45)
					end
				end
			end
			local eqSlots = {}
			for sCheck = 1, 6 do
				if Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(sCheck)] then
					table.insert(eqSlots, sCheck)
				end
			end
			local tilesTotalW = (#eqSlots > 0) and (#eqSlots * 62 + (#eqSlots - 1) * 5) or 0
			local tilesStartX = math.floor((440 - tilesTotalW) / 2)
			for tileIdx, slot in ipairs(eqSlots) do
				local inf = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slot)]
				local tile = Instance.new("TextButton")
				tile.Name = "TeamTile" .. tostring(slot)
				tile.Size = UDim2.new(0, 62, 0, 48)
				tile.Position = UDim2.new(0, tilesStartX + (tileIdx - 1) * 67, 0, 430)
				tile.BackgroundColor3 = Color3.fromRGB(32, 32, 45)
				tile.BorderSizePixel = 0
				tile.Text = ""
				tile.AutoButtonColor = false
				tile.Parent = panel
				local tc = Instance.new("UICorner")
				tc.CornerRadius = UDim.new(0, 8)
				tc.Parent = tile
				local tst = Instance.new("UIStroke")
				tst.Color = Color3.fromRGB(70, 76, 95)
				tst.Thickness = 1
				tst.Parent = tile
				local iconTile = Instance.new("Frame")
				iconTile.Size = UDim2.new(0, 30, 0, 22)
				iconTile.Position = UDim2.new(0.5, -15, 0, 2)
				iconTile.BackgroundColor3 = SLOT_COLORS[slot]
				iconTile.BorderSizePixel = 0
				iconTile.Parent = tile
				local ic2 = Instance.new("UICorner")
				ic2.CornerRadius = UDim.new(0, 6)
				ic2.Parent = iconTile
				local iconLbl2 = Instance.new("TextLabel")
				iconLbl2.Size = UDim2.new(1, 0, 1, 0)
				iconLbl2.BackgroundTransparency = 1
				iconLbl2.Text = inf and string.sub(tostring(inf.name or inf.id), 1, 1) or "?"
				iconLbl2.Font = Enum.Font.GothamBold
				iconLbl2.TextSize = 12
				iconLbl2.TextColor3 = Color3.fromRGB(255, 255, 255)
				iconLbl2.Parent = iconTile
				applyUnitIcon(iconTile, iconLbl2, inf, slot)
				local nameLbl = Instance.new("TextLabel")
				nameLbl.Size = UDim2.new(1, -6, 0, 11)
				nameLbl.Position = UDim2.new(0, 3, 0, 26)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Text = inf and tostring(inf.name or inf.id) or ("Slot " .. slot)
				nameLbl.Font = Enum.Font.GothamBold
				nameLbl.TextSize = 8
				nameLbl.TextColor3 = Color3.fromRGB(230, 235, 245)
				nameLbl.TextXAlignment = Enum.TextXAlignment.Center
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nameLbl.Parent = tile
				local countLbl = Instance.new("TextLabel")
				countLbl.Size = UDim2.new(1, -6, 0, 11)
				countLbl.Position = UDim2.new(0, 3, 0, 38)
				countLbl.BackgroundTransparency = 1
				countLbl.Text = "0/0"
				countLbl.Font = Enum.Font.GothamBold
				countLbl.TextSize = 10
				countLbl.TextColor3 = Color3.fromRGB(180, 188, 205)
				countLbl.TextXAlignment = Enum.TextXAlignment.Center
				countLbl.TextTruncate = Enum.TextTruncate.AtEnd
				countLbl.Parent = tile
				teamTiles[slot] = { stroke = tst, countLbl = countLbl, frame = tile }
				local capturedSlot = slot
				tile.Activated:Connect(function()
					local stpNow = editingIdx and zs.MacroSteps and zs.MacroSteps[editingIdx] or nil
					if stpNow then
						local oldSlotNow = stpNow.slot
						if stpNow.act == "place" and capturedSlot ~= oldSlotNow then
							-- กันเปลี่ยนไปตัวที่วางขั้นครบ cap แล้ว
							local plannedNew = 0
							for _, s2 in ipairs(zs.MacroSteps or {}) do
								if s2 ~= stpNow and s2.act == "place" and s2.slot == capturedSlot then plannedNew += 1 end
							end
							local capNew = macroCopyCapForSlot(capturedSlot)
							if plannedNew >= capNew then
								pcall(function()
									Window:Notify({
										Title = "เปลี่ยนตัวไม่ได้",
										Content = string.format("Slot %d วางครบ cap %d ตัวแล้ว", capturedSlot, capNew),
										Type = "Warning",
										Duration = 3,
									})
								end)
								return
							end
						end
						stpNow.slot = capturedSlot
						local infNow = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(capturedSlot)]
						local maxNow = math.max(1, (infNow and type(infNow.upgrades) == "table") and #infNow.upgrades or 1)
						if stpNow.lvl then stpNow.lvl = math.clamp(stpNow.lvl, 1, maxNow) end
						if stpNow.act == "upg" then
							local placedCountNew = 0
							for _, s2 in ipairs(zs.MacroSteps or {}) do
								if s2.act == "place" and s2.slot == capturedSlot then placedCountNew += 1 end
							end
							stpNow.copy = math.clamp(tonumber(stpNow.copy) or 1, 1, math.max(1, placedCountNew))
						else
							stpNow.copy = math.clamp(tonumber(stpNow.copy) or 1, 1, macroCopyCapForSlot(capturedSlot))
						end
						if infNow then
							stpNow.unitName = infNow.name or infNow.id
							stpNow.unitId = infNow.id
						end
						renormalizeMacroCopiesForSlots({ [oldSlotNow] = true, [capturedSlot] = true })
						touchEditedStep()
					else
						macroSelSlot = capturedSlot
						macroSelLvl = math.clamp(macroSelLvl, 1, selMaxLvl())
						macroSelCopy = math.clamp(macroSelCopy, 1, macroCopyCapForSlot(capturedSlot))
						refreshTeamTiles()
						refreshEditorAll()
						refreshLvlColor()
						if refreshEditorMode then refreshEditorMode() end
					end
				end)
			end
			local function setActiveTab(which)
				local isSeq = (which == "seq")
				local isPos = (which == "pos")
				local isSkill = (which == "skill")
				listFrame.Visible = isSeq
				editorBar.Visible = isSeq
				-- (ไม่มีสวิตช์เล่นต่อเองในป็อบอัปแล้ว ตั้งค่าที่หน้าต่างหลัก)
				teamTitle.Visible = isSeq
				for _, t in pairs(teamTiles) do
					if t.frame then t.frame.Visible = isSeq end
				end
				posPage.Visible = isPos
				skillPage.Visible = isSkill
				seqTabBtn.BackgroundColor3 = isSeq and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(28, 32, 46)
				seqTabBtn.TextColor3 = isSeq and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 185, 210)
				posTabBtn.BackgroundColor3 = isPos and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(28, 32, 46)
				posTabBtn.TextColor3 = isPos and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 185, 210)
				skillTabBtn.BackgroundColor3 = isSkill and Color3.fromRGB(56, 108, 224) or Color3.fromRGB(28, 32, 46)
				skillTabBtn.TextColor3 = isSkill and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 185, 210)
			end
			seqTabBtn.Activated:Connect(function() setActiveTab("seq") end)
			posTabBtn.Activated:Connect(function() setActiveTab("pos") end)
			skillTabBtn.Activated:Connect(function() setActiveTab("skill") end)
			setActiveTab("seq")
			rebuildSteps()
			refreshTeamTiles()
		end

			if macroAddon and type(macroAddon.Dropdown) == "function" then
				local MACRO_MODE_LIST = { "Default", "Story", "Infinite", "Legend", "Raid", "Portal", "Dungeon", "Event" }
				local MACRO_ACTION_LIST = { "Place", "Upgrade", "Sell" }
				local selSlotIdx = 1
				local selUnitNum = 1
				local selActionKey = "place"
				local selTargetLv = 1
				local selStepIdx = 0
				local syncingStepUi = false

				local addonStepSelectDd = nil
				local addonSlotDd = nil
				local addonUnitSl = nil
				local addonActionDd = nil
				local addonLvSl = nil
				local addonStepsPara = nil

				local function getEquippedSlotLabel(slotNum)
					local unitName = nil
					pcall(function()
						local about = Inventory and Inventory.EquippedUnitsAbout
						local info = about and (about[tostring(slotNum)] or about[slotNum])
						if not info then
							local eq = Inventory and Inventory.EquippedUnits
							info = eq and (eq[tostring(slotNum)] or eq[slotNum])
						end
						if type(info) == "table" then
							unitName = info.name or info.Name or info.displayName or info.unitName or info.id
						elseif type(info) == "string" and info ~= "" then
							unitName = info
						end
					end)
					if unitName and unitName ~= "" then
						return string.format("Slot %d: %s", slotNum, tostring(unitName))
					end
					return string.format("Slot %d", slotNum)
				end

				local function buildSlotOptions()
					local list = {}
					for s = 1, 6 do
						table.insert(list, getEquippedSlotLabel(s))
					end
					return list
				end

				local function actionLabelFromKey(key)
					local k = string.lower(tostring(key or "place"))
					if k == "upgrade" or k == "upg" then return "Upgrade" end
					if k == "sell" then return "Sell" end
					return "Place"
				end

				local function getUnitLimits(slotNum)
					local maxPlace = 6
					local maxUpg = 12
					pcall(function()
						local about = Inventory and Inventory.EquippedUnitsAbout
						local inf = about and (about[tostring(slotNum)] or about[slotNum])
						if type(inf) == "table" then
							local sc = tonumber(inf.spawn_cap or inf.maxPlace or inf.max_place or inf.limit or inf.maxUnits)
							if sc and sc >= 1 then maxPlace = math.clamp(math.floor(sc), 1, 10) end
							if type(inf.upgrades) == "table" and #inf.upgrades > 0 then
								maxUpg = math.max(1, #inf.upgrades)
							end
						end
					end)
					return maxPlace, maxUpg
				end

				local function formatStepLine(idx, st)
					local slotN = tonumber(st.slot) or 1
					local rawUnitN = st.copy or st.unitNumber or st.unitIndex
					local unitN = tonumber(rawUnitN) or 1
					local actLbl = actionLabelFromKey(st.act or st.action)
					if actLbl == "Place" and rawUnitN == nil then
						local steps = zs.MacroSteps
						if type(steps) == "table" then
							local cnt = 0
							for i = 1, math.min(idx, #steps) do
								local s = steps[i]
								if type(s) == "table" and tonumber(s.slot) == slotN then
									local a = string.lower(tostring(s.act or s.action or "place"))
									if a == "place" then
										cnt += 1
									elseif a == "sell" then
										cnt = math.max(0, cnt - 1)
									end
								end
							end
							if cnt >= 1 then unitN = cnt end
						end
					end
					local unitLbl = (type(st.unitName) == "string" and st.unitName ~= "")
						and string.format("Slot %d: %s", slotN, st.unitName)
						or getEquippedSlotLabel(slotN)
					local lv = tonumber(st.targetLevel or st.lvl or st.level)
					local extra = ""
					if actLbl == "Upgrade" and lv and lv > 0 then
						local _, maxUpg = getUnitLimits(slotN)
						extra = (lv >= maxUpg) and (" Lv." .. tostring(lv) .. " (Max)") or (" Lv." .. tostring(lv))
					end
					return string.format("#%d %s (ตัวที่ %d) - %s%s", idx, unitLbl, unitN, actLbl, extra)
				end

				local function buildStepDropdownOptions()
					local steps = zs.MacroSteps
					if type(steps) ~= "table" or #steps == 0 then
						return { "(ยังไม่มีขั้น)" }
					end
					local list = {}
					for i, st in ipairs(steps) do
						table.insert(list, formatStepLine(i, st))
					end
					return list
				end

				local function formatAddonSteps()
					local modeName = tostring(mc.EditMode or "Default")
					local steps = zs.MacroSteps
					if type(steps) ~= "table" or #steps == 0 then
						return string.format("โหมด: %s (0 ขั้น)\nยังไม่มีขั้นในลำดับ — เลือก Slot แล้วกด + เพิ่มขั้นใหม่", modeName)
					end
					local selIdx = math.clamp(math.floor(tonumber(selStepIdx) or 1), 1, #steps)
					return string.format("โหมด: %s (%d ขั้น | เลือก #%d)\n▶ %s", modeName, #steps, selIdx, formatStepLine(selIdx, steps[selIdx]))
				end

				local function getMacroSlotProgress(slotNum, unitNum)
					local placedCount = 0
					local currentLv = 0
					local steps = zs.MacroSteps
					if type(steps) == "table" then
						for _, st in ipairs(steps) do
							if type(st) == "table" and tonumber(st.slot) == slotNum then
								local act = string.lower(tostring(st.act or st.action or "place"))
								if act == "place" then
									placedCount += 1
								elseif act == "sell" then
									placedCount = math.max(0, placedCount - 1)
								elseif (act == "upgrade" or act == "upg") and tonumber(st.copy or st.unitNumber or st.unitIndex) == unitNum then
									local lv = tonumber(st.targetLevel or st.lvl or st.level) or 0
									if lv > currentLv then currentLv = lv end
								end
							end
						end
					end
					return placedCount, currentLv
				end

				local function getDynamicUnitCap(slotNum, actionKey)
					local spawnCap, maxUpg = getUnitLimits(slotNum)
					local placedCount = getMacroSlotProgress(slotNum, selUnitNum)
					if actionKey == "place" then
						return math.min(placedCount + 1, spawnCap), placedCount, spawnCap, maxUpg
					end
					return math.max(1, math.min(placedCount, spawnCap)), placedCount, spawnCap, maxUpg
				end

				local function syncUnitAndActionConstraints()
					local unitCap, placedCount, spawnCap, maxUpg = getDynamicUnitCap(selSlotIdx, selActionKey)
					local _, curLv = getMacroSlotProgress(selSlotIdx, selUnitNum)
					if selUnitNum > unitCap then selUnitNum = unitCap end
					if selUnitNum < 1 then selUnitNum = 1 end
					if addonUnitSl then
						pcall(function()
							if type(addonUnitSl.UpdateName) == "function" then
								if selActionKey == "place" then
									if placedCount >= spawnCap then
										addonUnitSl:UpdateName(string.format("ตัวที่ (Max %d/%d)", spawnCap, spawnCap))
									else
										addonUnitSl:UpdateName(string.format("ตัวที่ (วางแล้ว %d/%d)", placedCount, spawnCap))
									end
								else
									if placedCount >= spawnCap then
										addonUnitSl:UpdateName(string.format("ตัวที่ (มีในลำดับ %d/%d • Max)", placedCount, spawnCap))
									else
										addonUnitSl:UpdateName(string.format("ตัวที่ (มีในลำดับ %d/%d)", placedCount, spawnCap))
									end
								end
							end
							if type(addonUnitSl.UpdateValue) == "function" then
								addonUnitSl:UpdateValue(selUnitNum)
							end
						end)
					end
					local isUpgrade = (selActionKey == "upgrade")
					if addonLvSl then
						pcall(function()
							if type(addonLvSl.SetVisibility) == "function" then
								addonLvSl:SetVisibility(isUpgrade)
							end
							if isUpgrade then
								if selTargetLv < 1 then selTargetLv = 1 end
								if selTargetLv > maxUpg then selTargetLv = maxUpg end
								if type(addonLvSl.UpdateName) == "function" then
									if selTargetLv >= maxUpg or curLv >= maxUpg then
										addonLvSl:UpdateName(string.format("เป้าหมาย Lv (สูงสุด %d • Max)", maxUpg))
									else
										addonLvSl:UpdateName(string.format("เป้าหมาย Lv (สูงสุด %d)", maxUpg))
									end
								end
								if type(addonLvSl.UpdateValue) == "function" then
									addonLvSl:UpdateValue(selTargetLv)
								end
							end
						end)
					end
				end

				local function loadSelectedStepIntoInputs()
					local steps = zs.MacroSteps
					local st = type(steps) == "table" and steps[selStepIdx] or nil
					if not st then
						syncUnitAndActionConstraints()
						return
					end
					syncingStepUi = true
					selSlotIdx = math.clamp(tonumber(st.slot) or 1, 1, 6)
					selUnitNum = math.clamp(tonumber(st.copy or st.unitNumber or st.unitIndex) or 1, 1, 10)
					selActionKey = string.lower(tostring(st.act or st.action or "place"))
					if selActionKey == "upg" then selActionKey = "upgrade" end
					selTargetLv = math.clamp(tonumber(st.targetLevel or st.lvl or st.level) or 1, 0, 15)
					pcall(function()
						if addonSlotDd and type(addonSlotDd.UpdateSelection) == "function" then
							addonSlotDd:UpdateSelection(getEquippedSlotLabel(selSlotIdx))
						end
						if addonActionDd and type(addonActionDd.UpdateSelection) == "function" then
							addonActionDd:UpdateSelection(actionLabelFromKey(selActionKey))
						end
					end)
					syncUnitAndActionConstraints()
					syncingStepUi = false
				end

				local addonStepNavLabel = nil
				local function updateStepNavLabel()
					if not addonStepNavLabel then return end
					local steps = zs.MacroSteps
					local count = (type(steps) == "table") and #steps or 0
					if count == 0 then
						addonStepNavLabel.Text = "ลำดับ 0 / 0"
					else
						addonStepNavLabel.Text = string.format("ลำดับ #%d / %d", selStepIdx, count)
					end
				end

				local function refreshAddonSteps(syncDropdown)
					local steps = zs.MacroSteps
					local count = (type(steps) == "table") and #steps or 0
					if count == 0 then
						selStepIdx = 0
					elseif selStepIdx < 1 or selStepIdx > count then
						selStepIdx = count
					end
					if syncDropdown and addonStepSelectDd then
						syncingStepUi = true
						pcall(function()
							local opts = buildStepDropdownOptions()
							if type(addonStepSelectDd.ClearOptions) == "function" then addonStepSelectDd:ClearOptions() end
							if type(addonStepSelectDd.InsertOptions) == "function" then addonStepSelectDd:InsertOptions(opts) end
							if type(addonStepSelectDd.UpdateSelection) == "function" then
								addonStepSelectDd:UpdateSelection(count > 0 and opts[selStepIdx] or opts[1])
							end
						end)
						syncingStepUi = false
					end
					updateStepNavLabel()
					if addonStepsPara and type(addonStepsPara.UpdateBody) == "function" then
						pcall(addonStepsPara.UpdateBody, addonStepsPara, formatAddonSteps())
					end
					refreshMacroSummary()
				end

				if type(macroAddon.Divider) == "function" then macroAddon:Divider() end
				if type(macroAddon.Header) == "function" then macroAddon:Header({ Text = "ตั้งค่าลำดับขั้น (Steps)" }) end

				macroAddon:Dropdown({
					Name = "โหมด Macro",
					Options = MACRO_MODE_LIST,
					Default = tostring(mc.EditMode or "Default"),
					IgnoreConfig = true,
					Callback = function(v)
						mc.EditMode = tostring(v or "Default")
						selStepIdx = 0
						ConfigStore.MarkDirty()
						syncUnitAndActionConstraints()
				refreshAddonSteps(true)
						loadSelectedStepIntoInputs()
					end,
				})

				if type(macroAddon.Paragraph) == "function" then
					addonStepsPara = macroAddon:Paragraph({
						Header = "ลำดับขั้นปัจจุบัน",
						Body = formatAddonSteps(),
					})
				end

				if macroAddon and macroAddon.addons then
					local navRow = Instance.new("Frame")
					navRow.Name = "StepNavRow"
					navRow.BackgroundTransparency = 1
					navRow.Size = UDim2.new(1, 0, 0, 34)
					navRow.Parent = macroAddon.addons

					local navConstraint = Instance.new("UISizeConstraint")
					navConstraint.MinSize = Vector2.new(180, 34)
					navConstraint.MaxSize = Vector2.new(340, 34)
					navConstraint.Parent = navRow

					local function makeNavBtn(text, pos, anchor)
						local btn = Instance.new("TextButton")
						btn.Size = UDim2.new(0, 38, 1, 0)
						btn.Position = pos
						btn.AnchorPoint = anchor
						btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						btn.BackgroundTransparency = 0.94
						btn.BorderSizePixel = 0
						btn.Text = text
						btn.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
						btn.TextSize = 14
						btn.TextColor3 = Color3.fromRGB(255, 255, 255)
						btn.AutoButtonColor = true
						btn.ZIndex = 1006
						btn.Parent = navRow
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(0, 8)
						corner.Parent = btn
						local stroke = Instance.new("UIStroke")
						stroke.Color = Color3.fromRGB(255, 255, 255)
						stroke.Transparency = 0.86
						stroke.Thickness = 1
						stroke.Parent = btn
						return btn
					end

					local prevBtn = makeNavBtn("<", UDim2.fromScale(0, 0), Vector2.new(0, 0))
					local nextBtn = makeNavBtn(">", UDim2.fromScale(1, 0), Vector2.new(1, 0))

					local midLbl = Instance.new("TextLabel")
					midLbl.Name = "StepNavLabel"
					midLbl.Size = UDim2.new(1, -84, 1, 0)
					midLbl.Position = UDim2.fromOffset(42, 0)
					midLbl.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					midLbl.BackgroundTransparency = 0.96
					midLbl.BorderSizePixel = 0
					midLbl.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					midLbl.TextSize = 13
					midLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
					midLbl.Text = "ลำดับ 0 / 0"
					midLbl.ZIndex = 1006
					midLbl.Parent = navRow
					local midCorner = Instance.new("UICorner")
					midCorner.CornerRadius = UDim.new(0, 8)
					midCorner.Parent = midLbl
					local midStroke = Instance.new("UIStroke")
					midStroke.Color = Color3.fromRGB(255, 255, 255)
					midStroke.Transparency = 0.9
					midStroke.Thickness = 1
					midStroke.Parent = midLbl
					addonStepNavLabel = midLbl

					prevBtn.Activated:Connect(UIThread.callback(function()
						local steps = zs.MacroSteps
						if type(steps) == "table" and #steps > 0 then
							selStepIdx = (selStepIdx <= 1) and #steps or (selStepIdx - 1)
							loadSelectedStepIntoInputs()
							syncUnitAndActionConstraints()
				refreshAddonSteps(true)
						end
					end))
					nextBtn.Activated:Connect(UIThread.callback(function()
						local steps = zs.MacroSteps
						if type(steps) == "table" and #steps > 0 then
							selStepIdx = (selStepIdx >= #steps or selStepIdx < 1) and 1 or (selStepIdx + 1)
							loadSelectedStepIntoInputs()
							syncUnitAndActionConstraints()
				refreshAddonSteps(true)
						end
					end))
				end

				local initialSlotOpts = buildSlotOptions()
				addonSlotDd = macroAddon:Dropdown({
					Name = "เลือก Slot",
					Options = initialSlotOpts,
					Default = initialSlotOpts[1],
					IgnoreConfig = true,
					Callback = function(v)
						if syncingStepUi then return end
						selSlotIdx = tonumber(string.match(tostring(v), "Slot%s*(%d+)")) or 1
						syncingStepUi = true
						syncUnitAndActionConstraints()
						syncingStepUi = false
					end,
				})

				addonActionDd = macroAddon:Dropdown({
					Name = "การกระทำ",
					Options = MACRO_ACTION_LIST,
					Default = "Place",
					IgnoreConfig = true,
					Callback = function(v)
						if syncingStepUi then return end
						selActionKey = string.lower(tostring(v or "place"))
						syncingStepUi = true
						syncUnitAndActionConstraints()
						syncingStepUi = false
					end,
				})

				if type(macroAddon.Slider) == "function" then
					addonUnitSl = macroAddon:Slider({
						Name = "ตัวที่",
						Default = 1,
						Minimum = 1,
						Maximum = 10,
						Precision = 0,
						IgnoreConfig = true,
						Callback = function(v)
							if syncingStepUi then return end
							local unitCap = getDynamicUnitCap(selSlotIdx, selActionKey)
							selUnitNum = math.clamp(math.floor((tonumber(v) or 1) + 0.5), 1, unitCap)
							syncingStepUi = true
							if selUnitNum ~= v and type(addonUnitSl.UpdateValue) == "function" then
								pcall(addonUnitSl.UpdateValue, addonUnitSl, selUnitNum)
							end
							syncUnitAndActionConstraints()
							syncingStepUi = false
						end,
					})
				end

				if type(macroAddon.Slider) == "function" then
					addonLvSl = macroAddon:Slider({
						Name = "เป้าหมาย Lv (Upgrade)",
						Default = 1,
						Minimum = 1,
						Maximum = 15,
						Precision = 0,
						IgnoreConfig = true,
						Callback = function(v)
							if syncingStepUi then return end
							local _, maxUpg = getUnitLimits(selSlotIdx)
							selTargetLv = math.clamp(math.floor((tonumber(v) or 1) + 0.5), 1, maxUpg)
							syncingStepUi = true
							if selTargetLv ~= v and type(addonLvSl.UpdateValue) == "function" then
								pcall(addonLvSl.UpdateValue, addonLvSl, selTargetLv)
							end
							if type(addonLvSl.UpdateName) == "function" then
								local _, curLv = getMacroSlotProgress(selSlotIdx, selUnitNum)
								if selTargetLv >= maxUpg or curLv >= maxUpg then
									addonLvSl:UpdateName(string.format("เป้าหมาย Lv (สูงสุด %d • Max)", maxUpg))
								else
									addonLvSl:UpdateName(string.format("เป้าหมาย Lv (สูงสุด %d)", maxUpg))
								end
							end
							syncingStepUi = false
						end,
					})
				end

				do
					local function autoRefreshUnitList()
						if addonSlotDd then
							syncingStepUi = true
							pcall(function()
								local opts = buildSlotOptions()
								if type(addonSlotDd.ClearOptions) == "function" then addonSlotDd:ClearOptions() end
								if type(addonSlotDd.InsertOptions) == "function" then addonSlotDd:InsertOptions(opts) end
								if type(addonSlotDd.UpdateSelection) == "function" then addonSlotDd:UpdateSelection(opts[selSlotIdx] or opts[1]) end
							end)
							syncingStepUi = false
						end
						syncUnitAndActionConstraints()
				refreshAddonSteps(true)
					end
					if Signals and Signals.EquippedChanged and type(Signals.EquippedChanged.Connect) == "function" then
						Signals.EquippedChanged:Connect(function()
							task.defer(autoRefreshUnitList)
						end)
					end
					task.delay(2, autoRefreshUnitList)

					if macroAddon and macroAddon.addons then
						local gridFrame = Instance.new("Frame")
						gridFrame.Name = "MacroActionsGrid2x2"
						gridFrame.BackgroundTransparency = 1
						gridFrame.Size = UDim2.new(1, 0, 0, 74)
						gridFrame.Parent = macroAddon.addons

						local gridConstraint = Instance.new("UISizeConstraint")
						gridConstraint.MinSize = Vector2.new(180, 74)
						gridConstraint.MaxSize = Vector2.new(340, 74)
						gridConstraint.Parent = gridFrame

						local gridLayout = Instance.new("UIGridLayout")
						gridLayout.CellSize = UDim2.new(0.5, -3, 0, 34)
						gridLayout.CellPadding = UDim2.fromOffset(6, 6)
						gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
						gridLayout.Parent = gridFrame

						local function makeGridBtn(order, labelText, onClick)
							local btn = Instance.new("TextButton")
							btn.Name = "GridBtn" .. tostring(order)
							btn.LayoutOrder = order
							btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
							btn.BackgroundTransparency = 0.94
							btn.BorderSizePixel = 0
							btn.Text = labelText
							btn.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
							btn.TextSize = 12
							btn.TextColor3 = Color3.fromRGB(255, 255, 255)
							btn.TextTruncate = Enum.TextTruncate.AtEnd
							btn.AutoButtonColor = true
							btn.ZIndex = 1006
							btn.Parent = gridFrame
							local corner = Instance.new("UICorner")
							corner.CornerRadius = UDim.new(0, 8)
							corner.Parent = btn
							local stroke = Instance.new("UIStroke")
							stroke.Color = Color3.fromRGB(255, 255, 255)
							stroke.Transparency = 0.86
							stroke.Thickness = 1
							stroke.Parent = btn
							btn.Activated:Connect(UIThread.callback(onClick))
							return btn
						end

						makeGridBtn(1, "+ เพิ่มขั้นใหม่", function()
							local steps = zs.MacroSteps or {}
							local newStep = {
								slot = selSlotIdx,
								copy = selUnitNum,
								unitNumber = selUnitNum,
								unitIndex = selUnitNum,
								act = (selActionKey == "upgrade") and "upg" or selActionKey,
								action = selActionKey,
							}
							if selActionKey == "upgrade" and selTargetLv > 0 then
								newStep.lvl = selTargetLv
								newStep.targetLevel = selTargetLv
								newStep.level = selTargetLv
							end
							table.insert(steps, newStep)
							zs.MacroSteps = steps
							selStepIdx = #steps
							ConfigStore.MarkDirty()
							syncUnitAndActionConstraints()
				refreshAddonSteps(true)
							UI:Notify({ Title = "Macro", Content = "เพิ่มขั้น #" .. tostring(selStepIdx) .. " สำเร็จ", Duration = 2 })
						end)

						makeGridBtn(2, "บันทึกทับขั้นที่เลือก", function()
							local steps = zs.MacroSteps
							if type(steps) ~= "table" or not steps[selStepIdx] then
								UI:Notify({ Title = "Macro", Content = "ยังไม่ได้เลือกขั้นที่จะแก้ไข", Duration = 2 })
								return
							end
							local edited = steps[selStepIdx]
							edited.slot = selSlotIdx
							edited.copy = selUnitNum
							edited.unitNumber = selUnitNum
							edited.unitIndex = selUnitNum
							edited.act = (selActionKey == "upgrade") and "upg" or selActionKey
							edited.action = selActionKey
							if selActionKey == "upgrade" and selTargetLv > 0 then
								edited.lvl = selTargetLv
								edited.targetLevel = selTargetLv
								edited.level = selTargetLv
							else
								edited.lvl = nil
								edited.targetLevel = nil
								edited.level = nil
							end
							zs.MacroSteps = steps
							ConfigStore.MarkDirty()
							syncUnitAndActionConstraints()
				refreshAddonSteps(true)
							UI:Notify({ Title = "Macro", Content = "อัปเดตขั้น #" .. tostring(selStepIdx) .. " แล้ว", Duration = 2 })
						end)

						local function showMacroConfirmModal(titleText, bodyText, confirmText, onConfirm)
							local hostGui = (macroAddon and macroAddon.addons and macroAddon.addons:FindFirstAncestorOfClass("ScreenGui"))
								or game:GetService("CoreGui"):FindFirstChildOfClass("ScreenGui")
							if not hostGui then
								if type(onConfirm) == "function" then onConfirm() end
								return
							end
							local old = hostGui:FindFirstChild("MacroConfirmOverlay")
							if old then old:Destroy() end

							local overlay = Instance.new("TextButton")
							overlay.Name = "MacroConfirmOverlay"
							overlay.Size = UDim2.fromScale(1, 1)
							overlay.Position = UDim2.fromScale(0, 0)
							overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
							overlay.BackgroundTransparency = 0.45
							overlay.BorderSizePixel = 0
							overlay.Text = ""
							overlay.AutoButtonColor = false
							overlay.ZIndex = 2000
							overlay.Parent = hostGui

							local card = Instance.new("Frame")
							card.Name = "ConfirmCard"
							card.AnchorPoint = Vector2.new(0.5, 0.5)
							card.Position = UDim2.fromScale(0.5, 0.5)
							card.Size = UDim2.fromOffset(310, 152)
							card.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
							card.BorderSizePixel = 0
							card.ZIndex = 2001
							card.Parent = overlay
							local cardCorner = Instance.new("UICorner")
							cardCorner.CornerRadius = UDim.new(0, 12)
							cardCorner.Parent = card
							local cardStroke = Instance.new("UIStroke")
							cardStroke.Color = Color3.fromRGB(239, 68, 68)
							cardStroke.Thickness = 1.5
							cardStroke.Transparency = 0.1
							cardStroke.Parent = card

							local titleLbl = Instance.new("TextLabel")
							titleLbl.BackgroundTransparency = 1
							titleLbl.Position = UDim2.fromOffset(16, 14)
							titleLbl.Size = UDim2.new(1, -32, 0, 24)
							titleLbl.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
							titleLbl.TextSize = 15
							titleLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
							titleLbl.TextXAlignment = Enum.TextXAlignment.Left
							titleLbl.Text = tostring(titleText or "⚠ คำเตือน")
							titleLbl.ZIndex = 2002
							titleLbl.Parent = card

							local bodyLbl = Instance.new("TextLabel")
							bodyLbl.BackgroundTransparency = 1
							bodyLbl.Position = UDim2.fromOffset(16, 44)
							bodyLbl.Size = UDim2.new(1, -32, 0, 48)
							bodyLbl.FontFace = Font.new(assets.interFont, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
							bodyLbl.TextSize = 13
							bodyLbl.TextColor3 = Color3.fromRGB(228, 228, 234)
							bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
							bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
							bodyLbl.TextWrapped = true
							bodyLbl.Text = tostring(bodyText or "")
							bodyLbl.ZIndex = 2002
							bodyLbl.Parent = card

							local cancelBtn = Instance.new("TextButton")
							cancelBtn.Size = UDim2.new(0.5, -20, 0, 34)
							cancelBtn.Position = UDim2.new(0, 16, 1, -48)
							cancelBtn.BackgroundColor3 = Color3.fromRGB(48, 48, 56)
							cancelBtn.BorderSizePixel = 0
							cancelBtn.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
							cancelBtn.TextSize = 13
							cancelBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
							cancelBtn.Text = "ยกเลิก"
							cancelBtn.ZIndex = 2002
							cancelBtn.Parent = card
							local cCorner = Instance.new("UICorner")
							cCorner.CornerRadius = UDim.new(0, 8)
							cCorner.Parent = cancelBtn

							local okBtn = Instance.new("TextButton")
							okBtn.Size = UDim2.new(0.5, -20, 0, 34)
							okBtn.Position = UDim2.new(0.5, 4, 1, -48)
							okBtn.BackgroundColor3 = Color3.fromRGB(220, 38, 38)
							okBtn.BorderSizePixel = 0
							okBtn.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
							okBtn.TextSize = 13
							okBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
							okBtn.Text = tostring(confirmText or "ยืนยัน")
							okBtn.ZIndex = 2002
							okBtn.Parent = card
							local oCorner = Instance.new("UICorner")
							oCorner.CornerRadius = UDim.new(0, 8)
							oCorner.Parent = okBtn

							local watchConns = {}
							local function closeModal()
								for _, conn in ipairs(watchConns) do
									pcall(function() conn:Disconnect() end)
								end
								table.clear(watchConns)
								if overlay and overlay.Parent then overlay:Destroy() end
							end
							local baseFrame = hostGui:FindFirstChild("Base", true)
							if baseFrame and baseFrame:IsA("GuiObject") then
								table.insert(watchConns, baseFrame:GetPropertyChangedSignal("Visible"):Connect(function()
									if not baseFrame.Visible then
										closeModal()
									end
								end))
							end
							for _, ch in ipairs(hostGui:GetChildren()) do
								if ch ~= overlay and ch:IsA("GuiObject") and ch.Visible then
									local ref = ch
									table.insert(watchConns, ref:GetPropertyChangedSignal("Visible"):Connect(function()
										if not ref.Visible then
											closeModal()
										end
									end))
								end
							end
							if macroAddon and macroAddon.addons then
								local cur = macroAddon.addons
								while cur and cur ~= hostGui do
									if cur:IsA("GuiObject") then
										local ref = cur
										table.insert(watchConns, ref:GetPropertyChangedSignal("Visible"):Connect(function()
											if not ref.Visible then
												closeModal()
											end
										end))
									end
									cur = cur.Parent
								end
							end
							if hostGui:IsA("ScreenGui") then
								table.insert(watchConns, hostGui:GetPropertyChangedSignal("Enabled"):Connect(function()
									if not hostGui.Enabled then
										closeModal()
									end
								end))
							end
							table.insert(watchConns, game:GetService("RunService").Heartbeat:Connect(function()
								if not overlay or not overlay.Parent then
									closeModal()
									return
								end
								local closed = false
								if Window and Window._raw and type(Window._raw.GetState) == "function" then
									local okS, st = pcall(Window._raw.GetState, Window._raw)
									if okS and st == false then closed = true end
								elseif Window and type(Window.GetState) == "function" then
									local okS, st = pcall(Window.GetState, Window)
									if okS and st == false then closed = true end
								end
								if not closed and macroAddon and macroAddon.addons then
									local cur = macroAddon.addons
									while cur and cur ~= hostGui do
										if cur:IsA("GuiObject") and not cur.Visible then
											closed = true
											break
										end
										cur = cur.Parent
									end
								end
								if closed then
									closeModal()
								end
							end))
							overlay.Destroying:Connect(function()
								for _, conn in ipairs(watchConns) do
									pcall(function() conn:Disconnect() end)
								end
								table.clear(watchConns)
							end)
							overlay.Activated:Connect(closeModal)
							cancelBtn.Activated:Connect(closeModal)
							okBtn.Activated:Connect(UIThread.callback(function()
								closeModal()
								if type(onConfirm) == "function" then onConfirm() end
							end))
						end

						makeGridBtn(3, "ลบขั้นตอนที่เลือก", function()
							local steps = zs.MacroSteps
							if type(steps) ~= "table" or not steps[selStepIdx] then
								UI:Notify({ Title = "Macro", Content = "ยังไม่ได้เลือกขั้นตอนที่จะลบ", Duration = 2 })
								return
							end
							local targetIdx = selStepIdx
							local targetDesc = formatStepLine(targetIdx, steps[targetIdx])
							showMacroConfirmModal(
								"⚠ คำเตือน: ลบขั้นตอนที่เลือก",
								"ต้องการลบขั้นตอนนี้ออกจริงหรือไม่?\n" .. targetDesc,
								"ยืนยันลบ",
								function()
									local curSteps = zs.MacroSteps
									if type(curSteps) == "table" and curSteps[targetIdx] then
										table.remove(curSteps, targetIdx)
										zs.MacroSteps = curSteps
										selStepIdx = math.min(targetIdx, #curSteps)
										ConfigStore.MarkDirty()
										syncUnitAndActionConstraints()
										refreshAddonSteps(true)
										loadSelectedStepIntoInputs()
										UI:Notify({ Title = "Macro", Content = "ลบขั้น #" .. tostring(targetIdx) .. " แล้ว", Duration = 2 })
									end
								end
							)
						end)

						makeGridBtn(4, "ล้างขั้นตอนทั้งหมด", function()
							local steps = zs.MacroSteps
							local count = (type(steps) == "table") and #steps or 0
							if count == 0 then
								UI:Notify({ Title = "Macro", Content = "ไม่มีขั้นตอนให้ล้าง", Duration = 2 })
								return
							end
							showMacroConfirmModal(
								"⚠ คำเตือน: ล้างขั้นตอนทั้งหมด",
								string.format("ต้องการล้างขั้นตอน Macro ทั้งหมด (%d ขั้น) จริงหรือไม่?\nการกระทำนี้ย้อนกลับไม่ได้", count),
								"ยืนยันล้างทั้งหมด",
								function()
									zs.MacroSteps = {}
									selStepIdx = 0
									ConfigStore.MarkDirty()
									syncUnitAndActionConstraints()
									refreshAddonSteps(true)
									UI:Notify({ Title = "Macro", Content = "ล้างขั้นตอน Macro ทั้งหมดแล้ว", Duration = 2 })
								end
							)
						end)

						local insertBtn = Instance.new("TextButton")
						insertBtn.Name = "InsertStepBtn"
						insertBtn.Size = UDim2.new(1, 0, 0, 34)
						insertBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
						insertBtn.BackgroundTransparency = 0.94
						insertBtn.BorderSizePixel = 0
						insertBtn.Text = "แทรกขั้นที่เลือก"
						insertBtn.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
						insertBtn.TextSize = 12
						insertBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
						insertBtn.AutoButtonColor = true
						insertBtn.ZIndex = 1006
						insertBtn.Parent = macroAddon.addons
						local insConstraint = Instance.new("UISizeConstraint")
						insConstraint.MinSize = Vector2.new(180, 34)
						insConstraint.MaxSize = Vector2.new(340, 34)
						insConstraint.Parent = insertBtn
						local insCorner = Instance.new("UICorner")
						insCorner.CornerRadius = UDim.new(0, 8)
						insCorner.Parent = insertBtn
						local insStroke = Instance.new("UIStroke")
						insStroke.Color = Color3.fromRGB(255, 255, 255)
						insStroke.Transparency = 0.86
						insStroke.Thickness = 1
						insStroke.Parent = insertBtn
						insertBtn.Activated:Connect(UIThread.callback(function()
							local steps = zs.MacroSteps or {}
							local insertIdx = (#steps == 0) and 1 or math.clamp(tonumber(selStepIdx) or (#steps + 1), 1, #steps + 1)
							local newStep = {
								slot = selSlotIdx,
								copy = selUnitNum,
								unitNumber = selUnitNum,
								unitIndex = selUnitNum,
								act = (selActionKey == "upgrade") and "upg" or selActionKey,
								action = selActionKey,
							}
							if selActionKey == "upgrade" and selTargetLv > 0 then
								newStep.lvl = selTargetLv
								newStep.targetLevel = selTargetLv
								newStep.level = selTargetLv
							end
							table.insert(steps, insertIdx, newStep)
							zs.MacroSteps = steps
							selStepIdx = insertIdx
							ConfigStore.MarkDirty()
							syncUnitAndActionConstraints()
							refreshAddonSteps(true)
							UI:Notify({ Title = "Macro", Content = "แทรกขั้น #" .. tostring(insertIdx) .. " สำเร็จ", Duration = 2 })
						end))
					end
				end

				syncUnitAndActionConstraints()
				refreshAddonSteps(true)
			end
			refreshMacroSummary()
		end
		local secWave = apRight:AddSection({ Title = "Wave Action (ออก/รีเกมตามเวฟ)", LayoutOrder = 2 })
		secWave:AddToggle({
			Title = "Enable Wave Action",
			Default = ap.WaveActionEnabled == true,
			Callback = function(v)
				ap.WaveActionEnabled = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		secWave:AddDropdown({
			Title = "Wave Action",
			Options = { "Restart / Replay", "Back to Lobby" },
			Default = ap.WaveAction or "Restart / Replay",
			Callback = function(v)
				ap.WaveAction = tostring(v)
				ConfigStore.MarkDirty()
			end,
		})
		secWave:AddSlider({
			Title = "Target Wave",
			Min = 1,
			Max = 200,
			Increment = 1,
			Default = tonumber(ap.WaveActionTarget) or 20,
			Callback = function(v)
				ap.WaveActionTarget = math.clamp(math.floor(v + 0.5), 1, 200)
				ConfigStore.MarkDirty()
			end,
		})
		secWave:AddToggle({
			Title = "Only in Infinite Mode",
			Default = ap.WaveActionOnlyInfinite == true,
			Callback = function(v)
				ap.WaveActionOnlyInfinite = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		local secZone = apRight:AddSection({ Title = "Zone (ระยะการวาง 0=จุดเกิด, 100=ฐาน) — แยกตามโหมด/ด่าน", LayoutOrder = 1 })
		local zonePara = secZone:AddParagraph({
			Title = "Editing Stage Zone",
			Content = "กำลังโหลด...",
		})
		secZone:AddToggle({
			Title = "แสดงพรีวิว Zone",
			Description = "แสดงวง Ground / Hill / Farm / Custom Spot บนแผนที่จริงในเกม",
			Default = ap.ShowZonePreview == true,
			Callback = function(v)
				ap.ShowZonePreview = (v == true)
				ConfigStore.MarkDirty()
				if v then
					pcall(function() AutoPlayVisuals.UpdateZonePreview() end)
				else
					pcall(function() AutoPlayVisuals.DestroyZonePreview() end)
				end
			end,
		})
		local selMode, selMap = State.LobbyState.Mode or "Story", "Mode Default (All Maps)"
		local isSyncingZoneUi = false
		local function activeModeAndMapLocal()
			local mk = tostring((MatchSession and MatchSession.ModeKey) or State.LobbyState.Mode or "Story")
			if mk == "Misty Tower" then
				return "Misty Tower", "Misty Tower"
			end
			local sl = tostring((MatchSession and MatchSession.StageLabel) or "")
			local mp = (not GameEnv.IsLobby and sl ~= "" and sl ~= "Mode Default (All Stages)") and sl or "Mode Default (All Maps)"
			return mk, mp
		end
		do
			local okA, mkA, mpA = pcall(activeModeAndMapLocal)
			if okA and type(mkA) == "string" then
				selMode, selMap = mkA, mpA
			end
		end
		local selLane = 1
		pcall(function()
			local laneFn = (AutoPlayVisuals and AutoPlayVisuals.GetLaneSummary) or (getgenv and getgenv().__AA_GetLaneSummary)
			if type(laneFn) == "function" and not (GameEnv and GameEnv.IsLobby) then
				local okL, info = pcall(laneFn)
				if okL and type(info) == "table" then
					local c = (tonumber(info.active) or 0) > 0 and tonumber(info.active) or tonumber(info.total)
					if c and c >= 1 then selLane = math.clamp(c, 1, 3) end
				end
			end
		end)
		local zoneVals = { ground = 50, hill = 50, farm = 100 }
		do
			local okE, e0 = pcall(function() return MatchSession.GetStageZoneEntry(selMode, selMap, selLane) end)
			if okE and type(e0) == "table" then
				zoneVals.ground = tonumber(e0.ground) or 50
				zoneVals.hill = tonumber(e0.hill) or 50
				zoneVals.farm = tonumber(e0.farm) or 100
			end
		end
		local zoneModeDd, zoneMapDd = nil, nil
		local zoneLaneLbl = nil
		local groundZoneSl, hillZoneSl, farmZoneSl = nil, nil, nil
		local function updateZoneLaneLabel()
			if zoneLaneLbl then
				zoneLaneLbl.Text = string.format("Lane %d / 3", selLane)
			end
		end
		local function currentStageKeyLocal()
			local ok, sk = pcall(function() return (Inventory.GetCurrentStageZoneKey(State.LobbyState.Mode)) end)
			return ok and sk or "-"
		end
		local function editingKeyLocal()
			if MatchSession and MatchSession.GetStageZoneKeyFor then
				local ok, k = pcall(function() return MatchSession.GetStageZoneKeyFor(selMode, selMap, selLane) end)
				if ok and type(k) == "string" then return k end
			end
			return tostring(selMode) .. string.format(" :: %d %s", selLane, selLane == 1 and "Lane" or "Lanes")
		end
		local function updateZoneText()
			pcall(function()
				local txt = editingKeyLocal()
				local laneFn = (AutoPlayVisuals and AutoPlayVisuals.GetLaneSummary) or (getgenv and getgenv().__AA_GetLaneSummary)
				if type(laneFn) == "function" and not (GameEnv and GameEnv.IsLobby) then
					local okL, info = pcall(laneFn)
					if okL and type(info) == "table" then
						local act = tonumber(info.active) or 0
						local tot = tonumber(info.total) or 0
						if act > 0 then
							txt = txt .. string.format(" • Active Lanes: %d/%d", act, tot)
						elseif tot > 0 then
							txt = txt .. string.format(" • Lanes: %d", tot)
						end
					end
				end
				zonePara:Set({ Title = "Editing Stage Zone", Content = txt })
			end)
		end
		local function loadEntryToSliders()
			if MatchSession and MatchSession.GetStageZoneEntry then
				local ok, e = pcall(function() return MatchSession.GetStageZoneEntry(selMode, selMap, selLane) end)
				if ok and type(e) == "table" then
					zoneVals.ground = tonumber(e.ground) or 50
					zoneVals.hill = tonumber(e.hill) or 50
					zoneVals.farm = tonumber(e.farm) or 100
				end
			end
			ap.EditingZoneLane = selLane
			ap.GroundZonePct = zoneVals.ground
			ap.HillZonePct = zoneVals.hill
			ap.FarmZonePct = zoneVals.farm
			updateZoneLaneLabel()
			isSyncingZoneUi = true
			pcall(function() if groundZoneSl and groundZoneSl.Set then groundZoneSl:Set(zoneVals.ground, true) end end)
			pcall(function() if hillZoneSl and hillZoneSl.Set then hillZoneSl:Set(zoneVals.hill, true) end end)
			pcall(function() if farmZoneSl and farmZoneSl.Set then farmZoneSl:Set(zoneVals.farm, true) end end)
			isSyncingZoneUi = false
			if ap.ShowZonePreview == true and AutoPlayVisuals and AutoPlayVisuals.UpdateZonePreview then
				pcall(function() AutoPlayVisuals.UpdateZonePreview() end)
			end
			updateZoneText()
		end
		local function saveZoneVals()
			ap.EditingZoneLane = selLane
			if MatchSession and MatchSession.SetStageZoneEntry then
				pcall(function() return MatchSession.SetStageZoneEntry(selMode, selMap, zoneVals.ground, zoneVals.hill, zoneVals.farm, selLane) end)
			end
			ap.GroundZonePct = zoneVals.ground
			ap.HillZonePct = zoneVals.hill
			ap.FarmZonePct = zoneVals.farm
			ConfigStore.MarkDirty()
			if Signals and Signals.ZoneChanged then
				pcall(function() Signals.ZoneChanged:Fire() end)
			end
			if ap.ShowZonePreview == true and AutoPlayVisuals and AutoPlayVisuals.UpdateZonePreview then
				pcall(function() AutoPlayVisuals.UpdateZonePreview() end)
			end
			updateZoneText()
		end
		local function syncMapDropdownVisibility(mOpts)
			local hasMaps = (type(mOpts) == "table" and #mOpts > 1)
			if zoneMapDd and type(zoneMapDd.SetVisible) == "function" then
				pcall(zoneMapDd.SetVisible, zoneMapDd, hasMaps)
			end
			return hasMaps
		end
		local function ensureCurrentMapInOptions(opts, mode)
			local list = (type(opts) == "table") and opts or {}
			local curMk, curMp = activeModeAndMapLocal()
			if mode == curMk and type(curMp) == "string" and curMp ~= "" and curMp ~= "Mode Default (All Maps)" then
				if #list == 0 then
					list = { "Mode Default (All Maps)", curMp }
				elseif not table.find(list, curMp) then
					table.insert(list, 2, curMp)
				end
			end
			return list, curMk, curMp
		end
		zoneModeDd = secZone:AddDropdown({
			Title = "Stage Zone Mode",
			Options = (State.Constants and State.Constants.ALL_LOBBY_MODES) or { "Story", "Infinite", "Legend Stage", "Raid", "Event", "Challenge", "Infinity Tower", "Misty Tower", "Portal" },
			Default = selMode,
			Callback = function(v)
				if isSyncingZoneUi then return end
				selMode = tostring(v or "Story")
				local mOpts = {}
				if MatchSession and MatchSession.ListStageZoneMaps then
					local okL, opts = pcall(function() return MatchSession.ListStageZoneMaps(selMode) end)
					if okL and type(opts) == "table" then mOpts = opts end
				end
				local curMk, curMp
				mOpts, curMk, curMp = ensureCurrentMapInOptions(mOpts, selMode)
				local hasMaps = syncMapDropdownVisibility(mOpts)
				if hasMaps then
					selMap = (selMode == curMk and table.find(mOpts, curMp)) and curMp or mOpts[1]
					if zoneMapDd and zoneMapDd.SetValues then
						pcall(function() zoneMapDd:SetValues(mOpts, selMap) end)
					end
				else
					selMap = "Mode Default (All Maps)"
				end
				loadEntryToSliders()
			end,
		})
		local initialZoneMaps = {}
		if MatchSession and MatchSession.ListStageZoneMaps then
			local okL, opts = pcall(function() return MatchSession.ListStageZoneMaps(selMode) end)
			if okL and type(opts) == "table" then initialZoneMaps = opts end
		end
		do
			local initCurMk, initCurMp
			initialZoneMaps, initCurMk, initCurMp = ensureCurrentMapInOptions(initialZoneMaps, selMode)
			if selMode == initCurMk and type(initCurMp) == "string" and initCurMp ~= "" and initCurMp ~= "Mode Default (All Maps)" then
				selMap = initCurMp
			end
		end
		zoneMapDd = secZone:AddDropdown({
			Title = "Stage Zone Map",
			Options = (#initialZoneMaps > 1) and initialZoneMaps or { "Mode Default (All Maps)" },
			Default = (#initialZoneMaps > 1 and table.find(initialZoneMaps, selMap)) and selMap or "Mode Default (All Maps)",
			Searchable = true,
			Callback = function(v)
				if isSyncingZoneUi then return end
				selMap = tostring(v or "Mode Default (All Maps)")
				loadEntryToSliders()
			end,
		})
		syncMapDropdownVisibility(initialZoneMaps)
		do
			local parentFrame = secZone and secZone._raw and secZone._raw.section
			if parentFrame then
				local laneRow = Instance.new("Frame")
				laneRow.Name = "ZoneLaneNavRow"
				laneRow.BackgroundTransparency = 1
				laneRow.Size = UDim2.new(1, 0, 0, 34)
				laneRow.Parent = parentFrame

				local function makeLaneNavBtn(text, pos, anchor)
					local btn = Instance.new("TextButton")
					btn.Size = UDim2.new(0, 38, 1, 0)
					btn.Position = pos
					btn.AnchorPoint = anchor
					btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					btn.BackgroundTransparency = 0.94
					btn.BorderSizePixel = 0
					btn.Text = text
					btn.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
					btn.TextSize = 14
					btn.TextColor3 = Color3.fromRGB(255, 255, 255)
					btn.AutoButtonColor = true
					btn.Parent = laneRow
					local corner = Instance.new("UICorner")
					corner.CornerRadius = UDim.new(0, 8)
					corner.Parent = btn
					local stroke = Instance.new("UIStroke")
					stroke.Color = Color3.fromRGB(255, 255, 255)
					stroke.Transparency = 0.86
					stroke.Thickness = 1
					stroke.Parent = btn
					return btn
				end

				local prevLaneBtn = makeLaneNavBtn("<", UDim2.fromScale(0, 0), Vector2.new(0, 0))
				local nextLaneBtn = makeLaneNavBtn(">", UDim2.fromScale(1, 0), Vector2.new(1, 0))

				local midLaneLbl = Instance.new("TextLabel")
				midLaneLbl.Name = "ZoneLaneNavLabel"
				midLaneLbl.Size = UDim2.new(1, -84, 1, 0)
				midLaneLbl.Position = UDim2.fromOffset(42, 0)
				midLaneLbl.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				midLaneLbl.BackgroundTransparency = 0.96
				midLaneLbl.BorderSizePixel = 0
				midLaneLbl.FontFace = Font.new(assets.interFont, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				midLaneLbl.TextSize = 13
				midLaneLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
				midLaneLbl.Text = string.format("Lane %d / 3", selLane)
				midLaneLbl.Parent = laneRow
				local midCorner = Instance.new("UICorner")
				midCorner.CornerRadius = UDim.new(0, 8)
				midCorner.Parent = midLaneLbl
				local midStroke = Instance.new("UIStroke")
				midStroke.Color = Color3.fromRGB(255, 255, 255)
				midStroke.Transparency = 0.9
				midStroke.Thickness = 1
				midStroke.Parent = midLaneLbl
				zoneLaneLbl = midLaneLbl

				prevLaneBtn.Activated:Connect(UIThread.callback(function()
					selLane = (selLane <= 1) and 3 or (selLane - 1)
					loadEntryToSliders()
				end))
				nextLaneBtn.Activated:Connect(UIThread.callback(function()
					selLane = (selLane >= 3) and 1 or (selLane + 1)
					loadEntryToSliders()
				end))
			end
		end
		groundZoneSl = secZone:AddSlider({
			Title = "Ground Zone % (0 = Spawn, 100 = Base)",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(zoneVals.ground) or 50,
			Callback = function(v)
				if isSyncingZoneUi then return end
				zoneVals.ground = math.clamp(math.floor(v + 0.5), 0, 100)
				saveZoneVals()
			end,
		})
		hillZoneSl = secZone:AddSlider({
			Title = "Hill Zone % (0 = Spawn, 100 = Base)",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(zoneVals.hill) or 50,
			Callback = function(v)
				if isSyncingZoneUi then return end
				zoneVals.hill = math.clamp(math.floor(v + 0.5), 0, 100)
				saveZoneVals()
			end,
		})
		farmZoneSl = secZone:AddSlider({
			Title = "Farm Zone % (0 = Spawn, 100 = Base)",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(zoneVals.farm) or 100,
			Callback = function(v)
				if isSyncingZoneUi then return end
				zoneVals.farm = math.clamp(math.floor(v + 0.5), 0, 100)
				saveZoneVals()
			end,
		})
		local lastSyncedLiveStageKey = tostring(selMode) .. " :: " .. tostring(selMap)
		local function refreshZoneSliders()
			-- ปรับเป็นตามด่านเฉพาะรอบแรกหรือเมื่อเปลี่ยนแมพ/โหมดจริงเท่านั้น เพื่อไม่ให้เด้งกลับตอนผู้ใช้กำลังแก้ไขด่านอื่น
			local mk, mp = activeModeAndMapLocal()
			local liveKey = tostring(mk) .. " :: " .. tostring(mp)
			if liveKey ~= lastSyncedLiveStageKey then
				lastSyncedLiveStageKey = liveKey
				selMode, selMap = mk, mp
				isSyncingZoneUi = true
				pcall(function() if zoneModeDd and zoneModeDd.Set then zoneModeDd:Set(selMode, true) end end)
				local opts = {}
				if MatchSession and MatchSession.ListStageZoneMaps then
					local okL, res = pcall(function() return MatchSession.ListStageZoneMaps(selMode) end)
					if okL and type(res) == "table" then opts = res end
				end
				opts = ensureCurrentMapInOptions(opts, selMode)
				local hasMaps = syncMapDropdownVisibility(opts)
				if hasMaps and zoneMapDd and zoneMapDd.SetValues then
					pcall(function() zoneMapDd:SetValues(opts, selMap) end)
				end
				isSyncingZoneUi = false
			end
			loadEntryToSliders()
		end
		pcall(function()
			Lifecycle.Connect(Signals.ZoneChanged, function()
				refreshZoneSliders()
			end)
		end)
		updateZoneText()

	end

	-- ------------------------------------------------------------------------------------
	-- TAB: DUNGEON
	-- ------------------------------------------------------------------------------------
	-- 1A-2. Dungeon Tab
	if State.DungeonState then
		local ds = State.DungeonState

		local TYPE_OPTIONS = {
			"Rare Treasure Chest",
			"Treasure Chest",
			"Shrine",
			"Hoard",
			"Shop",
			"Battle",
		}

		local MAP_OPTIONS = {
			"Planet Namak",
			"Shiganshinu District",
			"Snowy Town",
			"Hidden Sand Village",
			"Marine's Ford",
			"Ghoul City",
			"Hollow World",
			"Ant Kingdom",
			"Magic Town",
			"Cursed Academy",
			"Clover Kingdom",
			"Cape Canaveral",
			"Alien Spaceship",
			"Fabled Kingdom",
			"Hero City",
			"Puppet Island",
			"Frozen Castle",
			"Dungeon",
		}

		local CURSE_OPTIONS = {
			"Enemy Health",
			"Enemy Speed",
			"Enemy Shield",
			"Enemy Regen",
			"Reduced Range",
			"Higher Cost",
			"Less Yen",
			"Active Cooldown",
		}

		local SHOP_ITEMS = {
			"Archmage's Hat",
			"Aureus Maul",
			"Axe",
			"Bow",
			"Celestial Blade",
			"Dagger",
			"Elf Bow",
			"Fishhook",
			"Genie Lamp",
			"Glacial Axe",
			"Golden Branch",
			"Golden Fishhook",
			"Golden Mushroom",
			"Headsplitter",
			"Ice Dagger",
			"Longbow",
			"Mage Coat",
			"Magic Tome",
			"Mask of Riches",
			"Ninja Belt",
			"Nimble Cloak",
			"Philosopher's Stone",
			"Reaper Scythe",
			"Scimitar",
			"Shimmering Moon Fragment",
			"Solar Cleaver",
			"Speedy Boots",
			"Stormbringer",
			"Sword",
			"Sylvanthorn",
			"Treasure Chest",
		}

		if type(ds.TypePriority) ~= "table" then
			ds.TypePriority = {
				["Rare Treasure Chest"] = 6,
				["Treasure Chest"] = 5,
				["Shrine"] = 4,
				["Hoard"] = 3,
				["Shop"] = 2,
				["Battle"] = 1,
			}
		end
		if type(ds.IgnoreMaps) ~= "table" then ds.IgnoreMaps = {} end
		if type(ds.AcceptShrineBlessing) ~= "table" then ds.AcceptShrineBlessing = {} end
		if type(ds.BuyPrioritize) ~= "table" then ds.BuyPrioritize = {} end
		if type(ds.BuyItem) ~= "table" then ds.BuyItem = {} end
		if type(ds.ShrineBannedCurses) ~= "table" then ds.ShrineBannedCurses = {} end
		if type(ds.BannedCurses) ~= "table" then ds.BannedCurses = {} end

		local function countTrue(tbl)
			local n = 0
			if type(tbl) == "table" then
				for _, v in pairs(tbl) do
					if v == true then n += 1 end
				end
			end
			return n
		end

		local function formatSummaryText()
			local depth = tonumber(ds.OpenChestAfterDepth)
			if depth == nil then depth = 20 end
			local hearts = tonumber(ds.StopAtHearts) or 0
			local shopCount = countTrue(ds.BuyItem)
			local curseCount = countTrue(ds.ShrineBannedCurses)
			return string.format(
				"Open Chest Depth: %d | Stop at Hearts: %d\nSelected Shop Items: %d/31 | Banned Curses: %d/8",
				depth, hearts, shopCount, curseCount
			)
		end

		local function formatTypePrioritySummary()
			local arr = {}
			for _, k in ipairs(TYPE_OPTIONS) do
				table.insert(arr, { name = k, val = tonumber(ds.TypePriority[k]) or 0 })
			end
			table.sort(arr, function(a, b)
				if a.val ~= b.val then return a.val > b.val end
				return a.name < b.name
			end)
			local parts = {}
			for _, e in ipairs(arr) do
				table.insert(parts, string.format("%s (%d)", e.name, e.val))
			end
			return table.concat(parts, " > ")
		end

		local dgSummaryPara = nil
		local function refreshDgSummary()
			if dgSummaryPara then
				pcall(function()
					dgSummaryPara:Set("Dungeon Summary", formatSummaryText())
				end)
			end
		end

		local openDungeonManager

		-- Single Column: Dungeon Control, Curses, Chests & Safety + Dedicated 3-Page Manager Launcher
		local secDgCtrl = dungeonTab:AddSection({ Title = "Dungeon Control" })
		secDgCtrl:AddToggle({
			Title = "Auto Dungeon (Enable In-Match)",
			Default = ds.AutoDungeon == true,
			Callback = function(v)
				ds.AutoDungeon = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		secDgCtrl:AddToggle({
			Title = "Auto Start Dungeon",
			Default = ds.AutoStart ~= false,
			Callback = function(v)
				ds.AutoStart = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		local secDgSafety = dungeonTab:AddSection({ Title = "Curses, Chests & Safety" })
		secDgSafety:AddToggle({
			Title = "Auto Accept Shrine",
			Description = "Automatically accept Shrines that pass the curse and blessing filters in Dungeon Manager.",
			Default = ds.AutoShrine ~= false,
			Callback = function(v)
				ds.AutoShrine = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		secDgSafety:AddToggle({
			Title = "Avoid Curses Against My Items",
			Description = "Also avoids curses that cancel out the items and blessings you picked: faster enemies when you picked Ice Dagger or Glacial Axe, and higher shop prices or less Hoard money when you buy anything.",
			Default = ds.AvoidCursesAgainstMyItems == true,
			Callback = function(v)
				ds.AvoidCursesAgainstMyItems = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		secDgSafety:AddSlider({
			Title = "Open All Chest after Depth",
			Description = "Zero disables automatic chest opening.",
			Min = 0,
			Max = 20,
			Increment = 1,
			Default = (tonumber(ds.OpenChestAfterDepth) == nil) and 20 or tonumber(ds.OpenChestAfterDepth),
			Callback = function(v)
				ds.OpenChestAfterDepth = tonumber(v) or 0
				ConfigStore.MarkDirty()
				refreshDgSummary()
			end,
		})
		secDgSafety:AddSlider({
			Title = "Stop at Hearts",
			Description = "Stops entering rooms when the current room has this many hearts or fewer left, so you can decide how to continue. 0 turns it off.",
			Min = 0,
			Max = 5,
			Increment = 1,
			Default = tonumber(ds.StopAtHearts) or 0,
			Callback = function(v)
				ds.StopAtHearts = tonumber(v) or 0
				ConfigStore.MarkDirty()
				refreshDgSummary()
			end,
		})

		local secDgMgr = dungeonTab:AddSection({ Title = "Dungeon Manager" })
		secDgMgr:AddButton({
			Title = "Open Dungeon Manager UI (3 Pages)",
			Description = "Open dedicated 3-page window: Rooms & Maps, Shop (31), Shrine & Curses",
			Callback = function()
				openDungeonManager()
			end,
		})
		dgSummaryPara = secDgMgr:AddParagraph({
			Title = "Dungeon Summary",
			Content = formatSummaryText(),
		})

		-- Dedicated 4-Page Modal Window
		openDungeonManager = function()
			pcall(function()
				if MiscService and MiscService.WindowVisibleCallback then
					MiscService.WindowVisibleCallback(false)
				elseif Window and Window.SetVisible then
					Window:SetVisible(false)
				end
			end)

			local coreGui = game:GetService("CoreGui")
			local lp = Services.LocalPlayer
			local pg = lp and lp:FindFirstChild("PlayerGui")
			local parentTarget = coreGui or pg
			if not parentTarget then return end

			pcall(function()
				for _, gName in ipairs({ "__AA_StadiumShopPopup", "__AA_DefensePopup", "__AA_MacroSetupPopup", "ElumiaDungeonManagerUI" }) do
					local g1 = coreGui and coreGui:FindFirstChild(gName); if g1 then g1:Destroy() end
					local g2 = pg and pg:FindFirstChild(gName); if g2 then g2:Destroy() end
				end
			end)

			local EXACT_DUNGEON_ICONS = {
				["Archmage's Hat"] = "rbxassetid://101975854603617",
				["Aureus Maul"] = "rbxassetid://125339172824803",
				["Axe"] = "rbxassetid://112479983391519",
				["Bow"] = "rbxassetid://97755959697297",
				["Celestial Blade"] = "rbxassetid://79191855057909",
				["Dagger"] = "rbxassetid://113387414801658",
				["Elf Bow"] = "rbxassetid://89136537371286",
				["Fishhook"] = "rbxassetid://79596408491279",
				["Genie Lamp"] = "rbxassetid://134294823623324",
				["Glacial Axe"] = "rbxassetid://77525911160339",
				["Golden Branch"] = "rbxassetid://94782524327138",
				["Golden Fishhook"] = "rbxassetid://107573682715756",
				["Golden Mushroom"] = "rbxassetid://137664564348466",
				["Headsplitter"] = "rbxassetid://129809853599509",
				["Ice Dagger"] = "rbxassetid://122325234027640",
				["Longbow"] = "rbxassetid://76154494561406",
				["Mage Coat"] = "rbxassetid://138194369491055",
				["Magic Tome"] = "rbxassetid://106480639585161",
				["Mask of Riches"] = "rbxassetid://127684689682927",
				["Ninja Belt"] = "rbxassetid://117121119267480",
				["Nimble Cloak"] = "rbxassetid://112490194054135",
				["Philosopher's Stone"] = "rbxassetid://139293174675209",
				["Reaper Scythe"] = "rbxassetid://112497186048801",
				["Scimitar"] = "rbxassetid://96059311334678",
				["Shimmering Moon Fragment"] = "rbxassetid://113864433409661",
				["Solar Cleaver"] = "rbxassetid://86994019019200",
				["Speedy Boots"] = "rbxassetid://73731334311237",
				["Stormbringer"] = "rbxassetid://133802376537401",
				["Sword"] = "rbxassetid://135844913361727",
				["Sylvanthorn"] = "rbxassetid://117285564310360",
				["Treasure Chest"] = "rbxassetid://116030223007249",
				["Rare Treasure Chest"] = "rbxassetid://131900384494075",
				["Shrine"] = "rbxassetid://119641795033383",
				["Hoard"] = "rbxassetid://95202532327953",
				["Shop"] = "rbxassetid://120321831419148",
				["Battle"] = "rbxassetid://130798371196238",
				["Enemy Health"] = "rbxassetid://110045776076567",
				["Enemy Speed"] = "rbxassetid://81942713425065",
				["Enemy Shield"] = "rbxassetid://110892038936505",
				["Enemy Regen"] = "rbxassetid://93449669279227",
				["Reduced Range"] = "rbxassetid://87012513126623",
				["Higher Cost"] = "rbxassetid://97561398864047",
				["Less Yen"] = "rbxassetid://73403286806801",
				["Active Cooldown"] = "rbxassetid://123055114461535",
			}
			local function getDungeonIcon(name)
				return EXACT_DUNGEON_ICONS[tostring(name or "")]
			end

			local DUNGEON_EFFECTS = {
				["Archmage's Hat"] = "+250% Magic Damage",
				["Aureus Maul"] = "+200% Physical Damage",
				["Axe"] = "+50% Phys Crit Chance",
				["Bow"] = "+20% Range",
				["Celestial Blade"] = "+777% True Damage",
				["Dagger"] = "+15% Attack",
				["Elf Bow"] = "+50% Range",
				["Fishhook"] = "+20% Chest Luck",
				["Genie Lamp"] = "+100% Chest Luck",
				["Glacial Axe"] = "-30% Enemy Speed",
				["Golden Branch"] = "-15% Placement/Upgrade Cost",
				["Golden Fishhook"] = "+40% Chest Luck",
				["Golden Mushroom"] = "-30% Placement/Upgrade Cost",
				["Headsplitter"] = "+75% Physical Damage",
				["Ice Dagger"] = "-20% Enemy Speed",
				["Longbow"] = "+30% Range",
				["Mage Coat"] = "+50% Magic Damage",
				["Magic Tome"] = "+100% Magic Damage",
				["Mask of Riches"] = "-50% Placement/Upgrade Cost",
				["Ninja Belt"] = "-12% Attack Cooldown",
				["Nimble Cloak"] = "-7% Attack Cooldown",
				["Philosopher's Stone"] = "Converts all current Chests to Rare Chests",
				["Reaper Scythe"] = "+75% Boss Damage",
				["Scimitar"] = "+75% Attack",
				["Shimmering Moon Fragment"] = "+1 Star Remnant per Chest opened",
				["Solar Cleaver"] = "+100% Phys Crit Chance",
				["Speedy Boots"] = "-20% Attack Cooldown",
				["Stormbringer"] = "-50% Attack Cooldown",
				["Sword"] = "+30% Attack",
				["Sylvanthorn"] = "+150% Range",
				["Treasure Chest"] = "+1 Treasure Chest (Instant)",
				["Enemy Health"] = "+80% Enemy Health",
				["Enemy Speed"] = "+25% Enemy Speed",
				["Enemy Shield"] = "+3 Enemy Shield",
				["Enemy Regen"] = "+1% Enemy Regen",
				["Reduced Range"] = "Random / Hidden Curse",
				["Higher Cost"] = "+10% Shop Prices",
				["Less Yen"] = "-10% Hoard Money Drops",
				["Active Cooldown"] = "+12 Explosive Deaths Range",
			}

			local function makeIconBadge(parent, name, size, pos, fallbackColor)
				local box = Instance.new("Frame")
				box.Size = UDim2.new(0, size, 0, size)
				box.Position = pos
				box.BackgroundColor3 = fallbackColor or Color3.fromRGB(36, 42, 60)
				box.BorderSizePixel = 0
				box.Parent = parent
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0, 5)
				bc.Parent = box

				local imgUrl = getDungeonIcon(name)
				if imgUrl then
					local img = Instance.new("ImageLabel")
					img.Size = UDim2.new(1, -2, 1, -2)
					img.Position = UDim2.new(0, 1, 0, 1)
					img.BackgroundTransparency = 1
					img.ScaleType = Enum.ScaleType.Fit
					img.Image = imgUrl
					if name == "Hoard" or imgUrl == "rbxassetid://95202532327953" then
						img.ImageRectOffset = Vector2.new(0, 0)
						img.ImageRectSize = Vector2.new(18, 18)
					end
					img.Parent = box
				else
					local letter = Instance.new("TextLabel")
					letter.Size = UDim2.new(1, 0, 1, 0)
					letter.BackgroundTransparency = 1
					letter.Font = Enum.Font.GothamBold
					letter.TextSize = math.max(10, math.floor(size * 0.5))
					letter.TextColor3 = Color3.fromRGB(240, 244, 255)
					letter.Text = string.upper(string.sub(tostring(name or "?"), 1, 1))
					letter.Parent = box
				end
				return box
			end

			local sg = Instance.new("ScreenGui")
			sg.Name = "ElumiaDungeonManagerUI"
			sg.ResetOnSpawn = false
			sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			local okParent = pcall(function() sg.Parent = parentTarget end)
			if not okParent and pg then
				sg.Parent = pg
			end

			local function makeCorner(inst, r)
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(0, r or 8)
				c.Parent = inst
				return c
			end
			local function makeStroke(inst, col, th)
				local s = Instance.new("UIStroke")
				s.Color = col or Color3.fromRGB(48, 54, 74)
				s.Thickness = th or 1
				s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				s.Parent = inst
				return s
			end

			local win = Instance.new("Frame")
			win.Name = "Window"
			win.Size = UDim2.new(0, 640, 0, 470)
			win.Position = UDim2.new(0.5, -320, 0.5, -235)
			win.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
			win.BorderSizePixel = 0
			win.Active = true
			win.Parent = sg
			makeCorner(win, 10)
			makeStroke(win, Color3.fromRGB(58, 66, 92), 1.2)

			-- Header (Draggable)
			local header = Instance.new("Frame")
			header.Size = UDim2.new(1, 0, 0, 42)
			header.BackgroundColor3 = Color3.fromRGB(22, 25, 36)
			header.BorderSizePixel = 0
			header.Parent = win
			makeCorner(header, 10)

			local headerTitle = Instance.new("TextLabel")
			headerTitle.Size = UDim2.new(1, -60, 1, 0)
			headerTitle.Position = UDim2.new(0, 16, 0, 0)
			headerTitle.BackgroundTransparency = 1
			headerTitle.Font = Enum.Font.GothamBold
			headerTitle.TextSize = 15
			headerTitle.TextXAlignment = Enum.TextXAlignment.Left
			headerTitle.TextColor3 = Color3.fromRGB(240, 244, 255)
			headerTitle.Text = "DUNGEON RUN MANAGER"
			headerTitle.Parent = header

			local closeBtn = Instance.new("TextButton")
			closeBtn.Size = UDim2.new(0, 28, 0, 28)
			closeBtn.Position = UDim2.new(1, -36, 0.5, -14)
			closeBtn.BackgroundColor3 = Color3.fromRGB(160, 45, 55)
			closeBtn.Font = Enum.Font.GothamBold
			closeBtn.TextSize = 13
			closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			closeBtn.Text = "X"
			closeBtn.AutoButtonColor = true
			closeBtn.Parent = header
			makeCorner(closeBtn, 6)
			closeBtn.MouseButton1Click:Connect(function()
				sg:Destroy()
			end)

			-- Dragging
			local uis = game:GetService("UserInputService")
			local dragging, dragStart, startPos = false, nil, nil
			header.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 then
					dragging = true
					dragStart = inp.Position
					startPos = win.Position
				end
			end)
			uis.InputChanged:Connect(function(inp)
				if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
					local delta = inp.Position - dragStart
					win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
				end
			end)
			uis.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 then
					dragging = false
				end
			end)

			-- 4-Tab Navigation Bar
			local navBar = Instance.new("Frame")
			navBar.Size = UDim2.new(1, -24, 0, 34)
			navBar.Position = UDim2.new(0, 12, 0, 48)
			navBar.BackgroundColor3 = Color3.fromRGB(22, 25, 36)
			navBar.BorderSizePixel = 0
			navBar.Parent = win
			makeCorner(navBar, 8)
			makeStroke(navBar, Color3.fromRGB(42, 48, 66), 1)

			local navLayout = Instance.new("UIListLayout")
			navLayout.FillDirection = Enum.FillDirection.Horizontal
			navLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			navLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			navLayout.Padding = UDim.new(0, 4)
			navLayout.Parent = navBar

			local navPad = Instance.new("UIPadding")
			navPad.PaddingLeft = UDim.new(0, 4)
			navPad.PaddingRight = UDim.new(0, 4)
			navPad.Parent = navBar

			local pageHost = Instance.new("Frame")
			pageHost.Size = UDim2.new(1, -24, 1, -98)
			pageHost.Position = UDim2.new(0, 12, 0, 88)
			pageHost.BackgroundTransparency = 1
			pageHost.Parent = win

			local pageNames = { "Rooms & Maps", "Shop (31)", "Shrine & Curses" }
			local pages = {}
			local navBtns = {}

			local function makeScrollPage()
				local sf = Instance.new("ScrollingFrame")
				sf.Size = UDim2.new(1, 0, 1, 0)
				sf.BackgroundTransparency = 1
				sf.BorderSizePixel = 0
				sf.ScrollBarThickness = 5
				sf.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 145)
				sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
				sf.CanvasSize = UDim2.new(0, 0, 0, 0)
				sf.Visible = false
				sf.Parent = pageHost

				local lay = Instance.new("UIListLayout")
				lay.FillDirection = Enum.FillDirection.Vertical
				lay.Padding = UDim.new(0, 8)
				lay.SortOrder = Enum.SortOrder.LayoutOrder
				lay.Parent = sf

				local pad = Instance.new("UIPadding")
				pad.PaddingRight = UDim.new(0, 6)
				pad.PaddingBottom = UDim.new(0, 8)
				pad.Parent = sf

				return sf
			end

			local function switchPage(idx)
				for i, sf in ipairs(pages) do
					sf.Visible = (i == idx)
					local btn = navBtns[i]
					if i == idx then
						btn.BackgroundColor3 = Color3.fromRGB(56, 108, 224)
						btn.TextColor3 = Color3.fromRGB(255, 255, 255)
					else
						btn.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
						btn.TextColor3 = Color3.fromRGB(175, 185, 210)
					end
				end
			end

			for i, pName in ipairs(pageNames) do
				local sf = makeScrollPage()
				pages[i] = sf
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(1 / 3, -4, 0, 26)
				b.Font = Enum.Font.GothamBold
				b.TextSize = 12
				b.Text = pName
				b.AutoButtonColor = false
				b.Parent = navBar
				makeCorner(b, 6)
				navBtns[i] = b
				b.MouseButton1Click:Connect(function()
					switchPage(i)
				end)
			end

			-- Shared UI Builders
			local function makeSectionHeader(parent, title, order)
				local lbl = Instance.new("TextLabel")
				lbl.LayoutOrder = order or 1
				lbl.Size = UDim2.new(1, 0, 0, 22)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = Color3.fromRGB(130, 175, 255)
				lbl.Text = title
				lbl.Parent = parent
				return lbl
			end

			local function makeToggleRow(parent, title, desc, getVal, setVal, order)
				local h = (desc and desc ~= "") and 58 or 38
				local card = Instance.new("Frame")
				card.LayoutOrder = order or 1
				card.Size = UDim2.new(1, 0, 0, h)
				card.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
				card.BorderSizePixel = 0
				card.Parent = parent
				makeCorner(card, 8)
				makeStroke(card, Color3.fromRGB(40, 46, 64), 1)

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(1, -84, 0, 20)
				tLbl.Position = UDim2.new(0, 12, 0, (desc and desc ~= "") and 6 or 9)
				tLbl.BackgroundTransparency = 1
				tLbl.Font = Enum.Font.GothamBold
				tLbl.TextSize = 13
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = Color3.fromRGB(235, 240, 255)
				tLbl.Text = title
				tLbl.Parent = card

				if desc and desc ~= "" then
					local dLbl = Instance.new("TextLabel")
					dLbl.Size = UDim2.new(1, -84, 0, 28)
					dLbl.Position = UDim2.new(0, 12, 0, 25)
					dLbl.BackgroundTransparency = 1
					dLbl.Font = Enum.Font.Gotham
					dLbl.TextSize = 11
					dLbl.TextWrapped = true
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.TextYAlignment = Enum.TextYAlignment.Top
					dLbl.TextColor3 = Color3.fromRGB(150, 160, 185)
					dLbl.Text = desc
					dLbl.Parent = card
				end

				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(0, 56, 0, 24)
				btn.Position = UDim2.new(1, -68, 0.5, -12)
				btn.Font = Enum.Font.GothamBold
				btn.TextSize = 11
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
				btn.Parent = card
				makeCorner(btn, 6)

				local function render()
					local on = getVal() == true
					btn.BackgroundColor3 = on and Color3.fromRGB(36, 168, 108) or Color3.fromRGB(62, 68, 86)
					btn.Text = on and "ON" or "OFF"
				end
				render()

				btn.MouseButton1Click:Connect(function()
					setVal(not (getVal() == true))
					ConfigStore.MarkDirty()
					refreshDgSummary()
					render()
				end)
				return card
			end

			local function makeStepperRow(parent, title, desc, minV, maxV, getVal, setVal, order, onAfter, showIcon)
				local h = (desc and desc ~= "") and 58 or 38
				local card = Instance.new("Frame")
				card.LayoutOrder = order or 1
				card.Size = UDim2.new(1, 0, 0, h)
				card.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
				card.BorderSizePixel = 0
				card.Parent = parent
				makeCorner(card, 8)
				makeStroke(card, Color3.fromRGB(40, 46, 64), 1)

				local textX = 12
				if showIcon then
					makeIconBadge(card, title, 24, UDim2.new(0, 10, 0.5, -12), Color3.fromRGB(36, 42, 60))
					textX = 42
				end

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(1, -(130 + textX), 0, 20)
				tLbl.Position = UDim2.new(0, textX, 0, (desc and desc ~= "") and 6 or 9)
				tLbl.BackgroundTransparency = 1
				tLbl.Font = Enum.Font.GothamBold
				tLbl.TextSize = 13
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = Color3.fromRGB(235, 240, 255)
				tLbl.Text = title
				tLbl.Parent = card

				if desc and desc ~= "" then
					local dLbl = Instance.new("TextLabel")
					dLbl.Size = UDim2.new(1, -140, 0, 28)
					dLbl.Position = UDim2.new(0, 12, 0, 25)
					dLbl.BackgroundTransparency = 1
					dLbl.Font = Enum.Font.Gotham
					dLbl.TextSize = 11
					dLbl.TextWrapped = true
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.TextYAlignment = Enum.TextYAlignment.Top
					dLbl.TextColor3 = Color3.fromRGB(150, 160, 185)
					dLbl.Text = desc
					dLbl.Parent = card
				end

				local minusBtn = Instance.new("TextButton")
				minusBtn.Size = UDim2.new(0, 28, 0, 24)
				minusBtn.Position = UDim2.new(1, -118, 0.5, -12)
				minusBtn.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
				minusBtn.Font = Enum.Font.GothamBold
				minusBtn.TextSize = 14
				minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				minusBtn.Text = "-"
				minusBtn.Parent = card
				makeCorner(minusBtn, 6)

				local valLbl = Instance.new("TextLabel")
				valLbl.Size = UDim2.new(0, 44, 0, 24)
				valLbl.Position = UDim2.new(1, -86, 0.5, -12)
				valLbl.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
				valLbl.Font = Enum.Font.GothamBold
				valLbl.TextSize = 12
				valLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
				valLbl.Parent = card
				makeCorner(valLbl, 6)

				local plusBtn = Instance.new("TextButton")
				plusBtn.Size = UDim2.new(0, 28, 0, 24)
				plusBtn.Position = UDim2.new(1, -38, 0.5, -12)
				plusBtn.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
				plusBtn.Font = Enum.Font.GothamBold
				plusBtn.TextSize = 14
				plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				plusBtn.Text = "+"
				plusBtn.Parent = card
				makeCorner(plusBtn, 6)

				local function render()
					valLbl.Text = tostring(getVal())
				end
				render()

				minusBtn.MouseButton1Click:Connect(function()
					local nv = math.clamp((tonumber(getVal()) or 0) - 1, minV, maxV)
					setVal(nv)
					ConfigStore.MarkDirty()
					refreshDgSummary()
					render()
					if onAfter then onAfter() end
				end)
				plusBtn.MouseButton1Click:Connect(function()
					local nv = math.clamp((tonumber(getVal()) or 0) + 1, minV, maxV)
					setVal(nv)
					ConfigStore.MarkDirty()
					refreshDgSummary()
					render()
					if onAfter then onAfter() end
				end)
				return card
			end

			local function makeGridButtons(parent, items, cols, isActiveFn, onToggleFn, activeColor, order, showIcons, showEffect)
				local holder = Instance.new("Frame")
				holder.LayoutOrder = order or 1
				holder.Size = UDim2.new(1, 0, 0, 10)
				holder.AutomaticSize = Enum.AutomaticSize.Y
				holder.BackgroundTransparency = 1
				holder.Parent = parent

				local grid = Instance.new("UIGridLayout")
				grid.CellSize = UDim2.new(1 / cols, -6, 0, showEffect and 44 or 30)
				grid.CellPadding = UDim2.new(0, 6, 0, 6)
				grid.SortOrder = Enum.SortOrder.LayoutOrder
				grid.Parent = holder

				local btnRefs = {}
				local function renderAll()
					for _, entry in ipairs(btnRefs) do
						local on = isActiveFn(entry.name) == true
						entry.btn.BackgroundColor3 = on and activeColor or Color3.fromRGB(30, 34, 48)
						entry.lbl.TextColor3 = on and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(185, 195, 215)
						if entry.effLbl then
							entry.effLbl.TextColor3 = on and Color3.fromRGB(235, 240, 255) or Color3.fromRGB(145, 165, 200)
						end
					end
				end

				for idx, name in ipairs(items) do
					local b = Instance.new("TextButton")
					b.LayoutOrder = idx
					b.Text = ""
					b.AutoButtonColor = false
					b.Parent = holder
					makeCorner(b, 6)
					makeStroke(b, Color3.fromRGB(48, 54, 74), 1)

					local lblX = 6
					if showIcons then
						local iSize = showEffect and 24 or 20
						makeIconBadge(b, name, iSize, UDim2.new(0, 6, 0.5, -math.floor(iSize / 2)), Color3.fromRGB(22, 26, 38))
						lblX = iSize + 12
					end

					local lbl = Instance.new("TextLabel")
					lbl.Size = showEffect and UDim2.new(1, -(lblX + 6), 0, 17) or UDim2.new(1, -(lblX + 4), 1, 0)
					lbl.Position = showEffect and UDim2.new(0, lblX, 0, 4) or UDim2.new(0, lblX, 0, 0)
					lbl.BackgroundTransparency = 1
					lbl.Font = Enum.Font.GothamBold
					lbl.TextSize = 11
					lbl.TextXAlignment = showIcons and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
					lbl.TextTruncate = Enum.TextTruncate.AtEnd
					lbl.Text = name
					lbl.Parent = b

					local effLbl = nil
					if showEffect then
						effLbl = Instance.new("TextLabel")
						effLbl.Size = UDim2.new(1, -(lblX + 6), 0, 17)
						effLbl.Position = UDim2.new(0, lblX, 0, 21)
						effLbl.BackgroundTransparency = 1
						effLbl.Font = Enum.Font.Gotham
						effLbl.TextSize = 10
						effLbl.TextXAlignment = Enum.TextXAlignment.Left
						effLbl.TextTruncate = Enum.TextTruncate.AtEnd
						effLbl.Text = DUNGEON_EFFECTS[name] or ""
						effLbl.Parent = b
					end

					table.insert(btnRefs, { name = name, btn = b, lbl = lbl, effLbl = effLbl })
					b.MouseButton1Click:Connect(function()
						onToggleFn(name)
						ConfigStore.MarkDirty()
						refreshDgSummary()
						renderAll()
					end)
				end
				renderAll()
				return renderAll
			end

			-- =====================================================================
			-- PAGE 1: Rooms & Maps
			-- =====================================================================
			local p2 = pages[1]
			makeSectionHeader(p2, "Dungeon Type Priority (-5 to 10)", 1)

			local typePreview = Instance.new("TextLabel")
			typePreview.LayoutOrder = 2
			typePreview.Size = UDim2.new(1, 0, 0, 38)
			typePreview.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
			typePreview.Font = Enum.Font.Gotham
			typePreview.TextSize = 11
			typePreview.TextWrapped = true
			typePreview.TextColor3 = Color3.fromRGB(165, 205, 255)
			typePreview.Text = formatTypePrioritySummary()
			typePreview.Parent = p2
			makeCorner(typePreview, 6)
			makeStroke(typePreview, Color3.fromRGB(42, 48, 66), 1)

			for idx, tName in ipairs(TYPE_OPTIONS) do
				makeStepperRow(p2, tName, nil, -5, 10, function()
					return tonumber(ds.TypePriority[tName]) or 0
				end, function(v)
					ds.TypePriority[tName] = v
				end, 2 + idx, function()
					typePreview.Text = formatTypePrioritySummary()
				end, true)
			end

			local mapHdr = Instance.new("Frame")
			mapHdr.LayoutOrder = 20
			mapHdr.Size = UDim2.new(1, 0, 0, 26)
			mapHdr.BackgroundTransparency = 1
			mapHdr.Parent = p2

			local mapLbl = Instance.new("TextLabel")
			mapLbl.Size = UDim2.new(1, -100, 1, 0)
			mapLbl.BackgroundTransparency = 1
			mapLbl.Font = Enum.Font.GothamBold
			mapLbl.TextSize = 13
			mapLbl.TextXAlignment = Enum.TextXAlignment.Left
			mapLbl.TextColor3 = Color3.fromRGB(130, 175, 255)
			mapLbl.Text = "Ignore Map (Avoided unless all choices are ignored)"
			mapLbl.Parent = mapHdr

			local clearMapBtn = Instance.new("TextButton")
			clearMapBtn.Size = UDim2.new(0, 86, 0, 22)
			clearMapBtn.Position = UDim2.new(1, -86, 0.5, -11)
			clearMapBtn.BackgroundColor3 = Color3.fromRGB(52, 58, 78)
			clearMapBtn.Font = Enum.Font.GothamBold
			clearMapBtn.TextSize = 11
			clearMapBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			clearMapBtn.Text = "Clear All"
			clearMapBtn.Parent = mapHdr
			makeCorner(clearMapBtn, 6)

			local mapDropOpen = false
			local mapDropBtn = Instance.new("TextButton")
			mapDropBtn.LayoutOrder = 21
			mapDropBtn.Size = UDim2.new(1, 0, 0, 34)
			mapDropBtn.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
			mapDropBtn.Font = Enum.Font.GothamBold
			mapDropBtn.TextSize = 12
			mapDropBtn.TextXAlignment = Enum.TextXAlignment.Left
			mapDropBtn.TextColor3 = Color3.fromRGB(235, 240, 255)
			mapDropBtn.AutoButtonColor = false
			mapDropBtn.Parent = p2
			makeCorner(mapDropBtn, 8)
			makeStroke(mapDropBtn, Color3.fromRGB(48, 54, 74), 1)
			local mapDropPad = Instance.new("UIPadding")
			mapDropPad.PaddingLeft = UDim.new(0, 12)
			mapDropPad.PaddingRight = UDim.new(0, 12)
			mapDropPad.Parent = mapDropBtn

			local mapDropArrow = Instance.new("TextLabel")
			mapDropArrow.Size = UDim2.new(0, 32, 1, 0)
			mapDropArrow.Position = UDim2.new(1, -32, 0, 0)
			mapDropArrow.BackgroundTransparency = 1
			mapDropArrow.Font = Enum.Font.GothamBold
			mapDropArrow.TextSize = 11
			mapDropArrow.TextXAlignment = Enum.TextXAlignment.Right
			mapDropArrow.TextColor3 = Color3.fromRGB(165, 180, 215)
			mapDropArrow.Text = "[v]"
			mapDropArrow.Parent = mapDropBtn

			local mapDropPanel = Instance.new("Frame")
			mapDropPanel.LayoutOrder = 22
			mapDropPanel.Size = UDim2.new(1, 0, 0, 10)
			mapDropPanel.AutomaticSize = Enum.AutomaticSize.Y
			mapDropPanel.BackgroundColor3 = Color3.fromRGB(20, 23, 34)
			mapDropPanel.BorderSizePixel = 0
			mapDropPanel.Visible = false
			mapDropPanel.Parent = p2
			makeCorner(mapDropPanel, 8)
			makeStroke(mapDropPanel, Color3.fromRGB(48, 54, 74), 1)
			local mdPad = Instance.new("UIPadding")
			mdPad.PaddingTop = UDim.new(0, 8)
			mdPad.PaddingBottom = UDim.new(0, 8)
			mdPad.PaddingLeft = UDim.new(0, 8)
			mdPad.PaddingRight = UDim.new(0, 8)
			mdPad.Parent = mapDropPanel

			local function updateMapDropText()
				local c = countTrue(ds.IgnoreMaps)
				mapDropBtn.Text = (c > 0) and string.format("Ignore Map: %d selected", c) or "Ignore Map: None"
				mapDropArrow.Text = mapDropOpen and "[^]" or "[v]"
			end

			local renderMaps = makeGridButtons(mapDropPanel, MAP_OPTIONS, 3, function(m)
				return ds.IgnoreMaps[m] == true
			end, function(m)
				ds.IgnoreMaps[m] = not (ds.IgnoreMaps[m] == true)
				updateMapDropText()
			end, Color3.fromRGB(186, 64, 64), 1)
			updateMapDropText()

			mapDropBtn.MouseButton1Click:Connect(function()
				mapDropOpen = not mapDropOpen
				mapDropPanel.Visible = mapDropOpen
				updateMapDropText()
			end)

			clearMapBtn.MouseButton1Click:Connect(function()
				ds.IgnoreMaps = {}
				ConfigStore.MarkDirty()
				refreshDgSummary()
				updateMapDropText()
				renderMaps()
			end)

			-- =====================================================================
			-- PAGE 2: Shop (31)
			-- =====================================================================
			local p3 = pages[2]
			local shopBar = Instance.new("Frame")
			shopBar.LayoutOrder = 1
			shopBar.Size = UDim2.new(1, 0, 0, 32)
			shopBar.BackgroundTransparency = 1
			shopBar.Parent = p3

			local searchBox = Instance.new("TextBox")
			searchBox.Size = UDim2.new(1, -184, 1, 0)
			searchBox.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
			searchBox.Font = Enum.Font.Gotham
			searchBox.TextSize = 12
			searchBox.TextXAlignment = Enum.TextXAlignment.Left
			searchBox.TextColor3 = Color3.fromRGB(240, 244, 255)
			searchBox.PlaceholderColor3 = Color3.fromRGB(130, 140, 165)
			searchBox.PlaceholderText = "Search item..."
			searchBox.Text = ""
			searchBox.ClearTextOnFocus = false
			searchBox.Parent = shopBar
			makeCorner(searchBox, 6)
			makeStroke(searchBox, Color3.fromRGB(48, 54, 74), 1)
			local sbPad = Instance.new("UIPadding")
			sbPad.PaddingLeft = UDim.new(0, 10)
			sbPad.Parent = searchBox

			local selAllBtn = Instance.new("TextButton")
			selAllBtn.Size = UDim2.new(0, 84, 1, 0)
			selAllBtn.Position = UDim2.new(1, -176, 0, 0)
			selAllBtn.BackgroundColor3 = Color3.fromRGB(36, 142, 94)
			selAllBtn.Font = Enum.Font.GothamBold
			selAllBtn.TextSize = 11
			selAllBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			selAllBtn.Text = "Select All"
			selAllBtn.Parent = shopBar
			makeCorner(selAllBtn, 6)

			local clrAllBtn = Instance.new("TextButton")
			clrAllBtn.Size = UDim2.new(0, 84, 1, 0)
			clrAllBtn.Position = UDim2.new(1, -84, 0, 0)
			clrAllBtn.BackgroundColor3 = Color3.fromRGB(146, 54, 62)
			clrAllBtn.Font = Enum.Font.GothamBold
			clrAllBtn.TextSize = 11
			clrAllBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			clrAllBtn.Text = "Clear All"
			clrAllBtn.Parent = shopBar
			makeCorner(clrAllBtn, 6)

			local shopListFrame = Instance.new("Frame")
			shopListFrame.LayoutOrder = 2
			shopListFrame.Size = UDim2.new(1, 0, 0, 10)
			shopListFrame.AutomaticSize = Enum.AutomaticSize.Y
			shopListFrame.BackgroundTransparency = 1
			shopListFrame.Parent = p3

			local shopListLay = Instance.new("UIListLayout")
			shopListLay.FillDirection = Enum.FillDirection.Vertical
			shopListLay.Padding = UDim.new(0, 5)
			shopListLay.SortOrder = Enum.SortOrder.LayoutOrder
			shopListLay.Parent = shopListFrame

			local function renderShopRows()
				for _, ch in ipairs(shopListFrame:GetChildren()) do
					if ch:IsA("Frame") then ch:Destroy() end
				end
				local q = string.lower(searchBox.Text or "")
				local sorted = {}
				for _, name in ipairs(SHOP_ITEMS) do
					if q == "" or string.find(string.lower(name), q, 1, true) then
						table.insert(sorted, { name = name, prio = tonumber(ds.BuyPrioritize[name]) or 1 })
					end
				end
				table.sort(sorted, function(a, b)
					if a.prio ~= b.prio then return a.prio > b.prio end
					return a.name < b.name
				end)

				for idx, entry in ipairs(sorted) do
					local itemName = entry.name
					local row = Instance.new("Frame")
					row.LayoutOrder = idx
					row.Size = UDim2.new(1, 0, 0, 46)
					row.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
					row.BorderSizePixel = 0
					row.Parent = shopListFrame
					makeCorner(row, 6)
					makeStroke(row, Color3.fromRGB(40, 46, 64), 1)

					local buyBtn = Instance.new("TextButton")
					buyBtn.Size = UDim2.new(0, 46, 0, 24)
					buyBtn.Position = UDim2.new(0, 8, 0.5, -12)
					buyBtn.Font = Enum.Font.GothamBold
					buyBtn.TextSize = 11
					buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					buyBtn.Parent = row
					makeCorner(buyBtn, 5)

					local function syncBuyBtn()
						local on = ds.BuyItem[itemName] == true
						buyBtn.BackgroundColor3 = on and Color3.fromRGB(36, 168, 108) or Color3.fromRGB(62, 68, 86)
						buyBtn.Text = on and "ON" or "OFF"
					end
					syncBuyBtn()
					buyBtn.MouseButton1Click:Connect(function()
						ds.BuyItem[itemName] = not (ds.BuyItem[itemName] == true)
						ConfigStore.MarkDirty()
						refreshDgSummary()
						syncBuyBtn()
					end)

					makeIconBadge(row, itemName, 28, UDim2.new(0, 60, 0.5, -14), Color3.fromRGB(36, 42, 60))

					local nameLbl = Instance.new("TextLabel")
					nameLbl.Size = UDim2.new(1, -216, 0, 18)
					nameLbl.Position = UDim2.new(0, 96, 0, 4)
					nameLbl.BackgroundTransparency = 1
					nameLbl.Font = Enum.Font.GothamBold
					nameLbl.TextSize = 12
					nameLbl.TextXAlignment = Enum.TextXAlignment.Left
					nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
					nameLbl.TextColor3 = Color3.fromRGB(235, 240, 255)
					nameLbl.Text = itemName
					nameLbl.Parent = row

					local effectLbl = Instance.new("TextLabel")
					effectLbl.Size = UDim2.new(1, -216, 0, 18)
					effectLbl.Position = UDim2.new(0, 96, 0, 22)
					effectLbl.BackgroundTransparency = 1
					effectLbl.Font = Enum.Font.Gotham
					effectLbl.TextSize = 11
					effectLbl.TextXAlignment = Enum.TextXAlignment.Left
					effectLbl.TextTruncate = Enum.TextTruncate.AtEnd
					effectLbl.TextColor3 = Color3.fromRGB(150, 175, 215)
					effectLbl.Text = DUNGEON_EFFECTS[itemName] or ""
					effectLbl.Parent = row

					local mBtn = Instance.new("TextButton")
					mBtn.Size = UDim2.new(0, 24, 0, 22)
					mBtn.Position = UDim2.new(1, -108, 0.5, -11)
					mBtn.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
					mBtn.Font = Enum.Font.GothamBold
					mBtn.TextSize = 13
					mBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					mBtn.Text = "-"
					mBtn.Parent = row
					makeCorner(mBtn, 5)

					local pLbl = Instance.new("TextLabel")
					pLbl.Size = UDim2.new(0, 42, 0, 22)
					pLbl.Position = UDim2.new(1, -80, 0.5, -11)
					pLbl.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
					pLbl.Font = Enum.Font.GothamBold
					pLbl.TextSize = 11
					pLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
					pLbl.Text = tostring(tonumber(ds.BuyPrioritize[itemName]) or 1)
					pLbl.Parent = row
					makeCorner(pLbl, 5)

					local pBtn = Instance.new("TextButton")
					pBtn.Size = UDim2.new(0, 24, 0, 22)
					pBtn.Position = UDim2.new(1, -34, 0.5, -11)
					pBtn.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
					pBtn.Font = Enum.Font.GothamBold
					pBtn.TextSize = 13
					pBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					pBtn.Text = "+"
					pBtn.Parent = row
					makeCorner(pBtn, 5)

					mBtn.MouseButton1Click:Connect(function()
						local nv = math.clamp((tonumber(ds.BuyPrioritize[itemName]) or 1) - 1, 1, 31)
						ds.BuyPrioritize[itemName] = nv
						ConfigStore.MarkDirty()
						pLbl.Text = tostring(nv)
					end)
					pBtn.MouseButton1Click:Connect(function()
						local nv = math.clamp((tonumber(ds.BuyPrioritize[itemName]) or 1) + 1, 1, 31)
						ds.BuyPrioritize[itemName] = nv
						ConfigStore.MarkDirty()
						pLbl.Text = tostring(nv)
					end)
				end
			end

			renderShopRows()
			searchBox:GetPropertyChangedSignal("Text"):Connect(renderShopRows)
			selAllBtn.MouseButton1Click:Connect(function()
				for _, name in ipairs(SHOP_ITEMS) do
					ds.BuyItem[name] = true
				end
				ConfigStore.MarkDirty()
				refreshDgSummary()
				renderShopRows()
			end)
			clrAllBtn.MouseButton1Click:Connect(function()
				ds.BuyItem = {}
				ConfigStore.MarkDirty()
				refreshDgSummary()
				renderShopRows()
			end)

			-- =====================================================================
			-- PAGE 3: Shrine & Curses
			-- =====================================================================
			local p4 = pages[3]
			makeSectionHeader(p4, "Decline Shrine Curse (Also avoids dungeon rooms with these curses)", 3)
			makeGridButtons(p4, CURSE_OPTIONS, 2, function(c)
				return ds.ShrineBannedCurses[c] == true
			end, function(c)
				local nv = not (ds.ShrineBannedCurses[c] == true)
				ds.ShrineBannedCurses[c] = nv
				ds.BannedCurses[c] = nv
			end, Color3.fromRGB(186, 56, 62), 4, true, true)

			local blessHdr = Instance.new("Frame")
			blessHdr.LayoutOrder = 5
			blessHdr.Size = UDim2.new(1, 0, 0, 26)
			blessHdr.BackgroundTransparency = 1
			blessHdr.Parent = p4

			local blessLbl = Instance.new("TextLabel")
			blessLbl.Size = UDim2.new(1, -150, 1, 0)
			blessLbl.BackgroundTransparency = 1
			blessLbl.Font = Enum.Font.GothamBold
			blessLbl.TextSize = 13
			blessLbl.TextXAlignment = Enum.TextXAlignment.Left
			blessLbl.TextColor3 = Color3.fromRGB(130, 175, 255)
			blessLbl.Text = "Accept Shrine Blessing (Select none to accept any)"
			blessLbl.Parent = blessHdr

			local clrBlessBtn = Instance.new("TextButton")
			clrBlessBtn.Size = UDim2.new(0, 134, 0, 22)
			clrBlessBtn.Position = UDim2.new(1, -134, 0.5, -11)
			clrBlessBtn.BackgroundColor3 = Color3.fromRGB(52, 58, 78)
			clrBlessBtn.Font = Enum.Font.GothamBold
			clrBlessBtn.TextSize = 11
			clrBlessBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			clrBlessBtn.Text = "Clear (Accept Any)"
			clrBlessBtn.Parent = blessHdr
			makeCorner(clrBlessBtn, 6)

			local renderBless = makeGridButtons(p4, SHOP_ITEMS, 2, function(b)
				return ds.AcceptShrineBlessing[b] == true
			end, function(b)
				ds.AcceptShrineBlessing[b] = not (ds.AcceptShrineBlessing[b] == true)
			end, Color3.fromRGB(48, 128, 212), 6, true, true)

			clrBlessBtn.MouseButton1Click:Connect(function()
				ds.AcceptShrineBlessing = {}
				ConfigStore.MarkDirty()
				refreshDgSummary()
				renderBless()
			end)

			switchPage(1)
		end
	end
	-- ------------------------------------------------------------------------------------
	-- TAB: CARDS & SKILLS
	-- ------------------------------------------------------------------------------------
	-- 1B. Cards & Skills Tab
	do
		local csLeft, csRight = cardsSkillsTab:AddTwoColumns()

		-- Auto Modifier (Cards v2 — Safe / Balanced / Greedy)
		local secMod = csLeft:AddSection({ Title = "Auto Modifier (Cards)" })
		local am = State.AutoModifierState
		local lastDecisionPara = nil

		local function normCardMode(m)
			local s = tostring(m or "Safe")
			if s == "Safe" or s == "Safe Clear" or s == "Smart ROI" or s == "Safe Push" then return "Safe" end
			if s == "Balanced" or s == "Smart Farm" or s == "Secret Rate Boost" then return "Balanced" end
			if s == "Greedy" or s == "Greedy Farm" then return "Greedy" end
			return "Safe"
		end
		am.StrategyMode = normCardMode(am.StrategyMode)

		local function refreshCardSummary()
			if lastDecisionPara then
				pcall(function()
					lastDecisionPara:Set({
						Content = string.format("โหมด: %s | ล่าสุด: %s", tostring(am.StrategyMode or "Safe"), tostring(State.LastPickedCardText or "None")),
					})
				end)
			end
		end

		secMod:AddToggle({
			Title = "Enable Auto Modifier",
			Description = "เลือกการ์ดอัตโนมัติตามโหมด Safe / Balanced / Greedy",
			Default = am.Enable == true,
			Callback = function(v)
				am.Enable = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		do
			local MODE_DESCS = {
				Safe = "Safe: avoids tough enemy curses for the most reliable clears.",
				Balanced = "Balanced: grabs Star Remnants when safe, skips dangerous curses.",
				Greedy = "Greedy: maximizes Star Remnants & Pearl multipliers (harder waves).",
			}
			local MODE_DEFS = {
				{ id = "Safe", label = "Safe", activeColor = Color3.fromRGB(46, 160, 88) },
				{ id = "Balanced", label = "Balanced", activeColor = Color3.fromRGB(204, 152, 34) },
				{ id = "Greedy", label = "Greedy", activeColor = Color3.fromRGB(210, 42, 42) },
			}

			local host = secMod._raw and secMod._raw.section
			if host then
				local wrap = Instance.new("Frame")
				wrap.Name = "WaveCardPick"
				wrap.BackgroundTransparency = 1
				wrap.Size = UDim2.new(1, 0, 0, 0)
				wrap.AutomaticSize = Enum.AutomaticSize.Y
				wrap.Parent = host

				local wrapLayout = Instance.new("UIListLayout")
				wrapLayout.FillDirection = Enum.FillDirection.Vertical
				wrapLayout.Padding = UDim.new(0, 5)
				wrapLayout.SortOrder = Enum.SortOrder.LayoutOrder
				wrapLayout.Parent = wrap

				local titleLbl = Instance.new("TextLabel")
				titleLbl.Name = "Title"
				titleLbl.BackgroundTransparency = 1
				titleLbl.Size = UDim2.new(1, 0, 0, 16)
				titleLbl.LayoutOrder = 1
				titleLbl.Font = Enum.Font.GothamBold
				titleLbl.TextSize = 13
				titleLbl.TextColor3 = Color3.fromRGB(235, 238, 245)
				titleLbl.TextXAlignment = Enum.TextXAlignment.Left
				titleLbl.Text = "Wave Card Pick:"
				titleLbl.Parent = wrap

				local pillRow = Instance.new("Frame")
				pillRow.Name = "Pills"
				pillRow.BackgroundTransparency = 1
				pillRow.Size = UDim2.new(1, 0, 0, 28)
				pillRow.LayoutOrder = 2
				pillRow.Parent = wrap

				local pillLayout = Instance.new("UIListLayout")
				pillLayout.FillDirection = Enum.FillDirection.Horizontal
				pillLayout.Padding = UDim.new(0, 6)
				pillLayout.SortOrder = Enum.SortOrder.LayoutOrder
				pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				pillLayout.Parent = pillRow

				local descLbl = Instance.new("TextLabel")
				descLbl.Name = "Description"
				descLbl.BackgroundTransparency = 1
				descLbl.Size = UDim2.new(1, 0, 0, 0)
				descLbl.AutomaticSize = Enum.AutomaticSize.Y
				descLbl.LayoutOrder = 3
				descLbl.Font = Enum.Font.Gotham
				descLbl.TextSize = 11
				descLbl.TextWrapped = true
				descLbl.TextColor3 = Color3.fromRGB(180, 185, 198)
				descLbl.TextXAlignment = Enum.TextXAlignment.Left
				descLbl.Text = MODE_DESCS[am.StrategyMode] or MODE_DESCS.Safe
				descLbl.Parent = wrap

				local pillRefs = {}
				local function stylePills()
					local activeId = normCardMode(am.StrategyMode)
					for _, def in ipairs(MODE_DEFS) do
						local ref = pillRefs[def.id]
						if ref then
							local isActive = (def.id == activeId)
							ref.btn.BackgroundColor3 = isActive and def.activeColor or Color3.fromRGB(38, 40, 46)
							ref.btn.BackgroundTransparency = isActive and 0.05 or 0.15
							ref.btn.TextColor3 = isActive and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(205, 210, 220)
							ref.stroke.Color = isActive and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(90, 95, 108)
							ref.stroke.Thickness = isActive and 1.6 or 1
							ref.stroke.Transparency = isActive and 0.05 or 0.45
						end
					end
					descLbl.Text = MODE_DESCS[activeId] or MODE_DESCS.Safe
					refreshCardSummary()
				end

				for idx, def in ipairs(MODE_DEFS) do
					local btn = Instance.new("TextButton")
					btn.Name = def.id
					btn.AutoButtonColor = true
					btn.Size = UDim2.new(1 / 3, -4, 1, 0)
					btn.LayoutOrder = idx
					btn.Font = Enum.Font.GothamBold
					btn.TextSize = 12
					btn.Text = def.label
					btn.BorderSizePixel = 0
					btn.Parent = pillRow

					local corner = Instance.new("UICorner")
					corner.CornerRadius = UDim.new(0, 6)
					corner.Parent = btn

					local stroke = Instance.new("UIStroke")
					stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					stroke.Parent = btn

					pillRefs[def.id] = { btn = btn, stroke = stroke }
					btn.MouseButton1Click:Connect(function()
						am.StrategyMode = def.id
						ConfigStore.MarkDirty()
						stylePills()
					end)
				end

				stylePills()
			else
				secMod:AddDropdown({
					Title = "Wave Card Pick",
					Options = { "Safe", "Balanced", "Greedy" },
					Default = am.StrategyMode,
					Callback = function(v)
						am.StrategyMode = normCardMode(v)
						ConfigStore.MarkDirty()
						refreshCardSummary()
					end,
				})
			end
		end
		secMod:AddToggle({
			Title = "Prefer Star Golem",
			Description = "Always prioritize Star Golem cards (Tier S)",
			Default = am.PreferStarGolem == true,
			Callback = function(v)
				am.PreferStarGolem = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		lastDecisionPara = secMod:AddParagraph({
			Title = "Last Decision",
			Content = string.format("โหมด: %s | ล่าสุด: %s", tostring(am.StrategyMode or "Safe"), tostring(State.LastPickedCardText or "None")),
		})
		State.AutoModifierStatusCallback = function(txt)
			State.LastPickedCardText = tostring(txt)
			refreshCardSummary()
		end

		secMod:AddButton({
			Title = "Reset Picked Counts",
			Callback = function()
				MatchSession.PickedModifierCounts = {}
				MatchSession.SavePickedModifiers()
				UI:Notify({ Title = "Auto Modifier", Content = "Cleared picked card counts for this match", Type = "Info", Duration = 2.5 })
			end,
		})

		-- Mahoraga Ritual
		local secMaho = csLeft:AddSection({ Title = "Mahoraga (Ritual)" })
		local ms = State.MahoragaState
		local mahoPara = secMaho:AddParagraph({
			Title = "Mahoraga Status (Your Unit)",
			Content = "Not Summoned | Takedowns: 0/50",
		})
		SupportController.MahoragaStatusCallback = function(txt)
			pcall(function() mahoPara:Set({ Content = tostring(txt or "") }) end)
		end
		secMaho:AddToggle({
			Title = "Auto Switch to BOSS",
			Default = ms.AutoBoss == true,
			Callback = function(v) ms.AutoBoss = (v == true); ConfigStore.MarkDirty() end,
		})
		secMaho:AddDropdown({
			Title = "Target Mode",
			Options = { "ATK", "DEF", "BOSS" },
			Default = ms.AutoMode or "ATK",
			Callback = function(v) ms.AutoMode = tostring(v); ConfigStore.MarkDirty() end,
		})
		secMaho:AddToggle({
			Title = "Auto Choose Adaptation",
			Description = "Automatically pick Adaptation when Takedowns >= 50",
			Default = ms.AutoAdapt == true,
			Callback = function(v) ms.AutoAdapt = (v == true); ConfigStore.MarkDirty() end,
		})
		secMaho:AddToggle({
			Title = "Show Mahoraga Hologram Tag",
			Default = ms.ShowTakedownTag == true,
			Callback = function(v) ms.ShowTakedownTag = (v == true); ConfigStore.MarkDirty() end,
		})
		secMaho:AddDropdown({
			Title = "Adaptation Priority (1–3)",
			Description = "Click in order 1st -> 2nd -> 3rd",
			Options = { "Divine Wings", "Heavenly Force", "Adapted Slash" },
			Default = ms.AdaptOrder,
			Multi = true,
			Callback = function(sel)
				if type(sel) == "table" and #sel > 0 then
					ms.AdaptOrder = sel
					ConfigStore.MarkDirty()
				end
			end,
		})
		local mahoModeSel = "Story"
		local mahoUpgToggle
		mahoUpgToggle = secMaho:AddToggle({
			Title = "Upgrade Megumi After Mahoraga",
			Default = ms.UpgradeAfterSummonByMode[mahoModeSel] == true,
			Callback = function(v)
				ms.UpgradeAfterSummonByMode[mahoModeSel] = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		secMaho:AddDropdown({
			Title = "Post-Mahoraga Mode",
			Options = State.Constants.ALL_LOBBY_MODES,
			Default = mahoModeSel,
			Callback = function(v)
				mahoModeSel = tostring(v)
				if mahoUpgToggle then mahoUpgToggle:Set(ms.UpgradeAfterSummonByMode[mahoModeSel] == true, true) end
			end,
		})

		-- Smart Auto Ability + Buff + Homura + Illusionist + Explosion
		local secAb = csRight:AddSection({ Title = "Smart Auto Ability" })
		local sa = State.SmartAbilityState
		sa.UnitRules = (type(sa.UnitRules) == "table") and sa.UnitRules or {}
		local skillUnitList = GameCatalog.GetActiveSkillUnits and GameCatalog.GetActiveSkillUnits() or {}
		local unitLabels = {}
		local unitByLabel = {}
		for _, u in ipairs(skillUnitList) do
			if type(u) == "table" and (u.label or u.name or u.id) then
				local label = tostring(u.label or u.name or u.id)
				local uid = tostring(u.id or u.name or label)
				local skillNames = {}
				local skillIdByName = {}
				local rawSkills = (type(u.skills) == "table") and u.skills or { u.skill or "Active" }
				for _, s in ipairs(rawSkills) do
					local sName, sId
					if type(s) == "table" then
						sName = tostring(s.name or s.id or "Active")
						sId = tostring(s.id or "")
					else
						sName = tostring(s)
						sId = ""
					end
					if sName ~= "" and skillIdByName[sName] == nil then
						table.insert(skillNames, sName)
						skillIdByName[sName] = sId
					end
				end
				if #skillNames == 0 then
					skillNames = { "Active" }
					skillIdByName["Active"] = ""
				end
				if not unitByLabel[label] then
					table.insert(unitLabels, label)
					unitByLabel[label] = {
						id = uid,
						skillNames = skillNames,
						skillIdByName = skillIdByName,
					}
				end
			end
		end
		local selAbUnit = nil
		local function getAbEntry(uLabel)
			if type(uLabel) ~= "string" or uLabel == "" then return nil end
			return unitByLabel[uLabel]
		end
		local function getRule(uLabel)
			local entry = getAbEntry(uLabel)
			if not entry then return nil end
			local uid = entry.id
			local existing = sa.UnitRules[uid]
			if type(existing) ~= "table" or (existing.Enabled == nil and existing.SkillId == nil and existing.TriggerMode == nil and existing.EnemyTarget == nil and existing.Wave == nil) then
				sa.UnitRules[uid] = {
					Enabled = false,
					SkillId = "",
					SkillName = "",
					TriggerMode = sa.TriggerMode or "Enemy in Range",
					EnemyTarget = sa.TargetType or "Any (Mob + Boss)",
					Wave = tonumber(sa.MinWave) or 0,
				}
			end
			return sa.UnitRules[uid]
		end
		local function pickInitialSkillName(uLabel)
			local entry = getAbEntry(uLabel)
			if not entry then return nil end
			local r = getRule(uLabel)
			local sOpts = entry.skillNames or { "Active" }
			if r and type(r.SkillName) == "string" and r.SkillName ~= "" and entry.skillIdByName[r.SkillName] ~= nil then
				return r.SkillName
			end
			if r and type(r.SkillId) == "string" and r.SkillId ~= "" then
				for _, sn in ipairs(sOpts) do
					if entry.skillIdByName[sn] == r.SkillId then
						return sn
					end
				end
			end
			return sOpts[1] or "Active"
		end
		local selAbSkill = nil

		local abEnableTog, abSkillDd, abTrigDd, abTargetDd, abWaveSl
		local function loadAbRule()
			local r = getRule(selAbUnit)
			if not r then
				if abEnableTog then abEnableTog:Set(false, true) end
				if abTrigDd then abTrigDd:Set(sa.TriggerMode or "Enemy in Range", true) end
				if abTargetDd then abTargetDd:Set(sa.TargetType or "Any (Mob + Boss)", true) end
				if abWaveSl then abWaveSl:Set(tonumber(sa.MinWave) or 0, true) end
				return
			end
			if abEnableTog then abEnableTog:Set(r.Enabled == true, true) end
			if abTrigDd then abTrigDd:Set(r.TriggerMode or sa.TriggerMode or "Enemy in Range", true) end
			if abTargetDd then abTargetDd:Set(r.EnemyTarget or sa.TargetType or "Any (Mob + Boss)", true) end
			if abWaveSl then abWaveSl:Set(tonumber(r.Wave) or tonumber(sa.MinWave) or 0, true) end
		end

		secAb:AddDropdown({
			Title = "Active Skill Units",
			Options = unitLabels,
			Default = nil,
			Searchable = true,
			Callback = function(v)
				if v == nil or v == "" or not unitByLabel[tostring(v)] then
					selAbUnit = nil
					selAbSkill = nil
					if abSkillDd then
						abSkillDd:SetValues({}, nil)
						if abSkillDd.SetVisible then abSkillDd:SetVisible(false) end
					end
					loadAbRule()
					return
				end
				selAbUnit = tostring(v)
				local entry = getAbEntry(selAbUnit)
				local sOpts = entry.skillNames or { "Active" }
				selAbSkill = pickInitialSkillName(selAbUnit)
				local r = getRule(selAbUnit)
				if r then
					r.SkillName = selAbSkill
					r.SkillId = entry.skillIdByName[selAbSkill] or ""
				end
				if abSkillDd then
					abSkillDd:SetValues(sOpts, selAbSkill)
					if abSkillDd.SetVisible then abSkillDd:SetVisible(true) end
				end
				loadAbRule()
			end,
		})
		abSkillDd = secAb:AddDropdown({
			Title = "Skill Name",
			Options = {},
			Default = nil,
			Callback = function(v)
				if not selAbUnit or v == nil or v == "" then return end
				local entry = getAbEntry(selAbUnit)
				local r = getRule(selAbUnit)
				if not entry or not r then return end
				selAbSkill = tostring(v)
				r.SkillName = selAbSkill
				r.SkillId = entry.skillIdByName[selAbSkill] or ""
				ConfigStore.MarkDirty()
			end,
		})
		if abSkillDd and abSkillDd.SetVisible then
			abSkillDd:SetVisible(false)
		end
		abEnableTog = secAb:AddToggle({
			Title = "Enable Auto Skill (Selected Unit)",
			Default = false,
			Callback = function(v)
				if not selAbUnit then return end
				local r = getRule(selAbUnit)
				local entry = getAbEntry(selAbUnit)
				if not r or not entry then return end
				r.Enabled = (v == true)
				if selAbSkill and (r.SkillName == nil or r.SkillName == "") then
					r.SkillName = selAbSkill
					r.SkillId = entry.skillIdByName[selAbSkill] or ""
				end
				ConfigStore.MarkDirty()
			end,
		})
		abTrigDd = secAb:AddDropdown({
			Title = "Target Mode",
			Options = { "Enemy in Range", "Wave", "Cooldown" },
			Default = sa.TriggerMode or "Enemy in Range",
			Callback = function(v)
				if not selAbUnit then return end
				local r = getRule(selAbUnit)
				if not r then return end
				r.TriggerMode = tostring(v)
				ConfigStore.MarkDirty()
			end,
		})
		abTargetDd = secAb:AddDropdown({
			Title = "Enemy Target",
			Options = { "Any (Mob + Boss)", "Boss Only" },
			Default = sa.TargetType or "Any (Mob + Boss)",
			Callback = function(v)
				if not selAbUnit then return end
				local r = getRule(selAbUnit)
				if not r then return end
				r.EnemyTarget = tostring(v)
				ConfigStore.MarkDirty()
			end,
		})
		abWaveSl = secAb:AddSlider({
			Title = "Wave (0 = Every Wave)",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(sa.MinWave) or 0,
			Callback = function(v)
				if not selAbUnit then return end
				local r = getRule(selAbUnit)
				if not r then return end
				r.Wave = math.clamp(math.floor(v + 0.5), 0, 100)
				ConfigStore.MarkDirty()
			end,
		})

		local secBuff = csRight:AddSection({ Title = "Auto Buff & Special Skills" })
		secBuff:AddToggle({
			Title = "Auto Buff 100% (1-3-2-4)",
			Default = sa.AutoBuff == true,
			Callback = function(v) sa.AutoBuff = (v == true); ConfigStore.MarkDirty() end,
		})
		secBuff:AddToggle({
			Title = "Auto Time Stop (Homura)",
			Default = sa.AutoHomuraTimeStop == true,
			Callback = function(v) sa.AutoHomuraTimeStop = (v == true); ConfigStore.MarkDirty() end,
		})
		secBuff:AddDropdown({
			Title = "Homura Trigger Mode",
			Options = { "Auto (Enemy in Range)", "Boss Only", "Every Cooldown" },
			Default = sa.HomuraTriggerMode or "Auto (Enemy in Range)",
			Callback = function(v) sa.HomuraTriggerMode = tostring(v); ConfigStore.MarkDirty() end,
		})
		secBuff:AddSlider({
			Title = "Homura Min Wave",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(sa.HomuraMinWave) or 0,
			Callback = function(v) sa.HomuraMinWave = math.clamp(math.floor(v + 0.5), 0, 100); ConfigStore.MarkDirty() end,
		})
		secBuff:AddToggle({
			Title = "Auto Illusionist (Boss HP <= X%)",
			Default = sa.AutoIllusionistBoss == true,
			Callback = function(v) sa.AutoIllusionistBoss = (v == true); ConfigStore.MarkDirty() end,
		})
		secBuff:AddSlider({
			Title = "Boss HP Threshold (%)",
			Min = 1,
			Max = 100,
			Increment = 1,
			Suffix = "%",
			Default = tonumber(sa.IllusionistBossHpPct) or 25,
			Callback = function(v) sa.IllusionistBossHpPct = math.clamp(math.floor(v + 0.5), 1, 100); ConfigStore.MarkDirty() end,
		})
		secBuff:AddSlider({
			Title = "Illusionist Min Wave",
			Min = 0,
			Max = 100,
			Increment = 1,
			Default = tonumber(sa.IllusionistMinWave) or 0,
			Callback = function(v) sa.IllusionistMinWave = math.clamp(math.floor(v + 0.5), 0, 100); ConfigStore.MarkDirty() end,
		})
		secBuff:AddToggle({
			Title = "Auto Aim Explosion (Best Spot)",
			Default = State.ExplosionState.Enabled == true,
			Callback = function(v) State.ExplosionState.Enabled = (v == true); ConfigStore.MarkDirty() end,
		})
		secBuff:AddToggle({
			Title = "Show Explosion Hologram",
			Default = State.ExplosionState.ShowHologram == true,
			Callback = function(v) State.ExplosionState.ShowHologram = (v == true); ConfigStore.MarkDirty() end,
		})
	end

	-- 1C. Unit Slots Tab
	do
		-- ------------------------------------------------------------------------------------
		-- TAB: UNIT SLOTS
		-- ------------------------------------------------------------------------------------
		local usLeft, usRight = unitSlotsTab:AddTwoColumns()
		local MODE_OPTS = { "Default (All Modes)" }
		for _, m in ipairs(State.Constants.ALL_LOBBY_MODES) do table.insert(MODE_OPTS, m) end
		local selSlot = 1
		local selMode = "Default (All Modes)"

		local function getSlotLabel(slot)
			local about = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[slot]
			return string.format("Slot %d: %s", slot, (about and about.name) or "Empty")
		end
		local SLOT_OPTS = {}
		for s = 1, 6 do table.insert(SLOT_OPTS, getSlotLabel(s)) end

		local function getSlotCfg(mName, slot, create)
			if mName == "Default (All Modes)" then
				return State.DefaultSlotConfigs[slot]
			end
			if create and not State.SlotConfigsByMode[mName] then
				State.SlotConfigsByMode[mName] = {}
			end
			local prof = State.SlotConfigsByMode[mName]
			if create and prof and not prof[slot] then
				local src = State.DefaultSlotConfigs[slot]
				prof[slot] = {
					PlaceEnabled = src.PlaceEnabled,
					UpgradeEnabled = src.UpgradeEnabled,
					Priority = src.Priority,
					MaxPlace = src.MaxPlace,
					MaxUpgrade = src.MaxUpgrade,
					TargetPriority = src.TargetPriority,
					CustomZonePct = src.CustomZonePct,
					CustomSpots = {},
					UnitOverrides = {},
				}
			end
			return prof and prof[slot] or State.DefaultSlotConfigs[slot]
		end

		local function writeSlotField(field, val)
			local cfg = getSlotCfg(selMode, selSlot, true)
			if cfg then cfg[field] = val end
			if selMode == "Default (All Modes)" or selMode == State.ActiveSlotMode then
				if State.SlotConfigs[selSlot] then State.SlotConfigs[selSlot][field] = val end
			end
			ConfigStore.MarkDirty()
		end

		local secSlot = usLeft:AddSection({ Title = "ตั้งค่าช่องที่เลือก" })
		local placeTog, upgTog, maxPlaceSl, maxUpgSl, prioSl, targetDd, zoneSl

		local function loadSlotUi()
			local cfg = getSlotCfg(selMode, selSlot, false)
			if placeTog then placeTog:Set(cfg.PlaceEnabled == true, true) end
			if upgTog then upgTog:Set(cfg.UpgradeEnabled == true, true) end
			if maxPlaceSl then maxPlaceSl:Set(tonumber(cfg.MaxPlace) or 0, true) end
			if maxUpgSl then maxUpgSl:Set(tonumber(cfg.MaxUpgrade) or 0, true) end
			if prioSl then prioSl:Set(tonumber(cfg.Priority) or selSlot, true) end
			if targetDd then targetDd:Set(cfg.TargetPriority or "Keep Default", true) end
			if zoneSl then zoneSl:Set(tonumber(cfg.CustomZonePct) or -1, true) end
		end

		secSlot:AddDropdown({
			Title = "ช่องของยูนิต",
			Options = SLOT_OPTS,
			Default = SLOT_OPTS[1],
			Callback = function(v)
				local idx = tonumber(string.match(tostring(v), "^Slot (%d+)")) or 1
				selSlot = math.clamp(idx, 1, 6)
				loadSlotUi()
			end,
		})
		secSlot:AddDropdown({
			Title = "ใช้กับโหมดไหน",
			Options = MODE_OPTS,
			Default = selMode,
			Callback = function(v)
				selMode = tostring(v)
				loadSlotUi()
			end,
		})
		placeTog = secSlot:AddToggle({
			Title = "วางยูนิตนี้อัตโนมัติ",
			Description = "ปิด = ไม่วางยูนิตช่องนี้เลย",
			Default = false,
			Callback = function(v) writeSlotField("PlaceEnabled", v == true) end,
		})
		upgTog = secSlot:AddToggle({
			Title = "อัปเกรดยูนิตนี้อัตโนมัติ",
			Description = "ปิด = วางอย่างเดียว ไม่อัปเกรด",
			Default = false,
			Callback = function(v) writeSlotField("UpgradeEnabled", v == true) end,
		})
		maxPlaceSl = secSlot:AddSlider({
			Title = "วางได้สูงสุดกี่ตัว (0 = ตามเกม)",
			Min = 0,
			Max = 15,
			Increment = 1,
			Default = 0,
			Callback = function(v) writeSlotField("MaxPlace", math.clamp(math.floor(v + 0.5), 0, 15)) end,
		})
		maxUpgSl = secSlot:AddSlider({
			Title = "อัปเกรดสูงสุดถึงขั้นไหน (0 = ตามเกม)",
			Min = 0,
			Max = 25,
			Increment = 1,
			Default = 0,
			Callback = function(v) writeSlotField("MaxUpgrade", math.clamp(math.floor(v + 0.5), 0, 25)) end,
		})
		prioSl = secSlot:AddSlider({
			Title = "ลำดับการวางและอัปเกรด (1 = ก่อนสุด)",
			Min = 1,
			Max = 6,
			Increment = 1,
			Default = 1,
			Callback = function(v) writeSlotField("Priority", math.clamp(math.floor(v + 0.5), 1, 6)) end,
		})

		local secPos = usRight:AddSection({ Title = "จุดวางและเป้าหมาย" })
		targetDd = secPos:AddDropdown({
			Title = "โจมตีใครก่อน",
			Options = { "Keep Default", "First", "Last", "Strongest", "Weakest", "Closest", "Farthest", "Air" },
			Default = "Keep Default",
			Callback = function(v) writeSlotField("TargetPriority", tostring(v)) end,
		})
		zoneSl = secPos:AddSlider({
			Title = "วางโซนไหนของแผนที่ (-1 = ใช้ค่า Zone หลัก)",
			Min = -1,
			Max = 100,
			Increment = 5,
			Default = -1,
			Callback = function(v)
				local z = math.floor(v + 0.5)
				writeSlotField("CustomZonePct", (z < 0) and -1 or math.clamp(z, 0, 100))
			end,
		})
		secPos:AddButton({
			Title = "เลือกจุดวางเอง (Pick Custom Spot)",
			Callback = function()
				AutoPlayVisuals.StartCustomSpotPicker(selSlot, function() end, nil)
			end,
		})
		secPos:AddButton({
			Title = "ลบจุดวางเองของ Slot นี้",
			Callback = function()
				local sk = Inventory.GetCurrentStageZoneKey and Inventory.GetCurrentStageZoneKey() or ""
				local cfg = getSlotCfg(selMode, selSlot, false)
				if cfg and cfg.CustomSpots and sk ~= "" then cfg.CustomSpots[sk] = nil end
				if State.SlotConfigs[selSlot] and State.SlotConfigs[selSlot].CustomSpots and sk ~= "" then
					State.SlotConfigs[selSlot].CustomSpots[sk] = nil
				end
				ConfigStore.MarkDirty()
			end,
		})
		loadSlotUi()
	end

	-- 1D. Unit Overrides Tab (Per-Copy Editor)
	do
	if type(Window) == "table" and type(Window.AddTab) == "function" then
		-- ------------------------------------------------------------------------------------
		-- TAB: UNIT OVERRIDES
		-- ------------------------------------------------------------------------------------
		local uoTab = unitSlotsTab
		local leftCol, rightCol = uoTab:AddTwoColumns()

		local MODE_OPTS = { "Default (All Modes)" }
		for _, m in ipairs(State.Constants.ALL_LOBBY_MODES) do
			table.insert(MODE_OPTS, m)
		end
		local COPY_OPTS = { "Copy #1", "Copy #2", "Copy #3", "Copy #4", "Copy #5", "Copy #6", "Copy #7", "Copy #8" }
		local TARGET_OPTS = { "Use Slot Default", "First", "Last", "Strongest", "Weakest", "Closest", "Farthest", "Flying", "Soaring" }

		local selectedMode = (type(State.ActiveSlotMode) == "string" and State.ActiveSlotMode ~= "") and State.ActiveSlotMode or "Default (All Modes)"
		local selectedSlot = 1
		local selectedCopy = 1
		local isSyncingOvr = false

		local function getEquippedUnitNameForSlot(slot)
			local ab = Inventory.EquippedUnitsAbout and Inventory.EquippedUnitsAbout[tostring(slot)]
			if type(ab) == "table" and type(ab.name) == "string" and ab.name ~= "" then
				return ab.name
			end
			local eq = Inventory.GetEquippedUnits and Inventory.GetEquippedUnits()
			if type(eq) == "table" then
				local unitCatalog = (GameCatalog and GameCatalog.GetUnits and GameCatalog.GetUnits()) or {}
				for _, info in pairs(eq) do
					if tonumber(info and info.equipped_slot) == slot then
						local idStr = tostring(info.id or "")
						local uData = unitCatalog[idStr] or unitCatalog[string.lower(idStr)]
						if type(uData) == "table" and type(uData.name) == "string" and uData.name ~= "" then
							return uData.name
						end
						if idStr ~= "" then return idStr end
					end
				end
			end
			return nil
		end

		local function buildSlotOptions()
			local opts = {}
			for s = 1, 6 do
				local uName = getEquippedUnitNameForSlot(s)
				if uName then
					table.insert(opts, string.format("Slot %d: %s", s, uName))
				else
					table.insert(opts, string.format("Slot %d (Empty)", s))
				end
			end
			return opts
		end

		local secSelect = leftCol:AddSection({ Title = "Select Slot & Copy" })
		local summaryPara = secSelect:AddParagraph({
			Title = "Per-Copy Summary (Slot 1)",
			Content = "No per-copy overrides set (all copies use Slot defaults)",
		})

		local slotDd, prioSlider, maxUpSlider, targetDd, zoneSlider

		local function getStageKeySafe()
			local sk = (MatchSession and type(MatchSession.StageKey) == "string") and MatchSession.StageKey or ""
			return (sk ~= "") and sk or "Default"
		end

		local function getSlotCfg(modeName, slot, createIfMissing)
			local prof = ConfigStore.GetSlotProfileForMode(modeName, createIfMissing == true)
			return prof and prof[slot] or nil
		end

		local function refreshOvrSummary()
			local cfg = getSlotCfg(selectedMode, selectedSlot, false)
			local sk = getStageKeySafe()
			local lines = {}
			if cfg and type(cfg.UnitOverrides) == "table" then
				for i = 1, 8 do
					local ovr = cfg.UnitOverrides[tostring(i)]
					if type(ovr) == "table" then
						local parts = {}
						if tonumber(ovr.Priority) and ovr.Priority > 0 then table.insert(parts, "Prio " .. tostring(ovr.Priority)) end
						if tonumber(ovr.MaxUpgrade) and ovr.MaxUpgrade ~= 0 then table.insert(parts, "MaxUp " .. tostring(ovr.MaxUpgrade)) end
						if type(ovr.TargetPriority) == "string" and ovr.TargetPriority ~= "" and ovr.TargetPriority ~= "Use Slot Default" then
							table.insert(parts, ovr.TargetPriority)
						end
						if tonumber(ovr.CustomZonePct) and ovr.CustomZonePct >= 0 then table.insert(parts, "Zone " .. tostring(ovr.CustomZonePct) .. "%") end
						if type(ovr.CustomSpots) == "table" and ovr.CustomSpots[sk] then table.insert(parts, "Spot ✓") end
						if #parts > 0 then
							table.insert(lines, string.format("Copy #%d: %s", i, table.concat(parts, " | ")))
						end
					end
				end
			end
			local uName = getEquippedUnitNameForSlot(selectedSlot)
			local slotLabel = uName and string.format("Slot %d: %s", selectedSlot, uName) or ("Slot " .. tostring(selectedSlot))
			local title = string.format("Per-Copy Summary (%s · %s)", slotLabel, selectedMode)
			local body = (#lines > 0) and table.concat(lines, "\n") or "No per-copy overrides set (all copies use Slot defaults)"
			pcall(function() summaryPara:Set(title, body) end)
		end

		local function refreshSlotDropdownOptions()
			local opts = buildSlotOptions()
			pcall(function()
				if slotDd then
					if type(slotDd.SetValues) == "function" then
						slotDd:SetValues(opts)
					elseif type(slotDd.SetOptions) == "function" then
						slotDd:SetOptions(opts)
					end
					if type(slotDd.Set) == "function" and opts[selectedSlot] then
						slotDd:Set(opts[selectedSlot])
					end
				end
			end)
			refreshOvrSummary()
		end

		local function loadCopyIntoControls()
			isSyncingOvr = true
			local cfg = getSlotCfg(selectedMode, selectedSlot, false)
			local ovr = (cfg and type(cfg.UnitOverrides) == "table") and cfg.UnitOverrides[tostring(selectedCopy)] or nil
			local prio = (ovr and tonumber(ovr.Priority)) or 0
			local maxUp = (ovr and tonumber(ovr.MaxUpgrade)) or 0
			local targetP = (ovr and type(ovr.TargetPriority) == "string" and ovr.TargetPriority ~= "") and ovr.TargetPriority or "Use Slot Default"
			local zoneP = (ovr and tonumber(ovr.CustomZonePct)) or -1
			pcall(function()
				if prioSlider then prioSlider:Set(prio) end
				if maxUpSlider then maxUpSlider:Set(maxUp) end
				if targetDd then targetDd:Set(targetP) end
				if zoneSlider then zoneSlider:Set(zoneP) end
			end)
			isSyncingOvr = false
			refreshOvrSummary()
		end

		local function ensureOverrideEntry(targetCfg)
			if not targetCfg then return nil end
			targetCfg.UnitOverrides = targetCfg.UnitOverrides or {}
			local k = tostring(selectedCopy)
			if type(targetCfg.UnitOverrides[k]) ~= "table" then
				targetCfg.UnitOverrides[k] = {
					MaxUpgrade = 0,
					Priority = 0,
					TargetPriority = "Use Slot Default",
					CustomZonePct = -1,
					CustomSpots = {},
				}
			end
			return targetCfg.UnitOverrides[k]
		end

		local function writeCopyOverrideField(field, val)
			if isSyncingOvr then return end
			local profCfg = getSlotCfg(selectedMode, selectedSlot, true)
			local o1 = ensureOverrideEntry(profCfg)
			if o1 then o1[field] = val end
			local activeMode = (type(State.ActiveSlotMode) == "string" and State.ActiveSlotMode ~= "") and State.ActiveSlotMode or "Default (All Modes)"
			if selectedMode == activeMode or selectedMode == "Default (All Modes)" then
				local liveCfg = State.SlotConfigs[selectedSlot]
				local o2 = ensureOverrideEntry(liveCfg)
				if o2 then o2[field] = val end
			end
			ConfigStore.MarkDirty()
			refreshOvrSummary()
		end

		secSelect:AddDropdown({
			Title = "Mode Profile",
			Options = MODE_OPTS,
			Default = selectedMode,
			Callback = function(v)
				if type(v) == "string" and v ~= "" then
					selectedMode = v
					State.ActiveSlotMode = v
					if ConfigStore.ApplySlotProfileForMode then
						pcall(ConfigStore.ApplySlotProfileForMode, v)
					end
					ConfigStore.MarkDirty()
					loadCopyIntoControls()
				end
			end,
		})

		local initialSlotOpts = buildSlotOptions()
		slotDd = secSelect:AddDropdown({
			Title = "Unit Slot",
			Options = initialSlotOpts,
			Default = initialSlotOpts[1],
			Callback = function(v)
				local n = tonumber(string.match(tostring(v or ""), "Slot%s*(%d+)"))
				if n and n >= 1 and n <= 6 then
					selectedSlot = n
					loadCopyIntoControls()
				end
			end,
		})

		secSelect:AddDropdown({
			Title = "Copy #",
			Options = COPY_OPTS,
			Default = "Copy #1",
			Callback = function(v)
				local n = tonumber(string.match(tostring(v or ""), "(%d+)"))
				if n and n >= 1 and n <= 8 then
					selectedCopy = n
					loadCopyIntoControls()
				end
			end,
		})

		secSelect:AddButton({
			Title = "Refresh Equipped Units",
			Callback = function()
				pcall(Inventory.RefreshEquipped)
				refreshSlotDropdownOptions()
			end,
		})

		Lifecycle.Spawn(function()
			task.wait(2.0)
			if Lifecycle.Running then
				refreshSlotDropdownOptions()
			end
		end)

		local secCopy = rightCol:AddSection({ Title = "Copy Override Settings" })
		prioSlider = secCopy:AddSlider({
			Title = "Order / Upgrade Priority (0 = Slot Default)",
			Min = 0,
			Max = 6,
			Default = 0,
			Rounding = 0,
			Callback = function(v)
				writeCopyOverrideField("Priority", math.clamp(math.floor((tonumber(v) or 0) + 0.5), 0, 6))
			end,
		})

		maxUpSlider = secCopy:AddSlider({
			Title = "Max Upgrade (-1 = No Upgrade, 0 = Slot Default)",
			Min = -1,
			Max = 25,
			Default = 0,
			Rounding = 0,
			Callback = function(v)
				writeCopyOverrideField("MaxUpgrade", math.clamp(math.floor((tonumber(v) or 0) + 0.5), -1, 25))
			end,
		})

		targetDd = secCopy:AddDropdown({
			Title = "Target Priority",
			Options = TARGET_OPTS,
			Default = "Use Slot Default",
			Callback = function(v)
				if type(v) == "string" and v ~= "" then
					writeCopyOverrideField("TargetPriority", v)
				end
			end,
		})

		zoneSlider = secCopy:AddSlider({
			Title = "Custom Zone % (-1 = Slot Default)",
			Min = -1,
			Max = 100,
			Default = -1,
			Rounding = 0,
			Callback = function(v)
				local z = math.floor((tonumber(v) or -1) + 0.5)
				writeCopyOverrideField("CustomZonePct", (z < 0) and -1 or math.clamp(z, 0, 100))
			end,
		})

		secCopy:AddButton({
			Title = "Pick Custom Spot (This Copy)",
			Description = "Click map ground/hill to lock placement spot for this copy",
			Callback = function()
				AutoPlayVisuals.StartCustomSpotPicker(selectedSlot, function()
					refreshOvrSummary()
				end, selectedCopy)
			end,
		})

		secCopy:AddButton({
			Title = "Clear Custom Spot (This Copy)",
			Callback = function()
				local sk = getStageKeySafe()
				local k = tostring(selectedCopy)
				local profCfg = getSlotCfg(selectedMode, selectedSlot, false)
				if profCfg and profCfg.UnitOverrides and profCfg.UnitOverrides[k] and profCfg.UnitOverrides[k].CustomSpots then
					profCfg.UnitOverrides[k].CustomSpots[sk] = nil
				end
				local liveCfg = State.SlotConfigs[selectedSlot]
				if liveCfg and liveCfg.UnitOverrides and liveCfg.UnitOverrides[k] and liveCfg.UnitOverrides[k].CustomSpots then
					liveCfg.UnitOverrides[k].CustomSpots[sk] = nil
				end
				ConfigStore.MarkDirty()
				AutoPlayVisuals.UpdateZonePreview()
				refreshOvrSummary()
			end,
		})

		secCopy:AddButton({
			Title = "Reset This Copy to Slot Default",
			Callback = function()
				local k = tostring(selectedCopy)
				local profCfg = getSlotCfg(selectedMode, selectedSlot, false)
				if profCfg and profCfg.UnitOverrides then
					profCfg.UnitOverrides[k] = nil
				end
				local liveCfg = State.SlotConfigs[selectedSlot]
				if liveCfg and liveCfg.UnitOverrides then
					liveCfg.UnitOverrides[k] = nil
				end
				ConfigStore.MarkDirty()
				AutoPlayVisuals.UpdateZonePreview()
				loadCopyIntoControls()
			end,
		})

		loadCopyIntoControls()
	end

	-- ========================================================================
	-- 2. CATEGORY: LOBBY (Lobby Match, Mode Priority, Server & Party)
	-- ========================================================================
	Window:AddTabCategory("LOBBY")
	local lobbyMatchTabRef = Window:AddTab({ Title = "Lobby Match" })
	local modePriorityTabRef = Window:AddTab({ Title = "Mode Priority" })
	local serverPartyTabRef = Window:AddTab({ Title = "Server & Party" })
	do
		LobbyService.EnsureAllModeSelections()
		local ls = State.LobbyState
		local pfd = GameCatalog.GetPortalFilterData()
		local ALL_MODES = State.Constants.ALL_LOBBY_MODES
		local PRIO_OPTS = { "None" }
		for _, m in ipairs(ALL_MODES) do table.insert(PRIO_OPTS, m) end
		local TEAM_OPTS = { "Keep Current", "Team 1", "Team 2", "Team 3", "Team 4", "Team 5", "Team 6" }
		local STYLE_OPTS = { "Solo", "Matchmaking", "Party" }
		local TIER_OPTS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15" }

		-- ------------------------------------------------------------------------------------
		-- TAB: LOBBY MATCH
		-- ------------------------------------------------------------------------------------
		local tab = lobbyMatchTabRef or Window:AddTab({ Title = "Lobby Match" })
		local leftCol, rightCol = tab:AddTwoColumns()

		-- LEFT 1: Lobby Control & Live Status
		local secCtrl = leftCol:AddSection({ Title = "Lobby Control & Status" })
		local statusPara = secCtrl:AddParagraph({
			Title = LobbyService.LastStatusTitle,
			Content = LobbyService.LastStatusBody,
		})
		LobbyUiRefs.StatusParagraph = statusPara
		LobbyService.StatusCallback = function(title, body)
			pcall(function()
				statusPara:Set(tostring(title or "Lobby"), tostring(body or ""))
			end)
		end

		local autoJoinToggle = secCtrl:AddToggle({
			Title = "Auto Join",
			Description = "Run LobbyService state machine automatically while in Lobby",
			Default = ls.AutoJoin == true,
			Callback = function(v)
				ls.AutoJoin = (v == true)
				ConfigStore.MarkDirty()
				if not ls.AutoJoin then
					LobbyService.CancelMatchmakingOrLobby()
				end
			end,
		})
		LobbyUiRefs.AutoJoinToggle = autoJoinToggle

		secCtrl:AddButton({
			Title = "Start Match Now",
			Description = "Run one lobby entry pass immediately",
			Callback = function()
				local ok, msg, modeUsed = LobbyService.StartLobbyByPriority()
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Lobby Match", tostring(modeUsed or "Lobby") .. ": " .. tostring(msg), ok and "Info" or "Warning", 4)
				end
			end,
		})

		secCtrl:AddButton({
			Title = "Leave Room / Cancel Queue",
			Description = "Leave current lobby pod/portal and cancel matchmaking",
			Callback = function()
				LobbyService.CancelMatchmakingOrLobby()
			end,
		})

		-- LEFT 2: Mode & Stage Selection
		local secStage = leftCol:AddSection({ Title = "Mode & Stage Selection" })
		local curMode = ls.Mode or "Story"
		local curSel = ls.ModeSelections[curMode] or {}

		local worldDd, levelDd, diffDd, towerMaxSlider
		local teamDd, playStyleDd
		local relicSummaryPara, relicUnitDd, relicItemDd

		local function syncModeVisibility(mName)
			if diffDd then diffDd:SetVisible(mName == "Story") end
			if towerMaxSlider then towerMaxSlider:SetVisible(mName == "Infinity Tower" or mName == "Misty Tower") end
		end

		local function loadModeIntoControls(mName)
			LobbyService.EnsureAllModeSelections()
			local sel = ls.ModeSelections[mName] or {}
			local wOpts = LobbyService.GetWorldOptionsForMode(mName)
			local matchedW = LobbyService.MatchWorldOption(wOpts, sel.World)
			sel.World = matchedW
			local lOpts = LobbyService.GetLevelOptionsForModeWorld(mName, matchedW)
			local matchedL = table.find(lOpts, sel.Level) and sel.Level or (lOpts[1] or "")
			sel.Level = matchedL

			if worldDd then worldDd:SetValues(wOpts, matchedW) end
			if levelDd then levelDd:SetValues(lOpts, matchedL) end
			if diffDd and mName == "Story" then diffDd:Set(sel.Difficulty or ls.Difficulty or "Normal", true) end
			if towerMaxSlider and (mName == "Infinity Tower" or mName == "Misty Tower") then
				towerMaxSlider:Set(tonumber(sel["Max Tower Floor"]) or ls.TowerMaxFloor or 100, true)
			end
			if teamDd then teamDd:Set(sel.Team or "Keep Current", true) end
			local st = sel.PlayStyle or ls.PlayStyle or "Solo"
			if st == "Host" or st == "Join Host" then st = "Party" end
			if playStyleDd then playStyleDd:Set(st, true) end
			if relicSummaryPara then relicSummaryPara:Set("Saved Relics (" .. mName .. ")", LobbyService.GetRelicPresetSummary(mName)) end
			syncModeVisibility(mName)
		end

		local modeDd = secStage:AddDropdown({
			Title = "Selected Mode",
			Options = ALL_MODES,
			Default = curMode,
			Callback = function(v)
				ls.Mode = v
				loadModeIntoControls(v)
				LobbyService.SaveModeSelection(v)
			end,
		})
		LobbyUiRefs.ModeDropdown = modeDd

		worldDd = secStage:AddDropdown({
			Title = "World / Target",
			Options = LobbyService.GetWorldOptionsForMode(curMode),
			Default = curSel.World or "",
			Searchable = true,
			Callback = function(v)
				local m = ls.Mode
				local lOpts = LobbyService.GetLevelOptionsForModeWorld(m, v)
				local nextLvl = lOpts[1] or ""
				if levelDd then levelDd:SetValues(lOpts, nextLvl) end
				LobbyService.SaveModeSelection(m, { World = v, Level = nextLvl })
			end,
		})

		levelDd = secStage:AddDropdown({
			Title = "Stage / Act",
			Options = LobbyService.GetLevelOptionsForModeWorld(curMode, curSel.World),
			Default = curSel.Level or "",
			Searchable = true,
			Callback = function(v)
				LobbyService.SaveModeSelection(ls.Mode, { Level = v })
			end,
		})

		diffDd = secStage:AddDropdown({
			Title = "Story Difficulty",
			Options = { "Normal", "Nightmare" },
			Default = curSel.Difficulty or ls.Difficulty or "Normal",
			Callback = function(v)
				ls.Difficulty = v
				LobbyService.SaveModeSelection("Story", { Difficulty = v })
			end,
		})

		towerMaxSlider = secStage:AddSlider({
			Title = "Max Tower Floor",
			Min = 1,
			Max = 500,
			Increment = 1,
			Default = tonumber(curSel["Max Tower Floor"]) or ls.TowerMaxFloor or 100,
			Callback = function(v)
				local fl = math.floor(v + 0.5)
				ls.TowerMaxFloor = fl
				LobbyService.SaveModeSelection(ls.Mode, { ["Max Tower Floor"] = fl })
			end,
		})

		secStage:AddButton({
			Title = "Refresh Bag Portals & Units",
			Callback = function()
				if ls.Mode == "Portal" then
					local opts = LobbyService.GetBagPortalOptions()
					worldDd:SetValues(opts, LobbyService.MatchWorldOption(opts, (ls.ModeSelections["Portal"] or {}).World))
				end
				if relicUnitDd then relicUnitDd:SetValues(LobbyService.GetUnitRelicPickerOptions()) end
				if relicItemDd then relicItemDd:SetValues(LobbyService.GetBagRelicPickerOptions()) end
			end,
		})

		-- LEFT 3: Play Style & Room Settings
		local secStyle = leftCol:AddSection({ Title = "Play Style & Room Settings" })
		teamDd = secStyle:AddDropdown({
			Title = "Team Loadout (Per Mode)",
			Description = "Swapped ONLY when IDLE before entering room",
			Options = TEAM_OPTS,
			Default = curSel.Team or "Keep Current",
			Callback = function(v)
				LobbyService.SaveModeSelection(ls.Mode, { Team = v })
			end,
		})

		playStyleDd = secStyle:AddDropdown({
			Title = "Play Style (Per Mode)",
			Description = "Party uses your Party Leader & Members setup in the Server & Party tab",
			Options = STYLE_OPTS,
			Default = (curSel.PlayStyle == "Host" or curSel.PlayStyle == "Join Host") and "Party" or (curSel.PlayStyle or ls.PlayStyle or "Solo"),
			Callback = function(v)
				LobbyService.SaveModeSelection(ls.Mode, { PlayStyle = v })
			end,
		})

		secStyle:AddToggle({
			Title = "Friends Only",
			Default = ls.FriendsOnly == true,
			Callback = function(v)
				ls.FriendsOnly = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		-- RIGHT 1: Portal Filter & Restock
		local secPortal = rightCol:AddSection({ Title = "Portal Filter & Restock" })
		local tierOrderDd = secPortal:AddDropdown({
			Title = "Portal Tier Order",
			Options = { "High to Low", "Low to High" },
			Default = ls.PortalTierOrder or "High to Low",
			Callback = function(v)
				ls.PortalTierOrder = v
				ConfigStore.MarkDirty()
			end,
		})
		LobbyUiRefs.PortalTierOrderDd = tierOrderDd

		local antiBreakToggle = secPortal:AddToggle({
			Title = "Portal Anti-Break",
			Description = "Skip portals with <= 1 try left to avoid breaking them",
			Default = ls.PortalAntiBreak == true,
			Callback = function(v)
				ls.PortalAntiBreak = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		LobbyUiRefs.PortalAntiBreakToggle = antiBreakToggle

		secPortal:AddSlider({
			Title = "Summer Portal Restock Target",
			Description = "When portals hit 0 in Priority mode, farm fallback until bag reaches this count",
			Min = 1,
			Max = 10,
			Increment = 1,
			Default = tonumber(ls.PortalRestockTarget) or 5,
			Callback = function(v)
				ls.PortalRestockTarget = math.floor(v + 0.5)
				ConfigStore.MarkDirty()
			end,
		})

		secPortal:AddDropdown({
			Title = "Allowed Portal Tiers",
			Options = TIER_OPTS,
			Multi = true,
			AllowNone = true,
			Default = ls.PortalAllowedTiers,
			Callback = function(list)
				ls.PortalAllowedTiers = list
				ConfigStore.MarkDirty()
			end,
		})

		secPortal:AddDropdown({
			Title = "Ignore Portal Worlds",
			Options = pfd.WorldNames,
			Multi = true,
			AllowNone = true,
			Searchable = true,
			Default = ls.PortalIgnoreWorlds,
			Callback = function(list)
				ls.PortalIgnoreWorlds = list
				ConfigStore.MarkDirty()
			end,
		})

		secPortal:AddDropdown({
			Title = "Ignore Bonus Elements",
			Options = pfd.BonusNames,
			Multi = true,
			AllowNone = true,
			Default = ls.PortalIgnoreBonus,
			Callback = function(list)
				ls.PortalIgnoreBonus = list
				ConfigStore.MarkDirty()
			end,
		})

		secPortal:AddDropdown({
			Title = "Skip Modifiers / Challenges",
			Options = pfd.DiffNames,
			Multi = true,
			AllowNone = true,
			Searchable = true,
			Default = ls.PortalIgnoreDiffs,
			Callback = function(list)
				ls.PortalIgnoreDiffs = list
				ConfigStore.MarkDirty()
			end,
		})

		-- RIGHT 3: Mode Relic Presets
		local secRelic = rightCol:AddSection({ Title = "Mode Relic Presets" })
		local autoRelicToggle = secRelic:AddToggle({
			Title = "Auto Swap Relics (Per Mode)",
			Description = "Applies saved relic preset ONLY when IDLE before entering room",
			Default = ls.AutoSwapRelics == true,
			Callback = function(v)
				ls.AutoSwapRelics = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		LobbyUiRefs.AutoSwapRelicsToggle = autoRelicToggle

		relicSummaryPara = secRelic:AddParagraph({
			Title = "Saved Relics (" .. curMode .. ")",
			Content = LobbyService.GetRelicPresetSummary(curMode),
		})

		local uOpts = LobbyService.GetUnitRelicPickerOptions()
		local rOpts = LobbyService.GetBagRelicPickerOptions()
		local pickedUnit = uOpts[1] or ""
		local pickedRelic = rOpts[1] or "Unequip / None"

		relicUnitDd = secRelic:AddDropdown({
			Title = "Select Equipped Unit",
			Options = uOpts,
			Default = pickedUnit,
			Callback = function(v) pickedUnit = v end,
		})

		relicItemDd = secRelic:AddDropdown({
			Title = "Select Bag Relic",
			Options = rOpts,
			Default = pickedRelic,
			Searchable = true,
			Callback = function(v) pickedRelic = v end,
		})

		secRelic:AddButton({
			Title = "Assign Relic to Unit (Current Mode)",
			Callback = function()
				if LobbyService.SetUnitRelicForMode(ls.Mode, pickedUnit, pickedRelic) then
					relicSummaryPara:Set("Saved Relics (" .. ls.Mode .. ")", LobbyService.GetRelicPresetSummary(ls.Mode))
				end
			end,
		})

		secRelic:AddButton({
			Title = "Save Currently Equipped Relics",
			Callback = function()
				local ok, msg = LobbyService.SaveCurrentRelicsForMode(ls.Mode)
				relicSummaryPara:Set("Saved Relics (" .. ls.Mode .. ")", LobbyService.GetRelicPresetSummary(ls.Mode))
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Relic Preset", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		secRelic:AddButton({
			Title = "Clear Mode Relic Preset",
			Callback = function()
				LobbyService.ClearRelicPresetForMode(ls.Mode)
				relicSummaryPara:Set("Saved Relics (" .. ls.Mode .. ")", LobbyService.GetRelicPresetSummary(ls.Mode))
			end,
		})

		syncModeVisibility(curMode)

		-- ====================================================================
		-- STANDALONE "Mode Priority" TAB (under LOBBY category)
		-- ====================================================================
		-- ------------------------------------------------------------------------------------
		-- TAB: MODE PRIORITY
		-- ------------------------------------------------------------------------------------
		local prioTab = modePriorityTabRef or Window:AddTab({ Title = "Mode Priority" })
		local prioLeft, prioRight = prioTab:AddTwoColumns()

		local secPrioCtrl = prioLeft:AddSection({ Title = "Priority Control" })
		local usePrioToggle = secPrioCtrl:AddToggle({
			Title = "Use Mode Priority",
			Description = "Follow Priority 1..10 instead of Single Mode (synced with Elumia Web)",
			Default = ls.UsePriority == true,
			Callback = function(v)
				ls.UsePriority = (v == true)
				ConfigStore.MarkDirty()
			end,
		})
		LobbyUiRefs.UsePriorityToggle = usePrioToggle

		secPrioCtrl:AddButton({
			Title = "Clear All Priorities",
			Description = "Reset Priority 1..10 back to None",
			Callback = function()
				for i = 1, 10 do
					ls.PriorityOrder[i] = "None"
					local dd = LobbyUiRefs.PriorityDropdowns[i]
					if dd and type(dd.Set) == "function" then
						dd:Set("None", true)
					end
				end
				ConfigStore.MarkDirty()
			end,
		})

		local secPrio1 = prioLeft:AddSection({ Title = "Priority Order (1 - 5)" })
		for i = 1, 5 do
			local idx = i
			local pDd = secPrio1:AddDropdown({
				Title = "Priority " .. tostring(idx),
				Options = PRIO_OPTS,
				Default = ls.PriorityOrder[idx] or "None",
				Callback = function(v)
					ls.PriorityOrder[idx] = v
					ConfigStore.MarkDirty()
				end,
			})
			LobbyUiRefs.PriorityDropdowns[idx] = pDd
		end

		local secPrio2 = prioRight:AddSection({ Title = "Priority Order (6 - 10)" })
		for i = 6, 10 do
			local idx = i
			local pDd = secPrio2:AddDropdown({
				Title = "Priority " .. tostring(idx),
				Options = PRIO_OPTS,
				Default = ls.PriorityOrder[idx] or "None",
				Callback = function(v)
					ls.PriorityOrder[idx] = v
					ConfigStore.MarkDirty()
				end,
			})
			LobbyUiRefs.PriorityDropdowns[idx] = pDd
		end

		-- ====================================================================
		-- STANDALONE "Server & Party" TAB (under LOBBY category — Native AA Party)
		-- ====================================================================
		-- ------------------------------------------------------------------------------------
		-- TAB: SERVER & PARTY
		-- ------------------------------------------------------------------------------------
		local spTab = serverPartyTabRef or Window:AddTab({ Title = "Server & Party" })
		local spLeft, spRight = spTab:AddTwoColumns()
		local ps = State.PartyState

		local secParty = spLeft:AddSection({ Title = "Party Setup (Auto-Detect Leader / Member)" })
		local spStatusPara = secParty:AddParagraph({
			Title = "Party Status",
			Content = ServerPartyService.GetPartySummary(),
		})
		ServerPartyService.StatusCallback = function(title, body)
			pcall(function()
				spStatusPara:Set(tostring(title or "Party Status"), tostring(body or ""))
			end)
		end

		local function parseCsvToList(csv)
			local list = {}
			local seen = {}
			for part in string.gmatch(tostring(csv or ""), "[^,;]+") do
				local trimmed = (string.gsub(part, "^%s*(.-)%s*$", "%1"))
				local low = string.lower(trimmed)
				if trimmed ~= "" and not seen[low] then
					seen[low] = true
					table.insert(list, trimmed)
				end
			end
			return list
		end

		local function buildAllServerPlayerOptions(includeNone)
			local opts = {}
			for _, plr in ipairs(Services.Players:GetPlayers()) do
				table.insert(opts, plr.Name)
			end
			table.sort(opts, function(a, b) return string.lower(a) < string.lower(b) end)
			if includeNone then
				table.insert(opts, 1, "None")
			end
			return opts
		end

		secParty:AddToggle({
			Title = "Enable Auto Party",
			Description = "Same config on all accounts: Leader auto-invites, Members auto-accept & follow",
			Default = ps.AutoParty == true,
			Callback = function(v)
				ps.AutoParty = (v == true)
				ConfigStore.MarkDirty()
				spStatusPara:Set("Party Status", ServerPartyService.GetPartySummary())
			end,
		})

		local partyLeaderDd = secParty:AddDropdown({
			Title = "Party Leader",
			Description = "Account selected here becomes Leader; all other accounts become Members",
			Options = buildAllServerPlayerOptions(true),
			Default = (type(ps.PartyLeader) == "string" and ps.PartyLeader ~= "") and ps.PartyLeader or "None",
			Searchable = true,
			Callback = function(v)
				ps.PartyLeader = (v == "None" or not v) and "" or tostring(v)
				ps.AcceptFrom = ps.PartyLeader
				ConfigStore.MarkDirty()
				spStatusPara:Set("Party Status", ServerPartyService.GetPartySummary())
			end,
		})

		local partyMembersDd = secParty:AddDropdown({
			Title = "Party Members",
			Description = "Select all party member accounts in this server (Leader skips itself)",
			Options = buildAllServerPlayerOptions(false),
			Default = parseCsvToList(ps.PartyMembers),
			Multi = true,
			AllowNone = true,
			Searchable = true,
			Callback = function(selectedList)
				if type(selectedList) == "table" then
					ps.PartyMembers = table.concat(selectedList, ", ")
				else
					ps.PartyMembers = ""
				end
				ConfigStore.MarkDirty()
			end,
		})

		local function refreshPartySetupLists()
			pcall(function()
				local leaderVal = (type(ps.PartyLeader) == "string" and ps.PartyLeader ~= "") and ps.PartyLeader or "None"
				partyLeaderDd:SetValues(buildAllServerPlayerOptions(true), leaderVal)
				partyMembersDd:SetValues(buildAllServerPlayerOptions(false))
			end)
		end

		Lifecycle.Connect(Services.Players.PlayerAdded, function()
			task.defer(refreshPartySetupLists)
		end)
		Lifecycle.Connect(Services.Players.PlayerRemoving, function()
			task.defer(refreshPartySetupLists)
		end)

		secParty:AddToggle({
			Title = "Invite All In Server",
			Description = "Leader invites everyone in current server (up to 6/6)",
			Default = ps.InviteAllInServer == true,
			Callback = function(v)
				ps.InviteAllInServer = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddToggle({
			Title = "Wait Party Before Start",
			Description = "Leader waits for party members to join before entering pod/portal",
			Default = ps.WaitPartyBeforeStart == true,
			Callback = function(v)
				ps.WaitPartyBeforeStart = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddSlider({
			Title = "Min Party Size",
			Min = 2,
			Max = 6,
			Increment = 1,
			Default = tonumber(ps.PartyMinSize) or 2,
			Callback = function(v)
				ps.PartyMinSize = math.clamp(math.floor(v + 0.5), 2, 6)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddSlider({
			Title = "Party Wait Timeout",
			Min = 10,
			Max = 180,
			Increment = 5,
			Suffix = "s",
			Default = tonumber(ps.PartyWaitTimeout) or 45,
			Callback = function(v)
				ps.PartyWaitTimeout = math.clamp(math.floor(v + 0.5), 10, 180)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddToggle({
			Title = "Return For Disconnected",
			Description = "Auto-return to Lobby when a party member disconnects during a match to pick them up",
			Default = ps.ReturnForDisconnected == true,
			Callback = function(v)
				ps.ReturnForDisconnected = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddDropdown({
			Title = "Pickup Return Mode",
			Description = "After Match: finish stage then return · Immediate: return mid-match after delay",
			Options = { "After Match", "Immediate" },
			Default = (ps.PickupMode == "Immediate") and "Immediate" or "After Match",
			Callback = function(v)
				ps.PickupMode = (tostring(v) == "Immediate") and "Immediate" or "After Match"
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddSlider({
			Title = "Immediate Pickup Delay",
			Min = 10,
			Max = 120,
			Increment = 5,
			Suffix = "s",
			Default = tonumber(ps.PickupDelay) or 25,
			Callback = function(v)
				ps.PickupDelay = math.clamp(math.floor(v + 0.5), 10, 120)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddSlider({
			Title = "Immediate Pickup Max Wave",
			Description = "Return mid-match only if wave <= this (0 = any wave); later waves finish match first",
			Min = 0,
			Max = 50,
			Increment = 5,
			Suffix = "w",
			Default = tonumber(ps.PickupMaxWave) or 0,
			Callback = function(v)
				ps.PickupMaxWave = math.clamp(math.floor(v + 0.5), 0, 50)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddToggle({
			Title = "Auto Accept From Party Leader",
			Description = "Automatically accept party invites ONLY from the player selected in Party Leader",
			Default = ps.AcceptAnyInvite == true,
			Callback = function(v)
				ps.AcceptAnyInvite = (v == true)
				ps.AutoAccept = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddToggle({
			Title = "Auto Decline Others",
			Description = "Decline invites from players other than selected Party Leader",
			Default = ps.AutoDeclineOthers == true,
			Callback = function(v)
				ps.AutoDeclineOthers = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secParty:AddButton({
			Title = "Invite Members Now",
			Callback = function()
				local inv, skip = ServerPartyService.InviteMembersNow()
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Party", string.format("Sent %d invite(s), skipped %d", inv, skip), "Info", 3)
				end
			end,
		})

		secParty:AddButton({
			Title = "Kick Non-Listed Members",
			Callback = function()
				local k = ServerPartyService.KickNonListed()
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Party", string.format("Kicked %d non-listed member(s)", k), "Info", 3)
				end
			end,
		})

		secParty:AddButton({
			Title = "Leave / Disband Party",
			Callback = function()
				local ok, msg = ServerPartyService.LeaveParty()
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Party", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		-- RIGHT COLUMN: Manual Player Actions & Private Hub
		local secManual = spRight:AddSection({ Title = "Manual Player Actions" })
		local plrOpts = ServerPartyService.GetServerPlayerOptions()
		local pickedPlr = plrOpts[1] or "No Other Players"
		local plrDd = secManual:AddDropdown({
			Title = "Select Player in Server",
			Options = plrOpts,
			Default = pickedPlr,
			Searchable = true,
			Callback = function(v) pickedPlr = v end,
		})

		secManual:AddButton({
			Title = "Refresh Player List",
			Callback = function()
				local opts = ServerPartyService.GetServerPlayerOptions()
				pickedPlr = opts[1] or "No Other Players"
				plrDd:SetValues(opts, pickedPlr)
				refreshPartySetupLists()
			end,
		})

		secManual:AddButton({
			Title = "Invite Selected Player",
			Callback = function()
				local target = ServerPartyService.FindPlayerByLabelOrName(pickedPlr)
				local ok, msg = false, "Player not found"
				if target then ok, msg = ServerPartyService.InvitePlayer(target) end
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Party Invite", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		secManual:AddButton({
			Title = "Kick Selected Player",
			Callback = function()
				local target = ServerPartyService.FindPlayerByLabelOrName(pickedPlr)
				local ok, msg = false, "Player not found"
				if target then ok, msg = ServerPartyService.KickPlayer(target) end
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Party Kick", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		local secHub = spRight:AddSection({ Title = "Private Hub & Server" })
		secHub:AddInput({
			Title = "Private Hub Code",
			Placeholder = "Enter Hub Code",
			Default = ps.HubCode or "",
			Callback = function(v)
				ps.HubCode = tostring(v or "")
				ConfigStore.MarkDirty()
			end,
		})

		secHub:AddToggle({
			Title = "Auto Join Private Hub",
			Default = ps.AutoJoinHub == true,
			Callback = function(v)
				ps.AutoJoinHub = (v == true)
				ConfigStore.MarkDirty()
			end,
		})

		secHub:AddButton({
			Title = "Join Private Hub",
			Callback = function()
				local ok, msg = ServerPartyService.JoinHubCode(ps.HubCode)
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Private Hub", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		secHub:AddButton({
			Title = "Join My Private Hub",
			Callback = function()
				local ok, msg = ServerPartyService.JoinMyHub()
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Private Hub", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		secHub:AddInput({
			Title = "Server JobId",
			Placeholder = "Paste JobId",
			Default = ps.JobId or "",
			Callback = function(v)
				ps.JobId = tostring(v or "")
				ConfigStore.MarkDirty()
			end,
		})

		secHub:AddButton({
			Title = "Join Server JobId",
			Callback = function()
				local ok, msg = ServerPartyService.JoinJobId(ps.JobId)
				if WebhookService.NotifyCallback then
					WebhookService.NotifyCallback("Server", tostring(msg), ok and "Info" or "Warning", 3)
				end
			end,
		})

		secHub:AddButton({
			Title = "Return to Lobby",
			Callback = function()
				ServerPartyService.ReturnToLobby()
			end,
		})
	end
end

	-- ========================================================================
	-- 3. CATEGORY: SYSTEM (Webhook, Misc)
	-- ========================================================================
	Window:AddTabCategory("SYSTEM")
	-- ------------------------------------------------------------------------------------
	-- TAB: WEBHOOK
	-- ------------------------------------------------------------------------------------
	local webhookTab = Window:AddTab({ Title = "Webhook" })
	-- ------------------------------------------------------------------------------------
	-- TAB: MISC
	-- ------------------------------------------------------------------------------------
	local miscTab = Window:AddTab({ Title = "Misc" })

	-- 3A. Webhook Tab
	do
		local wLeft, wRight = webhookTab:AddTwoColumns()
		local cfg = State.Config
		local secStat = wLeft:AddSection({ Title = "Status & Actions" })
		secStat:AddParagraph({
			Title = "Webhook Status",
			Content = string.format("Mode: %s | Equipped Slots: %d", GameEnv.IsLobby and "Lobby" or "In-Game", #(Inventory.EquippedUnits or {})),
		})
		secStat:AddButton({
			Title = "Send Test Webhook",
			Description = "Send a test embed to verify your Discord Webhook URL",
			Callback = function()
				local ok, msg = WebhookService.SendResult(true)
				UI:Notify({ Title = "Webhook", Content = ok and "Test webhook sent!" or tostring(msg), Type = ok and "Success" or "Error", Duration = 3 })
			end,
		})
		secStat:AddButton({
			Title = "Copy Profile JSON",
			Description = "Copy your current profile configuration JSON to clipboard",
			Callback = function()
				local raw = ConfigStore.ExportJson()
				if type(Env.SetClipboard) == "function" then
					Env.SetClipboard(raw)
					UI:Notify({ Title = "Config", Content = "Copied profile JSON to clipboard!", Type = "Success", Duration = 3 })
				elseif setclipboard then
					setclipboard(raw)
					UI:Notify({ Title = "Config", Content = "Copied profile JSON to clipboard!", Type = "Success", Duration = 3 })
				else
					UI:Notify({ Title = "Config", Content = "Clipboard API unavailable", Type = "Warning", Duration = 3 })
				end
			end,
		})
		secStat:AddButton({
			Title = "Import Profile JSON",
			Description = "Import profile configuration JSON from your clipboard",
			Callback = function()
				local clip = (type(Env.GetClipboard) == "function" and Env.GetClipboard()) or (getclipboard and getclipboard()) or ""
				local ok, msg = ConfigStore.ImportJson(clip)
				UI:Notify({ Title = "Config", Content = tostring(msg or (ok and "Imported!" or "Failed")), Type = ok and "Success" or "Error", Duration = 4 })
			end,
		})
		secStat:AddButton({
			Title = "Reset ค่า Default (ทุกสวิตช์ = False)",
			Description = "ปิดทุกค่าบูลีนเป็น false และเซฟทันที (ต้องรีโหลดสคริปต์เพื่อให้หน้าต่างสะท้อนค่าใหม่)",
			Callback = function()
				local ok = ConfigStore.ResetAllDefaultsFalse()
				UI:Notify({ Title = "Config", Content = ok and "Reset defaults to False เรียบร้อย (รีโหลดสคริปต์เพื่อดูผล)" or "Reset ไม่สำเร็จ", Type = ok and "Success" or "Error", Duration = 4 })
			end,
		})

		local secDisc = wRight:AddSection({ Title = "Discord Settings" })
		secDisc:AddInput({
			Title = "Discord Webhook URL",
			Default = cfg.WebhookUrl or "",
			Placeholder = "https://discord.com/api/webhooks/...",
			Callback = function(v) cfg.WebhookUrl = tostring(v); ConfigStore.MarkDirty() end,
		})
		secDisc:AddInput({
			Title = "Discord User ID",
			Default = cfg.DiscordUserId or "",
			Placeholder = "User ID for mentions",
			Callback = function(v) cfg.DiscordUserId = tostring(v); ConfigStore.MarkDirty() end,
		})
		secDisc:AddInput({
			Title = "BattlePass ID (Optional)",
			Default = cfg.BattlePassId or "",
			Callback = function(v) cfg.BattlePassId = tostring(v); ConfigStore.MarkDirty() end,
		})
		secDisc:AddToggle({
			Title = "Result Webhook",
			Description = "Automatically send webhook when match finishes",
			Default = cfg.ResultWebhook == true,
			Callback = function(v) cfg.ResultWebhook = (v == true); ConfigStore.MarkDirty() end,
		})
		secDisc:AddToggle({
			Title = "Ping User Always",
			Default = cfg.PingUser == true,
			Callback = function(v) cfg.PingUser = (v == true); ConfigStore.MarkDirty() end,
		})
		secDisc:AddToggle({
			Title = "Ping On Secret Drop",
			Default = cfg.PingOnSecret == true,
			Callback = function(v) cfg.PingOnSecret = (v == true); ConfigStore.MarkDirty() end,
		})
		secDisc:AddToggle({
			Title = "Ping On Defeat",
			Default = cfg.PingOnDefeat == true,
			Callback = function(v) cfg.PingOnDefeat = (v == true); ConfigStore.MarkDirty() end,
		})
		secDisc:AddToggle({
			Title = "Hide Username",
			Default = cfg.HideUsername == true,
			Callback = function(v) cfg.HideUsername = (v == true); ConfigStore.MarkDirty() end,
		})
	end

	-- 3B. Misc Tab
	do
		local mLeft, mRight = miscTab:AddTwoColumns()
		local ms = State.MiscState

		local secProt = mLeft:AddSection({ Title = "Player & Protection" })
		secProt:AddToggle({
			Title = "Disable RedZone & HideMap With Others",
			Description = "Auto-disable Place in Red Zone and Hide Map when playing with other players (>1 player in match)",
			Default = ms.DisableRedZoneHideMapWithOthers == true,
			Callback = function(v) MiscService.SetDisableRedZoneHideMapWithOthers(v == true) end,
		})
		local walkStatusPara = secProt:AddParagraph({
			Title = "Walk Around Status",
			Content = MiscService.GetWalkStatusText(),
		})
		Lifecycle.Loop("WalkAroundStatusUI", 0.5, function()
			if walkStatusPara and type(walkStatusPara.Set) == "function" then
				pcall(walkStatusPara.Set, walkStatusPara, { Content = MiscService.GetWalkStatusText() })
			end
		end)
		secProt:AddToggle({
			Title = "Anti-AFK",
			Description = "Prevent 20-minute idle disconnect automatically",
			Default = ms.AntiAFK == true,
			Callback = function(v) MiscService.SetAntiAfk(v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Walk Around (Place & Upgrade)",
			Default = ms.WalkAround == true,
			Callback = function(v) MiscService.SetWalkAround(v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Hide UI After Load",
			Default = ms.HideUiOnLoad == true,
			Callback = function(v) ms.HideUiOnLoad = (v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Hide Name",
			Description = "Hide your name in PlayerList, Party UI & Character overhead (restores when off)",
			Default = ms.HideName == true,
			Callback = function(v) MiscService.SetHideName(v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Auto Rejoin (Disconnect Recovery)",
			Description = "Automatically teleport back to Lobby/Game if kicked or disconnected",
			Default = ms.AutoRejoin == true,
			Callback = function(v) ms.AutoRejoin = (v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Smart Anti-Stuck Watchdog",
			Description = "หาก Wave ไม่ขยับเกินเวลาที่กำหนด จะส่งกลับ Lobby ให้อัตโนมัติ",
			Default = ms.AntiStuckWatchdog == true,
			Callback = function(v) ms.AntiStuckWatchdog = (v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddSlider({
			Title = "Anti-Stuck Timeout",
			Min = 2,
			Max = 15,
			Increment = 1,
			Suffix = " min",
			Default = tonumber(ms.AntiStuckMinutes) or 5,
			Callback = function(v) ms.AntiStuckMinutes = math.clamp(math.floor(v + 0.5), 2, 15); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Auto Claim All (Lobby)",
			Default = ms.AutoClaimAll == true,
			Callback = function(v) ms.AutoClaimAll = (v == true); ConfigStore.MarkDirty() end,
		})
		secProt:AddToggle({
			Title = "Auto Close UI Clutter",
			Description = "Automatically hide annoying LevelUp / Achievement / Cutscene popups",
			Default = ms.AutoClosePopups == true,
			Callback = function(v) MiscService.SetAutoClosePopups(v == true); ConfigStore.MarkDirty() end,
		})

		local uiSettingsTab = (Window and type(Window.GetSettingsTab) == "function") and Window:GetSettingsTab() or nil
		local secPerf = (Window and type(Window.GetSettingsMainSection) == "function" and Window:GetSettingsMainSection())
			or (uiSettingsTab and uiSettingsTab:AddSection({ Title = "Performance & AFK", Side = "Right" }))
			or mRight:AddSection({ Title = "Performance & AFK" })
		local blackScreenToggleApi = secPerf:AddToggle({
			Title = "Black Screen",
			Description = "Black AFK overlay & disable 3D rendering to save GPU",
			Default = ms.BlackScreen == true,
			Callback = function(v)
				ms.BlackScreen = (v == true)
				MiscService.UpdateScreenSaverMode()
				ConfigStore.MarkDirty()
			end,
		})
		MiscService.BlackScreenToggleCallback = function(v)
			if blackScreenToggleApi and type(blackScreenToggleApi.Set) == "function" then
				pcall(function() blackScreenToggleApi:Set(v == true, true) end)
			end
		end
		secPerf:AddToggle({
			Title = "Smart FPS Limiter (Black Screen)",
			Default = ms.SmartFpsLimiter == true,
			Callback = function(v)
				ms.SmartFpsLimiter = (v == true)
				MiscService.ApplySmartFpsLimiter()
				ConfigStore.MarkDirty()
			end,
		})
		secPerf:AddSlider({
			Title = "Black Screen FPS Cap",
			Min = 5,
			Max = 60,
			Increment = 1,
			Suffix = " fps",
			Default = tonumber(ms.BlackScreenFps) or 10,
			Callback = function(v)
				ms.BlackScreenFps = math.clamp(math.floor(v + 0.5), 5, 60)
				MiscService.ApplySmartFpsLimiter()
				ConfigStore.MarkDirty()
			end,
		})
		secPerf:AddToggle({
			Title = "Auto Memory Cleaner",
			Default = ms.AutoMemoryCleaner == true,
			Callback = function(v) ms.AutoMemoryCleaner = (v == true); ConfigStore.MarkDirty() end,
		})
		secPerf:AddSlider({
			Title = "Memory Clean Interval",
			Min = 1,
			Max = 30,
			Increment = 1,
			Suffix = " min",
			Default = tonumber(ms.MemoryCleanIntervalMin) or 5,
			Callback = function(v) ms.MemoryCleanIntervalMin = math.clamp(math.floor(v + 0.5), 1, 30); ConfigStore.MarkDirty() end,
		})
		secPerf = mRight:AddSection({ Title = "Graphics & FPS" })
		secPerf:AddToggle({
			Title = "Low Graphics (FPS Boost)",
			Default = ms.LowGraphics == true,
			Callback = function(v) MiscService.SetLowGraphics(v == true); ConfigStore.MarkDirty() end,
		})
		secPerf:AddToggle({
			Title = "Hide Map",
			Default = ms.HideMap == true,
			Callback = function(v) MiscService.SetHideMap(v == true, false); ConfigStore.MarkDirty() end,
		})
		secPerf:AddToggle({
			Title = "Hide Summons",
			Default = ms.HideSummons == true,
			Callback = function(v) MiscService.SetHideSummons(v == true); ConfigStore.MarkDirty() end,
		})
		secPerf:AddToggle({
			Title = "Hide Enemies (Except Boss)",
			Default = ms.HideEnemies == true,
			Callback = function(v) MiscService.SetHideEnemies(v == true); ConfigStore.MarkDirty() end,
		})
		secPerf:AddToggle({
			Title = "Hide Ally Units (Multiplayer)",
			Default = ms.HideAllyUnits == true,
			Callback = function(v) MiscService.SetHideAllyUnits(v == true); ConfigStore.MarkDirty() end,
		})
		secPerf:AddToggle({
			Title = "Show Unit Takedowns (Your Units)",
			Default = ms.ShowUnitTakedowns == true,
			Callback = function(v) ms.ShowUnitTakedowns = (v == true); ConfigStore.MarkDirty() end,
		})

		local secCharm = mRight:AddSection({ Title = "Charm Manager (Keep Best)" })
		local charmPara = secCharm:AddParagraph({
			Title = "Charm Status",
			Content = string.format("Keep Best: %d | Auto Equip: %s | Auto Clean: %s", ms.KeepCharmCount or 5, ms.AutoEquipBestCharm and "ON" or "OFF", ms.AutoKeepCharms and "ON" or "OFF"),
		})
		local function refreshCharmStatus()
			pcall(function()
				charmPara:Set({
					Content = string.format("Keep Best: %d | Auto Equip: %s | Auto Clean: %s", ms.KeepCharmCount or 5, ms.AutoEquipBestCharm and "ON" or "OFF", ms.AutoKeepCharms and "ON" or "OFF"),
				})
			end)
		end
		secCharm:AddToggle({
			Title = "Auto Equip Best Charm",
			Default = ms.AutoEquipBestCharm == true,
			Callback = function(v)
				ms.AutoEquipBestCharm = (v == true)
				if ms.AutoEquipBestCharm then MiscService.EquipBestCharm() end
				ConfigStore.MarkDirty()
				refreshCharmStatus()
			end,
		})
		secCharm:AddToggle({
			Title = "Auto Clean Worst Charms",
			Default = ms.AutoKeepCharms == true,
			Callback = function(v)
				ms.AutoKeepCharms = (v == true)
				if ms.AutoKeepCharms then MiscService.CleanWorstCharms(false) end
				ConfigStore.MarkDirty()
				refreshCharmStatus()
			end,
		})
		secCharm:AddSlider({
			Title = "Keep Best Count",
			Description = "Number of best Charms to keep (equipped & locked are always protected)",
			Min = 1,
			Max = 30,
			Increment = 1,
			Default = tonumber(ms.KeepCharmCount) or 5,
			Callback = function(v)
				ms.KeepCharmCount = math.clamp(math.floor(v + 0.5), 1, 30)
				ConfigStore.MarkDirty()
				refreshCharmStatus()
			end,
		})
		secCharm:AddButton({
			Title = "Clean Worst Charms Now",
			Description = "Immediately keep top N best Charms and delete the rest",
			Callback = function()
				local deleted = MiscService.CleanWorstCharms(false)
				UI:Notify({ Title = "Charm Manager", Content = "Cleaned " .. tostring(deleted or 0) .. " weak charm(s)", Type = "Success", Duration = 3 })
			end,
		})
	end

	return Window
end

return ElumiaUI
