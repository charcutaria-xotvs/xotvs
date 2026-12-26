// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - nucleo puro: formato texto, hash, prova de esforco, assinatura e validacao.
// Sem rede e sem banco. Protocolo em PROTOCOLO.md.

#define XO_ALGORITMO   "ML-DSA-65+Ed25519"
#define XO_CONFIRMACOES 6   // blocos para um pagamento contar como firme (carteira, guia)
#define XO_RECOMPENSA  5000000000
#define XO_HALVING     525600
#define XO_ERAS        33
#define XO_MAX_TXS     500
#define XO_MAX_SAIDAS  1000 // saidas por tx que o no repassa e minera (o consenso aceita mais)
// Rede de teste 1: reajuste a cada XO_JANELA blocos mirando XO_ALVO segundos por bloco.
#define XO_JANELA      30
#define XO_ALVO        60
#define XO_BITS_MIN    20

// tx      = { aEntradas, aSaidas, nAlturaCb }
#define TX_ENT    1
#define TX_SAI    2
#define TX_ALT    3
// entrada = { cTxid, nIndice, cChavePub, cAssinatura }
#define E_TXID    1
#define E_IDX     2
#define E_CHAVE   3
#define E_ASS     4
// saida   = { nValor, cEndereco }
#define S_VALOR   1
#define S_END     2
// bloco   = { nAltura, cAnterior, cTimestamp, nBits, cRaizTx, nNonce, aTxs }
#define B_ALT     1
#define B_ANT     2
#define B_TS      3
#define B_DIF     4
#define B_RAIZ    5
#define B_NONCE   6
#define B_TXS     7

// Genese da rede de teste 1; anterior = SHA256("charcutaria XOTVS | rede de teste 1 | 2026-12-06").
#define XO_GENESE_ANT   "7b8f366833cddceceb7e4b34ddecbd0367effa84807f940dda9cb44e6ec20ccd"
#define XO_GENESE_TS    "20261206101348"
#define XO_GENESE_BITS  24
#define XO_GENESE_NONCE 17117994

// Rede comunidade: gravada por lancamento/lancar.sh depois do bloco 980050 do Bitcoin
// (regras em docs/LANCAMENTO.md). Vazia = rede ainda nao lancada.
#define XO_COM_BTC_ALTURA 980050
#define XO_COM_BTC_HASH   "000000000000000000004adb8941765aa8a5e3eaba4cbb6135fb21487c813bdf"
#define XO_COM_TS         "20261214001504"
#define XO_COM_NONCE      26031514
// Ponto de controle: bloco de 25/12/2026. Nenhum no troca este bloco nem os anteriores.
#define XO_COM_CP_ALTURA  15200
#define XO_COM_CP_HASH    "000000123fb5690775390bb0c94f643d489beb38764adeac9438a18cfa02ab57"

// Condicoes de gasto (PROTOCOLO.md): bloco a partir do qual valem na comunidade; 0 = nunca.
// No mesmo bloco comeca a taxa: entradas - saidas vai para quem minera.
#define XO_COM_COND_ALTURA 56000
// Endereco da chave que sela blocos na comunidade (PROTOCOLO.md, Selo); "" = sem selo.
#define XO_COM_SELO     "fbbf074a21d3718f6be9e687635b50a68c0a112a81fe6aceea7ea33d1c7c0985"
#define XO_TAXA_MIN     100         // fatias por byte que o no exige (regra do no, nao do consenso)
#define XO_TAXA_MAX     100000000   // teto por tx, no consenso: no que mente sobre o saldo nao faz a carteira queimar mais que 1 XOTVS
#define XO_TAM_ENT      7250        // bytes de uma entrada comum assinada, com folga
#define XO_TAM_SAI      82
#define XO_COND_PREFIXO "C1="   // "=" no 3o caractere: nunca comeca uma chave publica em base64
#define XO_COND_ALTS    4       // alternativas por condicao
#define XO_COND_CHAVES  10      // chaves por alternativa
#define XO_TAM_CHAVE    2648    // chave publica e assinatura em base64: tamanho fixo no algoritmo
#define XO_TAM_ASS      4500
// alternativa = { nQuantas, nAlturaMin, cHashSegredo ou "0", aEnderecos }
#define C_M       1
#define C_ALT     2
#define C_SEG     3
#define C_ENDS    4

// Parametros da rede { cId, nJanela, nAlvo, nBitsMin, aGenese, aCheckpoints, nAlturaCondicoes, cEnderecoSelo }, ou Nil se XOTVS_REDE
// nomeia rede desconhecida. "local" (testes e laboratorio): XOTVS_BITS (padrao 12) na
// genese; sem reajuste, ou reajuste a cada XOTVS_JANELA blocos mirando XOTVS_ALVO
// segundos (padrao 60) com piso de 4 bits. XOTVS_CONDICOES: altura das condicoes (sem ela, nunca).
User Function XoRede()
    Local cRede := AllTrim(GetEnv("XOTVS_REDE"))
    Local nBits := 0
    Local nJanela := 0
    Local nAlvo := 0
    If cRede == "local"
        nBits := Val(GetEnv("XOTVS_BITS"))
        If nBits <= 0
            nBits := 12
        EndIf
        nJanela := Val(GetEnv("XOTVS_JANELA"))
        nAlvo := Val(GetEnv("XOTVS_ALVO"))
        If nAlvo <= 0
            nAlvo := 60
        EndIf
        If nJanela <= 0
            Return { "local-" + Num(nBits), 0, 0, nBits, { 0, Replicate("0", 64), "20261206000000", nBits, SHA256(""), 0, {} }, ;
                U_XoCheckpoints(GetEnv("XOTVS_CHECKPOINTS")), Val(GetEnv("XOTVS_CONDICOES")), AllTrim(GetEnv("XOTVS_SELO")) }
        EndIf
        Return { "local-" + Num(nBits) + "-" + Num(nJanela) + "-" + Num(nAlvo), nJanela, nAlvo, 4, ;
            { 0, Replicate("0", 64), "20261206000000", nBits, SHA256(""), 0, {} }, U_XoCheckpoints(GetEnv("XOTVS_CHECKPOINTS")), ;
            Val(GetEnv("XOTVS_CONDICOES")), AllTrim(GetEnv("XOTVS_SELO")) }
    EndIf
    If cRede == "comunidade"
        If Empty(XO_COM_BTC_HASH)
            Return Nil
        EndIf
        Return { "comunidade-1", XO_JANELA, XO_ALVO, XO_BITS_MIN, ;
            { 0, SHA256("charcutaria XOTVS | rede comunidade | bitcoin " + Num(XO_COM_BTC_ALTURA) + " | " + XO_COM_BTC_HASH), ;
              XO_COM_TS, 24, SHA256(""), XO_COM_NONCE, {} }, { { XO_COM_CP_ALTURA, XO_COM_CP_HASH } }, XO_COM_COND_ALTURA, XO_COM_SELO }
    EndIf
    If !Empty(cRede) .And. cRede != "teste"
        Return Nil
    EndIf
Return { "teste-1", XO_JANELA, XO_ALVO, XO_BITS_MIN, ;
    { 0, XO_GENESE_ANT, XO_GENESE_TS, XO_GENESE_BITS, SHA256(""), XO_GENESE_NONCE, {} }, {}, 0, "" }

// Entradas e saidas de um pagamento de nValor para cDestino: junta as saidas de aU
// ({txid, indice, valor, altura}) na ordem dada, pulando as de aGastos ("txid:indice", ja
// gastas por tx pendente), e devolve o troco para cTroco. Nil se nao cobrir o valor e a taxa.
// Taxa = nPorByte x tamanho: nTamEnt por entrada e nTamSai pelo resto. Sem nPorByte, nenhuma.
User Function XoPagamento(aU, aGastos, cDestino, nValor, cTroco, nPorByte, nTamSai, nTamEnt)
    Local nCusta := 0
    Local aEnt := {}
    Local aSai := {}
    Local nJunto := 0
    Local nI := Nil
    If nPorByte == Nil
        nPorByte := 0
    EndIf
    If nTamSai == Nil
        nTamSai := 3 * XO_TAM_SAI
    EndIf
    If nTamEnt == Nil
        nTamEnt := XO_TAM_ENT
    EndIf
    nCusta := nPorByte * nTamEnt
    nValor += nPorByte * nTamSai
    For nI := 1 To Len(aU)
        If nJunto >= nValor .And. Len(aEnt) > 0
            Exit
        EndIf
        // Saida que nao paga a propria entrada so encareceria a tx.
        If aU[nI][3] <= nCusta
            Loop
        EndIf
        If aScan(aGastos, aU[nI][1] + ":" + Num(aU[nI][2])) > 0
            Loop
        EndIf
        aAdd(aEnt, { aU[nI][1], aU[nI][2], "", "" })
        nJunto += aU[nI][3] - nCusta
    Next
    If nJunto < nValor
        Return Nil
    EndIf
    aAdd(aSai, { nValor - nPorByte * nTamSai, cDestino })
    If nJunto > nValor
        aAdd(aSai, { nJunto - nValor, cTroco })
    EndIf
Return { aEnt, aSai }

// Pontos de controle em texto "altura:hash,altura:hash" -> { {nAltura, cHash}, ... }.
// Qualquer item invalido anula a lista inteira (melhor nenhum ponto que um errado).
User Function XoCheckpoints(cTexto)
    Local aCp := {}
    Local aIt := Nil
    Local aP := Nil
    Local nI := Nil
    If ValType(cTexto) != "C" .Or. Empty(cTexto)
        Return {}
    EndIf
    aIt := StrTokArr2(AllTrim(cTexto), ",", .T.)
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], ":", .T.)
        If Len(aP) != 2 .Or. !EhNum(aP[1]) .Or. !EhHex64(aP[2])
            Return {}
        EndIf
        aAdd(aCp, { Val(aP[1]), aP[2] })
    Next
Return aCp

// "" ou "checkpoint" para um bloco (nAlt, cHash) chegando a um no cujo topo esta em nTopo.
// Na altura de um ponto de controle so vale o hash dele; e depois que o no passou do
// ultimo ponto, nenhum bloco novo em altura igual ou menor e aceito (seria bifurcacao
// abaixo do ponto, ja que os blocos conhecidos sao barrados antes).
// ponytail: no novo ainda abaixo do ultimo ponto pode seguir um ramo falso ate la; sincronize
// do no semente
User Function XoCheckpointErro(nAlt, cHash, nTopo, aCps)
    Local nUltimo := -1
    Local nI := Nil
    For nI := 1 To Len(aCps)
        If aCps[nI][1] == nAlt .And. aCps[nI][2] != cHash
            Return "checkpoint"
        EndIf
        nUltimo := Max(nUltimo, aCps[nI][1])
    Next
    If nUltimo >= 0 .And. nAlt <= nUltimo .And. nTopo >= nUltimo
        Return "checkpoint"
    EndIf
Return ""

// Esforco de um bloco com nBits: 2^nBits hashes em media.
// ponytail: soma em float64, exata ate ~2^53 de esforco acumulado (sobra para CPU)
User Function XoEsforco(nBits)
Return 2 ^ nBits

// Novo nBits apos uma janela que levou nSeg segundos contra nEsperado: +1 ou -1 bit a
// cada fator 2 de diferenca (faixa morta entre 2/3 e 3/2), no maximo 4 bits por janela,
// nunca abaixo de nMin nem acima de 52.
User Function XoRetarget(nBits, nSeg, nEsperado, nMin)
    Local nD := 0
    Local nE := nEsperado
    nSeg := Max(0, nSeg)
    While nD < 4 .And. nSeg * 3 <= nE * 2
        nD++
        nE := nE / 2
    EndDo
    While nD > -4 .And. nSeg * 2 >= nE * 3
        nD--
        nE := nE * 2
    EndDo
Return Min(52, Max(nMin, nBits + nD))

// Segundos desde 1970-01-01 de um timestamp AAAAMMDDHHMMSS (UTC).
User Function XoSegundos(cTs)
    Local nA := Val(SubStr(cTs, 1, 4))
    Local nM := Val(SubStr(cTs, 5, 2))
    Local nDia := Val(SubStr(cTs, 7, 2))
    Local nEra := 0
    Local nAe := 0
    Local nDe := 0
    If nM <= 2
        nA--
    EndIf
    nEra := Int(nA / 400)
    nAe := nA - nEra * 400
    nDe := nAe * 365 + Int(nAe / 4) - Int(nAe / 100) + Int((153 * Mod(nM + 9, 12) + 2) / 5) + nDia - 1
Return (nEra * 146097 + nDe - 719468) * 86400 + Val(SubStr(cTs, 9, 2)) * 3600 + Val(SubStr(cTs, 11, 2)) * 60 + Val(SubStr(cTs, 13, 2))

// Relogio em UTC, AAAAMMDDHHMMSS. Exato com TZ=UTC; com fuso local em horario de verao
// sai 1 hora adiantado (LocalToUTC usa o fuso padrao).
User Function XoAgoraUTC()
    Local cTs := FWTimeStamp(4)
    Local aU := LocalToUTC(Left(cTs, 8), SubStr(cTs, 9, 2) + ":" + SubStr(cTs, 11, 2) + ":" + SubStr(cTs, 13, 2))
    If Empty(aU[1])
        Return cTs
    EndIf
Return aU[1] + StrTran(aU[2], ":", "")

// Recompensa da coinbase na altura: metade a cada XO_HALVING blocos, zero na era XO_ERAS.
User Function XoRecompensa(nAltura)
    Local nEra := Int(nAltura / XO_HALVING)
    If nEra >= XO_ERAS
        Return 0
    EndIf
Return Int(XO_RECOMPENSA / (2 ^ nEra))

// Fatias emitidas pelas coinbases das alturas 1..nAltura.
User Function XoEmitido(nAltura)
    Local nTot := 0
    Local nEra := 0
    Local nIni := 0
    Local nFim := 0
    For nEra := 0 To XO_ERAS - 1
        nIni := Max(1, nEra * XO_HALVING)
        nFim := Min(nAltura, (nEra + 1) * XO_HALVING - 1)
        If nFim >= nIni
            nTot += (nFim - nIni + 1) * U_XoRecompensa(nIni)
        EndIf
    Next
Return nTot

// Fatias como texto em XOTVS com 8 casas ("1.50000000").
User Function XoXotvs(nFatias)
    Local cF := Num(nFatias)
    cF := Replicate("0", Max(0, 9 - Len(cF))) + cF
Return Left(cF, Len(cF) - 8) + "." + Right(cF, 8)

// Peer: "host:porta" (HTTP) ou "https://host[:porta]"; letras, digitos, ponto e hifen.
User Function XoPeerOk(cPeer)
    Local cResto := ""
    Local nI := Nil
    Local nC := Nil
    If ValType(cPeer) != "C" .Or. Len(cPeer) == 0 .Or. Len(cPeer) > 100
        Return .F.
    EndIf
    If Left(cPeer, 8) == "https://"
        cResto := SubStr(cPeer, 9)
    Else
        cResto := cPeer
        If !(":" $ cResto)
            Return .F.
        EndIf
    EndIf
    If Len(cResto) == 0
        Return .F.
    EndIf
    For nI := 1 To Len(cResto)
        nC := Asc(SubStr(cResto, nI, 1))
        If !((nC >= 48 .And. nC <= 58) .Or. (nC >= 65 .And. nC <= 90) .Or. (nC >= 97 .And. nC <= 122) .Or. nC == 46 .Or. nC == 45)
            Return .F.
        EndIf
    Next
Return .T.

// Peer em faixa privada ou local (10/8, 172.16/12, 192.168/16, 127/8, 169.254/16, 0/8, localhost):
// alcancavel so de dentro da rede de quem o anunciou.
User Function XoPeerPrivado(cPeer)
    Local cHost := cPeer
    Local aO := Nil
    If Left(cHost, 8) == "https://"
        cHost := SubStr(cHost, 9)
    EndIf
    If ":" $ cHost
        cHost := Left(cHost, At(":", cHost) - 1)
    EndIf
    If Empty(cHost)
        Return .F.
    EndIf
    aO := StrTokArr2(cHost, ".", .T.)
    // Nome sem ponto (localhost, nas) so existe na rede de quem o usa.
    If Len(aO) == 1
        Return .T.
    EndIf
    If Len(aO) != 4 .Or. !EhNum(aO[1]) .Or. !EhNum(aO[2]) .Or. !EhNum(aO[3]) .Or. !EhNum(aO[4])
        // Terminado em numero sem ser um IPv4 comum (127.1, 0x7f.0.0.1): outra grafia de um IP.
        Return Empty(aO[Len(aO)]) .Or. Left(aO[Len(aO)], 1) $ "0123456789"
    EndIf
Return aO[1] == "10" .Or. aO[1] == "127" .Or. aO[1] == "0" .Or. (Len(aO[1]) > 1 .And. Left(aO[1], 1) == "0") .Or. ;
    (aO[1] == "100" .And. Val(aO[2]) >= 64 .And. Val(aO[2]) <= 127) .Or. Val(aO[1]) >= 224 .Or. ;
    (aO[1] == "192" .And. aO[2] == "168") .Or. ;
    (aO[1] == "169" .And. aO[2] == "254") .Or. (aO[1] == "172" .And. Val(aO[2]) >= 16 .And. Val(aO[2]) <= 31)

// .T. se cPeer pode ser aprendido de cFonte: endereco interno so vale vindo de quem tambem
// esta na rede interna. Sem isso, qualquer um na internet anuncia 192.168.x ou 127.x e o no
// sonda a propria LAN por ele (SSRF). Peer publico, vindo de onde vier, sempre passa.
// ponytail: olha o texto do endereco; nome de host que resolva para IP interno nao e pego.
User Function XoAprende(cFonte, cPeer)
Return !U_XoPeerPrivado(cPeer) .Or. U_XoPeerPrivado(cFonte)

// Origem de uma requisicao no formato de peer (host:porta), para U_XoAprende:
// - cCf: IP do header da Cloudflare; so vale se a conexao veio da rede interna (o tunel). De fora,
//   qualquer um o escreve.
// - cRemoto: endereco da conexao ("IP:porta" ou "[IPv6]:porta"; X-Polio >= 6.1.3). IPv6 so
//   conta como interno se for loopback; Nil (X-Polio antigo) conta como rede interna.
User Function XoOrigem(cCf, cRemoto)
    If ValType(cRemoto) != "C" .Or. Empty(cRemoto) .Or. Left(cRemoto, 6) == "[::1]:"
        cRemoto := "127.0.0.1:0"
    ElseIf Left(cRemoto, 1) == "["
        Return ""
    EndIf
    If ValType(cCf) == "C" .And. !Empty(cCf) .And. U_XoPeerPrivado(cRemoto)
        Return cCf + ":0"
    EndIf
Return cRemoto

// URL base do peer.
User Function XoUrl(cPeer)
    If Left(cPeer, 8) == "https://"
        Return cPeer
    EndIf
Return "http://" + cPeer

// Texto de fora so passa se usar apenas 0-9 A-Z a-z + / = : ; | ~
// Tira cada caractere permitido; se sobrar algo, havia outro. Olhar um a um custava 5 s por MB.
User Function XoCharsetOk(cTexto)
    Local cPode := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/=:;|~"
    Local nI := Nil
    If ValType(cTexto) != "C" .Or. Len(cTexto) == 0 .Or. Len(cTexto) > 2000000
        Return .F.
    EndIf
    For nI := 1 To Len(cPode)
        cTexto := StrTran(cTexto, SubStr(cPode, nI, 1), "")
        If Len(cTexto) == 0
            Return .T.
        EndIf
    Next
Return .F.

// "" ou erro de uma tx avulsa, antes de le-la: toda entrada valida traz chave e assinatura (mais de
// 7 mil bytes), e ler 14 mil entradas falsas custava 14 s ao no. Regra do no, nao do consenso.
User Function XoTxCabe(cTexto)
    Local cEnt := Left(cTexto, At("|", cTexto + "|") - 1)
    Local nEnt := Len(cEnt) - Len(StrTran(cEnt, ";", "")) + 1
    Local nSai := Len(cTexto) - Len(StrTran(cTexto, ";", "")) - nEnt + 2
    If nEnt * (XO_TAM_CHAVE + XO_TAM_ASS) > Len(cEnt)
        Return "formato"
    EndIf
    If nSai > XO_MAX_SAIDAS
        Return "tamanho"
    EndIf
Return ""

User Function XoTxTexto(aTx)
    Local cEnt := "", nI := Nil
    For nI := 1 To Len(aTx[TX_ENT])
        cEnt += IfSep(nI, ";") + aTx[TX_ENT][nI][E_TXID] + ":" + Num(aTx[TX_ENT][nI][E_IDX]) + ":" + ;
            aTx[TX_ENT][nI][E_CHAVE] + ":" + aTx[TX_ENT][nI][E_ASS]
    Next
Return cEnt + "|" + Saidas(aTx) + "|" + Num(aTx[TX_ALT])

// Id: hash da tx sem chaves publicas nem assinaturas. Fora da teste-1 (e da local) o id
// leva o nome da rede: a mesma chave minerando na mesma altura gera coinbases iguais nas
// duas redes, e sem isso uma tx assinada na teste-1 valeria tambem na comunidade (replay).
// cRede e opcional (padrao: a rede de XOTVS_REDE).
User Function XoTxId(aTx, cRede)
    Local cRef := "", cPre := "tx|", aRede := Nil, nI := Nil
    If ValType(cRede) != "C"
        aRede := U_XoRede()
        cRede := ""
        If aRede != Nil
            cRede := aRede[1]
        EndIf
    EndIf
    If !Empty(cRede) .And. cRede != "teste-1" .And. Left(cRede, 6) != "local-"
        cPre := "tx|" + cRede + "|"
    EndIf
    For nI := 1 To Len(aTx[TX_ENT])
        cRef += IfSep(nI, ";") + aTx[TX_ENT][nI][E_TXID] + ":" + Num(aTx[TX_ENT][nI][E_IDX])
    Next
Return SHA256(cPre + cRef + "|" + Saidas(aTx) + "|" + Num(aTx[TX_ALT]))

User Function XoTxDeTexto(cTexto)
    Local aP := StrTokArr2(cTexto, "|", .T.)
    Local aEnt := {}, aSai := {}, aIt := Nil, aSub := Nil, nI := Nil
    If Len(aP) != 3 .Or. !EhNum(aP[3])
        Return Nil
    EndIf
    If !Empty(aP[1])
        aIt := StrTokArr2(aP[1], ";", .T.)
        For nI := 1 To Len(aIt)
            aSub := StrTokArr2(aIt[nI], ":", .T.)
            If Len(aSub) != 4 .Or. !EhHex64(aSub[1]) .Or. !EhNum(aSub[2])
                Return Nil
            EndIf
            aAdd(aEnt, { aSub[1], Val(aSub[2]), aSub[3], aSub[4] })
        Next
    EndIf
    If !Empty(aP[2])
        aIt := StrTokArr2(aP[2], ";", .T.)
        For nI := 1 To Len(aIt)
            aSub := StrTokArr2(aIt[nI], ":", .T.)
            If Len(aSub) != 2 .Or. !EhNum(aSub[1]) .Or. !EhHex64(aSub[2])
                Return Nil
            EndIf
            aAdd(aSai, { Val(aSub[1]), aSub[2] })
        Next
    EndIf
Return { aEnt, aSai, Val(aP[3]) }

User Function XoCabecalho(aB)
Return Num(aB[B_ALT]) + "|" + aB[B_ANT] + "|" + aB[B_TS] + "|" + Num(aB[B_DIF]) + "|" + aB[B_RAIZ] + "|" + Num(aB[B_NONCE])

User Function XoBlocoTexto(aB)
    Local cTexto := U_XoCabecalho(aB), nI := Nil
    For nI := 1 To Len(aB[B_TXS])
        cTexto += "~" + U_XoTxTexto(aB[B_TXS][nI])
    Next
Return cTexto

User Function XoBlocoDeTexto(cTexto)
    Local aP := StrTokArr2(cTexto, "~", .T.)
    Local aC := StrTokArr2(aP[1], "|", .T.)
    Local aTxs := {}, aTx := Nil, nI := Nil
    If Len(aC) != 6 .Or. !EhNum(aC[1]) .Or. !EhHex64(aC[2]) .Or. !EhNum(aC[3]) .Or. Len(aC[3]) != 14 ;
            .Or. !EhNum(aC[4]) .Or. !EhHex64(aC[5]) .Or. !EhNum(aC[6])
        Return Nil
    EndIf
    For nI := 2 To Len(aP)
        aTx := U_XoTxDeTexto(aP[nI])
        If aTx == Nil
            Return Nil
        EndIf
        aAdd(aTxs, aTx)
    Next
Return { Val(aC[1]), aC[2], aC[3], Val(aC[4]), aC[5], Val(aC[6]), aTxs }

User Function XoBlocoHash(aB)
Return SHA256(U_XoCabecalho(aB))

// Raiz sobre o texto COMPLETO de cada tx (com chaves e assinaturas): trocar a
// assinatura de uma tx muda o hash do bloco.
User Function XoRaizTx(aTxs)
    Local cHs := "", nI := Nil
    For nI := 1 To Len(aTxs)
        cHs += IfSep(nI, ";") + SHA256(U_XoTxTexto(aTxs[nI]))
    Next
Return SHA256(cHs)

// Timestamp (UTC) para um bloco novo sobre aAnterior: o relogio, mas nunca antes do
// anterior (senao um bloco com horario adiantado, ou um relogio atrasado, trava a mineracao).
User Function XoTimestamp(aAnterior)
    Local cAgora := U_XoAgoraUTC()
    If Val(aAnterior[B_TS]) > Val(cAgora)
        Return aAnterior[B_TS]
    EndIf
Return cAgora

// O hash comeca com nBits bits zero.
User Function XoEsforcoOk(cHash, nBits)
    Local nZ := Int(nBits / 4)
    Local nR := nBits - nZ * 4
    // nBits pode vir de fora: 10^15 aqui pediria 250 TB de zeros e derrubaria o no.
    // Hash que nao e hash (At devolveria 0) tambem nao vale; o no so passa hash que ele mesmo calculou.
    If nBits < 0 .Or. nBits > 256 .Or. !EhHex64(cHash)
        Return .F.
    EndIf
    If Left(cHash, nZ) != Replicate("0", nZ)
        Return .F.
    EndIf
    If nR == 0
        Return .T.
    EndIf
Return At(SubStr(cHash, nZ + 1, 1), "0123456789abcdef") <= 16 / (2 ^ nR)

User Function XoEndereco(cChavePub)
Return SHA256(XO_ALGORITMO + "|" + cChavePub)

// Endereco de quem gasta uma entrada: o da chave ou, se ela traz uma condicao, o da condicao.
User Function XoDono(cChave)
    If Left(cChave, 3) == XO_COND_PREFIXO
        Return SHA256("condicao|" + cChave)
    EndIf
Return U_XoEndereco(cChave)

// .T. se um bloco na altura nAltura pode gastar por condicao.
User Function XoCondAtiva(nAltura)
    Local nDesde := U_XoRede()[7]
Return ValType(nAltura) == "N" .And. nDesde > 0 .And. nAltura >= nDesde

// "C1=" + alternativas separadas por "/", cada uma "M=altura=segredo=end1=end2...": M assinaturas
// dentre os enderecos, a partir da altura (0 = ja), revelando o segredo cujo SHA-256 e "segredo"
// ("0" = nenhum). Enderecos em ordem crescente: assim nenhum se repete. Devolve as alternativas ou Nil.
User Function XoCondLe(cCond)
    Local aAlts := {}
    Local aIt := Nil
    Local aP := Nil
    Local aEnds := Nil
    Local nI := Nil
    Local nJ := Nil
    If ValType(cCond) != "C" .Or. Left(cCond, 3) != XO_COND_PREFIXO .Or. Len(cCond) > XO_COND_ALTS * (XO_COND_CHAVES * 65 + 100)
        Return Nil
    EndIf
    aIt := StrTokArr2(SubStr(cCond, 4), "/", .T.)
    If Len(aIt) < 1 .Or. Len(aIt) > XO_COND_ALTS
        Return Nil
    EndIf
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], "=", .T.)
        If Len(aP) < 4 .Or. Len(aP) > XO_COND_CHAVES + 3 .Or. !EhNum(aP[1]) .Or. !EhNum(aP[2]) .Or. (!(aP[3] == "0") .And. !EhHex64(aP[3]))
            Return Nil
        EndIf
        aEnds := {}
        For nJ := 4 To Len(aP)
            If !EhHex64(aP[nJ]) .Or. (nJ > 4 .And. aP[nJ] <= aP[nJ - 1])
                Return Nil
            EndIf
            aAdd(aEnds, aP[nJ])
        Next
        If Val(aP[1]) < 1 .Or. Val(aP[1]) > Len(aEnds)
            Return Nil
        EndIf
        aAdd(aAlts, { Val(aP[1]), Val(aP[2]), aP[3], aEnds })
    Next
Return aAlts

// O que se assina ao gastar uma condicao: a tx, o endereco da condicao e a alternativa. Assinar so o id deixava
// a assinatura dada num contrato valer num pagamento comum da mesma chave, se o no mentisse sobre de quem e a moeda.
User Function XoCondMsg(cId, cCond, cAlt)
Return SHA256("cond|" + cId + "|" + U_XoDono(cCond) + "|" + cAlt)

// Confere a prova de uma condicao para a tx cId num bloco de altura nAltura. Prova: "N=segredo=" e M
// pares chave publica + assinatura colados (tamanho fixo), na ordem dos enderecos. N e a alternativa
// usada; segredo tem 64 hex, ou "0" se ela nao pede. "" ou codigo de erro.
User Function XoCondErro(cCond, cProva, cId, nAltura)
    Local aAlts := U_XoCondLe(cCond)
    Local aP := StrTokArr2(Left(cProva, 70), "=", .T.)
    Local aAlt := Nil
    Local cPares := ""
    Local cChave := ""
    Local nPos := 0
    Local nI := Nil
    If aAlts == Nil .Or. Len(aP) < 3 .Or. Len(aP[1]) != 1 .Or. !EhNum(aP[1]) .Or. Val(aP[1]) < 1 .Or. Val(aP[1]) > Len(aAlts)
        Return "condicao"
    EndIf
    aAlt := aAlts[Val(aP[1])]
    cPares := SubStr(cProva, Len(aP[1]) + Len(aP[2]) + 3)
    If Len(cPares) != aAlt[C_M] * (XO_TAM_CHAVE + XO_TAM_ASS)
        Return "condicao"
    EndIf
    If nAltura < aAlt[C_ALT]
        Return "cedo"
    EndIf
    If aAlt[C_SEG] == "0"
        If !(aP[2] == "0")
            Return "segredo"
        EndIf
    ElseIf !EhHex64(aP[2]) .Or. !(SHA256(aP[2]) == aAlt[C_SEG])
        Return "segredo"
    EndIf
    cId := U_XoCondMsg(cId, cCond, aP[1])
    For nI := 0 To aAlt[C_M] - 1
        cChave := SubStr(cPares, nI * (XO_TAM_CHAVE + XO_TAM_ASS) + 1, XO_TAM_CHAVE)
        // So anda para a frente na lista: a mesma chave nao conta duas vezes.
        nPos := Max(nPos, 0) + 1
        While nPos <= Len(aAlt[C_ENDS]) .And. !(aAlt[C_ENDS][nPos] == U_XoEndereco(cChave))
            nPos++
        EndDo
        If nPos > Len(aAlt[C_ENDS])
            Return "endereco"
        EndIf
        If !AssinaturaOk(cChave, cId, SubStr(cPares, nI * (XO_TAM_CHAVE + XO_TAM_ASS) + XO_TAM_CHAVE + 1, XO_TAM_ASS))
            Return "assinatura"
        EndIf
    Next
Return ""

// Chave publica (base64) de ~/.advpp/keys/<nome>.public.json; "" se nao existir.
User Function XoChavePub(cNome)
    Local oJ := JsonObject():New()
    Local cArq := MemoRead(GetEnv("HOME") + "/.advpp/keys/" + cNome + ".public.json")
    If Empty(cArq)
        Return ""
    EndIf
    oJ:FromJson(cArq)
    If ValType(oJ["public_key"]) != "C"
        Return ""
    EndIf
Return oJ["public_key"]

// Devolve uma tx NOVA com todas as entradas assinadas pela chave cNome (uma carteira
// por tx). Nao altera aTx. cRede (opcional, ver XoTxId): a carteira passa a rede do no.
User Function XoAssina(aTx, cNome, cRede)
    Local cPub := U_XoChavePub(cNome)
    Local cAss := PQCSign(cNome, U_XoTxId(aTx, cRede))
    Local aEnt := {}
    Local aSai := {}
    Local nI := Nil
    For nI := 1 To Len(aTx[TX_ENT])
        aAdd(aEnt, { aTx[TX_ENT][nI][E_TXID], aTx[TX_ENT][nI][E_IDX], cPub, cAss })
    Next
    For nI := 1 To Len(aTx[TX_SAI])
        aAdd(aSai, { aTx[TX_SAI][nI][S_VALOR], aTx[TX_SAI][nI][S_END] })
    Next
Return { aEnt, aSai, aTx[TX_ALT] }

User Function XoCoinbase(nAltura, cEndereco, nTaxas)
    // Sem Default: no X-Polio 6.8.0 ele troca ate o valor informado.
    If nTaxas == Nil
        nTaxas := 0
    EndIf
Return { {}, { { U_XoRecompensa(nAltura) + nTaxas, cEndereco } }, nAltura }

User Function XoGenese()
Return U_XoRede()[5]

// Testa nLote nonces a partir de nNonceIni; devolve o nonce valido ou -1.
User Function XoMinera(aB, nNonceIni, nLote)
    Local cBase := Num(aB[B_ALT]) + "|" + aB[B_ANT] + "|" + aB[B_TS] + "|" + Num(aB[B_DIF]) + "|" + aB[B_RAIZ] + "|"
    Local nZ := Int(aB[B_DIF] / 4)
    Local cZeros := Replicate("0", nZ)
    Local cHash := ""
    Local nN := Nil
    For nN := nNonceIni To nNonceIni + nLote - 1
        cHash := SHA256(cBase + Num(nN))
        If Left(cHash, nZ) == cZeros .And. U_XoEsforcoOk(cHash, aB[B_DIF])
            Return nN
        EndIf
    Next
Return -1

// Valida tx comum (nao coinbase) para um bloco na altura nAltura (sem ela, condicoes nao valem).
// bBuscaUtxo(cTxid, nIndice) -> { nValor, cEndereco } | Nil
// aTaxa (opcional) recebe a taxa da tx valida.
User Function XoValidaTx(aTx, bBuscaUtxo, nAltura, aTaxa)
    Local aRefs := {}, nEnt := 0, nSai := 0, aU := Nil, cRef := Nil, cId := Nil, cErro := "", cDono := "", lCond := U_XoCondAtiva(nAltura), nI := Nil
    If Len(aTx[TX_ENT]) == 0
        Return "coinbase"
    EndIf
    If Len(aTx[TX_SAI]) == 0
        Return "vazia"
    EndIf
    For nI := 1 To Len(aTx[TX_SAI])
        If aTx[TX_SAI][nI][S_VALOR] <= 0
            Return "valor"
        EndIf
        nSai += aTx[TX_SAI][nI][S_VALOR]
    Next
    // Primeiro o que e barato; assinatura (1 ms cada) so de quem passou no resto.
    For nI := 1 To Len(aTx[TX_ENT])
        cRef := aTx[TX_ENT][nI][E_TXID] + ":" + Num(aTx[TX_ENT][nI][E_IDX])
        If aScan(aRefs, cRef) > 0
            Return "duplo"
        EndIf
        aAdd(aRefs, cRef)
        aU := Eval(bBuscaUtxo, aTx[TX_ENT][nI][E_TXID], aTx[TX_ENT][nI][E_IDX])
        If aU == Nil
            Return "utxo"
        EndIf
        If lCond .And. Left(aTx[TX_ENT][nI][E_CHAVE], 3) == XO_COND_PREFIXO
            cDono := U_XoDono(aTx[TX_ENT][nI][E_CHAVE])
        Else
            cDono := U_XoEndereco(aTx[TX_ENT][nI][E_CHAVE])
        EndIf
        If !(cDono == aU[S_END])
            Return "endereco"
        EndIf
        nEnt += aU[S_VALOR]
    Next
    If nEnt < nSai .Or. (nEnt > nSai .And. !lCond)
        Return "soma"
    EndIf
    If nEnt - nSai > XO_TAXA_MAX
        Return "taxa"
    EndIf
    cId := U_XoTxId(aTx)
    For nI := 1 To Len(aTx[TX_ENT])
        // Mesma chave e mesma assinatura da entrada anterior: ja conferidas (o id e um so).
        If nI > 1 .And. aTx[TX_ENT][nI][E_ASS] == aTx[TX_ENT][nI - 1][E_ASS] .And. aTx[TX_ENT][nI][E_CHAVE] == aTx[TX_ENT][nI - 1][E_CHAVE]
            Loop
        EndIf
        If lCond .And. Left(aTx[TX_ENT][nI][E_CHAVE], 3) == XO_COND_PREFIXO
            cErro := U_XoCondErro(aTx[TX_ENT][nI][E_CHAVE], aTx[TX_ENT][nI][E_ASS], cId, nAltura)
            If !Empty(cErro)
                Return cErro
            EndIf
        ElseIf !AssinaturaOk(aTx[TX_ENT][nI][E_CHAVE], cId, aTx[TX_ENT][nI][E_ASS])
            Return "assinatura"
        EndIf
    Next
    If aTaxa != Nil
        aAdd(aTaxa, nEnt - nSai)
    EndIf
Return ""

Static Function AssinaturaOk(cChave, cId, cAss)
Return PQCVerify('{"algorithm":"' + XO_ALGORITMO + '","public_key":"' + cChave + '"}', cId, cAss)

// AAAAMMDDHHMMSS (so digitos) de uma data e hora que existem.
Static Function DataOk(cTs)
    Local nA := Val(Left(cTs, 4))
    Local nM := Val(SubStr(cTs, 5, 2))
    Local nD := Val(SubStr(cTs, 7, 2))
    Local nDias := 31
    If nM == 4 .Or. nM == 6 .Or. nM == 9 .Or. nM == 11
        nDias := 30
    ElseIf nM == 2
        nDias := 28
        If Mod(nA, 4) == 0 .And. (Mod(nA, 100) != 0 .Or. Mod(nA, 400) == 0)
            nDias := 29
        EndIf
    EndIf
Return nM >= 1 .And. nM <= 12 .And. nD >= 1 .And. nD <= nDias .And. Val(SubStr(cTs, 9, 2)) < 24 .And. ;
    Val(SubStr(cTs, 11, 2)) < 60 .And. Val(SubStr(cTs, 13, 2)) < 60

// Regras de bloco que nao dependem do UTXO.
User Function XoValidaCabeca(aB, aAnterior, nBits)
    If aB[B_ALT] != aAnterior[B_ALT] + 1 .Or. aB[B_ANT] != U_XoBlocoHash(aAnterior)
        Return "altura"
    EndIf
    // Data que nao existe (mes 15) seria maior que qualquer data do ano e ainda assim "passada": travaria
    // o horario de todos os blocos seguintes e, com ele, o reajuste da dificuldade.
    If !DataOk(aB[B_TS]) .Or. Val(aB[B_TS]) < Val(aAnterior[B_TS])
        Return "timestamp"
    EndIf
    If aB[B_DIF] != nBits
        Return "dificuldade"
    EndIf
    If !U_XoEsforcoOk(U_XoBlocoHash(aB), aB[B_DIF])
        Return "esforco"
    EndIf
    If Len(aB[B_TXS]) > XO_MAX_TXS + 1
        Return "tamanho"
    EndIf
    If aB[B_RAIZ] != U_XoRaizTx(aB[B_TXS])
        Return "raiz"
    EndIf
Return ""

// Valida bloco sobre aAnterior; bBuscaUtxo enxerga o UTXO ate aAnterior; nBits e a
// dificuldade exigida nesta altura (U_XoBitsPara, em cadeia.prw).
User Function XoValidaBloco(aB, aAnterior, bBuscaUtxo, nBits)
    Local aTaxa := {}, nTaxas := 0
    Local aTxs := aB[B_TXS], aCb := Nil, aGastos := {}, cRef := Nil, cErro := Nil, nI := Nil, nJ := Nil
    cErro := U_XoValidaCabeca(aB, aAnterior, nBits)
    If !Empty(cErro)
        Return cErro
    EndIf
    If Len(aTxs) == 0
        Return "coinbase"
    EndIf
    aCb := aTxs[1]
    If Len(aCb[TX_ENT]) != 0 .Or. Len(aCb[TX_SAI]) != 1 .Or. aCb[TX_ALT] != aB[B_ALT]
        Return "coinbase"
    EndIf
    For nI := 2 To Len(aTxs)
        For nJ := 1 To Len(aTxs[nI][TX_ENT])
            cRef := aTxs[nI][TX_ENT][nJ][E_TXID] + ":" + Num(aTxs[nI][TX_ENT][nJ][E_IDX])
            If aScan(aGastos, cRef) > 0
                Return "duplo"
            EndIf
            aAdd(aGastos, cRef)
        Next
        // ponytail: saida criada no mesmo bloco nao pode ser gasta nele (vira "utxo")
        cErro := U_XoValidaTx(aTxs[nI], bBuscaUtxo, aB[B_ALT], aTaxa)
        If !Empty(cErro)
            Return cErro
        EndIf
        nTaxas += aTaxa[Len(aTaxa)]
    Next
    // Exata, nem a mais nem a menos: o UTXO soma sempre o emitido.
    If aCb[TX_SAI][1][S_VALOR] != U_XoRecompensa(aB[B_ALT]) + nTaxas
        Return "coinbase"
    EndIf
Return ""

Static Function Saidas(aTx)
    Local cSai := "", nI := Nil
    For nI := 1 To Len(aTx[TX_SAI])
        cSai += IfSep(nI, ";") + Num(aTx[TX_SAI][nI][S_VALOR]) + ":" + aTx[TX_SAI][nI][S_END]
    Next
Return cSai

Static Function IfSep(nI, cSep)
    If nI > 1
        Return cSep
    EndIf
Return ""

// Inteiro sem casas decimais.
Static Function Num(nVal)
Return AllTrim(Str(nVal, 20, 0))

// So digitos, 1 a 15 (inteiro exato em float64).
Static Function EhNum(c)
    Local nI := Nil, nC := Nil
    If Len(c) == 0 .Or. Len(c) > 15
        Return .F.
    EndIf
    For nI := 1 To Len(c)
        nC := Asc(SubStr(c, nI, 1))
        If nC < 48 .Or. nC > 57
            Return .F.
        EndIf
    Next
Return .T.

Static Function EhHex64(c)
    Local nI := Nil, nC := Nil
    If Len(c) != 64
        Return .F.
    EndIf
    For nI := 1 To 64
        nC := Asc(SubStr(c, nI, 1))
        If !((nC >= 48 .And. nC <= 57) .Or. (nC >= 97 .And. nC <= 102))
            Return .F.
        EndIf
    Next
Return .T.

// Selo: "altura|hash|chave|assinatura", assinado pela chave da rede. Devolve { nAltura, cHash } ou Nil.
User Function XoSeloLe(cTexto)
    Local aP := Nil
    If ValType(cTexto) != "C" .Or. Empty(U_XoRede()[8]) .Or. Len(cTexto) > XO_TAM_CHAVE + XO_TAM_ASS + 100
        Return Nil
    EndIf
    aP := StrTokArr2(cTexto, "|", .T.)
    If Len(aP) != 4 .Or. !EhNum(aP[1]) .Or. !EhHex64(aP[2]) .Or. !(U_XoEndereco(aP[3]) == U_XoRede()[8]) .Or. ;
            !AssinaturaOk(aP[3], SeloId(Val(aP[1]), aP[2]), aP[4])
        Return Nil
    EndIf
Return { Val(aP[1]), aP[2] }

User Function XoSeloFaz(nAltura, cHash, cNome)
Return Num(nAltura) + "|" + cHash + "|" + U_XoChavePub(cNome) + "|" + PQCSign(cNome, SeloId(nAltura, cHash))

// "selo|" separa do id de transacao: uma assinatura nunca serve no lugar da outra.
Static Function SeloId(nAltura, cHash)
Return SHA256("selo|" + U_XoRede()[1] + "|" + Num(nAltura) + "|" + cHash)
