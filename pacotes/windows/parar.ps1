# Para o no XOTVS deste usuario (usado ao atualizar e ao desinstalar). Argumento: pasta instalada.
# O instalador e de 32 bits e abre um PowerShell de 32 bits, onde Get-Process nao mostra o caminho de um
# programa de 64 bits: por isso tudo aqui vem do Win32_Process.
param([string]$Pasta)
$todos = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='advplc.exe'")
$vigia = @($todos | Where-Object { $_.CommandLine -like '*iniciar-no.ps1*' -and $_.CommandLine -like "*$Pasta*" })
$nos = @($todos | Where-Object { $_.Name -eq 'advplc.exe' -and $_.ExecutablePath -like "$Pasta\*" })
# O vigia primeiro, senao ele religa o no.
foreach ($p in $vigia + $nos) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
# O Windows ainda segura o arquivo por uns instantes depois que o processo morre: espera ate poder gravar.
$exe = Join-Path $Pasta 'bin\advplc.exe'
for ($i = 0; $i -lt 120 -and (Test-Path -LiteralPath $exe); $i++) {
    try { [IO.File]::Open($exe, 'Open', 'ReadWrite', 'None').Close(); break } catch { Start-Sleep -Milliseconds 500 }
}
