<#
  rawaccel-autostart.ps1
  Cria uma tarefa agendada que aplica o settings.json do Raw Accel toda vez que
  voce faz logon no Windows - sem abrir a GUI.

  Uso (PowerShell, na pasta do Raw Accel ou passando -RawAccelDir):
    .\rawaccel-autostart.ps1                       # instala
    .\rawaccel-autostart.ps1 -RawAccelDir "C:\Tools\RawAccel"
    .\rawaccel-autostart.ps1 -Remove               # remove a tarefa

  Nao precisa de administrador: a tarefa roda como o seu usuario.
#>
param(
    [string]$RawAccelDir = $PSScriptRoot,
    [string]$SettingsFile = "settings.json",
    [switch]$Remove
)

$ErrorActionPreference = "Stop"
$TaskName = "RawAccel - aplicar settings no logon"

if ($Remove) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Tarefa removida."
    return
}

$RawAccelDir = (Resolve-Path $RawAccelDir).Path
$writer   = Join-Path $RawAccelDir "writer.exe"
$settings = Join-Path $RawAccelDir $SettingsFile

if (-not (Test-Path $writer))   { throw "writer.exe nao encontrado em $RawAccelDir" }
if (-not (Test-Path $settings)) { throw "$SettingsFile nao encontrado. Abra a GUI e clique em Apply uma vez para gerar." }

# Caminho absoluto + diretorio de trabalho definido: evita o problema de o writer
# procurar 'settings.json' na pasta errada quando roda pela inicializacao.
$action    = New-ScheduledTaskAction -Execute $writer -Argument "`"$settings`"" -WorkingDirectory $RawAccelDir
$trigger   = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
$settingsT = New-ScheduledTaskSettingsSet `
                -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                -ExecutionTimeLimit (New-TimeSpan -Minutes 2) `
                -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) `
                -StartWhenAvailable

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settingsT -Force | Out-Null

Write-Host "Pronto. O Raw Accel vai aplicar '$settings' a cada logon."
Write-Host "Testando agora..."
Start-ScheduledTask -TaskName $TaskName
