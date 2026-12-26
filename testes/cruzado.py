#!/usr/bin/env python3
"""Teste cruzado: quatro carteiras usam tudo o que a rede oferece, cada uma com todas as outras, e cada
saldo e conferido fatia por fatia contra a conta feita aqui.

  XOTVS_NO         no usado pelas carteiras        XOTVS_NO2     outro no, que tem de concordar
  XOTVS_PASTA      onde ficam chaves e registro (as chaves nao sao apagadas)
  XOTVS_BANCA      nome da carteira que da as moedas, XOTVS_BANCA_HOME e XOTVS_BANCA_SENHA (arquivo)
  XOTVS_COTA       XOTVS para cada carteira        XOTVS_DEVOLVE=1  no fim devolve tudo a banca
Contratos sao exercitados se a rede ja os aceita; antes da ativacao, confere que sao recusados."""
import hashlib, itertools, json, os, re, secrets, subprocess, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NO, NO2 = os.environ["XOTVS_NO"], os.environ.get("XOTVS_NO2", "")
PASTA = os.environ["XOTVS_PASTA"]; COTA = int(float(os.environ.get("XOTVS_COTA", "5")) * 1e8)
BANCA, BANCA_HOME = os.environ["XOTVS_BANCA"], os.environ["XOTVS_BANCA_HOME"]
BANCA_SENHA = open(os.environ["XOTVS_BANCA_SENHA"]).read().strip("\n")
N = ["ana", "bia", "caio", "dora"]; PASSO = 1 if "127.0.0.1" in NO else 15
os.makedirs(PASTA, mode=0o700, exist_ok=True)
if not os.path.exists(PASTA + "/senha"):
    with open(os.open(PASTA + "/senha", os.O_WRONLY | os.O_CREAT, 0o600), "w") as f: f.write(secrets.token_hex(16))
SENHA = open(PASTA + "/senha").read()
reg = open(PASTA + "/registro.txt", "a", buffering=1); feitos = 0
def diz(t): print(t, flush=True); reg.write(time.strftime("%F %T ") + t + "\n")
def ok(t): global feitos; feitos += 1; diz("OK    " + t)
def exige(c, t):
    if not c: diz("FALHA " + t); sys.exit(1)
def url(no): return no if no.startswith("http") else "http://" + no
def le(rota, no=None, corpo=None):
    for i in range(6):
        try:
            q = urllib.request.Request(url(no or NO) + rota, corpo and json.dumps(corpo).encode(), {"Content-Type": "application/json", "User-Agent": "curl/8"})
            r = json.load(urllib.request.urlopen(q, timeout=20))
            if r.get("erro") != "limite" or corpo: return r
        except (OSError, ValueError) as e: r = e
        time.sleep(3 + 3 * i)
    raise SystemExit(f"FALHA consulta {rota}: {r}")
def cart(acao, quem, **v):
    """cart1, insistindo quando o no publico pede calma."""
    for i in range(6):
        r = cart1(acao, quem, **v)
        if r.get("erro") not in ("no_indisponivel", "limite", "ocupado"): return r
        time.sleep(5 + 5 * i)
    return r
def cart1(acao, quem, **v):
    """Roda a carteira de terminal: {chave: ultimo valor}, com 'erro' se recusou."""
    banca = quem == BANCA
    amb = {k: x for k, x in os.environ.items() if not k.startswith("XOTVS_") and not k.endswith("PQ_PASS")}
    amb.update(HOME=BANCA_HOME if banca else PASTA, TZ="UTC", XOTVS_NO=NO, XOTVS_ACAO=acao, XOTVS_CARTEIRA=quem)
    amb[quem.upper() + "_PQ_PASS"] = v.pop("senha", BANCA_SENHA if banca else SENHA)
    amb.update({"XOTVS_" + k.upper(): str(x) for k, x in v.items()})
    p = subprocess.run(["advplc", "run", "carteira.prw", "--db-path", f"{PASTA}/{quem}.db"], cwd=RAIZ, env=amb, capture_output=True, text=True)
    d = dict(l.split("=", 1) for l in p.stdout.splitlines() if re.match(r"[a-z_]+=", l))
    exige(d or p.returncode == 0, f"{acao} de {quem} sem resposta: {p.stdout[-300:]}{p.stderr[-300:]}")
    if "erro" in d and p.returncode == 0: exige(False, f"{acao} de {quem}: erro com codigo de saida 0")
    return d
todas = []
def manda(acao, quem, **v):
    r = cart(acao, quem, **v); exige("enviado" in r, f"{acao} de {quem}: {r}"); todas.append(r["enviado"]); saldo[quem] -= int(r.get("taxa", 0)); return r
def recusa(cod, acao, quem, **v):
    r = cart(acao, quem, **v); exige(r.get("erro") == cod, f"{acao} de {quem} devia recusar com {cod}: {r}")
def junto(f, xs):
    with ThreadPoolExecutor(4) as p: return list(p.map(f, xs))
def firma(*ids):
    """Espera as transacoes entrarem num bloco e os indices do no alcancarem esse bloco."""
    alt = 0
    for t in ids or list(todas):
        for _ in range(1200 // PASSO):
            r = le("/tx/" + t)
            if r.get("estado") == "confirmada": break
            time.sleep(PASSO)
        exige(r.get("estado") == "confirmada", f"transacao {t} nao entrou: {r}"); alt = max(alt, int(r["altura"]))
    while le("/tokens/saldo/" + E["ana"])["indexado"] < alt or le("/tx/" + t)["indexado"] < alt: time.sleep(PASSO)
def utxos(e, no=None): return [x.split(":") for x in le("/utxos/" + e, no)["utxos"].split(",") if x]
def tem(e, no=None): return sum(int(u[2]) for u in utxos(e, no))
def tokens(e, no=None): return {t.split(":")[0]: int(t.split(":")[3]) for t in le("/tokens/saldo/" + e, no)["tokens"].split(",") if t}
def confere(oque):
    for q in N: exige(tem(E[q]) == saldo[q], f"{oque}: saldo de {q} {tem(E[q])}, conta {saldo[q]}")
    for q in N:
        esp = {k: v[q] for k, v in tok.items() if v.get(q)}; exige(tokens(E[q]) == esp, f"{oque}: tokens de {q} {tokens(E[q])}, conta {esp}")
def altura(): return int(le("/status")["altura"])

# ------------------------------------------------------------------ carteiras e moeda
st = le("/status"); diz(f"rede {st['rede']}, bloco {int(st['altura'])}, no {st['versao']}, contratos a partir do bloco {int(st['condicoes'])}")
E = {q: (cart("endereco", q) if os.path.exists(f"{PASTA}/.advpp/keys/{q}.private.json") else cart("gerar", q))["endereco"] for q in N}
E[BANCA] = cart("endereco", BANCA)["endereco"]; saldo = {q: tem(E[q]) for q in N}; saldo[BANCA] = 0; tok = {}
exige(not any(saldo.values()), "as carteiras de teste ja tem saldo: use outra pasta"); exige(len(set(E.values())) == 5, "enderecos repetidos")
for q in N: diz(f"      {q} {E[q]}")
recusa("saldo_insuficiente", "enviar", "ana", destino=E["bia"], valor=1); recusa("chave_existe", "gerar", "ana"); ok("carteira vazia nao paga; chave existente nao e sobrescrita")
T0 = manda("pagar", BANCA, pagamentos=",".join(f"{E[q]}:{COTA}" for q in N))["enviado"]; firma(T0)
for q in N: saldo[q] += COTA
confere("banca"); ok(f"banca pagou {COTA / 1e8:g} XOTVS a cada uma das 4 numa transacao so")
V = {(a, b): 1000000 * (i + 1) + 7 * i for i, (a, b) in enumerate(itertools.permutations(N, 2))}
junto(lambda a: manda("pagar", a, pagamentos=",".join(f"{E[b]}:{V[a, b]}" for b in N if b != a)), N); firma(*todas[-4:])
for (a, b), v in V.items(): saldo[a] -= v; saldo[b] += v
confere("cruzado"); ok("moeda: 12 pagamentos cruzados, cada carteira a todas as outras, saldos exatos")
manda("enviar", "ana", destino=E["ana"], valor=12345); firma(todas[-1]); confere("para si"); ok("pagar a si mesmo nao cria nem perde moeda")
for v, c in [("0", "valor_invalido"), ("-5", "valor_invalido"), ("1.5", "valor_invalido"), ("1e8", "valor_invalido"), (str(10 ** 15), "valor_invalido"), (str(10 ** 14), "saldo_insuficiente"), (str(saldo["ana"] + 1), "saldo_insuficiente")]: recusa(c, "enviar", "ana", destino=E["bia"], valor=v)
for d in ["", "abc", E["bia"].upper(), E["bia"][:-1], E["bia"] + "0"]: recusa("destino_invalido", "enviar", "ana", destino=d, valor=1)
recusa("destino_invalido", "pagar", "ana", pagamentos=f"{E['bia']}:5,xx:5"); recusa("pagamentos_invalidos", "pagar", "ana", pagamentos=",".join([E["bia"] + ":1"] * 101))
r = cart("enviar", "ana", destino=E["bia"], valor=1, senha="errada"); exige("enviado" not in r, f"senha errada enviou: {r}")
confere("recusas"); ok("15 pedidos invalidos e senha errada recusados sem mexer em saldo")
# Duas vezes a mesma moeda: no maximo uma vale, e a conta fecha com as que entraram.
r = [cart("enviar", "dora", destino=E[q], valor=saldo["dora"] // 2 + 100000) for q in ("ana", "bia")]; v = saldo["dora"] // 2 + 100000
ids = [x["enviado"] for x in r if "enviado" in x]; exige(ids, f"nenhum dos dois envios foi aceito: {r}"); firma(ids[0]); time.sleep(3)
foi = [i for i, x in enumerate(r) if "enviado" in x and le("/tx/" + x["enviado"]).get("estado") == "confirmada"]; exige(foi == [0], f"gasto duplo: {foi} {r}")
saldo["dora"] -= v + int(r[0].get("taxa", 0)); saldo["ana"] += v; confere("gasto duplo"); todas.append(ids[0]); ok("gastar duas vezes a mesma moeda: so a primeira vale")

# ------------------------------------------------------------------ tokens
S = secrets.token_hex(3).upper(); casas = dict(zip(N, (0, 2, 8, 0))); simb = {q: "TST" + S + ("D" if q != "caio" else "C") for q in N}
def emite(q): r = manda("emitir", q, simbolo=simb[q], casas=casas[q], quantidade=1000000); return q, r["id_token"], r["enviado"]
K = {}
for q, k, _ in junto(emite, N): K[q] = k; tok[k] = {q: 1000000}; saldo[q] -= 1      # a fatia da saida que leva o comando
firma(*todas[-4:]); confere("emitir"); exige(len(set(K.values())) == 4, "id de token repetido")
rep = {q for q in N if K[q] in le("/tokens/saldo/" + E[q])["repetidos"]}; exige(len(rep) == 2 and "caio" not in rep, f"aviso de simbolo repetido: {rep}"); ok("tokens: 4 emitidos; de 3 com o mesmo simbolo, os 2 mais novos sao avisados")
for i in (1, 2, 3):      # cada rodada, todas transferem ao mesmo tempo, cada uma o seu, a uma pessoa diferente
    P = [(N[j], N[(j + i) % 4], 1000 * i + j) for j in range(4)]
    junto(lambda p: manda("transferir", p[0], id_token=K[p[0]], quantidade=p[2], destino=E[p[1]]), P); firma(*todas[-4:])
    for a, b, n in P: tok[K[a]][a] -= n; tok[K[a]][b] = tok[K[a]].get(b, 0) + n; saldo[a] -= 2; saldo[b] += 1
    confere(f"tokens, rodada {i}")
ok("tokens: 12 transferencias cruzadas, saldos exatos")
P = [(N[j], N[(j + 1) % 4]) for j in range(4)]       # queima o que recebeu de outra pessoa
junto(lambda p: manda("queimar", p[1], id_token=K[p[0]], quantidade=100), P); firma(*todas[-4:])
for a, b in P: tok[K[a]][b] -= 100; saldo[b] -= 1
confere("queimar")
for q in N: t = le("/tokens/" + K[q]); exige((t["emitido"], t["queimado"], t["emissor"]) == ("1000000", "100", E[q]) and sum(tok[K[q]].values()) == 999900, f"ficha do token de {q}: {t}")
ok("tokens: queima de quem recebeu; emitido - queimado = soma dos donos")
recusa("saldo_token_insuficiente", "transferir", "bia", id_token=K["ana"], quantidade=10 ** 6, destino=E["ana"]); recusa("saldo_token_insuficiente", "queimar", "bia", id_token="f" * 36, quantidade=1)
recusa("quantidade_invalida", "transferir", "ana", id_token=K["ana"], quantidade=0, destino=E["bia"]); recusa("destino_invalido", "transferir", "ana", id_token=K["ana"], quantidade=1, destino="x")
for s, c in [("AB", 0), ("abc", 0), ("ABCDEFGHIJKLM", 0), ("ABC", 9), ("A-C", 0)]: recusa("simbolo_invalido", "emitir", "ana", simbolo=s, casas=c, quantidade=1)
confere("recusas de token"); ok("tokens: 9 pedidos invalidos recusados")

# ------------------------------------------------------------------ documentos
D = {q: hashlib.sha256(f"documento de {q} {S}".encode()).hexdigest() for q in N}
recusa("sem_registro", "documento", "ana", hash=D["ana"]); junto(lambda q: manda("registrar", q, hash=D[q]), N); firma(*todas[-4:])
for q in N: saldo[q] -= 1
dt = dict(zip(N, junto(lambda q: cart("documento", N[(N.index(q) + 1) % 4], hash=D[q]), N))); exige(all(int(dt[q].get("altura", 0)) > 0 for q in N), f"documentos: {dt}")
manda("registrar", "bia", hash=D["ana"]); firma(todas[-1]); saldo["bia"] -= 1; exige(cart("documento", "caio", hash=D["ana"])["txid"] == dt["ana"]["txid"], "registro repetido tomou o lugar do primeiro")
confere("documentos"); ok("documentos: 4 registrados, conferidos por outra carteira; registrar de novo nao muda a primeira data")

# ------------------------------------------------------------------ contratos
def jun(*q): return "=".join(sorted(E[x] for x in q))
def paga(quem, *pares):
    manda("pagar", quem, pagamentos=",".join(f"{e}:{v}" for e, v in pares)); firma(todas[-1]); saldo[quem] -= sum(v for _, v in pares)
class Contrato:
    n = 0
    def __init__(s, cond): s.c = cond; s.e = cart("condicao", "ana", condicao=cond)["endereco_condicao"]; exige(s.e == hashlib.sha256(("condicao|" + cond).encode()).hexdigest(), "endereco da condicao")
    def propoe(s, para, valor="", **v):
        Contrato.n += 1; s.arq = f"{PASTA}/prop{Contrato.n}.txt"; r = cart("propor", "dora", condicao=s.c, arquivo=s.arq, destino=para, valor=valor, **v); exige("proposta" in r, f"propor: {r}"); return s
    def assina(s, quem, alt="", seg=""):
        r = cart("assinar", quem, arquivo=s.arq); exige(r.get("erro") == "confira", f"assinou sem conferir: {r}")
        r = cart("assinar", quem, arquivo=s.arq, confere=r["confere"], alternativa=alt, segredo=seg)
        if "enviado" in r: todas.append(r["enviado"]); s.taxa = int(r["taxa"])
        return r
    def saca(s, para, valor, *quem, alt="", seg="", **v):
        """Saque completo: so a ultima assinatura envia. Devolve quanto chegou ao destino."""
        s.propoe(para, valor, **v); antes, dest = tem(s.e), tem(para)
        for i, q in enumerate(quem):
            r = s.assina(q, alt, seg); exige(("enviado" in r) == (i == len(quem) - 1), f"assinatura {i + 1} de {len(quem)}: {r}")
        firma(r["enviado"]); veio = tem(para) - dest; exige(antes - tem(s.e) == veio + s.taxa + (1 if v else 0), f"conta do contrato: {antes} -> {tem(s.e)}, chegou {veio}, taxa {s.taxa}"); return veio
    def nega(s, cod, para, quem, alt="", seg=""):
        r = s.propoe(para, 1000000).assina(quem, alt, seg); exige(r.get("erro") == cod and "enviado" not in r, f"{quem} devia ser recusado com {cod}: {r}")
if not (st["condicoes"] and altura() + 1 >= st["condicoes"]):
    recusa("condicoes_desligadas", "condicao", "ana", condicao="C1=1=0=0=" + E["bia"]); recusa("condicoes_desligadas", "propor", "ana", condicao="C1=1=0=0=" + E["bia"], destino=E["ana"], valor=1, arquivo=PASTA + "/x")
    ok("contratos: antes do bloco de ativacao a carteira recusa criar e propor")
else:
    M = COTA // 40
    for c in ["", "C1=", "C2=1=0=0=" + E["ana"], "C1=2=0=0=" + E["ana"], "C1=0=0=0=" + E["ana"], "C1=1=0=0=" + "=".join(sorted([E["ana"], E["bia"]], reverse=True)), "C1=1=0=0=" + E["ana"].upper(), "C1=1=-1=0=" + E["ana"], "C1=1=0=xx=" + E["ana"], "C1=" + "/".join(["1=0=0=" + E["ana"]] * 5), "C1=1=0=0=" + "=".join(sorted(hashlib.sha256(bytes([i])).hexdigest() for i in range(11)))]:
        recusa("condicao_invalida", "condicao", "ana", condicao=c)
    ok("contratos: 11 textos malformados recusados")
    sg = secrets.token_hex(32); hs = hashlib.sha256(sg.encode()).hexdigest(); H = altura() + int(os.environ.get("XOTVS_TRAVA", "110"))
    g12, g23, g44 = Contrato("C1=1=0=0=" + jun("ana", "bia")), Contrato("C1=2=0=0=" + jun("ana", "bia", "caio")), Contrato("C1=4=0=0=" + jun(*N))
    trava = Contrato(f"C1=1={H}=0={E['caio']}"); her = Contrato(f"C1=1=0=0={E['ana']}/1={H}=0={E['bia']}"); her2 = Contrato(f"C1=1=0=0={E['ana']}/1={H + 100000}=0={E['bia']}")
    tro, tro2 = (Contrato(f"C1=1=0={h}={E['bia']}/1={H}=0={E['ana']}") for h in (hs, hashlib.sha256(b"outro").hexdigest()))
    mix = Contrato(f"C1=2=0=0={jun('ana', 'bia')}/1={H}=0={E['caio']}/1=0={hs}={E['dora']}/3=0=0={jun('bia', 'caio', 'dora')}")
    for q, cs in (("ana", (her, tro, tro2)), ("bia", (g12, trava)), ("caio", (g23, mix)), ("dora", (g44,))): paga(q, *[(c.e, 2 * M) for c in cs])
    confere("contratos pagos"); ok(f"contratos: 8 criados e pagos por carteiras diferentes; travas ate o bloco {H}")
    exige(altura() < H - 40, "rede rapida demais: aumente XOTVS_TRAVA")
    trava.nega("cedo", E["caio"], "caio"); her.nega("cedo", E["bia"], "bia", "2"); tro.nega("cedo", E["ana"], "ana", "2"); mix.nega("cedo", E["caio"], "caio", "2"); ok("trava, heranca, troca e alternativa: ninguem retira antes do bloco")
    trava.nega("fora_da_condicao", E["bia"], "bia"); g12.nega("fora_da_condicao", E["dora"], "dora"); her.nega("fora_da_condicao", E["bia"], "bia", "1"); g12.nega("alternativa_invalida", E["ana"], "ana", "2"); ok("quem nao faz parte da regra nao assina")
    tro.nega("segredo", E["bia"], "bia", "1", "0" * 64); tro.nega("segredo", E["bia"], "bia", "1"); g12.nega("segredo", E["ana"], "ana", "1", sg); ok("troca: segredo errado, ausente ou sobrando e recusado")
    def entra(q, v): saldo[q] += v
    entra("dora", g12.saca(E["dora"], M, "bia")); entra("bia", g23.saca(E["bia"], M, "caio", "ana")); entra("ana", g44.saca(E["ana"], M, *N[::-1])); entra("caio", mix.saca(E["caio"], M // 2, "dora", "bia", "caio", alt="4")); entra("dora", mix.saca(E["dora"], M // 2, "dora", alt="3", seg=sg))
    confere("grupos"); ok("grupos 1 de 2, 2 de 3, 4 de 4, 3 de 3 e alternativa com segredo: pagos em qualquer ordem de assinatura, troco volta ao contrato")
    entra("bia", tro.saca(E["bia"], "tudo", "bia", alt="1", seg=sg)); exige(tem(tro.e) == 0, "sobrou na troca"); confere("troca"); ok("troca: segredo certo leva tudo")
    her.saca(her2.e, "tudo", "ana", alt="1"); exige(tem(her.e) == 0 and tem(her2.e) > M, "renovar heranca"); ok("heranca renovada: de um contrato direto para outro")
    paga("dora", (her.e, 2 * M)); entra("ana", her.saca(E["ana"], M, "ana", alt="1")); confere("dona da heranca"); ok("heranca: a dona usa antes da data")
    # proposta adulterada depois de completa, direto no no; e proposta de moeda ja gasta
    g12.propoe(E["ana"], M // 2); r = g12.assina("ana"); exige("enviado" in r, str(r)); bom = open(g12.arq).read().strip(); mau = bom.replace(E["ana"] + ",", E["dora"] + ",").replace(f"{M // 2}:{E['ana']}", f"{M // 2}:{E['dora']}"); exige(mau != bom, "nao adulterei")
    le("/tx", corpo={"tx": mau, "origem": ""}); firma(r["enviado"]); entra("ana", M // 2); confere("adulterada"); le("/tx", corpo={"tx": bom, "origem": ""}); r = cart("assinar", "bia", arquivo=g12.arq); exige(r.get("erro") == "entrada_estranha", f"proposta ja paga: {r}"); ok("proposta adulterada nao paga; proposta ja paga nao serve de novo")
    # tokens dentro de contrato
    k = K["caio"]; manda("transferir", "caio", id_token=k, quantidade=5000, destino=g23.e); firma(todas[-1]); saldo["caio"] -= 2; tok[k]["caio"] -= 5000; exige(tokens(g23.e) == {k: 5000}, "contrato sem token")
    r = cart("propor", "ana", condicao=g23.c, arquivo=PASTA + "/x", destino=E["dora"], id_token=k, quantidade=5001); exige(r.get("erro") == "saldo_token_insuficiente", f"token a mais: {r}")
    entra("dora", g23.saca(E["dora"], "", "ana", "bia", id_token=k, quantidade=1234)); tok[k]["dora"] = tok[k].get("dora", 0) + 1234; exige(tokens(g23.e) == {k: 3766}, "token do contrato"); confere("token em contrato"); ok("tokens de contrato 2 de 3: entram, saem com duas assinaturas, e nao saem a mais")
    # muitas entradas
    for q in N: paga(q, (g12.e, M // 5), (g12.e, M // 7), (g12.e, M // 9))
    n = len(utxos(g12.e)); entra("caio", g12.saca(E["caio"], "tudo", "bia")); exige(tem(g12.e) == 0, "sobrou no grupo"); confere("muitas entradas"); ok(f"retirar tudo juntando {n} depositos de 4 pessoas")
    diz(f"      bloco {altura()}, esperando o {H}")
    while altura() + 1 < H: time.sleep(PASSO)
    entra("caio", trava.saca(E["caio"], "tudo", "caio")); entra("bia", her.saca(E["bia"], "tudo", "bia", alt="2")); entra("ana", tro2.saca(E["ana"], "tudo", "ana", alt="2")); entra("caio", mix.saca(E["caio"], "tudo", "caio", alt="2"))
    exige(not any(tem(c.e) for c in (trava, her, tro2, mix)), "sobrou em contrato vencido"); confere("depois da data"); ok("depois do bloco: trava abre, herdeira recebe, troca nao feita volta, alternativa por altura paga")
    her2.nega("cedo", E["bia"], "bia", "2"); entra("ana", her2.saca(E["ana"], "tudo", "ana", alt="1")); ok("heranca renovada continua fechada para a herdeira")
    entra("ana", g23.saca(E["ana"], "tudo", "bia", "caio")); entra("bia", g44.saca(E["bia"], "tudo", *N)); confere("fim dos contratos"); ok("todos os contratos esvaziados; saldos exatos")

# ------------------------------------------------------------------ historico e segundo no
def movimentos(e):
    soma, prox, ids = 0, "", set()
    while True:
        r = le(f"/historico/{e}" + (f"?antes={prox}" if prox else ""))
        for m in filter(None, r["movimentos"].split(",")): m = m.split(":"); soma += int(m[4]) - int(m[5]); ids.add(m[3])
        prox = r["proximo"]
        if not prox: return soma, ids
vistos = set()
for q in N: s, ids = movimentos(E[q]); vistos |= ids; exige(s == saldo[q], f"historico de {q} soma {s}, saldo {saldo[q]}")
exige(set(todas) <= vistos | {t for t in todas if le('/tx/' + t).get('estado') == 'confirmada'}, "transacao sumiu"); ok(f"historico: recebido - gasto = saldo nas 4 carteiras; {len(set(todas))} transacoes consultadas")
if os.environ.get("XOTVS_DEVOLVE") == "1":
    for q in N:
        taxa = 0
        if saldo[q]: r = cart("enviar", q, destino=E[BANCA], valor=saldo[q]); exige("enviado" in r, f"devolver de {q}: {r}"); todas.append(r["enviado"]); saldo[q] = 0
    firma(*todas[-4:]); confere("devolucao"); ok("moedas devolvidas a banca; carteiras zeradas, tokens continuam com as donas")
if NO2:
    alvo = altura()
    while int(le("/status", NO2)["altura"]) < alvo or le("/tokens/saldo/" + E["ana"], NO2)["indexado"] < alvo: time.sleep(PASSO)
    for q in N: exige(tem(E[q], NO2) == saldo[q] and tokens(E[q], NO2) == tokens(E[q]), f"segundo no diverge em {q}")
    ok("segundo no: mesmos saldos e tokens")
json.dump({"rede": st["rede"], "enderecos": {q: E[q] for q in N}, "tokens": K, "transacoes": todas, "bloco_final": altura()}, open(PASTA + "/resultado.json", "w"), indent=1)
diz(f"CRUZADO PASSOU: {feitos} grupos de provas, {len(todas)} transacoes, bloco {altura()}")
