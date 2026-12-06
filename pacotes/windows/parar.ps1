# Para o no XOTVS deste usuario (usado ao atualizar e ao desinstalar). Argumento: pasta instalada.
param([string]$Pasta)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*iniciar-no.ps1*' -and $_.CommandLine -like "*$Pasta*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-Process advplc -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$Pasta*" } |
    Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
