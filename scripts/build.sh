#!/usr/bin/env bash
# Воспроизводимая сборка линии в Docker с флагами официального релиза.
# Версия ядра остаётся upstream (например 26.7.28), в выводе `xray version`
# она показывается как 26.7.28-L; поле build = L-<версия линии из version.txt>.
#
#   scripts/build.sh 26.7.28            # amd64 + arm64
#   scripts/build.sh 26.11.9 amd64
# Результат: dist/<line>/xray-<line>-L-linux-<arch> и dist/<line>/SHA256SUMS
set -euo pipefail

LINE="${1:?usage: scripts/build.sh <line> [arch...]}"; shift
if [ $# -eq 0 ]; then set -- amd64 arm64; fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/lines/$LINE/upstream.env"

[ "${SKIP_PREPARE:-0}" = 1 ] || "$ROOT/scripts/prepare.sh" "$LINE"

LINE_VERSION="$(cat "$ROOT/lines/$LINE/version.txt" 2>/dev/null || echo 0.0.0-dev)"
BUILD="L-${LINE_VERSION}"
OUT="$ROOT/dist/$LINE"
mkdir -p "$OUT"
[ -d "$ROOT/.work/$LINE/xray" ] || { echo "no .work/$LINE/xray: run without SKIP_PREPARE" >&2; exit 1; }

for arch in "$@"; do
  echo ">> build $LINE linux/$arch ($BUILD, $GO_IMAGE)"
  docker run --rm \
    -v "$ROOT/.work/$LINE/xray:/src" -v "$OUT:/out" -w /src \
    -v feauche-xray-gomod:/go/pkg/mod -v feauche-xray-gocache:/root/.cache/go-build \
    -e CGO_ENABLED=0 -e GOOS=linux -e GOARCH="$arch" -e GOTOOLCHAIN=local -e GOFLAGS=-mod=readonly \
    "$GO_IMAGE" \
    sh -euc "go build -o /out/xray-${LINE}-L-linux-${arch} -trimpath -buildvcs=false -gcflags=all=-l=4 \
      -ldflags='-X github.com/xtls/xray-core/core.build=${BUILD} -s -w -buildid=' ./main
      # В бинарник должен попасть наш REALITY из third_party, а не upstream-модуль.
      go version -m /out/xray-${LINE}-L-linux-${arch} | grep -E '^[[:space:]]+=>[[:space:]]+\./third_party/reality' \
        || { echo 'patched REALITY is NOT linked into the binary' >&2; exit 1; }"
done

( cd "$OUT" && sha256sum xray-* > SHA256SUMS 2>/dev/null || shasum -a 256 xray-* > SHA256SUMS; cat SHA256SUMS )
