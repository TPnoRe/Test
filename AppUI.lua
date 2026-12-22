return function(UI, ctx)
	local assets = (type(UI) == "table" and type(UI.Assets) == "table") and UI.Assets or {
		interFont = "rbxassetid://12187365364",
	}
	local UIThread = (type(UI) == "table" and type(UI.UIThread) == "table") and UI.UIThread or {
		callback = function(fn) return fn end,
		spawn = function(fn, ...) return task.spawn(fn, ...) end,
	}
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")
	local LocalPlayer = Players.LocalPlayer
	if type(UI.SetFolder) == "function" then pcall(UI.SetFolder, UI, tostring(ctx.ConfigDir or "ElumiasHub")) end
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
		secPerf:AddButton({
			Title = "รีเซ็ต Config เป็นค่าเริ่มต้น",
			Description = "ลบการตั้งค่าและ Macro ทั้งหมดเพื่อสร้างไฟล์ค่าเริ่มต้นใหม่",
			Callback = function()
				local hostGui = Window and (Window.ScreenGui or Window.Gui)
				if not hostGui then
					local cg = game:GetService("CoreGui")
					hostGui = cg:FindFirstChild("__ElumiaUIGui") or cg:FindFirstChild("ElumiaUIOverlay") or LocalPlayer:FindFirstChildOfClass("PlayerGui")
				end
				if not hostGui then return end
				local oldOv = hostGui:FindFirstChild("ConfigResetConfirmOverlay")
				if oldOv then pcall(function() oldOv:Destroy() end) end

				local ov = Instance.new("TextButton")
				ov.Name = "ConfigResetConfirmOverlay"
				ov.Size = UDim2.fromScale(1, 1)
				ov.Position = UDim2.fromScale(0, 0)
				ov.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				ov.BackgroundTransparency = 0.45
				ov.BorderSizePixel = 0
				ov.Text = ""
				ov.AutoButtonColor = false
				ov.ZIndex = 2000
				ov.Parent = hostGui

				local card = Instance.new("Frame")
				card.AnchorPoint = Vector2.new(0.5, 0.5)
				card.Position = UDim2.fromScale(0.5, 0.5)
				card.Size = UDim2.fromOffset(320, 158)
				card.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
				card.BorderSizePixel = 0
				card.ZIndex = 2001
				card.Parent = ov
				local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 12); cc.Parent = card
				local cs = Instance.new("UIStroke"); cs.Color = Color3.fromRGB(239, 68, 68); cs.Thickness = 1.5; cs.Transparency = 0.1; cs.Parent = card

				local tl = Instance.new("TextLabel")
				tl.BackgroundTransparency = 1
				tl.Position = UDim2.fromOffset(16, 14)
				tl.Size = UDim2.new(1, -32, 0, 24)
				tl.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
				tl.TextSize = 15
				tl.TextColor3 = Color3.fromRGB(248, 113, 113)
				tl.TextXAlignment = Enum.TextXAlignment.Left
				tl.Text = "⚠ คำเตือน: รีเซ็ต Config ทั้งหมด"
				tl.ZIndex = 2002
				tl.Parent = card

				local bl = Instance.new("TextLabel")
				bl.BackgroundTransparency = 1
				bl.Position = UDim2.fromOffset(16, 44)
				bl.Size = UDim2.new(1, -32, 0, 52)
				bl.FontFace = Font.new(assets.interFont, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				bl.TextSize = 13
				bl.TextColor3 = Color3.fromRGB(228, 228, 234)
				bl.TextXAlignment = Enum.TextXAlignment.Left
				bl.TextYAlignment = Enum.TextYAlignment.Top
				bl.TextWrapped = true
				bl.Text = "ต้องการรีเซ็ตการตั้งค่าและ Macro ทั้งหมดกลับเป็นค่าเริ่มต้นหรือไม่?"
				bl.ZIndex = 2002
				bl.Parent = card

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
				local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(0, 8); cbc.Parent = cancelBtn

				local okBtn = Instance.new("TextButton")
				okBtn.Size = UDim2.new(0.5, -20, 0, 34)
				okBtn.Position = UDim2.new(0.5, 4, 1, -48)
				okBtn.BackgroundColor3 = Color3.fromRGB(220, 38, 38)
				okBtn.BorderSizePixel = 0
				okBtn.FontFace = Font.new(assets.interFont, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
				okBtn.TextSize = 13
				okBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				okBtn.Text = "ยืนยันรีเซ็ต"
				okBtn.ZIndex = 2002
				okBtn.Parent = card
				local obc = Instance.new("UICorner"); obc.CornerRadius = UDim.new(0, 8); obc.Parent = okBtn

				local function closeOv()
					if ov and ov.Parent then pcall(function() ov:Destroy() end) end
				end
				ov.Activated:Connect(UIThread.callback(closeOv))
				cancelBtn.Activated:Connect(UIThread.callback(closeOv))
				okBtn.Activated:Connect(UIThread.callback(function()
					closeOv()
					local ok, msg = false, "ไม่พบ ConfigStore.ResetToDefaults"
					if ConfigStore and type(ConfigStore.ResetToDefaults) == "function" then
						ok, msg = ConfigStore.ResetToDefaults()
					end
					if Window and type(Window.Notify) == "function" then
						pcall(Window.Notify, Window, {
							Title = ok and "รีเซ็ต Config สำเร็จ" or "รีเซ็ต Config ล้มเหลว",
							Description = tostring(msg),
							Lifetime = 6,
						})
					end
				end))
			end,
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
