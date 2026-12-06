# charcutaria XOTVS

> **Anúncio: a rede comunidade nasce no bloco 980 050 do Bitcoin, previsto para domingo,
> 13/12/2026, à tarde (horário de Brasília).** É a rede de uso: não será reiniciada, não tem
> pré-mineração e a gênese depende do hash desse bloco, que ninguém conhece antes
> ([regras](docs/LANCAMENTO.md)). Até lá, a rede de teste `teste-1` segue aberta para ensaiar
> (as moedas dela não valem nada e ela termina no lançamento). Para entrar: instale o `advplc`
> (X-Polio ≥ 6.1.0), gere uma carteira, copie `no.exemplo.json` com o seu endereço em
> `endereco_minerador` e rode `sh instalar.sh meu-no.json` (passo a passo em
> [Carteira](#carteira) e [Nó](#nó)); no lançamento, `sh instalar.sh meu-no.json comunidade`.
> Defeitos: abra uma issue; falha de segurança: issue marcada `seguranca`, sem detalhes de
> exploração.

Uma criptomoeda pequena e legível: blockchain própria escrita em X-Polio, com prova de
esforço (SHA-256), transações UTXO com assinatura híbrida pós-quântica (ML-DSA-65+Ed25519),
dificuldade reajustada a cada 30 blocos e nós que conversam por HTTP/JSON.

**Estado:** rede de teste `teste-1` no ar desde 2026-12-06; rede comunidade a partir do bloco
980 050 do Bitcoin (ver [`docs/LANCAMENTO.md`](docs/LANCAMENTO.md)). Software novo e sem
auditoria externa: para uso entre amigos, com valores pequenos.

- Repositório: <https://github.com/charcutaria-xotvs/xotvs>
- Explorador e nó público: <https://xotvs.itmix.com.br>
- Protocolo: [`PROTOCOLO.md`](PROTOCOLO.md)
- Guia de mineração, carteira e nó: [`docs/PAPER_XOTVS.md`](docs/PAPER_XOTVS.md) ([PDF](docs/PAPER_XOTVS.pdf))
- Licença: [AGPL-3.0](LICENSE)

## Números

| | |
|---|---|
| Unidade | 1 XOTVS = 10^8 fatias |
| Recompensa | 50 XOTVS por bloco, metade a cada 525 600 blocos (~1 ano a 60 s) |
| Emissão máxima | 52 559 949,942184 XOTVS |
| Pré-mineração | nenhuma |
| Bloco | alvo de 60 s, até 500 transações |
| Taxa | nenhuma |

Supply para agregadores: `GET /supply/circulante`, `/supply/total` e `/supply/maximo`
(texto puro) ou `GET /supply` (JSON).

## Requisito

`advplc` (X-Polio ≥ 6.1.0) no `PATH`, Linux com systemd para rodar como serviço. Os testes
usam `curl` e `python3`.

## Arquivos

| Arquivo | Papel |
|---|---|
| `nucleo.prw` | formato texto, hash, prova de esforço, reajuste, emissão, assinatura, validação |
| `cadeia.prw` | SQLite: blocos, cadeia ativa, UTXO, mempool, peers, reorganização |
| `xotvs.prw` | o nó: rotas REST + job que aplica a fila, propaga, mantém peers e minera |
| `carteira.prw` | gerar chave, endereço, saldo, enviar |
| `explorador.html` | explorador servido pelo nó em `GET /` |
| `instalar.sh` | instala o nó como serviço systemd |
| `lancamento/` | lançamento da rede comunidade: `lancar.sh`, `genese.prw`, `confere.prw` |
| `no.exemplo.json` | config de um nó que entra na rede de teste |
| `no1.json`…`no3.json` | três nós locais para laboratório |

## Carteira

```sh
export ADVPP_PQ_PASS='senha-da-chave'       # ou <NOME>_PQ_PASS
XOTVS_ACAO=gerar XOTVS_CARTEIRA=alice advplc run carteira.prw      # endereco=<hex>
XOTVS_ACAO=saldo XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
XOTVS_ACAO=enviar XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br \
  XOTVS_DESTINO=<endereco> XOTVS_VALOR=100000000 advplc run carteira.prw   # 1 XOTVS
```

`saldo` imprime `saldo=` (tudo) e `confirmado=` (só saídas com 6 ou mais confirmações, o
que vale como pagamento firme). As chaves ficam em `~/.advpp/keys/<nome>.{private,public}.json`
(a privada cifrada com a senha). Quem perde a chave ou a senha perde as moedas.

## Nó

Copie `no.exemplo.json`, ponha o endereço da sua carteira em `endereco_minerador` e:

```sh
sh instalar.sh meu-no.json          # serviço systemd "xotvs"
# ou, à mão:
TZ=UTC XOTVS_CONFIG=meu-no.json advplc run xotvs.prw --db-path meu-no.db
```

| Campo do config | |
|---|---|
| `porta` | porta HTTP do nó |
| `eu` | endereço pelo qual outros nós alcançam este (`host:porta` ou `https://host`); vazio = nó sem endereço público, que só acompanha a rede |
| `peers` | nós para começar; o resto vem da troca de peers |
| `endereco_minerador` | quem recebe as recompensas |
| `minerar` | `true` ou `false` |
| `ocultar_privados` | `true` para `/peers` não revelar endereços de rede interna |

Variáveis: `XOTVS_REDE` (`teste`, padrão, `comunidade` a partir do lançamento, ou `local`
para laboratório com `XOTVS_BITS`, `XOTVS_JANELA`, `XOTVS_ALVO` e `XOTVS_CHECKPOINTS`) e
`XOTVS_CICLO` (segundos entre manutenções, padrão 60).

Rotas: `GET /status`, `GET /blocos?desde=N`, `GET /bloco/{altura}`, `POST /bloco`, `POST /tx`,
`GET|POST /peers`, `GET /utxos/{endereco}`, `GET /supply[/circulante|/total|/maximo]`, `GET /`.

## Testes

```sh
sh testes/rodar.sh               # unidade: núcleo, regras, reajuste, cadeia, reorganização
sh testes/cenario_no_unico.sh    # nó sozinho, lixo na rede, limites, reinício
sh testes/cenario_carteira.sh    # carteira e seus erros
sh testes/cenario_peers.sh       # anúncio, troca de peers, nó sem endereço, rede errada
sh testes/cenario_tres_nos.sh    # rede, partição, convergência, peer morto (~3 min)
```

## Segurança

Software novo e pequeno, sem auditoria externa. Não guarde nele nada que você não possa
perder. Falhas: abra uma issue marcada como `seguranca` sem detalhes de exploração e
espere o contato pelo mesmo canal.
