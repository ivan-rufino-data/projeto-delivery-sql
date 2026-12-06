-- Entrada para psql. O pacote do pgAdmin traz estes arquivos em um único SQL.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '15s';
\ir 02_dimensions.sql
\ir 03_facts.sql
\ir d5_validar.sql
COMMIT;
SELECT 'D5 concluída. Execute os três blocos da auditoria.' AS resultado;
