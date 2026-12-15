# Spec: BagChecker — Inventory Checklist (WoW: Forever addon) — V1

Addon name: **BagChecker** (also the GitHub repo, AddOns folder, `.toc` and SavedVariables name). Renamed from "RaidReady" on 2026-12-12, and from "BagCheck" on 2026-12-14 (the name was taken on CurseForge), both before any release; old saved data is not migrated.

## Objective

A lightweight addon for **World of Warcraft: Forever** (launched Nov 2026; client 1.60.x, internal game type "Camelot"). Players keep personal lists of items they want to carry and see at a glance whether their bags hold enough of each. Typical uses are raid consumables and crafting materials.

**User:** anyone who wants to stock up on items before an activity: a raider before raid night, or a crafter gathering materials.

**Success looks like:** open bags → a panel docked to the bags shows each tracked item, grouped under the lists you made, coloured red / yellow / green by how many you carry versus your target.

### User stories

1. **Panel follows bags.** When I open my bags, the checklist appears docked to the left of the bag window (the combined bag, the leftmost open bag, or the Baganator / Bagnon inventory window; flips to the right if it would go off-screen). Works with Blizzard bags (Combined Bags on or off) and with the Baganator and Bagnon addons. When I close my bags, it hides.
2. **Starts empty.** On first use the panel shows only an **Add item** button at the top (plus a short "nothing tracked yet" hint).
3. **Add an item.** Clicking **Add item** opens a second window where I:
   - search for an item and see results with **icon + name**. Results come from items in my bags and from the bundled item database (consumables, reagents including class spell reagents, trade goods and stackable quest materials), filtered by name as I type. I can also shift-click an item link (from chat, the AH or a tooltip) into the search box, or type an item ID, for anything else;
   - pick one result;
   - set a **minimum amount** (default 1);
   - tick zero or more **lists** it belongs to. If I tick none, it goes in **General**. I create lists by typing a name, or by picking from presets: Forever's raids and the professions.
   - save, and the window stays open for the next item: the selection and minimum clear, the ticked lists and the search stay, and the cursor returns to the search box. *(Added 2026-12-14; editing an item from the checklist's right-click menu still closes the window on save.)*
4. **Status colours.** Each row shows icon, name, `have / min`, coloured:
   | State | Rule | Colour |
   |---|---|---|
   | Missing | count = 0 | red |
   | Low | 0 < count < min | yellow |
   | Stocked | count ≥ min | green |

   Only a minimum is tracked; there is no maximum.
5. **Grouped by list.** The panel shows a section per list that has items, in my list order (the order I created them, unless I've moved or sorted them), then a **General** section. An item in two lists appears in both sections.
6. **Maintain the list.** Right-clicking a row lets me edit it (change min / lists) or remove it.
7. **Live counts.** Counts update while the panel is open when I loot, use, buy, or move items.
8. **Persistence.** My lists survive /reload and logout. Each character has its own lists.
9. **Manage lists.** I can rename or delete a list by right-clicking its section header on the checklist, or its name in the Add window's list section (which also reaches lists that have no items yet). *(Added 2026-12-13.)*
   - **Rename** asks for the new name. Rules are the same as for new lists: not empty, not "General", and not the name of another list (case-insensitive). Items keep their place under the renamed list.
   - **Delete** asks *Are you sure you want to delete the "<list>" list?* If some items are tracked *only* in that list, the popup lists them, one per line (up to 10, then "...and N more"), asks *Move these items to another list or delete them altogether?*, and I choose each time: **Move items to General** (keep tracking them), **Remove items and list** (stop tracking them) or **Cancel**. Items that are also in other lists just lose this list either way. A list with no such items gets a plain Delete / Cancel.
   - **Move up** / **Move down** move the list one place; they only appear when there's somewhere to move. From a checklist header, a move passes over lists with no items (they aren't shown there). **Sort A-Z** sorts all lists alphabetically (ignoring case) once; moving still works afterwards. The order is saved and used by both the checklist and the Add window. *(Added 2026-12-14.)*
   - "General" itself is not a real list (it's the items with no list), so it can't be renamed. Its header's right-click menu has only **Delete**, which lists its items the same way and offers **Remove items and list** (stop tracking them) or **Cancel**; there's nowhere to move them. General comes back the next time I add an item with no list.
10. **Hide and show with bags open.** The docked panel has a close (X) button. Closing it leaves a small **BagChecker** tab attached to the bag window; clicking the tab brings the panel back. `/bc toggle` with bags open does the same toggle, and `/bc show` / `/bc hide` do each half. The choice is remembered (across sessions) the next time I open my bags. *(Added 2026-12-13.)*
11. **Move the panel.** I can drag the panel by its title bar to anywhere on screen. It then stays at that spot (remembered across sessions) instead of docking, but still shows and hides with my bags. Right-clicking the title bar and choosing **Dock to bags**, or `/bc reset`, docks it back. *(Added 2026-12-13.)*

## Tech Stack

- **Language:** Lua 5.1 (WoW dialect: no `goto`, no `//`, no bitwise ops — use `bit`; no `require`/`io`/`os`). Load order is set by the `.toc`.
- **Client API family:** modern Mainline (retail-style) client, **not** Classic. Classic globals like `GetItemInfo` are gone; use `C_Item.*`, `C_Container.*`.
- **TOC:** `BagChecker.toc` with `## Interface: 16001`.
- **UI:** plain Lua-created frames (`CreateFrame` with `BackdropTemplate`, `ScrollBox`/`ScrollFrame` for lists). No XML unless needed. No external libraries (no Ace3) in V1.
- **Persistence:** `## SavedVariablesPerCharacter: BagCheckerDB`.
- **Item database:** a second, load-on-demand addon, `BagChecker_Data` (`## LoadOnDemand: 1`, `## Dependencies: BagChecker`), defines the global `BagChecker_ItemDB`, a name → item ID table generated from the client's data files. Added by [SPEC-item-database.md](SPEC-item-database.md).
- **Dev tooling (local only, not shipped):** LuaJIT, `busted` (unit tests), `luacheck` (lint).

### Key APIs (confirmed in-game 2026-12-12: client 1.60.1 build 71346, interface 16001, WOW_PROJECT_ID 18)

| Need | API |
|---|---|
| Count in bags | `C_Item.GetItemCount(itemID)` (bags only, no bank) |
| Name / icon | `C_Item.GetItemInfo`, `C_Item.GetItemIconByID`; async load via `C_Item.RequestLoadItemDataByID` + `ITEM_DATA_LOAD_RESULT` |
| Scan bags (for search) | `C_Container.GetContainerNumSlots`, `C_Container.GetContainerItemInfo` |
| Count changes | `BAG_UPDATE_DELAYED` event |
| Bag open/close | `hooksecurefunc` on `ToggleBackpack`, `ToggleBag`, `OpenAllBags`, `CloseAllBags`, `OpenBag`, `CloseBag`, `ToggleAllBags` (all fire on Forever, with or without Baganator). On the next frame, find a **visible** dock target: `ContainerFrameCombinedBags`, then `ContainerFrame1..N` (7 exist), then a Baganator/Bagnon inventory window (found by name with `EnumerateFrames`, cached, at most one scan per second). While the panel is shown, re-check 5×/s to catch Escape and re-flowing bags. |
| Save | `ADDON_LOADED` (init DB), SavedVariables |
| Item database | `C_AddOns.LoadAddOn("BagChecker_Data")` on first name lookup; `C_AddOns.IsAddOnLoaded` to check (confirmed in-game 2026-12-13) |
| Name → ID lookup order | bags → `BagChecker_ItemDB` → client cache (`C_Item.GetItemInfoInstant` / `GetItemInfo`) for items newer than the database |

All of the above were present in the `/rr probe` run; the Classic globals `GetItemCount`/`GetItemInfo` are gone, as expected. Live check: `C_Item.GetItemCount(6948)` returned 1 and `GetItemIconByID` returned 134414. Baganator's backpack window on Forever is `Baganator_SingleViewBackpackViewFrameblizzard` (the suffix is the skin name); docking to it is confirmed in-game. The Bagnon window name is a pattern guess (`^Bagnon` + "inventory"), not yet verified.

## Data Model

```lua
BagCheckerDB = {
  version = 1,
  lists = { "Hyjal Summit", "Alchemy" },        -- ordered; user-created (typed or picked from presets)
  items = {
    [ITEM_ID] = { min = 5, lists = { ["Hyjal Summit"] = true } }, -- empty lists => General
  },
  panel = {                                      -- added 2026-12-13; Init fills it in if missing
    hidden = false,                              -- closed with X / tab, or /bc toggle / show / hide
    pos = nil,                                   -- nil = docked; or { point, relPoint, x, y } on UIParent once dragged
  },
}
```

- Lists start **empty**. Presets are suggestions only, offered in the Add window and never seeded automatically:
  - Raids: Barrow Deeps, Hyjal Summit, Onyxia's Lair.
  - Professions: Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Fishing, Herbalism, Leatherworking, Mining, Skinning, Tailoring.
- "General" is reserved and can't be used as a list name. List names are unique, compared case-insensitively.
- Renaming a list updates its entry in `lists` (keeping its position) and the key in every item's `lists` set. Deleting removes both; items left with no lists fall back to General, or are removed if I chose **Remove items and list**.
- Name and icon are **not stored**; they're looked up from the client cache (keeps data small and localisation-safe).
- Status is pure: `status(count, min) -> "missing" | "low" | "stocked"`.

## Commands

```bash
# One-time: put the LuaRocks tools on PATH
export PATH="$HOME/.luarocks/bin:$PATH"

# Unit tests (pure logic: status, data model, grouping, docking choice, search filtering)
busted

# Lint
luacheck src/ spec/      # settings in .luacheckrc

# "Deploy" to the game for manual testing (macOS default install). Restart WoW after .toc changes.
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/BagChecker"

# In-game
/bc                    -- list commands (same as /bc help). Also /bagchecker
/bc toggle             -- bags open: hide/show the panel (remembered). Bags closed: toggle a floating panel. Short form: /bc t
/bc show               -- show the panel (remembered). Bags closed: open a floating panel
/bc hide               -- hide the panel (remembered; the bag-side tab brings it back). Closes a floating panel
/bc reset              -- dock the panel back to the bags after it was dragged away
/bc help               -- list commands
/bc add <item> [min] [list name]   -- item = name, [name], item ID or shift-clicked link.
                                   -- Names work for items in bags or in the client cache.
/bc remove <itemID>
/bc probe              -- API/frame report (dev)
/bc probe frames       -- list visible Baganator/Bagnon windows (dev)
```

```bash
# Regenerate the item database after a game patch (see tools/itemdb/README.md)
tools/itemdb/setup.sh      # once
tools/itemdb/generate.sh
```

## Project Structure

```
BagChecker/
  BagChecker.toc          → addon manifest (Interface, SavedVariables, file order)
  src/
    Core.lua            → namespace, event dispatch, ADDON_LOADED/DB init, slash command
    Data.lua            → DB access: items, lists, presets, grouping (pure)
    Status.lua          → count → status/colour logic (pure)
    BagHook.lua         → bag open/close detection and dock-target choice
    ChecklistFrame.lua  → bag-docked panel
    Rows.lua            → sections → display rows (pure)
    ItemDB.lua          → name lookup + search over the bundled database (pure) and on-demand loading
    ItemCache.lua       → names, icons, counts, async load, name → ID lookup order
    Commands.lua        → /bc add, /bc remove (parsing is pure)
    Search.lua          → bag-scan search source for the Add window (planned)
    AddFrame.lua        → "Add item" window (planned)
    Probe.lua           → dev diagnostics (/bc probe)
  spec/                 → busted tests with a small WoW API stub
BagChecker_Data/          → second addon folder (linked into AddOns separately)
  BagChecker_Data.toc     → LoadOnDemand, depends on BagChecker
  ItemDB.lua            → GENERATED name → ID table (BagChecker_ItemDB)
tools/itemdb/           → dev-only generator (not shipped); see its README
SPEC.md, SPEC-item-database.md, tasks/
```

## Code Style

```lua
local ADDON_NAME, ns = ...          -- shared addon namespace; no new globals except the DB

local Status = {}
ns.Status = Status

function Status.Get(count, min)
    count = count or 0
    if count <= 0 then return "missing" end
    if count < min then return "low" end
    return "stocked"
end
```

- `local` everything; the only globals are `BagCheckerDB`, the panel frame name and the slash command.
- PascalCase modules/functions, camelCase locals, UPPER_CASE constants.
- WoW API calls live in thin adapters so `Data`, `Status`, docking choice and search filtering stay testable outside the game.
- 4-space indent, no trailing whitespace; luacheck clean.

## Testing Strategy

- **Unit (busted, outside the game):** `Status.Get` boundaries; add/edit/remove; lists and presets; General vs multi-list grouping; ordering; dock-target choice; search filtering; DB init from empty or nil.
- **In-game manual checklist** (no automated harness exists for the WoW client), run before each release:
  1. Fresh install → bags open → panel shows only the Add button.
  2. Add item with 0 / 1 / ≥min in bags → red / yellow / green.
  3. Item in two lists appears in both sections; item in no list in General.
  4. Use/loot/move item → colour updates without reopening bags.
  5. Close bags → panel hides. Docking works with Blizzard individual bags, Combined Bags, Baganator and Bagnon.
  6. `/reload` and relog → lists persist.
  7. Item not yet cached → row fills in name/icon once loaded (no Lua error).
  8. Open bags in combat → no "action blocked" / taint errors.
  9. Rename a list (from a header and from the Add window) → items follow; duplicate or "General" names are refused.
  10. Delete a list with items only in it → the popup lists those items; **Move items to General** keeps them under General; **Remove items and list** stops tracking them; Cancel changes nothing. Items also in another list stay there. Deleting **General** lists its items and offers only **Remove items and list** or Cancel.
  11. Close the docked panel with X → the tab appears on the bags; tab, `/bc toggle` or `/bc show` brings it back and `/bc hide` hides it; the choice survives closing bags and `/reload`.
  12. Drag the panel away → it reopens there with the bags, across `/reload`; **Dock to bags** / `/bc reset` docks it again.
  13. **Move up** / **Move down** on a header or in the Add window → the list moves one place (on the checklist, past hidden empty lists) and the order survives `/reload`; **Sort A-Z** sorts all lists; General stays last.
- Enable `/console scriptErrors 1` during testing; zero Lua errors is a release gate.

## Boundaries

- **Always:** keep logic in testable pure modules; run `busted` and `luacheck` before committing; guard against nil item data; only touch our own frames.
- **Ask first:** adding libraries (Ace3, LibDataBroker, etc.); supporting bag addons beyond Baganator and Bagnon; changing the SavedVariables schema after release; adding a bundled item database.
- **Never:** modify, re-parent, or set attributes on Blizzard or bag-addon frames (only anchor to them and post-hook global bag functions); call protected functions; add any combat automation; commit build artefacts or WTF/ SavedVariables files.

## Success Criteria

1. Addon loads on the Forever live client with no "out of date" flag and no Lua errors.
2. Panel appears within one frame of bags opening and hides when all bags close; it is visibly docked to the bag window (left side by default; flips if off-screen) for Blizzard bags, Baganator and Bagnon.
3. Fresh install shows an empty list with the **Add item** button at top.
4. Add window shows search results with icon + name; selecting one with a min and 0..n lists adds it to the correct section(s). Lists can be typed or picked from the raid/profession presets.
5. Row colours match the table in User Story 4 for every boundary case.
6. Counts refresh within ~0.5 s of a bag change while visible.
7. Lists persist across `/reload` and relog.
8. All unit tests pass; luacheck reports zero warnings.
9. Lists can be renamed and deleted from the checklist and the Add window, with the delete choice for items only in that list (manual checks 9–10).
10. The panel can be hidden and reshown while bags are open, and dragged to a remembered spot, both surviving `/reload` (manual checks 11–12).

## Out of Scope (Deferred)

- Bank / reagent-bank / alt counts — V1 is "what's in my bags now".
- Buff/aura checking (is the flask *active*?) — different problem, and aura data may be restricted in combat on Forever.
- Docking to bag addons other than Baganator and Bagnon; the floating panel (`/bc toggle` / `/bc show`) covers them for V1.
- Item database coverage beyond consumables, reagents, trade goods and stackable quest materials (gear, recipes, quest-bound items). Ask first.
- Localised item names (the database is enUS only).
- Sharing lists / group-wide checks of other players.
- Per-list minimums (one min per item in V1).
- Shopping list / auction house integration.
- Account-wide shared lists / profiles (V1 is per character).
- Maximum amount per item.
- Reordering lists (they stay in creation order). Renaming and deleting were added to V1 on 2026-12-13.
- Localisation beyond English UI strings.

## Open Questions

1. **Profession presets.** I assumed the classic profession set (listed above). Does Forever have any others, such as Jewelcrafting or Inscription, or fewer?
2. ~~**Deleting lists.**~~ Resolved 2026-12-13: rename and delete are in V1 (User Story 9).

## Decisions (resolved 2026-12-12)

- Search: bag contents + bundled item database (classes 0/5/7 plus stackable, not quest-bound class 12 items and stackable class 15 reagents, generated from the client) + shift-clicked item links + item IDs. (Database added 2026-12-13.)
- Sections are user-named lists, with raid and profession presets to pick from; nothing is pre-created.
- Green at count ≥ min; minimum only, no maximum.
- Edit and remove via right-click.
- Dock left of bags, flipping right when off-screen.
- One set of lists per character.
- Name: **BagChecker** (renamed from RaidReady, then from BagCheck on 2026-12-14 because CurseForge already had a BagCheck); start fresh, no data migration.
- Baganator and Bagnon docking are in V1 scope. Baganator confirmed in-game.
- (2026-12-13) Lists can be renamed and deleted, from the checklist headers and the Add window. Deleting asks each time whether items only in that list move to General or are removed.
- (2026-12-14) Lists can be reordered with Move up / Move down and Sort A-Z in the list menu, which change the saved order of `lists`; no saved-data change. Chosen over always-alphabetical (no custom order) and drag and drop (much more UI for few lists).
- (2026-12-14) General can be deleted from its header's right-click menu, to clear many items at once. It stays a derived section (items with no list), so deleting it stops tracking those items; no saved-data change.
- (2026-12-13) The docked panel has an X button plus a bag-side tab to reopen it; `/bc toggle` toggles it while bags are open. Hidden state is remembered.
- (2026-12-13) The panel can be dragged anywhere and keeps that spot (still tied to bags opening and closing); **Dock to bags** / `/bc reset` re-docks. Hidden state and position are per character, like the lists.
- (2026-12-14) A bare `/bc` lists the commands, so players can find them; the panel toggle moved to `/bc toggle` (short form `/bc t`), with `/bc show` and `/bc hide` added.
- (2026-12-14) At login (and after `/reload`) BagChecker prints one chat line: *BagChecker v<version> loaded. Type /bc for commands.* No option to turn it off for now.
- (2026-12-14) Licence changed from AGPL v3 to GPL v3 before first publishing: AGPL's network clause doesn't apply to a client addon, and GPL v3 is the common copyleft choice for addons. Copyright line names DanGunderson.

## Assumptions (surfaced)

1. Forever is a Mainline-API client; `GetItemInfo`-style globals are absent; Interface is 16001 (confirmed in-game).
2. V1 targets Blizzard bags in both modes (Combined Bags and individual bags) plus Baganator and Bagnon. Other bag addons are out of scope.
3. Counts are bags only.
4. One minimum per item regardless of how many lists it's in.
5. English-only UI.
6. Lists are stored per character, so a list made on one character doesn't appear on another.
7. Slash command `/bc` doesn't clash with another popular addon; `/bagchecker` always works.
