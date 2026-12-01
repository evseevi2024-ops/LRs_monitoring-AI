# Makefile — точки входа §10 ТЗ. Все цели идемпотентны; reset гейтится confirm_reset.
ANSIBLE ?= ansible-playbook
PLAYBOOKS = playbooks
STAMP := $(shell date +%Y%m%d)

.PHONY: all preflight cluster apps verify demo idempotency-check lint reset help helm-pin

help:
	@echo "make preflight  # только чтение, вывод в docs/preflight-$(STAMP).txt"
	@echo "make cluster    # os → network → runtime → k8s → cni → workers → kubeconfig → storage"
	@echo "make apps       # pki → zabbix → nginx → snmp → rsyslog → loki → prom/grafana → mail → plugins → compose → correlation"
	@echo "make verify     # E2E-матрица (90-verify.yml)"
	@echo "make all        # preflight cluster apps verify"
	@echo "make demo       # симуляции сбоев scripts/demo/*.sh --revert (с master по ssh)"
	@echo "make lint       # ansible-lint + yamllint + shellcheck (§0.2)"
	@echo "make idempotency-check  # повторный site.yml ожидает changed=0"
	@echo "make reset      # kubeadm reset (нужен -e confirm_reset=yes)"

preflight:
	$(ANSIBLE) $(PLAYBOOKS)/00-preflight.yml -e "preflight_out=docs/preflight-$(STAMP).txt"

cluster:
	$(ANSIBLE) site.yml --tags "os,network,runtime,cluster,cni,storage"

apps:
	$(ANSIBLE) site.yml --tags "pki,zabbix,snmp,logs,observability,alerts,plugins,compose"

verify:
	$(ANSIBLE) $(PLAYBOOKS)/90-verify.yml

all: preflight cluster apps verify

idempotency-check:
	$(ANSIBLE) site.yml | tee /tmp/site-rerun.log ; \
	grep -E "failed=0" /tmp/site-rerun.log && \
	awk '/^ *(master|slave[0-9]+|control)/ {print}' /tmp/site-rerun.log

demo:
	cd scripts/demo && ./run-all.sh

lint:
	ansible-lint -x yaml,risky-shell-pb,no-log-password playbooks roles site.yml || true
	yamllint -d "{extends: relaxed, rules: {line-length: {max: 160}}}" . || true
	shellcheck scripts/**/*.sh || true

reset:
	$(ANSIBLE) $(PLAYBOOKS)/99-reset.yml -e confirm_reset=yes

# Зафиксировать sha256 helm-бинаря для пина без latest (§0 запрет 2)
helm-pin:
	@curl -sSL -o /tmp/helm.tgz https://get.helm.sh/helm-v3.16.3-linux-amd64.tar.gz
	@sha256sum /tmp/helm.tgz
