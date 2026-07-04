# ============================================================
# 01_install_runner.ps1
# Run as Administrator on the Windows/IIS host machine.
# Edit the variables section before running.
# ============================================================

# ---- EDIT THESE ----
$GITHUB_OWNER  = "bininfotech0"
$GITHUB_REPO   = "TestCICD"
$RUNNER_TOKEN  = "AXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"   # GitHub > Repo > Settings > Actions > Runners > New self-hosted runner
$RUNNER_NAME   = $env:COMPUTERNAME
$RUNNER_LABELS = "self-hosted,windows,iis"
$RUNNER_DIR    = "C:\actions-runner"
$RUNNER_VERSION = "2.335.1"   # https://github.com/actions/runner/releases/latest
# ---------------------

New-Item -ItemType Directory -Force -Path $RUNNER_DIR | Out-Null

if (Test-Path "$RUNNER_DIR\config.cmd") {
    Write-Host "Runner package already extracted in $RUNNER_DIR, skipping download." -ForegroundColor Yellow
} else {
    $zipPath = "$RUNNER_DIR\runner.zip"
    Write-Host "Downloading runner package v$RUNNER_VERSION..."
    Invoke-WebRequest `
        -Uri "https://github.com/actions/runner/releases/download/v$RUNNER_VERSION/actions-runner-win-x64-$RUNNER_VERSION.zip" `
        -OutFile $zipPath -UseBasicParsing

    Expand-Archive -Path $zipPath -DestinationPath $RUNNER_DIR -Force
    Remove-Item $zipPath
}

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
