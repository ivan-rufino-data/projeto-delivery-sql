"""Sprint 01/D2: ingestão e reconciliação dos sete CSVs da versão auditada."""
import argparse
import csv
from collections import namedtuple
from contextlib import contextmanager
from getpass import getpass
from hashlib import sha256
from io import BytesIO, TextIOWrapper
from itertools import zip_longest
from pathlib import Path

import psycopg
from psycopg import sql

Fonte = namedtuple("Fonte", "linhas codificacao campos")
FONTES = {
    "orders": Fonte(368999, "utf-8-sig", """
        order_id store_id channel_id payment_order_id delivery_order_id order_status
        order_amount order_delivery_fee order_delivery_cost order_created_hour order_created_minute
        order_created_day order_created_month order_created_year order_moment_created
        order_moment_accepted order_moment_ready order_moment_collected order_moment_in_expedition
        order_moment_delivering order_moment_delivered order_moment_finished order_metric_collected_time
        order_metric_paused_time order_metric_production_time order_metric_walking_time
        order_metric_expediton_speed_time order_metric_transit_time order_metric_cycle_time"""),
    "deliveries": Fonte(378843, "utf-8-sig", "delivery_id delivery_order_id driver_id delivery_distance_meters delivery_status"),
    "payments": Fonte(400834, "utf-8-sig", "payment_id payment_order_id payment_amount payment_fee payment_method payment_status"),
    "stores": Fonte(951, "cp1252", "store_id hub_id store_name store_segment store_plan_price store_latitude store_longitude"),
    "hubs": Fonte(32, "cp1252", "hub_id hub_name hub_city hub_state hub_latitude hub_longitude"),
    "drivers": Fonte(4824, "utf-8-sig", "driver_id driver_modal driver_type"),
    "channels": Fonte(40, "utf-8-sig", "channel_id channel_name channel_type"),
}

DDL_ARQUIVOS = """
CREATE TABLE IF NOT EXISTS raw_texto.arquivos (
    arquivo_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    lote text NOT NULL,
    nome_arquivo text NOT NULL,
    sha256 text NOT NULL,
    codificacao text NOT NULL,
    carregado_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    linhas_fonte integer,
    ids_distintos integer,
    UNIQUE (lote, nome_arquivo)
)
"""

@contextmanager
def registros(conteudo, fonte):
    with TextIOWrapper(BytesIO(conteudo), encoding=fonte.codificacao, newline="") as texto:
        leitor = csv.reader(texto, strict=True)
        if next(leitor, None) != fonte.campos.split():
            raise ValueError("O cabeçalho do CSV difere do inventário desta sprint.")
        yield leitor


def reconciliar(conexao, tabela, colunas, arquivo_id, conteudo, fonte):
    # O registro lógico é a posição após o cabeçalho, mesmo com campos multilinha.
    consulta = sql.SQL("""
        SELECT registro_csv, {} FROM {} WHERE arquivo_id = %s ORDER BY registro_csv
    """).format(colunas, tabela)
    ids_fonte, ids_raw = set(), set()
    linhas_fonte = linhas_raw = diferentes = 0
    with registros(conteudo, fonte) as origem, conexao.cursor(name="conferir_csv") as destino:
        destino.execute(consulta, (arquivo_id,))
        for numero, (csv_row, raw_row) in enumerate(zip_longest(origem, destino), start=1):
            if csv_row is not None:
                linhas_fonte += 1
                ids_fonte.add(csv_row[0])
            if raw_row is not None:
                linhas_raw += 1
                ids_raw.add(raw_row[1])
            if raw_row is None or csv_row is None or raw_row[0] != numero or raw_row[1:] != tuple(csv_row):
                diferentes += 1
    ausentes = len(ids_fonte - ids_raw)
    extras = len(ids_raw - ids_fonte)
    if (linhas_fonte != fonte.linhas or linhas_raw != linhas_fonte or
        len(ids_fonte) != linhas_fonte or any(not chave.strip() for chave in ids_fonte) or
        ausentes or extras or diferentes):
        raise ValueError(f"Falha na reconciliação: esperado={fonte.linhas}, CSV={linhas_fonte}, "
                         f"RAW={linhas_raw}, IDs fonte={len(ids_fonte)}, ausentes={ausentes}, "
                         f"extras={extras}, registros diferentes={diferentes}.")
    return linhas_fonte, len(ids_raw)


def carregar(conexao, pasta, lote, nome):
    fonte = FONTES[nome]
    caminho = pasta / f"{nome}.csv"
    conteudo = caminho.read_bytes()
    digest = sha256(conteudo).hexdigest()
    campos = list(map(sql.Identifier, fonte.campos.split()))
    colunas = sql.SQL(", ").join(campos)
    tabela = sql.Identifier("raw_texto", nome)
    definicoes = sql.SQL(", ").join(sql.SQL("{} text NOT NULL").format(campo) for campo in campos)
    conexao.execute(sql.SQL("""
        CREATE TABLE IF NOT EXISTS {} (
            arquivo_id bigint NOT NULL REFERENCES raw_texto.arquivos(arquivo_id),
            registro_csv integer NOT NULL, {}, PRIMARY KEY (arquivo_id, registro_csv)
        )
    """).format(tabela, definicoes))
    anterior = conexao.execute("""
        SELECT arquivo_id, sha256 FROM raw_texto.arquivos WHERE lote = %s AND nome_arquivo = %s
    """, (lote, caminho.name)).fetchone()
    if anterior:
        arquivo_id, hash_anterior = anterior
        if digest != hash_anterior:
            raise ValueError(f"{caminho.name}: este lote já existe com outro SHA-256.")
    else:
        arquivo_id = conexao.execute("""
            INSERT INTO raw_texto.arquivos (lote, nome_arquivo, sha256, codificacao)
            VALUES (%s, %s, %s, %s) RETURNING arquivo_id
        """, (lote, caminho.name, digest, fonte.codificacao)).fetchone()[0]
        copiar = sql.SQL("COPY {} (arquivo_id, registro_csv, {}) FROM STDIN").format(tabela, colunas)
        with registros(conteudo, fonte) as origem, conexao.cursor() as cursor, cursor.copy(copiar) as carga:
            for numero, row in enumerate(origem, start=1):
                if len(row) != len(campos):
                    raise ValueError(f"{caminho.name}, registro {numero}: quantidade de campos incorreta.")
                carga.write_row((arquivo_id, numero, *row))

    linhas, ids = reconciliar(conexao, tabela, colunas, arquivo_id, conteudo, fonte)
    conexao.execute("""
        UPDATE raw_texto.arquivos SET linhas_fonte = %s, ids_distintos = %s WHERE arquivo_id = %s
    """, (linhas, ids, arquivo_id))
    return f"{caminho.name}: CSV={linhas} RAW={linhas} IDs={ids} ausentes=0 extras=0 registros_diferentes=0"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--arquivo", choices=[*FONTES, "todos"], default="orders")
    parser.add_argument("--lote", default="sprint01-d2")
    parser.add_argument("--pasta", type=Path, default=Path(__file__).resolve().parents[1] / "data" / "raw")
    parser.add_argument("--conexao", default="dbname=delivery_dw", help="Conexão libpq sem senha em texto.")
    parser.add_argument("--pedir-senha", action="store_true")
    args = parser.parse_args()
    if not args.lote.strip():
        parser.error("Informe um identificador de lote.")
    nomes = FONTES if args.arquivo == "todos" else [args.arquivo]
    opcoes = {"password": getpass("Senha do PostgreSQL: ")} if args.pedir_senha else {}
    resultados = []
    try:
        with psycopg.connect(args.conexao, **opcoes) as conexao:
            conexao.execute("SELECT pg_advisory_xact_lock(hashtext('delivery_dw.raw_texto'))")
            conexao.execute("CREATE SCHEMA IF NOT EXISTS raw_texto")
            conexao.execute(DDL_ARQUIVOS)
            for nome in nomes:
                print(f"Conferindo {nome}.csv...", flush=True)
                resultados.append(carregar(conexao, args.pasta, args.lote, nome))
    except (OSError, ValueError, csv.Error, psycopg.Error) as erro:
        parser.exit(1, f"Carga interrompida: {erro}\n")
    print(f"Lote {args.lote} confirmado.")
    print("\n".join(resultados))


if __name__ == "__main__":
    main()
