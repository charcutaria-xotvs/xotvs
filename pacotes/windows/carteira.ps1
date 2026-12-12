# Abre a carteira XOTVS no navegador, usando o no local. Pede a senha; fechar esta janela fecha a carteira.
. "$PSScriptRoot\comum.ps1"
try {
    $cfg = Get-Content no.json -Raw | ConvertFrom-Json
    $env:XOTVS_NO = "127.0.0.1:$($cfg.porta)"; $env:XOTVS_CARTEIRA = $Cart; $env:XOTVS_PORTA = '18899'
    if (-not (PortaLivre 18899)) { throw 'a porta 18899 esta ocupada (a carteira ja esta aberta em outra janela?)' }
    $env:MINHA_PQ_PASS = Texto (Read-Host "Senha da carteira $Cart" -AsSecureString)
    $b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
    $env:XOTVS_TOKEN = -join ($b | ForEach-Object { $_.ToString('x2') })
    $p = Start-Process -FilePath $Advplc -ArgumentList 'run', 'carteira_web.prw' -NoNewWindow -PassThru
    $url = 'http://127.0.0.1:18899/'
    for ($i = 0; $i -lt 30; $i++) {
        if ($p.HasExited) { throw 'a carteira encerrou' }
        try { Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 2 | Out-Null; break } catch { Start-Sleep 1 }
    }
    # O token vai no fragmento (#): o navegador nao o manda ao servidor e a pagina nao o contem.
    Start-Process "$url#$env:XOTVS_TOKEN"
    Write-Host "Carteira aberta em $url#$env:XOTVS_TOKEN (feche esta janela para fechar a carteira)."
    $p.WaitForExit()
} catch {
    Write-Host "ERRO: $_"
    Read-Host 'Aperte Enter para sair' | Out-Null
}
