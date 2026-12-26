#!/bin/sh
# Muitos nos numa rede ruim: ida e volta de ~400 ms, variando, com 1% de perda. Cada no conhece so dois vizinhos,
# quatro mineram, um morre a forca e volta. No fim todos tem a mesma cadeia e a soma exata. Roda numa rede
# propria (unshare + tc), sem acesso a nada fora dela. Uso: sh testes/cenario_rede_lenta.sh [nos] [altura final]
[ "${DENTRO:-}" ] || {
    unshare -Urn sh -c 'ip link set lo up && tc qdisc add dev lo root netem delay 1ms' 2> /dev/null || { echo "PULADO cenario rede lenta (sem unshare/tc)"; exit 0; }
    DENTRO=1 exec unshare -Urn sh "$0" "$@"
}
. "$(dirname "$0")/lib.sh"
N=${1:-12}; ALT=${2:-20}
export XOTVS_BITS=18 XOTVS_CICLO=2   # um bloco a cada poucos segundos: com menos, o atraso da rede passa do intervalo entre blocos
ip link set lo up; tc qdisc add dev lo root netem delay 200ms 50ms loss 1% limit 100000
MIN=$(cart gerar mineira | kv endereco)
cat > "$TMP/rede.py" <<'P'
import json, os, sqlite3, subprocess, sys, time
n, fim, raiz, tmp, dono = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]
def end(i): return f"127.0.0.1:{19100 + i % n}"
def sobe(i):
    cfg = {"porta": 19100 + i, "eu": end(i), "peers": [end(i + 1), end(i + n // 3)], "endereco_minerador": dono, "minerar": i % (n // 4) == 0}
    json.dump(cfg, open(f"{tmp}/r{i}.json", "w"))
    return subprocess.Popen(["nice", "-n", "19", "advplc", "run", "xotvs.prw", "--db-path", f"{tmp}/r{i}.db"], cwd=raiz,
        env={**os.environ, "XOTVS_CONFIG": f"{tmp}/r{i}.json"}, stdout=open(f"{tmp}/r{i}.log", "a"), stderr=subprocess.STDOUT)
def sql(i, q): return sqlite3.connect(f"file:{tmp}/r{i}.db?mode=ro", uri=True, timeout=5).execute(q).fetchall()
def alturas():
    try: return [sql(i, "select max(altura) from cadeia")[0][0] or 0 for i in range(n)]
    except sqlite3.Error: return [0]
ps = [sobe(i) for i in range(n)]
try:
    t = time.time(); caiu = voltou = False
    while max(alturas()) < fim or not voltou:
        time.sleep(1); alt = max(alturas())
        assert time.time() - t < 150, ("minerou devagar demais", alt)
        if not caiu and alt >= fim * .4: ps[n // 4].kill(); ps[n // 4].wait(); caiu = True
        if caiu and not voltou and alt >= fim * .7: ps[n // 4] = sobe(n // 4); voltou = True
    # O que ja tem 3 blocos por cima em todos tem de ser igual em todos; espera quem voltou alcancar os outros.
    t2 = time.time()
    while max(a := alturas()) - min(a) > 3 and time.time() - t2 < 40: time.sleep(1)
    assert all(p.poll() is None for p in ps), "um no encerrou sozinho"
finally:
    for p in ps: p.kill()
    for p in ps: p.wait()
a = alturas(); h = min(a) - 3
assert max(a) - min(a) <= 3, ("alguem ficou para tras", a)
assert h >= 10, ("poucos blocos para provar algo", a)
assert len({sql(i, f"select hash from cadeia where altura = {h}")[0][0] for i in range(n)}) == 1, "cadeias diferentes"
for i in range(n):
    assert sql(i, "pragma quick_check")[0][0] == "ok", i
    assert sql(i, "select sum(valor) from utxo")[0][0] == a[i] * 5000000000, ("emissao", i)
lado = sql(0, "select count(*) from blocos")[0][0] - 1 - a[0]
print(f"OK    {n} nos, alturas {min(a)} a {max(a)}, mesma cadeia ate a {h}, {lado} blocos de ramo perdido, saldos exatos")
P
python3 "$TMP/rede.py" "$N" "$ALT" "$RAIZ" "$TMP" "$MIN" || { tail -n 3 "$TMP"/r*.log | head -40; falha "rede lenta"; }
echo "CENARIO REDE LENTA PASSOU"
