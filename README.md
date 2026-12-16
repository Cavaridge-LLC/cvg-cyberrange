# cvg-cyberrange

Build an isolated cybersecurity home lab (Active Directory, Wazuh SIEM, Kali, OPNsense) from code, on Proxmox VE or a laptop.

[![CI](https://github.com/Cavaridge-LLC/cvg-cyberrange/actions/workflows/ci.yml/badge.svg)](https://github.com/Cavaridge-LLC/cvg-cyberrange/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Terraform](https://img.shields.io/badge/terraform-%E2%89%A51.6-7B42BC?logo=terraform&logoColor=white)](terraform/proxmox)
[![Ansible](https://img.shields.io/badge/ansible--core-2.16%2B-EE0000?logo=ansible&logoColor=white)](ansible)

Infrastructure as code for an isolated cybersecurity home lab: an Active Directory domain, Windows and Linux targets, a Wazuh SIEM and a Kali attacker, all behind an OPNsense firewall with no route to your home network.

Two ways to run it, one set of Ansible roles:

| | Path A: Proxmox VE | Path B: Laptop |
|---|---|---|
| Hypervisor | Proxmox VE 8 or 9 on a dedicated box | VirtualBox 7 (default) or VMware Workstation |
| Build | Packer templates from ISOs, Terraform (bpg/proxmox) | Vagrant boxes (prebuilt) |
| Firewall | OPNsense VM, WAN on `vmbr0`, LAN on isolated `vmbr1` | OPNsense optional, manual import (docs/OPNSENSE.md) |
| Config | Ansible over WinRM and SSH | Same Ansible roles, run from inside the lab (`ansible_local`) |
| Entry point | `make proxmox` / `make destroy-proxmox` | `make laptop` / `make destroy-laptop` |
| Best for | An always-on lab, snapshots, more RAM | Trying it out, travel, no spare hardware |
| First build time | 2 to 4 hours (template builds) | 1 to 2 hours (box downloads) |

## Start here

New to the lab? Read these in order.

| # | Read | For |
|---|---|---|
| 1 | [Getting started](docs/GETTING-STARTED.md) | Pick a path, build the lab, check it works, run your first exercise |
| 2 | [Starter scenarios](scenarios/README.md) | Three worked attacks with the Wazuh alerts to look for |
| 3 | [How it works](docs/HOW-IT-WORKS.md) | Network and isolation, the build pipeline, and how to change things |
| 4 | [Requirements](docs/REQUIREMENTS.md), [OPNsense import](docs/OPNSENSE.md), [Troubleshooting](docs/TROUBLESHOOTING.md) | Reference while you build |

> **Status:** everything passes the offline checks in CI, but the full build has not yet been run end to end on real hardware. Expect to tune something on your first build, and please open an issue with what you hit.
>
> **Use at your own risk.** This is lab software with deliberately weak accounts and services, provided as is, without warranty. See [Disclaimer](#disclaimer).

## What gets built

```mermaid
flowchart TB
    net["Home LAN / internet"] --- wan["vmbr0 (Path B: per-VM NAT, unplugged by make seal-laptop)"]
    wan --- fw["fw01-opnsense<br/>WAN | LAN 10.10.10.1<br/>blocks lab to RFC1918"]
    fw --- lab["vmbr1 / labnet<br/>10.10.10.0/24, no physical uplink"]
    lab --- dc01["dc01 10.10.10.10<br/>WS2022 DC, lab.local DNS<br/>+ Wazuh agent"]
    lab --- win11["win11 10.10.10.20<br/>Win11 Ent, domain-joined<br/>Wireshark + agent"]
    lab --- ubuntu["ubuntu 10.10.10.30<br/>Ubuntu 24.04 target<br/>+ agent"]
    lab --- wazuh["wazuh 10.10.10.40<br/>Wazuh AIO: manager,<br/>indexer, dashboard"]
    lab --- kali["kali 10.10.10.50<br/>Kali rolling: Nmap, Wireshark,<br/>Burp Suite CE, Metasploit"]
```

| VM | OS | Role | Ansible role(s) |
|---|---|---|---|
| fw01-opnsense | OPNsense | Lab gateway; blocks lab to RFC1918, allows lab to internet | (config.xml, see docs/OPNSENSE.md) |
| dc01 | Windows Server 2022 Std Eval | AD DS + DNS for `lab.local`, practice users, Sysmon | `ad_dc`, `sysmon`, `wazuh_agent` |
| win11 | Windows 11 Enterprise Eval | Domain-joined target, Wireshark, Sysmon | `win_member`, `sysmon`, `wazuh_agent` |
| ubuntu | Ubuntu 24.04 | Target with Apache, SSH, FTP, MariaDB | `ubuntu_target`, `wazuh_agent` |
| wazuh | Ubuntu 24.04 | Wazuh single-node all-in-one SIEM | `wazuh_manager` |
| kali | Kali rolling | Attacker: Nmap, Wireshark, Burp Suite Community, Metasploit, Impacket, NetExec, hashcat, Hydra | `kali_tools` |

pfSense works as an alternative firewall with the same topology (WAN on the uplink, LAN on the lab bridge, block lab to RFC1918, allow lab to internet). The rendered `config.xml` is OPNsense-only; on pfSense, create the same four rules by hand.

## Sizing profiles

Hardware is up to you, so pick a profile in `.env` (`LAB_PROFILE`) or per command (`make laptop PROFILE=lite`). Sizes live in `config/profiles.yml`.

| Profile | Host RAM | Cores | Disk | Differences |
|---|---|---|---|---|
| `full` | ~32 GB | 8 | 500 GB | All six VMs, Wazuh 8 GB RAM / 2 GB heap |
| `lite` | ~16 GB | 4 | 250 GB | No Windows 11 target, Wazuh 4 GB RAM / 1 GB heap, smaller disks |

Details and per-VM numbers: [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md).

## Prerequisites

Both paths:
- Linux or macOS shell (Windows: use WSL2), `make`, `openssl`, Python 3.10+
- `make init` installs Python deps (`ansible-core`, `pywinrm`, `bcrypt`, linters) and Ansible collections

Path A adds: Packer 1.10+, Terraform 1.6+, `xorriso` (Packer builds the answer-file CD), `sshpass`, SSH access to the Proxmox host as root, and these ISOs uploaded to Proxmox ISO storage:
- Windows Server 2022 evaluation ISO (Microsoft Evaluation Center, free, 180 days)
- Windows 11 Enterprise evaluation ISO (Microsoft Evaluation Center, free, 90 days; skip on `lite`)
- `virtio-win.iso` (Fedora virtio-win stable)
- OPNsense DVD installer ISO, decompressed (`.iso.bz2` to `.iso`)

Ubuntu 24.04 and Kali ISOs are downloaded by Proxmox itself; `scripts/resolve-isos.sh` finds the current file names and checksums.

Path B adds: VirtualBox 7 (or VMware Workstation plus the `vagrant-vmware-desktop` plugin and utility) and Vagrant 2.4+.

## Quickstart, Path A (Proxmox)

```bash
# 1. On the Proxmox host, once: create the automation user, role and API token
ssh root@<pve-ip> 'bash -s' < scripts/proxmox-bootstrap.sh

# 2. On your workstation
make init                     # creates .env with random passwords + encrypted Ansible vault
$EDITOR .env                  # set PROXMOX_HOST, PROXMOX_NODE, PROXMOX_API_TOKEN_SECRET, storage names, ISO file names
make check-proxmox

# 3. Build everything
make proxmox                  # packer -> terraform apply -> OPNsense import -> ansible
#    It pauses at wait-gateway until you finish the OPNsense console import (docs/OPNSENSE.md, ~5 minutes).

# 4. Close the host's foothold on the lab bridge
make seal-proxmox

# Tear down (templates kept; make purge-templates removes them)
make destroy-proxmox
```

Ansible runs on your workstation and reaches the lab through the Proxmox host (SSH ProxyJump for Linux, a SOCKS tunnel for WinRM). If you run `make` on the Proxmox host itself, add `LAB_ACCESS=direct`.

Steps can be run on their own: `make packer-proxmox`, `make tf-proxmox`, `make opnsense-serve`, `make ansible-proxmox`.

## Quickstart, Path B (laptop)

```bash
make init
make laptop                   # or: make laptop PROFILE=lite
make seal-laptop              # unplug every VM's NAT adapter: lab only talks on labnet
# later
make unseal-laptop            # replug for updates
make destroy-laptop
```

VMware Workstation: set `VAGRANT_PROVIDER=vmware_desktop` in `.env`. `seal-laptop` is VirtualBox-only; on VMware disconnect Network Adapter 1 in each VM.

The `ubuntu` VM is created last and runs the same `ansible/site.yml` against the other VMs over `labnet`, so the host OS does not need Ansible.

## Snapshots

Take a snapshot once the lab is built and sealed, then roll back to it after each exercise.

```bash
make snapshot-proxmox                          # or make snapshot-laptop; name defaults to "baseline"
make snapshot-laptop SNAPSHOT=pre-kerberoast   # any name: letters, digits, - and _
make snapshots-proxmox                         # list (or make snapshots-laptop)
make restore-proxmox                           # every VM back to "baseline" and started (or make restore-laptop)
```

- Every lab VM moves together, OPNsense included. Restore the whole lab, not one VM: win11's machine account password drifts away from the DC's copy if only one of them goes back.
- Running VMs are snapshotted with their memory, so a restore comes back running. The scripts check every VM before changing any, so a missing or duplicate name stops the command before anything happens.
- Path A needs VM storage that supports snapshots (LVM-thin, ZFS, Ceph RBD or qcow2 on directory storage). Plain LVM does not.
- Path B is VirtualBox only, like `seal-laptop`. On VMware use the snapshot manager or `vagrant snapshot`. Run `make seal-laptop` again after a restore to be sure the NAT adapters are unplugged.
- Snapshots use disk. Delete old ones with `qm delsnapshot <vmid> <name>` on the Proxmox host or `VBoxManage snapshot <vm> delete <name>`.
- A snapshot does not reset the Windows evaluation clock.

## Credentials

Nothing is hardcoded. `make init` runs `scripts/init-secrets.sh`, which:
1. copies `.env.example` to `.env` and replaces every `CHANGE_ME` with a random password,
2. writes `.vault-pass` and renders `ansible/group_vars/all/vault.yml`, encrypted with Ansible Vault.

`.env`, `.vault-pass`, the vault file, Terraform state, ISOs and `build/` are gitignored. Edit `.env` and re-run `make secrets` to rotate. After install, the Wazuh dashboard password is copied to `ansible/artifacts/wazuh-passwords.txt` (gitignored).

| Login | User | Password (.env key) |
|---|---|---|
| Linux VMs (Path A) | `labadmin` | `LAB_ADMIN_PASSWORD` |
| Windows local / domain admin | `Administrator` / `LAB\Administrator` | `WINDOWS_ADMIN_PASSWORD` |
| AD practice users (`jdoe`, `asmith`, `svc_sql`) | | `AD_USER_PASSWORD` |
| DSRM | | `AD_SAFE_MODE_PASSWORD` |
| OPNsense | `root` | `OPNSENSE_ROOT_PASSWORD` |
| Wazuh dashboard `https://10.10.10.40` | `admin` | `ansible/artifacts/wazuh-passwords.txt` |
| Path B first contact | `vagrant` | `vagrant` (box default, lab network only) |

## Build checklist

The ten steps from the lab plan, and where each one lives here.

| # | Step | How it is done |
|---|---|---|
| 1 | Install a hypervisor | Proxmox VE on the lab box (Path A) or VirtualBox/VMware on the laptop (Path B) |
| 2 | Deploy Kali, Ubuntu, Windows | Packer + Terraform (A) or Vagrant (B) |
| 3 | Create an isolated network | `vmbr1` with no uplink (A), VirtualBox internal network `labnet` (B) |
| 4 | Configure Active Directory | `ad_dc` role: `lab.local` forest, DNS, Lab OU and practice users; `win_member` joins win11 |
| 5 | Put a firewall in front (OPNsense) | Terraform VM + rendered `config.xml` (docs/OPNSENSE.md) |
| 6 | Deploy the SIEM (Wazuh) | `wazuh_manager` all-in-one; `wazuh_agent` on dc01, win11, ubuntu |
| 7 | Capture traffic with Wireshark | Installed on Kali and win11 (Npcap needs one click on Windows, see docs/TROUBLESHOOTING.md) |
| 8 | Scan with Nmap, authorized targets only | From Kali against `10.10.10.0/24` only |
| 9 | Test only inside the lab | OPNsense blocks lab to RFC1918; `seal-*` targets remove remaining paths |
| 10 | Document findings | Copy `LAB-JOURNAL.md` per experiment; start with the exercises in [`scenarios/`](scenarios/README.md) |

## Safety

- Only test systems you own. Everything here targets `10.10.10.0/24` inside the lab.
- The lab network has no route to the home LAN: `vmbr1`/`labnet` has no physical port, and OPNsense blocks the lab from 10/8, 172.16/12 and 192.168/16 while allowing outbound internet for updates.
- During provisioning only, the Proxmox host holds `10.10.10.2` on `vmbr1` (IP forwarding stays off on Proxmox by default) and Path B VMs keep their NAT adapter. Run `make seal-proxmox` or `make seal-laptop` when provisioning is done.
- WinRM runs over HTTP with Basic auth enabled for Packer. That is acceptable only on this isolated network.
- Practice accounts and the `svc_sql` SPN are deliberately weak targets. Never reuse these images or passwords outside the lab.
- Windows evaluations expire: Server 2022 after 180 days, Windows 11 Enterprise after 90. Rebuild with `make destroy-proxmox && make proxmox`.

## Starter scenarios

Three worked exercises in [`scenarios/`](scenarios/README.md), each mapped to MITRE ATT&CK with the Wazuh alerts to look for:

1. [Network discovery](scenarios/01-network-discovery.md) (T1046)
2. [Kerberoasting `svc_sql`](scenarios/02-kerberoasting.md) (T1558.003)
3. [Password spraying](scenarios/03-password-spraying.md) (T1110.003)

The expected alerts are from the stock Wazuh ruleset and not yet confirmed on a real build; each exercise marks them UNVERIFIED and includes a local rule to fill the likely gap.

## Validation status

[CI](.github/workflows/ci.yml) runs `make lint validate` on every pull request and every push to `main`, with no VMs started: `packer validate` and `packer fmt`, `terraform validate` and `terraform fmt`, `ansible-playbook --syntax-check`, `ansible-lint` (production profile), `yamllint`, `shellcheck` and `vagrant validate`. Not yet exercised against real hardware: unattended installs, the OPNsense import, and the Ansible runs. Run `make validate lint` after changes. Expect to tune boot commands once on first build (docs/TROUBLESHOOTING.md).

## Layout

```
config/profiles.yml        network plan, IPs, VM ids, full/lite sizing (single source of truth)
packer/proxmox/            proxmox-iso templates: ubuntu, kali, ws2022, win11 (+ answer files, preseed, autoinstall)
terraform/proxmox/         bpg/proxmox: vmbr1, OPNsense VM, lab VMs, generated Ansible inventory
ansible/                   site.yml, roles: ad_dc, win_member, wazuh_manager, wazuh_agent, kali_tools, ubuntu_target
vagrant/Vagrantfile        Path B
opnsense/config.xml.tmpl   firewall policy template
scripts/                   secrets, ISO lookup, Proxmox bootstrap, OPNsense render, helpers
docs/                      getting started, how it works, requirements, OPNsense import, troubleshooting
scenarios/                 starter exercises: network discovery, Kerberoasting, password spraying
LAB-JOURNAL.md             template for documenting experiments
```

## Contributing

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first, and run `make validate lint` before you open a pull request. Report security problems privately as described in [SECURITY.md](SECURITY.md).

## License

This project is licensed under the [MIT License](LICENSE), copyright (c) 2026 Cavaridge, LLC.

Third-party tools installed or downloaded by this project (including Proxmox VE, OPNsense, Wazuh, Kali Linux, Ubuntu, Packer, Terraform, Ansible, Vagrant and their plugins and collections, Sysinternals Sysmon and the sysmon-modular configuration) keep their own licenses. The `sysmon` role accepts the Sysinternals license on the lab's Windows VMs when it installs Sysmon. Windows Server and Windows 11 evaluation images are licensed by Microsoft under their evaluation terms. This repository does not include or redistribute any of these images or tools; you download them from their publishers.

## Disclaimer

**Use at your own risk.** For education in an isolated lab only. Test only systems you own or are authorized to assess. The lab contains deliberately weak accounts and services; never connect it to a production network or reuse its images or passwords elsewhere. This software is provided as is, without warranty of any kind, as stated in the [license](LICENSE).
