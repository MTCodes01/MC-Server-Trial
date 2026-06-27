# MT's Minecraft Server

A fully containerised **Paper** Minecraft server powered by [`itzg/minecraft-server`](https://github.com/itzg/docker-minecraft-server).

## Quick Start

> Run these commands **on your Linux host** in the directory containing this README.

```bash
# 1. Make scripts executable
chmod +x setup.sh backup.sh

# 2. Run the one-shot setup (pulls image, creates dirs, starts server)
./setup.sh
```

The server will take 2–5 minutes on first boot to:
1. Download the latest Paper JAR
2. Generate a new world
3. Pass its health-check

---

## Server Specs

| Setting | Value |
|---|---|
| Image | `itzg/minecraft-server:latest` |
| Server type | **Paper** |
| Minecraft version | Latest stable |
| RAM | **6 GB** |
| Game port | **25565** (TCP + UDP) |
| RCON port | 25575 (internal) |
| Game mode | Survival |
| Difficulty | Hard |
| PvP | Enabled |
| Online mode | Enabled |
| MOTD | MT's Minecraft Server |
| Restart policy | `unless-stopped` |
| Performance flags | Aikar JVM flags enabled |

---

## File Layout

```
mc-server/
├── docker-compose.yml   ← Compose service definition
├── .env                 ← All env-vars (including RCON password) — keep private!
├── setup.sh             ← One-shot idempotent launcher
├── backup.sh            ← World backup script
├── README.md            ← This file
├── data/                ← Persistent server data (world, configs, plugins)
│   ├── world/
│   ├── server.properties
│   ├── paper.yml
│   └── ...
└── backups/             ← Timestamped world archives
    └── mc-world-backup_YYYYMMDD_HHMMSS.tar.gz
```

> ⚠️ **Idempotency**: The `./data` directory is never deleted or reset.  
> `OVERRIDE_SERVER_PROPERTIES=false` ensures `server.properties` is not overwritten on restart.  
> Re-running `setup.sh` or `docker compose up -d` is always safe.

---

## Management Commands

### Logs
```bash
docker logs -f mc-server          # live tail
docker logs --tail 100 mc-server  # last 100 lines
```

### Start / Stop / Restart
```bash
docker compose stop               # graceful stop
docker compose start              # start stopped container
docker compose restart            # restart
docker compose down               # stop AND remove container (data is safe in ./data)
docker compose up -d              # recreate and start
```

### Server Console
```bash
# Option A – attach directly (Ctrl+P then Ctrl+Q to safely detach)
docker attach mc-server

# Option B – RCON interactive console (recommended)
docker exec -it mc-server rcon-cli
```

### RCON One-liners
```bash
# OP a player
docker exec mc-server rcon-cli op PlayerName

# Broadcast a message
docker exec mc-server rcon-cli "say Hello world!"

# Check online players
docker exec mc-server rcon-cli list

# Kick a player
docker exec mc-server rcon-cli kick PlayerName

# Whitelist a player
docker exec mc-server rcon-cli whitelist add PlayerName

# Change game difficulty on the fly
docker exec mc-server rcon-cli difficulty hard

# Save the world manually
docker exec mc-server rcon-cli save-all
```

---

## Backup

```bash
./backup.sh
```

- Pauses world saves via RCON before archiving (safe while server is running).
- Archives are saved to `./backups/mc-world-backup_YYYYMMDD_HHMMSS.tar.gz`.
- Automatically prunes archives older than the 7 most recent.

### Automated Backups (cron)
```bash
# Edit crontab
crontab -e

# Add – runs backup every day at 04:00 AM
0 4 * * * /path/to/mc-server/backup.sh >> /path/to/mc-server/backups/backup.log 2>&1
```

---

## Security Notes

- `.env` contains the **RCON password** – never commit it to a public repository.
- RCON port `25575` is **NOT** exposed externally in `docker-compose.yml`.  
  It is only accessible inside the container / Docker network.
- Add `.env` to `.gitignore` if using Git.

---

## Updating the Server

Paper updates are applied automatically when `VERSION=LATEST` and you recreate the container:

```bash
docker compose pull          # pull latest image
docker compose up -d         # recreate container (world data untouched)
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Server won't start | `docker logs mc-server` – check for errors |
| `mc-health` failing | Wait longer; Paper JAR download can be slow |
| Out of memory | Increase `MEMORY` in `.env` and restart |
| Can't connect | Check firewall: `sudo ufw allow 25565/tcp` |
| RCON not working | Ensure `ENABLE_RCON=true` and correct password in `.env` |
