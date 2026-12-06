-- Sprint 01 · D5 · Verificações dentro da transação e views para repetir a auditoria.
CREATE OR REPLACE VIEW dw.d5_reconciliacao AS
WITH arquivos AS (
  SELECT arquivo_id, nome_arquivo, linhas_fonte FROM raw_texto.arquivos
  WHERE lote = 'sprint01-d2'
), origem AS (
  SELECT arquivo_id, linhas_fonte FROM arquivos WHERE nome_arquivo = 'orders.csv'
), pedidos AS (
  SELECT s.* FROM staging.d3_orders s JOIN origem USING (arquivo_id)
), rejeitados AS (
  SELECT chave_negocio FROM staging.d3_rejeitados JOIN origem USING (arquivo_id)
), lojas AS (
  SELECT store_id FROM staging.d3_stores JOIN arquivos USING (arquivo_id)
  WHERE nome_arquivo = 'stores.csv'
), canais AS (
  SELECT channel_id FROM staging.d3_channels JOIN arquivos USING (arquivo_id)
  WHERE nome_arquivo = 'channels.csv'
), totais AS (
  SELECT
    count(*) AS linhas_fato, count(DISTINCT order_id) AS ids_fato,
    count(*) - count(DISTINCT order_id) AS duplicadas,
    count(DISTINCT order_date) AS dias, min(order_date) AS inicio, max(order_date) AS fim
  FROM dw.fact_orders
), diferencas AS (
  SELECT
    count(*) FILTER (WHERE f.order_id IS NULL) AS ausentes,
    count(*) FILTER (WHERE s.order_id IS NULL) AS extras,
    count(*) FILTER (WHERE f.order_id IS NOT NULL AND s.order_id IS NOT NULL AND (
      s.order_date IS DISTINCT FROM s.order_moment_created::date OR
      f.order_created_at IS DISTINCT FROM s.order_moment_created OR
      f.order_date IS DISTINCT FROM s.order_date)) AS datas_incorretas,
    count(*) FILTER (WHERE f.order_id IS NOT NULL AND (
      d.date_key IS NULL OR d.year <> extract(year FROM f.order_date) OR
      d.month <> extract(month FROM f.order_date) OR d.day <> extract(day FROM f.order_date)
      OR d.dow <> extract(dow FROM f.order_date))) AS erros_dim_data,
    count(*) FILTER (WHERE f.order_id IS NOT NULL AND (l.store_id IS NULL OR sl.store_id IS NULL
      OR f.store_id IS DISTINCT FROM s.store_id)) AS erros_loja,
    count(*) FILTER (WHERE f.order_id IS NOT NULL AND (c.channel_id IS NULL OR sc.channel_id IS NULL
      OR f.channel_id IS DISTINCT FROM s.channel_id)) AS erros_canal,
    count(*) FILTER (WHERE f.order_id IS NOT NULL AND s.order_id IS NOT NULL AND
      ROW(f.payment_order_id, f.delivery_order_id, f.order_status, f.order_amount,
          f.order_delivery_fee, f.order_delivery_cost, f.accepted_at, f.ready_at,
          f.collected_at, f.delivering_at, f.delivered_at, f.finished_at,
          f.cycle_time, f.transit_time, f.production_time, f.paused_time)
      IS DISTINCT FROM
      ROW(s.payment_order_id, s.delivery_order_id, s.order_status, s.order_amount,
          s.order_delivery_fee, s.order_delivery_cost, s.order_moment_accepted, s.order_moment_ready,
          s.order_moment_collected, s.order_moment_delivering, s.order_moment_delivered,
          s.order_moment_finished, s.order_metric_cycle_time, s.order_metric_transit_time,
          s.order_metric_production_time, s.order_metric_paused_time)) AS outros_campos_divergentes
  FROM pedidos s FULL JOIN dw.fact_orders f ON f.order_id = s.order_id
  LEFT JOIN dw.dim_date d ON d.date_key = f.order_date
  LEFT JOIN dw.dim_store l ON l.store_id = f.store_id
  LEFT JOIN dw.dim_channel c ON c.channel_id = f.channel_id
  LEFT JOIN lojas sl ON sl.store_id = s.store_id
  LEFT JOIN canais sc ON sc.channel_id = s.channel_id
)
SELECT (SELECT linhas_fonte FROM origem) AS fonte,
       (SELECT count(*) FROM pedidos) AS validos,
       (SELECT count(*) FROM rejeitados) AS rejeitados,
       (SELECT count(*) FROM rejeitados r JOIN dw.fact_orders f ON f.order_id = r.chave_negocio)
         AS rejeitados_na_fato, t.*, x.*
FROM totais t CROSS JOIN diferencas x;

-- Datas de referência independentes, verificadas nos registros originais na D3.
CREATE OR REPLACE VIEW dw.d5_controles AS
WITH controles(order_id, esperado) AS (
  VALUES ('68553373', timestamp '2021-01-02 00:00:05'),
         ('73891911', timestamp '2021-01-27 00:00:00'),
         ('87132912', timestamp '2021-03-31 00:00:00')
), origem AS (
  SELECT arquivo_id FROM raw_texto.arquivos WHERE lote = 'sprint01-d2' AND nome_arquivo = 'orders.csv'
)
SELECT c.order_id, CASE WHEN s.order_id IS NOT NULL THEN 'válido'
                        WHEN r.registro_csv IS NOT NULL THEN 'rejeitado' ELSE 'ausente' END AS classe,
       s.data_componentes, s.calendario_divergente, s.order_moment_created AS evento,
       s.order_date AS data_staging, f.order_date AS data_dw,
       (s.order_moment_created IS NOT DISTINCT FROM c.esperado AND
        s.order_date IS NOT DISTINCT FROM c.esperado::date AND
        f.order_created_at IS NOT DISTINCT FROM c.esperado AND
        f.order_date IS NOT DISTINCT FROM c.esperado::date AND r.registro_csv IS NULL) AS confere
FROM controles c LEFT JOIN origem a ON true
LEFT JOIN staging.d3_orders s ON s.arquivo_id = a.arquivo_id AND s.order_id = c.order_id
LEFT JOIN staging.d3_rejeitados r ON r.arquivo_id = a.arquivo_id AND r.chave_negocio = c.order_id
LEFT JOIN dw.fact_orders f ON f.order_id = c.order_id;

DO $aceite$
DECLARE
  r record;
BEGIN
  SELECT * INTO STRICT r FROM dw.d5_reconciliacao;
  IF r.fonte IS DISTINCT FROM 368999 OR r.validos + r.rejeitados <> r.fonte
     OR r.linhas_fato <> r.validos OR r.ids_fato <> r.validos OR r.duplicadas <> 0
     OR r.ausentes <> 0 OR r.extras <> 0 OR r.rejeitados_na_fato <> 0
     OR r.datas_incorretas <> 0 OR r.erros_dim_data <> 0 OR r.erros_loja <> 0
     OR r.erros_canal <> 0 OR r.outros_campos_divergentes <> 0 THEN
    RAISE EXCEPTION 'D5 interrompida. Reconciliação divergente. %', row_to_json(r);
  END IF;
  IF (SELECT count(*) FROM dw.d5_controles WHERE confere) <> 3 THEN
    RAISE EXCEPTION 'D5 interrompida. Confira os eventos dos três pedidos de controle na D3.';
  END IF;
  RAISE NOTICE 'D5 validada. Fonte %, válidos %, rejeitados %, pedidos na fato %.',
               r.fonte, r.validos, r.rejeitados, r.linhas_fato;
END
$aceite$;
