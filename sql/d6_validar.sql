-- Compara cada pedido e cada dia, além dos dois totais da D6.
CREATE OR REPLACE VIEW analytics.d6_reconciliacao AS
WITH periodos(ord, periodo, inicio, fim) AS (
  VALUES (1, 'Lote', '-infinity'::date, 'infinity'::date),
         (2, 'Janeiro', DATE '2021-01-01', DATE '2021-02-01')
), detalhado AS (
  SELECT 1 AS etapa, 'DW' AS origem, order_id, order_date, order_amount, order_status
  FROM dw.fact_orders
  UNION ALL
  SELECT 2, '360', order_id, order_date, order_amount, order_status
  FROM analytics.vw_order_360
), indicadores AS (
  SELECT p.ord, p.periodo, d.etapa, d.origem, count(*) AS pedidos,
         count(DISTINCT d.order_id) AS ids, sum(d.order_amount) AS gmv,
         count(*) FILTER (WHERE d.order_status = 'CANCELED') AS cancelados
  FROM detalhado d JOIN periodos p ON d.order_date >= p.inicio AND d.order_date < p.fim
  GROUP BY p.ord, p.periodo, d.etapa, d.origem
  UNION ALL
  SELECT p.ord, p.periodo, 3, 'Diária', sum(k.orders)::bigint, NULL::bigint,
         sum(k.gmv), sum(k.canceled_orders)::bigint
  FROM analytics.vw_kpi_daily k JOIN periodos p ON k.order_date >= p.inicio AND k.order_date < p.fim
  GROUP BY p.ord, p.periodo
), taxas AS (
  SELECT *, round(100::numeric * cancelados / nullif(pedidos, 0), 2) AS taxa_pct
  FROM indicadores
)
SELECT a.ord, a.etapa, a.periodo, a.origem, a.pedidos, a.ids, a.gmv, a.cancelados, a.taxa_pct,
       a.pedidos - f.pedidos AS dif_pedidos, a.gmv - f.gmv AS dif_gmv,
       a.cancelados - f.cancelados AS dif_cancelados, a.taxa_pct - f.taxa_pct AS dif_pp
FROM taxas a JOIN taxas f ON a.ord = f.ord AND f.etapa = 1;

DO $controle$
DECLARE
  n bigint;
BEGIN
  -- EXCEPT ALL nos dois sentidos também identifica valores trocados e repetições.
  WITH f AS (
    SELECT order_id, order_date, order_status, order_amount FROM dw.fact_orders
  ), v AS (
    SELECT order_id, order_date, order_status, order_amount FROM analytics.vw_order_360
  ), erros AS (
    (TABLE f EXCEPT ALL TABLE v) UNION ALL (TABLE v EXCEPT ALL TABLE f)
  )
  SELECT count(*) INTO n FROM erros;
  IF n <> 0 THEN
    RAISE EXCEPTION 'D6 interrompida. % diferenças entre pedidos da fato e da view 360.', n;
  END IF;

  WITH referencia AS (
    SELECT order_date, count(*) AS pedidos, sum(order_amount) AS gmv,
           count(*) FILTER (WHERE order_status = 'CANCELED') AS cancelados
    FROM dw.fact_orders GROUP BY order_date
  ), diaria AS (
    SELECT *, count(*) OVER (PARTITION BY order_date) AS linhas_dia
    FROM analytics.vw_kpi_daily
  )
  SELECT count(*) INTO n FROM referencia f FULL JOIN diaria k USING (order_date)
  WHERE f.order_date IS NULL OR k.order_date IS NULL OR k.linhas_dia <> 1
     OR (f.pedidos, f.gmv, f.cancelados) IS DISTINCT FROM (k.orders, k.gmv, k.canceled_orders)
     OR round(k.cancel_rate_pct::numeric, 4) IS DISTINCT FROM round(f.cancelados::numeric / f.pedidos, 4);
  IF n <> 0 THEN
    RAISE EXCEPTION 'D6 interrompida. % linhas divergentes na view diária. Verifique a definição local e a unidade de cancel_rate_pct.', n;
  END IF;

  IF (SELECT count(*) FROM analytics.d6_reconciliacao
      WHERE dif_pedidos = 0 AND dif_gmv = 0 AND dif_cancelados = 0 AND dif_pp = 0
        AND (etapa = 3 OR pedidos = ids)) <> 6 THEN
    RAISE EXCEPTION 'D6 interrompida. Divergência de indicadores ou de granularidade.';
  END IF;
END
$controle$;
