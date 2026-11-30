# Installs Cloudbase-Init so Terraform clones take hostname and static IP from the Proxmox
# cloud-init (configdrive2) drive.
$ErrorActionPreference = 'Stop'
$msi = "$env:TEMP\CloudbaseInitSetup.msi"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -UseBasicParsing -Uri 'https://www.cloudbase.it/downloads/CloudbaseInitSetup_Stable_x64.msi' -OutFile $msi
$p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /l*v C:\Windows\Temp\cloudbase-init-install.log RUN_SERVICE_AS_LOCAL_SYSTEM=1" -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "Cloudbase-Init install failed: $($p.ExitCode)" }

$conf = @'
[DEFAULT]
username=Administrator
groups=Administrators
inject_user_password=false
first_logon_behaviour=no
config_drive_raw_hhd=true
config_drive_cdrom=true
config_drive_vfat=true
bsdtar_path=C:\Program Files\Cloudbase Solutions\Cloudbase-Init\bin\bsdtar.exe
mtools_path=C:\Program Files\Cloudbase Solutions\Cloudbase-Init\bin\
metadata_services=cloudbaseinit.metadata.services.configdrive.ConfigDriveService
plugins=cloudbaseinit.plugins.common.mtu.MTUPlugin,cloudbaseinit.plugins.common.sethostname.SetHostNamePlugin,cloudbaseinit.plugins.common.networkconfig.NetworkConfigPlugin
allow_reboot=true
stop_service_on_exit=false
verbose=true
logdir=C:\Program Files\Cloudbase Solutions\Cloudbase-Init\log\
logfile=cloudbase-init.log
local_scripts_path=C:\Program Files\Cloudbase Solutions\Cloudbase-Init\LocalScripts\
'@
$dir = 'C:\Program Files\Cloudbase Solutions\Cloudbase-Init\conf'
Set-Content -Path "$dir\cloudbase-init.conf" -Value $conf -Encoding ascii
Set-Content -Path "$dir\cloudbase-init-unattend.conf" -Value $conf -Encoding ascii
Set-Service -Name cloudbase-init -StartupType Automatic
