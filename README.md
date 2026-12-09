# Unified OFM + Lab

One Docker project that runs the **Our Free Model (OFM)** backend together with
the **Lab dashboard** — chat, tasks, and automation — all interconnected on a
single Docker network.

## What's inside

| Service | Image | Port | Purpose |
|---|---|---|---|
| **ofm** | built from `Dockerfile` | 18900 / 18901 | Our Free Model standalone server — OpenAI-compatible API at `/v1`, management UI, LAN relay |
| **open-webui** | `ghcr.io/open-webui/open-webui:main` | 3000 | Web chat against OFM models |
| **vikunja** | `vikunja/vikunja:latest` | 3456 | Kanban boards, lists, Gantt, tasks |
| **n8n** | `n8nio/n8n:latest` | 5678 | Visual workflows (`--all` profile) |
| **windmill** + **windmill-db** | `ghcr.io/windmill-labs/windmill:main` / `postgres:16-alpine` | 8000 | Code-first Python/TS scripts (`--all` profile) |

All containers share the `labnet` bridge network, so lab services reach OFM at
`http://ofm:18900/v1` via Docker DNS — no `host.docker.internal` needed.

## Layout

```
ofm-lab/
├── Dockerfile              # OFM standalone image (node:22 + socat + upstream tarball)
├── docker-compose.yml      # all services on shared labnet network
├── .env.example            # copy to .env, adjust ports/keys
├── .gitignore
├── README.md               # this file
├── data/                   # bind mounts: ./data/ofm, ./data/open-webui, ...
├── scripts/
│   ├── entrypoint.sh       # OFM container entrypoint (node + socat)
│   ├── get-key.sh          # print forwardKey / standaloneLanKey
│   ├── test-api.sh         # GET /v1/models smoke test
│   ├── ofm-chat.sh         # interactive OpenCode-style chat CLI
│   ├── start.sh            # OFM + chat + tasks (--all adds n8n + Windmill)
│   ├── stop.sh             # stop all containers
│   ├── status.sh           # containers, ports, OFM model count
│   ├── sync-ofm-key.sh     # copy forwardKey into .env, reload Open WebUI
│   ├── reset.sh            # fix ./data permissions, restart
│   ├── check-ofm-connection.sh  # diagnose OFM connectivity
│   ├── setup-docker-goinfre.sh  # redirect Docker state to /goinfre
│   └── start-rootless-docker.sh # rootless Docker daemon on goinfre
├── examples/
│   ├── n8n/github-readme-summarize.json
│   └── windmill/summarize_readme.py
└── ofm-docker/             # legacy ofm-docker branch sources (reference)
```

## Quick start

```bash
# 1. Copy env defaults
cp .env.example .env

# 2. Build + start OFM, Open WebUI, Vikunja
./scripts/start.sh

# 3. (optional) start everything including n8n + Windmill
./scripts/start.sh --all

# 4. Sync the OFM API key into .env and reload Open WebUI
./scripts/sync-ofm-key.sh
```

Open:

- **OFM management UI:** http://localhost:18900
- **Open WebUI chat:** http://localhost:3000 — register first user (becomes admin), then add the OFM connection at `http://ofm:18900/v1` with the `forwardKey` from `./scripts/get-key.sh`
- **Vikunja tasks:** http://localhost:3456

## How the merge works

Both `lab-docker` and `ofm-docker` were unrelated projects that shared root-level
file names (`.env.example`, `.gitignore`, `README.md`, `docker-compose.yml`,
`scripts/reset.sh`). Instead of a direct `git merge` (which produces
`add/add` conflicts on every overlapping file), they were combined into **one
coherent project**:

- The OFM standalone server (`ofm-docker`) became the `ofm` service in a single
  `docker-compose.yml`, built from the unified `Dockerfile`.
- Lab services (`open-webui`, `vikunja`, `n8n`, `windmill`) now declare
  `depends_on: ofm` and reach it at `http://ofm:18900/v1` over Docker DNS.
- All `host.docker.internal:host-gateway` entries were removed — containers talk
  to OFM through the shared `labnet` network instead.
- Data lives under `./data/<service>` so everything stays together.
- `scripts/sync-ofm-key.sh` now reads `./data/ofm/settings.json` (local bind
  mount) instead of a sibling `../ofm-docker` path.

## Scripts

| Script | What it does |
|---|---|
| `./scripts/start.sh [--all]` | Build + start OFM + chat + tasks, or everything with `--all` |
| `./scripts/stop.sh` | Stop all containers (data kept) |
| `./scripts/status.sh` | Container status, listening ports, OFM model count |
| `./scripts/sync-ofm-key.sh` | Read OFM `forwardKey`, write `.env`, reload Open WebUI |
| `./scripts/reset.sh [--all]` | Stop, fix `./data` permissions from inside containers, start |
| `./scripts/check-ofm-connection.sh` | Diagnose OFM connectivity (key, host, container, .env) |
| `./scripts/test-api.sh` | `GET /v1/models` smoke test |
| `./scripts/ofm-chat.sh` | Interactive OpenCode-style chat CLI against OFM |
| `./scripts/get-key.sh` | Print `forwardKey` / `standaloneLanKey` from the container |

## Configuration

| Variable | Default | Meaning |
|---|---|---|
| `OFM_REF` | `v2.9.2` | Upstream release tag built into the OFM image |
| `OFM_PORT` | `18900` | Published port: socat listens here |
| `OFM_INTERNAL_PORT` | `19000` | Node loopback listener inside the container |
| `LAN_PORT` | `18901` | LAN inference relay port |
| `OFM_BASE_URL` | `http://ofm:18900/v1` | OFM OpenAI-compatible endpoint (Docker DNS) |
| `OFM_API_KEY` | — | Filled by `./scripts/sync-ofm-key.sh` |
| `OPEN_WEBUI_PORT` | `3000` | |
| `VIKUNJA_PORT` | `3456` | |
| `N8N_PORT` | `5678` | |
| `WINDMILL_PORT` | `8000` | |
| `N8N_ENCRYPTION_KEY` | `change-me-...` | Generate once: `openssl rand -hex 32` |
| `TZ` | `Africa/Casablanca` | |
| `POSTGRES_PASSWORD` | `windmill` | |

A `.env` at the project root overrides Compose variables (see `.env.example`).

## Data persistence

App state lives in bind mounts under `./data`:

- `./data/ofm` — `settings.json` (API keys), usage stats, service lock, cached model lists
- `./data/open-webui` — Open WebUI backend data
- `./data/vikunja/vikunja.db` — Vikunja SQLite database
- `./data/n8n` — n8n workflows and credentials
- `./data/windmill` / `./data/windmill-pg` — Windmill app data + Postgres

Because they are bind mounts next to the project, keys survive container rebuilds.

## Notes

- Images are large: Open WebUI ~2 GB, n8n ~0.6 GB, Windmill ~1 GB, Vikunja ~0.2 GB, Postgres ~0.3 GB. Start without `--all` if disk is tight.
- Free OFM lanes are rate-limited (HTTP 429 under burst); add delays between scheduled jobs and reuse one model instead of fanning out.
- Keep secrets out of public model prompts (Kilo free pool may log prompts).
