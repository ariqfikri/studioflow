from datetime import timedelta

from airflow.sdk import DAG
from airflow.providers.standard.operators.bash import BashOperator

PROJECT = "./ingestion"
DBT = "./dbt"

with DAG(
    dag_id="studioflow_monthly",
    schedule="@monthly",
    catchup=False,
    max_active_runs=1,   # loader memakai TRUNCATE, jangan ada dua run bersamaan
    default_args={"retries": 2, "retry_delay": timedelta(minutes=2)},
    tags=["studioflow"],
) as dag:

    load_raw = BashOperator(
        task_id="load_raw",
        bash_command=(
            "echo interval: {{ data_interval_start }} sampai {{ data_interval_end }} && "
            f"cd {PROJECT} && python -m ingestion.load_raw"
        ),
        execution_timeout=timedelta(minutes=10),
    )

    dbt_deps = BashOperator(
        task_id="dbt_deps",
        bash_command=f"cd {PROJECT}/dbt && {DBT} deps --profiles-dir .",
        execution_timeout=timedelta(minutes=5),
    )

    dbt_build = BashOperator(
        task_id="dbt_build",
        bash_command=f"cd {PROJECT}/dbt && {DBT} build --exclude tag:gate --profiles-dir .",
        execution_timeout=timedelta(minutes=15),
    )

    reconciliation_gate = BashOperator(
        task_id="reconciliation_gate",
        bash_command=f"cd {PROJECT}/dbt && {DBT} test --select tag:gate --profiles-dir .",
        execution_timeout=timedelta(minutes=5),
        retries=0,   # selisih angka bukan gangguan sementara; mengulang tidak akan memperbaikinya
    )

    load_raw >> dbt_deps >> dbt_build >> reconciliation_gate