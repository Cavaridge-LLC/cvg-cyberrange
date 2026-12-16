# 1. Network discovery

| | |
|---|---|
| ATT&CK | T1046 Network Service Discovery |
| From | kali 10.10.10.50 |
| Targets | 10.10.10.0/24 |
| You need | Nothing beyond a built lab |

## Objective

Find every live host and listening service on the lab network, then check what Wazuh noticed. Most labs learn here that a scan is loud on the wire and quiet in the SIEM.

## Steps

On `kali`, in a working folder:

```bash
mkdir -p ~/ex01 && cd ~/ex01

# 1. Which hosts are up?
nmap -sn 10.10.10.0/24 -oA hosts

# 2. Every TCP port on the lab VMs, with service versions
sudo nmap -sS -sV -p- --min-rate 1000 10.10.10.1,10,20,30,40 -oA services

# 3. Default scripts against the Ubuntu target's web, SSH and FTP
nmap -sC -sV -p 21,22,80 10.10.10.30 -oA ubuntu-scripts
```

Leave Wireshark running on `eth0` during step 2 if you want a capture for the journal.

## What you should find

| Host | Expect | Notes |
|---|---|---|
| 10.10.10.1 fw01-opnsense | 53 DNS, 443 web UI | 80 may also answer with a redirect to 443 |
| 10.10.10.10 dc01 | 53, 88, 135, 139, 389, 445, 464, 636, 3268, 3269, 5985 | 88 and 389 mark it as a domain controller; 5985 is WinRM |
| 10.10.10.20 win11 | 135, 139, 445, 5985 | Absent on the `lite` profile |
| 10.10.10.30 ubuntu | 21 vsftpd, 22 OpenSSH, 80 Apache | MariaDB listens on localhost by default, so 3306 is likely closed |
| 10.10.10.40 wazuh | 443 dashboard, 1514 and 1515 agents, 55000 API | |

The table is what the roles should produce, not a captured scan. Note any differences in your journal.

## What Wazuh should show (UNVERIFIED)

| Where | Expected | Rule id (UNVERIFIED) |
|---|---|---|
| ubuntu, Apache access log | 400 and 404 responses from the NSE scripts in step 3 | 31101 "Web server 400 error code"; 31151 "Multiple web server 400 error codes from same source ip" |
| ubuntu, `sshd` | Connections that close without a login from the version probe | 5706 "sshd: insecure connection attempt (scan)", if this OpenSSH version still writes the message that rule matches |
| dc01, win11 | Probably nothing | Windows Firewall logging and Filtering Platform auditing (5156) are off by default |

To look: Wazuh dashboard, Threat Hunting, filter `data.srcip: 10.10.10.50`, time range covering the scan.

## Write it up

- Which hosts and services did you find, and did any surprise you?
- Which scan step produced alerts, and on which agent?
- Detection gap: the Windows hosts saw the scan but Wazuh did not. OPNsense logs reach Wazuh once you set up the syslog target ([OPNSENSE.md](../docs/OPNSENSE.md#send-firewall-logs-to-wazuh)), but traffic between lab VMs never passes through the firewall, so only a scan of 10.10.10.1 itself can show up there. Next experiment: a network sensor such as Suricata or Zeek watching the lab bridge.

## Cleanup

Scan output holds no secrets; keep it with the journal. Restore your snapshot if you changed anything.
