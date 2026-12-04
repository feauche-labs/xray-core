#!/usr/bin/env bash
# Тесты линии в Docker (тот же Go, что и для сборки): наши регрессионные тесты
# REALITY с -race, весь пакет REALITY, core (версия -L) и слушатель transport.
#
#   scripts/test.sh 26.7.28
set -euo pipefail

LINE="${1:?usage: scripts/test.sh <line>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/lines/$LINE/upstream.env"

[ "${SKIP_PREPARE:-0}" = 1 ] || "$ROOT/scripts/prepare.sh" "$LINE"

docker run --rm \
  -v "$ROOT/.work/$LINE/xray:/src" -w /src \
  -v feauche-xray-gomod:/go/pkg/mod -v feauche-xray-gocache:/root/.cache/go-build \
  -e GOTOOLCHAIN=local -e GOFLAGS=-mod=readonly \
  "$GO_IMAGE" bash -euo pipefail -c '
    echo ">> REALITY fallback leak regression (race)"
    (cd third_party/reality && CGO_ENABLED=1 go test -count=1 -race -run TestFallback -v . | grep -E "^(--- |ok|FAIL|PASS)")
    echo ">> REALITY package"
    (cd third_party/reality && go test -count=1 ./...)
    echo ">> core + transport/internet + hysteria + reality"
    # hysteria без -race: в upstream есть гонка OCSP-таймера в transport/internet/tls (не наша).
    go test -count=1 ./core/ ./transport/internet/ ./transport/internet/hysteria/... ./transport/internet/reality/
    echo ">> go vet (patched packages)"
    go vet ./core/ ./transport/internet/ ./transport/internet/hysteria/ ./transport/internet/reality/
  '
echo ">> tests passed for line $LINE"
