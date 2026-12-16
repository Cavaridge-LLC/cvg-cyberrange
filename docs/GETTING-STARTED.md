# Getting started

From a fresh clone to a working lab and your first exercise. Read this once end to end before you start; the first build takes a few hours, most of it unattended.

> **Status:** every piece passes offline checks in CI, but the full build has not yet been run end to end on real hardware. Expect to tune something on your first build, and please report what you hit (see [Getting help](#getting-help)).
>
> **Use at your own risk.** The lab is provided as is, without warranty; see the README's [Disclaimer](../README.md#disclaimer).

## What you end up with

Six VMs on a private network, `10.10.10.0/24`, that cannot reach your home network:

| VM | IP | What it is for |
|---|---|---|
| fw01-opnsense | 10.10.10.1 | Firewall and gateway. Lets the lab reach the internet for updates, blocks it from your LAN |
| dc01 | 10.10.10.10 | Windows Server 2022 domain controller for `lab.local`, with practice users |
| win11 | 10.10.10.20 | Domain-joined Windows 11 workstation (not built on `lite`) |
| ubuntu | 10.10.10.30 | Linux target running web, SSH, FTP and database services |
| wazuh | 10.10.10.40 | Wazuh SIEM: collects logs from dc01, win11 and ubuntu and raises alerts |
| kali | 10.10.10.50 | Your attacker workstation |

You attack from `kali`, watch what Wazuh sees, and write it up. How the pieces fit together is in [HOW-IT-WORKS.md](HOW-IT-WORKS.md).

## 1. Pick a path

| If you have | Use | Profile |
|---|---|---|
| A spare machine with 32 GB RAM, 8 cores, 500 GB SSD | Path A: Proxmox VE | `full` |
| A spare machine with 16 GB RAM | Path A: Proxmox VE | `lite` |
| A laptop or desktop with 32 GB RAM and VirtualBox | Path B: laptop | `full` |
| A laptop with 16 GB RAM | Path B: laptop | `lite` (no Windows 11) |

Path A is the better lab: it runs all the time, the firewall is built for you and snapshots are fast. Path B is the quickest way to try it. Both use the same Ansible roles, so the lab behaves the same.

Exact per-VM sizes: [REQUIREMENTS.md](REQUIREMENTS.md).

## 2. Check prerequisites

Both paths, on the machine where you run `make` (Linux, macOS, or WSL2 on Windows):

- [ ] `git`, `make`, `openssl`, Python 3.10 or newer
- [ ] CPU virtualization enabled in firmware (VT-x or AMD-V)

Path A adds:

- [ ] Proxmox VE 8 or 9 installed on the lab machine, reachable from your workstation, with your SSH key in root's `authorized_keys`
- [ ] Packer 1.10+, Terraform 1.6+, `xorriso` and `sshpass` on your workstation
- [ ] Four ISOs uploaded to Proxmox ISO storage: Windows Server 2022 evaluation, Windows 11 Enterprise evaluation (skip on `lite`), `virtio-win.iso`, and the OPNsense DVD installer (decompressed `.iso`). Where to get each: [REQUIREMENTS.md](REQUIREMENTS.md#things-you-supply-path-a)

Path B adds:

- [ ] VirtualBox 7 (or VMware Workstation with the `vagrant-vmware-desktop` plugin) and Vagrant 2.4+
- [ ] About 30 GB free for Vagrant boxes; each Windows box is around 7 GB to download

## 3. Set up secrets

```bash
git clone https://github.com/Cavaridge-LLC/cvg-cyberrange.git
cd cvg-cyberrange
make init
```

`make init` installs the Python tools and Ansible collections, then creates two files you never commit (both are gitignored):

- `.env`: every lab password, randomly generated, plus your Proxmox settings for Path A.
- `.vault-pass` and `ansible/group_vars/all/vault.yml`: the same passwords, encrypted for Ansible.

Keep `.env` safe: it is how you log in to everything. To change a password later, edit `.env` and run `make secrets`.

**Path A only:** prepare the Proxmox host once, then fill in `.env`.

```bash
ssh root@<proxmox-ip> 'bash -s' < scripts/proxmox-bootstrap.sh   # prints an API token secret
$EDITOR .env        # PROXMOX_HOST, PROXMOX_NODE, PROXMOX_API_TOKEN_SECRET, storage names, ISO file names
make check-proxmox  # stops with a clear message if anything is missing
```

## 4. Build

Pick the profile with `PROFILE=lite` on any command, or set `LAB_PROFILE` in `.env`.

### Path A

```bash
make proxmox
```

This runs four stages. You only act in stage 3.

| Stage | What happens | Time (estimate) |
|---|---|---|
| 1. Packer | Builds four VM templates from the ISOs (ids 9001 to 9004) | 1 to 3 hours, the longest part |
| 2. Terraform | Creates the isolated bridge `vmbr1`, the firewall VM and the lab VMs | 5 to 15 minutes |
| 3. OPNsense import | **You:** install OPNsense from the VM console and load the prepared config. `make` waits until the firewall answers. Steps: [OPNSENSE.md](OPNSENSE.md) | About 5 minutes of your time |
| 4. Ansible | Builds the domain, joins win11, installs Wazuh, agents and tools | 30 to 60 minutes |

If a stage fails, fix the cause and rerun just that stage: `make packer-proxmox`, `make tf-proxmox`, `make opnsense-serve` or `make ansible-proxmox`. Every stage is safe to rerun.

### Path B

```bash
make laptop          # or: make laptop PROFILE=lite
```

Vagrant downloads the boxes, starts each VM and finally runs the same Ansible roles from inside the `ubuntu` VM. Expect 1 to 2 hours on the first run, mostly downloads. The firewall is optional on Path B ([OPNSENSE.md](OPNSENSE.md#path-b-laptop)).

## 5. Check the lab works

Run these before your first exercise. On Path A, open `kali` from the Proxmox console (it has a desktop). On Path B, see [Getting into the VMs](#getting-into-the-vms).

| Check | How (from `kali` unless noted) | Expected |
|---|---|---|
| Lab network is up | `nmap -sn 10.10.10.0/24` | Every VM in the table above answers |
| Domain works | `nslookup dc01.lab.local 10.10.10.10` | Answers with 10.10.10.10 |
| Wazuh dashboard | Browser to `https://10.10.10.40`, user `admin`, password in `ansible/artifacts/wazuh-passwords.txt` | Dashboard loads (accept the self-signed certificate) |
| Agents reporting | Dashboard, Agents | `dc01`, `win11` and `ubuntu` are Active |
| Sysmon reaches Wazuh | Dashboard, Threat Hunting, filter `data.win.system.channel: Microsoft-Windows-Sysmon/Operational` | Events from dc01 and win11 |
| Practice users exist | `nxc smb 10.10.10.10 -u jdoe -p '<AD_USER_PASSWORD from .env>'` | `[+] lab.local\jdoe` |
| Your LAN is unreachable (Path A) | `ping -c 3 <your home router's IP>` | 100% packet loss |

If a check fails, see [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

## 6. Seal the lab and take a snapshot

Sealing removes the last paths from the lab to your network that provisioning needed.

```bash
make seal-proxmox      # Path A: takes the Proxmox host off the lab bridge
make seal-laptop       # Path B: unplugs every VM's NAT adapter (VirtualBox)
```

Then save a clean starting point you can return to after every exercise:

```bash
make snapshot-proxmox  # or: make snapshot-laptop; the snapshot is named "baseline"
```

Details and limits: README, [Snapshots](../README.md#snapshots).

## 7. Run your first exercise

Start with [scenarios/01-network-discovery.md](../scenarios/01-network-discovery.md), then the other two in [scenarios/](../scenarios/README.md). Copy [LAB-JOURNAL.md](../LAB-JOURNAL.md) for each one and fill it in as you go. When you are done, restore the snapshot:

```bash
make restore-proxmox   # or: make restore-laptop
```

## Getting into the VMs

| VM | Path A (Proxmox) | Path B (laptop) | Login |
|---|---|---|---|
| kali | Proxmox console (desktop) | VirtualBox Manager, select `cvg-cyberrange-kali`, Show | Path A: `labadmin` / `LAB_ADMIN_PASSWORD`. Path B: `vagrant` / `vagrant` |
| ubuntu, wazuh | Console, or SSH from `kali` | `cd vagrant && vagrant ssh ubuntu` (works only while unsealed), or SSH from `kali` | Same as kali |
| dc01, win11 | Proxmox console | VirtualBox Manager, Show | `LAB\Administrator` / `WINDOWS_ADMIN_PASSWORD` |
| fw01-opnsense | `https://10.10.10.1` from `kali` | Same, if you imported it | `root` / `OPNSENSE_ROOT_PASSWORD` |

**Path B, Wazuh dashboard from your own browser:** while unsealed, run `cd vagrant && vagrant ssh wazuh -- -L 8443:localhost:443` and open `https://localhost:8443`.

All passwords are in `.env`. The full table is in the README under [Credentials](../README.md#credentials).

**Path A, after sealing:** the Proxmox host has no address on the lab, so SSH or Ansible from your workstation no longer reach it. Use the Proxmox console, or rerun `make tf-proxmox` to put the host back on the lab bridge (unseal) and `make seal-proxmox` again when you are done.

## Day to day

| Task | Path A | Path B |
|---|---|---|
| Stop the lab | Proxmox GUI, shut down the VMs (they start again on host boot) | VirtualBox Manager, Close, Save State |
| Start the lab | Start `fw01-opnsense` and `dc01` first, then the rest | VirtualBox Manager, Start, Headless Start; then `make seal-laptop` |
| Undo an exercise | `make restore-proxmox` | `make restore-laptop` |
| Install updates | Lab VMs reach the internet through OPNsense | `make unseal-laptop`, update, `make seal-laptop` |
| Rebuild from scratch | `make destroy-proxmox && make proxmox` | `make destroy-laptop && make laptop` |

The Windows evaluations expire: Server 2022 after 180 days, Windows 11 after 90. A snapshot does not reset the clock; rebuild when they expire.

## Safety rules

- Attack only the lab: everything inside `10.10.10.0/24`.
- Keep the lab sealed while you work.
- The practice accounts and the `svc_sql` service are weak on purpose. Never reuse these images, accounts or passwords anywhere else.
- Never connect the lab to a production or work network.

## Getting help

1. [TROUBLESHOOTING.md](TROUBLESHOOTING.md) covers the known sticking points by stage.
2. Search or open an issue on GitHub with your path, profile, the `make` target that failed and its last 30 lines of output. Remove passwords first.
3. Security problems in this project go through [SECURITY.md](../SECURITY.md), not public issues.
