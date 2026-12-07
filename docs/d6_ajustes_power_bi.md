# D6 · Como fazer o painel responder ao período selecionado

Faça as alterações em uma cópia do PBIX. As medidas da D6 já foram conferidas no modelo nos dois períodos. A consulta DAX não precisa ser executada novamente para trocar os campos dos gráficos.

## 1. Comece pelo filtro de data e pela linha do GMV

1. Selecione a segmentação de período. Use a coluna simples `order_date` da tabela `analytics vw_order_360`.
2. Selecione a linha do GMV. Substitua o eixo X pela mesma coluna sem hierarquia. No eixo Y, use a medida `[D6 GMV]`. Deixe os limites do eixo de data automáticos.
3. Selecione a segmentação de período, entre em **Formato → Editar interações** e confira se o ícone de filtro está ativo no gráfico e nos cartões. Saia do modo de edição. Repita a verificação para os outros visuais.
4. Selecione 01/01 a 31/01/2021. A linha deve conter apenas pontos de janeiro. Selecione 01/01 a 30/04/2021 e verifique se os meses seguintes retornam.

O PBIX do repositório usa a diária no gráfico temporal e resumos separados nos demais gráficos. Na cópia local, confira a origem dos campos no painel de construção de cada visual. A opção Editar interações sozinha não cria um relacionamento entre tabelas.

## 2. Configuração recomendada para a página

Use os campos da tabela `analytics vw_order_360` nesta página. Mantenha as demais consultas para conferência. As segmentações de estado e canal podem usar `hub_state` e `channel_name` da 360.

| Título sugerido | Eixo ou categoria | Valor |
|---|---|---|
| GMV diário | order_date | [D6 GMV] |
| GMV por estado | hub_state | [D6 GMV] |
| Ticket médio por canal | channel_name | [D6 Ticket médio] |
| Tempo médio de ciclo por estado (min) | hub_state | [D6 Ciclo médio (min)] |
| Taxa de cancelamento por faixa de ciclo | D6 Faixa de ciclo | [D6 Taxa de cancelamento] |

Para o ciclo, a média deve considerar os valores por pedido no período. Para o gráfico de cancelamento, o denominador será o total de pedidos da faixa selecionada. Os registros sem ciclo ficam fora apenas desse gráfico. A distribuição das faixas não permite concluir que a duração causou o cancelamento.

## 3. Criar os campos complementares

Na tabela `analytics vw_order_360`, escolha **Nova medida** e cole apenas este bloco.

```dax
D6 Ciclo médio (min) =
AVERAGE ( 'analytics vw_order_360'[cycle_time] )
```

Na mesma tabela, escolha **Nova coluna** para a faixa. Os prefixos mantêm a ordem dos intervalos quando o visual está classificado pela categoria em ordem crescente.

```dax
D6 Faixa de ciclo =
VAR Minutos = 'analytics vw_order_360'[cycle_time]
RETURN
    SWITCH (
        TRUE (),
        ISBLANK ( Minutos ), BLANK (),
        Minutos < 60,  "1 · < 60 min",
        Minutos < 90,  "2 · 60 a < 90 min",
        Minutos < 120, "3 · 90 a < 120 min",
        Minutos < 150, "4 · 120 a < 150 min",
        Minutos < 180, "5 · 150 a < 180 min",
        "6 · 180 min ou mais"
    )
```

Se o editor usar separadores locais, troque as vírgulas entre argumentos por ponto e vírgula. No filtro **deste visual** da taxa por faixa, exclua o valor em branco. Mantenha a taxa em formato percentual, sem multiplicação adicional por 100. Essas duas expressões complementares precisam ser verificadas no PBIX local.

## 4. Conferir antes de capturar

Deixe estado, canal e status sem restrições. Exiba a quantidade de cancelados com `[D6 Cancelados]` em um cartão ou tabela auxiliar. A tabela pode mostrar todos os valores sem abreviações enquanto os cartões permanecem compactos.

| Período | Pedidos | GMV bruto | Cancelados | Taxa | Ticket médio |
|---|---:|---:|---:|---:|---:|
| 01/01 a 30/04/2021 | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | R$ 105,15 |
| 01/01 a 31/01/2021 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | R$ 91,13 |

Em janeiro, nenhuma barra de GMV por estado pode superar o total de R$ 6.837.517,26 deste lote. Para conferir, use uma tabela temporária com `hub_state` e `[D6 GMV]` sem excluir estados em branco. O total deve coincidir com o cartão.

Antes de cada captura, clique em uma área vazia e retire o cursor dos gráficos. Registre a data e a hora da atualização do modelo separadamente. Use títulos que descrevam a métrica e o recorte. Uma conclusão fixa sobre o estado líder pode deixar de ser verdadeira quando os filtros mudam.

[Orientação da Microsoft sobre interações entre visuais](https://learn.microsoft.com/pt-br/power-bi/create-reports/service-reports-visual-interactions)
