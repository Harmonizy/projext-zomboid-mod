--[[
    HARMONIE - Life With Style 1.8.0: the red light around the gift box's buck.

    Owner, 2026-12-24: "a pet buck that can shine a red light around itself".
    Every player's own game draws it (light is never sent over the network):
    each buck pet near you carries one red light source. A light source can not
    be moved, so -- like the game's own burning characters -- it is taken away
    and made again when the buck stands on another square. Looked at 4 times a
    second; no buck around = one list walk a second and nothing else.
    Sandbox: DeerLight (on), DeerLightRadius (7 tiles).
]]
require "HARMONIELifeWithStyle/LWS_Core"
LWS = LWS or {}
local W = {}
LWS.PetGlow = W

local function log(fmt, ...) LWS.log("PetGlow", fmt, ...) end

W.TICK_MS, W.SCAN_MS = 250, 1000
W.R, W.G, W.B = 1.0, 0.06, 0.04
W.lit = {}          -- list of { a = animal, light, x, y, z }
local nextTick, nextScan = 0, 0

function W.on()
    local sv = SandboxVars and SandboxVars.LifeWithStyle
    return not (sv and sv.DeerLight == false)
end
function W.radius()
    return math.max(2, math.min(20, math.floor(LWS.sv("DeerLightRadius", 7))))
end

local function dark(e, cell)
    if e.light and cell and cell.removeLamppost then pcall(function() cell:removeLamppost(e.light) end) end
    e.light = nil
end

local function shine(e, cell, x, y, z)
    dark(e, cell)
    if not IsoLightSource or not cell.addLamppost then
        LWS.logOnce("glow:noapi", "PetGlow", "this game has no light source call -- the buck does not glow")
        return
    end
    local ok, err = pcall(function()
        local l = IsoLightSource.new(x, y, z, W.R, W.G, W.B, W.radius())
        cell:addLamppost(l)
        e.light = l
    end)
    if ok then LWS.logOnce("glow:first", "PetGlow", "the buck glows at %d,%d,%d (radius %d)", x, y, z, W.radius())
    else LWS.logOnce("glow:err", "PetGlow", "making the light FAILED: %s", tostring(err)) end
end

local function find(a)
    for _, e in ipairs(W.lit) do if e.a == a then return e end end
    return nil
end

function W.tick()
    local t = getTimestampMs and getTimestampMs() or 0
    if t < nextTick then return end
    nextTick = t + W.TICK_MS
    local cell = getCell and getCell()
    if not cell then return end
    if t >= nextScan then
        nextScan = t + W.SCAN_MS
        local on = W.on()
        for _, e in ipairs(W.lit) do e.seen = false end
        local list = on and cell.getAnimals and cell:getAnimals()
        for i = 0, (list and list:size() or 0) - 1 do
            local a = list:get(i)
            if a and LWS.isBuckAnimal(a) then
                local e = find(a)
                if not e then e = { a = a }; W.lit[#W.lit + 1] = e end
                e.seen = true
            end
        end
        for i = #W.lit, 1, -1 do
            if not W.lit[i].seen then
                dark(W.lit[i], cell)
                table.remove(W.lit, i)
                log("a glowing buck is gone: its light is off (%d left)", #W.lit)
            end
        end
    end
    for _, e in ipairs(W.lit) do
        local ok, x, y, z = pcall(function()
            return math.floor(e.a:getX()), math.floor(e.a:getY()), math.floor(e.a:getZ())
        end)
        if ok and (not e.light or x ~= e.x or y ~= e.y or z ~= e.z) then
            e.x, e.y, e.z = x, y, z
            shine(e, cell, x, y, z)
        end
    end
end

if Events and Events.OnTick and not W.registered then
    W.registered = true
    Events.OnTick.Add(function()
        local ok, err = pcall(W.tick)
        if not ok then LWS.logOnce("glow:tick", "PetGlow", "tick FAILED: %s", tostring(err)) end
    end)
end

return W
