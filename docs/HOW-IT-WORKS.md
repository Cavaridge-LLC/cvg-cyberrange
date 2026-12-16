# How it works

For anyone changing, extending or reviewing the lab. If you only want to use it, start with [GETTING-STARTED.md](GETTING-STARTED.md).

## Design in one paragraph

One configuration file (`config/profiles.yml`) describes the network, the VMs and two sizing profiles. Two build paths turn it into VMs: Path A with Packer and Terraform on Proxmox, Path B with Vagrant on a laptop. Both then run the same Ansible playbook (`ansible/site.yml`) to configure every VM. Secrets are generated locally into `.env` and an encrypted Ansible vault; nothing secret is in git. Isolation comes from a network with no physical uplink, a firewall that blocks private address ranges, and a "seal" step that removes the paths provisioning needed.

## Network and isolation

```mermaid
flowchart LR
    home["Home LAN / internet"] --- wan["Uplink: vmbr0 (A) or per-VM NAT (B)"]
    wan --- fw["fw01-opnsense<br/>10.10.10.1"]
    fw --- lab["Lab network 10.10.10.0/24<br/>vmbr1 (A) or labnet (B)<br/>no physical port"]
    host["Proxmox host 10.10.10.2<br/>(provisioning only)"] -.- lab
    lab --- vms["dc01 .10, win11 .20, ubuntu .30,<br/>wazuh .40, kali .50"]
```

| Layer | Path A | Path B |
|---|---|---|
| Lab network | Linux bridge `vmbr1`, created by Terraform with no physical port | VirtualBox internal network `labnet`, invisible to the host |
| Way out | OPNsense: LAN `vmbr1`, WAN `vmbr0` | Each VM's NAT adapter (adapter 1); OPNsense optional |
| Firewall policy | Lab to firewall: allow. Lab to 10/8, 172.16/12, 192.168/16: block and log. Lab to anything else: allow (updates). WAN inbound: none. Details: [OPNSENSE.md](OPNSENSE.md#policy-in-configxml) | Same, if you import OPNsense |
| Provisioning foothold | Proxmox host holds 10.10.10.2 on `vmbr1` so Ansible can reach the VMs | Vagrant manages VMs over their NAT adapters |
| Seal | `make seal-proxmox`: Terraform removes the host's lab IP | `make seal-laptop`: unplugs every adapter 1 (VirtualBox) |
| Unseal | `make tf-proxmox` (the default puts the IP back) | `make unseal-laptop` |

On VMware (Path B), Vagrant uses a host-only network instead of an internal one, which the host can reach. Treat it as less isolated.

## Build pipeline

### Path A (Proxmox)

```mermaid
flowchart LR
    iso["ISOs on Proxmox storage"] --> packer["Packer<br/>templates 9001-9004"]
    packer --> tf["Terraform<br/>vmbr1, VMs 9100-9150,<br/>inventory/proxmox.yml"]
    tf --> opn["OPNsense import<br/>(manual, console)"]
    opn --> ans["Ansible site.yml<br/>over SSH jump + WinRM SOCKS"]
```

| Stage | Code | Output |
|---|---|---|
| Templates | `packer/proxmox/`: unattended installs (Windows `Autounattend.xml`, Ubuntu autoinstall, Kali preseed), Cloudbase-Init or cloud-init, QEMU agent | Templates `tpl-ubuntu` 9001, `tpl-kali` 9002, `tpl-ws2022` 9003, `tpl-win11` 9004 |
| Infrastructure | `terraform/proxmox/`, provider `bpg/proxmox`; reads `config/profiles.yml` with `yamldecode` | Lab bridge, OPNsense VM 9100 from ISO, lab VMs cloned from templates with static IPs, `ansible/inventory/proxmox.yml` |
| Firewall | `opnsense/config.xml.tmpl`, rendered by `scripts/render-opnsense.py`, served from the host by `make opnsense-serve` | Configured OPNsense ([OPNSENSE.md](OPNSENSE.md)) |
| Configuration | `ansible/site.yml` | Everything inside the VMs |

Ansible runs on your workstation. With `LAB_ACCESS=jump` (default) it reaches Linux VMs with SSH `ProxyJump` through the Proxmox host and Windows VMs over WinRM through a SOCKS tunnel (`make tunnel-proxmox`). With `LAB_ACCESS=direct` you run `make` on the Proxmox host itself.

### Path B (laptop)

`vagrant/Vagrantfile` reads the same `config/profiles.yml`, starts prebuilt boxes (`gusztavvargadr/windows-server-2022-standard`, `gusztavvargadr/windows-11`, `bento/ubuntu-24.04`, `kalilinux/rolling`), gives each VM a NAT adapter plus a `labnet` adapter with its static IP, and defines `ubuntu` last. `ubuntu` is the Ansible controller: it installs Ansible in a virtualenv and runs `site.yml` with `ansible_local` against the others over `labnet`, using `ansible/inventory/laptop.yml`. Your host needs no Ansible.

## Configuration: what reads what

| File | Holds | Read by |
|---|---|---|
| `config/profiles.yml` | Network plan, IPs, VM ids, `full` and `lite` sizes. The single source of truth | Terraform, Vagrant, Ansible, Makefile (VM ids for snapshots) |
| `.env` (from `.env.example`) | Generated lab passwords, Proxmox settings, ISO file names, profile | Makefile (exported to Packer and Terraform as `PKR_VAR_*` and `TF_VAR_*`), `init-secrets.sh`, `render-opnsense.py` |
| `ansible/group_vars/all/vault.yml` | Lab passwords, encrypted with Ansible Vault (key in `.vault-pass`) | Ansible |
| `ansible/group_vars/all/main.yml` | Domain name, practice users and groups, Wazuh version line, DNS forwarders | Ansible |
| `ansible/inventory/*.yml` | Hosts and groups: `dc`, `win_members`, `wazuh_manager`, `ubuntu_targets`, `attackers` | Ansible |

`make secrets` (part of `make init`) copies `.env.example` to `.env`, replaces each `CHANGE_ME` with a random password, writes `.vault-pass` and renders the encrypted vault. Rerunning it keeps existing values.

## Ansible roles

`site.yml` runs these plays in order:

| Order | Role | Hosts | Does |
|---|---|---|---|
| 1 | `wazuh_manager` | wazuh | Wazuh all-in-one installer (manager, indexer, dashboard), sizes the indexer heap per profile, copies the dashboard password to `ansible/artifacts/`. Installs the lab's detection rules, a shared agent config (extra log sources) and a syslog listener for OPNsense |
| 2 | `ad_dc` | dc01 | Promotes the `lab.local` forest with DNS, sets forwarders, creates the `Lab` OU, the `Lab Helpdesk` group, users `jdoe`, `asmith`, `svc_sql`, and the `svc_sql` SPN |
| 3 | `win_member` | win11 | Points DNS at the DC, joins the domain, installs Wireshark with Chocolatey |
| 4 | `ubuntu_target` | ubuntu | Apache with a landing page, OpenSSH, vsftpd, MariaDB, auditd; host firewall off so scans see the services |
| 5 | `kali_tools` | kali | Nmap, Wireshark, Burp Suite Community, Metasploit (with its database), Impacket, NetExec, hashcat, Hydra |
| 6 | `sysmon` | dc01, win11 | Sysinternals Sysmon with a pinned, checksummed sysmon-modular config |
| 7 | `wazuh_agent` | dc01, win11, ubuntu | Agent matching the manager's installed version, enrolled with the manager |

Every role is idempotent, so rerunning the playbook is the fix for most partial failures.

## Common changes

| Change | Where |
|---|---|
| VM sizes, or what `lite` leaves out | `config/profiles.yml` under `profiles` |
| Practice users, groups or SPNs | `ad_lab_users` and `ad_lab_groups` in `ansible/group_vars/all/main.yml` |
| Tools on Kali | `kali_tools_packages` in `ansible/roles/kali_tools/defaults/main.yml` |
| Services on the Ubuntu target | `ubuntu_target_packages` in `ansible/roles/ubuntu_target/defaults/main.yml` |
| Wazuh version | `wazuh_install_major` in `ansible/group_vars/all/main.yml`; agents follow the manager |
| Firewall rules | `opnsense/config.xml.tmpl`, then `make opnsense-config` |
| Detection rules | `ansible/roles/wazuh_manager/files/cyberrange_rules.xml` (ids 100100 to 100199) |
| Logs the agents collect | `ansible/roles/wazuh_manager/files/agent.conf` (pushed by the manager to every agent) |
| Sysmon config | `sysmon_config_release` and `sysmon_config_sha256` in `ansible/roles/sysmon/defaults/main.yml`; change both together |
| A new VM | 1. `machines` and both `profiles` in `config/profiles.yml`. 2. `vm_catalog` in `terraform/proxmox/main.tf` (template and group). 3. `BOXES` in `vagrant/Vagrantfile`. 4. The group in `ansible/inventory/laptop.yml` and `terraform/proxmox/templates/inventory.yml.tftpl`. 5. A play in `ansible/site.yml` |

Keep every new VM inside `10.10.10.0/24` and off any route to a home or work network.

## Quality checks

`make lint validate` runs yamllint, ansible-lint (production profile), shellcheck, `packer fmt` and `validate`, `terraform fmt` and `validate`, an Ansible syntax check and `vagrant validate`, all offline with no hypervisor. CI ([.github/workflows/ci.yml](../.github/workflows/ci.yml)) runs the same target on every pull request and every push to `main`. Nothing in CI builds VMs, so a green check means the code is well formed, not that a build works on hardware.
