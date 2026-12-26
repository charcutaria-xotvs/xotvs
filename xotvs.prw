// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - no da rede. Rotas REST so leem o banco ou enfileiram; um unico job
// (U_XoJob) aplica a fila, propaga, mantem os peers, sincroniza e minera.
// Uso: XOTVS_CONFIG=no.json advplc run xotvs.prw --db-path no.db
#include "tokens.prw"
#include "indice.prw"

#define XO_VERSAO    "2.3.6"
#define XO_MAX_PEERS 64
#define XO_MAX_FILA  2000
#define XO_MAX_FILA_BYTES 67108864   // 64 MiB: 2000 itens de 2 MB lotariam o disco
#define XO_MAX_CAND  1000000  // bytes de txs no bloco candidato; o protocolo recusa texto acima de 2 MB
#define XO_CANDIDATO 5       // segundos ate remontar o candidato (relogio e txs novas)
#define XO_LOTE_DADO 16000000 // teto de bytes de uma resposta de /blocos
#define XO_LOTE_PEDE 4000000  // bytes que este no pede por vez ao baixar
#define XO_RESP      100000   // teto da resposta de um peer (status, lista, recibo)
#define XO_RESP_BLOCOS 20000000 // idem para /blocos: XO_LOTE_DADO + folga
#define XO_CICLO     60      // segundos entre manutencoes; XOTVS_CICLO muda (testes)
#define XO_FALHAS    30
#define XO_LIMITE    100     // escritas por IP publico a cada 10 s
#define XO_LEITURAS  200     // leituras pesadas por IP publico a cada 10 s
#define XO_POR_HOST  3       // peers no mesmo IP ou nome publico: uma maquina so nao ocupa a lista
#define XO_ENVIO     4       // segundos entre repasses de txs
#define XO_JOBS      200     // envios de bloco a cada 10 s; o X-Polio encerra o no ao passar de 1000 jobs
#define XO_SEM_NOVA  30      // segundos sem bloco novo ate desistir de baixar de um peer
#define XO_BAIXA     600     // teto de segundos de um download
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
    // "fixo": os do config nunca saem da lista e sao os primeiros a quem pedir blocos.
    TCSqlExec("UPDATE peers SET fixo = 0, esforco = 0")
    For nI := 1 To Len(oCfg["peers"])
        If U_XoPeerOk(oCfg["peers"][nI]) .And. oCfg["peers"][nI] != cEu
            TCSqlExec("INSERT INTO peers (endereco, fixo) VALUES ('" + oCfg["peers"][nI] + "', 1) ON CONFLICT(endereco) DO UPDATE SET fixo = 1, mentiu = 0")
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
    jRet["condicoes"] := U_XoRede()[7]
    jRet["taxa"] := U_XoTaxa()
    jRet["final"] := U_XoFinal()
    jRet["selado"] := U_XoSelado()[1]
    jRet["peers"] := Conta("peers")
    jRet["mempool"] := Conta("mempool")
    jRet["fila"] := Conta("fila")
Return Aberta(jRet)

// Ultimo selo aplicado (PROTOCOLO.md, Selo); vazio se nao ha.
@Get("/selo")
User Function XoRSelo(oParam)
    Local jRet := JsonObject():New()
    jRet["selo"] := U_XoSelado()[2]
Return Aberta(jRet)

@Get("/blocos")
User Function XoRBlocos(oParam)
    Local jRet := JsonObject():New()
    Local cDesde := oParam["DESDE"]
    Local cBytes := oParam["BYTES"]
    Local nDesde := 0
    Local nBytes := XO_LOTE_DADO
    If Limitado(IpPublico(oParam), 1, "r")
        Return Aberta(Recusa("limite"))
    EndIf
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
    If Limitado(IpPublico(oParam), Peso(oParam["BLOCO"]))
        Return Recusa("limite")
    EndIf
Return Recebe("bloco", oParam["BLOCO"], oParam["ORIGEM"])

@Post("/tx")
User Function XoRTx(oParam)
    If Limitado(IpPublico(oParam), Peso(oParam["TX"]))
        Return Recusa("limite")
    EndIf
Return Recebe("tx", oParam["TX"], oParam["ORIGEM"])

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
    // Lista com enderecos internos: outro site nao le.
    If oCfg == Nil .Or. oCfg["ocultar_privados"] != .T.
        Return jRet
    EndIf
Return Aberta(jRet)

// O peer anunciado entra na fila; o job confere se responde e e da mesma rede.
@Post("/peers")
User Function XoRNovoPeer(oParam)
    If Limitado(IpPublico(oParam), 1)
        Return Recusa("limite")
    EndIf
    If !U_XoPeerOk(oParam["PEER"]) .Or. !U_XoAprende(Origem(oParam), oParam["PEER"])
        Return Recusa("peer")
    EndIf
Return Recebe("peer", oParam["PEER"], "")

@Get("/utxos/{endereco}")
User Function XoRUtxos(oParam)
    Local jRet := JsonObject():New()
    If Limitado(IpPublico(oParam), 1, "r")
        Return Aberta(Recusa("limite"))
    EndIf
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
        jRet["saldo"] := Numero("SELECT COALESCE(SUM(valor), 0) AS N FROM utxo WHERE endereco = '" + oT["endereco"] + "'")
        jRet["hoje"] := PedidosHoje()
    EndIf
Return Aberta(jRet)

@Post("/torneira")
User Function XoRPedeTorneira(oParam)
    Local jRet := JsonObject():New()
    Local oT := Torneira()
    Local cEnd := oParam["ENDERECO"]
    Local cIp := IpPublico(oParam)
    Local cDia := Left(U_XoAgoraUTC(), 8)
    If oT == Nil
        Return Recusa("sem_torneira")
    EndIf
    If Limitado(cIp, 1)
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
    jRet := Recebe("torneira", cEnd, "")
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
    Local aRep := {}
    Local nI := Nil
    If !TokensLigados()
        Return Aberta(Recusa("sem_tokens"))
    EndIf
    If Limitado(IpPublico(oParam), 1, "r")
        Return Aberta(Recusa("limite"))
    EndIf
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd)
        Return Aberta(Recusa("endereco"))
    EndIf
    aS := U_XoTokSaldosDe(cEnd)
    For nI := 1 To Len(aS)
        aAdd(aT, aS[nI][1] + ":" + aS[nI][2] + ":" + Num(aS[nI][3]) + ":" + Num(aS[nI][4]))
        If aS[nI][5]
            aAdd(aRep, aS[nI][1])
        EndIf
    Next
    jRet["ok"] := .T.
    jRet["tokens"] := Junta(aT)
    jRet["repetidos"] := Junta(aRep)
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
    If Limitado(IpPublico(oParam), 1, "r")
        Return Aberta(Recusa("limite"))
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
    Local aLote := {}
    Local nEnvio := 0
    Local nBusca := 0
    PutGlbValue("XO_BAIXA", "")
    If nCiclo <= 0
        nCiclo := XO_CICLO
    EndIf
    FWHttpTimeout(10)
    Manutencao(cEu)
    While .T.
        If !ProcessaFila(cEu, aLote) .And. !lMinerar
            Sleep(200)
        EndIf
        If Len(aLote) > 0 .And. Abs(Seconds() - nEnvio) >= XO_ENVIO
            PropagaTxs(aLote, cEu)
            aLote := {}
            nEnvio := Seconds()
        EndIf
        If Abs(Seconds() - nBusca) >= 1
            Busca()
            nBusca := Seconds()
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
                    U_XoPropaga(cTexto, "", cEu)
                EndIf
            EndIf
        EndIf
    EndDo
Return

// Repassa o bloco a todos os peers menos cExceto, um job por envio: peer lento nao trava o no.
User Function XoPropaga(cTexto, cExceto, cEu)
    Local aPeers := ListaPeers()
    Local nI := Nil
    // Quem ficar sem o bloco o busca sozinho, pelo proximo ou na manutencao.
    If NaJanela("blocos", 10, 1) * Len(aPeers) > XO_JOBS
        Return
    EndIf
    For nI := 1 To Len(aPeers)
        If aPeers[nI] != cExceto
            StartJob("U_XoEnvia", "", .F., aPeers[nI], cTexto, cEu)
        EndIf
    Next
Return

User Function XoEnvia(cPeer, cTexto, cEu)
    Limites(cPeer, 10, XO_RESP)
    FWHttpPost(U_XoUrl(cPeer) + "/bloco", '{"bloco":"' + cTexto + '","origem":"' + cEu + '"}', "application/json")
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
    Local nIni := Seconds()
    Local nI := Nil
    Limites(cPeer, 5, XO_RESP)
    For nI := 1 To Len(aLote)
        If Abs(Seconds() - nIni) > 10
            Return
        EndIf
        If aLote[nI][2] != cPeer .And. ;
                FWHttpPost(U_XoUrl(cPeer) + "/tx", '{"tx":"' + aLote[nI][1] + '","origem":"' + cEu + '"}', "application/json") != 200
            Return
        EndIf
    Next
Return

// Aplica ate 20 itens da fila. Devolve .T. se havia algo. O item so sai depois de aplicado: quem
// enviou ja ouviu "ok", e uma queda no meio o perderia. Item que ja derrubou o no duas vezes e
// descartado sem aplicar.
Static Function ProcessaFila(cEu, aLote)
    Local aR := TCSqlQuery("SELECT seq AS S, tipo AS T, texto AS X, origem AS O, tentou AS N FROM fila ORDER BY seq LIMIT 20")
    Local nI := Nil
    For nI := 1 To Len(aR)
        If Val(cValToChar(aR[nI]["N"])) < 2
            TCSqlExec("UPDATE fila SET tentou = tentou + 1 WHERE seq = " + cValToChar(aR[nI]["S"]))
            AplicaItem(aR[nI]["T"], aR[nI]["X"], aR[nI]["O"], aLote, cEu)
        EndIf
        TCSqlExec("DELETE FROM fila WHERE seq = " + cValToChar(aR[nI]["S"]))
    Next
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
    If cTipo == "selar"
        U_XoSelar(cTexto, LeConfig(GetEnv("XOTVS_CONFIG"))["selo"])
        Return
    EndIf
    If cTipo == "selo"
        cRes := U_XoSela(cTexto)
        If cRes == "orfao"
            TCSqlExec("UPDATE peers SET esforco = -1 WHERE endereco = '" + cOrigem + "'")
        ElseIf !(cRes $ "aceito,conhecido")
            ConOut("selo recusado (" + cRes + "), de " + cOrigem)
        EndIf
        Return
    EndIf
    cRes := U_XoAceitaBloco(cTexto)
    // "baixa": bloco buscado por XoBaixa; repassar cada um numa sincronizacao longa inundaria os peers.
    If cTipo == "baixa"
        Return
    EndIf
    If cRes == "aceito"
        U_XoPropaga(cTexto, cOrigem, cEu)
    ElseIf cRes == "orfao" .And. !Empty(cOrigem)
        // So vale para quem ja e peer. -1: pede para baixar sem ter dito quanto esforco tem.
        TCSqlExec("UPDATE peers SET esforco = -1 WHERE endereco = '" + cOrigem + "'")
    EndIf
Return

// A cada ciclo: um job por peer (XoConsulta) confere, anuncia e aprende; aqui so se limpa a lista e se
// repassa a mempool. Nada neste fluxo espera pela rede: 64 vizinhos lentos paravam a mineracao.
Static Function Manutencao(cEu)
    Local aPeers := ListaPeers()
    Local aMem := Nil
    Local aLote := {}
    Local nI := Nil
    TCSqlExec("DELETE FROM peers WHERE fixo = 0 AND (falhas >= " + Num(XO_FALHAS) + " OR mentiu >= 5)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS limite (ip TEXT PRIMARY KEY, janela INTEGER, n INTEGER)")
    TCSqlExec("DELETE FROM limite WHERE ip <> 'sondas' AND janela <> " + Num(Int(Seconds() / 10)))
    For nI := 1 To Len(aPeers)
        StartJob("U_XoConsulta", "", .F., aPeers[nI], cEu)
    Next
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

// Job: guarda o esforco que o peer diz ter (Busca decide de quem baixar), anuncia este no e aprende os
// peers dele.
User Function XoConsulta(cPeer, cEu)
    Local cOnde := " WHERE endereco = '" + cPeer + "'"
    Local oJ := Nil
    Local aDeles := Nil
    Local nI := Nil
    Limites(cPeer, 10, XO_RESP)
    oJ := StatusDe(cPeer)
    If oJ == Nil
        TCSqlExec("UPDATE peers SET falhas = falhas + 1, esforco = 0" + cOnde)
        Return
    EndIf
    U_XoFinaliza(oJ["hash"])
    Selos(cPeer, oJ)
    TCSqlExec("UPDATE peers SET falhas = 0, esforco = " + Num(Max(0, Min(oJ["esforco"], 9000000000000000))) + cOnde)
    If !Empty(cEu)
        FWHttpPost(U_XoUrl(cPeer) + "/peers", '{"peer":"' + cEu + '"}', "application/json")
    EndIf
    aDeles := PeersDe(cPeer)
    For nI := 1 To Len(aDeles)
        If U_XoAprende(cPeer, aDeles[nI])
            AdicionaPeer(aDeles[nI], cEu)
        EndIf
    Next
Return

// Busca o selo do peer, se for mais novo que o nosso, e, no no que sela ("selo": nome da chave), pede ao
// job principal para selar perto de onde o peer esta. Nessa ordem: quem perdeu o banco aprende o proprio
// ultimo selo antes de assinar outro. "selo": false no config = este no nao segue selos.
Static Function Selos(cPeer, oSt)
    Local oCfg := LeConfig(GetEnv("XOTVS_CONFIG"))
    Local oJ := JsonObject():New()
    Local lNovo := .F.
    If Empty(U_XoRede()[8]) .Or. oCfg["selo"] == .F.
        Return
    EndIf
    lNovo := ValType(oSt["selado"]) == "N" .And. oSt["selado"] > U_XoSelado()[1]
    If lNovo .And. FWHttpGet(U_XoUrl(cPeer) + "/selo") == 200
        oJ:FromJson(FWHttpBody())
        // Conferido ja aqui: selo falso nao ocupa a fila.
        If U_XoSeloLe(oJ["selo"]) != Nil
            Enfileira("selo", oJ["selo"], cPeer)
        EndIf
    ElseIf !lNovo .And. ValType(oCfg["selo"]) == "C" .And. ValType(oSt["hash"]) == "C" .And. EhHex64(oSt["hash"])
        Enfileira("selar", oSt["hash"], "")
    EndIf
Return

// Se nenhum download corre, comeca um com quem diz ter mais esforco que nos: antes os do config,
// depois os que menos mentiram. Cada um e tentado uma vez por consulta.
Static Function Busca()
    Local cBate := GetGlbValue("XO_BAIXA")
    Local aR := Nil
    // O job de download bate a cada pedido; batida velha e job que morreu.
    If !Empty(cBate) .And. Abs(Seconds() - Val(cBate)) < 30
        Return
    EndIf
    aR := TCSqlQuery("SELECT endereco AS E, esforco AS F FROM peers WHERE esforco = -1 OR esforco > " + Num(U_XoTopo()[3]) + ;
        " ORDER BY fixo DESC, mentiu, RANDOM() LIMIT 1")
    If Len(aR) == 0
        Return
    EndIf
    TCSqlExec("UPDATE peers SET esforco = 0 WHERE endereco = '" + aR[1]["E"] + "'")
    PutGlbValue("XO_BAIXA", cValToChar(Seconds()))
    StartJob("U_XoBaixa", "", .F., aR[1]["E"], Val(cValToChar(aR[1]["F"])))
Return

// Peer e estranho: nada de seguir redirecionamento nem de ler resposta sem fim; e nome ou IP publico
// tem de levar a IP publico (conferido pelo X-Polio depois do DNS), nunca a rede interna.
Static Function Limites(cPeer, nSeg, nBytes)
    FWHttpTimeout(nSeg)
    FWHttpLimits(0, nBytes, !U_XoPeerPrivado(cPeer))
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
    If NaJanela("sondas", 60, 1) > XO_SONDAS
        Return .F.
    EndIf
    StartJob("U_XoSonda", "", .F., cPeer)
Return .T.

User Function XoSonda(cPeer)
    Limites(cPeer, 10, XO_RESP)
    If Conta("peers") < XO_MAX_PEERS .And. !HostCheio(cPeer) .And. StatusDe(cPeer) != Nil
        TCSqlExec("INSERT OR IGNORE INTO peers (endereco) VALUES ('" + cPeer + "')")
    EndIf
Return

// .T. se a lista ja tem XO_POR_HOST enderecos publicos do mesmo IP ou nome.
Static Function HostCheio(cPeer)
    Local cHost := Host(cPeer)
    Local aP := ListaPeers()
    Local nN := 0
    Local nI := Nil
    If U_XoPeerPrivado(cPeer)
        Return .F.
    EndIf
    For nI := 1 To Len(aP)
        If Host(aP[nI]) == cHost
            nN++
        EndIf
    Next
Return nN >= XO_POR_HOST

Static Function Host(cPeer)
    Local cH := StrTran(cPeer, "https://", "")
Return Lower(Left(cH, At(":", cH + ":") - 1))

// Job: baixa do peer a partir de 10 blocos abaixo do nosso topo; se nao encaixa, recua 20, 40, 80...
// ate achar um bloco conhecido. Os blocos vao para a fila (o job principal e o unico que os aplica).
// Desiste se ficar XO_SEM_NOVA segundos sem bloco aceito; quem disse ter mais esforco (nDisse > 0) e
// nao entregou fica marcado, e com 5 marcas sai da lista.
User Function XoBaixa(cPeer, nDisse)
    Local nIni := Seconds()
    Local nNova := Seconds()
    Local nDesde := Max(0, U_XoTopo()[1] - 10)
    Local nRecuo := 10
    Local aT := {}
    Local aB := Nil
    Local cHash := ""
    Local cLote := ""
    Local lLiga := .F.
    Local lSegue := .T.
    Local nI := Nil
    Limites(cPeer, 10, XO_RESP_BLOCOS)
    While lSegue .And. Abs(Seconds() - nIni) < XO_BAIXA .And. Abs(Seconds() - nNova) < XO_SEM_NOVA
        PutGlbValue("XO_BAIXA", cValToChar(Seconds()))
        aT := BlocosDoPeer(cPeer, nDesde)
        // Lista vazia antes de encaixar: o topo dele fica abaixo de onde comecamos (ramo selado mais curto
        // que o do atacante, por exemplo). Recua como em qualquer bloco que nao encaixa.
        If aT == Nil .Or. (Len(aT) == 0 .And. lLiga)
            Exit
        EndIf
        For nI := 1 To Len(aT)
            aB := U_XoBlocoDeTexto(Left(aT[nI], At("~", aT[nI] + "~") - 1))
            If aB == Nil .Or. aB[B_ALT] != nDesde + nI - 1
                lSegue := .F.
                Exit
            EndIf
            cHash := U_XoBlocoHash(aB)
            If nI == 1 .And. !lLiga
                lLiga := TemBloco(cHash) .Or. TemBloco(aB[B_ANT])
                If !lLiga
                    Exit
                EndIf
            EndIf
            If !TemBloco(cHash)
                lSegue := NaFila(aT[nI])
                If !lSegue
                    Exit
                EndIf
                nNova := Seconds()
            EndIf
        Next
        If !lLiga
            If nDesde == 0
                Exit
            EndIf
            nRecuo := nRecuo * 2
            nDesde := Max(0, nDesde - nRecuo)
        Else
            // A resposta pode vir menor que 50 pelo teto de bytes: so a vazia encerra.
            nDesde += Len(aT)
            // Baixa um lote a frente: antes do proximo, o anterior tem de ter sido aceito.
            lSegue := lSegue .And. (Empty(cLote) .Or. Aplicado(cLote))
            cLote := cHash
        EndIf
    EndDo
    Aplicado(cHash)
    If nDisse > 0
        If U_XoTopo()[3] < nDisse .And. Abs(Seconds() - nIni) < XO_BAIXA
            TCSqlExec("UPDATE peers SET mentiu = mentiu + 1 WHERE endereco = '" + cPeer + "'")
        Else
            TCSqlExec("UPDATE peers SET mentiu = 0 WHERE endereco = '" + cPeer + "'")
        EndIf
    EndIf
    PutGlbValue("XO_BAIXA", "")
Return

Static Function TemBloco(cHash)
Return Len(TCSqlQuery("SELECT 1 AS X FROM blocos WHERE hash = '" + cHash + "'")) > 0

// Enfileira um bloco baixado; com a fila cheia, espera. .F. se foi recusado ou se a fila nao anda.
Static Function NaFila(cTexto)
    Local nIni := Seconds()
    Local jRet := Enfileira("baixa", cTexto, "")
    While jRet["ok"] != .T.
        If !(jRet["erro"] == "ocupado") .Or. Abs(Seconds() - nIni) > XO_SEM_NOVA
            Return .F.
        EndIf
        PutGlbValue("XO_BAIXA", cValToChar(Seconds()))
        Sleep(200)
        jRet := Enfileira("baixa", cTexto, "")
    EndDo
Return .T.

// Espera o job principal chegar ao bloco cHash. .F. se a fila acabou sem ele: foi recusado, e peer
// honesto nao manda bloco invalido.
Static Function Aplicado(cHash)
    Local nIni := Seconds()
    While !TemBloco(cHash) .And. Numero("SELECT COUNT(*) AS N FROM fila WHERE tipo = 'baixa'") > 0 .And. Abs(Seconds() - nIni) < 300
        PutGlbValue("XO_BAIXA", cValToChar(Seconds()))
        Sleep(20)
    EndDo
Return TemBloco(cHash)

// Nil se o peer nao respondeu; {} se nao tem bloco dali para cima.
Static Function BlocosDoPeer(cPeer, nDesde)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cPeer) + "/blocos?desde=" + Num(nDesde) + "&bytes=" + Num(XO_LOTE_PEDE)) != 200
        Return Nil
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
    Local aTxs := { Nil }
    Local aTaxas := {}
    Local aMem := U_XoMempool(XO_BLOCO_TXS, aTaxas)
    Local nTaxas := 0
    Local nBytes := 0
    Local nTx := 0
    Local nI := Nil
    For nI := 1 To Len(aMem)
        nTx := Len(U_XoTxTexto(aMem[nI]))
        If nBytes + nTx <= XO_MAX_CAND
            nBytes += nTx
            nTaxas += aTaxas[nI]
            aAdd(aTxs, aMem[nI])
        EndIf
    Next
    aTxs[1] := U_XoCoinbase(aTopo[1] + 1, cMinerador, nTaxas)
Return { aTopo[1] + 1, aTopo[2], U_XoTimestamp(aAnt), U_XoBitsPara(aAnt), U_XoRaizTx(aTxs), 0, aTxs }

// ---------------------------------------------------------------- apoio

// Origem da requisicao no formato de peer (ver U_XoOrigem).
Static Function Origem(oParam)
Return U_XoOrigem(IpCf(), oParam["__REMOTE_ADDR"])

// IP publico de quem pede: o da conexao ou, se ela veio da rede interna (tunel), o que a Cloudflare
// informou. "" se for alguem da rede interna.
Static Function IpPublico(oParam)
    Local cR := oParam["__REMOTE_ADDR"]
    If ValType(cR) == "C" .And. Left(cR, 1) == "[" .And. Left(cR, 6) != "[::1]:"
        Return SubStr(cR, 2, At("]", cR) - 2)
    EndIf
    If ValType(cR) == "C" .And. ":" $ cR .And. Left(cR, 1) != "[" .And. !U_XoPeerPrivado(cR)
        Return Left(cR, At(":", cR) - 1)
    EndIf
Return IpCf()

// Uma escrita de 1 MB conta como 21 pequenas.
Static Function Peso(xTexto)
    If ValType(xTexto) != "C"
        Return 1
    EndIf
Return 1 + Int(Len(xTexto) / 50000)

Static Function IpCf()
    Local oH := oRest:getHeaderRequest()
    If ValType(oH) $ "JO" .And. ValType(oH["Cf-Connecting-Ip"]) == "C"
        Return oH["Cf-Connecting-Ip"]
    EndIf
Return ""

// .T. se cIp (publico) passou, nesta janela de 10 s e contando este pedido com peso nPeso, de XO_LIMITE
// escritas ou, com cTipo "r", de XO_LEITURAS leituras pesadas.
// ponytail: contador em SQLite por janela; em memoria se virar gargalo
Static Function Limitado(cIp, nPeso, cTipo)
    If !EhIp(cIp)
        Return .F.
    EndIf
    If ":" $ cIp
        cIp := IpChave(cIp)
    ElseIf U_XoPeerPrivado(cIp + ":0")
        Return .F.
    EndIf
    If cTipo == "r"
        Return NaJanela("r" + cIp, 10, nPeso) > XO_LEITURAS
    EndIf
Return NaJanela(cIp, 10, nPeso) > XO_LIMITE

// Conta mais nMais ocorrencias de cChave (IP conferido ou texto fixo) na janela atual de nSeg segundos.
Static Function NaJanela(cChave, nSeg, nMais)
    Local cJanela := Num(Int(Seconds() / nSeg))
    TCSqlExec("CREATE TABLE IF NOT EXISTS limite (ip TEXT PRIMARY KEY, janela INTEGER, n INTEGER)")
    TCSqlExec("INSERT INTO limite (ip, janela, n) VALUES ('" + cChave + "', " + cJanela + ", " + Num(nMais) + ") " + ;
        "ON CONFLICT(ip) DO UPDATE SET n = CASE WHEN janela = " + cJanela + " THEN n + " + Num(nMais) + " ELSE " + Num(nMais) + " END, janela = " + cJanela)
Return Numero("SELECT COALESCE(MAX(n), 0) AS N FROM limite WHERE ip = '" + cChave + "'")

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
        // "::": dai em diante sao zeros e, depois, a parte da maquina.
        If Empty(aG[nI])
            Exit
        EndIf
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
    aP := U_XoPagamento(U_XoUtxosDe(oT["endereco"]), U_XoGastosMempool(), cEnd, oT["valor"], oT["endereco"], U_XoTaxa())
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
    PropagaTxs({ { cTx, "" } }, cEu)
Return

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
        cDono := "0:" + U_XoDono(aTx[TX_ENT][nI][E_CHAVE])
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

// .T. se quem pede e uma pagina que nao e a deste no. Sem isto, qualquer site aberto no navegador encheria a
// fila de um no em 127.0.0.1 ou o faria sondar a rede interna. So navegador manda estes cabecalhos; o Origin
// sozinho vem de pagina http, inclusive a de um nome apontado para ca.
Static Function DeSite()
    Local oH := oRest:getHeaderRequest()
    If !(ValType(oH) $ "JO")
        Return .F.
    EndIf
    If ValType(oH["Sec-Fetch-Site"]) == "C"
        Return oH["Sec-Fetch-Site"] != "same-origin"
    EndIf
Return ValType(oH["Origin"]) == "C"

// Entrada das rotas de envio.
Static Function Recebe(cTipo, cTexto, cOrigem)
    If DeSite()
        Return Recusa("site")
    EndIf
Return Enfileira(cTipo, cTexto, cOrigem)

// Fila cheia devolve "ocupado": quem enviou tenta de novo depois.
Static Function Enfileira(cTipo, cTexto, cOrigem)
    Local jRet := JsonObject():New()
    If ValType(cOrigem) != "C" .Or. !U_XoPeerOk(cOrigem)
        cOrigem := ""
    EndIf
    // Endereco de peer tem ponto, fora do charset do protocolo: vale a regra do peer.
    If cTipo == "peer"
        If !U_XoPeerOk(cTexto)
            Return Recusa("peer")
        EndIf
    ElseIf ValType(cTexto) != "C" .Or. !U_XoCharsetOk(cTexto)
        Return Recusa("charset")
    EndIf
    // Tx que nao cabe no candidato nunca seria minerada e ocuparia a mempool.
    If cTipo == "tx" .And. Len(cTexto) > XO_MAX_CAND
        Return Recusa("tamanho")
    EndIf
    If cTipo == "tx" .And. !Empty(U_XoTxCabe(cTexto))
        Return Recusa(U_XoTxCabe(cTexto))
    EndIf
    If Conta("fila") >= XO_MAX_FILA .Or. ;
            Val(cValToChar(TCSqlQuery("SELECT COALESCE(SUM(LENGTH(texto)), 0) AS N FROM fila")[1]["N"])) >= XO_MAX_FILA_BYTES
        Return Recusa("ocupado")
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
