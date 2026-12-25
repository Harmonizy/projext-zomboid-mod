--============================================================================
-- HARMONIE - ROCK N ROLE 1.14.0: the tab "Exchange" (client)
--
-- Left: what can be exchanged (K.Exchange.OFFERS). Right: the chosen one as a
-- picture row (what it takes -> AP), how many lots, one button. What the
-- player has is counted by the server: when the tab opens, with Refresh and
-- after an exchange. An offer with several needs shows them side by side.
--============================================================================

require "HARMONIE_RNR/RNR_Tabs"
local K = HARMONIE_RNR
local C, X = K.Client, K.Exchange
local WIN = K.Window
local W, COL, T = WIN.Class, WIN.COL, K.T
local fh, tw, fit = WIN.fh, WIN.tw, WIN.fit
local S, M, L = WIN.S, WIN.M, WIN.L

C.H.exchange = function(args)
    C.ex = { have = args.have or {}, left = tonumber(args.left), wait = tonumber(args.wait) or 0 }
    if args.done then
        C.exDone = { at = K.nowMs(), ap = tonumber(args.done) }
        C.exLots = 1
        C.tell(T("IGUI_RNR_Msg_exDone", tostring(args.done)))
    end
end
local function n0(v) return string.format("%.0f", v) end
local function texOf(q)
    local k = X.KINDS[q.kind]
    if not k.tex then return nil end
    local ok, t = pcall(k.tex, q)
    return ok and t or nil
end
local function nameOf(o) return o.name and T(o.name) or X.nameOf(o.needs[1]) end

-- "10 Money = 1 AP"
local function rate(o)
    local l = {}
    for i, q in ipairs(o.needs) do l[i] = n0(X.need(q)) .. " " .. X.nameOf(q) end
    return table.concat(l, " + ") .. " = " .. T("IGUI_RNR_Ap_n", n0(X.ap(o)))
end

function W:drawTrade(x, y, w, h)
    if not self.exAsked then self.exAsked = true; C.send("exAsk") end
    local list = {}
    for _, o in ipairs(X.OFFERS) do if X.isOn(o) then list[#list + 1] = o end end
    local lw = math.floor(math.max(260, w * 0.30))
    -- the offers
    local ix, iy, iw, ih = self:zone(x, y, lw, h, "list", T("IGUI_RNR_Ex_offers"), { right = tostring(#list), tip = T("IGUI_RNR_Ex_offers_t") })
    local cur
    for _, o in ipairs(list) do if o.id == self.exOffer then cur = o end end
    cur = cur or list[1]
    if not cur then return self:para(T("IGUI_RNR_Ex_none"), ix, iy, iw, COL.dim) end
    self:scrolled("trade", ix, iy, iw, ih, function(cy)
        for _, o in ipairs(list) do
            local have = C.ex and C.ex.have[o.id]
            local can = X.most(o, have, C.ex and C.ex.left) > 0
            local q = o.needs[1]
            self:tile(ix, cy, iw - 8, 62, X.KINDS[q.kind].icon or "bag", nameOf(o), { tex = texOf(q), sel = o == cur, badge = can and "yes" or nil, c = o == cur and COL.gold or nil,
                sub = rate(o), tip = nameOf(o) .. (o.tip and "|" .. T(o.tip) or ""), fn = function() self.exOffer = o.id; C.exLots = 1 end })
            cy = cy + 68
        end
        return cy
    end)
    -- the chosen one
    local rx, rw = x + lw + 10, w - lw - 10
    local have, left = C.ex and C.ex.have[cur.id] or {}, C.ex and C.ex.left
    local most = C.ex and X.most(cur, have, left) or 0
    local lots = math.max(1, math.min(math.max(1, most), C.exLots or 1))
    local ap = X.ap(cur)
    local bh, big = fh(S) + 14, math.floor(math.max(96, math.min(150, h * 0.22)))
    local zh = WIN.ZONE() + big + fh(M) + fh(S) * 2 + 3 * bh + 58
    ix, iy, iw = self:zone(rx, y, rw, zh, "trade", nameOf(cur), { tip = cur.tip and T(cur.tip) or nil })
    -- what it takes  ->  AP
    local n = #cur.needs
    local arrow = 54
    local cw = math.min(big + 40, math.floor((iw - arrow - 12 * n) / (n + 1)))
    local total = (n + 1) * cw + arrow + 12 * n
    local px = ix + math.floor((iw - total) / 2)
    for i, q in ipairs(cur.needs) do
        local need, there = X.need(q) * lots, tonumber(have[i]) or 0
        local ok = there >= need
        self:tile(px, iy, cw, big, X.KINDS[q.kind].icon or "bag", "x " .. n0(need), { tex = texOf(q), c = ok and COL.text or COL.bad, badge = ok and "yes" or "no", tip = X.nameOf(q) .. "|" .. T("IGUI_RNR_Ex_have", n0(there)) })
        self:txtC(fit(X.nameOf(q), cw), px + cw / 2, iy + big + 6, COL.text)
        self:txtC(fit(T("IGUI_RNR_Ex_have", n0(there)), cw), px + cw / 2, iy + big + 7 + fh(S), ok and COL.good or COL.bad)
        px = px + cw
        if i < n then self:txtC("+", px + 6, iy + big / 2 - fh(L) / 2, COL.gold, L) end
        px = px + 12
    end
    self:icon("to_E", px + 3, iy + (big - 48) / 2, 48)
    px = px + arrow
    self:tile(px, iy, cw, big, "ap", "+ " .. n0(ap * lots), { c = COL.gold, sel = true, tip = T("IGUI_RNR_Ap_have", tostring(K.apHave(C.st))) })
    self:txtC(fit(T("IGUI_RNR_Ex_after", n0(K.apHave(C.st) + ap * lots)), cw + 40), px + cw / 2, iy + big + 6, COL.gold)
    -- how many
    local cy = iy + big + fh(S) * 2 + 24
    local function set(v) C.exLots = math.max(1, math.min(math.max(1, most), v)) end
    local steps = { { "-10", -10 }, { "-1", -1 }, { "+1", 1 }, { "+10", 10 } }
    local sw, mid = 58, 110
    local mw = tw(T("IGUI_RNR_Ex_max")) + 30
    local bx = ix + math.floor((iw - (4 * (sw + 6) + mid + 6 + mw)) / 2)
    for i, q in ipairs(steps) do
        if i == 3 then
            self:rect(bx, cy, mid, bh, 1, COL.dark)
            self:frame(bx, cy, mid, bh, 1, COL.line)
            self:txtC(n0(lots) .. " / " .. n0(most), bx + mid / 2, cy + (bh - fh(S)) / 2, COL.text)
            self:hit(bx, cy, mid, bh, nil, T("IGUI_RNR_Ex_lots", n0(lots), n0(most)), true)
            bx = bx + mid + 6
        end
        local ok = q[2] < 0 and lots > 1 or q[2] > 0 and lots < most
        self:button(bx, cy, q[1], ok and function() set(lots + q[2]) end or nil, { w = sw, h = bh })
        bx = bx + sw + 6
    end
    self:button(bx, cy, T("IGUI_RNR_Ex_max"), lots < most and function() set(most) end or nil, { w = mw, h = bh, tip = T("IGUI_RNR_Ex_maxTip", n0(X.MOST)) })
    -- the one button, in words that say what goes and what comes
    cy = cy + bh + 14
    local parts = {}
    for i, q in ipairs(cur.needs) do parts[i] = n0(X.need(q) * lots) .. " " .. X.nameOf(q) end
    local label = T("IGUI_RNR_Ex_do", table.concat(parts, " + "), n0(ap * lots))
    local can = most >= 1
    local why = not C.ex and T("IGUI_RNR_Wait") or can and T("IGUI_RNR_Ex_doTip") or left and left < ap and T("IGUI_RNR_Ex_dayOver", n0(math.ceil((C.ex.wait or 0) / 3600000))) or T("IGUI_RNR_Why_exNeeds")
    local dw = math.min(iw, math.max(300, tw(label) + fh(S) + 60))
    self:button(ix + (iw - dw) / 2, cy, label, can and function()
        C.send("exchange", { id = cur.id, lots = lots })
    end or nil, { w = dw, h = bh + 8, gold = true, icon = "ic_trade", tip = why })
    cy = cy + bh + 14
    if not can then self:txtC(fit(why, iw), ix + iw / 2, cy, COL.bad) elseif left then self:txtC(fit(T("IGUI_RNR_Ex_day", n0(left)), iw), ix + iw / 2, cy, COL.dim) end
    -- how it works, in pictures
    local top = y + zh + 10
    local rest = y + h - top
    if rest >= WIN.ZONE() + 60 then
        local jx, jy, jw = self:zone(rx, top, rw, math.min(rest, WIN.ZONE() + 110), "book", T("IGUI_RNR_Ex_how"), {})
        local tcw = math.floor((jw - 12) / 3)
        for i, q in ipairs({ { "list", "pick" }, { "trade", "give" }, { "ap", "get" } }) do
            self:tile(jx + (i - 1) * (tcw + 6), jy, tcw, math.min(110, rest - WIN.ZONE()), q[1], i .. ". " .. T("IGUI_RNR_Ex_" .. q[2]), { tip = T("IGUI_RNR_Ex_" .. q[2] .. "_t") })
        end
    end
end

return W
