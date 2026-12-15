# Item database generator (dev-only)

Builds `BagChecker_Data/ItemDB.lua`, BagChecker's name → item ID table, from your local **WoW: Forever** install. Nothing here ships to players. See [SPEC-item-database.md](../../SPEC-item-database.md).

## What it does

1. **Extract:** [TACTSharp](https://github.com/wowdev/TACTSharp)'s `TACTTool` reads the local CASC storage for product `wowf` and extracts `ItemSparse.db2` (FileDataID 1572924, names) and `Item.db2` (841626, class/subclass).
2. **Decode:** [DBCD](https://github.com/wowdev/DBCD) decodes them with the [WoWDBDefs](https://github.com/wowdev/WoWDBDefs) layouts, then applies the client's hotfix cache (`_forever_/Cache/ADB/enUS/DBCache.bin`).
3. **Filter and write** (`ItemDbTool`):
   - Keeps classes 0 (Consumable), 5 (Reagent) and 7 (Trade Goods), plus class 12 (Quest) items that stack and aren't quest-bound (`Stackable` > 1, `Bonding` ≠ 4).
   - Keeps class 15 (Miscellaneous) items of subclass 1 (Reagent) that stack: class spell reagents and some materials.
   - Adds a few more by ID: `extraIds` in `Program.cs`. It warns if one is missing from the game data.
   - Drops placeholder and internal names (`Deprecated …`, `[PH] …`, `Test Item`, `… NYI`, and so on).
   - Groups names case-insensitively, keeping the highest ID as primary (regular items before quest items) and the rest as alternates.
   - Sorts by byte order, so Lua can binary-search it.
   - Writes the global `BagChecker_ItemDB`.

## Setup (once)

```bash
brew install dotnet          # the formula; the cask needs an admin password
tools/itemdb/setup.sh        # clones TACTSharp at a pinned commit, builds tools, fetches layouts
```

## Regenerate (after a game patch)

```bash
tools/itemdb/generate.sh                 # with hotfixes (recommended)
tools/itemdb/generate.sh --no-hotfixes   # client files only
```

Run it with the game closed or open; it only reads the install. Then check the diff of `BagChecker_Data/ItemDB.lua`: its header records the build, the hotfix cache size and date, and the counts.

To review what the filter dropped:

```bash
cd tools/itemdb && DOTNET_ROLL_FORWARD=Major dotnet bin/itemdbtool/ItemDbTool.dll \
  --extract extract --defs defs --build 1.60.1.71346 \
  --hotfixes "/Applications/World of Warcraft/_forever_/Cache/ADB/enUS/DBCache.bin" \
  --out /tmp/ItemDB.lua --dropped /tmp/dropped.txt
```

## Notes

- **Network:** the item data is read from the local install, but `TACTTool` contacts Blizzard's official version service (Ribbit) and CDN for build metadata (a ~4 KB product config), because Forever's `.build.info` has no product-config entry. Without network access, extraction fails.
- **Repeatable:** output is byte-identical for the same build **and** the same `DBCache.bin`. The hotfix cache grows as your client receives updates, so regenerating later on the same build can add items.
- **Disk:** `TACTTool` keeps ~190 MB of decoded build manifests in `tools/itemdb/cache/`. They're git-ignored and safe to delete.
- **Git-ignored:** `bin/`, `obj/`, `vendor/`, `extract/`, `defs/` and `cache/`. Only `ItemDbTool/` source, the scripts and this README are tracked.
