-- Repetir a qualquer momento após a instalação. A diária não contém IDs individuais.
SELECT periodo, origem, pedidos, ids, gmv, cancelados, taxa_pct,
       dif_pedidos, dif_gmv, dif_cancelados, dif_pp
FROM analytics.d6_reconciliacao ORDER BY ord, etapa;
