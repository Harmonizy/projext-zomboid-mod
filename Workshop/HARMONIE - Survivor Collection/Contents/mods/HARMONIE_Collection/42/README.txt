HARMONIE - Survivor Collection
==============================

For other mods: the survival points API (Lua, global HARMONIE_COL)
--------------------------------------------------------------------
Works on the AUTHORITY: single player, or the server in multiplayer.

  HARMONIE_COL.API.points(playerOrUsername)            -> number
  HARMONIE_COL.API.add(playerOrUsername, n, why)       -> true / false
  HARMONIE_COL.API.spend(playerOrUsername, n, why)     -> true when it had enough (taken)
  HARMONIE_COL.API.onChange(function(username, delta, why) ... end)

On a multiplayer client use HARMONIE_COL.API.myPoints() (the last copy the
server sent) to show the number, and send your own client command to your
own server code, which calls spend / add there. Every change is logged as
[HARMONIE_COL][Points] in console.txt and the player's window updates.

The server currency hook (vending machine prices)
--------------------------------------------------
Until a currency is plugged in, shop owners cannot ask for money. Call this
on the server (and on clients, so the editor shows the button) after load:

  HARMONIE_COL.setCurrency({
      name = function() return "Dollars" end,              -- shown in prices
      balance = function(player) return yourBalance(player) end,
      take = function(player, n) return yourTake(player, n) end,   -- true when taken
      give = function(username, n) return yourGive(username, n) end, -- the owner, may be offline
  })

Data
----
World global ModData "HARMONIE_COL": players[username] = { got, pts, earned,
act, cd }, shops[key] = owner. A shop lives on the vending machine object's
modData (HCOL_Shop = { owner, offers }).

Categories are generated from the vanilla item scripts by
tools/gen_collection.py (repo), item types the game does not have are left
out at load ([HARMONIE_COL][Index] line).

All rights reserved -- see LICENSE.txt.
