$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$failed = $false

$diffLines = @(git diff --name-status main)
if ($LASTEXITCODE -ne 0) {
  'FAIL - git diff versus main'
  $failed = $true
}
else {
  $unexpected = @($diffLines | Where-Object { $_ -and $_ -notmatch '^A\s' })
  if ($unexpected.Count -eq 0) {
    'PASS - no existing files modified versus main'
  }
  else {
    'FAIL - no existing files modified versus main'
    $unexpected | ForEach-Object { "  $_" }
    $failed = $true
  }
}

dotnet build 'api/MatrimonialSaaS.slnx' -c Release
if ($LASTEXITCODE -eq 0) {
  'PASS - dotnet build api/MatrimonialSaaS.slnx'
}
else {
  'FAIL - dotnet build api/MatrimonialSaaS.slnx'
  $failed = $true
}

if ($failed) { exit 1 }
