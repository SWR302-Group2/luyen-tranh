$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$kubeconfig = Join-Path $PSScriptRoot '.env.kubeconfig'

if (!(Test-Path -LiteralPath $kubeconfig)) {
    throw 'Create the kind cluster with --kubeconfig k8s/.env.kubeconfig first.'
}

function Invoke-LuyenTranhKube {
    $input | rtk proxy kubectl --kubeconfig $kubeconfig --context kind-luyen-tranh -n luyen-tranh @args
    if ($LASTEXITCODE -ne 0) { throw "kubectl failed ($LASTEXITCODE): $($args -join ' ')" }
}

Invoke-LuyenTranhKube get node luyen-tranh-control-plane -o name

$backend = Join-Path $projectRoot 'backend'
$frontend = Join-Path $projectRoot 'frontend'
rtk proxy docker --context desktop-linux build -t luyen-tranh-api:local $backend
if ($LASTEXITCODE -ne 0) { throw 'API image build failed.' }
rtk proxy docker --context desktop-linux build --target migration -t luyen-tranh-migration:local $backend
if ($LASTEXITCODE -ne 0) { throw 'Migration image build failed.' }
rtk proxy docker --context desktop-linux build -t luyen-tranh-web:local $frontend
if ($LASTEXITCODE -ne 0) { throw 'Web image build failed.' }

$previousDockerContext = $env:DOCKER_CONTEXT
try {
    $env:DOCKER_CONTEXT = 'desktop-linux'
    rtk proxy kind load docker-image luyen-tranh-api:local luyen-tranh-migration:local luyen-tranh-web:local --name luyen-tranh
    if ($LASTEXITCODE -ne 0) { throw 'Could not load images into kind.' }
} finally {
    $env:DOCKER_CONTEXT = $previousDockerContext
}

Invoke-LuyenTranhKube create namespace luyen-tranh --dry-run=client -o json |
    Invoke-LuyenTranhKube apply --server-side -f -

if (!(Invoke-LuyenTranhKube get secret luyen-tranh --ignore-not-found -o name)) {
    if (Invoke-LuyenTranhKube get pvc data-db-0 --ignore-not-found -o name) {
        throw 'The PostgreSQL volume already exists. Restore its original Kubernetes Secret before deploying.'
    }

    $bytes = New-Object byte[] 32
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $random.GetBytes($bytes)
        $dbPassword = [BitConverter]::ToString($bytes).Replace('-', '')
        $random.GetBytes($bytes)
        $jwtSecret = [BitConverter]::ToString($bytes).Replace('-', '')
    } finally {
        $random.Dispose()
    }

    @{
        apiVersion = 'v1'
        kind = 'Secret'
        metadata = @{ name = 'luyen-tranh' }
        stringData = @{
            'postgres-password' = $dbPassword
            'api-connection' = "Host=db;Database=luyen_tranh;Username=luyen_tranh;Password=$dbPassword"
            'auth-connection' = "postgres://luyen_tranh:${dbPassword}@db:5432/luyen_tranh?sslmode=disable&search_path=auth"
            'auth-signing-key' = $jwtSecret
            'api-signing-key' = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($jwtSecret))
        }
    } | ConvertTo-Json -Depth 4 | Invoke-LuyenTranhKube create -f -
}

$dockerAssets = Join-Path $projectRoot 'docker'
Invoke-LuyenTranhKube create configmap auth-files `
    --from-file="$(Join-Path $dockerAssets 'auth-init.sql')" `
    --from-file="confirm.html=$(Join-Path $dockerAssets 'auth-email-confirm.html')" `
    --from-file="login.html=$(Join-Path $dockerAssets 'auth-email-login.html')" `
    --from-file="recovery.html=$(Join-Path $dockerAssets 'auth-email-recovery.html')" `
    --dry-run=client -o json | Invoke-LuyenTranhKube apply --server-side -f -

Invoke-LuyenTranhKube create configmap frontend-config `
    --from-file="default.conf=$(Join-Path $PSScriptRoot 'frontend.conf')" `
    --dry-run=client -o json | Invoke-LuyenTranhKube apply --server-side -f -

Invoke-LuyenTranhKube apply -f (Join-Path $PSScriptRoot 'db.yaml')
Invoke-LuyenTranhKube rollout status statefulset/db --timeout=240s

$migrationJob = Invoke-LuyenTranhKube create -f (Join-Path $PSScriptRoot 'migration.yaml') -o name
Invoke-LuyenTranhKube wait --for=condition=complete $migrationJob --timeout=190s

Invoke-LuyenTranhKube apply -f (Join-Path $PSScriptRoot 'app.yaml')
Invoke-LuyenTranhKube rollout restart deployment/api deployment/web
Invoke-LuyenTranhKube rollout status deployment/api deployment/auth deployment/mail deployment/web --timeout=240s

$appUrl = 'http://127.0.0.1:18080'
# The deployment can be ready before the Service has updated its endpoints.
$health = rtk proxy curl.exe --fail --silent --show-error --retry 8 --retry-connrefused --retry-delay 2 --retry-max-time 30 --max-time 5 "$appUrl/health"
if ($LASTEXITCODE -ne 0 -or $health -ne 'Healthy') {
    throw 'The API health check failed through the web service.'
}

$songs = Invoke-RestMethod -Uri "$appUrl/api/catalog/songs" -TimeoutSec 15
$page = Invoke-WebRequest -Uri "$appUrl/dang-nhap" -UseBasicParsing -TimeoutSec 15
if (!$songs.Count -or $page.Content -notmatch 'id="root"') {
    throw 'Smoke check failed for the seeded catalog or web routing.'
}
"Ready at $appUrl. Catalog: $($songs.Count) songs. Mailpit: http://127.0.0.1:18025"
