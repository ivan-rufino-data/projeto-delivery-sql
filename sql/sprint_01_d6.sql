-- Entrada do psql. O pacote do pgAdmin contém os componentes em um único arquivo.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '15s';
SELECT pg_advisory_xact_lock(hashtext('delivery_dw.raw_texto'));
DO $d5$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM dw.d5_reconciliacao
    WHERE fonte = 368999 AND validos = 368999 AND linhas_fato = 368999 AND ids_fato = 368999
      AND dias = 120 AND inicio = DATE '2021-01-01' AND fim = DATE '2021-04-30'
      AND rejeitados + rejeitados_na_fato + duplicadas + ausentes + extras + datas_incorretas
          + erros_dim_data + erros_loja + erros_canal + outros_campos_divergentes = 0
  ) OR EXISTS (SELECT 1 FROM dw.fact_orders WHERE order_status IS NULL
               OR order_status NOT IN ('CANCELED', 'FINISHED')) THEN
    RAISE EXCEPTION 'A base diverge da D5 ou contém um novo status. Revise o lote antes de publicar as views.';
  END IF;
END
$d5$;
\ir 04_views.sql
\ir d6_validar.sql
COMMIT;
\ir audit/sprint_01_d6_resultado.sql
