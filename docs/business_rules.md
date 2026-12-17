# Regras de negócio e dicionário de métricas

[Início](../README.md) · [Manual operacional](pipeline_runbook.md) · [Relatório de qualidade](data_quality_report.md) · [Aceite da sprint](sprint_01_d7.md)

**Contrato da Sprint 01** · Lote `sprint01-d2`. O pedido é a unidade de análise do painel. O evento de criação define o período. Os valores monetários são expressos em reais.

## Granularidade e relacionamentos

| Objeto | Uma linha representa | Chave ou regra de agrupamento |
|---|---|---|
| `raw_texto.arquivos` | Um arquivo de um lote | `arquivo_id` e par único `(lote, nome_arquivo)`. SHA-256 identifica o conteúdo recebido |
| `raw_texto.<tabela>` | Um registro lógico do CSV | `(arquivo_id, registro_csv)`. Campos de negócio como texto |
| `staging.d3_<tabela>` e `staging.d3_rejeitados` | Um registro classificado uma vez | Mesma posição de origem e chave de negócio. Uma rejeição pode ter vários motivos |
| `dw.fact_orders` e `analytics.vw_order_360` | Um pedido | `order_id`. Base de cálculo do painel |
| `dw.fact_deliveries` | Uma entrega ou tentativa registrada | `delivery_id`. Vínculo pelo `delivery_order_id` |
| `dw.fact_payments` | Um evento de pagamento | `payment_id`. Vínculo pelo `payment_order_id` |
| `dw.dim_date` | Uma data de criação presente nos pedidos | `date_key`, vinculada a `order_date` |
| `dw.dim_store` e `dw.dim_hub` | Uma loja e um hub, respectivamente | `store_id` e `hub_id`. O estado vem do hub da loja |
| `dw.dim_channel` e `dw.dim_driver` | Um canal e um entregador, respectivamente | `channel_id` no pedido e `driver_id` na entrega |

Na fato de pedidos, a data, a loja e o canal devem existir e coincidir com a staging. Os vínculos de entrega e pagamento podem ser nulos. A loja pode não ter hub e a entrega pode não ter motorista. Quando presentes, essas duas últimas chaves devem existir nas dimensões correspondentes.

### Como preservar o valor de cada pedido

Um pedido de R$ 100 com duas entregas e três pagamentos gera seis combinações quando as duas tabelas de eventos são ligadas diretamente ao pedido. O valor somado passa a R$ 600. `COUNT(DISTINCT order_id)` ainda retorna um pedido. Já `SUM(DISTINCT order_amount)` eliminaria o valor de um segundo pedido legítimo de R$ 100.

A [view 360](../sql/04_views.sql) resume entregas por `delivery_order_id` e pagamentos por `payment_order_id` antes dos `LEFT JOIN`. Assim, preserva também os pedidos sem evento associado.

- `delivery_id` e `payment_id` aparecem apenas quando há um evento do respectivo tipo.
- Motorista, distância, método e status do evento aparecem quando todos os registros associados têm o mesmo valor preenchido. Um nulo na 360 pode indicar ausência, valor incompleto ou ambiguidade. Consulte as [fatos](../sql/03_facts.sql) para investigar.
- `payment_amount` e `payment_fee` somam eventos de todos os status. A receita recebida exigiria uma regra própria de liquidação e estorno.

## Calendário e classificação

A [conversão](../python/converter_staging.py) interpreta os eventos em mês/dia/ano, relógio de 12 horas e `AM/PM`. O tipo final é `timestamp without time zone`. A origem não estabelece um fuso para esses eventos. O pipeline preserva a hora informada.

1. `order_moment_created` gera `order_created_at` no DW. A parte de data do evento define `order_date`.
2. `data_componentes` combina ano, mês e dia enviados em colunas separadas. Se as duas datas forem válidas e diferentes, `calendario_divergente` recebe verdadeiro. O registro continua válido e segue a data do evento.
3. Campos obrigatórios vazios, datas impossíveis, formatos inválidos ou valores monetários com fração de centavo geram rejeição com o campo, o valor e o motivo. Vazios opcionais na staging viram `NULL`. O texto original permanece na RAW.
4. Em pedidos, a chave, a loja, o canal, o status, o valor, a criação e os três componentes da data são obrigatórios. Pagamentos exigem chave, vínculo e valor. Entregas exigem chave e vínculo. A D6 interrompe a publicação se encontrar status de pedido além de `FINISHED` e `CANCELED` ou status nulo.

**Filtros de referência** · Lote de 01/01 a 30/04/2021 inclusive e janeiro de 01/01 a 31/01/2021 inclusive. Em SQL, janeiro usa `order_date >= DATE '2021-01-01' AND order_date < DATE '2021-02-01'`. Estados, canais e status ficam sem restrição. O controle do lote na consulta abrange todas as linhas, após a validação das datas da D5.

## Indicadores do painel

Aplique os filtros antes de calcular. Cada fórmula considera apenas a população selecionada. [Medidas e consulta DAX](../dashboard/d6_conferencia.dax) · [Referência SQL](../sql/d6_validar.sql)

| Indicador | Cálculo e unidade | Como interpretar |
|---|---|---|
| Pedidos | `COUNTROWS` na 360, equivalente a `COUNT(*)` na fato após o teste de unicidade | Pedidos criados, incluindo cancelados |
| GMV bruto | `SUM(order_amount)` em R$, uma vez por pedido | Valor dos pedidos de todos os status. Frete, custo, taxas e pagamentos não são somados separadamente |
| Cancelados | Contagem de pedidos com `order_status = 'CANCELED'` | Status do pedido. Uma tentativa de entrega cancelada não basta |
| Taxa de cancelamento | Cancelados ÷ pedidos no mesmo contexto | Proporção exibida em %. No DAX, `DIVIDE` devolve branco sem denominador válido |
| Ticket médio | GMV bruto ÷ pedidos, em R$ por pedido | Inclui cancelados. Recalcular pelos totais ao consolidar grupos |
| Ciclo médio | Média dos valores não nulos de `cycle_time`, em minutos | Métrica da origem `order_metric_cycle_time`. Distinguir do tempo de trânsito |
| P90 do ciclo | `percentile_cont(0.90)` sobre os ciclos de cada dia, em minutos | Percentil contínuo disponível na diária. Para outro período, recalcular sobre os pedidos desse período |

**Taxas e precisão.** A diária armazena `cancel_rate_pct` como fração arredondada a quatro casas. A medida do painel também retorna uma fração. A coluna `TaxaPctBI` da consulta e `taxa_pct` do SQL usam a escala de 0 a 100. No lote, `16.979 ÷ 368.999` resulta em **4,60%** na exibição. Uma diferença entre taxas é expressa em pontos percentuais. Compare valores em centavos e percentuais com duas casas, sem arredondar cartões abreviados para reconstruir os totais.

Para consolidar meses, estados ou canais, some cancelados e divida pela soma de pedidos. Para o ticket, divida a soma do GMV pela soma de pedidos. Uma média simples de taxas ou tickets daria o mesmo peso a grupos de tamanhos distintos.

### GMV de finalizados e cancelados

Em `analytics.vw_gmv_net_daily`, `orders` contabiliza todos os pedidos por `order_date`, `finished_orders` conta `FINISHED` e `canceled_orders` conta `CANCELED`. `gross_gmv` inclui todos. O campo `net_gmv` representa estritamente a soma de `order_amount` dos finalizados, sem dedução de custos ou taxas. Use **GMV de finalizados** ao apresentar essa medida. O nome técnico não implica receita líquida.

Com os dois status aceitos, o GMV de cancelados é a diferença entre bruto e finalizados. No lote, **R$ 38.800.730,73 = R$ 35.293.230,28 + R$ 3.507.500,45**. O saldo de pedidos também fecha em 352.020 finalizados e 16.979 cancelados.

## Visões e limites de uso

| View no schema `analytics` | Grão e utilização |
|---|---|
| `vw_order_360` | Pedido. Fonte dos quatro cartões, da data e das medidas do Painel Executivo |
| `vw_kpi_daily` | Data. Pedidos, GMV, ticket, ciclo médio, P90, cancelados e taxa. Permite conferência por dia |
| `vw_gmv_net_daily` | Data. Abertura do valor e do volume por status. Dependência da atualização do PBIX |
| `vw_kpi_by_state` | Estado do hub, excluindo estados nulos. Não identifica o endereço do consumidor |
| `vw_kpi_by_channel` | Nome e tipo do canal. Pode reunir mais de um ID |
| `vw_cancel_vs_cycle` | Faixa de ciclo, sem recorte de data. Útil para a distribuição global |

O gráfico interativo usa `D6 Faixa de ciclo` e `D6 Taxa de cancelamento` da 360. A ordem crescente usa o **mínimo de D6 Ordem da faixa**. Os intervalos em minutos são `<60`, `60–<90`, `90–<120`, `120–<150`, `150–<180` e `≥180`. Um ciclo de 120 minutos entra na quarta faixa. Ciclos nulos ficam fora desse gráfico e continuam nos indicadores gerais. A taxa de cada barra divide cancelados da faixa por pedidos da mesma faixa.

As diferenças entre faixas são descritivas. Para afirmar que um ciclo mais longo causa cancelamento, seria preciso investigar o momento do cancelamento, a composição dos pedidos e outros fatores. [Ajustes e controles visuais](d6_ajustes_power_bi.md)
