-- Sprint 01 · D5 · Executar na mesma transação de 02_dimensions.sql.
-- As três fatos mantêm seus grãos próprios, sem juntar entregas e pagamentos aos pedidos.

CREATE TABLE IF NOT EXISTS dw.fact_orders (
  order_id TEXT PRIMARY KEY,
  store_id TEXT REFERENCES dw.dim_store(store_id),
  channel_id TEXT REFERENCES dw.dim_channel(channel_id),
  payment_order_id TEXT,
  delivery_order_id TEXT,
  order_status TEXT,
  order_amount NUMERIC(14,2),
  order_delivery_fee NUMERIC(14,2),
  order_delivery_cost NUMERIC(14,2),
  order_created_at TIMESTAMP,
  order_date DATE REFERENCES dw.dim_date(date_key),
  accepted_at TIMESTAMP,
  ready_at TIMESTAMP,
  collected_at TIMESTAMP,
  delivering_at TIMESTAMP,
  delivered_at TIMESTAMP,
  finished_at TIMESTAMP,
  cycle_time NUMERIC,
  transit_time NUMERIC,
  production_time NUMERIC,
  paused_time NUMERIC
);

-- A fato histórica não identifica o lote. Um ID externo exige investigação.
LOCK TABLE dw.fact_orders IN SHARE ROW EXCLUSIVE MODE;
DO $protecao$
DECLARE
  exemplo text;
BEGIN
  SELECT f.order_id INTO exemplo
  FROM dw.fact_orders f
  WHERE NOT EXISTS (
    SELECT 1 FROM staging.d3_orders s JOIN raw_texto.arquivos a USING (arquivo_id)
    WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv' AND s.order_id = f.order_id
  ) LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'D5 interrompida. ID da fato fora da staging válida (exemplo %). Nenhum pedido foi excluído.', exemplo;
  END IF;
END
$protecao$;

INSERT INTO dw.fact_orders AS atual (
  order_id, store_id, channel_id, payment_order_id, delivery_order_id, order_status,
  order_amount, order_delivery_fee, order_delivery_cost, order_created_at, order_date,
  accepted_at, ready_at, collected_at, delivering_at, delivered_at, finished_at, cycle_time,
  transit_time, production_time, paused_time
)
SELECT
  s.order_id, s.store_id, s.channel_id, s.payment_order_id, s.delivery_order_id,
  s.order_status, s.order_amount, s.order_delivery_fee, s.order_delivery_cost,
  s.order_moment_created, s.order_date, s.order_moment_accepted, s.order_moment_ready,
  s.order_moment_collected, s.order_moment_delivering, s.order_moment_delivered,
  s.order_moment_finished, s.order_metric_cycle_time, s.order_metric_transit_time,
  s.order_metric_production_time, s.order_metric_paused_time
FROM staging.d3_orders s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv'
ON CONFLICT (order_id) DO UPDATE SET
  store_id = EXCLUDED.store_id,
  channel_id = EXCLUDED.channel_id,
  payment_order_id = EXCLUDED.payment_order_id,
  delivery_order_id = EXCLUDED.delivery_order_id,
  order_status = EXCLUDED.order_status,
  order_amount = EXCLUDED.order_amount,
  order_delivery_fee = EXCLUDED.order_delivery_fee,
  order_delivery_cost = EXCLUDED.order_delivery_cost,
  order_created_at = EXCLUDED.order_created_at,
  order_date = EXCLUDED.order_date,
  accepted_at = EXCLUDED.accepted_at,
  ready_at = EXCLUDED.ready_at,
  collected_at = EXCLUDED.collected_at,
  delivering_at = EXCLUDED.delivering_at,
  delivered_at = EXCLUDED.delivered_at,
  finished_at = EXCLUDED.finished_at,
  cycle_time = EXCLUDED.cycle_time,
  transit_time = EXCLUDED.transit_time,
  production_time = EXCLUDED.production_time,
  paused_time = EXCLUDED.paused_time
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.fact_deliveries (
  delivery_id TEXT PRIMARY KEY,
  delivery_order_id TEXT,
  driver_id TEXT REFERENCES dw.dim_driver(driver_id),
  delivery_distance_meters NUMERIC,
  delivery_status TEXT
);

INSERT INTO dw.fact_deliveries AS atual (
  delivery_id, delivery_order_id, driver_id, delivery_distance_meters, delivery_status
)
SELECT
  s.delivery_id, s.delivery_order_id, s.driver_id, s.delivery_distance_meters,
  s.delivery_status
FROM staging.d3_deliveries s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'deliveries.csv'
ON CONFLICT (delivery_id) DO UPDATE SET
  delivery_order_id = EXCLUDED.delivery_order_id,
  driver_id = EXCLUDED.driver_id,
  delivery_distance_meters = EXCLUDED.delivery_distance_meters,
  delivery_status = EXCLUDED.delivery_status
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.fact_payments (
  payment_id TEXT PRIMARY KEY,
  payment_order_id TEXT,
  payment_amount NUMERIC(14,2),
  payment_fee NUMERIC(14,2),
  payment_method TEXT,
  payment_status TEXT
);

INSERT INTO dw.fact_payments AS atual (
  payment_id, payment_order_id, payment_amount, payment_fee, payment_method, payment_status
)
SELECT
  s.payment_id, s.payment_order_id, s.payment_amount, s.payment_fee, s.payment_method,
  s.payment_status
FROM staging.d3_payments s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'payments.csv'
ON CONFLICT (payment_id) DO UPDATE SET
  payment_order_id = EXCLUDED.payment_order_id,
  payment_amount = EXCLUDED.payment_amount,
  payment_fee = EXCLUDED.payment_fee,
  payment_method = EXCLUDED.payment_method,
  payment_status = EXCLUDED.payment_status
WHERE atual IS DISTINCT FROM EXCLUDED;
