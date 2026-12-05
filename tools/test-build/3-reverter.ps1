#Requires -RunAsAdministrator
<#
  Desinstala o driver de teste, desliga o modo de teste e remove o certificado.
  Depois disso, reinicie e (se quiser) instale a versao oficial assinada.
#>
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

if (Test-Path ".\uninstaller.exe") {
    Write-Host "Desinstalando o driver..."
    Start-Process -FilePath ".\uninstaller.exe" -WorkingDirectory $PSScriptRoot -Wait
}

Remove-Item "HKLM:\SYSTEM\CurrentControlSet\Services\rawaccel\Parameters" -Recurse -ErrorAction SilentlyContinue

Write-Host "Desligando o modo de teste..."
bcdedit /set testsigning off | Out-Host

if (Test-Path ".\RawAccelTest.cer") {
    $thumb = (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (Resolve-Path ".\RawAccelTest.cer").Path).Thumbprint
    foreach ($store in "Root", "TrustedPublisher") {
        Get-ChildItem "Cert:\LocalMachine\$store" | Where-Object Thumbprint -eq $thumb | Remove-Item
    }
    Write-Host "Certificado de teste removido."
}

Write-Host ""
Write-Host "Pronto. REINICIE o computador. Para voltar a versao oficial, rode o installer.exe do release oficial." -ForegroundColor Green
