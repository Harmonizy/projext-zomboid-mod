--[[
    HARMONIE - Car for Crash: admin tests for every tab of the vehicle window
    (owner, 2026-11-12, 1.0.0: "ในทุกหน้าต่างและแท็บให้มีปุ่มที่แอดมินสามารถกด
    เพื่อทดสอบอะไรต่างๆได้"). The hub's flask button (000_HARMONIE_AdminTest)
    sits left of the header buttons. Vehicle changes run on the server
    (svu_repair / svu_wear ops) on the vehicle the window shows.
]]--

local AT = HARMONIE_AdminTest
if not AT then print("[HARMONIE_SVU3][AdminTests] no HARMONIE_AdminTest -- no admin tests"); return end

local function log(fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    print("[HARMONIE_SVU3][AdminTests] " .. (ok and s or tostring(fmt)))
end
local function vehicleById(id)
    if id == nil or not getVehicleById then return nil end
    local ok, v = pcall(getVehicleById, tonumber(id))
    return ok and v or nil
end

-- every part of the vehicle to a condition (100 = repaired)
local function setParts(v, cond)
    local n = 0
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if part and part.setCondition then
            pcall(function() part:setCondition(cond) end)
            if v.transmitPartCondition then pcall(function() v:transmitPartCondition(part) end) end
            n = n + 1
        end
    end
    return n
end

AT.serverOp("svu_repair", function(player, args)
    local v = vehicleById(args.vid)
    if not v then log("repair: vehicle %s not found", tostring(args.vid)); return end
    local n
    if v.repair then pcall(function() v:repair() end); n = "all (vehicle:repair)" else n = setParts(v, 100) end
    log("vehicle %s repaired: %s parts", tostring(args.vid), tostring(n))
end)
AT.serverOp("svu_wear", function(player, args)
    local v = vehicleById(args.vid)
    if not v then log("wear: vehicle %s not found", tostring(args.vid)); return end
    log("vehicle %s: %d parts set to 30%% condition", tostring(args.vid), setParts(v, 30))
end)

local function T(id, en, run) return { key = "IGUI_HSVU_Test_" .. id, fallback = en, run = run } end
local function vid(ctx, p)
    local v = ctx and ctx.vehicle
    if not v then p:Say(AT.T("IGUI_HSVU_Test_NoVehicle", "Stand next to a vehicle first.")); return nil end
    return v:getId()
end

AT.register("svu", "*", {
    T("Skills", "Mechanics, Metalworking and Electrical to 10", function(p)
        AT.skill(p, "Mechanics", 10); AT.skill(p, "MetalWelding", 10); AT.skill(p, "Electricity", 10)
    end),
    T("Tools", "Give mechanic and welding tools", function(p)
        AT.give(p, { { "Base.Wrench", 1 }, { "Base.Screwdriver", 1 }, { "Base.LugWrench", 1 }, { "Base.Jack", 1 },
            { "Base.BlowTorch", 1 }, { "Base.WeldingMask", 1 }, { "Base.WeldingRods", 5 }, { "Base.SheetMetal", 6 } })
    end),
})
AT.register("svu", "vehicle", {
    T("Repair", "Repair this vehicle completely", function(p, ctx) local id = vid(ctx, p); if id then AT.send(p, "svu_repair", { vid = id }) end end),
    T("Wear", "Wear every part of this vehicle to 30%", function(p, ctx) local id = vid(ctx, p); if id then AT.send(p, "svu_wear", { vid = id }) end end),
})
-- 2.0: craft / install tabs
local function kitMats(win)
    local D = HCFC
    local r = win and win.craftSel and D and D.RECIPE[win.craftSel]
    if not r then return nil end
    local list = {}
    for _, m in ipairs(r.mats) do list[#list + 1] = { D.matType(nil, m), 2 } end
    local ore = D.oreFor(r.tier)
    if ore then list[#list + 1] = { ore.item, ore.qty } end
    return list, r
end
AT.register("svu", "craft", {
    T("CraftSkills", "Metalworking, Mechanics 5, Electrical, Glassmaking 2", function(p)
        AT.skill(p, "MetalWelding", 5); AT.skill(p, "Mechanics", 5); AT.skill(p, "Electricity", 2); AT.skill(p, "Glassmaking", 2)
    end),
    T("CraftTools", "Give every crafting tool", function(p)
        AT.give(p, { { "Base.BlowTorch", 1 }, { "Base.WeldingMask", 1 }, { "Base.Wrench", 1 }, { "Base.Ratchet", 1 },
            { "Base.BallPeenHammer", 1 }, { "Base.PipeWrench", 1 }, { "Base.Screwdriver", 1 }, { "Base.Paintbrush", 1 } })
    end),
    T("CraftMats", "Give the materials of the chosen kit (x2)", function(p, ctx)
        local list, r = kitMats(ctx and ctx.win)
        if not list then p:Say(AT.T("IGUI_HSVU_Test_PickKit", "Pick a kit first.")); return end
        AT.give(p, list)
        log("gave the materials of %s", r.id)
    end),
    T("CraftKit", "Give the chosen kit (normal and rusted)", function(p, ctx)
        local D = HCFC
        local r = ctx and ctx.win and ctx.win.craftSel and D and D.RECIPE[ctx.win.craftSel]
        if not r then p:Say(AT.T("IGUI_HSVU_Test_PickKit", "Pick a kit first.")); return end
        local list = { { D.resultOf(r, true), 1 } }
        if r.rustable then list[#list + 1] = { D.resultOf(r, false), 1 } end
        AT.give(p, list)
    end),
})
AT.register("svu", "install", {
    T("InstallKits", "Give one tier V kit of every group + a wrench", function(p)
        local D = HCFC
        if not D then return end
        local list = { { "Base.Wrench", 1 } }
        for _, id in ipairs({ "Armor_T5", "Bullbar_T5", "Engine_T5", "Chain_T5", "Rack_T5", "RackLight_T5" }) do list[#list + 1] = { D.fullType(id), 1 } end
        AT.give(p, list)
    end),
    T("Repair", "Repair this vehicle completely", function(p, ctx)
        local v = ctx and ctx.win and ctx.win.installCar
        if not v then p:Say(AT.T("IGUI_HSVU_Test_NoVehicle", "Stand next to a vehicle first.")); return end
        AT.send(p, "svu_repair", { vid = v:getId() })
    end),
})
AT.register("svu", "guide", {})

local function install()
    if not (HSVUWindow and AT.decorate) then return end
    AT.decorate(HSVUWindow, {
        mod = "svu",
        tab = function(win) return win.tab or "vehicle" end,
        ctx = function(win) return { vehicle = win.vehicle, win = win } end,
        rect = function(win)
            local list = win:headerButtons()
            local last = list[#list]
            return last.x - last.w - 6, last.y, last.w
        end,
    })
end
if Events and Events.OnGameStart then Events.OnGameStart.Add(install) end
