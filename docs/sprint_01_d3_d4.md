# Sprint 01 · Planejamento da D3 e D4

**Projeto** Delivery DW - Sprint 01

**Estado inicial das duas atividades** Todo

**Ponto de partida** a [D2](sprint_01_d2.md) reconciliou o lote `sprint01-d2` com os sete CSVs, 1.154.523 registros no total e 368.999 pedidos.

## Sprint 01 · D3 · Converter tipos e reconciliar válidos e rejeitados na staging

**Data planejada** 04/12/2026. **Dependência** D2 (issue #4).

**Objetivo.** Dar um destino verificável a cada registro do lote e definir qual data de criação alimentará as análises de pedidos.

- [ ] Definir as conversões por arquivo e coluna. Distinguir campos opcionais vazios de valores preenchidos que falharam na conversão.
- [ ] Converter os oito eventos de pedidos com mês/dia/ano e relógio de 12 horas com AM/PM. Conferir que o texto `1/2/2021 12:00:05 AM` do pedido `68553373` resulta em `2021-01-02 00:00:05`, inclusive se o `DateStyle` da sessão mudar.
- [ ] Classificar cada linha como válida ou rejeitada. Preservar o vínculo com o arquivo, o lote e a posição no CSV. Para cada rejeição, guardar o motivo e o valor de origem que permite investigá-la.
- [ ] Comparar a data do evento de criação com o calendário informado pela fonte. Para `73891911` (27/01 versus 26/01) e `87132912` (31/03 versus 30/03), registrar os dois valores, a regra adotada e o efeito na data analítica.

**Aceite.** Por arquivo, válidos + rejeitados = linhas da RAW. Cada linha de origem aparece exatamente uma vez na classificação, sem linhas ausentes ou extras. O lote totaliza 1.154.523 linhas classificadas, incluindo 368.999 de pedidos. Toda rejeição tem motivo. A decisão sobre as duas exceções de calendário está documentada.

**Evidências para anexar.** Consulta de reconciliação por arquivo com totais e diferenças de identidade, saída dos três pedidos de controle e resumo dos motivos de rejeição com as respectivas contagens.

## Sprint 01 · D4 · Reprocessar o lote e comprovar a idempotência

**Data planejada** 05/12/2026. **Dependência** classificação e regras da D3.

**Objetivo.** Demonstrar que executar duas vezes o processamento dos mesmos sete arquivos preserva os registros e os valores resultantes e permite identificar cada tentativa.

- [ ] Registrar duas execuções identificadas do lote `sprint01-d2` com os mesmos sete arquivos, hashes e regras da D3. Guardar o identificador de execução, início, fim, status e contagens por arquivo.
- [ ] Preservar o resultado da primeira execução para comparação. Repetir a carga da RAW textual e a classificação da staging pelo mesmo procedimento.
- [ ] Comparar as execuções nos dois sentidos por arquivo e linha de origem. Conferir multiplicidade, IDs, valores de negócio e, quando houver rejeição, o motivo. Excluir da comparação os metadados que identificam a própria execução.

**Aceite.** Duas execuções concluídas e rastreáveis para o mesmo lote. Os totais por arquivo, inclusive válidos e rejeitados, coincidem. As diferenças de identidade e conteúdo são zero nos dois sentidos. Nenhuma linha de origem aparece mais de uma vez em seu destino.

**Evidências para anexar.** Histórico das duas execuções, resultado antes/depois por arquivo e saída da consulta que verifica diferenças e duplicações.
