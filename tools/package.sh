#!/bin/sh
# Builds a release zip like the one the BigWigs packager makes from .pkgmeta:
# build/BagChecker-<version>.zip holding BagChecker/ and BagChecker_Data/ only.
# Dev-only lines between #@debug@ and #@end-debug@ in the .toc are commented
# out, and their files are left out.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

version=$(sed -n 's/^## Version: *//p' BagChecker.toc | tr -d '\r')
data_version=$(sed -n 's/^## Version: *//p' BagChecker_Data/BagChecker_Data.toc | tr -d '\r')
if [ "$version" != "$data_version" ]; then
    echo "Version mismatch: BagChecker.toc says $version, BagChecker_Data.toc says $data_version" >&2
    exit 1
fi

stage="build/stage"
zip="build/BagChecker-$version.zip"
rm -rf "$stage" "$zip"
mkdir -p "$stage/BagChecker/src" "$stage/BagChecker_Data"

# BagChecker: .toc with the debug block commented out, then every file it lists.
awk '
    /^#@debug@/     { debug = 1; print; next }
    /^#@end-debug@/ { debug = 0; print; next }
    debug && !/^#/  { print "# " $0; next }
    { print }
' BagChecker.toc > "$stage/BagChecker/BagChecker.toc"

grep -v '^#' "$stage/BagChecker/BagChecker.toc" | tr -d '\r' | sed '/^[[:space:]]*$/d' | tr '\\' '/' |
while read -r file; do
    if [ ! -f "$file" ]; then
        echo "BagChecker.toc lists $file, which doesn't exist" >&2
        exit 1
    fi
    cp "$file" "$stage/BagChecker/$file"
done
cp LICENSE README.md CHANGELOG.md "$stage/BagChecker/"

cp BagChecker_Data/BagChecker_Data.toc BagChecker_Data/ItemDB.lua "$stage/BagChecker_Data/"
cp LICENSE "$stage/BagChecker_Data/"

(cd "$stage" && zip -qrX "../BagChecker-$version.zip" BagChecker BagChecker_Data)
rm -rf "$stage"
echo "Built $zip"
unzip -l "$zip"
