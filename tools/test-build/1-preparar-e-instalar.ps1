#Requires -RunAsAdministrator
<#
  Prepara o Windows para rodar o driver de TESTE e instala o Raw Accel desta pasta.
  Rode como administrador, a partir desta pasta.
#>
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "=== Raw Accel - build de teste ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "ATENCAO:" -ForegroundColor Yellow
Write-Host " - Este driver e assinado com um certificado de TESTE. O Windows so carrega"
Write-Host "   ele com o 'modo de teste' (testsigning) ligado."
Write-Host " - Com o modo de teste ligado, anti-cheats como Vanguard (Valorant) e FACEIT"
Write-Host "   NAO deixam jogar. Use 3-reverter.ps1 quando terminar os testes."
Write-Host " - O Secure Boot precisa estar DESLIGADO na BIOS/UEFI."
Write-Host ""

$secureBoot = $false
try { $secureBoot = Confirm-SecureBootUEFI } catch { }
if ($secureBoot) {
    Write-Host "O Secure Boot esta LIGADO. Desligue na BIOS/UEFI e rode este script de novo." -ForegroundColor Red
    Write-Host "(Alternativa: teste numa VM, como Hyper-V ou VirtualBox, sem Secure Boot.)"
    exit 1
}

if ((Read-Host "Digite SIM para continuar") -ne "SIM") { Write-Host "Cancelado."; exit 1 }

if (-not (Test-Path ".\RawAccelTest.cer")) { throw "RawAccelTest.cer nao encontrado nesta pasta" }
$sig = Get-AuthenticodeSignature ".\driver\rawaccel.sys"
if (-not $sig.SignerCertificate) { throw "driver\rawaccel.sys nao esta assinado" }

Write-Host "Importando certificado de teste..."
Import-Certificate -FilePath ".\RawAccelTest.cer" -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
Import-Certificate -FilePath ".\RawAccelTest.cer" -CertStoreLocation Cert:\LocalMachine\TrustedPublisher | Out-Null

Write-Host "Ligando o modo de teste (testsigning)..."
bcdedit /set testsigning on | Out-Host
if ($LASTEXITCODE) { throw "bcdedit falhou (Secure Boot ligado?)" }

Write-Host "Instalando o driver..."
$p = Start-Process -FilePath ".\installer.exe" -WorkingDirectory $PSScriptRoot -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "installer.exe retornou $($p.ExitCode)" }

Write-Host ""
Write-Host "Pronto. REINICIE o computador e depois rode 2-verificar.ps1." -ForegroundColor Green
