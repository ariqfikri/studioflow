FROM python:3.11-slim

COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    PATH="/opt/venv/bin:$PATH"

WORKDIR /app

# dependensi lebih dulu, supaya lapisan ini ter-cache selama uv.lock tidak berubah
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY ingestion ./ingestion
COPY common ./common
COPY dbt ./dbt

CMD ["python", "-m", "ingestion.load_raw"]