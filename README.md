# xray-docker-compose

Docker-based setup for Xray.  
Perfect for self-hosted, obfuscated, and TLS-protected Xray deployments.

## 📌 About Xray

This project uses [Xray](https://github.com/XTLS/Xray-core) under the hood — a high-performance proxy platform supporting VLESS, VMess, and more.

The Docker image is based on [teddysun/xray](https://hub.docker.com/r/teddysun/xray).

## Features

- ✅ Config templating via envsubst
- ✅ VLESS + REALITY and VLESS + REALITY + gRPC configs (`MODE=reality|grpc`)
- ✅ Ready-to-copy VLESS connection link written on startup
- ✅ Docker Compose deployment

## Requirements

- [Docker](https://docs.docker.com/get-docker/)
- [Docker Compose](https://docs.docker.com/compose/)
- [GNU Make](https://www.gnu.org/software/make/) (optional, for fast start)

## Quick Start

### Fast start with Make

If you have `make` and `docker`, generate `.env` with keys automatically:

```bash
make init
docker compose up -d
```

`make init` generates `.env` with `MODE=reality`, `DEST=www.cloudflare.com`, a random `UUID`, a REALITY private key, `SID`, and auto-detects `SERVER_HOST` via public IP (override with `SERVER_HOST=203.0.113.10`). Use `MODE=grpc` to select the gRPC config:

```bash
make init MODE=grpc SERVER_HOST=203.0.113.10
```

If `.env` already exists, `make init` refuses to overwrite it. To back it up and regenerate:

```bash
make init FORCE=1
```

After startup the connection link is written to `./logs/vless-link.txt` and printed to `docker compose logs xray`.

### Manual Quick Start

1. Clone the repo and create `.env` file:
   ```bash
   cp .env.example .env
   ```

2. Generate REALITY keys:
    ``` bash
    docker compose run --rm xray xray x25519
    ```

3. Generate random SID:
    ``` bash
    openssl rand -hex 8
    ```

4. Generate UUID:
    ``` bash
    uuidgen
    # or
    cat /proc/sys/kernel/random/uuid
    ```

5. Fill variables in .env with your data

6. Run the project:
    ``` bash
    docker compose up -d --build
    ```

## Environment Variables

The project can be flexible configured by replacing default content of environment variables.

| Variable   | Description                            | Example                      |
|------------|----------------------------------------|------------------------------|
| `MODE`     | Config template to use: `config.<MODE>.json.tpl` from `docker/xray/conf` (`reality` or `grpc`) | `reality` |
| `SERVER_HOST` | Public IP or domain of the server, used in connection link | `203.0.113.10` |
| `DEST`     | Any famous site working with TLS       | `www.cloudflare.com`         |
| `PRIVATE_KEY` | Private key generated in step 2     | `aN...ITXM`                  |
| `SID`      | Short identificator generated in step 3 | `d1...a09a`                 |
| `UUID`     | UUID for Xray client authentication generatend in step 4    | `c3...5d2a5d` |

## Connection Link

On startup the container generates a ready-to-import `vless://` link for the active `MODE` and writes it to:

```
./logs/vless-link.txt
```

The link is also printed to container logs (`docker compose logs xray`). It uses `UUID`, `DEST`, `SID`, `SERVER_HOST` and the REALITY public key derived from `PRIVATE_KEY` (`xray x25519 -i`). For `MODE=reality` it includes `flow=xtls-rprx-vision` and `type=tcp`; for `MODE=grpc` it includes `type=grpc&serviceName=grpc&mode=gun` without `flow`. Copy the file content into any VLESS client.

If any required variable is empty, the container still starts and renders the config, but the link is skipped with a warning in the logs.

## License

MIT — see [LICENSE](./LICENSE)

## Disclaimer

This project is provided for educational and testing purposes only.  
Use at your own risk. Respect the laws of your jurisdiction.