locals {
  proxmox_common = {
    url      = var.proxmox_url
    username = var.proxmox_api_token_id
    token    = var.proxmox_api_token_secret
    insecure = var.proxmox_insecure
    node     = var.proxmox_node
  }
}

source "proxmox-iso" "ubuntu" {
  proxmox_url              = local.proxmox_common.url
  username                 = local.proxmox_common.username
  token                    = local.proxmox_common.token
  insecure_skip_tls_verify = local.proxmox_common.insecure
  node                     = local.proxmox_common.node

  vm_id                = var.template_ids["ubuntu"]
  vm_name              = "tpl-ubuntu-2404"
  template_description = "Ubuntu 24.04 server template (cvg-cyberrange). Built by Packer."
  os                   = "l26"
  cpu_type             = "host"
  cores                = 2
  memory               = 2048
  qemu_agent           = true
  scsi_controller      = "virtio-scsi-single"

  boot_iso {
    type             = "ide"
    iso_url          = var.ubuntu_iso_url
    iso_checksum     = var.ubuntu_iso_checksum
    iso_storage_pool = var.iso_storage
    iso_download_pve = true
    unmount          = true
  }

  disks {
    type         = "scsi"
    disk_size    = "20G"
    storage_pool = var.vm_storage
    format       = "raw"
    io_thread    = true
  }

  network_adapters {
    model  = "virtio"
    bridge = var.build_bridge
  }

  cloud_init              = true
  cloud_init_storage_pool = var.vm_storage

  http_content = {
    "/user-data" = templatefile("${path.root}/http/ubuntu-user-data.pkrtpl", {
      user          = var.lab_admin_user
      password_hash = var.lab_admin_password_hash
    })
    "/meta-data" = ""
  }

  boot_wait = "10s"
  boot_command = [
    "<esc><wait>e<wait>",
    "<down><down><down><end>",
    "<bs><bs><bs><bs><wait>",
    "autoinstall ds=nocloud-net\\;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ ---<wait>",
    "<f10><wait>"
  ]

  ssh_username = var.lab_admin_user
  ssh_password = var.lab_admin_password
  ssh_timeout  = "45m"
}

source "proxmox-iso" "kali" {
  proxmox_url              = local.proxmox_common.url
  username                 = local.proxmox_common.username
  token                    = local.proxmox_common.token
  insecure_skip_tls_verify = local.proxmox_common.insecure
  node                     = local.proxmox_common.node

  vm_id                = var.template_ids["kali"]
  vm_name              = "tpl-kali"
  template_description = "Kali Linux rolling template (cvg-cyberrange). Built by Packer."
  os                   = "l26"
  cpu_type             = "host"
  cores                = 2
  memory               = 4096
  qemu_agent           = true
  scsi_controller      = "virtio-scsi-single"

  boot_iso {
    type             = "ide"
    iso_url          = var.kali_iso_url
    iso_checksum     = var.kali_iso_checksum
    iso_storage_pool = var.iso_storage
    iso_download_pve = true
    unmount          = true
  }

  disks {
    type         = "scsi"
    disk_size    = "40G"
    storage_pool = var.vm_storage
    format       = "raw"
    io_thread    = true
  }

  network_adapters {
    model  = "virtio"
    bridge = var.build_bridge
  }

  cloud_init              = true
  cloud_init_storage_pool = var.vm_storage

  http_content = {
    "/preseed.cfg" = templatefile("${path.root}/http/kali-preseed.pkrtpl", {
      user          = var.lab_admin_user
      password_hash = var.lab_admin_password_hash
    })
  }

  boot_wait = "10s"
  boot_command = [
    "<esc><wait>",
    "/install.amd/vmlinuz noprompt initrd=/install.amd/initrd.gz",
    " auto=true priority=critical locale=en_US.UTF-8 keymap=us",
    " hostname=kali domain=lab.local netcfg/choose_interface=auto",
    " preseed/url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg<enter>"
  ]

  ssh_username = var.lab_admin_user
  ssh_password = var.lab_admin_password
  ssh_timeout  = "90m"
}
