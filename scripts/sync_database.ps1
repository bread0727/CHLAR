<#
.SYNOPSIS
  Syncs Allied Railways (AR) lines, stations, and interchanges from the server's Supabase railway database
  into data/ar_network.json.
.NOTES
  Never commit API keys or tokens to GitHub. Set these environment variables in your shell before running:
    $env:AR_SUPABASE_URL      = "https://<project>.supabase.co"
    $env:AR_SUPABASE_ANON_KEY = "<anon-key>"
#>
param(
  [string]$SupabaseUrl = $env:AR_SUPABASE_URL,
  [string]$AnonKey     = $env:AR_SUPABASE_ANON_KEY,
  [string]$OutFile     = (Join-Path (Split-Path $PSScriptRoot -Parent) 'data\ar_network.json')
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($SupabaseUrl) -or [string]::IsNullOrWhiteSpace($AnonKey)) {
  Write-Error "Please set AR_SUPABASE_URL and AR_SUPABASE_ANON_KEY environment variables (or pass -SupabaseUrl and -AnonKey)."
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$headers = @{
  'apikey'        = $AnonKey
  'Authorization' = "Bearer $AnonKey"
  'Accept'        = 'application/json'
}

function Fetch-TableAll([string]$table) {
  $all = @()
  $offset = 0
  while ($true) {
    $uri = "$($SupabaseUrl.TrimEnd('/'))/rest/v1/$table`?select=*&order=id&offset=$offset&limit=1000"
    $page = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get
    if (-not $page -or $page.Count -eq 0) { break }
    $all += $page
    if ($page.Count -lt 1000) { break }
    $offset += 1000
  }
  return $all
}

Write-Host "Fetching companies, lines, stations, line_stations, branches, station_connections..."
$companies = Fetch-TableAll 'companies'
$lines     = Fetch-TableAll 'lines'
$stations  = Fetch-TableAll 'stations'
$allLS     = Fetch-TableAll 'line_stations'
$branches  = Fetch-TableAll 'branches'
$conns     = Fetch-TableAll 'station_connections'

$stMap   = @{}; foreach ($st in $stations)  { $stMap[$st.id] = $st }
$lineMap = @{}; foreach ($ln in $lines)     { $lineMap[$ln.id] = $ln }
$compMap = @{}; foreach ($c  in $companies) { $compMap[$c.id] = $c }

$arComp  = $companies | Where-Object { $_.short_code -eq 'AR' } | Select-Object -First 1
if (-not $arComp) { Write-Error "Could not find AR company in database." }

function Convert-StopRow($r, $ln) {
  $st = $stMap[$r.station_id]
  $xch = @($allLS | Where-Object { $_.station_id -eq $r.station_id -and $_.line_id -ne $ln.id } | ForEach-Object {
    $ol = $lineMap[$_.line_id]
    $oc = $compMap[$ol.company_id]
    [PSCustomObject]@{
      company    = $oc.short_code
      line_code  = $ol.line_code
      name       = $ol.name
      name_zh    = $ol.name_zh
      colour_hex = $ol.colour_hex
    }
  })
  return [PSCustomObject]@{
    sequence        = $r.sequence
    local_code      = $r.local_code
    local_name      = $r.local_name
    station_id      = $r.station_id
    code            = $st.code
    name_en         = $st.name_en
    name_zh         = $st.name_zh
    station_status  = $r.station_status
    platform_number = $r.platform_number
    level           = $r.level
    branch_id       = $r.branch_id
    interchanges    = $xch
  }
}

$arLines = $lines | Where-Object { $_.company_id -eq $arComp.id } | Sort-Object line_code
$out = @()
foreach ($ln in $arLines) {
  $lineRows = @($allLS | Where-Object { $_.line_id -eq $ln.id })
  # MAIN line stops ONLY (branch_id is null/empty) — prevents branch stops interleaving into main line!
  $mainRows = @($lineRows | Where-Object { [string]::IsNullOrWhiteSpace($_.branch_id) } | Sort-Object sequence)
  $stops = @()
  foreach ($r in $mainRows) { $stops += (Convert-StopRow $r $ln) }

  # Build clean operational branch routes from branches table!
  $lineBranches = @($branches | Where-Object { $_.line_id -eq $ln.id } | Sort-Object branch_code)
  $outBranches = @()
  foreach ($br in $lineBranches) {
    $brRows = @($lineRows | Where-Object { $_.branch_id -eq $br.id } | Sort-Object sequence)
    if ($brRows.Count -eq 0) { continue }

    $divId = [string]$br.divergence_station_id
    $divSt = if ($divId -and $stMap.ContainsKey($divId)) { $stMap[$divId] } else { $null }
    $divIdx = -1
    for ($mi = 0; $mi -lt $stops.Count; $mi++) {
      if ([string]$stops[$mi].station_id -eq $divId) { $divIdx = $mi; break }
    }

    # Branch-only stops (deduplicate divergence station if repeated as seq 1 of branch!)
    $brOnly = @()
    foreach ($brRow in $brRows) {
      if ($divId -and [string]$brRow.station_id -eq $divId) { continue }
      $brOnly += (Convert-StopRow $brRow $ln)
    }

    # Build complete ordered operational route (full_stops) for this branch!
    $fullStops = @()
    $effDir = [string]$br.divergence_direction
    if ($divIdx -ge 0 -and $stops.Count -gt 0) {
      if (-not $effDir) {
        # Attach to the longer trunk side automatically when direction is unspecified
        $effDir = if ($divIdx -ge ($stops.Count - 1 - $divIdx)) { 'UP' } else { 'DOWN' }
      }
      if ($effDir -eq 'UP') {
        $fullStops += @($stops[0..$divIdx])
        $fullStops += $brOnly
      } else {
        $revBr = @($brOnly); [array]::Reverse($revBr)
        $fullStops += $revBr
        $fullStops += @($stops[$divIdx..($stops.Count - 1)])
      }
    } else {
      $fullStops = @($brRows | ForEach-Object { Convert-StopRow $_ $ln })
    }

    $outBranches += [PSCustomObject]@{
      branch_id             = $br.id
      branch_code           = $br.branch_code
      branch_name           = $br.branch_name
      divergence_station_id = $divId
      divergence_station_en = if ($divSt) { $divSt.name_en } else { '' }
      divergence_station_zh = if ($divSt) { $divSt.name_zh } else { '' }
      divergence_direction  = $effDir
      status                = $br.status
      colour_hex            = $br.colour_hex
      branch_stops          = $brOnly
      stops                 = $fullStops
    }
  }

  $out += [PSCustomObject]@{
    line_code        = $ln.line_code
    name             = $ln.name
    name_zh          = $ln.name_zh
    colour_hex       = $ln.colour_hex
    status           = $ln.status
    passenger_facing = $ln.passenger_facing
    stops            = $stops
    branches         = $outBranches
  }
}

$out | ConvertTo-Json -Depth 7 | Set-Content -Path $OutFile -Encoding UTF8
Write-Host "Synced $($out.Count) Allied Railways lines (with branches) to $OutFile"

# Also sync bidirectional connecting_stations.json from station_connections table
$connOutFile = Join-Path (Split-Path $OutFile -Parent) 'connecting_stations.json'
$byName = @{}
foreach ($cn in $conns) {
  $a = $stMap[$cn.station_a_id]; $b = $stMap[$cn.station_b_id]
  if (-not $a -or -not $b) { continue }
  foreach ($pair in @(@($a,$b), @($b,$a))) {
    $from = $pair[0]; $to = $pair[1]
    if (-not $byName.ContainsKey($from.name_en)) { $byName[$from.name_en] = @() }
    if (-not ($byName[$from.name_en] | Where-Object { $_.station_id -eq $to.id -and $_.from_station_id -eq $from.id })) {
      $toLines = @(); $seen = @{}
      foreach ($r in ($allLS | Where-Object { $_.station_id -eq $to.id })) {
        $ol = $lineMap[$r.line_id]
        if (-not $ol -or $ol.line_code -eq 'CO') { continue }
        $oc = $compMap[$ol.company_id]
        $k = "$($oc.short_code):$($ol.line_code)"
        if (-not $seen.ContainsKey($k)) {
          $seen[$k] = $true
          $toLines += [PSCustomObject]@{ company=$oc.short_code; line_code=$ol.line_code; name=$ol.name; name_zh=$ol.name_zh; colour_hex=$ol.colour_hex }
        }
      }
      $byName[$from.name_en] += [PSCustomObject]@{
        from_station_id=$from.id; station_id=$to.id; name_en=$to.name_en; name_zh=$to.name_zh; physical_passageway=[bool]$cn.physical_passageway; lines=$toLines
      }
    }
  }
}
$byName | ConvertTo-Json -Depth 6 | Set-Content -Path $connOutFile -Encoding UTF8
Write-Host "Synced $($byName.Count) stations with connections to $connOutFile"

# Also export non-AR lines (e.g. O5 Spring Line) so cross-company through-services render with real stops & interchanges!
$nonArOutFile = Join-Path (Split-Path $OutFile -Parent) 'non_ar_lines.json'
$nonArLines = $lines | Where-Object { $_.company_id -ne $arComp.id } | Sort-Object line_code
$nonArOut = @()
foreach ($ln in $nonArLines) {
  $co = $compMap[$ln.company_id]
  $lineRows = @($allLS | Where-Object { $_.line_id -eq $ln.id -and [string]::IsNullOrWhiteSpace($_.branch_id) } | Sort-Object sequence)
  $stops = @()
  foreach ($r in $lineRows) { $stops += (Convert-StopRow $r $ln) }
  $nonArOut += [PSCustomObject]@{
    company    = if ($co) { $co.short_code } else { '' }
    line_code  = $ln.line_code
    name       = $ln.name
    name_zh    = $ln.name_zh
    colour_hex = $ln.colour_hex
    stops      = $stops
  }
}
$nonArOut | ConvertTo-Json -Depth 6 | Set-Content -Path $nonArOutFile -Encoding UTF8
Write-Host "Synced $($nonArOut.Count) non-AR lines (incl. O5) to $nonArOutFile"
