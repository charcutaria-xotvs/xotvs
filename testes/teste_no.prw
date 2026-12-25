#include "afirma.prw"
#include "../xotvs.prw"

// Testes do no que nao precisam de rede: bloco candidato e fila.
User Function TesteNo()
    Local nF := 0
    Local cA := ""
    Local aAnt := U_XoGenese()
    Local aB := Nil
    Local aSai := {}
    Local aDiv := Nil
    Local cTx := ""
    Local cRes := ""
    Local jRet := Nil
    Local nBytes := 0
    Local nI := Nil
    Local nJ := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    U_XoBancoInicia()

    // --- mempool maior que um bloco: o candidato cabe no limite e o no o aceita
    aB := Minera(Candidato(cA))
    U_XoAceitaBloco(U_XoBlocoTexto(aB))
    For nI := 1 To 8
        aAdd(aSai, { 600000000, cA })
    Next
    aAdd(aSai, { 200000000, cA })
    aDiv := U_XoAssina({ { { U_XoTxId(aB[7][1]), 0, "", "" } }, aSai, 0 }, "alice")
    U_XoAceitaTx(U_XoTxTexto(aDiv))
    U_XoAceitaBloco(U_XoBlocoTexto(Minera(Candidato(cA))))
    For nI := 1 To 8
        aSai := {}
        For nJ := 1 To 4000
            aAdd(aSai, { 150000, cA })
        Next
        cTx := U_XoTxTexto(U_XoAssina({ { { U_XoTxId(aDiv), nI - 1, "", "" } }, aSai, 0 }, "alice"))
        nBytes += Len(cTx)
        cRes := U_XoAceitaTx(cTx)
    Next
    nF += U_XoChk(cRes == "aceito" .And. nBytes > 2000000, "mempool com mais de 2 MB")
    aB := Minera(Candidato(cA))
    nF += U_XoChk(Len(aB[7]) > 1 .And. U_XoAceitaBloco(U_XoBlocoTexto(aB)) == "aceito", "bloco candidato aceito com mempool grande")

    // --- fila: tx que nunca caberia num bloco e falha de gravacao nao viram "ok"
    jRet := Enfileira("tx", Replicate("a", 1500000), "")
    nF += U_XoChk(jRet["ok"] == .F. .And. jRet["erro"] == "tamanho", "tx maior que o candidato recusada")
    TCSqlExec("CREATE TRIGGER trava BEFORE INSERT ON fila BEGIN SELECT RAISE(ABORT, 'x'); END")
    jRet := Enfileira("tx", "abc", "")
    nF += U_XoChk(jRet["ok"] == .F. .And. jRet["erro"] == "ocupado", "falha ao gravar na fila avisa quem enviou")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

Static Function Minera(aB)
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB
