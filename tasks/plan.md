# Implementation Plan: BagCheck (formerly RaidReady)

Source spec: [SPEC.md](../SPEC.md)

## Overview

BagCheck is a WoW: Forever addon (Lua 5.1, Mainline-style client, Interface 16001). It shows a per-character item checklist (raid consumables, crafting materials, anything) docked to the left of the bag window. Each row is coloured by bag count against a minimum, and rows are grouped into lists you name yourself. Items are added through a search window that draws on bag contents, shift-clicked item links and item IDs.

## Architecture Decisions

- **Pure core, thin WoW adapters.** `Status`, `Data` and the filter/parse half of `Search` take no WoW globals, so `busted` can test them outside the game. Frames, events and `C_*` calls live in separate files that we verify by hand in-game.
- **Never touch Blizzard frames.** We only `hooksecurefunc` the global bag functions (`ToggleBackpack` and friends, confirmed in Task 1), read bag-frame visibility, and anchor *our* frame to *theirs* (`ours:SetPoint("TOPRIGHT", bagFrame, "TOPLEFT")`). Our frames are not protected, so showing or hiding them in combat is safe and causes no taint.
- **De-risk first.** Bag frame names, `C_Item` availability and the interface number come from fan-site sources and the 12.x Mainline UI. Task 1 is an in-game probe that confirms them before any UI gets built on top.
- **A debug add command before the Add window.** `/bc add <itemID> <min> [list]` lets the checklist rendering ship and be tested (Task 5) before the search UI exists. It stays as a power-user command.
- **Per-character DB with schema version.** `SavedVariablesPerCharacter: BagCheckDB`, `version = 1`, initialised in `ADDON_LOADED`. Name and icon are never stored; they come from the item cache.
- **User-named lists with presets.** Lists start empty. The Add window offers presets to pick from: raids (Barrow Deeps, Hyjal Summit, Onyxia's Lair, the three that opened Dec 9, 2026) and the professions. Section order follows list creation order, with General last.
- **One reusable item-editor window.** The Add window doubles as the Edit window (pre-filled, item locked) so the min and list controls get built once.
- **No external libraries.** No Ace3 and no LibStub.

## Dependency Graph

```
Task 1 probe (confirms APIs/frames) ─────────────┐
Task 2 tooling + Status ──► Task 3 Data ─────────┤
                                                 ▼
                         Task 4 bag-docked empty panel
                                                 ▼
                         Task 5 item rows + live counts (+ /bc add)
                                                 ▼
               Task 6 Search ──► Task 7 save item ──► Task 8 edit/remove
                                                 ▼
                                    Task 9 release prep
```

Tasks 1, 2 and 3 can run in parallel: Task 1 is in-game, Tasks 2 and 3 are offline logic. Everything after that is sequential, because each task builds on the frames from the one before.

## Task List

Full task detail with acceptance criteria is in [todo.md](todo.md).

### Phase 1: Foundation
- [x] Task 1: Addon skeleton + in-game API probe
- [x] Task 2: Test tooling + Status module
- [x] Task 3: Data module (per-character DB, lists, grouping)

### Checkpoint A: Foundation
- [x] `busted` and `luacheck` are green
- [x] Probe results recorded; SPEC.md "Key APIs" table updated with confirmed names
- [ ] Human review

### Phase 2: The checklist
- [ ] Task 4: Bag-docked panel (empty state + Add button)
- [x] Task 4b: Dock to Baganator and Bagnon (added 2026-12-12; Baganator verified, Bagnon unverified)
- [x] Task 4c: Rename to BagCheck, raids → lists
- [ ] Task 5: Tracked item rows, colours, live counts

### Checkpoint B: Checklist works end to end (with `/bc add`)
- [ ] Manual checklist items 1, 2, 4, 5, 6 and 8 from the spec pass
- [ ] Human review

### Phase 2b: Item database (added 2026-12-13, [SPEC-item-database.md](../SPEC-item-database.md))
- [x] Task DB1: Spike: extract ItemSparse/Item from the local `wowf` install (2,651 items in classes 0/5/7)
- [x] Task DB2: Generator writes `BagCheck_Data/ItemDB.lua` (2,482 names, 187 KB)
- [x] Task DB3: ItemDB module, load-on-demand, lookup order

### Checkpoint DB: name lookup finds never-seen items in-game
- [x] Human review (passed 2026-12-13)

### Phase 3: Add / edit
- [x] Task 6: Add window: search with icon + name
- [x] Task 7: Add window: minimum, lists, save
- [x] Task 8: Edit and remove via right-click

### Checkpoint C: Feature complete
- [x] Every user story in the spec works in-game
- [x] Human review

### Phase 3b: List management and panel controls (added 2026-12-13, SPEC.md User Stories 9–11)
- [x] Task M1: Rename/delete lists and panel settings in the data layer (pure, tested)
- [x] Task M2: Rename/delete lists from checklist headers and the Add window
- [x] Task M3: Hide/show the panel with bags open (X button, bag-side tab, `/bc`)
- [x] Task M4: Drag the panel to a remembered spot; Dock to bags / `/bc reset`
- [x] Task M5: `/bc` shows help; `/bc toggle` (`/bc t`), `/bc show`, `/bc hide` (added 2026-12-14)
- [x] Task M6: Name the items in the Delete list popup (added 2026-12-14)
- [x] Task M7: Login message (added 2026-12-14)
- [x] Task M8: Rename to BagChecker (BagCheck was taken on CurseForge; added 2026-12-14)
- [x] Task M9: Keep the Add item window open after Save (added 2026-12-14)
- [x] Task M10: Delete General from its header menu (added 2026-12-14)
- [x] Task M11: Reorder lists (Move up / down, Sort A-Z) (added 2026-12-14)

M2 and M3 both depend only on M1; M4 builds on M3. They share `ChecklistFrame.lua`, so they run one at a time.

### Checkpoint E: Modifications complete
- [ ] Spec manual checks 9–12 pass in-game

### Phase 4: Release
- [x] Task 9: README, probe, packaging (git and GitHub already done). Publishing only with your approval.

### Checkpoint D: Complete
- [ ] Spec success criteria 1–10 met
- [ ] Release zip ready; publishing waits for your go-ahead

## Risks and Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Bag frame names or behaviour differ on Forever (`ContainerFrameCombinedBags`, `ContainerFrame1..N`) | High | Task 1 probes them in-game first. As a fallback, poll which frames are visible on `BAG_UPDATE`/`BAG_OPEN`, and `/bc` toggles the panel standalone. |
| `C_Item.GetItemCount` / `GetItemIconByID` missing or renamed | High | Task 1 probes each API. The `ItemCache` adapter isolates the calls, so only one file changes. |
| Item data not cached (nil name/icon) | Med | Use `RequestLoadItemDataByID` + `ITEM_DATA_LOAD_RESULT`; show a "?" icon and "Loading…" until the data arrives. Covered by manual check 7. |
| Shift-click item link doesn't reach our search box (the chat-insert hook differs on Forever) | Med | Hook link insertion with `hooksecurefunc` only while our box has focus. If that fails, the item ID input still covers the case. Verified in Task 6. |
| Third-party bag addons replace the Blizzard bags, so the panel never docks | Med | Baganator and Bagnon are supported (Task 4b). Others are out of scope for V1; `/bc` opens the panel standalone and draggable. |
| Combat taint or "action blocked" | Low | Only our own unprotected frames and `hooksecurefunc`; no secure templates. Manual check 8. |
| No Lua tooling on this Mac (no lua, luajit, luarocks, busted or luacheck) | Low | Task 2 installs them with Homebrew and LuaRocks (needs your OK, see Open Questions). |
| TACTSharp or DBCD can't read the `wowf` product or its DB2 format locally | High | DB1 is a spike done before any addon changes. Fallbacks: CascLib for extraction; WoWDBDefs layouts are already confirmed for 1.60.1.71346. |
| Item database goes stale after patches | Med | Lookup falls back to the client cache for newer items; the generator records the build, and rerunning it is one command. |
| Forever patches change the interface number | Low | Single `## Interface:` line; re-check with `/dump select(4, GetBuildInfo())`. |
| Old saves lack the new `panel` settings | Low | `Data.Init` fills in defaults; tested in M1. |
| `StaticPopup` with 3 buttons or a text box differs on Forever | Med | Check in-game in M2; fall back to our own small dialog frame if needed. |
| A detached panel and the bag-side tab get out of step | Low | One `Update` path decides panel vs tab from saved state; manual checks 11–12. |

## Open Questions

1. **Install dev tools?** Task 2 needs `brew install luajit luarocks`, then `luarocks install busted luacheck`. OK to install these?
2. **WoW install path:** is it the default `/Applications/World of Warcraft/_forever_/`? Task 1 symlinks the addon there.
3. **In-game testing is yours.** I can't run the WoW client, so every "Manual check" step means you `/reload` and report back (or paste `/bc probe` output). Is that workflow OK?

Sources for the raid list: [Blizzard Watch](https://blizzardwatch.com/2026/12/09/the-first-three-world-of-warcraft-forever-raids-launch-on-december-9-heres-where-to-find-the-entrances/), [wowforeverguides raids](https://wowforeverguides.com/raids).
