-- D5 · Issue #7 · Após a carga, execute um bloco por vez no Query Tool.
-- 1. Cobertura de IDs nos dois sentidos e unicidade.
SELECT fonte, validos, rejeitados, linhas_fato, ids_fato,
       ausentes, extras, duplicadas, rejeitados_na_fato
FROM dw.d5_reconciliacao;

-- 2. Integridade da data, das dimensões e dos demais campos do pedido.
SELECT dias, inicio, fim, datas_incorretas, erros_dim_data,
       erros_loja, erros_canal, outros_campos_divergentes
FROM dw.d5_reconciliacao;

-- 3. A data do evento prevalece sobre os componentes separados.
SELECT order_id, classe, data_componentes, calendario_divergente, evento,
       data_staging, data_dw, confere
FROM dw.d5_controles ORDER BY order_id;
