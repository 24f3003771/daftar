# Daftar

A personal register: notes, to-dos, important days (with yearly repeats), contacts & mail IDs, folders, a calendar, search, and an encrypted password vault. Styled as a Lucknowi daftar with chikankari stitching.

- **Frontend:** one static page (`web/index.html`) plus the Neon SDK bundled into `sdk.js`.
- **Sign-in:** Neon Auth (Better Auth) with a 6-digit **email one-time code**. No passwords.
- **Data:** Neon Postgres through the Neon **Data API**. Row-level security means each user only sees their own rows.
- **Vault:** encrypted in the browser (PBKDF2 → AES-GCM). Only ciphertext reaches the database. The passphrase is never stored or sent, and **can't be recovered**.

## Project layout

| Path | What it is |
|---|---|
| `web/index.html` | The whole app (UI, sign-in, data layer, vault crypto) |
| `web/sdk-entry.js` | Entry that exposes `createClient` from `@neon/neon-js` as `window.NeonSDK` |
| `web/icon.svg`, `web/icon.png` | App icons |
| `scripts/build.mjs` | Builds the static site into `public/` (used by Vercel) |
| `vercel.json` | Vercel build settings + security headers (CSP etc.) |
| `db/schema.sql` | Tables, triggers and RLS policies |
| `fn/index.mjs` | Optional: Neon Function that serves the same site from a Neon storage bucket |

## Run locally

```bash
npm install
npm run dev        # builds ./public and serves it at http://localhost:5173
```

Neon Auth allows `localhost` by default, so sign-in works locally.

## Deploy on Vercel

1. Go to [vercel.com/new](https://vercel.com/new) and import this GitHub repo.
2. Leave the settings as detected from `vercel.json` (Framework: Other, Build: `npm run build`, Output: `public`). No environment variables are needed, because the Neon URLs are public endpoints and RLS protects the data.
3. Click **Deploy**. You get a URL like `https://daftar-xxxx.vercel.app`.
4. **Allow that URL in Neon Auth**, or sign-in will be blocked: Neon Console → project **daftar** → **Auth** → **Configuration** → **Trusted domains** → add `https://<your-vercel-domain>`. Do the same for any custom domain you add later.

Every push to `main` redeploys automatically.

## Neon setup (already done for this project)

- Project `daftar` (`bitter-tree-70709844`), region AWS Singapore, branch `main`, database `neondb`
- Neon Auth enabled (email OTP sign-in); app name "Daftar"
- Data API enabled with Neon Auth and default grants for the `authenticated` role
- Schema from `db/schema.sql`

To recreate it in a new project: enable Auth and the Data API on the branch, run `db/schema.sql` in the SQL Editor, then update `NEON_URL` in `web/index.html` and the two hosts in the CSP (`vercel.json`).

## Checking your data in Neon

Neon Console → project **daftar**:

- **Tables:** browse `items`, `folders` and `vault`. The vault only shows ciphertext.
- **Auth → Users:** your account after the first sign-in.
- **SQL Editor:** useful queries:

```sql
-- everything, newest first
SELECT kind, title, date, done, tags, created_at FROM items ORDER BY created_at DESC;

-- what's on today (including yearly important days)
SELECT kind, title, time FROM items
WHERE date = current_date
   OR (kind = 'event' AND yearly AND to_char(date,'MM-DD') = to_char(current_date,'MM-DD'));

-- open to-dos by due date
SELECT title, date AS due FROM items WHERE kind = 'todo' AND NOT done ORDER BY date NULLS LAST;

-- entries per folder
SELECT coalesce(f.name,'Unfiled') AS folder, count(*) FROM items i
LEFT JOIN folders f ON f.id = i.folder_id GROUP BY 1 ORDER BY 2 DESC;
```

The SQL Editor runs as the database owner, so it sees every row. The app itself only ever sees the signed-in user's rows.

## Inbox (paste text or images for Claude)

The **Inbox** tab takes anything you paste, drop or upload: text, screenshots or photos. Each capture is a note tagged `inbox` and dated the day you add it. Images are resized in the browser and stored in the `attachments` table (`db/002_inbox_images.sql`).

```sql
-- what's in the inbox, newest first
SELECT i.created_at::date AS day, i.title, i.body, count(a.id) AS images
FROM items i LEFT JOIN attachments a ON a.item_id = i.id
WHERE 'inbox' = ANY(i.tags) GROUP BY i.id ORDER BY i.created_at DESC;
```

## Phone app and offline

- **Install:** on Android or desktop Chrome/Edge/Brave, tap **Install app** in the header. On iPhone, open the site in Safari, tap **Share**, then **Add to Home Screen**.
- **Offline:** `web/sw.js` keeps the app files on the device. The page keeps a copy of your entries in `localStorage` (`daftar-cache-v1`). Changes made offline are queued (`daftar-outbox-v1`) and sent in order when you're back online. Inbox images need internet. Signing out clears the device copy.

## Work and life pages

`db/004_work_and_life.sql` adds the SME pipeline (`smes`, `sme_activity`), `money`, `goals`, `habits`, `habit_ticks` and `prefs`, all private to their owner through row-level security. Run it once in the Neon SQL editor, then `NOTIFY pgrst, 'reload schema';`.

- **SME pipeline**: companies with stage, turnover band, programme fit, next step and a timeline of calls, visits and pitches. Export as CSV.
- **Targets**: contacts, meetings, pitches, applications and onboardings this week or month against your targets (set them on the page).
- **Playbook**: pitch in Hindi and English, an eligibility checker, objections, programme details.
- **Daily log** and **Weekly review**: saved as notes tagged `daily-log` and `weekly-review`.
- **Goals & habits**, **Money**, and **Backup** (download everything as JSON, restore without overwriting).
