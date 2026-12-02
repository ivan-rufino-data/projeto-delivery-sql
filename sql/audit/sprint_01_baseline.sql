-- Sprint 01 / Dia 1 | Ponto de controle no banco delivery_dw (PostgreSQL).
-- Execute no Query Tool do pgAdmin. A consulta devolve uma linha.
-- Pré-requisito: raw.orders_text_audit contém o orders.csv importado como texto.
-- A chave é o order_id da fonte, preservado como texto nas duas tabelas.
WITH fonte AS (
    SELECT DISTINCT order_id
    FROM raw.orders_text_audit
    WHERE NULLIF(btrim(order_id), '') IS NOT NULL
),
carga AS (
    SELECT DISTINCT order_id
    FROM raw.orders
    WHERE NULLIF(btrim(order_id), '') IS NOT NULL
),
cobertura AS (
    SELECT
        COUNT(f.order_id) AS ids_fonte,
        COUNT(c.order_id) AS ids_raw,
        COUNT(*) FILTER (WHERE c.order_id IS NULL) AS ausentes_na_raw,
        COUNT(*) FILTER (WHERE f.order_id IS NULL) AS extras_na_raw
    FROM fonte AS f
    FULL JOIN carga AS c ON c.order_id = f.order_id
),
datas AS (
    SELECT
        order_id,
        order_moment_created IS NOT NULL
            AND order_created_year IS NOT NULL
            AND order_created_month IS NOT NULL
            AND order_created_day IS NOT NULL AS comparavel,
        EXTRACT(YEAR FROM order_moment_created) <> order_created_year
            OR EXTRACT(MONTH FROM order_moment_created) <> order_created_month
            OR EXTRACT(DAY FROM order_moment_created) <> order_created_day AS divergente
    FROM raw.orders
)
SELECT
    (SELECT COUNT(*) FROM raw.orders_text_audit) AS linhas_fonte,
    (SELECT COUNT(*) FROM datas) AS linhas_raw,
    cobertura.*,
    (SELECT COUNT(*) FROM datas WHERE comparavel AND divergente) AS datas_divergentes,
    (SELECT COUNT(DISTINCT order_id) FROM datas WHERE comparavel AND divergente)
        AS pedidos_com_data_divergente,
    (SELECT COUNT(*) FROM datas WHERE NOT comparavel) AS datas_sem_comparacao
FROM cobertura;
