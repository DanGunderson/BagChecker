#!/bin/sh
# Builds a release zip like the one the BigWigs packager makes from .pkgmeta:
# build/BagCheck-<version>.zip holding BagCheck/ and BagCheck_Data/ only.
# Dev-only lines between #@debug@ and #@end-debug@ in the .toc are commented
# out, and their files are left out.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

version=$(sed -n 's/^## Version: *//p' BagCheck.toc | tr -d '\r')
data_version=$(sed -n 's/^## Version: *//p' BagCheck_Data/BagCheck_Data.toc | tr -d '\r')
if [ "$version" != "$data_version" ]; then
    echo "Version mismatch: BagCheck.toc says $version, BagCheck_Data.toc says $data_version" >&2
    exit 1
fi

stage="build/stage"
zip="build/BagCheck-$version.zip"
rm -rf "$stage" "$zip"
mkdir -p "$stage/BagCheck/src" "$stage/BagCheck_Data"

# BagCheck: .toc with the debug block commented out, then every file it lists.
awk '
    /^#@debug@/     { debug = 1; print; next }
    /^#@end-debug@/ { debug = 0; print; next }
    debug && !/^#/  { print "# " $0; next }
    { print }
' BagCheck.toc > "$stage/BagCheck/BagCheck.toc"

grep -v '^#' "$stage/BagCheck/BagCheck.toc" | tr -d '\r' | sed '/^[[:space:]]*$/d' | tr '\\' '/' |
while read -r file; do
    if [ ! -f "$file" ]; then
        echo "BagCheck.toc lists $file, which doesn't exist" >&2
        exit 1
    fi
    cp "$file" "$stage/BagCheck/$file"
done
cp LICENSE README.md "$stage/BagCheck/"

cp BagCheck_Data/BagCheck_Data.toc BagCheck_Data/ItemDB.lua "$stage/BagCheck_Data/"
cp LICENSE "$stage/BagCheck_Data/"

(cd "$stage" && zip -qrX "../BagCheck-$version.zip" BagCheck BagCheck_Data)
rm -rf "$stage"
echo "Built $zip"
unzip -l "$zip"
