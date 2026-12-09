<#
  Stops the lab.  .\teardown.ps1          keeps your work (Git repo, Karavan projects, images)
                  .\teardown.ps1 -Wipe    deletes everything, including volumes and .env
#>
param([switch]$Wipe)
Set-Location $PSScriptRoot
$dev = docker ps -a --filter "network=kitchen" --format '{{.Names}}' | Where-Object { $_ -notlike 'kitchen-*' }
foreach ($c in $dev) { docker rm -f $c | Out-Null }
if ($Wipe) {
    docker compose down -v
    Remove-Item .env -ErrorAction SilentlyContinue
    Write-Host "Lab removed, including all data."
} else {
    docker compose stop
    Write-Host "Lab stopped. Start it again with:  docker compose up -d"
}
