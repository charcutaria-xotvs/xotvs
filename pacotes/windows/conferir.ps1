# Sai com 3 se este pacote e mais antigo que o instalado (a mesma regra do instalar.sh). Roda antes de trocar
# qualquer arquivo. Para voltar mesmo assim: $env:XOTVS_VOLTAR = '1' e abrir o instalador por esse terminal.
param([string]$Novo, [string]$Instalado)
function Carimbo([string]$Arq) {
    if (Test-Path -LiteralPath $Arq) { $c = ((Get-Content -LiteralPath $Arq -TotalCount 1) -split ' ')[2]; if ($c -match '^\d+$') { return [decimal]$c } }
    return [decimal]0
}
if (-not $env:XOTVS_VOLTAR -and (Carimbo $Novo) -lt (Carimbo $Instalado)) { exit 3 }
exit 0
