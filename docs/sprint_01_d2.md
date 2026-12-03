# Sprint 01 · Dia 2 · RAW textual por arquivo e lote

**03/12/2026 · Issue #4.** Objetivo: preservar todos os campos de negócio dos sete CSVs em texto e relacionar cada registro com seu arquivo e lote. A implementação foi testada com o inventário do dia 1 em PostgreSQL 17.12 isolado. Em 03/12/2026, os sete arquivos foram reconciliados no banco `delivery_dw` de Ivan. O lote `sprint01-d2` totalizou 1.154.523 registros.

## Começar por pedidos no banco delivery_dw

1. Mova a issue #4 para **In Progress**. No Query Tool, execute apenas a primeira consulta de [sprint_01_d2_pedidos.sql](../sql/audit/sprint_01_d2_pedidos.sql). Ela lê a referência histórica `raw.orders_text_audit`. O esperado é 368.999 linhas, 368.999 IDs distintos e zero IDs vazios.
2. Para usar o pacote ZIP, extraia suas pastas na raiz do projeto, ao lado de `data`. Confirme que existem `python/carregar_raw_textual.py` e `data/raw/orders.csv`. O arquivo SQL também fica disponível para o pgAdmin.
3. Na raiz do projeto, abra o PowerShell. Use o mesmo host, porta, banco e usuário configurados na conexão do pgAdmin. Os valores abaixo são um exemplo de instalação local. A opção de senha pede a senha do usuário do PostgreSQL pelo terminal.

```powershell
py -m pip install "psycopg[binary]>=3.2,<4"
py python/carregar_raw_textual.py --arquivo orders --conexao "host=localhost port=5432 dbname=delivery_dw user=postgres" --pedir-senha
```

4. No pgAdmin, execute as consultas seguintes do arquivo SQL. No Query Tool, selecione cada consulta individualmente para visualizar sua saída. Confira a quantidade e a identidade dos pedidos e a comparação dos oito eventos com a tabela de auditoria. No pedido `68553373`, as duas colunas devem mostrar `1/2/2021 12:00:05 AM` com o valor da RAW em tipo `text`.
5. Com os pedidos reconciliados, rode as sete fontes na mesma identificação de lote. O arquivo já carregado será conferido novamente.

```powershell
py python/carregar_raw_textual.py --arquivo todos --conexao "host=localhost port=5432 dbname=delivery_dw user=postgres" --pedir-senha
```

6. A última consulta no pgAdmin lista os arquivos do lote `sprint01-d2`. Anexe à issue #4 a saída das sete fontes, a comparação dos pedidos no banco local e a referência do commit utilizado. Com os critérios atendidos, encerre a issue e marque **Done**.

## Como ler a carga

A tabela `raw_texto.arquivos` registra lote, nome, SHA-256 dos bytes lidos, codificação, data da carga e contagens. As tabelas `raw_texto.orders`, `raw_texto.deliveries` e as demais guardam as colunas do CSV como texto. `arquivo_id` e `registro_csv` identificam a origem e a posição lógica, contando a partir de 1 depois do cabeçalho. Um campo vazio é preservado como string vazia. Um evento opcional vazio continua vazio.

A consulta de auditoria compara IDs e oito eventos com a referência independente `raw.orders_text_audit`. Para essa comparação específica, um campo vazio importado pelo pgAdmin como NULL é equivalente a texto vazio. O carregador também relê o conteúdo do CSV e compara **todas** as colunas com os registros que o PostgreSQL devolve em ordem de origem, além de conferir conjuntos de IDs, unicidade e contagens.

A carga usa `COPY FROM STDIN` e uma transação por chamada. Cada execução escreve no schema `raw_texto`. A estrutura `raw.orders` da D1 continua disponível para comparações. Um arquivo já registrado com o mesmo lote e hash é reconferido. Conteúdo diferente com o mesmo lote e nome interrompe a execução. Falha de leitura, estrutura ou reconciliação reverte a chamada. As contagens esperadas correspondem à versão dos CSVs inventariada nesta sprint. O hash é calculado sobre os bytes locais e pode variar se o checkout do Windows converter finais de linha.

## Evidência no delivery_dw de Ivan · pedidos

Em 03/12/2026, a consulta da issue #4 retornou 368.999 linhas e 368.999 IDs no lote `sprint01-d2`, com zero IDs ausentes, zero extras e zero pedidos com divergência nos oito eventos textuais. Para o pedido `68553373`, fonte e destino mostram `1/2/2021 12:00:05 AM`, com tipo `text` no destino.

O registro de `orders.csv` traz o SHA-256 `db6d81b9033dafc4773d7d5ff9851efc184e0cae2f17b6c00282412894ea2d68`. O mesmo hash foi reproduzido ao usar quebras de linha CRLF no CSV versionado. Os três resultados referem-se à cópia textual. A conversão do calendário pertence à D3.

[Reconciliação dos pedidos](evidencias/sprint-01/d2-pedidos-reconciliacao.webp) · [Pedido de controle](evidencias/sprint-01/d2-pedido-controle.webp) · [Registro do lote](evidencias/sprint-01/d2-pedidos-lote.webp)

## Fechamento do lote no delivery_dw de Ivan

A consulta a `raw_texto.arquivos` retornou os sete arquivos do lote `sprint01-d2`. Em cada um, `linhas_fonte` e `ids_distintos` coincidem com o inventário da sprint. O carregador grava essas contagens após comparar os IDs e os campos do CSV com a RAW textual.

| Arquivo | Linhas da fonte | IDs distintos no arquivo |
|---|---:|---:|
| channels.csv | 40 | 40 |
| deliveries.csv | 378.843 | 378.843 |
| drivers.csv | 4.824 | 4.824 |
| hubs.csv | 32 | 32 |
| orders.csv | 368.999 | 368.999 |
| payments.csv | 400.834 | 400.834 |
| stores.csv | 951 | 951 |
| **Total de linhas** | **1.154.523** | |

O registro de `orders.csv` preservou o horário da primeira carga, 11h50. Os outros seis arquivos foram registrados às 12h06, no horário de São Paulo. Cada linha do controle identifica a versão do arquivo pelo SHA-256.

[Consultar a captura do lote completo no pgAdmin](evidencias/sprint-01/d2-lote-completo.webp)

## Resultado do teste isolado com os sete arquivos do projeto

| Arquivo | Linhas CSV | Linhas RAW | IDs distintos | IDs ausentes | IDs extras | Registros com conteúdo diferente |
|---|---:|---:|---:|---:|---:|---:|
| orders.csv | 368.999 | 368.999 | 368.999 | 0 | 0 | 0 |
| deliveries.csv | 378.843 | 378.843 | 378.843 | 0 | 0 | 0 |
| payments.csv | 400.834 | 400.834 | 400.834 | 0 | 0 | 0 |
| stores.csv | 951 | 951 | 951 | 0 | 0 | 0 |
| hubs.csv | 32 | 32 | 32 | 0 | 0 | 0 |
| drivers.csv | 4.824 | 4.824 | 4.824 | 0 | 0 | 0 |
| channels.csv | 40 | 40 | 40 | 0 | 0 | 0 |
| **Total** | **1.154.523** | **1.154.523** | **1.154.523¹** | **0** | **0** | **0** |

¹ Soma das contagens distintas de cada tabela. Cada arquivo tem sua própria chave de negócio. Lojas e hubs foram decodificados em Windows-1252 e os outros arquivos em UTF-8.

Para testar o SQL do pgAdmin, foi criada uma referência textual independente por importação direta do CSV no PostgreSQL de teste. O resultado para pedidos foi `368999 | 368999 | 0 | 0 | 0` (linhas RAW, IDs, ausentes, extras e pedidos com eventos divergentes). Oito eventos em texto conferidos. O pedido de controle preservou o valor original. A reexecução de pedidos manteve 368.999 linhas. Também foi confirmada a recusa de uma alteração de hash e a reversão de uma carga inválida.

O aceite refere-se à fidelidade ao arquivo. A conversão de tipos e a decisão sobre as duas exceções de calendário da fonte continuam previstas para o dia 3. O histórico de execuções e a demonstração formal de reprocessamento do lote completo pertencem ao dia 4.
