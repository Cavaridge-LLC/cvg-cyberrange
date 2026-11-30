locals {
  cfg     = yamldecode(file("${path.module}/../../config/profiles.yml"))
  net     = local.cfg.network
  hosts   = local.cfg.machines
  profile = local.cfg.profiles[var.profile]

  # Role of each cloned VM and which Packer template it comes from.
  vm_catalog = {
    dc01   = { template = "ws2022", windows = true, uefi = false, os = "win11", group = "dc" }
    win11  = { template = "win11", windows = true, uefi = true, os = "win11", group = "win_members" }
    ubuntu = { template = "ubuntu", windows = false, uefi = false, os = "l26", group = "ubuntu_targets" }
    wazuh  = { template = "ubuntu", windows = false, uefi = false, os = "l26", group = "wazuh_manager" }
    kali   = { template = "kali", windows = false, uefi = false, os = "l26", group = "attackers" }
  }

  vms = {
    for name, meta in local.vm_catalog : name => merge(meta, local.profile.vms[name], {
      ip   = local.hosts[name].ip
      vmid = local.hosts[name].vmid
      # The DC resolves through the firewall until it is promoted; everyone else asks the DC first.
      dns = name == "dc01" ? [local.net.gateway] : [local.hosts.dc01.ip, local.net.gateway]
    }) if local.profile.vms[name].enabled
  }
}

# Isolated lab bridge: no physical port, so the only way out is through OPNsense.
resource "proxmox_network_linux_bridge" "lab" {
  node_name = var.proxmox_node
  name      = var.lab_bridge
  comment   = "cvg-cyberrange isolated lab, no uplink"
  autostart = true
  address   = var.host_mgmt_on_lab ? "${local.net.host_mgmt_ip}/${local.net.prefix}" : null
}

resource "proxmox_virtual_environment_vm" "opnsense" {
  name        = "fw01-opnsense"
  description = "cvg-cyberrange firewall. net0 = LAN (lab bridge), net1 = WAN (uplink)."
  tags        = ["cvg-cyberrange", "firewall"]
  node_name   = var.proxmox_node
  vm_id       = local.hosts.opnsense.vmid
  on_boot     = true
  started     = true

  cpu {
    cores = local.profile.vms.opnsense.cores
    type  = "host"
  }
  memory {
    dedicated = local.profile.vms.opnsense.memory
  }
  operating_system {
    type = "other"
  }
  agent {
    enabled = false
  }

  disk {
    datastore_id = var.vm_storage
    interface    = "scsi0"
    size         = local.profile.vms.opnsense.disk
    file_format  = "raw"
  }

  cdrom {
    interface = "ide2"
    file_id   = "${var.iso_storage}:iso/${var.opnsense_iso_file}"
  }
  boot_order = ["scsi0", "ide2"]

  # Order matters: first NIC becomes vtnet0 (LAN), second vtnet1 (WAN).
  network_device {
    bridge = proxmox_network_linux_bridge.lab.name
    model  = "virtio"
  }
  network_device {
    bridge = var.wan_bridge
    model  = "virtio"
  }

  lifecycle {
    ignore_changes = [cdrom, boot_order]
  }
}

resource "proxmox_virtual_environment_vm" "lab" {
  for_each = local.vms

  name        = each.key
  description = "cvg-cyberrange ${each.value.group}"
  tags        = ["cvg-cyberrange", each.value.group]
  node_name   = var.proxmox_node
  vm_id       = each.value.vmid
  on_boot     = true
  started     = true
  bios        = each.value.uefi ? "ovmf" : "seabios"
  machine     = each.value.uefi ? "q35" : null

  clone {
    vm_id = var.template_ids[each.value.template]
    full  = true
  }

  cpu {
    cores = each.value.cores
    type  = "host"
  }
  memory {
    dedicated = each.value.memory
  }
  operating_system {
    type = each.value.os
  }
  agent {
    enabled = true
  }

  disk {
    datastore_id = var.vm_storage
    interface    = "scsi0"
    size         = each.value.disk
    file_format  = "raw"
  }

  dynamic "efi_disk" {
    for_each = each.value.uefi ? [1] : []
    content {
      datastore_id      = var.vm_storage
      type              = "4m"
      pre_enrolled_keys = true
    }
  }

  dynamic "tpm_state" {
    for_each = each.value.uefi ? [1] : []
    content {
      datastore_id = var.vm_storage
      version      = "v2.0"
    }
  }

  network_device {
    bridge = proxmox_network_linux_bridge.lab.name
    model  = "virtio"
  }

  initialization {
    datastore_id = var.vm_storage
    # Cloudbase-Init on Windows reads ConfigDrive; Linux cloud-init reads NoCloud.
    type = each.value.windows ? "configdrive2" : "nocloud"

    ip_config {
      ipv4 {
        address = "${each.value.ip}/${local.net.prefix}"
        gateway = local.net.gateway
      }
    }
    dns {
      domain  = local.net.domain
      servers = each.value.dns
    }

    dynamic "user_account" {
      for_each = each.value.windows ? [] : [1]
      content {
        username = var.lab_admin_user
        password = var.lab_admin_password
        keys     = var.ssh_public_key == "" ? [] : [var.ssh_public_key]
      }
    }
  }

  depends_on = [proxmox_virtual_environment_vm.opnsense]
}

resource "local_file" "inventory" {
  filename        = "${path.module}/../../ansible/inventory/proxmox.yml"
  file_permission = "0640"
  content = templatefile("${path.module}/templates/inventory.yml.tftpl", {
    vms       = local.vms
    user      = var.lab_admin_user
    jump_host = var.jump_host
  })
}
