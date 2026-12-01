# Мониторинг-2: Kubernetes-стек мониторинга (ЛР1–11)

Полное ТЗ: [`docs/TZ.md`](docs/TZ.md). Архитектура: [`docs/architecture.md`](docs/architecture.md).
Верификация версий: [`docs/vendor/VERSIONS.md`](docs/vendor/VERSIONS.md).

Проект разворачивает **с нуля** кластер Kubernetes 1.31 (kubeadm + Flannel) на 4 ВМ Debian 12
и весь стек мониторинга (Zabbix 7.0, Prometheus, Loki, Grafana, Fluent Bit, rsyslog TLS, SNMPv3)
силами **Ansible + Helm/kubectl — одна команда**. Splunk заменён на Prometheus+Loki+Grafana
(обоснование в `docs/architecture.md`, §1 ТЗ).

## Быстрый старт (с control-ВМ)

```bash
git clone <этот-репозиторий> monitoring2 && cd monitoring2
cp .vault-pass.example .vault-pass        # затем задать свой пароль Vault
ansible-vault encrypt group_vars/all/vault.yml   # первый раз — перешифровать под свой пароль
make preflight      # только чтение: собрать состояние ВМ → docs/preflight-*.txt
make cluster        # ОС → сеть/NAT → containerd → k8s → CNI → workers
make apps           # PKI, Zabbix, nginx-demo, SNMP, rsyslog TLS, Loki, Prom/Grafana, Mailpit, плагины
make verify         # E2E-матрица → docs/verification-matrix.md
make all            # = preflight cluster apps verify
make reset          # kubeadm reset на всех нодах (спросит -e confirm_reset=yes)
```

Требования к control: ≥1 vCPU, ≥1024 MiB RAM, Python 3 (`apt install python3 python3-pip`),
`pip install ansible-core==2.17.*` (или `apt install ansible`), ssh-ключ с доступом
control→master (напрямую) и control→slave* (через ProxyJump master).

## Структура

См. §10 ТЗ; ключевые точки входа:

| Путь | Назначение |
|---|---|
| `site.yml` | оркестратор всех плейбуков (теги §11.5) |
| `playbooks/00…99-*.yml` | этапы развёртывания |
| `roles/` | os_common, nat_router, containerd, k8s_node, snmpv3, rsyslog_tls, pki |
| `manifests/` | собственные манифесты (fallback §12 ТЗ обоснован в architecture.md) |
| `helm/` | values для релизов, если используются чарты |
| `zabbix/*.yaml` | экспорт конфигурации Zabbix (`configuration.export`) — демо поднимается из Git |
| `scripts/pki/generate-pki.sh` | лабораторный CA + сертификаты (ключи в git не попадают) |
| `scripts/demo/0x-*.sh` | симуляции сбоев, все с `--revert` |
| `scripts/verify/*.sh` | проверки для `make verify` |
| `compose/compose.yaml` | Podman-compose на control (ЛР1*,6*,10*) |

## Секреты

Все пароли — в `group_vars/all/vault.yml` (Ansible Vault). `.vault-pass` в `.gitignore`;
шаблон `.vault-pass.example`. Приватные ключи PKI генерируются в `/root/lab-pki` на control
и в git не коммитятся никогда (§0 запрет 8).

## Идемпотентность

Повторный `ansible-playbook site.yml` обязан давать `changed=0` (проверяется `make idempotency-check`).
Каждый `command/shell` имеет `creates`/`changed_when`/`when`; каждый плейбук завершается
`assert`+`debug` (§0.2).

## Известные ограничения (для отчёта)

* `192.10.1.0/24` — не RFC1918 (лабораторная изоляция; для продакшена `10.10.1.0/24`) — §2 ТЗ.
* local-path-provisioner привязывает данные PVC к ноде; при потере ноды данные теряются — §7 ТЗ.
* ЛР7*/8* (GNS3/Cisco) не выполняются по RAM; компенсация: SNMP LLD, 64-bit счётчики, dummy0 — §20 ТЗ.
* HA control-plane, ingress-controller, kube-prometheus-stack — вне границ (§1 ТЗ).
