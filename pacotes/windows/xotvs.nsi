; Instalador Windows da charcutaria XOTVS (por usuario, sem administrador).
; Gerado por pacotes/empacotar.sh: makensis -DVERSAO= -DREDE= -DFONTE= -DSAIDA= xotvs.nsi
Unicode true
!include "MUI2.nsh"
Name "charcutaria XOTVS"
OutFile "${SAIDA}"
InstallDir "$LOCALAPPDATA\charcutaria-xotvs"
RequestExecutionLevel user
BrandingText "charcutaria XOTVS ${VERSAO} (rede ${REDE})"
!define PS 'powershell.exe -NoProfile -ExecutionPolicy Bypass'
!define DES "Software\Microsoft\Windows\CurrentVersion\Uninstall\charcutaria-xotvs"

!insertmacro MUI_PAGE_LICENSE "${FONTE}\LICENSE"
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

Section "XOTVS"
  InitPluginsDir
  File "/oname=$PLUGINSDIR\conferir.ps1" "${FONTE}\conferir.ps1"
  File "/oname=$PLUGINSDIR\VERSAO" "${FONTE}\VERSAO"
  nsExec::Exec '${PS} -File "$PLUGINSDIR\conferir.ps1" "$PLUGINSDIR\VERSAO" "$INSTDIR\VERSAO"'
  Pop $0
  StrCmp $0 3 0 +3
    MessageBox MB_ICONSTOP "Este instalador e mais antigo que a XOTVS ja instalada; nada foi mudado."
    Abort
  File "/oname=$PLUGINSDIR\parar.ps1" "${FONTE}\parar.ps1"
  nsExec::Exec '${PS} -File "$PLUGINSDIR\parar.ps1" "$INSTDIR"'
  SetOutPath "$INSTDIR"
  File /r "${FONTE}\*.*"
  ExecWait '${PS} -File "$INSTDIR\instalar.ps1"' $0
  StrCmp $0 0 +3
    MessageBox MB_ICONSTOP "A carteira nao foi criada; a instalacao parou. Rode o instalador de novo."
    Abort
  CreateShortcut "$SMPROGRAMS\Carteira XOTVS.lnk" "powershell.exe" '-NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\carteira.ps1"' "" "" SW_SHOWNORMAL
  CreateShortcut "$SMSTARTUP\No XOTVS.lnk" "powershell.exe" '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\iniciar-no.ps1"' "" "" SW_SHOWMINIMIZED
  WriteUninstaller "$INSTDIR\desinstalar.exe"
  WriteRegStr HKCU "${DES}" "DisplayName" "charcutaria XOTVS"
  WriteRegStr HKCU "${DES}" "DisplayVersion" "${VERSAO}"
  WriteRegStr HKCU "${DES}" "UninstallString" '"$INSTDIR\desinstalar.exe"'
  WriteRegDWORD HKCU "${DES}" "NoModify" 1
  WriteRegDWORD HKCU "${DES}" "NoRepair" 1
  Exec '${PS} -WindowStyle Hidden -File "$INSTDIR\iniciar-no.ps1"'
SectionEnd

Section "Uninstall"
  nsExec::Exec '${PS} -File "$INSTDIR\parar.ps1" "$INSTDIR"'
  Delete "$SMPROGRAMS\Carteira XOTVS.lnk"
  Delete "$SMSTARTUP\No XOTVS.lnk"
  DeleteRegKey HKCU "${DES}"
  RMDir /r "$INSTDIR"
  MessageBox MB_ICONINFORMATION "No XOTVS removido. Sua carteira continua em $PROFILE\.advpp\keys (minha.private.json e minha.public.json): guarde-a."
SectionEnd
