"""D4: reexecutar D2 e D3 duas vezes e auditar o resultado do mesmo lote."""
import argparse
import csv
from getpass import getpass
from hashlib import sha256
from pathlib import Path
from uuid import uuid4

import psycopg

import carregar_raw_textual as raw
import converter_staging as staging


DDL = """
CREATE SCHEMA IF NOT EXISTS auditoria;
CREATE TABLE IF NOT EXISTS auditoria.d4_execucoes (
    execucao_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    teste_id uuid NOT NULL, rodada smallint NOT NULL CHECK (rodada IN (1,2)),
    lote text NOT NULL, regras_sha256 text NOT NULL, inicio timestamptz NOT NULL DEFAULT clock_timestamp(),
    fim timestamptz, status text NOT NULL, detalhe text,
    UNIQUE (teste_id, rodada)
);
CREATE TABLE IF NOT EXISTS auditoria.d4_arquivos (
    execucao_id bigint REFERENCES auditoria.d4_execucoes, nome_arquivo text,
    sha256 text NOT NULL, linhas_raw bigint NOT NULL, validos bigint NOT NULL, rejeitados bigint NOT NULL,
    ausentes bigint NOT NULL, extras bigint NOT NULL, duplicadas bigint NOT NULL,
    PRIMARY KEY (execucao_id, nome_arquivo)
);
CREATE TABLE IF NOT EXISTS auditoria.d4_diferencas (
    execucao_id bigint NOT NULL, nome_arquivo text NOT NULL, destino text NOT NULL,
    so_na_primeira bigint NOT NULL, so_na_segunda bigint NOT NULL, conteudo_alterado bigint NOT NULL,
    PRIMARY KEY (execucao_id, nome_arquivo, destino),
    FOREIGN KEY (execucao_id, nome_arquivo) REFERENCES auditoria.d4_arquivos
);
"""


def versao_regras():
    digest = sha256()
    for modulo in (raw, staging):
        digest.update(sha256(Path(modulo.__file__).read_bytes()).digest())
    return digest.hexdigest()


def destinos(nome, campos):
    for destino, tabela, colunas in [
        ("raw", f"raw_texto.{nome}", campos),
        ("validos", f"staging.d3_{nome}", campos + (list(staging.DERIVADOS) if nome == "orders" else [])),
        ("rejeitados", "staging.d3_rejeitados", ["chave_negocio", "erros"]),
    ]:
        # A primeira coluna de negócio é a chave em todos os destinos.
        yield destino, f"SELECT registro_csv, {', '.join(colunas)} FROM {tabela} WHERE arquivo_id = %s", colunas[0]


def comparar(con, antes, consulta, chave, arquivo_id):
    # Nomes SQL vêm exclusivamente de FONTES e dos três destinos definidos acima.
    # As PKs de D2/D3 garantem uma linha por posição em cada tabela.
    return con.execute(f"""
        WITH atual AS ({consulta})
        SELECT count(*) FILTER (WHERE b.registro_csv IS NULL),
               count(*) FILTER (WHERE a.registro_csv IS NULL),
               count(*) FILTER (WHERE a.registro_csv IS NOT NULL AND b.registro_csv IS NOT NULL
                                  AND ROW(a.*) IS DISTINCT FROM ROW(b.*))
        FROM pg_temp.{antes} a FULL JOIN atual b
          ON a.registro_csv = b.registro_csv AND a.{chave} = b.{chave}
    """, (arquivo_id,)).fetchone()


def rodar(con, lote, pasta, rodada):
    for nome in raw.FONTES:
        print(f"Conferindo {nome}.csv...", flush=True)
        raw.carregar(con, pasta, lote, nome)
    resumo = staging.processar(con, lote)
    manifesto = {nome: (arquivo_id, digest) for nome, arquivo_id, digest in con.execute(
        "SELECT nome_arquivo, arquivo_id, sha256 FROM raw_texto.arquivos WHERE lote = %s", (lote,)
    )}
    arquivos, diferencas = {}, []
    for arquivo, _, linhas_raw, validos, rejeitados, ausentes, extras, duplicadas in resumo:
        arquivo_id, digest = manifesto[arquivo]
        arquivos[arquivo] = (digest, linhas_raw, validos, rejeitados, ausentes, extras, duplicadas)
        nome = arquivo.removesuffix(".csv")
        for destino, consulta, chave in destinos(nome, raw.FONTES[nome].campos.split()):
            instantaneo = f"d4_antes_{nome}_{destino}"
            if rodada == 1:
                con.execute(f"CREATE TEMP TABLE {instantaneo} ON COMMIT PRESERVE ROWS AS " + consulta,
                            (arquivo_id,))
            else:
                delta = comparar(con, instantaneo, consulta, chave, arquivo_id)
                diferencas.append((arquivo, destino, *delta))
    return arquivos, diferencas


def finalizar(con, execucao, status, detalhe=None):
    con.execute("""UPDATE auditoria.d4_execucoes SET fim=clock_timestamp(), status=%s, detalhe=%s
                   WHERE execucao_id=%s""", (status, detalhe, execucao))


def testar(con, lote, pasta):
    teste = uuid4()
    regras = versao_regras()
    # O lock de sessão continua entre os dois commits e é liberado ao fechar a conexão.
    # Também serializa este teste com as cargas avulsas da D2/D3.
    con.execute("SELECT pg_advisory_lock(hashtext('delivery_dw.raw_texto'))")
    con.execute(DDL)
    con.execute("""UPDATE auditoria.d4_execucoes SET status='interrompida',
                          detalhe='Sessão anterior encerrada sem registrar o fim.'
                   WHERE status='em_execucao' AND lote=%s""", (lote,))
    inventario = dict(con.execute(
        "SELECT nome_arquivo, linhas_fonte FROM raw_texto.arquivos WHERE lote=%s", (lote,)
    ).fetchall())
    if inventario != {nome + ".csv": fonte.linhas for nome, fonte in raw.FONTES.items()}:
        raise ValueError("lote da D2 ausente, incompleto ou divergente do inventário")
    print(f"Teste {teste} | lote {lote}", flush=True)

    primeira = None
    for rodada in (1, 2):
        execucao, = con.execute("""INSERT INTO auditoria.d4_execucoes
             (teste_id, rodada, lote, regras_sha256, status) VALUES (%s,%s,%s,%s,'em_execucao')
             RETURNING execucao_id""", (teste, rodada, lote, regras)).fetchone()
        print(f"Rodada {rodada}/2 | execução {execucao}", flush=True)
        try:
            with con.transaction():
                with con.transaction() as dados:
                    arquivos, diferencas = rodar(con, lote, pasta, rodada)
                    divergiu = rodada == 2 and (
                        arquivos != primeira or any(any(linha[2:]) for linha in diferencas)
                    )
                    if divergiu:
                        # Reverte a segunda carga e mantém as medições para o histórico.
                        raise psycopg.Rollback(dados)
                with con.cursor() as cursor:
                    cursor.executemany("""INSERT INTO auditoria.d4_arquivos
                        (execucao_id,nome_arquivo,sha256,linhas_raw,validos,rejeitados,ausentes,extras,duplicadas)
                        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
                        [(execucao, nome, *valores) for nome, valores in arquivos.items()])
                    if diferencas:
                        cursor.executemany("""INSERT INTO auditoria.d4_diferencas
                            (execucao_id,nome_arquivo,destino,so_na_primeira,so_na_segunda,conteudo_alterado)
                            VALUES (%s,%s,%s,%s,%s,%s)""",
                            [(execucao, *linha) for linha in diferencas])
                finalizar(con, execucao, "divergente" if divergiu else "concluida")
        except (Exception, KeyboardInterrupt) as erro:
            if not con.closed:
                finalizar(con, execucao, "falhou", str(erro) or "Execução interrompida.")
            raise
        if divergiu:
            raise ValueError(f"teste {teste} com divergências; consulte a auditoria da execução {execucao}")
        if rodada == 1:
            primeira = arquivos
    return teste


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lote", default="sprint01-d2")
    parser.add_argument("--pasta", required=True, type=Path, help="Pasta com os sete CSVs utilizados na D2.")
    parser.add_argument("--conexao", default="dbname=delivery_dw")
    parser.add_argument("--pedir-senha", action="store_true")
    args = parser.parse_args()
    opcoes = {"password": getpass("Senha do PostgreSQL: ")} if args.pedir_senha else {}
    try:
        with psycopg.connect(args.conexao, autocommit=True, **opcoes) as con:
            teste = testar(con, args.lote, args.pasta)
    except (ValueError, csv.Error, OSError, psycopg.Error) as erro:
        parser.exit(1, f"D4 interrompida: {erro}\n")
    print(f"Idempotência confirmada | teste {teste} | 2 execuções | 7 arquivos | 21 comparações sem diferenças.")


if __name__ == "__main__":
    main()
