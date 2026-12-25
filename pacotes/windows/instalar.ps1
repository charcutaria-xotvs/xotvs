# Passo final do instalador: cria a carteira "minha" (se ainda nao existir) e a configuracao do no.
# Reinstalar preserva carteira e configuracao. A senha nao fica gravada em lugar nenhum.
. "$PSScriptRoot\comum.ps1"
try {
    if (-not (Test-Path "$env:USERPROFILE\.advpp\keys\$Cart.private.json")) {
        Write-Host 'Vamos criar a sua carteira XOTVS. Escolha uma senha: ela cifra a chave e, sem ela, as moedas se perdem.'
        while ($true) {
            $s = Texto (Read-Host 'Nova senha' -AsSecureString)
            if ($s.Length -lt 8) { Write-Host 'Use pelo menos 8 caracteres.'; continue }
            if ((Texto (Read-Host 'Repita a senha' -AsSecureString)) -ne $s) { Write-Host 'As senhas nao conferem.'; continue }
            break
        }
        $env:MINHA_PQ_PASS = $s; $env:XOTVS_ACAO = 'gerar'; $env:XOTVS_CARTEIRA = $Cart
        & $Advplc run carteira.prw --db-path .carteira-cli.db | Out-Null
        Remove-Item Env:MINHA_PQ_PASS; $s = $null
    }
    $env:XOTVS_ACAO = 'endereco'; $env:XOTVS_CARTEIRA = $Cart
    $m = (& $Advplc run carteira.prw --db-path .carteira-cli.db 2>&1 | Out-String) -match 'endereco=([0-9a-f]{64})'
    if (-not $m) { throw 'nao consegui ler o endereco da carteira' }
    $End = $Matches[1]
    if (-not (Test-Path no.json)) {
        $p = 18810; while (-not (PortaLivre $p)) { $p++ }
        $j = '{"porta":' + $p + ',"eu":"","escutar":"127.0.0.1","peers":["https://xotvs.itmix.com.br"],"endereco_minerador":"' + $End + '","minerar":true,"tokens":true}'
        [IO.File]::WriteAllText((Join-Path $D 'no.json'), $j)
    }
    Write-Host ''
    Write-Host "Pronto. Sua carteira: $End"
    Write-Host 'O no XOTVS sobe sozinho a cada login e minera para essa carteira.'
    Write-Host 'Abra a carteira pelo atalho "Carteira XOTVS" no menu Iniciar.'
    Read-Host 'Aperte Enter para concluir' | Out-Null
    exit 0
} catch {
    Write-Host "ERRO: $_"
    Read-Host 'Aperte Enter para sair' | Out-Null
    exit 1
}
