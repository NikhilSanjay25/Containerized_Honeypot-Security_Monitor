# Containerized Honeypot Security Monitor

This repository contains a single setup script that generates and launches a small containerized honeypot demo.

The script builds a local HTTP honeypot, a file-monitoring container, and an attack simulator. It also creates decoy content and logging folders so you can observe how the system reacts to suspicious activity.

## What This Project Does

When you run the setup script, it creates a working project under:

`~/honeypot-demo`

Inside that folder it generates:

- `docker-compose.yml` for the container stack
- `Dockerfile.http` for the HTTP honeypot image
- `http_honeypot.py` for the web server
- `http_www/passwords.txt` as decoy content
- `file-monitor/monitor_touched.sh` for file access monitoring
- `simulator/simulate.sh` for attack simulation
- `honeylogs/` for logs and captured file copies
- `.setup.log` for the setup run output

## Services

The Docker Compose stack starts three services:

- `http_honeypot`
  - Python-based HTTP server
  - Exposes port `8080` inside the container
  - Bound locally to `127.0.0.1:8080` on the host
  - Logs requests to `honeylogs/http/access.log`

- `file_monitor`
  - Watches `http_www` for open/access/write events
  - Copies touched files into `honeylogs/touched/`
  - Records hashes in `honeylogs/file_hashes.log`
  - Logs events to `honeylogs/file_touches.log`

- `simulator`
  - Sends test requests to the honeypot
  - Tries to fetch the decoy `passwords.txt`
  - Generates repeated access attempts to simulate scanning

## Requirements

The script is written for Bash on Linux-style systems.

You will need:

- Bash
- `sudo` access
- `curl`
- Internet access for Docker installation, if Docker is not already installed
- Docker and Docker Compose, or permission to let the script install them

Best supported environments:

- Ubuntu
- Debian
- WSL2 with Docker support
- Other Linux distributions with `apt-get`

## How To Run

From the repository root:

```bash
chmod +x "setup_honeypot_improved (1) (1).sh"
./"setup_honeypot_improved (1) (1).sh"
```

If needed, you can also run it with Bash directly:

```bash
bash "setup_honeypot_improved (1) (1).sh"
```

## What The Setup Script Does

The setup script runs these steps:

1. Creates the project directory at `~/honeypot-demo`
2. Creates the directory layout for logs, decoy content, monitoring, and simulation
3. Generates `docker-compose.yml`
4. Generates `Dockerfile.http`
5. Generates the Python honeypot server
6. Creates decoy credential content in `http_www/passwords.txt`
7. Creates the file monitoring script
8. Creates the attack simulator script
9. Checks Docker and Docker Compose, installing them if missing
10. Builds and starts the containers

## How It Works

### HTTP Honeypot

The honeypot is a small Python HTTP server based on `SimpleHTTPRequestHandler`.

It:

- Serves files from `/opt/http_www`
- Logs every GET request
- Writes access logs to `/opt/honeylogs/http/access.log`
- Listens on `0.0.0.0:8080` inside the container

In Docker Compose, that port is published only on `127.0.0.1:8080`, so the service is local to the machine running the demo.

### Decoy Files

The file `passwords.txt` is a fake credential file used as bait.

It contains demo-only sample values such as:

- database access details
- backup email entries
- API token style strings
- fake AWS-style credentials

These are not real secrets. They exist so the simulator and monitor have something realistic-looking to interact with.

### File Monitoring

The monitoring container watches `http_www` with `inotifywait`.

When a file is accessed or modified, it:

- copies the file into `honeylogs/touched/`
- calculates a SHA-256 hash for the copied file
- appends event details to `honeylogs/file_touches.log`
- appends hashes to `honeylogs/file_hashes.log`

### Attack Simulation

The simulator waits briefly for services to come online, then:

- checks that the HTTP service is responding
- attempts to download `passwords.txt`
- sends multiple repeated requests to simulate scanning behavior

## Output And Logs

After the stack is running, useful outputs include:

- `~/honeypot-demo/honeylogs/http/access.log`
- `~/honeypot-demo/honeylogs/file_touches.log`
- `~/honeypot-demo/honeylogs/file_hashes.log`
- `~/honeypot-demo/honeylogs/touched/`
- `~/honeypot-demo/.setup.log`

## Useful Commands

View the honeypot access log:

```bash
tail -f ~/honeypot-demo/honeylogs/http/access.log
```

View file access events:

```bash
tail -f ~/honeypot-demo/honeylogs/file_touches.log
```

List captured file copies:

```bash
ls -lh ~/honeypot-demo/honeylogs/touched/
```

Check container status:

```bash
sudo docker compose -f ~/honeypot-demo/docker-compose.yml ps
```

Stop the stack:

```bash
cd ~/honeypot-demo && sudo docker compose down
```

## Notes

- The script is intended for educational and demo use.
- It expects a Linux-like environment with `apt-get`.
- If Docker is installed during setup, you may need to log out and back in, or run `newgrp docker`, before using Docker without `sudo`.

## File Summary

Current repository contents:

- `setup_honeypot_improved (1) (1).sh` - the setup script that generates and starts the honeypot environment

