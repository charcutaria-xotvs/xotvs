import argparse
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from functools import lru_cache
import hashlib
import json
from pathlib import Path
import re
import sqlite3
import subprocess
import sys

ALGORITMO = "ML-DSA-65+Ed25519"
HEX = re.compile(r"[0-9a-f]{64}\Z")
NUM = re.compile(r"[0-9]{1,15}\Z")
CHARSET = re.compile(r"[0-9A-Za-z+/=:;|~]+\Z")
TAXA_MAXIMA = 100000000
PAR = 2648 + 4500
CHECKPOINT = (15200, "000000123fb5690775390bb0c94f643d489beb38764adeac9438a18cfa02ab57")
ENDERECO_SELO = "fbbf074a21d3718f6be9e687635b50a68c0a112a81fe6aceea7ea33d1c7c0985"


def sha(texto):
    return hashlib.sha256(texto.encode()).hexdigest()


def exige(condicao, codigo):
    if not condicao:
        raise ValueError(codigo)


def numero(texto):
    exige(bool(NUM.fullmatch(texto)), "formato_numero")
    return int(texto)


def recompensa(altura):
    era = altura // 525600
    return 0 if era >= 33 else 5000000000 >> era


def reajuste(bits, decorrido, esperado, piso):
    delta = 0
    while delta < 4 and 3 * decorrido <= 2 * esperado:
        delta += 1
        esperado /= 2
    while delta > -4 and 2 * decorrido >= 3 * esperado:
        delta -= 1
        esperado *= 2
    return min(52, max(piso, bits + delta))


@dataclass
class Transacao:
    entradas: list
    saidas: list
    altura: int

    def texto(self):
        entradas = ";".join(f"{t}:{i}:{c}:{a}" for t, i, c, a in self.entradas)
        saidas = ";".join(f"{v}:{e}" for v, e in self.saidas)
        return f"{entradas}|{saidas}|{self.altura}"


def transacao(texto):
    p = texto.split("|")
    exige(len(p) == 3, "formato_tx")
    entradas, saidas = [], []
    for entrada in p[0].split(";") if p[0] else []:
        item = entrada.split(":")
        exige(len(item) == 4 and bool(HEX.fullmatch(item[0])), "formato_entrada")
        entradas.append((item[0], numero(item[1]), item[2], item[3]))
    for saida in p[1].split(";") if p[1] else []:
        item = saida.split(":")
        exige(len(item) == 2 and bool(HEX.fullmatch(item[1])), "formato_saida")
        saidas.append((numero(item[0]), item[1]))
    return Transacao(entradas, saidas, numero(p[2]))


def id_transacao(tx, rede):
    if isinstance(tx, str):
        tx = transacao(tx)
    prefixo = "tx|" if rede == "teste-1" or rede.startswith("local-") else f"tx|{rede}|"
    entradas = ";".join(f"{t}:{i}" for t, i, _, _ in tx.entradas)
    saidas = ";".join(f"{v}:{e}" for v, e in tx.saidas)
    return sha(f"{prefixo}{entradas}|{saidas}|{tx.altura}")


def confere_condicao(condicao, prova, mensagem, altura, verificar):
    exige(condicao.startswith("C1=") and len(condicao) <= 3000, "condicao")
    alternativas = condicao[3:].split("/")
    exige(1 <= len(alternativas) <= 4, "condicao")
    lidas = []
    for alternativa in alternativas:
        p = alternativa.split("=")
        exige(4 <= len(p) <= 13, "condicao")
        m, minima = numero(p[0]), numero(p[1])
        exige(p[2] == "0" or bool(HEX.fullmatch(p[2])), "condicao")
        enderecos = p[3:]
        exige(all(HEX.fullmatch(e) for e in enderecos) and
              all(a < b for a, b in zip(enderecos, enderecos[1:])) and
              1 <= m <= len(enderecos), "condicao")
        lidas.append((m, minima, p[2], enderecos))
    p = prova.split("=", 2)
    exige(len(p) == 3 and len(p[0]) == 1 and p[0] in "1234" and
          int(p[0]) <= len(lidas), "condicao")
    m, minima, segredo, enderecos = lidas[int(p[0]) - 1]
    exige(len(p[2]) == m * PAR, "condicao")
    exige(altura >= minima, "cedo")
    exige(p[1] == "0" if segredo == "0" else
          bool(HEX.fullmatch(p[1])) and sha(p[1]) == segredo, "segredo")
    mensagem = sha(f"cond|{mensagem}|{sha('condicao|' + condicao)}|{p[0]}")
    posicao = 0
    for inicio in range(0, len(p[2]), PAR):
        chave = p[2][inicio:inicio + 2648]
        assinatura = p[2][inicio + 2648:inicio + PAR]
        endereco = sha(ALGORITMO + "|" + chave)
        while posicao < len(enderecos) and enderecos[posicao] != endereco:
            posicao += 1
        exige(posicao < len(enderecos), "endereco")
        posicao += 1
        exige(verificar(chave, mensagem, assinatura), "assinatura")


class Verificador:
    def __init__(self, rede, genese, *, bits, condicoes, verificar, janela=0, alvo=60, piso=None):
        self.rede, self.genese = rede, genese
        self.bits, self.condicoes = bits, condicoes
        self.janela, self.alvo = janela, alvo
        self.piso = (4 if janela else bits) if piso is None else piso
        self.verificar = verificar
        self.utxo, self.cabecas = {}, []
        self.emitido = self.esforco = self.transacoes = self.contratos = 0

    def dificuldade(self):
        if not self.janela:
            return self.bits
        altura = len(self.cabecas)
        anterior = self.cabecas[-1]
        if altura % self.janela:
            return anterior[2]
        decorrido = (anterior[1] - self.cabecas[altura - self.janela][1]).total_seconds()
        return reajuste(anterior[2], decorrido, (self.janela - 1) * self.alvo, self.piso)

    def adiciona(self, texto, hash_banco=None, esforco_banco=None):
        exige(0 < len(texto) <= 2000000 and bool(CHARSET.fullmatch(texto)), "charset")
        partes = texto.split("~")
        p = partes[0].split("|")
        exige(len(p) == 6 and bool(HEX.fullmatch(p[1])) and bool(HEX.fullmatch(p[4])), "cabecalho")
        altura, bits, nonce = numero(p[0]), numero(p[3]), numero(p[5])
        exige(altura == len(self.cabecas), "altura")
        exige(len(p[2]) == 14 and bool(NUM.fullmatch(p[2])), "timestamp")
        data = datetime.strptime(p[2], "%Y%m%d%H%M%S")
        exige(data <= datetime.now(timezone.utc).replace(tzinfo=None) + timedelta(seconds=600), "futuro")
        cabecalho = f"{altura}|{p[1]}|{p[2]}|{bits}|{p[4]}|{nonce}"
        hash_bloco = sha(cabecalho)
        if hash_banco is not None:
            exige(hash_bloco == hash_banco, "hash_banco")
        txs = [transacao(t) for t in partes[1:]]
        exige(p[4] == sha(";".join(sha(t.texto()) for t in txs)), "raiz")
        novo_esforco = self.esforco + (1 << bits) if 0 <= bits <= 256 else -1
        if esforco_banco is not None:
            exige(novo_esforco == esforco_banco, "esforco_banco")
        if not altura:
            exige(texto == self.genese and not txs, "genese")
            if not self.rede.startswith("local-"):
                exige(0 <= bits <= 256 and int(hash_bloco, 16) >> (256 - bits) == 0, "esforco")
            self.cabecas.append((hash_bloco, data, bits))
            self.esforco = novo_esforco
            return
        exige(p[1] == self.cabecas[-1][0], "anterior")
        exige(data >= self.cabecas[-1][1], "timestamp")
        exige(bits == self.dificuldade(), "dificuldade")
        exige(0 <= bits <= 256 and int(hash_bloco, 16) >> (256 - bits) == 0, "esforco")
        exige(1 <= len(txs) <= 501, "tamanho")
        cb = txs[0]
        exige(not cb.entradas and len(cb.saidas) == 1 and cb.altura == altura, "coinbase")
        gastas, criadas, taxas, contratos = set(), {}, 0, 0
        for posicao, tx in enumerate(txs):
            identificador = id_transacao(tx, self.rede)
            if posicao:
                exige(bool(tx.entradas), "coinbase")
                exige(bool(tx.saidas) and all(v > 0 for v, _ in tx.saidas), "valor")
                soma = 0
                for origem, indice, chave, assinatura in tx.entradas:
                    referencia = (origem, indice)
                    exige(referencia not in gastas, "duplo")
                    exige(referencia in self.utxo, "utxo")
                    valor, dono, _ = self.utxo[referencia]
                    condicional = self.condicoes > 0 and altura >= self.condicoes and chave.startswith("C1=")
                    exige(sha("condicao|" + chave if condicional else ALGORITMO + "|" + chave) == dono, "endereco")
                    if condicional:
                        confere_condicao(chave, assinatura, identificador, altura, self.verificar)
                        contratos += 1
                    else:
                        exige(self.verificar(chave, identificador, assinatura), "assinatura")
                    gastas.add(referencia)
                    soma += valor
                taxa = soma - sum(v for v, _ in tx.saidas)
                exige(taxa >= 0 and (taxa == 0 or self.condicoes > 0 and altura >= self.condicoes), "soma")
                exige(taxa <= TAXA_MAXIMA, "taxa")
                taxas += taxa
            for indice, (valor, dono) in enumerate(tx.saidas):
                referencia = (identificador, indice)
                exige(referencia not in criadas and (referencia not in self.utxo or referencia in gastas), "utxo_duplicado")
                criadas[referencia] = (valor, dono, altura)
        exige(cb.saidas[0][0] == recompensa(altura) + taxas, "coinbase")
        for referencia in gastas:
            del self.utxo[referencia]
        self.utxo.update(criadas)
        self.cabecas.append((hash_bloco, data, bits))
        self.esforco = novo_esforco
        self.emitido += recompensa(altura)
        self.transacoes += len(txs)
        self.contratos += contratos


def genese(rede, bits):
    raiz = sha("")
    if rede == "comunidade-1":
        btc = "000000000000000000004adb8941765aa8a5e3eaba4cbb6135fb21487c813bdf"
        anterior = sha("charcutaria XOTVS | rede comunidade | bitcoin 980050 | " + btc)
        return f"0|{anterior}|20261214001504|24|{raiz}|26031514"
    exige(rede.startswith("local-"), "rede_nao_suportada")
    return f"0|{'0' * 64}|20261206000000|{bits}|{raiz}|0"


def main():
    parser = argparse.ArgumentParser(description="Confere cadeia ativa por replay inteiro e compara todo o UTXO. Nao e uma implementacao clean-room.")
    parser.add_argument("--db", required=True, type=Path)
    parser.add_argument("--rede", required=True)
    parser.add_argument("--sigcheck", required=True, type=Path)
    parser.add_argument("--bits", type=int, default=12)
    parser.add_argument("--cond", type=int, default=0)
    parser.add_argument("--janela", type=int, default=0)
    parser.add_argument("--alvo", type=int, default=60)
    args = parser.parse_args()
    exige(args.sigcheck.is_file(), "sigcheck_ausente")
    verificacoes = [0]

    @lru_cache(maxsize=8192)
    def verificar(chave, mensagem, assinatura):
        verificacoes[0] += 1
        processo = subprocess.run([str(args.sigcheck.resolve()), chave, mensagem, assinatura],
                                  capture_output=True, text=True, timeout=10)
        return processo.returncode == 0 and processo.stdout.strip() == "ok"

    comunidade = args.rede == "comunidade-1"
    bits, condicoes, janela, alvo, piso = (24, 56000, 30, 60, 20) if comunidade else (
        args.bits, args.cond, args.janela, args.alvo, 4 if args.janela else args.bits)
    exige(comunidade or args.rede == f"local-{bits}" + (f"-{janela}-{alvo}" if janela else ""), "parametros_rede")
    v = Verificador(args.rede, genese(args.rede, bits), bits=bits, condicoes=condicoes,
                    verificar=verificar, janela=janela, alvo=alvo, piso=piso)
    con = sqlite3.connect(args.db.resolve().as_uri() + "?mode=ro", uri=True)
    try:
        con.execute("BEGIN")
        exige(con.execute("SELECT valor FROM config WHERE chave='rede'").fetchone() == (args.rede,), "rede_banco")
        for altura, hash_banco, texto, esforco, altura_bloco, anterior_bloco in con.execute(
                "SELECT c.altura, c.hash, b.texto, b.esforco, b.altura, b.anterior FROM cadeia c JOIN blocos b ON b.hash=c.hash ORDER BY c.altura"):
            exige(altura == len(v.cabecas), "lacuna_cadeia")
            exige(altura_bloco == altura and anterior_bloco == texto.split("|")[1], "metadado_bloco")
            try:
                v.adiciona(texto, hash_banco, esforco)
            except ValueError as erro:
                raise ValueError(f"altura {altura}: {erro}") from erro
        exige(bool(v.cabecas), "cadeia_vazia")
        exige(con.execute("SELECT COUNT(*) FROM cadeia").fetchone()[0] == len(v.cabecas), "bloco_ausente")
        banco = {(t, i): (valor, endereco, altura) for t, i, valor, endereco, altura in con.execute(
            "SELECT txid, indice, valor, endereco, altura FROM utxo")}
        exige(v.utxo == banco, "utxo_final_diferente")
        exige(sum(valor for valor, _, _ in v.utxo.values()) == v.emitido, "emissao")
        if comunidade and len(v.cabecas) > CHECKPOINT[0]:
            exige(v.cabecas[CHECKPOINT[0]][0] == CHECKPOINT[1], "checkpoint")
        selo = con.execute("SELECT valor FROM config WHERE chave='selo'").fetchone()
        if selo:
            exige(comunidade, "selo_local_sem_ancora")
            p = selo[0].split("|")
            exige(len(p) == 4 and numero(p[0]) < len(v.cabecas), "selo_formato")
            altura = int(p[0])
            exige(v.cabecas[altura][0] == p[1] and sha(ALGORITMO + "|" + p[2]) == ENDERECO_SELO, "selo_ancora")
            exige(verificar(p[2], sha(f"selo|{args.rede}|{altura}|{p[1]}"), p[3]), "selo_assinatura")
        print(json.dumps({"resultado": "consistente_na_cobertura_declarada", "rede": args.rede,
                          "blocos": len(v.cabecas), "altura": len(v.cabecas) - 1,
                          "transacoes": v.transacoes, "entradas_condicionais": v.contratos,
                          "utxos": len(v.utxo), "emitido_fatias": v.emitido,
                          "assinaturas_distintas": verificacoes[0], "selo_conferido": bool(selo),
                          "utxo_final_identico": True,
                          "limites": "Cadeia ativa apenas; nao prova selecao de ramo, disponibilidade ou recuperacao de falha."},
                         ensure_ascii=False, indent=2))
    finally:
        con.close()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, sqlite3.Error, OSError, subprocess.TimeoutExpired) as erro:
        print("FALHA:", erro, file=sys.stderr)
        sys.exit(1)
