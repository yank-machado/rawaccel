<#
  Mostra se o driver de teste esta carregado e se as configuracoes estao
  ativas e salvas. Nao precisa de administrador.
#>
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class RaProbe {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateFileW(string n, uint a, uint s, IntPtr sa, uint c, uint f, IntPtr t);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(IntPtr h, uint code, IntPtr i, uint il, byte[] o, uint ol, out uint r, IntPtr ov);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    const uint READ = 0x88882220, GET_VERSION = 0x88882228;
    static byte[] Call(uint code, int size) {
        IntPtr h = CreateFileW(@"\\.\rawaccel", 0, 0, IntPtr.Zero, 3, 0, IntPtr.Zero);
        if (h == new IntPtr(-1)) return null;
        try { var b = new byte[size]; uint r; return DeviceIoControl(h, code, IntPtr.Zero, 0, b, (uint)size, out r, IntPtr.Zero) ? b : null; }
        finally { CloseHandle(h); }
    }
    public static string Version() { var b = Call(GET_VERSION, 12); return b == null ? null :
        BitConverter.ToInt32(b, 0) + "." + BitConverter.ToInt32(b, 4) + "." + BitConverter.ToInt32(b, 8); }
    // io_base = device_config (32 bytes) + modifier_data_size + device_data_size
    public static int Profiles() { var b = Call(READ, 40); return b == null ? -1 : BitConverter.ToInt32(b, 32); }
}
"@

function Line($ok, $text) {
    $c = if ($ok) { "Green" } else { "Red" }
    $m = if ($ok) { "[OK]  " } else { "[!!]  " }
    Write-Host ($m + $text) -ForegroundColor $c
}

# legivel sem administrador (bcdedit exige admin)
$opts = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control" -Name SystemStartOptions -ErrorAction SilentlyContinue).SystemStartOptions
$ts = $opts -match "TESTSIGNING"
Line $ts "Modo de teste (testsigning) ligado"

# independente do idioma do Windows (sc.exe traduz a saida)
$drv = Get-CimInstance Win32_SystemDriver -Filter "Name='rawaccel'" -ErrorAction SilentlyContinue
$state = if ($drv) { [string]$drv.State } else { "nao instalado" }
Line ($state -eq "Running") "Servico do driver: $state"

$ver = [RaProbe]::Version()
Line ($ver -ne $null) ("Driver respondendo: " + $(if ($ver) { "versao $ver" } else { "nao" }))

$n = [RaProbe]::Profiles()
Line ($n -gt 0) ("Configuracoes ativas no driver: " + $(if ($n -gt 0) { "$n perfil(is)" } else { "nenhuma" }))

$key = "HKLM:\SYSTEM\CurrentControlSet\Services\rawaccel\Parameters"
$blob = (Get-ItemProperty $key -Name Settings -ErrorAction SilentlyContinue).Settings
Line ($blob -ne $null) ("Configuracoes salvas no registro: " + $(if ($blob) { "$($blob.Length) bytes" } else { "nao" }))

Write-Host ""
if ($n -le 0 -and $blob -eq $null) {
    Write-Host "Abra rawaccel.exe, ajuste e clique em Apply. Depois rode este script de novo."
} elseif ($blob -ne $null) {
    Write-Host "Para testar a persistencia: REINICIE e rode este script ANTES de abrir a GUI."
    Write-Host "Se 'Configuracoes ativas no driver' aparecer OK, elas foram restauradas no boot."
}
