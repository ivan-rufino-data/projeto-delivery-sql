# Sprint 01 · Planejamento da D5 à D7

Etapas planejadas para o quadro **Delivery DW - Sprint 01**, com estado inicial **Todo**. A D3 e a D4 estão nas issues #5 e #6 do repositório.

## Sprint 01 · D5 · Reconciliar pedidos válidos da staging com o DW

**Data planejada** 06/12/2026 · **Depende de** #6 · **Lote** `sprint01-d2`

**Objetivo.** Garantir que cada pedido aceito na staging chegue uma única vez a `dw.fact_orders`, com a data e as chaves corretas.

- [ ] Revisar a origem da carga da fato em `sql/03_facts.sql` e usar os pedidos válidos da D3. Registrar quantos dos 368.999 pedidos da fonte foram aceitos e quantos foram rejeitados.
- [ ] Comparar os conjuntos de `order_id` da staging válida e da fato nos dois sentidos. Conferir duplicações na fato e a ausência de pedidos rejeitados.
- [ ] Conferir `order_date` segundo a regra da D3, inclusive para os controles `68553373`, `73891911` e `87132912` conforme a classificação de cada um. Verificar as chaves de data, loja e canal nas dimensões e documentar o tratamento das chaves opcionais.

**Aceite.** Total na fato igual ao total de pedidos válidos. Zero IDs ausentes, extras ou duplicados. Datas e chaves obrigatórias consistentes com as regras aprovadas.

**Evidência.** Anexar o SQL, o resultado por tipo de diferença, o detalhe dos três pedidos de controle e o commit utilizado.

## Sprint 01 · D6 · Reconciliar pedidos, GMV e cancelamentos entre SQL e Power BI

**Data planejada** 07/12/2026 · **Dependência** aceite da D5, com a fato de pedidos reconciliada.

**Objetivo.** Confirmar que o painel apresenta os mesmos pedidos, GMV e cancelamentos apurados no DW para os mesmos filtros e datas.

- [x] Usar a fato reconciliada como referência independente. Comparar a quantidade de linhas com a de pedidos distintos em `analytics.vw_order_360` e verificar se os vínculos com pagamentos e entregas multiplicam pedidos ou valores antes da agregação em `analytics.vw_kpi_daily`.
- [x] Fixar a data analítica, os filtros, a regra de cancelamento e a unidade da taxa. Atualizar o modelo do Power BI e comparar pedidos, soma de `order_amount`, pedidos cancelados e taxa de cancelamento. Calcular a taxa do período pelo total de cancelados dividido pelo total de pedidos.
- [x] Comparar o lote completo e janeiro de 2021, mês afetado pela inversão de dia e mês. Registrar o resultado SQL, o valor no painel e a diferença para cada indicador e período.

**Aceite.** Contagens iguais, GMV igual ao centavo e taxas iguais na mesma precisão de exibição. Investigar e resolver diferenças antes do aceite.

**Evidência.** Anexar o SQL, a tabela comparativa e captura do painel com período, filtros e data de atualização visíveis ou registrados.

[Conferência concluída em 09/12/2026](sprint_01_d6.md).

## Sprint 01 · D7 · Documentar a entrega e fechar a Sprint 01

**Data planejada** 08/12/2026 · **Dependência** evidências de D1 a D6 e reconciliação do Power BI da D6.

**Objetivo.** Permitir que outra pessoa reproduza a carga, confira os indicadores e entenda quais conclusões a sprint sustenta.

- [ ] Consolidar em `docs/` os links das issues, scripts, commits e evidências da RAW, staging, DW e Power BI. Resumir o cenário inicial e os resultados medidos após a correção.
- [ ] Documentar os pré-requisitos e a ordem de execução, do CSV até o painel. Incluir o lote, comandos sem credenciais, verificações esperadas por etapa e como consultar rejeições e as duas execuções da D4.
- [ ] Registrar decisões sobre calendário, limitações do histórico de importação, pendências e retrospectiva. Explicar o que funcionou e escolher uma melhoria concreta para a próxima sprint.
- [ ] Revisar a documentação e os links na branch da sprint. Conferir os critérios de D1 a D6 e atualizar o quadro conforme as evidências.

**Aceite.** Roteiro reproduzível conferido, resultados rastreáveis e resumo de antes/depois sustentado por evidências. Cada pendência tem destino e próximo passo. A conclusão da sprint fica registrada após a revisão.

**Evidência.** Vincular documento de fechamento, revisão ou PR da sprint e itens de acompanhamento que permanecerem abertos.

## Registrar no GitHub Projects

Para cada etapa ainda sem issue, abra o formulário correspondente, selecione o projeto **Delivery DW - Sprint 01**, crie a issue e confira o status **Todo**. Se a issue já existir, use o cartão existente.

- [Abrir formulário da D5](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/new?title=Sprint%2001%20%C2%B7%20D5%20%C2%B7%20Reconciliar%20pedidos%20v%C3%A1lidos%20da%20staging%20com%20o%20DW&body=**Data%20planejada**%2006%2F12%2F2026%20%C2%B7%20**Depende%20de**%20%236%20%C2%B7%20**Lote**%20%60sprint01-d2%60%0A%0A**Objetivo.**%20Garantir%20que%20cada%20pedido%20aceito%20na%20staging%20chegue%20uma%20%C3%BAnica%20vez%20a%20%60dw.fact_orders%60%2C%20com%20a%20data%20e%20as%20chaves%20corretas.%0A%0A-%20%5B%20%5D%20Revisar%20a%20origem%20da%20carga%20da%20fato%20em%20%60sql%2F03_facts.sql%60%20e%20usar%20os%20pedidos%20v%C3%A1lidos%20da%20D3.%20Registrar%20quantos%20dos%20368.999%20pedidos%20da%20fonte%20foram%20aceitos%20e%20quantos%20foram%20rejeitados.%0A-%20%5B%20%5D%20Comparar%20os%20conjuntos%20de%20%60order_id%60%20da%20staging%20v%C3%A1lida%20e%20da%20fato%20nos%20dois%20sentidos.%20Conferir%20duplica%C3%A7%C3%B5es%20na%20fato%20e%20a%20aus%C3%AAncia%20de%20pedidos%20rejeitados.%0A-%20%5B%20%5D%20Conferir%20%60order_date%60%20segundo%20a%20regra%20da%20D3%2C%20inclusive%20para%20os%20controles%20%6068553373%60%2C%20%6073891911%60%20e%20%6087132912%60%20conforme%20a%20classifica%C3%A7%C3%A3o%20de%20cada%20um.%20Verificar%20as%20chaves%20de%20data%2C%20loja%20e%20canal%20nas%20dimens%C3%B5es%20e%20documentar%20o%20tratamento%20das%20chaves%20opcionais.%0A%0A**Aceite.**%20Total%20na%20fato%20igual%20ao%20total%20de%20pedidos%20v%C3%A1lidos.%20Zero%20IDs%20ausentes%2C%20extras%20ou%20duplicados.%20Datas%20e%20chaves%20obrigat%C3%B3rias%20consistentes%20com%20as%20regras%20aprovadas.%0A%0A**Evid%C3%AAncia.**%20Anexar%20o%20SQL%2C%20o%20resultado%20por%20tipo%20de%20diferen%C3%A7a%2C%20o%20detalhe%20dos%20tr%C3%AAs%20pedidos%20de%20controle%20e%20o%20commit%20utilizado.)
- [Abrir formulário da D6](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/new?title=Sprint%2001%20%C2%B7%20D6%20%C2%B7%20Reconciliar%20pedidos%2C%20GMV%20e%20cancelamentos%20entre%20SQL%20e%20Power%20BI&body=**Data%20planejada**%2007%2F12%2F2026%20%C2%B7%20**Depend%C3%AAncia**%20aceite%20da%20D5%2C%20com%20a%20fato%20de%20pedidos%20reconciliada.%0A%0A**Objetivo.**%20Confirmar%20que%20o%20painel%20apresenta%20os%20mesmos%20pedidos%2C%20GMV%20e%20cancelamentos%20apurados%20no%20DW%20para%20os%20mesmos%20filtros%20e%20datas.%0A%0A-%20%5B%20%5D%20Usar%20a%20fato%20reconciliada%20como%20refer%C3%AAncia%20independente.%20Comparar%20a%20quantidade%20de%20linhas%20com%20a%20de%20pedidos%20distintos%20em%20%60analytics.vw_order_360%60%20e%20verificar%20se%20os%20v%C3%ADnculos%20com%20pagamentos%20e%20entregas%20multiplicam%20pedidos%20ou%20valores%20antes%20da%20agrega%C3%A7%C3%A3o%20em%20%60analytics.vw_kpi_daily%60.%0A-%20%5B%20%5D%20Fixar%20a%20data%20anal%C3%ADtica%2C%20os%20filtros%2C%20a%20regra%20de%20cancelamento%20e%20a%20unidade%20da%20taxa.%20Atualizar%20o%20modelo%20do%20Power%20BI%20e%20comparar%20pedidos%2C%20soma%20de%20%60order_amount%60%2C%20pedidos%20cancelados%20e%20taxa%20de%20cancelamento.%20Calcular%20a%20taxa%20do%20per%C3%ADodo%20pelo%20total%20de%20cancelados%20dividido%20pelo%20total%20de%20pedidos.%0A-%20%5B%20%5D%20Comparar%20o%20lote%20completo%20e%20janeiro%20de%202021%2C%20m%C3%AAs%20afetado%20pela%20invers%C3%A3o%20de%20dia%20e%20m%C3%AAs.%20Registrar%20o%20resultado%20SQL%2C%20o%20valor%20no%20painel%20e%20a%20diferen%C3%A7a%20para%20cada%20indicador%20e%20per%C3%ADodo.%0A%0A**Aceite.**%20Contagens%20iguais%2C%20GMV%20igual%20ao%20centavo%20e%20taxas%20iguais%20na%20mesma%20precis%C3%A3o%20de%20exibi%C3%A7%C3%A3o.%20Investigar%20e%20resolver%20diferen%C3%A7as%20antes%20do%20aceite.%0A%0A**Evid%C3%AAncia.**%20Anexar%20o%20SQL%2C%20a%20tabela%20comparativa%20e%20captura%20do%20painel%20com%20per%C3%ADodo%2C%20filtros%20e%20data%20de%20atualiza%C3%A7%C3%A3o%20vis%C3%ADveis%20ou%20registrados.)
- [Abrir formulário da D7](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/new?title=Sprint%2001%20%C2%B7%20D7%20%C2%B7%20Documentar%20a%20entrega%20e%20fechar%20a%20Sprint%2001&body=**Data%20planejada**%2008%2F12%2F2026%20%C2%B7%20**Depend%C3%AAncia**%20evid%C3%AAncias%20de%20D1%20a%20D6%20e%20reconcilia%C3%A7%C3%A3o%20do%20Power%20BI%20da%20D6.%0A%0A**Objetivo.**%20Permitir%20que%20outra%20pessoa%20reproduza%20a%20carga%2C%20confira%20os%20indicadores%20e%20entenda%20quais%20conclus%C3%B5es%20a%20sprint%20sustenta.%0A%0A-%20%5B%20%5D%20Consolidar%20em%20%60docs%2F%60%20os%20links%20das%20issues%2C%20scripts%2C%20commits%20e%20evid%C3%AAncias%20da%20RAW%2C%20staging%2C%20DW%20e%20Power%20BI.%20Resumir%20o%20cen%C3%A1rio%20inicial%20e%20os%20resultados%20medidos%20ap%C3%B3s%20a%20corre%C3%A7%C3%A3o.%0A-%20%5B%20%5D%20Documentar%20os%20pr%C3%A9-requisitos%20e%20a%20ordem%20de%20execu%C3%A7%C3%A3o%2C%20do%20CSV%20at%C3%A9%20o%20painel.%20Incluir%20o%20lote%2C%20comandos%20sem%20credenciais%2C%20verifica%C3%A7%C3%B5es%20esperadas%20por%20etapa%20e%20como%20consultar%20rejei%C3%A7%C3%B5es%20e%20as%20duas%20execu%C3%A7%C3%B5es%20da%20D4.%0A-%20%5B%20%5D%20Registrar%20decis%C3%B5es%20sobre%20calend%C3%A1rio%2C%20limita%C3%A7%C3%B5es%20do%20hist%C3%B3rico%20de%20importa%C3%A7%C3%A3o%2C%20pend%C3%AAncias%20e%20retrospectiva.%20Explicar%20o%20que%20funcionou%20e%20escolher%20uma%20melhoria%20concreta%20para%20a%20pr%C3%B3xima%20sprint.%0A-%20%5B%20%5D%20Revisar%20a%20documenta%C3%A7%C3%A3o%20e%20os%20links%20na%20branch%20da%20sprint.%20Conferir%20os%20crit%C3%A9rios%20de%20D1%20a%20D6%20e%20atualizar%20o%20quadro%20conforme%20as%20evid%C3%AAncias.%0A%0A**Aceite.**%20Roteiro%20reproduz%C3%ADvel%20conferido%2C%20resultados%20rastre%C3%A1veis%20e%20resumo%20de%20antes%2Fdepois%20sustentado%20por%20evid%C3%AAncias.%20Cada%20pend%C3%AAncia%20tem%20destino%20e%20pr%C3%B3ximo%20passo.%20A%20conclus%C3%A3o%20da%20sprint%20fica%20registrada%20ap%C3%B3s%20a%20revis%C3%A3o.%0A%0A**Evid%C3%AAncia.**%20Vincular%20documento%20de%20fechamento%2C%20revis%C3%A3o%20ou%20PR%20da%20sprint%20e%20itens%20de%20acompanhamento%20que%20permanecerem%20abertos.)
