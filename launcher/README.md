# CampusConnect Execution Folder (`launcher/`)

Double-click any `.bat` file in this folder (or create a Desktop shortcut to it):

| File | What It Does |
| --- | --- |
| `campusconnect.bat` | Interactive Control Center menu (Start, Full Restart, Fast Web/API Restart, Stop, Status, Gemma Monitor, Refresh Future Events) |
| `start-all.bat` | Starts all services (idempotent — skips already-running ones) and prints live URLs |
| `restart-all.bat` | Cleanly stops and restarts everything including Local Gemma 4 |
| `stop-all.bat` | Stops only CampusConnect services without touching unrelated `node`/`php`/`Libre-Library` processes |
| `status.bat` | Shows UP/DOWN status, PIDs, ports, and the active `ngrok` public HTTPS URL |
| `monitor-gemma.bat` | Opens the live Gemma 4 request/token-speed monitor |

## Managed Services
- **Local Gemma 4 AI:** `http://127.0.0.1:8091`
- **Laravel Dev / Mobile API:** `http://0.0.0.0:8000/api` (`campusconnect-local.sqlite`)
- **Laravel Presentation API:** `http://127.0.0.1:8177/api` (`presentation.sqlite`)
- **Presentation Web + API Proxy:** `http://127.0.0.1:8176` (`Module16/presentation.mjs`)
- **ngrok Public Tunnel:** tunnels `http://127.0.0.1:8176` (live URL shown by `start-all.bat` / `status.bat`)

Logs are written to `launcher/logs/` and PID state to `launcher/state/pids.json` (both gitignored).
