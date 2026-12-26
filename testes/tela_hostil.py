"""Propostas e sites mal-intencionados contra a carteira no navegador; e contrato restaurado de uma copia. Ver cenario_tela.sh."""
import sys, re, os, json, shutil, subprocess, urllib.request
from playwright.sync_api import sync_playwright
nav, tok, ana, bia, tmp, fotos = sys.argv[1:7]
NO, MAU, RAIZ = "http://127.0.0.1:18801", "ee" * 32, os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def ok(m): print("OK    " + m, flush=True)
def recebeu(e): return json.load(urllib.request.urlopen(f"{NO}/utxos/{e}"))["utxos"]
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=nav, args=["--no-sandbox", "--host-resolver-rules=MAP mau.exemplo 127.0.0.1"])
    erros = []
    def abre(porta):
        g = b.new_context().new_page(); g.on("pageerror", lambda e: erros.append(str(e))); g.on("dialog", lambda d: erros.append("dialogo: " + d.message))
        g.goto(f"http://127.0.0.1:{porta}/#{tok}"); g.wait_for_selector("#abas:not([hidden])"); return g
    def ate(g, f, m):
        for _ in range(60):
            if f(): return
            g.wait_for_timeout(1000)
        raise SystemExit("FALHA " + m)
    def api(g, r, c): return g.evaluate("([r, c]) => api('POST', r, c)", [r, c])
    A, B = abre(18871), abre(18872)
    cond = "C1=2=0=0=" + "=".join(sorted([ana, bia])) + "/1=900000=0=" + ana   # regra propria: a de tela.py ja tem sobras
    nome = "<img src=x onerror=alert(1)><b>Caixa</b>"
    r = api(A, "/api/contrato", {"condicao": cond, "nome": nome}); assert r["ok"], r; end = r["endereco"]
    r = api(A, "/api/pagar", {"pagamentos": end + ":300000000"}); assert r["ok"], r; ate(A, lambda: ":300000000:" in recebeu(end), "contrato sem moeda")
    A.click("[data-ir=contratos]"); A.wait_for_selector("#c-lista .item"); assert nome in A.inner_text("#c-lista") and not A.query_selector("#c-lista img"), "nome virou codigo"
    ok("nome de contrato com codigo HTML aparece como texto")

    def mostra(g, t):
        g.click("[data-ir=contratos]")
        if g.is_visible("#c-proposta [data-volta]"): g.click("#c-proposta [data-volta]")
        if g.is_visible("#b-c-abrir"): g.click("#b-c-abrir")
        g.fill("#c-texto", t); g.click("#f-abrir button >> nth=0"); g.wait_for_timeout(1500)
        return g.inner_text("#v-resumo") if g.is_visible("#b-v-assinar") else ""
    boa = api(B, "/api/propor", {"condicao": cond, "destino": bia, "valor": "100000000"})["proposta"]
    ent, sai, alt = boa.split("|"); ss = sai.split(";"); volta = int(ss[1].split(":")[0])
    # o golpista tira do troco e paga a si mesmo: a tela tem de mostrar a linha a mais, por inteiro
    r = mostra(A, f"{ent}|{ss[0]};90000000:{MAU};{volta - 90000000}:{end}|{alt}")
    assert "1 XOTVS a " + bia in r and "0,9 XOTVS a " + MAU in r and "voltam para o contrato" in r, r
    if fotos: A.screenshot(path=f"{fotos}/h1-desvio.png", full_page=True)
    ok("pagamento escondido no meio da proposta aparece com valor e endereco inteiros")
    r = mostra(A, f"{ent}|{ss[0]}|{alt}"); assert not r and "teto de 1 XOTVS" in A.inner_text("#msg"), r
    r = mostra(A, f"{ent}|{ss[0]};{volta - 90000000}:{end}|{alt}"); assert re.search(r"Taxa da rede: 0,9\d* XOTVS", r), r
    ok("troco desviado para a taxa: ate o teto a tela mostra inteira; acima dele a proposta e recusada")
    # assinatura de bia forjada: chave publica dela (e publica) e 4500 letras quaisquer
    cb = json.load(open(f"{tmp}/.advpp/keys/bia.public.json"))["public_key"]
    falsa = f"{ent.replace(cond + ':', cond + ':1=0=' + cb + 'A' * 4500)}|{sai}|{alt}"
    r = mostra(A, falsa); assert "Já assinaram" not in r and not r, "assinatura forjada apareceu como de verdade: " + r
    ok("assinatura forjada do outro dono: proposta recusada antes de mostrar")
    v = api(A, "/api/proposta", {"proposta": boa}); outra = boa.replace("100000000:" + bia, "100000000:" + MAU)
    r = api(A, "/api/assinar", {"proposta": outra, "confere": v["confere"], "alternativa": "1"}); assert not r["ok"] and r["erro"] == "confira", r
    ok("proposta trocada depois de mostrada: nao assina")

    # outro site, com o nome apontado para esta maquina (DNS rebinding), e moldura
    M = b.new_context().new_page(); M.goto("http://mau.exemplo:18871/"); assert tok not in M.content()
    r = M.evaluate("async t => { const f = async (h, m) => (await fetch('/api/' + (m === 'GET' ? 'estado' : 'pagar'), { method: m, headers: { 'Content-Type': 'application/json', ...h }, body: m === 'GET' ? undefined : '{}' })).status; return [await f({}, 'GET'), await f({}, 'POST'), await f({ 'X-Carteira-Token': 'ab' }, 'GET'), await f({ 'X-Carteira-Token': t }, 'POST')] }", tok)
    assert r == [403] * 4, r
    M.goto("about:blank"); r = M.evaluate("async () => { try { await fetch('http://127.0.0.1:18871/api/estado', { headers: { 'X-Carteira-Token': 'x' } }); return 'leu' } catch (e) { return 'bloqueado' } }"); assert r == "bloqueado", r
    M.goto("http://mau.exemplo:18871/qr.js"); M.set_content("<iframe src='http://127.0.0.1:18871/#" + tok + "' width=900 height=700></iframe>"); M.wait_for_timeout(1500)
    f = M.frames[1]; assert not f.is_visible("#abas") and not f.is_visible("body *"), "a carteira abriu dentro de outro site"
    ok("outro site nao le nem usa a carteira: nome apontado para ca, outra origem e moldura")

    # maquina nova, so com a copia da pasta de chaves
    novo = f"{tmp}/novo"; os.makedirs(f"{novo}/.advpp"); shutil.copytree(f"{tmp}/.advpp/keys", f"{novo}/.advpp/keys")
    pr = subprocess.Popen(["advplc", "run", "carteira_web.prw", "--db-path", f"{novo}/w.db"], cwd=RAIZ, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        env={**os.environ, "HOME": novo, "XOTVS_CARTEIRA": "ana", "XOTVS_NO": NO[7:], "XOTVS_TOKEN": tok, "XOTVS_PORTA": "18873"})
    try:
        for _ in range(20):
            try: urllib.request.urlopen("http://127.0.0.1:18873/", timeout=2); break
            except OSError: A.wait_for_timeout(500)
        N = abre(18873); N.click("[data-ir=contratos]"); N.wait_for_selector("#c-lista >> text=3 XOTVS")
        t = api(N, "/api/propor", {"condicao": cond, "destino": bia, "valor": "tudo"})["proposta"]; v = api(N, "/api/proposta", {"proposta": t})
        r = api(N, "/api/assinar", {"proposta": t, "confere": v["confere"], "alternativa": "1"}); assert r["feitas"] == 1, r
        v = api(B, "/api/proposta", {"proposta": r["proposta"]}); assert v["assinaram"] == [ana], v
        r = api(B, "/api/assinar", {"proposta": r["proposta"], "confere": v["confere"], "alternativa": "1"}); assert r["txid"], r
        ate(B, lambda: not recebeu(end), "retirada nao entrou")
    finally: pr.kill()
    ok("maquina nova com a copia da pasta de chaves: o contrato aparece e as moedas saem")
    assert not erros, erros; b.close()
