source "proxmox-iso" "ws2022" {
  proxmox_url              = local.proxmox_common.url
  username                 = local.proxmox_common.username
  token                    = local.proxmox_common.token
  insecure_skip_tls_verify = local.proxmox_common.insecure
  node                     = local.proxmox_common.node

  vm_id                = var.template_ids["ws2022"]
  vm_name              = "tpl-ws2022"
  template_description = "Windows Server 2022 Standard Evaluation (180-day) template (cvg-cyberrange). Built by Packer."
  os                   = "win11"
  cpu_type             = "host"
  cores                = 2
  memory               = 4096
  qemu_agent           = true
  scsi_controller      = "virtio-scsi-single"

  boot_iso {
    type     = "ide"
    index    = 0
    iso_file = "${var.iso_storage}:iso/${var.ws2022_iso_file}"
    unmount  = true
  }

  additional_iso_files {
    type     = "ide"
    index    = 1
    iso_file = "${var.iso_storage}:iso/${var.virtio_iso_file}"
    unmount  = true
  }

  additional_iso_files {
    type             = "ide"
    index            = 3
    iso_storage_pool = var.iso_storage
    unmount          = true
    cd_label         = "UNATTEND"
    cd_files         = ["${path.root}/scripts/setup-winrm.ps1"]
    cd_content = {
      "Autounattend.xml" = templatefile("${path.root}/answer_files/ws2022/Autounattend.xml.pkrtpl", {
        admin_password = var.windows_admin_password
        image_index    = var.ws2022_image_index
      })
    }
  }

  disks {
    type         = "scsi"
    disk_size    = "40G"
    storage_pool = var.vm_storage
    format       = "raw"
  }

  network_adapters {
    model  = "virtio"
    bridge = var.build_bridge
  }

  cloud_init              = true
  cloud_init_storage_pool = var.vm_storage

  boot_wait    = "3s"
  boot_command = ["<spacebar><wait1><spacebar><wait1><spacebar>"]

  communicator   = "winrm"
  winrm_username = "Administrator"
  winrm_password = var.windows_admin_password
  winrm_timeout  = "2h"
  winrm_insecure = true
  winrm_use_ssl  = false
}

source "proxmox-iso" "win11" {
  proxmox_url              = local.proxmox_common.url
  username                 = local.proxmox_common.username
  token                    = local.proxmox_common.token
  insecure_skip_tls_verify = local.proxmox_common.insecure
  node                     = local.proxmox_common.node

  vm_id                = var.template_ids["win11"]
  vm_name              = "tpl-win11"
  template_description = "Windows 11 Enterprise Evaluation (90-day) template (cvg-cyberrange). Built by Packer."
  os                   = "win11"
  cpu_type             = "host"
  cores                = 2
  memory               = 4096
  qemu_agent           = true
  scsi_controller      = "virtio-scsi-single"
  machine              = "q35"
  bios                 = "ovmf"

  efi_config {
    efi_storage_pool  = var.vm_storage
    efi_type          = "4m"
    pre_enrolled_keys = true
  }

  tpm_config {
    tpm_storage_pool = var.vm_storage
    tpm_version      = "v2.0"
  }

  boot_iso {
    type     = "sata"
    index    = 0
    iso_file = "${var.iso_storage}:iso/${var.win11_iso_file}"
    unmount  = true
  }

  additional_iso_files {
    type     = "sata"
    index    = 1
    iso_file = "${var.iso_storage}:iso/${var.virtio_iso_file}"
    unmount  = true
  }

  additional_iso_files {
    type             = "sata"
    index            = 2
    iso_storage_pool = var.iso_storage
    unmount          = true
    cd_label         = "UNATTEND"
    cd_files         = ["${path.root}/scripts/setup-winrm.ps1"]
    cd_content = {
      "Autounattend.xml" = templatefile("${path.root}/answer_files/win11/Autounattend.xml.pkrtpl", {
        admin_password = var.windows_admin_password
        image_index    = var.win11_image_index
      })
    }
  }

  disks {
    type         = "scsi"
    disk_size    = "64G"
    storage_pool = var.vm_storage
    format       = "raw"
  }

  network_adapters {
    model  = "virtio"
    bridge = var.build_bridge
  }

  cloud_init              = true
  cloud_init_storage_pool = var.vm_storage

  boot_wait    = "3s"
  boot_command = ["<spacebar><wait1><spacebar><wait1><spacebar>"]

  communicator   = "winrm"
  winrm_username = "Administrator"
  winrm_password = var.windows_admin_password
  winrm_timeout  = "2h"
  winrm_insecure = true
  winrm_use_ssl  = false
}
