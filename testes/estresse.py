"""Carga para os cenarios de estresse (so biblioteca padrao). Nunca aponte para a rede real.
  estresse.py ler   <url> <segundos> <clientes> <rota>...      latencia e erros por rota
  estresse.py sujar <url> <segundos> <clientes>                escritas hostis de muitos IPs
  estresse.py txs   <arquivo> <url>...                         envia as txs (uma por linha) em rodizio
"""
import collections, json, random, sys, threading, time, urllib.request


def pede(url, corpo=None, ip=None, espera=30):
    cab = {"Content-Type": "application/json"}
    if ip:
        cab["CF-Connecting-IP"] = ip
    t = time.time()
    try:
        r = urllib.request.urlopen(urllib.request.Request(url, corpo, cab), timeout=espera)
        d = r.read()
        return time.time() - t, d
    except Exception as e:
        return time.time() - t, type(e).__name__


def em_paralelo(n, f):
    ts = [threading.Thread(target=f, args=(i,)) for i in range(n)]
    [t.start() for t in ts]
    [t.join() for t in ts]


def resumo(nome, tempos, erros, dur):
    tempos.sort()
    q = lambda p: tempos[min(len(tempos) - 1, int(len(tempos) * p))] * 1000 if tempos else -1
    print(f"{nome[:34]:34} {len(tempos)/dur:7.1f}/s  p50 {q(.5):6.0f} ms  p95 {q(.95):6.0f}  p99 {q(.99):6.0f}  max {q(1):6.0f}  erros {erros}", flush=True)


def ler(url, dur, n, rotas):
    T, E = collections.defaultdict(list), collections.Counter()
    fim = time.time() + dur

    def um(i):
        while time.time() < fim:
            r = random.choice(rotas)
            t, d = pede(url + r)
            if isinstance(d, str) or not d:
                E[r] += 1
            else:
                T[r].append(t)
    em_paralelo(n, um)
    for r in rotas:
        resumo(r, T[r], E[r], dur)
    resumo("TOTAL", sum(T.values(), []), sum(E.values()), dur)


def sujar(url, dur, n):
    R = collections.Counter()
    fim = time.time() + dur
    z = "0" * 64
    grande = json.dumps({"tx": "a" * 900000}).encode()

    def um(i):
        while time.time() < fim:
            ip = f"203.0.{random.randrange(256)}.{random.randrange(256)}"
            k = random.random()
            if k < .03:
                rota, c = "/tx", grande
            elif k < .5:
                rota, c = "/tx", json.dumps({"tx": f"{random.getrandbits(256):064x}:0:{'ab'*2000}:{'cd'*3000};1:{z}|0"}).encode()
            elif k < .9:
                rota, c = "/bloco", json.dumps({"bloco": f"{random.randrange(20000)}|{random.getrandbits(256):064x}|20261225000000|25|{z}|{random.randrange(10**6)}"}).encode()
            else:
                rota, c = "/peers", json.dumps({"peer": f"203.0.113.{random.randrange(256)}:80"}).encode()
            t, d = pede(url + rota, c, ip)
            try:
                j = json.loads(d)
                R["aceito na fila" if j.get("ok") else j.get("erro")] += 1
            except Exception:
                R["ERRO " + (d if isinstance(d, str) else repr(d[:60]))] += 1
    em_paralelo(n, um)
    print("respostas:", dict(R))


def txs(arq, urls):
    L = [l.strip() for l in open(arq) if l.strip()]
    R, pos, trava = collections.Counter(), iter(range(len(L))), threading.Lock()
    t0 = time.time()

    def um(_):
        while True:
            with trava:
                i = next(pos, None)
            if i is None:
                return
            c = json.dumps({"tx": L[i]}).encode()
            for tenta in range(200):
                _, d = pede(urls[(i + tenta) % len(urls)] + "/tx", c)
                r = "caiu" if isinstance(d, str) else ("ok" if json.loads(d).get("ok") else json.loads(d).get("erro"))
                R[r] += 1
                if r == "ok":
                    break
                time.sleep(.1)
    em_paralelo(8, um)
    print(f"{len(L)} txs entregues em {time.time()-t0:.1f}s, respostas {dict(R)}", flush=True)


a = sys.argv
if a[1] == "ler":
    ler(a[2], float(a[3]), int(a[4]), a[5:])
elif a[1] == "sujar":
    sujar(a[2], float(a[3]), int(a[4]))
elif a[1] == "txs":
    txs(a[2], a[3:])
else:
    sys.exit(__doc__)
