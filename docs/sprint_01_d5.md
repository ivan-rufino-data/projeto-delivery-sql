# Sprint 01 · D5 · Da staging à fato de pedidos

[Issue #7](https://github.com/ivan-rufino-data/projeto-delivery-sql/issues/7) · 06/12/2026 · Lote `sprint01-d2` · **Aceite técnico concluído em 06/12/2026** no banco local `delivery_dw`.

Cada `order_id` válido da D3 deve aparecer uma única vez em `dw.fact_orders`, com o mesmo evento de criação, a mesma data analítica, a loja e o canal corretos. O lote aceito na D4 tem 368.999 pedidos válidos e zero rejeitados.

## Evidências do delivery_dw em 06/12/2026

As três [consultas de auditoria](../sql/audit/sprint_01_d5_dw.sql) da implementação [0df30c9](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/0df30c96c4305fa7a2af36d01e5578a161d632aa) confirmaram que cada pedido válido chegou exatamente uma vez a `dw.fact_orders`. A comparação dos IDs nos dois sentidos demonstrou que a staging e a fato contêm o mesmo conjunto de pedidos.

| Consulta | Resultado local |
|---|---|
| [1 · Cobertura e unicidade](evidencias/sprint-01/d5-cobertura.webp) | 368.999 pedidos na fonte, 368.999 válidos e zero rejeitados. A fato contém 368.999 linhas e 368.999 IDs distintos. Zero ausentes, extras, duplicações e rejeitados na fato. |
| [2 · Integridade](evidencias/sprint-01/d5-integridade.webp) | 120 dias de 01/01 a 30/04/2021. Zero datas incorretas, erros na dimensão de data, loja ou canal e divergências nos demais campos. |
| [3 · Controles](evidencias/sprint-01/d5-controles.webp) | Os três pedidos são válidos e têm `confere = true`. As datas no DW coincidem com as da staging. Os pedidos 73891911 e 87132912 preservam o alerta de calendário da fonte e usam as datas corretas do evento, 27/01 e 31/03/2021. |

A [D6](sprint_01_d5_d7.md) verificará se os vínculos com entregas e pagamentos preservam essa granularidade nas views e se os indicadores coincidem com o Power BI.

## Executar no pgAdmin

1. Extraia o ZIP da D5 em uma pasta separada. Use o mesmo banco `delivery_dw` que recebeu a D4. Os CSVs e a RAW histórica permanecem intactos.
2. Abra uma nova aba do Query Tool, sem transação pendente. Abra **01_carga_D5.sql** e execute o arquivo inteiro uma única vez. O script atualiza as cinco dimensões e as três tabelas fato. Aguarde a mensagem final de conclusão.
3. Em outra aba do mesmo banco, abra **02_auditoria_D5.sql**. Selecione do `SELECT` ao ponto e vírgula de um bloco por vez e execute. Guarde uma captura de cada resultado com os nomes das colunas visíveis.
4. Se a carga falhar, salve a mensagem da aba **Messages**. Execute `ROLLBACK;` na própria aba da carga se a transação ficar aberta. Investigue a causa antes de prosseguir. Um ID externo à staging pode pertencer a outra carga e precisa de identificação antes de qualquer exclusão.

## Como interpretar as três consultas

| Bloco | Resultado esperado no lote da D4 |
|---|---|
| 1 · Cobertura | Fonte, válidos, linhas da fato e IDs distintos iguais a 368.999. Zero rejeitados, ausentes, extras, linhas duplicadas ou rejeitados na fato. |
| 2 · Integridade | 120 datas, de 01/01/2021 a 30/04/2021. Zero erros de evento, calendário da dimensão, loja, canal e demais atributos. |
| 3 · Controles | Três pedidos válidos com `confere = true`. Compare os eventos abaixo. |

| Pedido | Evento de criação | Componentes separados | Data na staging e na fato | Divergência na fonte |
|---|---|---|---|---|
| 68553373 | 02/01/2021 00:00:05 | 02/01/2021 | 02/01/2021 | Não |
| 73891911 | 27/01/2021 00:00:00 | 26/01/2021 | 27/01/2021 | Sim |
| 87132912 | 31/03/2021 00:00:00 | 30/03/2021 | 31/03/2021 | Sim |

A D3 interpreta o evento como mês/dia/ano no texto de origem. A D5 usa a data já tipada da staging. Nos dois últimos casos, `calendario_divergente = true` registra a diferença de um dia na fonte. O campo `confere` verifica a transferência do evento correto ao DW.

## Decisões da carga

- **Origem e escopo.** A carga confere os sete arquivos da D3 pelo lote e pelo nome. Atualiza data, hub, loja, canal e motorista, além das fatos de pedidos, entregas e pagamentos. Cada fato mantém sua chave. A reconciliação de ponta a ponta da issue #7 cobre pedidos. As agregações com as outras fatos serão verificadas na D6.
- **Atualização.** `ON CONFLICT` insere chaves ausentes e só atualiza linhas diferentes. Um pedido existente com dia e mês invertidos precisa de correção. Ignorar o conflito manteria o erro. O processo mantém as tabelas, as views dependentes e os registros de dimensões que já existiam.
- **Escopo da comparação.** A fato de pedidos histórica não tem coluna de lote. A comparação abrange a tabela inteira, assumindo um único conjunto de pedidos. Se houver ID fora da staging válida, a transação para e informa um exemplo. As demais fatos e as dimensões também não sofrem exclusões automáticas.
- **Chaves obrigatórias.** A data deve coincidir com o evento e existir em `dw.dim_date`, com ano, mês, dia e dia da semana coerentes. Loja e canal devem coincidir com o pedido e existir na staging do lote e nas respectivas dimensões.
- **Chaves opcionais.** Os vínculos `payment_order_id` e `delivery_order_id` do pedido preservam os valores da staging, inclusive nulos. Um pedido pode ter várias entregas ou pagamentos. A carga de pedidos independe desses vínculos. A loja pode ter `hub_id` nulo e a entrega pode ter `driver_id` nulo. Quando preenchidas, essas duas chaves referenciam suas dimensões no modelo do projeto.
- **Proteção.** Uma única transação compartilha a trava da D2 à D4 e valida os dados antes do commit. A comparação usa os dois sentidos do conjunto de IDs, testa os rejeitados do arquivo de pedidos e compara os campos com tratamento explícito de nulos.

## Testes em PostgreSQL 17.6 isolado

A carga produziu 368.999 linhas com 368.999 IDs distintos. Os três controles conferiram. A remoção simulada de um pedido e a alteração da data e do valor de outro foram corrigidas na reexecução. As views `analytics.vw_order_360` e `analytics.vw_kpi_daily` mantiveram seus identificadores internos. Repetir a carga sem novas mudanças gravou zero linhas nas oito tabelas.

Em um teste com o mesmo total de linhas, a substituição de um ID produziu um ausente e um extra. Em outro teste, um ID externo interrompeu a carga e o rollback preservou o estado anterior. As simulações ficaram restritas ao ambiente de teste.

## Reproduzir pelo repositório

Na raiz do repositório, com a D4 concluída, o comando abaixo executa a mesma sequência pelo cliente psql. Quem usou o pacote do pgAdmin pode pular este passo.

```powershell
psql -h localhost -p 5432 -U postgres -d delivery_dw -f sql/sprint_01_d5.sql
```

A entrada inclui `sql/02_dimensions.sql`, `sql/03_facts.sql` e `sql/d5_validar.sql` em uma única transação. A auditoria está em `sql/audit/sprint_01_d5_dw.sql`.
