# Lab Dashboard — chat + tasks + automation

A self-hosted web dashboard that sits on top of the local **OFM**
(`../ofm-docker`, OpenAI-compatible API on `http://localhost:18900/v1`):

| Layer | Service | Port | Purpose |
|---|---|---|---|
| Chat | **Open WebUI** | `3000` | Web chat against the OFM free models; history, sessions, documents |
| Tasks | **Vikunja** | `3456` | Kanban boards, lists, Gantt, labels, assignees |
| Automation | **n8n** | `5678` | Visual workflows: GitHub README / Telegram ingestion, scheduled jobs, OFM calls, results pushed out |
| Automation | **Windmill** | `8000` | Code-first Python/TypeScript scripts as flows with scheduled runs |

All data lives in `./data/<service>` (bind mounts) so the stack can stay on
`/goinfre/$USER` when the home partition is full.

## Layout (sibling to the OFM project)

```
/goinfre/$USER/
├── ofm-docker/          # local model API (port 18900 / 18901)
└── lab-docker/          # this dashboard
    ├── docker-compose.yml
    ├── .env              # copied from .env.example; OFM_API_KEY auto-filled
    ├── data/             # all persistent state
    ├── scripts/
    └── examples/         # starter n8n workflow + Windmill script
```

The dashboard reaches OFM through `host.docker.internal:18900`
(compose sets `host-gateway` on Linux and rootless Docker automatically).

## Requirements

- The OFM stack already running: `cd ../ofm-docker && docker compose up -d`
- Docker Engine + Compose plugin
- Ports free: `3000, 3456` (always), `5678, 8000` (automation profile only)

## Quick start (chat + tasks, light)

```bash
cd /goinfre/$USER/lab-docker
cp .env.example .env
./scripts/start.sh
./scripts/sync-ofm-key.sh      # copies OFM forwardKey into .env, reloads chat UI
```

Then open:

- Chat: <http://localhost:3000> — register the first user (becomes admin); the
  OFM models list appears automatically once the key is synced.
- Tasks: <http://localhost:3456> — register the first account; it becomes admin.

## Full stack (add automation)

```bash
./scripts/start.sh --all       # starts n8n + Windmill (+ Postgres)
```

- n8n: <http://localhost:5678> — create the owner account.
- Windmill: <http://localhost:8000> — default login `admin@windmill.dev` /
  `changeme`; change it immediately in Settings.

## Wiring automation to OFM

### n8n

1. Credentials → New → **Header Auth**: name `OFM`, header `Authorization`,
   value `Bearer <forwardKey>` (printed by `./scripts/sync-ofm-key.sh`).
2. Workflows → Import from File → `examples/n8n/github-readme-summarize.json`.
3. In the **Ask OFM model** node, replace `YOUR_OFM_KEY` with the key (or use
   the Header Auth credential on that node).
4. The optional Telegram node: add a Telegram bot credential
   (BotFather token) and your chat id, then enable the node.
5. Active the workflow (toggle top-right). It fetches a README, asks the OFM
   model for a 5-bullet summary every 6 hours.

### Windmill

1. Settings → Secrets → add `OFM_API_KEY` = the OFM forwardKey.
2. Scripts → New → paste `examples/windmill/summarize_readme.py`.
3. Run once, then add a Schedule (cron `0 */6 * * *`) for recurring summaries.
4. Other machines/scripts in the lab can call this script through Windmill's
   generated HTTP endpoint.

## Scripts

| Script | What it does |
|---|---|
| `./scripts/start.sh [--all]` | Start chat+tasks, or everything with `--all` |
| `./scripts/stop.sh` | Stop containers (data kept) |
| `./scripts/status.sh` | Container status, listening ports, OFM model count |
| `./scripts/sync-ofm-key.sh` | Read OFM `forwardKey`, write `.env`, reload Open WebUI |
| `./scripts/reset.sh [--all]` | Stop, fix `./data` permissions from inside containers, start |

## Notes on resources

- Images are large: Open WebUI ~2 GB, n8n ~0.6 GB, Windmill ~1 GB,
  Vikunja ~0.2 GB, Postgres ~0.3 GB. Start without `--all` if disk is tight.
- Free OFM lanes are rate-limited (HTTP 429 under burst); add delays between
  scheduled jobs and reuse one model instead of fanning out.
- Keep secrets out of public model prompts (Kilo free pool may log prompts).

## Models missing from the Open WebUI selector

Run the diagnostic first:

```bash
./scripts/check-ofm-connection.sh
```

It checks the OFM key, `localhost:18900/v1/models` from the host, and the
Open WebUI container reaching OFM through `host.docker.internal`. Most common
causes, in order:

1. **Key never synced** — `./scripts/sync-ofm-key.sh`, wait for Open WebUI to
   restart, hard-refresh the browser (Ctrl+Shift+R).
2. **Connection added manually in the UI instead of env** — avatar (bottom-left)
   → Settings → Connections (Admin Settings → External Connections → OpenAI API):
   URL `http://host.docker.internal:18900/v1`, Key = forwardKey; save and refresh.
3. **Container cannot reach the host (rootless/old Docker)** — the script prints
   the fix: set `OFM_BASE_URL=http://<LAN-IP>:18900/v1` in `.env` (`hostname -I`
   to get the IP), then `docker compose up -d --force-recreate open-webui`.
4. **Model access restricted** — Admin Settings → Models: the external models
   must be visible to the signed-in user.

## Troubleshooting

**Chat UI shows no models / 401.** Run `./scripts/sync-ofm-key.sh`, wait for
Open WebUI to restart, refresh. Manual fallback: Open WebUI →
Settings → Connections → OpenAI API → URL `http://host.docker.internal:18900/v1`,
key = forwardKey.

**`host.docker.internal` does not resolve.** Compose already passes
`extra_hosts: host-gateway`; on very old Docker versions upgrade Docker or
replace the URL with the host LAN IP (`hostname -I`).

**Permission errors on `./data` after `docker compose down`.** Host `chmod`
fails on files created by the container uid; run `./scripts/reset.sh`, which
fixes ownership from inside the containers.

**Port already in use.** Change the mapping in `.env` (`N8N_PORT`, etc.) and
restart.

**OFM itself down.** This dashboard calls `http://host.docker.internal:18900`;
check `cd ../ofm-docker && docker compose ps` and `./scripts/reset.sh` there.
