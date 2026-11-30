# Troubleshooting

## Packer (Path A)

- **Ubuntu or Kali sits at the boot menu.** Boot commands type into the console over VNC. Watch the VM console in Proxmox; raise `boot_wait` in `packer/proxmox/linux.pkr.hcl` if the menu appears later than 10 s on your hardware.
- **Packer's HTTP server is unreachable from the VM.** The template VM sits on `PROXMOX_WAN_BRIDGE` and fetches autoinstall/preseed from the machine running Packer. Allow inbound TCP 8000 to 9000 on that machine, or run Packer on the Proxmox host.
- **Windows setup asks which edition or which disk.** The image index is wrong for your ISO (see docs/REQUIREMENTS.md), or the virtio CD did not get letter D to G. Check the answer file driver paths.
- **Windows never answers WinRM.** Open the console: `C:\Windows\Temp\setup-winrm.log` shows the first-logon script. The QEMU guest agent must be running for Packer to learn the IP.
- **`cd_content` errors.** Install `xorriso` (or `mkisofs`/`genisoimage`) on the machine running Packer.

## Terraform

- **Windows clones keep the template hostname or no IP.** Cloudbase-Init reads the cloud-init drive (`configdrive2`). Check `C:\Program Files\Cloudbase Solutions\Cloudbase-Init\log\cloudbase-init.log`.
- **`vmbr1` already exists.** Set `lab_bridge` to an unused name (`TF_VAR_lab_bridge=vmbr9`).

## Ansible

- **WinRM timeouts with LAB_ACCESS=jump.** Check the tunnel: `make tunnel-proxmox`, then `curl --socks5-hostname 127.0.0.1:1080 http://10.10.10.10:5985/wsman` should return HTTP 405.
- **Domain join fails with DNS errors.** The DC promotion reboots twice; re-run `make ansible-proxmox` (all roles are idempotent).
- **Wazuh install fails on lite.** The all-in-one installer wants 4 vCPU / 8 GB. `lite` passes `-i` to skip the check; give the VM 6 GB if the indexer will not start.
- **Wireshark on Windows shows no interfaces.** Npcap's free edition has no silent install. On win11, run the Npcap installer once from `C:\ProgramData\chocolatey\lib\wireshark` or download it from npcap.com.

## Vagrant (Path B)

- **Windows boxes are large.** First `vagrant up` downloads ~7 GB per Windows box.
- **WinRM from the controller fails.** The Windows prep provisioner marks networks Private and opens 5985 on all profiles; re-run `vagrant provision dc01`.
- **Host-only vs internal.** VirtualBox uses an internal network (`labnet`), invisible to the host. VMware has no internal networks; Vagrant creates a host-only vmnet instead, which the host can reach. Treat VMware as less isolated and seal adapters by hand.
