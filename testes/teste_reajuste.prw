#include "afirma.prw"
#include "../cadeia.prw"

// Reajuste de dificuldade na cadeia (rede local: janela de 5 blocos, alvo 60 s, 12 bits).
User Function TesteReajuste()
    Local nF := 0
    Local cA := Nil
    Local aB := Nil
    Local nI := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    U_XoBancoInicia()

    // Alturas 1-4 a 1 s uma da outra: a janela 0..4 levou 4 s contra 4 x 60 esperados.
    For nI := 1 To 4
        nF += U_XoChk(Aceita(cA, "2026120600000" + cValToChar(nI), U_XoBitsPara(U_XoBlocoNaAltura(nI - 1))) == "aceito", "altura " + cValToChar(nI) + " aceita")
    Next
    nF += U_XoChk(U_XoBitsPara(U_XoBlocoNaAltura(3)) == 12, "fora da fronteira da janela: mantem")
    nF += U_XoChk(U_XoBitsPara(U_XoBlocoNaAltura(4)) == 16, "janela 60x mais rapida: +4 bits na altura 5")
    nF += U_XoChk(Aceita(cA, "20261206000005", 12) == "dificuldade", "altura 5 com os bits antigos: recusada")
    nF += U_XoChk(Aceita(cA, "20261206000005", 16) == "aceito", "altura 5 com 16 bits: aceita")

    // Alturas 6-9 a 1 h uma da outra: a janela 5..9 levou 4 h contra 4 min esperados.
    For nI := 6 To 9
        nF += U_XoChk(Aceita(cA, "202612060" + cValToChar(nI - 5) + "0005", 16) == "aceito", "altura " + cValToChar(nI) + " aceita com 16 bits")
    Next
    nF += U_XoChk(U_XoBitsPara(U_XoBlocoNaAltura(9)) == 12, "janela lenta: -4 bits na altura 10")
    nF += U_XoChk(U_XoTopo()[3] == 5 * U_XoEsforco(12) + 5 * U_XoEsforco(16), "esforco soma 2^bits de cada bloco")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Minera sobre o topo um bloco so com a coinbase, com timestamp e bits dados, e o entrega.
Static Function Aceita(cA, cTs, nBits)
    Local aTopo := U_XoTopo()
    Local aTxs := { U_XoCoinbase(aTopo[1] + 1, cA) }
    Local aB := { aTopo[1] + 1, aTopo[2], cTs, nBits, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return U_XoAceitaBloco(U_XoBlocoTexto(aB))
