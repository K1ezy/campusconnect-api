# CampusConnect Execution Folder (`launcher/`)

Double-click any `.bat` file in this folder (or create a Desktop shortcut to it):

| File | What It Does |
| --- | --- |
| `campusconnect.bat` | Interactive Control Center menu (Start, Full Restart, Fast Web/API Restart, Stop, Status, Gemma Monitor, Refresh Future Events, Open phpMyAdmin) |
| `start-all.bat` | Starts XAMPP MySQL/Apache + all CampusConnect services (idempotent — skips already-running ones) and prints live URLs |
| `restart-all.bat` | Cleanly stops and restarts CampusConnect services including Local Gemma 4 (leaves XAMPP MySQL/Apache running safely) |
| `stop-all.bat` | Stops only CampusConnect services without touching XAMPP MySQL/Apache or unrelated processes |
| `status.bat` | Shows UP/DOWN status, PIDs, ports, phpMyAdmin URL, and the active `ngrok` public HTTPS URL |
| `monitor-gemma.bat` | Opens the live Gemma 4 request/token-speed monitor |

## Managed Services
- **XAMPP MySQL:** `127.0.0.1:3307` (database `campusconnect_module12`)
- **XAMPP Apache / phpMyAdmin:** `http://localhost/phpmyadmin/` (also reachable via XAMPP Control Panel → MySQL **Admin** button)
- **Local Gemma 4 AI:** `http://127.0.0.1:8091`
- **Laravel Presentation API:** `http://127.0.0.1:8177/api` (reads `Module12/.env` → XAMPP MySQL `campusconnect_module12`)
- **Presentation Web + API Proxy:** `http://127.0.0.1:8176` (`Module16/presentation.mjs`)
- **ngrok Public Tunnel:** tunnels `http://127.0.0.1:8176` (live URL shown by `start-all.bat` / `status.bat`)

Logs are written to `launcher/logs/` and PID state to `launcher/state/pids.json` (both gitignored).
