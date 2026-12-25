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

Write-Host "Fetching companies, lines, stations, line_stations, station_connections..."
$companies = Fetch-TableAll 'companies'
$lines     = Fetch-TableAll 'lines'
$stations  = Fetch-TableAll 'stations'
$allLS     = Fetch-TableAll 'line_stations'
$conns     = Fetch-TableAll 'station_connections'

$stMap   = @{}; foreach ($st in $stations)  { $stMap[$st.id] = $st }
$lineMap = @{}; foreach ($ln in $lines)     { $lineMap[$ln.id] = $ln }
$compMap = @{}; foreach ($c  in $companies) { $compMap[$c.id] = $c }

$arComp  = $companies | Where-Object { $_.short_code -eq 'AR' } | Select-Object -First 1
if (-not $arComp) { Write-Error "Could not find AR company in database." }

$arLines = $lines | Where-Object { $_.company_id -eq $arComp.id } | Sort-Object line_code
$out = @()
foreach ($ln in $arLines) {
  $rows = @($allLS | Where-Object { $_.line_id -eq $ln.id } | Sort-Object sequence)
  $stops = @()
  foreach ($r in $rows) {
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
    $stops += [PSCustomObject]@{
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
      interchanges    = $xch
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
  }
}

$out | ConvertTo-Json -Depth 6 | Set-Content -Path $OutFile -Encoding UTF8
Write-Host "Synced $($out.Count) Allied Railways lines to $OutFile"

# Also sync bidirectional connecting_stations.json from station_connections table
$connOutFile = Join-Path (Split-Path $OutFile -Parent) 'connecting_stations.json'
$byName = @{}
foreach ($cn in $conns) {
  $a = $stMap[$cn.station_a_id]; $b = $stMap[$cn.station_b_id]
  if (-not $a -or -not $b) { continue }
  foreach ($pair in @(@($a,$b), @($b,$a))) {
    $from = $pair[0]; $to = $pair[1]
    if (-not $byName.ContainsKey($from.name_en)) { $byName[$from.name_en] = @() }
    if (-not ($byName[$from.name_en] | Where-Object { $_.station_id -eq $to.id })) {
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
        station_id=$to.id; name_en=$to.name_en; name_zh=$to.name_zh; physical_passageway=[bool]$cn.physical_passageway; lines=$toLines
      }
    }
  }
}
$byName | ConvertTo-Json -Depth 6 | Set-Content -Path $connOutFile -Encoding UTF8
Write-Host "Synced $($byName.Count) stations with connections to $connOutFile"
