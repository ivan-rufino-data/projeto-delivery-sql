# Qualidade de dados e evidências

[Início](../README.md) · [Reprodução](pipeline_runbook.md) · [Métricas](business_rules.md) · [Aceite e pendências](sprint_01_d7.md)

**Escopo** · Sete arquivos do lote `sprint01-d2`. O controle de origem cobre todos os arquivos. A reconciliação detalhada do DW e os indicadores aceitos concentram-se em pedidos. A revisão documental de 16/12/2026 consolida as execuções anteriores.

## Duas falhas com efeitos diferentes

| Controle | Antes | Depois | Evidência |
|---|---:|---:|---|
| Pedidos distintos representados na RAW | 139.829 de 368.999 (37,89%) | 368.999 de 368.999 (100%) | [Cobertura histórica](evidencias/sprint-01/cobertura.png) e [nova carga](evidencias/sprint-01/d2-pedidos-reconciliacao.webp) |
| IDs ausentes / extras | 229.170 / 0 | 0 / 0 | [D1](investigacao-2026-12-02.md) e [D2](sprint_01_d2.md) |
| Ocorrências por pedido presente | 4 | 1 | [Repetição](evidencias/sprint-01/linhas-por-pedido.png) e [fato de pedidos](evidencias/sprint-01/d5-cobertura.webp) |
| Linhas na 360, com a mesma fato da D5 | 442.239 | 368.999 | [Diagnóstico e reconciliação](evidencias/sprint-01/d6-sql.webp) |
| GMV do lote na mesma comparação | R$ 44.500.018,94 | R$ 38.800.730,73 | [SQL de diagnóstico](../sql/audit/sprint_01_d6_diagnostico.sql) |

A primeira comparação mede perda de cobertura na ingestão. A segunda isola o efeito das junções **depois** da correção da carga. Misturar os dois cenários atribuiria o valor inflado à base histórica incompleta.

### Datas e importação histórica

A [investigação de 02/12](investigacao-2026-12-02.md) identificou 559.316 linhas na antiga `raw.orders`. Cada um dos 139.829 IDs presentes aparecia quatro vezes. Em 520.612 linhas de 130.153 pedidos, a [inversão entre dia e mês](evidencias/sprint-01/inversao.png) explica a diferença entre o evento e os componentes de data.

Dos 229.170 ausentes, [227.156 tinham dia de criação maior que 12 e 2.014 tinham outro evento nessa condição](evidencias/sprint-01/eventos-ausentes.png). [Nenhum presente apresentou esse padrão](evidencias/sprint-01/eventos-presentes.png). Ao ler mês/dia como dia/mês, um dia maior que 12 ocupa a posição de um mês inválido. Datas ambíguas podem passar e ficar invertidas.

O [experimento controlado](sprint_01.md) com `ISO, DMY` e `ON_ERROR ignore` reproduziu os totais por ID. Com `ISO, MDY`, entraram os 368.999 pedidos. A importação via pgAdmin foi relatada, mas o histórico se perdeu. Permanecem sem comprovação as opções da sessão original, o número de importações e a causa das quatro ocorrências por ID.

**Prevenção aplicada** · A RAW preserva os textos. A staging interpreta o formato de forma explícita e compara o evento com os componentes. A reconciliação confronta as chaves nos dois sentidos, além de contar linhas.

## Cobertura da fonte até a staging

| Arquivo | Chave | Leitura | Linhas na fonte, RAW e válidos | Rejeitados |
|---|---|---|---:|---:|
| channels.csv | `channel_id` | UTF-8 | 40 | 0 |
| deliveries.csv | `delivery_id` | UTF-8 | 378.843 | 0 |
| drivers.csv | `driver_id` | UTF-8 | 4.824 | 0 |
| hubs.csv | `hub_id` | Windows-1252 | 32 | 0 |
| orders.csv | `order_id` | UTF-8 | 368.999 | 0 |
| payments.csv | `payment_id` | UTF-8 | 400.834 | 0 |
| stores.csv | `store_id` | Windows-1252 | 951 | 0 |
| **Total** | **7 arquivos** | | **1.154.523** | **0** |

- **D2** · Cabeçalhos e contagens conferem com o inventário. Chaves preenchidas e únicas por arquivo. A conferência compara posição e campos do CSV com a RAW. [Manifesto](evidencias/sprint-01/d2-lote-completo.webp) · [Oito eventos de criação e andamento](evidencias/sprint-01/d2-pedidos-reconciliacao.webp)
- **D3** · Para cada arquivo, `fonte = RAW = válidos + rejeitados`. Saldo, ausentes, extras e classificações duplicadas iguais a zero. A classificação é controlada por posição e chave. [Resultado por arquivo](evidencias/sprint-01/d3-reconciliacao.webp)
- **D4** · Duas rodadas com os mesmos arquivos e regras. Sete arquivos × três destinos (RAW, válidos e rejeitados) geram 21 comparações. Nenhuma linha exclusiva de uma rodada ou com conteúdo alterado. [Histórico](evidencias/sprint-01/d4-historico.webp) · [Arquivos](evidencias/sprint-01/d4-arquivos.webp) · [Comparações](evidencias/sprint-01/d4-comparacao.webp)

O teste da D4 cobre a releitura da RAW e a reclassificação da staging. Seu alcance termina antes da publicação do DW e da atualização do Power BI.

## Calendário e integridade do DW

A D5 confirmou 368.999 linhas e 368.999 IDs em `dw.fact_orders`, com 120 datas de 01/01 a 30/04/2021. O controle encontrou zero ausentes, extras, duplicações, rejeitados na fato ou divergências de data, loja, canal e demais campos comparados. [Cobertura](evidencias/sprint-01/d5-cobertura.webp) · [Integridade](evidencias/sprint-01/d5-integridade.webp) · [Validação SQL](../sql/d5_validar.sql)

| Pedido | Componentes da fonte | Evento interpretado | Data na staging e no DW | Decisão |
|---|---|---|---|---|
| `68553373` | 02/01/2021 | 02/01/2021 00:00:05 | 02/01/2021 | Controle da inversão histórica. A leitura anterior gerava 01/02 |
| `73891911` | 26/01/2021 | 27/01/2021 00:00:00 | 27/01/2021 | Alerta de calendário |
| `87132912` | 30/03/2021 | 31/03/2021 00:00:00 | 31/03/2021 | Alerta de calendário |

Os [dois alertas](evidencias/sprint-01/d3-total-calendario.webp) já estão na fonte. A origem da diferença de um dia permanece desconhecida. Ambos os pedidos seguem válidos pela regra da data do evento. Isso explica por que há dois alertas na staging e zero erros de transferência para o DW. [Comparação na staging](evidencias/sprint-01/d3-controles.webp) · [Controles no DW](evidencias/sprint-01/d5-controles.webp)

## Efeito das junções

O [diagnóstico da D6](../sql/audit/sprint_01_d6_diagnostico.sql) reconstituiu a multiplicidade da junção antiga sobre a fato reconciliada. Dos pedidos, 18.724 tinham várias entregas e 48.818 vários pagamentos. Como 2.292 pertenciam aos dois grupos, **65.250 pedidos distintos** foram repetidos e geraram **73.240 linhas excedentes**.

| Recorte | Linhas antes → depois | GMV antes → depois | Excesso de GMV | Cancelamentos excedentes |
|---|---:|---:|---:|---:|
| Lote | 442.239 → 368.999 | R$ 44.500.018,94 → R$ 38.800.730,73 | R$ 5.699.288,21 | 354 |
| Janeiro | 87.214 → 75.027 | R$ 7.723.219,69 → R$ 6.837.517,26 | R$ 885.702,43 | 77 |

A [correção](../sql/04_views.sql) agrega cada relação antes de juntá-la. O [controle transacional](../sql/d6_validar.sql) compara ID, data, status e valor entre fato e 360 com `EXCEPT ALL` nos dois sentidos. Um `FULL JOIN` por dia verifica existência, unicidade, volume, GMV, cancelados e taxa. O [resultado](evidencias/sprint-01/d6-sql.webp) traz seis linhas, três origens por recorte, com diferenças zeradas. Na diária, `ids` fica nulo por definição.

## Conferência do Power BI

A [consulta DAX](../dashboard/d6_conferencia.dax) confronta o modelo carregado com constantes de teste deste lote. Os valores observados abaixo foram transcritos do [CSV da D6](evidencias/sprint-01/d6-dax.csv). A coluna final apresenta as diferenças na ordem pedidos, GMV em reais, cancelados e taxa em pontos percentuais.

| Período | Origem | Pedidos | GMV | Cancelados | Taxa | Diferenças |
|---|---|---:|---:|---:|---:|---|
| Lote | 360 | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | 0 / 0,00 / 0 / 0,00 |
| Lote | Diária | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | 0 / 0,00 / 0 / 0,00 |
| Janeiro | 360 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | 0 / 0,00 / 0 / 0,00 |
| Janeiro | Diária | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | 0 / 0,00 / 0 / 0,00 |

Na D6, as 16 diferenças foram zero. O ticket, calculado à parte pelo GMV dividido pelo volume, conferiu com os cartões de R$ 105,15 e R$ 91,13. A consulta não certifica os campos dos gráficos. Na [primeira captura de janeiro](evidencias/sprint-01/d6-painel-janeiro-inicial.webp), os cartões mudavam, mas a linha ainda mostrava abril. Na [captura corrigida](evidencias/sprint-01/d6-painel-janeiro-final.webp), a linha termina em janeiro e as faixas de ciclo respondem ao período.

## Reprodução da D7 e alcance da evidência

Os registros operacionais de `delivery_dw_d7_test` indicam aprovação de G1 a G7. A nova execução da D4, sob o UUID `292db306-d873-4f9c-b888-b718dc3c1d07`, confirmou duas rodadas e 21 comparações sem diferenças. A reprodução confirmou 368.999 pedidos, 120 de 120 datas e diferenças SQL zeradas. O [registro da D7](sprint_01_d7.md#não-conformidades) descreve os incidentes de codificação e dependência do modelo.

Na validação da `vw_gmv_net_daily`, a consolidação informada para 120 datas foi de 352.020 finalizados e 16.979 cancelados. O GMV de finalizados somou R$ 35.293.230,28 e o de cancelados R$ 3.507.500,45. O saldo foi zero e a conferência por data não apontou divergências. Esses resultados são registros da execução local, separados das capturas da D6. O validador `d6_validar.sql` cobre a 360 e a diária de KPIs. A [conferência específica da view de finalizados](pipeline_runbook.md#conferir-a-dependência-do-pbix) é complementar.

**G8** · Atualização do Power BI em 15/12/2026 às 13h08, horário local informado pelo responsável. Indicadores visuais reportados como corretos. A consulta DAX foi executada em **16/12/2026 às 12h25** no modelo conectado a `delivery_dw_d7_test`, conforme confirmação de Ivan Rufino. Os resultados da nova conferência estão no [CSV da G8](evidencias/sprint-01/d7-g8-dax.csv). As quatro combinações de período e origem coincidem com a referência SQL. As 16 diferenças são zero, inclusive no GMV ao centavo. As taxas recalculadas por cancelados ÷ pedidos são 4,60% no lote e 4,34% em janeiro. Os dados reproduzem os valores da D6, com [registro de aceite separado](sprint_01_d7.md#aceite-do-power-bi).
