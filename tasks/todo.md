# BagCheck — Task List (formerly RaidReady)

Plan: [plan.md](plan.md) · Spec: [SPEC.md](../SPEC.md)

Commands used below:
- Tests: `busted` (needs `~/.luarocks/bin` on PATH)
- Lint: `luacheck src/ spec/`
- In-game: `/reload` with `/console scriptErrors 1` on

---

## Phase 1: Foundation

### - [x] Task 1: Addon skeleton + in-game API probe

**Description:** Create the minimal loadable addon and a `/bc probe` command. It reports the interface number, which bag frames exist (`ContainerFrameCombinedBags`, `ContainerFrame1..13`), whether `C_Item.GetItemCount`, `C_Item.GetItemInfo`, `C_Item.GetItemIconByID`, `C_Item.RequestLoadItemDataByID`, `C_Container.GetContainerNumSlots` and `C_Container.GetContainerItemInfo` exist, and prints a line whenever a bag frame shows or hides. This confirms the unverified APIs before we build on them.

**Acceptance criteria:**
- [ ] The addon appears in the AddOns list without an "out of date" flag
- [ ] `/bc probe` prints the interface number plus a present/missing line for each frame and API
- [ ] Opening and closing bags (B key, and individual bag slots) prints show/hide lines naming the frame

**Verification:**
- [ ] Manual check: you paste the `/bc probe` output and the open/close lines; I update the SPEC.md Key APIs table to match

**Dependencies:** None

**Files likely touched:** `BagCheck.toc`, `src/Core.lua`, `src/Probe.lua` (removed or kept behind `/bc probe` after Checkpoint A)

**Estimated scope:** S

---

### - [x] Task 2: Test tooling + Status module

**Description:** Install the dev tooling and add a minimal WoW stub for tests. Then build `Status.Get(count, min)` and its colour table test-first.

**Acceptance criteria:**
- [ ] `.busted`, `.luacheckrc` (std lua51, WoW globals declared) and `spec/wow_stub.lua` exist
- [ ] `Status.Get` returns missing for 0, low for 1..min-1, stocked for ≥ min (also checked for min = 1)
- [ ] `Status.COLORS` gives grey, yellow and green for the three states

**Verification:**
- [ ] Tests pass: `busted`
- [ ] Lint clean: `luacheck src/ spec/`

**Dependencies:** None (needs your OK to install the tools)

**Files likely touched:** `.busted`, `.luacheckrc`, `spec/wow_stub.lua`, `src/Status.lua`, `spec/status_spec.lua`

**Estimated scope:** S

---

### - [x] Task 3: Data module (per-character DB, lists, grouping)

**Description:** Pure data layer over `BagCheckDB`. It covers: init from nil, `GetPresets()` (raids + professions, suggestions only), `AddList(name)` (trimmed, no duplicates, case-insensitive), `AddItem(id, min, listSet)`, `UpdateItem`, `RemoveItem`, and `GetSections()`, which returns `{ {name, itemIDs}, ... }` in list creation order. Lists with no items are left out, and General comes last. An item in N lists appears in N sections. (Updated for lists in Task 4c.)

**Acceptance criteria:**
- [ ] Init on nil creates a version 1 DB with the presets; init on an existing DB doesn't duplicate presets
- [ ] Add, update and remove behave as specified; min is clamped to ≥ 1; an empty list set means General
- [ ] `GetSections()` ordering and multi-list duplication match the spec

**Verification:**
- [ ] Tests pass: `busted`
- [ ] Lint clean

**Dependencies:** Task 2 (tooling)

**Files likely touched:** `src/Data.lua`, `spec/data_spec.lua`, `BagCheck.toc` (SavedVariablesPerCharacter), `src/Core.lua` (call init on ADDON_LOADED)

**Estimated scope:** S

---

### Checkpoint A: Foundation
- [x] `busted` and `luacheck` green (29 tests)
- [x] Probe results recorded; spec updated with confirmed frame and API names
- [ ] Human review before UI work

---

## Phase 2: The checklist

### - [x] Task 4b: Dock to Baganator and Bagnon

**Description:** When bags open and no Blizzard bag window is shown, find an open Baganator or Bagnon inventory window and dock to it, using the same left/flip rules. `/bc probe frames` lists both addons' open windows so we can confirm the real frame names on Forever.

**Acceptance criteria:**
- [x] With Baganator on, opening bags shows the panel docked to the left of the Baganator backpack; closing hides it
- [ ] Same with Bagnon on (and Baganator off)
- [ ] With Baganator off, Blizzard docking still works as in Task 4
- [x] Unit tests cover the Baganator and Bagnon name matches and the fallback order

**Verification:**
- [ ] Tests pass: `busted`
- [ ] Manual check: paste `/bc probe frames` output with bags open; open and close bags with Baganator on, then with Bagnon on

**Dependencies:** Task 4

**Files likely touched:** `src/BagHook.lua`, `src/Probe.lua`, `spec/baghook_spec.lua`

**Estimated scope:** S

### - [ ] Task 4: Bag-docked panel (empty state + Add button)

**Description:** `BagHook` uses `hooksecurefunc` on `ToggleBackpack`, `ToggleBag`, `OpenAllBags`, `CloseAllBags`, `OpenBag`, `CloseBag` and `ToggleAllBags`. After any of them runs, it checks whether `ContainerFrameCombinedBags` or any `ContainerFrame1..N` is shown, then shows or hides our panel. This has to work with the Combined Bags setting both on and off. It anchors the panel to the left of the combined bag, or of the leftmost visible bag, and flips to the right if the panel would go off-screen. `ChecklistFrame` shows a title, an **Add item** button at the top (it prints "coming soon" until Task 6) and the hint "Nothing tracked yet". `/bc` toggles the panel standalone and draggable, as the fallback when there are no Blizzard bags.

**Acceptance criteria:**
- [ ] Panel shows and hides with the bags (all bags, and single bags), docked left, with Combined Bags both on and off
- [ ] Panel flips right when the bags sit at the left screen edge
- [ ] No errors when bags are opened in combat

**Verification:**
- [ ] Manual check: spec manual checks 1, 5 and 8

**Dependencies:** Tasks 1, 3

**Files likely touched:** `src/BagHook.lua`, `src/ChecklistFrame.lua`, `src/Core.lua`, `BagCheck.toc`

**Estimated scope:** M

---

### - [x] Task 4c: Rename to BagCheck and generalise beyond raids

**Description:** Rename to **BagCheck** (`/bc`, `/bagcheck`, `BagCheckDB`); "raids" become user-named lists with raid and profession presets; start fresh, no migration. Spec first, then the code, `.toc`, SavedVariables name, slash command, AddOns link and docs.

**Acceptance criteria:**
- [x] Spec updated with the new name and wording
- [x] No remaining "RaidReady" references in code (except history notes); tests and lint green
- [x] Addon loads in-game under the new name (confirmed 2026-12-12, docks to Baganator)

**Dependencies:** Tasks 4, 4b validated

**Estimated scope:** M

---

### - [ ] Task 5: Tracked item rows, colours, live counts

**Description:** `ItemCache` wraps the name and icon lookup, plus async loading through `ITEM_DATA_LOAD_RESULT`. `ChecklistFrame` renders `Data.GetSections()`: a section header per list, then rows showing icon, name and `have / min`, coloured by `Status`. Counts refresh on `BAG_UPDATE_DELAYED` while the panel is visible. The list scrolls when it is taller than the bags. Add the `/bc add <itemID> <min> [list name]` command.

**Acceptance criteria:**
- [ ] An item added with `/bc add` shows under the correct section(s) with the correct colour for 0, below min, and at or above min
- [ ] Looting, using or moving the item updates its row within ~0.5 s with the panel open
- [ ] An uncached item shows a placeholder, then fills in without errors; the list persists across `/reload`

**Verification:**
- [ ] Manual check: spec manual checks 2, 3, 4, 6 and 7 (using `/bc add`)

**Dependencies:** Task 4

**Files likely touched:** `src/ItemCache.lua`, `src/ChecklistFrame.lua`, `src/Core.lua`, `BagCheck.toc`

**Estimated scope:** M

---

### Checkpoint B: Checklist end to end
- [ ] Spec manual checks 1–8 pass using `/bc add`
- [ ] Tests and lint green
- [ ] Human review

---

## Phase 3: Add / edit

## Phase 2b: Item database ([SPEC-item-database.md](../SPEC-item-database.md))

### - [x] Task DB1: Spike: extract item tables from the local Forever install

**Description:** Install the .NET SDK. Build a throwaway console app in `tools/itemdb/` that uses TACTSharp to open the local CASC storage (product `wowf`) and extract `DBFilesClient/ItemSparse.db2` and `DBFilesClient/Item.db2`. Decode both with DBCD and WoWDBDefs, then print row counts and a few sample rows. If TACTSharp can't open `wowf` locally, try CascLib before reporting back.

**Acceptance criteria:**
- [x] Both tables decode without errors for build 1.60.1.71346
- [x] Item 6948 decodes as "Hearthstone"; counts per class 0, 5 and 7 are printed
- [x] Whether hotfixes (`DBCache.bin`) are applied is known and noted

**Verification:**
- [x] Manual check: spike output recorded below

**Results (2026-12-13):**
- Toolchain: .NET 11 SDK via `brew install dotnet` (the cask needs sudo; the formula doesn't). TACTSharp built from source (wowdev/TACTSharp @ 25fcdef), run with `DOTNET_ROLL_FORWARD=Major`. DBCD 2.3.1 from NuGet. WoWDBDefs `.dbd` files fetched from GitHub master.
- Extraction: `TACTTool -p wowf -d "/Applications/World of Warcraft" -m fdid -i <id>` reads build `WOW-71346patch1.60.1_Retail` locally in under 0.5 s. ItemSparse.db2 is FDID 1572924 (6.9 MB, WDC5); Item.db2 is FDID 841626 (0.3 MB, WDC5).
- Decode without hotfixes: ItemSparse 19,377 rows, Item 31,984 rows. Classes with names: 0 = 1,978, 5 = 46, 7 = 611 (2,635 total).
- With `_forever_/Cache/ADB/enUS/DBCache.bin` applied: ItemSparse 25,146 rows, Item 31,128 rows. Classes with names: 0 = 1,991, 5 = 46, 7 = 614 (**2,651 total**).
- Samples: 6948 Hearthstone (15/0), 13444 Major Mana Potion (0/1), 2589 Linen Cloth (7/5), 12363 Arcane Crystal (7/11).
- TACTTool writes a cache of decoded build manifests to `tools/itemdb/cache/` (~190 MB, git-ignored, safe to delete). It's not yet confirmed whether any of those came from Blizzard's CDN or all from the local install; check in DB2 by running with networking off.
- Note for DB2: hotfixes depend on what this client has received, so "byte-identical output" holds for the same build **and** the same `DBCache.bin`. The generator should record whether hotfixes were applied, plus the file's date, in the header.

**Dependencies:** None

**Files likely touched:** `tools/itemdb/*` (spike code), `.gitignore` (tool build output)

**Estimated scope:** M (mostly tool setup)

---

### - [x] Task DB2: Generator writes `BagCheck_Data/ItemDB.lua`

**Description:** Turn the spike into the generator. It filters to classes 0, 5 and 7, drops placeholder and test names, de-duplicates names (keeping the highest ID, others as alternates), sorts by name then ID, and writes a Lua file with a header giving the build and row count. Add a `README` in `tools/itemdb/` with the regenerate command.

**Acceptance criteria:**
- [x] Output is under 1 MB, and regenerating from the same build gives a byte-identical file
- [x] The header records the build and row count; a spot check of 10 known items is correct
- [x] The generator lives only under `tools/`; the output lives only under `BagCheck_Data/`

**Verification:**
- [x] Run the generator twice and `cmp` the outputs; `luajit -e 'dofile("BagCheck_Data/ItemDB.lua")'` loads

**Results (2026-12-13):**
- `tools/itemdb/setup.sh` + `generate.sh`; generation takes ~2 s.
- `BagCheck_Data/ItemDB.lua`: 2,482 names, 2,574 item IDs, 53 names with alternates, 77 placeholder names dropped (all reviewed), **187 KB**. Byte-identical across runs.
- Spot checks OK: Major Mana Potion 13444, Linen Cloth 2589, Arcane Crystal 12363, Elixir of the Mongoose 13452, Flask of the Titans 13510, Runecloth 14047, Thorium Bar 12359, Heavy Runecloth Bandage 14530, Mageroyal 785, Black Lotus 13468, Dense Sharpening Stone 12404. Hearthstone is correctly absent (class 15).
- **Deviation from the spec:** extraction is not fully offline. TACTTool calls Blizzard's version service (Ribbit) and CDN for a ~4 KB product config, because Forever's `.build.info` has no product-config entry. With the network blocked, TACTTool aborts. Item data itself comes from the local install. Accepted on 2026-12-13 (spec Decisions item 5).

**Dependencies:** DB1

**Files likely touched:** `tools/itemdb/*`, `BagCheck_Data/ItemDB.lua`, `BagCheck_Data/BagCheck_Data.toc`

**Estimated scope:** M

---

### - [x] Task DB3: ItemDB module, load-on-demand, lookup order

**Description:** Add `BagCheck_Data/BagCheck_Data.toc` (`LoadOnDemand: 1`, `Dependencies: BagCheck`). Add `src/ItemDB.lua` with pure `FindExact(name)` and `Search(query, limit)`, prefix matches first, working over a data table the data addon registers. Load the data addon on first use with `C_AddOns.LoadAddOn`. Change `ItemCache.FindByName` to check bags, then ItemDB, then the client cache. Add the second AddOns link.

**Acceptance criteria:**
- [x] busted tests on a small fixture cover exact, prefix, substring, case, limit and duplicate names
- [x] `BagCheck_Data` isn't loaded at login; it loads on the first name lookup
- [x] Existing tests still pass; lint is clean (80 tests)

**Verification:**
- [x] Tests pass: `busted`; lint clean
- [x] Manual check: on login, `/dump C_AddOns.IsAddOnLoaded("BagCheck_Data")` returns false; after `/bc add <name>` it returns true (confirmed 2026-12-13)

**Dependencies:** DB2

**Files likely touched:** `src/ItemDB.lua`, `spec/itemdb_spec.lua`, `src/ItemCache.lua`, `BagCheck.toc`, `BagCheck_Data/BagCheck_Data.toc`

**Estimated scope:** M

---

### Checkpoint DB: Item database works in-game
- [x] `/bc add <name>` finds a consumable you've never seen (Black Lotus; Forever-only Flask of Natural Accuracy)
- [x] No Lua errors; no noticeable hitch on first lookup
- [x] Spec delta success criteria 1–8 met; status set to implemented and folded into SPEC.md
- [x] Human review (in-game checks passed 2026-12-13)

---

### - [x] Task 6: Add window: search with icon + name

**Description:** `Search` has a pure part, `Filter(items, query)` (case-insensitive substring match) plus `ParseInput(text)`, which turns an item link, `item:12345` or a bare `12345` into an item ID. It also has an adapter that scans bags with `C_Container` and returns unique usable items. `AddFrame` holds a search box and a scrolling result list (icon + name). Typing filters the bag items. Pasting or shift-clicking a link, or typing an ID, shows that single item. Clicking a result selects it. The **Add item** button opens this window.

**Acceptance criteria:**
- [x] Typing filters bag items by name with icon and name shown
- [x] Shift-clicking an item link (bag, chat or tooltip) into the focused box, or typing an ID, shows that item as a result
- [x] Unit tests cover `Filter` and `ParseInput` (link, `item:` string, bare ID, junk input), plus `Merge` (bags first, no duplicates, limit)

**Note (2026-12-13):** search now also draws on the bundled item database, so typing a name lists items you don't own; bag matches come first, tagged "in bags". All bag items are listed, not only usable ones.

**Verification:**
- [x] Tests pass: `busted` (95)
- [x] Manual check: search, link and ID flows in-game (confirmed 2026-12-13)

**Dependencies:** Task 5

**Files likely touched:** `src/Search.lua`, `spec/search_spec.lua`, `src/AddFrame.lua`, `src/ChecklistFrame.lua`, `BagCheck.toc`

**Estimated scope:** M

---

### - [x] Task 7: Add window: minimum, lists, save

**Description:** Below the results, add a minimum number input (default 1, integer ≥ 1), a checkbox list of the character's lists, and a "new list" text box with a button plus a preset dropdown (raids and professions not already added). **Save** calls `Data.AddItem`, refreshes the checklist and closes the window. Adding an already-tracked item opens it in edit mode instead of duplicating it.

**Acceptance criteria:**
- [x] Saving with 0 lists puts the item under General; with 2 lists, under both
- [x] Creating a list (typed or from a preset) adds it to the checkbox list, and it persists across `/reload`
- [x] Save is disabled until an item is selected; invalid min is rejected

**Verification:**
- [x] Manual check: add three items covering General, one list and two lists; `/reload`; all three are still there

**Progress (2026-12-13):** code complete; `Data.ParseMin` and `Data.GetUnusedPresets` tested (98 tests). Presets use a small built-in popup rather than a dropdown template. `AddFrame.Open(itemID)` also opens an item for editing, ready for Task 8. In-game checks 1–6 passed 2026-12-13.

**Dependencies:** Task 6

**Files likely touched:** `src/AddFrame.lua`, `src/Data.lua` (if helpers are needed), `spec/data_spec.lua`

**Estimated scope:** S

---

### - [x] Task 8: Edit and remove via right-click

**Description:** Right-clicking a row opens a small menu with **Edit** and **Remove**. Edit opens AddFrame pre-filled, with the item locked and min and lists editable. Remove asks for confirmation (`StaticPopup`), then calls `Data.RemoveItem`.

**Acceptance criteria:**
- [x] Editing min or lists updates the row's section and colour immediately
- [x] Remove takes the item out of every section after confirmation; cancel keeps it
- [x] Changes persist across `/reload`

**Verification:**
- [x] Manual check: edit and remove flows in-game

**Progress (2026-12-13):** code complete. The menu is a small frame of our own (closes on a click elsewhere via `GLOBAL_MOUSE_DOWN` where available, and when bags close). Edit opens the Add window locked to the item. UI-only, so no new unit tests; 99 pass. In-game checks 1–7 passed 2026-12-13.

**Dependencies:** Task 7

**Files likely touched:** `src/ChecklistFrame.lua`, `src/AddFrame.lua`

**Estimated scope:** S

---

### Checkpoint C: Feature complete
- [x] All 8 user stories in the spec work in-game (22-check full pass, incl. Blizzard bags, Bagnon, colours, live counts, scrolling, persistence: passed 2026-12-13)
- [x] Tests and lint green (99 tests)
- [x] Human review

---

## Phase 3b: List management and panel controls (added 2026-12-13, SPEC.md User Stories 9–11)

### - [x] Task M1: Rename and delete lists in the data layer; panel settings

**Description:** Pure `Data` functions, tested first:
- `RenameList(old, new)`: same name rules as `AddList`; keeps the list's position; rewrites the key in every item's list set. Returns the canonical new name, or `nil` plus a reason (`missing`, `empty`, `reserved`, `exists`). Changing only the capitalisation is allowed.
- `ItemsOnlyIn(name)`: item IDs tracked only in that list (drives the delete choice).
- `DeleteList(name, removeItems)`: removes the list and the key from every item. Items left with no lists go to General, or are removed when `removeItems` is true.
- `Init` adds `panel = { hidden = false }` when missing (existing saves are kept); `GetPanel()` / `SetPanelHidden(bool)` / `SetPanelPos(pos or nil)`.

**Acceptance criteria:**
- [x] Rename: order kept, items follow, duplicate/"General"/empty refused, case-only change allowed
- [x] Delete: both item choices, multi-list items keep their other lists, unknown list is an error
- [x] An old save without `panel` loads with defaults; nothing else changes

**Verification:**
- [x] Tests pass: `busted`; lint clean

**Dependencies:** Task 8 · **Files:** `src/Data.lua`, `spec/data_spec.lua` · **Scope:** S

---

### - [x] Task M2: Rename and delete lists in the UI

**Description:** Right-clicking a section header on the checklist (not General) or a list name in the Add window opens a small menu with **Rename** and **Delete**, reusing the row menu's look.
- **Rename:** a `StaticPopup` with a text box, filled with the current name; a refused name prints why and keeps the popup's value unsaved.
- **Delete:** if `ItemsOnlyIn` is empty, a plain Delete / Cancel popup. Otherwise a popup saying how many items are only in that list, with **Move to General**, **Remove items** and **Cancel**.
- Afterwards the checklist and an open Add window refresh (ticked boxes follow a rename; a deleted list's box disappears).

**Acceptance criteria:**
- [x] Both entry points work; General has no menu
- [x] Delete offers the item choice only when needed; Cancel changes nothing
- [x] Changes persist across `/reload`

**Verification:**
- [x] Manual check: spec manual checks 9–10

**Dependencies:** M1 · **Files:** `src/ChecklistFrame.lua`, `src/AddFrame.lua`, new `src/Menu.lua` (shared right-click menu) and `src/ListMenu.lua` (Rename/Delete and popups), `spec/listmenu_spec.lua`, `BagCheck.toc` · **Scope:** M

*Done 2026-12-14: 122 tests pass, lint clean; in-game checks 9–10 pass (all 6 steps).*

---

### - [x] Task M3: Hide and show with bags open

**Description:** An **X** button on the docked panel sets `panel.hidden`. While hidden and bags are open, a small **BagCheck** tab is anchored to the bag window (anchored only; the bag frame is never modified); clicking it clears `hidden`. `/bc` with bags open toggles `hidden`; with bags closed it keeps the floating-panel behaviour. `BagHook.Update` shows the panel or the tab depending on `hidden`.

**Acceptance criteria:**
- [x] X hides the panel and shows the tab; the tab and `/bc` bring it back
- [x] Hidden state survives closing bags and `/reload`
- [x] Works with Blizzard bags and Baganator; no errors in combat

**Verification:**
- [x] Manual check: spec manual check 11

**Dependencies:** M1 · **Files:** `src/ChecklistFrame.lua`, `src/BagHook.lua`, `src/Core.lua`, `spec/baghook_spec.lua` · **Scope:** S

*Done 2026-12-14: 125 tests pass, lint clean; in-game check 11 passes (all 7 steps, incl. Baganator and combat).*

---

### - [x] Task M4: Movable panel with a remembered position

**Description:** Dragging the panel's title bar moves it and saves `panel.pos` (point, relative point, x, y on UIParent). With `pos` set, bags opening show the panel at that spot instead of docking (the tab from M3 still anchors to the bags). Right-clicking the title bar offers **Dock to bags**; `/bc reset` does the same. The floating `/bc` panel uses the saved spot if there is one.

**Acceptance criteria:**
- [x] Drag → panel reopens at that spot with the bags, across `/reload`
- [x] Dock to bags / `/bc reset` re-docks and clears the saved spot
- [x] Position is clamped to the screen

**Verification:**
- [x] Manual check: spec manual check 12

**Dependencies:** M3 · **Files:** `src/ChecklistFrame.lua`, `src/Commands.lua`, `src/Data.lua` (position check), `spec/data_spec.lua`, `spec/commands_spec.lua` · **Scope:** S

*Done 2026-12-14: 128 tests pass, lint clean; in-game check 12 passes (all 9 steps, incl. Baganator and combat).*

---

### - [x] Task M5: `/bc` shows help; `/bc toggle` (`/bc t`), `/bc show`, `/bc hide`

**Description:** A bare `/bc` (or `/bc help`, or an unknown command) prints the player commands with one line each, in a fixed order, plus a tip about right-click menus. The old bare-`/bc` toggle moves to `/bc toggle`, with `/bc t` as a short form. `/bc show` clears `hidden` (bags closed: opens the floating panel); `/bc hide` sets `hidden` (and closes a floating panel). Dev-only `/bc probe` stays out of the help. Routing moves from `Core.lua` to `Commands.Run` so it can be tested.

**Acceptance criteria:**
- [x] `/bc` lists toggle, show, hide, add, remove, reset, help
- [x] `/bc toggle` and `/bc t` behave as `/bc` did; `/bc show` and `/bc hide` each do one half, remembered across `/reload`

**Verification:**
- [x] Tests pass (routing, help order, show/hide plan)
- [x] Manual check: the commands above in-game, bags open and closed

**Dependencies:** M4 · **Files:** `src/Commands.lua`, `src/Core.lua`, `src/BagHook.lua`, `src/ChecklistFrame.lua`, `spec/commands_spec.lua`, `spec/baghook_spec.lua`, `SPEC.md` · **Scope:** S

*Done 2026-12-14: 138 tests pass, lint clean; all 9 in-game checks pass.*

---

### - [x] Task M6: Name the items in the Delete list popup

**Description:** When a list being deleted has items tracked only in it, the popup names them below the count, one per line (no bullets: the popup centres its text, so they wouldn't line up): sorted, at most 10, then "...and N more". Wording (2026-12-14): *Are you sure you want to delete the "<list>" list?*, the names, then *Move these items to another list or delete them altogether?*; buttons **Move items to General**, **Remove items and list**, **Cancel**. The plain popup uses the same question. Names come from the item cache; names not loaded yet are requested and the popup waits for them (at most 1 s), else shows "item #ID".

**Acceptance criteria:**
- [x] One item, several items and more than 10 items all read correctly

**Verification:**
- [x] Tests pass (`spec/listmenu_spec.lua`)
- [x] Manual check: spec manual check 10, reading the names in the popup

**Dependencies:** M2 · **Files:** `src/ListMenu.lua`, `spec/listmenu_spec.lua`, `SPEC.md` · **Scope:** XS

*Done 2026-12-14: first in-game try showed IDs (names not loaded yet), fixed by waiting for names; popup reworded, bullets dropped (centred text). Names show in-game; 144 tests pass, lint clean.*

---

### - [x] Task M7: Login message

**Description:** On `PLAYER_LOGIN` (so also after `/reload`), print one line: *BagCheck v<version> loaded. Type /bc for commands.* The version comes from the `.toc`; without one the line just says "loaded".

**Acceptance criteria:**
- [x] The line appears once at login and after `/reload`, with the `.toc` version

**Verification:**
- [x] Tests pass (`Commands.LoginMessage`)
- [x] Manual check: log in and `/reload`

**Dependencies:** M5 · **Files:** `src/Commands.lua`, `src/Core.lua`, `spec/commands_spec.lua`, `SPEC.md` · **Scope:** XS

*Done 2026-12-14: 144 tests pass, lint clean; shows once at login and after `/reload`.*

---

### - [x] Task M8: Rename to BagChecker

**Description:** "BagCheck" was taken on CurseForge, so the addon becomes **BagChecker** (2026-12-14). Renamed: `BagChecker.toc`, the `BagChecker_Data` folder and `.toc`, the saved variable `BagCheckerDB`, the database global `BagChecker_ItemDB`, frame and popup names, chat and UI text, `/bagchecker` (was `/bagcheck`; `/bc` stays), tests, packaging (`BagChecker-<version>.zip`), the database generator, README and specs. Task history above keeps the old name. Nothing was released as BagCheck, so players have nothing to migrate.

**Acceptance criteria:**
- [x] No "BagCheck" left outside the task history; the zip holds `BagChecker/` and `BagChecker_Data/`
- [x] Loads in-game as BagChecker, finds items by name, and the login line and `/bc` help say BagChecker

**Verification:**
- [x] Tests and lint green (144 tests); zip builds
- [x] Manual check: in-game, from new AddOns links

**Dependencies:** none · **Files:** most files (mechanical rename) · **Scope:** S

*Status 2026-12-14: rename done in the repo; AddOns links switched to BagChecker; test characters' saved lists copied (Dan-Gunderson kept its new BagChecker save). In-game checks passed.*

---

### - [x] Task M9: Keep the Add item window open after Save

**Description:** Saving in the Add item window no longer closes it. The selection and minimum clear, the ticked lists and search text stay, the hint says what was added, and the search box gets focus with its text selected so typing starts a new search. Editing an item from the checklist's right-click **Edit** still closes on save.

**Acceptance criteria:**
- [x] Several items can be added in a row without reopening the window
- [x] Right-click Edit still closes on save

**Verification:**
- [x] Tests and lint green (144 tests)
- [x] Manual check: in-game

**Dependencies:** M8 · **Files:** `src/AddFrame.lua`, `SPEC.md` · **Scope:** XS

*Status 2026-12-14: code done; in-game checks passed.*

---

### - [x] Task M10: Delete General

**Description:** General had no menu, so there was no quick way to clear many items with no list. Its header now has a right-click menu with only **Delete**. The popup names its items like other lists (up to 10, then "...and N more") and offers **Remove items and list** or **Cancel**. General is still derived (items with no list), so deleting it stops tracking those items; the saved-data shape doesn't change. `Data.ItemsOnlyIn("General")` returns the items with no list; new `Data.ClearGeneral()`; popup `BAGCHECKER_DELETE_GENERAL`.

**Acceptance criteria:**
- [x] Right-clicking the General header offers Delete (no Rename), and its tooltip says so
- [x] Remove items and list stops tracking only the items with no list; Cancel or Escape changes nothing

**Verification:**
- [x] Tests and lint green (151 tests)
- [x] Manual check: in-game

**Dependencies:** none · **Files:** `src/Data.lua`, `src/ListMenu.lua`, `src/ChecklistFrame.lua`, specs · **Scope:** S

*Status 2026-12-14: code done; in-game checks 1–4 passed.*

---

### - [x] Task M11: Reorder lists

**Description:** Lists showed in creation order only. The list menu (checklist header and Add window) now has **Move up** / **Move down**, shown only when a move is possible, and **Sort A-Z**, shown when there are two or more lists. From the checklist, moves pass over lists with no items, since those aren't shown there. Both change the saved order of `lists`, so the saved-data shape doesn't change. General stays last. New: `Data.CanMoveList`, `Data.MoveList`, `Data.SortLists`.

**Acceptance criteria:**
- [x] Move up / Move down change the order on the checklist and in the Add window, and it survives `/reload`
- [x] Sort A-Z sorts all lists, ignoring case; General stays last

**Verification:**
- [x] Tests and lint green (162 tests)
- [x] Manual check: in-game

**Dependencies:** none · **Files:** `src/Data.lua`, `src/ListMenu.lua`, `src/ChecklistFrame.lua`, `src/AddFrame.lua`, specs · **Scope:** S

*Status 2026-12-14: code done; in-game checks 1–5 passed.*

---

### Checkpoint E: Modifications complete
- [x] Spec manual checks 9–12 pass in-game (run in M2–M4)
- [x] Tests and lint green (128 tests)
- [ ] Human review

---

## Phase 4: Release

### - [x] Task 9: README, probe, packaging (refreshed 2026-12-13)

**Description:** Git, GitHub and the full manual pass are already done (Checkpoint C). What's left:
- `README.md`: what BagCheck does, installing both folders (`BagCheck`, `BagCheck_Data`), slash commands, known limits (bags only, enUS names, database covers consumables/reagents/trade goods, a Baganator skin change needs `/reload`).
- Remove or gate `/bc probe` behind a debug switch.
- Packaging: a `.pkgmeta` (or script) so a release zip holds only the two addon folders, not `tools/`, `spec/`, `tasks/` or the specs.
- Version and tag. **Publishing (CurseForge, Wago, GitHub release) only with your explicit approval.**

**Acceptance criteria:**
- [x] README covers install, commands and limits
- [x] Probe is gone or off by default (`#@debug@` block in the `.toc`; `Probe.lua` left out of packages)
- [x] A packaged zip contains only `BagCheck/` and `BagCheck_Data/`, and loads in-game from a clean AddOns folder

**Verification:**
- [x] Tests and lint green (144 tests)
- [x] Manual check: install from the zip; spec manual checks 1–12 (passed 2026-12-14)

*Status 2026-12-14: README, `.pkgmeta` and `tools/package.sh` done; the zip holds only the two addon folders and installed cleanly in-game (macOS Finder wraps multi-folder zips in an extra folder; the README says to move both out). Version 1.0.0, tagged `v1.0.0` on 17ed03c and pushed (no release workflow, so nothing published). Publishing (CurseForge, Wago, GitHub release) only with your approval.*

**Dependencies:** Checkpoint E

**Files touched:** `README.md`, `.pkgmeta`, `tools/package.sh`, `BagCheck.toc`, `.gitignore`

**Estimated scope:** S

---

### Checkpoint D: Complete
- [ ] Spec success criteria 1–10 met
- [ ] Ready for GitHub
