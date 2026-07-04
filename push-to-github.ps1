# Run this ONCE from C:\Users\LENOVO\Bots\TestCICD
# It swaps the pre-built .git, then pushes to GitHub.
# Before running: create the repo at https://github.com/new  (name: TestCICD, empty, no README)

Set-Location $PSScriptRoot

Write-Host "Swapping .git folder..." -ForegroundColor Cyan
Remove-Item -Recurse -Force .git -ErrorAction SilentlyContinue
Rename-Item .git_new .git

Write-Host "Setting remote to bininfotech0/TestCICD..." -ForegroundColor Cyan
git remote set-url origin https://github.com/bininfotech0/TestCICD.git 2>$null
if ($LASTEXITCODE -ne 0) {
    git remote add origin https://github.com/bininfotech0/TestCICD.git
}

Write-Host "Pushing to GitHub..." -ForegroundColor Cyan
git push -u origin main

Write-Host ""
Write-Host "Done! Visit: https://github.com/bininfotech0/TestCICD" -ForegroundColor Green
Write-Host "Actions tab will show the CI/CD pipeline on next push." -ForegroundColor Green
