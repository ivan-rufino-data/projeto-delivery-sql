# Delivery DW

**PostgreSQL · Python · Power BI** · Janeiro a abril de 2021

Pipeline de dados para acompanhar pedidos, valor bruto movimentado (GMV) e cancelamentos de uma operação de delivery. A [Sprint 01](docs/sprint_01.md) foi encerrada em 16/12/2026 com as sete etapas concluídas.

A importação histórica tinha **559.316 linhas**, mas cobria apenas **37,89% dos pedidos** da fonte. Mesmo com a carga corrigida, juntar entregas e pagamentos diretamente ao pedido inflava o GMV em **R$ 5.699.288,21** no lote de referência.

O pipeline reconcilia cada arquivo com o banco e agrega entregas e pagamentos antes de calcular os indicadores. Os **368.999 pedidos** da fonte chegaram ao Data Warehouse com IDs únicos. Na [validação final](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/9#issuecomment-7776492736), os resultados do Power BI coincidiram com a referência SQL nas **16 comparações**.

[Ver o painel](#painel-executivo) · [Reproduzir o pipeline](docs/pipeline_runbook.md) · [Consultar as métricas](docs/business_rules.md) · [Examinar as evidências](docs/data_quality_report.md) · [Consultar o aceite da sprint](docs/sprint_01_d7.md)

## Resultados reconciliados

| Período de criação | Pedidos | GMV bruto | Ticket médio | Cancelados | Taxa |
|---|---:|---:|---:|---:|---:|
| Janeiro a abril de 2021 | 368.999 | R$ 38.800.730,73 | R$ 105,15 | 16.979 | 4,60% |
| Janeiro de 2021 | 75.027 | R$ 6.837.517,26 | R$ 91,13 | 3.254 | 4,34% |

O GMV bruto inclui pedidos cancelados. Dos R$ 38,80 milhões em pedidos criados, R$ 35,29 milhões correspondem a pedidos finalizados e R$ 3,51 milhões a cancelados. Essa separação permite distinguir demanda registrada de pedidos concluídos. A apuração de receita exigiria conciliação financeira.

O excesso de R$ 5,70 milhões mede o efeito da junção anterior **sobre a mesma base reconciliada**. É uma distorção de relatório, sem evidência de perda financeira. [Ver o diagnóstico SQL](sql/audit/sprint_01_d6_diagnostico.sql) e [os resultados antes e depois](docs/data_quality_report.md#efeito-das-junções).

## Painel Executivo

![Painel Executivo da D6 com os quatro cartões, evolução do GMV, estado, canal e faixas de ciclo, entre janeiro e abril de 2021](docs/evidencias/sprint-01/d6-painel-lote-final.webp)

[Comparar com janeiro](docs/evidencias/sprint-01/d6-painel-janeiro-final.webp) · [Abrir o arquivo do Power BI](dashboard/delivery_dashboard.pbix) · [Ver a consulta DAX](dashboard/d6_conferencia.dax) · [Conferir os valores exatos da D6](docs/evidencias/sprint-01/d6-dax.csv)

Use a aba **Painel Executivo** do PBIX. A aba legada `Página 1` fica fora do aceite. As capturas acima documentam a D6. O [registro da D7](docs/sprint_01_d7.md#aceite-do-power-bi) informa a atualização da G8 em 15/12/2026 às 13h08. A [conferência DAX da G8](docs/evidencias/sprint-01/d7-g8-dax.csv) confirmou os dois períodos nas duas origens, com todas as 16 diferenças iguais a zero.

## Arquitetura e decisões de engenharia

```mermaid
flowchart TD
    A["7 arquivos CSV"] --> B["raw_texto · arquivo, lote e SHA-256"]
    B --> C["staging · conversão e classificação"]
    C -->|Válidos| D["dw · dimensões e fatos"]
    C -->|Rejeitados| R["staging.d3_rejeitados · campo e motivo"]
    D --> E["analytics · pedidos e agregados"]
    E --> F["Power BI · Painel Executivo"]
    B -.-> H["auditoria · duas rodadas da D4"]
    C -.-> H
```

| Decisão | Competência demonstrada | Implementação |
|---|---|---|
| Preservar o texto e identificar os bytes de cada arquivo | Ingestão rastreável com Python e PostgreSQL | [Carga por lote](python/carregar_raw_textual.py) |
| Interpretar datas explicitamente e separar rejeições de alertas | Contratos de dados e tratamento de exceções | [Conversão](python/converter_staging.py) |
| Comparar conteúdo nas duas direções, inclusive registros rejeitados | Teste de idempotência | [Reprocessamento](python/reprocessar_lote.py) |
| Preservar o detalhe de cada evento e validar a fato antes do commit | Modelagem dimensional e transações | [Fatos](sql/03_facts.sql) e [validação do DW](sql/d5_validar.sql) |
| Agregar relações de um para muitos antes de calcular o GMV | Modelagem analítica e reconciliação SQL e DAX | [Views](sql/04_views.sql) e [testes](sql/d6_validar.sql) |

## Como reproduzir

O [manual operacional](docs/pipeline_runbook.md) cobre a instalação em banco isolado, os comandos de cada etapa e a conferência no Power BI Desktop. O lote `sprint01-d2` contém **1.154.523 registros em sete arquivos**. As validações usam o inventário e os períodos dessa versão.

**Escopo da Sprint 01** · Pipeline em lote, reconciliação e painel. A [revisão de encerramento](docs/sprint_01_d7.md) registra os limites de reprodução e as prioridades propostas para a Sprint 02.

**Dados e autoria** · Projeto educacional de Ivan Rufino com [arquivos de delivery](data/raw/) de origem declarada no Kaggle. O repositório não identifica a página exata da publicação original nem a licença da base. [GitHub](https://github.com/ivan-rufino-data) · [LinkedIn](https://www.linkedin.com/in/ivan-rufino-data/)
