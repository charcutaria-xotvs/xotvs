// Helper de teste: devolve 0 se ok, 1 se falhou.
User Function XoChk(lCond, cNome)
    If lCond
        ConOut("OK    " + cNome)
        Return 0
    EndIf
    ConOut("FALHA " + cNome)
Return 1
