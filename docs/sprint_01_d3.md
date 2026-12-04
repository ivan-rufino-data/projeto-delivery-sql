# Sprint 01 · D3 · Staging tipada e reconciliação

**Issue #5 · 04/12/2026 · Concluída.** O lote de entrada é `sprint01-d2`. A D2 registrou sete arquivos, 1.154.523 linhas e 368.999 pedidos. A D3 lê a cópia já conciliada em `raw_texto`. Ivan confirmou o resultado no banco local em 04/12/2026.

## Executar no Windows

Requer Python 3.10 ou superior, psycopg 3 e o lote completo da D2 no banco `delivery_dw`. A pasta `python` contém o conversor e o módulo da D2 que fornece o inventário. No PowerShell, após salvar o ZIP em Downloads, execute o bloco abaixo. Se o projeto já contém os arquivos da D3, basta executar as duas últimas linhas a partir da raiz do projeto.

```powershell
$downloads = Join-Path $env:USERPROFILE 'Downloads'
$pastaD3 = Join-Path $downloads 'Delivery_DW_D3_staging'
Expand-Archive -LiteralPath (Join-Path $downloads 'Delivery_DW_D3_staging.zip') -DestinationPath $pastaD3 -Force
Set-Location $pastaD3
py -m pip install "psycopg[binary]>=3.2,<4"
py .\python\converter_staging.py --lote sprint01-d2 --conexao "host=localhost port=5432 dbname=delivery_dw user=postgres" --pedir-senha
```

O script lê os dados do banco. A etapa funciona mesmo que o ZIP tenha sido extraído longe dos CSVs. Ao aparecer `Lote sprint01-d2 reconciliado.`, abra o Query Tool de `delivery_dw` e carregue [sprint_01_d3_staging.sql](../sql/audit/sprint_01_d3_staging.sql). Selecione e execute um SELECT de cada vez. A primeira consulta confere a cobertura, a segunda mostra o controle e as exceções, a terceira verifica se existem outras divergências de calendário no lote. As duas últimas detalham as rejeições, quando houver.

## Regras aplicadas

| Dados | Conversão e tratamento |
|---|---|
| Identificadores e descrições | Continuam em texto. Um identificador pode conter zeros à esquerda. Todo arquivo exige sua chave primária. Pedidos exigem também loja, canal, status, valor, evento de criação e os três componentes da data. Entregas e pagamentos exigem seu vínculo com o pedido. Pagamentos exigem valor. |
| Valores monetários | `numeric(14,2)` com ponto decimal, sem arredondar frações de centavo para aceitar uma linha. A regra alcança valores e taxas de pedidos e pagamentos, e preço do plano de loja. |
| Medidas e coordenadas | Distância, métricas de tempo e coordenadas são `numeric`. Valores fora do formato decimal são rejeitados. |
| Componentes de criação | Hora, minuto, dia, mês e ano são inteiros. Verificam-se o intervalo de cada campo e a existência da data composta. |
| Oito eventos de pedido | Conversão explícita de mês/dia/ano e relógio de 12 horas para `timestamp without time zone`. Meia-noite é 00h e meio-dia é 12h. A fonte não informa fuso. |
| Campos vazios | Em campo opcional, vazio ou só espaços vira `NULL`. Em campo obrigatório, a linha inteira é rejeitada. Um valor preenchido e inválido também rejeita a linha. O texto original permanece na RAW. |

**Regra de data analítica adotada para esta sprint.** Usar a data do evento `order_moment_created` em `order_date`, pois o indicador irá agrupar pedidos pelo momento de criação. Manter também `data_componentes` e o sinalizador `calendario_divergente`. Divergência entre duas datas válidas é uma ocorrência de qualidade que pode ser analisada. A regra preserva o pedido e as duas versões da data. Para indicadores que venham a usar dia operacional ou contábil, será necessária uma definição própria.

| Pedido | Data dos componentes | Data analítica pelo evento | Efeito esperado |
|---|---|---|---|
| 68553373 | 02/01/2021 | 02/01/2021, evento às 00h00min05s | Confirma 2 de janeiro |
| 73891911 | 26/01/2021 | 27/01/2021 | Um dia depois no agregado diário |
| 87132912 | 30/03/2021 | 31/03/2021 | Um dia depois no agregado diário |

As duas exceções permanecem no mesmo mês em ambas as interpretações. A origem da diferença de um dia continua indeterminada.

## Destinos e conferência

As sete tabelas `staging.d3_orders`, `staging.d3_deliveries`, `staging.d3_payments`, `staging.d3_stores`, `staging.d3_hubs`, `staging.d3_drivers` e `staging.d3_channels` guardam os registros válidos com seus tipos. Uma linha rejeitada fica em `staging.d3_rejeitados`. O campo `erros` guarda coluna, valor original e motivo para cada falha.

`arquivo_id` recupera lote, arquivo e hash em `raw_texto.arquivos`. `registro_csv` identifica a posição lógica dentro do arquivo. A visão `staging.d3_reconciliacao` compara origem e destinos por arquivo, posição e chave de negócio. A igualdade simples de contagens pode ocultar a troca de um pedido por outro.

A carga usa uma única transação para os sete arquivos e a mesma trava de aplicação da D2. Uma nova execução substitui apenas as classificações D3 dos arquivos do lote selecionado. O commit ocorre após a reconciliação. Uma falha de conversão de campo fica registrada como rejeição. Falha de cobertura ou de banco reverte a transação.

## Referência para o aceite local

| Arquivo | RAW | Válidos no teste | Rejeitados no teste |
|---|---:|---:|---:|
| channels.csv | 40 | 40 | 0 |
| deliveries.csv | 378.843 | 378.843 | 0 |
| drivers.csv | 4.824 | 4.824 | 0 |
| hubs.csv | 32 | 32 | 0 |
| orders.csv | 368.999 | 368.999 | 0 |
| payments.csv | 400.834 | 400.834 | 0 |
| stores.csv | 951 | 951 | 0 |
| **Total** | **1.154.523** | **1.154.523** | **0** |

A referência vem do PostgreSQL 17.6 isolado, com a RAW carregada a partir dos sete CSVs versionados. A consulta 3 encontrou 368.999 pedidos válidos e duas divergências de calendário. As consultas 4 e 5 retornaram zero linhas.

Em um lote de teste separado, datas impossíveis, fração de centavo e evento obrigatório vazio produziram rejeições com campo, valor original e motivo. O evento opcional vazio e o meio-dia de 29/02/2020 foram aceitos. Os resultados coincidiram nas sessões MDY e DMY. O teste foi revertido.

## Aceite no delivery_dw de Ivan · 04/12/2026

As três consultas do pgAdmin confirmaram o aceite. Nos sete arquivos, 1.154.523 registros válidos, zero rejeições e zero ausentes, extras ou classificações duplicadas. Entre os 368.999 pedidos válidos, dois apresentaram divergência de calendário. A data analítica segue o evento de criação e ambos permanecem válidos.

[Reconciliação por arquivo](evidencias/sprint-01/d3-reconciliacao.webp) · [Três pedidos de controle](evidencias/sprint-01/d3-controles.webp) · [Total de divergências de calendário](evidencias/sprint-01/d3-total-calendario.webp)
