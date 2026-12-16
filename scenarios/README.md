# Starter scenarios

Three worked exercises for a freshly built lab. Each one runs from `kali` (10.10.10.50) against lab targets only, maps to MITRE ATT&CK and says what Wazuh should show.

| # | Scenario | ATT&CK | Target | Time |
|---|---|---|---|---|
| 1 | [Network discovery](01-network-discovery.md) | T1046 Network Service Discovery | 10.10.10.0/24 | 30 min |
| 2 | [Kerberoasting `svc_sql`](02-kerberoasting.md) | T1558.003 Kerberoasting | dc01 | 45 min |
| 3 | [Password spraying](03-password-spraying.md) | T1110.003 Password Spraying | dc01, ubuntu | 45 min |

Run them in order: scenario 1 finds the hosts and services the other two use.

## Before every scenario

1. The lab is built and sealed (`make seal-proxmox` or `make seal-laptop`).
2. You took a snapshot to come back to (README, Snapshots), for example `make snapshot-proxmox SNAPSHOT=baseline`.
3. You copied `LAB-JOURNAL.md` for the experiment and filled in scope: targets inside `10.10.10.0/24` only.
4. You can sign in to the Wazuh dashboard at `https://10.10.10.40` from `kali` (password in `ansible/artifacts/wazuh-passwords.txt`).

## Reading the Wazuh sections

Nothing here has been run on a real build yet. Rule ids and event fields marked **UNVERIFIED** come from the stock Wazuh ruleset and Windows auditing defaults as documented, not from this lab. Record what you actually see in your journal; a missing alert is a finding, not a failure.

Wazuh only stores events that match a rule at level 3 or higher. If an event you expect is not in the dashboard, check the raw log on the host first, then write a rule. The build installs this lab's own rules in `/var/ossec/etc/rules/cyberrange_rules.xml` (ids 100100 to 100199). Put your own in `/var/ossec/etc/rules/local_rules.xml` (ids 100000 and up) and run `sudo systemctl restart wazuh-manager`.

The build also sends extra logs to Wazuh: Sysmon from dc01 and win11, and Apache, vsftpd and auditd from ubuntu.

## After every scenario

Delete hashes, wordlists and anything holding a lab password from `kali`, then restore your snapshot (`make restore-proxmox` or `make restore-laptop`) so the next exercise starts clean.
