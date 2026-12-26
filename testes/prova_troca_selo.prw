#include "afirma.prw"
#include "../cadeia.prw"

// Chave do selo vazada. FASE=1 (chave velha): quem a roubou sela um ramo dele e anuncia um selo de bloco que
// nao existe. FASE=2 (XOTVS_SELO = chave nova, mesmo banco): o no volta ao ramo certo sem apagar nada.
// Rodado por cenario_selo.sh.
User Function ProvaTrocaSelo()
    Local nF := 0
    Local a1 := Nil
    Local a2 := Nil
    Local a3 := Nil
    Local b2 := Nil
    Local aR := Nil
    Local cBom := ""
    nF += U_XoChk(Empty(U_XoBancoInicia()), "banco aberto")
    If GetEnv("FASE") == "1"
        a1 := Sobre(U_XoGenese(), { U_XoCoinbase(1, Replicate("a", 64)) })
        a2 := Sobre(a1, { U_XoCoinbase(2, Replicate("a", 64)) })
        a3 := Sobre(a2, { U_XoCoinbase(3, Replicate("a", 64)) })
        b2 := Sobre(a1, { U_XoCoinbase(2, Replicate("b", 64)) })
        U_XoAceitaBloco(U_XoBlocoTexto(a1))
        U_XoAceitaBloco(U_XoBlocoTexto(a2))
        U_XoAceitaBloco(U_XoBlocoTexto(a3))
        U_XoAceitaBloco(U_XoBlocoTexto(b2))
        nF += U_XoChk(U_XoSela(U_XoSeloFaz(2, U_XoBlocoHash(b2), "selo")) == "aceito" .And. U_XoTopo()[2] == U_XoBlocoHash(b2), "chave roubada: o no segue o ramo do ladrao")
        nF += U_XoChk(U_XoSela(U_XoSeloFaz(999999, Replicate("0", 64), "selo")) == "orfao", "chave roubada: selo de bloco inexistente")
    Else
        aR := TCSqlQuery("SELECT hash AS H FROM blocos WHERE altura = 3")
        cBom := aR[1]["H"]
        nF += U_XoChk(U_XoSelado()[1] == -1 .And. U_XoFinal() == -1, "selo da chave trocada deixa de valer")
        nF += U_XoChk(U_XoSela(U_XoSeloFaz(3, cBom, "selo")) == "selo", "a chave roubada nao sela mais nada")
        nF += U_XoChk(U_XoSela(U_XoSeloFaz(3, cBom, "nova")) == "aceito" .And. U_XoTopo()[2] == cBom, "a chave nova traz o no de volta ao ramo certo")
        nF += U_XoChk(Val(cValToChar(TCSqlQuery("SELECT SUM(valor) AS N FROM utxo")[1]["N"])) == U_XoEmitido(3), "saldos exatos")
        a1 := Sobre(U_XoBlocoNaAltura(3), { U_XoCoinbase(4, Replicate("a", 64)) })
        a2 := Sobre(a1, { U_XoCoinbase(5, Replicate("a", 64)) })
        a3 := Sobre(a2, { U_XoCoinbase(6, Replicate("a", 64)) })
        U_XoAceitaBloco(U_XoBlocoTexto(a1))
        U_XoAceitaBloco(U_XoBlocoTexto(a2))
        U_XoAceitaBloco(U_XoBlocoTexto(a3))
        nF += U_XoChk(U_XoSelar(U_XoBlocoHash(a3), "nova") == "aceito" .And. U_XoSelado()[1] == 4, "o no que sela volta a selar")
        U_XoBancoInicia()
        nF += U_XoChk(U_XoSelado()[1] == 4 .And. U_XoFinal() == 4, "religar com a mesma chave mantem o selo")
    EndIf
    If nF > 0
        UserException(cValToChar(nF) + " falhas")
    EndIf
    ConOut("PROVA TROCA DE SELO PASSOU, FASE " + GetEnv("FASE"))
Return

Static Function Sobre(aAnt, aTxs)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB
