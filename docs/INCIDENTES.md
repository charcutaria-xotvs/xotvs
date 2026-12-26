# O que fazer quando algo dá errado

Procedimentos da charcutaria e de quem mantém um nó. Os marcados com ✔ foram ensaiados numa rede separada; o teste está ao lado.

## A chave do selo

A chave assina blocos para que não se desfaçam. Ela não gasta moedas de ninguém, não cria moedas e não torna válido um bloco inválido.

| Situação | O que acontece | O que fazer |
|---|---|---|
| O nó que sela parou | a rede segue; os blocos novos ficam só com a regra dos 100 blocos | religar; ele volta a selar sozinho |
| A chave se perdeu | igual ao anterior, até trocar a chave | restaurar a cópia; sem cópia, trocar a chave |
| A chave vazou ✔ | quem a tem pode trocar os blocos que vieram **depois do último selo** de cada nó; antes dele, não. Com o nó que sela ligado, são poucos blocos; parado, todos desde que parou | **trocar a chave já** |
| Dois selos em ramos diferentes ✔ | cada nó fica com o primeiro que recebeu e recusa o outro; a rede se divide | tratar como chave vazada |

### Trocar a chave ✔ (`cenario_selo.sh`)

1. Avisar todo mundo: esperar 100 confirmações até segunda ordem.
2. Criar a chave nova numa máquina que não seja a que vazou, com senha nova, e guardar uma cópia cifrada fora dela.
3. Escolher o ramo certo. Regra: o que os nós da charcutaria tinham **antes** do primeiro selo estranho.
4. Publicar uma versão com o endereço novo em `XO_COM_SELO` e um ponto de controle recente do ramo certo.
   O ponto de controle importa: ao descartar o selo velho, o nó fica sem bloco final até chegar o primeiro selo novo.
5. Instalar em todos os nós. Ao subir, cada um descarta o selo da chave velha e segue o ramo que a chave nova selar, sem apagar o banco.
6. Contar em público o que houve, com os blocos afetados.

Quem não atualizar continua obedecendo à chave velha: até lá, está fora da rede. Isso vale para nós **2.3.3 ou mais novos**.
Nas versões 2.3.1 e 2.3.2 o passo 5 não basta: é preciso também apagar o banco e sincronizar.

## Um nó

| Situação | O que fazer |
|---|---|
| Caiu no meio da gravação, faltou luz, disco cheio ✔ (`cenario_queda.sh`) | liberar espaço e religar: o banco volta ao último bloco inteiro |
| Está em outro ramo | conferir a versão; se for a atual, esperar o próximo selo: ele traz o nó de volta |
| Banco danificado | parar, renomear o banco (não apagar) e ligar: ele sincroniza de novo. A carteira não fica no banco |

## Uma carteira

A cópia de segurança é a pasta `.advpp/keys` **inteira**, mais a senha.

- `<nome>.private.json` é a chave, cifrada com a senha.
- `<nome>.contratos.txt` guarda os contratos e os segredos de troca. **Não é cifrado**, de propósito: sem ele ninguém retira as moedas do
  contrato, e assim ele se recupera mesmo sem a senha. Quem o ler vê seus contratos e o segredo, mas não gasta nada sem uma chave da regra.
  A pasta só abre para o seu usuário; trate a cópia dela como documento particular.
- Faça uma cópia nova depois de cada contrato criado ou recebido.
- **Restaurar ✔** (`cenario_tela.sh`): pôr a pasta no lugar numa máquina nova e abrir a carteira. Contratos e moedas aparecem.

## Um instalador falso

Se a assinatura não conferir, ou se a chave do README for diferente da que está em <https://xotvs.itmix.com.br/#comecar>, não instale e avise a
charcutaria. Se a chave que assina vazar: publicar chave nova nos dois lugares, assinar de novo a versão atual e avisar.
