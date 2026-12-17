# Sprint 01 — Data Reliability & Pipeline Refactoring

**Projeto** Delivery DW · **Período planejado** 02 a 08/12/2026 · **Capacidade estimada** 26 horas · **Encerrada em 16/12/2026**

As sete etapas foram concluídas. O [registro final da D7](sprint_01_d7.md) reúne os resultados, as duas não conformidades resolvidas, o aceite do Power BI e a retrospectiva. Para reproduzir o lote, siga o [manual operacional](pipeline_runbook.md).

**Meta** Rastrear os sete arquivos até a camada RAW, demonstrar que cada linha recebe um destino e que reprocessar o mesmo lote preserva o resultado. Para pedidos, a referência desta versão é 368.999 IDs. A reconciliação de pedidos e das datas operacionais precede a validação de GMV, pedidos por dia e cancelamentos no Power BI.

## Quadro da sprint

| Dia | Trabalho | Critério de aceite | Situação |
|---|---|---|---|
| 1 · 02/12 | Auditar fontes e reproduzir a falha de ingestão de pedidos | Inventário dos sete CSVs, experimento controlado e resultado comparado ao banco de Ivan | Concluído em 02/12. [Investigação, resultados do pgAdmin e evidências](investigacao-2026-12-02.md) |
| 2 · 03/12 | Preservar o conteúdo dos CSVs em RAW textual com identificação de arquivo e lote | Contagem por arquivo coincide com a origem. Em pedidos, 368.999 IDs e diferenças vazias nos dois sentidos | Concluído em 03/12. Sete arquivos reconciliados no delivery_dw de Ivan, com 1.154.523 linhas no lote. [Validação da D2](sprint_01_d2.md) · [Captura do lote](evidencias/sprint-01/d2-lote-completo.webp) |
| 3 · 04/12 | Converter tipos em staging e aplicar regras de qualidade | Válidos + rejeitados = linhas do lote. Cada rejeição tem motivo. As duas divergências de calendário têm tratamento documentado | Concluído em 04/12. [Aceite no delivery_dw](sprint_01_d3.md) com 1.154.523 registros válidos e duas divergências de calendário entre os 368.999 pedidos |
| 4 · 05/12 | Reexecutar o mesmo lote | Mesmos IDs e valores no destino, sem duplicações. As duas execuções ficam identificáveis no histórico | Concluído em 04/12. [Aceite da D4 no delivery_dw](sprint_01_d4.md) com duas execuções e 21 comparações sem diferenças nos sete arquivos |
| 5 · 06/12 | Reconciliar staging e DW | Pedidos válidos e fato conciliados por ID. Calendário e chaves das dimensões verificados | Concluído em 06/12. [Aceite da D5 e evidências](sprint_01_d5.md) com 368.999 pedidos únicos na fato, sem ausentes, extras, duplicações ou erros de data, loja e canal |
| 6 · 07/12 | Reconciliar SQL e Power BI | Pedidos, GMV e cancelamentos conferidos sob os mesmos filtros e datas, inclusive em um mês afetado pela inversão | Concluído em 09/12. [Aceite da D6](sprint_01_d6.md) com SQL e DAX reconciliados e filtros conferidos no [lote](evidencias/sprint-01/d6-painel-lote-final.webp) e em [janeiro](evidencias/sprint-01/d6-painel-janeiro-final.webp). Modelo atualizado em 09/12/2026 às 11h52 |
| 7 · 08/12 | Fechar a entrega | Evidências, limitações, instruções de reexecução e retrospectiva registradas | Concluído em 16/12. [G1 a G8 aprovadas](sprint_01_d7.md), [aceite publicado na issue #9](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/9#issuecomment-7776492736) e cartão em Done |

## Dia 1 · Inventário das fontes

Revisão do repositório auditada `2e62aff`. Leitura CSV com cabeçalho, delimitador vírgula e contagem de registros lógicos. A chave conferida é a primeira coluna de cada arquivo. Todos os registros têm a quantidade de campos do respectivo cabeçalho. Nenhuma chave vazia foi encontrada.

| Arquivo | Chave | Colunas | Registros | IDs distintos |
|---|---|---:|---:|---:|
| orders.csv | order_id | 29 | 368.999 | 368.999 |
| deliveries.csv | delivery_id | 5 | 378.843 | 378.843 |
| payments.csv | payment_id | 6 | 400.834 | 400.834 |
| stores.csv | store_id | 7 | 951 | 951 |
| hubs.csv | hub_id | 6 | 32 | 32 |
| drivers.csv | driver_id | 3 | 4.824 | 4.824 |
| channels.csv | channel_id | 3 | 40 | 40 |

Os arquivos `stores.csv` e `hubs.csv` contêm bytes inválidos em UTF-8 e puderam ser lidos com Windows-1252. Considerar essa diferença na ingestão do dia 2. SHA-256 do `orders.csv` auditado, calculado sobre os bytes versionados no ambiente de teste, `8373f1c5ad482a6028963ca45b238270d56f8cfbc83c973b51f979cf2797bf5e`.

## Dia 1 · Experimento com pedidos

Usei o motor PostgreSQL 17.5 via PGlite, a definição de `raw.orders` do repositório e o arquivo completo. A estrutura converte oito campos de eventos para `timestamp` já na ingestão. Em cada teste carreguei uma tabela vazia via `COPY`, com CSV, cabeçalho e `ON_ERROR ignore`. Essa última opção permite observar quantas linhas sobrevivem aos erros de conversão. A única variável entre os testes foi `DateStyle`.

| Configuração | IDs carregados | IDs da fonte ausentes | IDs extras | Datas de criação divergentes¹ |
|---|---:|---:|---:|---:|
| ISO, DMY | 139.829 | 229.170 | 0 | 130.153 |
| ISO, MDY | 368.999 | 0 | 0 | 2 |

¹ Linhas em que a data de `order_moment_created` difere da combinação de `order_created_year`, `order_created_month` e `order_created_day`. Todos os pedidos carregados eram comparáveis. Os totais de ausentes e extras foram verificados por identidade de pedido contra o CSV carregado como texto.

**Um pedido aceito com a data errada.** O pedido `68553373` contém `1/2/2021 12:00:05 AM`. O calendário do arquivo indica 2 de janeiro. A carga DMY gravou 1º de fevereiro. Assim, conferir apenas o total de pedidos aceitos deixaria passar um erro nos agregados mensais.

**Duas exceções na própria fonte.** Em MDY, o evento do pedido `73891911` ocorre em 27/01 e os campos separados indicam 26/01. Para `87132912`, os valores são 31/03 e 30/03. Os eventos estão à meia-noite. Na [D3](sprint_01_d3.md), a data do evento prevaleceu e os dois alertas foram preservados.

**Comparação concluída em 02/12.** DMY com descarte de erros de conversão reproduziu os mesmos totais de IDs presentes, ausentes e com data divergente observados no banco. Ivan confirmou a importação pelo pgAdmin e a indisponibilidade do histórico. O comando original, o tratamento de erros e a quantidade de execuções permanecem indeterminados. As quatro ocorrências por ID foram medidas separadamente no banco.

## Ponto de controle no pgAdmin

1. Abra o Query Tool no banco `delivery_dw`.
2. Abra e execute [sprint_01_baseline.sql](../sql/audit/sprint_01_baseline.sql). A consulta lê `raw.orders_text_audit` e `raw.orders` e retorna uma linha.
3. Guarde essa linha com a data de execução. Compare tanto os IDs ausentes e extras quanto as divergências de calendário com o experimento. Se o banco já passou por uma recarga, registre o estado observado.

## Reprodução opcional do teste de importação

Em `psql` 17, a partir da raiz do repositório, conectado a um PostgreSQL 17 com a definição original de `raw.orders`, execute o bloco abaixo. Ele usa uma tabela temporária e encerra a transação com rollback. O descarte de erros reproduz a falha investigada no experimento.

```sql
\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE experimento_pedidos (LIKE raw.orders);

SET LOCAL datestyle TO 'ISO, DMY';
\copy experimento_pedidos FROM 'data/raw/orders.csv' WITH (FORMAT csv, HEADER true, ON_ERROR ignore)
SELECT count(*) AS linhas, count(DISTINCT order_id) AS ids,
       count(*) FILTER (
           WHERE order_moment_created::date <>
                 make_date(order_created_year, order_created_month, order_created_day)
       ) AS datas_divergentes
FROM experimento_pedidos;

TRUNCATE TABLE pg_temp.experimento_pedidos;
SET LOCAL datestyle TO 'ISO, MDY';
\copy experimento_pedidos FROM 'data/raw/orders.csv' WITH (FORMAT csv, HEADER true, ON_ERROR ignore)
SELECT count(*) AS linhas, count(DISTINCT order_id) AS ids,
       count(*) FILTER (
           WHERE order_moment_created::date <>
                 make_date(order_created_year, order_created_month, order_created_day)
       ) AS datas_divergentes
FROM experimento_pedidos;
ROLLBACK;
```
