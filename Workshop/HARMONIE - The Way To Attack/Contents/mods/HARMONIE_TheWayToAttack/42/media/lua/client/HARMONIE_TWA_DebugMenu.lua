--============================================================================
-- HARMONIE_TheWayToAttack 1.8.19 -- right-click a weapon of this mod (admins
-- / -debug, sandbox AllowWeaponDebug): "TWA debug (admin)" > edit every stat
-- (the existing window), grade, quality, make it a crafted weapon, a test
-- gem into any socket at any state, fill / empty the sockets, repair, reset.
-- Operations: shared/HARMONIE_TWA_DebugOps.lua (server-checked in MP).
--============================================================================

require "HARMONIE_TWA_DebugOps"
local D = TWADebugOps

local function typeName(ft)
    local sm = ScriptManager and ScriptManager.instance
    local sc = sm and sm:getItem(ft)
    return sc and sc:getDisplayName() or ft
end

local function build(player, context, item)
    local root = context:addOption(getText("ContextMenu_TWA_Debug"), nil, nil)
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(root, sub)
    local function op(args) return function() D.request(player, item, args) end end
    sub:addOption(getText("ContextMenu_TWA_Debug_Stats"), nil, function()
        if TWAWeaponDebugWindow and TWAWeaponDebugWindow.open then TWAWeaponDebugWindow.open(player, item) end
    end)
    local md = item:getModData()
    local G = TWAGemSocket
    if not md.TWA_Grade then
        sub:addOption(getText("ContextMenu_TWA_Debug_Craft"), nil, op({ op = "craft" }))
    end
    -- grade
    local gOpt = sub:addOption(getText("ContextMenu_TWA_Debug_Grade", tostring(md.TWA_Grade or "-")), nil, nil)
    local gSub = ISContextMenu:getNew(sub); sub:addSubMenu(gOpt, gSub)
    for _, g in ipairs(D.GRADES) do gSub:addOption(g, nil, op({ op = "grade", g = g })) end
    -- quality
    local qOpt = sub:addOption(getText("ContextMenu_TWA_Debug_Quality", md.TWA_Quality and getText(TWACraftState.WORD_KEY[md.TWA_Quality] or md.TWA_Quality) or "-"), nil, nil)
    local qSub = ISContextMenu:getNew(sub); sub:addSubMenu(qOpt, qSub)
    for _, w in ipairs(D.WORDS) do qSub:addOption(getText(TWACraftState.WORD_KEY[w] or w), nil, op({ op = "quality", w = w })) end
    -- test gems
    if G and G.canUse(item) then
        local tOpt = sub:addOption(getText("ContextMenu_TWA_Debug_Gem"), nil, nil)
        local tSub = ISContextMenu:getNew(sub); sub:addSubMenu(tOpt, tSub)
        local keys = {}
        for i = 1, G.slotCount(item) do keys[#keys + 1] = tostring(i) end
        if G.hasSpecial(item) then keys[#keys + 1] = "sp" end
        for _, key in ipairs(keys) do
            local cur = G.gemIn(item, key)
            local label = getText(key == "sp" and "ContextMenu_TWA_Debug_SocketSp" or "ContextMenu_TWA_Debug_Socket", key, cur and typeName(cur) or "-")
            local kOpt = tSub:addOption(label, nil, nil)
            local kSub = ISContextMenu:getNew(tSub); tSub:addSubMenu(kOpt, kSub)
            for _, t in ipairs(D.gemTypes()) do
                local gOpt2 = kSub:addOption(typeName(t), nil, nil)
                local sSub = ISContextMenu:getNew(kSub); kSub:addSubMenu(gOpt2, sSub)
                for _, st in ipairs(TWACraftState.GEM_STATES) do
                    sSub:addOption(getText("IGUI_TWA_GemState_" .. st), nil, op({ op = "gem", key = key, t = t, st = st }))
                end
            end
        end
        sub:addOption(getText("ContextMenu_TWA_Debug_FillPure"), nil, op({ op = "fillPure" }))
        sub:addOption(getText("ContextMenu_TWA_Debug_ClearGems"), nil, op({ op = "clearGems" }))
    end
    sub:addOption(getText("ContextMenu_TWA_Debug_Repair"), nil, op({ op = "repair" }))
    sub:addOption(getText("ContextMenu_TWA_Debug_Reset"), nil, function() TWAWeaponDebug.request(player, item, {}, true) end)
    root.twaDebug = true
end

if Events and Events.OnFillInventoryObjectContextMenu then
    Events.OnFillInventoryObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(function(playerNum, context, items)
        local player = getSpecificPlayer(playerNum)
        if not player or not TWAWeaponDebug or not TWAWeaponDebug.isAllowed(player) then return end
        local list = items or {}
        local first = list[1]
        local item = first and ((type(first) == "table" and first.items and first.items[1]) or first)
        if not item or not D.isOurWeapon(item) then return end
        local ok, err = pcall(build, player, context, item)
        if not ok then TWALogOnce("debugmenu", "Debug", "debug right-click failed: %s", tostring(err)) end
    end, "debug"))
end
