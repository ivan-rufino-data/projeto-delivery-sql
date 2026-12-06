-- D6 · Somente leitura. Reconstrói os LEFT JOINs antigos mesmo após a correção.
-- Exemplo: 2 entregas e 3 pagamentos produzem 6 linhas para um único pedido.
WITH entregas AS (
  SELECT delivery_order_id, count(*) AS n FROM dw.fact_deliveries GROUP BY 1
), pagamentos AS (
  SELECT payment_order_id, count(*) AS n FROM dw.fact_payments GROUP BY 1
), base AS (
  SELECT (f.order_date >= DATE '2021-01-01' AND f.order_date < DATE '2021-02-01') AS janeiro, f.order_amount, f.order_status,
         greatest(1, e.n) AS ne, greatest(1, p.n) AS np
  FROM dw.fact_orders f
  LEFT JOIN entregas e USING (delivery_order_id)
  LEFT JOIN pagamentos p USING (payment_order_id)
)
SELECT CASE WHEN grouping(janeiro) = 1 THEN 'Lote' ELSE 'Janeiro' END AS periodo,
       count(*) AS pedidos, count(*) FILTER (WHERE ne > 1) AS varias_entregas,
       count(*) FILTER (WHERE np > 1) AS varios_pagamentos,
       count(*) FILTER (WHERE ne > 1 AND np > 1) AS ambos,
       sum(ne*np) AS linhas_join_antigo, sum(ne*np-1) AS linhas_excedentes,
       sum(order_amount) AS gmv_dw, sum(order_amount*ne*np) AS gmv_join_antigo,
       sum(order_amount*(ne*np-1)) AS excesso_gmv,
       sum(ne*np-1) FILTER (WHERE order_status = 'CANCELED') AS excesso_cancelados
FROM base
GROUP BY GROUPING SETS ((), (janeiro))
HAVING grouping(janeiro) = 1 OR janeiro
ORDER BY 1 DESC;
