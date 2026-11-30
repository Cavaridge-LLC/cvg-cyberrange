# Connection. Supplied from .env by the Makefile as PKR_VAR_* environment variables.
variable "proxmox_url" {
  type        = string
  description = "Proxmox API URL, e.g. https://192.0.2.10:8006/api2/json"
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
variable "proxmox_node" {
  type    = string
  default = "pve"
}
variable "iso_storage" {
  type        = string
  default     = "local"
  description = "Proxmox storage that holds ISO images (content type iso)."
}
variable "vm_storage" {
  type        = string
  default     = "local-lvm"
  description = "Proxmox storage for VM disks, EFI and TPM state."
}
variable "build_bridge" {
  type        = string
  default     = "vmbr0"
  description = "Bridge with DHCP and internet used only while building templates."
}

# Credentials baked into templates (generated into .env by scripts/init-secrets.sh).
variable "lab_admin_user" {
  type    = string
  default = "labadmin"
}
variable "lab_admin_password" {
  type      = string
  sensitive = true
}
variable "lab_admin_password_hash" {
  type        = string
  sensitive   = true
  description = "SHA-512 crypt hash of lab_admin_password (Makefile computes it with openssl passwd -6)."
}
variable "windows_admin_password" {
  type      = string
  sensitive = true
}

# ISOs. Ubuntu and Kali are downloaded by Proxmox (values from scripts/resolve-isos.sh).
variable "ubuntu_iso_url" {
  type    = string
  default = "https://releases.ubuntu.com/24.04/ubuntu-24.04.5-live-server-amd64.iso"
}
variable "ubuntu_iso_checksum" {
  type    = string
  default = "file:https://releases.ubuntu.com/24.04/SHA256SUMS"
}
variable "kali_iso_url" {
  type    = string
  default = "https://cdimage.kali.org/current/kali-linux-2026.3-installer-amd64.iso"
}
variable "kali_iso_checksum" {
  type    = string
  default = "file:https://cdimage.kali.org/current/SHA256SUMS"
}

# Windows evaluation ISOs and virtio drivers must already be in iso_storage (file names only).
variable "ws2022_iso_file" {
  type    = string
  default = "SERVER_EVAL_x64FRE_en-us.iso"
}
variable "ws2022_image_index" {
  type        = number
  default     = 2
  description = "2 = Standard Evaluation (Desktop Experience) on the eval ISO."
}
variable "win11_iso_file" {
  type    = string
  default = "Win11_Enterprise_Eval_x64.iso"
}
variable "win11_image_index" {
  type    = number
  default = 1
}
variable "virtio_iso_file" {
  type    = string
  default = "virtio-win.iso"
}

# Template VM ids (Terraform clones these).
variable "template_ids" {
  type = map(number)
  default = {
    ubuntu = 9001
    kali   = 9002
    ws2022 = 9003
    win11  = 9004
  }
}
