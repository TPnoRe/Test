gg.alert[[]]

local menu_state = "main"

--Module Zone
local ShnMap = "11001~20008;100;0~255::9"
local ShnMapNG = "11001;0;0~255::9"
local ShnMapNG2 = 11001
local RefMap = "11001~20008"
local offsetMap = 0x2C
local offsetX = -4
local offsetY = -12
local offsetNextMap = 0xCC
local offsetAutoSkip = 0xC
--Body Zone
local ShnBody = "3;1;1~9999999;1~999999999;-1::21"
local RefBody = 3
local offsetRun = 0x24
local Atkspeed1 = 0x2C
local Atkspeed2 = 0x3C
local DelayItems = 0x60
local DelaySkills = 0x74
local WallH = 0x58
--NPC Zone
local ShnNPC = "128;1;5;6:17"
local RefNPC = 6
--Map
local hasRun = false
local hasRun1 = false
local loopSauro = false

local NextMap = 16842753

function Admin(address,flags,freeze,name,value)
    set = {}
    set[1] = {
		address = address,
		flags = flags,
		value = value,
		freeze = freeze,
		name = name
	}
    gg.setValues(set)
end

function Admin1(address, flags, freeze, name, value, freezeType, freezeFrom, freezeTo)
    set = {}
	set[1] = {
        address = address,
        flags = flags,
        value = value,
        freeze = freeze,
        name = name,
        freezeType = freezeType,
        freezeFrom = freezeFrom,
        freezeTo = freezeTo
    }
    gg.setValues(set)
	gg.addListItems(set)
end

function GetMapNum(address,name)
    O = {}
    O[1] = {
		address = address,
		flags = 4,
		name = name,
		value = value
	}	
    gg.addListItems(O)
end

function GetMapNumXY(address,name,value)
    O = {}
    O[1] = {
		address = address,
		flags = 4,
		name = name,
		value = value
	}
    gg.addListItems(O)
end

function GetLis() GL = gg.getListItems() gg.toast[[CheckGetLis]] end
function warp(map,x,y)
	Admin(GetMap[1].address + offsetMap,4,false,"Map",map)  gg.addListItems(set)
	Admin(GetMap[1].address + offsetX,4,false,"offsetX",x) 
	Admin(GetMap[1].address + offsetY,4,false,"offsetY",y) 
	Admin(GetMap[1].address + offsetNextMap,4,false,"NextMap",NextMap) 
end

function warp256(map,y,x)
	Admin(GetMap[1].address + offsetMap,4,false,"Map",map)  gg.addListItems(set)
	Admin(GetMap[1].address + offsetX,4,false,"offsetX",x*256) 
	Admin(GetMap[1].address + offsetY,4,false,"offsetY",y*256) 
	Admin(GetMap[1].address + offsetNextMap,4,false,"NextMap",NextMap) 
end

function runOnce()
    if not hasRun then
        gg.clearResults()
        gg.setVisible(false)
        gg.searchNumber(ShnMap, gg.TYPE_DWORD)
        gg.refineNumber(RefMap, gg.TYPE_DWORD)
        gg.setVisible(false)
        GetMap = gg.getResults(2)
        if GetMap ~= 11001 and GetMap ~= 20008 then
            gg.clearResults()
            gg.setVisible(false)
            gg.searchNumber(ShnMapNG, gg.TYPE_DWORD)
            gg.refineNumber(RefMap, gg.TYPE_DWORD)
            gg.setVisible(false)
            GetMap = gg.getResults(2)
            gg.clearResults()
        end
        if GetMap ~= 11001 and GetMap ~= 20008 then
            gg.clearResults()
            gg.setVisible(false)
            gg.searchNumber(ShnMapNG2, gg.TYPE_DWORD)
            gg.refineNumber(RefMap, gg.TYPE_DWORD)
            gg.setVisible(false)
            GetMap = gg.getResults(2)
            gg.clearResults()
        end
        hasRun = true
    end
end

function Sh() 
	 if hasRun1 then
		 return 
	 end
	 gg.clearResults()
	 gg.setVisible(false)
	 gg.searchNumber(ShnBody, gg.TYPE_DWORD)   
	 gg.refineNumber(RefBody, gg.TYPE_DWORD)   
	 gg.setVisible(false)
	 GetBody = gg.getResults(1)  
	 gg.clearResults()
	 hasRun1 = true 
end

--menu zone
function main()
	menu_state = "main"
    ga = gg.choice({
    "นาวาวาป",--1
    "นาวาบอส",--2
    "พื้นฐาน",--3
    "ข้ามอัตโนมัติ",--4
    "วนบอส",--5
    "เช็คเลขแมพ",
    "ออก", --6
    },nil,[[KaChini
    ]])
    if ga == nil then return end
    if ga== 1 then runOnce() warp(80000,14848,20480) end
    if ga== 2 then runOnce() warp(80010,14848,20480)  end
    if ga== 3 then menubasic() end
    if ga== 4 then runOnce() Admin(GetMap[1].address + offsetAutoSkip,4,true,nil,128) gg.addListItems(set) end
    if ga== 5 then menuboss() end
    if ga== 6 then runOnce() CheckMap() end
    if ga== 7 then os.exit() end
end

function menubasic()
	menu_state = "menubasic"
    local sub = gg.choice({
        "all",   --1
        "ทะลุ",     --3
        "กลับเมนูหลัก", --5
		
    }, nil, "เลือกฟังก์ชันที่ต้องการ")

    if sub == nil then return end
    if sub == 1 then
        all()
    elseif sub == 2 then
        NoClip()
    elseif sub == 3 then
        main()
    end
end

function menuboss()
	menu_state = "menuboss"
    local sub = gg.choice({
        "loop[On]",   --1
        "loop[Off]", --2
        "กลับเมนูหลัก", --5
		
    }, nil, "เลือกฟังก์ชันที่ต้องการ")

    if sub == nil then return end
    if sub == 1 then
        all() runOnce() loopSauro()
    elseif sub == 2 then
        runOnce() stoploopSauro()
    elseif sub == 3 then
        main()
    end
end

function CheckMap()
	gg.clearList(Map)
	GetMapNum(GetMap[1].address + 0x28,"Map")
	GetMapNumXY(GetMap[1].address + offsetX,"X")
	GetMapNumXY(GetMap[1].address + offsetY,"Y")
    local mapValue, xValue, yValue
    H = gg.getListItems()
	
    for i, v in ipairs(H) do
        if v.name == "Map" then
            mapValue = v.value
        elseif v.name == "X" then
            xValue = v.value / 256
        elseif v.name == "Y" then
            yValue = v.value / 256
        end
    end
    gg.clearList(Map)
    if mapValue and xValue and yValue then
        gg.alert("Map: "..mapValue.."  X: "..xValue.."  Y: "..yValue)
    else
        gg.alert("ไม่สามารถอ่านค่า Map หรือพิกัดได้")
    end
end

function all()
	Sh()
	Admin1(GetBody[1].address + offsetRun, 16, true, "SpeedHack", 5, nil, nil, nil)

	-- ตัวอย่างเรียกใช้งานแทน FastAttack()
	Admin1(GetBody[1].address + Atkspeed1, 4, true, "Atkspeed1", 0, nil, nil, nil)
	Admin1(GetBody[1].address - Atkspeed2, 4, true, "Atkspeed2", 0, gg.FREEZE_IN_RANGE, '-100', '100')

	-- ตัวอย่างเรียกใช้งานแทน DelayModifier()
	Admin1(GetBody[1].address - DelayItems, 4, true, "DelayItems", 0, nil, nil, nil)
	Admin1(GetBody[1].address - DelaySkills, 4, true, "DelaySkills", 0, nil, nil, nil)
	gg.toast("All[Speed,AtkSpeed,Delay] On") 
end

function NoClip()
	Sh()
	-- NoClip / WallHack
	Admin1(GetBody[1].address + WallH, 4, true, "WallHack", 2, nil, nil, nil)
	gg.toast("WallHack On") 
end

function checkAndWarp(targetMapId, x, y)
    -- อ่านค่าจาก address แรก
    GetMapNum(GetMap[1].address + 0x28, "Map1")

    -- อ่านค่าจาก address ที่สอง (offsetMap)
    GetMapNum(GetMap[1].address + offsetMap, "Map")

    local currentMap1, currentMap2

    local list = gg.getListItems()
    for _, v in ipairs(list) do
        if v.name == "Map1" then
            currentMap1 = tonumber(v.value)
        elseif v.name == "Map" then
            currentMap2 = tonumber(v.value)
        end
    end
	
	local currentMap = currentMap2 or currentMap1
	
    -- เช็ค Map1 ก่อน
    if currentMap1 == nil or currentMap1 == 0 then
        gg.toast("ไม่สามารถอ่านค่า Map ได้")
		return false
	elseif currentMap == targetMapId then
        gg.toast("Map อยู่ในแมพ " .. targetMapId .. " แล้ว")
		return true
	else
        gg.toast(string.format("Map: วาร์ปจาก Map %d ไป %d", currentMap1, targetMapId))
        warp256(targetMapId, x, y)
        gg.sleep(4000)
		return true
    end
	
end

function waitUntilMap(targetMapId, x, y)
    while true do
        local success = checkAndWarp(targetMapId, x, y)
        if success then
            break
        end
        -- ถ้ายังไม่อ่านแมพได้ รอ 1 วิ แล้วลองใหม่
        gg.sleep(1000)
    end
end

function loopSauro()
	Admin(GetMap[1].address + offsetAutoSkip,4,true,nil,128) gg.addListItems(set)
	waitUntilMap(5300, 77, 100)
	gg.clearResults() gg.setVisible(false)
	gg.searchNumber(ShnNPC , gg.TYPE_DWORD)
	gg.refineNumber(RefNPC, gg.TYPE_DWORD)
	GetNPC = gg.getResults(1)
	Admin(GetNPC[1].address + 0,4,true,nil,6) gg.addListItems(set)
	waitUntilMap(5462,49,67)
	gg.sleep(1000)
	gg.toast('RR')
	Admin1(GetMap[1].address + offsetMap, 4, true, "Map", 5462, gg.FREEZE_IN_RANGE, 5462, 5492)
	
	loopSauro = true
end

function stoploopSauro()
	if loopSauro then
		Admin1(GetMap[1].address + offsetMap, 4, false, "Map", 5300, gg.FREEZE_IN_RANGE, 5462, 5492)
		Admin(GetNPC[1].address + 0,4,false,nil,6) gg.addListItems(set)
		gg.clearResults() gg.setVisible(false)
		waitUntilMap(5300, 77, 100)	
	end
end
  
while true do
    if gg.isVisible(true) then
        gg.setVisible(false)
        if menu_state == nil then
            menu_state = "main"
        end
        if menu_state == "menubasic" then
            menubasic()
        elseif menu_state == "menuboss" then
            menuboss()
        elseif menu_state == "main" then
            main()
        else
            gg.alert("ไม่พบเมนู: " .. tostring(menu_state))
        end
    end
    gg.sleep(100)  -- ลดภาระ CPU
end

