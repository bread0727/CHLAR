param(
  [switch]$ForceAll,
  [string]$ProjectDir = (Split-Path $PSScriptRoot -Parent),
  [string]$GitRepoDir = 'C:\Users\user\Documents\GitHub\CHLAR'
)

$ErrorActionPreference = 'Stop'

# Ensure UTF-8 BOM on PS scripts invoked by Windows PowerShell 5.1 so CJK literals never corrupt!
function Ensure-Utf8Bom([string]$path) {
  if (-not (Test-Path $path)) { return }
  $bytes = [System.IO.File]::ReadAllBytes($path)
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { return }
  $txt = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
  [System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($true)))
  Write-Output "Restored UTF-8 BOM on $path"
}

# Load local-only .env.local if present (NEVER committed to Git!)
$envFile = Join-Path $ProjectDir '.env.local'
if (Test-Path $envFile) {
  Get-Content $envFile -Encoding UTF8 | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith('#') -and $line -match '^([^=]+)=(.*)$') {
      $k = $matches[1].Trim()
      $v = $matches[2].Trim().Trim('"').Trim("'")
      if (-not [Environment]::GetEnvironmentVariable($k)) {
        [Environment]::SetEnvironmentVariable($k, $v, 'Process')
      }
    }
  }
}

if ([string]::IsNullOrWhiteSpace($env:AR_SUPABASE_URL) -or [string]::IsNullOrWhiteSpace($env:AR_SUPABASE_ANON_KEY)) {
  Write-Error "Missing AR_SUPABASE_URL / AR_SUPABASE_ANON_KEY. Please save them in the Dashboard (Database tab) or in .env.local first."
}

Write-Output "[1/4] Reading live railway database (Supabase)..."
$syncDbScript = Join-Path $PSScriptRoot 'sync_database.ps1'
Ensure-Utf8Bom $syncDbScript
& $syncDbScript -OutFile (Join-Path $ProjectDir 'data\ar_network.json')

Write-Output "[2/4] Rendering updated Allied Railways HD signage..."
$renderScript = Join-Path $PSScriptRoot 'render_signage.ps1'
Ensure-Utf8Bom $renderScript
$renderParams = @{ AllLines = $true }
if (-not $ForceAll) { $renderParams['ChangedOnly'] = $true }
& $renderScript @renderParams

if (-not (Test-Path $GitRepoDir)) {
  Write-Error "Local GitHub clone not found at $GitRepoDir"
}

# Locate git (system PATH or GitHub Desktop bundled git)
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $gitExe) {
  $ghdGit = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
  if ($ghdGit) { $gitExe = $ghdGit.FullName }
}
if (-not $gitExe) { Write-Output "ERROR: Git executable not found."; exit 1 }

Write-Output "[3/4] Syncing files into local GitHub repo ($GitRepoDir)..."
$ErrorActionPreference = 'Continue'
& $gitExe -C $GitRepoDir pull --rebase --autostash origin main 2>&1 | ForEach-Object { Write-Output "$_" }
if ($LASTEXITCODE -ne 0) { Write-Output "ERROR: pre-sync git pull --rebase failed ($LASTEXITCODE)"; exit 1 }
& robocopy (Join-Path $ProjectDir 'data')  (Join-Path $GitRepoDir 'data')  /MIR /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -gt 7) { Write-Output "ERROR: robocopy data failed ($LASTEXITCODE)"; exit 1 }
& robocopy (Join-Path $ProjectDir 'signs') (Join-Path $GitRepoDir 'signs') /MIR /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -gt 7) { Write-Output "ERROR: robocopy signs failed ($LASTEXITCODE)"; exit 1 }
Copy-Item (Join-Path $ProjectDir 'index.html') (Join-Path $GitRepoDir 'index.html') -Force
Copy-Item (Join-Path $ProjectDir 'README.md')  (Join-Path $GitRepoDir 'README.md')  -Force
Copy-Item (Join-Path $PSScriptRoot 'render_signage.ps1') (Join-Path $GitRepoDir 'scripts\render_signage.ps1') -Force
Copy-Item (Join-Path $PSScriptRoot 'sync_database.ps1')  (Join-Path $GitRepoDir 'scripts\sync_database.ps1')  -Force

Write-Output "[4/4] Checking Git changes & pushing to GitHub..."
$status = & $gitExe -C $GitRepoDir status --porcelain 2>&1
if (-not $status) {
  Write-Output "ALL UP TO DATE! Database had no new changes since last upload."
  exit 0
}

& $gitExe -C $GitRepoDir add data signs index.html README.md scripts/render_signage.ps1 scripts/sync_database.ps1 2>&1 | ForEach-Object { Write-Output "$_" }
if ($LASTEXITCODE -ne 0) { Write-Output "ERROR: git add failed ($LASTEXITCODE)"; exit 1 }
$ts = (Get-Date).ToString('yyyy-MM-dd HH:mm')
& $gitExe -C $GitRepoDir commit -m "Auto-sync AR signage from live database ($ts)" 2>&1 | ForEach-Object { Write-Output "$_" }
if ($LASTEXITCODE -ne 0) { Write-Output "ERROR: git commit failed ($LASTEXITCODE)"; exit 1 }
& $gitExe -C $GitRepoDir pull --rebase --autostash origin main 2>&1 | ForEach-Object { Write-Output "$_" }
if ($LASTEXITCODE -ne 0) { Write-Output "ERROR: git pull --rebase failed ($LASTEXITCODE)"; exit 1 }
& $gitExe -C $GitRepoDir push origin main 2>&1 | ForEach-Object { Write-Output "$_" }
if ($LASTEXITCODE -ne 0) { Write-Output "ERROR: git push failed ($LASTEXITCODE)"; exit 1 }
Write-Output "SUCCESS! Updated signs & dashboard are now live on GitHub (bread0727/CHLAR)."
exit 0
