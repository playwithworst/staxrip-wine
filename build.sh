#!/usr/bin/env bash
# Builds StaxRip-<version>-x86_64.AppImage.
#
#   ./build.sh                                  # latest StaxRip release
#   STAXRIP_VERSION=v2.52.6 ./build.sh
#   STAXRIP_VERSION=v2.52.6 SMOKE_TEST=1 ./build.sh
#
# The AppImage contains only the files of this repository plus components.lock.
# The build downloads every component once to pin its SHA-256 hash and size in
# components.lock; the downloads are cached in build/dl and are NOT packed.
#
# Build host requirements: bash, curl, tar, xz, python3, sha256sum, rsvg-convert
# (librsvg). For SMOKE_TEST=1 additionally: Xvfb and xdotool.

set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
WORK="${WORK:-$ROOT/build}"
DL="$WORK/dl"
OUT="${OUT:-$ROOT/dist}"
APPDIR="$WORK/StaxRip.AppDir"

WINE_VERSION="${WINE_VERSION:-11.23}"
WINE_FLAVOR="${WINE_FLAVOR:-staging-amd64-wow64}"    # wow64: no 32 bit host libraries needed
WINETRICKS_VERSION="${WINETRICKS_VERSION:-20260125}" # git tag of winetricks
SEVENZIP_VERSION="${SEVENZIP_VERSION:-26.06}"        # official 7-Zip for Linux (ip7z/7zip)
STAXRIP_VERSION="${STAXRIP_VERSION:-latest}"

mkdir -p "$DL" "$OUT"

need() { command -v "$1" >/dev/null || { echo "missing build dependency: $1" >&2; exit 1; }; }
for t in curl tar xz python3 sha256sum rsvg-convert; do need "$t"; done

fetch() { # url file
    if [ ! -s "$2" ]; then
        echo ">> downloading $(basename "$2")"
        curl -fL --retry 4 -o "$2.part" "$1"
        mv "$2.part" "$2"
    fi
}
gh_api() { curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/repos/$1"; }
sha() { sha256sum "$1" | cut -d' ' -f1; }

# --- components --------------------------------------------------------------
if [ "$STAXRIP_VERSION" = latest ]; then
    STAXRIP_VERSION="$(gh_api staxrip/staxrip/releases/latest | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"])')"
fi
STAX_URL="$(gh_api "staxrip/staxrip/releases/tags/$STAXRIP_VERSION" | python3 -c '
import json,sys
for a in json.load(sys.stdin)["assets"]:
    if a["name"].endswith("-x64.7z"): print(a["browser_download_url"]); break')"
[ -n "$STAX_URL" ] || { echo "no x64 .7z asset found for StaxRip $STAXRIP_VERSION" >&2; exit 1; }
SZ_TAG="${SEVENZIP_VERSION//./}"

COMPONENTS="wine sevenzip staxrip winetricks dotnet40 dotnet48"
declare -A URL FILE TITLE VERSION LICENSE LICENSE_URL HOME_URL UNPACKED

URL[wine]="https://github.com/Kron4ek/Wine-Builds/releases/download/$WINE_VERSION/wine-$WINE_VERSION-$WINE_FLAVOR.tar.xz"
TITLE[wine]="Wine (portable build by Kron4ek)"; VERSION[wine]="$WINE_VERSION $WINE_FLAVOR"
LICENSE[wine]="LGPL-2.1-or-later"; LICENSE_URL[wine]="https://gitlab.winehq.org/wine/wine/-/blob/master/LICENSE"
HOME_URL[wine]="https://github.com/Kron4ek/Wine-Builds"

URL[sevenzip]="https://github.com/ip7z/7zip/releases/download/$SEVENZIP_VERSION/7z$SZ_TAG-linux-x64.tar.xz"
TITLE[sevenzip]="7-Zip for Linux"; VERSION[sevenzip]="$SEVENZIP_VERSION"
LICENSE[sevenzip]="LGPL-2.1-or-later + BSD + unRAR restriction"; LICENSE_URL[sevenzip]="https://www.7-zip.org/license.txt"
HOME_URL[sevenzip]="https://www.7-zip.org"

URL[staxrip]="$STAX_URL"
TITLE[staxrip]="StaxRip"; VERSION[staxrip]="$STAXRIP_VERSION"
LICENSE[staxrip]="MIT"; LICENSE_URL[staxrip]="https://github.com/staxrip/staxrip/blob/master/License.txt"
HOME_URL[staxrip]="https://github.com/staxrip/staxrip (includes third-party tools under their own licenses)"

URL[winetricks]="https://raw.githubusercontent.com/Winetricks/winetricks/$WINETRICKS_VERSION/src/winetricks"
FILE[winetricks]="winetricks-$WINETRICKS_VERSION"
TITLE[winetricks]="winetricks"; VERSION[winetricks]="$WINETRICKS_VERSION"
LICENSE[winetricks]="LGPL-2.1-or-later"; LICENSE_URL[winetricks]="https://github.com/Winetricks/winetricks/blob/master/COPYING"
HOME_URL[winetricks]="https://github.com/Winetricks/winetricks"

URL[dotnet40]="https://download.microsoft.com/download/9/5/A/95A9616B-7A37-4AF6-BC36-D6EA96C8DAAE/dotNetFx40_Full_x86_x64.exe"
TITLE[dotnet40]="Microsoft .NET Framework (prerequisite)"; VERSION[dotnet40]="4.0"
LICENSE[dotnet40]="Microsoft software license terms"; LICENSE_URL[dotnet40]="https://dotnet.microsoft.com/download/dotnet-framework/net40"
HOME_URL[dotnet40]="https://dotnet.microsoft.com/download/dotnet-framework/net40"

URL[dotnet48]="https://download.visualstudio.microsoft.com/download/pr/7afca223-55d2-470a-8edc-6a1739ae3252/abd170b4b0ec15ad0222a809b761a036/ndp48-x86-x64-allos-enu.exe"
TITLE[dotnet48]="Microsoft .NET Framework"; VERSION[dotnet48]="4.8"
LICENSE[dotnet48]="Microsoft software license terms"; LICENSE_URL[dotnet48]="https://dotnet.microsoft.com/download/dotnet-framework/net48"
HOME_URL[dotnet48]="https://dotnet.microsoft.com/download/dotnet-framework/net48"

for c in $COMPONENTS; do
    [ -n "${FILE[$c]:-}" ] || FILE[$c]="$(basename "${URL[$c]}")"
    fetch "${URL[$c]}" "$DL/${FILE[$c]}"
done

# Microsoft installers: known hashes (the same winetricks uses)
sha256sum -c - <<SUMS
65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f  $DL/${FILE[dotnet40]}
95889d6de3f2070c07790ad6cf2000d33d9a1bdfc6a381725ab82ab1c314fd53  $DL/${FILE[dotnet48]}
SUMS

# unpacked sizes (for the disk space check); 7-Zip itself lists the StaxRip archive
SZDIR="$WORK/7zip"
rm -rf "$SZDIR"; mkdir -p "$SZDIR"
tar -xf "$DL/${FILE[sevenzip]}" -C "$SZDIR"
UNPACKED[staxrip]="$("$SZDIR/7zz" l "$DL/${FILE[staxrip]}" | awk 'END{print $3}')"
UNPACKED[wine]="$(tar -tvJf "$DL/${FILE[wine]}" | awk '{s+=$3} END{print s}')"
UNPACKED[sevenzip]="$(tar -tvJf "$DL/${FILE[sevenzip]}" | awk '{s+=$3} END{print s}')"
UNPACKED[winetricks]=0; UNPACKED[dotnet40]=0; UNPACKED[dotnet48]=0

# --- AppDir --------------------------------------------------------------------
echo ">> assembling AppDir"
rm -rf "$APPDIR"
mkdir -p "$APPDIR/tools" "$APPDIR/usr/share/metainfo" \
         "$APPDIR/usr/share/icons/hicolor/scalable/apps" "$APPDIR/usr/share/icons/hicolor/256x256/apps"
install -m755 "$ROOT/appimage/AppRun" "$APPDIR/AppRun"
install -m644 "$ROOT/appimage/staxrip.desktop" "$APPDIR/staxrip.desktop"
install -m644 "$ROOT/tools/patch-locale-nls.py" "$APPDIR/tools/patch-locale-nls.py"
install -m644 "$ROOT/LICENSE" "$APPDIR/LICENSE" 2>/dev/null || true
sed "s/@VERSION@/${STAXRIP_VERSION#v}/; s/@DATE@/$(date +%F)/" "$ROOT/appimage/io.github.staxrip.StaxRip.appdata.xml" \
    >"$APPDIR/usr/share/metainfo/io.github.staxrip.StaxRip.appdata.xml"
install -m644 "$ROOT/appimage/staxrip-appimage.svg" "$APPDIR/usr/share/icons/hicolor/scalable/apps/staxrip-appimage.svg"
rsvg-convert -w 256 -h 256 "$ROOT/appimage/staxrip-appimage.svg" -o "$APPDIR/staxrip-appimage.png"
cp "$APPDIR/staxrip-appimage.png" "$APPDIR/usr/share/icons/hicolor/256x256/apps/"
ln -sf staxrip-appimage.png "$APPDIR/.DirIcon"

{
    echo "# Generated by build.sh on $(date -u +%F). Pinned components of this AppImage."
    printf 'STAXRIP_VERSION=%q\n' "$STAXRIP_VERSION"
    printf 'COMPONENTS=%q\n' "$COMPONENTS"
    for c in $COMPONENTS; do
        echo
        printf '%s_title=%q\n'       "$c" "${TITLE[$c]}"
        printf '%s_version=%q\n'     "$c" "${VERSION[$c]}"
        printf '%s_url=%q\n'         "$c" "${URL[$c]}"
        printf '%s_file=%q\n'        "$c" "${FILE[$c]}"
        printf '%s_sha256=%q\n'      "$c" "$(sha "$DL/${FILE[$c]}")"
        printf '%s_size=%q\n'        "$c" "$(stat -c %s "$DL/${FILE[$c]}")"
        printf '%s_unpacked=%q\n'    "$c" "${UNPACKED[$c]}"
        printf '%s_license=%q\n'     "$c" "${LICENSE[$c]}"
        printf '%s_license_url=%q\n' "$c" "${LICENSE_URL[$c]}"
        printf '%s_home=%q\n'        "$c" "${HOME_URL[$c]}"
    done
} >"$APPDIR/components.lock"

{
    echo "StaxRip for Linux — unofficial AppImage, not affiliated with the StaxRip project."
    echo
    echo "This AppImage contains no third-party program code. On the first start the"
    echo "components below are downloaded from their official sources, verified against"
    echo "the SHA-256 hashes in components.lock and installed locally after the user"
    echo "accepted their licenses."
    echo
    for c in $COMPONENTS; do
        printf -- '- %s %s: %s\n  %s\n  %s\n' "${TITLE[$c]}" "${VERSION[$c]}" "${LICENSE[$c]}" "${HOME_URL[$c]}" "${LICENSE_URL[$c]}"
    done
} >"$APPDIR/NOTICE.txt"

# --- test + pack -------------------------------------------------------------------
if [ "${SMOKE_TEST:-0}" = 1 ]; then "$ROOT/tests/smoke-test.sh" "$APPDIR"; fi

AIT="$DL/appimagetool-x86_64.AppImage"
fetch "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage" "$AIT"
chmod +x "$AIT"
OUTFILE="$OUT/StaxRip-${STAXRIP_VERSION#v}-x86_64.AppImage"
echo ">> packing $OUTFILE"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$AIT" --no-appstream "$APPDIR" "$OUTFILE" >/dev/null
echo ">> done: $OUTFILE ($(du -h "$OUTFILE" | cut -f1))"
