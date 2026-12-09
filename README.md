# ESB Kitchen

A hands-on learning lab for building an enterprise integration platform with **Apache Camel + Karavan** and **WSO2 API Manager**. It's set in a fictional cloud-kitchen business, uses synthetic data only, and runs entirely on your own machine in Docker.

The technology choices are already made; see below. Open this folder in Claude Code and say **"Set up the lab"**, then **"Teach me lesson A1"**. `CLAUDE.md` tells the assistant everything it needs.

## Technology stack (decided)

| Layer | Technology | What it does here |
|---|---|---|
| Integration engine | **Apache Camel 4.22** | Routes: call backends, transform JSON, validate, map errors |
| Integration designer | **Apache Karavan 4.22.2** | Browser-based visual designer, dev-mode runner, Git client, image builder |
| API management | **WSO2 API Manager 4.7** (self-hosted) | Gateway, OAuth2 tokens, subscriptions, scopes, rate limits, Publisher and Developer Portal |
| Source control | **Git** (Gitea in the lab) | One integration repository, one folder per Karavan project |
| Delivery | Container images and an **Azure DevOps** pipeline example | One image per integration project; `apictl` promotes APIs |
| Runtime | **Docker** | Every component runs as a container |
| Operations | Camel health and metrics endpoints | Health checks, Prometheus metrics, searchable trace IDs |

## The fictional business

Six backend systems, all fake (WireMock):

| Backend | Plays | Published as |
|---|---|---|
| `kitchen-menu-service` | Menu catalogue. Has internal cost fields that must be hidden. | `/menu/v1` through the **menu-integration** Camel project (transform) |
| `kitchen-orders-service` | Orders. Already has a clean API. | `/orders/v1` as a **pass-through** |
| `kitchen-payments-gateway` | Payment gateway. Needs an API key and uses PascalCase fields. | `/payments/v1` through **payments-integration** (mediation) |
| `kitchen-pantry-erp` | Legacy ERP with a dangerous generic "execute" endpoint | `/pantry/v1` through **pantry-integration**: contract-first REST DSL, curated operations only |
| `kitchen-nutrition-api` | Existing nutrition API, already clean | `/nutrition/v1` as a **pass-through** |
| `kitchen-assistant` | Customer chatbot | `/assistant/v1` as a **pass-through**, with its own rate limit |

## What you need

- Windows 10/11 with WSL 2, **Docker Desktop** running, and **Git**.
- **16 GB RAM** or more. Give Docker about 10 GB by creating `%UserProfile%\.wslconfig` with `[wsl2]` and `memory=10GB`, then run `wsl --shutdown` and restart Docker Desktop.
- About 15 GB free disk space, and internet access the first time (images and Camel components).
- Free ports: 13000, 15000, 18080, 18089, 9443, 8243, and 8082–8090.

## Set it up

```powershell
git clone https://github.com/maestroohk/esb-kitchen.git
cd esb-kitchen\lab
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

`setup.ps1`:
1. generates `lab\.env` with fresh random passwords (Git-ignored)
2. pulls the images (about 4 GB the first time)
3. bootstraps Gitea with the `kitchen/esb` repository
4. starts everything and waits until it answers

| What | Where | Login |
|---|---|---|
| Karavan | http://localhost:18080 | `developer`, password = `PLATFORM_PASSWORD` in `lab\.env` |
| Gitea | http://localhost:13000/kitchen/esb | readable without login |
| API Manager | https://localhost:9443/publisher · /devportal · /admin | `admin` / `admin` (lab only) |
| API gateway | https://localhost:8243 | Bearer token from the Developer Portal |
| Menu service (stub) | http://localhost:18089/api/menu/items/ITM1001 | none |

API Manager uses a self-signed certificate, so your browser will warn; continue to the site.

**First step in Karavan:** under Settings → Templates → `application.properties`, append these two lines:

```properties
camel.management.enabled=true
camel.management.port=9876
```

Without them, Reload and health checks don't work, and Karavan's log floods with errors.

## Stop, start, reset

| Goal | Command (in `lab\`) |
|---|---|
| Stop, keeping your work | `.\teardown.ps1` |
| Start again | `docker compose up -d` |
| Delete everything | `.\teardown.ps1 -Wipe` |

## Repository layout

```
lab/                      docker-compose.yaml, setup.ps1, teardown.ps1, stubs/ (the fake backends)
tutorial/contracts/       OpenAPI contract for every service (+ the two used for upload into Karavan)
tutorial/shared/          standard error handler and two prepared pantry routes
tutorial/pipelines/       example Azure DevOps pipeline
CLAUDE.md                 instructions and curriculum for the AI tutor
```
