-- Sprint 01 · D5 · Executar junto com 03_facts.sql na mesma transação.
-- A trava é a mesma da ingestão, conversão e reexecução da sprint.
SELECT pg_advisory_xact_lock(hashtext('delivery_dw.raw_texto'));
CREATE SCHEMA IF NOT EXISTS dw;

DO $origem$
BEGIN
  IF EXISTS (
    WITH inventario(nome_arquivo, linhas) AS (
      VALUES ('channels.csv', 40), ('deliveries.csv', 378843), ('drivers.csv', 4824),
             ('hubs.csv', 32), ('orders.csv', 368999), ('payments.csv', 400834), ('stores.csv', 951)
    ), lote AS (
      SELECT * FROM staging.d3_reconciliacao WHERE lote = 'sprint01-d2'
    )
    SELECT 1 FROM inventario i FULL JOIN lote l USING (nome_arquivo)
    WHERE i.linhas IS DISTINCT FROM l.linhas_fonte OR l.linhas_raw <> l.linhas_fonte
       OR l.validos + l.rejeitados <> l.linhas_raw OR l.ausentes <> 0 OR l.extras <> 0
       OR l.classificacoes_duplicadas <> 0
  ) THEN
    RAISE EXCEPTION 'D5 interrompida. Confira a reconciliação dos sete arquivos de sprint01-d2 na D3.';
  END IF;
END
$origem$;

CREATE TABLE IF NOT EXISTS dw.dim_date (
  date_key DATE PRIMARY KEY,
  year INT NOT NULL,
  month INT NOT NULL,
  day INT NOT NULL,
  dow INT NOT NULL
);

INSERT INTO dw.dim_date AS atual (
  date_key, year, month, day, dow
)
SELECT DISTINCT s.order_date,
  extract(year FROM s.order_date)::int, extract(month FROM s.order_date)::int,
  extract(day FROM s.order_date)::int, extract(dow FROM s.order_date)::int
FROM staging.d3_orders s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'orders.csv'
ON CONFLICT (date_key) DO UPDATE SET
  year = EXCLUDED.year,
  month = EXCLUDED.month,
  day = EXCLUDED.day,
  dow = EXCLUDED.dow
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.dim_hub (
  hub_id TEXT PRIMARY KEY,
  hub_name TEXT,
  hub_city TEXT,
  hub_state TEXT,
  hub_latitude NUMERIC,
  hub_longitude NUMERIC
);

INSERT INTO dw.dim_hub AS atual (
  hub_id, hub_name, hub_city, hub_state, hub_latitude, hub_longitude
)
SELECT
  s.hub_id, s.hub_name, s.hub_city, s.hub_state, s.hub_latitude, s.hub_longitude
FROM staging.d3_hubs s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'hubs.csv'
ON CONFLICT (hub_id) DO UPDATE SET
  hub_name = EXCLUDED.hub_name,
  hub_city = EXCLUDED.hub_city,
  hub_state = EXCLUDED.hub_state,
  hub_latitude = EXCLUDED.hub_latitude,
  hub_longitude = EXCLUDED.hub_longitude
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.dim_store (
  store_id TEXT PRIMARY KEY,
  hub_id TEXT REFERENCES dw.dim_hub(hub_id),
  store_name TEXT,
  store_segment TEXT,
  store_plan_price NUMERIC(14,2),
  store_latitude NUMERIC,
  store_longitude NUMERIC
);

INSERT INTO dw.dim_store AS atual (
  store_id, hub_id, store_name, store_segment, store_plan_price, store_latitude,
  store_longitude
)
SELECT
  s.store_id, s.hub_id, s.store_name, s.store_segment, s.store_plan_price, s.store_latitude,
  s.store_longitude
FROM staging.d3_stores s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'stores.csv'
ON CONFLICT (store_id) DO UPDATE SET
  hub_id = EXCLUDED.hub_id,
  store_name = EXCLUDED.store_name,
  store_segment = EXCLUDED.store_segment,
  store_plan_price = EXCLUDED.store_plan_price,
  store_latitude = EXCLUDED.store_latitude,
  store_longitude = EXCLUDED.store_longitude
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.dim_channel (
  channel_id TEXT PRIMARY KEY,
  channel_name TEXT,
  channel_type TEXT
);

INSERT INTO dw.dim_channel AS atual (
  channel_id, channel_name, channel_type
)
SELECT
  s.channel_id, s.channel_name, s.channel_type
FROM staging.d3_channels s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'channels.csv'
ON CONFLICT (channel_id) DO UPDATE SET
  channel_name = EXCLUDED.channel_name,
  channel_type = EXCLUDED.channel_type
WHERE atual IS DISTINCT FROM EXCLUDED;

CREATE TABLE IF NOT EXISTS dw.dim_driver (
  driver_id TEXT PRIMARY KEY,
  driver_modal TEXT,
  driver_type TEXT
);

INSERT INTO dw.dim_driver AS atual (
  driver_id, driver_modal, driver_type
)
SELECT
  s.driver_id, s.driver_modal, s.driver_type
FROM staging.d3_drivers s JOIN raw_texto.arquivos a USING (arquivo_id)
WHERE a.lote = 'sprint01-d2' AND a.nome_arquivo = 'drivers.csv'
ON CONFLICT (driver_id) DO UPDATE SET
  driver_modal = EXCLUDED.driver_modal,
  driver_type = EXCLUDED.driver_type
WHERE atual IS DISTINCT FROM EXCLUDED;
