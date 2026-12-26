--============================================================================
-- HARMONIE - THIS WORLD IS DIE 0.9.1: the Sound tab (client)
-- Every player's own volumes and strength of the effects; kept on this
-- computer (C.setPref). What the server allows at most is shown beside it.
--============================================================================

require "HARMONIE_TWID/TWID_Window"
require "HARMONIE_TWID/TWID_Sound"
require "HARMONIE_TWID/TWID_FX"
local K = HARMONIE_TWID
local SND, WIN, T = K.Sound, K.Window, K.T
local W, COL, fh, tw, fit = WIN.Class, WIN.COL, WIN.fh, WIN.tw, WIN.fit

function W:page_sound(x, y, w, h)
    local pw = math.min(w, 900)
    local px = x + math.floor((w - pw) / 2)
    local rh = fh() * 2 + 52
    local yy = self:zone(px, y, pw, math.min(h, fh(WIN.M) + 18 + rh * 4 + fh() * 3 + 56), T("IGUI_TWID_Snd_title"), "tab_sound")
    yy = self:para(T("IGUI_TWID_Snd_help"), px + 16, yy, pw - 32, COL.dim, nil, 3) + 10
    for _, g in ipairs(SND.GROUPS) do
        local v, most = SND.mine(g), SND.server(g)
        local set = function(n) SND.set(g, n) end
        self:rect(px + 12, yy, pw - 24, rh - 8, 1, COL.gap)
        self:txt(fit(T("IGUI_TWID_Snd_" .. g), pw * 0.6), px + 24, yy + 7, COL.text)
        self:txtR(string.format("%.0f", v) .. "%", px + pw - 24, yy + 7, v > 0 and COL.gold or COL.bad)
        self:txt(fit(T("IGUI_TWID_Snd_" .. g .. "_t") .. (most < 100 and "   " .. T("IGUI_TWID_Snd_server", string.format("%.0f", most)) or ""), pw - 48), px + 24, yy + 9 + fh(), most > 0 and COL.dim or COL.bad)
        local by, bh = yy + fh() * 2 + 15, 22
        local tryW = tw(T("IGUI_TWID_Snd_try")) + 28
        local bx, bw = px + 60, pw - 24 - 48 * 2 - tryW - 24
        self:button(px + 24, by, "-", function() set(v - 5) end, { w = 30, h = bh, quick = true })
        self:rect(bx, by + 6, bw, 10, 1, COL.dark)
        self:rect(bx, by + 6, bw * v / 100, 10, 1, COL.gold)
        self:rect(bx + bw * v / 100 - 3, by, 6, bh, 1, COL.text)
        self:hit(bx, by, bw, bh, function(mx) set(math.floor((mx - bx) / bw * 20 + 0.5) * 5) end, nil, true, true)
        self:button(bx + bw + 6, by, "+", function() set(v + 5) end, { w = 30, h = bh, quick = true })
        self:button(px + pw - 24 - tryW, by, T("IGUI_TWID_Snd_try"), function()
            if g == "screen" then K.closeWindow(); K.FX.add("burst", 2600, K.FX.GOLD, T("IGUI_TWID_Snd_try")); K.FX.add("flash", 1500, K.FX.GREEN)
            else SND.play(SND.TRY[g], g) end
        end, { w = tryW, h = bh, off = v * most == 0 })
        yy = yy + rh
    end
end

return W
