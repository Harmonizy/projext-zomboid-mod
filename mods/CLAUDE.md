# Notes for Claude

## Pull requests (owner's rule, 2026-12-25)
- Open them ready for review, NOT as a draft.

## Logging (owner's rule, always)
- Every feature or fix writes to console.txt — when unsure, and also when sure,
  because a later edit might break it. The log is how bugs get found in the
  real game.
- GardenToPlate: use `HARMONIE_GTP.Log(tag, fmt, ...)` (prints
  `[HARMONIE_GTP][tag][SP|client|server] ...`). For anything that repeats
  every tick or every frame, use `HARMONIE_GTP.LogOnce(key, tag, fmt, ...)`
  or log only on state changes. Never flood the log every frame or tick.
- Other mods (same idea, each has its own helper):
  | mod | prefix | helper |
  |---|---|---|
  | TheWayToAttack | `[HARMONIE_TWA]` | `TWALog`, `TWALogOnce`, `TWALogErr`, `TWALogName`, `TWALogType`, `TWALogAction(cls, name)` (timed actions), `TWALogMethods(cls, tag, {names})` (window buttons) — `shared/000_HARMONIE_TWA_Log.lua` |
  | HomeMedic = "HARMONIE - How to Survive" (own HM code) | `[HARMONIE_HM]` | `HMLog`, `HMLogOnce`, `HMLogErr`, `HMLogName`, `HMLogType`, `HMLogMethods` — `shared/HARMONIEHomeMedic/000_HM_Log.lua` (bundled EHR / TOC keep their own `[EHR` / `[TOC` prints) |
  | SVU3Sandbox = "HARMONIE - Car for Crash" | `[HARMONIE_SVU3]` | local `log` / `logOnce` per file (`C.log` in SkillCap) |
  | ModernFirearmsSystemFix = "HARMONIE - Mercenary Is Life" | `[HARMONIE_MFSFix]` | local `log` / `logOnce` per file |
  | LifestyleAudioTune | `[HARMONIE_LAT]` | local `log` / `logOnce` per file |
  | LifeWithStyle = "HARMONIE - Life With Style" | `[HARMONIE_LWS]` | `LWS.log(tag, fmt, ...)`, `LWS.logOnce(key, tag, fmt, ...)` -- `shared/HARMONIELifeWithStyle/LWS_Core.lua` |
  | RockNRole = "HARMONIE - ROCK N ROLE" | `[HARMONIE_RNR]` | `K.log(tag, fmt, ...)`, `K.logOnce(key, tag, fmt, ...)` (K = HARMONIE_RNR) -- `shared/HARMONIE_RNR/RNR_Core.lua` |
  | HowToSurviveLite = "HARMONIE - How to Survive LITE" | `[HARMONIE_HTSL]` | `H.log(tag, fmt, ...)`, `H.logOnce(key, tag, fmt, ...)` (H = HARMONIE_HTSL) -- `shared/HARMONIE_HTSL/HTSL_Core.lua` |
  | PerfProbe | `[PerfProbe` | the mod itself is a log |
- A log line must never break the game: read item / player names through
  the safe helpers (`TWALogType(item)`, `HMLogName(p)`, ...), never
  `item:getFullType()` directly inside a log call.
- Log: load or setup results (counts), every network message that is
  rejected or dropped, fallbacks taken (a missing API, a pcall failure),
  user actions in our windows, and first-time / daily summaries.

## Vanilla B42 reference (look things up, don't guess)
- `mods/_VanillaReference_B42/` -- lookup lists made from the game's own
  scripts: `items_index.txt` (every item type + English name),
  `food_index.txt` (nutrition, EvolvedRecipe), `evolvedrecipes_index.txt`,
  `evolvedrecipe_ingredients.txt` (what may go into each recipe, `|Cooked`),
  `craftrecipes_index.txt`, `tags_index.txt`. Read its README.txt.
- Check every vanilla item type, tag or recipe name there before using it.
- `raw/` (the vanilla files themselves) is gitignored on purpose: the repo
  is public. Rebuild with `build_index.py` after a game update.

## Known traps (each one already broke the real game once)
- `item:hasTag("base:x")` with a STRING: B42 wants an `ItemTag` object. It
  throws, and the game writes the exception to console.txt even inside
  pcall -- every frame if it is in a render path (GTP 0.13.4, 1618 times).
  Look item types up instead (GTP `HARMONIE_CookTagItems.lua`, generated
  from `tags_index.txt`), or use `ItemTag[...]` / `ItemTag.get(ResourceLocation.of(...))`.
- `getText(key, ...)` with fewer arguments than the text's `%N` ("Missing
  arguments"). No bare `%` in translations.
- `%` on a NEGATIVE number: Kahlua cuts toward zero, `-1 % 33` is -1 (plain
  Lua and lupa say 32), so `list[(i - 2) % n + 1]` is nil for i = 1. This
  stopped the whole skill tree of ROCK N ROLE 1.0 - 1.10.0 from drawing and
  taking clicks (owner's screenshot 2026-12-25). Add n first, or write
  `i == 1 and n or i - 1`. The test harness (rnr_harness.py) emulates it now.
- `next()` does not exist in Kahlua (the game's Lua): "Object tried to
  call nil" every tick (Life With Style 0.2.0). Test emptiness with
  `for _ in pairs(t) do ... end`. The lupa mock tests set `next = nil`.
- `local T = { f = function() return T.x end }`: inside its own
  constructor the local T does not exist yet, so T is the GLOBAL (nil) --
  "attempted index of non-table" (UIKit HMFont, settings window 2026-10-20).
  Declare first: `local T; T = { ... }`.
- Never `transmitModData()` from a client; MP stats and zombie health live
  on the server (`isClient()` = remote client).
- A PR that is merged is finished: check its state before pushing more.
- A firearm with an ammo type of a MOD (`AmmoType = efk:...`, anything
  `AmmoType.register`ed) crashes the game on its first shot in B42.20:
  `IsoBulletTracerEffects.createEffect` NPE, "isoBulletTracerEffectsConfigOption
  is null" -- tracer presets exist only for the ten vanilla ammo types and are
  read from the game's own media/effects, never a mod folder (MIL 0.7.3,
  Requiem_cat). Guns take vanilla ammo types; MIL's
  `shared/HARMONIE_MIL_AmmoCheck.lua` lists any left at game start.
  The three left on mod ammo (MTL30, interceptor crossbow, Flamethrower) are
  out of the world loot with their own ammo (`server/zzz_HARMONIE_MIL_RemovedLoot.lua`,
  MIL 0.7.4); keep Base.GrenadeAmmo (the under-barrel launchers use it).
  bolter_cat too (0.7.5).
- MIL sounds: a name that is neither a `sound` script (MIL or vanilla) nor a
  file in `media/sound/` is silent with no error. An empty `SwingSound = ,`
  fires silently unless `AWCWF_GunShotProfiles[<type>]` exists
  (`EFK_Gun_Shot_Profiles.lua`; aliases at its end). `MountOn` names are
  matched exactly (`MG338_cat` is not `mg338_cat`). AmmoCheck logs guns with
  no shot sound and magazines that are not items (MIL 0.7.5).
- An automatic gun whose CyclicRateMultiplier sits in the engine's no-bullet
  zone (1.8 - 2.9, or 1.4 -- upstream notes in EFK_Exact_RPM.lua) swings and
  plays its shot sound while the trigger is held but fires ONE bullet per
  press (owner 2026-11-17, MP5). The seven that had it (MP5, Kriss Vector,
  AN-94, EMP, Groza, QBZ-192, Minigun: script 1.8 / 1.9, RPM band cyclic 8.0)
  are 1.75 in the scripts and 1020 RPM (cyclic 6.8) in EFK_Exact_RPM since
  MIL 1.0.5; `shared/HARMONIE_MIL_CyclicGuard.lua` (+ tools/ours) DoParams
  1.75 back if another mod overrides it and fixes a held gun still in the
  zone (logged). A new automatic gun: script cyclic below 1.8 and an RPM
  under 1076.
- A second mod that defines the same item types and loads LATER wins: the
  owner's MP server also ran the original `ModernFirearmsSystem`, which put its
  efk: ammo types back on our guns (Requiem crashed again, 2026-10-24). MIL
  0.7.7 warns when it is on and puts our vanilla ammo types back with
  `DoParam` (`shared/HARMONIE_MIL_AmmoTypes.lua`, generated from our scripts).
  Check the mod list in the console (`loading <id>` lines) first.
- Vanilla's `ISTimedActionQueue` CLEARS the whole queue when one action turns
  invalid: anything chained behind it (a wait action that calls the next step)
  is gone and the flow hangs. GTP cooking (0.13.14) has an OnTick watchdog
  (`CookFlow.F.watch`: no progress 8 s + character idle -> carry on, 3 times,
  then failed "stuck"); never disable a Cancel button during such a chain.
- A B42 ModOptions tick box can read back its old value after
  `setValue(false)` (TWA settings window could never untick, 0.73.5):
  `TWAOptions.set` reads it back, writes `.value` / the page's tick box, and
  if it still does not take keeps the value itself (wrapped getValue +
  onChange). Logged as "did not take".
- Calling a method a Java object does not have (`scriptItem:getSwingSound()`)
  logs "Object tried to call nil" with a stack trace even inside pcall (MIL
  0.7.5 AmmoCheck: 142 per load). Test `obj.method` first.
- `OnWeaponHitCharacter(attacker, target, ...)` fires for EVERY hit -- zombies
  and players too, on the attacker's game, the nearby clients and the server.
  LWS 0.7.5 called `target:getAnimalType()` on zombies: an exception on every
  zombie hit for everyone near it (LWS 0.7.6). Animal checks go through
  `LWS.isAnimal` / `LWS.isPetAnimal` (`instanceof(o, "IsoAnimal")` + method test).
- `ISToolTipInv:render()` hooks: other inventory mods render the tooltip with
  `self.item` that is NOT an InventoryItem (Inventory Tetris Grand Master's
  StackTooltips: a stack). `item:getFullType()` on it logs every frame (TWA
  0.73.4). Check `instanceof(item, "InventoryItem")` / `instanceof(item,
  "Food" | "HandWeapon")` before any method call.
- The game REUSES one context-menu object for every right-click (EHR even
  clears `context.origin` itself): a flag set on `context` stays for every
  later menu. LWS 0.6.1-0.7.11 marked `context.lwsPetMenu` and the pet menu
  never showed again. Mark the OPTION you added (`opt.lwsPetMenu`) and scan
  `context.options` -- that list is cleared each time (LWS 0.7.12).
- A line that STARTS with "(" after a complete statement --
  `(A or B)(x)` -- is "ambiguous syntax (function call x new statement)" in
  the game's Lua 5.1 parser: the whole file fails and in MP the client is
  thrown out while connecting (HM 1.0.2 EHR_FlyerHook.lua:308, owner
  2026-11-12). Lua 5.4/5.5 accepts it, so a lupa `load()` check missed it.
  Check with `lupa.lua51` + `loadstring` (scratchpad loadcheck.py does now),
  and call through a named local instead.
- A function that calls a `local function` defined LOWER in the same file
  calls a nil GLOBAL (Lua binds locals at compile time): "Object tried to
  call nil" -- every frame in a tooltip (GTP 1.1.0 buildPrepLines ->
  isPossiblyFood, 671 errors on hover in MP; fixed 1.1.1). The syntax check
  does not see it: define helpers above their first use.
- In the game a Lua string is a JAVA string: a Thai letter is ONE char and
  `s:byte(i)` gives its code point (~3600). UTF-8 byte patterns such as
  `"[\194-\244][\128-\191]*"` never match it -- plain Lua / lupa tests see
  bytes and pass. GTP 1.8.0's note counter did not count Thai, the hub's
  BN.clusters dropped every Thai letter of a word wider than the line. Walk
  characters with a code > 255 = one char, else a UTF-8 lead byte + tail
  (hub `HARMONIE_Banner.nextChar`, GTP `CookNotes.chars`, HM_Surgery charLen).
- `ipairs({ a, b, c })` stops at the first nil: GTP 1.8.0's note window added
  its buttons that way and got NONE in write mode (owner: "can't close").
  Loop over a list of names / keys instead.
- `getCell():getVehicles()` in B42 has size() but NO get(i): "Object tried
  to call nil" on `list:get(i)` (CFC 2.0.0 window, every refresh -- a
  player's error counter reached 1000). Find cars from the squares around
  the player (`sq:getVehicleContainer()`, dedupe -- a car covers several
  squares), or test `list.get` first.
- A Java getter that takes an argument, called with none ("expected 1
  argument, got 0"), is logged even inside pcall. When probing getters by
  name, remember a failed one and never call it again (CFC 2.0.1 `num`).
- A sandbox-options.txt option block missing its closing "}" swallows every
  option after it (HTS MultiplierConfig.ProstFamiliarity, found 2026-12-09).
  After editing a sandbox file, check that { and } balance and never nest.
- The game picks a translation TABLE by the key's PREFIX: a "ContextMenu_"
  key is looked up only in ContextMenu.json, "UI_" in UI.json, "Tooltip_" in
  Tooltip.json, "Sandbox_" in Sandbox.json. Kept in IG_UI.json it shows as
  its raw key (owner's screenshot 2026-12-18: "ContextMenu_LWSV_Look"; the
  TWA debug menu, GTP collection hand-in, LWS vending and ENE right-clicks
  had the same fault; LWS's UI_options_ ModOptions labels too). Fixed by
  `mods/split_contextmenu.py <mod folders>` (moves those prefixes from
  IG_UI.json to their own file, EN + TH); texts_lws.py and texts_evt.py run
  it after writing IG_UI.json. Mock tests that read IG_UI.json must also
  read ContextMenu.json. LWS 1.6.2, TWA 1.8.21, GTP 1.14.1, ENE 1.4.1.
- B42 sprite properties (PropertyContainer) are read with `props:has(k)` /
  `props:get(k)` -- `Val(k)` is the B41 name and does not exist. LWS
  vending read the container type with Val, so every sprite looked like
  "not a vending machine" and placing said "no machine look found" even
  after an admin picked one (owner 2026-12-18, LWS 1.6.3:
  `LWSV.propVal`). TWA's customNameOf still asks for Val (guarded: it just
  returns nil).
- An item's ConditionMax is NEVER saved or sent by B42 (dropped / boxed /
  loaded = a new object at the script's max, its condition cut to it). The
  highest sharpness is condition / max (head / head max with a head) and
  getSharpness() CUTS the sharpness to it for good -- the tooltip and
  getCriticalChance() call it. Never raise a max without the amount.
  There is NO setHeadConditionMax: the head's max is the item attribute
  HeadConditionMax (item:getAttributes():putFromScript(Attribute
  .HeadConditionMax, "70") -- an integer STRING). DoParam does not reach
  attributes once the scripts are loaded: write the script's template
  (getComponentScriptFor(ComponentType.Attributes):getTemplateContainer()).
  An MP client's syncItemFields (hotbar) overwrites the SERVER's condition,
  head and whole ModData. All in TWAWeaponState (TWA 1.8.23); a mock item
  must behave like that (scratchpad test_wstate1823.py).
- A Lua syntax error kills the whole file with one console line and no other
  sign (HM_Settings.lua, 2026-10-10 to 10-23: settings rows gone). Before a
  release, load every changed .lua once (lupa `load()` is enough).


- NEVER wrap `new` of a timed action of the game with "..." (2026-12-27, broke MP
  for everybody but the host: RNR 1.3.0 - 1.18.0 "take in hand", HTSL 0.3.0 - 0.8.3
  "drink from a sink"). In MP the game makes the action again on the server from
  the parameters of `new`, found by their NAMES: a wrapper must repeat every name
  of the original, or better wrap getDuration / start / serverStart / isValid /
  complete instead. Single player shows nothing of it.

## HARMONIE Hub (shared by our mods)
- Master copy: `mods/_HarmonieHub/` -- edit there, then
  `bash mods/_HarmonieHub/install.sh` (copies it into GTP, TWA, HomeMedic,
  SVU3, Modern Firearms and MFS `tools/ours`, Life With Style). The copies must stay
  identical: the game loads one copy of a path.
- Register every right-click handler of ours through it:
  `Events.OnFill...ContextMenu.Add((HARMONIE_Ours or function(f) return f end)(handler, "TAG"))`
  -- its options get the H icon and stay together (tag `"debug"` = last).
- Hub 5 (owner 2026-12-26: "a sub menu for every mod"): HARMONIE debug > the
  mod > its options. `Hub.debugGroup(id)` finds the mod of a registered id
  (Hub.DEBUG_CARD, else the card with that id); no card = the third argument of
  `HARMONIE_RegisterDebug(id, fn, name)`. `add(label, fn, "folder")` = one sub
  menu deeper. Sandbox values stay on top.
- `Hub.CARDS[i].accent`: each card in its mod's window colour (Hub 3).
- Admin / -debug only things go in the HARMONIE debug right-click
  (`Hub.onDebugMenu`); a new window of ours gets a card in `Hub.CARDS`
  (with `need` when it needs a target first), a new sandbox page a line in
  `Hub.NAMESPACES`.
- Every mod is 1.0.0 since 2026-11-12 (owner's 1.0.0 list: MP-safe items,
  items from body / bags / boxes in the room, admin things in the debug
  menu, an "open a tab" right-click, settings in the window AND sandbox).
- Hub texts (IGUI_HUB_*): master copy `_HarmonieHub/translate/{EN,TH}.json`;
  install.sh merges them into each mod's IG_UI.json
  (`tools/merge_translate.py`). Never edit IGUI_HUB_ keys in a mod.
  LWS's `tools/texts_lws.py` reads the master too.
- Hub 4 (1.0.0): right-click anywhere > "HARMONIE: open a tab" (H icon,
  first in our block) > each mod (card) > its tabs with the window's own tab
  icons -- `Hub.TABS[id]()` lists { id, key, icon }, `Hub.OPEN_TAB[id](p, tab)`
  opens one (GTPGuide.open(p,nil,tab) / TWACraftUI.window:setTab /
  HealthPanelInstance:setActiveTab / HSVU.window.tab / HMLWorkbench.instance:
  setTab / LWSWindow.open(p,tab)). A new window: add both.
- `shared/000_HARMONIE_Reach.lua` (hub, was HM_Reach): where an item may come
  from -- inventory + bags, every container in the player's ROOM (<= 12
  tiles, same z; 1 tile counts anyway), outdoors <= 3 tiles; floor bags.
  MP: only the server changes a world box (clientMustNotTouch / notePending /
  serverMissing -> "HARMONIE_Reach"/"Missing"); `bring(p, item)` walks to a
  far box (`walkTo`, luautils.walkToContainer) then transferIfNeeded. Used
  by How to Survive (HM_Reach = HARMONIE_Reach), TWA (TWASources.get adds
  the room's containers), GTP cooking (CookCore K.containers + CookFlow
  F.bring), MIL parts (W.installReach wraps getReachableContainers + walks
  before addAttachmentButton's transfer).
- Settings window server rules (UIKit `HARMONIE_SettingsUI.addServerRows(rows,
  {namespaces})`): each mod's gear window ends with its sandbox options --
  tick / step / choice rows reading the live value; admins (Hub.isAdmin)
  change them through Hub.setOption + Hub.applyAll (MP: sendToServer).
  Called as `(HARMONIE_SettingsUI.addServerRows or function(r) return r end)`.
- Admin things live in the debug menu only (1.0.0): TOC = ONE window per
  player (`HM_OpenTOCAdmin`, client/TOC/Admin.lua, settings-window rows);
  GTP vitamin admin for another player = HARMONIE_RegisterDebug("GTP");
  TWA weapon debug = the hub's "weapon in hand" (inventory option removed).
  In-window admin tools stay in their windows (TWA craft admin buttons, LWS
  Give tab -- also reachable from the debug menu).
- MIL item changes in MP (1.0.0, `shared/HARMONIE_MIL_NetItems.lua`, also in
  tools/ours): the original adds/removes items on the client in battery
  in/out, grenade launcher + under-barrel reload, repair kit, ammo bag and
  ChangeMagzine (gun replaced). On an MP client these send
  "HARMONIE_MIL_Items" ops (batteryIn/Out, consume, repair, bagIn/Out,
  swapGun); the server changes its copy and sends it (sendAdd/Remove/
  sendItemStats); the client only updates what it shows. SP unchanged.
- Admin test button (1.0.1, owner: "ในทุกหน้าต่างและแท็บให้มีปุ่มที่แอดมินสามารถกด
  เพื่อทดสอบ"): hub `shared/000_HARMONIE_AdminTest.lua` + `media/ui/HARMONIE_icon_test.png`
  (tools/gen_test_icon.py). `AT.decorate(WindowClass, {mod, tab(win), rect(win),
  player(win), ctx(win)})` draws a flask left of the header buttons (admins /
  -debug only) and opens `AT.open(mod, tab)` = settings-window rows of the
  tests registered with `AT.register(mod, tab | "*", {{key, fallback, run}})`.
  World changes are server ops (`AT.serverOp` / `AT.send`): the server runs
  them only for a sender with access level / role admin (or server -debug).
  Built-in ops: give {items}, skill {perk, level}. Per mod: HM
  `shared/HARMONIEHomeMedic/HM_AdminTests.lua` (hm_* ops call
  EHR.ServerCommands.*; on someone else's window args.target = their online
  id), TWA `client/HARMONIE_TWA_AdminTests.lua` (TWAAdminGrant.request),
  GTP `client/HARMONIEGardenToPlate/HARMONIE_GTP_AdminTests.lua` (VitData.Set),
  SVU `shared/HARMONIESVU3PartWear/HARMONIE_SVU3_AdminTests.lua` (svu_repair /
  svu_wear), MIL `shared/HARMONIE_MIL_AdminTests.lua` (+ tools/ours; mil_ammo /
  mil_parts / mil_condition on the gun in hand), LWS
  `client/HARMONIELifeWithStyle/LWS_AdminTests.lua` (AdminGrant /
  AdminGachaGrant). A new tab: register its tests under its tab id.
- Diagnose -> medicine (HM 1.0.6, owner "วินิจฉัย ให้ไปต่อที่ใช้ยาเลย ไม่ต้องหายาเอง"):
  "Use medicine" button in the diagnosis result window (success) and on a
  diagnosed illness's row (C.shortcuts action "medicine") ->
  `client/HARMONIEHomeMedic/HM_MedPick.lua`: medicines whose
  Database `treats` has the illness, found with HM_Reach.each (body, bags,
  room boxes), carried first; CanUseMedication checked every 2 s (reason
  shown, Use off); Use = EHR.MedicationAction.QueueUseMedication (carried) or
  HM_Reach.bring + EHRMedicationAction (box). Someone else's window -> EHR's
  Administer Medication (consent). Texts UI_HomeMedic_MedPick_* --
  UI_HomeMedic_Med_* belongs to the Medication Handbook, do not reuse it.
- Surgery tab (1.0.1, owner): every operation can be OPENED (view only when
  the patient has no indication: the prep checklist on every body part it
  can be done on, `opts.viewOnly`, Start off); Start works only with an
  indication (the server's S.evaluate checks again).
- Next-step banner (2026-11-16, owner's UX/UI plan, Phase 1): hub UIKit
  `HARMONIE_Banner.draw(ui, x, y, w, state, text, font)` -> height used (0
  when off). States READY / MISSING / LOCKED / IN_PROGRESS / COMPLETE /
  INFO_ONLY = a word chip (IGUI_HUB_State_*) + colour, max 2 lines; Thai
  wraps on whole letters (vowel / tone marks stay on their letter, เ แ โ ใ ไ
  go with the next, `BN.clusters`). Off switch = commonRows tick "hints"
  (Zomboid/Lua/HARMONIE_Hub_Hints.txt, this computer). Used on top of: GTP
  every tab (cook: pick > check > cook from F.run / plan.ready + reasons),
  SVU every tab (locked reason; upgrades = install in the game's window),
  MIL every tab except 3D inspect (its view covers the page), LWS every tab
  (trade: agree states + "offer changed, both agreements taken back" for 15 s
  when rev changes while you had agreed). Hub cards: `want` line (what you
  come to do) + small "How it works" button -> `guideTab` (gtp overview,
  others guide). TWA tooltips already describe Stop / Cancel / Incomplete /
  Finish exactly; HM / TWA pages got no banner yet (absolute layouts).
- Right-click > "HARMONIE: open a tab" > each mod row shows the H in that
  mod's colour (owner 2026-11-17): `media/ui/HARMONIE_H_<card id>.png` from
  `tools/gen_h_icons.py` (recolours HARMONIE_H.png to each `Hub.CARDS`
  accent -- keep its ACCENT list in step); the gold H if a file is missing.
  The owner turned DOWN the "symbols instead of words / text on hover" rework
  of the same day (PR #101 kept only this) -- ask before redoing the UI text.
- Every right-click option of ours wears its MOD's coloured H (Hub 5.2,
  owner 2026-11-22): HubBoot `B.iconFor(tag)` maps the HARMONIE_Ours tag to
  the card picture (B.TAG_CARD: GTP gtp, TWA twa, HM hm, SVU svu, MFS / MIL
  mfs, LWS lws -> media/ui/HARMONIE_H_<id>.png); HUB and "debug" keep the
  gold H, a missing picture falls back to it. The option-pool hook clears
  any of our H pictures (`B.isOurIcon`) from a reused option. A new mod tag:
  add it to B.TAG_CARD.
- Action bar (Hub 5.3, owner 2026-11-24: "our windows cover the vanilla
  progress bar -- show doing / started / done"): `client/HARMONIE_ActionBar.lua`
  -- while any of our windows is open (AB.anyOpen: GTPGuide.window,
  TWACraftUI.window, EHR.UI.HealthPanelInstance, HSVU.window,
  HMLWorkbench.instance, LWSWindow.isOpen) and player 0 runs a timed action,
  a bar at the top centre shows "Doing: <name>" + % (getJobDelta), then
  "Done" (green, reached >= 95 %) or "Stopped before the end" (orange) for
  2 s. Names IGUI_HUB_Act_<class> (hub translate), else the class name made
  readable. Mouse handlers return false. A new window: add it to anyOpen.
- (GONE since 2026-12-12: the Inventory Helper below is now the mod
  HARMONIE_TIF -- see "TETRIS IS FUN". HARMONIE_InvHelper.lua and the
  HARMONIE_inv_tab_* pictures were removed from the hub and every mod; the
  hub card "inv" shows only when HARMONIE_TIF is loaded and opens it.)
- Inventory Helper (hub, 2026-11-28, owner: "buttons to manage my items and
  the boxes, a search, anything easier" -- chose search + quick stack + grid
  sort + favourite lock, a separate window, first as a new mod, then "put it
  in the HARMONIE Hub"): `client/HARMONIE_InvHelper.lua` (HARMONIE_InvHelper,
  window HARMONIE_InvHelperUI), card "inv" (teal, HARMONIE_H_inv.png), tabs
  search / stack (media/ui/HARMONIE_inv_tab_*.png, scratchpad
  gen_inv_tabs.py), texts IGUI_HUB_Inv_*, in AB.anyOpen. Search: one
  HARMONIE_Reach.each walk (inventory + bags + the room's boxes) grouped by
  type + container, filter all / on me / boxes; "Take" = vanilla
  ISInventoryTransferAction to the main inventory (Reach.walkTo a far box
  first); the star = vanilla item:setFavorite on carried items. Quick stack
  (IH.planStack / runStack): a carried item (main inventory; bags' contents
  only when ticked) goes to the box holding the most of its type while
  getEffectiveCapacity - getCapacityWeight leaves room; never moved:
  favourite, equipped / worn / attached slot, bags (counts shown as "kept").
  Scope "INV" (Refresh rule: window open, Refresh, afterActions). GTP
  1.10.0, TWA 1.6.0, HTS 1.3.0, SVU 1.2.0, MIL 1.2.0, LWS 1.2.0.
  Grid sort (tab "sort", GTP 1.10.1 / TWA 1.6.1 / HTS 1.3.1 / SVU 1.2.1 /
  MIL 1.2.1 / LWS 1.2.1), only with Inventory Tetris (mod id
  INVENTORY_TETRIS; IH.tetris() requires InventoryTetris/Model/
  ItemContainerGrid + ItemStack + Data/TetrisItemData + TetrisItemCategory).
  Read from Tetris' source (owner's zip, NOT in the repo): Tetris has NO
  sort of its own; ItemContainerGrid.FindInstance(cont, playerNum) (else
  CreateTemp) -> .grids; an ItemGrid keeps persistentData.stacks (modData:
  x, y, isRotated, itemIDs, count, itemType, category; persistentData also
  holds searchLog -- change only .stacks), width / height include
  BonusGridSize, _rebuildStackMap() rebuilds the cell map, _sendModData()
  queues Tetris' own sync (TetrisClient.queueModDataSync; skipped while
  TetrisClient.suppressSync). IH sortGrid: skip floor / proximity /
  isUnsearched(playerNum) grids; merge same types with grid:gatherSameItems
  ONLY when no stack holds a favourite (its merge may pull from any stack it
  counts as the same, GMT mixed groups too); stacks with a favourite stay
  put; the rest packed first-fit row by row (rotated when that fits), order
  IH.CAT_ORDER (food, healing, ammo, magazine, ranged, melee, attachment,
  clothing, container, book, entertainment, seed, key, misc, moveable,
  corpse animal) > name > bigger first. The whole layout is planned first;
  nothing is written unless every stack fits ("nofit" -> left as it was).
  Buttons: "sort everything on me" (main inventory + carried bags) and one
  per container (carried bags, the room's boxes). Messages
  IGUI_HUB_Inv_SortDone / IGUI_HUB_Inv_Sort_<why>. Mock tests: scratchpad
  test_sort.py / test_inv.py.
- Right-click switches (Hub 5.5 / GTP 1.12.3 / HTS 1.3.11 / LWS 1.5.4, owner
  2026-12-09: "a sandbox setting for each; open a tab off, health check on,
  nutrition off, pet on, take the other right-clicks out"): each switch is
  defined in ONE mod's sandbox file (a second copy would be listed and saved
  twice -- SandboxOptions.addCustomOption only appends):
  HARMONIE_GardenToPlate.RightClickOpenTab (false; read by the hub in every
  mod: Hub.openTabMenuOn -- a server without GTP has no switch, menu off),
  HARMONIE_GardenToPlate.RightClickNutrition (false, Hotkeys) and
  .RightClickCooking (false, CookContext stove / fridge shortcut),
  HomeMedic.RightClickExamine (true, EHR_MPExamination; nil = on; Draw
  Blood keeps its own entry), LifeWithStyle.RightClickPet (true,
  PM.menuOn: OnClickedAnimalForContext + the ground menu). The owner kept
  every FUNCTIONAL ground right-click (wash hands / heat-stroke bath, herb /
  hive search, cauterize on a stove, draw blood, tend a placed fruit tree)
  and every item right-click (medicine, bandage, saw, gems, gun parts...).
  Each gate logs once when it hides its entry. Mock test: scratchpad
  test_rightclick1123.py.
- Character tab + window hotkeys off by default (Hub 5.6, owner 2026-12-09,
  same PR): HARMONIE_GardenToPlate.CharacterTab (false) -- Hub.characterTabOn
  gates the HARMONIE tab the hub adds to the character info window
  (ISCharacterInfoWindow.createChildren wrapper returns after orig). Hotkeys
  that OPEN a window are off unless their mod's switch is on:
  GTP HotkeysOpenWindows (nutrition / guide keys; the admin key stays),
  HomeMedic.HotkeysOpenWindows (the medical JOURNAL key only -- the health
  window key H always works again, owner same day: "bring back H opening
  the health window like before"; EHR_KeybindManager gates only
  IsToggleJournalKey, the EHR_MedicalMonitorUI H fallback has no gate; mock
  test scratchpad test_hkey1312.py), TWA HotkeyOpenWindow (gen_sandbox.py,
  CraftTrigger), HARMONIE_SVU3PartWear.HotkeyOpenWindow, LifeWithStyle
  .HotkeyOpenWindow. Each logs once when it swallows a key. Mock test:
  scratchpad test_rightclick1123.py.
- Hub 5.7 (2026-12-10, MIL 2.0): the "mfs" card has no gun check any more
  (IGUI_HUB_NeedGun gone, heldGun removed), texts MFS_Desc / MFS_Want /
  DebugMIL say Fitness, Hub.NAMESPACES keeps only
  HARMONIE_ModernFirearmsSystemFix ("Mercenary Is Life: Fitness"). GTP
  1.12.4, TWA 1.8.12, HTS 1.3.13, SVU 2.1.4, LWS 1.5.6, MIL 2.0.0.
- Life With Style's right-click and window title are "แฟชั่นและไอเท็มกาชา" /
  "fashion and gacha items" (1.0.0, owner).

- Lists refresh by a BUTTON, never by themselves (owner 2026-11-21: "the
  recipes in the GTP tab keep refreshing as if searching -- a refresh button,
  nothing automatic, in every mod"). Hub `client/HARMONIE_Refresh.lua`:
  `HARMONIE_Refresh.gen(scope)` / `bump(scope, why)` / `afterActions(scope,
  player, why)` (one bump when that player's action queue has been empty
  for SETTLE_MS 1 s -- MP item changes arrive after the action) / `label()` /
  `tip()`; texts IGUI_HUB_Refresh(_Tip). A list scan keeps its result while
  `gen(scope)` is the same -- NO time-based re-scan. Scope goes up only on
  the window opening, its Refresh button, or one of OUR actions there.
  GTP 1.9.0 cooking tab (cookScan; button right of the page chips; prepare /
  add-to-dish -> afterActions), TWA 1.4.0 (header "Refresh" left of the gear;
  ownsBase, practice-cell CheckEligibility, procedure DescribeAll, bag
  candidates, unfinished-item scan, guidedData, bag add-on page scan, gem
  socket weaponOk / ownedGems; craft start / cancel / incomplete / finish and
  every step -> afterActions; TWASources' own 1 s cache stays for the
  actions), MIL 1.1.0 parts tab (also rescans when the gun's fitted parts
  change -- read from the gun), SVU 1.1.0 (header "Refresh"; rows read on
  open / car change / Refresh, no 2 s), HTS 1.2.0 surgery checklist (button
  left of Start; Start checks again) and medicine picker (no 2 s). Left as
  they are: state that is not a search of items (HTS diagnosis findings,
  surgery-tab indications, vitamin panel layout, LWS -- server data).
- Stale lists glow (Hub 5.4, owner 2026-11-27: "the bag could not be picked
  because I had not pressed Refresh -- people will think it is a bug";
  choice: glow the button, still no auto rescan). `HARMONIE_Refresh`:
  R.serial goes up on a change of player 0's own items (signature: item
  count + weight, worn, attached, hand items; checked every 750 ms ONLY
  while AB.anyOpen()) or OnClothingUpdated -- NOT OnContainerUpdate (fires
  for every world container, would always glow). R.stale(scope) = serial
  newer than the scope's last bump; R.glow(ui, x, y, w, h, scope) draws a
  pulsing gold frame inside the button; R.tip(scope) puts
  IGUI_HUB_Refresh_Stale first. Wired: TWA (TWANeatButton.refreshScope),
  GTP cook tab, HTS medicine picker + surgery checklist (ISButton render
  wrap), MIL parts tab (both copies), SVU header. GTP 1.9.6, TWA 1.5.6,
  HTS 1.2.10, SVU 1.1.3, MIL 1.1.3, LWS 1.1.8. A new Refresh button: call
  R.glow after drawing it and use R.tip(scope).
- RULE for any wrapper of a Java-exposed global (sendServerCommand,
  sendClientCommand, ...): forward with varargs `function(...) return
  orig(...) end`, NEVER a fixed list like (a1, a2, a3, a4). Java picks the
  overload by the exact argument count, and a padded nil makes a 3-argument
  call (String, String, table, nil) -> "No implementation found for function:
  sendServerCommand" and the packet is NOT sent. Hub 5.1 (GTP 1.8.8, TWA
  1.3.4, HTS 1.1.3, SVU 1.0.9, MIL 1.0.12, LWS 1.1.4, 2026-11-21) fixed this
  in the packet meter after it broke other mods' server commands (Waterpipes,
  Blackout Predators, RealWorldZ Vehicle Ownership in the owner's console).
- Packet meter (Hub 5, 2026-11-20, owner: "anything that sends too fast or
  can loop -- players get kicked"): `shared/000_HARMONIE_NetMeter.lua` wraps
  sendClientCommand / sendServerCommand ONCE (global flag) and only COUNTS by
  module/command: "[HARMONIE_Hub][NetMeter] client: X/Y sent 20 times within
  1 s" (once per 30 s per command) + a 10-minute top-5 when one went over 300.
  Counts other people's mods too. The audit that day fixed: MIL casings
  (world items added / moved / removed per shot -> CASING_PER_SEC 4 per
  player, CASING_MAX_ACTIVE 16, client sends <= 4 a second, impact sound
  only to the shooter, no broadcast), GTP vitamin sync (whole store sent on
  EVERY Set/Add -> one send per character per second, VitData.SYNC_GAP_MS),
  HTS full medical-state sync (EHR.SafeTransmitModData on the server marked
  and sent once per 250 ms per player -- TAKEN BACK in HTS 1.3.12, owner:
  "like the original": it sends at once again). Checked and
  fine: TWA damage numbers (8 a second both sides), LWS sweep (10 s, sends
  only on change), pet anim (on change), EHR RequestSync (on events), MIL
  NetGuard (1.0.10), per-frame logs (all Once / state-change).
- Server load pass (2026-12-11, owner: "optimise every mod -- tick only when
  used, the server is taking load"). Audit of every OnTick / OnPlayerUpdate a
  server runs (scratchpad tickscan.py lists them with their first lines):
  GTP, MIL, SVU, hub and the HM_* files already had a real-time gate (1-45 s)
  and do nothing between. Changed:
  * EHR Concussion / Insomnia / PainkillerAddiction ran TWICE per player
    (OnPlayerUpdate -- every update of every player on the server -- AND an
    OnTick sweep), each with a new player list, pcall and game-clock read,
    only for UpdateTracking's own game-time gate to say "not yet". Now ONE
    OnTick pass every EHR.<mod>.SWEEP_MS (Concussion 200, the others 1000;
    players 0-3 in SP / split screen); OnPlayerUpdate stays defined but is
    not registered. Game-time gates inside unchanged. HTS 1.3.14.
  * EHR_Professions OnPlayerUpdate (traits, scalpel master on both hands, a
    new table each update): once per EHR.Professions.CHECK_MS 500 per
    player, inventory restore scan every SCAN_MS 4000 (was 120 updates).
  * Inventory walks for every player in ONE frame -> one player per tick
    from a queue, then the timer again: LWS sweep (S.ensure, 10 s), Frockin /
    Tomb convert (10 s; Frockin 1.0.1, Tomb 1.1.5), TWA bag upkeep (server,
    5 s; TWA 1.8.13). SP paths unchanged.
  * LWS Gacha (1 s): the Guardian layer is looked for in worn items only
    while an armour capsule is on, or once per player object
    (G.noProxy weak table; a relog checks once again).
  Each logs one "Perf" line. Left as they are (by design every tick, need a
  measurement before touching): EHR Disease SyncVanillaFoodSickness (POISON
  spikes), BodyTemperature heat adapter, KnoxCure infection suppression,
  CorpseSickness / Food / Environmental tick counters. Measure with
  HARMONIE_PerfProbe on the server (top handlers by ms every 10 s). Mock
  test: scratchpad test_perf1211.py.
- Server load pass 2 (same day, owner: "do as much as you can"). Measured
  with a MOCK SERVER PROFILER (scratchpad perf_harness.py + perf_mock.lua:
  loads a mod's shared + server Lua -- MODE=client: shared + client -- with a
  universal Java mock, runs N ticks at 10 a second with P players and prints
  per handler: CPU, calls, mock Java calls; LINES=1 adds Java calls per
  source line). A dedicated server runs at 10 ticks a second
  (GameServer.FPS = 10, decompiled 42.20.2), so EHR's "60 ticks ~ 2 s" is
  6 s there. Results (10 players): HomeMedic 918 Java calls a tick before,
  290 after; GTP 18, LWS 3, TWA 1, MIL 5 -- HomeMedic is the load.
  * `shared/ExtensiveHealth/000_EHR_Perf.lua` (loads before every EHR file;
    EHR_Main requires it): EHR.Perf per-tick memo -- modData, stats,
    bodyDamage, worldHours, alive / dead (dropped at OnPlayerDeath),
    onlineId, username (kept per object), isServer / mpClient (per session),
    isLocal(player) (getSpecificPlayer 0-3 once a tick), perTick(f) for
    one-argument id helpers. Before the first OnTick every call asks the
    game (loading). Tick stamps per player + prune every 3000 ticks (the
    game's Lua may not honour weak tables). Every EHR shared / server file
    (not AutoTests) uses it: `player:getModData()` -> `EHR.Perf.modData(player)`,
    the same for getStats / getBodyDamage / getUsername / isAlive / isDead and
    `getGameTime():getWorldAgeHours()` -> `EHR.Perf.worldHours()`; the six
    getPlayerId / GetPlayerKey helpers are wrapped with perTick. New EHR
    code: use EHR.Perf too. A mock test that loads one EHR file must load
    000_EHR_Perf.lua first (test_asperg / examconsent137 / offline136 /
    perf1211 do).
  * Concussion: the body snapshot (every part, twice) only while a
    concussion can start: in / just out of a car, z >= 1, a pending window,
    or highestZ - z >= FALL_DROP_FLOORS (highestZ sticks at the top floor
    until a fall is seen).
  * MP client OnPlayerUpdate (fires for every player near you): EHR
    Medication (server check first), Professions, Insomnia / Concussion /
    Painkiller wrappers, LastChanceEpinephrine, TOC ExpActions use
    EHR.Perf.isLocal -- no game call for someone else. TWA GemEdge (1.8.14)
    has its own once-a-tick list of local players (it also used to touch
    OTHER players' weapons on your client).
  * EHR_WatchBattery (client OnPreUIDraw, every UI frame): the worn +
    carried items walk for a watch every CLOCK_CHECK_MS 500; the clock is
    still shown / hidden every frame.
  * GTP CookRefund (1.12.5): each player object checked once, the list
    forgotten every 60 game minutes (was every online player every minute).
  HTS 1.3.15. Mock test: scratchpad test_perfmemo1211.py.
- Amputation only on a bitten part (HTS 1.3.15, owner 2026-12-11: "the
  cut-arm option shows only on the body part that was bitten"):
  TOC CutLimbInteractionHandler `isLimbBitten(patient, limb)` = that limb's
  own body part `bitten()`. The saw's inventory submenu lists only bitten,
  uncut limbs (none: one greyed ContextMenu_Amputate_NoBite line, EN / TH
  in Translate/*/ContextMenu.json); the health panel body-part menu (yours,
  a patient's, the stump menu's cut-higher too -- all go through addToMenu)
  and dropping a saw on a part need a bite there. Cutting ABOVE a bite
  (forearm for a bitten hand) is not offered -- owner's word was "only".
  Hidden options are logged once per player + limb. Mock test: scratchpad
  test_ampbite1315.py.
- Owner's server log with PerfProbe (2026-12-12, 18 windows of 10 s,
  frames 10/s steady, mod Lua 11-16 ms a frame): RWZ_ColonyCore ~78 percent
  (four RWZSkillTree / Lineage OnTick handlers, 0.8-3.6 ms a frame each),
  rwz_npc_core 5, RWZAnimalOwnership 5, Dynamic Outposts, cheolsspecialinfected,
  Blackout Predators; of ours only LWS DiscordGachaBridge reached the list
  (0.4 ms per 10 s). Not our mods to change. The server also runs a
  "com.pzoptimizer" Java patch (LuaEventPatches in the stack traces).
  The one error of ours: B42 BodyDamage has NO getInfectionLevel /
  getTemperature / setTemperature / setInfectionLevel (decompiled 42.20.2;
  scratchpad untrusted_vsrv/BodyDamage.java). HM_HealthLog vanillaCauses
  called them (stack trace at every health line) -> stats ZOMBIE_INFECTION
  / TEMPERATURE; the spoiled-blood fever (EHR_ServerCommands
  applyServerSpoiledBloodReaction, EHR_Transfusion ApplySpoiledBloodReaction)
  never happened -> TEMPERATURE stat (old methods only if present);
  setInfectionLevel guarded. Audit of every `bodyDamage:` / `bd:` call in
  our mods against BodyDamage's public methods: the rest exist or are
  guarded by a method test. HTS 1.3.15. Mock test: scratchpad
  test_healthlog1315.py.
- LWS 1.5.8 (owner 2026-12-11: "fashion pieces should say their ID in the
  dress tab"): Win:tile `opts.idText` = the piece id, small and dim top
  left (cut before the count badge); hover adds IGUI_LWS_PieceId ("ID: %1
  (piece #%2)", the uid); the dress search matches the id and "#uid".
  Text in tools/texts_lws.py. Mock test: scratchpad test_lwsid158.py.
- New Dawn set: LWS 1.1.3 (owner): all four = +30 percent MORE -> 50 percent
  in all (SET_FULL_BONUS 0.30).

## The Way To Attack (TWA)
- Rare ores (TWA 1.5.0, owner 2026-11-22: "epic คือ อีลู elite คือโอริ
  legendary คือบราเดียม"): Elunium (อีลูเนียม) = EPIC (Epic bar, Make_GemFine,
  bag tier 3 / add-ons tier 3), Oridecon (โอริเดคอน) = ELITE (Elite bar,
  Make_GemRadiant, bag tier 4), Bradium (บราเดียม) = LEGENDARY (Legendary bar,
  Make_GemPure, bag tier 5). Hand-edited in HARMONIE_TWA_RecipeData.lua (its
  generator is not in the repo) + TWABagUp B.ORE.
- Forge by rarity (TWA 1.5.0, owner): a step with forgeTier asks for the
  forge of the RECIPE's tier, not its own -- `TWAProcedures.ForRecipe(proc,
  recipe)` (cached copy, logged once): Junk..Rare none, Epic Primitive (1),
  Elite Forge (2), Legendary / Prototype Advanced (3), "or better"
  (FORGE_BY_TIER). Used by tryPerformProcedure, the step details, the guided
  view and TWA_PerformProcedureAction (4th arg recipeId). Practice keeps the
  step's own forgeTier. A recipe with no stats tier keeps it too.
- One gem of each TYPE per weapon (TWA 1.5.0, owner): `TWAGemSocket.dupeKey`
  -- doInsert refuses (server), the socket page dims those gems and the
  button says IGUI_TWA_Socket_SameType. The same socket may still take a
  better gem of the same type.
- Craft button (TWA 1.0.3, owner): a base / extra item card whose item some
  recipe MAKES (`recipeMaking`: result map, keepType gem recipes excluded)
  shows "Craft" -> `TWACraftWindow:jumpToRecipe` (craft page, search cleared;
  locked while a recipe is under way). Rects in `self.craftLinks`.
- Guided craft mode (TWA 1.0.6, owner's HARMONIE_TWA_Guided_Mode_Redesign_TH.txt):
  `client/HARMONIE_TWA_GuidedCraft.lua` is a VIEW over the craft tab, default
  OFF since 1.8.8 (`TWAWorkbench.guided`, "guidedOn=" in HARMONIE_TWA_Window.txt
  -- the old "guided=" key is not read -- gear-window tick only; the
  bottom-right switch is gone; switching never starts / stops a craft). Scene derived every frame (`guidedSceneOf`): PREPARE /
  PREPARE_RESUME / WORK / STEP_BUSY / FINISH / BUSY (center action) / LOCKED /
  PRACTICE -- no stored step number. Left card = header + hub banner + focus +
  ONE primary button (notes above it), right card = the recipe's steps only
  (click = `guidedPick`), bottom bar = back / "Manage craft..." (modal: pause =
  onIncompleteButtonClicked, cancel asks again = onCancelButtonClicked) /
  view switch. Every button calls the old handler; `selectedProcId` follows
  the step shown. Suggested step: running > picked > first not done and met >
  first not done (no fixed order -- the game has none). DescribeAll + item
  counts cached 750 ms (`guidedData`). Step result lines come from
  `window.lastProcResult` / `lastProcStopped`, set in tryPerformProcedure's
  onComplete / onEnd (the only controller change). Drawn buttons live in
  `self.guidedHits`, cleared at the top of renderBody. Helpers exported as
  `TWACraftUI.H`. Texts IGUI_TWA_G_*. Not done yet (plan P1/P2): "Available"
  as the default recipe filter, recipe cards "ready to start" vs "ready for
  every step", first-time-only hints (the hub banner + its hints switch are
  used instead), usability test.
- NEVER remove or skip a TWA procedure minigame (owner 2026-11-17, "ห้ามเอา
  ขั้นตอนการทำมินิเกมออก"): every step goes onConfirmProcedure ->
  tryPerformProcedure -> TWAMinigame.play -> the word -> the timed action.
  Only the player's own "minigames off" setting gives Excellent (as before).
- TWA lag fix (1.0.8, owner: "opening the craft window makes every other UI
  lag", long-standing): TWASources.get (client) keeps a scan 1000 ms and
  walks the items ONCE into `Multi:index()` (byType + all); count / first /
  countEval / forEachItem read it (server: plain container calls, no cache).
  Before, each question walked every item of every box in the room in Lua --
  per recipe row, per base card, per frame, and for EVERY recipe on a list
  refresh. Also: unfinished-item scan only on the recipe pages / empty craft
  tab, every 2 s; procedure details DescribeAll kept 500 ms; the practice
  grid's CheckEligibility per cell kept 750 ms; `S.isBookmarked` and
  findIncomplete test hasModData() first (getModData() makes a table on
  every item). An index over 15 ms logs "item index: N items ... took M ms".
- TWA 1.0.9 / LWS 1.0.5 (owner 2026-11-18): no right-click "Craft Weapon"
  (inventory + world) and no right-click "fashion and gacha items" -- the
  hub's HARMONIE: open a tab does it (TWA's "Continue" on an unfinished
  weapon stays). TWA has no "Craft" tab BUTTON (W.TABS starts at weapons):
  the craft page opens from a recipe / "back to the craft under way";
  setTab("craft") still works. Tab "Modify" is "ติดตั้งอัญมณี" / "Socket gems"
  (tab, socket window, its right-click, guide).
- TWA crafted weapons x2 durability was 1.0.9 only; 1.0.10 took it back
  (owner 2026-11-18): `TWAGemSocket.undoDurability` -- a weapon with
  md.TWA_Durability gets the script max (+ gems) again and its condition
  divided by that factor, once; run from applyDamage (equip, swing, game
  start for every carried crafted weapon). Toughness tiers: script
  ConditionMax > 5 / 10 / 15 / 20 as always.
- TWA 1.0.11 (owner 2026-11-18): Finish needs only every step done -- no
  quality gate (canFinish; sandbox MaterialNeedsGood is no longer read).
  Advanced view: overall quality shows its average "(2.67)" and a line under
  the step grid with the cut points (Bad < BadBelow, Good, Excellent >=
  excellentCut incl. the crafter's skill bonus). Guided header: no progress
  bar (it covered the sub line).
- TWA 1.0.12 (owner 2026-11-19): "open with the vanilla crafting window" is
  W.followVanilla in HARMONIE_TWA_Window.txt ("followVanilla=1"), OFF by
  default, ticked in the craft window's settings page; VanillaCraftLink
  V.enabled() reads it. The ModOptions tick box followVanillaCraft is no longer
  read. Root bug: settings oget was `O.get and O.get(id,d) or d`, so a false
  value read back as the default true -- never write and/or with a boolean
  value; oget now checks nil.
- TWA 1.2.0 (owner 2026-11-20, replaces 1.1.0's Tomb bag crafting -- Tomb's
  bags are LWS fashion now): BAG UPGRADES, `shared/HARMONIE_TWA_BagUpgrade.lua`
  (TWABagUp) + `client/HARMONIE_TWA_BagUpgradeUI.lua` (tab "bagmod" + hotbar).
  * 86 wearable vanilla bags (B.BAGS, from container.txt: back, satchel,
    webbing, fanny, ammo strap, shoulder holster). md.TWA_BagTier 0..5,
    md.TWA_BagUps = "type;type" (a STRING -- no table holes), md.TWA_BagBase =
    the bag's first values (captured once, never again).
  * Recipes (tab "bags", categories BagUp / BagTier, scopeOf -> "bags"): 35
    items TWA_BagUp_* (7 kinds x 5 tiers: cap +1..5, wr +2..10, run / combat
    +0.005..0.025, weight -0.1..0.5, attachS / attachL +1 hotbar slot), steps
    BagCutN + BagSewN; 5 tier recipes Make_BagTierN (keepType + bagTier,
    steps BagSewN + BagFitN). Every step of tier N = Tailoring N (owner: same
    ceiling as forging, Blacksmith 1..5), time N*10+10, minigames incision /
    suture / wrap (client Minigame.lua loop). T3/T4/T5 base2 = Oridecon /
    Elunium / Bradium (same order as Epic / Elite / Legendary bars).
  * Tier recipe base must be the bag at tier N-1, EMPTY, not worn / not on the
    hotbar, not unfinished (CraftState.baseOk -> TWABagUp.tierBaseOk; Start
    removes the base, so items inside would be lost). Finish ->
    TWABagUp.finishTier (same type, md copied, tier N, colour restored from
    snapshotItem's new `tex`); no break, no grade reveal. Unfinished bag ->
    capacity 0 (apply sees md.TWA_Incomplete).
  * Rules: item tier <= bag tier; slots = tier; the same item type once per
    bag (same kind from another item is fine); removing a capacity item is
    refused while the contents would not fit; removal returns the item with
    10 + 9 x Tailoring percent (100 at 10), else lost. Caps: cap 50, wr 95,
    run / combat 1.00, weight >= 0.1.
  * MP: client "bagUp" {op install|remove}, server re-checks everything,
    answers "bagUpSync" (md) / "bagUpMsg" (reason key). The game does not
    save an item's own capacity / WR / speeds -> TWABagUp.apply on server and
    clients every 5 s, after each change, in a wrapped
    ISInventoryTransferAction.isValid (bags in boxes / on the floor) and on
    OnRefreshInventoryWindowContainers. Setters are tested before use; the
    admin test "BagUpProbe" logs which exist (UNVERIFIED in game:
    setRunSpeedModifier / setCombatSpeedModifier on InventoryContainer).
  * Hotbar: our own slot types TWABagS1..10 / TWABagL1..10 (attachments
    COPIED at runtime from SmallBeltLeft/Right, HolsterRight/Left). Wrapped
    ISHotbar:haveThisSlot answers yes for the slots worn bags give (so
    refresh does not drop them), ISHotbar:refresh adds the missing ones after
    the original; a signature check every 2 s forces a refresh when attach
    upgrades change. No vanilla code is copied (repo is public).
    UNVERIFIED in MP: whether the server accepts an attach to our slot types.
- TWA 1.2.1 (owner 2026-11-20):
  * No crafted weapon above the vanilla Katana's DPS 8 (8-8, speed 1):
    master_forged x5 7.5-10.1 -> 7-9, apoc_tactical_longsword 8-9 -> 7.5-8.5
    (scripts TWA_weapons_r23 / MWP1 + RecipeData Stats). Grade does not
    change damage; gems (+0.0..0.5 each) can still lift a weapon past 8.
  * Tiers (TierTooltip tierFromDps, exported TWATier.fromDps): Junk < 0.25
    < Common < 0.5 < Uncommon < 1 < Rare < 2 < Epic < 4 < Elite < 7 <=
    Legendary <= 8 < Prototype. Only Elite / Legendary moved (were < 8 / < 10)
    so every baked Stats tier stays right.
  * Zombie drops (`shared/HARMONIE_TWA_ZombieDrop.lua`, server / SP,
    OnZombieDead -> zombie inventory): TWA_MaterialLump ZombieDropLump 5 %,
    TWA_Gemstone ZombieDropGemstone 2.5 % (1.2.2, owner; sandbox, logged).
  * 1.2.2: gems never change the TIER -- TWAGemSocket.tierDamage(item) = live
    damage minus the gems' bonus; TierTooltip and the socket page judge the
    tier on it (the damage / DPS shown stay the real ones). Gem max: S grade
    5 + 1 special sockets x Pure +0.5 = +3 min and max -> DPS + 3 x speed
    (Legendary 8 -> 11).
  * Ore cost: a recipe whose base2 is Oridecon / Elunium / Bradium takes
    sandbox OreCost (20) of it (one option per ore since 1.7.5): S.base2Qty / base2Count / base2Ok /
    takeExtraBase2 (CraftState). Start checks the whole count, takes the
    chosen one + qty-1 more; snapshot base2.n; Cancel gives n back;
    Incomplete keeps n in TWA_OrigBase2. UI cards "Have: 5 / need 20"
    (IGUI_TWA_HaveNeed), guided row, list availability, AdminGrant gives the
    missing number.
- MIL 1.0.9 (owner 2026-11-20, a player thrown out twice while shoving
  zombies; console: ~110 "EquipPacket.set get invalid arguments" in the 7 s
  before, one every 2 frames): MFSTwoHandGripFix's watchdog put the weapon
  back in an emptied off-hand every 3 frames with no limit -- each is an
  equip packet. Now guns only (isRanged), never while shoving / attacking /
  staggered / on the floor / climbing, one restore per 1.5 s, and 3 restores
  within 15 s that do not hold -> stop 60 s (logged). Not proven to be the
  only source of that flood (other mods equip too).
- TWA 1.2.4 (owner 2026-11-20; 1.2.3's x5/8 damage + cuts were taken back,
  the stats restored from before it): cuts Junk < 0.25 < Common < 0.5 <
  Uncommon < 1 < Rare < 2 < Epic < 3.5 < Elite < 5 <= Legendary <= 6 <
  Prototype (TierTooltip, EPS: a DPS on a cut is the upper tier). Our Epic /
  Elite / Legendary weapons (54) moved into the new bands in a straight line
  (Epic 2..4 -> 2..3.5, Elite 4..7 -> 3.5..5, Legendary 7..8 -> 5..6;
  min / max x the same factor, 0.01) -> counts unchanged 3 / 33 / 80 / 30 /
  19 / 6; Rare's band did not move. Vanilla Stats tiers re-baked (vanilla
  Katana DPS 8 = Prototype). Procedures and the base2 bar of a recipe are
  FIXED lists in RecipeData (made once from durability / wear / push-back /
  knockdown, the bar from the tier then) -- nothing reads the tier at run
  time, and every weapon kept its tier. Gems +3 x speed -> 9 at most.
  G.syncScriptDamage (applyDamage): an older copy of OUR weapon without gems
  / override gets the script damage. DamageShare: the client caps itself at
  RATE_PER_SEC. Material Lump weight 2.0 -> 1.0 (owner).
- TWA 1.2.5: Material Lump stack 5 under Inventory Tetris (the owner's
  server runs it; vanilla has no stack limit) --
  `shared/HARMONIE_TWA_TetrisCompat.lua` calls
  TetrisItemData.registerItemDefinitions({ [type] = { width = 1, height = 1,
  maxStackSize = 5 } }) at load and OnGameBoot, ONLY when that function
  exists. The API shape is from memory (the mod's source was not readable):
  the console says registered / not loaded / no such function (and lists
  TetrisItemData's functions) -- check it on the server.
- MIL 1.0.10 (disconnect while shoving, second pass): the console's flood is
  "EquipPacket.set get invalid arguments" -- equip / attach packets for items
  the server cannot match. MIL draws gun parts and shields with FAKE items
  attached to the body (EFK_RenderPart TempNilItem, InitShield
  RenderPartItem), from OnPlayerUpdate: InitShield attached a new one EVERY
  update (and for every other player's update too); RenderPart removed and
  re-attached the parts whenever the gun model was missing for a frame (it
  flickers in a shove). Now `client/000_HARMONIE_MIL_NetGuard.lua`
  (MILNetGuard.allow(tag, n): 6 calls a second for all of ours in MP, one
  bigger batch allowed first in a second, held-back counts logged once a
  minute; isLocal(player)); InitShield attaches only when shield / place /
  pose changed; RenderPart: local player only, parts off only after the model
  is missing 1 s, a rebuild at most once a second; the grip watchdog uses the
  budget too. A clean cure would draw these without fake attached items.
- TWA 1.3.0 (owner 2026-11-20, bag UX round):
  * Tabs: the bar shows only "Weapons" / "Bags" (W.MAIN_TABS gWeapons /
    gBags); a main tab opens a CHOOSER page (W.CHOOSER, big cards:
    weapons / materials / modify / guide; bagitems / bagtiers / bagmod /
    bagguide). Every page under it gets "< Back" at the left of the tab bar
    (W.parentOf: craft / practice -> its recipe list, else the chooser).
    setTab ids stay (hub, W.TABS); new ids bagitems / bagtiers (bag list with
    filter BagUp / BagTier) and bagguide (guide chapter Bags). Window opens on
    gWeapons.
  * Add-on page (TWABagUpUI) laid out like the gem page: bags left (+ rules),
    the bag large + one slot per tier + values base > now > with the picked
    add-on in the centre, add-ons in a grid on the RIGHT card; hover a stat /
    add-on / slot = what it does (IGUI_TWA_BagUpStatTip_*). Pick + button
    "Fit add-on" / pick a filled slot + "Take out".
  * One add-on per KIND per bag (canInstall -> IGUI_TWA_BagUp_SameKind); a bag
    that already had two of a kind keeps them.
  * Tooltip (TierTooltip -> TWABagUp.tooltipLines): an upgraded bag shows its
    tier, md.TWA_BagBy (who raised it, set in finishTier) and each add-on with
    its maker (md.TWA_BagUpBy "name;name", same order as TWA_BagUps; the
    add-on's TWA_CraftedBy, given back on removal); an add-on item shows its
    effect and the rule.
  * Bag tier recipes: the craft page / guided row lists EVERY bag at hand
    (bagCandidates, TWAPicker rows `disabled` with the reason / `info`); the
    picked bag is kept by id (window.bagPick) and pickItems takes exactly it.
  * Steps: BagSew1..5 are Basic / Double / Reinforced / Cross Stitch /
    Advanced Load-Bearing Stitching (B.STITCH: thread or twine, 2 thread,
    thread + sinew, 2 sinew, 2 aramid; any needle T1-2, metal needle T3+).
    Each kind has its own step (B.KIND_STEP: BagPocket / BagCompress / BagPad /
    BagRivet / BagTrim / BagLoop / BagHolster 1..5, Tailoring T); an add-on
    recipe = BagCut + BagSew + its kind step. Recipes carry `bagKind`; the
    bag list has a filter per kind (BagK_<kind>).
  * "Base DPS" is "Average damage" = (min + max) / 2 (craft page, gem page);
    the tier still uses that x attack speed.
- TWA 1.3.1 (owner): a bag TIER recipe is sewing (BagSew + BagFit); an
  ADD-ON recipe is cutting: BagCut1..5 = Basic / Pattern / Precision /
  Multi-Layer / Complex Structural Cutting (B.CUT: rag or denim + any cutter;
  then scissors with 2 denim / 2 leather strips / small leather + 2 denim /
  medium leather + 2 leather strips) + the kind's own step. No stitch in an
  add-on recipe any more.
- TWA 1.3.2 (owner: hold a flashlight like vanilla's ALICE belt -- first a
  separate 8th kind, then "merge it into the small slot"): no new kind. The
  small slot TWABagS1..10 = vanilla SmallBeltLeft/Right attachments + the
  ones of WebbingLeft/Right it lacks ("Webbing" = FlashLight_AngleHead(_Army),
  model place "Webbing Left/Right Walkie"). Vanilla facts (owner's zip in
  mods/_VanillaReference_B42/raw/hotbar, gitignored): Bag_ALICE_BeltSus
  provides SmallBeltLeft;SmallBeltRight;WebbingRight;WebbingLeft; Torch /
  HandTorch have NO AttachmentType (no slot holds them). The console line
  "hotbar: ... small slot takes: ..." lists the kinds.
- TWA 1.5.3 (owner 2026-11-27: "can't pick the bag although it is off the
  hotbar"): an item can keep its attached slot number after leaving the
  hotbar (moved into a box / bag). `TWABagUp.inUse` counts a hotbar slot only
  for an item lying directly in a character's own inventory (container with
  no containing item, parent IsoGameCharacter) and, when the character has
  getAttachedItems():contains, only if that list has it; a stale slot is
  logged once per item ("treated as free"). An upgraded bag is still the
  SAME vanilla item type (finishTier AddItem(snap.type)) -- only modData,
  the stats B.apply sets and the tooltip lines under vanilla's are ours.
- TWA 1.5.4 (owner: "Inventory Tetris shows no grid in a tier-upgraded
  bag"): finishTier copied EVERY modData key of the old bag onto the new
  one, other mods' data about that bag included (Inventory Tetris keeps its
  grid data on the item). Now only "TWA_" keys are copied (the rest logged
  as "not copied") and the new bag gets md.TWA_BagFresh. B.apply takes the
  non-TWA_ keys off a tiered bag without TWA_BagFresh ONCE, both sides
  (logged with the key names -- tells which key Tetris uses).
  CONFIRMED from Inventory Tetris 42.20 source (owner's zip, Workshop
  3775513231, NOT in the repo): a bag's grid lives in
  item:getModData().gridContainers[<inventory type>] = { stacks }, plus
  lastServerTime and TetrisUUID (= the item's ID); the server takes a
  client grid sync only when its lastServerTime equals the stored one
  (else it sends a "correction" back). Tetris grid size = container
  definition keyed "<container type>_<capacity>", cached for the session
  and calculated from capacity + weight reduction for an unknown key (so a
  capacity add-on gets a computed grid; an unfinished bag at capacity 0
  gets an empty one). TetrisItemData.registerItemDefinitions(pack) is real
  (client file; pack = { [fullType] = { width, height, maxStackSize } }),
  as TWA's TetrisCompat assumed.
- TWA 1.5.5 (owner: "the bag could not be picked because I had not
  pressed Refresh -- people will think it is a bug"): opening the bag
  chooser (openBagChooser, craft page + guided row) is a click that looks
  again: TWASources.forget + bagCandCache cleared + TWACraftUI.lookAgain
  ("bag chooser opened"). The 1.5.3 stale-hotbar-slot check stays.
- TWA 1.5.7 (owner's console 2026-11-27: Inventory Tetris "Expected a
  table" at ItemGrid:_validateStackList line `pairs(stack.itemIDs)`, every
  time a bag was shown): CraftState copyPlain stopped 4 tables deep, and
  Tetris keeps md.gridContainers[type].stacks[i].itemIDs 5 deep -- every
  snapshot / give-back / TWA_OrigBase copy kept the stacks but lost their
  itemIDs. Now copyPlain goes 12 deep and BOOKMARK_KEYS also skips
  gridContainers / tetrisLockTime / TetrisUUID (per-item data of another
  mod). `TWABagUp.repairTetrisGrid(item)` removes a Tetris grid that has a
  stack without an itemIDs table (malformed data only, logged): run on every
  container in a player's inventory (B.maintain walk, server + client, 5 s)
  and on bags in the inventory window (OnRefreshInventoryWindowContainers
  begin + end); a client repair sends "tetrisFix" {id} so the server cleans
  its copy too (else Tetris' server sends the broken grid back as a
  "correction"). Tetris mod source: owner's zips (Workshop 3775513231),
  NOT in the repo.
- TWA 1.5.8 (owner: "make the bag add-ons fit Inventory Tetris" -- "some
  kinds"): Tetris' grid = definition "<type>_<capacity>". 70 of our 86 bags
  have none (Tetris calculates 2 cells per capacity + a weight-reduction
  bonus up to 4, cached per key for the session) -> the capacity add-on
  already grows them. 16 have a hand-made shape (fanny packs, rifle /
  shotgun cloth cases 7x2, golf bags 18, fishing basket 6, shoulder holster,
  ammo straps): a capacity add-on changed the key and lost the shape.
  `TWATetris.ensureBagGrid(item, baseCap, newCap)` (TetrisCompat, client
  only, called from B.apply) registers "<type>_<newCap>" = the hand-made
  shape + rows on its widest grid (2 cells per point; grids below move down)
  through TetrisContainerData.registerContainerDefinitions, once per key,
  logged ("bag grid ..."). B.apply also runs at the inventory window's
  refresh "begin" so the key exists before Tetris builds the grid. In MP
  Tetris keeps vanilla carry weight (capacity) -- the cap add-on still
  matters there. Weight reduction / speed / weight / hotbar add-ons do not
  touch the grid (WR changes a calculated grid only by its cached bonus).
- TWA 1.7.0 - 1.7.4 (owner 2026-11-29 / 30):
  * RE-GRADE: `shared/HARMONIE_TWA_Regrade.lua` (TWARegrade). Cost by the
    weapon's TIER (1.7.4, one or two ores; 1.7.0 was "5 of its bar", 1.7.2
    one ore), RG.COST_BY_TIER = list of { item, qty }: Junk / Common
    Elunium 1, Uncommon Elunium 5, Rare Elunium 7, Epic Elunium 10 +
    Oridecon 5, Elite Oridecon 10, Legendary (+ Prototype) Oridecon 10 +
    Bradium 5. RG.check -> ok, why, rows { item, qty, have }, tier; nothing
    is taken unless every row is there (a short take gives all back). Tier =
    TWARecipeData.Stats[result].tier, else its recipe bar's tier
    (RG.TIER_OF_BAR), else Rare (logged once). Bookmarked (in-craft) ores
    never counted / taken. RG.doRegrade (authority: SP, MP server "regrade"
    {id, token}) takes the ores, rolls TWACraftState.rollGrade(md.TWA_Quality),
    md.TWA_Regrades + 1, gives back gems of sockets the new grade lacks (sp
    too when no longer S), applyDamage; answers "regradeSync" {ok, grade,
    gems, token, n} (client copies, bumps Refresh "TWA"). Button left of the
    socket page's confirm button ("Re-grade (3/10, 5/5)" / "(free)",
    TWAGemSocketUI.regradeState on the Refresh rule), ISModalDialog Yes/No,
    then TWAGradeReveal finds the weapon by the new md.TWA_CraftToken. Texts
    IGUI_TWA_Regrade_* (tier names stay English, like the tooltip).
  * Grade chances (1.7.2, replaces round 17's 3-grade pools 10 / 30 / 60):
    S.GRADE_TABLE percent of S A B C D E F per overall quality (1.7.3) --
    Excellent 15 25 50 6 3 1 0, Good 1 3 15 25 50 6 0, Bad 0 1 3 6 15 25 50.
    Sandbox STRING options GradeTableExcellent / Good / Bad ("15/25/50/...",
    split by / , ; or space -- no comma in the default, the sandbox file may
    split on it), weights over their sum; not 7 numbers -> the built-in row
    (logged). GradeChance1..3 / GradeOutsideChance are gone.
    tools/gen_sandbox.py now has a string type (S) -- it is the source of
    sandbox-options.txt / ConfigDefaults / Sandbox.json: edit it, run it.
  Mock tests: scratchpad test_regrade174.py, test_regradeui174.py.
- TWA 1.7.6 (owner 2026-12-01: "thread should be used by its amount, not the
  whole spool, in TWA's bags"): a consume slot may carry `uses = true` --
  qty then counts USES of a drainable (Thread 20 a spool, Sinew / Aramid
  thread 10, Twine 5; vanilla UseDelta 0.05 / 0.1 / 0.2). Procedures:
  usesOf / countUses / haveFor (CheckEligibility, DescribeAll carry
  `uses` in the req) and consumeUses (part-used spools first, UseAndSync
  else Use, an emptied spool removed, a non-drainable = one use; logged
  "[Consume] took N use(s)"). TWASources Multi:allOfType(t). B.STITCH now
  2 / 4 / 3+2 / 4 / 4 uses (tier 1-5). AdminGrant: a by-uses slot grants one
  spool. CraftUI TWAProcScrollList.qtyText: " 4 uses (3/4)"
  (IGUI_TWA_UsesN EN "%1 uses", TH "%1 ครั้ง"). Mock test: scratchpad
  test_threaduses176.py.
- TWA 1.7.7 (owner 2026-12-03: "sandbox settings for what the re-grade
  uses"): 24 integer options Regrade<Tier><Ore> (tiers Junk Common Uncommon
  Rare Epic Elite Legendary Prototype x Elunium / Oridecon / Bradium, 0..100,
  0 = not needed, all three 0 = free), own page "TWA 4. Re-grade cost"
  (HARMONIE_TWA_Regrade), generated by tools/gen_sandbox.py (REGRADE_TIERS =
  1.7.4's table as defaults). RG.costFor reads SandboxVars (RG.TIER_KEY /
  ORE_KEY / sandboxKey), an option with no value falls back to
  RG.COST_BY_TIER; a cost that differs from the built-in one is logged once
  ("tier N (Name) cost from the sandbox: ..."). The button / tooltip / ask
  texts already show the live cost. Also in the gear window's server rows
  (namespace). Mock test: scratchpad test_regrade177.py.
- TWA 1.8.0 (owner 2026-12-04: bring "Ragnarok Weapons" -- Workshop
  3845934624, by Fen, owner has permission -- into TWA with its pictures,
  models and features; NO loot and NO crafting except TWA's own).
  `tools/gen_ragnarok.py <RagnarokWeapons/42/media>` writes everything
  (rerun replaces it): 27 weapons TWA_Rok* (plain TWA_RokX, Damascus
  TWA_RokXDamascus -- the original's keys swapped those for knife / bowie /
  katana), models TWA_Rok_* + sounds TWARok* (module Base, the game's FMOD
  events), icons Item_TWA_Rok* (named after OUR key), weld repair
  craftRecipes TWA_WeldRepairRok{Small,Medium,Large}[Damascus] (category
  Repair, repair only), RecipeData recipes + Stats between the "Ragnarok
  weapons" markers, Translate EN/TH Tooltip.json + Recipes.json (new files)
  and TH ItemName. Not brought: the Smithing Manual, the Forge / Fold
  vanilla recipes, the loot table and its sandbox option.
  * Stats = the original's (BaseSpeed 1.2 on all but Breaker 1.08), except
    the katanas (owner "Legendary cap"): 8 / 8.8 -> 4.67 / 5.0 = DPS 5.6 /
    6.0. Tiers: 11 Rare (knives, bowies, hatchets, frost axes, smithing
    hammer, mace, Halligan), 10 Epic (war axes, Breaker, spiked club,
    spears, poleaxes, Sword, Kukri), 4 Elite (Damascus Sword / Kukri, both
    longswords), 2 Legendary (katanas). Bar = the tier's Material Bar.
  * Recipes: a plain weapon starts from a Material Lump, a Damascus one from
    its plain weapon (the old "fold"); procedures from the rules engine
    (gen_new_weapons.procedures) -- SurfaceCoating / AnnealMetal are used for
    the first time (Rok wear chance up to 90, Damascus knife crit 60).
  * Features: 1.8.0 had TWARok (Damascus edge + weld repair recipes); 1.8.1
    moved both to gems (below) and removed them from the Rok weapons. Tags
    kept: Breaker = sledgehammer + choptree, Smithing Hammer = smithing /
    ball-peen hammer, Halligan = crowbar + removebarricade, Spear = fishing
    spear, knives / Kukri = sharp knife, axes chop trees.
  * S.baseOk (all recipes): a weapon with gems in its sockets is never a base
    (Start uses the base up and the gems would be lost) -- take them out
    first (1.8.1: written with a pairs loop -- 1.8.0 used next(), which
    Kahlua lacks; see Known traps). Mock test: scratchpad test_rok180.py.
- TWA 1.8.1 (owner 2026-12-04, on top of 1.8.0 before it shipped):
  * FoldDamascus (พับเหล็กดามัสกัส): the top Toughness step, ConditionMax >
    25 (owner picked > 25). A weapon with "Damascus" in its name is ALWAYS
    above, every other weapon at or below: Felling Axe 27 -> 25, Double Bit
    Axe 32 -> 25, Damascus Hunting Bowie 18 -> 30, the 11 Damascus Rok
    weapons 13..18 -> 26..30 (gen_new_weapons.fold_cond / FOLD_LINE). Step:
    hammer + tongs, 3 charcoal / coke + 1 Half Steel Bar, Blacksmith 3, forge
    by recipe tier, minigame Strike "forge". gen_new_weapons.py is STALE for
    damage (1.2.4 hand-rescale) -- never rerun it; its three weapons were
    edited by hand.
  * GEMS (owner's table, then "every gem a + value, not a percent"):
    G.GEMS { short = { {key, PURE value, mode} } }, G.STEP Raw 0 / Refined .2
    / Cut .4 / Fine .6 / Radiant .8 / Pure 1. Flat at Pure: Ruby min + max
    +0.5, Spinel min +0.75, Zircon max +0.75, Sapphire crit +10, Garnet crit
    dmg +1.0, Emerald range +0.15, Aquamarine push +0.3, Tourmaline
    knockdown +1, Amethyst wear 1:N +20, Opal endurance -0.2, Peridot weight
    -0.5 (never below 0.1), Alexandrite tree + door +10, Tanzanite speed
    +0.05, Diamond max condition +100. Jade Edge 0.5 and Topaz Weld 1.0 stay
    shares (owner: "keep as they are"). Modes "maxdmg" / "pct" still exist
    (G.baseOf: override > script getter > RecipeData.Stats > md.TWA_GemBase
    captured once, minus TWAPartSystem's getter bonus). applyDamage sets only
    fields a gem touches / touched (md.TWA_GemTouched; damage + condition
    always), ints rounded, min dmg never above max; gemSocketSync carries
    TWA_GemBase / TWA_GemTouched. Tier ignores gems: tierDamage = base damage,
    G.tierSpeed takes Tanzanite off (TierTooltip, socket page).
    G.describeGem (any weapon) vs G.describe(G.ability(type, state, weapon))
    (on that weapon); socket page previews speed / weight / range / crit /
    wear / knockdown / push too.
  * TIERS (owner: "every Rok weapon Legendary, the other Legendary ones one
    step down"): gen_ragnarok scales Rok damage into DPS 5..6 in the old
    order (LEG_LO / LEG_HI; weakest 5.0, Damascus katana 6.0; min / max
    ratio kept) -> all 27 Rok = Legendary bar. The six old Legendary
    weapons (master_forged x5 in TWA_weapons_r23, apoc_tactical_longsword
    in TWA_weapons_MWP1) x 4.9 / 6 -> DPS 4.9, Elite, Elite bar (hand
    edit). Only Rok weapons are Legendary now.
  * Jade: client `HARMONIE_TWA_GemEdge.lua` gives back Edge x each sharpness
    loss of the weapon in hand (cached 1 s). Topaz: right-click "Weld repair
    (Topaz)" (`client/HARMONIE_TWA_GemWeldMenu.lua`, greyed with the reason)
    -> TWA_GemWeldAction -> TWAGemWeld.doRepair in complete(): Welding 3,
    welding mask, N blowtorch uses + N metal (N 1/2/3 by weight <=1.2/<=1.8),
    steel first; the original amount x the Topaz step. TWAProcedures exports
    ConsumeUses / RemoveOne for it. Rok repair recipes, Recipes.json and
    TWARok files removed. Mock test: scratchpad test_gem181.py.
- TWA 1.8.2 (owner 2026-12-04: "หอกพังง่ายเกินไป อยากให้เท่าคนอื่นๆใน tier
  เดียวกัน"): gen_new_weapons.SPEAR_FLOOR {tier: (ConditionMax, wear 1:N)} =
  the median of every non-spear weapon recipe of that tier (2: 5/6, 3-4:
  10/10, 5: 13/25, 6: 18/30, 7: 18/40). `tools/fix_spears.py` raises (never
  lowers) every Spear recipe to it: our scripts (spears / MWP1 / MWP2 / r23;
  HeadCondition + HeadConditionMax = the new ConditionMax -- every spear head
  was 10 and broke first), RecipeData Stats + the recipe's Toughness / Wear
  steps (rules F / G), and `HARMONIE_TWA_SpearData.lua` (all 64 spears).
  gen_ragnarok applies the same floor to the Rok spears (18 / 1:40).
  `HARMONIE_TWA_SpearDurability.lua`: vanilla spears' scripts by DoParam at
  OnGameBoot / OnInitWorld (only raised, guarded by the script's getters),
  and OnEquipPrimary raises an older spear item (max condition and head keep
  the same share, wear 1:N up). FoldDamascus line kept (non-Damascus <= 25).
  37 of 64 spears changed; 21 are vanilla. Rerunning fix_spears.py is safe.
- TWA 1.8.3 (the head part never worked -- see 1.8.23; owner: "find the bugs
  of 138"): a vanilla spear script with a
  head below its floor gets HeadConditionMax / HeadCondition by DoParam too
  (getter-guarded; heads were what broke our own spears). And (1.8.1's gem
  text) IGUI_TWA_Gem_WeldGem takes no argument: the "80%" is added in Lua --
  never put a "%" inside a getText argument (the game Java-formats
  translations: Translator.reportMissingArgumentsFromPastAbuse).
- TWA 1.8.4 (owner 2026-12-04: "a gem that hits two" -> one swing hits more
  zombies, on Peridot instead of its Weight -0.5, Fine / Radiant +1, Pure +2;
  and "Diamond condition +100 at Pure -> +50"): G.GEMS TWA_Peridot =
  MaxHitCount 2 flat, TWA_Diamond = ConditionMax 50. New G.FIELDS entry
  MaxHitCount (getMaxHitCount / setMaxHitCount, label IGUI_TWA_Stat_HitCount)
  with `floor = true`: whole targets rounded DOWN (`whole(f, x)`: trunc for
  floor fields, round for the other int fields) in G.ability and
  G.describeGem (a 0 int amount is not listed: Refined / Cut Peridot =
  "nothing yet"). Only works with the sandbox "Multi Hit Zombies" on (the
  game's own rule) -- said in the guide (IGUI_TWA_Guide_Modify_Body, one
  sentence added). Old weapons: a Peridot's Weight goes back to its base on
  the next applyDamage (TWA_GemTouched.Weight); a Diamond's ConditionMax
  drops by 50 with the condition capped to it. Socket window preview has a
  Targets per swing row. Mock test: scratchpad test_gem184.py.
- TWA 1.8.5 (owner 2026-12-04: "Peridot as a CHANCE to multi-hit, Pure 100%;
  one gem a chance to set on fire (Opal, Pure 100%); one a chance to strike
  twice (Alexandrite, Pure 5%)") -- replaces 1.8.4's flat Peridot (never
  released): G.GEMS Peridot = MultiHit 1.0, Opal = Ignite 1.0, Alexandrite =
  DoubleHit 0.05, all "special" (a fifth per state). Their old stats
  (EnduranceMod, Tree/DoorDamage) go back to base via TWA_GemTouched.
  G.CHANCES / G.chanceText ("<label> 60%", percent added in Lua); the
  floor rounding and the socket window's targets row are gone (MaxHitCount
  stays in G.FIELDS only so G.baseOf reads its base). New
  shared/HARMONIE_TWA_GemProcs.lua, built on the game's B42 classes (owner's
  upload, read with javap): the ATTACKER's machine picks the targets
  (CombatManager.attackCollisionCheck: OnWeaponSwingHitPoint, then
  calculateHitInfoList takes getMaxHitCount() -- 1 for melee unless sandbox
  MultiHitZombies); the server only re-rolls each target's hit chance
  (PlayerHit.rollHits), works out the damage with ITS weapon (by id from the
  inventory) and every machine runs zombie:Hit (OnHitZombie inside, before
  the damage). Peridot: WeaponDebug's OnWeaponSwingHitPoint handler calls
  TWAGemProcs.onSwing after reapply -> MaxHitCount = base + 1 on a
  successful roll, else base (logged once when MultiHitZombies is off).
  Opal / Alexandrite: decided on the server / SP at OnHitZombie with the
  server's weapon; the hit's damage measured next tick (waits up to 5
  ticks); double = zombie:applyDamage(same, max 50) + setAttackedBy; fire =
  SetOnFire (skipped when dead or already burning); then
  sendServerCommand("HARMONIE_TWA_Proc", "proc", {id, x, y, d, fire, by})
  to players within 80 tiles, and each client does the same to its copy
  (a client never decides). Fire facts: fireKillRate 0.0038 / 20 per frame
  (~0.006 health a second, dead in ~3-4 real minutes); a burning zombie
  lights its square only with sandbox FireSpread on (SpreadFire /
  SpreadFireMP, ~6 in 3000 a frame). Guide sentence (Modify_Body) says all
  three. Mock tests: scratchpad test_gem184.py (table, texts, old weapons),
  test_gemprocs184.py (swing rolls, SP / server / client paths, caps).
- TWA 1.8.6 (owner 2026-12-04: "Peridot even with Multi Hit Zombies off"):
  CombatManager reads SandboxOptions.multiHitZombies in ONE place only
  (calculateHitInfoList; also highlightMeleeTargets' outline and
  pressedAttack's pre-pass), right after OnWeaponSwingHitPoint in the same
  attackCollisionCheck call; the server never checks the count. So with the
  option off, a lucky Peridot roll sets the game's own option ON on the
  attacker's machine (getSandboxOptions():getOptionByName("MultiHitZombies")
  :asConfigOption():setValue(true), parse() fallback; never toLua /
  sendToServer) and MaxHitCount 2; P.undo puts both back on the next OnTick
  (and before the next swing). SandboxVars is not touched. With the option
  on: base + 1 as before. Logged once either way. Guide sentence updated.
  test_gemprocs184.py: sandbox-off lucky / unlucky swing, two swings in a
  tick, sandbox on.
- TWA 1.8.7 (owner: "can this get us kicked by the server?" -- 1.8.6 could):
  B42 anti-cheat (zombie/network/anticheats, owner's upload): every
  PlayerHitZombiePacket (one per target, getHitCount = 1) runs
  HitLongDistance + HitWeapon. AntiCheatHitWeapon: distance > MaxRange + 5,
  ammo, and isRateExceeded = AttackRateChecker.check(projectileCount x
  MaxHitCount of the SERVER's weapon copy -- at least 3 when MultiHitZombies
  is on --, 400 ms, hits). Policy ServerOptions AntiCheatHit, default 2 =
  Kick (1 Ban, 3 Log, 4 Disabled), after maxSuspiciousCounter 2 reports.
  So 2 targets in one swing with the sandbox off (server copy 1) = a report,
  the second one a kick. Fix: P.serverMaxHit (server only, gem weapons):
  MaxHitCount = base + 1 while a Peridot is socketed, else base -- called
  at the end of G.applyDamage, at every OnHitZombie on the server, and on
  the client's command "mh" {id} (sent at OnEquipPrimary / OnGameStart for
  a Peridot weapon; the server looks the item up by id and checks its own
  sockets; 500 ms per player). The server never picks targets with it.
  Opal / Alexandrite send no hit packets (server-side), so no anti-cheat.
  test_gemprocs184.py: server copy set / reset / from applyDamage / at a
  hit, the "mh" command, the client's equip message.
- TWA 1.8.8 (owner 2026-12-05):
  * "Gems must come from smashing a Gemstone": Make_Gemstone's base is
    TWA_Gemstone (was the Material Lump), nameKey IGUI_TWA_Recipe_SmashGemstone
    ("Smash Gemstone" / "ทุบหินมณี"); a Gemstone comes only from zombies
    (ZombieDropGemstone 2.5). Roll unchanged otherwise (GemChance by quality,
    else the dud pool).
  * "A sandbox drop rate for every gem": GemDiamondShare (4, kept) + 15
    GemShare_<Gem> doubles (6.4) -- weights over their total (defaults add
    up to 100, so the old odds: Good diamond 1, others 1.6 percent).
    TWARecipeData.GemRoll.share maps gem -> option; S.gemShares() (types
    missing or share 0 skipped) / S.gemDropPercent(type, word); rollGemstone
    = rand(10000) < gem chance, then rand(total) over the shares.
    Options come from tools/gen_sandbox.py (GEM_SHARES, inserted after
    GemDiamondShare) -- run it, never edit its outputs. IGUI_TWA_GemFinishRule
    no longer says "diamond the rarest".
  * Guided craft page off by default, no mode button (owner: "open it only
    from the settings, use the advanced mode") -- see the Guided note above;
    IGUI_TWA_G_Mode* texts removed.
  * Make Gemstone (owner: "from the gems you get taking jewellery apart; 3,
    sandbox; every kind the same"): Make_GemstoneFuse, base any vanilla gem
    (Base.Diamond + baseAlt Ruby / Emerald / Sapphire / Amethyst -- B42's
    Scrap Jewellery gives them, nothing else uses them), steps GemSelection
    + new FuseGemstone (TWAPourGame), `material = true` (S.isMaterialRecipe:
    no grade). FuseGemstone's consume slot FUSE_GEMS reads qty LIVE through
    a metatable = sandbox GemstoneGemCost (3, 1..20) - 1; CheckEligibility /
    DescribeAll skip a slot asking 0. Smash Gemstone's picture is a hammer
    (stats.icon "HammerNew", tier 2). recipeMaking skips roll recipes, so a
    Gemstone base card's "Craft" button opens Make Gemstone.
  Mock test: scratchpad test_twa188.py (also covers CFC 2.1.1 matType).
  test_gem181 / test_regrade170 / 172 / 173 fail on main too (older tests).
- TWA 1.8.9 (owner 2026-12-05): gem share defaults Diamond 2.5 (GemDiamondShare
  is a DOUBLE now, was integer 4), every other gem 6.5 (was 6.4) -- still
  100 in all; Excellent: diamond 1.25, others 3.25 percent per smash. The
  gem chance by quality is unchanged (50 / 25 / 0). A world that already
  saved 1.8.8's 4 / 6.4 keeps them until an admin changes them.
  Diamond also adds HEAD condition (never worked before 1.8.23: no such
  Java setter; owner: "the head too"; sharpness not):
  G.GEMS TWA_Diamond = ConditionMax 50 + HeadConditionMax 50 (flat, by step).
  New G.FIELDS HeadConditionMax (get/setHeadConditionMax, label
  IGUI_TWA_Stat_HeadCondition, `head = true`): G.hasHead(weapon) = B42
  InventoryItem.hasHeadCondition() and a head max > 0 (methods tested);
  G.ability and applyDamage skip head fields on any other weapon, so no
  weapon ever gains a head. applyDamage caps the head condition to its max;
  applyKeepingCondition raises the head condition by the max's rise when a
  gem goes in (logged). Socket page: a Head Condition row under Max
  Condition only for weapons with a head. Mock test: scratchpad
  test_gem189.py (test_gem184 / test_gemprocs184 still pass).
  Relog (owner 2026-12-08: "after a relog the Diamond's durability is gone"):
  B42 HandWeapon.save writes min / max damage, range... but NOT ConditionMax
  / HeadConditionMax (javap of the owner's class files); a condition equal to
  its max is not written either, so a loaded weapon sits at the script max.
  Fix: md.TWA_GemCond = { c, h } (G.snapshot: end of every applyDamage, end
  of applyKeepingCondition, every server / SP OnHitZombie via GemProcs.onHit).
  applyDamage records the max / condition before; G.restoreCondition puts
  the kept condition back (min with the new max) ONLY when the condition sat
  exactly on the old max and the max went up -- normal play (max already
  right) never touches it; logged. The SERVER copy was never re-applied
  after login: G.reapplyCarried(player) at client OnGameStart and again
  G.RELOAD_DELAY (600) ticks later re-applies every carried socketed weapon
  (3 bags deep) and sends "gemReapply" {ids}; the server (2 s per player,
  max 200 ids) runs applyDamage on its copies + sendItemStats. "No head
  effect": only weapons with a head (G.hasHead) get it; 1.8.9 was not on
  main yet when the owner tested. Mock test: scratchpad test_gem1810.py.
- TWA 1.8.11 (owner 2026-12-09: "the bag crafting still uses the same
  pictures in each step"): all 5 tiers of a bag step shared ONE vanilla icon
  (BagCut scissors, BagSew needle, BagFit / BagCompress leather strips,
  BagPocket + BagPad the same rags...) and the 5 tier recipes the ALICE pack.
  `tools/gen_bag_step_icons.py` (our own art, Pillow, 32x32 drawn 8x like
  gen_item_icons) draws 50 step pictures -- the family's shape (cut, sew, fit,
  pocket, compress, pad, rivet, trim = feather, loop, holster) in the tier's
  material (cloth, denim, tan leather, dark leather, aramid) with its thread
  colour and 1..5 gold pips -> media/textures/Item_TWA_Step_<id><t>.png --
  and 5 tier packs Item_TWA_BagTier<t>.png. HARMONIE_TWA_BagUpgrade sets
  proc.icon = "TWA_Step_" .. id and the tier recipes' stats.icon. A new bag
  step family: add it to FAMILIES there and rerun. Mock test: scratchpad
  test_bagicons1811.py (all 55 exist, all different).
  Same version (owner: "the upgrade / modify / craft tabs still use the same
  picture"): the bag chooser cards bagitems + bagtiers both used
  tab_bags.png and bagguide the weapons' tab_guide.png. Now each has its own
  badge (tools/gen_workbench_art.py tab_bags / tab_bagitems = scissors +
  leather piece / tab_bagtiers = backpack + green arrow + tier pips /
  tab_bagmod = backpack + pouch going on + wrench / tab_bagguide = book +
  backpack); W.CHOOSER.gBags icons bagitems / bagtiers / bagmod / bagguide.
  tab_bags / tab_bagmod were 64 px line icons with no generator -- now
  drawn there too. Mock test: scratchpad test_bagtabs1811.py (every chooser
  / main tab picture exists, all different).
- TWA 1.7.5 (owner 2026-11-30: "a separate sandbox value for Elunium,
  Oridecon and Bradium in crafting"): the single OreCost is gone; sandbox
  OreCostElunium / OreCostOridecon / OreCostBradium (20 each, 1..100,
  tools/gen_sandbox.py). S.ORES maps the ore type to its key, S.oreCost(type)
  reads it (min 1); a save whose SandboxVars still have the old OreCost and
  no value for the new key uses the old number (logged once per ore -- if the
  game fills new options with their default on load this never happens).
  Applies to every recipe whose base2 is that ore: Epic / Elite / Legendary
  bars, gem recipes (Fine / Radiant / Pure), bag tier 3 / 4 / 5. Mock test:
  scratchpad test_orecost175.py.
- TWA 1.1.0 (removed in 1.2.0): Tomb bag recipes. Recipe tabs are scopes
  weapons / materials / bags via `TWACraftUI.scopeOf(category)`; W.TABS
  entries may have `when` (W.visibleTabs; the hub's fromTabs honours it).
- GTP vitamin tooltip box sits UNDER the item tooltip (above it when no room),
  GTP 1.0.2 (HARMONIE_TooltipHook.lua).
- GTP cutting minigame = rapid chop (GTP 1.0.3, owner "หั่นรัวๆ"): kind "timing"
  (chop / slice / mince / trim / core) in HARMONIE_CookGames.lua -- every
  click or Space is one cut (`P:chopOnce`), `CUTS[variant]` x (0.8 + 0.5 d)
  needed; no cut for CUT_GRACE_MS -> one cut lost every CUT_DECAY_MS; quality
  = full when done within 40% of the time limit, half at the limit; timeout
  before the last cut = Miss. Hints IGUI_GTPC_Hint_* / Tip lines say so.
- GTP 1.1.0 (owner 2026-11-19, "ไม่เอาเป็นการสร้างอาหารใหม่แล้ว อยากใช้เมนูเดิมที่
  vanilla มี"): our 99 dishes, CookFlow and CookServer (take / finish /
  pending) are GONE. Cooking = vanilla only. GTP never had dish ITEMS (the
  dishes made vanilla result types); its own items (home-canned produce,
  dried fruit, sprouts, fish oil, fruit farming) stay.
  `shared/HARMONIEGardenToPlate/HARMONIE_Prep.lua` (HARMONIE_GTP.Prep):
  ingredient modData.HARMONIE_Prep = { w, p, s } -- ONE minigame per food,
  Excellent +2 / Good +1 / Bad and Miss -1, none = 0; which minigames by
  FoodType / name (R.KIND_GAMES, R.FOODTYPE_KIND; cooked / rotten / frozen /
  spice / already prepared -> R.whyNot). Dish modData.HARMONIE_Dish =
  { sum, n, avg, fam, lvl }: average of every non-spice food that went in (a
  food base counts, a pot does not; a dish inside a dish counts with its
  avg). Written ONLY where items are real: wrappers of
  ISAddItemInRecipe:complete (R.onEvolvedAdd) and
  ISHandcraftAction:performRecipe (R.onCraft, only when a consumed food had
  a score), both skipped when isClient(). Prep: client minigame ->
  HARMONIE_GTP_CookStepAction -> "prep" command; the server checks the item
  is in that player's inventory, food, allowed game, not prepared, 800 ms
  per player, writes + XP and sends "set" with the final tables (client
  copies; retried 10 s if the item has not arrived). Buffs
  (HARMONIE_CookBuffs.lua): avg < 0 -> +10 x share unhappiness; 0.5 / 1.0 /
  1.5 -> tier 1 / 2 / 3 (strength x1 / 1.5 / 2, hours x0.5 / 1 / 1.5 of
  (2 + cook level)); kind from fam (K.BUFF_OF_FAMILY), else FoodType, else
  hearty. The buff record lives in GLOBAL ModData "HARMONIE_GTP_CookBuff"
  by "u:" .. username (an old player-modData buff moves once, "m:" mark).
  Tooltip: score box ABOVE the vitamin box (TooltipHook buildPrepLines).
  Cooking tab pages: prep / evo (vanilla evolved recipes at hand, Add =
  ISInventoryPaneContextMenu.onAddItemInEvoRecipe) / craft (89 Cooking
  craftRecipes from HARMONIE_CookCraftList.lua, generated from
  craftrecipes_index.txt; Open = ISEntityUI.OpenHandcraftWindow(p, nil,
  nil, false, recipe)). An old half-made dish (1.0.4-1.0.8 pending record)
  is given back once by the authority (HARMONIE_CookRefund.lua, "refunded:"
  mark in the world's data). Vanilla Lua for reference: the owner's
  pz_cook_lua.zip unpacked in mods/_VanillaReference_B42/raw/lua (gitignored).
- GTP 1.2.0 (owner's 42-point review, round 1 of 6 -- MP safety): buff
  cleared on death (K.clearBuff, OnPlayerDeath) and a record written later
  in a life than the character has lived (`b.hs` vs getHoursSurvived) is a
  new character's -> removed; records ended > 7 game days ago pruned daily
  (K.pruneBuffs). Anti-cheat: client sends "begin" {id, pid} when the
  minigame opens (R.begin); "prep" is taken only for that id + pid, 2.5 s to
  5 min after it (no minimum with sandbox CookMinigames off) -- refusals
  noBegin / timing. The client's "set" copy also looks in the room's boxes
  (HARMONIE_Reach.findById): a pot is put back on the stove after an
  addition. Per-event Prep logs only with sandbox CookDebugLog; an hourly
  summary always. Tab: watchdog 10 s (H.PREP_WATCHDOG_MS), Cancel button
  (clears the queue in bring / action), "inventory full" reason.
  Forward-local check: scratchpad fwdcheck.py (strips comments / strings).
- GTP 1.3.0 (review round 2 -- score balance): a dish average is WEIGHED by
  the hunger each ingredient brought (R.weightOf, x100, min 1; evolved
  additions use hunger before - after on the used item, captured in the
  wrapper) -> HARMONIE_Dish gets `w`; a pre-1.3 dish counts w = n.
  MINOR_INGREDIENT foods (oil, sauces) do not count (R.isMinor, ItemTag
  object). Rotten = score 0 and no buff (K.dishTier). Bad = -0.5. Minigames
  off in the sandbox -> word "Off" = 0. Scores are read LIVE from the word
  (R.wordScore), so a sandbox change counts for food prepared before.
  Buff level 3 needs a cook of Cooking >= CookBuffTier3Level (5), else 2.
  Sandbox (15 new): CookScoreExcellent / Good / Bad / Miss, CookBuffTier1-3,
  CookBuffTier3Level, CookBuffStrength1-3, CookBuffLength1-3,
  CookBadDishUnhappy.
- GTP 1.4.0 (review round 3 -- minigames): R.GAME_RULES pick the games per
  food (first rule whose kind + name words / FoodType / whole-fish hits;
  else the kind's list): citrus peel/slice/zest, berries + grapes + cherries
  wash only, leafy veg wash/chop/slice, minced meat none (whyNot noGame),
  cured meat slice. R.WHOLE_FISH = the 21 vanilla base:uncutfish types (they
  have no FoodType: kindOf checks them first) -> scale + trim; fillets
  trim + slice. Redo (#14): a Poor / Missed food can be washed off ONCE
  ("redo" command, md.HARMONIE_PrepRedo; a short wash action, no water used).
  Practice button per minigame: same game, no food, nothing sent, not
  counted. Record per minigame in Zomboid/Lua/HARMONIE_GTP_PrepStats.txt
  (this computer). R.hardness(item) is added to the difficulty (meat /
  poultry +0.08, whole fish +0.12, fillet +0.06, herb / bean / grain -0.05,
  over 1 kg +0.05).
- GTP 1.5.0 (review round 4 -- tab layout): ONE shared scan
  (Win:cookScan: a per-container item-count signature checked every 500 ms,
  full walk only when it changed or every 5 s; prepList / evoList derive from
  it by scan `gen`, `prepDirty` / `evoDirty` force a rebuild). Prep list
  groups the same type ("Carrot x20", carried first); "repeat for all" runs
  the same minigame on each one (Win:continueChain after every success).
  Minigame rows scroll ("prepGames"); the Practice button is registered
  BEFORE the row (first click area wins). Hover a row -> one vanilla
  ISToolTipInv per window (Win:updateCookTip after render; hidden on close
  and by an OnTick check). Game dishes: fresh bases of the same dish are one
  row with base chips; after the first Add the selection follows the new
  started dish (evoFollow); each ingredient shows "-> dish X" (previewScore,
  weight = vanilla use) and "Add the best". Craft page: unlearned hidden by
  default (isRecipeKnown(r, true)), "can make now" from one HandcraftLogic,
  4 recipes per frame, kept per scan gen; filters ready / known / all.
  Tooltip boxes are measured, placed, THEN drawn (were one frame late).
  Mock UI test: scratchpad test_tab.py renders every page.
- GTP 1.6.0 (review round 5 -- vanilla UI), `client/.../HARMONIE_CookVanillaHooks.lua`
  (display only): ISInventoryPaneContextMenu.addItemInEvoRecipe wrapped --
  the option it just added (opt.param2 == the item) gets "[+2.0]"; the
  crafting window's ISWidgetHandCraftControl:prerender appends "Dish score:
  X" to durationLabel (inputs = logic:getRecipeData():getAllInputItems(),
  same weighting as R.onCraft, recomputed every 500 ms); right-click a food
  -> "Prepare (Garden to Plate) >" its minigames (opens the tab, startPrep;
  no tool = notAvailable + tooltip) or "Wash off and redo"; MoodleFramework
  moodle "DishBuff" (good 1-3 = buff level, value 0.65 / 0.75 / 0.85, 0.5 =
  hidden; setDescription gives kind + hours; icon tools/gen_dishbuff_icon.py
  -> media/ui/DishBuff.png + Moodles/128/). #8 machines (coffee machine,
  toaster: ISStartCraftProcessorAction) finish in Java with no Lua callback
  -- not hooked; only 3 of the 89 Cooking recipes, coffee has no preparable
  input.
- GTP 1.7.0 (review round 6 -- words, guide, extras): Settings tick
  "tipprep" (H.tipUnprepared, HARMONIE_GTP_Guide.txt) hides the "not
  prepared yet" tooltip box. Hub GTP card text updated (master
  _HarmonieHub/translate + install.sh -> every mod's IG_UI, patch bumps).
  Guide "Other" tab page "Prep" (first). Thai result words unified:
  ยอดเยี่ยม / ดี / แย่ / พลาด (Word_Bad was พอใช้). 407 unused IGUI_GTPC_ keys
  removed (old dishes / flow; kept: literals in code + run-time prefixes
  such as IGUI_GTPC_Say_ / _Proc_ / _Word_ / _Tool_ / _Buff_) and the
  CookQualityEffect sandbox option. Admin tests (cook tab): server ops
  gtp_prepAll / gtp_buff {tier} / gtp_clearBuff in HARMONIE_Prep.lua.
  Variety bonus (#38): HARMONIE_Dish.kinds (R.kindOf of each ingredient,
  a dish inside merges its kinds); 3 kinds +CookVarietyBonus (0.25), 4+ x2,
  only when the base average >= 0 -> fields base / bonus / avg
  (R.finishDish; the tab preview uses it too). Chef XP (#39): dish.chef =
  the last adder / crafter; K.rewardChef gives CookChefXP x level x share
  to an ONLINE cook when someone else eats a buff dish ("chef" notice ->
  halo). Favorites (#41): Zomboid/Lua/HARMONIE_GTP_Favorites.txt
  ("dish|types"), saved from a started dish's getExtraItems(); "Add next"
  adds the next missing type, one per click (vanilla replaces the base
  item after each addition, so a queued chain would point at a stale base).
- GTP 1.8.0 cook's notes (owner 2026-11-20, paper picture):
  `shared/.../HARMONIE_CookNotes.lua` (N, net "HARMONIE_GTP_Note") +
  `client/.../HARMONIE_CookNoteUI.lua` (GTPNotePaper). Note = dish
  modData.HARMONIE_Dish.note { t, by, id }, written by the authority only
  ("note" {id, text}: item within reach incl. room boxes, dish.chef == sender,
  N.clean: no control chars, <= 4 lines, <= 120 UTF-8 letters, 1.5 s rate;
  empty = remove; back to the client with R.sendSet what "note"). Kept while
  the SAME cook adds / crafts on (Prep onEvolvedAdd / onCraft), dropped when
  another cook adds. Eating: ISInventoryPaneContextMenu.eatItem wrapped --
  a note shows on paper first (not to its writer, not with a gamepad, not
  when ticked away: Zomboid/Lua/HARMONIE_GTP_NotesHidden.txt, 300 kept), Eat
  calls the original with the same args. Eat wrapper (CookBuffs): K.rewardChef
  now RETURNS the XP (no "chef" command); N.onEaten sends "ateOf" to the eater
  and "likedBy" {eater, xp} to an online cook, once per eater + item per 10
  real min -> halo text. Settings ticks noteshow / eatnotice (guide prefs,
  this player). Right-click a dish: write / change (cook) or read (others);
  Cooking tab dish page button; tooltip "Made by X (- has a note)". Paper:
  tools/gen_note_paper.py -> media/ui/GTP_NotePaper.png (owner may save their
  own picture over it).
- GTP 1.8.1 (owner's test of 1.8.0): note window buttons fixed (ipairs
  trap above) + an "X" + Esc in the box; Thai counted (CookNotes.chars);
  write box text dark (javaObject:setTextColor, dark box fallback, like LWS
  search). Practice has its OWN page "practice" (H.COOK_PAGES 4th,
  Win:renderCookPractice, H.practiceGames = every game in KIND_GAMES /
  GAME_RULES, K.PROC_ORDER order) -- the Prepare page rows have a "Start"
  button instead (owner: a Practice button on every row read as "do it").
  Right-click recipe menu tags EVERY counting food "[+0.0 -> dish 1.25]"
  (R.previewDish, shared with the tab; use = getRealEvolvedItemUse). Game
  dishes list a pot first, the forged pot next, a bucket last (vanilla has
  SoupBucket / StewBucket recipes, so buckets stay).
- GTP 1.8.2 (owner: "anything of ours that makes cooking longer than
  vanilla -- take it out"): vanilla cooking was never slowed (no change to
  add-ingredient / craft / stove times; the hooks only read). The extra was
  OUR prep: a 3-6 s HARMONIE_GTP_CookStepAction after each minigame and a
  3 s wash for "redo" -- both gone (result / redo sent at once; only a
  5-tick wait after bringing an item from a box). Server minimum after
  "begin" 2.5 s -> 1 s (R.MIN_GAME_MS). CookStepAction stays defined (unused).
- GTP 1.8.3 (owner: "someone who is not the cook must not write over the
  cook's note"): a note belongs to its WRITER (note.by). It now stays on the
  dish whoever adds to it or crafts from it (bowls keep the note); only the
  writer may change / remove it (N.canWrite + server "notWriter" refusal);
  a dish's cook may write only when no one else's note is on it. Tooltip
  "Made by B - has a note from A" when they differ. N.told pruned every 50
  eats. R.MIN_GAME_MS 1 s -> 0.5 s (quick one-click games).
- GTP 1.8.5 (owner): (1) the crafting window's food recipes flickered --
  CookVanillaHooks set the duration label a SECOND time each frame (vanilla
  prerender sets it every frame), so its text / width flipped and the window
  re-laid out. Now the label's own setName adds the score in the same call
  (score rounded, refreshed every 500 ms). (2) "meat not found nearby": the
  cooking tab scan stopped after the first 800 items of any kind; now it walks
  everything and keeps every food (H.SCAN_FOOD_MAX 3000, logged when hit) and
  the evolved-recipe base / result items (H.EVO_BASE, from
  evolvedrecipes_index.txt); evoList asks RecipeManager only for those.
- GTP 1.8.6 (owner's console): the cooking tab's game-dish page called
  vanilla getRealEvolvedItemUse for NON-food ingredients -> "Object tried to
  call nil" (getHungerChange) every frame, logged even in pcall; now only for
  instanceof Food. The vitamin wrapper of ISAddItemInRecipe:complete is fully
  pcall'd (before and after) so it can never leave the action unfinished.
- GTP 1.9.1 (owner: "no idea what each food buff does"): IGUI_GTPC_BuffDesc_<kind>
  words, `K.buffEffectLine(kind, tier)` ("What it does: ... (strength xN)")
  under the dish tooltip's buff line, under the Cooking tab's "Buff now" and
  in the moodle; `K.buffListText()` (all five + family list + level
  strengths) added to every Cooking page's "i" help.
- GTP 1.9.4 (owner: "take out the minigame where you press as the ring
  meets the frame, put another one in"): the "ring" kind is GONE; knead /
  pound / crack / toss are kind "spot" (CookGames SPOT {hits, spread}):
  a target spot sits on the food (above the pan for toss) until it is hit;
  a hit scores 1 at the middle down to 0.4 at the rim (P:newSpot, spotR =
  30 (crack 22) x tol x (1 - 0.3 d), min 14), a click off the spot costs
  0.08 ("Splash"); quality = average x a time cut after half the limit.
  No beat. Texts IGUI_GTPC_Game_Hits + the four Tip lines rewritten.
- GTP 1.10.2 dish buffs (owner 2026-11-29): (1) REAL time -- length =
  K.buffHours(level) x K.tierHours(tier) x K.REAL_SCALE (0.25, owner's
  choice) real hours: cook level 0 -> 15 / 30 / 45 min (buff level 1 / 2 /
  3), level 5 -> 52 min / 1 h 45 / 2 h 37, level 10 -> 1 h 30 / 3 h / 4 h 30
  (level 3 needs Cooking 5, CookBuffTier3Level). Record field untilMs
  (getTimestampMs, survives restarts); an old untilH record is moved over
  once (game hours left x 0.25, K.untilMsOf); K.realHoursLeft(b); notices'
  hoursLeft are real hours (client keeps untilMs on its own clock); prune
  after 7 real days. (2) K.lockNeeds: while a buff is on, each game minute
  HUNGER / THIRST may only go down -- a rise is set back (held[] in Lua
  memory, authority side; released when the buff ends). Texts
  IGUI_GTPP_BuffNoNeeds / BuffRealTime, MoodleDesc "real hours", sandbox
  CookBuffLength tooltips. Mock test: scratchpad test_buff.py.
  GTP 1.10.3 (owner: "a moodle for it, in the guide, make sure it shows;
  does the check lag MP?"): moodle GTPNeedsHeld (CookVanillaHooks, made
  with DishBuff in setupMoodle; good level 1 = value 0.65, thresholds
  -1 x4 / 0.6 / 2 / 2 / 2 -- the same pattern as DishBuff; setTitle +
  setDescription with the real time left, IGUI_GTPP_HeldTitle / HeldDesc /
  TimeHM / TimeM; Moodles.json fallback keys; icon gen_dishbuff_icon.py
  draw_held -> media/ui/GTPNeedsHeld.png + Moodles/128). It reads
  K.myBuffNow: SP the record, MP the server's notices (asked once at
  OnGameStart, "on" / "off" after). Guide: IGUI_GTPG_Other_Prep_Body tail.
  MP cost: lockNeeds writes a stat only when it rose more than
  K.NEEDS_SLACK (0.002) -> a write every ~10-30 game minutes per buffed
  player, no packets of ours; an hourly line counts the writes. Mock test:
  scratchpad test_gtpmoodle.py.
  GTP 1.10.4 (owner: "cap it at 1 real hour"): K.MAX_REAL_HOURS = 1 --
  grantDish and the old-record move clamp the length to it. Every Cooking
  level still adds time (+7.5 / 15 / 22.5 min per level for buff level
  1 / 2 / 3) until the cap: buff level 1 reaches it at cook level 6,
  level 2 at cook level 2, level 3 always (it needs Cooking 5,
  CookBuffTier3Level). Guide / BuffRealTime / sandbox tooltips
  say "at most 1 hour".
- GTP 1.11.0 cooking redesign (owner 2026-11-29). THREE tabs in the guide
  window (H.TABS cook / prep / recipes, icons tools/gen_guide_art.py
  tab_prep / tab_recipes); each starts with Win:cookTabHeader (banner, page
  chips with hover tips, Refresh, help mark, buffs now). H.TAB_PAGES: cook =
  dish / craft (Win.cookPage), prep = list / practice (Win.prepPage).
  * Scores (HARMONIE_Prep): Excellent 2 / Good 1 / Poor 0 / Missed -1 per
    hunger point (dish = sum(score x hunger brought) / sum(hunger), the old
    "weight" IS the hunger). Variety bonus GONE. Levels low / mid / high at
    1 / 2 / 3 (R.TIERS, sandbox CookTierLow/Mid/High); the level-3 Cooking 5
    rule is gone. New sandbox key CookScorePoor (0) so a saved -0.5 of the old
    CookScoreBad is not read; removed CookBuffHours / CookBuffTier1-3 /
    CookBuffTier3Level / CookBuffStrength1-3 / CookBuffLength1-3 /
    CookVarietyBonus.
  * Our recipes: `shared/HARMONIEGardenToPlate/HARMONIE_CookRecipes.lua`
    (HARMONIE_GTP.Recipes, Q). 23 recipes on vanilla evolved-recipe families
    (Q.LIST: id, fams, buff, min, slots); a slot = several options, each a
    selector (Q.SEL: Prep kind + name words / notWords) + ONE minigame (or
    false = no preparing: minced meat). A dish keeps HARMONIE_Dish.ing
    (entries { k, n, p }, max 40, a dish inside a dish brings its list) and
    rec = Q.match(fam, ing) (backtracking, one entry per slot; extra
    ingredients allowed). Followed recipe: + CookRecipeBonus (1) -> the only
    way to 3 (high). Every slot option was checked against vanilla:
    scratchpad test_recipes_feasible.py (template items x selector x the
    minigames R.gamesFor gives) -- pasta / rice / omelette / cake / pancake
    bases already hold the grain / eggs, so those slots were changed.
  * Buffs (HARMONIE_CookBuffs, rewritten): record { tier, level, untilMs,
    fullMs, hs, x = { kind, rec, tier, untilMs, fullMs } }. MAIN (every dish
    low+): hunger / thirst held (K.lockNeeds) for K.mainMinutes = 2 x cook's
    Cooking level (level 0: 1; CookMainMinutes / CookMainMinutesLevel0) x
    K.tierTime (low 1 / mid 2 / high 3, CookTierTimeLow/Mid/High) REAL
    minutes -- Cooking 10 high = 60. EXTRA (recipe only): K.EXTRA[kind] per
    REAL minute (hearty FATIGUE -0.005 ENDURANCE +0.01, energized ENDURANCE
    +0.03, comfort UNHAPPINESS -2 BOREDOM -2, calm STRESS -0.02 PANIC -5,
    fresh ENDURANCE +0.015 UNHAPPINESS -1 BOREDOM -1; x CookExtraStrength)
    for recipe.min x CookExtraMinutes x tierTime. The tick still runs every
    game minute but applies whole real minutes passed (lastFx, max 5 at a
    time). Same main level / same extra kind = extend up to one dish; another
    extra kind replaces; another main level keeps the later end. A pre-1.11
    record (kind, no x) becomes main-only, at most 60 min. Notices: on / now
    / off / none / mainOff / extraOff with mainLeft / extraLeft (MINUTES),
    kind, rec, xTier; client K.myBuffNow -> { tier, mainLeft, kind, rec,
    xTier, extraLeft }, K.minutesText. Moodles: GTPNeedsHeld = main,
    DishBuff = extra (title kind + level, desc recipe + time).
  * Cooking tab "dish" page: `client/HARMONIEGardenToPlate/HARMONIE_CookSlots.lua`
    (Win:renderCookDish / renderDishDetail / drawSlot / recipeStock /
    dishRows / dishAdd / prepFor, Win:renderRecipeBook for the Recipes tab).
    Left: dishes at hand (evoList). Right: base chips, recipe chips (n/m
    filled, hover = buff + minutes), one box per slot -- done (green) /
    ready (blue, click = vanilla onAddItemInEvoRecipe) / raw (orange, click
    = Prepare tab + startPrep with the slot's minigame) / none (grey); every
    box explains itself on hover. Then every ingredient the dish takes (Add)
    and a footer with the score, level and buff times. Caches by scan gen
    (Refresh rule). Recipes tab: list + detail (slots with minigame icons,
    what is at hand, "Cook it" -> cook tab with the recipe chosen). Texts
    IGUI_GTPR_* (recipe / Slot_ / Sel_ / Fam_ / State_ / StateTip_ ...),
    tier names IGUI_GTPP_Tier_Low/Mid/High. Mock tests: scratchpad
    test_cook111.py (scores, recipe, buffs) and test_tabs111.py (renders
    every page, hovers and clicks every area, checks getText arguments).
- GTP 1.11.1 extra buffs (owner 2026-11-29: "not interesting -- more, in
  value and kinds", then "no locked values, leave endurance and panic
  alone"): K.EXTRA in POINTS out of 100 per real minute, K.STAT_SCALE turns
  them into the stat's scale (fatigue / stress / food sickness are 0-1 in
  B42; pain / discomfort / wetness / intoxication / unhappiness / boredom
  0-100). hearty pain -3 fatigue -1.5 stress -2; energized fatigue -4
  boredom -3; comfort unhappiness -6 boredom -6; calm stress -6 unhappiness
  -2; fresh discomfort -5 wetness -5 unhappiness -2; NEW warm (TEMPERATURE
  +0.1 C a minute while below 37, never past it), painless (pain -8),
  settled (food sickness -4, intoxication -4). No endurance, no panic, no
  held values. Recipes re-mapped (warm: fish stew, mushroom soup, taco;
  painless: herbal tea; settled: chicken soup, fruit oatmeal; comfort:
  tomato pasta, pizza + the sweets; hearty: omelette too). 1 real minute =
  1440 / day length in real minutes game minutes (owner's 1-hour day: 24).
  Not checked in game: whether vanilla's own pain (from wounds) /
  thermoregulation or EHR's temperature / sickness targets put PAIN /
  TEMPERATURE / FOOD_SICKNESS back within the same minute.
- GTP 1.11.2 (owner 2026-11-29: "one moodle for every dish buff -- what it
  does, its level, minutes left"; "5 more buffs"; "work with our HTS, never
  against it"):
  - Record: { tier, level, untilMs, fullMs, hs, xs = { [kind] = { rec, tier,
    untilMs, fullMs } } } -- several extras at once, one per kind, each its
    own clock (same kind again = lengthen, capped at its full time). b.x
    (1.11.0/1) and kind-only (pre-1.11) records are upgraded by upgrade().
    Notices carry the whole state: { tier, mainLeft, xs = {[kind] = {tier,
    rec, left}}, gain }.
  - ONE moodle DishBuff (CookVanillaHooks): title IGUI_GTPP_MoodleTitle0 /
    MoodleTitleN (%1 extras), lines IGUI_GTPP_MoodleMain (%1 level, %2 time)
    and IGUI_GTPP_MoodleExtra (%1 name, %2 level, %3 time) + the BuffDesc;
    value by the highest level on. GTPNeedsHeld is no longer made
    (IGUI_GTPP_HeldTitle / HeldDesc unused).
  - New kinds (13 now): immune, blood, recovery (How to Survive only, K.HTS_ONLY),
    cool (temperature -0.1 C a minute while above 37), sleep (fatigue -6 while
    asleep). settled also gets gut-illness relief. Recipes: immune mushroom
    soup, blood roast, recovery chicken soup, cool fruit salad, sleep fruit pie.
  - HTS bridge HARMONIE_CookHTS.lua (authority side only, every hook checks EHR):
    - warm / cool: wrap EHR.BodyTemp.ApplyWarmingPackEffect, step inside EHR's
      own temperature step, NEVER take the warming-pack slot; a real pack
      (active / applied) wins; while EHR's temperature is on, the vanilla
      stat is left alone (K.htsOwnsTemperature).
    - immune: wrap EHR.Disease.TryContract, chance x (1 - 0.5 x strength);
      sure infections (full exposure) untouched.
    - blood: EHR.Blood.ModifyBloodVolume +15 mL a real minute below max,
      HMHealthLog.bloodWhy "GTP dish buff".
    - recovery (all, 0.3) / settled (gut, 0.4): EHR's symptom relief --
      severity = min(medicine, ours), until = max, key only when empty, so
      a medicine still wins with its own stronger relief.
    - thirst: the main buff does not hold thirst while blood < EHR's
      "moderate" line (K.htsNeedsThirst).
    - one log line a game hour with what the bridge did.
  - Mock tests: scratchpad test_cook112.py (xs, concurrent extras, cool,
    sleep), test_hts112.py (mock EHR: blood, thirst, relief + medicine,
    immune, temperature hook + pack + fallback), test_moodle112.py (EN / TH
    moodle text, every key, no bare %).
- GTP 1.11.3 (owner 2026-11-29: "no deep sleep -- a buff for DMG / CRIT /
  MIN / MAX"; picked way A, melee only, "the dish level only multiplies the
  minutes"; then "take the crit damage out, it may break something"): kind
  sleep -> fury (fruit pie), K.EXTRA.fury = { "HIT_MELEE", 0.20 } -- fixed,
  x CookExtraStrength, NO crit part. (1.12.0 moved the hit into
  NightBlind NB.modFor -- see below.) Was `client/
  HARMONIEGardenToPlate/HARMONIE_CookCombat.lua`: OnWeaponHitCharacter on the
  attacker's own game (isLocalPlayer), IsoZombie targets only, not ranged,
  while K.myBuffNow has fury: zombie health - damage x 0.20. The weapon's stats are
  NEVER changed (MIL sets crit from its parts, TWA gems / tiers read min /
  max damage -- neither is touched, nothing can stay on a weapon). TWA's
  damage popup (health before at OnHitZombie, again a tick later) shows the
  total. applyOne skips "HIT_*" entries (nothing per minute). Hourly
  log: hits / extra damage. An old record's sleep entry drops out
  (no K.EXTRA.sleep) and is logged as worn off. Not checked in game: whether
  the damage the event passes is before or after a swing's multi-target
  split, and MP zombie-health sync of a client-side setHealth (MIL's bayonet
  does the same). Mock tests: scratchpad test_fury113.py, test_cook113.py,
  test_moodle113.py.
- GTP 1.12.2 cooking wizard (owner 2026-12-08: "start cooking; first the
  ingredients and the tools, Next = the first ingredient's method, Next =
  the second ... then which buff, quality, what it gives, how long; the note
  last, before Finish; you can always start, but it stops at the tools step
  when something is missing"): new `client/HARMONIEGardenToPlate/
  HARMONIE_CookWizard.lua`, the Cooking tab's FIRST page "wizard"
  (H.TAB_PAGES.cook = wizard / dish / craft; renderCook dispatches it). State
  self.wiz { step, rec, sel, baseKey, oi, pick[slot] = item id, follow,
  adding }. Steps: 1 recipe (list + summary, Start always enabled) -> 2
  gather (Win:wizGather, cached per scan gen + picks + dirty flags: base =
  evoList entries of the recipe's family, chips; slot candidates = ready
  (prepared the slot's way, best score) then raw from Win:recipeStock, never
  one item in two slots, vanilla K.allowed; click a slot = next candidate;
  tool = K.findTool(scan, PROCS[proc].tools[1]) (missing unless "bare"),
  heat = K.findHeat once per gather for heat methods; missing list: base
  (K.baseNeed names, water), food, tool, heat; Next disabled until empty) ->
  one step per slot (raw: "Start: <method>" = Win:startPrep with the tool;
  ready: "Put it in" = Win:dishAdd (vanilla onAddItemInEvoRecipe), waits
  until Q.filled shows the slot in the dish, H.WIZ_ADD_WAIT_MS 15 s; the
  dish item is re-found after an add by name, most slots filled, newest id)
  -> result (score + K.tierName, follows the recipe or not, main buff
  K.mainMinutes, extra buff name / level / K.extraMinutes + effect line, "eat
  it to get them") -> note (CookNotes.noteOf, CookNoteUI.openWrite when
  canWrite) -> Finish (back to step 1). The Recipes tab's "Cook it" opens
  the wizard at step 2 with that recipe. Back never goes below 1. The Dishes
  page stays for cooking without a recipe. Texts IGUI_GTPW_* + page keys
  IGUI_GTPP_Page/Next/Help_wizard (scratchpad gtp_wiz_texts.py, json round
  trip). Mock test: scratchpad test_wizard1122.py (renders + hovers every
  step, blocked without a peeler / without a pot, prepare through
  startPrep with the anti-cheat timing, put in, result texts, note, Finish,
  Recipes tab jump); test_tabs111 still passes.
- GTP 1.12.1 fury (owner 2026-11-30: "+20 percent of the whole hit is too
  strong; min OR max alone is fine, even 25"): K.EXTRA.fury = { "HIT_MELEE_MAX",
  0.25 } = MAX damage +25 percent. The weapon is never changed: NightBlind
  furyBonus gives each melee hit 0.25 x max / (min + max) x CookExtraStrength
  more (live getMin/MaxDamage, gems included; 0.5 when unknown) -- the same
  on average as a max 25 percent higher, about +12..15 percent of a hit.
  Text IGUI_GTPC_BuffDesc_fury. Mock test: scratchpad test_vitrest121.py.
- GTP 1.12.0 vitamin rest-day buffs (owner 2026-11-29: "a vitamin day paid
  with a pause day gives a buff opposite to its deficiency for 1 game day,
  checked every 24 game hours, each vitamin its own, one moodle"; values
  "half" of the proposal; K = wounds heal faster, never HP; no buff while
  that vitamin is afflicted; no endurance):
  - VitData.ApplyDailyTick (client EveryDays, as before): a day paid with a
    pause day and not afflicted -> store[vit].restUntil = world hours + 24
    (VitData.REST_HOURS); logged. restUntil is in VitData.plainCopy (MP
    sync). VitData.RestLeft / RestOn (0 while afflicted), VitData.nowHours.
  - `shared/.../HARMONIE_VitaminRest.lua` (HARMONIE_GTP.VitRest) +
    VitEffects.MaintainRestBuffs in the Checker's STAT_EFFECTS (SP here, MP
    on the server): per game hour B stress -2.5/100, E unhappiness -2.5,
    D stiffness -5 every part, C bleeding time x0.88, K scratch / cut /
    deep wound time x0.75 (methods tested first, logged once if missing).
    Steps of >= 10 game minutes, at most 2 h at once; hourly log line.
  - A (+5 percent hit damage, +10 at night, VR.hitBonus) and the FURY dish
    buff now go through `HARMONIE_VitaminANightBlind.lua` NB.modFor = one
    share per hit (+ night blindness gives back, - buffs add), measured and
    applied where zombie health lives (SP here; MP server, client reports
    the measured damage, server recomputes from its own data). The 1.11.3
    client-side setHealth file HARMONIE_CookCombat.lua is REMOVED: B42 MP
    applies zombie hits on the server, so a client setHealth could be undone.
    Fury on an MP client is read from K.myBuffNow, on the server / SP from
    K.extraActive; guns get no fury (weapon / primary hand isRanged).
  - Moodle GTPVitRest (client VitaminMoodles, good level 1 = 0.65): title
    IGUI_GTPV_RestTitle (%1 count), per vitamin IGUI_GTPV_RestLine (%1 name,
    %2 letter, %3 game h, %4 real min) + IGUI_GTPV_RestDesc_<vit>; names
    IGUI_GTPV_RestName_<vit>; Moodles.json fallbacks; icon
    tools/gen_dishbuff_icon.py draw_vitrest. Guide: IGUI_GTPG_HowItWorks tail.
  - Mock tests: scratchpad test_vitrest120.py (grant, sync copy, effects,
    steps, hit shares, deficiency still works, expiry), test_vitrest_mp120.py
    (MP client report with fury, no report for guns),
    test_vitrestmoodle120.py (EN / TH moodle text, keys, no bare %).
  - Guide window tabs like TWA (owner, same day: "too many tabs -- do it
    like TWA"; picked cooking / vitamins / guide, open on the last page):
    H.MAIN_TABS gCook (cook, prep, recipes) / gVit (overview, vitamins,
    foods) / gGuide (other -- one page, opened straight away, no chooser).
    A chooser id as win.tab -> Win:renderChooser (one big card per page:
    tab_<page>.png, IGUI_GTPG_Tab_<page> + _Tip; click = open). "< Back"
    (IGUI_GTPG_Back) left of the tab bar on a page under a chooser
    (H.parentOf). H.GROUP_OF / H.validTab / H.isChooser. Last page or
    chooser kept in HARMONIE_GTP_Guide.txt "tab=" (H.lastTab, saved when it
    changes, read by Win:new; first ever = gCook). H.TABS stays the page
    list (hub "open a tab", H.open(p, beside, page)). Texts
    IGUI_GTPG_Tab_gCook / gVit / gGuide (+ _Tip), IGUI_GTPG_Choose. Mock test:
    scratchpad test_guidetabs120.py (loads the real window file).
- Chopping game: TWICE the cuts (`CUT_MUL` 2, one click = one cut; owner
  "หั่นเพิ่มเป็น 2 เท่า"). "Half the minigame time below the dish's level" was
  tried and taken back (owner: original time).

## Mercenary Is Life 2.0 = Fitness (no guns since 2026-12-10)
- Owner 2026-12-10: "take everything about guns out of MIL -- a Fitness tab
  for exercising instead" (chose: delete every gun item, Start buttons, keep
  the name and the id HARMONIE_ModernFirearmsSystemFix), then the same night
  the "HARMONIE Fitness 2.0" design (muscle targeting, posture control, XP
  rotation) with "decide yourself, tell me what you decided". MIL 2.0.0.
- EVERY gun file is gone (scripts, models_X 2 GB, textures, sounds,
  animations, the whole MFS Lua, the gun sandbox pages, tools/ours,
  import_mfs.py). Gun items in old saves disappear. The MIL notes ABOVE in
  this file (Known traps, Hub, MIL x.y) are history -- they describe code
  that no longer exists. CREDITS.txt / mod.info / workshop.txt rewritten;
  no `incompatible=` line any more.
- Kept: the hub copies, the red window frame (header buttons, tabs, cards,
  pin, text size, settings) and the global HMLWorkbench with open(p, nil,
  true) / TABS / instance:setTab -- the hub card "mfs", Hub.TABS /
  OPEN_TAB and the action bar call it unchanged.
- Files (42/media/lua):
  * shared/HARMONIE_MIL_FitData.lua (HMLFit): sandbox F.sv / on / num
    (namespace HARMONIE_ModernFirearmsSystemFix, F.DEFAULTS = the sandbox
    defaults -- keep both in step); 40 muscles F.MUSCLES (id M01..M40, name
    slug, group, class L 150 / M 100 / S 75 / T 60 XP per cycle, cap
    override M01 / M03 120; cooldown from Large/Medium/Small/
    StabilizerCooldownHours x MuscleCooldownMultiplier); 13 groups (shared
    fatigue); 5 areas; 12 BONUS groups (max 10..5 percent, weighted average
    level, never a sum); 12 posture controls in 9 FAMILY sets (ideal range +
    RELATIVE shift of muscles the exercise already uses -- a posture never
    adds an unrelated muscle); 48 EXERCISES (kind reps / hold / selfres,
    vanilla anim, base XP, strength / fitness share, endurance cost,
    activation table summing to 1, primary group). Rules: activation /
    postureQuality / targetAccuracy, state {m = {p, c, f, cd, lt}, g, hr}
    in ABSOLUTE game hours, decay (fatigue -15 / group -10 per game h; a
    cycle resets when the cooldown is over -- or, not full, its rest time
    passed since lt -- AND fatigue <= 30), status READY / TRAINING / NEAR
    (<= 25 percent left) / SATURATED (first 15 min of a cooldown) /
    RECOVERING, applyRep (RepXP = base x PQ x MQ x RQ x fatigue efficiency
    x MuscleXPMultiplier; per muscle min(want, room); cooling = want x
    MuscleXPOnCooldown percent; the rest is LOST unless MuscleXPOverflow;
    fatigue grows either way; Strength / Fitness XP = awarded total x
    sf / ff x Strength/FitnessXPConversion 0.4), preview (on a copy),
    enduranceCost (0.0045 x cost x (1 + 0.3 brace) x EnduranceDrainMultiplier,
    minus the primary group's bonus), recommend (XP of a good rep now per
    endurance), bestFor, pack / unpack (rounded; unknown ids dropped).
    LEVEL_XP cumulative 100 / 300 / 600 / 1050 / 1650 / 2400 / 3400 / 4600 /
    6100 / 8100. The document's 11.3 example (7.695 -> 5.39) is a test.
  * shared/HARMONIE_MIL_FitServer.lua (HMLFitServer, authority only):
    commands on module "HARMONIE_MIL": ask / begin {ex, posture, target}
    (server computes PQ; refuses when the system is off or endurance <
    0.10) / posture / rep {mq, rq, form} (one per packet, at least 1.1 s
    (selfres 1.3 s) apart, else dropped + logged once) / hold {sec, q, form}
    (credited <= server elapsed + 0.25 and <= 5 s) / done. Each award:
    applyRep on player modData HARMONIE_Fit, addXp Strength + Fitness,
    endurance -= cost, "repResult" {xp, total, lost, saturated, en} and
    "state" (1 s gap, at once on saturation); session ends "tired" under
    0.10 endurance, "time" after 1 game h when UnlimitedWorkoutDuration is
    off. Bonuses tick (EveryOneMinute, not during a workout): endurance lost
    this minute x share comes back -- walking: calves + tibialis; moving:
    glutes + hamstrings; running / climbing: quads; moving with a heavy load:
    back; cap 25 percent; hourly log. Chest / shoulders / biceps / triceps /
    forearms / abs bonuses only lower the endurance cost of exercises they
    lead (no safe hook for "push / pull efficiency" found).
  * shared/HARMONIE_MIL_FitAction.lua: HMLFitAction = ISFitnessAction with
    an EMPTY exeLooped (no vanilla fitness XP from the same rep), the
    vanilla animation of the exercise's `anim`, 600 game minutes (60 when
    the duration sandbox is off); stop / perform tell the client.
    Vanilla Lua read from the public mirror
    Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua (sparse
    clone in the scratchpad: FitnessExercises, ISFitnessAction, ISFitnessUI).
  * client/HARMONIE_MIL_FitClient.lua (HMLFitClient): state copy (+ local
    decay), posture / target per exercise, start (hand items and worn bags
    off like ISFitnessUI:equipItems, HMLFitAction, "begin", the panel),
    stop (Finish / walking / server end: "done", action stopped, items
    back), presets Zomboid/Lua/HARMONIE_MIL_Postures.txt (3 per exercise),
    posture changes during a workout sent 0.6 s after they settle.
  * client/HARMONIE_MIL_FitGame.lua (HMLFitGame panel): reps = drag the
    green bar down / up with the ghost (tempo slow 3+2 s, normal 1.6+1,
    explosive 1.6+0.5; MQ = 0.5 depth / 0.9 + 0.5 ghost match; under half
    depth = no rep); hold = keep the dot in the ring against a drift that
    grows with fatigue, "hold" every 2 s; selfres = left button works,
    Space / right button resists, both in their zones for 1.2 s a phase
    (lift, lower), RQ = time in zone share; F05 form dot drifts with the
    exercise's fatigue (direction by exercise index, never random), drag
    back, form = 1 - 0.8 |offset| x PQ on the server (PostureDriftEnabled).
    Shows REPS / FORM / ELAPSED, the muscles' +XP or cooldown, endurance,
    Saturated notes (also a halo line), Continue / Rest / Adjust posture
    (opens the posture tab) / Finish.
  * client/HARMONIE_MIL_Fitness.lua (window frame, tabs library / posture /
    muscles / guide; with DetailedMuscleSystem off "library" is the first
    version: the game's 7 exercises with Start, W:renderFitness) and
    client/HARMONIE_MIL_FitTabs.lua (renderLibrary with area / recommended
    chips; renderPosture: front + side figures, a green handle per control
    on its own track (W.HANDLES), bright = safe range, quality, target
    (click a simulator line), simulator, presets, Start / Finish;
    renderMuscles: body map W.MAP (40 boxes, mirrored), status chips, list,
    detail with best exercises, bonuses).
  * shared/HARMONIE_MIL_AdminTests.lua: give barbell + dumbbell, Strength /
    Fitness 10, mil_rest (endurance full, stiffness 0).
- Texts: tools/texts_mil.py (rewrites IG_UI.json keeping IGUI_HUB_*: 40
  muscles IGUI_MIL_M_*, 48 exercises IGUI_MIL_Ex_*, controls IGUI_MIL_Ctl_* +
  CtlTip_*, UI IGUI_MIL_Fit_*, guide 1..8). Sandbox: tools/gen_sandbox_mil.py
  (24 options, page HARMONIE_MILFitness) -> sandbox-options.txt +
  Sandbox.json. Art: tools/gen_mil_art.py (python3.12 here) -> MIL_UI
  tab_library / posture / muscles / guide / fitness, emblem = dumbbell,
  poster / icon.
- Decisions taken alone (owner asleep): 48 exercises with activation tables
  of our own (push-ups use the document's table); stick figures with one
  green handle per control instead of free joint dragging; holds and
  self-resistance as described above; the vanilla animations reused
  (curls / raises use the biceps-curl animation with empty hands, prone and
  floor work the sit-up one); the game's own Fitness right-click is left
  as it is (it still gives vanilla XP outside this system); a dead
  character's muscles go with it (player modData); no wall / step check for
  incline / decline push-ups.
- Mock tests: scratchpad test_fit200.py (rules, the document's examples),
  test_fitui200.py (window tabs, handle drag, SP start -> server -> state,
  every minigame sends, texts / arguments / no bare percent).
- Vanilla yardstick (owner 2026-12-11: "more efficient than vanilla when done
  fully in the same time; how long in real life?"). Read from the game
  42.20.2 (decompiled Fitness.java / IsoPlayer / PerkFactory, public mirror
  Ketum-Git/PZ-Javacode, saved in the scratchpad untrusted_vfit/ -- NOT in
  the repo): push-up 6 Strength XP a rep (incStats: arms 4 + chest 2 x
  xpMod; the level bonus is an integer division = always 0; MP truncates to
  int), a rep every 1.3 real s (ISFitnessAction.serverStart periods: squats
  3.0, sit-ups 1.3, burpees 2.4, barbell 2.2, dumbbell press 1.5, curls 1.9),
  0.015 endurance a rep (x1.3 heavy), stops at endurance moodle 3 (< 0.25).
  Strength / Fitness level XP 1500 / 3000 / 6000 / 9000 / 18000 / 30000 /
  60000 / 90000 / 120000 / 150000 (x1.5 in AddPerk), Lua addXp = the same
  AddXP path as the game's own exercise (protein x1.5 Strength, sandbox
  multipliers). Endurance comes back 0.000031 x 48 a real second standing
  (x5 sitting) x Fitness recovery 0.7 (lv 0) .. 1.6 (lv 10) -- real time,
  NOT game time, so DayLength does not change how long training takes.
  Rule now (HMLFit.applyRep / enduranceCost, F.VANILLA_*): everything per
  SECOND -- a rep counts the real time since the last on the server's clock
  (1.1 .. F.REP_MAX_SEC 5.5 s; muscle XP scale = sec / F.REF_REP_SEC 2.6 =
  one Normal-tempo rep, so the document's examples at scale 1 still hold),
  a hold its seconds. Endurance = 0.015 / 1.3 a second x cost x (1 + 0.3 x
  (brace - 0.5)); the session ends at 0.25 (SV.MIN_ENDURANCE). Strength +
  Fitness XP = 6 / 1.3 a second x cost x pq x mq x rq x (awarded / requested
  muscle XP -- caps and cooldowns cut it, fatigue does not) x sandbox
  VanillaXPEfficiency (1.7, replaces StrengthXPConversion /
  FitnessXPConversion -- new key so old 0.4 values are not read), split by
  sf / ff. A full push-up set = 65 s like vanilla, 510 XP vs 300 when
  perfect. Panel line IGUI_MIL_Fit_Gained (this workout vs the game's
  push-ups), end-of-session log line has both. Estimate (scratchpad
  fit_time_sim.py, sitting rest, no sleep / food): vanilla Strength 0->10
  push-ups ~64 real h, Fitness 0->10 squats ~133 h, both ~191 h; ours
  (PushUp for Strength, Burpee for Fitness) at perfect ~54 / ~49 / ~62 h,
  at 90 percent quality ~60 / ~54 / ~69 h, at 80 percent ~67 / ~61 / ~77 h. Mock
  test: scratchpad test_fit201.py.
- Stiffness like vanilla (owner 2026-12-11, same day): HMLFitAction's empty
  exeLooped meant no vanilla stiffness. HMLFitServer.addStiffness calls the
  GAME's own Fitness on the authority side (p:getFitness(); init() once per
  session, setCurrentExercise(type), incRegularity() + incFutureStiffness()
  n times, max 10 a rep, then setCurrentExercise(anim) back; every method
  tested first, a missing one logged once). n = endurance spent x sandbox
  StiffnessMultiplier (1, 0 = off) / F.stiffStepOf(type) (0.015, heavy
  0.0195 = one vanilla rep), carried in ses.stiffAcc -- a set as tiring as a
  vanilla set leaves the same aches (push-up set: 50 steps = vanilla's 50).
  The game then does the rest exactly as for its own exercise: a 12 game h
  timer per area, +2.5 stiffness on the parts every 10 game min, less with
  regularity, more when tired, saved and synced by the game. Type =
  F.STIFF_TYPE override (Y / T / W raises, reverse snow angel, reverse fly
  -> pushups = arms + chest; glute bridge, side leg raise, hip adduction ->
  squats = legs) else the animation. Not reproduced: the game's exeTimer
  (private, set only by exerciseRepeat), so regularity from our exercises
  does not decay after 24 h without that exercise. repResult carries stiffH
  (timer / 6 game h), stiffInc (piled-up 10-minute steps) and stiffAreas;
  panel line IGUI_MIL_Fit_StiffIn / StiffNow with IGUI_MIL_Fit_Area_<area>;
  guide page 7 sentence; admin "Rest" also clears the future stiffness
  (removeStiffnessValue arms / legs / chest / abs). Mock test: scratchpad
  test_fit202.py.
- Admin debug (owner 2026-12-11: "a debug so an admin can play every
  exercise's minigame without equipment"): admin test row IGUI_MIL_Test_Free
  (window flask, every tab) flips HMLFitClient.debugFree (memory only, off
  after a restart; Say IGUI_MIL_Fit_DebugOn / Off). FC.debugOn(p) = the
  switch AND HARMONIE_AdminTest.isAdmin(p). While on: FC.blocked keeps only
  car / climbing / no action (no tired, heavy load or pain limit); the
  sandbox-off window (W.blocked / whyNot / start) needs no barbell /
  dumbbell and starts the game's action with empty hands; "begin" carries
  debug = true, the server allows it only for AT.serverAllows(sender)
  (logged "allowed" / "REFUSED") -> ses.debug: no endurance used, no
  stiffness, never ended as "tired", XP and muscles as usual; "began"
  returns debug, the panel shows IGUI_MIL_Fit_DebugTag. HMLFitAction:new
  takes debug as 4th argument -> hmlDebug: its isValidStart / update lift
  the game's ISFitnessUI.enduranceLevelThreshold to 99 during the call only
  (put back at once), so an exhausted admin's action starts and is not
  stopped. A server-rebuilt action (MP) has no hmlDebug -- it would still
  stop at the endurance moodle 3, but debug uses no endurance. Mock test:
  scratchpad test_fit203.py.
- MIL 2.1.0 pixel UI (owner 2026-12-11: "rest should stop the animation;
  open with the exercise buttons; gym names in Thai; at first I did not
  know what the minigame wanted; pictures instead of text, pixel art, the
  muscle view not blocky; the minigame is not fun or pretty; text on
  hover"; mid-way: "the posture should not start in the green").
  * Art = ours, drawn by code: tools/fit_poses.py (48 exercises, joints in
    a 32 x 32 side / front view, pose a = start, b = the hard end of a rep,
    props, corner marks) + tools/gen_fit_pixel.py (python3.12) ->
    media/textures/MIL_UI/fit/ ex_<id>.png (64 px), body_f / body_b +
    m_<Mxx>_<f|b> masks + lines_<f|b> (180 x 360 = 90 x 180 art x 2, smooth
    Catmull-Rom shapes, left half mirrored), ic_<name>.png (32 px, 37 icons)
    and shared/HARMONIE_MIL_FitArt.lua (HMLFitArt: LIMBS, COL, POSES, the
    body map click grid MAP_F / MAP_B + CODE). Rerun after a pose change.
  * client/HARMONIE_MIL_FitDraw.lua (HMLFitDraw): icon / exIcon, figure(ui,
    exId, t, x, y, s) = the LIVE pixel character between pose a and b (rect
    stamps on the art grid: outline, limbs, head), bodyMap(view, k,
    colorOf, sel) tinted masks, muscleAt (grid lookup), tip.
  * Thai names = gym transliterations (texts_mil.py: พุชอัพ, สควอท, แลต,
    ไบเซ็ป ลองเฮด, กลูตแม็กซ์, ...).
  * Posture starts OUTSIDE the green: F.startPosture(exId) (each control
    F.START_OFFSET 0.18 below its safe range, else above, alternating; a
    full-range control 0.5); FC.postureOf starts there, Reset goes back
    there. Start quality 0.25 .. 0.69 (calf raises).
  * Rest = FC.pause (forceStop the action: the character stands still,
    ses.paused, onActionEnd ignored) / FC.resume (queue HMLFitAction again,
    the game's limits checked). The server session is untouched.
  * Workout panel (HARMONIE_MIL_FitGame.lua, 640 x 540) rebuilt: exercise
    picture + name, a row of icon + number cells (reps / held, form, time,
    Strength + Fitness XP -- the words and the vanilla comparison on hover,
    endurance bar), a gym stage (wall, mirror, wooden floor) with the live
    figure, a mini body map (hover = +XP or resting), icon buttons (play,
    rest, posture, help, tempo turtle / walker / bolt, finish).
    ZONE game (reps + self-resistance): a green zone runs down and up in the
    rhythm (G.TEMPO / G.ZONE_REPS; self-res G.ZONE_SELFRES slower and
    narrower); hold the mouse on the stage or Space = down, let go = up;
    the figure follows YOUR arrow; one cycle = one rep: rom = depth / 0.85,
    share = time in the zone; reps mq = 0.5 rom + 0.5 share, self-res mq =
    rom, rq = share; under 0.35 depth = no rep. Form = 0.4 + 0.6 x a running
    share (sandbox drift off: 1; on: the zone also wobbles with fatigue).
    BALANCE game (holds): a bubble level drifts (fatigue), the mouse x
    counters it, hold sent every 2 s as before. PERFECT >= 0.85 / GREAT 0.65
    / GOOD 0.40 / MISS pops, combo, sparks. First time per kind (and "?"):
    a how-to overlay with an animated mouse, one line, click = seen
    (Zomboid/Lua/HARMONIE_MIL_FitTips.txt).
  * Window tabs (FitTabs): library = filter icons + a grid of picture cards
    (kind icon, star = recommended, hover = trains + XP) and the chosen
    exercise (the moving figure, mini body maps, +XP / lost, Start,
    posture); posture = the same handles (thicker pixel figure), presets as
    icons, quality / target as icons, each control a small bar (name on
    hover), the muscle map (click = target); muscles = status dots, the big
    pixel body map (hover = name, status, level, cycle XP; click = choose),
    the chosen muscle as icon bars, its best exercises as pictures, the
    bonuses. W:iconBtn / W:exerciseMaps / W:shareColour shared.
  * Mock tests: scratchpad test_fitui200.py (rewritten for this UI; the
    old one kept as test_fitui200_old.py), test_fit201 / 202 / 203 read the
    hover tips now. Previews: scratchpad fit_harness.py + fit_shots.py /
    fit_shots2.py (python3, dumps draw calls) + fit_preview.py (python3.12,
    renders them with the Thai Loma font) -> shot_*.png.

## TETRIS IS FUN (HARMONIE_TIF, 2026-12-12)
- Owner's design document "HARMONIE - TETRIS IS FUN" ("Less sorting. More
  surviving."): a mod of its own on top of Inventory Tetris (mod.info
  require=INVENTORY_TETRIS), 4 phases. 1.0.0 = Phase 1 (separate mod, the
  button, compact UI, proximity scanner, search, sorting, Move All, Move
  Matching, Fill Stack Only, protection, settings) + Mini / Expanded modes,
  Quick Stack Nearby (Phase 2), Locate and item / type locks. Phase 2's
  rest is 1.1.0, Phase 3 is 1.2.0 (below). NOT yet: Loadout Preset,
  Transfer History / Undo, Shared Container Profiles (Phase 4); sandbox
  EnableSharedContainerLabels is still "later version".
- Files (42/media/lua): shared/HARMONIE_TIF/TIF_Core.lua (HARMONIE_TIF: log
  [HARMONIE_TIF][tag], T, call (method tested first), sandbox TIF.sv /
  svNum with TIF.SV_DEFAULTS = sandbox-options.txt, the player's settings
  Zomboid/Lua/HARMONIE_TIF_Settings.txt TIF.get / set, TIF.radius, chars /
  clusters for Thai-safe cuts), TIF_Meta.lua (TIF.meta(item): ft, name, cat,
  mod Vanilla / TWA / HTS / GTP / CFC / LWS by getModID + module, TWA tier
  through TWATier / TWAGemSocket / TWARecipeData, Tetris size, weight,
  cond, fresh, drain, fav, equipped, unique = modData TWA_* / HARMONIE_Dish
  ...; TIF.protectedWhy), client/HARMONIE_TIF/TIF_Tetris.lua (read-only
  layer), TIF_Scan.lua, TIF_Search.lua, TIF_Transfer.lua (locks, planner,
  queue), TIF_Window.lua, TIF_Button.lua. No server file: every move is
  vanilla ISInventoryTransferAction.
- Tetris facts (owner's zip, scratchpad it_src, NOT in the repo):
  ISInventoryTransferAction:isValid asks ItemContainerGrid.GetOrCreate(dest)
  :canAddItem(item) for any destination but the player's inventory; stacks
  are one FullType up to TetrisItemData.getMaxStackSize; ItemGrid
  :isUnsearched(playerNum) hides what a container holds until searched.
  TIF_Tetris NEVER builds a grid for a container nobody opened (CreateTemp /
  a new grid lays out and saves its items): info only from FindInstance;
  an unopened container's search state is read from its saved modData
  (gridContainers[type][i].searchLog[player TetrisUUID]); canAdd uses
  GetOrCreate only right before a move (the same call Tetris' check makes).
- Scanner: only while the window is open and not hidden / mini; containers
  read SCAN_BUDGET_MS 2 per frame; again on open / Refresh / another tile
  (500 ms) / range / OnContainerUpdate of a container shown (250 ms) / a
  finished move. Reachable = what the vanilla loot window lists
  (getPlayerLoot(n).backpacks); other containers within the radius (square,
  same floor, objects + corpses + car parts) are "far": shown, searched,
  never moved without walking (sandbox AllowAutoWalk + setting autoWalk ->
  luautils.walkToContainer). Order: carried, then nearest, reachable first.
- Queue: ONE ISInventoryTransferAction at a time, the next only when the
  player's action queue is empty (the game clears the whole queue when one
  action turns invalid). Each item is checked again just before: still in
  the source, not protected, Tetris canAdd. Stops on walking (> 1.5 tiles,
  stopOnWalk), aiming / attacking / chased (stopOnCombat), Stop, window
  close; 20 s per transfer at most.
- Planner: "matching" / "quick" skip unique items (TWA grade / gems, bag
  upgrades, dish data); fill-only uses the target's Tetris stack room;
  cells are an estimate (a top-up costs 0, else w x h); weight against
  getEffectiveCapacity. Preview when a move has more than previewOver
  items (default 10; -1 never, 0 always).
- UI: drawn by one ISPanel (hit rects + hover text; a hit outside the list's
  clip never catches a click -- rows scrolled away were taking header
  clicks). Hover text wraps on spaces or whole Thai letters. Buttons say
  why they are off. Opened by: a button in Tetris' EquipmentPanel top bar
  LEFT of LWS's Dress up (B.placeTetris, every frame), else on the vanilla
  inventory window title bar; Ctrl + I (OnKeyPressed + isCtrlKeyDown); the
  hub card "inv". Art: tools/gen_tif_art.py (python3.12, 33 icons + icon /
  poster / Workshop preview). Texts + sandbox: tools/texts_tif.py (196
  keys, 15 options, page HARMONIE_TIF). Workshop folder "HARMONIE - TETRIS
  IS FUN" (new, no id yet).
- Mock tests: scratchpad test_tif100.py (89 checks: scan, search, planner,
  queue, window modes, button, hub card, texts); previews tif_shots.py
  (python3) + tif_preview.py (python3.12) -> tifshot_*.png.
- TIF 1.1.0 = Phase 2 "Tetris Intelligence" (owner 2026-12-12: "ทำ Phase 2
  ของ TIF ต่อเลย"): Auto Packing, Position Lock, Grid Preview, Space Finder,
  Smart Refill (Quick Stack Nearby was in 1.0.0). New files
  client/HARMONIE_TIF/TIF_Pack.lua (TIF.Pack), TIF_Refill.lua (TIF.Refill),
  TIF_WindowGrid.lua (adds methods to TIFWindow; TIF_Window calls them
  only when they exist). No server file still.
  * Tetris API used (42.20 source, owner's zip): ItemGrid:getStacks /
    moveStack (= Tetris' own drag inside a grid: area check, tetrisLockTime
    in MP, queueModDataSync) / containsStack / _removeStack /
    _insertStack_premade / gatherSameItems; ItemContainerGrid:isItemAllowed.
    PK.api(grid) tests each; a missing one turns packing off for that grid
    (logged once). Tetris always lets an item turn (canAddItem tries both).
  * Plan on plain tables (PK.layout reads FindInstance grids only, never
    builds one): movable stacks placed again at the first free place
    (rows top-down, bottom-up with SandboxVars.InventoryTetris.EnableGravity),
    turned when it fits earlier (setting rotateToFit). Modes PK.MODES:
    compact (orders area / tall / wide / now within PK.BUDGET_MS 12, best
    kept), large, small, category, heavy, merge (gatherSameItems into the
    fullest stack; a type with a locked stack is skipped), preserve (each
    stack only slides to a free place BEFORE it, same turn). Score =
    largest empty rectangle, then fewer separate free areas. Strict modes
    never apply a worse plan ("Worse"); category / heavy may, the preview
    says so. Same layout -> "AlreadyPacked".
  * Apply: grid checked to be exactly as planned (else "Changed", nothing
    moves); moveStack for every stack whose new place is free, repeated;
    the rest (they block each other) _removeStack all, then
    _insertStack_premade all (+ tetrisLockTime in MP); TetrisClient
    .suppressSync on during it, ONE _sendModData after; every stack checked
    where planned (logged "not where planned"). On an error lifted stacks go
    back to their old places.
  * Position lock: "pos=<item id>" lines in HARMONIE_TIF_Locks.txt (LK.pos);
    a stack holding a locked id is fixed (its cells taken). Grid view right
    click / row menu "Lock its position in the grid".
  * Grid view: pane head buttons (right to left) refill / pack / grid-list
    toggle (W:drawPaneTools). Cached by SC.gen + PK.gen (Refresh rule -- no
    timer; a Tetris drag shows after Refresh). Left click a stack (From
    side) selects its row, right click = lock position / find space / lock
    item. Pack preview: grid NOW | AFTER, 7 mode chips (click = plan again,
    remembered as setting packMode), biggest space / free areas before ->
    after, stacks moved. Right click the pack button = mode menu.
  * Space Finder (PK.spaceFor): every scanned container but the item's own
    and the floor: weight, then (grid loaded) isItemAllowed, a stack with
    room (ItemStack.canAddItem) > a free place (both turns) > "afterPack"
    (a Compact pack with the item as a ghost) > "NoGridOpen" (with a cells
    estimate). Panel: Show (= To side, grid view, place outlined 60 s,
    W.spaceHl) / Move here (packs Compact first for afterPack, then one
    "selected" move).
  * Smart Refill (RF.plan): drainables = DrainableComboItem + canConsolidate()
    + same FullType -> vanilla ISConsolidateDrainable (both items must be
    in the MAIN inventory; the game uses an emptied one up); fluids = same
    FullType + FluidContainer:isPureFluid(primary) with the same fluid type
    string (tainted / mixed never join) -> vanilla ISFluidTransferAction
    (ISFluidContainer:new(fc), amount worked out when the step runs,
    FluidContainer.CanTransfer first; setting refillFluids). Not unique, not
    protected, not full / empty. Two pointers: the emptiest pours into the
    fullest. Items in a bag / box: "move" + bring first, "move" + optional
    + noProtect back after. Queue steps now have kinds (Q.STEP move / pour /
    fluid), result poured / emptied / used.
  * Settings packMode, rotateToFit, refillFluids (head "Tetris tools");
    sandbox AllowAutoPacking / AllowDrainableRefill no longer "later
    version". Icons tif_grid / tif_list / tif_pack / tif_refill / tif_pinpos
    (gen_tif_art.py). Texts +101 keys (texts_tif.py, 297 now).
  * Mock test: scratchpad test_tif110.py (84 checks) runs Inventory
    Tetris' REAL ItemGrid.lua + ItemStack.lua from it_src with mocked
    TetrisItemData / Category / Validation / TetrisClient: pack, swap
    (lift path), lock, merge, changed, preserve, gravity, worse, space
    finder, refill (drain, bag bring / back, fluids), window tools, texts.
    Previews tif_shots110.py (EN / TH) -> tif11shot_*.png. test_tif100
    still passes. Nothing run in the real game yet.
- TIF 1.2.0 = Phase 3 "Warehouse Management" (owner 2026-12-12: "ทำ Phase 3
  ของ TIF ต่อเลย"): Container Labels, Smart Routing, Auto Learn, Minimum
  Reserve, Stock Overview. New files client/HARMONIE_TIF/TIF_Warehouse.lua
  (TIF.Warehouse / Labels / Reserve / Routing / Stock) and
  TIF_WindowStock.lua (views; TIF_Window calls them only when present).
  * Container id WH.idOf(e) (the scanner sets e.lid through
    TIF.Labels.apply): "inv", "i:<bag item id>", "v:<vehicle getSqlId (else
    getKeyId)>:<part id>", "w:x,y,z:<object sprite name>:<container
    type>:<index in the object>". Floor / corpses: nil (no label, no rule
    target). A moved world object gets a new id (its label stays behind).
  * Labels: { name (<= 24 letters, "|" / newlines cleaned), icon (LB.ICONS,
    12: tif_lbl_*), colour (LB.COLORS, 8) } in Zomboid/Lua/HARMONIE_TIF_Labels.txt
    (L|id|icon|colour|name). A label's name REPLACES e.name everywhere in
    TIF (e.baseName keeps the game's); search key "in:<text>" matches either.
    Pane head tag button -> editor (name via the game's ISTextBox).
  * Reserve: K|fullType|n|name in HARMONIE_TIF_Reserve.txt. RS.counter():
    may a carried copy leave = carried count (every carried container of the
    last scan, favourites included) - n still > 0; booked only when the move
    is planned. Applied in PL.make for all / matching / quick (src carried)
    and in routing; NOT for "selected" (a hand pick). Row right click "Keep
    on me" (0 1 2 3 5 10 20); list with - / + / delete in the Rules view.
  * Routing: R|on|target id|target name|query in HARMONIE_TIF_Rules.txt
    (max RT.MAX 40, the query is a TIF search). RT.plan(From entry): per
    item protection > reserve > the first ON rule that matches whose target
    is in the scan, searchable and has room (PL.book; a full one passes the
    item on; the From container itself = "here", nothing moves; not around
    = "targetAway") > setting routeFallback (default on, not for unique
    items): the nearest reachable box already holding the type > "noRule".
    Unique items may be routed by a rule. Action "Route" (W.ACTIONS) ->
    the usual preview / queue. PL.newBudget / book / holds are exported.
  * Auto Learn RT.learn(To entry): fresh:true (a fridge with food), mod:X
    (>= 60 percent, not Vanilla), category:<longest word> (>= 50 percent),
    tier:<lowest>+ (>= 60 percent tiered), type:<ft> for the 3 commonest
    types; a query already ruled to that container is left out; the first
    3 come ticked; Save adds the ticked ones.
  * Stock ST.build(query, "name" | "count"): one row per type (unique
    items by id), total, places carried first then by distance, the reserve.
    Toolbar buttons view:stock / view:rules (W.view "stock" / "rules"; the
    search box stays and filters the stock / feeds "+ from search").
  * Settings routeFallback, stockSort. Sandbox AllowSmartRouting no longer
    "later version". Icons tif_label / stock / rules / route / learn / up /
    down / plus / trash / edit + 12 tif_lbl_*. Texts 390 keys.
  * Mock test: scratchpad test_tif120.py (72 checks, on test_tif110's world:
    ids, labels round trip, reserve with a favourite and a bag, routing
    priority / full / away / fallback / queue, rules file round trip, Auto
    Learn, stock, every view and click, texts). Previews tif_shots120.py ->
    tif12shot_*.png. test_tif100 / 110 still pass. Not run in the game yet.

## Event Nor Eated (HARMONIE_EventNorEated, 2026-12-18)
- Owner: "a new mod HARMONIE - Event Nor Eated that brings 'Christmas Time'
  (Workshop 2903870217, permission given) in -- items, models, no crafting,
  no item spawn. Players hunt zombies for the decorations, an admin places
  one bare tall tree with a right-click, players bring the items to the tree
  -> a window tab like our other mods, Christmas colours; e.g. 20 Garlands
  -> the tree gets its lights. More events later: a template in the mod;
  the original mod is not required." 1.0.0.
- Assets: `tools/import_xmas.py <ChristmasTime/42.13>` (zip NOT in the repo)
  copies models (media/models_x/HARMONIE_EVT), model textures
  (textures/HARMONIE_EVT), icons (Item_HEVT_*), the tile pack
  (texturepacks/HARMONIE_EVT_xmas.pack, mod.info pack=HARMONIE_EVT_xmas) and
  tile definitions (media/HARMONIE_EVT_xmas.tiles, tiledef=HARMONIE_EVT_xmas
  2512 -- the original used 666; sprite names new_christmastree_0..71 kept,
  so do not run both mods) and writes scripts/HARMONIE_EVT_xmas_items.txt
  (module HARMONIE_EVT: Garland, PresentBoxBeige/Green/Blue,
  JunkTreeDecorations, ChristmasToysSet, ChristmasTreeTopper + 72 tree
  moveables; trees without their own icon use the nearest look's) and
  Events/EVT_XmasLooks.lua (variant AH / CH, + "B" tall, key
  "<garland 0|1>|<orn none|toys|balls>|<top none|hat|star>" -> sprite;
  checked against the original's 200 decorate transitions). No Lua, recipe
  or loot table of the original is used.
- Code (42/media/lua): shared/HARMONIE_EVT/EVT_Core.lua (HARMONIE_EVT: log
  [HARMONIE_EVT][tag][side], sandbox E.sv / svNum with E.svDefaults (an
  event adds its own via def.sandbox), E.register(def), pure goal rules:
  need / goalState done-open-locked (`after`) / layerValues (the LAST done
  goal of a layer wins) / look / progress / running, E.findObject (marked
  modData HEVT = {id, ev}, else adopts one of the event's sprites)),
  EVT_Server.lua (shared, authority = SP / server: global ModData
  "HARMONIE_EVT" {next, inst}; commands list / give / place / admin
  (reset, remove, finish, set, variant); give takes carried items (3 bags
  deep, never favourite / worn / in hand / bag with things) only up to what
  the goal still needs, 300 ms per player, within GiveRange; goal done ->
  setSpriteFromName + transmitUpdatedSpriteToClients, "goalDone" /
  "allDone" to everyone, "inst" copy to everyone after each change; zombie
  drops at OnZombieDead per def.drops (sandbox percent, only while an
  instance is unfinished when DropsOnlyWhileActive); guards wrap
  ISMoveablesAction.isValid (pickup / scrap / rotate), ISMoveableSpriteProps
  canPickUpMoveable / canScrapObject / canRotateMoveable,
  ISDestroyStuffAction.isValid, ISInventoryTransferAction.isValid (the tree
  sprites have a container); watchdog every 10 s puts a missing object back
  and fixes a wrong look, only on loaded squares), Events/EVT_Xmas.lua (goals
  garland -> lights, toys, balls, hat (red or green Santa hat), star --
  counts and drop chances: see 1.2.0 below), Events/EVT_Template.lua (enabled = false, the how-to),
  client/HARMONIE_EVT/EVT_Client.lua (copies, answers, right-click: the
  tree "open" / admin "remove"; admin anywhere "Event: place here" > event
  > variant; tag "EVT"), EVT_Window.lua (one ISPanel for every event in
  def.theme colours, Christmas snow; tabs goals / helpers / guide / admin;
  carried counts on open / Refresh / server answers only).
- Texts + sandbox: tools/texts_evt.py (IG_UI 111 keys incl. ContextMenu_,
  ItemName 79, Sandbox 17 options page HARMONIE_EVT). Art:
  tools/gen_evt_art.py (python3.12: tab_goals / helpers / guide / admin /
  xmas / template, poster, icon, Workshop preview). Workshop folder
  "HARMONIE - Event Nor Eated" (no id yet). Standalone like TIF (no hub
  copy).
- 1.1.0 (owner, same day: "put the hub part INTO Event Nor Eated so every mod
  need not be updated; the event picture; switched off for now -- players
  must not see it, only the admins' debug to test; 10 players, 7 days, 24 h
  -- the counts must take that long"):
  * The 1.0.0 hub edits (card in the hub master, H icon in every mod, version
    bumps of the 6 hub mods) were TAKEN BACK. client/HARMONIE_EVT/EVT_Hub.lua
    adds to the loaded hub at OnGameBoot + OnGameStart (the hub's files load
    after ours and assign their tables): HARMONIE_Hub.CARDS gets card "evt"
    once (present = E.visibleTo(player 0)), Hub.TABS / OPEN_TAB.evt,
    HARMONIE_HubBoot.TAG_CARD.EVT = "evt" (picture media/ui/HARMONIE_H_evt.png
    shipped in ENE), HARMONIE_ActionBar.anyOpen wrapped, and
    HARMONIE_RegisterDebug("EVT"): open the window / 5 of every event item
    (server op testGive, admins) / place each event next to me. A new mod of
    ours can join the hub the same way instead of editing the hub master.
  * Test mode: sandbox PublicEvent (false). E.public() / E.visibleTo(p):
    until it is ticked only admins / -debug get the instance list, the
    right-clicks, the window, the hub card, give and the messages (E.toAll
    sends only to admins), and zombies drop nothing. The window shows a red
    TEST MODE chip with the reason.
  * The owner's event picture: tools/art_src/xmas_event.webp ->
    gen_evt_art.py: poster (whole picture on a blurred copy), icon (the
    tree), Workshop preview, media/textures/HARMONIE_EVT_UI/banner_xmas.png
    (title strip, def.banner) at the top of the guide tab and the
    "no object yet" page.
  * Balance (EVT_Xmas comment): ~100 player-hours a day x ~60 kills a
    player-hour x 7 days = ~42,000 kills; each count ~95 percent of the
    expected drops -> garland 400 at 1.0, toys 240 at 0.6, balls 160 at 0.4,
    hat 80 at 0.2, star 40 at 0.1, presents 0.1 each; every goal ends near
    day 6.5-7. Counts are read live (an admin may change them mid-event).
- 1.2.0 (owner, same day): "the picture is for the game window, not the mod
  -- mod pictures like our other mods; 10 online on average, not 4; garland
  1000, toys 500, balls 300, hat 150, star 5 -- work out the drop rates;
  sandbox for counts and rates; present boxes do not drop (kept for
  something else); any item, any time, any order, anyone":
  * Poster / icon / Workshop preview from mods/_Posters/gen_posters.py
    (emblem e_event = tree + star + present, ICON_MODS; the script now takes
    mod ids as arguments to draw only those). gen_evt_art.py writes the tab
    badges and banner_xmas.png = the owner's WHOLE picture (1024 x 576),
    shown on top of the guide tab's left card and on the "no object yet"
    page.
  * Goals have no `after` any more (the core still supports it); the look
    shows balls over toys and the star over the hat when both are done.
  * Drops: present boxes removed (XmasDropPresent gone); the roll is in
    millionths (ZombRand(1000000) < percent x 10000) so 0.008 works.
    Plan: ~60 kills a player-hour x 10 online x 24 h x 7 days = ~100,800
    kills; chance = count / (0.95 x kills): garland 1.05, toys 0.52, balls
    0.31, hat 0.16; the star (5) at 0.008 = ~8 expected, 90 percent chance
    of 5 within the week (0.005 would be a coin toss) -- it may end before
    the rest; the tree completes only when all five are done.
- 1.3.0 (owner, same day): "a smiling person on the mod picture; the extra
  tab pictures by code, pixel; star chance 0.01 -- how many?; a finished
  item type OPENS the tree skins that use it instead of piling everything
  together, so players see every look; it can be set to random":
  * Poster emblem e_event = a smiling person (_Posters/gen_posters.py).
  * tools/gen_evt_pixel.py (python3.12, our own pixel art, NEAREST scale):
    tab_goals / skins / helpers / guide / admin / xmas / template (16 -> 64),
    rank_1..3 medals, lock, dice (16 -> 32), header_xmas.png (256 x 20 x 4:
    night, snow, garland with bulbs, pine corners -- def.header, top of the
    Decorate tab), complete.png (128 x 64 x 4: ribbon "COMPLETE!" in our
    5 x 7 pixel font -- def.complete, over the tree when every goal is
    done). gen_evt_art.py calls it and writes banner_xmas.png.
  * Star: 0.01 percent -> ~10 in the week; need 7 (87.5 percent chance by
    day 7, 7th on average day 4.9; 10 would be 55 percent).
  * SKINS (EVT_Core): a skin = one key of the variant's looks; unlocked when
    every non-base value has a DONE goal giving it (E.skinNeeds /
    skinUnlocked / skins / unlockedSkins, bare always open). inst.skin =
    shown key; a finishing goal sets it to E.goalSkin (that goal alone);
    E.currentKey = skin if unlocked else bare (def.skins == false keeps the
    old all-together look). Server "skin" {id, key} / "random" {id, on}:
    visible players when sandbox PlayersChangeSkin (true), within 30 tiles,
    SkinCooldown (10 s) per player, admins always; random: S.randomTick in
    the watchdog every SkinRandomMinutes (5) real minutes picks another
    unlocked skin; reset clears skin / random. Window tab "skins": grid of
    the 18 looks (tile sprite, lock, name = its goals, "on the tree now"),
    click = show, Random button; hub tabs goals / skins / helpers / guide.

- 1.4.0 (owner, same day: "the Santa hat spawns in the holiday boxes -- you
  did not forbid it; cut every other source, everything only from zombie
  drops; maybe other sources later, not now"):
  * Every item a drop (or the admin testGive) makes is marked
    modData.HEVT_src ("zombie" / "test", E.markEvent). E.carried marks an
    unmarked goal item kept = "notEvent" while sandbox OnlyZombieDrops
    (true): give never takes it; E.countFree returns n, kept, other and the
    window's "You carry" hover says how many did not count
    (IGUI_EVT_NotEventTip). So house-loot Santa hats, a Santa zombie's own
    worn hat and items another mod makes never count.
  * server/HARMONIE_EVT/EVT_Loot.lua (E.Loot): at OnPostDistributionMerge
    every type an event uses (goal items + drops, full and short names) is
    removed -- "type", weight pairs of every `items` list under
    ProceduralDistributions.list, SuburbsDistributions, Distributions,
    VehicleDistributions (recursive, junk lists too); logged with each
    entry. Sandbox NoEventItemsInLoot (true) switches it off. This also
    takes the vanilla Santa hats out of the world while the mod is on.

- 1.5.0 (owner 2026-12-24: "an admin pressed remove on the tree by mistake,
  can it come back as it was?", then "let me spawn the tree already
  complete"):
  * shared EVT_Restore.lua (E.Restore, authority): store.bin = the last 10
    removed instances + resets that had progress (whole records). Admin tab
    left card "Bring back" (W:renderBin; C.bin = summaries, sent to admins
    with "list" / after each change): Put back (same id, square, record;
    refused while MaxPerEvent is reached or the place is unknown; a reset one
    goes back INTO the standing instance) or Add to this (R.merge into the
    chosen instance, two clicks).
  * Lost before 1.5.0: R.readLog reads Zomboid/Lua/HARMONIE_EVT_Restore.txt
    on the server (the "[HARMONIE_EVT][Server][server]" lines of
    server-console.txt / Logs) and R.parse rebuilds instances: the running
    total "(n / need)" gives the count and makes a gift line one of a kind
    (a line in two files counts once), givers, place, look, skin.
    KEEP the wording of the Server LOG lines (placed event / gave / goal
    DONE / now looks like / admin <op> / removed) -- the parser reads them.
    store.back[id]: put back once, never offered from the log again.
  * Right-click remove is a submenu "Yes, remove it".
  * place {full = true} (right-click > event > "Already complete" > look) and
    admin op finishAll (admin tab "Finish all"): S.finishAll = every goal
    done, all skins open, skin = E.lookKey (everything together), doneAt; no
    allDone broadcast; the event does not run, so no drops.
  * Mock test: scratchpad test_evt150.py. Not tried in the game yet.
- Not checked in game: the tree's lights (the lit sprites have lightswitch
  properties, but an IsoObject.new object is not a light source), whether a
  B42 save gives a placed tree a container back from its sprite (the
  transfer guard covers it), the texture of a tile sprite drawn in the
  window by getTexture(sprite name). Mock test: scratchpad test_evt100.py.

## ROCK N ROLE (HARMONIE_RockNRole, 2026-12-24)
- Owner: "a new mod: a skill stops at the vanilla XP threshold and is raised
  by pressing it in a skill tree window; full XP is condition 1, more may
  come; the tree fills the screen, closes with a button and ESC, has a guide
  tab, a tab for active abilities, one for the tree, one for the character; a
  small movable icon always on the screen with a red number when XP is full."
  It started as "Skills Limiter" and got its name before the first release.
  For a NEW server: TWA, HTS, MIL and GTP are not used there any more; the old
  skill limiter goes away. 1.0.0 = phase 1.
- Phases: 1 = levels, tree, window, icon, opening abilities (1.0.0). 2 = the
  active slots do something + 4 professions (01 lumberjack, 08 trapmaker, 18
  traditional_healer, 33 rescue_specialist) = 20 abilities (1.1.0, below).
  3 = the other 29 in batches: A = 8 fighters and runners (1.3.0, below), B =
  nature + food (06 07 09 10 11 12 13 14 17), C = craft + repair (02 15 16 24
  25 26 29 30 31 32), D = cars (27 28). An ability without an effect says so everywhere
  (IGUI_RNR_NoEffectYet, shown when not K.works(id) = no FX.DEF entry): never
  FX.def one whose effect does not work. Abilities need not follow the owner's
  first list ("change them").
- Files: shared/HARMONIE_RNR/RNR_Core.lua (HARMONIE_RNR = K: log
  [HARMONIE_RNR][tag][side], pure rules), RNR_Data.lua (GENERATED), RNR_Server
  .lua (decides; SP and the MP server), client/HARMONIE_RNR/RNR_Client.lua
  (copy of the state, colours, messages), RNR_Window.lua (full screen window
  + drawing kit), RNR_Tree.lua, RNR_Tabs.lua, RNR_Float.lua (the icon),
  RNR_Hub.lua (joins the hub at runtime like Event Nor Eated; no hub copy).
  K.VERSION in RNR_Core.lua is logged at start: raise it with modversion.
- HOW A LEVEL IS HELD (IsoGameCharacter.XP.AddXP, decompiled 42.20): the game
  levels a skill only on the AddXP call that CROSSES the threshold; at or
  above it XP simply grows, up to the total of level 10. A level we did not
  approve is put back after that call (AddXP event, else next tick) with
  setPerkLevelDebug, which fires no event.
  * NEVER put a level back inside the LevelPerk event: the game's loop reads
    the level again and never ends -- the game HANGS.
  * Parking: when the XP still missing to the line is small (no more than the
    gain just made, and <= max(5, 5 percent of the level's need)) the XP is
    put ON the line at once (setXPToLevel), so the call that would cross it
    never comes. A large gain (TV, books) can still cross in one call: the
    level is put back after it and the game's own "+1" may flash once.
  * The game's LevelPerk handler (recipes / traits by level) is wrapped so a
    held level gives nothing (S.wrapLevelPerk).
  * Extra XP is kept (sandbox KeepExtraXP) up to the game's total for level 10.
  * Known and left: a skill book can be read again while the XP is above the
    book's last line, so its XP multiplier is not taken off at the crossing.
- Store: global ModData "HARMONIE_RNR" (see the head of RNR_Server.lua), never
  the player's modData (a client can send that over ours). An old character
  starts again ONCE (ResetOldCharacters) at its trait + profession levels,
  Strength / Fitness 5 + those; what it had is kept (e.old) for the admin's
  Restore. A new character is taken as it is.
- Abilities: both skills >= the ability's level and the one before is open
  (AbilityInOrder). Opened stays open; a skill that falls below = "paused".
- THE WHEEL (owner: "lines out per skill with 10 points, click the point =
  raise it, the one before first, the line glows to it, grey to white; the
  abilities come from both lines meeting half way; round = level 1-10 as a
  symbol; abilities square / pentagon / hexagon / octagon / dodecagon", then
  "Strength and Fitness as nodes outside, left and right", "use each
  character's own colour"): places are parts of the radius in
  tools/rnr_wheel.json -> K.WHEEL and the pictures, so both always agree.
  Line i lies between profession i-1 and i (K.ORDER[i] = PROFS[i].left); its
  colour is the mix of those two (C.rgbOf). The wheel at rest is ONE picture
  (wheel_base 1024, wheel_big 2048); only raised / ready / open things are
  drawn over it, grey points only when closer than the picture is sharp
  (R > 1100). Glowing lines = one textured quad each (W:beam, line.png,
  javaObject:DrawTexture with 4 corners like vanilla drawTextureAllPoint).
  White = raised or ready; colours = professions; gold = window frame only;
  the red dot = "press me". Level symbols are Roman numerals.
  * Zoom x1..3.6 with the mouse wheel around the mouse, drag > 7 px = move
    (then the click is dropped), buttons bottom right; the wheel over the
    right panel = next profession. The places are worked out again only when
    the view moves (place()).
  * A click sends only the NEXT point of a skill whose XP is full; other
    points say what is missing. Pictures <= 40 px use the "_s" twins.
- 33 characters = the owner's own art (Project Ragnarok sheet, not in the
  repo): tools/faces_rnr.py <survivors.webp> -> p_<id>.png (round, 96) and
  pic_<id>.png (256). Name / age / story on hover, from tools/rnr_data.json
  (English stories are our translation).
- Generators (never edit their outputs): python3 tools/build_rnr.py (texts,
  sandbox, RNR_Data.lua from rnr_data.json + rnr_wheel.json), node
  tools/art_rnr.cjs (every other picture, Playwright). A percent sign in a text
  is written {pc}.
- Sandbox (page HARMONIE_RNR): Enabled, LockPassive, KeepExtraXP,
  ResetOldCharacters, AbilityInOrder, ReadyNotice -- all on; AbilityEffects
  (on), CooldownPercent (100, 0..500; 0 = no waiting).
- UNVERIFIED in the game: when an MP server sends a new XP / level to the
  client (we send our own state and correct the client's copy: the line "own
  copy ... corrected here" in the client's console), names against 42.23
  (read from 42.20 Java / 42.22 Lua), the look of the glowing lines, ESC.
- Mock tests: scratchpad test_rnr100.py (rules, SP / MP, old characters,
  admin), test_rnrui100.py (every one of the 330 + 20 points, 165 abilities,
  33 faces clicked, zoom, drag, six screen sizes, EN / TH); previews
  rnr_shots.py LANG W H tab.

- ABILITY EFFECTS (1.1.0, phase 2). `shared/HARMONIE_RNR/RNR_Effects.lua` (K.FX)
  + one file per profession `RNR_Job_<Name>.lua`: FX.def(abId, { cd seconds,
  dur, use, tick, done, person = tiles, learn = {recipes}, window }) -- see
  the head of RNR_Effects.lua. A new profession = a new job file + the
  real wording in tools/rnr_data.json (den / dth) + build_rnr.py.
  * Client sends only { slot, to }; the server looks up what is in the slot,
    checks active / cooldown / distance and does it. Cooldowns are real ms in
    the player's record (e.cd), "running" ones in memory (FX.on). K.has(p,
    abId) = opened + both skills high enough + AbilityEffects on;
    K.ownerHas(name, abId) also works for someone offline (traps).
  * Anything done to another person asks that person first (RNR_Box ask, 30 s;
    the distance is checked again when the answer comes). No = no cooldown.
  * client RNR_Slots.lua = the 4 boxes on the screen (shown when a slot is
    filled; click / number pad 1-4, changeable in Options > Mods; drag;
    since 1.2.0 a 5th, bigger box for the ultimate), RNR_Box.lua = report / ask windows, RNR_Look.lua =
    right-click facts, RNR_Herbs.lua = the herb table with its timing game.
  * Lumberjack: wood_sense (right-click a tree; logs learned per tree size,
    S.store().logs), efficient_chop (-20 percent endurance), clean_cut (25
    percent for 1 log), timber_line (client queues ONE vanilla chop action at a
    time, 5 trees, 10 tiles, -35 percent; nothing cut = no cooldown),
    prime_timber (ultimate since 1.2.0; buildUtil.checkCorner wrap: health
    x1.5 while it runs, +1 log a tree, chopping at half the endurance).
  * Trapmaker: STrapGlobalObject wraps. checkDestroy: half the calls dropped
    (knot_mastery); addAliveAnimal: animalAliveHour 0 during the call while
    live_capture runs (ultimate since 1.2.0: pressing it also rolls 6 chances
    on every baited empty trap of yours). trap_network = own traps within 150
    tiles.
  * Healer: elements report; massage 30 percent, once per 12 game hours per
    PATIENT; herb table: 2 herbs per effect + mortar (kept), herbBegin ->
    herbMake (minimum time), quality 0.6..1.25 is capped by the server. Remedy =
    Base.RNR_HerbRemedy, effects in modData RNR_fx / RNR_q / RNR_for; the same
    effect again within 2 game hours = a quarter. Item key OnEat =
    HARMONIE_RNR_OnDrink, and ISEatFoodAction.complete is wrapped in case the
    game does not call it (never twice).
  * Rescue: breach (ISForceOpen attempt wrap, ISUnbarricadeAction duration),
    rescue_swing (the attacker's OnWeaponSwingHitPoint -> "strike"; the SERVER
    picks up to 5 zombies in front; each client moves the zombies it knows by
    online id). Hits per swing (MaxHitCount) are NEVER changed: anti-cheat.
    last_stand (3 zombies within reach, gives back 40 percent of the endurance
    used), emergency_escort (never health).
  * Changed from the owner's first list because the plain game cannot do it or
    the old mods are gone; the list with reasons is in the PR of 1.1.0.
  * Debug tab / HARMONIE debug menu: cooldowns off, herbs, "try: <profession>"
    (both skills 10, all five open, the pressed ones in the slots).
- ULTIMATES (1.2.0, owner: "ability node 5 must be the ultimate of that
  profession, pressed, with a cooldown, a slot that holds only one and cannot
  be changed while on cooldown"): all 33 abilities of level 10 are type "U"
  (K.isUlt(a) = lv >= 10; the "masters" rule of 1.0 / 1.1 is gone). eq[5]
  (K.ULT) is their only slot, S.ultHeld(p, e) = ms left while it runs or
  cools down: S.equip refuses any change / take-out then (Why_ultHeld, with
  the seconds). S.tidySlots moves an ultimate out of slots 1-4 once
  (e.ultSlot). A new ultimate: FX.def with cd, and a real pressed effect.
- PIXEL PICTURES (1.2.0, owner: "ability pictures as high resolution pixel
  art, with a little of the profession's colour in the picture"): 165 of our
  own, a_<profession>_<1-5>.png 128 px + _m 64 px (dot for dot) + _s 36 px.
  tools/pixel_rnr.py = the painter (64 x 64, materials with 6 shades, 'P' =
  the profession's colour; the frame keeps the step's shape: square, pentagon,
  hexagon, octagon, 12 corners, gold for ultimates), tools/things_rnr.py = 154
  things, tools/abilities_rnr.py = one composition per ability id. Order:
  build_rnr.py, abilities_rnr.py, then art_rnr.cjs (it puts them, dim, into
  the wheel). WIN.artOf(a) + WIN.tintOf(state); W:pic picks the size by width.
  A picture never says what an ability does alone: the hover box has both.
  The old shape badges (ab_on_ / ab_of_ / shapeOf) are gone.
- PHASE 3 BATCH A (1.3.0): 03 security_guard, 04 assault, 05 gunner, 19
  paramedic, 20 courier, 21 scout, 22 assassin, 23 blade_instructor = 40
  abilities (60 work now). Two shared engines, then small job files:
  * RNR_Body.lua (authority, once a second): FX.eachSecond(ab, fn), FX.saver
    (ab, fn -> share of the endurance used that comes back; shares add up,
    -0.5..0.7), FX.trait(ab, "GRACEFUL" | "INCONSPICUOUS", fn): the game's own
    trait is ON only while fn says so (+4.5 s, so it does not flicker), ours
    are marked in modData RNR_tr and taken off after a crash; a trait the
    player chose is never touched; sent with sendSyncPlayerFields(p, 2) only
    on change. FX.bleeding, FX.gun, FX.weaponIs, FX.num (a number for the
    screen), FX.xp, FX.marksOf + "marks" (own way / seen zombies, own store).
  * RNR_Fight.lua (authority): FX.onHit(ab, fn(p,e,z,w,c)) sets c.add (share
    of the damage more), c.stagger / c.down (percent), c.kill, c.shove;
    FX.onShove, FX.onKill, FX.hand("reload" | "equip", ab, fn -> speed). The
    hit is judged at OnHitZombie (it comes BEFORE the damage and before the
    zombie takes a target: z:getTarget() is still the state before the hit),
    the damage measured a tick later; the server tells every player within 80
    tiles ("zed") and each game does it to its own copy. A client never
    decides. FX.forget = zombies that do not SEE the player drop their target.
  * Client: RNR_Hud.lua (HU.add(ab, order, fn(p) -> text, colour): one line
    only while there is something to say; gold bar = drag; button in the
    active tab hides them), RNR_Gun.lua (aim / recoil / moving numbers of this
    player's own shooter), RNR_Marks.lua (drawn over ISWorldMap.render, own
    map only), RNR_Takedown.lua (timing game; the server started it and
    checks time, distance and the zombie again).
  * A gun is never made ready sooner than G.SHOT_MS 300 after a shot: the
    server's AntiCheatHitWeapon counts single shots under 150 ms apart as
    "attack rate is too high" (kick). MaxHitCount and range are never changed.
  * Ability with a choice: FX.def picks = { {id, key}, ... } -> menu ->
    use(p, e, args.pick) (combat_stance).
  * Changed from the first descriptions (git show ea26917:mods/
    HARMONIE_RockNRole/tools/rnr_data.json) because the plain game has no safe
    way: Defensive Stance / Hold the Line = shoves knock down more often +
    effort (were "stronger shoves, slower walk / lose balance less");
    Trigger Discipline = 1 shot in 10 double damage (was +10 percent crit:
    would change the gun); Mobile Assault = aim spoiled half by moving (was
    reloading while moving); Rescue Carry = endurance back, less pain for a
    hurt player beside you (was carrying); Delivery Contract = a place + XP
    (was a parcel with a receiver and a fee); Noise Awareness = tiles in a
    line (was a ring); Silent Running / Soft Step / Low Profile / Ghost
    Route = the game's traits Graceful / Inconspicuous (were own percents);
    Silent Blade = zombies that do not see you stop coming (was quieter);
    Chain Execution = 15 s, 5 kills (was 3 in a row after a takedown);
    Combat Stance = damage / effort / stagger and Blade Dance = damage +
    effort (were attack speed); Golden Minute = 20 min cooldown (was once
    a game day).
  * Mock test: scratchpad test_rnrfx130.py (114 checks: SP EN / TH, a server
    linked to two clients, forged messages), world rnr_world2.lua, pictures
    rnr_shots3.py. UNVERIFIED in the game: setTarget(nil) as "forget", trait
    sync, aim / recoil / moving numbers in MP, Kill / applyDamage from the
    server, isDoShove on the server, zone names TownZone / TrailerPark / Nav,
    addPlayerHomingPoint, drawing on the map, ReloadSpeed in MP.
- UNVERIFIED in the game (1.1.0): the OnEat key of the item, isItemFresh on a
  trap, knock-down of zombies seen by other MP players, the stat sync after a
  server change (falls back when a sync function is missing), tree names from
  the texture, forageSystem.getCategoryBonus in MP, number pad names.
- Mock tests: test_rnrpics120.py (every picture exists, differs and shows its
  profession's colour); scratchpad test_rnrfx110.py (113 checks, SP EN / TH and a server
  linked to two clients; runs the game's own ISChopTreeAction, ISForceOpen,
  ISUnbarricadeAction, ISEatFoodAction and trap functions, which are not in
  the repo).
- 1.3.1 (owner 2026-12-24, in the real game: "cannot click a node"): two ways
  a press on the wheel was lost without a word, both shown with the mock on
  1.3.0: (1) 7 px of movement between press and release counted as dragging,
  even with nothing to drag (zoom 1); now a drag needs zoom > 1 and 14 px,
  and the place of the PRESS counts. (2) the click used what was under the
  mouse when the window was last DRAWN; now W:clickWheel looks it up at the
  press itself. Never keep "what is hovered" from render() for a click. Every
  press answers on the message line (raised, what is missing, "Pressed: X")
  and is logged: `[Window] click x, y: node <id> (zoom ..)`. Not confirmed yet
  that these were the owner's cause: no console.txt of that session.

- ROCK N ROLE 1.16.1 (owner: "grey is meant for what is ON A SLOT"): only the
  slots turn grey (the bar and the four slots of the window: artTile with
  `grey = true`), never the lists. C.lackOf answers only for a slotted ability.
  Ability tab: a tick "only the abilities I have", on at first, kept in the
  prefs file as `mine` ("0" = off); it replaces the buttons all / open.
- ROCK N ROLE 1.16.0 (owner: "an Active that needs things must not be
  pressable, grey it; hover says what is MISSING, not everything; tools by
  tag, not only by name"):
  - ONE question for screen and server: `FX.lack(p, ability, pick)` -> list
    of { ic, key, n }. An ability gets it with `lack = N.lacks(q, things)` in
    its FX.def (q = needs / tool / tools as for crafts; things = { ic, Need_
    key, test }). FX.use asks it before d.use and answers Why_lack; the client
    (SL.lack, looked up at most every 0.7 s) greys the slot, the tile in the
    Ability tab, a choice in the menu, the right-click option and the work
    window. A new Active that takes things MUST have `lack`. Its test runs on
    the client too: use nothing only the server knows (sensors stay a refusal).
  - Tags: `N.tag(set, { "base:hammer" }, never)` beside the names, and
    `N.fits(set, item, type)` in place of `set[type]`. Asked once per full
    type. hasTag takes an ItemTag, never a string: only through N.hasTag.
    The game has NO tag for blowtorch, candle, nails, screws, scrap, plank,
    clay, bricks, toolbox, engine parts, electronics: names only. A radio
    counts by getDeviceData():getIsTwoWay().
  - UNVERIFIED in the game: everything of 1.16.0 (mock tests only).
- ROCK N ROLE 1.15.2: the owner's own portraits of the five Lifestyle
  professions, cut from his sheet (34 - 38, 1536 x 1024, not in the repo) with
  `tools/faces_life.py <sheet>`, same two pictures as `faces_rnr.py`. The card
  shows their numbers 34 - 38 as on the sheet, not 01 - 05.

- ROCK N ROLE 1.15.1: the five Lifestyle professions have colours of their own
  (owner: never one of the 33): performer #E11D48, housekeeper #CFE3F5,
  temple_kid #B5793F, therapist #DDF0B4, artist #5B6CFF. Tong is 19: every
  character of the owner's art plan is an adult. Same colours, ages and stories
  as cards 34-38 of the owner's character document (not in the repo).

- ROCK N ROLE 1.15.0: the Lifestyle circle has FIVE PROFESSIONS with 25
  abilities (owner's names): performer (Music+Dancing), housekeeper
  (Dancing+Cleaning), temple_kid (Cleaning+Meditation), therapist
  (Meditation+Art), artist (Art+Music). Source `tools/rnr_life.json`, built
  into `K.CIRCLE_PROFS`; `K.findCircles` appends them to K.PROFS as 34..38 only
  while all five skills exist, so the wheel's size is `#K.ORDER` (33), NEVER
  `#K.PROFS`. `K.profsOf(id)` / `K.ringOf(i)` know both rings. Without the mod
  the abilities stay in the record but are not shown (S.stateOf).
  Logic `RNR_Job_Lifestyle.lua`: what a player does (music, dance, clean, zen,
  art) is read from HIS OWN action queue (client `RNR_Life.lua`) and told to the
  world side (command "doing", at a change + every 5 s, kept 12 s). YOGA is a
  hidden skill inside Lifestyle (HiddenSkills), no perk: it cannot be a line of
  the circle; LSYogaAction counts as "zen" like LSMeditateAction.
  LSCleanObject has no length (-1): its `calcCRate` is wrapped (steps shorter).
  The 25 quotes wait for the owner's check. NOT confirmed in
  the game: every Lifestyle hook (names read in its code only), above all
  square removeBlood seen by other players, and the shorter scrubbing.

- ROCK N ROLE 1.14.1: sandbox BetaTest (off by default): K.isAdmin is true for
  EVERYONE (tabs Debug and Balance, all tools, also on others; logged) and the
  Money offer is 1 Money = BetaAP (100) instead of ExchangeMoney/ExchangeAP.
  "BETA TEST" stands under the title of the window while it is on.
- ROCK N ROLE 1.14.0 (owner's six points):
  * Strength/Fitness cost AP (sandbox PassiveAP). K.apFree(st,id,lv): levels
    up to e.start[id] never cost AP; e.passAp = one-time flag, what was raised
    before the update stays free. K.apFor/apFree/apSettled everywhere, never
    "not passive" by hand.
  * Fitness is a vertical mirror of Strength: I on top, X, symbol at the bottom.
  * XP full: RNR_Notice.lua (card, once per level, also when only AP is
    missing: "ready" carries short/have; a click opens the tree on the skill),
    words beside the float icon until the window was opened. The card replaces
    the line over the head (that is only the fallback).
  * Bar of the 4 boxes upright or side by side: pref "barh", SL.turn().
    C.setPref writes only its fixed list of keys: key1..key4 were missing
    there, add every new one.
  * Exchange: shared RNR_Exchange.lua. addExchangeKind(id, {have,take,back,
    name,icon,tex}) + addExchange({id, needs={..}, ap}). Needs of several kinds
    in one offer: all or nothing. Only "money" (Base.Money, not MoneyBundle)
    now. Sandbox ExchangeOn/Money/AP/Day (AP per account in 24 h real time,
    0 = no limit). Client tab RNR_Trade.lua.
  * Skills of other mods: K.CIRCLES (RNR_Core), K.findCircles() looks for
    Perks[root] late (create player, state, S.ensure), RNR_Circle.lua draws.
    They are in K.ALL/K.KNOWN, NOT in K.ORDER/K.INDEX (the wheel of 33).
    Lifestyle: Hobbies B42 id LifestyleHobbies, perks Art, Cleaning, Dancing,
    Meditation, Music. NOT confirmed in the game yet.
- ROCK N ROLE 1.13.0: no kind "Special" any more: WIN.kindOf is P 99, A 40
  (all that go into a slot), C 26.
- ROCK N ROLE 1.12.1: C.quote = "line" - name. The Thai lines in rnr_quotes.py
  are written the way people talk (owner's wish: never a translation) and
  approved; 1.12.2: the English ones say the same.
- ROCK N ROLE 1.12.0 (owner 2026-12-25; replaces the rule "one slot for the
  ultimate"): an ultimate is an Active ability and goes into any of the 4
  slots, as many as fit. K.ULT, slot 5 and its key are gone; S.tidySlots
  (e.slots4) moves an old slot 5 to a free slot. The cooldown is per ability
  (e.cd), so changing slots saves no time. AP of an ultimate is still not given
  back while it cools down. Special = only what is done to a person (1).
- ROCK N ROLE 1.11.0 (owner 2026-12-25): tab "active" is now "Abilities" /
  "อบิลิตี้": all 165 by kind (WIN.kindOf: P, A, C, S = ultimates + support),
  filters self.abKind / self.abShow, the picked one (self.abSel) on the right.
  What the person says about an ability: tools/rnr_quotes.py -> IGUI_RNR_Q_*,
  C.quote (adds the "..."). Keys: button under each slot (W.keyFor, W:takeKey,
  SL.setKey -> PZAPI.ModOptions option .key + setValue + save); the game calls
  the number pad KP_1: SL.nameOf says "Num 1". Limits are OFF by default:
  sandbox UseCaps (K.cap / K.capped; savings stop at 90 percent). Fitness runs
  from the top down (WINGS down = true). Skill symbols: tools/skills_rnr.cjs,
  then `node tools/art_rnr.cjs 'sk_*'` (only those pictures).
- ROCK N ROLE 1.10.1: negative `%` fixed (C.rgbOf, levelTip, selectJob,
  N.way). W:part(name, fn, ...) draws one part under its own pcall: a failing
  part leaves the rest usable, shows IGUI_RNR_DrawError at the bottom left and
  is not called again before a new state or tab (the game prints caught errors
  too: 671 in one console.txt).
- ROCK N ROLE 1.10.0 (owner 2026-12-25: "log who raises and does what, for
  later buffs and nerfs; everything as flexible as possible"):
  - RNR_Log.lua (world side): `K.ev(event, player or account, what, level,
    amount, note)` = one line in Zomboid/Lua/HARMONIE_RNR_log_YYYY-MM.csv
    (buffer, written every 10 s); events level open fill back ap slot use
    death admin balance. `K.tally(abId, field, n)` / `K.used(p, abId, note)` =
    counters in ModData .stats (G.FIELDS). RNR_Core has empty stubs, so any
    file may call them. A new ability that does its work OUTSIDE the shared
    pipelines (FX.HITS, saveLook, FX.WORKS, onShove, N.HOOK shares, S.H.craft
    / work, FX.use) must call K.tally itself or it shows 0. Pressing during a
    cooldown is not counted as refused.
  - RNR_Tune.lua: K.DIALS lists for each ability which constants an admin may
    change ("Blade:DANCE:speed" = K.Blade.DANCE.speed). The change is written
    into that table -> read such constants AT RUN TIME, never copy them into a
    local or an FX.def field while loading. cd / dur go into FX.DEF (cd0 / dur0
    = normal); LINK = lengths other code reads. Kept in ModData .tune, sent
    with every state, clients apply it in C.handle("state").
  - Descriptions: always `K.desc(abId)`, never T("IGUI_RNR_D_..."): it puts the
    changed numbers in. A new dial needs its number in the text (EN and TH) or
    the option nt; test_rnr1100 checks every one.
  - Switched off (K.abOff): K.active is false, it cannot be opened, the AP come
    back in full. b.ab[abId] keeps the PAID price now (true = from 1.9.0).
  - Client: RNR_Balance.lua, tab "balance"; WIN.ADMIN lists admin-only tabs.
    S.RAW = admin tools about abilities instead of a player. A change moves the
    counters to .statsOld (before / after).
  - Sandbox PlayLog, PlayStats (29 options). `node tools/art_rnr.cjs <name>`
    draws one picture only.
- ROCK N ROLE 1.9.0 (owner 2026-12-25), changes 1.8.0:
  * Abilities cost AP too: 100/200/400/800/2000 by step (sandbox APAbility1-5),
    fixed, NOT counted in the rising price of the round points. Paid ones are
    in the account's `ab` and stay after death; the next character opens them
    for nothing. Can be filled early; APRefund applies (closes the ability,
    refused while it runs / an ultimate cools down).
  * AbilityInOrder now defaults to false: the step before is not needed. A
    world made before 1.9.0 keeps its saved true -> switch it off by hand.
  * Right panel: W.sel = {id,k} or {ab} -> W:drawNode shows that point alone;
    selectJob clears it (click a face, or the small face in the panel). A
    click that would spend AP needs the point to be shown already, so the
    first click never costs anything; without AP to pay one click is enough.
  * Admin: target "*" = everyone online. Only S.FOR_ALL (addAp, addXp,
    addXpAll, fill, fillAll); the server refuses the rest for all.
  * Items as a condition: K.ITEMS.level["Axe:5"|"*:5"] and
    K.ITEMS.ability[id|"*:step"] = {{type=,n=}}. EMPTY on purpose, only the
    hook exists; shown, checked and taken by the server.
  * Not tested in the real game.
- ROCK N ROLE 1.8.0 (owner 2026-12-25): AP. A level = its XP (vanilla, new for
  every character) AND AP put into its round point (K.addLevelCondition "ap").
  shared RNR_AP.lua. AP and filled points belong to the ACCOUNT and stay after
  death: ModData HARMONIE_RNR.ap[user] = { have, n, got, paid, seen }.
  Price = the n-th point over ALL skills together: 100, +10 up to the 10th, +30
  from the 11th, highest 500 (first 20 = 5000 = the fewest for one ultimate).
  Points can be filled before the XP. Giving one back pays APRefund (50) percent
  of the price of the LAST point (not of what that point cost), so any order of
  filling and giving back loses AP, never makes it; a raised level goes down by
  one, never below the trait level. Abilities, Strength, Fitness: no AP.
  "Raise all" only takes filled points: it never spends AP.
  FOR THE QUEST MOD (server side): HARMONIE_RNR.addAP(player or username, amount,
  "quest", id) -> true, AP now / false, "client"|"who"|"amount"|"again". The
  owner wants R1 100-200 AP, 7 quests in 24 h; the quest mod counts those.
  NOT connected yet: until then AP only comes from the debug tab, so with
  APSystem on (default) nobody can raise a skill without the admin.
  Old rnr tests run with AP off (rnr_harness), test_rnrap180 with it on.
- ROCK N ROLE 1.7.0 (owner 2026-12-25): the last 12 professions (02 15 16 24-32,
  60 abilities) after the design document: all 165 abilities work. Old records:
  S.STEPS16 (step N -> the new step N). Shared engine RNR_Make.lua (K.Make):
  M.placeWork / M.itemWork = N.work on a standing / carried thing with choices
  (id "x,y,z,index:choice" or "itemid:choice"); notes: modData RNR_o on a
  standing thing, RNR_w on a weapon (works for whoever swings it; the client
  gets it by "wnote"); M.built = after ISBuildIsoEntity.create; M.SCRAP = wraps
  ISMoveableSpriteProps.addScrapItemToList; M.fuelBack. Recipe names by kind are
  GENERATED: tools/recipes_rnr.py -> RNR_Recipes.lua. Cards: client RNR_Things.lua.
  New items (server made): RNR_ToolKit, RNR_MultiTool, RNR_Alloy(+3),
  RNR_BatteryPack, RNR_Sensor, RNR_SealedJar, RNR_FireBrick.
  HOW, because the game has no direct way:
  Phalanx = our own damage to the zombies in line behind (hit count is watched
  by anti-cheat, never touched); less wear = part of the lost point is put back
  half a second after the hit (max condition is never saved, so not raised);
  Emergency Grid = a real IsoGenerator put down, kept fed and removed again (its
  range is the server's GeneratorTileRange; place in S.store().grids, cleared
  after a crash); jars = age put back every 5 s near a player, by the age
  remembered in the jar; toolkit and multi-tool = tags, so recipes only (moving
  furniture asks for tools by name); Material Estimate reads the game's build
  list. None of these was tried in the real game yet.
  TRAP in tests: Lua 5.5 refuses to assign to a loop variable; the game does not.
- ROCK N ROLE 1.6.0 (owner 2026-12-25): 40 abilities that differed from the
  design document were cut and made again after it (21 professions, 105 of 165
  abilities work). Old records: S.newJobs maps step N -> the new step N
  (S.STEPS15); ids of steps that stayed are the same. RNR_Takedown.lua is gone.
  New files: shared RNR_Work.lua (hand work times, wraps getDuration/complete),
  client RNR_Move.lua (attack speed + steps). New limits, each with abilities
  behind it: CapAttackSpeed 20, CapMoveSpeed 15, CapWear 40.
  HOW, because the game has no direct way:
  attack speed = setCombatSpeed once at the start of an attack (own player only,
  never hits or range: anti-cheat); steps = displacement setNextX/Y, own player,
  not in a car; door strikes = client says "smash", the SERVER looks for the
  door in front and strikes it once more (OnWeaponSwingHitPoint, one a swing);
  shove force is fixed in Java, so zombies fall more often instead; fire harm =
  setFireKillRate, put back when it is over; leather lining = bite/scratch
  defence kept in modData and set again after loading (not saved by the game);
  Double Trigger = the trap baits itself again once; Trap Alarm = a placed item
  looked at only while its square is loaded; reload walking = steps 10 percent
  faster while reloading. None of these was tried in the real game yet.
  NEW TRAP: `a and f() or nil` (also `not a and f()`) keeps only the FIRST value
  of f; a HUD line lost its pictures and hover text that way. Use if/return.
  run functions of N.work may return ok, key, a1, a2 (a2 was lost before).
- ROCK N ROLE 1.5.0 (owner 2026-12-25): the new design document (33 names,
  tiers, 165 abilities). Owner rules: the ban on other mods means OUR OWN
  mods only (LWS TWA GTP HTS MIL CFC ...); outside mods (MoodleFramework,
  NeatUI) are allowed. Done: 25 professions renamed (rnr_data.json en/th; the
  IDS stay -- saves and pictures use them, so "garden_chef" is Nutritionist);
  Ambush 30, Trophy meat 30. NOT done yet: the other numbers, 37 abilities of
  the document that differ from ours, action points, 12 professions.
  LIMITS: sandbox CapEndurance 40, CapWorkTime 40, CapDamage 40, CapYield 30,
  UltimateAboveCaps. Every bonus goes through K.capped(what, everyday, ult)
  (RNR_Core); savers / FX.hand / onHit / N.forage split everyday and ultimate
  by K.isUlt themselves. A new kind of bonus (attack speed, wear, move speed)
  gets its option TOGETHER with the ability, no switch without effect.
  c.luck (gunner) = a rare double hit, its CHANCE is what the limit counts.
  Meat: md.RNR_more on the carcass = the hunter's share, the butcher's stops
  at the rest. Endurance given back on the spot (chopping) is noted in
  mem.got / mem.gotUlt so that the look once a second counts it.
  MOODLES: require=MoodleFramework. One moodle per buff, list in
  tools/rnr_moodles.json -> K.MOODLES, Moodles.json; pictures by
  tools/moodles_rnr.py (run after abilities_rnr.py / icons_rnr.py) into
  media/ui + media/ui/Moodles/128. RNR_Moodles.lua (client) shows them,
  RNR_Hud leaves those lines out; without the framework the lines stay.
- ROCK N ROLE 1.4.0 (owner 2026-12-24/25): phase 3 batch B, nature and food:
  hunter, tracker, leatherworker, livestock_producer, rancher, garden_chef,
  seafood_chef, spearfisher, stone_knapper (45 abilities; 105 of 165 work).
  * Owner: "many pixel pictures and symbols, little text, long text only on
    hover, several well-proportioned zones" -- for every page and window of
    THIS mod. Kit = `client/RNR_Kit.lua` (W:zone / tile / chip / meter; tips:
    first line gold, "|" = new line). A new window = zones of tiles; words go
    into `tip`. HUD lines carry pictures, their words are in `.tip`.
  * `shared/RNR_Nature.lua` (K.Nature) = the one place that wraps the game's
    foraging, butchering, skinning, eating, cooking and crafting functions;
    abilities hook in with N.on(what, abId, fn). Log line names what it found.
    Nine `RNR_Job_*.lua`, windows `client/RNR_Cards / Bench / Farm / Spear.lua`.
  * Vanilla facts read from the game's Lua: ButcheringUtil gives small animals
    (hen, rabbit, mouse, rat, turkey: parts not in AnimalPartsDefinitions.meat)
    in addAnimalPart, not giveMeatModified; a fish weighs kg x 2.2 in item
    weight; a bag's weight reduction is saved but its room is not (put back
    from modData RNR_bag every 10 s); HandWeapon / clothes keep ConditionMax
    from the script.
  * Text keys are also looked up by a short name (rk("Lk_size"),
    "IGUI_RNR_" .. key): search for the short name before deleting a key.
  * Not run in the real game: meat / hide counts on MP servers, bag room and
    food values in MP, setMaleGenome / setFertilized / setPregnancyTime,
    createFish on the server, animal / trough / plant numbers on MP clients.
  Mock tests: scratchpad test_rnrfx140.py (103; real vanilla butchering and
  fishing files under it), test_rnrui100.py (86).
  Left: batch C (craft + repair: 02 15 16 24 25 26 29 30 31 32), D (27 28).
## THIS WORLD IS DIE (HARMONIE_ThisWorldIsDie, 2026-12-25)
Owner's new season: survival EXTRACTION in a toxic world, the colony is the
hub. Not a gate defence. Own code; the owner's reference mod (Dungeon Gate,
no licence) was only read for ideas. Log prefix `[HARMONIE_TWID][tag][side]`.
- PHASES: 1 (0.1.0, done) window, admin page, areas, party, travel, loading
  screen, zombies. 2 (0.2.0, done) dark sky, radiation (Modern Status bar
  for the amount, Moodle Framework for the 3 exposure levels), masks /
  filters, HUD, extraction points. 3 (0.3.0, done) containers filled again +
  vehicles (tagged ones only). 4 (0.4.0, done) missions, rewards, fuller
  log. Balance numbers are first guesses: change them after a real test.
- 0.5.0 (owner 2026-12-25), NOT yet tried in the real game:
  * PAUSE (single player): OnTick stands still in a pause, so "loading" took
    13 minutes. The loading screen is drawn in a pause too -> C.unpause() sets
    the speed to 1 (not while the game's own menu is open). S.skip(gap): a gap
    of > 3 s between two ticks in SP is given back to every clock.
  * GATE: cfg.delay / cfg.entry + a.set by hand -> K.gate(a, now). minutes
    count from the opening (a.opensAt), not from the announcement.
  * STORY: a.desc (own words) or a.tpl (TWID_Templates id, read in the
    language of each client). Templates are code, presets are the store.
  * BUNKER (TWID_Bunker, TWID_Raid): cfg.mode = "bunker", always 40 x 40,
    3 x 3 rooms, floors below z -3 (-9, -15 when something not ours is there).
    The ground is loaded only with somebody there: trip to the surface, build
    B.STEP squares in half a second, then down. store.bunkers = blocks to take
    away; an old one is wiped before a new one is built over it. Walls need
    transmitCompleteItemToClients, addFloor does not. getSprite makes up a
    picture for unknown names: B.known looks at its properties. Going down on
    the client: calculateZExtentsForChunkMap first, and only when the square
    is there. Rooms (BuildingRoomsEditor) are best effort. Z / L / V leave
    areas with a.bk alone. Things left below are lost at the end (told).
  * exits may carry z; K.nearExit gives 99999 for another floor.
  * RADIATION: 2 points = 1 percent, no health loss, running stays. BURNS:
    raw level >= 2 without a HazmatSuit (a mask does not count), R.burnAt.
  * Admin teleport: op "tp" -> client "jump" (also used by hatches).
  * ISWorldMap.render is wrapped for the colony sign; nothing is written into
    the player's map.
  * `x and false or nil` is always nil: write an if (Exit menu bug).
- 0.8.0 (owner 2026-12-25), NOT yet tried in the real game. Replaces what is
  said about missions further down:
  * MissionSlots (5) places per player; at the reset they are filled with
    missions of the day (MissionDaily 5; m.daily = true, cannot be given up).
    Done = its place is free at once (M.used), and a free place may be filled
    from the BOARD: MissionBoard (8) cards for the whole server, a taken card is
    gone, MissionCooldown (60 min) after each. All new at MissionHour (6) of
    MissionZone (UTC+7), or by the game clock (MissionGameDay). Kept at the
    reset: done but not claimed, and taken from the board (those keep their
    place). On a trip: the new ones come when home.
  * DRAW (M.draw): first the skulls by chance, MissionChance 35/30/20/10/5 for 1
    to 5 (owner), then the best of that level. Board = always normal. Players
    choose low / normal / high for their own (mMode, u.mode); it counts from the
    next draw only, otherwise it would be a free new draw.
  * LEVEL is never set by hand: M.level(m) = mean of M.parts, each 1-5 = skulls
    (W:skulls). Conditions: night, team (party there at most, 1 = alone;
    replaces solo), limit (minutes after arriving), melee (no guns, no cars),
    bare (no working mask); one milder than the mean is not counted. Nothing to
    do with the reward. M.BOOK has every kind at every level it can reach;
    t_level wants 14 or more per level, 1 and 5 without a bunker.
  * REWARD = points, called QP (QuestPoint) in every text (owner; radiation
    keeps "points") (m.pts, else sandbox MissionPoints). TWID_Shop: d.pts[user]
    (survives death), d.shop = list made by admins (start SH.START), "sBuy"
    only in the colony, price must be the one the player saw. Things from the
    exchange carry modData TWID_shop and do not count for "bring" missions,
    or points would make points. Old item rewards: SH.worth in M.renew.
  * TAB BAR (W:drawTop): players left, admins right behind a line; when narrow
    the mod name goes first, then air, then the pictures. Must fit 1280 EN+TH.
- 0.7.0 (owner 2026-12-25), NOT yet tried in the real game. Replaces what is
  said about radiation and burns further down:
  * Level 0 is called Safe / "ปลอดภัย". NO place has a base of 0: colony,
    safehouse (R.safehouse), no colony, option off, machine-off bunker = light;
    a building (or a mask in light air) makes it safe = recovery.
  * No HazmatSuit: + RadNoSuit (1) at the 30 s step where raw >= 1 and not safe.
  * BURNS only at that step, only over BurnRadiation (50) in the body, without
    a suit: BurnChance (20) percent. No check every second. BurnMinutes is gone.
  * C.homeAir(): in the light air of home no HUD warning, counter sound or
    screen effect; the moodle does show it.
  * TABS: "explore" = opening areas (TWID_Admin.lua, A = K.AdminPage), "admin" =
    everything else (TWID_Tools.lua): colony, teleport, players, small tools.
    New admin things go into TWID_Tools.
  * Mission page item search: groups (Q.CATS by getDisplayCategory), name and
    id in one line.
- 0.6.0 (owner 2026-12-25), NOT yet tried in the real game:
  * WAY HOME: no right-click. S.homing: standing within K.EXIT_REACH for
    ReturnSeconds; leaving stops it; t.homeArm = must have been away from a
    way out once since arriving. "home" from the window only arms it (admins
    and areas without exits: at once). Client gets "homing" {ms}.
  * RADIATION: R.PERIOD 30 s, rates RadRecover/Light/Dense/Severe (-1 1 5 20),
    the mean of the 30 s is applied. R.inside (isInARoom / getRoom, player
    built too, never our own bunkers) = level - 1 for lungs, filter and skin.
    Level 0 anywhere = recovery. This replaces "only in the colony" below.
  * MISSIONS: TWID_MissionBook M.BOOK (122, all different: test_book), kinds in
    M.KINDS / M.FORM; "zone" and MissionWanted1-3 are gone (old saves: renew).
    d.own = made by admins, d.moff = switched off, admin ops m*. TWID_MissionPage.
    Item lists come from the script manager on the client, checked on the server.
  * BALANCE: TWID_Balance (d.log ring of 500, d.bal sums), TWID_BalancePage.
    Every admin op needs a text Bal_op_<op> (test_balance).
  * SOUND: tools/sounds_twid.py makes all .ogg from numbers. TWID_Sound: playSoundImpl(name, nil) on the own emitter, NEVER
    playSound / addSound: only this player hears it, no zombie comes (owner).
    Files are as loud as they may get; light radiation nearly silent. Volume =
    sandbox x own (C.setPref), both 0-100. The one real noise is the gas
    machine of a bunker (TWID_Bunker addSound, part of the raid).
  * FX (TWID_FX): one 1 x 1 panel that draws outside itself, so it takes no
    click. Own strength + sandbox ScreenEffects.
  * HUD (TWID_Hud, owner): the lines of LO.lines in a small window: drag, fold,
    background 0-100, kept with C.setPref. Only the bar is a panel; the lines
    are drawn below it, outside, so clicks go through to the world.
  * Text boxes lie UNDER render(): a card behind one needs holes (W:card).
- MISSIONS (TWID_Missions): one board for all (d.board, new every
  MissionHours), d.mis[user].active keeps COPIES with progress, so a new board
  or a death never touches a taken one. Taking, handing over and the reward
  only in the colony, decided on the server; a finished one is taken off the
  list BEFORE its reward is made. hunt / scout count for the party in the same
  area; time / quiet / zone are judged in M.onHome (why == "home" only).
  Kills: OnZombieDead + getAttackedBy on the server. Points to scout =
  a.marks, sent only to who has the job. Rewards and wanted things are
  sandbox STRINGS ("Base.X 2/Base.Y 1"), an unknown type is skipped + logged.
  Small steps are pushed to that one player every 2 s (M.touched).
  d.stat[user] = totals of the Log page. Admin: "New board", "Finish mine".
- LOOT (TWID_Loot): the game's own ItemPickerJava.fillContainer decides WHAT,
  cfg.loot x the kind how much (whole rounds + chance, max 10). modData
  TWID_loot on the object = ids WE made: at the next opening only those go.
  Never: IsoThumpable, safehouses, containers opened but not looted, vehicles.
  Sectors of 30 tiles once each (a.lootDone), nearest first; the loading
  screen waits for those within L.WAIT.
- 0.4.1 (owner's console.txt, first real run): V.scan used getCell():getVehicles()
  :get(i) -- the known trap (a Set). Now V.live + a slow look at the squares
  around players (getVehicleContainer). The mock had a get(i): it has none now.
  S.part runs each system alone, so one error no longer skips the rest of the
  tick. Seen working in the real game (SP): the world map in our window, the
  moodle and the Modern Status bar are made.
- VEHICLES (TWID_Cars): places planned at opening from the map's zones
  (getVehicleZoneAt, "Nav" roads), made when loaded and 40+ tiles away. The
  mark is in PART modData (a vehicle's own is not saved). Marked ones whose
  area is gone are removed when loaded and empty, things inside included.
- `shared/HARMONIE_TWID/`: TWID_Core (K.FIELDS, dice, geometry), TWID_Server
  (store + trip states + clock, decides), TWID_Zombies. `client/`: TWID_Client
  (does the teleport, lock, shield), TWID_Loading, TWID_Map, TWID_Window
  (kit), TWID_Pages, TWID_Admin, TWID_Float, TWID_Hub (loads all).
- Trip: go -> prep -> ready -> guard -> in; "back" the same without guard.
  Head of TWID_Server.lua. Owner's limits: loading fails after 5 min = back to
  where the trip BEGAN; ready but no press for 10 min = back to the colony,
  seat free; protection (10 s) counts from the press, an attack ends it.
- Owner: ONLY zombies this mod made are ever removed (modData TWID, or the
  persistent outfit id inside the area when the tag was lost). Never add a
  rule that touches other zombies. The world's own spawning is switched off
  in the game's sandbox, not here.
- Zombies can only be made on loaded squares: sectors of 30 tiles, filled
  once, 40 tiles away from players (22 behind the loading screen).
- A small correction of the landing square (1-2 tiles) must still teleport:
  "arrived" is < 1 tile (with 3 people stayed in the water; test_water).
- Texts: tools/texts_twid.py (also sandbox-options.txt). Pictures:
  tools/art_twid.py; the owner may put own frames under the same names.
- RADIATION (TWID_Radiation): table of places in its head; server counts once
  a second, d.rad[user].v 0-100, client only shows ("rad"). 1 point = -1 %
  endurance ceiling (server + own client clamp down, never add). Goes down
  only in the colony (or where there is none at all); no colony set = no
  radiation outside trips. Masks by the game's tags (gasmask, respirator,
  improvisedgasmask, scba, hazmatsuit), getUsedDelta = what is LEFT.
- WAYS OUT: a.exits, chosen at opening, moved to a free square once loaded;
  leaving only within K.EXIT_REACH (admins anywhere). Time up with people
  inside = a.over, OvertimeMinutes with severe radiation, then brought back.
- COLONIES (0.9.0, owner 2026-12-26: "everybody who dies or is born must begin in
  the colony; travel between colonies"): d.colonies[id] = {id,n,name,x,y,w,h,px,
  py,pz}, d.main, at most 12; the old d.colony is taken over in S.store(). Never
  read d.colony / st.colony again: K.colonyAt(list, x, y), C.outside().
  d.homes[name] = the colony somebody was in last (S.homesTick) = where trips end
  and new lives begin; else d.main. New life: client "hello" sends its hours;
  d.born[name] = "new" (died / not arrived yet) or the hours at the last login;
  new = "new", or under 1 h and fewer than noted (S.isNew). Both ways use the
  loading screen as a "back" trip with why = "born" | "colony": no history, no
  statistics. Colony travel is alone, free, only from inside a colony. The
  game's own choice of a town still shows; the player is taken away from there.
- The shield (K.setShield, 0.9.3) is ghost mode ONLY, on the loading screen and
  after it. Never setInvulnerable again (owner: heals wounds, bugs).
  0.9.4: setGhostMode has a second form (value, isForced) and there is a
  Capability ToggleInvisibleHimself, so the plain call very likely does nothing
  for non-admins in MP (from the JavaDocs, not seen in the game). Forced ONLY on
  copies of OTHER players; never on the own player or the server (anti-cheat).
  The own client makes its zombies forget instead (C.forget; the log line "the
  game refuses ghost mode" tells that this way is in use). Test: t_refuse.
- NOBODY IS STUCK (0.9.1, owner's rule): a shut gate and overtime do not touch the
  ways out; a closed area brings everybody back; who is outside of every colony
  WITHOUT a trip (way back not loaded, trip lost in a crash) has "home" = 30 s
  standing still (S.rescue*, why = "rescue"), on the Map tab.
- OWNER'S LIST 2026-12-27, one PR per round:
  1 (0.9.5, done): the way back can be stopped after 15 s ("cancel", K.BACK_CANCEL_MS),
    party of any size (field "party" is gone; only cfg.people limits), the travel card
    never tells the number of vehicles, d.v = 3 switches every book mission on once.
  2 (0.9.5, done): S.rotateTick keeps "AutoAreas" (6) areas open (a.auto), drawn from
    K.Templates.LIST; needs a colony; not on safehouses, players, colonies, other
    areas, nor the last 8 places. K.MAX_AREAS counts only those of admins. On a
    dedicated server a.name is the KEY "IGUI_TWID_Tpl_<id>"; C.handle translates
    every such string that comes over the net. Mock tests run with AutoAreas = 0.
  3 (0.9.6, done): S.matesTick sends "mates" once a second to everybody in a party;
    TWID_Party.lua keeps it (PA.mates, PA.spots) for the small window, the Party tab,
    both maps and the arrows at the edge of the screen (PA.NEAR = 120 tiles).
  4 (0.9.7, done): sandbox "FilterVanilla" (on): R.wearTick calls the game's own
    drainGasMask() / drainSCBA() every tick while there is radiation; when a kind does
    not get less in 120 s, FilterMinutes counts for it (R.broken). The real speed is
    logged once ("the game's own wear of a ..."). Not yet seen on a real server.
    Favourites of the exchange: pref "fav" (item types) in HARMONIE_TWID_ui.txt.
- 0.9.8: setGhostMode takes ONE argument from Lua in 42.23 (the JavaDocs also list
  a forced one): "expected 1 argument, got 2" every second, red error counter, the
  TWID_Core.lua:64 report. Now only one, and C.forget covers other protected players.
  A player could not open the TWID and HTSL windows any more (RNR could), no error:
  cause unknown. FL.watch logs what lies over the icon ("did not reach the icon").
- WINDOW KEYS (owner's choice): H = HTSL, J = TWID, N = RNR, changed in Options > Mods.
  The game has H health, J skills, N engine: its own panel opens as well, so RNR does
  nothing in a vehicle. None works while writing. A new default needs a new option
  name (guideH, windowJ, windowN): a saved 0 wins over the default.
- NO SLEDGEHAMMER IN A COLONY (0.9.1, TWID_Protect): ISDestroyStuffAction isValid +
  complete and ISDestroyCursor.isValid are wrapped; admins may. ProtectColony.
  FIRE (0.9.2, NoFireInColony): OnNewFire (next tick) + every 500 ms IsoFireManager.FireStack;
  fires in a colony are put out (stopFire + transmitStopFire), not campfires /
  permanent ones; players who burn there: StopBurning. Not seen in the real game.
- SKY (TWID_Sky, 0.8.1, owner 2026-12-26): day = the game's night, night = no
  light at all. Sandbox LightByDay 5 (0.9.1, owner: "5%") / NightLight 0 (DayDarkness and
  DayLight are gone: a saved value would have kept the old look). World side: climate ADMIN values of floats
  2, 9, 11 and colour 0 (= getColNight); d.sky / d.skyc = ours, given back when
  the option goes off. MP clients also write the FINAL values themselves on
  OnClimateTick / OnTick (Y.draw); console "[Sky] light at" shows what came from
  the server. NOT yet seen in the real game.
- mod.info requires MoodleFramework and ModernStatus; the Lua also runs
  without them (TWID_Status).
- NOT tried in the real game: getAttackedBy at OnZombieDead on an MP server
  (fire, cars), adding / removing carried items there; fillContainer with a nil player on the server and
  what the client sees (sendAddItemToContainer), item ids across a restart,
  addVehicleDebug on the server, part modData after a restart,
  permanentlyRemove in MP, the vehicle zones; masks' getUsedDelta / hasFilter and their sync,
  the three climate values in MP and how dark they look (DayDarkness), the
  syncPlayerStats mask, ReduceGeneralHealth on the server, WorldMarkers ring
  and arrow, the Modern Status bar on an old config, UIWorldMap inside our window (MapUtils names;
  falls back to a grid, the log line says which), teleport against the
  anti-cheat of an MP server for non-admins, ghost / invulnerable flags in
  MP, zombie removal and doZombieSpeed on the server, the health argument of
  addZombiesInOutfit.
- Mock tests: scratchpad twid/ (h.py = one Lua runtime for the server and
  one per client, test.py, shots.py = screenshots).

## Life With Style vending look (LWS 1.6.1, 2026-12-18)
- Owner: "the placed vending machine looks like location_shop_accessories_01_16".
  LWS_Vending V.DEFAULT_SPRITE; V.findSprite order: an admin's saved choice
  ("Placed machines look like this one", store.sprite) > the default (when
  getSprite knows it; logged once) > the first game vending sprite found.
  Machines placed before keep their old look. Mock test: scratchpad
  test_lwsv160.py.
- LWS 1.6.3 (owner: "pressed Use this look, still cannot place: no machine
  look found"): the Val trap above. Now V.propVal (has / get, Val only on
  B41); V.look keeps store.ctype (the chosen machine's container type);
  findSprite trusts the admin's sprite when getSprite knows it (V.look
  already checked its container); place logs which container it got and,
  when the sprite has no vending container of its own, makes one with
  ItemContainer.new(store.ctype or "vendingsnack"); a failure says
  IGUI_LWSV_Why_noContainer (%1 = sprite) instead of "no look". Mock test:
  scratchpad test_lwsv163.py (B42 props mock; the old code fails it).
- LWS 1.6.4 (owner same day): default look location_shop_accessories_01_17
  (faces down the screen; _16 faced away). The vanilla loot window titles a
  player machine with its owner: LWS_VendingUI wraps
  ISInventoryPage.addContainerButton (once, flag lwsvTitleHooked) -- a
  container whose parent has LWSV_Shop gets IGUI_LWSV_ShopOf (owner) or
  ContextMenu_LWSV_MyShop for your own as its name + tooltip; display only,
  other containers untouched. Right-click and window already named the
  owner. Mock test: scratchpad test_lwsv164.py.
- LWS 1.7.0 vending (owner 2026-12-18):
  * ONE right-click entry ContextMenu_LWSV_Menu "Vending machine" with a
    submenu: ground = Place; a player machine = open the shop (+ Take away
    for its owner). Nothing on a non-player machine for players.
  * NO survival points anywhere in LWS (owner: "a different part -- do not
    mention it in this mod"): sandbox VendingPoints, V.pointsOn / myPoints,
    the "p" price kind and every points text are gone. An old saved "p"
    entry is dropped by cleanOffers / copyOffers and canPay refuses an
    unknown kind ("price").
  * Admin tools in the HARMONIE debug menu (HARMONIE_RegisterDebug "LWSV"):
    IGUI_LWSV_Debug_Look / _Remove act on WIN.menuMachine = the machine
    under the SAME right-click (the vending world-menu handler stores it
    every right-click, before the VendingEnabled check); none ->
    IGUI_LWSV_Debug_NoMachine halo. ContextMenu_LWSV_Look removed.
  * Price picker: ANY item of the game. WIN.itemIndex (once, getAllItems,
    hidden / obsolete skipped): keys = display name (the game's language,
    Thai) + full type + the type's words ("WaterBottle" -> "water bottle")
    + an untranslated name when the script item has one of
    ENGLISH_GETTERS (method-tested; logged which). WIN.searchItems(q,
    carried): nothing typed = carried items, else every match (carried
    first, MAX_RESULTS 200), cached per query. Search box = one
    ISTextEntryBox child (W:pickBox), hidden when not picking. Rows show
    name, id, "you have N".
  * Hover name: OnPostUIDraw; every 150 ms WIN.hoverText looks at the
    mouse square (ISCoordConversion.ToWorld of getMouseX/YScaled at the
    player's z) and the two squares in front (a machine is drawn tall);
    a player machine -> IGUI_LWSV_ShopOf (owner) or "My vending machine",
    drawn above the mouse.
  Mock test: scratchpad test_lwsv170.py (35 checks).

## Names and translations
- Display names (2026-10-09): HARMONIE_HomeMedic = "HARMONIE - How to
  Survive", HARMONIE_SVU3Sandbox = "HARMONIE - Car for Crash",
  HARMONIE_ModernFirearmsSystemFix = "HARMONIE - Mercenary Is Life",
  HARMONIE_LifeWithStyle = "HARMONIE - Life With Style" (2026-10-20). The mod
  IDs and folders stay as they are (saves, server configs and Workshop
  subscriptions use the ID).
- `Workshop/` folders carry the display name (2026-10-23, the upload screen
  lists them): `Workshop/HARMONIE - Mercenary Is Life/Contents/mods/HARMONIE_ModernFirearmsSystemFix/`.
  `sync_to_workshop.sh <mods/ folder>` finds it by the id inside -- quote the
  path (spaces) when you diff it.
- Each of our mods carries its own EN and TH texts. The Thai translation mod
  (HARMONIE_TooManyModThaiTranslate) is only for other people's mods: never
  put a key of ours there.

## How to Survive (HomeMedic)
- Patient Zero trait removed (0.32.8, owner): `EHR_Professions.lua`
  (PATIENT_ZERO_REMOVED: never grants immunity, taken off old characters,
  logged) + `EHR_PatientZeroTraitToggle.lua` (always hidden in creation).
  Sandbox PatientZeroTraitDisabled now only decides Gene Therapy's permanent
  immunity (`EHR.KnoxCure.IsPatientZeroTraitEnabled`, unchanged).
- A TOC amputation outside the Surgery tab costs 50% of full blood
  (0.32.8, `shared/HARMONIEHomeMedic/HM_AmputationBlood.lua`, wraps
  `AmputationHandler:execute(true)`; server / SP only -- blood lives on the
  server). The Surgery tab's amputation sets `HM_Surgery.amputatingNow` so it
  is not charged twice (its grade already costs -10..-50%).
  Never below 10% (0.33.4, owner choice "ข"): `HM_AmputationBlood.MIN_LEFT`
  -- the saw cut and the Surgery tab's amputation (HM_SurgeryServer) take
  only down to 10% of full blood, because blood under ~5% never regenerates.
- Overdose health cap (45..63, `medication_overdose` in EHR_Medication) is
  raised to `EHR.Lethal.floor()` when illnesses are not lethal (0.33.4).
- TOC Left/Right Side + Prosthesis Familiarity levels stay as TOC made them
  (owner, 2026-11-11, option 1).
- `TOC.CicatrizationSpeed` is a double 1.0-10.0 (0.33.4; was integer: 1 -> 2
  jumped from ~33 to ~3 in-game days for an uncleaned hand stump), with
  EN/TH tooltips giving the days per value.
- Hypothermia stage 4 talks like the worst stage (0.33.5): with the stage
  following the body temperature (default) stage 4 is <= 31 C, but the
  definition's stage 4 lines were recovery lines ("*warming up* I thought I
  was going to die..."). `temperatureStageEntryDialogue` / `temperatureDialogue`
  in its definition are used for a temperature-driven stage (BodyTemperature
  entry line, Disease CheckDialogue); the old lines stay for the time-based
  mode (body temperature off), where stage 4 really is recovery.
- Every listed sign is shown and real (0.33.6, owner): `HM_Diagnosis.STAGE_SIGNS`
  is the spec. Tab 3 (HM_Stats signRows) shows the measured signs AND every
  sign of the patient's illnesses at their current stage
  (`HM_SignEffects.currentSigns`): measured -> reading, measurable but low ->
  "not at the threshold yet", observed -> "N min ago" (event times in
  `EHR_Disease.hmSignEvents`, EHR syncs it) or "present". `HM_SignEffects`
  (server / SP, every 10 s) gives a mild real effect to the (illness, stage,
  sign) EHR leaves without one: stage 1 of the ApplyEffects illnesses (it runs
  from stage 2 only), corpse "eye_burn" (was a line), delirium "confusion"
  (had nothing). Never touches health; a medicine for that illness cuts it to
  40%. It wraps EHR.Environmental Trigger* + scabies ApplyScratch to record
  EHR's own events. Cellulitis' wound counts as inflamed (sourceBodyPart).
  A new sign or illness: add it to STAGE_SIGNS and, if EHR does not do it,
  an `E.EFFECT[tag]` (the console says "no effect written for it").
- Diagnosis tab (HM 1.0.9, owner 2026-11-18): THREE columns -- signs (left),
  likely illnesses (MIDDLE, two-line rows), findings (right); scrollL /
  scrollM / scrollR, each clipped. First chip group "Cause" =
  `D.CAUSE_GROUP` (c_raw_meat, c_dirty_hands, c_dirty_water, ...) with
  `D.CAUSES[illness]` from each illness's real EHR trigger (codex Cause
  lines); kept OUT of D.GROUPS / STAGE_SIGNS (tab 3 and the handbook read
  those) and only added to D.TAGSET, so D.candidates counts them like signs.
  Hover = UI_HomeMedic_Diag_CauseTip_<tag>.
- Prosthesis duplication (HM 1.0.8, owner 2026-11-18): B42 MP checks the
  wear / unequip actions on the client AND the server; TOC's
  ProsthesisHandler.Validate / CheckIfEquippable read getPlayer() (nil on a
  dedicated server) and the server's highest-amputated-limb cache could be
  empty, so the server refused what the client had done -> two copies. Now
  they take the action's character, the server runs
  CalculateHighestAmputatedLimbs when its cache is empty, "can't equip" is
  said only on the local game, each wear / remove of a prosthesis is logged
  on both sides (HMLog "Prosthesis", item id + done / NOT done), and the
  extra-action test item is made once per action, not every tick. Never use
  getPlayer() in a shared timed-action check.
- Prosthesis picture in the medical window's body diagram (HM 1.0.10, owner
  screenshot): TOCBridge drawMissingLimbs draws it at BODY_OFFSET +
  (PROST_PART_DX/DY = 9, 10) when the black arm came from the panel's own
  part textures (they land +9,+7 from BODY_OFFSET), + (0, 3) when the arm is
  TOC's picture at BODY_OFFSET. Measured from the screenshot by fitting
  TOC's ForeArm / ProstArm alphas. TOC's vanilla health panel is unchanged.
- Delirium starts on the SERVER in MP (0.33.8): EHR's trigger (12 game h at
  >= 98% stress) is in `client/ExtensiveHealth/EHR_Delirium.lua`, so in MP the
  illness was only in the client's modData -- the server never had it,
  Antipsychotics (UseMedication runs on the server and treats only
  `EHR_Disease.active[id]`) started no course, and the next sync wiped it.
  `shared/HARMONIEHomeMedic/HM_DeliriumServer.lua` runs the same rule on the
  server (logs the clock start / reset / start); the client trigger returns on
  `isClient()`. SP unchanged. Any other client-folder illness trigger has the
  same trap: illnesses must be contracted where EHR is authoritative.
  Audit (0.33.9): server-side or guarded already -- EHR_Disease food /
  environment / corpse / wound / sepsis / concussion (client nominates) /
  painkiller addiction / AHTR (MP transfusion on the server) / stitch
  cellulitis (StitchCellulitisRisk) / body temperature. Not guarded: insomnia
  (`EHR.Insomnia.Contract`) and scabies (`EHR.HyperkeratoticScabies.Start`):
  `shared/HARMONIEHomeMedic/HM_ContractRelay.lua` wraps them on an MP client to
  send `HARMONIE_HM_Contract/Request` instead; the server starts them with the
  same function (sender only, relayed ids only, 1 min per illness, logged).
- Scabies ground roll (HM 1.0.5, owner's audit): EHR_HyperkeratoticScabies
  OnTick ran on the MP client AND the server -> chance doubled (the relay
  already stopped client ghost copies). Now ONE roller: the MP client (sees
  its own sitting) -> HM_ContractRelay -> server Start; a server never rolls
  it; a client without the relay never rolls. Relay drops the request when
  HyperkeratoticScabiesEnabled is off. Symptom cooldowns
  (EHR_DiseaseCanTriggerSymptom) have a server Lua-memory mirror keyed
  owner|illness|startTime|key (owner set in ApplyEffects): a cooldown wiped by
  old modData is put back and logged ("symptom cooldown ... was lost").
  Owner's server: DiseaseSpeed 1.0, ScabiesChanceMultiplier 1.0 (console).
  Audit of every other illness (same day): server-only already --
  EHR_Disease, CorpseSickness, Environmental (heat stroke, pneumonia),
  BodyTemp (hypothermia), WoundInfection / sepsis; MP sent to the server --
  transfusion (AHTR), stitch cellulitis, food / poison; insomnia runs both
  sides but is a threshold (no roll) and the relay drops a second start;
  delirium fixed 0.33.8. Concussion (falls / vehicle crashes) WAS rolled twice
  (server tracking + the client's ConcussionCandidate after the 0.02 h failed
  cooldown): a dedicated server now rolls those two sources only inside
  ConcussionCandidate (`EHR.Concussion._fromCandidate`).
  Scabies wounds capped (owner choice 3): stage 2 / 3 scratch every 3 / 1
  in-game h (2.5 real min on the owner's DayLength 3). ApplyScratch keeps
  disease.hmScabiesParts (part index string -> true, healed ones pruned);
  at sandbox ScabiesMaxOpenWounds (default 3, 1..20) open, a new scratch
  re-opens one of them instead of a new wound.
- Sound volume (HTS 1.1.0, owner: "the delirium volume -> every HTS sound"):
  `client/HARMONIEHomeMedic/HM_SoundVolume.lua` (HM_Sound): master x group
  (cough / pain / delirium / medical), Options -> Mods + settings window
  (soundMaster, coughVolume, painVolume, medicalVolume, deliriumVolume ids).
  Emitter sounds: emitter:setVolume(handle, v) right after they start
  (HM_Sound.adjust / playOn); UI sounds (HM_Surg_*): playUISound at 100,
  nothing at 0, else PlayWorldSound at the player + setVolume (fallback full).
  Delirium keeps its loudness copies (level = master x delirium). Coughs /
  sneezes in MP: the server no longer sendPlaySound's them;
  `shared/HARMONIEHomeMedic/HM_SoundNet.lua` sends "HARMONIE_HM_Sound"/"play"
  {id, sfx} to clients within 60 tiles, each plays it on that player
  (getPlayerByOnlineID) at its own volume. A new HTS sound: play it through
  HM_Sound.playOn / playUI / adjust with its group.
- Long timed actions (HTS 1.1.1, owner: "the bar over the head takes 20 s+
  after adding food"): TOC's adjustMaxTime override logs "[ActionTime]" once
  a minute per action type whose final time >= 900: asked / after the game /
  after TOC (the cut-limb multiplier x2-x4 only applies with an amputation).
- NEVER raise health the base game took (HTS 1.2.1, owner 2026-11-21: "a
  neck scratch never takes HP below 30 -- do not touch vanilla wounds").
  HM_NonLethal `spare()` used to SET health back to the floor every time it
  skipped one of OUR kills -- EHR's blood loss check runs every second while
  EHR blood < 20 %, and a vanilla bleeding wound drains EHR blood, so a neck
  scratch could never take HP under the floor (owner's server: 30). Now
  spare() only skips our kill. The safety net (N.guard) counts only OUR
  illnesses (active EHR illness / sepsis; low blood, food sickness and
  poison no longer) and stands aside while a vanilla damage source is on the
  character (any body part bleeding / scratched / cut / deep wound / bitten /
  bullet / glass / burn, food sickness, poison, hunger or thirst > 0.6). The
  saline (hemodilution) path no longer lifts health either. Our own damage
  paths still clamp at the floor (EHR_Disease / Sepsis / Environmental /
  overdose cap) -- they only LOWER health, never raise it.
- A diagnosed illness shows stage / severity / progress / treatment at any
  Doctor level (HTS 1.2.2, owner: "why ??? after a diagnosis"): EHR showed
  them only from Doctor 4 / 6. HM_DiagnosisPanel's getDiseaseDisplayInfo
  wrapper (health panel rows) and EHR_MedicalMonitorUI (hmDiagnosed) turn
  them on for a gated illness the Diagnosis tab diagnosed (Knox and rows with
  their own detail text -- delirium, concussion -- unchanged).
  HTS 1.2.15 (owner 2026-11-28: "high and low body temperature need no
  diagnosis"): `HM_Diagnosis.OBVIOUS` (hypothermia, heat_stroke; the alias
  maps heat_exhaustion to heat_stroke) -> isDiagnosed is true from the start,
  so every "diagnosed" path shows them in full at any Doctor level.
- Right-click with many players (HTS 1.2.3 / GTP 1.9.2, owner 2026-11-22):
  ONE "Check Nutrition" (ตรวจโภชนาการ, IGUI_HARMONIE_AssessMenu) with the
  names (GTP Hotkeys). HTS 1.2.5 (owner: "the health check does not show as
  reliably -- always there, with a check-myself entry; draw blood its own
  entry when an empty bag is carried"): "Examine Health" (ตรวจสุขภาพ) is on
  EVERY right-click (SP too), first row "Check my own health"
  (UI_EHR_Context_ExamineSelf), then `EHR.MPExamination.NearbyPlayers`
  (clicked + online within LIST_RANGE 8, nearest first; beyond
  EXAMINE_RANGE 3 greyed "Too far"). "Draw Blood" (เจาะเลือด) is a separate
  entry only while DB.carriedEmptyBag (inventory + bags), same names, beyond
  DB.RANGE greyed. The hub's "HARMONIE: open a tab" stays as it was.
- Prostheses (HTS 1.2.3, owner): names say the side (แขนเทียม (ซ้าย) / (ขวา));
  any stump takes one, the UPPER ARM too (ProsthesisHandler.CheckIfEquippable
  no longer refuses UpperArm; group Top_L/R covers every arm part); a
  prosthesis of the other side is worn through vanilla's clothing extra
  action (the item's own "Install prosthesis on right / left arm" option) --
  the health panel's body-part menu lists both sides and uses
  ISClothingExtraAction for the other one; wearing the wrong side says which
  option to use (UI_Say_ProstUseRight / Left). Amputation tab art has
  UpperArm_prost (tools/gen_amputation_art.py). A prosthesis on an unhealed
  stump CAN bleed (TOC TryRandomBleed after each action, chance from the
  cicatrization time left): the bleed lands on the part ABOVE the stump
  (Hand -> ForeArm, ForeArm -> UpperArm, UpperArm -> Torso_Upper), which is
  not a missing limb, so HealArea never clears it -- now logged
  ("[Prosthesis] ... bleeding").
- TOC amputee traits (HTS 1.2.3, owner: "the trait takes the arm but nothing
  knows it is cut"): the client asked for the trait cut ONCE when its data
  arrived. Now ServerDataController.Initialize also applies it
  (ApplyTraitAmputation: hasTrait on the server, no damage, healed stump,
  skipped when already cut); RelayApplyTraitAmputation no longer throws on a
  missing instance; FinalizeAmputationAction carries patientUsername (the
  client wrote its cache under a nil key); [TOCTrait] logs the steps and every
  trait of the character once per login (an amputation trait of ANOTHER mod
  hides the arm but tells TOC nothing -- find it there).
- Stump care in the medical window (HTS 1.2.6, owner 2026-11-24):
  right-click the blacked-out (amputated) part -- yours or a patient's --
  opens ONE menu built by TOCBridge `T.stumpMenu` (wraps
  EHR_HealthPanelUI.openBodyPartContextMenu; a click on a missing hand under
  a cut forearm means the forearm, `stumpOf`): "Clean wound (dirt %)" with
  the carried disinfected bandages / rags ONE row per type (xN), or greyed
  with why (none carried / clean / healed); fit a prosthesis (yours:
  T.prosthesisOptions; a patient's: "Fit prosthesis on them" ->
  HM_StumpCare.requestFit); TOC's cut-higher option (T.addOptions skipClean).
  `shared/HARMONIEHomeMedic/HM_StumpCare.lua`: HM_CleanStumpAction does the
  cleaning in complete() (server in MP) on the PATIENT's TOC data + dc:apply
  -- TOC's CleanWoundAction sent UpdateDataControllerFromClient, which the
  server files under the SENDER, so cleaning a patient changed the doctor's
  data. Fit on another (MP): "HARMONIE_HM_Stump"/"Fit" {patient, item, side}
  -> server checks range 3, CheckIfEquippable, no prosthesis on that group,
  moves the item (side's own type) to the patient, sends "Wear" -> the
  patient's game queues its own ISWearClothing once the item arrives.
  Refusals "Refused" {why} -> UI_HomeMedic_Stump_No_<why>.
- HTS 1.2.7 (owner: "clean by right-clicking the row that shows the scar
  %"): the selected part's detail box remembers its rows (hmPartRows); a
  right-click on the stump's healing (toc_healing) or dirtiness (toc_dirt)
  row -> EHR_HealthPanelUI:onRightMouseUp -> T.stumpMenu(..., cleanOnly =
  true). The dirt row says " - right-click to clean". The body-part menu
  keeps its clean option too.
- HTS 1.2.8 (owner: "a fully healed stump came back fresh after the other
  hand was cut"): TOC heals stumps on the CLIENT (EveryHours) and only sends
  UpdateDataControllerFromClient; every new cut makes the server `apply`, and
  the client then REPLACES its tocData with the server's ModData copy. Guards:
  (1) server `DataController:apply` re-links ModData[key] to the live
  `self.tocData` when they differ (ServerDataHandler.AddTable can swap it);
  (2) `ClientDataController.KeepLocalHealing` (own player only): a limb cut
  in both copies that is healed here but fresh in the server copy stays
  healed, and a lower time-to-heal here wins; those limbs are sent again.
  A cut limb can only become fresh by being uncut first, so this never hides
  a real change. (3) UpdateDataControllerFromClient loads the instance
  (GetOrCreate, no apply) instead of throwing. Log tag [TOCSync].
- HTS 1.2.9 (owner 2026-11-27):
  * Saline to another player: EHR's "Administer Medication" window listed
    blood bags only. `isBloodBagFullType` (EHR_MPAdministerMedication) and the
    server's validateRemoteTreatment now count ExtensiveHealth.SalineBag as
    treatmentKind "blood_transfusion" (IV kit + patient consent);
    applyRemoteBloodTransfusion calls applyServerSalineBag for it (no XP,
    like self-use). Logged [Transfusion].
  * Our moodles `client/HARMONIEHomeMedic/HM_Moodles.lua` (owner: blood
    moodle like GTP's, then "any other moodle we should have -- all of
    them"). MoodleFramework, SOFT (HTS does not require it -- nothing
    without it). M.DEFS = { name, fn(player) -> level, title, desc, sig };
    title / description per level via setTitle / setDescription
    (UI_HomeMedic_Moodle_*): the reading, what this level does, the next
    level ("Next" = below, "NextUp" = from), the fix. Texts follow the
    sandbox (blackouts, LethalConditions, regen numbers).
    - HM_BloodLoss: EHR stages, 1 healthy > b >= mild, 2 >= moderate,
      3 >= 20 percent, 4 below (BloodImpact stamina ceiling + thirst,
      BloodVision, EHR blackout / lethal).
    - HM_Saline: transfusedSaline / currentVolume, 1 >= 20, 2 >= 30,
      3 >= EHR HEMODILUTION_WARNING (40: fatigue up, stamina <= 30),
      4 >= HEMODILUTION_THRESHOLD (60: exhausted, health falls / death).
    - HM_Decline (HTS 1.2.13, owner: "an illness that lowers HP shows
      'body declining' and says it lowers HP until n"): M.DECLINE[id](stage,
      disease) -> the illness's own floor at that stage (trichinosis /
      mushroom toxin / aspergillosis st3 0, tetanus st2 30 st3 0, AHTR st2
      50 st3 0, concussion 90/75/50, scabies st2 60 st3 30, pneumonia st3
      30; sepsis 85/65/30/0) raised to EHR.Lethal.floor(); the ceiling it
      holds now = the lowest of its *HealthCap fields (M.DECLINE_CAP; sepsis
      healthCap). Name only when HM_Diagnosis.isDiagnosed, else "not
      diagnosed yet". Level 1 n >= 75, 2 >= 50, 3 above the floor, 4 at it.
      A new HP-lowering illness / stage: add it to M.DECLINE.
      HTS 1.2.14 (owner: a delirium patient sat at HP 40 with nothing else
      in the tab): the moodle also lists too much saline (transfusedSaline /
      currentVolume >= HEMODILUTION_THRESHOLD -> "lowers HP until" the floor)
      and an active medication_overdose side effect (its stored healthCap,
      else 70 - 7 x intensity, min 45; raised to the floor), each with its
      own fix line. And HM_NonLethal's safety net stands aside for vanilla
      cold / heat (BodyDamage temperature < N.COLD_BELOW 35 or >
      N.HOT_ABOVE 39), like it does for vanilla wounds / hunger / thirst:
      any active EHR illness (delirium too) used to make it hold HP at the
      floor whatever drained it.
      HTS 1.2.15 (owner 2026-11-28): blood loss shows in the Body Stats
      tab too (the watch-locked tab 3 -- the owner calls it "the watch
      tab"): HM_Stats.bloodLossRow(f) adds a "signs" row (key
      UI_HomeMedic_Moodle_Blood_Title<lv>, value "NN%", row.lk = the
      moodle's effects key, shown in the row's tooltip). Same stages as the
      moodle (HM_Stats.bloodLossLevel = EHR.Blood.GetThresholds + 20 %
      lethal line); keep the two in step.
    - HM_Stump: own TOC data, a visible cut limb not cicatrized; 1 healing,
      2 dirt >= 30, 3 dirt >= 60, 4 prosthesis worn on it; rows per stump.
    Icons tools/gen_moodle_icons.py -> media/ui/<name>.png + Moodles/128.
    EHR's own moodles stay off (EHR_Moodles ENABLED false, owner 2026-10-02).
    If an effect changes, change these texts too.
- Health log (HTS 1.2.11, owner 2026-11-27: "does EHR log what lowered
  health and why? log it when health drops 10"):
  `shared/HARMONIEHomeMedic/HM_HealthLog.lua` (server in MP, the game in
  SP; never on an MP client). Health read every second; a line each time
  health is 10 below the reference (health at the last line; healing above
  it moves the reference up): "[HealthLog] Bob: health 100 -> 89 (-11 in
  2 s) | EHR -6: illness Trichinosis -6 | not EHR (vanilla / other mods)
  -5: wounds ... ; hunger ... | blood %, saline %, illnesses st N, sepsis".
  EHR reports every health change it makes through HMHealthLog.note(p, src,
  before, detail): EHR_Disease / Sepsis / Environmental
  ApplyBodyHealthDamage + ClampBodyHealth (renamed *_hmInner, a wrapper of
  the old name right after), the medication overdose cap (inline) and
  EHR.Blood.ApplyHemodilutionDeath (wrapped at game start). What EHR did not
  report is "not EHR", listed with the vanilla conditions on the character
  then. A new EHR health change: call HMHealthLog.note too.
  BLOOD (HTS 1.2.12, owner: "is blood volume logged?" -- no, EHR.Log is
  quiet unless verbose): same file, [BloodLog] line each time blood is 10
  percent of full away from the last line (down or up): "Bob: blood 4500 ->
  3950 mL (90 -> 79 percent, -550 in 2 min) | bleeding -300: Hand_L |
  amputation -250 | health 100". EHR.Blood.ModifyBloodVolume /
  SetBloodVolume / ApplyBloodRegeneration / ProcessTransfusionDecay are
  wrapped at game start (measured before / after); a Modify call takes the
  label HMHealthLog.bloodWhy(p, label) set just before it (amputation,
  doctor's draw, dysentery, environment illness), else a guess by amount
  (+500 transfusion, +250 saline, -500 drawn, -150 reaction). The rest of a
  drop is EHR's per-update bleeding, listed with the bleeding parts. A new
  blood change: set bloodWhy before ModifyBloodVolume.
- Medical item pickers (remote panel, `collectDoctorInventoryItems`) list ONE
  item per type (carried first) since HTS 1.2.6 (owner: the same bandage
  listed once per item nearby).
- Amputation tab time left (HTS 1.2.6, owner: "days shown do not match the
  game"): TOC adds the arm's VISIBLE dirt + blood to the stored dirtiness
  every in-game hour, so hoursToHeal(cicTime, dirt, vis) counts it; the tab
  shows % healed, time left in game and in real time (getMinutesPerDay), and
  a "dirty: clean it" hint.
- Pills (0.33.10, `shared/HARMONIEHomeMedic/HM_MedLog.lua`): EHR's own log
  prints only errors by default, so nothing said a pill was taken. Tab 1's
  ACTIVE MEDICATIONS = `EHR_Medication.activeDoses` (shown while in effect:
  painkillers 3 h). Path: vanilla ISTakePillAction -> EHR_MedicationHook ->
  SP writes the dose / MP `UseConsumedMedication` on the server, which
  records ONLY items in `EHR.Medication.Database` (SP records any FirstAid /
  Medical item as generic). The wrapper logs each pill (client + server
  result with dose status) and records an unlisted medical item on the server
  with `TrackDoseOnly` (tier 0) like SP.
- A doctor draws a patient's blood with consent (0.33.11, MP,
  `shared/HARMONIEHomeMedic/HM_DrawBloodFrom.lua`, module HARMONIE_HM_DrawFrom):
  right-click a player within 3 tiles -> "Draw blood (name)" (needs an empty
  blood bag) -> server checks (alive, distance, doctor's empty bag, patient
  >= 80% blood, known type) -> patient's Yes/No (60 s) -> doctor's timed
  action (~13 s, perform only) -> server re-checks, takes the bag and 500 mL
  (EHR.Blood.ModifyBloodVolume), gives the doctor a fresh bag of the PATIENT's
  type (EHR_BloodSpoilage + EHR_DonorBloodType, like EHR's own DrawBlood).
  Every step logged ("[DrawBlood]").
  Button (0.33.12): "Draw Blood" (red) left of "Administer Medication" in
  the remote health panel header (tab 1, `drawBloodButton`, x = width-442),
  calls `HM_DrawBloodFrom.ask`; the right-click option stays.
- Medical items within reach (0.33.12, `shared/HARMONIEHomeMedic/HM_Reach.lua` -- since 1.0.0 an alias of the hub's HARMONIE_Reach,
  owner: "ต้องดูทั้งในตัว ในกระเป๋า และในกล่องรอบๆ ... ทั้งห้อง"): inventory +
  bags (any depth), then every container (+ bags lying on the floor, 3 deep)
  on squares of the player's ROOM (same z, <= 12 tiles; any container 1 tile
  away counts), outdoors <= 3 tiles. Client caches 500 ms; never per tick.
  Used by: `EHR.Medication.FindMedicalSupply` (IV kit / syringe fallback),
  server `findInventoryItemByID` / `findInventoryItemByFullType` (so
  RemoveItem / UpdateItemDelta / transfusion / DrawBlood resolve a box item;
  NOT giving medicine to another player since HTS 1.3.12 -- the doctor's
  Administer list, its timed action and the server's validateRemoteTreatment
  use carried items only, as in EHR; server removes with
  sendRemoveItemFromContainer), `HM_DrawBloodFrom.findEmptyBag`, HM_Surgery
  `collect` (boxes room-wide; loose floor items still S.REACH = 1),
  HealthPanelUI `collectDoctorInventoryItems` (bandage / disinfectant / splint
  pickers), HM_DoseReminder `hasItem`, TOC cut-limb bandage / suture needle /
  needle / thread (moved into the inventory first: `toPlayerInventory` /
  `HM_Reach.bring` = vanilla transferIfNeeded).
  MP sync guards (0.33.13, owner: "ระวังปัญหา server ไม่ซิงก์"): a world box is
  changed by the SERVER only -- EHR ConsumeOneDose on an MP client sends
  RemoveItem / UpdateItemDelta for an item that is not carried
  (`HM_Reach.clientMustNotTouch` / `isCarried`) without touching it
  locally (`notePending`); the server looks it up itself (+2 tiles slack,
  `SERVER_SLACK`) and, when it is gone, `HM_Reach.serverMissing` logs once
  and sends `HARMONIE_HM_Reach/Missing` -> the client drops its cache and
  says "not there any more" (only for its own pending box requests).
- Disease flyers (HM 1.0.2, owner "หนังสือโรคอ่านไม่ได้"): other mods start
  vanilla ISReadABook themselves (AutoAll "Read" is on the owner's list) and
  skip EHR's readItem hook -- vanilla only marks the pages read, so nothing
  was learned. `client/ExtensiveHealth/EHR_FlyerHook.lua` now also wraps
  `ISReadABook.new` on the client: a flyer becomes ISEHRReadFlyerAction
  (`refused` = First Aid below half the unaided level -> isValid false).
  The refusal / learned / already-known lines use `EHR.Locale.SayAction`
  (the 1-line-a-minute limit dropped them: the flyer looked dead). Steps
  logged with HMLog "[Flyer]" (EHR.Log prints only errors).
  HTS 1.2.15 (owner 2026-11-28: "the line over the head after reading ends
  in odd symbols"): EHR_DiseaseFlyers' flyerText called getText(key) with
  no arguments on "...: %1" (42.20.1+ checks placeholders in the call); it
  now passes them (pcall(getText, key, ...)) and strips any %n / {n} left
  over (cleanLine). Any getText of a %n key: give the arguments in the call.
  HTS 1.2.16 (owner: "EHR flyers stack with business cards"): Inventory
  Tetris Grand Master (TetrisGMT, Workshop 3808187767, owner's zip, NOT in
  the repo) sizes literature by name -- "flyer" / "card" / "note" / "paper"
  ... = loose paper, stackGroup "paper" -- and its MixedStacks lets one
  stackGroup share a stack (ItemStack.isSameType / canAddItem read the pack
  live). `client/HARMONIEHomeMedic/HM_TetrisFlyers.lua` replaces every
  ExtensiveHealth.* entry of require("TetrisGMT/Definitions/
  BookItemDefinitions") that has a stackGroup with a copy without it (the
  def is SHARED by all loose paper -- never edit it in place), at
  OnGameStart and ticks 30 / 600 (GMT rebuilds at OnInitGlobalModData).
  A flyer now stacks only with the same flyer, 5 high. Only when the
  activated mods contain "TetrisGMT".
- Cadaveric aspergillosis immunity (HTS 1.3.2, owner 2026-11-28: "diagnosed,
  but the window says not diagnosed; full course, injection and surgery did
  not cure it"): the bout WAS ended by the treatment, but a player still by
  damp rotting corpses caught it again within minutes (exposure gain ~ rotten
  corpses x 2 x 1.8 x weather per game hour, threshold 120) -> a new bout,
  so HM_Diagnosis (a diagnosis counts only for the bout it was made in)
  showed it undiagnosed and the medicine looked useless. Corpse sickness had
  an immunity after a cure (IMMUNITY_DURATION 2 h, ResetAfterCure);
  aspergillosis had none. EHR_CorpseSickness.UpdateAspergillosisExposure
  (server / SP) now notices the bout ending (data.hmFungalWasActive ->
  inactive) and holds exposure at 0 for Config.ASPERGILLOSIS_IMMUNITY_HOURS
  (24 in 1.3.2, 72 since HTS 1.3.3 -- owner) -- data.hmFungalImmuneUntil /
  hmFungalEndedAt. Logs
  [Aspergillosis]: bout ended + immune until, immune while by corpses (once),
  caught again (corpses nearby, hours since the last bout). Mock test:
  scratchpad test_asperg.py.
  HTS 1.3.4: moodle HM_FungalImmune (HM_Moodles M.DEFS entry with
  good = true -> thresholds -1 x4 / 0.6 / 2 x3, value 0.65, setTitle /
  setDescription on side 1): M.fungalImmune reads the CLIENT's
  EHR_CorpseSickness.hmFungalImmuneUntil -- EHR's periodic medical sync
  (EHR_MedicalStateSync fields, every ~10 s, not a RARE field) carries it,
  so it shows in MP within ~10 s of the cure; game hours left + real
  minutes (getMinutesPerDay / 24). Texts UI_HomeMedic_Moodle_Fungal_*,
  guide UI_HomeMedic_Guide_diagnosis_P4, codex treatment line. Icon
  tools/gen_moodle_icons.py fungal (green shield, lungs). Mock test:
  scratchpad test_hmmoodle.py.
- First Aid XP for correct work (HTS 1.3.5, owner 2026-11-29: "a correct
  diagnosis, medicine or surgery gives First Aid XP"). All through
  EHR.SkillXP (x sandbox ExtensiveHealthRework.FirstAidXPMultiplier, off
  with FirstAidXPEnabled false), on the authority side:
  * diagnosis: NEW -- HM_Diagnosis SV.Diagnose gives "diagnosis_correct"
    (5) to the doctor for a correct diagnosis of a bout not yet diagnosed
    (the same bout again = nothing, logged); a wrong one is refused anyway.
  * medicine: EHR already -- "medication_take_any" (5) for any dose taken /
    given + "treatment_dose_correct" (3) when it treats an illness the
    patient has (treatedAny); goes to the one who gives it
    (administeringPlayer: the doctor in the remote Administer window).
    Now logged "[MedXP]".
  * surgery: HM already -- 10 + 35 x quality to the surgeon after every
    operation (an operation starts only with an indication); now logged.
- Diagnosis kept while the illness lasts (HTS 1.3.6, owner screenshot
  2026-11-29: "diagnosed, the result says confirmed, but the findings still
  say one undiagnosed illness; medicine and surgery did not cure it"):
  * EHR's MP offline freeze (`server/ExtensiveHealth/EHR_OfflineProgression.lua`)
    moves every illness clock (startTime / endTime / stage times ...) forward
    by the offline time on reconnect, but HM_Diagnosis { id = game hour } was
    not moved -- isDiagnosed threw a record away when the bout's start was
    later than the diagnosis, and the server prune deleted it. Now the shift
    plan also moves HM_Diagnosis values and EHR_CorpseSickness
    hmFungalImmuneUntil / hmFungalEndedAt, logs "[Offline] name: medical
    clocks moved N game h" (EHR.Log is quiet) and pushes the diagnoses to the
    player's game (SV.push).
  * isDiagnosed no longer compares times at all: a record counts while the
    illness is active; D.prune (server, now EVERY game minute, logs each drop)
    removes records of illnesses that ended, so a new bout still needs a new
    diagnosis. D.onset is unused now.
  * onlineSessions in EHR_OfflineProgression was a weak-keyed table; where weak
    keys are honoured a still-online player could fall out and get shifted
    again on every sync -- a plain table now (cleared on disconnect / death).
    Not proven to be what happened on the owner's server: look for repeated
    "[Offline]" lines for a player who never left.
  * The findings column logs once why an illness counts as undiagnosed
    ("[DiagnoseUI] ... counted as undiagnosed (record ..., own data | remote
    exam)").
  * Diagnosis result window: the green box grows with a two-line name and the
    hint goes under it (it was drawn over the second line).
  Mock test: scratchpad test_offline136.py.
- Health check consent remembered 10 real minutes (HTS 1.3.7, owner
  2026-11-29: "once the patient agreed, do not ask again for 10 real
  minutes"). Server (EHR_ServerCommands): GrantExamConsent also writes
  ExamConsentMemory[pair] = { grantedAt, expiresAt = now + 600000 }
  (EXAM_CONSENT_REMEMBER_MS) and sends rememberMs with ExamSessionGranted;
  EndExamSession (panel closed) does NOT clear it; hasActiveExamSession
  reopens a session from it (still needs the 3-tile range) and logs;
  DenyExamConsent drops it; pruned with the others. Doctor's client
  (EHR_MPExamination): OnExamSessionGranted keeps ConsentUntil[patient key]
  (5 s short of the server); RequestMedicalCheck within it calls
  ExaminePlayer straight away (no vanilla Yes/No); OnExamDataFailed "not
  authorized" and OnExamSessionDenied drop it (ForgetConsent). Medication
  consent (Administer window, 45 s per dose) is unchanged. Logs "Exam".
  Mock tests: scratchpad test_examconsent137.py (real server file: grant,
  panel closed, 9 / 11 min, too far, a "no") and
  test_examconsent_client137.py.
- Talking (HTS 1.3.8, owner 2026-11-29: "hot lines too often -- say them at
  a higher temperature; illness lines hardly show (being sick, getting sick,
  risky things); symptom lines incomplete; lines must sound natural, with
  swearing, grumbling and real Thai sayings"):
  * Cause: every line shares EHR.Locale.Say's 1-line-a-minute slot, and the
    heat lines (from 37.5 C -- a working body is there all the time, every 30
    game min = ~1.25 real min on the owner's DayLength) took it nearly every
    minute, so illness lines were dropped.
  * EHR.Locale.SayLow (LOW priority): said only when no line at all in the
    last SAY_GAP_MS and no low line in LOW_GAP_MS (4 min); stamps only its
    own clock + line cooldown, so an illness line can come right after.
    Body temperature comfort lines go through EHR.BodyTemp.SayComfort ->
    SayLow with the KEY. Hot lines: none at stage 1 (hotDialogueMinStage 2 =
    38.5 C), every sweatDialogueIntervalByStage {2: 2 h, 3: 1 h, 4: 0.5 h}.
  * MP: sayOut on the server now sends the line AS GIVEN (key or English) and
    the player's game translates it (the server used to send its own
    language, so a key never reached Thai); the client's EHR_Dialogue "Say"
    handler uses SayAction (no second limiter -- it dropped lines the server
    had allowed).
  * Illness random lines: default chance 1 in 12 (stage 1) / 1 in 4 a check
    (was 20 / 7), limits unchanged.
  * `shared/HARMONIEHomeMedic/HM_Talk.lua`: SYMPTOM lines for all 34 signs
    of HM_Diagnosis.STAGE_SIGNS (UI_HomeMedic_Talk_Sign_<tag>_<n>, T.SIGN_N),
    one line about one current sign (HM_SignEffects.currentSigns) with
    T.SIGN_CHANCE 0.35 every 45 real s, server / SP, never while asleep;
    a sign without lines is logged once. RISK lines (UI_HomeMedic_Talk_Risk_
    <kind>_<n>, T.RISK_N): EHR.Disease.CheckFoodRisk -> HM_Talk.food (toxin >
    raw_meat > rotten > dirty_hands > uncooked > burned > stale) and
    EHR.Environmental.OnDrinkWater -> HM_Talk.water, whether or not the
    illness was caught. A new sign: add its lines + T.SIGN_N.
  * Thai rewritten where stiff ("ฉัน...", "ต้องการความช่วยเหลือ", heat / cold
    lines), with swearing (เวร / ชิบหาย / แม่งเอ๊ย / บ้าเอ๊ย) and sayings
    (ร้อนตับแลบ, หิวจนไส้กิ่ว, ขาอ่อนเป็นวุ้น...). Text source of the new lines:
    scratchpad talk_texts.py. Mock tests: scratchpad test_talk138.py,
    test_hotlines138.py.
- Prosthesis flag kept true to the worn items (HTS 1.3.9, owner 2026-11-30,
  MP screenshot: amputation tab "prosthesis: worn", the arm gone from the
  character, the prosthesis could be neither taken off nor fitted). TOC's
  tocData.prostheses[Top_L/R].isProstEquipped is set by the wear / take-off
  actions and relayed; nothing put it back when it and the worn item parted
  (a wear the server did not take, an item lost while worn, a disconnect).
  The stump menu (TOCBridge prosthesisOptions) then looked for a worn
  prosthesis to take off, found none, and offered no fit either.
  `shared/HARMONIEHomeMedic/HM_ProstSync.lua` (HM_ProstSync): server / SP
  every 5 s compares each arm group with PS.wornOn(player, side) (a worn
  CheckIfProst item of that side; "worn" counts only with a cut limb on that
  side); a mismatch seen on two checks in a row is fixed (flag follows the
  worn items, dc:apply, logged [ProstSync]). An MP client whose own view
  differs from its flag sends "HARMONIE_HM_Prost"/"ask" (once per side a
  minute); the server logs both views ("WORN ITEMS DIFFER" when the worn
  lists disagree) and answers "seen". The stump menu (own and patient's) and
  HM_StumpCare's "already" refusal only trust the flag when a prosthesis is
  really worn on that side. Mock test: scratchpad test_prostsync139.py.
  HTS 1.3.10 (owner: "look at the other risks"): (1) worn lists that differ
  between the server and the player's game: on "ask" the server's copy wins
  -- sendClothing(player, loc, item) when it wears the prosthesis, or
  sendClothing(player, loc, nil) (loc from instanceItem of the client's
  type) to take one worn only on the client off, + syncVisuals; the same
  call LWS uses for its Guardian layer (LWS_Gacha syncClothing). (2) TOC's
  server ItemsController took rings / watches (DropItemsAfterAmputation) and
  stump items (RemoveClothingItem) off with removeWornItem only -- the
  client kept wearing them; now hmUnwornSync sends sendClothing nil +
  syncVisuals (logged [TOCItems]). (3) AmputationHandler.WearAmputationItem
  no longer errors when the stump item has not arrived (logged). NOT
  checked in game: sendClothing with a nil item on a B42.20 server (only
  LWS's use backs it). Mock test: scratchpad test_prostsync1310.py.
- Medicine given to another player + surgery TREATING (HTS 1.3.12, owner
  2026-12-09, MP: "I gave the medicine but the patient did not take it" and
  "the surgery succeeded but the illness does not show TREATING"; compared
  with the original EHR 0.9 zip -- its administer flow is unchanged in ours).
  Root cause (proved with the old HM_SurgeryRules in a mock): for an
  illness in S.SURGICAL a medicine course only HOLDS it (owner's 2026-10-09
  rule) -- but the course goes on, and the NEXT dose after the operation made
  EHR ApplyTreatment write its own entry over the operation's (other medKey);
  R.checkCourses then took that off and held the illness again, so TREATING
  was gone and the illness frozen for good. Now R.treat keeps a copy in
  md.HARMONIE_Surgery.treat[id] (R.keep / R.kept, dropped when its time is
  up) and checkCourses puts the operation's entry back instead of holding
  (logged). The hold line is SayAction (was dropped by the 1-line-a-minute
  limit) and a dedicated server sends the KEY (player's language).
  Also: md.HARMONIE_Surgery is synced to the patient (MedicalStateSync field
  `HARMONIE_Surgery = false`, ClientCommands copies it) and sent in the exam
  snapshot; S.cooldownLeft reads it from the exam for a remote patient; the
  doctor's game asks for fresh exam data right after a surgery Result
  (C.refreshPatientView, like EHR after a medicine); EHR's sepsis row counts
  activeTreatments.sepsis as TREATING (MedicalMonitorUI + HealthPanelUI,
  were antibiotic doses only). Logs: [MedGive] every refusal / result + what
  the dose did on the patient (TREATING / held / none); [Surgery] why an
  operation that went well treated nothing (cooldown / not diagnosed on the
  server), each TREATING written, and an operation treatment that ends
  ("time up" / "TAKEN OFF EARLY"). Mock test: scratchpad
  test_surgkeep1312.py.
  Same version, owner: "do the server / client work like the original -- it
  had none of these bugs" (picked 2 of 4): (1) giving medicine to another
  player uses CARRIED items only (EHR_MPAdministerMedication list +
  findInventoryItemByID, server validateRemoteTreatment
  findInventoryItemByID(..., true), FindMedicalSupply(p, kind, carriedOnly)
  for IV kit / syringe when the giver is not the patient -- CanUseMedication
  and UseMedication pass supplyPlayer ~= player); a box item could pass the
  client and fail the server's room check. (2) EHR.SafeTransmitModData
  sends AT ONCE on the server again (the 1.1.2 250 ms merge is gone). Kept
  (owner did not pick them): the light periodic snapshot (RARE sections) and
  the surgery hold rule.
- Tetanus medicine given to another player "does not show" (same HTS
  1.3.12, owner 2026-12-09; asked "does the game spit out / refuse
  medicine?" -- NO: EHR has no such rule; lockjaw blocks FOOD only,
  EHR.Disease.ShouldBlockEatingDueToTetanus lets every Database medicine
  through). Causes: tetanus is in S.SURGICAL, so the shot only HOLDS it
  (owner's rule) -- single-dose (doseInterval 0), the dose record went at
  once and no TREATING showed; and the doctor's "Administered ..." line went
  through EHR.Locale.Say, which the one-line-a-minute limit could drop. Now
  CompleteAdministerMedication runs HM_Surgery.Rules.checkCourses at once
  (the synced state + log are final), the result carries `held` = illnesses
  the dose only holds, and the doctor's game says it with SayAction plus
  UI_HomeMedic_MedGive_Held ("the medicine only holds it: it needs
  surgery"). Logged [MedGive] on both sides.
- Surgery 2.0, phases 1-3 (same HTS 1.3.12, owner 2026-12-09 "Surgery
  Overhaul 2.0": "one patient, one session, not five minigames"; owner chose
  phase by phase, the new rules ON by default, in PR 145). The minigames
  (HM_SurgeryGames) are unchanged; around them:
  * `shared/HARMONIEHomeMedic/Surgery/HM_SurgicalState.lua` (HM_Surgery.Live,
    pure Lua): the scene = blood (startMl / lossMl / appliedMl ledger), open /
    closed, bleeders { rate mL/s, controlled }, tissue, contamination,
    visibility, pain, analgesia, consciousness, drunk. Ooze of an open wound =
    surgery bloodLoss / (steps x STEP_SEC 20); P01 / P10 / P13 open it, a
    good P08 (>= 0.5) leaves 15 percent. A step's bleed effect >= 0.15 adds a
    bleeder of bleed x 14 mL/s; P02 (planned) and an emergency switch
    control them (rate x (1 - q), q >= 0.7 or < 1 mL/s = stopped). Alert at
    >= 5 mL/s uncontrolled. Drunk x 1.25. L.vitals -> HR / BP / SpO2 /
    stability (display + balance only). L.snapshot / fromSnapshot = what the
    server sends.
  * Server (HM_SurgeryServer): permit.scene made at Begin; new command "Act"
    {permit, seq, events} -- step "start" (order: permit.nextStep, one at a
    time; takes that step's consumables) / "end" (score, effects; < 1.5 s =
    0; a step whose consumable vanished counts x 0.6) / "emStart" / "emEnd"
    (emergency hemostasis) / heartbeat. seq must rise (duplicates ignored),
    max 8 events, permit time limit kept. Each batch: SV.advance (server
    clock) -> SV.applyBlood (EHR.Blood.ModifyBloodVolume of what the ledger
    has not given yet, bloodWhy "surgery <sid>", amputation keeps 10
    percent; SafeTransmitModData at most every 5 s) -> "State" {scene}.
    Finish: the session's own scores (the client's final list is ignored
    once events came), the rest of the blood, NO grade loss; the dressing is
    used when the wound is dressed; no wound / dressing when stopped before
    the incision started (scene.open).
  * Client (HM_SurgeryUI Op): queue / flush (step events at once, empty
    heartbeat every 2 s), onState, monitor row under the step chips (Mon_* /
    MonTip_1..8), red veil over the board by visibility, live p.shake =
    base + 0.5 x motion (games read self.p.shake every frame), alert band
    "Stop the bleeding now" (switchToHemostasis: the step's game is kept,
    a "pulse" game with p.emergency runs, backFromHemostasis restores it --
    progress kept) / "Keep going" (12 s snooze). "State" is not logged
    (2 s heartbeat).
  * HM_Surgery: S.anesthesia returns a third value (analgesia /
    consciousness / drunk); with SurgeryDrunkIsRisk alcohol adds no
    anaesthesia, aspiration +10 (+5 on an empty stomach), consent risk
    "alcohol". Prep rows "blood" (Blood_RangeLive / Tip_BloodLive,
    S.liveBloodEstimate) and supplies "(used when its step starts)"; risk
    "bloodlive" replaces "blood" when live.
  * Sandbox (HomeMedic page, all default ON / 1.0): SurgeryDynamicBleeding
    (off = the old grade loss at the end), SurgeryBleedingMultiplier
    (0.1..5), SurgeryConsumePerStep (off = all at Begin),
    SurgeryEmergencySwitch, SurgeryDrunkIsRisk. Texts: scratchpad
    surg20_texts.py (UI_HomeMedic_Surg_*, guide surgery_P4, Sandbox_*).
  * Not done yet (later phases of the owner's doc): P16-P24, conditional
    workflow (skip P01 on an open wound...), instrument condition /
    sterility per item, theatre readiness, MP assistants, 5-axis outcome +
    critical objectives, recovery states, MedicalAccuracyMode.
  Mock tests: scratchpad test_surg20.py (state, server Begin / Act /
  Finish / Abort, options off) and test_surg20ui.py (window: monitor, alert,
  switch and back, heartbeat, seq, keys EN = TH).
  Phase 6 (same night, owner: "keep going phase by phase until done"):
  * Workflow: HM_SurgeryData S.FLOWS per operation (entries pid or { pid,
    when = "closed" | "noSwitch" | "awake" }), HM_Surgery S.flowFor(sid,
    patient, part, exam) -> this patient's steps (prep P16 / P17 first, P18
    for advanced / master or an awake patient without relief; P01 skipped on
    an OPEN wound, S.woundOpen -- stitched counts closed; P02 only while the
    emergency switch is off). Sandbox SurgeryWorkflow2 (off = old `steps`)
    and SurgeryPrepGames. S.evaluate puts it in r.steps; the server keeps
    permit.steps (Begin reply `steps` + `facts` = SV.facts for P16); every
    step index / quality / stepScore uses it (S.quality takes steps).
    Ooze uses L.coreSteps (prep steps do not slow it). An open wound oozes
    from the start (scene.open at Begin).
  * New games: client HM_SurgeryGamesPrep.lua (games file exports G.Base /
    G.kind / G.clamp / G.rnd / G.rndf): assess P16, sterile P17, anesthesia
    P18, exposure P19, inspect P20, dressing P21, recovery P22, stabilize
    P23 (emergency, switched to on alert "unstable" = stability < 0.4),
    count P24. Games get p.scene / p.facts. Texts G2_* (TA() passes the
    arguments to getText). Scene effects (L.onStepEnd): P16 sc.assessed
    (complication chance x (1 - 0.3 x assessed)), P17 asepsis +/-0.1, P18
    analgesia +0.3 x score, P19 visibility +0.4 x score, P20 earlier
    residuals x (1 - 0.7 x score), P21 sc.dressingQ (dressing power x
    (0.5 + 0.5 q), SSI x (1 - 0.4 q)), P22 sc.recoveryQ, P24 residual 1 =
    sc.retained (SSI +25, note Retained). L.CALM steps add no pain / dirt.
    L.onStabilize: pain -30 q, sc.support 0.25 q for 60 s (server clock).
  * Finish: didStep(pid) = really played (the session list has every step);
    the dressing goes on a wound this operation cut OR an open wound when
    P21 was played.
  * Found + fixed on the way: every surgery game text passed a full key to
    G.T, which S.T prefixed again -> the Thai never showed (40 G_ keys).
  Texts: scratchpad surg20_texts6.py. Mock test: scratchpad
  test_surg20p6.py (flows, scene effects, every new game played to the end,
  keys EN = TH) + phase 6 cases in test_surg20.py.
  Phase 7 (same night): outcome + recovery.
  * L.outcome(sc, sid, steps, scores, effects) -> axes effect 35 (scores of
    the TREATMENT steps -- not L.SUPPORT ones -- x (1 - 0.5 x worst residual /
    organ)), stability 25 (sc.minStab, tracked in L.advance, and the end),
    tissue 20, asepsis 10, wound 10 (P08 / P21, x 0.4 when retained) -> q;
    L.CRITICAL[sid] ({ pid, effect, max } or { pid, min = score }) + every
    operation "bleeding" (uncontrolled < alert rate) and "retained".
    L.resultState -> Successful / Partial (q ok, a critical missed) /
    Incomplete / AbortedStable / AbortedUnstable / CriticalComplication /
    Fatal. Sandbox SurgeryOutcome2 (off = the old S.quality). Finish: q =
    outcome.q x toolQ, then complication / abort as before; the per-target
    residual checks still decide what is treated. A patient who died during
    the operation gets a "Fatal" Result (nothing else applied).
  * `shared/.../Surgery/HM_SurgeryRecovery.lua` (HM_SurgeryRecovery):
    R.start at Finish when scene.open -> md.HARMONIE_PostOp { sid, part,
    startH, untilH, tension, gap, retained, neuro, drain, dehisced, infected,
    state }; hours = BASE (12 / 24 / 48 / 72 by tier) x (1.4 - 0.6 x P22
    score) x (1 + 0.5 tissue) x 1.25 unless Successful x progress x sandbox
    SurgeryRecoveryMultiplier; a second operation keeps the later end.
    Stages at 15 / 40 / 75 / 100 percent (POST-OP, RECOVERING, HEALING,
    REHABILITATION). EveryOneMinute (authority): fatigue +0.0006 / +0.0003
    in stages 1-2, the part's pain raised to 30 / 15 (never health),
    dehiscence once (tension + gap >= 0.4, running / sprinting, 3 percent x
    (tension + gap) a minute: unstitched + bleeding, SayAction
    UI_HomeMedic_Surg_Say_Dehisced), retained item -> cellulitis 4 percent a
    game hour once. Synced field HARMONIE_PostOp (MedicalStateSync +
    ClientCommands). Moodle HM_PostOp (HM_Moodles M.postOp, level 5 -
    stage, texts UI_HomeMedic_Moodle_PostOp_*, icon gen_moodle_icons.py
    postop). Sandbox SurgeryPostOpRecovery.
  * Result window: state line, five axis bars (hover = AxisTip_*), missed
    critical objectives (Crit_*), "Recovery: about N game hours".
  Texts: scratchpad surg20_texts7.py. Mock test: scratchpad test_surg20p7.py.
  Phases 8 + 10 (same night):
  * Place: HM_Surgery S.environment(player) -> score 0..100, tier Field
    (< 35) / Improvised / Clinic (>= 60) / Theatre (>= 85), found. Reads the
    room's squares (<= 6 tiles, same room; outdoors 3, score capped 30):
    sprites with bedding / _bed, table / counter, sink, lighting / lamp,
    medical / hospital (NOT "hospitality" -- kitchen counters are
    location_hospitality_*, test caught it), room name medical / hospital /
    clinic / operat / pharmac / dentist, power (square haveElectricity or
    world isHydroPowerOn), corpses (getDeadBodys) and haveBlood count
    against. envCall: a getter that failed once is never called again.
    Effects (sandbox SurgeryEnvironment): checklist row "Place", asepsis +
    (score - 50) / 250, scene visibility starts at 0.8 + 0.2 x score / 100,
    complication chance x (1.3 - 0.6 x score / 100), consent risk
    "environment" under 35.
  * Practice: Prep window button "Practice" (sandbox SurgeryPracticeMode)
    -> C.practice(prep): Op with info.practice -- a dummy patient (full
    blood, asleep, relieved), the surgeon's own difficulty, the checklist's
    workflow; Op:flush -> Op:practiceApply runs the events on the local
    scene (same S.Live rules), Op:finish -> Op:practiceResult (L.outcome,
    xp 0, nothing sent, nothing used). Refused while a real operation's
    window is open (never closes it).
  Texts: scratchpad surg20_texts8.py. Mock test: scratchpad test_surg20p8.py.
  Phase 9 (same night): MP assistants (sandbox SurgeryAssistants).
  * Server: SV.busy(permit, on) sends "OpBusy" {doctor online id, sid,
    name} to players within 15 tiles at Begin / Finish (and the Fatal
    path). "JoinAssist" {doctor}: an operation by that surgeon, not the
    doctor or patient, <= 3 tiles from the patient, max 2 -> permit.assistants
    [key] = { player, work }, "AssistBegin" {permit, sid, scene} to them,
    "AssistJoined" {name, count} to the doctor. "AssistAct" {doctor, kind}
    (300 ms per assistant, refused if walked away): hold -> permit.holdUntil
    (+5 s; scene.held halves L.motion on the doctor's board), suction ->
    visibility +0.15 (once per 3 s), emStart / emEnd -> L.onEmergency (the
    doctor's step goes on). Every State also goes to the assistants. At
    Finish: "AssistEnd" {state, xp}; XP = work x 2 x (0.5 + q), max 25
    (hold 1, suction 1, stopped bleeding 3 per action) -- nothing for
    standing there.
  * Client `client/.../Surgery/HM_SurgeryAssist.lua`: C.busy cache (25 min
    TTL), right-click "Assist <name>'s surgery" near a busy surgeon (HM
    tag), HM_SurgeryAssistUI (monitor via HM_SurgeryOpUI.drawMonitor, Hold /
    Suction / Stop the bleeding (a pulse game on its own board) / Leave).
    C.onAssistCommand is called first by HM_SurgeryUI's handler. The
    doctor's window shows "Assistants: N - patient held".
  Texts: scratchpad surg20_texts9.py. Mock tests: scratchpad
  test_surg20p9.py (server) and test_surg20p9ui.py (client).
  Phases 4-5 (same night): the P01-P15 games read the scene
  (Base:sceneVal / Base:openBleeders): P01 the wheel sets the blade
  pressure apart from the speed (self.bias +/-0.2; resuming from the
  released point already existed); P02 bleeder count = open bleeders + 1
  (emergency) / + 3 (planned), a heavy one (>= 10 mL/s) makes two severe;
  P03 debris 8..22 by contamination / earlier dirt; P04 more dead patches
  with earlier residual; P06 count = scene.foreign (server at Begin: bullet
  1, glass 2 shards, parasites 1-2) and glass pulled too fast BREAKS into a
  new fragment; P11 a misplaced P10 line narrows the band and brings air
  alarms sooner (it already ends on the goal, not the clock); P14 the
  field starts obscured by (1 - visibility). Foreign body treatment now
  needs EVERY object out (P06 residual < 0.01, server + L.CRITICAL) -- one
  shard of three left = failed / Partial. Guide surgery_P6 / P7 describe
  2.0. Mock test: scratchpad test_surg20p45.py (+ foreign cases in
  test_surg20p7.py). Every phase of the owner's doc is now in, all in
  HTS 1.3.12 (PR 145), not yet tried in the real game.
  Last options (same night): SurgeryDifficultyMultiplier (S.difficulty k /
  it, 0.25..4), SurgeryComplicationMultiplier (0..5), SurgeryAllowImprovised
  Tools (off = fillSlot takes only q 1 options), SurgeryInstrumentWear (a
  tool slot's item -1 condition when its step starts, permit.tools; fillSlot
  q x (0.6 + 0.4 x condition / max)), SurgeryKnoxObservation (experimental
  cure -> md.HARMONIE_KnoxPending { q, at = +6 game h }, change "observing";
  HM_SurgeryRecovery.tick calls SV.resolveKnox when due, SayAction
  Say_Knox_<result>), SurgeryClinicalMode (default OFF = classic; on:
  S.needsSurgery is always false -> medicine cures as in EHR, an operation
  still starts TREATING). 20 Surgery* sandbox options in all. Mock test:
  scratchpad test_surg20extra.py.
  FOUND: sandbox-options.txt had an option block with no closing "}"
  (MultiplierConfig.ProstFamiliarity, from main) -- every option after it
  was inside it; fixed. Check { / } balance after editing a sandbox file.
- TOC XP multipliers (HM 1.0.3, owner choice 2): sandbox
  MultiplierConfig.Side_L / Side_R / ProstFamiliarity are the game's own
  per-skill multipliers, read by vanilla only with GlobalToggle OFF (owner's
  server: Global 3.0, toggle on -> they did nothing). `shared/HARMONIEHomeMedic/
  HM_TOCXp.lua`: with the toggle on, TOC XP x the TOC value before addXp (the
  game then adds the global): 3 x 2 = 6; toggle off -> x1 (no double). Every
  grant: ExpActions server branch + RelayAddXp (TOC perks only, <= 1000 per
  packet). The settings window shows only those three of MultiplierConfig --
  UIKit serverRows takes `{ ns = "...", only = { Name = true } }` (hub).
  Default 5.0 for all three (owner). A save made before keeps its 1.0.
  XP from EVERY timed action (HM 1.0.4, owner): shared/TOC/ExpActions.lua
  watches ISTimedActionQueue (current + getCharacterActions not empty) in
  OnPlayerUpdate for local players -- no per-class update() wraps (most
  actions override update without the base). MP client sums, RelayAddXp on
  action change / every 300 ticks; SP adds at once. ExpActionsClient.lua
  emptied (it double-counted transfer / grab). skipTOC / noExp still none.
  XP is 0.01 per action tick; level 10 = 29,350 XP. Levels only shorten
  actions (BaseTimedActionOverride: limb x2/3/4 - level/10, never < x1).
- No illness on a missing limb (0.32.9, owner): TOC clears only vanilla
  wounds; `shared/HARMONIEHomeMedic/HM_AmputatedParts.lua` clears EHR's
  per-part records (wound infection parts / incubating / antisepticBlocked /
  immuneContained -- keyed by the same names as TOC limbs -- the vanilla
  infected-wound flag, cellulitis whose sourceBodyPart is gone) at the cut
  (called from the HM_AmputationBlood wrapper) and every 5 s for players with
  a cut limb (stump or prosthesis). Whole-body illnesses stay. Server / SP.
- Amputation tab (0.33.0, `client/HARMONIEHomeMedic/HM_AmputationTab.lua`,
  tab id "amputation" after Surgery): per arm the highest cut part, stump
  healing (TOC cicatrization hours vs 120/144/192), cauterized, dirtiness,
  bite, prosthesis, action time multiplier; Left/Right Side and Prosthesis
  Familiarity levels. Read only, from TOC's DataController.
  Pictures (0.33.3): `tools/gen_amputation_art.py` (run with /usr/bin/python3,
  it has Pillow) writes `tab_amputation.png` and `amp/arm_<L|R>_<none|Hand|
  ForeArm|UpperArm|Hand_prost|ForeArm_prost>.png`. TOC's cicatrization time
  is NOT hours: every in-game hour it drops by max(0.1, CicatrizationSpeed -
  dirtiness) and dirtiness grows 0.01 x multiplier per hour (+ blood / dirt on
  the arm), so an uncleaned hand stump takes ~800 in-game hours. The tab shows
  that estimate in in-game time (`hoursToHeal`); CleanWoundAction lowers dirt.
- The medical window no longer opens with the character window by default
  (0.33.0): option id `followCharWindowV2` (new id so old saved "on" is not
  read), default off; the heart button follows the same option and leaves
  an open medical window alone when it is off.
- A kill site that runs every tick must not talk before `EHR.Lethal.spare`:
  EHR_Blood said "*collapses*" every second while blood stayed <= 5% with
  deaths off (0.33.1). With deaths off it now calls spare() only (spare says
  "*collapses*" once a minute); "*heart stops*" (< 20%) the same.
- Talking limits (0.33.2, owner): every line the character says by itself
  goes through `EHR.Locale.Say` (EHR_Localization.lua): at most ONE line a
  minute per player and 10 minutes per line (real time); a line that does not
  pass is dropped (logged: once per line on cooldown + a count every 10 min).
  Answers to something the player just did use `EHR.Locale.SayAction` /
  `EHR.Dialogue.SayAction` (never dropped, still start the 1-minute gap):
  Medication dose / can't-use / too-early lines, Knox cure item answers.
  A reverse illness (concussion) speaks only on a NEW lowest stage
  (`disease.lowestStageSaid`, reset by SetStage) and logs "went back UP" when
  its stage rises -- look for that line to find what writes old data.
- Two writers on one stage = a talking loop: heat stroke's CheckHeatCooling put
  stage 4 back to 3 while hot and UpdateProgression put it to 4 again 2 s later
  (two "Still too hot" lines in turns). The generic branch now holds stage 3
  while `disease.coolingBlocked` (like hypothermia's warmthBlocked), 0.33.2.
  Audit 2026-11-10: every other tick-driven "*collapses*" / death line sits
  behind `EHR.Lethal.spare`; random symptom lines have cooldowns;
  `EHR.Environmental.CheckTreatment` is never called (dead).

## From Garden to Plate (GTP) farming
- No vanilla farming Lua in the repo; function names come from
  PZ-Umbrella/pz-lua-stubdata (yml/server/Farming): SFarmingSystem has
  `destroyOnWalk(luaObject, square)` (trampling), `plowFadeCheck`,
  `removePlant`; SPlantGlobalObject has `destroyThis` (trampled state),
  `killThis`, `dryThis`, `rottenThis`.
- Grown fruit trees are not trampled (0.13.19, owner,
  `server/Farming/FF_trampleGuard.lua`): FF crops with growBack (trees,
  vines, coffee) from stage `FROM_STAGE` = 3 skip destroyOnWalk and
  destroyThis. Seedlings, annual FF crops and vanilla crops are trampled as
  before. Installed at OnGameBoot (SFarmingSystem loads after "FF_"); logs
  once per tree per game day.
- A destroyed (trampled) plant is cleared from the plot by vanilla later
  (owner saw a trampled apple vanish, 2026-11-12) -- not ours.

## Life With Style (fashion)
- The wardrobe is server data (global ModData "HARMONIE_LWS", by owner key
  -- `LWS.ownerKey`, the one place to change for Discord accounts). Pieces
  are entries, not items; only a WORN piece exists as an item, made by the
  server (`LWS.Server.ensure`) and worn by the client.
- Slots and the catalog live in `tools/gen_lws.py` (one source): run it to
  rewrite registries.lua, the item scripts, LWS_Data.lua and ItemName.json.
  Texts: `tools/texts_lws.py`. Art: `tools/gen_lws_art.py`.
- Picture only (0.7.15, owner): a piece changes nothing on the body -- the
  script zeroes warmth / wind / water / bite / scratch / bullet / discomfort
  and keeps speeds at 1.0, and `LWS.plainClothes` sets them again on the real
  item (server ensure + client wear; logs before / after once). The Guardian
  proxy (gacha) is the one item that protects, on purpose.
- Never in the world (0.7.16, owner): no loot table lists a piece, but a piece
  shares its vanilla ClothingItem and the game keeps ONE item type per
  clothing model (zombie clothes -> items), so a zombie could drop OUR piece.
  `server/.../LWS_WorldGuard.lua` finds each piece's Base twin, logs which
  models the game maps to us, and on OnZombieDead (server / SP) turns fashion
  types in the zombie's visuals and inventory back into the twin; the sweep
  gives the twin for a fashion item without an owner mark. A clean cure needs
  our own clothingItems XML copies (vanilla XML not in the repo).
- Every piece has two items: `<Id>` (lws:<slot>, hides the vanilla
  locations of the slot via setHideModel) and `<Id>_Over` (lws:<slot>_over,
  hides nothing). Never put a piece in a loot table.
- Only OUR pieces ever go in the wardrobe (owner, 2026-10-20): grant and
  trade take `LWS.isOurPiece` / catalog ids only, foreign entries are pruned
  at load (catalog check only -- never empty a wardrobe on a failed script
  lookup), and another mod's item worn in an `lws:` slot is taken off.
- The dress-up page was a paper doll (0.4.0 - 1.4.0); since 1.5.0 (owner:
  "the figure is useless -- take it out, use the space") it is a GRID of the
  20 slot boxes (`Win:drawSlots`, `H.slotOrder()` = `H.LEFT` then `H.RIGHT`,
  head to toe), each cell = box + slot name + worn piece name; the whole cell
  takes clicks and drops. doll.png, `H.DOLL` and `Win:drawDoll` are gone.
  Press + move 5 px = drag (`Win:drop`), no move = click (`Win:click`).
- Pets (0.5.0, `server/.../LWS_Pets.lua`): a piece of the "pet" slot
  (`body = false`: no body location, no item) brings out one animal of our
  own type `lwspet_<breed>` (`shared/Definitions/animal/LWS_PetDefinitions.lua`,
  generated from `PETS` in gen_lws.py; animset = vanilla "raccoon", the
  meshes are rigged to it). The server owns it: follow by pathToCharacter
  (at most every 2.5 s), stay, bring-back by despawn + spawn beside the
  owner, health kept full, never attacks. Every `lwspet_` animal that is not
  an out pet is deleted (`P.sweep`) -- saved chunks bring copies back.
  Deletes are repeated to clients with `PetGone` (the engine's notice is
  unreliable). Animations (0.5.1): Companion Dogs' nodes as NEW files
  `AnimSets/raccoon/<state>/lws*.xml` -- never replace a vanilla raccoon
  file -- each gated on a variable only our pets have (`lwsPet`,
  `lwsNetGait`, `lwsIdle2`...). Animation variables do not travel: the
  server sends `PetAnim`, and an MP client drives its own copies' walk
  (`C.petGaitTick`, from how fast they move). Cats (0.6.0): one type
  `lwspet_cat`, a coat = a breed; `kind` picks the voice (`LWS.PET_VOICE`)
  and the cat-only sit / groom nodes (those clips exist only in the cat
  model -- a node for a missing clip fails silently). Right-click (0.6.1,
  `client/.../LWS_PetMenu.lua`): vanilla's animal menu, pick-up, animal info
  (ISAnimalUI throws: no avatar definition for our types) and the interact
  key are wrapped OFF for `lwspet_` animals only; our menu instead. Petting
  is our timed action with the raccoon pose (`animal = "raccoonboar"`,
  `petanimal`) -- vanilla picks the pose by type and strokes the air. No
  `complete()` on a client-only timed action (MP net-action sync). A pet
  item in an inventory is deleted by the server sweep. Not scared, not hurt
  (0.7.5): `LWS.petProtect` (invincible on EVERY copy -- in MP the shooter's
  own game decides a hit) and `LWS.petCalm` (stress / fear reset each tick)
  call only methods the animal has and log which exist; a pet that drifts
  off its stay / waiting spot is stopped there, and
  OnWeaponHitCharacter on a pet puts its health back. Following (0.7.7): WAITING by the owner
  (stopped, blocked, idles like a staying pet) until the owner is farther
  than `P.FOLLOW_FROM`, then FOLLOWING until within `P.REST_NEAR`; a follower
  that makes no progress waits when close (and its follow line moves out,
  `rec.waitFrom`, so it never flips back at once) or is brought over when
  far. The MP client shows the walk only above `C.WALK_MIN_SPEED`. Zombie fear (0.7.8, `P.fearTick`, sandbox PetZombieFear /
  PetFearRange): a zombie within the range -> pain voice (`scared` in
  `LWS.PET_VOICE`), runs `P.FLEE_DIST` away from the zombies' centre
  (`P.pathToXY`: the animal's pathToLocation, else PathFindBehavior2 -- the
  console says which), sits, runs again if one comes close; calm after
  `P.CALM_MS` without a zombie within range + `P.CALM_EXTRA` (a staying pet
  walks back to its spot, `rec.returning`). "Come" = brave for `P.BRAVE_MS`.
  Gunshots alone still do not scare it. Menu (0.7.11): every action of the
  owner's own pet works from the ground right-click -- `PM.comeThen` calls it
  over (PetCome) and acts once it is within `PM.COME_NEAR` (15 s timeout).
  Hunger: default 360 h; a sandbox still on the old 72 is read as 360. Pet state (0.7.14): the
  `PetState` sent at spawn says out = false (the animal is not in the world
  until a tick later) -- `P.step` re-sends it while `rec.sentOut` is wrong,
  and a client whose menu finds no pet asks with `PetStateAsk`. Assets: Companion Dogs, with permission -- `tools/import_pets.py`
  copies them under `LWSPet_` names; credit in `42/CREDITS_PETS.txt`.
- Horse pets (LWS 1.3.0, owner 2026-12-04: "ม้า ... ขี่ได้, 16 ลาย 1 ลายคือ 1 ตัว,
  ลูกม้าอีกประเภทขี่ไม่ได้", and "real horses must not spawn on the server"): an
  ADD-ON of "Horse Mod" (Workshop 3661336777, Horse Team; repo
  PZ-HorseTeam/HorseMod). Its LICENCE forbids redistributing any of its files
  without written permission of two owners, but allows add-ons that need the
  unmodified mod -- the owner chose that (option 2). NOTHING of Horse Mod is in
  the repo; its modules are required at run time only when it is on
  (`LWS.Horses.modOn`, mod id "Horse"; `available` = AnimalDefinitions stallion /
  filly). Catalog: gen_lws.py HORSE_COATS -> 16 Pet_Horse<id> (type stallion =
  rideable) + 16 Pet_Foal<id> (type filly), `pet.mod = "HorseMod"`, icon =
  Horse Mod's own `media/textures/Item_body/Horse_<id>_Foal.png` (pieceIcon's
  file fallback), no definitions of ours. LWS.HORSE_TYPES (stallion / mare /
  filly) count as pets in LWS.isPetAnimal -> P.sweep deletes every horse that
  is not an out pet (wild, born, saved copies), menus / protection apply;
  `server/.../LWS_Horses.lua` also empties Horse Mod's HorseZones.zones and
  sets its ranch types' chance 0 (load / boot / world). LWS_Pets: no Horse Mod
  -> the owner is told once (IGUI_LWS_Msg_PetNeedsHorseMod); spawn
  transmitModData; `P.horseTick` (before fear): gear back on at the first step,
  a foal that grew up is made again, ridden (Horse Mod Mounts.hasRider) ->
  unblocked and left alone, off again -> waits / a put-away asked meanwhile
  (P.despawn returns false while ridden, sync tells
  IGUI_LWS_Msg_HorseDismountFirst). Despawn packs gear (`H.packGear`: saddle /
  reins etc. remembered in o.pets[uid].gear, saddlebags -> owner via Horse
  Mod's AttachmentManager.unequipAttachment WITH contents; owner offline: the
  bag's world container stays where the horse stood, logged). Horses: no
  idles of ours, no animalSpeed, wait 4 / follow 7 tiles. Client
  `LWS_HorseClient.lua` wraps MountingUtility.canMountHorse: someone else's
  horse -> IGUI_LWS_HorseNotYours (LWS.PetMenu.isMine); stroking a horse uses
  AnimalContextMenu.onPetAnimal (Horse Mod's poses). Credit in
  CREDITS_PETS.txt. Mock test: scratchpad test_lwshorse130.py. UNVERIFIED in
  game: server Mounts.hasRider in MP, gear re-attach visuals, foal growth.
- LWS 1.3.1 (owner: "find the bugs of 137"): (1) the ridden branch no longer
  calls P.unblock -- Horse Mod BLOCKS a ridden horse's movement on purpose
  (Mounts.refreshMountedAnimalBlock, else vanilla wander paths it mid-ride);
  (2) PM's ContextualActionHandlers.AnimalsInteraction wrapper lets horse pets
  through -- Horse Mod mounts / dismounts / puts gear in hand on with the
  interact key through that same handler (LWS's outer wrapper swallowed it);
  (3) horse icons are full paths (pieceIcon reads "media/..." directly, no
  "texture not found" for the bare try) and LWS.pieceAvailable hides unowned
  horse pieces from the whole catalog while Horse Mod is off (the owner's
  console: 32 blank icons, the server has no Horse Mod).
- Gacha items (0.7.0): the owner's own RWZ Retention Items v0.4.2, moved
  in. One source `tools/gen_gacha.py` (items, buffs, EN/TH names and
  descriptions -> `LWS_GachaData.lua`; texts_lws.py imports its TEXTS).
  Item TYPES since 0.7.3 (`scripts/HARMONIE_LWS_gacha_items.txt`, module
  HARMONIE_LWSG, generated; names in ItemName.json via gen_lws.py) but never
  in an inventory: the sweep deletes any `LWS.isGachaItem`. Traded in the Trade
  tab as counts (`TradeOfferGacha`, `s.goffer`, re-checked at the swap).
  Otherwise counts in the wardrobe record (`o.gacha`, `o.gachaSet` for the
  New Dawn pieces equipped, `o.gachaBuffs` in real-time ms), used from the
  "gacha" tab (`server/.../LWS_Gacha.lua`). Effects / numbers / the locked XP
  formula are RWZ's -- change them only when the owner asks. The one real
  item is the Guardian armour layer `HARMONIE_LWSG.GuardianProtectionProxy`
  (own module: the fashion sweep deletes any `HARMONIE_LWS` item it does not
  expect) in body location `lws:gacha_guardian`, worn by the server while
  Guardian / Compound-V runs. Buffs end on death. Client: XP hook, capsule
  runtime, buff tray (`client/.../LWS_GachaClient.lua`).
- Discord gacha (0.7.9, the owner's file, `server/.../LWS_DiscordGachaBridge.lua`):
  the KnoxCoin bot writes `RWZ_GachaDeliveryInbox.txt` (Zomboid/Lua, SFTP);
  the server grants each new roll id (gacha item or pet piece) and writes
  `RWZ_GachaDeliveryReceipts.txt`; seen ids live in `HARMONIE_LWS`.discordGacha.
  Its owner key is `"u:" .. username` -- keep `LWS.ownerKey` in step with it.
- New Dawn set (LWS 1.1.2, owner): each piece +5 percent XP on every skill,
  all four +10 percent more = 30 percent (gen_gacha.py use.set 0.05 x4,
  SET_FULL_BONUS 0.10). The pieces are gacha COUNTS, not items or fashion:
  "equipped" in the Gacha tab (o.gachaSet, server), the client XP hook
  multiplies (GC.finalAward ... * (1 + setBonus)); taking one off, trading
  it away or using it up ends its share.
- Give tab (tab id "admin", 0.7.1): `LWS.isAdmin` = -debug or the access level
  (`LWS.hasAdminAccess`); single player without -debug is NOT an admin. A MP
  client's own -debug shows the tab but the server trusts only the access level
  (isDebugEnabled() on the server is the server's flag); the tab says so.
  `fit()` cuts whole UTF-8 characters (Thai is 3 bytes).
- Icons of things that are not items (gacha): `getTexture("Item_X")` finds a
  bare name only when an item script uses it; fall back to
  `media/textures/Item_X.png` (the window's `texture()` does, 0.7.2).
- Search boxes (`Win:searchBox(key, ...)`): the window's only child widgets,
  shown only in frames that ask for them (`hideUnusedSearch`).
- LWS 1.2.2 (owner 2026-11-30: "the bag fashion pieces should hide the bag
  that is worn"): `LWS_BodyLocations.lua` -- the back slot hid only
  base:back / base:satchel, so a real Tomb's bag that is not empty yet
  (twa:twduffel / twa:twduffellow / twa:twxlcoffin) or another mod's bag on
  its own location showed through. `LWS.hideBagLocation(loc, why)` adds
  setHideModel(lws:back -- lws:waist for fanny / belt / waist names, never
  holster / sheath / strap) once per location (LWS.BAG_HIDDEN); only
  "namespace:name" ids (an odd tostring is never guessed). Sources: the
  three Tomb locations at load; `LWS.hideScriptBags()` at OnGameStart /
  OnServerStarted (container item scripts' CanBeEquipped -- the getter
  names are UNVERIFIED, pcall'd); `LWS.hideWornBags(chr)` on
  OnClothingUpdated and every 10 s on a player's game for getOnlinePlayers
  (resetModelNextFrame when a rule was new). Console: "[BodyLocations] bag
  location X is hidden by the fashion back slot". Mock test: scratchpad
  test_lwsbag122.py.
- LWS 1.7.1 Santa suit (owner 2026-12-23): the "Mall Santa Profession" mod
  (Workshop 3629433150) the owner sent has NO models -- it only wears the
  game's own Santa clothes -- so nothing of it is used. gen_lws.py CATALOG
  holds 6 pieces Santa_{Hat,Jacket,Pants}{Red,Green} on the vanilla
  ClothingItems, names end in "(fashion)" / "(แฟชั่น)". Given by admins / the
  Discord bridge only. The vanilla clothing scripts are not in the repo, so
  the ClothingItem names are inferred (= the item names): a catalog entry's
  `like` = the vanilla item, and `shared/.../LWS_LookCheck.lua` compares both
  at OnGameBoot, writes the vanilla name into our scripts if it differs and
  logs "[LookCheck] ... N right, N corrected, N wrong" -- check it in game.
  Mock test: scratchpad test_lwssanta171.py.
- LWS 1.1.1 (owner 2026-11-20, "the old vanilla test pieces confuse people"):
  the 25 "Test_*" pieces made from vanilla clothes are removed (gen_lws.py
  CATALOG = []). LWS has no fashion pieces of its own; they come from add-ons
  (LWS.addPieces -- HARMONIE_LWS_Tomb). LWS.CATALOG still holds the 16 pets.
  Wardrobe entries of the old pieces are pruned at load (catalog check);
  worn copies have no script any more and the game / sweep drops them.
- LWS 1.1.0 (owner 2026-11-20, Tomb's Wardrobe into the gacha): add-ons add
  pieces with `LWS.addPieces(list, source)` ({ id, slot, icon, icons, tex,
  src }; item scripts in OUR module so isOurPiece passes; `LWS.PIECE_BY_SRC`
  maps the other mod's full type -> piece). Colours: a piece with tex > 1
  keeps o.items[uid].tex (0-based); the worn item carries md.LWS_tex and
  `LWS.applyTex` sets its visual texture choice (server when made, client
  when worn); "SetTex" {uid, tex} command; the dress page shows "< Colour n /
  N >" for the worn piece; ensure re-makes the item when the colour changed;
  trade keeps tex. Discord bridge kind `piece` (piece id or source type,
  optional "#n" colour, 1-based). WorldGuard twins are Base-module only, so
  an add-on piece never turns into the other mod's real item.
- Add-on HARMONIE_LWS_Tomb 1.0.0 (`mods/HARMONIE_LWS_Tomb`, require
  HARMONIE_LifeWithStyle, TombBody, TombWardrobeALT): 181 pieces "Tomb_<Type>"
  from Tomb's Wardrobe - Alternative (Workshop 3616536783) clothes, generated
  by `tools/gen_lws_tomb.py <Tomb 42.20/media>` (SLOT_OF maps Tomb's body
  locations; names from Tomb's EN/TH ItemName; TOMB_PIECES.txt = the list for
  the bot). Nothing of Tomb's mod is copied (ClothingItem / icon names only);
  the extracted mod is NOT in the repo. LWST_NoDrop: TombAlternative.* loot rows
  removed on OnPostDistributionMerge, Tombwardrobe_* zombie outfits removed
  from ZombiesZoneDefinition at boot, a dying zombie loses any Tomb item.
  LWST_Convert (server / SP, every 10 s): a real Tomb CLOTHING item a player
  carries (any bag depth) becomes that player's wardrobe piece with its colour
  (owner choice). 1.1.0: Tomb's 26 bags are fashion pieces too (207 pieces;
  slot from CanBeEquipped: back / satchel / duffel / coffin -> "back", fanny
  -> waist, webbing -> outer); a real bag converts only when EMPTY, else the
  player is told (IGUI_LWST_EmptyBag, once a minute). Tomb's
  code uses a global `TWA` table and `twa:` body locations: unrelated to our
  The Way To Attack (we never use either); its log prefix is "[TWA]".
- LWS_Tomb 1.1.1 (owner 2026-11-30: "the fashion looks broken, maybe
  TombBody is not on though the server owner says it is -- a clearer way to
  check?"): `shared/HARMONIELWSTomb/LWST_Check.lua` (LWST_Check). At game
  start (each player's game) and OnServerStarted (server): one console line
  "[HARMONIE_LWST][Check][client|server|SP]" with each of T.WATCH (TombBody,
  TombBodyCustom, TombBodyTex, TombWardrobeALT, SPNCC, SPNCCDetails,
  SPNCCDetailsHD, LWS, LWS_Tomb) on #load-order / OFF / "installed, not
  on" (getModInfoByID); a "\ID" entry of getActivatedMods counts as ID.
  The player's game asks the server ("HARMONIE_LWST"/"mods"), logs the
  server's list and a "DIFFERENT:" line for each mod on one side only.
  TombBody / TombWardrobeALT off on the player's game -> a halo line
  (IGUI_LWST_CheckMissing). SPNCC + TombBody both on -> a note with their
  load order (both change the body; the later wins -- UNVERIFIED which
  files clash). Admin test (LWS window flask, every tab) "Check Tomb's
  mods" = ISModalRichText with both lists (IGUI_LWST_Check*). A mod cannot
  switch another on: the server's Mods= (and WorkshopItems=) lines decide.
  Mock test: scratchpad test_lwstcheck111.py.
- LWS_Tomb 1.1.2 (owner 2026-11-30, chose "way 1"; Tomb GAVE PERMISSION):
  the mod shipped (1.1.3: moved to HARMONIE_LWS_TombFit) Tomb's Player Body (3429790870) OLD mesh unchanged --
  `42/media/models_X/Skinned/MaleBody.fbx` (md5 d3631f62...) and
  `FemaleBody.fbx` (md5 0be000c3...), from the server owner's
  harmonie_tomb_fit.zip. Cause: TombBody's 42.12 / 42.13 folders hold a
  NEW, bigger body shape (same vertex count: Male 2344, Female 2643) that
  game 42.12+ loads; Tomb's Wardrobe - Alternative clothes fit the OLD one
  and 22 sleeved outer pieces have no <m_Masks> -> arms / skin poked
  through. Tested by the server owner (42.22.2): old mesh in a mod loaded
  after TombBody -> no clipping. mod.info: loadModAfter=\TombBody,
  \TombBodyCustom,\TombBodyTex,\TombWardrobeALT. LWST_Check logs a
  warning when TombBody / TombBodyCustom / SPNCC loads AFTER LWS_Tomb (that
  body shape wins again). UNVERIFIED: vanilla clothes / non-Tomb LWS pieces
  on the old shape -- test them in game. Owner 2026-11-30 also DROPPED the
  rule "repo is public, no other mods' files in the repo" (other mods'
  files may be shipped when the owner says so).
- LWS_Tomb 1.1.3 + NEW optional mod HARMONIE_LWS_TombFit 1.0.0 (owner
  2026-12-01: "TombBody does not work on the server now", console pushed
  in console.txt): the mod log shows TombBody loading first (no "overrides"
  line = no earlier mod had those paths) and then `mod "HARMONIE_LWS_Tomb"
  overrides media/models_x/skinned/malebody.fbx / femalebody.fbx` -- 1.1.2's
  older body replaced TombBody's newer one for everyone, which reads as
  "TombBody off" (TombBodyTex / AddSlopFacesNeckFixTombBodyTex textures are
  made for the newer shape). The two FBX moved (git mv, unchanged) to
  `mods/HARMONIE_LWS_TombFit/42/media/models_X/Skinned/` -- a separate,
  OPTIONAL mod (require TombBody; loadModAfter TombBody, TombBodyCustom,
  TombBodyTex, TombBodyCompat, TombWardrobeALT, HARMONIE_LWS_Tomb). Staging
  "Workshop/HARMONIE - LWS Tomb Body Fit" (workshop.txt has no id= yet: a
  first upload gives one). LWS_Tomb loadModAfter is back to TombWardrobeALT
  only. LWST_Check watches HARMONIE_LWS_TombFit + TombBodyCompat: Fit on ->
  "OLDER Tomb body shape is used" (+ the load-after warning, now against
  Fit); Fit off with TombBody on -> "NEWER ... shape is used". Mock test:
  scratchpad test_lwstcheck113.py.
- Trading (`server/.../LWS_Trade.lua`): server sessions, both agree on the
  same revision, the server re-checks and swaps; any offer change unlocks
  both. Sandbox page HARMONIE_LifeWithStyle (TradeEnabled, TradeMaxDistance).

- Car for Crash (SVU3Sandbox) 1.3.0 (owner 2026-12-01: "two windows open
  -- keep only our tab; open the crafting of the car add-ons"; source of
  tsarslib + SVU3 from the owner's cfc_source.zip, NOT in the repo):
  `HARMONIE_SVU3_Window.lua` -- each Upgrades row has Install / Remove
  (`self.rowButtons`, clicks only inside the scroll box). `H.runTuning(
  player, vehicle, row, "install"|"uninstall")` = tsarslib's
  ISVehicleTuning2:onInstallPart steps on ITS per-player window object
  (getPlayerTuningUI): ui.vehicle/character set, getContainers,
  createRecipeItemFor(ATA2TuningTable[car].parts[part], part, info, model,
  action), IsRecipeValid (refused -> halo line: recipe / skill / missing
  items via getAvailableItemsType / ri.error; IGUI_HSVU_Why_*), exit the
  seat, getAllRequiredItems -> ISInventoryTransferAction, equipRequiredItems,
  ISPathFindAction:pathToVehicleArea(ri.area or part area),
  ISInstallTuningVehiclePart / ISUninstallTuningVehiclePart:new(player,
  part, ri.time, ri.modelName); then our window closes. H.tick (every tick
  now): tsarslib's window visible + Options > Mods "Use only this window"
  (onlyOurs, default ON) -> ui:setVisible(false) and H.open(player,
  vehicle). Texts IGUI_HSVU_Btn_* / Why_* / Queued_*, UI_options_HARMONIE_
  HSVU_only; UpgradesHint, Next_upgrades, Guide_Window_Body,
  Guide_Materials_Body rewritten (no longer "install in the Modifications
  window"). Mock test: scratchpad test_cfc130.py.
- LWS_Tomb 1.1.4 (owner 2026-12-02: "cancel the TombFit mod"): the optional
  HARMONIE_LWS_TombFit (Tomb's older body FBX, 1.1.3) is DELETED from the
  repo and its Workshop staging folder; it never fixed the clipping (owner
  test 2026-12-01: old body active, Trenchcoat still clipped). LWST_Check
  no longer watches it (still TombBodyCompat). Clipping is still open: Tomb's
  42.20 clothingItems have no <m_Masks> either, its BodyLocations Lua hides
  only base:jersey -- next suspect TombBodyCompat (off on the server).
- LWS 1.4.0 (owner 2026-12-05, for the Frockin add-on): slot "legs"
  (Legwear / ถุงเท้ายาว / ถุงน่อง, hides base:socks) -- 20 slots with pet.
  PAIR pieces: gen_lws.py PAIR_SLOTS = legs, wrist get lws:<slot>_pair and
  lws:<slot>_pair_over (registries.lua; LWS_BodyLocations makes them, no
  hide rules; LWS_Data slot `pair = true`). A piece with `pair = true` wears
  a second item "<id>_Pair[_Over]" (LWS.pairType(id, show), nil when not a
  pair / the slot has none); LWS.Server.ensure wants both, same colour.
  LWS.parseType returns id, over, pair. `LWS.addHides(slot, {"ns:name"},
  source)` (LWS_BodyLocations): add-on hide rules for ANOTHER mod's body
  locations, applied now and again at OnGameBoot / OnGameStart /
  OnServerStarted -- Frockin Backstage! calls BodyLocations.reset() and
  copies only rules between locations already in the group (ours survive
  it whichever runs first; its own FcknSpldr:* locations exist only after
  it ran). Window: legs box on the doll's left under bottom.
- Add-on HARMONIE_LWS_Frockin 1.0.0 (`mods/HARMONIE_LWS_Frockin`, owner
  2026-12-05, the author GanydeBielovzki GAVE PERMISSION; require
  HARMONIE_LifeWithStyle, "GanydeBielovzki's Frockin Backstage!",
  "GanydeBielovzki's Frockin Splendor! Vol.6"; loadModAfter Vol.6). ONE
  add-on for every Frockin volume (owner: "รวมทุกเล่ม"):
  `tools/gen_lws_frockin.py "<Vol.6>/42/media" [more volumes' media]` writes
  scripts/HARMONIE_LWS_frockin_items.txt, LWSF_Data.lua, ItemName EN/TH,
  FROCKIN_PIECES.txt (bot list), poster / icon / Workshop preview. Vol.6:
  495 pieces "Frk_<Type>" (2863 colours), 525 item types, 16 outfits.
  Owner choices: EVERY look is its own piece (same DisplayName -> the look in
  brackets from ClothingItemExtraOption via frockin_names_th.py LOOK, e.g.
  Frockin's option "Open" means THIS item is closed; duplicates -> "Style N");
  a LEFT + RIGHT pair (<a>_L<b> + <a>_R<b>: tube socks, arm warmers, arm
  guards -- 20) is ONE pair piece named without _L (main item = L's
  ClothingItem, _Pair = R's; LWSF entry src = L, src2 = R, both in
  PIECE_BY_SRC). Thai names: tools/frockin_names_th.py TH (346 names) -- the
  generator refuses a name without Thai, a body location without a slot
  (SLOT_OF), and a Frockin type that is ALSO a vanilla item
  (_VanillaReference_B42/items_index.txt -- Frockin's items are module Base,
  NoDrop would strip vanilla loot). Frockin's items are module Base; their
  boxes / suit bags (Bag_*, *Box_V6) are NOT pieces. LWSF_NoDrop: loot rows
  named "Base.X" or bare "X" removed on OnPostDistributionMerge, a Frockin
  box's own loot table (Distributions[1].Bag_...) removed, FrknSpldr*
  outfits (LWSF.OUTFITS from clothing.xml) out of ZombiesZoneDefinition and
  every UnderwearDefinition combo naming a Frockin item removed at
  OnGameBoot / OnServerStarted, a dying zombie loses Frockin items.
  LWSF_Hides: lws:outer / top / waist / legs also hide FcknSpldr:JacketShort,
  JacketOpen, BathRobeCoat, SweaterShort, SweaterHatShort, Belt_Low,
  LeftLeg, RightLeg. LWSF_Convert (server / SP, every 10 s): a carried real
  Frockin clothing item -> its piece (colour kept); left + right -> ONE
  piece, a lone side -> the whole pair piece; boxes left alone. It also
  takes the WORLD GUARD twin away from Frk_ items (twinOf -> false and
  G.twin entries false after G.build): the twin would be the real Frockin
  item, which Convert would turn into a free piece. Our server folder
  "HARMONIELWSFrockin" sorts BEFORE "HARMONIELifeWithStyle", so it requires
  LWS_WorldGuard itself. LWSF_Check = LWST_Check for the Frockin mods
  (tag [HARMONIE_LWSF][Check], IGUI_LWSF_*). Staging "Workshop/HARMONIE -
  LWS Frockin" (no id= yet). The extracted Frockin mods are NOT in the repo.
- LWS 1.5.0 (owner 2026-12-05): admin INDEX tab ("สารบัญ", tab id "index",
  after "admin", only when LWS.isAdmin) -- `client/.../LWS_Index.lua`
  (requires LWS_Window; LWS_Window exports its drawing helpers as `H.U`,
  dispatches `idx:` buttons to Win:onIndexButton and rows with `idxKey` to
  Win:onIndexRow). One row per catalog piece, pet and gacha item: id, name,
  slot / category, colours, source (`c.from`, set by LWS.addPieces from its
  source argument; "HARMONIE_" cut; base = LifeWithStyle, horses HorseMod)
  and a CHECK (H.indexBuild, again only on "Check again"): item scripts of
  carrier / _Over / _Pair / _Pair_Over, c.src / c.src2 items (source mod
  on), icon, ClothingItem asset when the script has getClothingItemAsset
  (ignored if NO piece has one -- the game cannot say), horses need Horse
  Mod; each PROBLEM logged with why. Filters kind / check / source / slot
  (a stepper) + search; click ticks, Shift+click a range. Print = TSV to
  the console (LWS.log "Index") and Zomboid/Lua/HARMONIE_LWS_Index.txt,
  last column the Discord inbox target (piece Id#n / pet / gacha). Copy ids
  (Clipboard.setClipboard when it exists). Give = AdminGrant { owner,
  pieces = {{p, tex}} } in batches of 200 (server S.GRANT_MAX; the old
  { piece } still works, message IGUI_LWS_Msg_GotMany for several) +
  AdminGachaGrant per gacha item, to the Give tab's owner or yourself.
  Try on = AdminTry { pieces } (one per slot): server o.try[slot] = { p,
  tex, untilMs } for S.TRY_MS 10 real min, worn by ensure IN PLACE of that
  slot's own piece, never in o.items; ends on time, AdminTryClear, death,
  or the player no longer admin (all logged); State carries try (seconds
  left). Colour chip = the colour for Try / Give / Print (a piece with fewer
  colours uses its first). Mock tests: scratchpad test/idx.py (window +
  index render, clicks, print, give batches), test/srv.py (AdminTry /
  Clear / time up / not admin / grant many).
- LWS 1.5.1 (owner 2026-12-05: a button in the VANILLA clothing tab that
  opens our Dress up tab): `client/.../LWS_CharWindowButton.lua`, call-
  through wrap of ISCharacterInfoWindow.createChildren (like the hub tab).
  After vanilla builds, scans self.panel.viewList ({name, view}) for the
  view whose metatable is ISClothingInsPanel (or Type == that), adds ONE
  ISButton (IGUI_LWS_OpenDress + _Tip, tab_dress.png icon) at its
  bottom-right (its top has vanilla's view buttons / toggleAdvBtn); the
  view's prerender is wrapped to keep it in the corner as the view resizes.
  ISButton calls onclick(target, button) -> CW.onClick(_, btn) ->
  LWSWindow.open(getSpecificPlayer(btn.lwsPlayerNum), "dress"). Logs once
  the window's tab names=Types and whether the button went in. Do not
  require XpSystem/ISUI/ISClothingInsPanel (no mod does; checked at run
  time). Mock test: scratchpad test/cw.py. Not seen in game yet.
- LWS 1.5.2 (owner 2026-12-05):
  * "The same piece again = a number, not a new box": the wardrobe still
    keeps one entry per piece (uid -- wear / colour / trade / pets use it);
    the lists group the same piece + colour into one tile { uid, p, tex, n,
    uids } with an "xN" badge (C.groupPieces(list, skip, worn, avoidWorn),
    C.groupedFor(slot) cached for the current C.state table only -- no weak
    tables). Dress / collection: the tile's uid is the worn copy; trade "my
    pieces" and the admin owner view offer / revoke a NOT-worn copy first.
    Tile badge moves top-left when the tile has a remove X.
  * No "You got ..." halo line on admin gives (AdminGrant, AdminGachaGrant);
    IGUI_LWS_Msg_GotMany removed. Discord deliveries still say it.
  * Server AdminClear { owner } (admin only): o.items / worn / try emptied
    (pets too; gacha counts kept), State to the owner, AdminData back,
    logged with the count. Client C.askClear (ISModalDialog Yes/No): debug
    right-click "remove every fashion piece of <name>" and the admin flask
    test ClearMine (every tab).
  * Give-all done on the SERVER (owner: "give what I do not have, all of
    it, also pieces added later -- it seems to miss some"): the client used
    to send one AdminGrant per catalog piece (~700, each answered with the
    whole wardrobe + admin list). Now AdminGrantAll { owner }: the server
    walks its own LWS.CATALOG and gives one of each piece the owner has in
    no colour (skips: no item script, horse pets while Horse Mod is off;
    counts logged), one State + one AdminData. AdminGachaGrantAll { owner,
    n, missing } likewise for gacha (flask "one of every item you do not
    have" = missing, "five of every" = +5 each). Debug "give ... every
    fashion piece they do not have" and the flask "Set" send AdminGrantAll.
  * Dress tab: search box "dress" + chips dk:all / colours / worn; a
    multi-colour piece's tile says "N colours", its tip "colour n of N -
    right-click: next colour"; right-click a wardrobe tile = SetTex next
    colour of that copy (worn or not). The < colour > buttons stay.
    Smaller tiles H.DRESS_TILE 88 x 102 (was 116 x 128) and the slot card at
    most H.DRESS_SLOTS_SHARE 0.36 of the width with H.DRESS_CELL_W 150 name
    cells (was half / 196). Texts from tools/texts_lws.py (IGUI_LWS_NColours,
    ColColours, ColourTip, ClearAsk, Debug_ClearAll, Test_ClearMine).
  Mock tests: scratchpad test_lws152.py (real server file),
  test_lwsdress152.py (renders the dress tab). test_lwstcheck113 fails on
  main too.
- LWS 1.5.3 (owner 2026-12-05 screenshot: "no Dress up button yet" -- the
  server runs Inventory Tetris, whose EquipmentUI side panel replaces the
  vanilla clothing view): LWS_CharWindowButton.lua CW.hookTetris (OnGameBoot +
  OnGameStart, once; only with mod id INVENTORY_TETRIS) wraps
  require("EquipmentUI/UI/EquipmentPanel").createChildren (pcall'd) and
  adds one ISButton to the panel's top bar (title at x 24, pop-out at
  width - 20, pin / collapse at width - 42 only when popped out -- read
  from Tetris' source, owner's zip, not in the repo): right-aligned before
  those, "Dress up" (IGUI_LWS_DressShort) when the title leaves room, else
  the tab_dress icon; placed every frame by a per-instance prerender wrap;
  click = LWSWindow.open(player, "dress"). Panels made before the hook
  (getPlayerInventory(i).equipmentUiPanel) get it too. Mock test: scratchpad
  test_lwstetrisbtn153.py.
- LWS 1.5.4 horses (owner 2026-12-09: "put the mod's riding in our
  right-click, in Thai; horse food like dogs and cats, but it decides
  whether it can be ridden"; picked "faster while ridden"):
  * LWS_HorseClient: HC.addRideOptions(sub, player, animal, tip) adds
    "ขี่ม้า" / "ลงจากม้า" (IGUI_LWS_HorseRide / HorseDismount) to MY horse's
    pet menu -> Horse Mod's Mounting.mountHorse / dismountHorse(player, horse,
    MountingUtility.getNearestMountPosition) -- greyed with why (no room
    IGUI_LWS_HorseNoSpot, starving, Horse Mod reasons mapped by HC.WHY to
    IGUI_LWS_HorseWhy_*). HC.dropModOptions(context) removes Horse Mod's own
    Mount / Dismount options (onSelect == Mounting.mountHorse / dismountHorse,
    param1 a pet animal) -- called after our pet menu is built (animal
    handler + the ground menu, which runs after the animal handlers); with
    the pet right-click off they stay.
  * Hunger: the canMountHorse wrapper also refuses MY starving horse
    (C.pet.hungerOn and hunger <= 0 -> "IGUI_LWS_HorseHungry") on every
    mount path (menus, radial, interact key); HC.tick (OnTick, every
    HC.CHECK_MS 2 s) makes the rider get off a horse that starves under them
    (IGUI_LWS_Msg_HorseStarvedOff, retried when there is no room). Server
    P.hungerTick: a ridden horse (LWS.Horses.ridden) goes full -> empty in
    LifeWithStyle.HorseRiddenHours (24 game h; 1.5.4's first try, a
    HorseRiddenHunger multiplier, is gone); an idle grown horse uses
    PetHungerHours like dogs / cats. Horses eat FRUIT only (FoodType Fruits /
    Berry, LWS.isFruit; not rotten / poisoned): LWS.horseFoodValue = grown
    HorseFruitFood 5 percent, foal FoalFruitFood 10 percent a fruit
    (LWS.petFoodFor picks it for horse kinds; other pets keep
    LWS.petFoodValue). Empty list -> IGUI_LWS_Msg_HorseNoFruit; the feed
    tooltip says the percent (IGUI_LWS_HorseFoodInfo).
  * Foals (owner, same day: "a foal can't be ridden, its food drops with
    time; it grows after 10 game days out; tell me when it is ready; same
    breed"): FoalHungerHours (24) by time; P.growTick (called in hungerTick
    before the PetHunger switch) adds out time to d.outH; at FoalGrowDays x
    24 (10 days) it says IGUI_LWS_Msg_FoalReady ONCE (d.growTold). The pet
    menu then shows "โตเป็นม้า" (IGUI_LWS_FoalGrow) -> C.petGrow -> server
    "PetGrow": still a foal, outH >= need, the entry's piece becomes
    LWS.adultOf(foal) (catalog horse of the SAME pet.breed), despawn +
    sync + sendState, IGUI_LWS_Msg_FoalGrew; before that a greyed
    IGUI_LWS_FoalGrowing (%1 days of %2). stateFor sends kind, growH,
    growNeed.
  * Gear: Horse Mod's Gear menu hung under the vanilla animal submenu, which
    our pet menu replaces -> pet horses had none. HC.addGearOptions calls
    AttachmentsClient.populateHorseContextMenu(player, horse, OUR sub,
    Attachments.getAvailableGear(player)) (not for foals). Nothing copied
    from Horse Mod.
  * Riding speed (Horse Mod RidingMovement, speed x GameTime:getTimeDelta()
    real seconds, tiles): walk 1.6, trot 4, gallop 8.5 (x sandbox WalkSpeed /
    GallopSpeed; gallop falls to 0.35 x below half stamina, RUN -2 stamina a
    second) -> per real hour ~5,800 / 14,400 / 30,600 tiles (~12,600 gallop
    + trot mixed); a car at 60 km/h ~ 60,000 (1 tile ~ 1 m).
  * Horse Mod's own ContextMenu_Horse_* keys got Thai in
    HARMONIE_TooManyModThaiTranslate (1.0.1) -- its radial menu too.
  Mock test: scratchpad test_horse154.py (server hunger x10 / x2 / cat x1,
  client refuse / allow / not yours, Ride / Get off calls, greyed reasons,
  option removal, auto get-off every 2 s, pet right-click switch).
  LWS 1.5.5 (owner 2026-12-09): riding uses 1 percent of the food every
  10 game minutes -- sandbox LifeWithStyle.HorseRiddenPer10Min (double
  0.1..100, default 1 = full to empty in ~16.7 game h; P.riddenPer10 /
  P.riddenHours); HorseRiddenHours (1.5.4) is gone. Mock test: scratchpad
  test_horse155.py.
  PETS TAB (1.5.5, owner: "a Pets tab next to Dress to look after the pets,
  cute; actions and the stats of the pet out"): `client/
  HARMONIELifeWithStyle/LWS_PetTab.lua` (Win:renderPets / onPetButton /
  onPetTile; Win:tabs puts "pets" right after "dress" when renderPets
  exists; render / onButton ("pt:" ids) / onTile ("petList") dispatch in
  LWS_Window). Left: my pet pieces (C.groupedFor("pet")), click = bring out
  (wearPiece) / put away. Right: portrait (pink square + heart), name,
  kind (IGUI_LWS_PetsKind_*), what it does (following / staying / coming /
  ridden), bars: food (+ "about N game h until empty" from the same sandbox
  rule as the server) and, for a foal, growing up (growH / growNeed);
  round picture buttons (Win:petButton, media/textures/HARMONIE_LWS/
  pet_<action>.png + tab_pets.png from tools/gen_lws_art.py pets_art):
  follow, stay, come, speak, stroke (PM.pet), feed (best food), ride / get
  off (horse, Horse Mod's Mounting with the same canMountHorse / position
  checks, greyed with the reason), grow up (foal, greyed before
  FoalGrowDays), put away; the carried food for it as buttons (PetFeed of
  that type). Feed / stroke call the pet over first (PM.comeThen). The pet
  menu's "open" goes to the Pets tab. Texts IGUI_LWS_Pets* / Tab_pets /
  Next_pets (texts_lws.py). The hub's "open a tab" list (static, in
  HARMONIE_Hub.lua) does NOT list it yet -- a hub change touches every mod.
  Mock test: scratchpad test_pettab155.py.
  Death (owner 2026-12-08: "fashion after death stays in the bag and is not
  on the body"): the first wear after a respawn could miss and nothing tried
  again (the server sweep only sends Dress when it makes / deletes an item).
  LWS_Client C.selfHeal every C.HEAL_MS (5 s, on the existing 500 ms tick,
  only when nothing is pending): a fashion item in my inventory with
  LWS_owner == my key that is not worn gets worn (+ plainClothes / applyTex,
  resetModelNextFrame, logged); no-mark (world) and other owners' items are
  left to the sweep; never while dead. C.onDeath (OnPlayerDeath, local
  player): pending dress cleared, fashion items taken off the body (the
  server deletes them). Mock test: scratchpad test_lwsheal153.py.
  LWS 1.5.7 (owner's console 2026-12-11): 16 exceptions at every login --
  "Registry.getLocation(Object) is null" in ItemBodyLocation.toString from
  LWS.swapBagLooks (tostring of a worn bag's location) run at OnGameStart,
  while the body locations are being made again (LWS.remakeHides). The
  bag-look swap no longer runs at OnGameStart: the first one waits
  LWS.BAG_SWAP_DELAY_MS (5 s) after it, then every 2 s as before;
  OnClothingUpdated swaps only after that first one (LWS.bagSwapReady).
  Mock test: scratchpad test_lws157.py.
  LWS 1.5.6 (owner 2026-12-10, four points):
  * "The worn bag is not hidden even in fashion": every hide rule was made
    ONCE at load (slot hides, bag locations; add-on rules 3 times) -- a mod
    loading later that rebuilds the Human group loses them for the whole
    game. LWS_BodyLocations: LWS.setupBodyLocations = setup;
    LWS.remakeHides(why) re-runs setup + applyExtraHides + every LWS.BAG_HIDDEN
    rule at OnGameBoot / OnGameStart / OnServerStarted / OnInitWorld; on a
    player's game LWS.checkHides (every 15 s) asks the group's isHideModel
    (lws:back, base:back) -- false = "hide rules were LOST", all made again +
    resetModelNextFrame; no isHideModel / it errors -> LWS.HIDE_CHECK.broken,
    logged once, check off. A real bag (InventoryContainer) worn under a
    fashion back / waist piece is logged once per location with "hidden by
    rule: yes / NO / the game can not say" -- read that line in the console
    before guessing again. NOT proven in game that a lost rule was the cause
    (the owner's console of 12-03 showed the rules made at load). The _over
    twin (window "show my real clothes") still hides nothing on purpose.
    SECOND PASS, same day (owner: "hiding clothes works -- only the bags do
    not"): the hide rules evidently never reach a worn BAG (attached model).
    LWS.swapBagLooks(chr) (every game but a dedicated server; OnClothingUpdated,
    OnGameStart, every 2 s for the characters it sees; no packet): a worn
    InventoryContainer whose location a worn fashion piece's slot hides
    (LWS.bagSlotOf: the slots' base hides, LWS.BAG_HIDDEN, else bagSlotFor --
    holster / sheath / strap never) gets ItemVisual:setItemType(LWS.BAG_PROXY
    = "HARMONIE_LWSG.GuardianProtectionProxy", clothing item LWSG_GuardianProxy
    has no model); the fashion piece off / the bag taken off (my inventory, not
    worn) -> setItemType(item:getFullType()) back; resetModelNextFrame on a
    change; logged once per bag type + slot. Only the LOOK changes (same item,
    contents, capacity). RISK: if a client's clothing sync ever carries the
    proxy look to the server it can be saved there -- LWS puts it back at the
    next check; with LWS REMOVED such a bag would stay invisible. UNVERIFIED in
    game. Vanilla petting (owner asked, same day): IsoPlayer.petAnimal (javap)
    -- once per game hour (lastAnimalPet, calendar 3,600,000 ms), SP / server
    only: stress -0.15..0.35, unhappiness / pain / boredom -15..35 each, then
    SyncPlayerStats; the animal side is in classes we do not have.
  * Horse gear from OUR pet menu (owner, same day: "horse items go on from
    the pet right-click instead of the mod's menu, and must really work; the
    saddlebags hold very little -- the server runs Tetris; food 0 = no
    stroking; does stroking give XP?"):
    - HC.addGearOptions(sub, player, animal, tip) no longer hangs Horse
      Mod's "Horse Gear" sub-menu: one line per carried kind x slot
      "IGUI_LWS_HorseGearOn" (%1 item, %2 Horse Mod's ContextMenu_Horse_Slot_*
      text) and per piece on the horse "IGUI_LWS_HorseGearOff" -> Horse Mod's
      AttachmentsClient.equipAccessory / unequipAccessory (its own timed
      actions + server attachment / saddlebag container = the gear is real).
      Greyed: canChangeAttachments reason, no mount spot, rider +
      canEquipWithRider, verifyRequirements (IGUI_LWS_HorseGearNeedsFirst +
      slot names), findDependentAttachments on take-off
      (IGUI_LWS_HorseGearNeeded); a filled slot says it replaces
      (IGUI_LWS_HorseGearReplace); nothing at all -> greyed
      IGUI_LWS_HorseGearNone. Each line first sends PetHold { id, ms =
      HC.GEAR_HOLD_MS 30000 } (server P.PET_HOLD_MAX_MS caps it): Horse Mod's
      HorseEquipGear:complete refuses silently when the horse is > ~1.2 tiles
      off at the end, and a following pet walked away. Ride sends it too
      (HC.hold). test_horse155's "gear menu inside our pet sub-menu" check now
      fails on purpose.
    - `shared/HARMONIELifeWithStyle/LWS_HorseBags.lua` (LWS.HorseBags):
      every script "HorseMod.HorseSaddlebags*" (22 bags + the hidden world
      container HorseSaddlebagsContainer, which must stay equal -- Horse Mod
      checks) gets DoParam "Capacity = N", N = sandbox
      LifeWithStyle.HorseBagCapacity (4, 1..40), at load / OnGameBoot /
      OnInitWorld / OnGameStart / OnServerStarted (again only when N
      changed). Tetris (client): TetrisContainerData.registerContainerDefinitions
      { ["<container type>_<N>"] = { gridDefinitions = {{ size = {w, h},
      position = {0, 0} }} } }, w = ceil(sqrt N), h = ceil(N / w) (4 = 2x2);
      container type read from instanceItem(...):getInventory():getType(),
      else the short type. The def shape is the one TWA copies from Tetris'
      hand-made defs -- UNVERIFIED that a def with only gridDefinitions is
      enough (logged "registered" / "FAILED").
    - No stroking a starving pet: PM.starving() (pet out, hungerOn, hunger
      <= 0) greys "Stroke" in the pet menu and the Pets tab
      (IGUI_LWS_PetHungryNoStroke) and PM.pet refuses (C.say, nothing sent).
    - XP: IsoPlayer.petAnimal gives none (stats only). Vanilla's Lua
      ISPetAnimal is not in the repo -- not checked.
  * Stroking moodle (owner, same day: "the stroking buff as a moodle -- when
    can I stroke again, what did it give"): our dog / cat stroke
    (ISLWSPetAnimal) never called the game's reward, so it gave NOTHING.
    Server P.petBuff(player, rec), from every PetPet (SP / server): reads
    CharacterStat STRESS (x100) / UNHAPPINESS / PAIN / BOREDOM, calls
    player:petAnimal() (the game's own 1-game-hour limit decides), reads
    again; a gain > 0.05 = counted (P.petBuffAt[owner key] = world hour, Lua
    memory, lost on a restart); sends "PetBuff" { got, gains, left = game h
    until the next counts } (logged). Client C.petBuff { got, gains,
    untilH }. `client/HARMONIELifeWithStyle/LWS_PetMoodle.lua` (LWS.PetMoodle,
    SOFT MoodleFramework like HTS): moodle LWSPetJoy, good level 1 (0.65)
    while untilH is ahead -- IGUI_LWS_PetBuffGot (%1..%4) or PetBuffNone,
    PetBuffNext (%1 game min, %2 real min from getMinutesPerDay), PetBuffHow;
    0.5 = hidden when the hour is up. Icon tools/gen_lws_art.py
    moodle_petjoy (needs python3.12 here: 3.11's Pillow is broken) ->
    media/ui/LWSPetJoy.png + Moodles/128. Horses also go through the vanilla
    action; the Java limit makes a second reward impossible.
  * "The horse will not let me ride when a zombie is near": Horse Mod's
    canMountHorse has NO zombie rule; the horse RAN -- our pet fear (P.fearTick,
    FLEE_DIST 12) and the game's own flee (Horse Mod sets fleeZombies = true
    in its animal definitions) -- so Horse Mod said IsRunning and its
    PathfindToMountPoint waits while the animal moves. Now P.horseCalm: a
    grown horse pet is not scared while its owner is within sandbox
    LifeWithStyle.HorseCalmNearOwner tiles (10, 0..30, 0 = scared like
    other pets); a running one stops (P.stop, logged "waits to be ridden").
    Foals / dogs / cats unchanged. LWS_Horses H.noFlee sets fleeZombies =
    false on stallion / mare / filly at load, boot and world (all horses
    are pets; the pets' own fear decides). UNVERIFIED when the game reads
    the definitions (boot is before the world starts).
  * "A horse needs a saddle first": Horse Mod allows bareback. The client
    canMountHorse wrapper refuses MY horse with no saddle (Horse Mod
    Attachments.getSaddle; missing API / error -> allowed, logged) with
    IGUI_LWS_HorseNoSaddle (names Horse Mod's "Horse Gear" menu); sandbox
    LifeWithStyle.HorseNeedSaddle (true). Every mount path goes through it.
  * "What horse items are there": answered in chat from Horse Mod's scripts
    (read from the public repo PZ-HorseTeam/HorseMod in the scratchpad, NOT
    copied): 23 saddles (HorseSaddle_*: Crude, Western, colours, leather of
    each horse coat), 22 saddlebags (HorseSaddlebags_*, a container), 4 reins
    (HorseReins_Crude / Brown / Black / White), magazine Magazine_SaddleUp
    (teaches the HorseSaddle / HorseSaddlebags / HorseReins recipes,
    NeedToBeLearn), horse leathers / foal leathers, Horse_Steak / Horse_Loin,
    Horse_Hoof -> horse glue (pot) -> wood glue, CricketHorse plushie;
    loot in HorseItemsDistributions (farm, barn, pet supply, camping, wild
    west store ...).
  Mock test: scratchpad test_lws156.py (test_lwsbag122's mock Events keeps
  one handler per event, so two of its checks now fail -- not a bug).
- Car for Crash 1.3.0, also (owner 2026-12-02: "the car shown must show
  every value"): This car > stats card is a scroll list -- the 4 tier stats
  (bars) then `H.allStats(vehicle)` (H.ALL_STATS: key, live BaseVehicle
  getter, script getter; pcall'd, a missing getter skipped -- getter names
  beyond getMass / getEnginePower / getEngineQuality / getEngineLoudness /
  getMaxSpeed / getGearRatioCount are UNVERIFIED). Live differs from base ->
  green with "(base N)" (SVU3 air scoops / snorkels raise engine power,
  loudness x2.75). Gas tank / trunk = GasTank / TruckBed container
  capacity, engine condition. Texts IGUI_HSVU_AllStats / AllBase / All_*.
- Car for Crash 2.0.0 (owner 2026-12-02, the big redesign: "crafting is no
  longer just a look -- it is the tier to craft"). SVU3 upgrades are CRAFTED
  KITS (module HARMONIE_CFC, 53 items, `tools/gen_cfc_items.py` writes
  scripts/HARMONIE_CFC_items.txt + ItemName / Tooltip EN/TH). Data:
  `shared/HARMONIECFC/HCFC_Data.lua` (HCFC): groups armor / bullbar /
  engine / chain / rack / rackLight / decor (groupOfPart by part id),
  model -> tier maps (ARMOR Light I, Heavy II, Reinforced III, LightSpiked
  IV, HeavySpiked V; BULLBAR Small, Medium, Large+Truck III, LargeSpiked +
  Plow + PlowRusted IV, PlowSpiked V; ENGINE Small + SmallRound I, Medium,
  Large, LargeRound IV, Piped V, snorkel V; Rusted = same tier; Scoop hoods
  strip the suffix), stats WEAR 7..3, POWER 100/150/200/350/500 (snorkel
  +100), CAPACITY 10/15/20/35/50. Kit ids <Base>_T<n>[_Rusted] /
  Decor_<Piece>[_Rusted] (parseKit, kitForModel, kitFits). RECIPES: one
  per kit (rustable -> uncoated craft gives the _Rusted twin), mats one of
  each (owner lists G1-G3; G4 chain HeavyChainLink + SteelPiece + NutsBolts -- the
  chain is SVU3's wheel-chain item since 2.1.1,
  G5 rack SteelBar + Half + Piece + Screws (+ ElectricWire + LightBulb),
  decor pieces each their own -- Claude's choice), JOBS weld (MetalWelding =
  tier, BlowTorch uses = tier + WeldingMask), engine (Mechanics = tier,
  Wrench + Ratchet), bend (Mechanics = tier, a hammer + PipeWrench), coat
  (Glassmaking 2, Paintbrush), circuit (Electricity 2, a screwdriver).
  Ores tier III/IV/V Elunium / Oridecon / Bradium x sandbox CraftElunium /
  CraftOridecon / CraftBradium (20, 0 = none), only when TWA's item script
  exists (twaOn). craftRows -> rows + allOk.
  `HCFC_Tuning.lua` HCFC.applyTuning, called at the end of SkillCap's
  applyTiers (same events): our models get install.skills = {}, install.use =
  the kit, uninstall.result = {}, protectionHealthDelta / powerIncrease /
  containerCapacity by tier, __hcfc. `HCFC_Install.lua`: nearbyVehicles
  (getCell():getVehicles(), LIST_RADIUS 8), installChoices, checkInstall
  (REACH 4, empty part, kit fits, wrench, requireInstalled /
  requireUninstalled), checkUninstall (container empty, no other part
  requireInstalled it), doInstall = remove kit + tsarslib
  ATA2Commands.installTuning (server global) + chain hd / rack capacity
  (item:setMaxCapacity + container setCapacity -- UNVERIFIED in game; Tetris
  computes the grid from capacity), doUninstall = ATA2Commands.uninstallTuning
  + kit back at condition >= RETURN_AT 75, doCraft (re-check, take mats /
  ores / torch uses, give kit, XP 10 x level per job). Timed actions
  `shared/TimedActions/HCFC_Actions.lua`: HCFC_CraftAction(char, recipeId,
  coat) and HCFC_TuneAction(char, vehicleId, partId, model, kitType, mode),
  complete() = the do* functions (server in MP). Minigames
  `client/HARMONIECFC/HCFC_Minigame.lua` (HCFCGame.play): kinds timing /
  hold / sequence / follow / scrub / whack / drag / match, each job 3-4
  stages with its tool (G.stagesFor), harder by tier, 3 misses in a stage =
  failed (nothing taken). Window: H.TABS craft / install / vehicle / guide
  (icons tab_craft.png new, tab_install = old tab_upgrades), upgrades and
  tiers tabs + H.runTuning REMOVED; `client/HARMONIESVU3PartWear/
  HARMONIE_SVU3_WindowCFC.lua`: renderCraft (group / tier chips, search box =
  the window's only child, list + detail with coat tick and Craft),
  renderInstall (car chips, slot list, detail with Remove / one Install per
  carried kit -> pathToVehicleArea + HCFC_TuneAction), hits in self.cfcHits
  (mouseCFC). tsarslib's window opening -> hidden, ours on Install with that
  car. Window helpers exported as HSVU.UI / HSVU.modelName. Texts
  IGUI_HCFC_* + IGUI_HSVU_Tab_craft / install, Next_*, guide chapters
  Craft / Jobs / Install / Stats (Window / Admin rewritten). Admin tests tabs
  craft / install. Vehicle tiers (SkillCap) now only rank cars for the This
  car tab. Mock tests: scratchpad test_cfc200.py (tuning, kits, craft,
  install, remove, texts) and test_cfcui200.py (window tabs render + clicks,
  every minigame kind, craft queued after the games).
- Car for Crash 2.0.1 (a player's console 2026-12-03: in-game error counter
  at 1000; the owner's console the same two): (1) `HCFC.nearbyVehicles`
  called `getCell():getVehicles():get(i)` -- that list has no get() in the
  game -> "Object tried to call nil" on every window refresh (open, tab
  click, the hub's open-a-tab). Now it reads the squares within LIST_RADIUS
  around the player on the player's z (`cell:getGridSquare` +
  `sq:getVehicleContainer`, each car once; 289 squares per refresh -- the
  list refreshes by button / open only). (2) This car > every stat: one
  VehicleScript getter of H.ALL_STATS needs an argument ("expected 1
  argument, got 0", logged even in pcall) -- `num` remembers a failed
  getter per kind (vehicle / script) + name and never calls it again;
  logged once "stats: script getX() failed". The next console names the
  getter -- take it out of H.ALL_STATS then. Mock tests: scratchpad
  test_cfc201.py, test_cfcui201.py.
- Car for Crash 2.0.2 (owner 2026-12-04: kits crafted after 2.0 "stay as
  pieces in the bag, Install on the car does not work"; no console yet).
  tsarslib 3.33's `ATA2Commands.installTuning(vehicle, part, model,
  condition)` (scratchpad untrusted_cfc/tsarslib) matches our call, so the
  likely break was before it: (1) `HCFC.dist` measured from the car's
  CENTRE -- a long van / truck / trailer had its rear doors, trunk and bed
  further than REACH (4): Install grey there, and after the walk to the
  part's area the action could fail isValid at once (kit stays). Now from
  the car's BODY: `getScript():getExtents()` + `vehicle:getLocalPos(x, y,
  z, Vector3f)` (the box turns with the car); fallback centre minus half
  the length (logged once). (2) `queueTune` walks only when the car is not
  already within reach (a walk to an unreachable area clears the whole
  queue -- nothing happened, nothing said). (3) Every refusal / result is
  said over the player's head (HaloTextHelper, else Say): the action's
  isValid on the client (once, not past 90% -- in MP the server may have
  done it already), complete() -> `HCFC.tellTune` (server:
  sendServerCommand(player, "HCFC", "Tune", {ok, mode, why, arg, part}),
  handler in HCFC_Actions.lua; SP: shown directly). Logs: "walking to the
  car's X area first" / "within reach -- no walk", "install of P / M
  refused [on the server]: WHY (d tiles from the car's body)", "server:
  install of P done". Texts IGUI_HCFC_TuneDone_install / _uninstall /
  _scrapped, IGUI_HCFC_TuneStopped_install / _uninstall (%1 = part or the
  reason text). If it still fails, those lines name the step. Mock test:
  scratchpad test_cfc202.py (body distance turned / fallback, refusal said
  once, server -> client result, SP refusal, texts).
- Car for Crash 2.0.3 (owner 2026-12-04: "show the message in the tab too --
  with the tab open the text over the head is not seen"): `HCFC.showTune`
  keeps the last text as `HCFC.lastTune = { text, ok, at }`; the Install tab
  draws it in a bar at its top (`Win:tuneBar`, green done / red not done,
  60 s = H.TUNE_BAR_MS, fades over the last 10 s, also with no car near;
  the chips and cards move down under it). No new text keys (the bar shows
  the same text as the head). Mock test: scratchpad test_cfcui203.py.
- Car for Crash 2.0.4 (owner 2026-12-04, screenshot of a Cossette): (1)
  "slots / kits incomplete": SVU3 Vanilla (StandardizedVehicleUpgrades3V
  SVUV_TuningTable.lua) gives each car model its own slots (SmallCar02 =
  SportsCar / CarLuxury: 14 -- front windows, windshields, bullbar, trunk,
  hood, front doors, roof rack, front roof light, chains, scoop, snorkel;
  vans add middle windows / doors, rear doors) and NO game car any
  decoration slot but ATA2RoofLightFront, nor the light-bar rack -- those
  kits only fit other vehicle mods' cars. Every SVU3 part id is in one of
  our groups (checked against the Core template dump). Now
  `HCFC.carsFor(recipe)` counts the ATA2TuningTable car types with a slot
  the kit fits (HCFC.partFitsRecipe: group; decor its DECOR_PART; rack /
  rackLight / chain their one part), cached per table + H.tuningGen (bumped
  by applyTuning); craftRows puts a "cars" row first (job "cars"), a kit
  with 0 is not craftable (doCraft refuses; logged once per kit). (2) The
  three ore costs were already separate sandbox options (CraftElunium /
  Oridecon / Bradium, page HARMONIE_SVU3PartWear). (3) H.CAPACITY 20 / 40 /
  60 / 80 / 130. A rack fitted before: the Install tab (slotRows) asks once a
  session per car part (HCFC.requestRackFix -> "HCFC"/"RackFix" {v, part};
  SP direct) when its container is below its tier's; the server
  (H.fixRack: within LIST_RADIUS + 1, hcfcTier set) runs applyKitTier.
  (4) Engine power is in game units: the game shows getEnginePower() / 10 as
  hp (SVU3's sandbox hp x 10), so POWER 100..500 = +10..+50 hp; the craft
  text (IGUI_HCFC_Stat_power) and the guide now say hp (HCFC.hp). SVU3's
  InstallComplete adds model.powerIncrease when engineUpgrade (tuning2.
  powerIncrease); doInstall checks after the install (checkEngine): if that
  did not happen it does the same (oldPower / powerIncrease / hasAirScoop,
  setEngineFeature, transmitEngine) and logs either way "engine power A ->
  B (+N hp)". Mock test: scratchpad test_cfc204.py (test_cfc200 rack IV = 80).
- Car for Crash 2.0.5 (owner 2026-12-05, after asking what SVU3 gives --
  its defaults are flat hp: Small 10, Medium 20, Large 35, Piped 50, Snorkel
  15 -- and turning down a percentage): engine kits stay flat, H.POWER =
  100 / 150 / 200 / 300 / 500 = +10 / +15 / +20 / +30 / +50 hp (tier IV was
  +35); snorkel +10 hp unchanged. Guide Stats_Body updated (EN / TH).
  test_cfc200 LargeRound (IV) = 300.
- Car for Crash 2.1.0 (owner 2026-12-05, "Complete Minigame Overhaul": an
  interactive mechanic simulator instead of reflex games). Files, client
  HARMONIECFC/: HCFC_MG_Core (palette incl. colour-blind Okabe-Ito set,
  grades, prefs file Zomboid/Lua/HARMONIE_CFC_Minigame.ini = cb / calm / vol /
  tut_<stage>, texture cache media/ui/HCFC, sounds, complexity / assist,
  path helpers, M.atan2 = math.atan2 or math.atan(y, x) for the mocks),
  HCFC_Minigame (controller HCFCGame: header / stepper / workspace 70% /
  instruments / bottom bar, stage lifecycle enter -> update(dt) / draw /
  panel / down / up / wheel / key / button -> g:stageDone(extra) or
  g:failGame, dispose; errors g:minor(key, cost) / g:major(key) with a
  1.2 s cooldown, MinigameMaxMajorErrors per stage; quality per stage, mean
  = the minigame's; completion screen Continue -> onDone(true, sid, q),
  failed screen Try again (restart, new session) / Close; tutorial overlay
  = ghost cursor along st.demo {t, x, y, down} (normalised), pauses the
  stage; settings popover; pooled sparks; stage buttons are hits "s:<id>"),
  workshops HCFC_MG_Weld / Mech / Form / Elec / Coat (M.JOBS[job](g) ->
  stages, g.jobData shared between a job's stages so later stages show what
  earlier ones really did: the A3 bead samples are A4's defects,
  out-of-sequence torque = B4 leaks, a forced part = vibration, a loose
  clamp = a slip in C2, loose screws / a corroded terminal = D4's fault,
  the E2 thickness map = E3's thin spots / runs). No circle or rotation
  primitive in the UI: circles are disc / ring / glow PNGs tinted, turning
  heads are pre-rendered frames (bolt_00..11 every 5 deg, screw_0..5 every
  30 deg), lines are runs of small rects (G:Line). Assets are ours:
  tools/gen_cfc_minigame_art.py (Pillow, 46 PNGs) and tools/gen_cfc_sounds.py
  (numpy, 21 sounds x 4 levels, HARMONIE_CFC_Sounds.txt module Base category
  UI, lengths in HCFC_MG_SoundLengths.lua); a working sound is a short grain
  replayed by M.keep while the mouse is held, so it stops with the release.
  Tier = complexity, never speed: M.complexity = (tier - 1) x
  MinigameDifficulty; circuit / coat are 0 unless MinigameScaleFlatJobs.
  Skill assistance M.assist = MinigameSkillAssist percent x (level - need +
  1) / 5 (wider bands, guide markers). Integrity (shared HCFC_Session.lua):
  GameStart / GameEnd client commands (module "HCFC") open and pass a
  session on the server; HCFC_CraftAction carries the sid; doCraft calls
  sessionCheck (passed, same recipe + coat, not used, >= 4 s per job) and
  sessionUse after giving; refusals are told back ("HCFC"/"Craft" ->
  IGUI_HCFC_Session_<why>). MinigameEnabled off -> sid "off" accepted;
  MinigameQuickCraft + admin (SP = admin) -> "quick". Window: Practice
  button beside Craft (MinigamePractice) plays with no session. 10 new
  sandbox options (page HARMONIE_SVU3PartWear). Texts: IGUI_HCFC_S_ (stage)
  / T_ (tutorial) / H_ (hint) / E_ (error) / I_ (instrument) / B_ (button)
  / D_ (defect) / Tool_ / UI_ ...; the old Stage_ / Hint_ keys removed; the
  guide's Jobs paragraph updated to the new rules. Mock tests (lupa, not in
  game): scratchpad test_cfcmg210.py (44 checks: bots play every job x tier
  through real mouse events, error paths, cancel, release outside, sessions,
  MP commands, doCraft, missing textures, tutorial, settings) with
  mg_harness.py / mg_bots.lua / mgkeys.py; mg_preview.py renders the mock
  draw calls to a PNG with Pillow (layout check). test_cfcui200 fixed (its
  map mock had no squares since 2.0.1's car search).
- Car for Crash 2.1.4 coat job made easier (owner 2026-12-11: "painting is
  too hard, I can't find the spots left, it is so slow I fall asleep"),
  HCFC_MG_Coat.lua only: E1 brush 30 -> 44 px, rub rate 1.6 -> 2.6, done at
  90 percent clean (goal 0.03 -> 0.10), a bare-metal scratch after 1.6 s
  (was 1.0); E2 spray 34 -> 48 px, 0.9 -> 2.4 thickness a second, runs above
  RUN 1.7 (was 1.3; one constant for spray / coverage / stripes / E3 "Run"),
  Done at 85 percent covered (minor below, major below 60; were 92 / 80);
  E3 light 70 -> 110, Done after Insp.LOOK 60 percent looked over (was 85),
  a fault is found when ANY of its cells is lit, touch-up 0.6 -> 0.35 s,
  grab 30 / keep 40 px, darkness 0.6 -> 0.45. What is LEFT blinks
  (blinkLeft(g, st, want, col): a ring per cell, alpha from st.time): rusty
  cells in E1, thin squares in E2 once half is covered, unfound faults as a
  faint pulsing disc in E3. Texts T_ / H_coat_* (EN / TH; scratchpad
  mg_texts.py kept in step). A human-like sweep (400 px a second, rows one
  brush apart): rust 103 -> 23 s, paint 161 -> 29 s, inspection sweep 6 ->
  3 s. Mock tests: scratchpad test_cfccoat215.py (old vs new times, markers,
  thresholds); test_cfcmg210.py still passes.
- Car for Crash 2.1.2 (owner 2026-12-08: "an easy explanation of the car
  upgrade values -- read it and know"): WindowCFC statLine = what the kit
  does in plain words: armour / bullbar / chains as the HITS it takes
  (floor(100 / (WEAR[tier] x sandbox ProtectionDamageMultiplier)) = 14 / 16
  / 20 / 25 / 33 at x1), engine "+N hp stronger", racks "roof storage that
  holds N", decor "looks only". Kit detail: a "What it does" paragraph
  (IGUI_HCFC_Plain_<group>, %1 wear, %2 hits; IGUI_HCFC_Plain_Mult when the
  multiplier is not 1). Vehicle tab "every value" list: hover a row =
  IGUI_HSVU_AllTip_<key> (26 keys, what it means, which way is better;
  IGUI_HSVU_AllHover line above). Guide Stats chapter gives the hits too.
  Texts: scratchpad cfc_plain211.py patches IG_UI EN / TH (json round trip).
  Mock test: scratchpad test_cfcplain211.py.
- Car for Crash 2.1.1 (owner 2026-12-05: "what is the heavy chain link in
  CFC -- use what the original mod used"): the wheel-chain kit (G4) took the
  vanilla Base.HeavyChainLink; SVU3 itself installed one tsarslib "Chain"
  (ATAProtectionWheelsChain, TH "โซ่ล้อ") and cuts 2 of them from one
  Base.HeavyChain with bolt cutters (SVU3 recipe CutHeavyChain). Now G4 =
  { H.WHEEL_CHAIN, SteelPiece, NutsBolts }, H.WHEEL_CHAIN = { Base. / ATA2.
  ATAProtectionWheelsChain } -- a material entry may be a LIST (any one):
  H.matType(player, m) = the first carried, else the first the game has
  (H.typeExists, logged once when missing), else the first; craftRows,
  doCraft's removeOne and the admin give list resolve through it.

## Owner's list of 2026-12-14 (TIF 1.2.1, TWA 1.8.16, LWS 1.5.10, hub)
- TIF open button did nothing (owner: "can't press the TIF button"):
  ISButton calls `onclick(target, button, ...)` -- with target nil the
  button is the SECOND argument. TIF_Button's onClick took the first (nil),
  indexed it and raised an error on every click. `B.onClick(target, btn)`
  now (btn or target). Any ISButton handler of ours: same order.
- Hub "open a tab" right-click with RightClickOpenTab off still shows for
  admins and -debug (owner): `Hub.openTabMenuOn(player)` -> true, "sandbox"
  when on, else Hub.isAdmin(player) + why (debug / admin); logged once
  "off in the sandbox but shown (why)". Hub copies: GTP 1.12.7, TWA,
  HTS 1.3.17, SVU 2.1.6, MIL 2.1.2, LWS.
- TWA worn upgraded bag ignored its capacity add-on (owner: "worn it does
  not count, dragged in it does"; "bags unstable"): Inventory Tetris builds
  a bag's grid ONCE from definition "<type>_<capacity>" and keeps reusing
  that ItemGridContainerUI (`ISInventoryPane:refreshItemGrids(force)` reuses
  it unless force). At login the worn bag's grid was built before TWA put
  the upgraded capacity back (B42 does not save it), so it stayed small
  until the bag was dragged (a new grid). Now: OnCreatePlayer runs
  B.maintain at once (client), and `TWATetris.refreshStaleGrids(why)`
  (TetrisCompat, run by the 2 s client check in BagUpgradeUI) compares each
  shown grid of OUR upgraded bags (modData TWA_BagBase / Ups / Tier) with
  TetrisContainerData.getContainerDefinition(inv) and calls
  pane:refreshItemGrids(true) when they differ (logged). Other mods' bags
  are never touched.
- LWS horse gear lost (owner: "saddle gone when the horse appears, also
  when saddled inside a building / when put away"): LWS put the remembered
  gear back before Horse Mod had found the new horse (HorseManager checks
  1 of 8 animals a tick; HorseModData.get is nil until then, so
  setAttachedItem threw and failed silently), then the next put-away saved
  the EMPTY gear. Now `LWS.Horses.ready(animal)` gates applyGear; applyGear
  returns n, left (slots already holding the item skipped); rec.gearPending
  is kept and P.despawn keeps the remembered gear while pending; after
  P.GEAR_TRIES 20 failed tries `H.giveBackGear` gives the pieces to the
  owner (Horse Mod's giveBackToPlayerOrDrop, else AddItem +
  sendAddItemToContainer). Logged: waiting 30 s, gear back on, given back.
- Horses flee and no riding with zombies near (owner): P.horseCalm always
  false (sandbox HorseCalmNearOwner removed); client canMountHorse wrapper
  refuses with IGUI_LWS_HorseZombiesNear while a living zombie on the same
  floor is within sandbox HorseNoRideZombies tiles of the horse (8; 0 = off;
  logged once per 30 s).
- Dog and cat abilities (owner: "dogs and cats need abilities of their
  own" -- choices ours): `server/HARMONIELifeWithStyle/LWS_PetAbilities.lua`
  (LWS.PetAbilities, server / SP, every 5 s, out pets not afraid, owner
  online, not riding, same floor, within 10 tiles). Dog: warning bark when
  zombies come within DogAlertRange (12) of the owner (new ones, or 45 s
  later, at least 8 s) -> "PetAbility" {a = alert, n, dir (8-way, no trig:
  A.dirOf with tan 22.5), dist} -> owner reads IGUI_LWS_PetAlert; PANIC -5
  while the dog is within 6 tiles. Cat: within 4 tiles and no zombie within
  10: STRESS -0.01, UNHAPPINESS -1, BOREDOM -1; every CatHuntHours (3) game
  hours a Base.DeadMouse (30 percent Base.DeadRat) into the owner's
  inventory (IGUI_LWS_PetGift). Pet tab: a mint line
  IGUI_LWS_PetAbility_<dog|cat>. Sandbox PetAbilities / DogAlertRange /
  CatHuntHours. 10-minute summary in the log. NOTE: math.atan2 is missing
  in Lua 5.4 / lupa -- don't use trig in code the mock tests run.
- TIF 1.3.0 bar buttons (owner 2026-12-14: "buttons like vanilla's Transfer
  all from our mod in the bar at the bottom too -- the functions, not a
  window button; search would be good" + "whatever is possible, do it").
  The button under vanilla's inventory / loot window is NOT Inventory
  Tetris': B42 builds that bar from handler lists
  (client/ISUI/InventoryWindow/ISInventoryWindowContainerControls.lua +
  Handlers/TransferAll..., LootWindow/ISLootWindowContainerControls.lua +
  TakeAll, FloorTakeAll...; the bar calls shouldBeVisible / getControl EVERY
  update, perform on click). Tetris only wraps ISInventoryPane:
  transferItemsByWeight (globalTetrisRules = grid room checked); its own
  popup window's Transfer / Loot / Remove all buttons stay hidden.
  `client/HARMONIE_TIF/TIF_Bar.lua` (TIF.Bar): one handler class per op
  (BR.makeHandler(base, "TIF_BarInv_<id>" | "TIF_BarLoot_<id>" |
  "TIF_BarFloor_<id>", id)), added with AddHandler / AddFloorHandler.
  Inventory bar BR.INV: stop, invAll, invMatching, invFound, quick, route,
  refill, pack, search, clear (src = the container shown, dst = the loot
  window's). Loot bar BR.LOOT: stop, lootAll, lootMatching, lootFound,
  route, pack, search, clear (dst = main inventory); floor: take all /
  matching / found, search, clear, stop. Icon buttons in TIF teal with
  hover text IGUI_TIF_BarTip_<Op> (+ _Short for gamepad menus / missing
  picture). Visibility only cheap checks (setting barButtons, sandbox
  EnableTIF, container empty, BR.tetris cached once); while TIF's queue
  runs only Stop / Search / Clear. A click reads the containers within
  reach ONCE (BR.scan: collect + read carried / reachable only, sets
  TIF.Scan.list, an open window rescans) and uses the window's planner /
  queue: protection, reserve, Tetris room, one transfer at a time. More
  moves than previewOver -> ISModalDialog yes / no (IGUI_TIF_Bar_Ask).
  Results as halo lines (started, then IGUI_TIF_Done / RefillDone from an
  OnTick watch). Search = the game's ISTextBox with TIF search words ->
  halo "Found N: box xA, ..." and the loot / inventory window jumps to the
  container with most finds; then "found" buttons (inv: this container ->
  the open one; loot: every reachable box -> me, op "selected") and a
  clear button showing the words. Setting barButtons (Window head).
  Mock test: scratchpad test_tif130.py (29 checks, on test_tif120's world;
  the old TIF tests' version check now accepts any 1.x).
  Clicks (owner: "the buttons must be pressable"): scratchpad test_tif131.py
  loads the GAME's ISBaseObject, the three handler base classes and the
  real ISInventoryWindowContainerControls (+ its 3 handlers), lays the bar
  out and presses each of our buttons through ISButton's own mouse down / up
  logic (onclick(target = handler, button)) -- all work, the same button
  object comes back after every arrange(). getImageButtonControl needs a
  texture (image:getWidth): BR.control falls back to a word button when
  getTexture gives nil. Installed at load (after requiring the game's bar
  files), else once more at OnGameBoot.
- LWS 1.5.11 (owner 2026-12-14):
  * "Putting a pet away and taking it off are different": Put away (pet
    menu, Pet box, Pets tab, clicking the pet's tile) used to be
    C.takeOff("pet") = the same as Take off. Now server commands PetAway /
    PetOut: owner data o.petAway = the uid of the pet in the Pet slot ->
    P.wanted gives want.away, P.sync despawns it ("put away", gear packed as
    always) and never spawns it while away; PetOut clears the mark and its
    respawn wait. Taking it off, or another pet in the slot, clears the mark
    (P.sync, logged). PetState carries away. Client C.petAway / C.petOut; the
    Pet box and Pets tab have Put away | Call out (one at a time) AND Take
    off; a put-away pet: right-click anywhere "Call <name> out"
    (IGUI_LWS_PetCallOutMenu). Texts IGUI_LWS_PetPutAwayTip / PetCallOut(Tip,
    Menu) / PetTakeOffTip / PetAwayNow / PetsAwayNow / PetsTipAway; guide
    sentence added.
  * Saddle lost again: "rode into a tree, ran off from the horse, called it".
    Horse Mod's tree fall = UrgentDismountAction with shouldFlee (the horse
    runs off). The owner ran away, the horse's area unloaded -> P.onTick
    "lost" (animal not valid) -> a new horse came out with d.gear -- written
    ONLY when LWS itself sent the horse away, so a saddle put on during this
    outing was not in it. Now P.horseTick keeps d.gear current every
    P.GEAR_SNAP_MS 2 s while the horse is out and its gear is not pending
    (LWS.Horses.readGear: gear without bags / manes, LWS.Horses.sameGear;
    logged on change). The lost line says how many pieces come back. P.sweep:
    a stray horse copy (the lost one showing up again) gives its saddlebags
    back to its online owner (packGear) before it is removed; owner offline
    -> kept until they are. Mock test: scratchpad test_lws1511.py (21);
    test_pettab155 updated (Put away -> PetAway, Take off -> TakeOff).
- TWA 1.8.17 (owner 2026-12-14: "smashing gemstones must work 10 at a
  time; the smash animation once, showing all 10"): Make_Gemstone has
  `batch = true`. TWACraftState.batchMax (sandbox GemSmashBatch, int 1..10,
  default 10, tools/gen_sandbox.py) / baseCount / batchCount /
  takeExtraBase (never a bookmarked stone). Start (fresh, not a resume)
  takes the chosen stone + up to batchMax - 1 more -> act.base.n. Finish
  rolls once per stone, the same overall quality, the same token on every
  find, md.TWA_RollBatch = n + TWA_RollIndex, one console line with all of
  them. Cancel gives all n back; Incomplete keeps n in TWA_OrigBase (resume
  takes no more). TWAGemReveal: findByToken collects every find, waits for
  TWA_RollBatch of them (multiplayer sends them one by one; at most
  WAIT_ALL_MS 4 s after the first), the strip stops on the BEST (diamond >
  gem > dud), then drawBatch shows every find in a row over the strip
  (best first, popping in) + IGUI_TWA_GemReveal_Batch "N stones smashed: M
  gems" (the odds line moves under the title). Craft page under the base
  card: IGUI_TWA_SmashBatch (how many this smash takes) / SmashBatchHeld
  (started / unfinished). Sandbox 1 = exactly the old one-stone smash.
  Mock test: scratchpad test_twa1816.py (22, real CraftState + Start /
  Finish actions).
- HTS 1.3.18 (owner 2026-12-14: "cough medicine does not stop the coughing;
  does a tissue help?"): the mod's common cold drives the GAME's cold
  (EHR_EnvironmentalSetVanillaCold -> setColdStrength 35 / 65 at stage 2 / 3),
  and the game coughs / sneezes by itself: BodyDamage counts
  timeToSneezeOrCough down every update while the HAS_A_COLD moodle is 2+
  and calls TriggerSneezeCough (decompiled 42.20.2). Cough medicines
  (symptomReduction.coughing: syrup 0.5, suppressant 0.45 ...) only scaled
  the MOD's own coughs (pneumonia, aspergillosis via
  EHR_EnvironmentalGetSymptomMultiplier) -- never that timer. Now the cold's
  ApplyDiseaseEffects holds the game's timer at >= EHR.Environmental.
  COUGH_HOLD_TICKS 600 (an update every ENVIRONMENTAL_TICK_INTERVAL 90 ticks)
  while EHR.Disease.GetActiveSymptomReduction(player, "common_cold",
  "coughing") > 0 (a dose active); logged when it starts / wears off. A
  TISSUE (or ToiletPaper / an item tagged MUFFLE_SNEEZE) held in either hand
  does NOT stop coughing: the game uses one up and the cough / sneeze makes
  no world sound (zombies do not hear it); the mod's own TriggerCough does
  the same (muffled sound, UseAndSync). Mock test: scratchpad
  test_hts1318.py.
- LWS 1.5.12 (owner 2026-12-15: "horses back to the original mod's tiredness,
  no saddle or items needed, their drop rate 0"):
  * a GROWN horse has no LWS hunger: P.hungerTick keeps it full (an old
    hungry save is filled, logged) and P.stateFor sends hungerOn = false
    for kind "horse" -> no food bar, HC.starving false (no "starving, get
    off"). Horse Mod's own stamina is the only tiredness. A foal keeps its
    hunger (FoalHungerHours). P.riddenPer10 / riddenHours and sandbox
    HorseRiddenPer10Min are gone.
  * no saddle needed: the canMountHorse wrapper lost its hunger and saddle
    checks (owner / zombies checks stay); HC.needSaddle and sandbox
    HorseNeedSaddle are gone. Gear can still be put on (pet menu).
  * loot: LWS.Horses.noGearLoot takes Horse Mod's 4 saddles, 3 saddlebags,
    4 reins and Magazine_SaddleUp (H.GEAR_LOOT) out of every
    ProceduralDistributions list (items + junk, item/weight pairs kept in
    order) at load, OnPostDistributionMerge, boot and world start; the
    CricketHorse plushie stays. Sandbox HorseGearInLoot (false) leaves them.
  * guide sentence EN / TH rewritten. Mock test: scratchpad
    test_lws1512.py (11).
- LWS 1.5.13 (owner 2026-12-15, same day, replaces 1.5.12's "no hunger"):
  "a horse's food only decides riding: 1 percent rides, over 50 it lets you
  on with zombies near, over 80 it does not run from zombies; food goes down
  with time, not riding" + "the original mod's dog helped fight -- bring it
  back".
  * Grown horse food: P.hungerTick empties it in sandbox HorseHungerHours
    (72) game hours, ridden or not (only while out since 1.5.14);
    under P.HORSE_EMPTY 1 percent snaps to 0. P.horseLines: crossing
    HorseNoFleeFood (80) / HorseZombieRideFood (50) logs, sends PetState
    (the client mounts by that value) and, going down, tells the owner
    (IGUI_LWS_Msg_HorseNoFleeOff / HorseZombieRideOff). Feeding runs it too.
    P.stateFor sends hungerOn for horses again (no 1.5.12 override).
  * P.horseCalm(rec, dd, d): grown horse with food > HorseNoFleeFood -> no
    fear at all (foals always run). Client canMountHorse wrapper: empty
    food (HC.starving, hunger on) -> IGUI_LWS_HorseHungry; zombies within
    HorseNoRideZombies only refuse when HC.food() <= HorseZombieRideFood.
    The 2 s "starving -> get off" (HC.tick) is active again. Still no saddle.
  * Dogs fight (LWS_PetAbilities A.fightTick, called from P.step before the
    fear; sandbox DogFight on, DogFightRange 6, DogBiteDamage 0.25): the
    nearest living zombie within range of the OWNER (of the dog in Stay
    mode), same floor; chase (run, re-path every 1 s), bite every 1.5 s
    within 1.4 tiles: setAttackedBy(owner), applyDamage, 25 percent
    setStaggerBack; health - bite <= 0 -> Kill(owner). Let go past range + 4
    from the owner / stay spot; give up after 12 s unreached (3 s rest);
    ends with no zombie left -> follow again / back to the stay spot. Not
    while starving (hunger on, food 0) or the owner rides. A fighting dog
    has no fear (P.fearTick `fighter`); cats and DogFight off: fear as
    before. MP: the server's bite goes to players within 60 tiles as
    "PetBite" {id, d, kill, st, by}; LWS_Client C.petBite does the same to
    its copy (TWA GemProcs pattern). Logs: start, first bite per owner,
    each kill, fight summary, bites / kills in the 10-minute summary.
    No attack animation: Companion Dogs' attack nodes were never brought in
    (CREDITS_PETS.txt) -- the files would be needed (permission exists).
  * Texts: PetAbility_dogFight / PetAbility_horse (%1 %2) in the pet tab,
    guide sentences, 6 sandbox labels + tooltips. mod.info says dogs bite.
    test_lws1512 / horse154-157 / fix1214 (2 checks) test the old rules.
    Mock test: scratchpad test_lws1513.py (49).
- GTP vitamins (owner 2026-12-15: "how much do vitamins drop a day, what
  did we set before; now too little to matter, the first drops too big"):
  default DecayPerDay 2.0 since the repo import (2026-11-12; nothing older
  in git). Real cause found by simulation (scratchpad vitsim.py): eating
  adds Reserve directly AND banks pause days (gain / 10), times
  FoodVitaminMultiplier 5 (GTP 0.13.10) -- eating 10 percent of a
  vitamin's daily need holds it at 100 for good; the decay only shows with
  almost none of it (low at day 26, critical at day 41). Proposed middle
  (asked the owner): food x1.5, decay 4 a day, pause bank at most 3 days
  -> none: low day 13 / critical 21; 10 percent: low 25 / critical 42;
  20 percent and up: stays fine.
  APPLIED in GTP 1.12.8 (owner: "new sandbox settings, defaults = the
  proposal, so we do not have to change it ourselves"): NEW keys
  VitaminDecayPerDay (4.0), VitaminFoodMultiplier (1.5), VitaminPauseDaysMax
  (integer 3, 0 = no limit) replace DecayPerDay / FoodVitaminMultiplier
  (removed from sandbox-options.txt and Sandbox.json) -- a server's saved
  2.0 / 5.0 are not read; RefreshFromSandbox logs once when it finds them.
  VitData.Add caps the bank at pauseDaysMax (a pill-raised bank is never
  cut; AddPauseDays from pills has no cap), logged once per vitamin. Admin
  panel rows use the new keys + a pause-max row; the guide's "+N for a
  day's need" now includes the food multiplier and IGUI_GTPG_PauseCap is
  added after it. Mock test: scratchpad test_gtp1128.py (18; runs the real
  Add + ApplyDailyTick day by day: 13 / 21 and 25 / 42).
- LWS 1.5.14 (owner 2026-12-15: "the horse's food is gone when it is put
  away -- at take-off or put-away, not sure"): pet data never cleared, but
  d.hourAt stayed at the last step while the pet was not out, so the whole
  gap came off at the first step out (1.5.13 even said "time away counts").
  P.spawn now restarts d.hourAt (logs a gap over 0.25 game h): food and a
  foal's growing count only while the pet is out -- put away, taken off,
  owner offline all freeze them. Mock test: scratchpad test_lws1514.py (6).
- "Holding V at a car still shows the mechanic tab" (CFC): asked which
  window; the owner dropped it (2026-12-15) -- nothing changed.
- Mock test: scratchpad test_fix1214.py (36 checks). Old tests that already
  failed on main: test_horse154 (5), test_horse155 (1); test_tif100 / 110 /
  120 only fail their version check (1.2.1 now); test_rightclick1123 looks
  for the old `openTabMenuOn()` signature.

## License (owner 2026-12-17: "ใส่ license" -- chose all rights reserved, repo + every mod)
- Root `LICENSE` = the text; a copy is `mods/<mod>/42/LICENSE.txt` in every
  HARMONIE mod (ships to the Workshop through sync_to_workshop.sh). Others'
  work inside our mods (pets' art, bundled EHR / TOC, translated mods) stays
  theirs -- the text says so. A NEW mod: copy LICENSE into its 42/ folder.

## 2026-12-17 round (owner's 27-point list, "do it all, decide yourself")
Versions after the second round the same day: HTS 1.3.20, LWS 1.6.0, GTP 1.14.0,
TWA 1.8.20, SVU 2.1.8, MIL 2.1.4, new mod HARMONIE_AutoAllPatch 1.0.0.
- Auto All Patch (new mod, require=\AutoAll): wraps AutoAll.opt / MuscleManager.opt
  so stopZombie / stopDamage read false while sandbox
  HARMONIE_AutoAllPatch.IgnoreZombies / IgnoreDamage (both default true).
  Autoall's source = owner's zip (scratchpad autoall_src, NOT in the repo).
  Mock test: scratchpad test_aap.py.
- Pets (LWS): the CAT warns of zombies (hiss), no ability at food 0, dog bite
  share / gap by food (A.FOOD_TIERS 80 / 50 / 1 percent). test_lws1515.py.
- Right-click "open a tab" off for everyone incl. admins: NEW keys
  HARMONIE_GardenToPlate.RightClickOpenTabMenu / RightClickOpenTabAdmin (false)
  -- new names so a server's saved true is not read. Hub 5.8.
- HTS: 104 EHR spoken lines in Thai (UI_EHR_Line_<djb2>, scratchpad ehr_th.py);
  gene therapy chance sandbox ExtensiveHealthRework.GeneTherapyChance (1
  percent, RollSpawn out of 10000, secret lab basement -2 only); carried
  tissue (HM_Tissue: 1 a HomeMedic.TissueMinutes real minutes, moodle
  HM_Tissue) muffles coughs / sneezes; HM_MealClock: pills, alcohol and
  medicine never count as the meal before surgery (aspiration from being
  drunk removed). test_batchA.py.
- HTS: tetanus surgery offered on any part when there is no wound anywhere
  (anyPart); experimental (zombie) surgery hidden until known
  (SurgeryHideUnknownKnox); HM_CoughGuard -- one cough / sneeze per
  CoughMinGapSeconds (45 real s) + 10-minute report (the "always coughing"
  player: cause not proven, look for [HM_CoughGuard] lines); nausea moodle no
  longer blinks (SuppressVanillaCold lifts sickness at once); EHR debug window
  for role admins and for another player (hmTarget). test_batchB.py.
- HTS moodle HM_IllnessFx: every active illness with its stage effects and
  signs. Guides say only what really works. test_fxmoodle.py.
- Surgery complications (HM_SurgicalState L.COMPLICATIONS): bleeding /
  unstable / waking (anaesthetic wears off, anaLeft) / iv (drip bag empty,
  SalineBag or BloodBag) / suction; an assistant handles them, alone they
  force a switch after 3 s (SurgeryForceComplications); every operation keeps
  10 percent blood -- never death. test_surgcomp.py.
- TWA 1.8.18: Legendary (Stats tier 7) melee weapons: LegendaryMultiHitChance
  (50) per swing to hit 2 zombies with no gem, combined with Peridot
  (GemProcs P.legendary / legendaryChance / multiHitChance; server copy +
  "mh" kept in step for the anti-cheat); tooltip line + guide. Gem smash batch:
  a PICTURE summary (GemReveal drawSummary) in roll order (TWA_RollIndex),
  aura by TWAGemReveal.auraLevel (0 dung .. 4 diamond, rare gem one more
  ring), first click or 1.8 s shows it. MASTERY: each level above 5 in the
  recipe's skill (no step needs more than 5) gives MasterySavePerLevel (5)
  percent a step uses no materials and MasteryGradePerLevel (6) percent a
  second grade roll (Finish and re-grade, Blacksmith), line on the craft
  page. Skill caps answer for the owner: TWA steps need at most 5; CFC/SVU
  tier ceilings are 4+2 / 6+4 / 8+6 (sandbox). Tests test_legend1818.py,
  test_gemsummary1818.py, test_mastery1818.py.
- GTP 1.13.0: the minigame time cut was multiplied in only at the END and
  started from second 0 (stir at half time = 0.775 = Good with a full bar).
  Now P:scoreNow: no cut under G.FREE_TIME 0.6 of the limit, at most 0.2
  (chop 0.25) at the limit; the bar shows the final score live; slips in the
  last G.LAST_SLIP_MS 450 ms are given back; nothing changes after the
  finish. Wizard: recipes cookable now first; "<method> and put it in" does
  minigame -> put in -> next step (wiz.auto); "Put in without preparing"
  (Poor). test_cookend1130.py; test_wizard1122 still passes.
- (HARMONIE_Collection 1.0.0 existed for one afternoon and was split the same
  day -- owner: "Survivor Collection into GTP's window as a new tab; the
  vending machine into LWS". Its Workshop folder was never uploaded.)
- TWA 1.8.19 (owner, same day: "the Blacksmith steps of TWA: 4 / 6 / 8 --
  I forgot what they were"): they were Blacksmith 1..5 (14 steps). Now three
  sandbox levels BlacksmithLevelLow / Mid / High (4 / 6 / 8): written 1-2 ->
  Low, 3 -> Mid, 4-5 -> High. Procedures keep the written level in
  proc.skillBase; TWAProcedures.syncSkillLevels() rewrites proc.skill when
  the three values change (called from CheckEligibility, DescribeAll,
  CraftState.recipeSkills, AdminGrant.missingSkills; clears the ForRecipe
  cache). Other skills (bags' Tailoring 1..5, Carving, Glassmaking) stay.
  MASTERY now = levels above what the recipe itself needs (at most 5), not
  "above 5" (re-grade: the weapon's recipe via RG.recipeFor, else Blacksmith).
  Admin debug right-click (client/HARMONIE_TWA_DebugMenu.lua, ops in
  shared/HARMONIE_TWA_DebugOps.lua, command "debugTWA", allowed by
  TWAWeaponDebug.isAllowed = staff role / -debug + sandbox AllowWeaponDebug):
  on any weapon of the mod (module, a grade, or RecipeData Stats) -> edit
  every stat (the old window), make it crafted (S, Excellent), grade, quality,
  a test gem into any socket at any state (no item, the one-of-a-type rule
  not checked), fill every socket with Pure gems, empty the sockets, repair,
  reset. GemSocket exports G.applyKeepingCondition. Tests: scratchpad
  test_twa1819.py, test_twamenu1819.py; test_mastery1818 updated.
- GTP 1.14.0 Survivor Collection = main tab "gCollect" (pages collection /
  exchange, pictures tools/gen_collection_art.py -> tab_collection /
  tab_exchange). Files shared/HARMONIEGardenToPlate/Collection/COL_Core.lua
  (HARMONIE_COL: sandbox namespace HARMONIE_Collection, index, buffs,
  exchange list, records in global ModData HARMONIE_COL by username, points
  API HARMONIE_COL.API points / add / spend / onChange / myPoints), COL_Data
  (tools/gen_collection.py), COL_Server (submit / submitAll / exchange /
  useBuff, buffs every game minute by real minutes); client
  Collection/COL_Client.lua (state, halo; NO item right-click since GTP
  1.14.2 -- owner 2026-12-18: "items go into the collection only in the GTP
  tab"; ContextMenu_COL_HandIn removed, guide IGUI_COL_Guide_2 says so) and
  COL_Panel.lua: a CHILD ISPanel of the GTP window -- Win:render calls
  HARMONIE_COL.Window.attach(win, tab, x, y, w, h) every frame, which shows it
  on a collection page and hides it elsewhere (one panel, win.colPanel).
  Sandbox options (no vending) at the end of GTP's sandbox-options.txt, page
  "GTP 6. Survivor Collection". Tests: test_gtpcol114.py (24),
  test_guidetabs120 expects 4 main tabs now.
- CFC 2.3.0 tier wear (owner 2026-12-19: "explain the calculation in the
  guide; say what each upgrade does"). SVU3 Core's Update.Protection (the
  copy read: scratchpad untrusted_cfc, SVUC_ATATuning2.lua) checks every
  guarded part against a FIXED 80 and takes a FIXED 1 off the armour per
  part saved -- it reads protectionHealthDelta AFTER that and never uses
  it, so HCFC.WEAR (7 6 5 4 3) and ProtectionDamageMultiplier did nothing.
  HCFC_Break's wrapper now records the armour's condition before SVU3 and,
  for armor / bullbar / chain parts, takes H.WEAR[tier] x the live
  multiplier per point SVU3 took (rounded; never below 0; logged once,
  H.wearStats counts). Engine parts are left to SVU3. Nothing guards the
  engine itself ("Engine" is skipped in SVU3; hood armour / bullbar guard
  EngineDoor only). A guarded part at 80 or more costs nothing, so a
  repair before 80 saves the armour's condition. Guide: new page "Parts"
  (IGUI_HSVU_Guide_Parts_*: what each upgrade guards / adds, Spiked and
  Rusted = looks), "Wear" rewritten as "How protection works" (the steps,
  saves until 0: 15 / 17 / 20 / 25 / 34, warnings, broken), Stats first
  line points there; H.GUIDE order Window Craft Jobs Install Parts Stats
  Wear Admin Buttons. Mock test: scratchpad test_cfcwear230.py.
  Same version (owner: "not only in the guide -- say it while making and
  fitting, short: what it is for"): Craft tab "What it does" texts
  (IGUI_HCFC_Plain_armor / bullbar / chain) now state the 80 rule and
  "repair before 80 = no wear"; Install tab shows "What it does" for the
  installed part and for an empty slot (first look's tier): Win:slotUse ->
  IGUI_HCFC_Use_guard with the guarded parts (installed part's
  tuning2.protection, else D.carTable(...).parts[part][model].protection,
  names IGUI_VehiclePart<id>, "Engine" never listed) or statLine for
  engine / rack / decor. hitsOf is now ceil(100 / wear) = saves until 0
  (15 / 17 / 20 / 25 / 34, as the guide); IGUI_HCFC_Stat_wear says
  "saves". Mock tests: test_cfcplain230.py, test_cfcui230.py.
- "What it is for" at make / do time, not only in the guide (owner
  2026-12-19, after CFC 2.3.0: "do this in every mod -- short, tell the
  maker what it gives and why"). Audit: HTS surgery already shows the
  effect line (UI_HomeMedic_Surg_Eff_*) before Start and the medicine
  picker what it treats; MIL library cards show trained muscles + XP;
  LWS gacha items have IGUI_LWSG_Desc_*; GTP Collection slots say "+1
  survival point" and the category buff; TIF has a tip on every button.
  Added where it was missing:
  * TWA 1.8.22: TWAProcedures.categoryOf / whyText(procId) ->
    IGUI_TWA_ProcWhy_<category> (Assembly, Metallurgy, Sharpness /
    Piercing / Density = crit chance, Handle = reach, Balance = push-back,
    Structure = knockdown, Toughness = max condition, WearResist = wears
    less often, Gemcutting, Tailoring for Bag* steps) -- the categories
    follow the weapon stats gen_new_weapons.procedures picks them from.
    Shown on the step grid hover (second line) and when pointing at the
    step's name in the step panel (fixed panel height: no extra row).
  * GTP 1.14.3: Prepare page, under "Choose a minigame": IGUI_GTPP_PrepWhy
    (result goes into the dish: Excellent +2 ... Missed -1, higher dish
    score = stronger, longer buff).
  * ENE 1.4.2: pointing at a goal's name -> IGUI_EVT_GoalWhy (%1 = need:
    the decoration goes on the tree, its skins unlock for everyone);
    IGUI_EVT_Give1Tip says every one counts for the whole server.
  Mock test: scratchpad test_twawhy1822.py; test_evt100 / test_tabs111 /
  test_wizard1122 / test_twa188 still pass.
  * TWA 1.8.22 mastery (owner: "and TWA's mastery?"): the craft page's
    IGUI_TWA_MasteryOn / Off now say what it is FOR (saves ores and bars;
    a second grade roll = better chance of more gem sockets) and how to get
    it (level 6-10). The re-grade button tooltip gets
    TWAGemSocketUI:regradeMasteryLine (Blacksmith level -> chance of a
    second roll; IGUI_TWA_RegradeMasteryOn / Off). Also fixed the trap
    "no % inside a getText argument" in MasteryOn and
    IGUI_TWA_TooltipLegendaryHit (number passed, the text says "percent").
    Mock test: scratchpad test_twamastery1822.py (also scans every TWA Lua
    file for getText(... .. "%")).
- Mastery in the guides (owner 2026-12-19): CFC = last paragraph of
  IGUI_HSVU_Guide_Skills_Body, HTS = UI_HomeMedic_Guide_surgery_P8 (the
  guide tab reads P1..P12 until a key is missing), GTP = last line of
  IGUI_GTPP_Help_list (the "?" on the Prepare page). TWA already had it in
  IGUI_TWA_Guide_Quality_Body point 5 (bags included). Numbers in the
  texts are the sandbox defaults; no "%" (plain "in 100").
- LAT 1.0.1 (owner: "no slider for people playing instruments; the added
  songs are very loud; which file type for add-ons"):
  - Three live sliders on Options -> Mods: "volume" (DJ / Oldies / SFX
    categories, unchanged), "instruments" and "songs". The last two set
    GameSounds.getSound(name):setUserVolume(v) per sound name (instrument
    names = OriginalInstrumentVolumes minus HARMONIE_LifestyleAudioTune_
    AddonSongs). A per-sound user volume applies whenever that sound plays
    on this client, so OTHER players' instruments follow it too (the old
    emitter:setVolume hook only reached the local player's own action).
  - Names set per sound go in HARMONIE_LifestyleAudioTune_PerSound; the
    hook's ScaledVolume returns the fallback (nil) for them so nothing is
    scaled twice. Sounds GameSounds cannot find keep the old hook path.
  - Groups are applied again on Events.OnGameStart (sounds may load after
    the main menu). GameSounds.getSound is tested before use.
  - The 8 added songs were hot masters (peak 0 dB, -5 to -16 LUFS) played
    at script volume 0.4 vs Lifestyle's 0.25. The .ogg files (git-tracked)
    were re-encoded with ffmpeg two-pass loudnorm I=-20 TP=-2, 44.1 kHz,
    libvorbis q4, durations unchanged; script volume is now 0.25.
  - Add-on songs must be .ogg (Ogg Vorbis) in media/sound; steps are in
    media/sound/README.txt (sound script entry + AddMoreTracks + AddonSongs).
- LAT 1.1.0 (owner 2026-12-19: "add this song" (Sleeping Sheep - Fong mp3,
  instruments lead / rhythm electric guitar, bass, drums) + "a window like
  our other mods, opened by right-clicking the jukebox, a player part and an
  admin part"):
  - Songs SleepingSheep_Fong + DerekDominos_Layla (Layla 423 s on electric,
    bass, acoustic, keytar for piano / organ; ffmpeg loudnorm -20 LUFS like the others, 320 s)
    on GuitarElectric + GuitarElectricBass (Lifestyle has no drum kit).
  - AddMoreTracks_HARMONIE.lua is a table now: HARMONIE_LAT.SONGS {sound,
    length, name, inst}, each added entry kept in LAT.tracks;
    LAT.applyTrackSwitches(off) takes songs out of / back into Lifestyle's
    lists. A new song = one SONGS line + sound script + AddonSongs + Volumes.
  - shared/HARMONIE_LAT_Config.lua: global ModData "HARMONIE_LAT" {off,
    capSongs, capInst} written only by SP / the server ("set" from an admin,
    LAT.isAdmin, cleaned: known songs, caps 0..2), ModData.transmit; clients
    take it at OnReceiveGlobalModData (ModData.request at game start) ->
    LAT.onConfig (song switches, LAT.reapplyVolumes, window). Caps: the
    player's slider wish is kept, min(wish, cap) is applied (ModOptions
    applyGroup); LAT.setMain / setGroup / groupValue for the window, the
    Options page sliders follow (setValue, guarded).
  - client/HARMONIE_LAT_Window.lua (one ISPanel, EVT-style kit, purple):
    tabs sound (3 drag sliders = the Options page values, cap line in red),
    songs (instruments, length, on/off, Preview = player emitter playSound,
    stopped on close), guide (6 parts), admin (song on/off draft, caps,
    Save -> LAT.sendSet, Undo). Right-click: an object (or one on its
    square) whose sprite name / CustomName / GroupName has "jukebox"
    (Lifestyle's source is not here -- the first match is logged; check
    console.txt "jukebox found" in game). Admins: HARMONIE debug menu
    "LAT" when another HARMONIE mod brought the hub.
  - Texts IG_UI.json (IGUI_LAT_*, new) + ContextMenu.json
    (ContextMenu_HARMONIE_LAT_Open). Mock tests: scratchpad test_lat110.py
    (songs, right-click, every tab, drag, preview, admin off / cap / lift,
    MP send) and test_lat110srv.py (server refuses non-admin, cleans).
  - Read from Lifestyle's real Lua (owner's zip, Workshop 3403870858 + B41
    2997342681, scratchpad untrusted_ls, NOT in the repo):
    * a jukebox = sprite property CustomName == "Jukebox" (gramophone: the
      same + GroupName "Gramophone") -> WIN.isJukebox checks that first.
    * Track lists: TimedActions/Play<Instr>Tracks for Banjo, Flute, Guitar
      Acoustic / Electric / ElectricBass, Harmonica, Keytar, Saxophone,
      Trumpet, Violin; Piano AND Organ read Instruments/Tracks/PlayPianoTracks
      (Layla is on it now). Entries {level, sound, length, name, isaddon}:
      isaddon 2 = training scale (never learnable / not in the menu), 1 =
      add-on icon, 0 = base. Ours are isaddon 1.
    * Lifestyle B42 plays only LEARNED songs: player modData
      <Instr>LearnedTracks holds COPIES of entries, learned in practice
      (PlayInstrumentTraining:learnSong, a random unknown song <= level,
      matched by name). So an admin "off" also needs the hook:
      PlayInstrumentActionNew.isValid wrapped (Hooks wrapOffCheck) -> false
      + halo IGUI_LAT_SongOffHalo for a song in cfg().off.
    * PlayInstrumentActionNew (shared) plays with
      character:getEmitter():playSound(soundFile) in update(); training
      playSong uses self.lastSound -- the hooks' field names are right.
- MASTERY outside TWA (owner 2026-12-19: "mastery in surgery, bags, cars
  and cooking"). Same idea as TWA 1.8.18: each skill level ABOVE 5 is one
  mastery level (0..5); per level a sandbox percentage; shown where you
  do it; a halo line when it fires; logged.
  * HTS 1.3.21 surgery (First Aid): S.mastery / masterySave / masteryCalm
    (HM_Surgery.lua); sandbox SurgeryMasterySavePerLevel (5) = chance a
    step's supply is not used up (SV.consumeMastery at the start-time,
    per-step and dressing consumes; reply "MasterySaved" -> halo), and
    SurgeryMasteryCalmPerLevel (6) = serious complications that much
    rarer (x (1 - calm) in the complication roll). Pre-op checklist row
    "mastery" (UI_HomeMedic_Surg_Row_Mastery / Mastery_On / Off /
    Tip_Mastery*). permit.mastery is taken at the start.
  * TWA bags: nothing new -- bag recipes already go through TWA mastery
    (Tailoring above 5 = the step-material save; bags have no grade).
  * CFC 2.3.0 kits (the kit's main job skill: weld = Metalworking, engine
    / bend = Mechanics): H.mastery / masterySave / masteryClean / roll
    (HCFC_Data); sandbox CraftMasterySavePerLevel (5) = the craft takes
    no materials and no ores (torch uses and tools still go),
    CraftMasteryCleanPerLevel (6) = a would-be Rusted kit comes out clean
    without the coating job. doCraft; halo IGUI_HCFC_Session_Mastery*;
    Craft tab line IGUI_HCFC_MasteryOn / Off.
  * GTP 1.14.3 cooking (Cooking): R.mastery / masteryRaise (Prep.lua);
    sandbox CookMasteryRaisePerLevel (6) = chance a preparation result
    goes up one step (R.RAISE Miss -> Bad -> Good -> Excellent), decided in
    R.servePrep before it is written; "mastery" server command / SP call
    -> R.onMastery halo IGUI_GTPP_MasteryRaised; Prepare page line
    IGUI_GTPP_MasteryOn / Off under the "Why" line.
  Mock tests: scratchpad test_hmmastery1321.py, test_cfcmastery230.py,
  test_gtpmastery1143.py.
- LWS 1.6.0 player vending machines: shared/HARMONIELifeWithStyle/LWS_Vending.lua
  (LWSV) + client/.../LWS_VendingUI.lua. Right-click the ground "Place my
  vending machine here" -> vPlace: the server makes the GAME's machine
  (IsoObject.new(cell, sq, sprite) + createContainersFromSpriteProperties,
  else an ItemContainer "vendingsnack"; AddTileObject +
  transmitCompleteItemToClients), sprite = the admin's choice (right-click
  any vending machine > "Placed machines look like this one" -> global ModData
  LWS_Vending.sprite) else the first sprite of LWSV.SHEETS whose property
  "container" says vending (UNVERIFIED which sheet in game: the console says
  which one, or that none was found). One per player (VendingPerPlayer,
  admins no limit; LWS_Vending.players[u] = "x,y,z"). The machine's modData
  LWSV_Shop = { owner, offers }. vRemove: owner / admin, machine empty only.
  vOffers / vBuy as before (survival points only when GTP's HARMONIE_COL.API
  is there; money through LWSV.setCurrency{name, balance, take, give}); the
  guard wraps ISInventoryTransferAction.isValid (owner / admin only). LWS_Server
  S.handle forwards "v*" commands to LWSV.handle; LWS_Client forwards vMsg /
  vShop to LWSV.onClient. Texts tools/texts_vending.py (exec'd by
  texts_lws.py), guide page "Vending", sandbox VendingEnabled /
  VendingPerPlayer / VendingPoints / VendingMaxOffers. Test: test_lwsv160.py (18).
- Hub: the "col" card, COL tag and HARMONIE_H_col.png are gone again; the GTP
  card text mentions the collection.
- TWA 1.8.20 (owner, same day: "TWA: put the levels back"): the 1.8.19
  Blacksmith 4 / 6 / 8 bands are REMOVED (no BlacksmithLevel* sandbox options;
  TWAProcedures.syncSkillLevels is a no-op kept for callers) -- steps ask for
  their written Blacksmith 1..5 again, and mastery is "levels above 5" again
  (re-grade: Blacksmith above 5). The admin debug right-click stays.
- Car for Crash 2.2.0 (owner 2026-12-18: "a bumper hit down to 0 -- did it
  blow up? my rank 4 car lost it; show a durability bar or say it is broken
  and must be removed first, not vanish"). Cause: SVU3's
  ATATuning2.Update.Protection (SVUC_ATATuning2.lua) takes a part with
  tuning2.removeIfBroken off the car at condition 0 and DROPS the item on the
  ground at the part's area (every SVU3 bullbar / armor model has the flag);
  our tier lived in that part's modData, so it went too. Now
  `shared/HARMONIECFC/HCFC_Break.lua`: HCFC.applyTuning sets
  model.removeIfBroken = false (SVU3 copies it only when true); Update.Protection
  is wrapped (OnGameStart / OnServerStarted, only where it exists = server /
  SP): an installed part of a CFC group at 0 skips SVU3's code -- stays on
  the car, tuning2.hcfcBroken = true, protects nothing (an old install's
  removeIfBroken is cleared); above 0 SVU3 runs as before (repaired = protects
  again). The driver gets "HCFC"/"Wear" at <= HCFC.WORN_AT 25 once and at 0
  once (IGUI_HCFC_Worn / IGUI_HCFC_Broken, halo + the Install tab's bar).
  Install tab: a durability bar per slot row and in the detail,
  IGUI_HCFC_BrokenSlot / BrokenNote; a broken part must be removed (no kit
  back, RETURN_AT 75) before a new kit fits (checkInstall "Occupied").
  Parts of other groups keep SVU3's behaviour. Mock test: scratchpad
  test_cfcbreak220.py (runs SVU3's REAL Update.Protection from
  untrusted_cfc, first shows the old drop).
- TWA 1.8.23 (owner 2026-12-24: "the condition differs between held and put
  down; gems raise the capacity but not the amount -- sharpness, head and
  handle low when made; after this update every weapon full again, once").
  Causes, read from the 42.20.2 Java (Known traps has the rules):
  (1) in MP the server put the gem in (condition + max), the client got only
  the gem -> its max went up alone, the first tooltip cut its sharpness, and
  taking the weapon off the hotbar pushed the low condition to the server;
  (2) a dropped / boxed copy is at the script's max; (3) Diamond's head bonus
  used a setter that does not exist; (4) 27 of our weapons were MADE with a
  head below their ConditionMax (Damascus Rok Hatchet 13 of 26 = never
  sharper than half) and vanilla spears kept their old head; (5) Jade in MP
  changed only the client's copy.
  * `shared/HARMONIE_TWA_WeaponState.lua` (TWAWeaponState = WS): settle
    (max condition + head max + amounts together; `follow` = new amount: a
    new copy -> the kept one minus what it lost while cut, a gem -> + the
    same as the max, 0 stays 0), ensure (a new OBJECT with gems gets its
    values: WS.applied by id + object + gems), seen (tooltip, before the
    game's render), md.TWA_GemCond = { c, cm, h, hm, s } written by the
    AUTHORITY only (G.snapshot; in hand every second, carried every 5 s in
    TWABagUp.maintain's walk), guard (server: a drop of 3+ exactly onto the
    script's max = a cut copy pushed by a client -> kept values back), push /
    applyState ("weaponState" to the owner after a gem, re-grade, debug op,
    login, restore), edge (Jade on the server, once a second; SP keeps
    HARMONIE_TWA_GemEdge.lua).
  * The free restore: WS.carried -> WS.fill once per weapon made in TWA
    (grade / CraftedBy / our item type; broken ones too, never unfinished
    or plain vanilla ones), mark md.TWA_Full1823 (Finish sets it on new
    weapons; WS.done guards a mark lost with an old ModData copy). Weapons in
    boxes get it when they are first carried. MP: only after that client said
    "weaponReady". Halo IGUI_TWA_WeaponsFull (%1 count), log line per weapon.
  * `client/HARMONIE_TWA_WeaponView.lua`: weapons in the inventory / loot
    window (OnRefreshInventoryWindowContainers "end"), and syncItemFields
    wrapped (varargs) so a cut copy is never sent.
  * `tools/fix_heads.py`: every weapon script with a head has HeadCondition =
    HeadConditionMax (35 changed, only up). Run it after gen_ragnarok.py /
    fix_spears.py.
  Mock test: scratchpad test_wstate1823.py (53 checks, Java-like items).
- LWS 1.8.0 + ENE 1.6.0 (owner 2026-12-24): the BATTERED GIFT BOX ("กล่องของขวัญ
  บู้บี้"), the Peeking Glasses, 71 vanilla costume pieces, the red-glow buck.
  * Costumes: `tools/costumes.py` (id, set, slot, VANILLA ITEM, names; SETS =
    tier). Model, pictures and colours are read from the game's scripts in
    mods/scripts.zip -- a wrong vanilla name stops the generator (1.7.1's Santa
    hats had a model name that does not exist: the game's is Hat_SantaHAt).
    A piece has `like` + `costume`; its script has NO ClothingItem: the game
    keeps one item type per model (last loaded wins) and would dress zombies
    in our protect-nothing piece. `LWS_LookCheck.lua` puts the vanilla item's
    loaded model on our scripts (setClothingItemAsset; DoParam does nothing
    after OutfitManager.init) at boot / OnInitWorld / OnGameStart /
    OnServerStarted and before S.ensure makes one. WorldGuard twin = `like`.
  * Gacha items GiftBox / PeekGlasses (category "gift", use = { gift = ... };
    G.use refuses them). Rules `shared/.../LWS_GiftRules.lua` (tiers coal 1,
    common 50, rare 30, epic 14, legend = buck 5; sandbox GiftCoal / Common /
    Rare / Epic / Buck = weights over their sum; tier > set > piece > colour).
    Server `LWS_Gift.lua`: GiftOpen rolls 3 ONCE into o.gift (closing /
    relog = the same three), GiftPeek uses one pair (GiftPeekBoxes 1),
    GiftPick uses the box; contents are never sent before a pick / a peek.
    Coal = a real Base.Charcoal. Admins: AdminGift { what, n, owner | all,
    offline }, AdminGiftList.
  * Window `client/.../LWS_GiftUI.lua` (LWSGiftUI): 960 x 600 virtual pixels on
    a full-screen panel, phases wait / choose / lift / suspense / show; the
    light climbs CLIMB[tier] steps; music muted per computer in
    HARMONIE_LWS_Gift.txt. Art tools/gen_gift_art.py, sounds
    tools/gen_gift_audio.py (public-domain carols + our own suspense track,
    all synthesised) -- both with /usr/bin/python3 (numpy + Pillow). Texts
    tools/texts_gift.py (IGUI_LWSGB_*).
  * Buck: piece Pet_RedBuck, type lwspet_buck, kind "deer": the game's own
    stag (animset "buck"); LWS.isBigKind = horse distances, no raccoon
    animations / animalSpeed; the MP client's walk driver skips it (the game
    sets bMoving on a client's copy itself). Eats plants. Red light:
    `client/.../LWS_PetGlow.lua`, one IsoLightSource per buck near you, made
    again when it changes square (sandbox DeerLight, DeerLightRadius 7).
  * ENE admin tab "gifts" (`EVT_WindowGifts.lua`, WIN.ADMIN_TABS; also in the
    HARMONIE debug menu): box / glasses, how many, everyone online, offline
    too (second click), one player. Only the UI: LWS's server gives.
  Mock tests: scratchpad test_gift180.py (50), test_evtgift160.py (42);
  previews gift_shots.py + gift_preview.py. test_lwssanta171.py is replaced
  by them (it wants a ClothingItem in the scripts). Not run in the game yet:
  setClothingItemAsset from Lua, the buck's petting pose ("ram") and its light.
- LWS 1.8.1 (owner 2026-12-24, after seeing 1.8.0): (1) the boxes NOT picked
  are never revealed (GiftResult carries only { i, box, cookie }); (2) "no
  other vanilla things as fashion than the ones I named": 18 generic pieces
  out (aviators, sheriff, jeans, sandals, boots, leather gloves / coat,
  coveralls, robes, amber, antlers...) -> 53; a costume piece must BE that
  costume's own item in the game (the mummy, which has none, keeps the rag /
  cotton wraps); (3) every box also gives 1 Base.CookieChocolateChip
  (R.COOKIE); (4) the room moves: gen_gift_art.py room() saves layers (room
  with a hole for the window, night, walker 0-3, tree 0-4, sock, flame) and
  LWS_GiftArt.lua (positions, bulbs + their lean); tree, night and boxes
  shift with the mouse; (5) the peek cloud shows ONE line (W:line1: smaller
  font before cutting), tier = the line's colour.
- LWS 1.8.2 (owner, same day): point (2) of 1.8.1 is TAKEN BACK -- the 18
  generic pieces are in again (71), and a box rolls set > piece again.
- LWS 1.8.3 (owner 2026-12-24): (1) the glasses are a PICTURE on the floor of
  the gift room (W:glasses), no button; (2) one pair works 2 times (sandbox
  GiftGlassesUses): putting a new pair on takes the item, its other looks
  wait in o.giftLooks (sent as `spare`), GiftPeekBoxes default 2; (3) 12 box
  designs (gen_gift_art.py BOXES: paper, pattern, `feat` drawn by features(),
  `anim` idle pictures box<k>_2 / _2b / _2c): eyes, bloody hand, fingers,
  mouth, bandage, pumpkin, bite + bone, biohazard slime, claws, spider,
  stitched skin. The SERVER picks three different ones per session (g.looks),
  not tied to the content. A new design: add it to BOXES, rerun, R.LOOKS.
- ENE 1.7.0 + LWS 1.8.4 (owner 2026-12-24): player tab "mygift" ("Open
  gifts", W:renderMyGift in EVT_WindowGifts.lua) in the event window: opens
  LWSGiftUI directly, shows boxes / looks left / odds; hidden without LWS
  1.8+ (E.giftsOn, WIN.tabOn). LWS's gacha tab still opens boxes too (the
  event window may be hidden from players: PublicEvent). GachaState carries
  `looks`. Debug menu: one line for boxes, one for glasses, each opens the
  admin Gifts tab with that item picked; its buttons name the item.
- ENE 1.8.0 (owner 2026-12-24): the window opens on "Open gifts"
  (WIN.firstTab; the tree's own right-click still opens "goals"); second tab
  "swap" = trade event items for Peeking Glasses: def.swaps of the event +
  shared `EVT_Swap.lua` (server op "swap" { ev, id, n }): 20 garlands / 10
  toys / 5 balls / 2 Santa hats = 1 pair, 1 star = 10 (sandbox SwapNeed* /
  SwapStarGives, 0 = off). Same item rules as giving (E.carried: event drops
  only, no favourites / worn); no tree or distance needed. Window 1120 wide.
- RNR 1.17.0 (owner 2026-12-25: "do the plan" for the 50 Actives + "abilities
  that hardly do anything"): (1) shared/RNR_Power.lua K.POWER = stronger
  numbers by dial name (139; files and D_ texts keep the old ones, `d.text`
  in RNR_Tune.lua is what the text says and is swapped for the one in use;
  K.NUMTEXT = short texts with such numbers, K.T is wrapped for them);
  K.INSIGHT = 36 "only shows something" abilities also give InsightXP (20 %)
  more XP in their two skills (flag K.addingXP, shared with Lifestyle).
  (2) shared/RNR_Cast.lua FX.CAST: seconds, anim, loop / go sound, emote,
  noise, things {icon, need, test}, q (material / tools), pay, pre, after,
  game. FX.lack adds FX.extra; FX.ready = every check before the use; the
  server keeps mem.cast (S.H.cast at the start, FX.worked at the end: 65 % of
  the time must have passed). Aim / sneak / sit: getter OR args.say of the
  player's own game (servers may be behind). (3) client/RNR_Act.lua: own
  action class, sounds, gestures, chime "ready again", switch in the
  Abilities tab; client/RNR_Hone.lua: Master Edge = 3 strokes (150-180).
  (4) follow-ups: phalanx +2 s per 3 zombies hit (30 s most), Big Show /
  Masterwork end when the music stops, Big Show +30 s once, lullaby half
  without an instrument. (5) own sounds are computed by tools/sounds_rnr.py
  (numpy) -> media/sound/RNR_*.wav + scripts/RNR_sounds.txt.
  Sandbox: StrongAbilities, InsightXP, ExtraNeeds, CastPercent, AbilitySounds,
  AbilityNoise. New Active: add its line to FX.CAST. NOT tried in the game:
  animations and sounds in MP, posture on a server.
- RNR 1.17.1 (owner 2026-12-26: the lines of passives are too small, make them
  adjustable, a clearer indicator than text): RNR_Hud.lua lines in 4 sizes
  (pref hsz, default 2), darkness hbg, hidden lines hno; danger rows beat, new
  rows light up. A line's fn may return a 5th value `alert` = { kind =
  "danger" | "guide" | "row", z | x,y, icon, d }: client/RNR_Alert.lua draws an
  arrow beside the character, red light at that side of the screen and plays
  RNR_Alert (prefs aar / aed / asn). Its panel is 1 x 1 at 0,0 and draws outside
  itself so that it takes no clicks. Settings window: click (no drag) on the
  gold bar or the "!" button in the Abilities tab. Pictures: tools/alert_rnr.py.
  C.setPref writes only the keys in its list: a new pref must be added there
  (the sound switch of 1.17.0 was not kept for that reason).
- RNR 1.18.0 (owner 2026-12-26): an ultimate = gets you out of a tight spot on
  the road (fight, escape, hold on, help the others). 26 of 38 are new:
  shared/RNR_Survive.lua (numbers V.*). The old 26 ultimates went to step 4 as
  Active or craft and stay outside the common limits (K.BIG / K.isBig, use
  isBig, not isUlt, where strength is counted). To make room 26 small passives
  were merged into a neighbour: K.MERGED[old id] = host, K.ABILITY and K.has
  understand the old id, each keeps its own FX.def; therapist.read_mood is gone
  (steady_heart). Old characters: S.JOBS 18, S.newJobs / S.newPaid (the old
  ultimate stays, the new one comes with it).
  * Others: FX.did sends "fx" to everybody within FX.HEAR 25 tiles (sandbox
    SkillsHeard); each computer plays it at the caster with playSoundLocal.
    addSound is never called: no zombie hears an ability. FX.receive(q, ab,
    from, sec) = "somebody's ability reached you" (card + RNR_Got); d.aura =
    fn -> tiles does it for everyone who walks in ("got") or out ("gotOff").
  * Borders: FX.ring(ability, fn, hold, sec) -> client/RNR_Aura.lua, 48 quads
    from isoToScreenX/Y (pref arn). hold = stays where it was laid.
  * Crafting: every type C ability is in ONE window (client/RNR_Bench.lua),
    opened by right-click on the ground; BN.KIND = its group. Crafts with a
    cooldown go in no slot, they are asked by name (args.ab, only type C).
    BN.both = makes AND works in (master_alloy). Quick crafts of the field are
    Actives: shared/RNR_Quick.lua N.quick.
  * The lines of passives: default size 1, the whole panel drags (not while
    aiming), nine places in the settings. Spear: good distance from 45 % of the
    reach on (J.FAR), the sign comes J.LEAD 0.7 tiles earlier.
  * tools/sounds_rnr.py: 33 layered sounds, 44.1 kHz. Mock test: scratchpad
    test_rnr1180.py. NOT tried in the game: zombies losing their target for
    good, border on upper floors, planks / fire / tyres in MP, the sounds.

## How to Survive LITE (HARMONIE_HowToSurviveLite, 2026-12-25)
- **0.5.0 (owner 2026-12-26): no stages. 22 illnesses, each stands for itself**
  (id = key of H.ILLS, one gauge, bar, moodle `HTSL_<Option>` and switch
  each). Names are English in every language (owner), all other text is
  translated. List and conditions follow the full mod (HARMONIE_HomeMedic);
  its chances became gauge points. Left out: AHTR (no transfusion in the
  game) and Knox (the zombie infection is never touched).
- Rules: gauge 0..100 = a Modern Status bar (HTSL_Bars.lua); full = ill and
  0 again, full again while ill = the time starts over. An illness lasts a
  fixed time. TREATED = treatment (medicine or rest, never the clock) took off
  50 % of the whole time. Time over + untreated = its `next` starts too and
  this one starts over; no `next` (or switched off) = well. next: common_cold
  -> pneumonia, gastroenteritis -> dysentery, wound_infection -> cellulitis
  -> sepsis. `unless` = its cause does nothing while one of those is there.
- Medicine never pushes an untreated illness over its end (stops at 1 h, the
  hours still count). Rest alone must be well above 1 h/h, or it only reaches
  50 % when it starts in the first minute (corpse_sickness, addiction = 2).
- Every treatment is its own MEDS row: kind, cd, gauge, ease {symptom = true}, easeH. How much it heals
  stands in H.ILLS[id].cure (heal is built from it). Modern pill during its cooldown = no
  effect, addiction gauge +35 (id `addiction`). Pills always start
  their cooldown, the rest only when it did something.
- Balance: pills best per hour, fresh herbs 12 h, dried / charcoal 8 h, food
  weak help. Test prints hours-to-well of each treatment alone ("!" = fails).
- Moodles: 22 illnesses + places HTSL_Cool1..14 / HTSL_Ease1..12 that borrow
  the item's icon with MF setPicture. Never one moodle per item.
- Vanilla effects of items are NOT touched: no item script is changed, eating
  and pills run the game's complete() first. "Use as medicine" on food calls
  the game's eatItem. Only our own timed action (things that are not food,
  bottles) gives our effect alone.
- Game illnesses (infected wound, food sickness, poison, cold) count once when
  they START (r.was), else they would restart the time every minute.
- Saves of 0.4 and older start with an empty state (st.v = 3).
- Where a cause comes from: per minute `look()` + S.CAUSE (wet + cold, open
  wounds, corpses within 10 tiles by age x mask every 5 game minutes, body and
  air temperature, sitting on earth, skin dirt,
  generator fumes building:isToxic, stress, tiredness); eaten things S.intake
  (rotten, stale, burnt, raw, game or pork, poison, coffee); falls / crashes S.watchFalls
  (500 ms: floor or speed lost AND health lost). FOOD_SICKNESS / POISON of
  the game -> food_poisoning or toxin_poisoning at once (bad food in the last
  12 h decides which; after dirty water neither, that is the dysentery gauge).
- S.CURED clears the game's own wound infection / food sickness / poison with
  ours; the ZOMBIE infection is never touched. A wound disinfected in the
  game's health window counts as treatment (S.dressing, alcohol / garlic up).
- E.refuse(st, group) = why using it would be a waste; the right-click and the
  action both ask it, so nothing is used up for no effect. MEDS flags: menu,
  noEat, keep, part. Bottles: H.SIP litres,
  refused when refilled with water (H.unfit).
- 0.3.0 (owner): dirty water (S.wrapDrink: taint read in new(), counted in
  complete()), food with dirty hands, blood and rubbish around (S.scan, `trash`
  sprites except bins, rotten food on the floor; outdoors x 0.3) feed
  gastroenteritis / scabies / corpse_sickness. New illness radiation, ONLY with THIS WORLD IS DIE:
  S.radiation reads its store and zone functions, never writes. st.dust = dust
  on the skin without a suit, until washed (S.dust sets dirt 0.15 so the game
  offers a wash; dirt gone = washed), soap from the menu, or rain.
- `HTSL_Data.lua` H.MEDS / H.ILLS = everything about an illness or medicine;
  a new illness also needs a cause in `HTSL_Server.lua` S.CAUSE[id] (-> gauge
  per hour, ill at once?), a sandbox switch (H.DEFAULTS + texts_htsl.py SB),
  texts and a picture (tools/gen_htsl_art.py). `HTSL_Engine.lua` = the rules
  on plain tables. Do not put game calls in it.
- Effects = the strongest, not the sum; health floor 50 % (owner, 0.7.1). 0.7.0 (owner): relief
  STOPS its symptom completely for easeH hours (no strength any more), same
  cooldown. easeH is always shorter than cd (owner, 0.7.2: about 2/3 of it), so
  one treatment alone never keeps a symptom away for good. Falling health starts again at the health of that moment (env.hp).
- Time = hours played, at most 1 h a step (offline / sleep lag never counts).
- The authority keeps the state in S.live[player] and writes it back into
  modData each minute (a client's own modData cannot overwrite it). MP packets:
  "state" on change + every 10 game minutes while ill; "say"; "noCold".
- The game's own cold is taken over (ours at once, the vanilla one cleared).
- 0.6.0 (owner: "make this summary a guide in the game"): client/HTSL_Guide.lua,
  one window (right-click the world, or a key in Options > Mods, none by
  default; ESC closes). Pages ills / syms / meds / rules, all linked. It reads
  H.ILLS, H.MEDS, E.* and the sandbox, so a new illness or treatment shows up
  by itself; only the cause is words (the sandbox tip in texts_htsl.py). Rules
  changed = change IGUI_HTSL_G_Rule1..9. build() once a second -> list of
  things to draw, render() draws the visible part.
- 0.8.0 (owner): the window also opens with a movable icon (client/HTSL_Icon.lua;
  place in Lua/HARMONIE_HTSL_icon.txt as a part of the screen; off in Options >
  Mods) and starts on the page "me" = the state of you and of players near you.
  Others: client command "look" every 2 s while that page is open -> server
  S.look measures the distance itself (sandbox StatusRange, tiles, same floor,
  default 3, 0 = off), leaves out dead / invisible players, answers "near" at
  most once a second. Never let the client say who or how far.
- 0.8.1 (owner): god mode (isGodMod) = no effects at once, everything cleared
  after 2 s (S.watchGod, on the 0.5 s tick); doses, falls and the debug options
  do nothing meanwhile. Before: the game reset the stats, we set them again each
  minute, so its moodles blinked. isInvulnerable is NOT looked at.
- 0.8.3 (owner: "debug must work on yourself and on others"): debug commands take
  `who` = H.idOf(player); the server checks the admin and finds the player among
  everybody online. The debug page lists them all ("look" with all = true, admins
  only); the hub's Player: <name> menu has our options too (N.debug's target).
- 0.8.2 (owner): page "debug" in the guide window, only when H.isAdmin (admin or
  -debug): the options of N.debug (HTSL_Menu.lua) as buttons + your state.
- OPEN: Modern Status "fill hidden gaps" does not skip our empty bars (we only
  do not draw them). Its GitHub copy (Nov 2025) has no matrix; the files of the
  installed version are needed before HTSL_Bars.lua is changed.
- Texts + sandbox: edit tools/texts_htsl.py and run it, never its outputs.
- Mock test: scratchpad test_v7.py (137 checks a language: SP EN / TH, MP server,
  client). NOT run in the real game yet: stat scales, body TEMPERATURE, getDeathTime, the health ceiling, both
  dose hooks in MP, isToxic, getDeadBodys, skin dirt on the server, falls in
  MP, whether PAIN set by us holds, fluid type names, the bars, setPicture.
