# Requirements

## Host sizing

Numbers come from `config/profiles.yml`. Host totals leave headroom for the hypervisor and Packer builds.

### full (~32 GB RAM, 8 cores, 500 GB disk)

| VM | vCPU | RAM | Disk |
|---|---|---|---|
| fw01-opnsense | 2 | 2 GB | 16 GB |
| dc01 | 2 | 4 GB | 60 GB |
| win11 | 2 | 4 GB | 64 GB |
| ubuntu | 1 | 2 GB | 30 GB |
| wazuh | 4 | 8 GB | 100 GB |
| kali | 2 | 4 GB | 80 GB |
| **Total** | 13 (overcommit is fine) | 24 GB | 350 GB + ~60 GB templates + ISOs |

### lite (~16 GB RAM, 4 cores, 250 GB disk)

| VM | vCPU | RAM | Disk |
|---|---|---|---|
| fw01-opnsense | 1 | 1 GB | 16 GB |
| dc01 | 2 | 3 GB | 50 GB |
| win11 | not built | | |
| ubuntu | 1 | 1 GB | 20 GB |
| wazuh | 2 | 4 GB (1 GB heap) | 50 GB |
| kali | 2 | 3 GB | 50 GB |
| **Total** | 8 | 12 GB | 186 GB + templates + ISOs |

Wazuh's own guidance for an all-in-one node is 4 vCPU / 8 GB; `lite` runs below that with the installer's hardware check skipped (`-i`). Expect a slower dashboard, and keep agent count low.

SSD storage strongly recommended. CPU virtualization (VT-x/AMD-V) must be enabled in firmware. Windows 11 on Path A uses a virtual TPM and Secure Boot (OVMF); both are created by Packer/Terraform.

## Software

| Tool | Path | Version tested in validation |
|---|---|---|
| Proxmox VE | A | 8.x or 9.x |
| Packer + proxmox plugin | A | 1.16.3 in CI (1.11 earlier), plugin 1.2.x |
| Terraform + bpg/proxmox | A | 1.17.3 in CI (1.9 earlier), provider 0.124 |
| xorriso | A | any (Packer builds the unattend CD) |
| sshpass | A | any (password SSH to Linux VMs) |
| VirtualBox | B | 7.x |
| VMware Workstation + vagrant-vmware-desktop | B (alternate) | 17.x |
| Vagrant | B | 2.4 |
| Python, ansible-core, pywinrm | both | Python 3.10+, ansible-core 2.16 to 2.21 |

## Things you supply (Path A)

| Item | `.env` key | Where it comes from |
|---|---|---|
| Proxmox host IP | `PROXMOX_HOST` | Your Proxmox box |
| Node name | `PROXMOX_NODE` | Datacenter tree in the Proxmox GUI (often `pve`) |
| API token id and secret | `PROXMOX_API_TOKEN_ID`, `PROXMOX_API_TOKEN_SECRET` | Printed by `scripts/proxmox-bootstrap.sh` |
| ISO storage | `PROXMOX_ISO_STORAGE` | Storage with content type ISO (often `local`) |
| VM disk storage | `PROXMOX_VM_STORAGE` | Often `local-lvm` or a ZFS pool |
| Uplink bridge | `PROXMOX_WAN_BRIDGE` | Bridge with DHCP and internet (often `vmbr0`) |
| Windows Server 2022 eval ISO file name | `WS2022_ISO_FILE` | Microsoft Evaluation Center, uploaded to ISO storage |
| Windows 11 Enterprise eval ISO file name | `WIN11_ISO_FILE` | Microsoft Evaluation Center (skip on lite) |
| virtio-win ISO file name | `VIRTIO_ISO_FILE` | fedorapeople.org virtio-win stable |
| OPNsense DVD ISO file name | `OPNSENSE_ISO_FILE` | opnsense.org, decompressed |
| SSH as root to the host | `PROXMOX_SSH_USER` | Your SSH key in root's authorized_keys |

VM ids 9001 to 9004 (templates) and 9100 to 9150 (lab) must be free. The lab bridge `vmbr1` must not already exist; change `lab_bridge` in Terraform if it does.

Windows image indexes: the Server 2022 eval ISO uses index 2 for Standard Evaluation (Desktop Experience). If your ISO differs, run `dism /Get-WimInfo /WimFile:D:\sources\install.wim` and set `ws2022_image_index` / `win11_image_index`.
