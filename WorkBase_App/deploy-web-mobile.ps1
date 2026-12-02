$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$flutterProject = Join-Path $repoRoot 'softwave  MOBIE APP\untitled'
$target = Join-Path $repoRoot 'StationOp.API\StationOp.API\wwwroot'
$keptDirectories = @('uploads')

Push-Location $flutterProject
try {
    flutter build web --release --base-href / --pwa-strategy none
}
finally {
    Pop-Location
}

New-Item -ItemType Directory -Path $target -Force | Out-Null
Get-ChildItem -LiteralPath $target -Force |
    Where-Object { $keptDirectories -notcontains $_.Name } |
    Remove-Item -Recurse -Force
Copy-Item -Path (Join-Path $flutterProject 'build\web\*') -Destination $target -Recurse -Force

Write-Host "Flutter Web Mobile production build deployed to: $target"
Write-Host 'URL: https://<ten-mien-cua-ban>:7290/'
Write-Host 'HTTPS requires HttpsCert:Password to be configured by environment variable or user secrets.'
