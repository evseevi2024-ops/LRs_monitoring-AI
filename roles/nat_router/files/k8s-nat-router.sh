#!/usr/bin/env bash
# NAT-роутер master (§4.1): slave'ы без своего интернета выходят через enp0s3 (NAT 10.0.2.x).
# Идемпотентность: iptables -C … || iptables -A … — повторный запуск не дублирует правила.
# ВАЖНО (§4.1): НЕ вызывать netfilter-persistent save после установки k8s — это сохранит
# правила kube-proxy/flannel и сломает кластер при reboot. Поэтому правила живут здесь,
# а юнит поднимается на каждом boot до сети-зависимых сервисов.
set -euo pipefail

SRC_NET="${SRC_NET:-192.10.1.0/24}"
OUT_IF="${OUT_IF:-enp0s3}"

add_rule() {  # add_rule <table> <chain> <args...>
  local table="$1" chain="$2"; shift 2
  if ! iptables -t "$table" -C "$chain" "$@" 2>/dev/null; then
    iptables -t "$table" -A "$chain" "$@"
    echo "ADDED: -t $table -A $chain $*"
  else
    echo "EXISTS: -t $table -A $chain $*"
  fi
}

# ip_forward — страховка: даже если sysctl-файл применился, перечитаем явно
sysctl -w net.ipv4.ip_forward=1 >/dev/null

add_rule nat POSTROUTING -s "$SRC_NET" -o "$OUT_IF" -j MASQUERADE
add_rule filter FORWARD -s "$SRC_NET" -j ACCEPT
add_rule filter FORWARD -d "$SRC_NET" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

echo "k8s-nat-router: OK"
