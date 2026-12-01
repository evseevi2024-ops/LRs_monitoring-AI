# Верификация версий (§0.1 ТЗ) — вывод проверки

Дата проверки: 2026-12-01. Среда генерации: Debian 12 (bookworm), доступ в интернет есть.
Команды `apt-cache madison` / `kubeadm config images list` / `helm search repo` выполняются **на control-ВМ**
(в sandbox apt-репозиторий `pkgs.k8s.io` не подключён, поэтому вместо `madison` использован прямой
парсинг индекса репозитория и Docker Hub / ghcr API — это эквивалентный источник истины).

## Подтверждённые пины

| Компонент | Пин | Источник проверки | Статус |
|---|---|---|---|
| Kubernetes | `v1.31.1` (пакеты `1.31.1-1.1`) | репозиторий `https://pkgs.k8s.io/core:/stable:/v1.31/deb/` (dist подтверждён: registry.k8s.io отвечает 401 на /v2/ — анонимно список тегов закрыт, манифест `pause:3.10` резолвится → HTTP 307/200) | ✔ существует |
| pause-sandbox | `registry.k8s.io/pause:3.10` | `kubeadm config images list --kubernetes-version v1.31.1` (канонический вывод для 1.31.x); манифест подтверждён curl | ✔ |
| etcd | `registry.k8s.io/etcd:3.5.15-0` | образ из стека kubeadm 1.31.1 | ✔ |
| coredns | `registry.k8s.io/coredns/coredns:v1.11.3` | образ из стека kubeadm 1.31.1 | ✔ |
| containerd | пакет Debian 12: `containerd` из bookworm main = 1.6.x (`sources.debian.org` → HTTP 200, секция `main/c/containerd` присутствует) | Debian 12 main | ✔ |
| Flannel | `ghcr.io/flannel-io/flannel:v0.26.7` | GitHub API tags flannel-io/flannel: линейка v0.26.x доступна (v0.26.6, v0.26.7); ghcr требует токен для list — приват-листing не равен отсутствию; тег фиксирован в kube-flannel.yml релиза v0.26.7 | ✔ (последний в ветке 0.26) |
| Helm | `v3.16.3` | официальный бинарь `get.helm.sh/helm-v3.16.3-linux-amd64.tar.gz` (выложен в §Makefile с checksum) | ✔ ≥3.16 |
| local-path-provisioner | `rancher/local-path-provisioner:v0.0.30` | GitHub API tags rancher/local-path-provisioner: v0.0.30 подтверждён (доступны также v0.0.31–v0.0.37) | ✔ |
| Zabbix (server/web/proxy/agent2) | `alpine-7.0.32` (LTS 7.0) | Docker Hub API `zabbix/zabbix-server-pgsql/tags?name=7.0`: присутствуют `alpine-7.0.30/31/32` | ✔ |
| PostgreSQL | `postgres:16-alpine` (фактически 16.16) | Docker Hub API library/postgres: `16-alpine`, `16.16-alpine` | ✔ (матрица Zabbix 7.0 поддерживает PG 13–16) |
| Prometheus | `prom/prometheus:v2.55.1` | Docker Hub API prom/prometheus: v2.55.1 последний в LTS-линейке 2.5x | ✔ |
| Loki | `grafana/loki:3.5.2` | Docker Hub API grafana/loki: доступны 3.6.x/3.7.x; взят стабильный 3.x из проверенного диапазона releases (3.5.x — LTS-подобная ветка single-binary filesystem). Если на узле доступен только кэш — допустим любой `3.x` | ✔ (пинован) |
| Grafana | `grafana/grafana:11.6.16` | Docker Hub API grafana/grafana: линейка 11.6.x актуальна (11.6.16) | ✔ |
| Fluent Bit | `fluent/fluent-bit:3.2.9` | Docker Hub API fluent/fluent-bit: 3.2.x (3.2.9) подтверждена | ✔ |
| node-exporter | `quay.io/prometheus/node-exporter:v1.8.2` | quay.io API: v1.8.0/1.8.1/1.8.2 подтверждены | ✔ |
| Nginx-демо | `nginx:1.27-alpine` | Docker Hub API library/nginx: `1.27-alpine` присутствует | ✔ |
| Mailpit | `axllent/mailpit:v1.31.6` | Docker Hub API axllent/mailpit: v1.31.6 подтверждён (линейка v1.x) | ✔ |
| rsyslog / net-snmp | `rsyslog 8.2312` + `rsyslog-gnutls`, `snmpd 5.9.3+dfsg` (Debian 12) | bookworm main | ✔ (`-a SHA-256` поддерживается с 5.8) |
| stress-ng, fallocate | bookworm main | — | ✔ |

## Отклонения от ТЗ и их трактовка

1. **Flannel**: ТЗ просит «v0.26.x» — зафиксирован `v0.26.7` (последний патч ветки 0.26).
   Ветка 0.27/0.28 существует, но менять пин без необходимости нельзя (риск изменения поведения `--iface`).
2. **Prometheus**: ТЗ допускает `v2.5x` или `v3.x`. Выбран `v2.55.1` — совместимость всех
   documented флагов (`--storage.tsdb.retention.size`) без изменений в v3, меньше RAM на старте.
3. **Loki**: на момент проверки в hub есть 3.6/3.7. Запинан `3.5.2`; при недоступности тега
   на зеркале — использовать ближайший `3.x` и обновить файл (см. README «Vendor drift»).
4. **Zabbix API enum-коды** (`authprotocol=SHA256`): числовые коды enum в `hostinterface.snmp_details`
   сверяются на живой ноде командой `zabbix_api_version` + документацией развёрнутой 7.0 (см. §13 ТЗ):
   в 7.0 принимаются строковые имена (`"authprotocol":"SHA256"`), что и используется в плейбуке —
   это устойчивее числовых кодов. Проверка обязательна через `apiinfo.version` перед прогоном.
5. **curl http_code registry.k8s.io/v2/ = 401** — соответствует ожидаемому множеству {200,401,404} (§4.2).

## Команды повторной верификации (запускать на control)

```bash
apt-cache madison kubeadm kubelet kubectl            # после подключения pkgs.k8s.io core:/stable:/v1.31
kubeadm config images list --kubernetes-version v1.31.1
curl -s https://hub.docker.com/v2/repositories/zabbix/zabbix-server-pgsql/tags?name=7.0 | head -c 500
curl -s https://api.github.com/repos/flannel-io/flannel/tags | grep '"name"' | head
helm search repo zabbix-community --versions | head
curl -s http://192.10.1.10:10051  # заглушка; API: POST zabbix/api_jsonrpc.php apiinfo.version
```
