#!/usr/bin/env bash
# One-time setup for the BagChecker item database generator (dev-only).
# Fetches and builds TACTSharp's TACTTool, downloads the WoWDBDefs layouts,
# and builds ItemDbTool. Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")"

TACTSHARP_COMMIT="25fcdefa9e189543b9ff62bee51cca6f4335f47d"
DEFS_URL="https://raw.githubusercontent.com/wowdev/WoWDBDefs/master/definitions"

export DOTNET_ROOT="${DOTNET_ROOT:-/opt/homebrew/opt/dotnet/libexec}"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
command -v dotnet >/dev/null || { echo "dotnet not found: brew install dotnet" >&2; exit 1; }

if [ ! -d vendor/TACTSharp/.git ]; then
    mkdir -p vendor
    git clone -q https://github.com/wowdev/TACTSharp.git vendor/TACTSharp
fi
git -C vendor/TACTSharp fetch -q origin "$TACTSHARP_COMMIT" 2>/dev/null || true
git -C vendor/TACTSharp checkout -q "$TACTSHARP_COMMIT"

dotnet build vendor/TACTSharp/TACTTool/TACTTool.csproj -c Release -o bin/tacttool -v quiet
dotnet build ItemDbTool -c Release -o bin/itemdbtool -v quiet

mkdir -p defs
for table in ItemSparse Item; do
    curl -sSfL -o "defs/$table.dbd" "$DEFS_URL/$table.dbd"
done
echo "setup done"
