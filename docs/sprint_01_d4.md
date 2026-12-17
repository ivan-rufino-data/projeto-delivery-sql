# Sprint 01 · D4 · Reprocessamento do lote

**Issue #6 · Concluída em 04/12/2026.** O reprocessamento do lote `sprint01-d2` reproduziu os resultados da RAW e da staging no banco `delivery_dw` de Ivan.

## Aceite no delivery_dw

O teste `b02881c4-fc4a-433d-918c-063802903932` registrou as execuções 1 e 2 em 04/12/2026, ambas com status `concluida`. Os sete arquivos apresentaram o mesmo SHA-256 de entrada nas duas rodadas. Cada rodada produziu 1.154.523 registros válidos, incluindo 368.999 pedidos. Para todos os arquivos, as contagens de rejeitados, duplicadas, ausentes e extras foram zero.

As 21 comparações cobriram a RAW, os válidos e os rejeitados de cada um dos sete arquivos. Nenhuma linha apareceu exclusivamente na primeira ou na segunda rodada, e nenhuma linha com a mesma identidade apresentou alteração de conteúdo.

| Evidência no pgAdmin | Resultado observado |
|---|---|
| [Histórico das execuções](evidencias/sprint-01/d4-historico.webp) | Rodada 1 das 17h42min31s às 17h45min03s e rodada 2 das 17h45min03s às 17h47min50s (UTC−03). |
| [Contagens e hashes por arquivo](evidencias/sprint-01/d4-arquivos.webp) | Sete arquivos com `mesmo_arquivo = true`, mesma quantidade de linhas e mesma classificação nas duas rodadas. |
| [Comparação de identidade e conteúdo](evidencias/sprint-01/d4-comparacao.webp) | 21 comparações, sete arquivos, zero exclusivos em ambos os sentidos e zero alterações. |

A próxima etapa é a reconciliação dos pedidos válidos com `dw.fact_orders` na D5 (issue #7).

## Executar no Windows

1. Salve `Delivery_DW_D4_reprocessamento.zip` em Downloads.
2. Execute o bloco no PowerShell. Ele usa a pasta original dos CSVs e solicita a senha do banco pelo terminal. Requer o Python 3.10+ e o psycopg 3 já usados na D3.

```powershell
$downloads = Join-Path $env:USERPROFILE 'Downloads'
$pastaD4 = Join-Path $downloads 'Delivery_DW_D4_reprocessamento'
Expand-Archive -LiteralPath "$downloads\Delivery_DW_D4_reprocessamento.zip" -DestinationPath $pastaD4 -Force
Set-Location $pastaD4
py .\python\reprocessar_lote.py --pasta 'C:\Users\rufin\Documents\delivery-analytics-project\data\raw' --lote sprint01-d2 --conexao 'host=localhost port=5432 dbname=delivery_dw user=postgres' --pedir-senha
```

3. Uma chamada executa as duas rodadas. Guarde o UUID do teste. Aguarde a mensagem `Idempotência confirmada`.
4. Abra [sprint_01_d4_reprocessamento.sql](../sql/audit/sprint_01_d4_reprocessamento.sql) no Query Tool de `delivery_dw`. Execute individualmente os três primeiros SELECTs. Confira o UUID antes de anexar os resultados à issue #6.

## O que o teste mede

As duas rodadas chamam o mesmo código da D2 para verificar a RAW contra os CSVs e o da D3 para refazer a classificação na staging. Cada tentativa recebe um identificador próprio, ligado ao UUID do teste. O histórico preserva início, fim, estado, hash das regras e, nas rodadas concluídas, hash, contagens e resultados de cobertura de cada arquivo.

Após a primeira rodada, o PostgreSQL preserva os valores em tabelas temporárias da sessão. A segunda rodada compara os dois resultados dentro do mesmo arquivo e destino, juntando por posição lógica do CSV e chave de negócio. Uma posição ausente de um dos lados aparece na contagem daquele sentido. Para cada identidade presente nos dois lados, a comparação verifica todas as colunas de negócio, os valores nulos, as datas derivadas e os motivos de rejeição. As chaves e a reconciliação da D3 verificam a multiplicidade. Horários e IDs técnicos das execuções ficam no histórico.

Por exemplo, trocar o valor de um pedido mantendo seu ID e a quantidade de linhas aparece como `conteudo_alterado`. Uma troca da chave na mesma posição aparece como uma identidade exclusiva de cada rodada. Os dois pedidos com divergência de calendário da D3 continuam válidos quando as duas execuções aplicam a mesma regra.

## Aceite

| Saída do pgAdmin | Resultado esperado no lote aceito na D3 |
|---|---|
| 1 · Histórico | Duas linhas com o mesmo UUID, rodadas 1 e 2, IDs de execução diferentes, fim preenchido, status `concluida` e o mesmo hash das regras. |
| 2 · Dados por arquivo | Sete arquivos com `mesmo_arquivo = true`, mesmas contagens nas duas rodadas e zero ausentes, extras ou duplicações. Em cada rodada, 1.154.523 válidos, incluindo 368.999 pedidos, e zero rejeitados. |
| 3 · Comparação dos registros | 21 comparações (sete arquivos × RAW, válidos e rejeitados), sete arquivos, zero registros exclusivos em cada sentido e zero alterações de conteúdo. |

Em caso de diferença, a consulta 4 identifica os arquivos e destinos afetados. A segunda carga divergente é revertida e suas medições ficam registradas. Uma falha de leitura ou reconciliação reverte a rodada corrente. A rodada anterior já confirmada permanece disponível. Uma nova chamada usa outro UUID. Se o processo encerrar inesperadamente, a próxima chamada ao mesmo lote sinaliza a execução incompleta como interrompida, sem inferir um horário de fim. A aplicação usa a mesma trava da D2 e D3 durante as duas rodadas.

## Ensaio em PostgreSQL 17.6

Em 04/12/2026 foram executadas as duas rodadas completas sobre os sete CSVs versionados. O teste isolado `1b224342-82a6-4d06-9161-fc96e41f7b5f` registrou execuções 1 e 2 concluídas. Cada uma apurou 1.154.523 válidos e zero rejeições. A consulta 3 retornou `21 | 7 | 0 | 0 | 0`. O UUID e os IDs serão próprios do banco em cada execução.

Um controle adicional manteve a contagem constante enquanto trocou uma chave e alterou dois conteúdos, incluindo um motivo de rejeição. A comparação retornou uma linha exclusiva em cada sentido e duas alterações. Uma troca do hash do CSV também foi recusada. Esses controles usaram dados de teste no ambiente isolado.
