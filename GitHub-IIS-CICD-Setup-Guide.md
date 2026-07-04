# GitHub Actions + IIS CI/CD — Complete Setup Guide
**Stack:** ASP.NET Core · GitHub self-hosted runner · IIS on Windows**

---

## Overview

```
GitHub push to develop/main
       │
       ▼
GitHub Actions (self-hosted runner — the IIS box itself)
  ├── build-and-test  → restore, build, dotnet test + coverage
  ├── publish         → dotnet publish (win-x64)
  └── deploy-staging (develop) / deploy-production (main)
        ├── stop app pool
        ├── robocopy /MIR publish output → IIS site folder
        ├── start app pool
        └── smoke test (Invoke-WebRequest)
            │
            ▼
        IIS Site  ←  http://localhost (or your domain)
```

---

## Prerequisites

| Requirement | Notes |
|---|---|
| Windows 10/11 or Windows Server 2019+ | Runner must be Windows |
| IIS enabled + Hosting Bundle | Script `03_elevated_full_setup.ps1` handles both |
| Git | https://git-scm.com |
| GitHub repo | Existing repo with your ASP.NET Core app |

---

## Step 1 — IIS + Hosting Bundle

Handled by `03_elevated_full_setup.ps1` in Step 2 below — it enables IIS
features, downloads and silently installs the ASP.NET Core 8 Hosting Bundle
(registers the ASP.NET Core Module / ANCM with IIS) if not already present,
and runs `iisreset` at the end. No manual download needed.

---

## Step 2 — Set Up IIS + Hosting Bundle (`03_elevated_full_setup.ps1`)

For this repo specifically (needs both a staging and a production site), run
the consolidated script once, as Administrator:

```powershell
.\03_elevated_full_setup.ps1
```

It is idempotent (safe to re-run) and does everything in one shot:
- Enables all required IIS Windows features (management tools, ASP.NET Core hosting deps)
- Downloads + silently installs the **ASP.NET Core 8 Hosting Bundle** (ANCM v2) if not already present
- Creates `TodoApi-Staging` (port 8081) and `TodoApi` (port 80) app pools + sites, **No Managed Code**
- Grants `IIS AppPool\<name>` full control over each deploy folder
- Runs `iisreset` at the end

`02_setup_iis.ps1` is kept as a generic single-site/single-pool template if you
reuse this repo's scaffolding for a different app with only one environment —
edit `$SITE_NAME` / `$SITE_PORT` / `$SITE_PATH` / `$APP_POOL_NAME` at the top and
run it as Administrator (once per environment).

---

## Step 3 — Register a Self-Hosted GitHub Actions Runner (`01_install_runner.ps1`)

### Get a runner token

1. Open your GitHub repo
2. Go to **Settings → Actions → Runners → New self-hosted runner**
3. Select **Windows x64**
4. Copy the `--token` value shown on the page

### Edit and run the script

```powershell
$GITHUB_OWNER  = "your-username-or-org"
$GITHUB_REPO   = "your-repo-name"
$RUNNER_TOKEN  = "AXXX..."   # from step above
```

Run as Administrator:

```powershell
.\01_install_runner.ps1
```

The runner installs as a **Windows Service** (`actions.runner.*`) and starts automatically on reboot.

Verify it shows as **Idle** (green) at:  
`https://github.com/YOUR_ORG/YOUR_REPO/settings/actions/runners`

---

## Step 4 — Add GitHub Secrets

Go to **Repo → Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret name | Example value |
|---|---|
| `IIS_SITE_PATH_STAGING` | `C:\inetpub\wwwroot\TodoApi-Staging` |
| `IIS_SITE_PATH_PROD` | `C:\inetpub\wwwroot\TodoApi` |
| `IIS_APP_POOL_STAGING` | `TodoApi-Staging` |
| `IIS_APP_POOL_PROD` | `TodoApi` |

Also configure **Settings → Environments** for `staging` and `production` — add
Required Reviewers on `production` if you want manual approval before prod deploys.

---

## Step 5 — Workflow File

The pipeline already lives at `.github/workflows/cicd.yml` and is self-contained —
it does its own `robocopy` deploy inline (stop app pool → mirror files → start app
pool → smoke test), so there is no separate deploy script to maintain.

If you reuse this repo as a template for a different app, update:

```yaml
env:
  DOTNET_VERSION: '8.0.x'                              # your .NET version
  PROJECT_PATH: src/TodoApi/TodoApi.csproj             # path to your .csproj
  TEST_PROJECT: tests/TodoApi.Tests/TodoApi.Tests.csproj
```

Commit and push to `main` (or `develop` for staging).

---

## Step 6 — Trigger Your First Deploy

```bash
git add .github/workflows/cicd.yml
git commit -m "Update CI/CD pipeline"
git push origin main
```

Watch the run at:  
`https://github.com/YOUR_ORG/YOUR_REPO/actions`

---

## How the Pipeline Works

### On every `pull_request` → main
- `build-and-test` only (restore → build → test + coverage). No deploy.

### On `push` → develop
1. **build-and-test** — restore, build (Release), `dotnet test` with `--collect:"XPlat Code Coverage"`, coverage report uploaded as an artifact
2. **publish** — `dotnet publish --runtime win-x64 --self-contained false`, output uploaded as artifact `todo-api-publish`
3. **deploy-staging** (environment: `staging`) — downloads the publish artifact, stops `IIS_APP_POOL_STAGING`, `robocopy /MIR` into `IIS_SITE_PATH_STAGING`, restarts the pool, then smoke-tests `http://localhost/.../api/todo`

### On `push` → main
Same as above but runs **deploy-production** instead (environment: `production`,
supports Required Reviewers for manual approval), targeting
`IIS_APP_POOL_PROD` / `IIS_SITE_PATH_PROD`.

All deploy logic is inline in `.github/workflows/cicd.yml` — no separate deploy
script to keep in sync.

---

## Troubleshooting

### Runner shows as "Offline"
- Open **Services** → find `actions.runner.*` → Start
- Or run `.\svc.cmd start` from `C:\actions-runner`

### 502 Bad Gateway after deploy
- Check Windows Event Viewer → Application log for ANCM errors
- Ensure the .NET Hosting Bundle version matches your app's TFM
- Run `iisreset` and retry

### `robocopy` fails (exit code > 7)
- The workflow step prints the exit code — codes 8+ mean actual errors
- Check that the app pool identity has write permission to the site path (see Step 2, item 8)

### App pool won't stop before the deploy step
- Pre-configure rapid fail protection: **IIS Manager → App Pool → Advanced Settings → Rapid Fail Protection**

### Tests run but are not found
- Make sure your test project references the correct test SDK and is included in the solution
- Run `dotnet test` locally first to confirm it passes

---

## Optional Enhancements

| Feature | How |
|---|---|
| HTTPS binding | Add `<binding protocol="https" ...>` in IIS or use `netsh http add sslcert` |
| Multiple environments (staging/prod) | Use GitHub Environments with protection rules |
| Blue-green deploy | Maintain two IIS sites; swap after health check |
| Code coverage report | Add `--collect:"XPlat Code Coverage"` to `dotnet test` step |
| Slack/Teams notification | Add a `notify` job at the end of the workflow |
| Dependabot | Add `.github/dependabot.yml` to keep NuGet packages updated |

---

## File Inventory

| File | Purpose | Where in repo |
|---|---|---|
| `.github/workflows/cicd.yml` | GitHub Actions pipeline (build/test/publish/deploy, inline IIS deploy) | Committed |
| `01_install_runner.ps1` | One-time self-hosted runner install (config + service) | Run locally as Admin, edit in the real token first |
| `03_elevated_full_setup.ps1` | One-shot: IIS features + Hosting Bundle + staging/prod sites | Run locally as Admin |
| `02_setup_iis.ps1` | Generic single-site template (kept for reuse in other projects) | Run locally as Admin |
| `push-to-github.ps1` | One-time helper to push this repo to GitHub | Run locally |
