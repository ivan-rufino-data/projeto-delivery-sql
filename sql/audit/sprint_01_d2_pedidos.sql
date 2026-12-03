-- Dia 2. Execute no Query Tool de delivery_dw.
-- A primeira consulta pode ser executada ANTES da carga de raw_texto.
SELECT count(*) AS linhas_fonte,
       count(DISTINCT order_id) AS ids_fonte,
       count(*) FILTER (WHERE NULLIF(btrim(order_id), '') IS NULL) AS ids_vazios
FROM raw.orders_text_audit;

-- Depois da carga: identidade e oito eventos, comparados por order_id.
-- O CSV carregado no pgAdmin pode representar campos vazios como NULL.
WITH origem AS (
    SELECT order_id, ARRAY[
        coalesce(order_moment_created, ''), coalesce(order_moment_accepted, ''),
        coalesce(order_moment_ready, ''), coalesce(order_moment_collected, ''),
        coalesce(order_moment_in_expedition, ''), coalesce(order_moment_delivering, ''),
        coalesce(order_moment_delivered, ''), coalesce(order_moment_finished, '')
    ] AS eventos
    FROM raw.orders_text_audit
),
carga AS (
    SELECT o.order_id, ARRAY[
        o.order_moment_created, o.order_moment_accepted, o.order_moment_ready,
        o.order_moment_collected, o.order_moment_in_expedition, o.order_moment_delivering,
        o.order_moment_delivered, o.order_moment_finished
    ] AS eventos
    FROM raw_texto.orders AS o
    JOIN raw_texto.arquivos AS a USING (arquivo_id)
    WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv'
)
SELECT
    (SELECT count(*) FROM carga) AS linhas_raw,
    (SELECT count(DISTINCT order_id) FROM carga) AS ids_raw,
    count(DISTINCT f.order_id) FILTER (WHERE c.order_id IS NULL) AS ids_ausentes,
    count(DISTINCT c.order_id) FILTER (WHERE f.order_id IS NULL) AS ids_extras,
    count(DISTINCT f.order_id) FILTER (
        WHERE c.order_id IS NOT NULL AND f.eventos IS DISTINCT FROM c.eventos
    ) AS pedidos_com_eventos_divergentes
FROM origem AS f
FULL JOIN carga AS c USING (order_id);

-- O valor permanece no formato mês/dia/ano da fonte.
SELECT o.order_id, f.order_moment_created AS texto_fonte,
       o.order_moment_created AS texto_raw, pg_typeof(o.order_moment_created) AS tipo_raw
FROM raw_texto.orders AS o
JOIN raw_texto.arquivos AS a USING (arquivo_id)
JOIN raw.orders_text_audit AS f ON f.order_id = o.order_id
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv'
  AND o.order_id = '68553373';

-- Uma linha por arquivo já reconciliado. Após carregar todos, devem ser sete.
SELECT nome_arquivo, lote, linhas_fonte, ids_distintos, sha256, carregado_em
FROM raw_texto.arquivos
WHERE lote = 'sprint01-d2'
ORDER BY nome_arquivo;
