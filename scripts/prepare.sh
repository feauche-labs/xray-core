#!/usr/bin/env bash
# Готовит исходники линии: официальный Xray-core и REALITY по закреплённым
# коммитам + наши патчи. Результат: .work/<line>/xray (в Git не входит).
#
#   scripts/prepare.sh 26.7.28
set -euo pipefail

LINE="${1:?usage: scripts/prepare.sh <line>, e.g. 26.7.28}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LINE_DIR="$ROOT/lines/$LINE"
[ -f "$LINE_DIR/upstream.env" ] || { echo "no such line: $LINE" >&2; exit 1; }
# shellcheck disable=SC1091
source "$LINE_DIR/upstream.env"

WORK="$ROOT/.work/$LINE"
SRC="$WORK/xray"
rm -rf "$WORK"
mkdir -p "$WORK"

fetch_commit() { # <repo-url> <commit> <dir>
  git init -q "$3"
  git -C "$3" fetch -q --depth 1 "$1" "$2"
  git -C "$3" -c advice.detachedHead=false checkout -q FETCH_HEAD
  local got; got="$(git -C "$3" rev-parse HEAD)"
  [ "$got" = "$2" ] || { echo "commit mismatch in $1: want $2, got $got" >&2; exit 1; }
}

echo ">> Xray-core $XRAY_TAG @ $XRAY_COMMIT"
fetch_commit https://github.com/XTLS/Xray-core.git "$XRAY_COMMIT" "$SRC"
# Закреплённый REALITY должен совпадать с тем, что прописан в go.mod upstream.
GOMOD_REALITY="$(awk '$1=="github.com/xtls/reality"{print $2}' "$SRC/go.mod")"
case "$GOMOD_REALITY" in
  *"-${REALITY_COMMIT:0:12}") ;;
  *) echo "REALITY_COMMIT ${REALITY_COMMIT:0:12} != upstream go.mod ($GOMOD_REALITY)" >&2; exit 1 ;;
esac
echo ">> REALITY @ $REALITY_COMMIT"
fetch_commit https://github.com/XTLS/REALITY.git "$REALITY_COMMIT" "$WORK/reality"
mkdir -p "$SRC/third_party/reality"
git -C "$WORK/reality" archive HEAD | tar -x -C "$SRC/third_party/reality"

shopt -s nullglob
for p in "$LINE_DIR"/patches/reality/*.patch; do
  echo ">> apply reality/$(basename "$p")"
  git -C "$SRC" apply --whitespace=nowarn --directory=third_party/reality "$p"
done
for p in "$LINE_DIR"/patches/xray/*.patch; do
  echo ">> apply xray/$(basename "$p")"
  git -C "$SRC" apply --whitespace=nowarn "$p"
done
echo ">> ready: $SRC"
