# OPNsense: one-time import

Terraform creates `fw01-opnsense` (VM 9100) with two NICs and the installer ISO attached:

| NIC | Bridge | OPNsense name | Role |
|---|---|---|---|
| net0 | `vmbr1` (lab, no uplink) | `vtnet0` | LAN 10.10.10.1/24 |
| net1 | `vmbr0` (uplink) | `vtnet1` | WAN, DHCP from your home router |

The OPNsense installer is interactive, so this is the one manual step in Path A. `make proxmox` waits for it (`wait-gateway`) and continues on its own once 10.10.10.1:443 answers. `make opnsense-serve` has already put the rendered `config.xml` on the Proxmox host at `http://10.10.10.2:8000/config.xml` for one hour.

## Path A (Proxmox)

1. Proxmox GUI: VM 9100 `fw01-opnsense` > Console.
2. At the login prompt, log in as `installer` / `opnsense`.
3. Install with defaults (UFS is fine for a lab), pick the 16 GB disk, set any root password, reboot. Boot order already prefers the disk.
4. Log in as `root` with the password you just set.
5. Menu option `1` (Assign interfaces): no LAGGs, no VLANs, WAN = `vtnet1`, LAN = `vtnet0`.
6. Menu option `2` (Set interface IP address): LAN, `10.10.10.1`, prefix `24`, no upstream gateway, no IPv6, enable DHCP is optional (lab VMs use static IPs), keep HTTPS.
7. Menu option `8` (Shell):
   ```sh
   fetch -o /conf/config.xml http://10.10.10.2:8000/config.xml && reboot
   ```
8. After reboot the root password is `OPNSENSE_ROOT_PASSWORD` from `.env`. The GUI is at `https://10.10.10.1` from inside the lab (Kali's browser).

If the hour has passed, run `make opnsense-serve` again.

## Path B (laptop)

There is no maintained Vagrant box for OPNsense, so import it by hand if you want the firewall on the laptop:

1. Download the OPNsense DVD ISO and create a FreeBSD 64-bit VM (1 vCPU, 1 GB, 16 GB disk).
2. Adapter 1: NAT (WAN). Adapter 2: Internal Network `labnet` (LAN). Set both adapter types to `virtio-net` so they appear as `vtnet0`/`vtnet1`, then assign LAN = the `labnet` NIC and WAN = the NAT NIC at the console.
3. Set LAN to `10.10.10.1/24`. Load `build/opnsense/config.xml` (`make opnsense-config`) via the GUI: System > Configuration > Backups > Restore, from Kali's browser. If the NIC names differ, fix them under Interfaces > Assignments after restore.

Without OPNsense, Path B still works: each VM reaches the internet through its own NAT adapter during provisioning, and `make seal-laptop` unplugs those adapters afterwards.

## Policy in config.xml

Rules on the LAN (lab) interface, top to bottom:

1. Pass lab to the firewall itself (DNS, DHCP, GUI).
2. Block and log lab to 192.168.0.0/16.
3. Block and log lab to 172.16.0.0/12.
4. Block and log lab to 10.0.0.0/8 (intra-lab traffic is switched on the bridge and never hits this rule).
5. Pass lab to anything else (internet for updates and tool installs).

WAN keeps the OPNsense default: no inbound. Outbound NAT is automatic.

The template is deliberately small; OPNsense fills in missing sections with defaults on import. After the first import, check Firewall > Rules > LAB matches the list above. On pfSense, create the same rules by hand; the config format differs.
