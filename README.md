## Getting Started

### Prerequisites

Make sure you have installed:

- [Docker Desktop](https://www.docker.com/products/docker-desktop/)
- [Git](https://git-scm.com/)

### 1. Clone Repository

```bash
git clone https://github.com/ariqfikri/studioflow.git
cd repository
```

### 2. Start Core Services

Start the core infrastructure services:

```bash
docker compose up -d
```

### 3. Start Airflow Services

Start Airflow using the `airflow` profile:

```bash
docker compose --profile airflow up -d
```

### 4. Verify Running Containers

Check the status of all containers:

```bash
docker compose ps
```

### 5. Access Airflow

Once all services are running, access the Airflow web interface:

- **URL:** http://localhost:8080

## Default Credentials

The following credentials are configured for local development.

### Airflow Web UI

| Field | Value |
|---|---|
| URL | http://localhost:8080 |
| Username | `airflow` |
| Password | `airflow` |

### PostgreSQL Database

| Field | Value |
|---|---|
| Host | `localhost` |
| Port | `5432` |
| Database | `studioflow` |
| Username | `studioflow` |
| Password | `studioflow` |

**Note:** These credentials are intended for local development and portfolio demonstration only. Do not use them in production environments.


