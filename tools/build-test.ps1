<#
  Builds Raw Accel (driver, installer, uninstaller, GUI, writer) and produces a
  test-signed package in dist\RawAccel-test-x64.

  Requirements: Visual Studio 2022 (C++ desktop + .NET desktop workloads,
  C++/CLI support) and the Windows Driver Kit (WDK). The GitHub Actions
  windows-2022 runner already has all of them.

  Usage:  powershell -ExecutionPolicy Bypass -File tools\build-test.ps1
#>
param(
    [string]$Configuration = "Release",
    [string]$Platform = "x64",
    [switch]$NoSign
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# --- MSBuild -----------------------------------------------------------------
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) { throw "Visual Studio 2022 not found (vswhere.exe missing)" }
$msbuild = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild `
    -find "MSBuild\**\Bin\MSBuild.exe" | Select-Object -First 1
if (-not $msbuild) { throw "MSBuild not found" }
Write-Host "MSBuild: $msbuild"

# --- WDK / SDK (same version must provide km + um headers) -------------------
$inc = "${env:ProgramFiles(x86)}\Windows Kits\10\Include"
$kit = Get-ChildItem $inc -Directory -ErrorAction SilentlyContinue |
    Where-Object { (Test-Path "$($_.FullName)\km\ntddk.h") -and (Test-Path "$($_.FullName)\um\windows.h") } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (-not $kit) { throw "Windows Driver Kit not found (no Include\<ver>\km\ntddk.h). Install the WDK." }
Write-Host "WDK/SDK: $($kit.Name)"

# --- NuGet restore (packages.config projects) --------------------------------
$nuget = (Get-Command nuget -ErrorAction SilentlyContinue).Source
if (-not $nuget) {
    $nuget = "$root\tools\.nuget\nuget.exe"
    if (-not (Test-Path $nuget)) {
        New-Item -ItemType Directory -Force (Split-Path $nuget) | Out-Null
        Invoke-WebRequest "https://dist.nuget.org/win-x86-commandline/latest/nuget.exe" -OutFile $nuget
    }
}
& $nuget restore rawaccel.sln -NonInteractive
if ($LASTEXITCODE) { throw "nuget restore failed" }

# --- Build ---------------------------------------------------------------------
& $msbuild rawaccel.sln /m /nologo /v:minimal `
    "/t:driver;installer;uninstaller;wrapper;grapher;writer" `
    "/p:Configuration=$Configuration" "/p:Platform=$Platform" `
    "/p:WindowsTargetPlatformVersion=$($kit.Name)" `
    /p:SignMode=Off /p:SpectreMitigation=false /p:Driver_SpectreMitigation=false
if ($LASTEXITCODE) { throw "build failed" }

# --- Package -------------------------------------------------------------------
$out  = "$root\$Platform\$Configuration"
$dist = "$root\dist\RawAccel-test-$Platform"
Remove-Item $dist -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$dist\driver" | Out-Null

Get-ChildItem $out -File | Where-Object { $_.Extension -in '.exe', '.dll', '.config' } |
    Copy-Item -Destination $dist

$sys = Get-ChildItem $out -Recurse -Filter rawaccel.sys | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $sys) { throw "rawaccel.sys not found under $out" }
Copy-Item $sys.FullName "$dist\driver\rawaccel.sys"

Copy-Item "$root\tools\test-build\*" $dist
Copy-Item "$root\tools\rawaccel-autostart.ps1" $dist

foreach ($f in 'rawaccel.exe', 'writer.exe', 'wrapper.dll', 'installer.exe', 'uninstaller.exe', 'driver\rawaccel.sys') {
    if (-not (Test-Path "$dist\$f")) { throw "missing from package: $f" }
}

# --- Test signing ----------------------------------------------------------------
if (-not $NoSign) {
    $subject = "CN=RawAccel Test Build"
    $cert = Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert |
        Where-Object { $_.Subject -eq $subject -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
    if (-not $cert) {
        $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject `
            -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddYears(3)
    }
    Export-Certificate -Cert $cert -FilePath "$dist\RawAccelTest.cer" | Out-Null

    $signtool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Recurse -Filter signtool.exe |
        Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' } |
        Sort-Object FullName -Descending | Select-Object -First 1
    if (-not $signtool) { throw "signtool.exe not found" }

    & $signtool.FullName sign /fd SHA256 /sha1 $cert.Thumbprint "$dist\driver\rawaccel.sys"
    if ($LASTEXITCODE) { throw "signtool failed" }
}

Write-Host ""
Write-Host "Package ready: $dist"
