import sys, re, os, json, subprocess, urllib.request
from datetime import date, timedelta
from playwright.sync_api import sync_playwright
nav, tok, ana, bia, tmp, fotos = sys.argv[1:7]
NO = "http://127.0.0.1:18801"
def ok(m): print("OK    " + m, flush=True)
def recebeu(e): return json.load(urllib.request.urlopen(f"{NO}/utxos/{e}"))["utxos"]
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=nav, args=["--no-sandbox"])
    erros = []
    def abre(porta, **k):
        c = b.new_context(viewport={"width": 1180, "height": 860}, accept_downloads=True, **k); g = c.new_page()
        g.on("pageerror", lambda e: erros.append(str(e))); g.on("console", lambda m: m.type == "error" and erros.append(m.text))
        g.goto(f"http://127.0.0.1:{porta}/#{tok}"); g.wait_for_selector("#abas:not([hidden])"); return g
    def foto(g, n):
        if fotos: g.wait_for_timeout(250); g.screenshot(path=f"{fotos}/{n}.png", full_page=True)
    def diz(g, t): g.wait_for_function("t => document.getElementById('msg').textContent.includes(t)", arg=t, timeout=40000)
    def ate(g, f, m):
        for _ in range(60):
            if f(): return
            g.wait_for_timeout(1000)
        raise SystemExit("FALHA " + m)
    def baixa(g, bot):
        with g.expect_download() as d: g.click(bot)
        return open(d.value.path()).read().strip()
    A, B = abre(18871), abre(18872)
    if int(os.environ["XOTVS_CONDICOES"]) > 100:   # antes da ativacao: explica e nao deixa criar
        A.click("[data-ir=contratos]"); A.wait_for_selector("#c-espera:not([hidden])"); foto(A, "0-antes")
        t = A.inner_text("#c-espera"); assert "começam no bloco" in t and A.is_disabled("#b-c-novo") and A.is_disabled("#b-c-abrir"), t
        r = A.evaluate("c => api('POST', '/api/contrato', { condicao: c, nome: 'x' })", f"C1=1=0=0={ana}"); assert r["erro"] == "condicoes_desligadas", r
        assert not erros, erros; ok("antes da ativacao: tela explica e o programa recusa"); b.close(); sys.exit(0)
    foto(A, "1-enviar"); A.click("[data-ir=receber]"); foto(A, "2-receber")

    # 2 de 2: criar, compartilhar, por moedas, retirar com as duas assinaturas
    A.click("[data-ir=contratos]"); foto(A, "3-contratos-vazio"); A.click("#b-c-novo")
    A.fill("#c-nome", "Caixa do salão"); A.fill("#c-pessoas", "x"); A.click("#b-c-criar"); diz(A, "endereço inválido")
    A.fill("#c-pessoas", bia); A.click("#b-c-criar"); A.wait_for_selector("#c-resumo:not([hidden])"); foto(A, "4-criar")
    A.fill("#c-m", "1"); assert A.is_hidden("#c-resumo"), "mudar o campo tem de exigir nova revisao"
    A.fill("#c-m", "2"); A.click("#b-c-criar"); A.wait_for_selector("#c-resumo:not([hidden])"); A.click("#b-c-criar"); diz(A, "guardado")
    texto = baixa(A, "text=Baixar contrato"); assert texto == "C1=2=0=0=" + "=".join(sorted([ana, bia])), texto
    B.click("[data-ir=contratos]"); B.click("#b-c-abrir"); B.fill("#c-texto", texto); B.click("#f-abrir button >> nth=0")
    B.fill("#g-nome", "Caixa"); B.click("#f-guardar button"); diz(B, "guardado"); ok("contrato 2 de 2 criado e guardado pelas duas pessoas")
    A.click("text=Colocar moedas"); end = A.input_value("[data-c=destino]"); A.fill("[data-c=valor]", "3"); A.click("#b-enviar"); foto(A, "5-revisar"); A.click("#b-confirmar"); diz(A, "Enviado")
    ate(A, lambda: ":300000000:" in recebeu(end), "contrato nao recebeu")
    A.click("[data-ir=contratos]"); A.wait_for_selector("#c-lista >> text=3 XOTVS"); foto(A, "6-contratos"); A.click("#c-lista button:text-is(\"Retirar\")")
    A.fill("#p-destino", bia); A.fill("#p-valor", "1,25"); foto(A, "7-retirar"); A.click("#f-propor button >> text=Preparar"); A.wait_for_selector("#b-v-assinar:visible")
    r = A.inner_text("#v-resumo"); assert "1,25 XOTVS a " + bia in r and "voltam para o contrato" in r and "Taxa da rede" in r, r
    foto(A, "8-conferir"); A.click("#b-v-assinar"); A.wait_for_selector("#v-passa:not([hidden])"); assert "1 de 2" in A.inner_text("#v-titulo"); foto(A, "9-assinada")
    prop = baixa(A, "#b-v-baixar"); assert not recebeu(bia)
    B.click("#b-c-abrir"); B.fill("#c-texto", prop.replace(":125000000:", ":1:").replace("125000000:" + bia, "290000000:" + bia)); B.click("#f-abrir button >> nth=0"); B.wait_for_timeout(1500)
    if B.is_visible("#b-v-assinar"):        # valor trocado: a assinatura de ana deixa de valer
        B.click("#b-v-assinar"); diz(B, "Erro"); B.click("#c-proposta [data-volta]"); B.click("#b-c-abrir")
    assert not recebeu(bia), "proposta adulterada foi paga"; ok("proposta adulterada nao e paga")
    B.fill("#c-texto", prop); B.click("#f-abrir button >> nth=0"); B.wait_for_selector("#b-v-assinar:visible"); assert "Já assinaram" in B.inner_text("#v-resumo")
    B.click("#b-v-assinar"); diz(B, "Enviado"); ate(B, lambda: ":125000000:" in recebeu(bia), "retirada nao foi paga"); ok("retirada com duas assinaturas paga pela tela")

    # tokens do contrato: ana prepara e assina na tela, bia assina no terminal com o mesmo arquivo
    def api(g, r, c): return g.evaluate("([r, c]) => api('POST', r, c)", [r, c])
    def tem(e, q): return f":{q}" in json.load(urllib.request.urlopen(f"{NO}/tokens/saldo/{e}"))["tokens"]
    v = A.evaluate("() => [['1.000'], ['12.345.678'], ['1,5'], ['1.5'], ['1000'], ['0.001']].map(x => paraFatias(x[0]))")
    assert v == [None, None, "150000000", "150000000", "100000000000", "100000"], v; ok("1.000 e recusado, nao vira 1")
    r = A.evaluate("d => Promise.all([...Array(12).keys()].map(i => api('POST', '/api/contrato', { condicao: `C1=1=${i + 1}=0=${d}`, nome: 'par ' + i })))", ana)
    assert all(x["ok"] for x in r), r; k = open(f"{tmp}/.advpp/keys/ana.contratos.txt").read(); assert all(f"C1=1={i + 1}=0={ana}|" in k for i in range(12)), k
    ok("12 contratos guardados ao mesmo tempo: nenhum se perde")
    livre = lambda: json.load(urllib.request.urlopen(NO + "/status"))["mempool"] == 0
    ate(A, livre, "fila"); r = api(A, "/api/token", {"op": "emitir", "simbolo": "VALE", "casas": "1", "quantidade": "500"}); assert r["ok"], r
    ate(A, lambda: tem(ana, 500) and livre(), "token nao emitido"); r = api(A, "/api/token", {"op": "transferir", "id": r["txid"][:36], "quantidade": "300", "destino": end}); assert r["ok"], r
    ate(A, lambda: tem(end, 300), "contrato sem token"); A.click("[data-ir=contratos]"); A.wait_for_selector("#c-lista >> text=30,0 VALE"); A.click("#c-lista button:text-is(\"Retirar\")")
    A.select_option("#p-oque", index=1); assert A.is_hidden("#p-tudo-r"); A.fill("#p-destino", bia); A.fill("#p-valor", "12,5"); A.click("#f-propor button >> text=Preparar"); A.wait_for_selector("#b-v-assinar:visible")
    r = A.inner_text("#v-resumo"); assert "Transfere 12,5 VALE para " + bia in r and "584f544b" not in r, r
    A.click("#b-v-assinar"); A.wait_for_selector("#v-passa:not([hidden])"); arq = tmp + "/prop.txt"; open(arq, "w").write(baixa(A, "#b-v-baixar") + "\n")
    def term(conf): return subprocess.run(["advplc", "run", "carteira.prw", "--db-path", tmp + "/t.db"], cwd=os.path.dirname(os.path.dirname(os.path.abspath(__file__))), capture_output=True, text=True,
        env={**os.environ, "XOTVS_ACAO": "assinar", "XOTVS_CARTEIRA": "bia", "XOTVS_NO": NO[7:], "XOTVS_ARQUIVO": arq, "XOTVS_CONFERE": conf}).stdout
    r = term(""); r = term(re.search("confere=([0-9a-f]{64})", r).group(1)); assert "enviado=" in r, r
    ate(A, lambda: tem(bia, 125) and tem(end, 175), "token nao saiu"); ok("tokens do contrato: uma assina na tela, outra no terminal, com o mesmo arquivo")

    # retirar tudo: sobra zero
    A.click("[data-ir=contratos]"); A.wait_for_selector("#c-lista >> text=1,7"); A.click("#c-lista button:text-is(\"Retirar\")"); A.click("#b-p-eu"); A.check("#p-tudo"); A.click("#f-propor button >> text=Preparar")
    A.wait_for_selector("#b-v-assinar:visible"); assert "voltam" not in A.inner_text("#v-resumo"); A.click("#b-v-assinar"); A.wait_for_selector("#v-passa:not([hidden])"); prop = baixa(A, "#b-v-baixar")
    B.click("[data-ir=contratos]"); B.click("#b-c-abrir"); B.fill("#c-texto", prop); B.click("#f-abrir button >> nth=0"); B.click("#b-v-assinar"); diz(B, "Enviado")
    soma = lambda e: sum(int(u.split(":")[2]) for u in re.findall(r"[0-9a-f]{64}:\d+:\d+", recebeu(e)))
    # A fatia que veio junto com os tokens fica: gasta-la custa mais em taxa do que ela vale.
    ate(B, lambda: soma(end) <= 1, "sobrou moeda no contrato"); print("      sobra em fatias:", soma(end)); ok("retirar tudo esvazia o contrato")

    # troca com segredo: bia recebe so com o segredo
    A.click("[data-ir=contratos]"); A.click("#b-c-novo"); A.click("text=Troca com segredo"); A.fill("#c-nome", "Troca"); A.fill("#c-outro", bia); A.fill("#c-data", str(date.today() + timedelta(days=3)))
    A.click("#b-c-criar"); A.wait_for_selector("#c-resumo:not([hidden])"); foto(A, "10-troca"); A.click("#b-c-criar"); diz(A, "guardado")
    it = A.locator("#c-lista .item", has_text="Troca"); seg = re.search(r"carteira: ([0-9a-f]{64})", it.inner_text()).group(1)
    it.locator("text=Colocar moedas").click(); et = A.input_value("[data-c=destino]"); A.fill("[data-c=valor]", "2"); A.click("#b-enviar"); A.click("#b-confirmar"); diz(A, "Enviado")
    ate(A, lambda: ":200000000:" in recebeu(et), "troca nao recebeu"); A.click("[data-ir=contratos]"); A.wait_for_selector("#c-lista >> text=2 XOTVS")
    with A.expect_download() as d: it.locator("text=Baixar contrato").click()
    ct = open(d.value.path()).read().strip(); assert seg not in ct, "o contrato vazou o segredo"
    it.locator("button:text-is(\"Retirar\")").click(); A.click("#b-p-eu"); A.check("#p-tudo"); A.click("#f-propor button >> text=Preparar"); A.wait_for_selector("#v-porque:not([hidden])"); assert A.is_hidden("#b-v-assinar")
    B.click("[data-ir=contratos]"); B.click("#b-c-abrir"); B.fill("#c-texto", ct); B.click("#f-abrir button >> nth=0"); B.fill("#g-nome", "Troca"); B.click("#f-guardar button"); diz(B, "guardado"); B.wait_for_selector("#c-lista >> text=2 XOTVS")
    B.locator("#c-lista .item", has_text="Troca").locator("button:text-is(\"Retirar\")").click(); B.click("#b-p-eu"); B.check("#p-tudo"); B.click("#f-propor button >> text=Preparar"); B.wait_for_selector("#v-seg:visible")
    B.fill("#v-seg", "0" * 64); B.click("#b-v-assinar"); diz(B, "não confere"); B.fill("#v-seg", seg); B.click("#b-v-assinar"); diz(B, "Enviado")
    ate(B, lambda: not recebeu(et), "troca nao foi paga"); ok("troca: antes da data so sai com o segredo")

    # heranca e trava: criadas e descritas; outras abas; tela estreita e modo escuro
    A.click("[data-ir=contratos]"); A.click("#b-c-novo"); A.click("text=Herança"); A.fill("#c-nome", "Herança"); A.fill("#c-outro", bia); A.fill("#c-data", str(date.today() + timedelta(days=365))); A.click("#b-c-criar"); A.wait_for_selector("#c-resumo:not([hidden])")
    r = A.inner_text("#c-resumo"); assert "Você pode retirar." in r and "a partir do bloco" in r, r
    A.click("text=Só depois de uma data"); A.click("#b-c-criar"); A.wait_for_selector("#c-resumo:not([hidden])"); assert "a partir do bloco" in A.inner_text("#c-resumo"); ok("heranca e trava descritas antes de criar")
    A.click("[data-ir=tokens]"); A.wait_for_selector("#b-emitir:visible"); foto(A, "11-tokens"); A.click("[data-ir=documentos]"); foto(A, "12-documentos")
    M = abre(18871, color_scheme="dark"); M.set_viewport_size({"width": 390, "height": 800}); foto(M, "13-celular"); M.click("[data-ir=contratos]"); M.wait_for_selector("#c-lista .item"); foto(M, "14-celular-contratos")
    assert M.evaluate("document.documentElement.scrollWidth <= innerWidth"), "rolagem lateral no celular"
    assert not erros, erros; ok("sem erro no navegador, sem rolagem lateral no celular"); b.close()
