# Lab Journal

Copy this file per experiment (for example `journal/2026-12-01-kerberoast.md`). Keep raw captures and screenshots next to it, never in git if they contain credentials.

## Experiment

| Field | Value |
|---|---|
| Date | |
| Title | |
| Objective | What question am I answering? |
| ATT&CK technique(s) | e.g. T1046 Network Service Discovery |
| Lab profile | full / lite |
| Snapshot taken before | yes / no, name: (`make snapshot-proxmox SNAPSHOT=name` or `make snapshot-laptop SNAPSHOT=name`) |

## Scope and authorization

- Targets (IPs / hostnames, all inside 10.10.10.0/24):
- Out of scope:
- Confirmed lab is sealed (`make seal-proxmox` / `make seal-laptop`): yes / no

## Setup

What I changed from the baseline build (accounts, services, policies, tools).

## Steps

| Time (UTC) | Host | Command / action | Result |
|---|---|---|---|
| | kali | | |

## Observations

### Network (Wireshark / pcap)
- Capture file:
- Notable flows:

### Detection (Wazuh)
- Alerts fired (rule id, level, agent):
- Expected but missing:

### Host artifacts
- Windows event IDs:
- Linux logs:

## Findings

| # | Finding | Severity | Evidence | Fix / mitigation |
|---|---|---|---|---|
| 1 | | | | |

## Lessons and next steps

- What worked:
- What did not:
- Detection rule to write or tune:
- Next experiment:

## Cleanup

- [ ] Reverted to snapshot (`make restore-proxmox SNAPSHOT=name` or `make restore-laptop SNAPSHOT=name`) or rebuilt
- [ ] Test accounts / payloads removed
- [ ] Notes and captures filed
