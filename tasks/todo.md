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

### - [ ] Task 6: Add window: search with icon + name

**Description:** `Search` has a pure part, `Filter(items, query)` (case-insensitive substring match) plus `ParseInput(text)`, which turns an item link, `item:12345` or a bare `12345` into an item ID. It also has an adapter that scans bags with `C_Container` and returns unique usable items. `AddFrame` holds a search box and a scrolling result list (icon + name). Typing filters the bag items. Pasting or shift-clicking a link, or typing an ID, shows that single item. Clicking a result selects it. The **Add item** button opens this window.

**Acceptance criteria:**
- [ ] Typing filters bag items by name with icon and name shown
- [ ] Shift-clicking an item link (bag, chat or tooltip) into the focused box, or typing an ID, shows that item as a result
- [ ] Unit tests cover `Filter` and `ParseInput` (link, `item:` string, bare ID, junk input)

**Verification:**
- [ ] Tests pass: `busted`
- [ ] Manual check: search, link and ID flows in-game

**Dependencies:** Task 5

**Files likely touched:** `src/Search.lua`, `spec/search_spec.lua`, `src/AddFrame.lua`, `src/ChecklistFrame.lua`, `BagCheck.toc`

**Estimated scope:** M

---

### - [ ] Task 7: Add window: minimum, lists, save

**Description:** Below the results, add a minimum number input (default 1, integer ≥ 1), a checkbox list of the character's lists, and a "new list" text box with a button plus a preset dropdown (raids and professions not already added). **Save** calls `Data.AddItem`, refreshes the checklist and closes the window. Adding an already-tracked item opens it in edit mode instead of duplicating it.

**Acceptance criteria:**
- [ ] Saving with 0 lists puts the item under General; with 2 lists, under both
- [ ] Creating a list (typed or from a preset) adds it to the checkbox list, and it persists across `/reload`
- [ ] Save is disabled until an item is selected; invalid min is rejected

**Verification:**
- [ ] Manual check: add three items covering General, one list and two lists; `/reload`; all three are still there

**Dependencies:** Task 6

**Files likely touched:** `src/AddFrame.lua`, `src/Data.lua` (if helpers are needed), `spec/data_spec.lua`

**Estimated scope:** S

---

### - [ ] Task 8: Edit and remove via right-click

**Description:** Right-clicking a row opens a small menu with **Edit** and **Remove**. Edit opens AddFrame pre-filled, with the item locked and min and lists editable. Remove asks for confirmation (`StaticPopup`), then calls `Data.RemoveItem`.

**Acceptance criteria:**
- [ ] Editing min or lists updates the row's section and colour immediately
- [ ] Remove takes the item out of every section after confirmation; cancel keeps it
- [ ] Changes persist across `/reload`

**Verification:**
- [ ] Manual check: edit and remove flows in-game

**Dependencies:** Task 7

**Files likely touched:** `src/ChecklistFrame.lua`, `src/AddFrame.lua`

**Estimated scope:** S

---

### Checkpoint C: Feature complete
- [ ] All 8 user stories in the spec work in-game
- [ ] Tests and lint green
- [ ] Human review

---

## Phase 4: Release

### - [ ] Task 9: README, full test pass, git init

**Description:** Write a README (what it does, install, slash commands, known limits such as no Bagnon/Baganator docking). Remove or gate the probe. Run the full spec manual checklist with scriptErrors on. Then `git init`, add a `.gitignore` and make the first commit, ready for you to create the GitHub repo and push.

**Acceptance criteria:**
- [ ] All 8 spec success criteria verified
- [ ] Zero Lua errors across the full manual checklist
- [ ] Repo initialised with a clean first commit (no WTF/SavedVariables or build artefacts)

**Verification:**
- [ ] Tests and lint green
- [ ] Manual check: full spec checklist

**Dependencies:** Task 8

**Files likely touched:** `README.md`, `.gitignore`, `src/Probe.lua`, `BagCheck.toc`

**Estimated scope:** S

---

### Checkpoint D: Complete
- [ ] Spec success criteria 1–8 met
- [ ] Ready for GitHub
