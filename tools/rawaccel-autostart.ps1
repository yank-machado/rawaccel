<#
  rawaccel-autostart.ps1
  Aplica o settings.json do Raw Accel automaticamente, usando o driver OFICIAL
  (assinado pela Microsoft: funciona com Secure Boot, Vanguard e FACEIT).

  Modos:
    Boot  (padrao) - tarefa como SYSTEM na inicializacao do Windows: as
                     configuracoes ficam ativas antes do login. Exige administrador.
    Logon          - tarefa no seu usuario a cada logon. Nao exige administrador.

  Uso (PowerShell na pasta do Raw Accel, ou passando -RawAccelDir):
    .\rawaccel-autostart.ps1                     # modo Boot (rode como administrador)
    .\rawaccel-autostart.ps1 -Modo Logon
    .\rawaccel-autostart.ps1 -RawAccelDir "C:\Tools\RawAccel"
    .\rawaccel-autostart.ps1 -Remove             # remove as tarefas
#>
param(
    [string]$RawAccelDir = $PSScriptRoot,
    [string]$SettingsFile = "settings.json",
    [ValidateSet("Boot", "Logon")]
    [string]$Modo = "Boot",
    [switch]$Remove
)

$ErrorActionPreference = "Stop"
$TaskBoot  = "RawAccel - aplicar settings no boot"
$TaskLogon = "RawAccel - aplicar settings no logon"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if ($Remove) {
    foreach ($t in $TaskBoot, $TaskLogon) {
        Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue
    }
    Write-Host "Tarefas removidas."
    return
}

$RawAccelDir = (Resolve-Path $RawAccelDir).Path
$writer   = Join-Path $RawAccelDir "writer.exe"
$settings = Join-Path $RawAccelDir $SettingsFile

if (-not (Test-Path $writer))   { throw "writer.exe nao encontrado em $RawAccelDir" }
if (-not (Test-Path $settings)) { throw "$SettingsFile nao encontrado. Abra a GUI e clique em Apply uma vez para gerar." }

if ($Modo -eq "Logon") {
    $action    = New-ScheduledTaskAction -Execute $writer -Argument "`"$settings`"" -WorkingDirectory $RawAccelDir
    $trigger   = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
    $set       = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                    -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -StartWhenAvailable

    Register-ScheduledTask -TaskName $TaskLogon -Action $action -Trigger $trigger `
        -Principal $principal -Settings $set -Force | Out-Null
    Write-Host "Pronto. O Raw Accel vai aplicar '$settings' a cada logon."
    Start-ScheduledTask -TaskName $TaskLogon
    return
}

# ---------------------------- modo Boot ---------------------------------------
if (-not (Test-Admin)) { throw "O modo Boot precisa de administrador. Abra o PowerShell como administrador (ou use -Modo Logon)." }

# Script auxiliar executado pela tarefa. Como SYSTEM nao ha tela: se o writer
# oficial der erro, ele abre uma janela invisivel e fica travado. Por isso cada
# tentativa tem tempo limite, e ha novas tentativas caso o driver ainda nao
# esteja pronto no inicio do boot.
$helper = Join-Path $RawAccelDir "rawaccel-aplicar.ps1"
$log    = Join-Path $RawAccelDir "rawaccel-aplicar.log"
@"
`$writer   = '$writer'
`$settings = '$settings'
`$log      = '$log'
for (`$i = 1; `$i -le 10; `$i++) {
    `$p = Start-Process -FilePath `$writer -ArgumentList ('"' + `$settings + '"') -WorkingDirectory '$RawAccelDir' -PassThru -WindowStyle Hidden
    if (`$p.WaitForExit(20000) -and `$p.ExitCode -eq 0) {
        Add-Content `$log "`$(Get-Date -Format s) aplicado (tentativa `$i)"
        exit 0
    }
    if (-not `$p.HasExited) { `$p.Kill() }
    Start-Sleep -Seconds 5
}
Add-Content `$log "`$(Get-Date -Format s) FALHOU apos 10 tentativas"
exit 1
"@ | Set-Content -Path $helper -Encoding UTF8

$action    = New-ScheduledTaskAction -Execute "powershell.exe" `
                -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$helper`"" `
                -WorkingDirectory $RawAccelDir
$trigger   = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$set       = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -StartWhenAvailable

Register-ScheduledTask -TaskName $TaskBoot -Action $action -Trigger $trigger `
    -Principal $principal -Settings $set -Force | Out-Null

# evita aplicar duas vezes se o modo Logon tambem estiver instalado
Unregister-ScheduledTask -TaskName $TaskLogon -Confirm:$false -ErrorAction SilentlyContinue

Write-Host "Pronto. O Raw Accel vai aplicar '$settings' a cada boot, antes do login."
Write-Host "Testando agora (o writer tem 1 segundo de atraso proposital)..."
Start-ScheduledTask -TaskName $TaskBoot
Start-Sleep -Seconds 4
if (Test-Path $log) { Get-Content $log -Tail 1 }
Write-Host "Se mudar as configuracoes na GUI, clique em Apply: o settings.json e atualizado e vale no proximo boot."
