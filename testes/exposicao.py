"""Tres perguntas sobre a exposicao do no (cenario_exposicao.sh). Nunca aponte para a rede real.
  exposicao.py site <no> <porta_site> <porta_interna> <programa_do_navegador>
      um site qualquer, aberto no navegador, manda pedidos ao no; a porta interna conta quem bateu nela
  exposicao.py lentos <porta_inicial> <quantos> <rede>   vizinhos que respondem no limite do tempo; imprime o pico de
      pedidos simultaneos do no
"""
import http.server, json, sys, threading, time

bateram = []


def servidor(porta, trata):
    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self): trata(self)
        do_POST = do_GET
        def log_message(self, *a): pass
    class S(http.server.ThreadingHTTPServer):
        daemon_threads = True; request_queue_size = 512
    s = S(("127.0.0.1", porta), H); threading.Thread(target=s.serve_forever, daemon=True).start()


def responde(h, corpo, tipo="application/json"):
    b = corpo.encode(); h.send_response(200); h.send_header("Content-Type", tipo); h.send_header("Content-Length", str(len(b))); h.end_headers(); h.wfile.write(b)


def site(no, porta, interna, prog):
    from playwright.sync_api import sync_playwright
    servidor(porta, lambda h: responde(h, "<title>site</title>", "text/html"))
    servidor(interna, lambda h: (bateram.append(h.path), responde(h, "{}")))
    manda = """async ([no, rota, corpo, tipo]) => { try { await fetch(no + rota, {method: "POST", mode: "no-cors", headers: {"Content-Type": tipo}, body: JSON.stringify(corpo)}); return "enviado"; } catch (e) { return "barrado"; } }"""
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=prog, args=["--no-sandbox", "--host-resolver-rules=MAP mau.exemplo 127.0.0.1"]); pg = b.new_page()
        # Outro site; e um nome do atacante apontado para o no, que o navegador trata como a propria pagina.
        for pagina, destino in ((f"http://127.0.0.1:{porta}/", no), (no.replace("127.0.0.1", "mau.exemplo") + "/", no.replace("127.0.0.1", "mau.exemplo"))):
            pg.goto(pagina)
            for i in range(10): pg.evaluate(manda, [destino, "/bloco", {"bloco": f"{i}|a|1|1|a|1"}, "text/plain"])
            pg.evaluate(manda, [destino, "/peers", {"peer": f"127.0.0.1:{interna}"}, "text/plain"])
        pg.goto(no + "/")
        propria = pg.evaluate("async () => (await (await fetch('/peers', {method: 'POST', body: '{\"peer\":\"x\"}'})).json()).erro")
        pg.goto(f"http://127.0.0.1:{porta}/")
        le = pg.evaluate("async no => { try { return (await (await fetch(no + '/peers')).json()).peers } catch (e) { return 'barrado' } }", no)
        pg.evaluate("""([no, corpo]) => { const f = document.createElement("form"); f.method = "POST"; f.enctype = "text/plain"; f.action = no + "/bloco";
            const i = document.createElement("input"); i.name = '{"bloco":"' + corpo + '","x":"'; i.value = '"}'; f.append(i); document.body.append(f); f.submit(); }""", [no, "a"])
        time.sleep(4); b.close()
    print(json.dumps({"sondou": len(bateram), "pagina_do_no": propria, "le_vizinhos": le}))


def lentos(ini, n, rede):
    trava, vivos, pico = threading.Lock(), 0, 0
    def trata(h):
        nonlocal vivos, pico
        h.rfile.read(int(h.headers.get("Content-Length", 0)))
        if h.path == "/status": return responde(h, json.dumps({"rede": rede, "esforco": 0, "altura": 0}))
        with trava:
            vivos += 1
            if vivos > pico: pico = vivos; print(pico, flush=True)
        time.sleep({"/bloco": 9.7, "/tx": 4.7}.get(h.path, 9.7))
        with trava: vivos -= 1
        try: responde(h, '{"ok":true,"peers":""}')
        except OSError: pass
    for p in range(ini, ini + n): servidor(p, trata)
    threading.Event().wait()


if sys.argv[1] == "site": site(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5])
else: lentos(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
