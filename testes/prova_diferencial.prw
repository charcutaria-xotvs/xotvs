#include "../cadeia.prw"

// Veredito do no para cada linha de XOTVS_CORPUS (1o caractere: 1 = aplicar se valer). Ver diferencial.py.
User Function ProvaDiferencial()
    Local aL := StrTokArr2(MemoRead(GetEnv("XOTVS_CORPUS")), Chr(10), .T.)
    Local cSaida := ""
    Local cErro := ""
    Local cT := ""
    Local aB := Nil
    Local aAnt := Nil
    Local nI := Nil
    U_XoBancoInicia()
    For nI := 1 To Len(aL)
        cT := SubStr(aL[nI], 2)
        aAnt := U_XoBlocoNaAltura(U_XoTopo()[1])
        cErro := "charset"
        If U_XoCharsetOk(cT)
            aB := U_XoBlocoDeTexto(cT)
            cErro := "formato"
            If aB != Nil
                cErro := U_XoValidaBloco(aB, aAnt, {|t, i| U_XoBuscaUtxo(t, i) }, U_XoBitsPara(aAnt))
            EndIf
        EndIf
        If Empty(cErro)
            cErro := "ok"
            If Left(aL[nI], 1) == "1" .And. U_XoAceitaBloco(cT) != "aceito"
                cErro := "nao_aplicou"
            EndIf
        ElseIf U_XoAceitaBloco(cT) == "aceito" .And. U_XoTopo()[1] == aAnt[1] + 1
            cErro := "ok"   // a porta de entrada do no aceitou o que a regra recusa
        EndIf
        cSaida += cErro + Chr(10)
    Next
    MemoWrite(GetEnv("XOTVS_CORPUS") + ".no", cSaida)
    ConOut("VEREDITOS " + cValToChar(Len(aL)) + ", altura " + cValToChar(U_XoTopo()[1]))
Return
