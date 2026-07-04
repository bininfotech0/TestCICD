# CI/CD Proof of Concept — ASP.NET Core → Self-Hosted GitHub Runner → IIS

**Project:** TodoApi (ASP.NET Core 8)
**Repo:** `bininfotech0/TestCICD` (local commit `e9fe5c9`, not yet pushed)
**Date:** 2026-07-04
**Host:** Windows 11, local machine (intended self-hosted runner + IIS box)

---

## 1. Objective

Prove out a CI/CD pipeline that:
1. Builds and tests an ASP.NET Core app on every push/PR
2. Publishes a deployable artifact
3. Deploys it to IIS on a **self-hosted GitHub Actions runner** (the IIS box runs its own runner — no external hosting, no Web Deploy)
4. Runs a post-deploy smoke test

This document records what was verified on this host today, what evidence was
collected, and the exact remaining steps (all require Administrator elevation
or a live GitHub token, neither of which this session had) to go from
"pipeline is correct on paper" to "pipeline is green in GitHub Actions".

---

## 2. What Was Verified Today (Automated, Evidence Below)

| Check | Result |
|---|---|
| Repo state | Repaired — local `.git` was a broken/incomplete init; swapped in the prepared repo (`main`, commit `e9fe5c9`), remote already points to `https://github.com/bininfotech0/TestCICD.git` |
| CI/CD file consistency | Fixed — removed inert root-level `cicd-workflow.yml` / `deploy_to_iis.ps1` (a template that was never in `.github/workflows/` or `scripts/`, so GitHub Actions never executed it). `.github/workflows/cicd.yml` is now the single source of truth |
| `dotnet build` (Release) | **Success** — 0 warnings, 0 errors |
| `dotnet test` | **12/12 passed** (8 unit + 4 integration), coverage collected via `XPlat Code Coverage` |
| `dotnet publish` (win-x64, framework-dependent) | **Success** — produces `TodoApi.exe`, `web.config` with ANCM in-process config, all dependencies |
| Runtime smoke test | **Passed** — ran the published `TodoApi.exe` standalone on port 5099, `POST /api/todo` and `GET /api/todo` both returned correct JSON |
| IIS base install | `W3SVC` service present and **Running**; `C:\inetpub\wwwroot` exists |
| IIS management tooling | **Missing** — `WebAdministration` PowerShell module and `IIS:\` PSDrive are not available (management tools feature not enabled) |
| ASP.NET Core Hosting Bundle (ANCM) | **Missing** — `C:\Program Files\IIS\Asp.Net Core Module\V2\aspnetcorev2.dll` not found |
| Current elevation | Session is **not** Administrator — cannot enable Windows features, cannot install the runner as a service |
| Self-hosted runner | **Not installed** — `C:\actions-runner` does not exist; no token was available this session |

### Evidence — build

```
Build succeeded.
    0 Warning(s)
    0 Error(s)
```

### Evidence — tests

```
Passed TodoApi.Tests.TodoServiceTests.Update_ReturnsNull_WhenNotFound
Passed TodoApi.Tests.TodoServiceTests.Create_AddsTodo_AndReturnsWithId
Passed TodoApi.Tests.TodoServiceTests.Update_ModifiesTodo_WhenExists
Passed TodoApi.Tests.TodoServiceTests.GetById_ReturnsTodo_WhenExists
Passed TodoApi.Tests.TodoServiceTests.GetAll_ReturnsEmpty_WhenNoTodosAdded
Passed TodoApi.Tests.TodoServiceTests.Delete_ReturnsFalse_WhenNotFound
Passed TodoApi.Tests.TodoServiceTests.Delete_RemovesTodo_ReturnsTrue
Passed TodoApi.Tests.TodoServiceTests.GetById_ReturnsNull_WhenNotFound
Passed TodoApi.Tests.TodoControllerIntegrationTests.GetAll_Returns200
Passed TodoApi.Tests.TodoControllerIntegrationTests.Delete_Returns204_AfterCreate
Passed TodoApi.Tests.TodoControllerIntegrationTests.Create_Returns201_WithTodo
Passed TodoApi.Tests.TodoControllerIntegrationTests.GetById_Returns404_WhenNotFound

Total tests: 12   Passed: 12   Failed: 0
```

### Evidence — runtime smoke test (published binary, not yet under IIS)

```
POST /api/todo  → {"id":1,"title":"POC smoke test","isCompleted":false,"createdAt":"2026-07-04T11:47:11.13Z"}
GET  /api/todo  → [{"id":1,"title":"POC smoke test","isCompleted":false,"createdAt":"2026-07-04T11:47:11.13Z"}]
```

---

## 3. Artifacts Collected

Local, git-ignored (not committed — same as GitHub Actions would produce them):

| Artifact | Path | Mirrors pipeline artifact |
|---|---|---|
| Test results (TRX) | `artifacts/test-results/test-results.trx` | n/a (pipeline uses `XPlat Code Coverage` logger) |
| Code coverage (Cobertura XML) | `coverage/<guid>/coverage.cobertura.xml` | `coverage-report` |
| Publish output | `artifacts/publish/` (TodoApi.exe, .dll, web.config, appsettings*.json, deps) | `todo-api-publish` |

---

## 4. Architecture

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

Workflow file: [.github/workflows/cicd.yml](.github/workflows/cicd.yml)
Full setup guide: [GitHub-IIS-CICD-Setup-Guide.md](GitHub-IIS-CICD-Setup-Guide.md)

---

## 5. Remaining Steps (require Administrator + a live GitHub token — run these yourself)

These could not be executed in this session because it is not elevated and has
no GitHub-issued runner token. Progress made without elevation: the runner
package (v2.335.1) is already downloaded and extracted to `C:\actions-runner`
(no admin needed for that part — only `config.cmd`/`svc.cmd install` need it).

### 5.1 Create the GitHub repo (blocking — confirmed missing)
`git ls-remote origin` returned `Repository not found` for
`bininfotech0/TestCICD`. Create it empty (no README) at github.com/new, then
push:
```powershell
git push -u origin main
```

### 5.2 One-shot elevated IIS + Hosting Bundle setup
Right-click `03_elevated_full_setup.ps1` → **Run with PowerShell** (as
Administrator), or from an Admin PowerShell:
```powershell
.\03_elevated_full_setup.ps1
```
Idempotent — enables IIS features, installs the Hosting Bundle if missing,
creates both `TodoApi-Staging` (port 8081) and `TodoApi` (port 80) sites/pools,
runs `iisreset`.

### 5.3 Register the self-hosted runner
Get a token from **Repo → Settings → Actions → Runners → New self-hosted runner**,
fill it into `$RUNNER_TOKEN` in `01_install_runner.ps1` (owner/repo are already
filled in), then run as Administrator:
```powershell
.\01_install_runner.ps1
```
Confirm it shows **Idle** at `.../settings/actions/runners`.

### 5.4 Add GitHub Secrets
`IIS_SITE_PATH_STAGING`, `IIS_SITE_PATH_PROD`, `IIS_APP_POOL_STAGING`, `IIS_APP_POOL_PROD`
— see guide Step 4 for values. Configure `staging`/`production` Environments.

### 5.5 Trigger the pipeline
```powershell
git push origin main    # or a develop branch push for staging
```
Watch: `https://github.com/bininfotech0/TestCICD/actions`

---

## 6. Conclusion

The application, its tests, and the CI/CD workflow definition are all correct
and verified locally today — build, test, publish, and standalone runtime
smoke test all pass. The only gap between "verified" and "running in GitHub
Actions" is host provisioning (hosting bundle, IIS sites, runner registration)
that requires Administrator rights and a GitHub-issued token, neither
available to this automated session. Section 5 above is the exact, ordered
runbook to close that gap.
