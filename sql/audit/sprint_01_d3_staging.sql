-- D3 | delivery_dw | Execute cada SELECT separadamente após a carga.

-- 1. Aceite por arquivo. Fonte = RAW = válidos + rejeitados.
-- A identidade usa arquivo, posição no CSV e chave de negócio.
SELECT nome_arquivo, linhas_fonte, linhas_raw, validos, rejeitados,
       linhas_raw - validos - rejeitados AS saldo, ausentes, extras, classificacoes_duplicadas
FROM staging.d3_reconciliacao
WHERE lote = 'sprint01-d2'
ORDER BY nome_arquivo;

-- 2. Controle da conversão e das duas exceções. Basear a consulta na RAW
-- mantém o pedido visível mesmo que a staging o tenha rejeitado.
SELECT r.order_id, r.order_moment_created AS texto_raw,
       s.order_moment_created AS evento_staging, s.data_componentes,
       s.order_date AS data_analitica, s.calendario_divergente, j.erros
FROM raw_texto.arquivos a
JOIN raw_texto.orders r USING (arquivo_id)
LEFT JOIN staging.d3_orders s USING (arquivo_id, registro_csv)
LEFT JOIN staging.d3_rejeitados j USING (arquivo_id, registro_csv)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv'
  AND r.order_id IN ('68553373', '73891911', '87132912')
ORDER BY r.order_id;

-- 3. Procurar divergências em todos os pedidos aceitos, além dos controles.
SELECT count(*) AS pedidos_validos,
       count(*) FILTER (WHERE s.calendario_divergente) AS divergencias_de_calendario
FROM staging.d3_orders s
JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv';

-- 4. Motivos de rejeição. Uma linha pode ter mais de um erro.
-- Uma saída vazia é esperada se o lote não tiver registros rejeitados.
SELECT a.nome_arquivo, e.erro->>'campo' AS campo, e.erro->>'motivo' AS motivo,
       count(*) AS ocorrencias
FROM staging.d3_rejeitados j
JOIN raw_texto.arquivos a USING (arquivo_id)
CROSS JOIN LATERAL jsonb_array_elements(j.erros) AS e(erro)
WHERE a.lote = 'sprint01-d2'
GROUP BY a.nome_arquivo, e.erro->>'campo', e.erro->>'motivo'
ORDER BY a.nome_arquivo, campo, motivo;

-- 5. Rastrear o texto original de cada erro pela posição lógica no CSV.
SELECT a.nome_arquivo, j.registro_csv, j.chave_negocio, j.erros
FROM staging.d3_rejeitados j
JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2'
ORDER BY a.nome_arquivo, j.registro_csv
LIMIT 50;
