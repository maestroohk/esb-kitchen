<#
  Starts the ESB Kitchen learning lab.
  - Creates .env with fresh random passwords (first run only).
  - Starts Gitea and creates the 'kitchen' user and the 'kitchen/esb' repository Karavan needs.
  - Starts everything else and waits until Karavan and API Manager answer.
  Run from this folder:  powershell -ExecutionPolicy Bypass -File .\setup.ps1
#>
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function New-Secret { -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 24 | ForEach-Object { [char]$_ }) }
function Get-EnvValue($name) { ((Get-Content .env | Where-Object { $_ -like "$name=*" }) -split '=', 2)[1] }
function Wait-Http($url, $label, $seconds) {
    Write-Host "Waiting for $label ..." -NoNewline
    $deadline = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $deadline) {
        $code = & curl.exe -sk -o NUL -m 5 -w "%{http_code}" $url
        if ("$code" -match '^[23]') { Write-Host " ready"; return }
        Start-Sleep 3; Write-Host "." -NoNewline
    }
    throw "$label did not become ready within $seconds s"
}

docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker is not running. Start Docker Desktop first." }

if (-not (Test-Path .env)) {
    @(
        "PLATFORM_PASSWORD=$(New-Secret)"
        "GITEA_PASSWORD=$(New-Secret)"
        "KARAVAN_DATASOURCE_USERNAME=karavan"
        "KARAVAN_DATASOURCE_PASSWORD=$(New-Secret)"
    ) | Set-Content .env -Encoding ascii
    Write-Host "Created .env with new random passwords (keep this file private)."
}
$giteaPassword = Get-EnvValue 'GITEA_PASSWORD'

Write-Host "Pulling images (first run downloads about 4 GB) ..."
docker compose pull --quiet
if ($LASTEXITCODE -ne 0) { throw "docker compose pull failed" }

docker compose up -d gitea
Wait-Http "http://localhost:13000/api/v1/version" "Gitea" 180

$users = docker exec -u git kitchen-gitea gitea admin user list 2>$null
if (-not ($users | Select-String -Pattern '\skitchen\s')) {
    docker exec -u git kitchen-gitea gitea admin user create --username kitchen --password $giteaPassword --email kitchen@lab.local --admin --must-change-password=false | Out-Null
    Write-Host "Created Gitea user 'kitchen'."
}
$pair = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("kitchen:$giteaPassword"))
$repoStatus = & curl.exe -s -o NUL -w "%{http_code}" -H "Authorization: Basic $pair" "http://localhost:13000/api/v1/repos/kitchen/esb"
if ($repoStatus -ne '200') {
    $body = '{"name":"esb","auto_init":true,"default_branch":"main","private":false}'
    $bodyFile = Join-Path $env:TEMP 'kitchen-repo.json'
    [IO.File]::WriteAllText($bodyFile, $body)
    $created = & curl.exe -s -o NUL -w "%{http_code}" -H "Authorization: Basic $pair" -H "Content-Type: application/json" --data-binary "@$bodyFile" "http://localhost:13000/api/v1/user/repos"
    Remove-Item $bodyFile -ErrorAction SilentlyContinue
    if ($created -ne '201') { throw "Could not create Gitea repository kitchen/esb (HTTP $created)" }
    Write-Host "Created Gitea repository kitchen/esb (the shared integration repository)."
}

docker compose up -d
Wait-Http "http://localhost:18080/public/readiness" "Karavan" 300
Wait-Http "https://localhost:9443/publisher" "WSO2 API Manager" 400

Write-Host ""
Write-Host "Lab is up:"
Write-Host "  Karavan          http://localhost:18080   (users: developer / admin)"
Write-Host "  Gitea (Git)      http://localhost:13000/kitchen/esb"
Write-Host "  Menu service     http://localhost:18089/api/menu/items/ITM1001"
Write-Host "  API Manager      https://localhost:9443/publisher   (lab login admin / admin)"
Write-Host "  API gateway      https://localhost:8243"
Write-Host ""
Write-Host "Karavan password: the PLATFORM_PASSWORD line in $PSScriptRoot\.env"
Write-Host "Next: apply the Karavan template fix described in README.md."
