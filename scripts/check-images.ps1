$ErrorActionPreference = 'Continue'
$services = @('gateway', 'billing', 'chat', 'identity', 'match', 'notification', 'profile', 'subscription', 'tenant')
$failed = $false

$ghCommand = Get-Command gh -ErrorAction SilentlyContinue
if ($null -eq $ghCommand) {
  'FAIL - gh CLI available'
  'FAIL - Docker login via gh auth token'
  foreach ($service in $services) { "FAIL - $service arm64 manifest" }
  exit 1
}
'PASS - gh CLI available'

$owner = (gh api user --jq .login 2>$null).Trim().ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($owner)) {
  'FAIL - gh owner lookup'
  'FAIL - Docker login via gh auth token'
  foreach ($service in $services) { "FAIL - $service arm64 manifest" }
  exit 1
}
"PASS - gh owner lookup ($owner)"

$token = gh auth token 2>$null
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($token)) {
  'FAIL - Docker login via gh auth token'
  $failed = $true
}
else {
  $token | docker login ghcr.io -u $owner --password-stdin
  if ($LASTEXITCODE -eq 0) {
    'PASS - Docker login via gh auth token'
  }
  else {
    'FAIL - Docker login via gh auth token'
    $failed = $true
  }
}

foreach ($service in $services) {
  $reference = "ghcr.io/$owner/app-$service`:latest"
  $raw = docker manifest inspect $reference 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) {
    "FAIL - $service arm64 manifest"
    $failed = $true
    continue
  }
  try {
    $manifest = $raw | ConvertFrom-Json
    $architectures = @($manifest.manifests | ForEach-Object { $_.platform.architecture })
  }
  catch {
    $architectures = @()
  }
  if ($architectures -contains 'arm64') {
    "PASS - $service arm64 manifest"
  }
  else {
    "FAIL - $service arm64 manifest"
    $failed = $true
  }
}

if ($failed) { exit 1 }
