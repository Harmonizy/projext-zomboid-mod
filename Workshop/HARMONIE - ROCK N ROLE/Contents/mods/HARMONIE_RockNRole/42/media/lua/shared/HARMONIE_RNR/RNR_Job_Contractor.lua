--============================================================================
-- HARMONIE - ROCK N ROLE 1.7.0: 32 Contractor (Masonry + Long Blunt)
--
--   Site Survey            right-click a thing: how strong it is and what taking
--                          it apart gives (client/RNR_Things.lua)
--   Skilled Labour         taking apart and tearing down: 20 percent less
--                          endurance
--   Systematic Dismantling 15 percent more often a piece of material
--   Site Management        building takes 15 percent less time, and one of ten
--                          pieces of material is left over
--   Controlled Demolition  ULTIMATE, 3 minutes: in the 3 x 3 tiles around you
--                          taking apart takes half the time and gives up to 80
--                          of 100 pieces
--============================================================================

require "HARMONIE_RNR/RNR_Make"
local K = HARMONIE_RNR
local FX, N, M, call = K.FX, K.Nature, K.Make, K.call
K.Contractor = K.Contractor or {}
local J = K.Contractor
local function LOG(fmt, ...) K.log("Contractor", fmt, ...) end
local ID = "demolition_worker."
local LABOUR, SYSTEM, SITE, BLAST = ID .. "efficient_demolition", ID .. "selective_demolition", ID .. "site_management", ID .. "controlled_demolition"
J.SAVE, J.MORE, J.FASTER, J.LEFT, J.MOST, J.BLAST = 0.20, 0.15, 0.15, 10, 80, 0.50
J.CLASSES = { "ISMoveablesAction", "ISDismantleAction", "ISDestroyStuffAction" }

FX.def(ID .. "structural_inspection", {})

-- ------------------------------------------------------------------ is this taking apart? then where?
function J.square(a)
    if a.mode ~= nil then return a.mode == "scrap" and a.square or nil end
    local o = a.thumpable or a.item
    return o and call(o, "getSquare") or nil
end
function J.inArea(p, sq)
    local run = FX.running(p, BLAST)
    if not run or not sq then return false end
    local x, y, z = FX.pos(sq)
    return z == run.at[3] and math.abs(x - run.at[1]) <= 1 and math.abs(y - run.at[2]) <= 1
end

FX.def(LABOUR, {})
for _, name in ipairs(J.CLASSES) do
    FX.SEEN[name] = FX.SEEN[name] or {}
    FX.SEEN[name][#FX.SEEN[name] + 1] = function(p, a, t)
        if J.square(a) and K.has(p, LABOUR) then FX.memOf(p).tears = K.nowMs() + t * 20 + 1000 end
    end
end
FX.saver(LABOUR, function(p, e, mem) return (tonumber(mem.tears) or 0) > K.nowMs() and J.SAVE or 0 end)

FX.def(SYSTEM, {})
M.SCRAP[#M.SCRAP + 1] = { ab = SYSTEM, fn = function() return J.MORE end }
-- things players built come apart in another action: one more piece, never more than went in
function J.lying(sq)
    local out = {}
    local list = call(sq, "getWorldObjects")
    for i = 0, (tonumber(call(list, "size")) or 0) - 1 do
        local t = tostring(call(call(list:get(i), "getItem"), "getFullType"))
        out[t] = (out[t] or 0) + 1
    end
    return out
end
function J.look(a)
    local sq = call(a.thumpable, "getSquare")
    local took = {}
    for t, n in pairs(call(a.thumpable, "getBuildMaterials") or {}) do if tostring(t) ~= "Base.Torch" then took[tostring(t)] = tonumber(n) or 0 end end
    return { sq = sq, took = took, had = J.lying(sq), area = J.inArea(a.character, sq) }
end
function J.extra(p, q, area)
    if not q or not q.sq then return end
    local now, n = J.lying(q.sq), 0
    for _, t in ipairs(FX.keys(q.took)) do
        local all, got = q.took[t], (now[t] or 0) - (q.had[t] or 0)
        local add = 0
        if area then add = math.max(0, math.floor(all * J.MOST / 100) - got)
        elseif got < all and FX.rand(100) < K.capped("Yield", J.MORE) * 100 then add = 1 end
        for _ = 1, add do call(q.sq, "AddWorldInventoryItem", t, 0, 0, 0) end
        n = n + add
    end
    if n > 0 then LOG("%s got %d more piece(s)", K.nameOf(p), n) end
end
FX.finished("ISDismantleAction", SYSTEM, function(a, q) if q and not q.area then J.extra(a.character, q, false) end end, J.look)
FX.finished("ISDismantleAction", BLAST, function(a, q) if q and q.area then J.extra(a.character, q, true) end end, J.look)

FX.def(SITE, {})
M.BUILD_TIME[SITE] = function() return J.FASTER end
M.built(SITE, function(p, made, recipe, used)
    local n = 0
    for _, u in ipairs(used) do
        if not instanceof(u, "DrainableComboItem") and FX.rand(100) < J.LEFT and N.give(p, tostring(call(u, "getFullType"))) then n = n + 1 end
    end
    if n > 0 then FX.tell(p, "IGUI_RNR_Msg_siteLeft", tostring(n)) end
end)

-- ------------------------------------------------------------------ controlled demolition
local HIT = {}
for _, k in ipairs({ "hammer", "sledge" }) do for t in pairs(M.TOOLS[k]) do HIT[t] = true end end
N.tag(HIT, { "base:hammer", "base:sledgehammer", "base:clubhammer", "base:smithinghammer" })
J.TOOLS = { tools = { { types = HIT, ic = "ic_tool", key = "IGUI_RNR_Need_t_hammer" }, M.tool("saw"), M.tool("screwdriver") } }
FX.def(BLAST, {
    cd = 1800, dur = 180, lack = N.lacks(J.TOOLS),
    use = function(p)
        if not N.stock(p, J.TOOLS) then return false, "IGUI_RNR_Why_blastTools" end
        local x, y, z = FX.pos(p)
        x, y = math.floor(x), math.floor(y)
        for i = x - 1, x + 1 do
            for j = y - 1, y + 1 do
                local sq = M.square(i, j, z)
                if sq and not M.allowed(p, sq) then return false, "IGUI_RNR_Why_safehouse" end
            end
        end
        FX.start(p, BLAST, { at = { x, y, z } })
        K.toClient(p, "blast", { x = x, y = y, z = z })
        LOG("%s: controlled demolition around %d, %d, %d", K.nameOf(p), x, y, z)
        return true, "IGUI_RNR_Msg_blast"
    end,
    done = function(p) K.toClient(p, "blast", {}) end,
})
-- the client counts the time of its own work too: it knows the place from the message
function J.here(p, sq)
    if K.authority() then return J.inArea(p, sq) end
    local a = J.area
    if not a or not sq or not K.runs(p, BLAST) then return false end
    local x, y, z = FX.pos(sq)
    return z == a.z and math.abs(x - a.x) <= 1 and math.abs(y - a.y) <= 1
end
FX.work(J.CLASSES, BLAST, function(p, a)
    return J.here(p, J.square(a)) and J.BLAST or 0
end)
M.SCRAP[#M.SCRAP + 1] = { ab = BLAST, fn = function(p, props) return 0, J.inArea(p, call(props.object, "getSquare")) and J.MOST or 0 end }

return J
