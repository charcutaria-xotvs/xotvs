// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// Confere a genese da rede comunidade gravada em nucleo.prw contra a regra publica:
// anterior = SHA256("charcutaria XOTVS | rede comunidade | bitcoin <altura> | <hash>"),
// prova de esforco de 24 bits e timestamp depois do bloco do Bitcoin.
// Uso: XOTVS_REDE=comunidade XOTVS_BTC_ALTURA=<n> XOTVS_BTC_HASH=<hex> XOTVS_BTC_TS=<AAAAMMDDHHMMSS> advplc run lancamento/confere.prw
#include "../nucleo.prw"

User Function Confere()
    Local aRede := U_XoRede()
    Local aG := Nil
    Local cSemente := "charcutaria XOTVS | rede comunidade | bitcoin " + GetEnv("XOTVS_BTC_ALTURA") + " | " + GetEnv("XOTVS_BTC_HASH")
    Local nF := 0
    If aRede == Nil
        UserException("rede comunidade ainda nao lancada neste codigo")
    EndIf
    aG := aRede[5]
    nF += Chk(aRede[1] == "comunidade-1", "id da rede")
    nF += Chk(aRede[2] == 30 .And. aRede[3] == 60 .And. aRede[4] == 20, "reajuste a cada 30, alvo 60 s, piso 20 bits")
    nF += Chk(Len(aRede[6]) == 1 .And. aRede[6][1][1] == 13200 .And. aRede[6][1][2] == "0000001b6a62b9ee3dfd783856b517445d7570831eb0db44e1b894eb742a27fd", "ponto de controle no bloco 13200")
    nF += Chk(aG[1] == 0 .And. Empty(aG[7]) .And. aG[5] == SHA256(""), "genese sem transacoes")
    nF += Chk(aG[2] == SHA256(cSemente), "anterior = SHA256 da semente publica")
    nF += Chk(aG[4] == 24 .And. U_XoEsforcoOk(U_XoBlocoHash(aG), 24), "prova de esforco de 24 bits")
    nF += Chk(Val(aG[3]) >= Val(GetEnv("XOTVS_BTC_TS")), "genese depois do bloco do Bitcoin")
    ConOut("GENESE=" + U_XoBlocoHash(aG))
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

Static Function Chk(lOk, cNome)
    ConOut(If(lOk, "OK    ", "FALHA ") + cNome)
Return If(lOk, 0, 1)
