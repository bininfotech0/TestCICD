# ============================================================
# 01_install_runner.ps1
# Run as Administrator on the Windows/IIS host machine.
# Edit the variables section before running.
# ============================================================

# ---- EDIT THESE ----
$GITHUB_OWNER  = "your-github-username-or-org"
$GITHUB_REPO   = "your-repo-name"
$RUNNER_TOKEN  = "AXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"   # GitHub > Repo > Settings > Actions > Runners > New self-hosted runner
$RUNNER_NAME   = $env:COMPUTERNAME
$RUNNER_LABELS = "self-hosted,windows,iis"
$RUNNER_DIR    = "C:\actions-runner"
# ---------------------

New-Item -ItemType Directory -Force -Path $RUNNER_DIR | Out-Null

$zipPath = "$RUNNER_DIR\runner.zip"
Write-Host "Downloading runner package..."
Invoke-WebRequest `
    -Uri "https://github.com/actions/runner/releases/download/v2.317.0/actions-runner-win-x64-2.317.0.zip" `
    -OutFile $zipPath -UseBasicParsing

Expand-Archive -Path $zipPath -DestinationPath $RUNNER_DIR -Force
Remove-Item $zipPath

Set-Location $RUNNER_DIR
.\config.cmd `
    --url     "https://github.com/$GITHUB_OWNER/$GITHUB_REPO" `
    --token   $RUNNER_TOKEN `
    --name    $RUNNER_NAME `
    --labels  $RUNNER_LABELS `
    --work    "_work" `
    --unattended `
    --replace

# Install as Windows Service (auto-starts on reboot)
.\svc.cmd install
.\svc.cmd start

Write-Host ""
Write-Host "Runner running as Windows Service." -ForegroundColor Green
Write-Host "Check: https://github.com/$GITHUB_OWNER/$GITHUB_REPO/settings/actions/runners" -ForegroundColor Cyan
