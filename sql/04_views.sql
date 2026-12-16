-- D6 · PostgreSQL. Executar dentro da transação de sprint_01_d6.sql.
CREATE SCHEMA IF NOT EXISTS analytics;

-- Uma linha por pedido. Agregar cada relação 1:N antes dos dois LEFT JOINs.
-- Os identificadores de evento só são exibidos quando há um único evento.
-- Um atributo compartilhado é exibido se todos os eventos têm o mesmo valor.
CREATE OR REPLACE VIEW analytics.vw_order_360 AS
WITH entregas AS (
  SELECT delivery_order_id,
    CASE WHEN count(*) = 1 THEN min(delivery_id) END AS delivery_id,
    CASE WHEN count(driver_id) = count(*) AND min(driver_id) = max(driver_id)
         THEN min(driver_id) END AS driver_id,
    CASE WHEN count(delivery_distance_meters) = count(*)
              AND min(delivery_distance_meters) = max(delivery_distance_meters)
         THEN min(delivery_distance_meters) END AS delivery_distance_meters,
    CASE WHEN count(delivery_status) = count(*) AND min(delivery_status) = max(delivery_status)
         THEN min(delivery_status) END AS delivery_status
  FROM dw.fact_deliveries
  GROUP BY delivery_order_id
), pagamentos AS (
  SELECT payment_order_id,
    CASE WHEN count(*) = 1 THEN min(payment_id) END AS payment_id,
    -- Totais registrados, em todos os status. O GMV usa somente order_amount.
    sum(payment_amount)::numeric(14,2) AS payment_amount,
    sum(payment_fee)::numeric(14,2) AS payment_fee,
    CASE WHEN count(payment_method) = count(*) AND min(payment_method) = max(payment_method)
         THEN min(payment_method) END AS payment_method,
    CASE WHEN count(payment_status) = count(*) AND min(payment_status) = max(payment_status)
         THEN min(payment_status) END AS payment_status
  FROM dw.fact_payments
  GROUP BY payment_order_id
)
SELECT f.order_id, f.order_status, f.order_amount, f.order_delivery_fee, f.order_delivery_cost,
       f.order_created_at, f.order_date, f.cycle_time, f.transit_time,
       f.store_id, s.store_name, s.store_segment, s.store_plan_price, s.hub_id,
       h.hub_name, h.hub_city, h.hub_state,
       f.channel_id, c.channel_name, c.channel_type,
       d.delivery_id, d.driver_id, dr.driver_modal, dr.driver_type,
       d.delivery_distance_meters, d.delivery_status,
       p.payment_id, p.payment_amount, p.payment_fee, p.payment_method, p.payment_status
FROM dw.fact_orders f
LEFT JOIN dw.dim_store s ON s.store_id = f.store_id
LEFT JOIN dw.dim_hub h ON h.hub_id = s.hub_id
LEFT JOIN dw.dim_channel c ON c.channel_id = f.channel_id
LEFT JOIN entregas d ON d.delivery_order_id = f.delivery_order_id
LEFT JOIN dw.dim_driver dr ON dr.driver_id = d.driver_id
LEFT JOIN pagamentos p ON p.payment_order_id = f.payment_order_id;

-- O PBIX importa cinco views. Preservar as agregações locais existentes e suas
-- dependências. A auditoria compara o resultado da diária por data antes do commit.
DO $views$
BEGIN
  IF to_regclass('analytics.vw_kpi_daily') IS NULL THEN
    CREATE VIEW analytics.vw_kpi_daily AS
    SELECT order_date, count(*) AS orders, sum(order_amount) AS gmv,
           avg(order_amount) AS avg_ticket, avg(cycle_time) AS avg_cycle_time,
           percentile_cont(0.90) WITHIN GROUP (ORDER BY cycle_time) AS p90_cycle_time,
           count(*) FILTER (WHERE order_status = 'CANCELED') AS canceled_orders,
           round((count(*) FILTER (WHERE order_status = 'CANCELED'))::numeric
                 / nullif(count(*), 0), 4) AS cancel_rate_pct
    FROM analytics.vw_order_360 GROUP BY order_date;
  END IF;
  IF to_regclass('analytics.vw_kpi_by_state') IS NULL THEN
    CREATE VIEW analytics.vw_kpi_by_state AS
    SELECT hub_state, count(*) AS orders, sum(order_amount) AS gmv,
           avg(order_amount) AS avg_ticket, avg(cycle_time) AS avg_cycle_time,
           avg(delivery_distance_meters) AS avg_distance_m
    FROM analytics.vw_order_360 WHERE hub_state IS NOT NULL GROUP BY hub_state;
  END IF;
  IF to_regclass('analytics.vw_kpi_by_channel') IS NULL THEN
    CREATE VIEW analytics.vw_kpi_by_channel AS
    SELECT channel_name, channel_type, count(*) AS orders, sum(order_amount) AS gmv,
           avg(order_amount) AS avg_ticket
    FROM analytics.vw_order_360 GROUP BY channel_name, channel_type;
  END IF;
  IF to_regclass('analytics.vw_cancel_vs_cycle') IS NULL THEN
    CREATE VIEW analytics.vw_cancel_vs_cycle AS
    WITH ciclos AS (
      SELECT order_status,
             CASE WHEN cycle_time < 60 THEN 1 WHEN cycle_time < 90 THEN 2
                  WHEN cycle_time < 120 THEN 3 WHEN cycle_time < 150 THEN 4
                  WHEN cycle_time < 180 THEN 5 ELSE 6 END AS bucket_order
      FROM analytics.vw_order_360 WHERE cycle_time IS NOT NULL
    )
    SELECT (ARRAY['< 60 min','60-90 min','90-120 min','120-150 min','150-180 min','180+ min'])[bucket_order] AS cycle_bucket,
           bucket_order, count(*) AS orders,
           count(*) FILTER (WHERE order_status = 'CANCELED') AS canceled_orders,
           round((count(*) FILTER (WHERE order_status = 'CANCELED'))::numeric
                 / nullif(count(*), 0), 4) AS cancel_rate_pct
    FROM ciclos GROUP BY bucket_order;
  END IF;
END
$views$;


-- =====================================================
-- D7 | NC-002
-- VIEW: vw_gmv_net_daily
-- Granularidade: uma linha por data.
-- Dependencia: analytics.vw_order_360.
-- Objetivo: garantir a reproducibilidade do Power BI.
-- =====================================================

CREATE OR REPLACE VIEW analytics.vw_gmv_net_daily AS

SELECT
    order_date,

    COUNT(*) AS orders,

    SUM(
        CASE
            WHEN order_status = 'FINISHED' THEN 1
            ELSE 0
        END
    ) AS finished_orders,

    SUM(
        CASE
            WHEN order_status = 'CANCELED' THEN 1
            ELSE 0
        END
    ) AS canceled_orders,

    SUM(order_amount) AS gross_gmv,

    SUM(
        CASE
            WHEN order_status = 'FINISHED'
                THEN order_amount
            ELSE 0::numeric
        END
    ) AS net_gmv

FROM analytics.vw_order_360

GROUP BY order_date;