# BagChecker

An item checklist for **World of Warcraft: Forever** that sits beside your bags. Make lists of what you want to carry (raid consumables, crafting materials, anything), set how many of each you need, and see at a glance what you're short of.

- **Red:** you have none.
- **Yellow:** you have some, but fewer than your minimum.
- **Green:** you have at least your minimum.

## Install

BagChecker comes as **two folders**. Copy both into your AddOns folder:

```
World of Warcraft/_forever_/Interface/AddOns/BagChecker
World of Warcraft/_forever_/Interface/AddOns/BagChecker_Data
```

On a Mac, double-clicking the zip may put both folders inside an extra `BagChecker-<version>` folder. Move `BagChecker` and `BagChecker_Data` out of it into `AddOns`, or the game won't find them.

`BagChecker_Data` is the item name database. It loads only when you search for an item, so it costs nothing until then. Restart the game after installing.

## Using it

Open your bags. The checklist appears next to them.

- **Add item** opens a search window. Type part of a name, shift-click an item link, or enter an item ID. Pick a result, set the minimum, tick the lists it belongs in, and save. An item with no lists goes under **General**.
- **Lists:** create them in the Add item window by typing a name, or pick a preset (Forever's raids and the professions). An item can be in several lists and shows under each one.
- **Right-click** for more:
  - an item row: **Edit** or **Remove**;
  - a list name (on the checklist or in the Add item window): **Rename** or **Delete**;
  - the checklist's title bar: **Dock to bags**.
- **Hide it:** the **X** hides the checklist and leaves a small **BagChecker** tab on your bags. Click the tab to bring it back.
- **Move it:** drag the title bar. The checklist stays at that spot and still opens and closes with your bags.

Your lists, the hidden setting and the position are saved per character.

## Commands

Type `/bc` (or `/bagchecker`) to list these in game.

| Command | What it does |
|---|---|
| `/bc toggle` or `/bc t` | Hide or show the checklist. With bags closed, opens a floating checklist. |
| `/bc show` | Show the checklist. With bags closed, opens a floating checklist. |
| `/bc hide` | Hide the checklist. The tab on your bags brings it back. |
| `/bc add <item> [min] [list]` | Track an item by name, ID or shift-clicked link. |
| `/bc remove <itemID>` | Stop tracking an item. |
| `/bc reset` | Put a moved checklist back beside your bags. |
| `/bc help` | List the commands. |

## Bag addons

BagChecker docks to the Blizzard bags (combined or separate) and to **Baganator** and **Bagnon**. With any other bag addon, use `/bc show` for a floating checklist you can drag anywhere.

## Known limits

- **Bags only.** Counts don't include your bank or other characters.
- **English item names.** Search uses the bundled database, which is enUS only.
- **Database coverage.** The database holds consumables, reagents (including class spell reagents), trade goods and stackable quest materials (such as Blood of Heroes), but not items that exist only during a quest. For anything else, shift-click its link or enter its item ID.
- **Baganator skins.** After changing Baganator's skin, `/reload` so BagChecker finds the new bag window.

## Development

- Tests: `busted` (specs in `spec/`). Lint: `luacheck src spec`.
- `tools/package.sh` builds a release zip of the two addon folders into `build/`.
- `tools/itemdb/` regenerates the item database after a game patch; see its README.
- The design and plan live in `SPEC.md` and `tasks/`.

## License

Copyright (C) 2026 DanGunderson

BagChecker is free software under the [GNU General Public License v3.0](LICENSE). You may use, change and share it; if you share a changed version, it must stay under the same licence.
