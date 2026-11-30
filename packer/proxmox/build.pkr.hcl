# make packer-proxmox builds all four; PROFILE=lite skips win11 (-except=proxmox-iso.win11).
build {
  name    = "linux"
  sources = ["source.proxmox-iso.ubuntu", "source.proxmox-iso.kali"]

  provisioner "shell" {
    execute_command = "echo '${var.lab_admin_password}' | sudo -S -E bash '{{ .Path }}'"
    script          = "${path.root}/scripts/linux-seal.sh"
  }
}

build {
  name    = "windows"
  sources = ["source.proxmox-iso.ws2022", "source.proxmox-iso.win11"]

  provisioner "powershell" {
    script = "${path.root}/scripts/install-cloudbase-init.ps1"
  }

  provisioner "windows-restart" {
    restart_timeout = "15m"
  }
}
