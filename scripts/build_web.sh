#!/usr/bin/env sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT_DIR/app"
flutter build web --release

mkdir -p "$ROOT_DIR/backend/app/static"
cp -R build/web/. "$ROOT_DIR/backend/app/static/"
