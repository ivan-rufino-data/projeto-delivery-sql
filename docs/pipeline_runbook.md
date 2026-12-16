# Manual operacional do pipeline

[Início](../README.md) · [Qualidade](data_quality_report.md) · [Regras de negócio](business_rules.md) · [Histórico da entrega](sprint_01_d7.md)

**Objetivo** · Reproduzir o lote `sprint01-d2` em um banco PostgreSQL vazio, do CSV ao Painel Executivo. Os comandos usam PowerShell no Windows. Para consultar o que já foi aprovado, use o [registro de evidências](sprint_01_d7.md). Nenhuma etapa de escrita é necessária para ler esse registro.

## Ambiente e proteção da base

- Git, Python 3.10 ou superior com `py`, pacote `psycopg[binary]>=3.2,<4` e PostgreSQL 17 com `createdb` e `psql` no PATH. A série de testes usou PostgreSQL 17, inclusive 17.6.
- Use uma conta local autorizada a criar o banco ou solicite um banco vazio e permissões para criar schemas, tabelas temporárias, tabelas e views. O exemplo usa autenticação interativa. Evite senhas no terminal, nos arquivos e nas capturas.
- O Power BI Desktop com conector PostgreSQL e Exibição de consulta DAX é necessário apenas para a etapa final. O pgAdmin é opcional para as consultas de leitura.
- Use **um banco exclusivo para esta reprodução**. O nome de exemplo é `delivery_dw_repro`. A reprodução registrada na D7 usou `delivery_dw_d7_test`. Preserve qualquer banco já validado e a cópia de segurança existente.

As entradas da D5 e da D6 usam `\ir` do `psql` para incluir scripts relativos ao arquivo principal. Execute-as com `-f`. Colar esses comandos no Query Tool do pgAdmin não resolve as inclusões. Os SQLs históricos `01_raw_tables.sql`, `05_quality_checks.sql` e `06_Portifolio_queries.sql` ficam fora desta sequência.

## 1. Obter os arquivos e preparar a sessão

Para uma cópia nova, escolha uma pasta de trabalho e execute o bloco abaixo. O roteiro usa a tag `v1.0.0` quando disponível. Na ausência da tag, usa a revisão do [aceite da G8](sprint_01_d7.md). As duas referências preservam o mesmo código do pipeline. Se já tiver uma dessas revisões, comece na raiz da cópia existente. Use a mesma sessão do PowerShell até concluir o roteiro.

```powershell
git clone --no-checkout https://github.com/ivan-rufino-data/projeto-delivery-sql.git delivery-dw-repro
if ($LASTEXITCODE -ne 0) { throw 'Falha ao clonar o projeto.' }
Set-Location .\delivery-dw-repro -ErrorAction Stop
$revisao = 'a5a5227d82270105dfbd48fddf36d37fa22c6aed'
if (git tag --list 'v1.0.0') { $revisao = 'refs/tags/v1.0.0' }
git checkout --detach $revisao
if ($LASTEXITCODE -ne 0) { throw 'A revisão da Sprint 01 não está disponível.' }
git rev-parse HEAD
Get-ChildItem -LiteralPath .\data\raw -File -Filter '*.csv' | Select-Object Name, Length
```

Registre a revisão. Confira os [sete arquivos e a codificação de cada um](data_quality_report.md#cobertura-da-fonte-até-a-staging). O `.gitignore` evita novos CSVs por padrão, mas os sete arquivos desta revisão já estão rastreados. Use os originais, sem abrir e salvar pelo Excel. O caminho `data/raw` é relativo à raiz do projeto.

```powershell
py -3 --version
psql --version
py -3 -m venv .venv
if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar o ambiente Python.' }
$python = (Resolve-Path '.\.venv\Scripts\python.exe' -ErrorAction Stop).Path
& $python -m pip install "psycopg[binary]>=3.2,<4"
if ($LASTEXITCODE -ne 0) { throw 'Falha ao instalar o psycopg.' }

$env:PGHOST = 'localhost'
$env:PGPORT = '5432'
$env:PGUSER = Read-Host 'Usuário do PostgreSQL'
$env:PGCLIENTENCODING = 'UTF8'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$banco = 'delivery_dw_repro'
$lote = 'sprint01-d2'
$pasta = (Resolve-Path '.\data\raw' -ErrorAction Stop).Path
$conexao = "dbname=$banco"
$opcoes = @('-X', '-v', 'ON_ERROR_STOP=1', '-P', 'pager=off', '-d', $banco)
```

Ajuste host e porta conforme a instalação. `psql` e psycopg leem as variáveis de conexão nesta sessão. Para uma reprodução do código de referência, a base técnica da documentação é [062acce](https://github.com/ivan-rufino-data/projeto-delivery-sql/commit/062acce494008a604586e6c9232fe6fd42891246).

## 2. Criar o banco de reprodução

Execute `createdb` uma única vez, somente se o banco ainda não existir. Se o administrador já entregou um banco vazio, ajuste `$banco` no bloco anterior e pule a criação.

```powershell
createdb --encoding=UTF8 --template=template0 $banco
if ($LASTEXITCODE -ne 0) { throw 'Confira o nome e as permissões antes de continuar.' }
```

```powershell
psql @opcoes -c "SELECT current_database(), current_user, current_setting('server_encoding'), current_setting('client_encoding')"
if ($LASTEXITCODE -ne 0) { throw 'Falha ao verificar a conexão.' }
```

Confirme o banco escolhido e `UTF8` no servidor e no cliente antes de criar os [schemas iniciais](../sql/00_schemas.sql). Os scripts Python criam `raw_texto`, `staging` e `auditoria` à medida que avançam.

```powershell
psql @opcoes -f .\sql\00_schemas.sql
if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar os schemas.' }
```

## 3. Carregar a RAW textual e converter a staging

O [carregador](../python/carregar_raw_textual.py) usa `COPY FROM STDIN`, valida o cabeçalho e compara todos os campos e chaves por arquivo. Passe `--arquivo todos` para incluir os sete CSVs. O padrão isolado carrega apenas pedidos.

```powershell
& $python .\python\carregar_raw_textual.py --arquivo todos --pasta $pasta --lote $lote --conexao $conexao --pedir-senha
if ($LASTEXITCODE -ne 0) { throw 'D2 interrompida. Confira a mensagem do carregador.' }
psql @opcoes -c "SELECT nome_arquivo, linhas_fonte, ids_distintos, sha256 FROM raw_texto.arquivos WHERE lote = 'sprint01-d2' ORDER BY nome_arquivo"
if ($LASTEXITCODE -ne 0) { throw 'Falha ao consultar o manifesto.' }
```

**Aceite D2** · Sete arquivos, 1.154.523 registros, IDs distintos iguais às respectivas contagens, zero ausentes, extras e divergências de conteúdo. As primeiras consultas da [auditoria histórica da D2](../sql/audit/sprint_01_d2_pedidos.sql) dependem de `raw.orders_text_audit`. Essa tabela preexistia no ambiente original. Em banco novo, use a saída do carregador e o manifesto acima.

```powershell
& $python .\python\converter_staging.py --lote $lote --conexao $conexao --pedir-senha
if ($LASTEXITCODE -ne 0) { throw 'D3 interrompida. Verifique o lote e os tipos.' }
psql @opcoes -f .\sql\audit\sprint_01_d3_staging.sql
if ($LASTEXITCODE -ne 0) { throw 'Falha ao consultar a staging.' }
```

**Aceite D3** · Sete saldos zerados, 1.154.523 válidos, zero rejeitados, ausentes, extras ou classificações duplicadas. Dois alertas de calendário entre 368.999 pedidos. Os blocos 4 e 5 da [auditoria da staging](../sql/audit/sprint_01_d3_staging.sql) detalham motivos e linhas. Para consultar rejeições de forma independente, execute no banco da reprodução o SQL abaixo.

```sql
SELECT a.nome_arquivo, j.registro_csv, j.chave_negocio, j.erros
FROM staging.d3_rejeitados AS j
JOIN raw_texto.arquivos AS a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2'
ORDER BY a.nome_arquivo, j.registro_csv
LIMIT 50;
```

Uma saída vazia é esperada neste lote. Para rastrear uma falha, use `arquivo_id` e `registro_csv` na tabela de origem do arquivo. Examine o JSON de erros antes de decidir como tratar a linha. Preserve o texto original.

## 4. Comprovar a idempotência da RAW e da staging

Em uma reprodução nova, uma chamada do [reprocessador](../python/reprocessar_lote.py) faz as duas rodadas. Ele requer o manifesto da D2. Se estiver apenas revisando um teste aprovado, consulte o histórico pelo UUID.

```powershell
& $python .\python\reprocessar_lote.py --pasta $pasta --lote $lote --conexao $conexao --pedir-senha
if ($LASTEXITCODE -ne 0) { throw 'D4 interrompida. Preserve o UUID e confira o histórico.' }
psql @opcoes -f .\sql\audit\sprint_01_d4_reprocessamento.sql
if ($LASTEXITCODE -ne 0) { throw 'Falha ao consultar a auditoria da D4.' }
```

A [auditoria](../sql/audit/sprint_01_d4_reprocessamento.sql) escolhe o teste mais recente. Confira se o UUID corresponde à saída do terminal. Para consultar as duas execuções de um teste específico, substitua o identificador de exemplo pelo emitido naquela instalação.

```sql
SELECT teste_id, rodada, execucao_id, inicio, fim, status, regras_sha256, detalhe
FROM auditoria.d4_execucoes
WHERE lote = 'sprint01-d2'
  AND teste_id = '292db306-d873-4f9c-b888-b718dc3c1d07'
ORDER BY rodada;
```

**Aceite D4** · Duas rodadas `concluida`, execuções distintas, hashes de regras iguais e sete hashes de arquivo estáveis. Das 21 comparações, as somas `so_na_primeira`, `so_na_segunda` e `conteudo_alterado` devem ser zero. Uma segunda rodada divergente reverte seus dados e preserva as medições. Verifique `detalhe` e o quarto bloco da auditoria antes de avançar.

## 5. Publicar o DW e as views

A [entrada da D5](../sql/sprint_01_d5.sql) executa [dimensões](../sql/02_dimensions.sql), [fatos](../sql/03_facts.sql) e [controles](../sql/d5_validar.sql) na mesma transação. Os comandos de consulta exibem os resultados. Confira o critério de cada etapa antes de prosseguir.

```powershell
psql @opcoes -f .\sql\sprint_01_d5.sql
if ($LASTEXITCODE -ne 0) { throw 'Falha na transação da D5.' }
psql @opcoes -f .\sql\audit\sprint_01_d5_dw.sql
if ($LASTEXITCODE -ne 0) { throw 'Falha ao consultar a D5.' }
```

**Aceite D5** · Na [auditoria](../sql/audit/sprint_01_d5_dw.sql), espere 368.999 linhas e IDs distintos, 120 dias, todas as divergências zeradas e três pedidos com `confere = true`. A classe deve aparecer como `válido`.

```powershell
psql @opcoes -f .\sql\sprint_01_d6.sql
if ($LASTEXITCODE -ne 0) { throw 'Confira a validação e o ponto de falha da D6.' }
```

A [entrada da D6](../sql/sprint_01_d6.sql) inclui [04_views.sql](../sql/04_views.sql) e [d6_validar.sql](../sql/d6_validar.sql). A validação antecede o `COMMIT`. A grade de seis linhas é exibida depois dele. Para recuperar só a grade, use [a consulta de leitura](../sql/audit/sprint_01_d6_resultado.sql).

**Aceite SQL** · Duas janelas × DW, 360 e Diária. Espere zero em `dif_pedidos`, `dif_gmv`, `dif_cancelados` e `dif_pp`. A coluna `ids` da Diária é nula. Confira os valores de referência do [relatório de qualidade](data_quality_report.md#conferência-do-power-bi).

### Conferir a dependência do PBIX

O modelo utiliza seis views. Em instalação nova, `04_views.sql` cria todas. As quatro auxiliares de KPI e faixa são criadas apenas quando ausentes. Em banco preexistente, compare as definições locais antes de assumir que são iguais às do repositório.

A consulta abaixo é uma conferência de leitura para novas instalações. Compara a `vw_gmv_net_daily` por data com a fato e expõe duplicações ou dias faltantes. Use o Query Tool ou `psql` conectado ao mesmo banco.

```sql
WITH esperado AS (
    SELECT order_date, count(*) AS orders,
           count(*) FILTER (WHERE order_status = 'FINISHED') AS finished_orders,
           count(*) FILTER (WHERE order_status = 'CANCELED') AS canceled_orders,
           sum(order_amount) AS gross_gmv,
           sum(CASE WHEN order_status = 'FINISHED' THEN order_amount ELSE 0 END) AS net_gmv
    FROM dw.fact_orders
    GROUP BY order_date
), observado AS (
    SELECT v.*, count(*) OVER (PARTITION BY order_date) AS n
    FROM analytics.vw_gmv_net_daily AS v
)
SELECT count(*) AS datas_comparadas,
       count(*) FILTER (WHERE e.order_date IS NULL OR o.order_date IS NULL OR o.n <> 1
           OR (e.orders, e.finished_orders, e.canceled_orders, e.gross_gmv, e.net_gmv)
           IS DISTINCT FROM
              (o.orders, o.finished_orders, o.canceled_orders, o.gross_gmv, o.net_gmv)
       ) AS divergencias
FROM esperado AS e
FULL JOIN observado AS o USING (order_date);
```

Espere 120 datas comparadas e zero divergências. Se faltar uma relação, verifique a revisão da branch, a conexão e as permissões. O [contrato de seis views](business_rules.md#visões-e-limites-de-uso) descreve o grão e os campos.

## 6. Conferir o Power BI Desktop

1. Abra uma cópia de [delivery_dashboard.pbix](../dashboard/delivery_dashboard.pbix). Em **Transformar dados → Configurações da fonte de dados**, selecione a conexão PostgreSQL e ajuste servidor e banco para os mesmos da etapa 2. Confira também a etapa **Fonte** das consultas se houver referências fixas. Autentique-se localmente.
2. Confira se as seis consultas apontam para o banco de reprodução, inclusive `analytics.vw_gmv_net_daily`. Aplique as alterações e use **Página Inicial → Atualizar**. Registre banco, revisão, data, hora local e fuso do término. Um arquivo aberto pode exibir dados em cache.
3. Em **Exibição de consulta DAX**, abra uma consulta e cole o [arquivo completo](../dashboard/d6_conferencia.dax), de `DEFINE` a `ORDER BY`. Execute como consulta. O código define medidas temporárias e compara o modelo com referências fixas do lote. Não cole o bloco inteiro no editor de uma medida.
4. Salve cabeçalho e quatro linhas sem abreviações. Compare as origens 360 e Diária, para lote e janeiro, com o SQL da etapa 5. Confirme os quatro pares distintos de período e origem e 16 diferenças iguais a zero. Preserve o registro de cada execução separadamente.
5. No **Painel Executivo**, selecione todos os estados e canais. Compare 01/01–30/04 e 01/01–31/01 de 2021. Confira os cartões, o término da série temporal e a resposta das seis faixas ordenadas. [Referências visuais e numéricas](sprint_01_d7.md#aceite-do-power-bi)

## Falhas e retomada

| Sintoma | Conduta |
|---|---|
| Arquivo ausente ou SHA-256 diferente | Confira a pasta, a versão e os finais de linha LF/CRLF. Um hash diferente bloqueia a reutilização do mesmo nome e lote. Recupere os bytes corretos antes de retomar |
| Caracteres incorretos no terminal | Confira `SHOW client_encoding` e `SHOW server_encoding`, além da saída do console. Compare o valor no banco com `U&'v\00E1lido'`. Resolva a codificação antes de recriar qualquer definição afetada |
| ID externo à staging ou falha de integridade | Preserve o erro e confirme o banco. A fato de pedidos abrange a tabela inteira. Investigue a chave sem apagar dados para ajustar a contagem |
| Erro SQL ou espera por trava | Interrompa a sequência, localize o arquivo e a mensagem. Se a sessão manual ainda estiver em transação abortada, use `ROLLBACK` nela. Verifique se houve `COMMIT` antes de repetir qualquer escrita |
| Valores fixos ou visuais divergentes | Confirme banco, atualização, filtros, relações e campos do visual. Distinga os dados da consulta DAX dos dados exibidos. Consulte o [guia da D6](d6_ajustes_power_bi.md) |

A D5 e a D6 têm validações específicas para a quantidade de linhas, o período e os status deste lote. Alterar apenas o parâmetro `--lote` não adapta o projeto a outra população. Preserve resultados aprovados e retome a partir da primeira etapa afetada.
