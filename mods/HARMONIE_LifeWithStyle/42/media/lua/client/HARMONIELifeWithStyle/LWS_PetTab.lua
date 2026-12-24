--============================================================================
-- HARMONIE - Life With Style -- the Pets tab (client)
--
-- 1.5.5 (owner 2026-12-09: "a Pets tab next to Dress to look after the pets
-- -- cute; actions, and the stats of the pet I have out"):
--   left   my pets (the pieces of the pet slot): click one to bring it out,
--          click the one out to put it away
--   right  the pet out: a big picture, its name / kind / what it is doing,
--          stat bars (food, growing up for a foal, time until hungry), the
--          actions as round picture buttons (follow, stay, come, speak, stroke,
--          feed, ride / get off for a horse, grow up for a foal, put away) and
--          the food I carry for it (click one to give that one)
-- Every action calls what the pet right-click menu calls (LWS_PetMenu /
-- LWS_HorseClient / LWS.Client), so the server rules are the same.
-- Pictures: tools/gen_lws_art.py pets_art (tab_pets.png, pet_<action>.png).
--============================================================================

require "HARMONIELifeWithStyle/LWS_Core"
require "HARMONIELifeWithStyle/LWS_Client"
require "HARMONIELifeWithStyle/LWS_Window"

local H = LWSWindow
local Win = LWSWindowPanel
local C = LWS.Client
local T = LWS.T
local function log(...) LWS.log("PetTab", ...) end

local U = H.U
local text, fit, wrap, tw, fh, lineH, inside = U.text, U.fit, U.wrap, U.tw, U.fh, U.lineH, U.inside
local UI_DIR = "media/textures/HARMONIE_LWS/"

-- soft colours for the cute look (the window stays white / gold)
H.PET_C = {
    pink = { 0.94, 0.63, 0.67 }, pinkSoft = { 0.995, 0.94, 0.945 },
    peach = { 0.97, 0.77, 0.59 }, mint = { 0.51, 0.78, 0.63 }, sky = { 0.55, 0.75, 0.90 },
    barBack = { 0.95, 0.92, 0.90 },
}

local function myPetEntry()
    return C.wornIn and C.wornIn("pet") or nil
end

local function kindOf(pet, e)
    local k = pet and pet.kind
    if not k and e and LWS.PIECE[e.p] and LWS.PIECE[e.p].pet then k = LWS.PIECE[e.p].pet.kind end
    return k
end

-- in-game hours from full to empty for this pet now (the server's rule,
-- LWS_Pets P.hungerTick; read from the sandbox so the bar can say "about")
local function hoursFull(pet, ridden)
    local sv = SandboxVars and SandboxVars.LifeWithStyle or {}
    if pet.kind == "foal" then return math.max(1, tonumber(sv.FoalHungerHours) or 24) end
    -- 1.5.13: a grown horse empties with time, ridden or not
    if pet.kind == "horse" then return math.max(1, tonumber(sv.HorseHungerHours) or 72) end
    local h = math.max(1, tonumber(sv.PetHungerHours) or 360)
    if h == 72 then h = 360 end   -- the server treats the old default as 5x slower
    return h
end

local function isHorseKind(k) return k == "horse" or k == "foal" end

-- a cute round picture button; registered like Win:button
function Win:petButton(id, icon, label, x, y, w, h, enabled, on, tip)
    local c, pc = H.C, H.PET_C
    local mx, my = self:getMouseX(), self:getMouseY()
    local r = { id = id, x = x, y = y, w = w, h = h, enabled = enabled ~= false }
    local over = inside(r, mx, my) and r.enabled
    local bg = on and pc.pinkSoft or (over and c.hover or c.card)
    self:drawRect(x, y, w, h, 1, bg[1], bg[2], bg[3])
    local bd = on and pc.pink or (over and c.accent or c.borderDim)
    self:drawRectBorder(x, y, w, h, 1, bd[1], bd[2], bd[3])
    local sf = H.small()
    local isz = math.max(20, math.min(40, h - lineH(sf) - 12))
    local tex = U.texture(UI_DIR .. "pet_" .. icon .. ".png")
    if tex then self:drawTextureScaled(tex, x + math.floor((w - isz) / 2), y + 5, isz, isz, r.enabled and 1 or 0.35, 1, 1, 1) end
    local l = fit(label, w - 6, sf)
    text(self, l, x + math.floor((w - tw(sf, l)) / 2), y + 5 + isz + 3, r.enabled and c.text or c.textDim, r.enabled and 1 or 0.6, sf)
    if over and tip then self.hoverTip = { text = tip, x = x + 10, y = y + h + 4 } end
    if not r.enabled and inside(r, mx, my) and tip then self.hoverTip = { text = tip, x = x + 10, y = y + h + 4 } end
    self.buttons[#self.buttons + 1] = r
    return r
end

-- a rounded stat bar with a label and a value
function Win:petBar(x, y, w, label, frac, col, value)
    local c, pc = H.C, H.PET_C
    local sf = H.small()
    text(self, fit(label, w - 80, sf), x, y, c.text, 1, sf)
    if value then text(self, value, x + w - tw(sf, value), y, c.textDim, 1, sf) end
    local by, bh = y + lineH(sf) + 2, 12
    self:drawRect(x, by, w, bh, 1, pc.barBack[1], pc.barBack[2], pc.barBack[3])
    frac = math.max(0, math.min(1, tonumber(frac) or 0))
    if frac > 0 then
        self:drawRect(x + 1, by + 1, math.max(2, math.floor((w - 2) * frac)), bh - 2, 1, col[1], col[2], col[3])
        -- a soft shine on top
        self:drawRect(x + 2, by + 2, math.max(1, math.floor((w - 4) * frac)), 3, 0.35, 1, 1, 1)
    end
    self:drawRectBorder(x, by, w, bh, 1, c.borderDim[1], c.borderDim[2], c.borderDim[3])
    return lineH(sf) + 2 + bh + 8
end

-- what the horse buttons can do now: "ride" / "off" / nil, enabled, why
local function rideInfo(player, animal)
    local HC = LWS.HorseClient
    if not (HC and HC.module and animal and LWS.isHorseAnimal and LWS.isHorseAnimal(animal)) then return nil end
    local Mounting, MU = HC.module("HorseMod/Mounting"), HC.module("HorseMod/mounting/MountingUtility")
    if not Mounting or not MU then return nil end
    local mount = HC.mountOf and HC.mountOf(player)
    local okP, pos = pcall(MU.getNearestMountPosition, player, animal)
    pos = okP and pos or nil
    if mount == animal then return "off", pos ~= nil, (not pos) and T("IGUI_LWS_HorseNoSpot") or nil, Mounting, pos end
    local okC, can, reason = pcall(MU.canMountHorse, player, animal)
    if not okC then can, reason = false, nil end
    local why
    if not pos then can, why = false, T("IGUI_LWS_HorseNoSpot")
    elseif not can then
        local k = reason and HC.WHY and HC.WHY[reason]
        why = k and T(k) or (reason and getText(reason)) or nil
    end
    return "ride", can == true, why, Mounting, pos
end

function Win:renderPets(x, y, w, h)
    local c, pc = H.C, H.PET_C
    local sf, mf = H.small(), H.medium()
    local pet = C.pet or {}
    local worn = myPetEntry()
    local PM = LWS.PetMenu
    local animal = PM and PM.myAnimal and PM.myAnimal() or nil
    local kind = kindOf(pet, worn)
    local out = worn ~= nil and pet.out == true

    -- left: my pets
    local lw = math.max(220, math.floor(w * 0.34))
    local list = C.groupedFor and C.groupedFor("pet") or (C.piecesFor and C.piecesFor("pet")) or {}
    local cx, cy, cw, ch = self:drawCard(x, y, lw, h, T("IGUI_LWS_PetsMine", tostring(#list)))
    if #list == 0 then
        for i, l in ipairs(wrap(T("IGUI_LWS_PetsNone"), cw - 8, sf)) do
            text(self, l, cx + 4, cy + 6 + (i - 1) * lineH(sf), c.textDim, 1, sf)
        end
    else
        self:grid("petList", cx, cy, cw, ch, list, function(e)
            local isOut = worn and worn.uid == e.uid
            -- 1.5.11: the pet in the slot but put away
            local isAway = isOut and pet.away == true
            return { worn = isOut, label = isAway and T("IGUI_LWS_PetsAwayNow") or (isOut and T("IGUI_LWS_PetsOutNow") or T("IGUI_LWS_PetsBringOut")),
                     labelCol = isOut and pc.pink or c.textDim, badge = (e.n or 1) > 1 and ("x" .. e.n) or nil,
                     tip = T(isAway and "IGUI_LWS_PetsTipAway" or (isOut and "IGUI_LWS_PetsTipOut" or "IGUI_LWS_PetsTipIn")) }
        end, { w = 104, h = 118, gap = 8 })
    end

    -- right: the pet out
    local rx, rw = x + lw + 8, w - lw - 8
    local ix, iy, iw, ih = self:drawCard(rx, y, rw, h, T("IGUI_LWS_PetsCare"))
    if pet.enabled == false then
        text(self, fit(T("IGUI_LWS_PetOff"), iw - 8, sf), ix + 4, iy + 6, c.textDim, 1, sf)
        return
    end
    if not worn then
        local yy = iy + 10
        local paw = U.texture(UI_DIR .. "tab_pets.png")
        if paw then self:drawTextureScaled(paw, ix + math.floor((iw - 72) / 2), yy, 72, 72, 0.5, 1, 1, 1) end
        yy = yy + 84
        for _, l in ipairs(wrap(T("IGUI_LWS_PetsPickOne"), iw - 20, sf)) do
            text(self, l, ix + math.floor((iw - tw(sf, l)) / 2), yy, c.textDim, 1, sf)
            yy = yy + lineH(sf)
        end
        return
    end

    -- portrait: a soft pink square with a heart in the corner
    local P = math.min(112, math.floor(ih * 0.30))
    self:drawRect(ix, iy, P, P, 1, pc.pinkSoft[1], pc.pinkSoft[2], pc.pinkSoft[3])
    self:drawRectBorder(ix, iy, P, P, 1, pc.pink[1], pc.pink[2], pc.pink[3])
    local icon = U.pieceIcon(worn.p, worn.tex)
    if icon then self:drawTextureScaled(icon, ix + 8, iy + 8, P - 16, P - 16, 1, 1, 1, 1) end
    local hearts = U.texture(UI_DIR .. "pet_stroke.png")
    if hearts then self:drawTextureScaled(hearts, ix + P - 22, iy + 4, 18, 18, 1, 1, 1, 1) end

    -- name, kind, what it is doing
    local tx, tW = ix + P + 12, iw - P - 12
    local ty = iy + 2
    text(self, fit(LWS.pieceName(worn.p), tW, mf), tx, ty, c.text, 1, mf)
    ty = ty + lineH(mf) + 2
    local KINDS = { dog = true, cat = true, horse = true, foal = true }
    local kt = T("IGUI_LWS_PetsKind_" .. (KINDS[kind or ""] and kind or "pet"))
    text(self, fit(kt, tW, sf), tx, ty, pc.pink, 1, sf)
    ty = ty + lineH(sf) + 2
    local ridden = animal and LWS.HorseClient and LWS.HorseClient.mountOf and LWS.HorseClient.mountOf(self.player) == animal
    local doing
    if pet.away then doing = T("IGUI_LWS_PetAwayNow", LWS.pieceName(worn.p))
    elseif not out then doing = T("IGUI_LWS_PetComing")
    elseif ridden then doing = T("IGUI_LWS_PetsRidden")
    elseif pet.mode == "stay" then doing = T("IGUI_LWS_PetStaying", LWS.pieceName(worn.p))
    else doing = T("IGUI_LWS_PetFollowing", LWS.pieceName(worn.p)) end
    for i, l in ipairs(wrap(doing, tW, sf)) do
        if i > 2 then break end
        text(self, l, tx, ty, c.textDim, 1, sf); ty = ty + lineH(sf)
    end
    -- 1.5.10: what this kind does for its owner (LWS_PetAbilities)
    -- 1.5.13: a grown horse -- what its food decides (the lines from the sandbox)
    local sv0 = SandboxVars and SandboxVars.LifeWithStyle or {}
    if kind == "horse" then
        local zr, nf = tonumber(sv0.HorseZombieRideFood) or 50, tonumber(sv0.HorseNoFleeFood) or 80
        for i, l in ipairs(wrap(T("IGUI_LWS_PetAbility_horse", string.format("%.0f", zr), string.format("%.0f", nf)), tW, sf)) do
            if i > 3 then break end
            text(self, l, tx, ty, c.textDim, 1, sf); ty = ty + lineH(sf)
        end
    end
    if kind == "deer" and sv0.DeerLight ~= false then
        for i, l in ipairs(wrap(T("IGUI_LWS_PetAbility_deer"), tW, sf)) do
            if i > 3 then break end
            text(self, l, tx, ty, { 1, 0.35, 0.3 }, 1, sf); ty = ty + lineH(sf)
        end
    end
    if kind == "dog" or kind == "cat" then
        local sv = SandboxVars and SandboxVars.LifeWithStyle
        if not (sv and sv.PetAbilities == false) then
            local key = "IGUI_LWS_PetAbility_" .. kind
            -- 1.5.13: a dog that fights says so
            if kind == "dog" and sv0.DogFight ~= false then key = "IGUI_LWS_PetAbility_dogFight" end
            for i, l in ipairs(wrap(T(key), tW, sf)) do
                if i > 3 then break end
                text(self, l, tx, ty, pc.mint, 1, sf); ty = ty + lineH(sf)
            end
        end
    end

    -- stats
    local sy = iy + P + 10
    if pet.hungerOn ~= false then
        local hu = math.max(0, math.min(1, tonumber(pet.hunger) or 1))
        local col = hu >= 0.5 and pc.mint or (hu >= 0.25 and pc.peach or c.bad)
        sy = sy + self:petBar(ix, sy, iw, T("IGUI_LWS_PetsFood"), hu, col, tostring(math.floor(hu * 100 + 0.5)) .. "%")
        local hours = hu * hoursFull(pet, ridden)
        local left = hu <= 0 and T("IGUI_LWS_PetsStarving") or T("IGUI_LWS_PetsFoodLeft", string.format("%.1f", hours))
        text(self, fit(left, iw, sf), ix, sy - 4, hu <= 0 and c.bad or c.textDim, 1, sf)
        sy = sy + lineH(sf) + 4
    else
        text(self, fit(T("IGUI_LWS_PetsNoHunger"), iw, sf), ix, sy, c.textDim, 1, sf)
        sy = sy + lineH(sf) + 6
    end
    local readyToGrow = false
    if kind == "foal" then
        local have, need = tonumber(pet.growH) or 0, tonumber(pet.growNeed) or 240
        readyToGrow = have >= need
        sy = sy + self:petBar(ix, sy, iw, T("IGUI_LWS_PetsGrow"), have / math.max(1, need), pc.sky,
            T("IGUI_LWS_PetsGrowDays", string.format("%.1f", have / 24), string.format("%.0f", need / 24)))
    end

    -- actions
    local cmd = out and pet.commands ~= false
    local acts = {
        { "follow", "follow", T("IGUI_LWS_PetFollow"), cmd, pet.mode ~= "stay" },
        { "stay", "stay", T("IGUI_LWS_PetStay"), cmd, pet.mode == "stay" },
        { "come", "come", T("IGUI_LWS_PetCome"), cmd },
        { "speak", "speak", T("IGUI_LWS_PetSpeak"), cmd },
        -- 1.5.6: no stroking while it starves (owner)
        { "stroke", "stroke", T("IGUI_LWS_PetStroke"), out and animal ~= nil and not (PM and PM.starving and PM.starving()), false,
            (PM and PM.starving and PM.starving()) and T("IGUI_LWS_PetHungryNoStroke") or nil },
        { "feed", "feed", T("IGUI_LWS_PetFeed"), out and pet.feeding ~= false },
    }
    local rideState, rideOk, rideWhy
    if isHorseKind(kind) and kind ~= "foal" then
        rideState, rideOk, rideWhy = rideInfo(self.player, animal)
        if rideState then
            acts[#acts + 1] = { "ride", "ride", T(rideState == "off" and "IGUI_LWS_HorseDismount" or "IGUI_LWS_HorseRide"), rideOk, rideState == "off", rideWhy }
        end
    end
    if kind == "foal" then
        local needDays = string.format("%.0f", (tonumber(pet.growNeed) or 240) / 24)
        acts[#acts + 1] = { "grow", "grow", T("IGUI_LWS_FoalGrow"), readyToGrow, false,
            (not readyToGrow) and T("IGUI_LWS_FoalGrowTip", needDays) or nil }
    end
    -- 1.5.11: put away (stays in the slot) / call out; take off = out of the slot
    if pet.away then
        acts[#acts + 1] = { "callout", "away", T("IGUI_LWS_PetCallOut"), true, false, T("IGUI_LWS_PetCallOutTip") }
    else
        acts[#acts + 1] = { "away", "away", T("IGUI_LWS_PetPutAway"), out, false, T("IGUI_LWS_PetPutAwayTip") }
    end
    acts[#acts + 1] = { "takeoff", "away", T("IGUI_LWS_TakeOff"), true, false, T("IGUI_LWS_PetTakeOffTip") }
    local bw, bh, gap = 74, 66, 6
    local cols = math.max(1, math.floor((iw + gap) / (bw + gap)))
    for i, a in ipairs(acts) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local tip = a[6]
        if not tip and not a[4] and not out then tip = pet.away and T("IGUI_LWS_PetAwayNow", LWS.pieceName(worn.p)) or T("IGUI_LWS_PetComing") end
        self:petButton("pt:" .. a[1], a[2], a[3], ix + col * (bw + gap), sy + row * (bh + gap), bw, bh, a[4], a[5], tip)
    end
    sy = sy + math.ceil(#acts / cols) * (bh + gap) + 4

    -- the food I carry for it
    if pet.feeding ~= false and sy < iy + ih - lineH(sf) * 2 then
        text(self, T("IGUI_LWS_PetsFoodHave"), ix, sy, c.accent, 1, sf)
        sy = sy + lineH(sf) + 4
        local foods = C.petFoods and C.petFoods(kind) or {}
        if #foods == 0 then
            text(self, fit(T(isHorseKind(kind) and "IGUI_LWS_Msg_HorseNoFruit" or (kind == "deer" and "IGUI_LWS_Msg_DeerNoPlant" or "IGUI_LWS_Msg_PetNoFood")), iw, sf), ix, sy, c.textDim, 1, sf)
        else
            local fx, fy = ix, sy
            local fbh = lineH(sf) + 8
            for i, f in ipairs(foods) do
                if i > 12 then break end
                local label = f.name .. " x" .. f.n .. "  +" .. math.floor(f.value * 100 + 0.5) .. "%"
                local fw = math.min(iw, tw(sf, label) + 20)
                if fx > ix and fx + fw > ix + iw then fx = ix; fy = fy + fbh + 6 end
                if fy + fbh > iy + ih then break end
                self:button("pt:food:" .. tostring(f.type), label, fx, fy, fw, fbh, false, out)
                fx = fx + fw + 6
            end
        end
    end
end

-- come first when the action needs the pet near (the menu's rule)
local function nearThen(player, what, fn)
    local PM = LWS.PetMenu
    if PM and PM.comeThen then PM.comeThen(player, what, fn) else fn(player) end
end

function Win:onPetButton(id)
    local p = self.player
    local PM = LWS.PetMenu
    log("pets tab: %s", id)
    if id == "follow" then C.petMode("follow")
    elseif id == "stay" then C.petMode("stay")
    elseif id == "come" then C.petCome()
    elseif id == "speak" then C.petSpeak()
    elseif id == "feed" then nearThen(p, "feed the best food", function() C.petFeed(nil) end)
    elseif id == "stroke" then
        if PM and PM.pet then nearThen(p, "pet it", PM.pet) end
    elseif id == "ride" then
        local animal = PM and PM.myAnimal and PM.myAnimal()
        local state, ok, why, Mounting, pos = rideInfo(p, animal)
        if not state or not ok then
            if why then C.say(why) end
            return
        end
        local fn = state == "off" and Mounting.dismountHorse or Mounting.mountHorse
        local done, err = pcall(fn, p, animal, pos)
        log("%s the horse%s", state == "off" and "get off" or "ride", done and "" or (" FAILED: " .. tostring(err)))
    elseif id == "grow" then C.petGrow()
    elseif id == "away" then C.petAway()
    elseif id == "callout" then C.petOut()
    elseif id == "takeoff" then C.takeOff("pet")
    elseif id:sub(1, 5) == "food:" then
        local t = id:sub(6)
        nearThen(p, "feed " .. t, function() C.petFeed(t) end)
    end
end

function Win:onPetTile(r)
    local e = r and r.e
    if not e then return end
    local worn = myPetEntry()
    if worn and worn.uid == e.uid then
        -- 1.5.11: the tile puts it away (it stays in the slot) / calls it out
        if (C.pet or {}).away then
            log("pets tab: call out %s", tostring(e.p))
            C.petOut()
        else
            log("pets tab: put away %s (stays in the Pet slot)", tostring(e.p))
            C.petAway()
        end
    else
        log("pets tab: bring out %s", tostring(e.p))
        self:wearPiece(e)
    end
end

LWS.logOnce("pettab", "PetTab", "Pets tab loaded")
