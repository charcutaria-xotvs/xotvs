# Mantem o no XOTVS rodando (chamado oculto pelo atalho da pasta Inicializar), em prioridade
# minima, religando 30 s depois se ele cair. Uma instancia por usuario.
param([switch]$Oculto)
# No Windows 11 o "-WindowStyle Hidden" do atalho deixa aberta uma janela preta do Terminal, e fecha-la
# matava o no. Um processo ja criado oculto nao ganha janela: reabre-se assim.
if (-not $Oculto) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Oculto"
    exit
}
. "$PSScriptRoot\comum.ps1"
$mx = New-Object Threading.Mutex($false, 'Local\charcutaria-xotvs-no')
if (-not $mx.WaitOne(0)) { exit 0 }
$Rede = (Get-Content REDE -TotalCount 1).Trim()
$env:XOTVS_REDE = $Rede; $env:XOTVS_CONFIG = 'no.json'
while ($true) {
    $p = Start-Process -FilePath $Advplc -ArgumentList 'run', 'xotvs.prw', '--db-path', "no-$Rede.db" -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $D 'no.log') -RedirectStandardError (Join-Path $D 'no-erro.log')
    try { $p.PriorityClass = 'Idle' } catch {}
    $p.WaitForExit()
    Start-Sleep -Seconds 30
}
