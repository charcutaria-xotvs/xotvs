#include "afirma.prw"
#include "../cadeia.prw"

// Queda durante a gravacao. MODO=monta: dois ramos com pagamentos. gira: troca de ramo e aceita bloco sem
// parar, ate alguem matar o processo ou o disco encher. confere: o que ficou no banco e uma cadeia inteira.
User Function ProvaQueda()
    Local cModo := GetEnv("MODO")
    Local aAnt := U_XoGenese()
    Local cA := ""
    Local cOutro := ""
    Local cAntes := ""
    Local nI := Nil
    If cModo != "confere"
        U_XoBancoInicia()
    EndIf
    If cModo == "monta"
        PQCKeyGen(XO_ALGORITMO, "alice")
        cA := U_XoEndereco(U_XoChavePub("alice"))
        aAnt := Poe(aAnt, { U_XoCoinbase(1, cA) })
        cOutro := U_XoTxId(aAnt[7][1])
        For nI := 2 To 9
            Poe(aAnt, { U_XoCoinbase(nI, cA), U_XoAssina({ { { cOutro, 0, "", "" } }, { { 5000000000, cA } }, 0 }, "alice") })
            aAnt := U_XoBlocoNaAltura(nI)
            cOutro := U_XoTxId(aAnt[7][2])
        Next
        TCSqlExec("INSERT INTO config (chave, valor) VALUES ('ramo_a', '" + U_XoTopo()[2] + "')")
        aAnt := U_XoBlocoNaAltura(1)
        For nI := 2 To 10
            aAnt := Poe(aAnt, { U_XoCoinbase(nI, Replicate("b", 64)) })
        Next
        ConOut("MONTADO " + cValToChar(U_XoTopo()[1]))
        Return
    EndIf
    If cModo == "gira"
        ConOut("GIRANDO")
        While .T.
            U_XoReconstroi(TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'ramo_a'")[1]["V"])
            U_XoReconstroi(TCSqlQuery("SELECT hash AS H FROM blocos ORDER BY esforco DESC, rowid LIMIT 1")[1]["H"])
            Poe(U_XoBlocoNaAltura(U_XoTopo()[1]), { U_XoCoinbase(U_XoTopo()[1] + 1, Replicate("b", 64)) })
        EndDo
    EndIf
    cAntes := Utxo()
    nI := Val(cValToChar(TCSqlQuery("SELECT SUM(valor) AS N FROM utxo")[1]["N"]))
    If nI != U_XoEmitido(U_XoTopo()[1]) .Or. TCSqlQuery("SELECT integrity_check AS R FROM pragma_integrity_check")[1]["R"] != "ok"
        UserException("banco pela metade")
    EndIf
    U_XoReconstroi(U_XoTopo()[2], .T.)
    If !(cAntes == Utxo())
        UserException("saldos diferentes de quem refaz desde a genese")
    EndIf
    ConOut("INTEIRO " + cValToChar(U_XoTopo()[1]))
Return

Static Function Utxo()
Return TCSqlQuery("SELECT group_concat(txid || ':' || indice || ':' || valor || ':' || endereco || ':' || altura, ';') AS T FROM (SELECT * FROM utxo ORDER BY txid, indice)")[1]["T"]

Static Function Poe(aAnt, aTxs)
    Local nBits := U_XoRede()[4]
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), nBits, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
    U_XoAceitaBloco(U_XoBlocoTexto(aB))
Return aB
