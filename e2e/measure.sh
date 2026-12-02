#!/bin/sh
# Замер на exit: открытые дескрипторы и горутины xray, сокеты :443 в FIN-WAIT-2 (вместе с
# «сиротами» ядра, которые Linux сам удаляет через tcp_fin_timeout), RSS процесса.
fw2=$(docker compose exec -T exit sh -c "awk 'NR>1 && \$2 ~ /:01BB\$/ && \$4==\"05\"' /proc/net/tcp /proc/net/tcp6 | wc -l")
gr=$(docker compose exec -T tools sh -c "curl -s 'http://exit:11111/debug/pprof/goroutine?debug=1' | head -1" | sed 's/.*total //')
fds=$(docker compose exec -T exit sh -c "ls /proc/1/fd | wc -l")
rss=$(docker compose exec -T exit sh -c "grep VmRSS /proc/1/status" | awk '{print $2" "$3}')
echo "$1: xray_fds=$fds goroutines=$gr kernel_fin_wait2=$fw2 rss=$rss"
