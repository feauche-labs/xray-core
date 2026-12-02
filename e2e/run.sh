#!/bin/sh
# [FEAUCHE] Usage: XRAY_BIN_DIR=/path/with/xray ./run.sh [probes] [label]
set -eu
: "${XRAY_BIN_DIR:?укажите XRAY_BIN_DIR — папку с исполняемым файлом xray (linux, архитектура хоста)}"
XRAY_BIN_DIR="$(cd "$XRAY_BIN_DIR" && pwd)"; export XRAY_BIN_DIR
[ -x "$XRAY_BIN_DIR/xray" ] || { echo "нет $XRAY_BIN_DIR/xray (переименуйте собранный xray-<line>-L-linux-<arch> в xray)" >&2; exit 1; }
N=${1:-500}; LABEL=${2:-$(basename "$XRAY_BIN_DIR")}
cd "$(dirname "$0")"
# Самоподписанный сертификат для тестового dest (в Git не хранится).
[ -f dest/cert.pem ] || openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 \
  -subj /CN=dest.local -keyout dest/key.pem -out dest/cert.pem 2>/dev/null
docker compose up -d --quiet-pull >/dev/null 2>&1
sleep 4
docker compose exec -T exit /opt/xray/xray version | head -1
echo "== functional: client -> bridge -> exit -> dest (32 MiB)"
docker compose exec -T tools sh -c '
  a=$(curl -s --max-time 60 http://dest/file.bin | sha256sum | cut -c1-16)
  b=$(curl -s --max-time 60 -x socks5h://client:1080 http://dest/file.bin | sha256sum | cut -c1-16)
  c=$(curl -s --max-time 20 -x socks5h://client:1080 -o /dev/null -w "%{http_code}" http://dest/file.bin)
  echo "direct=$a via_cascade=$b http=$c"; [ "$a" = "$b" ] && [ "$c" = 200 ] && echo FUNCTIONAL_OK || echo FUNCTIONAL_FAIL'
echo "== leak: $N silent fallback probes against exit"
./measure.sh "$LABEL baseline"
docker compose exec -T tools python3 /e2e/prober.py exit "$N" 160 &
P=$!
sleep 15; ./measure.sh "$LABEL +15s"
sleep 70; ./measure.sh "$LABEL +85s"
sleep 45; ./measure.sh "$LABEL +130s"
wait $P || true
sleep 2; ./measure.sh "$LABEL after prober exit"
docker compose down -t 2 >/dev/null 2>&1
