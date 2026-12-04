-- No pgAdmin, execute cada SELECT separadamente. As consultas usam o último
-- teste iniciado do lote. Confira se o teste_id é o UUID impresso no terminal.

-- 1. Aceite esperado: duas execuções concluídas e a mesma versão das regras.
WITH ultimo AS (
    SELECT teste_id FROM auditoria.d4_execucoes WHERE lote = 'sprint01-d2'
    ORDER BY execucao_id DESC LIMIT 1
)
SELECT e.teste_id, e.rodada, e.execucao_id, e.inicio, e.fim, e.status, e.regras_sha256, e.detalhe
FROM auditoria.d4_execucoes e JOIN ultimo USING (teste_id)
ORDER BY e.rodada;

-- 2. Sete arquivos. Ambas as rodadas devem ter o mesmo hash e as mesmas contagens.
WITH ultimo AS (
    SELECT teste_id FROM auditoria.d4_execucoes WHERE lote = 'sprint01-d2'
    ORDER BY execucao_id DESC LIMIT 1
), arquivos AS (
    SELECT e.rodada, a.*
    FROM auditoria.d4_execucoes e JOIN ultimo USING (teste_id)
    JOIN auditoria.d4_arquivos a USING (execucao_id)
)
SELECT coalesce(a.nome_arquivo,b.nome_arquivo) AS nome_arquivo,
       a.sha256 = b.sha256 AS mesmo_arquivo,
       a.linhas_raw AS raw_1, b.linhas_raw AS raw_2,
       a.validos AS validos_1, b.validos AS validos_2,
       a.rejeitados AS rejeitados_1, b.rejeitados AS rejeitados_2,
       a.duplicadas AS duplicadas_1, b.duplicadas AS duplicadas_2,
       a.ausentes AS ausentes_1, b.ausentes AS ausentes_2,
       a.extras AS extras_1, b.extras AS extras_2
FROM (SELECT * FROM arquivos WHERE rodada = 1) a
FULL JOIN (SELECT * FROM arquivos WHERE rodada = 2) b USING (nome_arquivo)
ORDER BY nome_arquivo;

-- 3. Há 7 arquivos x 3 destinos (RAW, válidos e rejeitados).
-- O totalizador deve mostrar 21 comparações, sete arquivos e três zeros.
WITH ultimo AS (
    SELECT teste_id FROM auditoria.d4_execucoes WHERE lote = 'sprint01-d2'
    ORDER BY execucao_id DESC LIMIT 1
)
SELECT count(*) AS comparacoes, count(DISTINCT d.nome_arquivo) AS arquivos,
       sum(d.so_na_primeira) AS so_na_primeira,
       sum(d.so_na_segunda) AS so_na_segunda,
       sum(d.conteudo_alterado) AS conteudo_alterado
FROM auditoria.d4_execucoes e JOIN ultimo USING (teste_id)
JOIN auditoria.d4_diferencas d USING (execucao_id)
WHERE e.rodada = 2;

-- 4. Detalhe opcional para localizar diferenças por arquivo e destino.
WITH ultimo AS (
    SELECT teste_id FROM auditoria.d4_execucoes WHERE lote = 'sprint01-d2'
    ORDER BY execucao_id DESC LIMIT 1
)
SELECT d.nome_arquivo, d.destino, d.so_na_primeira, d.so_na_segunda, d.conteudo_alterado
FROM auditoria.d4_execucoes e JOIN ultimo USING (teste_id)
JOIN auditoria.d4_diferencas d USING (execucao_id)
ORDER BY d.nome_arquivo, d.destino;
