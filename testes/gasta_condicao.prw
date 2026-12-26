#include "../nucleo.prw"
// Apoio do cenario_condicao.sh. XOTVS_COND com nomes de carteira entre {}: "C1=2=0=0={ana}={bia}" vira
// enderecos (ja em ordem). Sem XOTVS_ALT so mostra o endereco; com ela, gasta tudo para XOTVS_DESTINO
// assinando com XOTVS_QUEM (nomes por virgula) e envia ao no.
User Function GastaCondicao()
    Local cNo := GetEnv("XOTVS_NO")
    Local aQuem := StrTokArr2(GetEnv("XOTVS_QUEM"), ",", .T.)
    Local cCond := GetEnv("XOTVS_COND")
    Local cProva := ""
    Local aEnt := {}
    Local aIt := Nil
    Local aP := Nil
    Local aTx := Nil
    Local nSoma := 0
    Local oJ := JsonObject():New()
    Local nI := Nil
    ConOut("endereco=" + U_XoDono(cCond))
    If Empty(GetEnv("XOTVS_ALT"))
        Return
    EndIf
    FWHttpGet("http://" + cNo + "/utxos/" + U_XoDono(cCond))
    oJ:FromJson(FWHttpBody())
    aIt := StrTokArr2(oJ["utxos"], ",", .T.)
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], ":", .T.)
        aAdd(aEnt, { aP[1], Val(aP[2]), cCond, "" })
        nSoma += Val(aP[3])
    Next
    FWHttpGet("http://" + cNo + "/status")
    oJ:FromJson(FWHttpBody())
    nSoma -= oJ["taxa"] * Len(aEnt) * (Len(cCond) + 150 + Len(aQuem) * XO_TAM_ENT)
    aTx := { aEnt, { { nSoma, GetEnv("XOTVS_DESTINO") } }, 0 }
    cProva := GetEnv("XOTVS_ALT") + "=" + GetEnv("XOTVS_SEGREDO") + "="
    For nI := 1 To Len(aQuem)
        cProva += U_XoChavePub(aQuem[nI]) + PQCSign(aQuem[nI], U_XoCondMsg(U_XoTxId(aTx), cCond, GetEnv("XOTVS_ALT")))
    Next
    For nI := 1 To Len(aEnt)
        aTx[1][nI][4] := cProva
    Next
    FWHttpPost("http://" + cNo + "/tx", '{"tx":"' + U_XoTxTexto(aTx) + '"}', "application/json")
    ConOut("resposta=" + FWHttpBody())
Return
