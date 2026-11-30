output "lab_vms" {
  description = "Lab VM addresses."
  value       = { for k, v in local.vms : k => v.ip }
}

output "opnsense_lan" {
  value = local.hosts.opnsense.ip
}

output "next_step" {
  value = "Finish the one-time OPNsense console import (docs/OPNSENSE.md), then the Makefile continues with Ansible once ${local.net.gateway}:443 answers."
}
