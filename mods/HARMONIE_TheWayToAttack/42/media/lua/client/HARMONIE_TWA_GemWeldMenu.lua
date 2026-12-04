-- TWA 1.8.1: right-click "Weld repair (Topaz)" on a finished TWA weapon with
-- a Topaz in a socket (TWAGemWeld). Shown greyed with the reason when
-- something is missing.
require "HARMONIE_TWA_GemWeld"
require "TimedActions/ISTimedActionQueue"
require "TimedActions/TWA_GemWeldAction"

local function onWeld(player, weapon)
    -- the weapon may be in a bag or a box nearby: bring it to the main inventory first
    if ISInventoryPaneContextMenu and ISInventoryPaneContextMenu.transferIfNeeded then
        ISInventoryPaneContextMenu.transferIfNeeded(player, weapon)
    end
    ISTimedActionQueue.add(TWA_GemWeldAction:new(player, weapon))
end

if Events and Events.OnFillInventoryObjectContextMenu then
    Events.OnFillInventoryObjectContextMenu.Add((HARMONIE_Ours or function(f) return f end)(function(playerNum, context, items)
        local player = getSpecificPlayer(playerNum)
        if not player then return end
        local item = items and items[1]
        if item and type(item) == "table" and item.items then item = item.items[1] end
        if not item or not instanceof(item, "HandWeapon") or TWAGemWeld.factor(item) <= 0 then return end
        local ok, why, n = TWAGemWeld.check(player, item)
        local opt = context:addOption(getText("IGUI_TWA_Weld_Menu"), player, onWeld, item)
        local tip = ISInventoryPaneContextMenu.addToolTip()
        local lines = getText("IGUI_TWA_Weld_Needs", tostring(n or TWAGemWeld.size(item)), tostring(TWAGemWeld.SKILL))
        if ok then
            -- with scrap metal; steel stock gives more
            local add = TWAGemWeld.amount(item, player:getPerkLevel(Perks.MetalWelding), 0, TWAGemWeld.factor(item))
            lines = lines .. " <LINE> " .. getText("IGUI_TWA_Weld_Gives", tostring(add))
        else
            opt.notAvailable = true
            lines = lines .. " <LINE> <RGB:1,0.3,0.3> " .. getText(why)
        end
        tip.description = lines
        opt.toolTip = tip
    end, "TWA"))
end
