// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - no da rede. Rotas REST so leem o banco ou enfileiram; um unico job
// (U_XoJob) aplica a fila, propaga, mantem os peers, sincroniza e minera.
// Uso: XOTVS_CONFIG=no.json advplc run xotvs.prw --db-path no.db
#include "tokens.prw"
#include "indice.prw"

#define XO_VERSAO    "2.2.1"
#define XO_MAX_PEERS 64
#define XO_MAX_FILA  2000
#define XO_MAX_FILA_BYTES 67108864   // 64 MiB: 2000 itens de 2 MB lotariam o disco
#define XO_MAX_CAND  1000000  // bytes de txs no bloco candidato; o protocolo recusa texto acima de 2 MB
#define XO_CANDIDATO 5       // segundos ate remontar o candidato (relogio e txs novas)
#define XO_LOTE_DADO 16000000 // teto de bytes de uma resposta de /blocos
#define XO_LOTE_PEDE 4000000  // bytes que este no pede por vez ao baixar
#define XO_CICLO     60      // segundos entre manutencoes; XOTVS_CICLO muda (testes)
#define XO_FALHAS    30
#define XO_LIMITE    100     // escritas por IP publico a cada 10 s
#define XO_SONDAS    8       // peers novos sondados por minuto (cada sonda e um job a parte)

User Function Xotvs()
    Local cCfg := GetEnv("XOTVS_CONFIG")
    Local oCfg := LeConfig(cCfg)
    Local cEu := ""
    Local nI := Nil
    If oCfg == Nil
        UserException("XOTVS_CONFIG ausente ou invalido: " + cCfg)
    EndIf
    If !Empty(U_XoBancoInicia())
        UserException("XOTVS_REDE desconhecida ou banco criado para outra rede; use outro --db-path")
    EndIf
    If oCfg["tokens"] == .T.
        U_XoTokInicia()
    EndIf
    TCSqlExec("DELETE FROM config WHERE chave = 'indice'")
    If oCfg["indice"] == .T.
        If U_XoIdxInicia()
            TCSqlExec("INSERT INTO config (chave, valor) VALUES ('indice', '1')")
        Else
            ConOut("indice desligado nesta execucao: derrubou o no " + cValToChar(XO_IDX_QUEDAS) + " vezes seguidas")
        EndIf
    EndIf
    cEu := oCfg["eu"]
    For nI := 1 To Len(oCfg["peers"])
        If U_XoPeerOk(oCfg["peers"][nI]) .And. oCfg["peers"][nI] != cEu
            TCSqlExec("INSERT OR IGNORE INTO peers (endereco) VALUES ('" + oCfg["peers"][nI] + "')")
        EndIf
    Next
    If Empty(cEu)
        cEu := "(sem endereco publico)"
    EndIf
    ConOut("charcutaria XOTVS: no " + cEu + ", rede " + U_XoRede()[1] + ", altura " + cValToChar(U_XoTopo()[1]))
    // O servidor vai para um job e o trabalho fica aqui: erro no fluxo principal encerra o processo e
    // o systemd religa. Ao contrario, um erro no job deixava o no de pe, respondendo, sem minerar.
    PutGlbValue("XO_REST", "")
    StartJob("U_XoServe", "", .F., cCfg)
    If !NoAr(oCfg)
        UserException("servidor REST nao subiu na porta " + cValToChar(oCfg["porta"]))
    EndIf
    U_XoJob(cCfg)
Return

// .T. quando /status responde e quem respondeu foi este processo (a porta pode estar ocupada, ate por
// outro no: o erro de escuta fica no job do servidor e nao chega aqui).
Static Function NoAr(oCfg)
    Local cHost := "127.0.0.1"
    Local nI := Nil
    If ValType(oCfg["escutar"]) == "C" .And. !Empty(oCfg["escutar"])
        cHost := oCfg["escutar"]
    EndIf
    FWHttpTimeout(2)
    For nI := 1 To 15
        FWHttpGet("http://" + cHost + ":" + cValToChar(oCfg["porta"]) + "/status")
        If GetGlbValue("XO_REST") == "ok"
            Return .T.
        EndIf
        Sleep(200)
    Next
Return .F.

User Function XoServe(cCfg)
    Local oCfg := LeConfig(cCfg)
    Local oRest := WSRestServer():New("xotvs", XO_VERSAO)
    // "escutar" (opcional): interface de escuta, ex. "127.0.0.1" no no caseiro instalado; sem ele, todas.
    If ValType(oCfg["escutar"]) == "C" .And. !Empty(oCfg["escutar"])
        oRest:Serve(oCfg["escutar"] + ":" + cValToChar(oCfg["porta"]))
    Else
        oRest:Serve(oCfg["porta"])
    EndIf
Return

// ---------------------------------------------------------------- rotas

// Explorador e pagina da rede (explorador.html, na pasta do no).
@Get("/")
User Function XoRInicio(oParam)
Return { "__RAW_HTTP__", "text/html; charset=utf-8", MemoRead("explorador.html") }

@Get("/status")
User Function XoRStatus(oParam)
    Local aTopo := U_XoTopo()
    Local aB := U_XoCabecaTopo()
    Local jRet := JsonObject():New()
    PutGlbValue("XO_REST", "ok")
    jRet["rede"] := U_XoRede()[1]
    jRet["versao"] := XO_VERSAO
    jRet["altura"] := aTopo[1]
    jRet["hash"] := aTopo[2]
    jRet["esforco"] := aTopo[3]
    jRet["bits"] := aB[B_DIF]
    jRet["proximos_bits"] := U_XoBitsPara(aB)
    jRet["recompensa"] := U_XoRecompensa(aTopo[1] + 1)
    jRet["peers"] := Conta("peers")
    jRet["mempool"] := Conta("mempool")
    jRet["fila"] := Conta("fila")
Return Aberta(jRet)

@Get("/blocos")
User Function XoRBlocos(oParam)
    Local jRet := JsonObject():New()
    Local cDesde := oParam["DESDE"]
    Local cBytes := oParam["BYTES"]
    Local nDesde := 0
    Local nBytes := XO_LOTE_DADO
    If ValType(cDesde) == "C" .And. U_XoCharsetOk(cDesde)
        nDesde := Max(0, Min(Val(cDesde), 999999999))
    EndIf
    If ValType(cBytes) == "C" .And. Len(cBytes) < 9 .And. U_XoCharsetOk(cBytes)
        nBytes := Min(nBytes, Max(1, Val(cBytes)))
    EndIf
    jRet["blocos"] := U_XoBlocosTexto(nDesde, 50, nBytes)
Return Aberta(jRet)

@Get("/bloco/{altura}")
User Function XoRBlocoAltura(oParam)
    Local jRet := JsonObject():New()
    Local cAlt := oParam["ALTURA"]
    Local aB := Nil
    If ValType(cAlt) == "C" .And. U_XoCharsetOk(cAlt)
        aB := U_XoBlocoNaAltura(Val(cAlt))
    EndIf
    If aB == Nil
        jRet["erro"] := "altura"
        Return Aberta(jRet)
    EndIf
    jRet["altura"] := aB[B_ALT]
    jRet["hash"] := U_XoBlocoHash(aB)
    jRet["bloco"] := U_XoBlocoTexto(aB)
Return Aberta(jRet)

@Post("/bloco")
User Function XoRBloco(oParam)
    If Limitado(IpPublico())
        Return Recusa("limite")
    EndIf
Return Enfileira("bloco", oParam["BLOCO"], oParam["ORIGEM"])

@Post("/tx")
User Function XoRTx(oParam)
    If Limitado(IpPublico())
        Return Recusa("limite")
    EndIf
Return Enfileira("tx", oParam["TX"], oParam["ORIGEM"])

// Com "ocultar_privados": true no config, a lista nao revela enderecos de rede interna
// (no publico com nos internos atras dele).
@Get("/peers")
User Function XoRPeers(oParam)
    Local jRet := JsonObject():New()
    Local oCfg := LeConfig(GetEnv("XOTVS_CONFIG"))
    Local aP := ListaPeers()
    Local aVer := {}
    Local nI := Nil
    For nI := 1 To Len(aP)
        If oCfg == Nil .Or. oCfg["ocultar_privados"] != .T. .Or. !U_XoPeerPrivado(aP[nI])
            aAdd(aVer, aP[nI])
        EndIf
    Next
    jRet["peers"] := Junta(aVer)
Return Aberta(jRet)

// O peer anunciado entra na fila; o job confere se responde e e da mesma rede.
@Post("/peers")
User Function XoRNovoPeer(oParam)
    Local jRet := JsonObject():New()
    If Limitado(IpPublico())
        Return Recusa("limite")
    EndIf
    If !U_XoPeerOk(oParam["PEER"]) .Or. !U_XoAprende(Origem(oParam), oParam["PEER"])
        jRet["ok"] := .F.
        jRet["erro"] := "peer"
        Return jRet
    EndIf
Return Enfileira("peer", oParam["PEER"], "")

@Get("/utxos/{endereco}")
User Function XoRUtxos(oParam)
    Local jRet := JsonObject():New()
    jRet["utxos"] := U_XoUtxosTexto(oParam["ENDERECO"])
Return Aberta(jRet)

// Torneira: com "torneira": {"chave", "valor", "por_dia"} no config, o no paga "valor"
// fatias da chave "chave" (senha em <CHAVE>_PQ_PASS) a quem pedir: um pedido por endereco
// e por IP publico por dia (UTC), no maximo "por_dia" pedidos no dia. O pagamento sai pelo
// job, um de cada vez, sem reusar saida ja gasta na mempool.
@Get("/torneira")
User Function XoRTorneira(oParam)
    Local jRet := JsonObject():New()
    Local oT := Torneira()
    jRet["ativa"] := oT != Nil
    If oT != Nil
        jRet["valor"] := oT["valor"]
        jRet["por_dia"] := oT["por_dia"]
        jRet["endereco"] := oT["endereco"]
        jRet["saldo"] := SomaUtxos(U_XoUtxosDe(oT["endereco"]))
        jRet["hoje"] := PedidosHoje()
    EndIf
Return Aberta(jRet)

@Post("/torneira")
User Function XoRPedeTorneira(oParam)
    Local jRet := JsonObject():New()
    Local oT := Torneira()
    Local cEnd := oParam["ENDERECO"]
    Local cIp := IpPublico()
    Local cDia := Left(U_XoAgoraUTC(), 8)
    If oT == Nil
        Return Recusa("sem_torneira")
    EndIf
    If Limitado(cIp)
        Return Recusa("limite")
    EndIf
    // Comando de token no lugar do endereco seria assinado com a chave da torneira.
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd) .Or. U_XoTokEhDado(cEnd)
        Return Recusa("endereco")
    EndIf
    // ponytail: confere-e-grava sem trava; dois pedidos simultaneos do mesmo endereco podem
    // passar juntos (custa um pagamento a mais, nunca gasto duplo)
    If Len(TCSqlQuery("SELECT 1 AS X FROM torneira WHERE dia = '" + cDia + "' AND endereco = '" + cEnd + "'")) > 0
        Return Recusa("limite")
    EndIf
    // IPv6 conta pelo /64 (quem pede costuma ter o prefixo inteiro), como no limite de escrita.
    If EhIp(cIp)
        cIp := IpChave(cIp)
    EndIf
    If !Empty(cIp) .And. EhIp(cIp) .And. Len(TCSqlQuery("SELECT 1 AS X FROM torneira WHERE dia = '" + cDia + "' AND ip = '" + cIp + "'")) > 0
        Return Recusa("limite")
    EndIf
    If PedidosHoje() >= oT["por_dia"]
        Return Recusa("esgotada")
    EndIf
    jRet := Enfileira("torneira", cEnd, "")
    If jRet["ok"] != .T.
        Return jRet
    EndIf
    If !EhIp(cIp)
        cIp := ""
    EndIf
    TCSqlExec("INSERT INTO torneira (endereco, ip, dia) VALUES ('" + cEnd + "', '" + cIp + "', '" + cDia + "')")
    jRet["valor"] := oT["valor"]
Return jRet

// Tokens (TOKENS.md): so com "tokens": true no config. "indexado" e a altura ja lida.
@Get("/tokens/{id}")
User Function XoRToken(oParam)
    Local jRet := JsonObject():New()
    Local aT := Nil
    If !TokensLigados()
        Return Aberta(Recusa("sem_tokens"))
    EndIf
    aT := U_XoTokInfo(oParam["ID"])
    If aT == Nil
        Return Aberta(Recusa("token"))
    EndIf
    jRet["ok"] := .T.
    jRet["id"] := aT[1]
    jRet["simbolo"] := aT[2]
    jRet["casas"] := aT[3]
    jRet["emitido"] := Num(aT[4])
    jRet["queimado"] := Num(aT[5])
    jRet["emissor"] := aT[6]
    jRet["altura"] := aT[7]
    jRet["txid"] := aT[8]
    jRet["indexado"] := U_XoTokAltura()
Return Aberta(jRet)

@Get("/tokens/saldo/{endereco}")
User Function XoRTokenSaldo(oParam)
    Local jRet := JsonObject():New()
    Local cEnd := oParam["ENDERECO"]
    Local aS := Nil
    Local aT := {}
    Local nI := Nil
    If !TokensLigados()
        Return Aberta(Recusa("sem_tokens"))
    EndIf
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd)
        Return Aberta(Recusa("endereco"))
    EndIf
    aS := U_XoTokSaldosDe(cEnd)
    For nI := 1 To Len(aS)
        aAdd(aT, aS[nI][1] + ":" + aS[nI][2] + ":" + Num(aS[nI][3]) + ":" + Num(aS[nI][4]))
    Next
    jRet["ok"] := .T.
    jRet["tokens"] := Junta(aT)
    jRet["indexado"] := U_XoTokAltura()
Return Aberta(jRet)

// Indice (indice.prw): so com "indice": true no config. "indexado" e a altura ja lida.
@Get("/tx/{id}")
User Function XoRConsultaTx(oParam)
    Local jRet := JsonObject():New()
    Local cId := oParam["ID"]
    Local aI := Nil
    Local aM := Nil
    If !IndiceLigado()
        Return Aberta(Recusa("sem_indice"))
    EndIf
    If ValType(cId) != "C" .Or. !EhHex64(cId)
        Return Aberta(Recusa("tx"))
    EndIf
    aI := U_XoIdxTx(cId)
    If aI == Nil
        aM := TCSqlQuery("SELECT texto AS T FROM mempool WHERE id = '" + cId + "'")
        If Len(aM) == 0
            Return Aberta(Recusa("tx"))
        EndIf
        aI := TxPendente(U_XoTxDeTexto(aM[1]["T"]))
    EndIf
    jRet["ok"] := .T.
    jRet["id"] := cId
    jRet["estado"] := "pendente"
    jRet["confirmacoes"] := 0
    If aI[1] >= 0
        jRet["estado"] := "confirmada"
        jRet["altura"] := aI[1]
        jRet["horario"] := aI[3]
        jRet["confirmacoes"] := U_XoTopo()[1] - aI[1] + 1
    EndIf
    jRet["entradas"] := Junta(aI[4])
    jRet["saidas"] := Junta(aI[5])
    jRet["n_entradas"] := aI[6]
    jRet["n_saidas"] := aI[7]
    jRet["indexado"] := U_XoIdxAltura()
Return Aberta(jRet)

@Get("/historico/{endereco}")
User Function XoRHistorico(oParam)
    Local jRet := JsonObject():New()
    Local cAntes := oParam["ANTES"]
    Local aH := Nil
    If !IndiceLigado()
        Return Aberta(Recusa("sem_indice"))
    EndIf
    If cAntes == Nil
        cAntes := ""
    EndIf
    aH := U_XoIdxHistorico(oParam["ENDERECO"], cAntes)
    If aH == Nil
        Return Aberta(Recusa("endereco"))
    EndIf
    jRet["ok"] := .T.
    jRet["movimentos"] := Junta(aH[1])
    jRet["proximo"] := aH[2]
    jRet["indexado"] := U_XoIdxAltura()
Return Aberta(jRet)

// Emissao: todas as moedas emitidas circulam (nao ha reserva nem queima).
@Get("/supply")
User Function XoRSupply(oParam)
    Local nAlt := U_XoTopo()[1]
    Local jRet := JsonObject():New()
    jRet["altura"] := nAlt
    jRet["emitido_fatias"] := U_XoEmitido(nAlt)
    jRet["maximo_fatias"] := U_XoEmitido(XO_HALVING * XO_ERAS)
    jRet["circulante"] := U_XoXotvs(U_XoEmitido(nAlt))
    jRet["total"] := U_XoXotvs(U_XoEmitido(nAlt))
    jRet["maximo"] := U_XoXotvs(U_XoEmitido(XO_HALVING * XO_ERAS))
Return Aberta(jRet)

// Numero puro em XOTVS, como os agregadores pedem.
@Get("/supply/circulante")
User Function XoRCirculante(oParam)
Return { "__RAW_HTTP__", "text/plain; charset=utf-8", U_XoXotvs(U_XoEmitido(U_XoTopo()[1])) }

@Get("/supply/total")
User Function XoRTotal(oParam)
Return { "__RAW_HTTP__", "text/plain; charset=utf-8", U_XoXotvs(U_XoEmitido(U_XoTopo()[1])) }

@Get("/supply/maximo")
User Function XoRMaximo(oParam)
Return { "__RAW_HTTP__", "text/plain; charset=utf-8", U_XoXotvs(U_XoEmitido(XO_HALVING * XO_ERAS)) }

// ---------------------------------------------------------------- job

// Unico escritor do estado da cadeia.
User Function XoJob(cCfg)
    Local oCfg := LeConfig(cCfg)
    Local cEu := oCfg["eu"]
    Local lMinerar := oCfg["minerar"] == .T.
    Local cMinerador := oCfg["endereco_minerador"]
    Local aCand := Nil
    Local nNonce := 0
    Local nAchou := -1
    Local cTexto := ""
    Local nUltima := Seconds()
    Local nCand := 0
    Local nCiclo := Val(GetEnv("XOTVS_CICLO"))
    Local lTokens := oCfg["tokens"] == .T.
    Local lIndice := IndiceLigado()
    If nCiclo <= 0
        nCiclo := XO_CICLO
    EndIf
    FWHttpTimeout(10)
    Manutencao(cEu)
    While .T.
        If !ProcessaFila(cEu) .And. !lMinerar
            Sleep(200)
        EndIf
        If lTokens
            U_XoTokIndexa(50)
        EndIf
        If lIndice
            U_XoIdxIndexa(50)
        EndIf
        // Seconds() volta a zero a meia-noite: a diferenca absoluta tambem dispara ai.
        If Abs(Seconds() - nUltima) >= nCiclo
            Manutencao(cEu)
            nUltima := Seconds()
        EndIf
        If lMinerar
            // Remontar a cada lote reconferia ate 100 assinaturas para 10 mil tentativas de minerar.
            If aCand == Nil .Or. aCand[B_ANT] != U_XoTopo()[2] .Or. Abs(Seconds() - nCand) >= XO_CANDIDATO
                aCand := Candidato(cMinerador)
                nCand := Seconds()
            EndIf
            nAchou := U_XoMinera(aCand, nNonce, 10000)
            nNonce += 10000
            If nAchou >= 0
                aCand[B_NONCE] := nAchou
                cTexto := U_XoBlocoTexto(aCand)
                If U_XoAceitaBloco(cTexto) == "aceito"
                    ConOut("minerado bloco " + cValToChar(aCand[B_ALT]))
                    U_XoPropaga("bloco", cTexto, "", cEu)
                EndIf
            EndIf
        EndIf
    EndDo
Return

// Repassa a todos os peers menos cExceto, um job por envio: peer lento nao trava o no.
User Function XoPropaga(cTipo, cTexto, cExceto, cEu)
    Local aPeers := ListaPeers()
    Local nI := Nil
    For nI := 1 To Len(aPeers)
        If aPeers[nI] != cExceto
            StartJob("U_XoEnvia", "", .F., aPeers[nI], cTipo, cTexto, cEu)
        EndIf
    Next
Return

User Function XoEnvia(cPeer, cTipo, cTexto, cEu)
    FWHttpTimeout(10)
    FWHttpPost(U_XoUrl(cPeer) + "/" + cTipo, '{"' + cTipo + '":"' + cTexto + '","origem":"' + cEu + '"}', "application/json")
Return

// Repassa as txs aceitas ({ {cTexto, cOrigem}, ... }): um job por peer com o lote inteiro. Um job
// por tx passaria do limite de 1000 jobs do X-Polio com poucos peers lentos, e isso derruba o no.
Static Function PropagaTxs(aLote, cEu)
    Local aPeers := ListaPeers()
    Local nI := Nil
    For nI := 1 To Len(aPeers)
        StartJob("U_XoEnviaTxs", "", .F., aPeers[nI], aLote, cEu)
    Next
Return

// Peer que falha numa perde o resto do lote (recebe as txs por outro peer ou dentro do bloco).
User Function XoEnviaTxs(cPeer, aLote, cEu)
    Local nI := Nil
    FWHttpTimeout(5)
    For nI := 1 To Len(aLote)
        If aLote[nI][2] != cPeer .And. ;
                FWHttpPost(U_XoUrl(cPeer) + "/tx", '{"tx":"' + aLote[nI][1] + '","origem":"' + cEu + '"}', "application/json") != 200
            Return
        EndIf
    Next
Return

// Aplica ate 20 itens da fila. Devolve .T. se havia algo. O item so sai depois de aplicado: quem
// enviou ja ouviu "ok", e uma queda no meio o perderia. Item que ja derrubou o no duas vezes e
// descartado sem aplicar.
Static Function ProcessaFila(cEu)
    Local aR := TCSqlQuery("SELECT seq AS S, tipo AS T, texto AS X, origem AS O, tentou AS N FROM fila ORDER BY seq LIMIT 20")
    Local aLote := {}
    Local nI := Nil
    For nI := 1 To Len(aR)
        If Val(cValToChar(aR[nI]["N"])) < 2
            TCSqlExec("UPDATE fila SET tentou = tentou + 1 WHERE seq = " + cValToChar(aR[nI]["S"]))
            AplicaItem(aR[nI]["T"], aR[nI]["X"], aR[nI]["O"], aLote, cEu)
        EndIf
        TCSqlExec("DELETE FROM fila WHERE seq = " + cValToChar(aR[nI]["S"]))
    Next
    If Len(aLote) > 0
        PropagaTxs(aLote, cEu)
    EndIf
Return Len(aR) > 0

// Tx aceita entra em aLote; bloco aceito e repassado na hora.
Static Function AplicaItem(cTipo, cTexto, cOrigem, aLote, cEu)
    Local cRes := ""
    If cTipo == "peer"
        AdicionaPeer(cTexto, cEu)
        Return
    EndIf
    If cTipo == "torneira"
        PagaTorneira(cTexto, cEu)
        Return
    EndIf
    If cTipo == "tx"
        If U_XoAceitaTx(cTexto) == "aceito"
            aAdd(aLote, { cTexto, cOrigem })
        EndIf
        Return
    EndIf
    cRes := U_XoAceitaBloco(cTexto)
    If cRes == "aceito"
        U_XoPropaga("bloco", cTexto, cOrigem, cEu)
    ElseIf cRes == "orfao" .And. !Empty(cOrigem) .And. ;
            Len(TCSqlQuery("SELECT endereco FROM peers WHERE endereco = '" + cOrigem + "'")) > 0
        // So baixa de quem ja e peer: "origem" vem de fora e poderia apontar para um
        // endereco que nao responde (trava o job) ou para a rede interna.
        BaixaDe(cOrigem)
    EndIf
Return

// A cada ciclo: confere cada peer (esquece quem falha XO_FALHAS ciclos seguidos ou e de
// outra rede), anuncia o proprio endereco, aprende os peers deles e baixa a cadeia do
// que tiver mais esforco que a nossa.
Static Function Manutencao(cEu)
    Local aPeers := ListaPeers()
    Local nMelhor := U_XoTopo()[3]
    Local cMelhor := ""
    Local oJ := Nil
    Local aDeles := Nil
    Local aMem := Nil
    Local aLote := {}
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aPeers)
        oJ := StatusDe(aPeers[nI])
        If oJ == Nil
            TCSqlExec("UPDATE peers SET falhas = falhas + 1 WHERE endereco = '" + aPeers[nI] + "'")
            Loop
        EndIf
        TCSqlExec("UPDATE peers SET falhas = 0 WHERE endereco = '" + aPeers[nI] + "'")
        If !Empty(cEu)
            FWHttpPost(U_XoUrl(aPeers[nI]) + "/peers", '{"peer":"' + cEu + '"}', "application/json")
        EndIf
        If oJ["esforco"] > nMelhor
            nMelhor := oJ["esforco"]
            cMelhor := aPeers[nI]
        EndIf
        aDeles := PeersDe(aPeers[nI])
        For nJ := 1 To Len(aDeles)
            If U_XoAprende(aPeers[nI], aDeles[nJ])
                AdicionaPeer(aDeles[nJ], cEu)
            EndIf
        Next
    Next
    TCSqlExec("DELETE FROM peers WHERE falhas >= " + Num(XO_FALHAS))
    If !Empty(cMelhor)
        BaixaDe(cMelhor)
    EndIf
    // Repasse que falhou nao se repetia: num no que nao minera, a tx ficaria parada para sempre.
    // Quem ja tem responde sem repassar.
    aMem := TCSqlQuery("SELECT texto AS T FROM mempool ORDER BY RANDOM() LIMIT 20")
    For nI := 1 To Len(aMem)
        aAdd(aLote, { aMem[nI]["T"], "" })
    Next
    If Len(aLote) > 0
        PropagaTxs(aLote, cEu)
    EndIf
Return

// Status do peer se ele responde e e da mesma rede; senao Nil.
Static Function StatusDe(cPeer)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cPeer) + "/status") != 200
        Return Nil
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["rede"]) != "C" .Or. oJ["rede"] != U_XoRede()[1] .Or. ValType(oJ["esforco"]) != "N"
        Return Nil
    EndIf
Return oJ

Static Function PeersDe(cPeer)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cPeer) + "/peers") != 200
        Return {}
    EndIf
    oJ:FromJson(FWHttpBody())
    // Cada item passa por U_XoPeerOk em AdicionaPeer; aqui so o tamanho.
    If ValType(oJ["peers"]) != "C" .Or. Empty(oJ["peers"]) .Or. Len(oJ["peers"]) > 10000
        Return {}
    EndIf
Return StrTokArr2(oJ["peers"], ",", .T.)

// Sonda cPeer se for valido, novo, nao for o proprio no e houver vaga; ele entra se responder
// como no da mesma rede. A sonda roda em job a parte (endereco que nao responde nao trava o
// job principal), no maximo XO_SONDAS por minuto (anuncios em massa nao criam jobs sem fim).
Static Function AdicionaPeer(cPeer, cEu)
    If !U_XoPeerOk(cPeer) .Or. cPeer == cEu .Or. Conta("peers") >= XO_MAX_PEERS
        Return .F.
    EndIf
    If Len(TCSqlQuery("SELECT endereco FROM peers WHERE endereco = '" + cPeer + "'")) > 0
        Return .F.
    EndIf
    If !CotaSonda()
        Return .F.
    EndIf
    StartJob("U_XoSonda", "", .F., cPeer)
Return .T.

User Function XoSonda(cPeer)
    FWHttpTimeout(10)
    If Conta("peers") < XO_MAX_PEERS .And. StatusDe(cPeer) != Nil
        TCSqlExec("INSERT OR IGNORE INTO peers (endereco) VALUES ('" + cPeer + "')")
    EndIf
Return

// .T. enquanto ha cota de sondas neste minuto.
Static Function CotaSonda()
    Local nJanela := Int(Seconds() / 60)
    TCSqlExec("CREATE TABLE IF NOT EXISTS sondas (id INTEGER PRIMARY KEY, janela INTEGER, n INTEGER)")
    TCSqlExec("INSERT INTO sondas (id, janela, n) VALUES (1, " + Num(nJanela) + ", 1) " + ;
        "ON CONFLICT(id) DO UPDATE SET n = CASE WHEN janela = " + Num(nJanela) + " THEN n + 1 ELSE 1 END, janela = " + Num(nJanela))
Return Val(cValToChar(TCSqlQuery("SELECT n AS N FROM sondas WHERE id = 1")[1]["N"])) <= XO_SONDAS

// Baixa e aplica a cadeia do peer a partir de 10 blocos abaixo do nosso topo; se nao encaixa,
// recua 20, 40, 80... ate achar o ponto comum. Resposta com alturas fora de sequencia ou
// com bloco invalido encerra, e ha um teto de requisicoes: um peer mentiroso nao prende o job.
Static Function BaixaDe(cPeer)
    Local nDesde := Max(0, U_XoTopo()[1] - 10)
    Local nRecuo := 10
    Local lAchou := .F.
    Local nReq := 0
    Local aT := {}
    Local cRes := ""
    Local nI := Nil
    While nReq < 200
        nReq++
        aT := BlocosDoPeer(cPeer, nDesde)
        If Len(aT) == 0
            Return
        EndIf
        cRes := ""
        For nI := 1 To Len(aT)
            If Val(Left(aT[nI], At("|", aT[nI]) - 1)) != nDesde + nI - 1
                Return
            EndIf
            cRes := U_XoAceitaBloco(aT[nI])
            If cRes == "orfao"
                Exit
            EndIf
            lAchou := .T.
            // Bloco invalido: peer honesto nao manda; para de baixar dele.
            If cRes != "aceito" .And. cRes != "conhecido"
                Return
            EndIf
        Next
        If cRes == "orfao"
            If lAchou .Or. nDesde == 0
                Return
            EndIf
            nRecuo := nRecuo * 2
            nDesde := Max(0, nDesde - nRecuo)
        Else
            // A resposta pode vir menor que 50 pelo teto de bytes: so a vazia encerra.
            nDesde += Len(aT)
        EndIf
    EndDo
Return

Static Function BlocosDoPeer(cPeer, nDesde)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cPeer) + "/blocos?desde=" + Num(nDesde) + "&bytes=" + Num(XO_LOTE_PEDE)) != 200
        Return {}
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["blocos"]) != "C" .Or. Empty(oJ["blocos"])
        Return {}
    EndIf
Return StrTokArr2(oJ["blocos"], ",", .T.)

// Bloco candidato sobre o topo atual: coinbase + ate 100 txs da mempool que caibam em
// XO_MAX_CAND. Sem esse teto, uma mempool cheia daria sempre um bloco que o proprio no recusa.
Static Function Candidato(cMinerador)
    Local aTopo := U_XoTopo()
    Local aAnt := U_XoCabecaTopo()
    Local aTxs := { U_XoCoinbase(aTopo[1] + 1, cMinerador) }
    Local aMem := U_XoMempool(100)
    Local nBytes := 0
    Local nTx := 0
    Local nI := Nil
    For nI := 1 To Len(aMem)
        nTx := Len(U_XoTxTexto(aMem[nI]))
        If nBytes + nTx <= XO_MAX_CAND
            nBytes += nTx
            aAdd(aTxs, aMem[nI])
        EndIf
    Next
Return { aTopo[1] + 1, aTopo[2], U_XoTimestamp(aAnt), U_XoBitsPara(aAnt), U_XoRaizTx(aTxs), 0, aTxs }

// ---------------------------------------------------------------- apoio

// IP de quem pede segundo o Cloudflare (CF-Connecting-IP), ou "" se nao veio por ele: o
// runtime nao expoe o endereco da conexao, entao so o trafego pelo Cloudflare e contado.
// Origem da requisicao no formato de peer (ver U_XoOrigem).
Static Function Origem(oParam)
Return U_XoOrigem(IpPublico(), oParam["__REMOTE_ADDR"])

Static Function IpPublico()
    Local oH := oRest:getHeaderRequest()
    If ValType(oH) $ "JO" .And. ValType(oH["Cf-Connecting-Ip"]) == "C"
        Return oH["Cf-Connecting-Ip"]
    EndIf
Return ""

// .T. se cIp (publico) ja fez XO_LIMITE escritas nesta janela de 10 s.
// ponytail: contador em SQLite por janela; em memoria se virar gargalo
Static Function Limitado(cIp)
    Local nJanela := Int(Seconds() / 10)
    Local aR := Nil
    Local nI := Nil
    If Empty(cIp) .Or. Len(cIp) > 45
        Return .F.
    EndIf
    For nI := 1 To Len(cIp)
        If !(SubStr(cIp, nI, 1) $ "0123456789abcdefABCDEF.:")
            Return .F.
        EndIf
    Next
    If ":" $ cIp
        cIp := IpChave(cIp)
    ElseIf U_XoPeerPrivado(cIp + ":0")
        Return .F.
    EndIf
    TCSqlExec("CREATE TABLE IF NOT EXISTS limite (ip TEXT PRIMARY KEY, janela INTEGER, n INTEGER)")
    TCSqlExec("INSERT INTO limite (ip, janela, n) VALUES ('" + cIp + "', " + Num(nJanela) + ", 1) " + ;
        "ON CONFLICT(ip) DO UPDATE SET n = CASE WHEN janela = " + Num(nJanela) + " THEN n + 1 ELSE 1 END, janela = " + Num(nJanela))
    aR := TCSqlQuery("SELECT n AS N FROM limite WHERE ip = '" + cIp + "'")
Return Len(aR) > 0 .And. Val(cValToChar(aR[1]["N"])) > XO_LIMITE

// IPv4 como veio; IPv6 pelo prefixo /64 (4 primeiros grupos), que costuma ser de uma pessoa so.
Static Function IpChave(cIp)
    Local aG := Nil
    Local cRet := ""
    Local nI := Nil
    If !(":" $ cIp)
        Return cIp
    EndIf
    aG := StrTokArr2(Lower(cIp), ":", .T.)
    For nI := 1 To Min(4, Len(aG))
        cRet += aG[nI] + ":"
    Next
Return cRet

// Config da torneira com o endereco dela, ou Nil se o no nao tem torneira.
Static Function Torneira()
    Local oCfg := LeConfig(GetEnv("XOTVS_CONFIG"))
    Local oT := Nil
    If oCfg == Nil .Or. ValType(oCfg["torneira"]) != "J"
        Return Nil
    EndIf
    oT := oCfg["torneira"]
    If ValType(oT["chave"]) != "C" .Or. ValType(oT["valor"]) != "N" .Or. oT["valor"] <= 0 .Or. ValType(oT["por_dia"]) != "N"
        Return Nil
    EndIf
    If Empty(U_XoChavePub(oT["chave"]))
        Return Nil
    EndIf
    oT["endereco"] := U_XoEndereco(U_XoChavePub(oT["chave"]))
Return oT

Static Function TokensLigados()
    Local oCfg := LeConfig(GetEnv("XOTVS_CONFIG"))
Return oCfg != Nil .And. oCfg["tokens"] == .T.

// Ligado no config e nao desarmado na partida (ver U_XoIdxInicia).
Static Function IndiceLigado()
Return Len(TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'indice'")) > 0

Static Function PedidosHoje()
Return Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM torneira WHERE dia = '" + Left(U_XoAgoraUTC(), 8) + "'")[1]["N"]))

Static Function PagaTorneira(cEnd, cEu)
    Local oT := Torneira()
    Local aP := Nil
    Local cTx := ""
    Local cRes := ""
    If oT == Nil .Or. U_XoTokEhDado(cEnd)
        Return
    EndIf
    aP := U_XoPagamento(U_XoUtxosDe(oT["endereco"]), U_XoGastosMempool(), cEnd, oT["valor"], oT["endereco"])
    If aP == Nil
        ConOut("torneira sem saldo livre para " + cEnd)
        Return
    EndIf
    cTx := U_XoTxTexto(U_XoAssina({ aP[1], aP[2], 0 }, oT["chave"]))
    cRes := U_XoAceitaTx(cTx)
    If cRes != "aceito"
        ConOut("torneira: pagamento para " + cEnd + " recusado (" + cRes + ")")
        Return
    EndIf
    U_XoPropaga("tx", cTx, "", cEu)
Return

Static Function SomaUtxos(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS

// IPv4 ou IPv6 so com os caracteres que um IP tem (o valor vai para o SQL).
Static Function EhIp(cIp)
    Local nI := Nil
    If Empty(cIp) .Or. Len(cIp) > 45
        Return .F.
    EndIf
    For nI := 1 To Len(cIp)
        If !(SubStr(cIp, nI, 1) $ "0123456789abcdefABCDEF.:")
            Return .F.
        EndIf
    Next
Return .T.

// Resposta de consulta que qualquer site pode ler (CORS): os dados ja sao publicos e o no nao tem
// sessao. So nos GET. O X-Polio ignora o cabecalho se a rota responder por Return.
Static Function Aberta(jRet)
    oRest:setKeyHeaderResponse("Access-Control-Allow-Origin", "*")
    oRest:setResponse(jRet)
Return Nil

// Tx da mempool no formato de U_XoIdxTx, com altura -1.
Static Function TxPendente(aTx)
    Local aEnt := {}
    Local aSai := {}
    Local aU := Nil
    Local cDono := ""
    Local nI := Nil
    For nI := 1 To Min(Len(aTx[TX_ENT]), XO_IDX_LISTA)
        aU := U_XoBuscaUtxo(aTx[TX_ENT][nI][E_TXID], aTx[TX_ENT][nI][E_IDX])
        cDono := "0:" + U_XoEndereco(aTx[TX_ENT][nI][E_CHAVE])
        If aU != Nil
            cDono := Num(aU[S_VALOR]) + ":" + aU[S_END]
        EndIf
        aAdd(aEnt, aTx[TX_ENT][nI][E_TXID] + ":" + Num(aTx[TX_ENT][nI][E_IDX]) + ":" + cDono)
    Next
    For nI := 1 To Min(Len(aTx[TX_SAI]), XO_IDX_LISTA)
        aAdd(aSai, Num(aTx[TX_SAI][nI][S_VALOR]) + ":" + aTx[TX_SAI][nI][S_END])
    Next
Return { -1, 0, "", aEnt, aSai, Len(aTx[TX_ENT]), Len(aTx[TX_SAI]) }

Static Function Recusa(cErro)
    Local jRet := JsonObject():New()
    jRet["ok"] := .F.
    jRet["erro"] := cErro
Return jRet

// Fila cheia devolve "ocupado": quem enviou tenta de novo depois.
Static Function Enfileira(cTipo, cTexto, cOrigem)
    Local jRet := JsonObject():New()
    If ValType(cOrigem) != "C" .Or. !U_XoPeerOk(cOrigem)
        cOrigem := ""
    EndIf
    // Endereco de peer tem ponto, fora do charset do protocolo: vale a regra do peer.
    If cTipo == "peer"
        If !U_XoPeerOk(cTexto)
            jRet["ok"] := .F.
            jRet["erro"] := "peer"
            Return jRet
        EndIf
    ElseIf ValType(cTexto) != "C" .Or. !U_XoCharsetOk(cTexto)
        jRet["ok"] := .F.
        jRet["erro"] := "charset"
        Return jRet
    EndIf
    // Tx que nao cabe no candidato nunca seria minerada e ocuparia a mempool.
    If cTipo == "tx" .And. Len(cTexto) > XO_MAX_CAND
        Return Recusa("tamanho")
    EndIf
    If Conta("fila") >= XO_MAX_FILA .Or. ;
            Val(cValToChar(TCSqlQuery("SELECT COALESCE(SUM(LENGTH(texto)), 0) AS N FROM fila")[1]["N"])) >= XO_MAX_FILA_BYTES
        jRet["ok"] := .F.
        jRet["erro"] := "ocupado"
        Return jRet
    EndIf
    If !TCSqlExec("INSERT INTO fila (tipo, texto, origem) VALUES ('" + cTipo + "', '" + cTexto + "', '" + cOrigem + "')")
        Return Recusa("ocupado")
    EndIf
    jRet["ok"] := .T.
Return jRet

// "eu" vazio: no sem endereco publico (atras de NAT); so busca, ninguem lhe envia.
Static Function LeConfig(cArq)
    Local oCfg := JsonObject():New()
    Local cTexto := ""
    If Empty(cArq)
        Return Nil
    EndIf
    cTexto := MemoRead(cArq)
    If Empty(cTexto)
        Return Nil
    EndIf
    oCfg:FromJson(cTexto)
    If ValType(oCfg["porta"]) != "N" .Or. ValType(oCfg["eu"]) != "C" .Or. ValType(oCfg["peers"]) != "A" ;
            .Or. ValType(oCfg["endereco_minerador"]) != "C"
        Return Nil
    EndIf
    If !Empty(oCfg["eu"]) .And. !U_XoPeerOk(oCfg["eu"])
        Return Nil
    EndIf
Return oCfg

Static Function ListaPeers()
    Local aR := TCSqlQuery("SELECT endereco AS E FROM peers ORDER BY endereco")
    Local aP := {}
    Local nI := Nil
    For nI := 1 To Len(aR)
        aAdd(aP, aR[nI]["E"])
    Next
Return aP

Static Function Conta(cTabela)
Return Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM " + cTabela)[1]["N"]))

Static Function Junta(aItens)
    Local cRet := ""
    Local nI := Nil
    For nI := 1 To Len(aItens)
        cRet += IfSep(nI, ",") + aItens[nI]
    Next
Return cRet
