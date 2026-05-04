# Satvix — PHR stack (Docker)

This repository contains the **Personal Health Record (PHR)** backend (Django), frontend (React / Create React App), and a **Docker Compose** setup that runs **PostGIS**, the API, and a production-style **nginx** frontend in one stack.

## What runs in Docker

| Service    | Image / build        | Purpose |
|-----------|----------------------|---------|
| **db**    | `postgis/postgis:15-3.4` | PostgreSQL with PostGIS (matches Django’s PostGIS engine) |
| **backend** | `sjcoders/phr-backend-python` (+ local `../phr-backend` build) | Django + Gunicorn on port 8000 (`BACKEND_PUBLISH_PORT`, default **8000**) |
| **frontend** | `sjcoders/phr-frontend-react` (+ local `../phr-frontend` build) | Static React build: **nginx on port 80**; host maps `FRONTEND_PUBLISH_PORT` → **80**. |

The frontend nginx container **proxies** `http://<host>:<port>/api/` to the backend, so the browser uses **same-origin** requests and `REACT_APP_API_URL` is left empty at build time (API base path is `/api`).

## Prerequisites

- [Docker Engine](https://docs.docker.com/engine/install/) with **Docker Compose V2** (`docker compose`)
- Bash (for `./deploy.sh`)

## Quick start

1. **Environment file**

   ```bash
   cp .env.docker.example .env.docker
   ```

   Edit `.env.docker`: set a strong `DBPASSWORD`, real **Bahmni** URL and credentials (`BAHMNIHOST`, `BAHMNIUSERNAME`, `BAHMNIPASSWORD`, UUIDs for identifier type and location, etc.). The file is listed in `.gitignore` and must not be committed with production secrets.

2. **Start everything**

   ```bash
   ./deploy.sh
   ```

   This runs local build + up when source directories are present. If `../phr-backend` and `../phr-frontend` are missing (for example, on EC2 with only `phr-deployment` cloned), `deploy.sh` automatically switches to Docker Hub image mode.

   To force image mode manually, set `PHR_IMAGE_TAG` in `.env.docker` (if needed), then:

   ```bash
   SKIP_BUILD=1 ./deploy.sh
   ```

3. **Open the app**

   - **Web UI:** `http://localhost:<FRONTEND_PUBLISH_PORT>` (default **8080** in compose; set in `.env.docker`). Nginx in the container listens on **80** only — the host mapping must be `<port>:80`, never `:3000` unless you run a dev server on 3000 inside the image.
   - **API from the browser:** same origin as the UI, paths under `/api/...` (nginx proxies to the backend).
   - **API directly (tools, mobile):** `http://localhost:<BACKEND_PUBLISH_PORT>` (default **8000**), e.g. `http://localhost:8000/api/...`.
   - **Postgres on the host:** `localhost:55432` by default (`POSTGRES_PUBLISH_PORT` in `.env.docker`; compose default **55432**).

4. **Django admin (Docker)**

   After the backend container starts, a **superuser** is created if one named `admin` does not exist yet:

   - **URL:** `http://localhost:<BACKEND_PUBLISH_PORT>/admin/` (default port **8000**).
   - **Username:** `admin`  
   - **Password:** `password`  

   Set `CREATE_DEFAULT_ADMIN=0` in `.env.docker` to skip this (recommended outside local dev). If `admin` already exists, the password is **not** reset.

## Manual Compose commands

```bash
# Start (foreground logs)
docker compose --env-file .env.docker up --build

# Start detached
docker compose --env-file .env.docker up --build -d

# Stop
docker compose --env-file .env.docker down

# Stop and remove DB volume (wipes local DB data)
docker compose --env-file .env.docker down -v
```

### Alternative env file path

```bash
ENV_FILE=/path/to/my.env ./deploy.sh
```

## Environment variables

- **`.env.docker.example`** documents all variables used for Compose substitution and for the **backend** container (`env_file: .env.docker`).
- **`DBHOST`** is overridden in `docker-compose.yml` to `db` (the Postgres service name) so the API always targets the containerized database.
- Compose **defaults** for the database service: if substitution variables are missing, `DBNAME` / `DBUSER` / `DBPASSWORD` fall back to `phr` / `phr` / `phr`. You should still maintain a complete `.env.docker` for the backend.

Email in the example uses Django’s **console** backend so outbound mail is not required for a first run.

## Docker Hub (`sjcoders/*`)

Published image names (tag defaults to **`latest`**; override with **`PHR_IMAGE_TAG`** in `.env.docker`):

| Image | Repository |
|-------|------------|
| Backend | `docker.io/sjcoders/phr-backend-python` |
| Frontend | `docker.io/sjcoders/phr-frontend-react` |

**Push** (from `phr-deployment/`, after `docker login`):

```bash
./docker-push.sh           # pushes :latest
./docker-push.sh v1.0.0    # pushes :v1.0.0
```

**Pull and run** on another machine (same `PHR_IMAGE_TAG` in `.env.docker` as what you pushed):

```bash
./deploy.sh
```

`deploy.sh` auto-detects missing `../phr-backend` / `../phr-frontend` and pulls Hub images automatically.

Or manually: `docker compose --env-file .env.docker pull backend frontend && docker compose --env-file .env.docker up -d`.

## Project layout (Docker-related)

```
Satvix/
├── phr-deployment/
│   ├── docker-compose.yml   # db + backend + frontend (Hub image names + build contexts)
│   ├── deploy.sh
│   ├── docker-push.sh       # build + push sjcoders/* images
│   └── .env.docker.example
├── phr-backend/
│   ├── Dockerfile
│   └── docker-entrypoint.sh
└── phr-frontend/
    ├── Dockerfile
    └── docker/nginx.conf
```

## Backend image behavior

On container start the backend:

1. Runs **database migrations** (`production` settings).
2. Runs **`collectstatic`** (WhiteNoise serves static files).
3. Starts **Gunicorn** listening on `0.0.0.0:8000`.

Media files are stored in a Docker volume **`phr_media`** mounted at `/app/run/media`.

## Troubleshooting

- **UI or `/api` hangs / connection refused:** Check `docker compose ps`. If the frontend mapping is `0.0.0.0:3000->3000` but the image uses **nginx on 80**, recreate the stack after updating `docker-compose.yml` so ports are `<FRONTEND_PUBLISH_PORT>:80`.
- **502 on `/static/js/...` or `/static/css/...`:** Nginx must serve the React build’s chunks from disk. Do not proxy all of `/static/` to Django (only paths like `/static/admin/`). After changing `phr-frontend/docker/nginx.conf`, rebuild: `docker compose --env-file .env.docker build frontend --no-cache && docker compose --env-file .env.docker up -d frontend`.
- **Django admin: login succeeds but the next page fails / `JSONDecodeError` in logs:** A `post_save` handler on `CustomUser` used to run on every save (including `last_login` after login) and call the SMS API. That is fixed so profile SMS runs only on **user creation**, and `send_sms` tolerates missing `SMS_API_KEY` or non-JSON responses. Rebuild/restart the backend after pulling the change.
- **`docker compose up` without `--env-file`:** Compose only auto-loads a file named `.env` for `${VAR}` interpolation in the YAML. Prefer `./deploy.sh` or always pass `--env-file .env.docker`.
- **Port already in use:** Change `FRONTEND_PUBLISH_PORT`, `BACKEND_PUBLISH_PORT`, or `POSTGRES_PUBLISH_PORT` in `.env.docker`.
- **Bahmni / OpenMRS errors:** The API still depends on a reachable Bahmni instance; fix `BAHMNIHOST` and related variables in `.env.docker`.
- **Frontend build (OpenSSL / webpack):** The frontend Dockerfile sets `NODE_OPTIONS=--openssl-legacy-provider` for older webpack used by `react-scripts` 3.x.

## Local development without Docker

Run Postgres/PostGIS and the apps on the host as you normally would (`phr-backend` with `manage.py`, `phr-frontend` with `yarn start`). Docker is optional and intended for an integrated, repeatable full stack.
a1a7e96e-83b3-4c1c-b0c6-f24710e62a97