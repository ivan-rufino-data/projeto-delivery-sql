# Delivery DW · Investigação da carga de pedidos

**Sprint 01 · 02/12/2026 · Diagnóstico concluído.** A fonte contém 368.999 pedidos distintos. A tabela `raw.orders` contém 559.316 linhas, mas cobre apenas 139.829 pedidos (37,89%). O volume físico mascarou a perda de 229.170 pedidos. A correção da carga está planejada a partir de 03/12.

## Baseline no banco do projeto

| Medida | Resultado | Como foi obtida |
|---|---:|---|
| Linhas e IDs distintos na fonte | 368.999 | CSV preservado como texto em `raw.orders_text_audit` |
| Linhas na RAW tipada | 559.316 | Contagem física de `raw.orders` |
| IDs distintos na RAW | 139.829 | Comparação por `order_id` |
| IDs ausentes na RAW / extras na RAW | 229.170 / 0 | Diferenças nos dois sentidos |
| Linhas por ID presente | 4 em todos os 139.829 IDs | Distribuição da quantidade de linhas por pedido |
| Linhas acima do grão de uma por pedido presente | 419.487 | 559.316 − 139.829 |
| Linhas com data de criação divergente | 520.612 | Comparação entre o timestamp e ano, mês e dia da mesma linha da RAW |
| Pedidos com divergência / sem divergência interna | 130.153 / 9.676 | Contagem por ID, restrita aos pedidos presentes |
| Linhas sem os campos necessários para comparar datas | 0 | Verificação de nulos na RAW tipada |

[SQL da baseline](../sql/audit/sprint_01_baseline.sql) · [Resultado no pgAdmin](evidencias/sprint-01/baseline.png) · [Distribuição por pedido](evidencias/sprint-01/linhas-por-pedido.png)

## O que as datas explicam

No pedido `68553373`, a fonte traz `1/2/2021 12:00:05 AM`, dia 2 e mês 1. A RAW preservou esses componentes, mas o timestamp gravado aponta para 1º de fevereiro. O teste sobre todos os IDs divergentes confrontou o texto original em ordem mês/dia/ano com os componentes da RAW e com o timestamp gravado. A inversão explica os 130.153 pedidos divergentes (93,08% dos presentes), nas quatro ocorrências de cada ID. [Amostra de pedidos](evidencias/sprint-01/amostra-datas.png) · [Resultado do teste integral](evidencias/sprint-01/inversao.png)

| Dia de criação e demais eventos na fonte | Presentes na RAW | Ausentes na RAW |
|---|---:|---:|
| Dia de criação de 13 a 31 | 0 | 227.156 |
| Dia de criação de 1 a 12 e outro evento com dia de 13 a 31 | 0 | 2.014 |
| Dia de criação de 1 a 12 e nenhum outro evento detectado com dia de 13 a 31 | 139.829 | 0 |
| **Total** | **139.829** | **229.170** |

A presença foi verificada por ID. Para os pedidos criados entre os dias 1 e 12, o teste procurou o dia no texto dos outros sete campos `order_moment_*`. Um pedido contou uma única vez mesmo quando vários eventos satisfaziam a regra. Dos 2.014 ausentes nessa faixa, 1.646 foram criados no dia 12. Os totais das três categorias também foram conferidos diretamente no `orders.csv` versionado. [Cobertura por faixa](evidencias/sprint-01/cobertura.png) · [Eventos dos ausentes](evidencias/sprint-01/eventos-ausentes.png) · [Controle nos presentes](evidencias/sprint-01/eventos-presentes.png)

## Origem provável e limite da evidência

- **Entrada.** A importação foi feita pelo menu Import/Export do pgAdmin. No [DDL da RAW](../sql/01_raw_tables.sql), oito eventos já entram como `TIMESTAMP` e `order_id` aceita valores repetidos. Reimportar dados nessa estrutura pode acumular linhas.
- **Experimento.** Em uma tabela vazia, PostgreSQL 17.5 com `ISO, DMY` e `ON_ERROR ignore` reproduziu os três totais observados por ID. Em `ISO, MDY`, o mesmo CSV carregou 368.999 pedidos. Restaram duas diferenças de calendário na própria fonte, nos pedidos `73891911` e `87132912`. A decisão sobre a data analítica pertence à etapa de staging. [Método e resultados](sprint_01.md#dia-1--experimento-com-pedidos)
- **Limite histórico.** O histórico da importação original está indisponível. O padrão é compatível com leitura DMY e descarte de erros. A opção efetiva de erro, o número de importações e a origem das quatro ocorrências por ID permanecem sem confirmação.
- **Impacto de negócio.** A [carga da dimensão de data](../sql/02_dimensions.sql) deriva a chave de `order_moment_created`. Um pedido pode migrar de janeiro para fevereiro no relatório, além dos pedidos ausentes. O impacto líquido em GMV, cancelamentos e demais indicadores fica para a reconciliação SQL/Power BI.

## Retomada em 03/12 · RAW textual por arquivo e lote

1. Começar pelo `orders.csv`. Registrar o nome, identificador do lote, hash e contagem da fonte. O inventário dos sete arquivos e o hash de referência estão no [plano da sprint](sprint_01.md).
2. Usar uma área textual de trabalho separada e preservar o banco observado como referência. Aproveitar `raw.orders_text_audit` para conferir os valores originais. Manter os oito timestamps como texto nesta etapa.
3. Conferir 368.999 linhas, 368.999 IDs distintos, zero IDs ausentes e zero extras frente à fonte. Conferir também o texto original dos eventos, incluindo o pedido `68553373`.
4. Aplicar a mesma reconciliação aos outros seis arquivos. Registrar origem, lote e contagens por arquivo, respeitando a codificação identificada para lojas e hubs.
5. Anexar o SQL, o resultado e o commit à issue do dia 2. Converter tipos e decidir as duas exceções de calendário no dia 3. Reprocessar o mesmo lote e comparar IDs e valores no dia 4.

## Registro no GitHub Projects

Usar o quadro da sprint em formato **Board**, agrupado por **Status**. Vincular cada atividade a uma issue do repositório `ivan-rufino-data/projeto-delivery-sql`. Se já houver uma issue para o dia, complementar a existente. Atribuir a Ivan e colar um link para a evidência no comentário de fechamento.

| Issue | Estado ao fim de 02/12 | Evidência ou critério de aceite |
|---|---|---|
| Sprint 01 · D1 · Investigar a carga histórica de pedidos | **Done**, issue encerrada como concluída | Baseline, teste de inversão, controle de cobertura e limitação do histórico documentados neste registro |
| Sprint 01 · D2 · Carregar e reconciliar a RAW textual por lote | **Todo**, issue aberta | Sete fontes conciliadas por arquivo e lote. Para pedidos, 368.999 IDs, diferenças vazias nos dois sentidos e eventos preservados como texto |

Em 03/12, mover D2 para **In Progress** ao iniciar. Ao encerrar a sessão, comentar o que foi executado, o resultado medido e o próximo passo. Mover para **Done** quando os critérios do dia 2 estiverem atendidos.
