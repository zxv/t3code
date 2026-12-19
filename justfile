# Local Apple Silicon build. Use the same release and profile as the installed Nightly.
export PATH := env("HOME") + "/Library/Caches/zxv-t3/bin:" + env("PATH")
export APP_VERSION := "0.1.18-nightly.20261219.6478"

install-dev: build-dev package-dev

build-dev:
    node_modules/.bin/vp run build:desktop:bundle

package-dev:
    bash scripts/install-local-mac.sh

open-dev:
    open "$HOME/Applications/T3 Code Dev.app"

open-nightly:
    open "/Applications/T3 Code (Nightly).app"
