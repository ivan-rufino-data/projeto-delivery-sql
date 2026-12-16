# Sprint 01 · D6 · Conferência do DW, das views e do Power BI

[Issue #8](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/8) · Início em 06/12/2026 · Lote `sprint01-d2` · **Concluída em 09/12/2026**

O [aceite da D5](https://github.com/ivan-rufino-data/projeto-delivery-sql/blob/a3663501f5dbbdc926dd1a05e0cc99945e3602ce/docs/sprint_01_d5.md) estabelece a referência de 368.999 pedidos. A D6 verifica se as views e os cartões mantêm esses pedidos e seus valores. A correção passou em PostgreSQL 17.6 isolado. Em 07/12/2026, a reconciliação SQL foi aprovada no banco local. A consulta DAX conferiu nos dois períodos. A primeira revisão visual identificou gráficos que mantêm o período completo quando janeiro está selecionado. As capturas finais do lote e de janeiro confirmam o ajuste em 09/12/2026. A reconciliação e a revisão visual foram aprovadas.

**Atualização do modelo na D6** em 09/12/2026 às 11h52, conforme informado por Ivan Rufino. O aceite reúne o SQL, a saída DAX e as capturas da versão local do painel. O [PBIX reconciliado](../dashboard/delivery_dashboard.pbix) foi versionado posteriormente, em [c82d1be](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/c82d1be1dd7d63e6de92ec1ef808c03b893077ed). A [D7](sprint_01_d7.md#aceite-do-power-bi) registra a nova conferência de dezembro.

## Aceite parcial · SQL em 07/12/2026

A [captura do diagnóstico e da conferência no pgAdmin](evidencias/sprint-01/d6-sql.webp) mostra o efeito dos joins antigos reconstruído a partir das fatos e o resultado após a correção da revisão `1b77541`.

| Período | Pedidos e IDs na 360 | GMV bruto | Cancelados | Taxa | Diferenças entre DW, 360 e diária |
|---|---:|---:|---:|---:|---|
| Lote | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | Todas iguais a zero |
| Janeiro de 2021 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | Todas iguais a zero |

A consulta de diagnóstico reproduziu 73.240 linhas excedentes e R$ 5.699.288,21 de excesso no GMV do lote. Em janeiro foram 12.187 linhas excedentes e R$ 885.702,43 de excesso. Na grade corrigida, a coluna `ids` é nula na diária porque a agregação por data não expõe IDs de pedidos. As quatro diferenças ficaram zeradas nas seis linhas.

## Aceite parcial · Consulta DAX em 07/12/2026

O [resultado informado no Power BI](evidencias/sprint-01/d6-dax.csv) reproduz as quatro linhas enviadas em texto. O cabeçalho segue a [consulta de conferência](../dashboard/d6_conferencia.dax). Para cada período, a 360 e a diária coincidiram com o SQL em pedidos, GMV, cancelados e taxa. As 16 diferenças foram zero. A coluna `TaxaPctBI` está em unidades percentuais. O valor 4,6 corresponde a 4,60%.

A consulta verifica os totais no modelo. A medida de taxa retorna uma fração e deve receber formato percentual sem multiplicação adicional por 100. Como conferência complementar, a divisão do GMV pelos pedidos dá ticket médio de R$ 105,15 no lote e R$ 91,13 em janeiro. O ticket foi calculado a partir dos totais e não integra as quatro métricas da saída DAX.

## Primeira revisão visual · 07/12/2026

| Captura | GMV exibido | Pedidos exibidos | Ticket médio | Taxa |
|---|---:|---:|---:|---:|
| [Lote completo](evidencias/sprint-01/d6-painel-lote-inicial.webp) | R$ 38,80M | 369K | R$ 105,15 | 4,60% |
| [Janeiro](evidencias/sprint-01/d6-painel-janeiro-inicial.webp) | R$ 6,84M | 75K | R$ 91,13 | 4,34% |

Os quatro cartões conferem na precisão exibida. A saída DAX registra os valores exatos e a quantidade de cancelados, ausente nas capturas. Com janeiro selecionado, a série temporal mantém os pontos até abril e a barra de SP exibe cerca de R$ 21 milhões, acima do GMV de janeiro de todos os estados. As duas imagens não mostram o horário da atualização do modelo.

Os gráficos auxiliares parecem inalterados. A causa provável é o uso de campos de tabelas agregadas que não recebem o filtro da 360. Na primeira revisão, o ajuste do PBIX local ainda estava em andamento. O [roteiro de ajuste dos visuais](d6_ajustes_power_bi.md) descreve os campos e os testes de cada gráfico.

## Revisão visual do lote · 09/12/2026

Na [captura final do lote](evidencias/sprint-01/d6-painel-lote-final.webp), o período vai de 01/01 a 30/04/2021, com todos os estados e canais. Os cartões exibem GMV de R$ 38,80 Mi, 369 mil pedidos, ticket médio de R$ 105,15 e taxa de cancelamento de 4,60%. Os quatro valores conferem com a referência na precisão exibida.

O eixo do gráfico de cancelamento apresenta as seis faixas em ordem crescente, de menos de 60 minutos a 180 minutos ou mais, sem prefixos numéricos.

## Revisão visual de janeiro · 09/12/2026

Na [captura final de janeiro](evidencias/sprint-01/d6-painel-janeiro-final.webp), o período vai de 01/01 a 31/01/2021, com todos os estados e canais. Os cartões exibem R$ 6,84 Mi de GMV, 75 mil pedidos, ticket médio de R$ 91,13 e taxa de cancelamento de 4,34%. A [conferência DAX](evidencias/sprint-01/d6-dax.csv) registra 75.027 pedidos, R$ 6.837.517,26 e 3.254 cancelados, com diferença zero frente ao DW.

A série de GMV termina em 31 de janeiro. A barra de SP passa de cerca de R$ 21 milhões no lote para R$ 3,3 milhões em janeiro. No gráfico de cancelamento, a taxa da faixa de 120 a 150 minutos passa de cerca de 3% para 5%, mantendo a ordem crescente das seis faixas. Esses valores por faixa são leituras aproximadas do gráfico.

## 1. Executar no pgAdmin

Extraia o ZIP numa pasta separada e conecte-se ao banco `delivery_dw` da D5. A carga anterior permanece válida. Execute os arquivos em ordem.

1. **01_diagnostico.sql** é somente leitura. Execute inteiro e salve as duas linhas. Ele calcula o efeito dos joins antigos usando as três fatos. Pode ser repetido após a correção.
2. **02_corrigir_e_validar.sql** atualiza a view de pedidos. Abra uma nova aba sem transação pendente e execute o arquivo inteiro. O script confere a D5, cria as views ausentes e compara os pedidos, cada dia e os dois períodos antes do commit. Salve a última grade com seis linhas.
3. **03_conferencia_sql.sql** repete só a consulta das seis linhas. Use se precisar recuperar o resultado. `ids` fica vazio na origem Diária porque ela já reúne os pedidos por data. Todas as colunas `dif_*` devem ser zero.

Em caso de erro, copie o texto da aba Messages. Se a transação ficou aberta, execute `ROLLBACK;` na mesma aba. Não remova as views para contornar um erro de compatibilidade. A definição local pode ser diferente da versão do repositório.

## 2. Atualizar e conferir o Power BI

1. No Power BI Desktop, abra `dashboard/delivery_dashboard.pbix` e salve uma cópia de trabalho. Use **Página Inicial → Atualizar** e aguarde o término. Verifique se a conexão aponta para `localhost` e `delivery_dw`. Registre o horário da atualização.
2. Abra **Exibição de consulta DAX** e crie uma consulta. Abra **04_power_bi.dax** como texto no VS Code ou no Bloco de Notas. Cole todo o conteúdo na consulta e execute. Se a instalação usar ponto e vírgula como separador de argumentos, use apenas a variante da pasta `separador_pt`.
3. Guarde as quatro linhas resultantes. A consulta calcula os dois períodos separadamente na 360 e na diária, fora dos filtros dos visuais. Os valores do BI vêm do modelo carregado. As quatro colunas de diferença comparam esses valores à referência SQL deste lote. Só use esta referência se os resultados locais da etapa SQL coincidirem com a tabela abaixo.
4. Confira os números e use **Atualizar modelo com alterações** para adicionar as cinco medidas da consulta ao modelo. Executar a consulta por si só não altera os cartões. Consulte a [orientação da Microsoft sobre medidas com escopo de consulta](https://learn.microsoft.com/pt-br/power-bi/transform-model/dax-query-view).
5. Em uma cópia da página executiva, troque os campos dos cartões pelas medidas **D6 Pedidos**, **D6 GMV** e **D6 Taxa de cancelamento**. Adicione um cartão com **D6 Cancelados**. Para o ticket, use **D6 Ticket médio**. Exiba valores completos, sem abreviações de mil ou milhão. Formate GMV e ticket em reais com duas casas e a taxa como percentual com duas casas.
6. Use a coluna simples `'analytics vw_order_360'[order_date]` no filtro de data dos cartões. Limpe o filtro antigo da diária e os filtros de estado, canal e status. Se trocar a segmentação na página executiva, use a mesma data da 360 no eixo do gráfico temporal e **D6 GMV** nos valores. No PBIX examinado, a tabela diária não tem relacionamento com a 360.
7. Capture os quatro indicadores de 01/01 a 30/04/2021 e depois de 01/01 a 31/01/2021, com o período visível. Uma consulta DAX correta ainda pode coexistir com um cartão usando o campo errado. Guarde também a data e a hora da atualização.

## 3. Critérios de aceite

| Período | Pedidos | GMV bruto | Cancelados | Taxa |
|---|---:|---:|---:|---:|
| 01/01 a 30/04/2021 | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% |
| 01/01 a 31/01/2021 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% |

- **Pedidos** correspondem às linhas de `dw.fact_orders` e aos IDs distintos. Na 360 também é obrigatório ter uma linha por ID.
- **GMV bruto** soma `order_amount` uma vez por pedido, inclusive os cancelados. O objetivo é reproduzir a definição de GMV bruto da sprint. Receita líquida, recebimentos e estornos têm regras próprias.
- **Cancelamento** usa o status do pedido `CANCELED`. O status de uma tentativa de entrega não decide o cancelamento do pedido.
- **Taxa** divide cancelados por pedidos no período. A medida devolve uma fração formatada como percentual. Na grade, `4,60` representa 4,60%. A diferença é expressa em pontos percentuais. O ticket usa a razão entre GMV e pedidos.
- **Datas** seguem `order_date` da D3. Janeiro inclui 01/01 e termina antes de 01/02. A comparação usa todos os canais, estados e status.
- **Aprovação** requer zero diferenças nas contagens, no GMV ao centavo e na taxa com duas casas percentuais, além da concordância dos cartões. A evidência do modelo deve mostrar os valores observados, sem preencher campos pendentes com os números de teste.

## 4. Diagnóstico técnico

O teste executou a view anterior sobre a fato reconciliada da D5. Em 18.724 pedidos havia várias entregas, em 48.818 havia vários pagamentos e 2.292 pertenciam aos dois grupos. Ao todo, 65.250 pedidos foram repetidos. Dois eventos de entrega e três de pagamento, por exemplo, produzem seis combinações. Contar IDs distintos ocultaria a repetição nas contagens e deixaria o GMV inflado.

| Período | Linhas da view anterior | Linhas excedentes | GMV anterior | Excesso de GMV | Cancelamentos excedentes |
|---|---:|---:|---:|---:|---:|
| Lote | 442.239 | 73.240 | R$ 44.500.018,94 | R$ 5.699.288,21 | 354 |
| Janeiro | 87.214 | 12.187 | R$ 7.723.219,69 | R$ 885.702,43 | 77 |

A correção resume cada conjunto de eventos por sua chave de vínculo antes de associá-lo ao pedido. Os LEFT JOINs preservam pedidos sem eventos. Os IDs de entrega e pagamento só aparecem quando existe um único evento. Atributos como método, motorista e status ficam nulos quando não há um valor comum preenchido. Valores e taxas de pagamento somam os eventos registrados em todos os status. As fatos de origem mantêm o detalhe.

O SQL conserva as views auxiliares locais e cria as ausentes. A diária é conferida contra a fato por data. Em uma instalação nova, a visão de cancelamento por ciclo separa os intervalos pelo limite inferior e exclui ciclos nulos. Os gráficos por ciclo, canal e estado não fazem parte do aceite dos quatro indicadores.

O PBIX versionado na D5 continha 48 datas antigas na diária e 166.430 pedidos somados. Esses dados importados precedem a correção. O cartão de taxa usava a média simples de taxas diárias, embora já houvesse uma medida genérica de razão. O ticket também usava uma média de médias. A consulta DAX fornece medidas nomeadas para os cartões.

## 5. Reproduzir pelo repositório

Na raiz do projeto, a alternativa ao arquivo 02 do pgAdmin é executar `psql -h localhost -U postgres -d delivery_dw -f sql/sprint_01_d6.sql`. A entrada combina `sql/04_views.sql` e `sql/d6_validar.sql`. As consultas de diagnóstico e conferência estão em `sql/audit/sprint_01_d6_*.sql`. A consulta do modelo está em `dashboard/d6_conferencia.dax`.

A execução em ambiente isolado verificou a atualização da versão anterior, a instalação com schema analítico vazio, a reexecução preservando os identificadores das views e a reversão de uma alteração simulada de um centavo por pedido. O PBIX do repositório foi somente inspecionado. A evidência DAX veio da execução local no Power BI Desktop.
