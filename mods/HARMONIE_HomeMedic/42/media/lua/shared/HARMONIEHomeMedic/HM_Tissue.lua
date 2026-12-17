--[[
    HARMONIE - How to Survive : a tissue carried anywhere covers coughs and
    sneezes (HTS 1.3.19, owner 2026-12-17: "a tissue in the inventory stops
    the coughing and sneezing instead of holding it; 1 tissue per 1 hour, a
    moodle while it is used").

    HM_Tissue.cover(player, why) -- on the authority side (SP / MP server),
    called by EHR's TriggerCough / TriggerSneeze and the common cold's game
    cough: while a tissue period runs it answers true; else it takes ONE use
    of a tissue (any item with the game's MUFFLE_SNEEZE tag -- Tissue, Toilet
    Paper...) from anywhere in the inventory, bags included, and starts a
    period of sandbox HomeMedic.TissueMinutes REAL minutes (60; 0 = off: only
    a tissue held in a hand, as in the game). Covered coughs / sneezes make
    no noise for zombies; the player hears a muffled one. The owner's game is
    told ("HM_Tissue" / "on" {leftMs}) for the moodle (HM_Moodles HM_Tissue).
]]--

HM_Tissue = HM_Tissue or {}
local T = HM_Tissue
T.NET = "HM_Tissue"
T.clientUntil = T.clientUntil or {}   -- client: player num -> local ms

local function now() return getTimestampMs and getTimestampMs() or 0 end
local function log(fmt, ...) if HMLog then HMLog("Tissue", fmt, ...) else print("[HARMONIE_HM][Tissue] " .. string.format(fmt, ...)) end end
local function name(p) return HMLogName and HMLogName(p) or "?" end

function T.minutes()
    local t = SandboxVars and SandboxVars.HomeMedic
    local v = t and tonumber(t.TissueMinutes)
    if v == nil or v ~= v then v = 60 end
    return math.max(0, math.min(600, v))
end

local muffleTag
local function tag()
    if muffleTag ~= nil then return muffleTag end
    muffleTag = false
    if ItemTag and ItemTag.MUFFLE_SNEEZE then muffleTag = ItemTag.MUFFLE_SNEEZE
    elseif ItemTag and ItemTag.get and ResourceLocation and ResourceLocation.of then
        pcall(function() muffleTag = ItemTag.get(ResourceLocation.of("base:mufflesneeze")) or false end)
    end
    return muffleTag
end
T.TYPES = { ["Base.Tissue"] = true, ["Base.ToiletPaper"] = true, ["Base.PaperNapkins"] = true }

function T.isTissue(item)
    if not item then return false end
    local ok, yes = pcall(function()
        local tg = tag()
        if tg and item.hasTag and item:hasTag(tg) then return true end
        return T.TYPES[item:getFullType()] == true
    end)
    if not ok or not yes then return false end
    if item.getCurrentUses then
        local okU, u = pcall(function() return item:getCurrentUses() end)
        if okU and tonumber(u) and tonumber(u) <= 0 then return false end
    end
    return true
end

-- the first tissue in the inventory, bags included (3 deep)
function T.find(player)
    local inv = player and player.getInventory and player:getInventory()
    if not inv then return nil end
    local function walk(c, depth)
        local items = c:getItems()
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if T.isTissue(it) then return it end
        end
        if depth >= 3 then return nil end
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            local okC, sub = pcall(function() return instanceof(it, "InventoryContainer") and it:getInventory() or nil end)
            if okC and sub then
                local f = walk(sub, depth + 1)
                if f then return f end
            end
        end
        return nil
    end
    local ok, f = pcall(walk, inv, 0)
    return ok and f or nil
end

function T.active(player)
    local md = player and player.getModData and player:getModData()
    return md and (tonumber(md.HM_TissueUntil) or 0) > now()
end

local function useOne(item)
    if item.UseAndSync then
        if pcall(function() item:UseAndSync() end) then return true end
    end
    if item.Use then
        if pcall(function() item:Use() end) then return true end
    end
    -- not a drainable: the item goes
    local ok = pcall(function()
        local c = item:getContainer()
        c:DoRemoveItem(item)
        if isServer and isServer() and sendRemoveItemFromContainer then sendRemoveItemFromContainer(c, item) end
    end)
    return ok
end

function T.tell(player, leftMs)
    if isServer and isServer() and sendServerCommand then
        pcall(sendServerCommand, player, T.NET, "on", { leftMs = leftMs })
    elseif not (isClient and isClient()) then
        local okN, n = pcall(function() return player:getPlayerNum() end)
        T.clientUntil[okN and n or 0] = now() + leftMs
    end
end

-- true = this cough / sneeze is covered by a tissue
function T.cover(player, why)
    if not player or (isClient and isClient()) then return false end
    if T.active(player) then return true end
    local mins = T.minutes()
    if mins <= 0 then return false end
    local item = T.find(player)
    if not item then
        if HMLogOnce then HMLogOnce("tissue:none:" .. name(player), "Tissue", "%s coughs / sneezes with no tissue carried (logged once)", name(player)) end
        return false
    end
    local ft = item:getFullType()
    if not useOne(item) then
        log("%s: using %s FAILED -- not covered", name(player), tostring(ft))
        return false
    end
    local ms = math.floor(mins * 60000)
    player:getModData().HM_TissueUntil = now() + ms
    log("%s: a %s covers coughs and sneezes for %d real minutes (%s)", name(player), tostring(ft), mins, tostring(why))
    T.tell(player, ms)
    return true
end

-- client: what the server said
if Events and Events.OnServerCommand then
    Events.OnServerCommand.Add(function(module, command, args)
        if module ~= T.NET or command ~= "on" or type(args) ~= "table" then return end
        T.clientUntil[0] = now() + (tonumber(args.leftMs) or 0)
    end)
end

-- ms left for the moodle (client / SP)
function T.leftMs(playerNum)
    local u = T.clientUntil[playerNum or 0]
    if not u then
        local p = getSpecificPlayer and getSpecificPlayer(playerNum or 0)
        local md = p and p:getModData()
        u = md and tonumber(md.HM_TissueUntil)
    end
    return math.max(0, (u or 0) - now())
end

return T
