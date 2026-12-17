"""D3: converter o lote da RAW textual e reconciliar a staging no PostgreSQL."""
import argparse
import re
from datetime import date, datetime
from decimal import Decimal
from getpass import getpass

import psycopg
from psycopg.types.json import Jsonb

from carregar_raw_textual import FONTES

# Os nomes interpolados no SQL vêm exclusivamente do inventário versionado.
# O identificador do lote e os IDs dos arquivos são parâmetros de dados.
DINHEIRO = {"order_amount", "order_delivery_fee", "order_delivery_cost",
            "payment_amount", "payment_fee", "store_plan_price"}
NUMERICOS = {"delivery_distance_meters", "store_latitude", "store_longitude",
             "hub_latitude", "hub_longitude"}
LIMITES = {"order_created_hour": (0, 23), "order_created_minute": (0, 59),
           "order_created_day": (1, 31), "order_created_month": (1, 12),
           "order_created_year": (1, 9999)}
OBRIGATORIOS = {
    "orders": {"store_id", "channel_id", "order_status", "order_amount",
               "order_moment_created", "order_created_year", "order_created_month", "order_created_day"},
    "payments": {"payment_order_id", "payment_amount"},
    "deliveries": {"delivery_order_id"},
}
FORMATO_DATA = re.compile(r"([0-9]{1,2})/([0-9]{1,2})/([0-9]{4}) ([0-9]{1,2}):([0-9]{2}):([0-9]{2}) (AM|PM)")
FORMATO_DECIMAL = re.compile(r"[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)")
FORMATO_INTEIRO = re.compile(r"[+-]?[0-9]+")
DERIVADOS = {"data_componentes": "date", "order_date": "date", "calendario_divergente": "boolean"}


def evento(texto):
    partes = FORMATO_DATA.fullmatch(texto)
    if not partes:
        raise ValueError("formato esperado M/D/YYYY h:mm:ss AM/PM")
    mes, dia, ano, hora, minuto, segundo = map(int, partes.groups()[:6])
    if not 1 <= hora <= 12:
        raise ValueError("hora fora do intervalo 1 a 12")
    hora = hora % 12 + (12 if partes[7] == "PM" else 0)
    try:
        return datetime(ano, mes, dia, hora, minuto, segundo)
    except ValueError:
        raise ValueError("data ou horário impossível") from None


def numero(texto):
    if not FORMATO_DECIMAL.fullmatch(texto):
        raise ValueError("decimal inválido, esperado ponto decimal")
    valor = Decimal(texto)
    if valor.adjusted() >= 131072 or valor.as_tuple().exponent < -16383:
        raise ValueError("valor fora da capacidade de numeric")
    return valor


def dinheiro(texto):
    valor = numero(texto)
    if valor.copy_abs() >= 10 ** 12 or valor != valor.quantize(Decimal("0.01")):
        raise ValueError("valor fora de numeric(14,2) ou com fração de centavo")
    return valor


def inteiro(texto):
    if not FORMATO_INTEIRO.fullmatch(texto) or len(texto.lstrip("+-").lstrip("0")) > 4:
        raise ValueError("inteiro de calendário inválido")
    digitos = texto.lstrip("+-").lstrip("0") or "0"
    return int(digitos) * (-1 if texto.startswith("-") else 1)


def tipo(campo):
    if campo in DINHEIRO:
        return "numeric(14,2)", dinheiro
    if campo in NUMERICOS or campo.startswith("order_metric_"):
        return "numeric", numero
    if campo in LIMITES:
        return "integer", inteiro
    if campo.startswith("order_moment_"):
        return "timestamp without time zone", evento
    return "text", None


def converter(valores, regras, pedido):
    dados, erros = {}, []
    for original, (campo, funcao, obrigatorio) in zip(valores, regras, strict=True):
        texto = original.strip()
        dados[campo] = None
        try:
            if not texto:
                if obrigatorio:
                    raise ValueError("campo obrigatório vazio")
                continue
            valor = funcao(texto) if funcao else original
            if campo in LIMITES:
                minimo, maximo = LIMITES[campo]
                if not minimo <= valor <= maximo:
                    raise ValueError(f"fora do intervalo {minimo} a {maximo}")
            dados[campo] = valor
        except ValueError as erro:
            erros.append({"campo": campo, "valor": original, "motivo": str(erro)})
    if pedido:
        partes = [dados[c] for c in ("order_created_year", "order_created_month", "order_created_day")]
        if None not in partes:
            try:
                dados["data_componentes"] = date(*partes)
            except ValueError:
                originais = {campo: original for original, (campo, _, _) in zip(valores, regras)
                             if campo in {"order_created_year", "order_created_month", "order_created_day"}}
                erros.append({"campo": "data_componentes", "valor": originais, "motivo": "data impossível"})
        if not erros:
            dados["order_date"] = dados["order_moment_created"].date()
            dados["calendario_divergente"] = dados["order_date"] != dados["data_componentes"]
    return dados, erros


def preparar(con, campos_por_tabela):
    con.execute("CREATE SCHEMA IF NOT EXISTS staging")
    origem = "arquivo_id bigint NOT NULL REFERENCES raw_texto.arquivos, registro_csv integer NOT NULL"
    pk = "PRIMARY KEY (arquivo_id, registro_csv)"
    con.execute(f"""CREATE TABLE IF NOT EXISTS staging.d3_rejeitados (
        {origem}, chave_negocio text NOT NULL, erros jsonb NOT NULL CHECK (jsonb_array_length(erros) > 0), {pk}
    )""")
    fluxos = []
    for nome, campos in campos_por_tabela.items():
        chave = campos[0]
        obrigatorios = OBRIGATORIOS.get(nome, set()) | {chave}
        colunas = [f"{campo} {tipo(campo)[0]}" + (" NOT NULL" if campo in obrigatorios else "")
                   for campo in campos]
        if nome == "orders":
            colunas.extend(f"{campo} {tipo_sql} NOT NULL" for campo, tipo_sql in DERIVADOS.items())
        con.execute(f"""CREATE TABLE IF NOT EXISTS staging.d3_{nome} (
            {origem}, {', '.join(colunas)}, {pk}, UNIQUE (arquivo_id, {chave})
        )""")
        for tabela, classe in [(f"raw_texto.{nome}", "raw"), (f"staging.d3_{nome}", "valido")]:
            fluxos.append(f"SELECT arquivo_id, registro_csv, {chave} AS chave, '{classe}' AS classe FROM {tabela}")
    fluxos.append("SELECT arquivo_id, registro_csv, chave_negocio, 'rejeitado' FROM staging.d3_rejeitados")
    con.execute(f"""CREATE OR REPLACE VIEW staging.d3_reconciliacao AS
        WITH fluxo AS ({' UNION ALL '.join(fluxos)}),
        por_linha AS (
            SELECT arquivo_id, registro_csv, chave,
                   count(*) FILTER (WHERE classe = 'raw') AS r,
                   count(*) FILTER (WHERE classe = 'valido') AS v,
                   count(*) FILTER (WHERE classe = 'rejeitado') AS j
            FROM fluxo GROUP BY arquivo_id, registro_csv, chave
        )
        SELECT a.lote, a.nome_arquivo, a.linhas_fonte,
               coalesce(sum(r), 0)::bigint AS linhas_raw,
               coalesce(sum(v), 0)::bigint AS validos,
               coalesce(sum(j), 0)::bigint AS rejeitados,
               count(*) FILTER (WHERE r > 0 AND v+j = 0) AS ausentes,
               count(*) FILTER (WHERE r = 0 AND v+j > 0) AS extras,
               count(*) FILTER (WHERE v+j > 1) AS classificacoes_duplicadas
        FROM raw_texto.arquivos a LEFT JOIN por_linha p USING (arquivo_id)
        GROUP BY a.arquivo_id""")


def gravar(con, tabela, campos, linhas):
    if linhas:
        with con.cursor() as cur, cur.copy(f"COPY staging.d3_{tabela} ({', '.join(campos)}) FROM STDIN") as copia:
            for linha in linhas:
                copia.write_row(linha)


def classificar(con, arquivo_id, nome, campos):
    # A substituição atinge somente este arquivo do lote, na transação completa da D3.
    for tabela in (nome, "rejeitados"):
        con.execute(f"DELETE FROM staging.d3_{tabela} WHERE arquivo_id = %s", (arquivo_id,))
    obrigatorios = OBRIGATORIOS.get(nome, set()) | {campos[0]}
    regras = [(campo, tipo(campo)[1], campo in obrigatorios) for campo in campos]
    campos_validos = [*campos, *DERIVADOS] if nome == "orders" else campos
    destino = ["arquivo_id", "registro_csv", *campos_validos]
    with con.cursor(name="ler_raw_d3") as origem:
        origem.execute(f"""SELECT registro_csv, {', '.join(campos)}
                           FROM raw_texto.{nome} WHERE arquivo_id = %s ORDER BY registro_csv""", (arquivo_id,))
        while bloco := origem.fetchmany(5000):
            validos, rejeitados = [], []
            for posicao, *valores in bloco:
                dados, erros = converter(valores, regras, nome == "orders")
                if erros:
                    rejeitados.append((arquivo_id, posicao, valores[0], Jsonb(erros)))
                else:
                    validos.append((arquivo_id, posicao, *(dados[campo] for campo in campos_validos)))
            gravar(con, nome, destino, validos)
            gravar(con, "rejeitados", ["arquivo_id", "registro_csv", "chave_negocio", "erros"], rejeitados)


def processar(con, lote):
    # Mesma trava usada na D2. Nenhuma leitura vê uma carga parcial deste fluxo.
    con.execute("SELECT pg_advisory_xact_lock(hashtext('delivery_dw.raw_texto'))")
    arquivos = con.execute("""SELECT nome_arquivo, arquivo_id, linhas_fonte, ids_distintos
                              FROM raw_texto.arquivos WHERE lote = %s""", (lote,)).fetchall()
    inventario = {f"{nome}.csv": fonte.linhas for nome, fonte in FONTES.items()}
    if {nome: linhas for nome, _, linhas, _ in arquivos} != inventario or any(
        linhas != ids for _, _, linhas, ids in arquivos
    ):
        raise ValueError("lote incompleto ou divergente do inventário reconciliado da D2")
    campos = {nome: fonte.campos.split() for nome, fonte in FONTES.items()}
    preparar(con, campos)
    for arquivo, arquivo_id, _, _ in sorted(arquivos):
        nome = arquivo.removesuffix(".csv")
        print(f"Convertendo {arquivo}...", flush=True)
        classificar(con, arquivo_id, nome, campos[nome])
    resumo = con.execute("""SELECT nome_arquivo, linhas_fonte, linhas_raw, validos, rejeitados,
                                   ausentes, extras, classificacoes_duplicadas
                            FROM staging.d3_reconciliacao WHERE lote = %s ORDER BY nome_arquivo""",
                         (lote,)).fetchall()
    for nome, fonte, raw, validos, rejeitados, ausentes, extras, duplicadas in resumo:
        if fonte != raw or raw != validos + rejeitados or any((ausentes, extras, duplicadas)):
            raise ValueError(f"falha de cobertura em {nome}: fonte={fonte}, RAW={raw}, válidos={validos}, "
                             f"rejeitados={rejeitados}, ausentes={ausentes}, extras={extras}, duplicadas={duplicadas}")
    return resumo


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lote", default="sprint01-d2")
    parser.add_argument("--conexao", default="dbname=delivery_dw")
    parser.add_argument("--pedir-senha", action="store_true")
    args = parser.parse_args()
    opcoes = {"password": getpass("Senha do PostgreSQL: ")} if args.pedir_senha else {}
    try:
        with psycopg.connect(args.conexao, **opcoes) as con:
            resumo = processar(con, args.lote)
    except (ValueError, psycopg.Error) as erro:
        parser.exit(1, f"Staging interrompida: {erro}\n")
    print(f"Lote {args.lote} reconciliado.")
    for nome, _, raw, validos, rejeitados, ausentes, extras, duplicadas in resumo:
        print(f"{nome}: RAW={raw} válidos={validos} rejeitados={rejeitados} "
              f"ausentes={ausentes} extras={extras} duplicadas={duplicadas}")


if __name__ == "__main__":
    main()
