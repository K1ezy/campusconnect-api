# Deploy CampusConnect API for \$0/mo (Render + TiDB Cloud / Aiven MySQL + Groq AI)

Follow these 4 steps to make **CampusConnect** 100% cloud-hosted and independent of your PC.

---

## Step 1 — Create Free Cloud MySQL (TiDB Cloud Serverless — Recommended)

1. Sign up free (no credit card) at https://tidbcloud.com and create a **Serverless** cluster.
2. Click **Connect** → copy your:
   - `DB_HOST` (e.g. `gateway01.ap-southeast-1.prod.aws.tidbcloud.com`)
   - `DB_PORT` (`4000`)
   - `DB_USERNAME`
   - `DB_PASSWORD` (click **Generate Password**)
   - `DB_DATABASE` (`test`, or create `campusconnect` in the SQL Editor)
3. `MYSQL_ATTR_SSL_CA` is already preconfigured in `render.yaml` as `/etc/ssl/certs/ca-certificates.crt` (works out of the box with TiDB Cloud).

*(If you use **Aiven for MySQL** instead: set `DB_PORT` to your Aiven port, `DB_DATABASE=defaultdb`, and paste Aiven's `ca.pem` text into an env var named `MYSQL_ATTR_SSL_CA_CONTENT` on Render.)*

---

## Step 2 — Get an AI API Key (DeepSeek / Groq / OpenRouter)

- **Option A — DeepSeek (Default in `render.yaml`):**
  1. Create an API key at https://platform.deepseek.com/api_keys.
  2. Paste it into `DEEPSEEK_API_KEY` on Render (`AI_PROVIDER=deepseek`, `DEEPSEEK_MODEL=deepseek-chat`).
- **Option B — Groq or OpenRouter (Free tiers):**
  - Switch `AI_PROVIDER=groq` + `GROQ_API_KEY`, or `AI_PROVIDER=openrouter` + `OPENROUTER_API_KEY` in Render’s Environment tab.

---

## Step 3 — Deploy on Render (Free Tier)

1. Go to https://dashboard.render.com → **New +** → **Blueprint**.
2. Connect your GitHub repo **`K1ezy/campusconnect-api`** — Render automatically detects `render.yaml`.
3. Fill in the prompted secrets:
   - `APP_KEY`: generate one locally with `php artisan key:generate --show` (starts with `base64:...`)
   - `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD` (and adjust `DB_PORT`/`DB_DATABASE` if using Aiven)
   - `GROQ_API_KEY` (leave `OPENROUTER_API_KEY` blank if using Groq)
4. Click **Apply** and wait ~3–5 minutes for the Docker build.
5. Verify your live API at:
   ```text
   https://<your-service-name>.onrender.com/api/v1/health
   ```
   On first boot, `docker/start.sh` automatically runs `php artisan migrate --force` and seeds the demo accounts (`student@university.edu` / `password123`), announcements, events, and 12 students.

---

## Step 4 — Connect Your Android Phone APK

1. **Instant test (no rebuild needed):** Open CampusConnect on your phone → tap **Configure Server** on the Login screen → enter `https://<your-service-name>.onrender.com/api` → **Test Connection** *(wait ~30s if Render was asleep)* → **Save**.
2. **Permanent cloud APK (works out of the box on any phone):**
   ```powershell
   cd Module16
   flutter build apk --release --dart-define=BASE_URL=https://<your-service-name>.onrender.com/api
   ```

---

## Step 5 — 24/7 Free Web Version (`campusconnect-web` Static Site)

`render.yaml` also defines a **\$0/mo always-on Render Static Site** (`campusconnect-web`) serving `Module16/web-dist` with SPA routing (`/* -> /index.html`).

- In Render Dashboard → **Blueprints → `campusconnect-api`** → click **Manual sync** (if not auto-synced) to deploy `campusconnect-web`.
- Whenever you update the Flutter UI, rebuild and push:
  ```powershell
  cd Module16
  flutter build web --release --dart-define=BASE_URL=https://campusconnect-api-4trz.onrender.com/api
  robocopy build\web web-dist /MIR /XF .last_build_id *.map
  ```
