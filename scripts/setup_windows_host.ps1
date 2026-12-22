<#
.SYNOPSIS
    Configure un PC Windows pour héberger la VM VirtualBox LigueBillardSaphir :
      - Import optionnel depuis un fichier .ova (si la VM n'existe pas encore)
      - Redirection de port NAT optionnelle (localhost:8501 -> VM:8501)
      - Démarrage automatique de la VM en mode headless à l'ouverture de session / boot
      - Arrêt propre ACPI de la VM (acpipowerbutton + attente) lors de l'arrêt/redémarrage de Windows
      - Option pour empêcher la mise en veille du PC hôte sur secteur

.EXAMPLE
    # Exécuter PowerShell en tant qu'Administrateur :
    Set-ExecutionPolicy -Scope Process Bypass -Force
    .\scripts\setup_windows_host.ps1 -VmName "LigueBillardSaphir"

.EXAMPLE
    # Avec import d'un fichier .ova + redirection locale localhost:8501 + maintien éveillé sur secteur :
    .\scripts\setup_windows_host.ps1 -VmName "LigueBillardSaphir" -OvaPath "D:\Backups\LigueBillardSaphir.ova" -EnableLocalPortForward -KeepAwakeOnAC
#>

[CmdletBinding()]
param(
    [string]$VmName = "",
    [string]$OvaPath = "",
    [string]$VBoxManagePath = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe",
    [int]$ShutdownTimeoutSec = 45,
    [switch]$EnableLocalPortForward,
    [switch]$KeepAwakeOnAC
)

$ErrorActionPreference = "Stop"

# 1. Vérifier les droits Administrateur
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Ce script doit être exécuté dans un terminal PowerShell en tant qu'Administrateur."
    exit 1
}

# 2. Vérifier VirtualBox
if (-not (Test-Path $VBoxManagePath)) {
    Write-Warning "VBoxManage introuvable à '$VBoxManagePath'."
    Write-Host "Installez VirtualBox avec : winget install Oracle.VirtualBox" -ForegroundColor Yellow
    exit 1
}

# 3. Importer l'.ova si fourni
if ($OvaPath) {
    if (-not (Test-Path $OvaPath)) {
        Write-Error "Fichier .ova introuvable : $OvaPath"
        exit 1
    }
    Write-Host "Import de l'appliance VirtualBox depuis '$OvaPath'..." -ForegroundColor Cyan
    if ($VmName) {
        & $VBoxManagePath import $OvaPath --vsys 0 --vmname $VmName
    } else {
        & $VBoxManagePath import $OvaPath
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Échec de l'import VirtualBox (.ova)."
        exit 1
    }
}

# 4. Détecter / valider le nom exact de la VM
$rawVms = & $VBoxManagePath list vms
$vmNames = @()
foreach ($line in $rawVms) {
    if ($line -match '^"(.+?)"\s+\{') {
        $vmNames += $Matches[1]
    }
}

if (-not $VmName) {
    if ($vmNames.Count -eq 1) {
        $VmName = $vmNames[0]
        Write-Host "VM détectée automatiquement : '$VmName'" -ForegroundColor Green
    } elseif ($vmNames.Count -gt 1) {
        Write-Host "Plusieurs VMs détectées :" -ForegroundColor Yellow
        for ($i = 0; $i -lt $vmNames.Count; $i++) {
            Write-Host "  [$($i + 1)] $($vmNames[$i])"
        }
        $choice = Read-Host "Entrez le numéro ou le nom exact de la VM"
        if ($choice -match '^\d+$' -and [int]$choice -ge 1 -and [int]$choice -le $vmNames.Count) {
            $VmName = $vmNames[[int]$choice - 1]
        } else {
            $VmName = $choice
        }
    } else {
        Write-Error "Aucune VM VirtualBox trouvée. Importez d'abord la VM (ou passez -OvaPath 'chemin\vers\LigueBillardSaphir.ova')."
        exit 1
    }
}

if ($vmNames -notcontains $VmName) {
    Write-Error "La VM '$VmName' est introuvable dans VirtualBox. VMs disponibles : $($vmNames -join ', ')"
    exit 1
}

# 5. Redirection de port NAT optionnelle (localhost:8501 -> VM:8501)
if ($EnableLocalPortForward) {
    Write-Host "Configuration de la redirection NAT 127.0.0.1:8501 -> 8501..." -ForegroundColor Cyan
    $vmInfo = (& $VBoxManagePath showvminfo $VmName --machinereadable) -join "`n"
    if ($vmInfo -notmatch 'Forwarding\(\d+\)="streamlit,') {
        & $VBoxManagePath modifyvm $VmName --natpf1 "streamlit,tcp,127.0.0.1,8501,,8501"
    } else {
        Write-Host "Redirection 'streamlit' déjà présente." -ForegroundColor DarkGray
    }
}

# 6. Créer les scripts locaux de démarrage, d'arrêt et le gardien d'extinction Windows
$HostDir = "C:\ProgramData\LigueBillardSaphir"
New-Item -ItemType Directory -Path $HostDir -Force | Out-Null

$StartScriptPath = Join-Path $HostDir "start-vm.ps1"
$StopScriptPath  = Join-Path $HostDir "stop-vm.ps1"
$GuardScriptPath = Join-Path $HostDir "vm-shutdown-guard.ps1"
$LogPath         = Join-Path $HostDir "vm-lifecycle.log"

$VmNameEscaped = $VmName.Replace("'", "''")
$VBoxEscaped   = $VBoxManagePath.Replace("'", "''")
$LogEscaped    = $LogPath.Replace("'", "''")

$StartScriptContent = @"
`$ErrorActionPreference = 'Continue'
`$VmName = '$VmNameEscaped'
`$VBox = '$VBoxEscaped'
`$Log = '$LogEscaped'

function Write-VmLog([string]`$msg) {
    "`$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [START] `$msg" | Out-File -FilePath `$Log -Append -Encoding utf8
}

# Attendre que VirtualBox soit prêt après ouverture de session
Start-Sleep -Seconds 5
for (`$i = 0; `$i -lt 12; `$i++) {
    `$running = & `$VBox list runningvms 2>`$null
    if (`$LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 2
}

`$isRunning = (`$running | Where-Object { `$_ -match ('^"' + [regex]::Escape(`$VmName) + '"') })
if (`$isRunning) {
    Write-VmLog "VM '`$VmName' déjà en cours d'exécution."
    exit 0
}

Write-VmLog "Démarrage headless de '`$VmName'..."
& `$VBox startvm `$VmName --type headless | Out-Null
Write-VmLog "Commande startvm terminée (code `$LASTEXITCODE)."
"@

$StopScriptContent = @"
param([int]`$TimeoutSec = $ShutdownTimeoutSec)
`$ErrorActionPreference = 'Continue'
`$VmName = '$VmNameEscaped'
`$VBox = '$VBoxEscaped'
`$Log = '$LogEscaped'

function Write-VmLog([string]`$msg) {
    "`$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [STOP] `$msg" | Out-File -FilePath `$Log -Append -Encoding utf8
}

`$running = & `$VBox list runningvms 2>`$null
`$isRunning = (`$running | Where-Object { `$_ -match ('^"' + [regex]::Escape(`$VmName) + '"') })
if (-not `$isRunning) {
    Write-VmLog "VM '`$VmName' déjà arrêtée."
    exit 0
}

Write-VmLog "Envoi acpipowerbutton à '`$VmName'..."
& `$VBox controlvm `$VmName acpipowerbutton | Out-Null

for (`$elapsed = 0; `$elapsed -lt `$TimeoutSec; `$elapsed++) {
    Start-Sleep -Seconds 1
    `$running = & `$VBox list runningvms 2>`$null
    `$stillUp = (`$running | Where-Object { `$_ -match ('^"' + [regex]::Escape(`$VmName) + '"') })
    if (-not `$stillUp) {
        Write-VmLog "VM '`$VmName' arrêtée proprement en `$elapsed s."
        exit 0
    }
}

Write-VmLog "Avertissement : délai de `$TimeoutSec s dépassé pendant l'arrêt de '`$VmName'."
exit 0
"@

$GuardScriptContent = @'
$ErrorActionPreference = 'Continue'
$VmName = '__VM_NAME__'
$VBox = '__VBOX_PATH__'
$Log = '__LOG_PATH__'
$TimeoutSec = __TIMEOUT_SEC__

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

public class SaphirShutdownGuardForm : Form {
    private const int WM_QUERYENDSESSION = 0x0011;
    private const int WM_ENDSESSION = 0x0016;
    private readonly string _vmName;
    private readonly string _vboxPath;
    private readonly int _timeoutSec;
    private bool _acpiSent = false;

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool ShutdownBlockReasonCreate(IntPtr hWnd, string pwszReason);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool ShutdownBlockReasonDestroy(IntPtr hWnd);

    public SaphirShutdownGuardForm(string vmName, string vboxPath, int timeoutSec) {
        _vmName = vmName;
        _vboxPath = vboxPath;
        _timeoutSec = timeoutSec;
        this.ShowInTaskbar = false;
        this.FormBorderStyle = FormBorderStyle.None;
        this.WindowState = FormWindowState.Minimized;
        this.Opacity = 0;
        this.Size = new System.Drawing.Size(0, 0);
    }

    private string RunVBox(string args) {
        try {
            var psi = new ProcessStartInfo(_vboxPath, args) {
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };
            using (var p = Process.Start(psi)) {
                string outTxt = p.StandardOutput.ReadToEnd();
                p.WaitForExit(5000);
                return outTxt ?? "";
            }
        } catch {
            return "";
        }
    }

    private bool IsVmRunning() {
        string running = RunVBox("list runningvms");
        return Regex.IsMatch(running, "(?m)^\"" + Regex.Escape(_vmName) + "\"");
    }

    protected override void WndProc(ref Message m) {
        if (m.Msg == WM_QUERYENDSESSION) {
            if (IsVmRunning()) {
                ShutdownBlockReasonCreate(this.Handle, "Arrêt propre de la VM LigueBillardSaphir et sauvegarde PostgreSQL...");
                if (!_acpiSent) {
                    _acpiSent = true;
                    RunVBox("controlvm \"" + _vmName + "\" acpipowerbutton");
                }
            }
            m.Result = (IntPtr)1;
            return;
        }
        if (m.Msg == WM_ENDSESSION) {
            if (m.WParam != IntPtr.Zero) {
                for (int i = 0; i < _timeoutSec; i++) {
                    if (!IsVmRunning()) break;
                    Thread.Sleep(1000);
                }
            }
            ShutdownBlockReasonDestroy(this.Handle);
            _acpiSent = false;
            if (m.WParam != IntPtr.Zero) {
                this.Close();
            }
        }
        base.WndProc(ref m);
    }
}
"@

# Créer le handle et démarrer la boucle de messages cachée
$form = New-Object SaphirShutdownGuardForm($VmName, $VBox, $TimeoutSec)
$null = $form.Handle
[System.Windows.Forms.Application]::Run($form)
'@

$GuardScriptContent = $GuardScriptContent.Replace('__VM_NAME__', $VmNameEscaped).Replace('__VBOX_PATH__', $VBoxEscaped).Replace('__LOG_PATH__', $LogEscaped).Replace('__TIMEOUT_SEC__', [string]$ShutdownTimeoutSec)

Set-Content -Path $StartScriptPath -Value $StartScriptContent -Encoding UTF8
Set-Content -Path $StopScriptPath  -Value $StopScriptContent  -Encoding UTF8
Set-Content -Path $GuardScriptPath -Value $GuardScriptContent -Encoding UTF8

# 7. Enregistrer les tâches planifiées sous le compte utilisateur courant (propriétaire de la VM VirtualBox)
$CurrentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

$ActionStart = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$StartScriptPath`""
$TriggerLogon = New-ScheduledTaskTrigger -AtLogOn -User $CurrentUser
$SettingsStd = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask -TaskName "LigueBillardSaphir-AutoStart" `
    -Action $ActionStart -Trigger $TriggerLogon -Settings $SettingsStd `
    -User $CurrentUser -RunLevel Highest -Force | Out-Null

$ActionGuard = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$GuardScriptPath`""
$SettingsGuard = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask -TaskName "LigueBillardSaphir-ShutdownGuard" `
    -Action $ActionGuard -Trigger $TriggerLogon -Settings $SettingsGuard `
    -User $CurrentUser -RunLevel Highest -Force | Out-Null

# Tâche événementielle de secours sur Event ID 1074 (arrêt/redémarrage Windows)
$EventXml = @"
<QueryList>
  <Query Id="0" Path="System">
    <Select Path="System">*[System[Provider[@Name='User32'] and (EventID=1074)]]</Select>
  </Query>
</QueryList>
"@
$CimTriggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$Trigger1074 = New-CimInstance -CimClass $CimTriggerClass -ClientOnly
$Trigger1074.Subscription = $EventXml
$Trigger1074.Enabled = $true

$ActionStop = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$StopScriptPath`""
Register-ScheduledTask -TaskName "LigueBillardSaphir-AutoStop" `
    -Action $ActionStop -Trigger $Trigger1074 -Settings $SettingsStd `
    -User $CurrentUser -RunLevel Highest -Force | Out-Null

# Démarrer immédiatement le gardien d'arrêt pour la session en cours
Start-ScheduledTask -TaskName "LigueBillardSaphir-ShutdownGuard"

# 8. Optionnel : empêcher la mise en veille Windows sur secteur
if ($KeepAwakeOnAC) {
    Write-Host "Désactivation de la mise en veille et de l'hibernation sur secteur..." -ForegroundColor Cyan
    powercfg /change standby-timeout-ac 0
    powercfg /change hibernate-timeout-ac 0
}

Write-Host ""
Write-Host "=== Configuration Windows terminée pour '$VmName' ! ===" -ForegroundColor Green
Write-Host "Scripts créés dans : $HostDir"
Write-Host "Tâches planifiées  : LigueBillardSaphir-AutoStart, LigueBillardSaphir-ShutdownGuard, LigueBillardSaphir-AutoStop"
Write-Host "Journal cycle VM   : $LogPath"
Write-Host ""
Write-Host "Conseil : activez l'ouverture de session automatique Windows (netplwiz) si le PC doit redémarrer sans saisie de mot de passe." -ForegroundColor Yellow
