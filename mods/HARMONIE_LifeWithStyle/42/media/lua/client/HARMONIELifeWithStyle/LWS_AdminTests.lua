--[[
    HARMONIE - Life With Style: admin tests for every tab of the fashion and
    gacha window (owner, 2026-11-12, 1.0.0: "ในทุกหน้าต่างและแท็บให้มีปุ่มที่
    แอดมินสามารถกดเพื่อทดสอบอะไรต่างๆได้"). The hub's flask button
    (000_HARMONIE_AdminTest) sits left of the header buttons. Pieces and gacha
    items go through LWS's own server commands (AdminGrant / AdminGachaGrant),
    which check the admin again; take things back in the Give tab.
]]--

local AT = HARMONIE_AdminTest
if not AT then print("[HARMONIE_LWS][AdminTests] no HARMONIE_AdminTest -- no admin tests"); return end

local function T(id, en, run) return { key = "IGUI_LWS_Test_" .. id, fallback = en, run = run } end
local function C() return LWS and LWS.Client end
local function me(p) return LWS and LWS.ownerKey and LWS.ownerKey(p) end

local function giveSet(p)
    local key = me(p)
    if not key or not C() then return end
    -- 1.5.2: one command; the server gives every catalog piece you lack
    C().send("AdminGrantAll", { owner = key })
    LWS.log("AdminTests", "test: every missing fashion piece asked for")
end
local function giveGacha(p, n, missing)
    local key = me(p)
    if not key or not C() then return end
    C().send("AdminGachaGrantAll", { owner = key, n = n or 1, missing = missing == true })
    LWS.log("AdminTests", "test: %d of every%s gacha item asked for", n or 1, missing and " missing" or "")
end

-- 1.5.2 (owner): remove every fashion piece of your own (asks first)
local function clearMine(p)
    local key = me(p)
    if key and C() and C().askClear then C().askClear(p, key, LWS.name(p)) end
end

AT.register("lws", "*", {
    T("Give", "Open the Give tab", function(p) if LWSWindow and LWSWindow.open then LWSWindow.open(p, "admin") end end),
    T("ClearMine", "Remove every fashion piece in your wardrobe", clearMine),
})
AT.register("lws", "dress", {
    T("Set", "Give yourself every fashion piece you do not have yet", giveSet),
})
AT.register("lws", "collection", {
    T("Set", "Give yourself every fashion piece you do not have yet", giveSet),
})
AT.register("lws", "gacha", {
    T("Gacha1", "Give yourself one of every gacha item you do not have", function(p) giveGacha(p, 1, true) end),
    T("Gacha5", "Give yourself five of every gacha item", function(p) giveGacha(p, 5) end),
})
AT.register("lws", "trade", {
    T("Set", "Give yourself every fashion piece you do not have yet (to trade)", giveSet),
    T("Gacha1", "Give yourself one of every gacha item you do not have", function(p) giveGacha(p, 1, true) end),
})
AT.register("lws", "guide", {})
AT.register("lws", "admin", {})

local function install()
    if not (LWSWindowPanel and AT.decorate) then return end
    AT.decorate(LWSWindowPanel, {
        mod = "lws",
        tab = function(win) return win.tab or "dress" end,
        rect = function(win)
            local list = win:headerButtons()
            local last = list[#list]
            return last.x - last.w - 6, last.y, last.w
        end,
    })
end
if Events and Events.OnGameStart then Events.OnGameStart.Add(install) end
