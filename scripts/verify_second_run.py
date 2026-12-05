import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from common.db import transaction  # noqa: E402

TABLES = [
    "fct_revenue_events",
    "mart_monthly_revenue",
    "mart_capacity_unified",
    "dq_revenue_issues",
    "dq_capacity_issues",
]
VOLATILE_COLUMNS = {"detected_at"}  # waktu deteksi memang berubah tiap run


def run(cmd, cwd):
    print("$", " ".join(str(c) for c in cmd), flush=True)
    if subprocess.run(cmd, cwd=cwd).returncode != 0:
        sys.exit("perintah gagal, berhenti")


def run_pipeline():
    run([sys.executable, "-m", "ingestion.load_raw"], ROOT)
    dbt = shutil.which("dbt")
    if dbt is None:
        sys.exit("perintah dbt tidak ditemukan; aktifkan .venv terlebih dahulu")
    run([dbt, "build", "--profiles-dir", "."], ROOT / "dbt")


def fingerprints():
    result = {}
    with transaction() as cur:
        cur.execute("set local timezone = 'UTC'")  # hash tidak boleh bergantung pada zona sesi
        for table in TABLES:
            cur.execute(
                "select column_name from information_schema.columns "
                "where table_schema = 'analytics' and table_name = %s "
                "order by ordinal_position",
                (table,),
            )
            cols = [r[0] for r in cur.fetchall() if r[0] not in VOLATILE_COLUMNS]
            if not cols:
                sys.exit(f"analytics.{table} tidak ditemukan")
            col_list = ", ".join(f'"{c}"' for c in cols)
            cur.execute(
                "select count(*), "
                "md5(coalesce(string_agg(x::text, chr(10) order by x::text), '')) "
                f'from (select {col_list} from analytics."{table}") as x'
            )
            result[table] = cur.fetchone()
    return result


def show(title, fp):
    print(f"\n{title}")
    for table, (n, h) in fp.items():
        print(f"  {table:24} {n:>5} baris  {h}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fingerprint-only", action="store_true")
    args = ap.parse_args()

    if args.fingerprint_only:
        show("Sidik jari saat ini", fingerprints())
        return 0

    run_pipeline()
    first = fingerprints()
    show("Setelah run 1", first)

    run_pipeline()
    second = fingerprints()
    show("Setelah run 2", second)

    diffs = [t for t in TABLES if first[t] != second[t]]
    print()
    if diffs:
        print("GAGAL: isi berubah pada", ", ".join(diffs))
        return 1
    print("LULUS: kelima tabel identik setelah run kedua (detected_at dikecualikan)")
    return 0


if __name__ == "__main__":
    sys.exit(main())