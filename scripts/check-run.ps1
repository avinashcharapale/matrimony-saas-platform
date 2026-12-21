$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

$ghCommand = Get-Command gh -ErrorAction SilentlyContinue
if ($null -eq $ghCommand) {
  'FAIL - gh CLI available'
  exit 1
}
'PASS - gh CLI available'

$runRaw = gh run list --workflow build-images.yml --limit 1 --json databaseId,conclusion,status,headBranch,event 2>$null
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($runRaw)) {
  'FAIL - latest workflow run lookup'
  exit 1
}
$runs = @($runRaw | ConvertFrom-Json)
if ($runs.Count -eq 0) {
  'FAIL - latest workflow run lookup'
  exit 1
}
$run = $runs[0]
"PASS - latest workflow run lookup ($($run.databaseId))"

$jobsRaw = gh run view $run.databaseId --json jobs 2>$null
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($jobsRaw)) {
  "FAIL - job list for run $($run.databaseId)"
  exit 1
}
$jobs = @(($jobsRaw | ConvertFrom-Json).jobs)
if ($jobs.Count -eq 0) {
  "FAIL - job list for run $($run.databaseId)"
  exit 1
}

$failed = $false
foreach ($job in $jobs) {
  if ($job.conclusion -eq 'success') {
    "PASS - $($job.name): success"
  }
  else {
    "FAIL - $($job.name): $($job.conclusion)"
    $failed = $true
  }
}

if ($failed) { exit 1 }
