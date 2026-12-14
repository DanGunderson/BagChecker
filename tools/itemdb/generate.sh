#!/usr/bin/env bash
# Regenerate BagChecker_Data/ItemDB.lua from the local WoW: Forever install.
# Usage: tools/itemdb/generate.sh [--no-hotfixes]
# Env:   WOW_INSTALL (default /Applications/World of Warcraft), WOW_PRODUCT (default wowf)
set -euo pipefail
cd "$(dirname "$0")"

INSTALL="${WOW_INSTALL:-/Applications/World of Warcraft}"
PRODUCT="${WOW_PRODUCT:-wowf}"
OUT="../../BagChecker_Data/ItemDB.lua"
HOTFIXES="$INSTALL/_forever_/Cache/ADB/enUS/DBCache.bin"
if [ "${1:-}" = "--no-hotfixes" ]; then
    HOTFIXES="none"
fi

ITEMSPARSE_FDID=1572924
ITEM_FDID=841626

export DOTNET_ROOT="${DOTNET_ROOT:-/opt/homebrew/opt/dotnet/libexec}"
export DOTNET_ROLL_FORWARD=Major DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
[ -f bin/tacttool/TACTTool.dll ] && [ -f bin/itemdbtool/ItemDbTool.dll ] || { echo "run setup.sh first" >&2; exit 1; }

# Build version for the product, from the install's .build.info (last column is Product).
BUILD=$(awk -F'|' -v p="$PRODUCT" 'NR==1{for(i=1;i<=NF;i++){split($i,h,"!"); col[h[1]]=i}} NR>1 && $col["Product"]==p {print $col["Version"]}' "$INSTALL/.build.info")
[ -n "$BUILD" ] || { echo "product $PRODUCT not found in $INSTALL/.build.info" >&2; exit 1; }
echo "build: $BUILD ($PRODUCT)"

mkdir -p extract
dotnet bin/tacttool/TACTTool.dll -p "$PRODUCT" -d "$INSTALL" -m fdid -i "$ITEMSPARSE_FDID" -o extract/ItemSparse.db2 >/dev/null
dotnet bin/tacttool/TACTTool.dll -p "$PRODUCT" -d "$INSTALL" -m fdid -i "$ITEM_FDID" -o extract/Item.db2 >/dev/null

dotnet bin/itemdbtool/ItemDbTool.dll --extract extract --defs defs --build "$BUILD" --hotfixes "$HOTFIXES" --out "$OUT"
