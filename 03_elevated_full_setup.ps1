# ============================================================
# 03_elevated_full_setup.ps1
# Run as Administrator (right-click -> Run with PowerShell,
# or from an Admin PowerShell: .\03_elevated_full_setup.ps1)
#
# One-shot host provisioning for the TodoApi CI/CD POC:
#   1. Enables required IIS Windows features
#   2. Installs the ASP.NET Core 8 Hosting Bundle (if missing)
#   3. Creates the Staging + Production IIS sites/app pools
#      (names/paths match the secrets documented in
#       GitHub-IIS-CICD-Setup-Guide.md Step 4)
#   4. iisreset
#
# Safe to re-run: every step checks current state first.
# ============================================================

$ErrorActionPreference = "Stop"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "This script must be run as Administrator. Right-click -> Run with PowerShell (as Admin)." -ForegroundColor Red
    exit 1
}

# ── 1. IIS Windows features ─────────────────────────────────
$features = @(
    "IIS-WebServerRole", "IIS-WebServer", "IIS-CommonHttpFeatures",
    "IIS-StaticContent", "IIS-DefaultDocument", "IIS-HttpErrors",
    "IIS-HttpRedirect", "IIS-ApplicationDevelopment", "IIS-CGI",
    "IIS-ISAPIExtensions", "IIS-ISAPIFilter", "IIS-NetFxExtensibility45",
    "IIS-ASPNET45", "IIS-HealthAndDiagnostics", "IIS-HttpLogging",
    "IIS-Security", "IIS-RequestFiltering", "IIS-Performance",
    "IIS-HttpCompressionStatic", "IIS-WebServerManagementTools",
    "IIS-ManagementConsole", "NetFx4Extended-ASPNET45", "IIS-ApplicationInit"
)
Write-Host "==> Enabling IIS Windows features..." -ForegroundColor Cyan
foreach ($f in $features) {
    Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction SilentlyContinue | Out-Null
}
Write-Host "IIS features enabled." -ForegroundColor Green

# ── 2. ASP.NET Core Hosting Bundle (ANCM v2) ────────────────
$ancmPath = "C:\Program Files\IIS\Asp.Net Core Module\V2\aspnetcorev2.dll"
if (Test-Path $ancmPath) {
    Write-Host "==> ASP.NET Core Hosting Bundle already installed, skipping." -ForegroundColor Yellow
} else {
    Write-Host "==> Downloading + installing ASP.NET Core 8 Hosting Bundle..." -ForegroundColor Cyan
    $installer = "$env:TEMP\dotnet-hosting-8-win.exe"
    Invoke-WebRequest -Uri "https://aka.ms/dotnet/8.0/dotnet-hosting-win.exe" -OutFile $installer -UseBasicParsing
    Start-Process -FilePath $installer -ArgumentList "/quiet", "/install", "/norestart" -Wait
    Remove-Item $installer -ErrorAction SilentlyContinue
    Write-Host "Hosting Bundle installed." -ForegroundColor Green
}

# ── 3. IIS sites + app pools (Staging + Production) ─────────
Import-Module WebAdministration -ErrorAction Stop

$environments = @(
    @{ Name = "TodoApi-Staging"; Port = 8081; Path = "C:\inetpub\wwwroot\TodoApi-Staging" },
    @{ Name = "TodoApi";         Port = 80;   Path = "C:\inetpub\wwwroot\TodoApi" }
)

$default = Get-Website -Name "Default Web Site" -ErrorAction SilentlyContinue
if ($default) {
    Stop-Website -Name "Default Web Site" -ErrorAction SilentlyContinue
    Remove-Website -Name "Default Web Site" -ErrorAction SilentlyContinue
    Write-Host "Removed 'Default Web Site' (avoids port 80 conflict)." -ForegroundColor Yellow
}

foreach ($env in $environments) {
    $name = $env.Name; $port = $env.Port; $path = $env.Path

    New-Item -ItemType Directory -Force -Path $path | Out-Null

    if (-not (Test-Path "IIS:\AppPools\$name")) {
        New-WebAppPool -Name $name
        Set-ItemProperty "IIS:\AppPools\$name" managedRuntimeVersion ""
        Set-ItemProperty "IIS:\AppPools\$name" startMode "AlwaysRunning"
        Write-Host "App pool '$name' created." -ForegroundColor Green
    } else {
        Write-Host "App pool '$name' already exists, skipping." -ForegroundColor Yellow
    }

    if (-not (Get-Website -Name $name -ErrorAction SilentlyContinue)) {
        New-Website -Name $name -PhysicalPath $path -ApplicationPool $name -Port $port -Force
        Write-Host "Website '$name' created on port $port." -ForegroundColor Green
    } else {
        Write-Host "Website '$name' already exists." -ForegroundColor Yellow
    }

    $acl  = Get-Acl $path
    $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        "IIS AppPool\$name", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")
    $acl.SetAccessRule($rule)
    Set-Acl -Path $path -AclObject $acl

    Start-WebAppPool -Name $name -ErrorAction SilentlyContinue
    Start-Website -Name $name -ErrorAction SilentlyContinue
}

# ── 4. Reset IIS to pick up ANCM ────────────────────────────
Write-Host "==> Running iisreset..." -ForegroundColor Cyan
iisreset | Out-Null

# ── 5. Summary ───────────────────────────────────────────────
Write-Host ""
Write-Host "=== Setup complete ===" -ForegroundColor Green
Get-Website | Select-Object Name, State, PhysicalPath, @{n='Port';e={($_.Bindings.Collection | Select-Object -First 1).bindingInformation}}
Write-Host ""
Write-Host "Staging: http://localhost:8081   Production: http://localhost:80" -ForegroundColor Cyan
Write-Host "Next: register the self-hosted runner (01_install_runner.ps1) and push to GitHub." -ForegroundColor Cyan
