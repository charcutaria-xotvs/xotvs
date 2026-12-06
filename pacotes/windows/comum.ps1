# Funcoes comuns dos scripts Windows da charcutaria XOTVS (carregado com ". comum.ps1").
$ErrorActionPreference = 'Stop'
$D = $PSScriptRoot
Set-Location $D
$env:HOME = $env:USERPROFILE          # o nucleo acha as chaves em $HOME/.advpp/keys
$env:TZ = 'UTC'
$Cart = 'minha'
$Advplc = Join-Path $D 'bin\advplc.exe'

function Texto([Security.SecureString]$s) {
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function PortaLivre([int]$p) {
    try { $l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $p); $l.Start(); $l.Stop(); $true } catch { $false }
}
