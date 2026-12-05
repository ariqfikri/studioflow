import csv
from pathlib import Path
from psycopg2.extras import execute_values
from common.db import transaction

ROOT_DIR = Path(__file__).resolve().parent.parent
SQL_DIR = ROOT_DIR / "ingestion"
SEEDS_DIR = ROOT_DIR / "seeds"

def list_csv_files(seeds_dir):
    return sorted(seeds_dir.glob("*.csv"))


def read_header(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        reader = csv.reader(f)
        return next(reader)


for path in list_csv_files(SEEDS_DIR):
    header = read_header(path)

def read_rows(path):
    rows = []
    with open(path, newline="", encoding="utf-8-sig") as f:
        reader = csv.reader(f)
        header = next(reader)
        for row in reader:
            rows.append((reader.line_num, row))
    return header, rows


for path in list_csv_files(SEEDS_DIR):
    header, rows = read_rows(path)
    print(f"{path.name}: {len(rows)} rows")

def split_rows(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        lines = f.readlines()        

    reader = csv.reader(lines)        
    header = next(reader)

    valid, rejected = [], []
    for row in reader:
        line_no = reader.line_num
        if len(row) == len(header):
            valid.append((line_no, row))
        else:
            rejected.append({
                "line_no": line_no,
                "expected": len(header),
                "actual": len(row),
                "raw_line": lines[line_no - 1].rstrip("\r\n"),
            })
    return header, valid, rejected


for path in list_csv_files(SEEDS_DIR):
    header, valid, rejected = split_rows(path)
    print(f"{path.name}: {len(valid)} valid, {len(rejected)} rejected")
    for r in rejected:
        print(f"  baris {r['line_no']}: kolom {r['actual']} dari {r['expected']}")
        print(f"  teks mentah: {r['raw_line']}")

def load_all(seeds_dir):
    results = {}
    for path in list_csv_files(seeds_dir):
        header, valid, rejected = split_rows(path)

        _, all_rows = read_rows(path)
        assert len(valid) + len(rejected) == len(all_rows), (
            f"{path.name}: ada baris yang hilang"
        )

        results[path.stem] = {
            "file": path.name,
            "header": header,
            "valid": valid,
            "rejected": rejected,
        }
    return results


def print_summary(results):
    print(f"{'file':30} {'read':>7} {'valid':>7} {'rejected':>8}")
    for table, r in results.items():
        total = len(r["valid"]) + len(r["rejected"])
        print(f"{r['file']:30} {total:>7} {len(r['valid']):>7} {len(r['rejected']):>8}")

def run_sql_files(cur):
    files = sorted(SQL_DIR.glob("*.sql"))
    if not files:
        raise FileNotFoundError(f"tidak ada file .sql di {SQL_DIR}")
    for path in files:
        cur.execute(path.read_text(encoding="utf-8"))
        print(f"sql processed: {path.name}")

def insert_valid_rows(cur, results):
    for table, r in results.items():
        cur.execute(f"truncate raw.{table}")   
        if not r["valid"]:
            continue
        cols = ", ".join(f'"{c}"' for c in r["header"])
        data = [(r["file"], line_no, *row) for line_no, row in r["valid"]]
        execute_values(
            cur,
            f"insert into raw.{table} (source_file, source_line_number, {cols}) values %s",
            data,
            page_size=1000,
        )


def insert_rejected_rows(cur, results):
    cur.execute("truncate raw.rejected_rows")
    data = [
        (r["file"], x["line_no"], "field_count_mismatch",
         x["expected"], x["actual"], x["raw_line"])
        for r in results.values()
        for x in r["rejected"]
    ]
    if data:
        execute_values(
            cur,
            "insert into raw.rejected_rows (source_file, source_line_number, "
            "reason_code, expected_fields, actual_fields, raw_line) values %s",
            data,
        )


def verify_counts(cur, results):
    for table, r in results.items():
        cur.execute(f"select count(*) from raw.{table}")
        in_db = cur.fetchone()[0]
        if in_db != len(r["valid"]):
            raise RuntimeError(f"{table}: {len(r['valid'])} baris dikirim, {in_db} tersimpan")


if __name__ == "__main__":
    results = load_all(SEEDS_DIR)
    print_summary(results)
    with transaction() as cur:
        run_sql_files(cur)
        insert_valid_rows(cur, results)
        insert_rejected_rows(cur, results)
        verify_counts(cur, results)
        print("sql files processed")