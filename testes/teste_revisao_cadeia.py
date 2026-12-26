import hashlib
import importlib
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import unittest

try:
    revisao = importlib.import_module("revisao_cadeia")
except ModuleNotFoundError:
    revisao = None


def sha(texto):
    return hashlib.sha256(texto.encode()).hexdigest()


def bloco(altura, anterior, transacoes, bits=0):
    raiz = sha(";".join(sha(t) for t in transacoes))
    return f"{altura}|{anterior}|20261206000000|{bits}|{raiz}|0" + "".join("~" + t for t in transacoes)


class TesteRevisaoCadeia(unittest.TestCase):
    def setUp(self):
        self.assertIsNotNone(revisao, "verificador de conferencia ainda nao implementado")
        self.chave = "A" * 2648
        self.assinatura = "B" * 4500
        self.dono = sha("ML-DSA-65+Ed25519|" + self.chave)
        self.genese = bloco(0, "0" * 64, [])
        self.verificador = revisao.Verificador(
            "local-0", self.genese, bits=0, condicoes=3,
            verificar=lambda chave, mensagem, assinatura: chave == self.chave and assinatura == self.assinatura)
        self.verificador.adiciona(self.genese)
        self.cb = "|5000000000:" + self.dono + "|1"
        self.b1 = bloco(1, sha(self.genese), [self.cb])
        self.verificador.adiciona(self.b1)

    def pagamento(self, destino=None, altura=0, valor=5000000000):
        return f"{revisao.id_transacao(self.cb, 'local-0')}:0:{self.chave}:{self.assinatura}|{valor}:{destino or self.dono}|{altura}"

    def test_replay_sem_depender_de_utxo_final(self):
        self.assertEqual(sum(v[0] for v in self.verificador.utxo.values()), 5000000000)
        self.assertEqual(len(self.verificador.utxo), 1)

    def test_altura_nao_zero_em_tx_comum_vale_e_nao_tem_efeito(self):
        cb2 = "|5000000000:" + self.dono + "|2"
        self.verificador.adiciona(bloco(2, sha(self.b1.split("~")[0]), [cb2, self.pagamento(altura=7)]))

    def test_rejeita_gasto_de_saida_criada_no_mesmo_bloco(self):
        cb2 = "|5000000000:" + self.dono + "|2"
        primeira = self.pagamento()
        segunda = f"{revisao.id_transacao(primeira, 'local-0')}:0:{self.chave}:{self.assinatura}|5000000000:{self.dono}|0"
        with self.assertRaisesRegex(ValueError, "utxo"):
            self.verificador.adiciona(bloco(2, sha(self.b1.split("~")[0]), [cb2, primeira, segunda]))

    def test_dificuldade_e_derivada_nao_confiada_ao_bloco(self):
        cb2 = "|5000000000:" + self.dono + "|2"
        with self.assertRaisesRegex(ValueError, "dificuldade"):
            self.verificador.adiciona(bloco(2, sha(self.b1.split("~")[0]), [cb2], bits=1))

    def test_contrato_positivo_confere_par_inteiro(self):
        condicao = "C1=1=0=0=" + self.dono
        revisao.confere_condicao(condicao, "1=0=" + self.chave + self.assinatura,
                                 "0" * 64, 3, self.verificador.verificar)

    def test_contrato_rejeita_antes_da_altura(self):
        condicao = "C1=1=4=0=" + self.dono
        with self.assertRaisesRegex(ValueError, "cedo"):
            revisao.confere_condicao(condicao, "1=0=" + self.chave + self.assinatura,
                                     "0" * 64, 3, self.verificador.verificar)

    def test_contrato_rejeita_assinatura_recusada_pelo_verificador(self):
        condicao = "C1=1=0=0=" + self.dono
        with self.assertRaisesRegex(ValueError, "assinatura"):
            revisao.confere_condicao(condicao, "1=0=" + self.chave + "C" * 4500,
                                     "0" * 64, 3, self.verificador.verificar)

    def test_falha_nao_altera_utxo(self):
        antes = dict(self.verificador.utxo)
        cb2 = "|4999999999:" + self.dono + "|2"
        with self.assertRaisesRegex(ValueError, "coinbase"):
            self.verificador.adiciona(bloco(2, sha(self.b1.split("~")[0]), [cb2, self.pagamento()]))
        self.assertEqual(antes, self.verificador.utxo)

    def test_regra_de_reajuste_com_faixa_morta(self):
        self.assertEqual(revisao.reajuste(20, 1740, 1740, 20), 20)
        self.assertEqual(revisao.reajuste(20, 870, 1740, 20), 21)
        self.assertEqual(revisao.reajuste(24, 3480, 1740, 20), 23)

    def resultado_banco(self, alteracao):
        with tempfile.TemporaryDirectory() as pasta:
            banco = Path(pasta) / "teste.db"
            con = sqlite3.connect(banco)
            con.executescript("CREATE TABLE config(chave, valor);"
                              "CREATE TABLE blocos(hash, altura, anterior, texto, esforco);"
                              "CREATE TABLE cadeia(altura, hash);"
                              "CREATE TABLE utxo(txid, indice, valor, endereco, altura);")
            con.execute("INSERT INTO config VALUES ('rede','local-0')")
            con.execute("INSERT INTO blocos VALUES (?,0,?,?,1)",
                        (sha(self.genese), "0" * 64, self.genese))
            con.execute("INSERT INTO cadeia VALUES (0,?)", (sha(self.genese),))
            con.execute(alteracao)
            con.commit()
            con.close()
            return subprocess.run([sys.executable, "-B", revisao.__file__, "--db", str(banco),
                                   "--rede", "local-0", "--bits", "0", "--sigcheck", sys.executable],
                                  capture_output=True, text=True, timeout=10)

    def test_banco_com_referencia_a_bloco_ausente_nao_passa(self):
        resultado = self.resultado_banco("INSERT INTO cadeia VALUES (1,'ausente')")
        self.assertNotEqual(resultado.returncode, 0, resultado.stdout)
        self.assertIn("bloco_ausente", resultado.stderr)

    def test_metadado_altura_do_bloco_e_conferido(self):
        resultado = self.resultado_banco("UPDATE blocos SET altura=9")
        self.assertNotEqual(resultado.returncode, 0, resultado.stdout)
        self.assertIn("metadado_bloco", resultado.stderr)

    def test_metadado_anterior_do_bloco_e_conferido(self):
        resultado = self.resultado_banco("UPDATE blocos SET anterior='inconsistente'")
        self.assertNotEqual(resultado.returncode, 0, resultado.stdout)
        self.assertIn("metadado_bloco", resultado.stderr)


if __name__ == "__main__":
    unittest.main()
