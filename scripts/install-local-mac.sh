#!/bin/bash
# Use matching prebuilt runtime dependencies, replacing all three application bundles from source.
set -euo pipefail
name="T3 Code Dev"
id=dev.zxv.t3code
dest="$HOME/Applications/$name.app"
nightly="/Applications/T3 Code (Nightly).app/Contents"
cache="$HOME/Library/Caches/zxv-t3/${APP_VERSION:?run just install-dev}"
mkdir -p "$HOME/Applications" "$cache" "$HOME/Library/Application Support/t3code-zxv"
tmp=$(mktemp -d "$HOME/Applications/.t3-stage.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
if [[ ! -d "$cache/runtime" ]]; then
  [[ $(plutil -extract CFBundleShortVersionString raw "$nightly/Info.plist") == "$APP_VERSION" ]] || {
    echo "Need the matching $APP_VERSION Nightly for first-time runtime staging" >&2
    exit 1
  }
  node node_modules/.pnpm/@electron+asar@4*/node_modules/@electron/asar/bin/asar.mjs extract "$nightly/Resources/app.asar" "$tmp/base"
  mkdir -p "$tmp/runtime/app"
  mv "$tmp/base/node_modules" "$tmp/base/package.json" "$tmp/runtime/app/"
  for dir in apple-speech resource-monitor node_modules; do
    ditto "$nightly/Resources/$dir" "$tmp/runtime/$dir"
  done
  mv "$tmp/runtime" "$cache/runtime"
fi
[[ -f apps/server/dist/client/index.html && -f apps/server/dist/bin.mjs && -f apps/desktop/dist-electron/main.cjs ]]
if [[ -e "$dest" ]]; then
  [[ $(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist") == "$id" ]]
  if pgrep -x "$name" >/dev/null; then echo "Quit $name before installing" >&2; exit 1; fi
fi
app="$tmp/$name.app"
res="$app/Contents/Resources"
plist="$app/Contents/Info.plist"
ditto apps/desktop/node_modules/electron/dist/Electron.app "$app"
mv "$app/Contents/MacOS/Electron" "$app/Contents/MacOS/$name"
rm "$res/default_app.asar"
plutil -remove ElectronAsarIntegrity "$plist"
for key in CFBundleExecutable CFBundleDisplayName CFBundleName; do plutil -replace "$key" -string "$name" "$plist"; done
plutil -replace CFBundleIdentifier -string "$id" "$plist"
for key in CFBundleVersion CFBundleShortVersionString; do plutil -replace "$key" -string "$APP_VERSION" "$plist"; done
ditto "$cache/runtime" "$res"
ditto apps/server/dist "$res/app/apps/server/dist"
ditto apps/desktop/dist-electron "$res/app/apps/desktop/dist-electron"
boot="$res/app/apps/desktop/dist-electron/boot.cjs"
{ echo 'process.env.T3CODE_DISABLE_AUTO_UPDATE = "true";'; cat "$boot"; } > "$tmp/boot"
mv "$tmp/boot" "$boot"
node - "$res/app/package.json" "$(git rev-parse HEAD)" <<'JS'
const fs=require('node:fs'),file=process.argv[2],pkg=JSON.parse(fs.readFileSync(file));
delete pkg.t3codeWebAuthn;
Object.assign(pkg,{productName:"T3 Code Dev",t3codeCommitHash:process.argv[3]});
fs.writeFileSync(file,JSON.stringify(pkg,null,2));
JS
mkdir "$tmp/dev.iconset"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""; if [[ $scale == 2 ]]; then suffix="@2x"; fi
    sips -z $((size*scale)) $((size*scale)) assets/dev/blueprint-macos-1024.png --out "$tmp/dev.iconset/icon_${size}x${size}$suffix.png" >/dev/null
  done
done
iconutil -c icns "$tmp/dev.iconset" -o "$res/electron.icns"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$dest" ]]; then mv "$dest" "$tmp/previous.app"; fi
if ! mv "$app" "$dest"; then
  if [[ -e "$tmp/previous.app" ]]; then mv "$tmp/previous.app" "$dest"; fi
  exit 1
fi
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$dest"
touch "$dest"
mdimport -i "$dest"
echo "Installed $dest"
