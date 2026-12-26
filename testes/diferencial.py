"""Corpus diferencial: gera blocos validos e invalidos, anota o veredito do validador em Python (revisao_cadeia.py) e
compara com o do no. Assinatura trocada por uma de mentira, igual nos dois lados: a de verdade tem provas proprias.
gera <semente> <casos> <arquivo> | compara <arquivo> <vereditos>"""
import collections, json, random, sys
from datetime import datetime, timedelta
import revisao_cadeia as R

COND, BITS = 6, 4
sha = R.sha
CH = {n: (sha("chave" + n) * 42)[:2648] for n in "abcdefgh"}
END = {n: sha(R.ALGORITMO + "|" + c) for n, c in CH.items()}
DONO = {e: n for n, e in END.items()}
ass = lambda chave, ident: (sha(chave + "|" + ident) * 71)[:4500]
SEG = sha("segredo"); HSEG = sha(SEG)
def alt(m, a, s, quem): return "=".join([str(m), str(a), s] + sorted(END[q] for q in quem))
ab = sorted([END["a"], END["b"]])
CONDS = ["C1=" + "/".join(x) for x in (
    [alt(1, 0, "0", "a")], [alt(2, 0, "0", "ab")], [alt(2, 0, "0", "abc")], [alt(3, 0, "0", "abcdefgh")],
    [alt(1, 14, "0", "a")], [alt(1, 0, HSEG, "b"), alt(1, 12, "0", "a")], [alt(2, 0, "0", "ab"), alt(1, 25, "0", "c"), alt(1, 0, HSEG, "d"), alt(4, 0, "0", "efgh")])]
RUINS = ["C1=" + x for x in ("", "1=0=0", "0=0=0=" + ab[0], "3=0=0=" + "=".join(ab), "2=0=0=" + "=".join(ab[::-1]), "2=0=0=" + ab[0] + "=" + ab[0],
    "1=0=1=" + ab[0], "1=x=0=" + ab[0], "1==0=" + ab[0], "01=00=0=" + ab[0], "1=0=0=" + ab[0].upper(), "1=0=0=" + ab[0] + "=", "1=0=0=" + ab[0] + "/",
    "/".join(["1=0=0=" + ab[0]] * 5), "1=0=0=" + "=".join(sorted([sha(str(i)) for i in range(10)] + [ab[0]])), "1=0=0=" + "=".join(sorted([sha(str(i)) for i in range(9)] + [ab[0]])),
    "1=9999999999999999=0=" + ab[0], "1=0=" + HSEG.upper() + "=" + ab[0], "1.0=0=0=" + ab[0], "1=-1=0=" + ab[0], "1=0=0=" + ab[0] + "/1=0=0=" + ab[0])]
CDONO = {sha("condicao|" + c): c for c in CONDS + RUINS}

def gera(semente, casos, saida):
    r = random.Random(semente); rede = f"local-{BITS}"
    v = R.Verificador(rede, R.genese(rede, BITS), bits=BITS, condicoes=COND, verificar=lambda c, m, a: a == ass(c, m))
    v.adiciona(v.genese); linhas, esperado, hora = [], [], datetime(2026, 12, 7)

    def prova(cond, ident, h, m):
        alts = [a.split("=") for a in cond[3:].split("/")]; n = 0 if m[:2] == "t_" else r.randrange(len(alts)) if r.random() < .3 else max([i for i, a in enumerate(alts) if len(a) > 3 and a[1].isdigit() and int(a[1]) <= h] or [0])
        a = alts[n]; q = int(a[0]) if a[0].isdigit() and int(a[0]) < 12 else 1
        quem = [e for e in a[3:] if e in DONO]
        quem = sorted(r.sample(quem, min(q, len(quem)))) if quem else ab[:1]
        seg = SEG if len(a) > 2 and a[2] not in "01" else "0"; k = str(n + 1)
        if m == "p_menos": quem = quem[1:]
        if m == "p_mais": quem = sorted(quem + [END["h"]])
        if m == "p_repete": quem = quem[:1] * max(2, len(quem))
        if m == "p_ordem": quem = quem[::-1]
        if m == "t_segredo": seg = sha("x")
        if m == "p_segredo": seg = r.choice(["0", "", sha("x"), SEG.upper(), SEG[:-1], SEG])
        if m == "p_alt": k = r.choice(["0", "5", "01", "", "a", str(r.randint(1, 4)), "+1", " 1"])
        t = "".join(CH[DONO[e]] + ass(CH[DONO[e]], ident) for e in quem)
        if m == "p_corta": t = t[:-1]
        if m == "p_sobra": t += r.choice(["=", "0", "A" * 7148])
        if m == "p_assina": t = t[:-1] + ("0" if t[-1:] != "0" else "1")
        return f"{k}={seg}={t}"

    MT = ["v0", "vneg", "vmais", "taxa_max", "taxa_max1", "idx", "repete", "fantasma", "alheio", "ass", "ass_id", "sem_saida", "zeros_v", "zeros_i", "zeros_a", "d16", "alt7", "hexM",
          "campo", "ponto", "pv", "p_menos", "p_mais", "p_repete", "p_ordem", "p_segredo", "p_alt", "p_corta", "p_sobra", "p_assina", "chave_curta", "vazia", "exp", "destino", "t_cedo", "t_certo", "t_segredo", "t_ruim"]
    MB = ["tx_dupla", "gasta_duas", "mesmo_bloco", "alt+", "alt-", "ts-", "ts_mes", "ts_13", "ts_seg", "bits+", "bits-", "raiz", "nonce", "zeros_h", "zeros_n", "ant", "cb+", "cb-", "cb_duas", "cb_alt", "cb_zeros", "cb_ent",
          "sem_cb", "cb2", "til", "til2", "barra", "charset", "sem_tx", "cb_v0"]

    def alvo(h, m):   # moedas presas na regra que o caso quer exercitar
        c = lambda k: CDONO.get(v.utxo[k][1], "")
        return [k for k in v.utxo if (m == "t_ruim" and c(k) in RUINS) or (m == "t_segredo" and c(k) == CONDS[5]) or
                (m in ("t_cedo", "t_certo") and c(k) == "C1=" + alt(1, h + (m == "t_cedo"), "0", "a"))]

    def tx(h, pool, m):
        dirigido = alvo(h, m) if m[:2] == "t_" else []
        if dirigido: pool[:] = [r.choice(dirigido)]
        k = min(len(pool), r.choice([1, 1, 1, 2, 3])); ins = [pool.pop(r.randrange(len(pool))) for _ in range(k)]
        soma = sum(v.utxo[i][0] for i in ins); taxa = r.choice([0, 0, r.randint(1, 10**6)]) if h >= COND else r.choice([0, 0, 5])
        if m == "taxa_max": taxa = R.TAXA_MAXIMA
        if m == "taxa_max1": taxa = R.TAXA_MAXIMA + 1
        if m == "vmais": taxa = -1
        resto, sai = max(soma - taxa, 1), []
        for _ in range(r.choice([1, 2, 2, 3])):
            x = r.randint(1, resto); resto -= x; sai.append([str(x), r.choice(list(END.values()) + destinos)])
            if not resto: break
        if resto: sai[-1][0] = str(int(sai[-1][0]) + resto)
        ent = [[t, str(i)] for t, i in ins]; a = "0"
        if m == "v0": sai.append(["0", END["a"]])
        if m == "vneg": sai.append(["-5", END["a"]])
        if m == "idx": ent[0][1] = str(int(ent[0][1]) + 1)
        if m == "repete": ent.append(list(ent[0]))
        if m == "fantasma": ent[0][0] = sha(str(r.random()))
        if m == "sem_saida": sai = []
        if m == "zeros_v": sai[0][0] = "00" + sai[0][0]
        if m == "zeros_i": ent[0][1] = "0" + ent[0][1]
        if m == "zeros_a": a = "000"
        if m == "d16": sai[0][0] = sai[0][0].zfill(16)
        if m == "exp": sai[0][0] = r.choice(["1e3", "+1", "1.0", " 1", "", "0x1"])
        if m == "alt7": a = str(r.choice([7, h, 999999999999999]))
        if m == "hexM": sai[0][1] = sai[0][1].upper()
        if m == "destino": sai[0][1] = sai[0][1][:-1]
        def monta(ch): return ";".join(":".join(e + c) for e, c in zip(ent, ch)) + "|" + ";".join(":".join(s) for s in sai) + "|" + a
        try: ident = R.id_transacao(monta([["x", "y"]] * len(ent)), rede)
        except ValueError: ident = sha("?")
        chs = []
        for t, i in ent:
            dono = v.utxo.get((t, int(i)), (0, END["a"]))[1]; c = CDONO.get(dono)
            if c: chs.append([c, prova(c, ident, h, m)]); continue
            q = CH[DONO.get(dono, "a")]
            if m == "alheio": q = CH[r.choice("abcdefgh")]
            if m == "chave_curta": q = q[:-1]
            s = ass(q, sha("outro") if m == "ass_id" else ident)
            chs.append([q, s[:-1] + ("0" if s[-1] != "0" else "1") if m == "ass" else s])
        t = monta(chs)
        if m == "campo": t += "|0"
        if m == "ponto": t = t.replace(":", "::", 1)
        if m == "pv": t = r.choice([t.replace("|", ";|", 1), ";" + t])
        if m == "vazia": t = r.choice(["", "||0", "|", "||"])
        return t, sum(int(v.utxo[i][0]) for i in ins) - sum(int(s[0]) for s in sai if s[0].isdigit())

    for _ in range(casos):
        h = len(v.cabecas); nova = ["C1=" + alt(1, h + k, "0", "a") for k in (1, 2, 3)]; CDONO.update({sha("condicao|" + c): c for c in nova})
        destinos = [sha("condicao|" + c) for c in CONDS + RUINS + nova * 5]; hora += timedelta(seconds=r.randint(0, 90)); mt = r.choice(MT) if r.random() < .5 else ""; mb = r.choice(MB) if not mt and r.random() < .35 else ""
        pool = [k for k, (_, d, _) in v.utxo.items() if d in DONO or (d in CDONO and h >= COND) or r.random() < .02]; pool = [k for k in pool if CDONO.get(v.utxo[k][1]) not in RUINS or r.random() < .04]; r.shuffle(pool); pool = pool[:12]
        txs, taxas, n = [], 0, r.choice([0, 1, 1, 2, 3])
        if mt or mb in ("tx_dupla", "gasta_duas", "mesmo_bloco"): n = max(n, 1)
        for i in range(n):
            if not pool: break
            antes = list(pool); t, x = tx(h, pool, mt if i == 0 else ""); txs.append(t); taxas += x
            if i == 0 and mb == "tx_dupla": txs.append(t)
            if i == 0 and mb == "gasta_duas": t2, x = tx(h, [p for p in antes if p not in pool], ""); txs.append(t2); taxas += x
            if i == 0 and mb == "mesmo_bloco":
                p = R.transacao(t); q = DONO.get(p.saidas[0][1])
                if q:
                    c = f"{R.id_transacao(p, rede)}:0"; b = f"|{p.saidas[0][0]}:{END['a']}|0"; txs.append(f"{c}:{CH[q]}:{ass(CH[q], R.id_transacao(c + ':x:y' + b, rede))}{b}")
        cv, ca, ce = R.recompensa(h) + taxas, str(h), ""
        if mb == "cb+": cv += 1
        if mb == "cb-": cv -= 1
        if mb == "cb_alt": ca = str(h + r.choice([1, -1]))
        if mb == "cb_zeros": ca = "0" + ca
        cs = f"{cv}:{r.choice(list(END.values()) + destinos)}"
        if mb == "cb_duas": cs = f"{cv - 1}:{END['a']};1:{END['b']}"
        if mb == "cb_v0": cs += f";0:{END['b']}"
        if mb == "cb_ent" and pool: ce = f"{pool[0][0]}:{pool[0][1]}:x:y"
        cb = [f"{ce}|{cs}|{ca}"]
        if mb == "sem_cb": cb = []
        if mb == "cb2": txs.append(f"|{R.recompensa(h)}:{END['a']}|{h}")
        tudo = cb + txs
        if mb == "sem_tx": tudo = []
        if mb == "til2": tudo.insert(1, "")
        try: raiz = sha(";".join(sha(R.transacao(t).texto()) for t in tudo))
        except ValueError: raiz = sha(";".join(sha(t) for t in tudo))
        ts, bits, alt_, ant = hora.strftime("%Y%m%d%H%M%S"), BITS, str(h), v.cabecas[-1][0]
        if mb == "alt+": alt_ = str(h + 1)
        if mb == "alt-": alt_ = str(h - 1)
        if mb == "ts-": ts = (v.cabecas[-1][1] - timedelta(seconds=1)).strftime("%Y%m%d%H%M%S")
        if mb == "ts_mes": ts = r.choice(["20261301000000", "20260230000000", "20261207240000", "20261207006000", "20261207000060", "20270229000000"])
        if mb == "ts_13": ts = ts[:-1]
        if mb == "ts_seg": ts = v.cabecas[-1][1].strftime("%Y%m%d%H%M%S")
        if mb == "bits+": bits += 1
        if mb == "bits-": bits -= 1
        if mb == "raiz": raiz = sha("nada")
        if mb == "ant": ant = sha("nada")
        if mb == "zeros_h": alt_ = "0" + alt_
        nn = 0
        while int(sha(f"{int(alt_)}|{ant}|{ts}|{bits}|{raiz}|{nn}"), 16) >> (256 - bits) != 0: nn += 1
        if mb == "nonce":
            while int(sha(f"{alt_}|{ant}|{ts}|{bits}|{raiz}|{nn}"), 16) >> (256 - bits) == 0: nn += 1
        no = ("00" if mb == "zeros_n" else "") + str(nn)
        texto = "~".join([f"{alt_}|{ant}|{ts}|{bits}|{raiz}|{no}"] + tudo)
        if mb == "til": texto += "~"
        if mb == "barra": texto = texto.replace("|", "||", 1)
        if mb == "charset": texto = texto[:r.randrange(len(texto))] + r.choice([" ", "'", "-", ",", "_", "\t"]) + texto
        try: v.adiciona(texto); e = ""
        except ValueError as x: e = str(x)
        linhas.append(("0" if e else "1") + texto); esperado.append([mt or mb or "limpo", e])
    open(saida, "w").write("\n".join(linhas)); json.dump(esperado, open(saida + ".json", "w"))
    print("altura", len(v.cabecas) - 1, "contratos", v.contratos, "aceitos", sum(not e for _, e in esperado))

def compara(corpus, vereditos):
    esp = json.load(open(corpus + ".json")); obt = open(vereditos).read().split("\n")[:-1]
    if len(esp) != len(obt): raise SystemExit(f"FALHA: {len(esp)} casos, {len(obt)} vereditos")
    ruins = [(i, m, e, o) for i, ((m, e), o) in enumerate(zip(esp, obt)) if (e == "") != (o == "ok")]
    c = collections.Counter((m, "aceita" if not e else "recusa") for m, e in esp)
    print(len(esp), "casos,", sum(o == "ok" for o in obt), "aceitos,", len({m for m, _ in esp}), "tipos;", len(ruins), "divergencias")
    for x in ruins[:12]: print("  caso %d [%s] python=%r no=%r" % x)
    if "-v" in sys.argv: print(dict(c)); print(collections.Counter((e or "ok", o) for (_, e), o in zip(esp, obt)))
    if ruins: raise SystemExit(1)

if __name__ == "__main__":
    if sys.argv[1] == "gera": gera(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
    else: compara(sys.argv[2], sys.argv[3])
