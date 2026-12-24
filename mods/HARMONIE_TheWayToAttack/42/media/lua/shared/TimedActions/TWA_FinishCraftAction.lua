--============================================================================
-- HARMONIE_TheWayToAttack -- finish-craft timed action (shared)
--
-- Queued by the crafting UI's Finish button once every procedure of the
-- recipe is done (none left at Miss). Consumes the recipe's base item(s)
-- and produces the result.
--
-- Request 2026-09-28: the finished item's grade is no longer a flat random
-- roll. The procedure words handed in (`qualities`, one per procedure) are
-- averaged into an overall quality (TWACraftState.overall) and the grade is
-- rolled from THAT quality's own pool (TWACraftState.rollGrade). Both are
-- stamped as ModData (TWA_Quality / TWA_Grade) next to TWA_CraftedBy. The 6
-- Material recipes get neither a quality nor a grade.
--
-- Round 16: the Gemstone recipe (recipe.roll) ROLLS the item it gives --
-- TWACraftState.rollGemstone, here on the server -- and stamps no grade;
-- the client's TWAGemReveal finds it by the same token.
--
-- Still never renames the item (request 2026-09-28: "ไม่ว่าจะผ่าน
-- กระบวนการไหน ไม่ต้องเปลี่ยนชื่อไอเท็มเลย").
--
-- ONE CRAFT AT A TIME (request 2026-09-28, later round): the base items
-- are now taken by TWA_StartCraftAction when the craft starts, and Finish
-- pays out against the character's active-craft record. The paragraph
-- below describes the earlier fix, kept for the history.
--
-- EXACT-ITEM FIX (request 2026-09-28): `baseItem` is the specific item
-- instance to consume -- the bookmarked item itself when resuming, otherwise
-- a copy WITHOUT a bookmark (TWACraftState.pickFreshItem) -- instead of
-- "the first one of that type in the bag". Before, carrying two copies let
-- the bookmarked one survive a Finish while its unbookmarked twin was eaten.
--
-- MULTIPLAYER: see TWA_PerformProcedureAction.lua's header -- every world
-- change is in complete(); constructor parameters are strings or game
-- objects only.
--============================================================================

require "TimedActions/ISBaseTimedAction"
require "HARMONIE_TWA_Procedures"
require "HARMONIE_TWA_Config"
require "HARMONIE_TWA_Sound"
require "HARMONIE_TWA_CraftState"

TWA_FinishCraftAction = ISBaseTimedAction:derive("TWA_FinishCraftAction")

function TWA_FinishCraftAction:isValid()
    if not self.character or not self.recipe then return false end
    local S = TWACraftState
    -- Where the active-craft record lives (server in MP, here in SP), judge
    -- by it; a multiplayer client only has the words it was handed.
    if isServer() or not isClient() then
        local act = S.getActive(self.character)
        return act ~= nil and act.recipeId == self.recipeId and (S.canFinish(self.recipe, act.map, self.character))
    end
    return (S.canFinish(self.recipe, self.qmap, self.character))
end

-- Round 12: the workshop sound, replayed while the bar runs (client only).
function TWA_FinishCraftAction:update()
    if not isServer() then TWASound.keepPlaying(self, "TWA_Craft", "ActionSounds") end
end

function TWA_FinishCraftAction:start()
    self:setActionAnim(CharacterActionAnims.Craft)
    if not isServer() then
        TWASound.keepPlaying(self, "TWA_Craft", "ActionSounds")
    end
end

function TWA_FinishCraftAction:stopSound()
    if self.finishSound and self.finishSound ~= 0 then
        self.character:stopOrTriggerSound(self.finishSound)
    end
    self.finishSound = nil
end

-- 2026-10-02: an action taken off the queue before it ever started (the
-- one ahead of it was cancelled, the player moved...) gets forceCancel(),
-- not stop() -- free the crafting window's one-at-a-time lock here too, or
-- the window stays "running" with no action behind it.
function TWA_FinishCraftAction:forceCancel()
    if self.onEnd then self.onEnd() end
end

function TWA_FinishCraftAction:stop()
    self:stopSound()
    if self.onEnd then self.onEnd() end
    ISBaseTimedAction.stop(self)
end

function TWA_FinishCraftAction:perform()
    self:stopSound()
    if self.onComplete then self.onComplete() end
    if self.onEnd then self.onEnd() end
    ISBaseTimedAction.perform(self)
end

-- Round 7 (request 2026-09-28: "สร้างโดย สามารถแสดงชื่อไอดีแทนชื่อตัวละคร
-- ได้ไหม"): the player's account name (getUsername(), what the server knows
-- them by) when there is one -- multiplayer. Single player has no account
-- name, so it falls back to the character's forename+surname as before.
local function crafterName(character)
    local user = character.getUsername and character:getUsername()
    if (isServer() or isClient()) and user and user ~= "" then return user end
    local desc = character:getDescriptor()
    return desc and (desc:getForename() .. " " .. desc:getSurname()) or (user or "")
end

-- Server in multiplayer, local in single player.
function TWA_FinishCraftAction:complete()
    local S = TWACraftState
    local recipe = self.recipe
    if not recipe then return false end
    -- The base items were already taken at Start; the words come from the
    -- authoritative active-craft record, never from the client.
    local act = S.getActive(self.character)
    if not act or act.recipeId ~= self.recipeId or not S.canFinish(recipe, act.map, self.character) then return false end
    local map = act.map
    S.clearActive(self.character)

    local inv = self.character:getInventory()
    -- 1.2.0: a bag tier recipe gives the same bag back, one tier up (no break)
    if recipe.bagTier and TWABagUp then
        return TWABagUp.finishTier(self.character, recipe, act.base, self.token) ~= nil
    end
    -- Round 19: a gem-refining recipe gives back THE SAME gem one state up
    -- -- unless it breaks (chance by the overall quality).
    if recipe.keepType then
        local snap = act.base
        if not snap or not snap.type then return false end
        local word = S.overall(recipe, map, self.character) or "Bad"
        if ZombRand(100) < S.gemBreakChance(word) then
            S.reportRefine(self.character, self.token, true, snap.type, snap.md and snap.md.TWA_GemState)
            return true
        end
        local gem = inv:AddItem(snap.type)
        if gem then
            local md = gem:getModData()
            for k, v in pairs(snap.md or {}) do md[k] = v end
            md.TWA_GemState = recipe.gemTo
            md.TWA_CraftToken = (self.token ~= "" and self.token) or nil
            if isServer() and sendAddItemToContainer then sendAddItemToContainer(inv, gem) end
        end
        S.reportRefine(self.character, self.token, false, snap.type, recipe.gemTo)
        return true
    end
    -- Round 16: a rolling recipe (Gemstone) gives what the roll picked.
    local rolled = S.isRollRecipe(recipe)
    -- Round 17: the better the overall quality, the likelier a gem.
    local rollWord = rolled and (S.overall(recipe, map, self.character) or "Bad") or nil
    -- 1.8.17 (owner 2026-12-14): a batch smash rolls once per stone taken at
    -- Start (act.base.n), all with the same overall quality and token
    local count = 1
    if rolled and recipe.batch then
        count = math.max(1, math.min(S.BATCH_MAX or 10, math.floor(tonumber(act.base and act.base.n) or 1)))
    end
    local got = {}
    for idx = 1, count do
        local newItem = inv:AddItem(rolled and S.rollGemstone(recipe, nil, rollWord) or recipe.result)
        if newItem then
            -- Stamped BEFORE the item is sent to the client, so it arrives with
            -- its ModData already on it.
            local md = newItem:getModData()
            md.TWA_CraftedBy = crafterName(self.character)
            -- 1.8.23: made after the condition fix -- not one for the free restore
            if TWAWeaponState and instanceof(newItem, "HandWeapon") then md[TWAWeaponState.MARK] = true end
            -- Round 12: lets the client's grade-reveal window find THIS item
            -- once it arrives (multiplayer adds it a moment later).
            if self.token and self.token ~= "" then md.TWA_CraftToken = self.token end
            -- Round 17 ("อัญมณีทีได้มาจากสูตรหินมณีให้ขึ้นคำในtooltip ... สถานะ:
            -- ดิบ"): a gem from the stone is RAW -- kept for later gem cutting.
            if rolled and S.isRolledGem(newItem:getFullType()) then md.TWA_GemState = "Raw" end
            -- Round 24 ("ทำได้คุณภาพรวมเยี่ยมแต่ออก pool แย่ตลอด"): the quality
            -- and gem chance the roll really used, shown by the reveal window and
            -- written to console.txt, so a wrong sandbox value is easy to spot.
            if rolled then
                md.TWA_RollWord = rollWord
                md.TWA_RollChance = S.gemChance(rollWord)
                TWALog("Craft", "gemstone roll: quality=%s gemChance=%s -> %s", tostring(rollWord), tostring(md.TWA_RollChance), TWALogType(newItem))
                -- 1.8.17: one of a batch (the reveal waits for all of them)
                if count > 1 then md.TWA_RollBatch = count; md.TWA_RollIndex = idx end
                got[#got + 1] = newItem:getFullType()
            end
            if recipe.bagUp then
                -- 1.2.0: a bag upgrade item -- its quality is noted, no grade
                md.TWA_Quality = S.overall(recipe, map, self.character) or S.LEGACY_WORD
            elseif not S.isMaterialRecipe(recipe) and not rolled then
                local word = S.overall(recipe, map, self.character) or S.LEGACY_WORD
                md.TWA_Quality = word
                -- 1.8.18 mastery: maybe a second grade roll, the better kept
                local lvl = S.recipeMastery and S.recipeMastery(recipe, self.character) or 0
                md.TWA_Grade = S.rollGradeMastery and S.rollGradeMastery(word, lvl, TWALogName(self.character)) or S.rollGrade(word)
            end
            if isServer() and sendAddItemToContainer then
                sendAddItemToContainer(inv, newItem)
            end
        end
    end
    if count > 1 then
        TWALog("Craft", "%s smashed %d gemstones at once (quality %s): %s", TWALogName(self.character), count, tostring(rollWord), table.concat(got, ", "))
    end
    return true
end

function TWA_FinishCraftAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return self.maxTime
end

-- `recipeId` -- TWARecipeData id; `qualities` -- TWACraftState.serializeMap()
-- of every procedure's word (only the multiplayer client's isValid reads
-- it; the result is always judged from the active-craft record).
-- `token` (round 12): a string the client picks; stamped on the new item so
-- the grade-reveal window can find it.
function TWA_FinishCraftAction:new(character, recipeId, qualities, token)
    local o = ISBaseTimedAction.new(self, character)
    o.recipeId = recipeId
    o.qualities = qualities
    o.token = token
    o.recipe = TWACraftState.getRecipeById(recipeId)
    o.qmap = TWACraftState.parseMap(qualities)
    -- maxTime raised 100->300 (request 2026-09-28: "เพิ่มเวลา Actiontime
    -- ตอนกดปุ่ม เสร็จสิ้น ไม่สมบูรณ์ ยกเลิก" -- same for Incomplete/Cancel).
    -- Round 6: same time as the recipe's procedures (was a flat 300).
    -- Round 9: always the sandbox "CraftButtonSeconds" (default 5 s; "action
    -- time เป็น 5วิเสมอ").
    -- Round 17: Finish/Incomplete/Cancel 40 percent shorter than Start
    -- (sandbox "EndButtonSeconds", default 1.8 s).
    o.maxTime = TWAConfig.secondsToTicks(TWAConfig.num("EndButtonSeconds", 0.1))
    o.forceProgressBar = true
    return o
end

if TWALogAction then TWALogAction(TWA_FinishCraftAction, "FinishCraft") end
