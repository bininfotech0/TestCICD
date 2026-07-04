# ============================================================
# 02_setup_iis.ps1
# Run as Administrator.  Installs IIS features, creates the
# IIS site and app pool for an ASP.NET Core app.
# ============================================================

# ---- EDIT THESE ----
$SITE_NAME     = "MyApp"
$SITE_PORT     = 80                          # change to 443 + binding if using HTTPS
$SITE_PATH     = "C:\inetpub\wwwroot\MyApp"  # where deploy script will copy files
$APP_POOL_NAME = "MyAppPool"
# ---------------------

# 1. Enable IIS + required Windows features
$features = @(
    "IIS-WebServerRole",
    "IIS-WebServer",
    "IIS-CommonHttpFeatures",
    "IIS-StaticContent",
    "IIS-DefaultDocument",
    "IIS-HttpErrors",
    "IIS-HttpRedirect",
    "IIS-ApplicationDevelopment",
    "IIS-CGI",
    "IIS-ISAPIExtensions",
    "IIS-ISAPIFilter",
    "IIS-NetFxExtensibility45",
    "IIS-ASPNET45",
    "IIS-HealthAndDiagnostics",
    "IIS-HttpLogging",
    "IIS-Security",
    "IIS-RequestFiltering",
    "IIS-Performance",
    "IIS-HttpCompressionStatic",
    "IIS-WebServerManagementTools",
    "IIS-ManagementConsole",
    "NetFx4Extended-ASPNET45",
    "IIS-ApplicationInit"       # needed for app warm-up / rapid fail protection
)

Write-Host "Installing IIS features..."
foreach ($f in $features) {
    Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction SilentlyContinue | Out-Null
}

# 2. Remind user to install ASP.NET Core Hosting Bundle (if not already done)
Write-Host ""
Write-Host "ACTION REQUIRED: Download and install the ASP.NET Core Hosting Bundle:" -ForegroundColor Yellow
Write-Host "  https://dotnet.microsoft.com/en-us/download/dotnet" -ForegroundColor Cyan
Write-Host "  (matches your app's target framework, e.g. .NET 8 Hosting Bundle)" -ForegroundColor Cyan
Write-Host "  After installing, run:  iisreset" -ForegroundColor Yellow
Write-Host ""

# 3. Import WebAdministration module
Import-Module WebAdministration -ErrorAction Stop

# 4. Create deployment folder
New-Item -ItemType Directory -Force -Path $SITE_PATH | Out-Null

# 5. Create Application Pool (No Managed Code = correct for ASP.NET Core)
if (-not (Test-Path "IIS:\AppPools\$APP_POOL_NAME")) {
    New-WebAppPool -Name $APP_POOL_NAME
    Set-ItemProperty "IIS:\AppPools\$APP_POOL_NAME" managedRuntimeVersion ""   # No Managed Code
    Set-ItemProperty "IIS:\AppPools\$APP_POOL_NAME" startMode "AlwaysRunning"  # optional warm-up
    Write-Host "App pool '$APP_POOL_NAME' created." -ForegroundColor Green
} else {
    Write-Host "App pool '$APP_POOL_NAME' already exists, skipping." -ForegroundColor Yellow
}

# 6. Remove default website if on port 80 (prevents binding conflict)
$default = Get-Website -Name "Default Web Site" -ErrorAction SilentlyContinue
if ($default -and $SITE_PORT -eq 80) {
    Stop-Website  -Name "Default Web Site" -ErrorAction SilentlyContinue
    Remove-Website -Name "Default Web Site" -ErrorAction SilentlyContinue
    Write-Host "Removed 'Default Web Site' (port 80 conflict avoided)." -ForegroundColor Yellow
}

# 7. Create IIS website
if (-not (Get-Website -Name $SITE_NAME -ErrorAction SilentlyContinue)) {
    New-Website -Name $SITE_NAME `
                -PhysicalPath $SITE_PATH `
                -ApplicationPool $APP_POOL_NAME `
                -Port $SITE_PORT `
                -Force
    Write-Host "Website '$SITE_NAME' created on port $SITE_PORT." -ForegroundColor Green
} else {
    Write-Host "Website '$SITE_NAME' already exists." -ForegroundColor Yellow
}

# 8. Grant IIS AppPool identity write access to the site folder
$acl  = Get-Acl $SITE_PATH
$rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
    "IIS AppPool\$APP_POOL_NAME", "FullControl",
    "ContainerInherit,ObjectInherit", "None", "Allow")
$acl.SetAccessRule($rule)
Set-Acl -Path $SITE_PATH -AclObject $acl
Write-Host "Permissions granted to 'IIS AppPool\$APP_POOL_NAME' on $SITE_PATH" -ForegroundColor Green

# 9. Start everything
Start-WebAppPool -Name $APP_POOL_NAME -ErrorAction SilentlyContinue
Start-Website    -Name $SITE_NAME    -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "IIS setup complete.  Browse: http://localhost:$SITE_PORT" -ForegroundColor Cyan
Write-Host "Remember to install the .NET Hosting Bundle and run 'iisreset' before first deploy." -ForegroundColor Yellow
