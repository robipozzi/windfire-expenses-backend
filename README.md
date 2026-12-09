# windfire-expenses-backend

FastAPI backend for Windfire expenses. It runs on **raspberry01** as the `windfire-expenses-backend` systemd service, under the `windfire-expenses` system user, and serves HTTPS on port **8446**.

Endpoints so far:

| Method | Path | Notes |
|---|---|---|
| GET | `/v1/monitor/health` | `{"status": "healthy", "service": "<APP_NAME>"}` |

Swagger UI, ReDoc and `/openapi.json` are not served unless `ENABLE_API_DOCS=true` (the default is off).

## Layout

```
app/                      FastAPI application (expensesApiServer.py), run scripts, TLS tooling
  ssl/generateServerCert.sh   server certificate signed by the Windfire Root CA
  data/                   the service's data: with logs/, the only writable path on the Pi
  logs/                   writable, but the app logs to stdout only (systemd journal)
test/                     pytest suite
deployment/               deploy.sh / undeploy.sh and the Ansible playbooks (raspberry/)
.github/                  CI (dependency review, pip-audit, ruff, pytest) and Dependabot
```

## Run locally

```bash
cd app
cp .env_PLACEHOLDER .env        # set the values; no secrets in this file
cd ssl && ./generateServerCert.sh && cd ..   # choose 1 (Development) for a localhost certificate
./start-expenses-backend.sh 1
curl --cacert ~/opt/windfire/ssl/truststore/WindfireRootCA.crt https://localhost:8446/v1/monitor/health
```

Logs go to stdout. The Anthropic API key is never read from an environment variable: put it in a file and set `ANTHROPIC_API_KEY_FILE` to that file's path.

## Test and lint

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r test/requirements.txt
ruff check .
pytest
pip-audit -r app/requirements.txt
```

CI runs the same checks on Python 3.11 (the Pi's version), plus GitHub's dependency review on pull requests.

## Deploy to raspberry01

Prerequisites:
- the `expenses_service` group in the Ansible inventory (`/etc/ansible/hosts`), with `raspberry01` in it
- the shared CAs on the Pi: `/etc/windfire/ca/WindfireRootCA.crt` and `WindfireKeycloakRootCA.crt` (windfire-raspberry `configure-windfire-infra.sh --tags windfire_ca`)
- a UFW rule for port 8446 (windfire-raspberry `ufw_rules`)

```bash
deployment/deploy.sh 1          # add --full to upgrade the OS packages first
deployment/undeploy.sh 1        # add --purge-data to delete app/data too
```

`deploy.sh` asks for the Keycloak host and port (default `raspberry01:8443`, where the service fetches the JWKS) and for the Anthropic API key. Ansible then asks for the sudo password of `pi`.

The Anthropic API key is encrypted on the Pi with `systemd-creds` into `/etc/credstore.encrypted/windfire-expenses-backend-anthropic`. systemd decrypts it at start (`LoadCredentialEncrypted`) and passes its path in `ANTHROPIC_API_KEY_FILE`. The key is never written to disk in plaintext.

### Exposure mode and token issuer

The playbook reads the exposure mode recorded by windfire-raspberry's `switch-windfire-exposure.sh` in `/etc/ansible/facts.d/windfire.fact` (`ansible_local.windfire.exposure`; no file means `public`) and sets:

| Mode | `KEYCLOAK_ISSUER_URL` |
|---|---|
| public | `https://auth.windfire.cc` |
| lan | `https://raspberry01:8443` (`https://<KEYCLOAK_SERVER>:<KEYCLOAK_SERVER_PORT>`) |

`KEYCLOAK_SERVER` / `KEYCLOAK_SERVER_PORT` stay `raspberry01` / `8443` in both modes: the JWKS is always fetched over the LAN, trusting `KEYCLOAK_CA_PATH` (Windfire Keycloak Root CA). After switching the exposure mode, redeploy (or add this service to the switch playbook) so the issuer follows.

### systemd unit

- `StandardOutput=journal` / `StandardError=journal`: no log files; read them with `journalctl -u windfire-expenses-backend`
- `MemoryMax=150M`
- sandboxed: `ProtectSystem=strict`, `ProtectHome=read-only`, `ReadWritePaths=` only `app/logs` and `app/data`
- CORS allows only `https://raspberry01:8445` (windfire-ui-react)

A redeploy replaces everything except `app/data`.
