# cvg-cyberrange: one entry point per path.
#   make init                    first run: tools check, Python deps, Ansible collections, secrets
#   make proxmox                 Path A: packer -> terraform -> (OPNsense import) -> ansible
#   make destroy-proxmox         remove lab VMs and the lab bridge (templates kept)
#   make laptop                  Path B: vagrant up + Ansible from inside the lab
#   make destroy-laptop
#   make snapshot-proxmox|snapshot-laptop  snapshot every lab VM (SNAPSHOT=baseline); restore-* rolls back
# PROFILE=full|lite overrides LAB_PROFILE from .env.

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

-include .env
export

PROFILE        ?= $(or $(LAB_PROFILE),full)
LAB_PROFILE    := $(PROFILE)
PROXMOX_SSH    := $(PROXMOX_SSH_USER)@$(PROXMOX_HOST)
# jump: Ansible runs on your workstation and tunnels through the Proxmox host (default).
# direct: you run make on the Proxmox host itself.
LAB_ACCESS     ?= jump
GATEWAY        := 10.10.10.1
MGMT_IP        := 10.10.10.2

PACKER_DIR     := packer/proxmox
TF_DIR         := terraform/proxmox
ANSIBLE_DIR    := ansible
VAGRANT_CWD    := $(CURDIR)/vagrant
export VAGRANT_CWD

# Snapshots: name used by the snapshot-*/restore-* targets, and the lab VM ids from config/profiles.yml.
SNAPSHOT       ?= baseline
LAB_VMIDS      := $(shell sed -n 's/.*vmid: *\([0-9][0-9]*\).*/\1/p' config/profiles.yml)
PVE_SNAPSHOT    = $(if $(filter jump,$(LAB_ACCESS)),ssh $(PROXMOX_SSH) 'bash -s --' < scripts/proxmox-snapshot.sh,./scripts/proxmox-snapshot.sh)

PACKER_ENV = \
  PKR_VAR_proxmox_url="https://$(PROXMOX_HOST):8006/api2/json" \
  PKR_VAR_proxmox_api_token_id="$(PROXMOX_API_TOKEN_ID)" \
  PKR_VAR_proxmox_api_token_secret="$(PROXMOX_API_TOKEN_SECRET)" \
  PKR_VAR_proxmox_insecure="$(PROXMOX_INSECURE)" \
  PKR_VAR_proxmox_node="$(PROXMOX_NODE)" \
  PKR_VAR_iso_storage="$(PROXMOX_ISO_STORAGE)" \
  PKR_VAR_vm_storage="$(PROXMOX_VM_STORAGE)" \
  PKR_VAR_build_bridge="$(PROXMOX_WAN_BRIDGE)" \
  PKR_VAR_lab_admin_user="$(LAB_ADMIN_USER)" \
  PKR_VAR_lab_admin_password="$(LAB_ADMIN_PASSWORD)" \
  PKR_VAR_lab_admin_password_hash="$$(openssl passwd -6 '$(LAB_ADMIN_PASSWORD)')" \
  PKR_VAR_windows_admin_password="$(WINDOWS_ADMIN_PASSWORD)" \
  PKR_VAR_ws2022_iso_file="$(WS2022_ISO_FILE)" \
  PKR_VAR_win11_iso_file="$(WIN11_ISO_FILE)" \
  PKR_VAR_virtio_iso_file="$(VIRTIO_ISO_FILE)"

TF_ENV = \
  TF_VAR_proxmox_endpoint="https://$(PROXMOX_HOST):8006/" \
  TF_VAR_proxmox_api_token_id="$(PROXMOX_API_TOKEN_ID)" \
  TF_VAR_proxmox_api_token_secret="$(PROXMOX_API_TOKEN_SECRET)" \
  TF_VAR_proxmox_insecure="$(PROXMOX_INSECURE)" \
  TF_VAR_proxmox_ssh_user="$(PROXMOX_SSH_USER)" \
  TF_VAR_proxmox_node="$(PROXMOX_NODE)" \
  TF_VAR_vm_storage="$(PROXMOX_VM_STORAGE)" \
  TF_VAR_iso_storage="$(PROXMOX_ISO_STORAGE)" \
  TF_VAR_wan_bridge="$(PROXMOX_WAN_BRIDGE)" \
  TF_VAR_opnsense_iso_file="$(OPNSENSE_ISO_FILE)" \
  TF_VAR_profile="$(PROFILE)" \
  TF_VAR_lab_admin_user="$(LAB_ADMIN_USER)" \
  TF_VAR_lab_admin_password="$(LAB_ADMIN_PASSWORD)" \
  TF_VAR_ssh_public_key="$$(cat $$HOME/.ssh/id_ed25519.pub 2>/dev/null || cat $$HOME/.ssh/id_rsa.pub 2>/dev/null || true)" \
  TF_VAR_jump_host="$(if $(filter jump,$(LAB_ACCESS)),$(PROXMOX_SSH),)"

PACKER_EXCEPT = $(if $(filter lite,$(PROFILE)),-except=windows.proxmox-iso.win11,)

.PHONY: help init deps secrets check-proxmox resolve-isos packer-proxmox tf-proxmox \
        opnsense-config opnsense-serve wait-gateway tunnel-proxmox ansible-proxmox proxmox \
        seal-proxmox destroy-proxmox purge-templates laptop seal-laptop unseal-laptop \
        destroy-laptop snapshot-name snapshot-proxmox restore-proxmox snapshots-proxmox \
        snapshot-laptop restore-laptop snapshots-laptop lint validate

help: ## List targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-18s %s\n", $$1, $$2}'

# ---------------------------------------------------------------- setup
init: deps secrets ## First run: Python deps, Ansible collections, generated secrets

deps: ## Install Python requirements and Ansible collections
	python3 -m pip install -q -r requirements.txt
	cd $(ANSIBLE_DIR) && ansible-galaxy collection install -r requirements.yml -p ./collections

secrets: ## Create .env and the encrypted Ansible vault (keeps existing values)
	./scripts/init-secrets.sh

# ---------------------------------------------------------------- Path A: Proxmox
check-proxmox: ## Verify tools and .env values for Path A
	@for t in packer terraform ansible-playbook openssl ssh sshpass xorriso; do \
	  command -v $$t >/dev/null || { echo "missing tool: $$t" >&2; exit 1; }; done
	@[[ -f .env ]] || { echo "run make init first" >&2; exit 1; }
	@[[ "$(PROXMOX_API_TOKEN_SECRET)" != CHANGE_ME* ]] || { echo "set PROXMOX_API_TOKEN_SECRET in .env (scripts/proxmox-bootstrap.sh)" >&2; exit 1; }
	@[[ "$(PROXMOX_HOST)" != 192.0.2.10 ]] || { echo "set PROXMOX_HOST in .env" >&2; exit 1; }
	@echo "Path A prerequisites OK (profile: $(PROFILE))"

resolve-isos: ## Look up current Ubuntu 24.04 and Kali ISO URLs and checksums
	./scripts/resolve-isos.sh

packer-proxmox: check-proxmox resolve-isos ## Build VM templates (skips Windows 11 on lite)
	cd $(PACKER_DIR) && packer init . && $(PACKER_ENV) packer build -force $(PACKER_EXCEPT) .

tf-proxmox: check-proxmox ## Create lab bridge, OPNsense and lab VMs; writes the Ansible inventory
	cd $(TF_DIR) && terraform init -input=false && $(TF_ENV) terraform apply -input=false -auto-approve

opnsense-config: ## Render build/opnsense/config.xml from .env
	python3 scripts/render-opnsense.py

opnsense-serve: opnsense-config ## Serve config.xml from the Proxmox host on the lab bridge for one hour
	ssh $(PROXMOX_SSH) 'mkdir -p /root/cvg-cyberrange-opnsense && chmod 700 /root/cvg-cyberrange-opnsense'
	scp -q build/opnsense/config.xml $(PROXMOX_SSH):/root/cvg-cyberrange-opnsense/config.xml
	ssh -f $(PROXMOX_SSH) 'cd /root/cvg-cyberrange-opnsense && nohup timeout 3600 python3 -m http.server 8000 --bind $(MGMT_IP) >/dev/null 2>&1 &'
	@echo "OPNsense console: follow docs/OPNSENSE.md; config URL http://$(MGMT_IP):8000/config.xml"

wait-gateway: ## Block until OPNsense answers on the lab side
ifeq ($(LAB_ACCESS),jump)
	ssh $(PROXMOX_SSH) 'bash -s -- $(GATEWAY) 443 3600 "Finish docs/OPNSENSE.md"' < scripts/wait-for-port.sh
else
	./scripts/wait-for-port.sh $(GATEWAY) 443 3600 "Finish docs/OPNSENSE.md"
endif

tunnel-proxmox: ## Open a SOCKS tunnel through the Proxmox host for WinRM (LAB_ACCESS=jump)
	@if ! (exec 3<>/dev/tcp/127.0.0.1/1080) 2>/dev/null; then \
	  ssh -f -N -o ExitOnForwardFailure=yes -D 127.0.0.1:1080 $(PROXMOX_SSH); echo "SOCKS tunnel on 127.0.0.1:1080"; \
	else echo "SOCKS tunnel already up"; fi

ansible-proxmox: $(if $(filter jump,$(LAB_ACCESS)),tunnel-proxmox,) ## Configure every lab VM
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory/proxmox.yml site.yml

proxmox: packer-proxmox tf-proxmox opnsense-serve wait-gateway ansible-proxmox ## Path A end to end
	@echo "Lab is up. Run make seal-proxmox to remove the host's foothold on the lab bridge."

seal-proxmox: ## Remove the Proxmox host IP from the lab bridge (lab fully isolated)
	cd $(TF_DIR) && $(TF_ENV) TF_VAR_host_mgmt_on_lab=false terraform apply -input=false -auto-approve

destroy-proxmox: ## Destroy lab VMs, OPNsense and the lab bridge (templates kept)
	cd $(TF_DIR) && $(TF_ENV) terraform destroy -input=false -auto-approve
	rm -f $(ANSIBLE_DIR)/inventory/proxmox.yml

purge-templates: ## Also delete the Packer templates 9001-9004 on the Proxmox host
	ssh $(PROXMOX_SSH) 'for id in 9001 9002 9003 9004; do qm status $$id >/dev/null 2>&1 && qm destroy $$id --purge; done; true'

# ---------------------------------------------------------------- Path B: laptop
laptop: ## Path B: bring up the lab in VirtualBox (VAGRANT_PROVIDER=vmware_desktop for VMware)
	@command -v vagrant >/dev/null || { echo "install Vagrant first" >&2; exit 1; }
	@[[ -f .vault-pass ]] || { echo "run make init first" >&2; exit 1; }
	LAB_PROFILE=$(PROFILE) vagrant up --provider=$(or $(VAGRANT_PROVIDER),virtualbox)
	@echo "Lab is up. Run make seal-laptop to unplug every VM's NAT adapter."

seal-laptop: ## Unplug NAT adapters (lab isolated from host network and internet)
	./scripts/laptop-link.sh off

unseal-laptop: ## Replug NAT adapters (for updates)
	./scripts/laptop-link.sh on

destroy-laptop: ## Destroy all laptop VMs
	LAB_PROFILE=$(PROFILE) vagrant destroy -f

# ---------------------------------------------------------------- snapshots (both paths)
snapshot-name:
	@[[ "$(SNAPSHOT)" =~ ^[A-Za-z][A-Za-z0-9_-]{1,39}$$ ]] || { echo "SNAPSHOT must start with a letter, then letters, digits, - or _ (2 to 40 characters)" >&2; exit 1; }

snapshot-proxmox: snapshot-name ## Snapshot every Path A lab VM, OPNsense included (SNAPSHOT=baseline)
	$(PVE_SNAPSHOT) take $(SNAPSHOT) $(LAB_VMIDS)

restore-proxmox: snapshot-name ## Roll every Path A lab VM back to SNAPSHOT and start it
	$(PVE_SNAPSHOT) restore $(SNAPSHOT) $(LAB_VMIDS)

snapshots-proxmox: ## List Path A lab VM snapshots
	$(PVE_SNAPSHOT) list $(LAB_VMIDS)

snapshot-laptop: snapshot-name ## Snapshot every Path B VM (VirtualBox, SNAPSHOT=baseline)
	./scripts/laptop-snapshot.sh take $(SNAPSHOT)

restore-laptop: snapshot-name ## Roll every Path B VM back to SNAPSHOT and start it
	./scripts/laptop-snapshot.sh restore $(SNAPSHOT)

snapshots-laptop: ## List Path B VM snapshots
	./scripts/laptop-snapshot.sh list

# ---------------------------------------------------------------- quality
lint: ## yamllint, ansible-lint, shellcheck, packer fmt, terraform fmt
	yamllint -s .
	@[[ -f .vault-pass ]] || printf 'lint-only\n' > /tmp/cvg-cyberrange-vp
	cd $(ANSIBLE_DIR) && ANSIBLE_VAULT_PASSWORD_FILE=$$([[ -f ../.vault-pass ]] && echo ../.vault-pass || echo /tmp/cvg-cyberrange-vp) ansible-lint
	shellcheck scripts/*.sh $(PACKER_DIR)/scripts/*.sh
	packer fmt -check -recursive $(PACKER_DIR)
	terraform fmt -check -recursive $(TF_DIR)

validate: ## Offline validation (no hypervisor needed)
	cd $(PACKER_DIR) && packer init . >/dev/null && PKR_VAR_proxmox_url=https://x:8006/api2/json PKR_VAR_proxmox_api_token_id=x PKR_VAR_proxmox_api_token_secret=x PKR_VAR_lab_admin_password=x PKR_VAR_lab_admin_password_hash=x PKR_VAR_windows_admin_password=x packer validate .
	cd $(TF_DIR) && terraform init -backend=false -input=false >/dev/null && terraform validate
	@[[ -f .vault-pass ]] || printf 'syntax-check-only\n' > /tmp/cvg-cyberrange-vp
	cd $(ANSIBLE_DIR) && ANSIBLE_VAULT_PASSWORD_FILE=$$([[ -f ../.vault-pass ]] && echo ../.vault-pass || echo /tmp/cvg-cyberrange-vp) ansible-playbook -i inventory/laptop.yml site.yml --syntax-check
	@if command -v vagrant >/dev/null; then vagrant validate --ignore-provider; else echo "vagrant not installed: skipped vagrant validate"; fi
