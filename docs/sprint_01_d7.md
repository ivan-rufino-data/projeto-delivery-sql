# Sprint 01 · D7.3-H · Registro de aceite

[Visão do projeto](../README.md) · [Manual operacional](pipeline_runbook.md) · [Qualidade](data_quality_report.md) · [Regras de negócio](business_rules.md) · [Issue #9](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/9)

**Sprint encerrada em 16/12/2026** · Branch `sprint-01/data-reliability` · Lote `sprint01-d2` · Aceite por Ivan Rufino

**Resultado** · G1 a G8 aprovadas e sete issues concluídas (#3 a #9). O [CSV da G8](evidencias/sprint-01/d7-g8-dax.csv) registra **16 de 16 comparações sem divergência** entre o Power BI e a referência SQL. O escopo funcional da Sprint 01 está congelado.

**Encerramento** · Em 16/12/2026 às 12h40, horário de Brasília, Ivan Rufino publicou o [comentário de aceite](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/9#issuecomment-7776492736) e encerrou a [issue #9 como concluída](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/9#event-39599703812). O histórico registra a mudança automática de status dois segundos depois. Ivan confirmou o cartão da D7 em **Done** no quadro privado **Delivery DW - Sprint 01**.

A Sprint 01 recuperou a cobertura dos 229.170 pedidos ausentes na carga anterior. O DW passou a representar todos os 368.999 pedidos da fonte, um por ID. No mesmo conjunto de pedidos, a correção das junções retirou 73.240 linhas excedentes e R$ 5.699.288,21 de dupla contagem no GMV. O [relatório de qualidade](data_quality_report.md) separa a investigação da carga histórica do teste das junções.

## Rastreabilidade da entrega

Os links de commit identificam a revisão que registrou cada marco. Os documentos diários refletem a situação de sua data. Este registro consolida as decisões posteriores.

| Etapa | Resultado e evidência | Implementação ou consulta | Commit |
|---|---|---|---|
| [D1 · #3](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/3) | [Diagnóstico](investigacao-2026-12-02.md) de 139.829 IDs presentes em 559.316 linhas | [Baseline histórica](../sql/audit/sprint_01_baseline.sql) | [997001a](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/997001acbead6e11c74dfbc216340beaf9aee428) |
| [D2 · #4](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/4) | [Sete arquivos reconciliados](sprint_01_d2.md), com 1.154.523 linhas | [Ingestão por lote](../python/carregar_raw_textual.py) | [34c8f4a](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/34c8f4a7bfd03e4dafd5c0b427a1397a6d9c2b0c) |
| [D3 · #5](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/5) | [Staging](sprint_01_d3.md) sem rejeições e com dois alertas de calendário | [Conversão](../python/converter_staging.py) e [auditoria](../sql/audit/sprint_01_d3_staging.sql) | [44a0664](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/44a0664541821eb24d485f3a863edc4e50baef75) |
| [D4 · #6](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/6) | [Duas rodadas](sprint_01_d4.md) e 21 comparações sem diferenças | [Teste](../python/reprocessar_lote.py) e [histórico](../sql/audit/sprint_01_d4_reprocessamento.sql) | [dc1fdaf](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/dc1fdaf782f2006be2faa63a0696ae3977b89770) |
| [D5 · #7](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/7) | [Fato reconciliada](sprint_01_d5.md), 368.999 IDs e 120 datas | [Transação](../sql/sprint_01_d5.sql) e [auditoria](../sql/audit/sprint_01_d5_dw.sql) | [a366350](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/a3663501f5dbbdc926dd1a05e0cc99945e3602ce) |
| [D6 · #8](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/8) | [Aceite SQL e Power BI](sprint_01_d6.md), lote e janeiro | [Views e validação](../sql/sprint_01_d6.sql) e [DAX](../dashboard/d6_conferencia.dax) | [3fe15d2](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/3fe15d27bd54919713b6c5c19ab5120092a0d7ed) |

Na D7, a versão reconciliada do [PBIX](../dashboard/delivery_dashboard.pbix) foi incorporada em [c82d1be](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/c82d1be1dd7d63e6de92ec1ef808c03b893077ed). Esse marco substitui a ressalva do relato da D6 sobre o painel ainda local. A correção da dependência SQL entrou em [4ad9704](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/4ad970462cd7641f1bc0dac52cfd43c3e76dd033). A revisão de [.gitignore](../.gitignore) em [062acce](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/062acce494008a604586e6c9232fe6fd42891246) é a base técnica desta documentação.

## Reprodução técnica e auditorias

O responsável registrou a preservação da cópia de segurança e a conferência de integridade por hash. A reprodução foi feita em `delivery_dw_d7_test`. Os resultados abaixo consolidam os relatos operacionais de G1 a G7. As capturas históricas da pasta [evidências](evidencias/sprint-01/) pertencem às etapas originais.

| Verificação | Resultado da reprodução | Critério |
|---|---|---|
| Arquivos, RAW e staging | 7 arquivos e 1.154.523 registros reconciliados | Fonte igual à RAW e à soma de válidos e rejeitados, sem diferenças de cobertura |
| G4 · Idempotência | Teste `292db306-d873-4f9c-b888-b718dc3c1d07`, duas execuções, 21 de 21 comparações iguais | Mesmas entradas e regras, sem linhas exclusivas ou alteradas |
| Pedidos e calendário | 368.999 pedidos e 120 de 120 datas | Uma linha por pedido, chaves e datas consistentes |
| Indicadores SQL | Diferenças zero nos dois períodos | DW, 360 e diária equivalentes nas quatro métricas |
| Codificação | UTF-8 confirmado após correção | Texto de controle recuperado corretamente |

O teste histórico da D4, de 04/12, é `b02881c4-fc4a-433d-918c-063802903932`, execuções 1 e 2 no banco original. Use o UUID do ambiente em questão ao [consultar o histórico](pipeline_runbook.md). Os identificadores são gerados por execução.

## Não conformidades

| Registro | Sintoma e causa | Tratamento e comprovação | Situação |
|---|---|---|---|
| D7-NC-001 | O texto `válido` apareceu corrompido como `vÃ¡lido`. A interpretação dos arquivos SQL UTF-8 pelo cliente estava incorreta | Ajuste de `PGCLIENTENCODING=UTF8` e recriação das definições afetadas. A conferência do valor no banco retornou `encoding_correto = true`. A exibição no terminal exige configuração própria | Resolvida no ambiente da reprodução |
| D7-NC-002 | O Power BI dependia de `analytics.vw_gmv_net_daily`, existente no ambiente original e ausente na instalação nova | A definição passou a integrar [04_views.sql](../sql/04_views.sql). Testes locais T01 a T04 reportados como aprovados, com 120 datas, saldo zero e nenhuma divergência diária. A atualização do modelo foi confirmada | Resolvida, [correção versionada](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/4ad970462cd7641f1bc0dac52cfd43c3e76dd033) |

O novo contrato diário separa 352.020 pedidos finalizados e 16.979 cancelados. O [dicionário](business_rules.md#gmv-de-finalizados-e-cancelados) explica o significado de `net_gmv`. As duas divergências de calendário da fonte continuam registradas como alertas de negócio. A causa das quatro ocorrências na RAW antiga permanece indeterminada.

## Aceite do Power BI

| Item de controle | D6 · Aceite de referência | G8 · Reprodução da D7 |
|---|---|---|
| Atualização do modelo | 09/12/2026 às 11h52 | **15/12/2026 às 13h08**, horário local informado por Ivan Rufino |
| Resultado visual | [Lote](evidencias/sprint-01/d6-painel-lote-final.webp) e [janeiro](evidencias/sprint-01/d6-painel-janeiro-final.webp) aprovados após os ajustes de filtros | Atualização e indicadores corretos informados pelo responsável após a correção local da NC-002 |
| Resultado SQL | [Diagnóstico e seis linhas de reconciliação](evidencias/sprint-01/d6-sql.webp) | Diferenças SQL zeradas na reprodução, conforme registro operacional |
| Resultado DAX | [CSV da D6](evidencias/sprint-01/d6-dax.csv) com 4 linhas e 16 diferenças zeradas | [CSV da G8](evidencias/sprint-01/d7-g8-dax.csv) com 4 linhas e 16 diferenças zeradas |
| Decisão | D6 aceita | G8 aprovada. Banco e horários confirmados pelo responsável |

A atualização local da G8 antecede o commit de 16/12 que versionou a correção. O horário do commit identifica a publicação do SQL e não substitui o horário da atualização. O PBIX de `c82d1be` também antecede essa atualização.

### Resultado da conferência da G8

| Recorte | Pedidos | GMV bruto | Cancelados | Taxa | Ticket de controle |
|---|---:|---:|---:|---:|---:|
| 01/01 a 30/04/2021 | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | R$ 105,15 |
| 01/01 a 31/01/2021 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | R$ 91,13 |

A tabela resume os resultados da 360 e da Diária. Cada origem produziu uma linha para o lote e outra para janeiro. As quatro linhas foram confrontadas com a [referência SQL da D6](sprint_01_d6.md) para o lote `sprint01-d2`. Pedidos, GMV, cancelados e taxa coincidem em todos os recortes. As colunas `DifPedidos`, `DifGMV`, `DifCancelados` e `DifPP` são zero em cada linha. O ticket foi calculado à parte por GMV ÷ pedidos e fica fora das 16 comparações.

**Origem da evidência** · As quatro linhas foram recebidas em texto em 16/12/2026. O [CSV da G8](evidencias/sprint-01/d7-g8-dax.csv) preserva os valores e a ordem enviados, com cabeçalho da [consulta DAX](../dashboard/d6_conferencia.dax) e separador por vírgula. O arquivo da D6 permanece intacto. Ivan Rufino confirmou a conexão do modelo ao banco `delivery_dw_d7_test` e a execução da consulta DAX em **16/12/2026 às 12h25**, horário local.

## Critérios atendidos no encerramento da issue #9

- [x] Consolidar arquitetura, dependências e competências demonstradas no [README](../README.md).
- [x] Registrar comandos, verificações por etapa, rejeições, regras de retomada e consulta das duas execuções no [manual](pipeline_runbook.md).
- [x] Explicar granularidade, fórmulas, calendário e limites de interpretação no [dicionário](business_rules.md).
- [x] Comparar cenários, identificar causas comprovadas e separar hipóteses no [relatório](data_quality_report.md).
- [x] Vincular o aceite D6 e registrar a hora da atualização da G8, as não conformidades e as correções.
- [x] Registrar e conferir a evidência DAX da G8 nos dois períodos e nas duas origens.
- [x] Vincular à issue #9 a [revisão publicada da sprint](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/a5a5227d82270105dfbd48fddf36d37fa22c6aed), a evidência da G8 e a documentação.
- [x] Encerrar a issue como **Completed** e confirmar o cartão da D7 em **Done**.

O aceite se refere ao lote e ao modelo identificados neste registro. A revisão de encerramento atualiza a documentação e preserva os resultados das cargas e auditorias.

## Retrospectiva e backlog proposto para a Sprint 02

**O que funcionou** · Conferir IDs em ambas as direções revelou o que o total de linhas escondia. Testar janeiro isoladamente expôs falhas de filtro mesmo com cartões corretos. Reproduzir em banco limpo revelou uma dependência que a instalação original já atendia.

| Prioridade | Próxima ação | Critério proposto |
|---|---|---|
| 1 | Verificar o contrato das consultas do PBIX em uma instalação vazia antes do aceite | Detectar view ou coluna ausente e incompatibilidade de tipo antes de atualizar o painel. Incluir a verificação de UTF-8 |
| 2 | Revisar a aba legada `Página 1` e a cobertura de filtros por estado e canal | Substituir somas de taxas e tickets diários por medidas ponderadas ou retirar a página após revisão. Conferir recortes contra o SQL |
| 3 | Planejar a evolução para múltiplos lotes | Definir identificação do lote nas fatos, tratamento de correções e reconciliação incremental por chave antes de alterar a carga |

As propostas ficam fora da Sprint 01. O uso atual restringe-se ao inventário auditado e a um único conjunto de pedidos no DW.
