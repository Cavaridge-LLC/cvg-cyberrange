variable "proxmox_endpoint" {
  type        = string
  description = "Proxmox API endpoint, e.g. https://192.0.2.10:8006/ (the /api2/json suffix is optional)."
}
variable "proxmox_api_token_id" {
  type        = string
  description = "API token id, e.g. terraform@pve!homelab"
}
variable "proxmox_api_token_secret" {
  type      = string
  sensitive = true
}
variable "proxmox_insecure" {
  type    = bool
  default = true
}
variable "proxmox_ssh_user" {
  type    = string
  default = "root"
}
variable "proxmox_node" {
  type    = string
  default = "pve"
}
variable "vm_storage" {
  type    = string
  default = "local-lvm"
}
variable "iso_storage" {
  type    = string
  default = "local"
}
variable "wan_bridge" {
  type        = string
  default     = "vmbr0"
  description = "Existing uplink bridge. Only OPNsense's WAN NIC touches it."
}
variable "lab_bridge" {
  type        = string
  default     = "vmbr1"
  description = "Isolated lab bridge Terraform creates. No physical port is attached."
}
variable "profile" {
  type    = string
  default = "full"
  validation {
    condition     = contains(["full", "lite"], var.profile)
    error_message = "profile must be full or lite."
  }
}
variable "host_mgmt_on_lab" {
  type        = bool
  default     = true
  description = "Give the Proxmox host an IP on the lab bridge so Ansible can reach the VMs. make seal-proxmox sets this false."
}
variable "opnsense_iso_file" {
  type        = string
  default     = "OPNsense-dvd-amd64.iso"
  description = "OPNsense DVD installer ISO (decompressed) in iso_storage."
}
variable "template_ids" {
  type = map(number)
  default = {
    ubuntu = 9001
    kali   = 9002
    ws2022 = 9003
    win11  = 9004
  }
}
variable "lab_admin_user" {
  type    = string
  default = "labadmin"
}
variable "lab_admin_password" {
  type      = string
  sensitive = true
}
variable "ssh_public_key" {
  type        = string
  default     = ""
  description = "Optional public key added to the Linux VMs' lab admin user."
}
variable "jump_host" {
  type        = string
  default     = ""
  description = "Optional user@host to tunnel Ansible through (usually root@<proxmox-host>) when Ansible does not run on the Proxmox host itself."
}
