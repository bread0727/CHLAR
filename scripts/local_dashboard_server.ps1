param(
  [int]$Port = 8727,
  [string]$ProjectDir = (Split-Path $PSScriptRoot -Parent),
  [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'

# 1. If our AR Local Sync Dashboard is ALREADY running, simply open it in the browser!
foreach ($h in @("http://127.0.0.1:$Port", "http://localhost:$Port")) {
  try {
    $probe = Invoke-RestMethod -Uri "$h/api/status" -TimeoutSec 1 -ErrorAction Stop
    if ($probe -and $probe.mode -eq 'local-studio') {
      Write-Host "Allied Railways Dashboard is already running at $h/ — opening browser!" -ForegroundColor Green
      Start-Process "$h/"
      exit 0
    }
  } catch {}
}

# 2. Otherwise bind cleanly, automatically stepping to the next free port if something else holds $Port!
$listener = $null
$prefix = ""
for ($tryPort = $Port; $tryPort -le ($Port + 20); $tryPort++) {
  $cand = New-Object System.Net.HttpListener
  $candPrefix = "http://127.0.0.1:$tryPort/"
  $cand.Prefixes.Add($candPrefix)
  try {
    $cand.Start()
    $listener = $cand
    $prefix = $candPrefix
    break
  } catch {
    try { $cand.Close() } catch {}
  }
}
if (-not $listener) {
  Write-Error "Could not bind any port from $Port to $($Port + 20)."
  exit 1
}

$syncProc = $null
$syncLog  = Join-Path $ProjectDir 'sync_last.log'
$envFile  = Join-Path $ProjectDir '.env.local'

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " Allied Railways Local Sync Dashboard running at:" -ForegroundColor Green
Write-Host "   $prefix" -ForegroundColor Yellow
Write-Host " Keep this window open while using the 1-Click Sync button." -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Cyan

if (-not $NoBrowser) { Start-Process $prefix }

function Get-Mime([string]$path) {
  switch ([System.IO.Path]::GetExtension($path).ToLowerInvariant()) {
    '.html' { 'text/html; charset=utf-8' }
    '.json' { 'application/json; charset=utf-8' }
    '.png'  { 'image/png' }
    '.css'  { 'text/css; charset=utf-8' }
    '.js'   { 'application/javascript; charset=utf-8' }
    default { 'application/octet-stream' }
  }
}

function Send-Json($res, $obj, [int]$code = 200) {
  $json = $obj | ConvertTo-Json -Depth 4
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $res.StatusCode = $code
  $res.ContentType = 'application/json; charset=utf-8'
  $res.ContentLength64 = $bytes.Length
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
  $res.OutputStream.Close()
}

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $req = $ctx.Request
    $res = $ctx.Response
    $res.Headers.Add('Cache-Control', 'no-store')
    $path = $req.Url.AbsolutePath

    try {
      if ($path -eq '/api/status') {
        $running = ($null -ne $syncProc -and -not $syncProc.HasExited)
        $hasEnv = (Test-Path $envFile) -or (-not [string]::IsNullOrWhiteSpace($env:AR_SUPABASE_URL))
        Send-Json $res @{ ok = $true; mode = 'local-studio'; hasEnv = $hasEnv; running = $running }
        continue
      }

      if ($path -eq '/api/save-env' -and $req.HttpMethod -eq 'POST') {
        $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
        $body = $sr.ReadToEnd() | ConvertFrom-Json
        $sr.Close()
        if ([string]::IsNullOrWhiteSpace($body.url) -or [string]::IsNullOrWhiteSpace($body.key)) {
          Send-Json $res @{ ok = $false; error = 'Missing url or key' } 400
          continue
        }
        $lines = @(
          "AR_SUPABASE_URL=$($body.url.Trim())",
          "AR_SUPABASE_ANON_KEY=$($body.key.Trim())"
        )
        Set-Content -Path $envFile -Value $lines -Encoding UTF8
        Send-Json $res @{ ok = $true }
        continue
      }

      if ($path -eq '/api/sync' -and $req.HttpMethod -eq 'POST') {
        if ($null -ne $syncProc -and -not $syncProc.HasExited) {
          Send-Json $res @{ ok = $false; error = 'Sync already running' } 409
          continue
        }
        $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
        $raw = $sr.ReadToEnd()
        $sr.Close()
        $force = $false
        if ($raw) {
          try { $parsed = $raw | ConvertFrom-Json; $force = [bool]$parsed.forceAll } catch {}
        }
        if (Test-Path $syncLog) { Remove-Item $syncLog -Force }
        $scriptPath = Join-Path $PSScriptRoot 'sync_and_push.ps1'
        $argStr = "-ExecutionPolicy Bypass -File `"$scriptPath`""
        if ($force) { $argStr += ' -ForceAll' }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = 'powershell.exe'
        $psi.Arguments = "$argStr *> `"$syncLog`""
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.Arguments = "-ExecutionPolicy Bypass -Command `"& '$scriptPath' $(if($force){'-ForceAll'}else{''}) *>&1 | Out-File -FilePath '$syncLog' -Encoding UTF8`""
        $syncProc = [System.Diagnostics.Process]::Start($psi)
        Send-Json $res @{ ok = $true; started = $true }
        continue
      }

      if ($path -eq '/api/sync-status') {
        $running = ($null -ne $syncProc -and -not $syncProc.HasExited)
        $exitCode = if ($null -ne $syncProc -and $syncProc.HasExited) { $syncProc.ExitCode } else { $null }
        $logTxt = ''
        if (Test-Path $syncLog) {
          try {
            $fs = [System.IO.File]::Open($syncLog, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
            $srLog = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
            $logTxt = [string]$srLog.ReadToEnd()
            $srLog.Close()
            $fs.Close()
          } catch {}
        }
        Send-Json $res @{ running = $running; exitCode = $exitCode; log = [string]$logTxt }
        continue
      }

      if ($path -eq '/api/pillar-generate' -and $req.HttpMethod -eq 'POST') {
        $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
        $rawBody = $sr.ReadToEnd()
        $sr.Close()
        $body = $rawBody | ConvertFrom-Json

        $stylePath = Join-Path $ProjectDir 'data\station_styles.json'
        $hiraPath  = Join-Path $ProjectDir 'data\hiragana.json'
        $gitRepo   = 'C:\Users\user\Documents\GitHub\CHLAR'

        # Load existing station_styles.json into ordered dictionary
        $styleObj = Get-Content $stylePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $styleDict = [ordered]@{}
        foreach ($p in $styleObj.PSObject.Properties) {
          $styleDict[$p.Name] = [ordered]@{ pillarBg = [string]$p.Value.pillarBg }
        }

        $targetStations = New-Object System.Collections.Generic.List[string]
        if ($body.station -and $body.color) {
          $stName = ([string]$body.station).Trim()
          $colVal = ([string]$body.color).Trim().ToUpperInvariant()
          if ($colVal -notmatch '^#[0-9A-F]{6}$') {
            Send-Json $res @{ ok = $false; error = "Invalid hex color: $colVal" } 400
            continue
          }
          $styleDict[$stName] = [ordered]@{ pillarBg = $colVal }
          $targetStations.Add($stName)
        }
        if ($body.styles) {
          foreach ($sp in $body.styles.PSObject.Properties) {
            $stName = $sp.Name.Trim()
            $colVal = ([string]$sp.Value).Trim().ToUpperInvariant()
            if ($colVal -match '^#[0-9A-F]{6}$') {
              $styleDict[$stName] = [ordered]@{ pillarBg = $colVal }
              if (-not $targetStations.Contains($stName)) { $targetStations.Add($stName) }
            }
          }
        }

        $hiraChanged = $false
        if ($body.hiragana) {
          $hiraObj = Get-Content $hiraPath -Raw -Encoding UTF8 | ConvertFrom-Json
          $hiraDict = [ordered]@{}
          foreach ($hp in $hiraObj.PSObject.Properties) { $hiraDict[$hp.Name] = [string]$hp.Value }
          foreach ($ep in $body.hiragana.PSObject.Properties) {
            $hiraDict[$ep.Name.Trim()] = ([string]$ep.Value).Trim()
            $hiraChanged = $true
            if (-not $targetStations.Contains($ep.Name.Trim())) { $targetStations.Add($ep.Name.Trim()) }
          }
          if ($hiraChanged) {
            [System.IO.File]::WriteAllText($hiraPath, ($hiraDict | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding $false))
          }
        }

        if ($targetStations.Count -eq 0) {
          Send-Json $res @{ ok = $false; error = 'No station specified' } 400
          continue
        }

        [System.IO.File]::WriteAllText($stylePath, ($styleDict | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding $false))

        # Fast-render ONLY the affected station(s)' 1x2 pillar PNGs across all AR lines!
        $renderScript = Join-Path $PSScriptRoot 'render_signage.ps1'
        $outLines = & $renderScript -StationPillarOnly ($targetStations.ToArray()) 2>&1
        $relFiles = New-Object System.Collections.Generic.List[string]
        foreach ($ol in @($outLines)) {
          $s = [string]$ol
          if ($s.StartsWith('PILLAR_FILE:')) { $relFiles.Add($s.Substring(12).Trim()) }
        }

        $doUpload = [bool]$body.upload
        $commitId = ''
        if ($doUpload) {
          if (-not (Test-Path $gitRepo)) {
            Send-Json $res @{ ok = $false; error = "Git repo not found at $gitRepo" } 500
            continue
          }
          $gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -First 1).Source
          if (-not $gitExe) {
            $ghdGit = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
            if ($ghdGit) { $gitExe = $ghdGit.FullName }
          }
          if (-not $gitExe) {
            Send-Json $res @{ ok = $false; error = 'git executable not found' } 500
            continue
          }

          $toAdd = New-Object System.Collections.Generic.List[string]
          Copy-Item -Force $stylePath (Join-Path $gitRepo 'data\station_styles.json')
          $toAdd.Add('data/station_styles.json')
          if ($hiraChanged) {
            Copy-Item -Force $hiraPath (Join-Path $gitRepo 'data\hiragana.json')
            $toAdd.Add('data/hiragana.json')
          }
          foreach ($rf in $relFiles) {
            $srcF = Join-Path $ProjectDir ($rf -replace '/', '\')
            $dstF = Join-Path $gitRepo ($rf -replace '/', '\')
            $dstDir = Split-Path $dstF -Parent
            if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Force -Path $dstDir | Out-Null }
            if (Test-Path $srcF) {
              Copy-Item -Force $srcF $dstF
              $toAdd.Add($rf)
            }
          }

          $addArgs = @('-C', $gitRepo, 'add') + $toAdd.ToArray()
          & $gitExe @addArgs | Out-Null
          $stPorc = & $gitExe -C $gitRepo status --porcelain
          if ($stPorc) {
            $label = if ($targetStations.Count -eq 1) { $targetStations[0] } else { "$($targetStations.Count) stations" }
            & $gitExe -C $gitRepo commit -m "Custom station pillar style: $label" | Out-Null
            if ($LASTEXITCODE -ne 0) {
              Send-Json $res @{ ok = $false; error = 'git commit failed' } 500
              continue
            }
            & $gitExe -C $gitRepo push origin main | Out-Null
            if ($LASTEXITCODE -ne 0) {
              Send-Json $res @{ ok = $false; error = 'git push failed' } 500
              continue
            }
            $commitId = (& $gitExe -C $gitRepo rev-parse --short HEAD | Out-String).Trim()
          }
        }

        Send-Json $res @{
          ok = $true
          uploaded = $doUpload
          stations = $targetStations.ToArray()
          count = $relFiles.Count
          files = $relFiles.ToArray()
          commit = $commitId
        }
        continue
      }

      # Static file serving
      $rel = if ($path -eq '/' -or [string]::IsNullOrWhiteSpace($path)) { 'index.html' } else { $path.TrimStart('/') -replace '/', '\' }
      $full = [System.IO.Path]::GetFullPath((Join-Path $ProjectDir $rel))
      if (-not $full.StartsWith([System.IO.Path]::GetFullPath($ProjectDir), [System.StringComparison]::OrdinalIgnoreCase)) {
        $res.StatusCode = 403; $res.Close(); continue
      }
      if (Test-Path $full -PathType Leaf) {
        $bytes = [System.IO.File]::ReadAllBytes($full)
        $res.StatusCode = 200
        $res.ContentType = Get-Mime $full
        $res.ContentLength64 = $bytes.Length
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
        $res.OutputStream.Close()
      } else {
        $res.StatusCode = 404; $res.Close()
      }
    } catch {
      try { Send-Json $res @{ ok = $false; error = $_.Exception.Message } 500 } catch { try { $res.Close() } catch {} }
    }
  }
} finally {
  $listener.Stop()
}
