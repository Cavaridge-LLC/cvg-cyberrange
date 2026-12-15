# Security policy

## Reporting a vulnerability

Report privately through GitHub: open the **Security** tab of this repository and choose **Report a vulnerability**. Do not open a public issue for security problems.

Include:
- what is affected (file, role, template or script)
- how to reproduce it
- the impact you expect

## In scope

- Secrets or credentials committed to the repository
- Defaults that weaken isolation between the lab and your home network (firewall rules, bridges, NAT adapters, `seal-*` targets)
- Scripts or templates that expose the lab host or the lab network more than the README describes

## Out of scope

The lab is deliberately vulnerable inside `10.10.10.0/24`. Weak practice accounts, the `svc_sql` SPN, WinRM over HTTP during provisioning and similar targets are intended and documented in the README's Safety section.
