# Runs at first logon from the UNATTEND CD. Installs virtio drivers and the QEMU guest agent,
# then opens WinRM over HTTP for Packer and Ansible. Lab network only.
$ErrorActionPreference = 'Continue'
Start-Transcript -Path C:\Windows\Temp\setup-winrm.log -Append

# virtio drivers + qemu-ga from whichever CD holds them
$tools = Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'virtio-win-guest-tools.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($tools) {
  Start-Process -FilePath $tools -ArgumentList '/install','/quiet','/norestart' -Wait
}

# Network profile must not be Public for WinRM firewall rules
Get-NetConnectionProfile | Where-Object NetworkCategory -eq 'Public' | Set-NetConnectionProfile -NetworkCategory Private

Enable-PSRemoting -Force -SkipNetworkProfileCheck
winrm set winrm/config/service '@{AllowUnencrypted="true"}'
winrm set winrm/config/service/auth '@{Basic="true"}'
winrm set winrm/config/winrs '@{MaxMemoryPerShellMB="2048"}'
Set-Item -Path WSMan:\localhost\Service\Auth\CredSSP -Value $false
New-NetFirewallRule -DisplayName 'WinRM HTTP lab' -Direction Inbound -Protocol TCP -LocalPort 5985 -Action Allow -Profile Any -ErrorAction SilentlyContinue
Set-Service -Name WinRM -StartupType Automatic
Restart-Service WinRM

# No sleep on lab VMs
powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
Stop-Transcript
