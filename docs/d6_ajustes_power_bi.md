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

Na mesma tabela, escolha **Nova coluna** para criar a ordem dos intervalos a partir do tempo de ciclo.

```dax
D6 Ordem da faixa =
VAR Minutos = 'analytics vw_order_360'[cycle_time]
RETURN
    SWITCH (
        TRUE (),
        ISBLANK ( Minutos ), BLANK (),
        Minutos < 60,  1,
        Minutos < 90,  2,
        Minutos < 120, 3,
        Minutos < 150, 4,
        Minutos < 180, 5,
        6
    )
```

Edite a coluna calculada `D6 Faixa de ciclo` que já está no eixo X. Caso esteja montando o gráfico pela primeira vez, crie essa coluna. A fórmula usa a ordem acima para exibir o rótulo de cada faixa.

```dax
D6 Faixa de ciclo =
SWITCH (
    'analytics vw_order_360'[D6 Ordem da faixa],
    1, "<60",
    2, "60–<90",
    3, "90–<120",
    4, "120–<150",
    5, "150–<180",
    6, "≥180",
    BLANK ()
)
```

Em 09/12/2026, Ivan confirmou a seguinte configuração de ordenação no painel:

1. Mantenha `D6 Faixa de ciclo` no eixo X e `[D6 Taxa de cancelamento]` no eixo Y.
2. Adicione `D6 Ordem da faixa` a **Dicas de ferramenta** e escolha a agregação **Mínimo**.
3. Nos três pontos do gráfico, escolha **Classificar eixo → Mínimo de D6 Ordem da faixa → Crescente**.

Cada pedido dentro de uma faixa tem a mesma chave de ordem. O mínimo recupera essa chave de 1 a 6 para ordenar as barras. O eixo exibe apenas os intervalos, de `<60` a `≥180`, com **Tempo de ciclo (min)** no título.

Se o editor usar separadores locais, troque as vírgulas entre argumentos por ponto e vírgula. No filtro **deste visual** da taxa por faixa, exclua o valor em branco. Mantenha a taxa em formato percentual e confira a sequência das seis faixas no PBIX local.

## 4. Conferir antes de capturar

Deixe estado, canal e status sem restrições. Exiba a quantidade de cancelados com `[D6 Cancelados]` em um cartão ou tabela auxiliar. A tabela pode mostrar todos os valores sem abreviações enquanto os cartões permanecem compactos.

| Período | Pedidos | GMV bruto | Cancelados | Taxa | Ticket médio |
|---|---:|---:|---:|---:|---:|
| 01/01 a 30/04/2021 | 368.999 | R$ 38.800.730,73 | 16.979 | 4,60% | R$ 105,15 |
| 01/01 a 31/01/2021 | 75.027 | R$ 6.837.517,26 | 3.254 | 4,34% | R$ 91,13 |

Em janeiro, nenhuma barra de GMV por estado pode superar o total de R$ 6.837.517,26 deste lote. Para conferir, use uma tabela temporária com `hub_state` e `[D6 GMV]` sem excluir estados em branco. O total deve coincidir com o cartão.

Antes de cada captura, clique em uma área vazia e retire o cursor dos gráficos. Registre a data e a hora da atualização do modelo separadamente. Use títulos que descrevam a métrica e o recorte. Uma conclusão fixa sobre o estado líder pode deixar de ser verdadeira quando os filtros mudam.

[Orientação da Microsoft sobre interações entre visuais](https://learn.microsoft.com/pt-br/power-bi/create-reports/service-reports-visual-interactions)
