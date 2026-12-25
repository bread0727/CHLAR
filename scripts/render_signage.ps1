param(
  [string]$DataDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'data'),
  [string]$OutDir  = (Join-Path (Split-Path $PSScriptRoot -Parent) 'signs'),
  [string[]]$Lines = @(),
  [switch]$PreviewOnly,
  [switch]$AllLines,
  [switch]$ChangedOnly,
  [switch]$WriteHashesOnly,
  [int]$MaxPlatform = 16,
  [int]$Scale = 4
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

# ---- Helpers ----
function Parse-HexColor([string]$hex) {
  if ([string]::IsNullOrWhiteSpace($hex)) { return [System.Drawing.Color]::FromArgb(128,128,128) }
  if (-not $hex.StartsWith('#')) { $hex = "#$hex" }
  return [System.Drawing.ColorTranslator]::FromHtml($hex)
}

function Get-ContrastColor([System.Drawing.Color]$c, [double]$threshold = 192) {
  $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
  if ($lum -gt $threshold) { return [System.Drawing.Color]::FromArgb(24,24,24) }
  return [System.Drawing.Color]::White
}

function Get-BadgeText([string]$company, [string]$lineCode) {
  if ($company -eq 'AR' -and $lineCode -match '^A(\d+)$') {
    return $matches[1]
  }
  return $lineCode
}

function Get-LineSortKey([string]$company, [string]$lineCode) {
  # Exact Bread ordering: AR (A1..A52, alpha, beta, delta) -> KCR -> ISR/O (O*, eta*) -> UR (U*) -> CR -> RC
  $compRank = switch ($company) {
    'AR'  { 1 }
    'KCR' { 2 }
    'ISR' { 3 }
    'O'   { 3 }
    'UR'  { 4 }
    'CR'  { 5 }
    'RC'  { 6 }
    default { 9 }
  }
  $subRank = 5
  $num = 999
  $suf = ''
  if ($lineCode -match '^A(\d+)(.*)$')       { $subRank = 1; $num = [int]$matches[1]; $suf = $matches[2] }
  elseif ($lineCode -match '^α(\d+)(.*)$')   { $subRank = 2; $num = [int]$matches[1]; $suf = $matches[2] }
  elseif ($lineCode -match '^β(\d+)(.*)$')   { $subRank = 3; $num = [int]$matches[1]; $suf = $matches[2] }
  elseif ($lineCode -match '^δ(\d+)(.*)$')   { $subRank = 4; $num = [int]$matches[1]; $suf = $matches[2] }
  elseif ($lineCode -match '^([A-Za-z]+)(\d+)(.*)$') { $subRank = 1; $num = [int]$matches[2]; $suf = $matches[3] }
  elseif ($lineCode -match '^η-?(\d+)(.*)$') { $subRank = 2; $num = [int]$matches[1]; $suf = $matches[2] }
  elseif ($lineCode -match '^ε\(?(\d+)\)?(.*)$') { $subRank = 3; $num = [int]$matches[1]; $suf = $matches[2] }
  return ('{0}-{1}-{2:D4}-{3}' -f $compRank, $subRank, $num, $suf)
}

function Sanitize-FileName([string]$s) {
  $clean = $s -replace 'α','Alpha' -replace 'β','Beta' -replace 'δ','Delta' -replace 'η','Eta'
  $clean = $clean -replace '[^A-Za-z0-9\-_]', ''
  return $clean
}

function New-SF([System.Drawing.StringAlignment]$align = [System.Drawing.StringAlignment]::Center, [System.Drawing.StringAlignment]$lineAlign = [System.Drawing.StringAlignment]::Center) {
  $sf = New-Object System.Drawing.StringFormat ([System.Drawing.StringFormat]::GenericTypographic)
  $sf.FormatFlags = [System.Drawing.StringFormatFlags]::NoClip -bor [System.Drawing.StringFormatFlags]::NoWrap
  $sf.Alignment = $align
  $sf.LineAlignment = $lineAlign
  return $sf
}

function New-Canvas([int]$tilesW, [int]$tilesH, [int]$scale) {
  $w = $tilesW * 128 * $scale
  $h = $tilesH * 128 * $scale
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  return @{ Bmp = $bmp; G = $g; W = $w; H = $h }
}

function New-RoundRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $r * 2.0
  $p.AddArc($x, $y, $d, $d, 180, 90)
  $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
  $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
  $p.CloseFigure()
  return $p
}

function New-FitFont($g, [string]$text, [string]$family, [float]$maxPx, [float]$maxWidth, [System.Drawing.FontStyle]$style = [System.Drawing.FontStyle]::Regular, [float]$minPx = 9) {
  $px = $maxPx
  $sf = [System.Drawing.StringFormat]::GenericTypographic
  while ($px -gt $minPx) {
    $f = New-Object System.Drawing.Font($family, $px, $style, [System.Drawing.GraphicsUnit]::Pixel)
    $sz = $g.MeasureString($text, $f, 99999, $sf)
    if ($sz.Width -le $maxWidth) { return $f }
    $f.Dispose()
    $px -= 1.0
  }
  return New-Object System.Drawing.Font($family, $minPx, $style, [System.Drawing.GraphicsUnit]::Pixel)
}

function Get-AscentPx([System.Drawing.Font]$font) {
  $ff = $font.FontFamily
  $style = $font.Style
  return $font.Size * ($ff.GetCellAscent($style) / [double]$ff.GetEmHeight($style))
}

function Draw-BaselineText($g, [string]$text, [System.Drawing.Font]$font, [System.Drawing.Brush]$brush, [float]$x, [float]$yBase, [System.Drawing.StringAlignment]$align = [System.Drawing.StringAlignment]::Near) {
  $asc = Get-AscentPx $font
  $sf = New-SF $align ([System.Drawing.StringAlignment]::Near)
  $g.DrawString($text, $font, $brush, [float]$x, [float]($yBase - $asc), $sf)
  $sf.Dispose()
}

function Draw-InkCentered($g, [string]$text, [string]$family, [float]$cx, [float]$cy, [float]$maxEmPx, [float]$maxW, [float]$maxH, [System.Drawing.Color]$color, [System.Drawing.FontStyle]$style = [System.Drawing.FontStyle]::Regular) {
  $ff = New-Object System.Drawing.FontFamily $family
  $sf = New-SF ([System.Drawing.StringAlignment]::Near) ([System.Drawing.StringAlignment]::Near)
  $em = $maxEmPx
  $chosenPath = $null
  $chosenBounds = [System.Drawing.RectangleF]::Empty

  while ($em -ge 7.0) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddString($text, $ff, [int]$style, [float]$em, (New-Object System.Drawing.PointF 0, 0), $sf)
    $b = $path.GetBounds()
    if ($b.Width -le $maxW -and $b.Height -le $maxH) {
      $chosenPath = $path
      $chosenBounds = $b
      break
    }
    $path.Dispose()
    $em -= 1.0
  }
  if (-not $chosenPath) {
    $chosenPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $chosenPath.AddString($text, $ff, [int]$style, [float]7.0, (New-Object System.Drawing.PointF 0, 0), $sf)
    $chosenBounds = $chosenPath.GetBounds()
  }

  $dx = $cx - ($chosenBounds.X + $chosenBounds.Width / 2.0)
  $dy = $cy - ($chosenBounds.Y + $chosenBounds.Height / 2.0)
  $mat = New-Object System.Drawing.Drawing2D.Matrix
  $mat.Translate([float]$dx, [float]$dy)
  $chosenPath.Transform($mat)
  $mat.Dispose()

  $chosenPath.FillMode = [System.Drawing.Drawing2D.FillMode]::Winding
  $brush = New-Object System.Drawing.SolidBrush $color
  $g.FillPath($brush, $chosenPath)
  $brush.Dispose()
  $chosenPath.Dispose()
  $sf.Dispose()
  $ff.Dispose()
}

function Draw-LineBadge($g, [float]$cx, [float]$cy, [float]$diameter, [string]$badgeText, [System.Drawing.Color]$fillColor) {
  $r = $diameter / 2.0
  $brush = New-Object System.Drawing.SolidBrush $fillColor
  $g.FillEllipse($brush, ($cx - $r), ($cy - $r), $diameter, $diameter)
  $brush.Dispose()

  $fg = Get-ContrastColor $fillColor
  $isGreek = ($badgeText -match '[αβδηε]')
  $fontFamily = if ($isGreek) { 'Noto Sans' } else { 'Bahnschrift SemiCondensed' }
  $maxEm = if ($badgeText.Length -le 2) { $diameter * 0.72 } elseif ($badgeText.Length -eq 3) { $diameter * 0.56 } else { $diameter * 0.44 }
  $maxW = $diameter * 0.74
  $maxH = if ($badgeText -match '[βη]') { $diameter * 0.62 } else { $diameter * 0.56 }
  Draw-InkCentered $g $badgeText $fontFamily $cx $cy $maxEm $maxW $maxH $fg
}

function Draw-MixedLineBaseline($g, [float]$yBase, [float]$totalW, [string]$prefix, [string]$main, [string]$suffix, [string]$fontFam, [float]$maxPx, [float]$maxW, [System.Drawing.Color]$mutedCol, [System.Drawing.Color]$mainCol, [float]$prefixScale = 0.86) {
  $px = $maxPx
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  while ($px -gt 10) {
    $fMain = New-Object System.Drawing.Font($fontFam, $px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $fSub  = New-Object System.Drawing.Font($fontFam, ($px * $prefixScale), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $wPre  = if ($prefix) { $g.MeasureString($prefix, $fSub, 9999, $sfM).Width } else { 0 }
    $wMain = if ($main)   { $g.MeasureString($main, $fMain, 9999, $sfM).Width } else { 0 }
    $wSuf  = if ($suffix) { $g.MeasureString($suffix, $fSub, 9999, $sfM).Width } else { 0 }
    $gap1  = if ($prefix -and $main) { $px * 0.20 } else { 0 }
    $gap2  = if ($suffix -and $main) { $px * 0.20 } else { 0 }
    $sum   = $wPre + $gap1 + $wMain + $gap2 + $wSuf
    if ($sum -le $maxW) {
      $x = ($totalW - $sum) / 2.0
      $bSub  = New-Object System.Drawing.SolidBrush $mutedCol
      $bMain = New-Object System.Drawing.SolidBrush $mainCol
      if ($prefix) { Draw-BaselineText $g $prefix $fSub  $bSub  $x $yBase ([System.Drawing.StringAlignment]::Near); $x += $wPre + $gap1 }
      if ($main)   { Draw-BaselineText $g $main   $fMain $bMain $x $yBase ([System.Drawing.StringAlignment]::Near); $x += $wMain + $gap2 }
      if ($suffix) { Draw-BaselineText $g $suffix $fSub  $bSub  $x $yBase ([System.Drawing.StringAlignment]::Near) }
      $bSub.Dispose(); $bMain.Dispose(); $fMain.Dispose(); $fSub.Dispose()
      return
    }
    $fMain.Dispose(); $fSub.Dispose()
    $px -= 1.0
  }
}

# ---- Sign Renderers ----

# 1a. Blank_[Line] (1x1)
function Render-BlankTile($line, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush (Parse-HexColor $line.colour_hex)
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1b. [Line]_P[N] (2x1) Platform Header
function Render-PlatformHeader($line, [string]$platNum, [string]$outFile, [int]$S) {
  $cv = New-Canvas 2 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $badge = Get-BadgeText 'AR' $line.line_code
  Draw-LineBadge $g (58 * $S) (39 * $S) (50 * $S) $badge $acc

  $fEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (112 * $S)
  Draw-BaselineText $g $line.name $fEn ([System.Drawing.Brushes]::White) (58 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
  $fEn.Dispose()

  $fZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (21 * $S) (112 * $S)
  Draw-BaselineText $g $line.name_zh $fZh ([System.Drawing.Brushes]::White) (58 * $S) (110 * $S) ([System.Drawing.StringAlignment]::Center)
  $fZh.Dispose()

  $bDiv = New-Object System.Drawing.SolidBrush (Parse-HexColor '#B8B8B8')
  $g.FillRectangle($bDiv, (126.5 * $S), (19 * $S), (2.5 * $S), (98 * $S))
  $bDiv.Dispose()

  Draw-InkCentered $g $platNum 'Bahnschrift SemiCondensed' (192 * $S) (68 * $S) (106 * $S) (104 * $S) (74 * $S) ([System.Drawing.Color]::White)

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1c. [Line]_To_[Dest] (1x1)
function Render-ToTile($line, [string]$en, [string]$zh, [string]$hira, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $muted = Parse-HexColor '#B8B8B8'
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  Draw-MixedLineBaseline $g (43.5 * $S) $cv.W 'To' $en '' 'Noto Sans' (14 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) 0.92
  Draw-MixedLineBaseline $g (78.5 * $S) $cv.W '往' $zh '' 'Noto Sans TC' (24 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) 0.88
  if ($hira) {
    Draw-MixedLineBaseline $g (104.5 * $S) $cv.W '' $hira '行' 'Noto Sans JP' (14.5 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) 0.92
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1d. [Line]_Via_[L|R](_[Via]) (1x1)
function Render-ViaTile($line, [string]$dir, [string]$en, [string]$zh, [string]$hira, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $muted = Parse-HexColor '#B8B8B8'
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)

  if ($en) {
    Draw-MixedLineBaseline $g (27 * $S) $cv.W 'via' $en '' 'Noto Sans' (12.5 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) 0.90
    Draw-MixedLineBaseline $g (51 * $S) $cv.W '經' $zh '' 'Noto Sans TC' (19 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) 0.85
    if ($hira) {
      Draw-MixedLineBaseline $g (70 * $S) $cv.W '' $hira '経由' 'Noto Sans JP' (11.5 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) 0.90
    }
  }

  $yTop = 80.0 * $S
  $yMid = 97.5 * $S
  $yBot = 115.0 * $S
  $thick = 16.5 * $S
  $depth = 17.0 * $S
  $starts = @((13.0 * $S), (47.0 * $S), (81.0 * $S))
  foreach ($x0 in $starts) {
    if ($dir -eq 'R') {
      $pts = @(
        (New-Object System.Drawing.PointF $x0, $yTop),
        (New-Object System.Drawing.PointF ($x0 + $thick), $yTop),
        (New-Object System.Drawing.PointF ($x0 + $thick + $depth), $yMid),
        (New-Object System.Drawing.PointF ($x0 + $thick), $yBot),
        (New-Object System.Drawing.PointF $x0, $yBot),
        (New-Object System.Drawing.PointF ($x0 + $depth), $yMid)
      )
    } else {
      $xR = $x0 + $thick + $depth
      $pts = @(
        (New-Object System.Drawing.PointF $xR, $yTop),
        (New-Object System.Drawing.PointF ($xR - $thick), $yTop),
        (New-Object System.Drawing.PointF $x0, $yMid),
        (New-Object System.Drawing.PointF ($xR - $thick), $yBot),
        (New-Object System.Drawing.PointF $xR, $yBot),
        (New-Object System.Drawing.PointF ($xR - $depth), $yMid)
      )
    }
    $g.FillPolygon($bAcc, $pts)
  }

  $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1e. [Line]_NS (1x1)
function Render-NSLabelTile($line, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $bMuted = New-Object System.Drawing.SolidBrush (Parse-HexColor '#C2C2C2')
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $f1 = New-Object System.Drawing.Font('Noto Sans',    (15.0 * $S), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
  $f2 = New-Object System.Drawing.Font('Noto Sans TC', (23.0 * $S), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
  $f3 = New-Object System.Drawing.Font('Noto Sans JP', (15.5 * $S), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

  Draw-BaselineText $g 'Next Station :' $f1 $bMuted (122 * $S) (43.5 * $S)  ([System.Drawing.StringAlignment]::Far)
  Draw-BaselineText $g '下一站：'       $f2 $bMuted (124 * $S) (78.5 * $S)  ([System.Drawing.StringAlignment]::Far)
  Draw-BaselineText $g '次は：'         $f3 $bMuted (124 * $S) (104.5 * $S) ([System.Drawing.StringAlignment]::Far)

  $f1.Dispose(); $f2.Dispose(); $f3.Dispose(); $bMuted.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1f. [Line]_NS_[Next] (1x1)
function Render-NSStationTile($line, [string]$en, [string]$zh, [string]$hira, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $fEn = New-FitFont $g $en 'Noto Sans' (15.0 * $S) (118 * $S)
  Draw-BaselineText $g $en $fEn ([System.Drawing.Brushes]::White) (64 * $S) (43.5 * $S) ([System.Drawing.StringAlignment]::Center)
  $fEn.Dispose()

  $fZh = New-FitFont $g $zh 'Noto Sans TC' (23.0 * $S) (118 * $S)
  Draw-BaselineText $g $zh $fZh ([System.Drawing.Brushes]::White) (64 * $S) (78.5 * $S) ([System.Drawing.StringAlignment]::Center)
  $fZh.Dispose()

  if ($hira) {
    $fHi = New-FitFont $g $hira 'Noto Sans JP' (15.5 * $S) (118 * $S)
    Draw-BaselineText $g $hira $fHi ([System.Drawing.Brushes]::White) (64 * $S) (104.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fHi.Dispose()
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# Helper to build separated interchange data:
# - EXCLUDES the current line the passenger is riding (and excludes integrated CO corridor)
# - Separates direct interchanges at this station from connected stations (station_connections table)
function Get-StationInterchangeData($line, $interchanges, $connStations) {
  $selfKey = "AR:$($line.line_code)"

  # 1. Direct transfer lines at this station (excluding current line & CO)
  $direct = @()
  $seenDirect = @{ $selfKey = $true }
  foreach ($ic in @($interchanges | Where-Object { $_ -ne $null -and $_.line_code -ne 'CO' })) {
    $k = "$($ic.company):$($ic.line_code)"
    if (-not $seenDirect.ContainsKey($k)) {
      $seenDirect[$k] = $true
      $direct += [PSCustomObject]@{
        company    = $ic.company
        line_code  = $ic.line_code
        badge      = (Get-BadgeText $ic.company $ic.line_code)
        name       = $ic.name
        name_zh    = $ic.name_zh
        colour_hex = $ic.colour_hex
        connected  = $false
        sortKey    = (Get-LineSortKey $ic.company $ic.line_code)
      }
    }
  }
  $direct = @($direct | Sort-Object sortKey)

  # 2. Connected stations (each station kept as its own Design B capsule group)
  $connGroups = @()
  $allManifest = @($direct)
  $seenManifest = @{}
  foreach ($d in $direct) { $seenManifest["$($d.company):$($d.line_code)"] = $true }
  $seenManifest[$selfKey] = $true

  foreach ($cs in @($connStations | Where-Object { $_ -ne $null })) {
    $cLines = @()
    $seenC = @{ $selfKey = $true }
    foreach ($cl in @($cs.lines | Where-Object { $_ -ne $null -and $_.line_code -ne 'CO' })) {
      $k = "$($cl.company):$($cl.line_code)"
      if (-not $seenC.ContainsKey($k)) {
        $seenC[$k] = $true
        $obj = [PSCustomObject]@{
          company    = $cl.company
          line_code  = $cl.line_code
          badge      = (Get-BadgeText $cl.company $cl.line_code)
          name       = $cl.name
          name_zh    = $cl.name_zh
          colour_hex = $cl.colour_hex
          connected  = $true
          sortKey    = (Get-LineSortKey $cl.company $cl.line_code)
        }
        $cLines += $obj
        if (-not $seenManifest.ContainsKey($k)) {
          $seenManifest[$k] = $true
          $allManifest += $obj
        }
      }
    }
    $cLines = @($cLines | Sort-Object sortKey)
    if ($cLines.Count -gt 0) {
      $connGroups += [PSCustomObject]@{
        en      = [string]$cs.name_en
        zh      = [string]$cs.name_zh
        passage = [bool]$cs.physical_passageway
        lines   = $cLines
      }
    }
  }

  return [PSCustomObject]@{
    direct         = $direct
    connGroups     = $connGroups
    allForManifest = @($allManifest | Sort-Object sortKey)
  }
}

# Helper to compute balanced capsule widths with minimum width guarantee
function Get-CapsuleWidths($groups, [float]$availW, [float]$minW = 72.0) {
  $n = $groups.Count
  if ($n -le 1) { return @($availW) }
  $weights = @($groups | ForEach-Object { 1.3 + $_.lines.Count * 0.90 })
  $effMin = [Math]::Min($minW, ($availW / $n) * 0.85)
  $rem = $availW - ($n * $effMin)
  $sumW = ($weights | Measure-Object -Sum).Sum
  $out = @()
  for ($i = 0; $i -lt $n; $i++) {
    $out += ($effMin + $rem * ($weights[$i] / $sumW))
  }
  return $out
}

# 1g. [Line]_Interchange_[Station] (2x1) — Design B (Rounded Pill Capsules) + Current Line Excluded
function Render-InterchangeTile($line, $xchData, [string]$outFile, [int]$S) {
  $cv = New-Canvas 2 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $direct = @($xchData.direct)
  $conns  = @($xchData.connGroups)

  if ($conns.Count -eq 0) {
    # Standard direct-only interchange grid (no connecting stations)
    $n = $direct.Count
    if ($n -gt 0) {
      if ($n -le 12) {
        $cols = 6; $diam = 37.0; $gapX = 4.6; $gapY = 6.0; $startX = 5.5; $startY = 12.0
      } elseif ($n -le 18) {
        $cols = 6; $diam = 35.0; $gapX = 5.8; $gapY = 3.5; $startX = 8.5; $startY = 10.0
      } else {
        $cols = 8; $diam = 26.5
        $gapX = (244.0 - ($cols * $diam)) / ($cols - 1)
        $gapY = 3.2; $startX = 6.0; $startY = 9.5
      }
      $maxShow = [Math]::Min($n, ($cols * 4))
      for ($i = 0; $i -lt $maxShow; $i++) {
        $ic = $direct[$i]
        $col = $i % $cols
        $row = [Math]::Floor($i / $cols)
        $cx = ($startX + $col * ($diam + $gapX) + ($diam / 2.0)) * $S
        $cy = ($startY + $row * ($diam + $gapY) + ($diam / 2.0)) * $S
        Draw-LineBadge $g $cx $cy ($diam * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
      }
    }
  } elseif ($direct.Count -eq 0) {
    # Connected station(s) ONLY — large centered Design B capsule(s)
    $n = $conns.Count
    $padX = 8.0; $cGap = 6.0
    $availW = 256.0 - 2 * $padX - ($n - 1) * $cGap
    $widths = Get-CapsuleWidths $conns $availW 84.0
    $curX = $padX
    $bCap   = New-Object System.Drawing.SolidBrush (Parse-HexColor '#3A3F47')
    $pCap   = New-Object System.Drawing.Pen (Parse-HexColor '#828A96'), (1.3 * $S)
    $bMuted = New-Object System.Drawing.SolidBrush (Parse-HexColor '#DCDFE6')

    for ($i = 0; $i -lt $n; $i++) {
      $cs = $conns[$i]
      $w = [float]$widths[$i]
      $rp = New-RoundRectPath ($curX * $S) (22 * $S) ($w * $S) (90 * $S) (10 * $S)
      $g.FillPath($bCap, $rp); $g.DrawPath($pCap, $rp); $rp.Dispose()

      $fZh = New-FitFont $g "⇄ $($cs.zh)" 'Noto Sans TC' (15.5 * $S) (($w - 18) * $S) ([System.Drawing.FontStyle]::Regular) (7 * $S)
      $fEn = New-FitFont $g $cs.en 'Noto Sans' (10.5 * $S) (($w - 28) * $S) ([System.Drawing.FontStyle]::Regular) (6 * $S)
      Draw-BaselineText $g "⇄ $($cs.zh)" $fZh ([System.Drawing.Brushes]::White) (($curX + 9) * $S) (42 * $S)
      Draw-BaselineText $g $cs.en $fEn $bMuted (($curX + 24) * $S) (56 * $S)
      $fZh.Dispose(); $fEn.Dispose()

      $cnt = $cs.lines.Count
      $bgap = if ($cnt -ge 5) { 4.0 } else { 5.5 }
      $innerW = $w - 18.0
      $cd = [Math]::Min(35.0, ($innerW - ($cnt - 1) * $bgap) / [Math]::Max($cnt, 1))
      for ($ci = 0; $ci -lt $cnt; $ci++) {
        $cl = $cs.lines[$ci]
        Draw-LineBadge $g (($curX + 9 + $ci * ($cd + $bgap) + $cd / 2.0) * $S) (87 * $S) ($cd * $S) $cl.badge (Parse-HexColor $cl.colour_hex)
      }
      $curX += $w + $cGap
    }
    $bCap.Dispose(); $pCap.Dispose(); $bMuted.Dispose()
  } else {
    # Both Direct interchanges (top) AND Connected Station Capsules (bottom) — Design B!
    $nd = $direct.Count
    $capTop = 60.0
    if ($nd -le 6) {
      $d = 36.0; $gap = 5.0; $x0 = 7.5; $cy = 33.5
      for ($i = 0; $i -lt $nd; $i++) {
        $ic = $direct[$i]
        Draw-LineBadge $g (($x0 + $i * ($d + $gap) + $d / 2.0) * $S) ($cy * $S) ($d * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
      }
    } elseif ($nd -le 10) {
      $gap = 3.5; $x0 = 7.5; $cy = 33.5
      $d = [Math]::Min(35.5, (241.0 - ($nd - 1) * $gap) / $nd)
      for ($i = 0; $i -lt $nd; $i++) {
        $ic = $direct[$i]
        Draw-LineBadge $g (($x0 + $i * ($d + $gap) + $d / 2.0) * $S) ($cy * $S) ($d * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
      }
    } else {
      $cols = [Math]::Ceiling($nd / 2.0)
      $gapX = 3.2; $gapY = 3.0; $x0 = 7.0; $y0 = 10.0
      $d = [Math]::Min(22.5, (242.0 - ($cols - 1) * $gapX) / $cols)
      for ($i = 0; $i -lt $nd; $i++) {
        $ic = $direct[$i]
        $col = $i % $cols; $row = [Math]::Floor($i / $cols)
        Draw-LineBadge $g (($x0 + $col * ($d + $gapX) + $d / 2.0) * $S) (($y0 + $row * ($d + $gapY) + $d / 2.0) * $S) ($d * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
      }
      $capTop = 61.0
    }

    # Bottom Design B Rounded Pill Capsules
    $n = $conns.Count
    $padX = 7.0; $cGap = 6.0
    $availW = 256.0 - 2 * $padX - ($n - 1) * $cGap
    $widths = Get-CapsuleWidths $conns $availW 74.0
    $curX = $padX
    $capH = 122.0 - $capTop
    $bCap   = New-Object System.Drawing.SolidBrush (Parse-HexColor '#3A3F47')
    $pCap   = New-Object System.Drawing.Pen (Parse-HexColor '#828A96'), (1.25 * $S)
    $bMuted = New-Object System.Drawing.SolidBrush (Parse-HexColor '#DCDFE6')

    for ($i = 0; $i -lt $n; $i++) {
      $cs = $conns[$i]
      $w = [float]$widths[$i]
      $rp = New-RoundRectPath ($curX * $S) ($capTop * $S) ($w * $S) ($capH * $S) (8 * $S)
      $g.FillPath($bCap, $rp); $g.DrawPath($pCap, $rp); $rp.Dispose()

      $fZh = New-FitFont $g "⇄ $($cs.zh)" 'Noto Sans TC' (11.5 * $S) (($w - 14) * $S) ([System.Drawing.FontStyle]::Regular) (6.5 * $S)
      $fEn = New-FitFont $g $cs.en 'Noto Sans' (8.6 * $S) (($w - 22) * $S) ([System.Drawing.FontStyle]::Regular) (5.5 * $S)
      Draw-BaselineText $g "⇄ $($cs.zh)" $fZh ([System.Drawing.Brushes]::White) (($curX + 7) * $S) (($capTop + 13.5) * $S)
      Draw-BaselineText $g $cs.en $fEn $bMuted (($curX + 18) * $S) (($capTop + 24.5) * $S)
      $fZh.Dispose(); $fEn.Dispose()

      $cnt = $cs.lines.Count
      $bgap = if ($cnt -ge 5) { 3.0 } else { 4.4 }
      $innerW = $w - 15.0
      $cd = [Math]::Min(25.5, ($innerW - ($cnt - 1) * $bgap) / [Math]::Max($cnt, 1))
      for ($ci = 0; $ci -lt $cnt; $ci++) {
        $cl = $cs.lines[$ci]
        Draw-LineBadge $g (($curX + 7.5 + $ci * ($cd + $bgap) + $cd / 2.0) * $S) (($capTop + 44.5) * $S) ($cd * $S) $cl.badge (Parse-HexColor $cl.colour_hex)
      }
      $curX += $w + $cGap
    }
    $bCap.Dispose(); $pCap.Dispose(); $bMuted.Dispose()
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 2. [Station]_[Line] (1x2 Vertical Station Nameboard)
function Render-StationPillar($line, [string]$en, [string]$zh, [string]$hira, [string]$bgHex, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 2 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $bg  = Parse-HexColor $bgHex
  $fg  = Get-ContrastColor $bg 150
  $bFg = New-Object System.Drawing.SolidBrush $fg

  $g.Clear($bg)
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, 7 * $S, $cv.H)
  $bAcc.Dispose()

  $sf = New-SF ([System.Drawing.StringAlignment]::Center) ([System.Drawing.StringAlignment]::Center)

  $zhChars = $zh.ToCharArray()
  $vTop = 42.0 * $S
  $vHeight = 120.0 * $S
  $zhStep = [Math]::Min((44.0 * $S), ($vHeight / [Math]::Max($zhChars.Length, 1)))
  $zhFontPx = [Math]::Min((40.0 * $S), ($zhStep * 0.92))
  $zhBlockH = $zhStep * $zhChars.Length
  $zhStartY = $vTop + ($vHeight - $zhBlockH) / 2.0
  $zhX = if ($hira) { 54.0 * $S } else { 67.5 * $S }

  $fZh = New-Object System.Drawing.Font('Noto Sans TC', $zhFontPx, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
  for ($i = 0; $i -lt $zhChars.Length; $i++) {
    $ch = [string]$zhChars[$i]
    $cy = $zhStartY + $i * $zhStep + $zhStep / 2.0
    $g.DrawString($ch, $fZh, $bFg, [float]$zhX, [float]$cy, $sf)
  }
  $fZh.Dispose()

  if ($hira) {
    $hiChars = $hira.ToCharArray()
    $hiStep = [Math]::Min((22.0 * $S), ($vHeight / [Math]::Max($hiChars.Length, 1)))
    $hiFontPx = [Math]::Min((19.0 * $S), ($hiStep * 0.88))
    $hiBlockH = $hiStep * $hiChars.Length
    $hiStartY = $vTop + ($vHeight - $hiBlockH) / 2.0
    $hiX = 93.0 * $S
    $fHi = New-Object System.Drawing.Font('Noto Sans JP', $hiFontPx, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    for ($i = 0; $i -lt $hiChars.Length; $i++) {
      $ch = [string]$hiChars[$i]
      $cy = $hiStartY + $i * $hiStep + $hiStep / 2.0
      $g.DrawString($ch, $fHi, $bFg, [float]$hiX, [float]$cy, $sf)
    }
    $fHi.Dispose()
  }

  $divCol = if ($fg.R -lt 128) { [System.Drawing.Color]::FromArgb(140, 40, 40, 40) } else { [System.Drawing.Color]::FromArgb(180, 220, 220, 220) }
  $bDiv = New-Object System.Drawing.SolidBrush $divCol
  $g.FillRectangle($bDiv, (28 * $S), (168 * $S), (79 * $S), (1.5 * $S))
  $bDiv.Dispose()

  $enLines = @($en)
  if ($en.Length -gt 11 -and $en -match ' ') {
    $words = $en.Split(' ')
    $mid = [Math]::Ceiling($words.Length / 2.0)
    $enLines = @(($words[0..($mid-1)] -join ' '), ($words[$mid..($words.Length-1)] -join ' '))
  }
  $enMaxPx = if ($enLines.Count -eq 1) { 21 * $S } else { 18 * $S }
  $enY = 188.0 * $S
  foreach ($lnTxt in $enLines) {
    $fEn = New-FitFont $g $lnTxt 'Noto Sans' $enMaxPx (108 * $S)
    $g.DrawString($lnTxt, $fEn, $bFg, [float](67.5 * $S), [float]$enY, $sf)
    $fEn.Dispose()
    $enY += 23.0 * $S
  }

  $bFg.Dispose(); $sf.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 3. [Station]_P[N] (6x1 Platform Track-Wall Next Station Chevron Sign)
# EXACT match to Bread's in-game LukShui_P1 (L) and Origin_P11 (R):
# - Line badge + line names ALWAYS stay on the LEFT white panel!
# - R: chevron points right (>); Current Station on left (left-aligned), Next Station on right (left-aligned).
# - L: chevron points left (<); Next Station on left near tip (left-aligned), Current Station on right near notch (right-aligned).
function Render-TrackWallSign($line, [string]$curEn, [string]$curZh, [string]$curHira, [string]$nextEn, [string]$nextZh, [string]$nextHira, [string]$dir, [string]$outFile, [int]$S) {
  $cv = New-Canvas 6 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $dark = Parse-HexColor '#545454'
  $g.Clear([System.Drawing.Color]::White)

  $bDark = New-Object System.Drawing.SolidBrush $dark
  $bAcc  = New-Object System.Drawing.SolidBrush $acc
  $bBlk  = [System.Drawing.Brushes]::Black
  $bWht  = [System.Drawing.Brushes]::White

  $badge = Get-BadgeText 'AR' $line.line_code

  # Left white panel: ALWAYS on the left (matching both Origin_P11 and LukShui_P1!)
  Draw-LineBadge $g (68 * $S) (38 * $S) (52 * $S) $badge $acc
  $fLEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (124 * $S)
  Draw-BaselineText $g $line.name $fLEn $bBlk (68 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
  $fLEn.Dispose()
  $fLZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (20 * $S) (124 * $S)
  Draw-BaselineText $g $line.name_zh $fLZh $bBlk (68 * $S) (109 * $S) ([System.Drawing.StringAlignment]::Center)
  $fLZh.Dispose()

  if ($dir -eq 'R') {
    $chev = @(
      (New-Object System.Drawing.PointF (125*$S), 0),
      (New-Object System.Drawing.PointF (579*$S), 0),
      (New-Object System.Drawing.PointF (643*$S), (64*$S)),
      (New-Object System.Drawing.PointF (579*$S), (128*$S)),
      (New-Object System.Drawing.PointF (125*$S), (128*$S)),
      (New-Object System.Drawing.PointF (189*$S), (64*$S))
    )
    $topBar = @(
      (New-Object System.Drawing.PointF (125*$S), 0),
      (New-Object System.Drawing.PointF (579*$S), 0),
      (New-Object System.Drawing.PointF (585*$S), (6*$S)),
      (New-Object System.Drawing.PointF (131*$S), (6*$S))
    )
    $g.FillPolygon($bDark, $chev)
    $g.FillPolygon($bAcc, $topBar)

    # Current station (left inside chevron, left-aligned)
    if ($curHira) {
      $fCH = New-FitFont $g $curHira 'Noto Sans JP' (14 * $S) (240 * $S)
      Draw-BaselineText $g $curHira $fCH $bWht (198 * $S) (36 * $S) ([System.Drawing.StringAlignment]::Near)
      $fCH.Dispose()
    }
    $fCZ = New-FitFont $g $curZh 'Noto Sans TC' (36 * $S) (260 * $S)
    Draw-BaselineText $g $curZh $fCZ $bWht (196 * $S) (78 * $S) ([System.Drawing.StringAlignment]::Near)
    $fCZ.Dispose()
    $fCE = New-FitFont $g $curEn 'Noto Sans' (22 * $S) (260 * $S)
    Draw-BaselineText $g $curEn $fCE $bWht (198 * $S) (110 * $S) ([System.Drawing.StringAlignment]::Near)
    $fCE.Dispose()

    # Next station (right inside chevron, left-aligned)
    if ($nextEn) {
      if ($nextHira) {
        $fNH = New-FitFont $g $nextHira 'Noto Sans JP' (10.5 * $S) (128 * $S)
        Draw-BaselineText $g $nextHira $fNH $bWht (486 * $S) (47 * $S) ([System.Drawing.StringAlignment]::Near)
        $fNH.Dispose()
      }
      $fNZ = New-FitFont $g $nextZh 'Noto Sans TC' (21 * $S) (128 * $S)
      Draw-BaselineText $g $nextZh $fNZ $bWht (485 * $S) (73 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNZ.Dispose()
      $fNE = New-FitFont $g $nextEn 'Noto Sans' (13.5 * $S) (128 * $S)
      Draw-BaselineText $g $nextEn $fNE $bWht (486 * $S) (95 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNE.Dispose()
    }
  } else {
    # Left-pointing chevron (<) with line badge STILL ON LEFT — EXACT match to LukShui_P1 (Attachment 1)!
    $chev = @(
      (New-Object System.Drawing.PointF (189*$S), 0),
      (New-Object System.Drawing.PointF (643*$S), 0),
      (New-Object System.Drawing.PointF (579*$S), (64*$S)),
      (New-Object System.Drawing.PointF (643*$S), (128*$S)),
      (New-Object System.Drawing.PointF (189*$S), (128*$S)),
      (New-Object System.Drawing.PointF (125*$S), (64*$S))
    )
    $topBar = @(
      (New-Object System.Drawing.PointF (189*$S), 0),
      (New-Object System.Drawing.PointF (643*$S), 0),
      (New-Object System.Drawing.PointF (637*$S), (6*$S)),
      (New-Object System.Drawing.PointF (183*$S), (6*$S))
    )
    $g.FillPolygon($bDark, $chev)
    $g.FillPolygon($bAcc, $topBar)

    # Next station on LEFT near arrow tip, LEFT-ALIGNED (matching れんせき / 聯夕 / Allied Twilight!)
    if ($nextEn) {
      if ($nextHira) {
        $fNH = New-FitFont $g $nextHira 'Noto Sans JP' (10.5 * $S) (145 * $S)
        Draw-BaselineText $g $nextHira $fNH $bWht (166 * $S) (47 * $S) ([System.Drawing.StringAlignment]::Near)
        $fNH.Dispose()
      }
      $fNZ = New-FitFont $g $nextZh 'Noto Sans TC' (21 * $S) (145 * $S)
      Draw-BaselineText $g $nextZh $fNZ $bWht (165 * $S) (73 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNZ.Dispose()
      $fNE = New-FitFont $g $nextEn 'Noto Sans' (13.5 * $S) (145 * $S)
      Draw-BaselineText $g $nextEn $fNE $bWht (166 * $S) (95 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNE.Dispose()
    }

    # Current station on RIGHT near notch, RIGHT-ALIGNED (matching しかほ / 鹿穗 / Luk Shui!)
    if ($curHira) {
      $fCH = New-FitFont $g $curHira 'Noto Sans JP' (14 * $S) (240 * $S)
      Draw-BaselineText $g $curHira $fCH $bWht (570 * $S) (36 * $S) ([System.Drawing.StringAlignment]::Far)
      $fCH.Dispose()
    }
    $fCZ = New-FitFont $g $curZh 'Noto Sans TC' (36 * $S) (255 * $S)
    Draw-BaselineText $g $curZh $fCZ $bWht (572 * $S) (78 * $S) ([System.Drawing.StringAlignment]::Far)
    $fCZ.Dispose()
    $fCE = New-FitFont $g $curEn 'Noto Sans' (22 * $S) (255 * $S)
    Draw-BaselineText $g $curEn $fCE $bWht (570 * $S) (110 * $S) ([System.Drawing.StringAlignment]::Far)
    $fCE.Dispose()
  }

  $bDark.Dispose(); $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# ---- Load Data ----
$network  = Get-Content (Join-Path $DataDir 'ar_network.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$hiraRaw  = Get-Content (Join-Path $DataDir 'hiragana.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$styleRaw = Get-Content (Join-Path $DataDir 'station_styles.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$connPath = Join-Path $DataDir 'connecting_stations.json'
$connRaw  = if (Test-Path $connPath) { Get-Content $connPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }

# Build quick station lookup across the full network for connecting-station resolution
$stationLookup = @{}
foreach ($ln in $network) {
  foreach ($st in $ln.stops) {
    $en = [string]$st.name_en
    if (-not $stationLookup.ContainsKey($en)) {
      $stationLookup[$en] = @{ en = $en; zh = [string]$st.name_zh; lines = @() }
    }
    if ($ln.line_code -ne 'CO') {
      $stationLookup[$en].lines += [PSCustomObject]@{
        company = 'AR'; line_code = $ln.line_code; badge = (Get-BadgeText 'AR' $ln.line_code); colour_hex = $ln.colour_hex
      }
    }
    foreach ($ic in $st.interchanges) {
      if ($ic.line_code -ne 'CO') {
        $stationLookup[$en].lines += [PSCustomObject]@{
          company = $ic.company; line_code = $ic.line_code; badge = (Get-BadgeText $ic.company $ic.line_code); colour_hex = $ic.colour_hex
        }
      }
    }
  }
}

function Get-Hira([string]$en) {
  if ($hiraRaw.PSObject.Properties[$en]) { return [string]$hiraRaw.PSObject.Properties[$en].Value }
  return ''
}
function Get-PillarBg([string]$en) {
  if ($styleRaw.PSObject.Properties[$en]) { return [string]$styleRaw.PSObject.Properties[$en].Value.pillarBg }
  return [string]$styleRaw._default.pillarBg
}
function Get-ConnectingStations([string]$en) {
  if (-not $connRaw -or -not $connRaw.PSObject.Properties[$en]) { return @() }
  return @($connRaw.PSObject.Properties[$en].Value)
}

if ($PreviewOnly) {
  $prevDir = 'c:\Users\user\Desktop\Project\previews'
  New-Item -ItemType Directory -Force -Path $prevDir | Out-Null

  $a1  = $network | Where-Object { $_.line_code -eq 'A1' }
  $a13 = $network | Where-Object { $_.line_code -eq 'A13' }
  $a31 = $network | Where-Object { $_.line_code -eq 'A31' }
  $a1At  = $a1.stops  | Where-Object { $_.name_en -eq 'Allied Twilight' }
  $a1Ls  = $a1.stops  | Where-Object { $_.name_en -eq 'Luk Shui' }
  $a1Etr = $a1.stops  | Where-Object { $_.name_en -eq 'Etrior' }
  $a1Up  = $a1.stops  | Where-Object { $_.name_en -eq 'Upper Plains' }
  $a13Ac = $a13.stops | Where-Object { $_.name_en -eq 'Allied Cyisland' }
  $a31Ap = $a31.stops | Where-Object { $_.name_en -eq 'Aoi Plains' }

  Render-InterchangeTile $a1  (Get-StationInterchangeData $a1  $a1At.interchanges  (Get-ConnectingStations 'Allied Twilight')) (Join-Path $prevDir 'TEST_A1_Interchange_AlliedTwilight.png') $Scale
  Render-InterchangeTile $a1  (Get-StationInterchangeData $a1  $a1Ls.interchanges  (Get-ConnectingStations 'Luk Shui'))        (Join-Path $prevDir 'TEST_A1_Interchange_LukShui.png') $Scale
  Render-InterchangeTile $a1  (Get-StationInterchangeData $a1  $a1Etr.interchanges (Get-ConnectingStations 'Etrior'))          (Join-Path $prevDir 'TEST_A1_Interchange_Etrior.png') $Scale
  Render-InterchangeTile $a1  (Get-StationInterchangeData $a1  $a1Up.interchanges  (Get-ConnectingStations 'Upper Plains'))    (Join-Path $prevDir 'TEST_A1_Interchange_UpperPlains.png') $Scale
  Render-InterchangeTile $a13 (Get-StationInterchangeData $a13 $a13Ac.interchanges (Get-ConnectingStations 'Allied Cyisland')) (Join-Path $prevDir 'TEST_A13_Interchange_AlliedCyisland.png') $Scale
  Render-InterchangeTile $a31 (Get-StationInterchangeData $a31 $a31Ap.interchanges (Get-ConnectingStations 'Aoi Plains'))      (Join-Path $prevDir 'TEST_A31_Interchange_AoiPlains.png') $Scale
  Write-Output "Generated Design B HD (Scale=$Scale) edge-case previews in $prevDir"
  exit 0
}

# ---- Full Batch Generation (Allied Railways — excluding integrated CO corridor) ----
$targetLines = @($network | Where-Object { $_.line_code -ne 'CO' })
if ($Lines.Count -gt 0 -and -not $AllLines) {
  $targetLines = @($targetLines | Where-Object { $Lines -contains $_.line_code })
}

function Get-LineFingerprint($ln, [int]$S) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append("v4-designB-scale$S|")
  [void]$sb.Append(($ln | ConvertTo-Json -Depth 6 -Compress))
  foreach ($st in @($ln.stops)) {
    $en = [string]$st.name_en
    [void]$sb.Append("|H:$en=" + (Get-Hira $en))
    [void]$sb.Append("|P:$en=" + (Get-PillarBg $en))
    $cs = Get-ConnectingStations $en
    if ($cs.Count -gt 0) { [void]$sb.Append("|C:$en=" + ($cs | ConvertTo-Json -Depth 5 -Compress)) }
  }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($sb.ToString())
  $hash = ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
  $sha.Dispose()
  return $hash
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$hashPath = Join-Path $DataDir 'line_hashes.json'
$prevHashes = @{}
if (Test-Path $hashPath) {
  $hObj = Get-Content $hashPath -Raw -Encoding UTF8 | ConvertFrom-Json
  foreach ($prop in $hObj.PSObject.Properties) { $prevHashes[$prop.Name] = [string]$prop.Value }
}
$newHashes = @{}
foreach ($k in $prevHashes.Keys) { $newHashes[$k] = $prevHashes[$k] }

$totalFiles = 0
$renderedLineCount = 0
$skippedLineCount = 0
$manifestLines = @()

foreach ($ln in $targetLines) {
  $lineFolder = Sanitize-FileName $ln.line_code
  $baseLineDir = Join-Path $OutDir $lineFolder
  $ovDir = Join-Path $baseLineDir 'overhead'
  $piDir = Join-Path $baseLineDir 'pillar'
  $twDir = Join-Path $baseLineDir 'trackwall'
  $lvDir = Join-Path $baseLineDir 'live'

  $fp = Get-LineFingerprint $ln $Scale
  $newHashes[$ln.line_code] = $fp

  $platNums = 1..$MaxPlatform | ForEach-Object { [string]$_ }
  foreach ($st in $ln.stops) {
    if ($st.platform_number) {
      foreach ($pPart in ($st.platform_number -split '[,\s/]+')) {
        if ($pPart -match '^\d+$' -and ($platNums -notcontains $pPart)) { $platNums += $pPart }
      }
    }
  }

  $canSkip = $WriteHashesOnly -or ($ChangedOnly -and $prevHashes.ContainsKey($ln.line_code) -and ($prevHashes[$ln.line_code] -eq $fp) -and (Test-Path (Join-Path $ovDir "Blank_$lineFolder.png")))
  if ($canSkip) {
    $skippedLineCount++
    $stopList = @()
    foreach ($st in @($ln.stops)) {
      $en = [string]$st.name_en; $zh = [string]$st.name_zh; $hi = Get-Hira $en; $stSlug = Sanitize-FileName $en
      $stConns = Get-ConnectingStations $en
      $stXch   = Get-StationInterchangeData $ln $st.interchanges $stConns
      $xchSummary = @($stXch.allForManifest | ForEach-Object {
        [PSCustomObject]@{ co = $_.company; code = $_.line_code; badge = $_.badge; color = $_.colour_hex; name = $_.name; zh = $_.name_zh; viaConn = $_.connected }
      })
      $connSummary = @($stConns | ForEach-Object {
        [PSCustomObject]@{ en = $_.name_en; zh = $_.name_zh; passage = [bool]$_.physical_passageway }
      })
      $stopList += [PSCustomObject]@{
        seq = $st.sequence; en = $en; zh = $zh; hira = $hi; slug = $stSlug
        xchCount = $xchSummary.Count; interchanges = $xchSummary; connecting = $connSummary
      }
    }
    $manifestLines += [PSCustomObject]@{
      code = $ln.line_code; folder = $lineFolder; badge = (Get-BadgeText 'AR' $ln.line_code)
      name = $ln.name; name_zh = $ln.name_zh; color = $ln.colour_hex; status = $ln.status
      platforms = $platNums; stops = $stopList
    }
    continue
  }

  $renderedLineCount++
  New-Item -ItemType Directory -Force -Path $ovDir, $piDir, $twDir, $lvDir | Out-Null

  Render-BlankTile   $ln (Join-Path $ovDir "Blank_$lineFolder.png") $Scale; $totalFiles++
  Render-NSLabelTile $ln (Join-Path $ovDir "${lineFolder}_NS.png")  $Scale; $totalFiles++
  Render-ViaTile     $ln 'L' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_L.png") $Scale; $totalFiles++
  Render-ViaTile     $ln 'R' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_R.png") $Scale; $totalFiles++

  foreach ($pn in $platNums) {
    Render-PlatformHeader $ln $pn (Join-Path $ovDir "${lineFolder}_P${pn}.png") $Scale; $totalFiles++
  }

  $stops = @($ln.stops)
  $seenStation = @{}
  $seenTrackWall = @{}
  $stopList = @()

  if ($stops.Count -ge 1) {
    $firstSt = $stops[0]
    $lastSt  = $stops[$stops.Count - 1]
    Render-ToTile $ln ([string]$lastSt.name_en)  ([string]$lastSt.name_zh)  (Get-Hira ([string]$lastSt.name_en))  (Join-Path $lvDir "${lineFolder}_To_Forward.png")  $Scale; $totalFiles++
    Render-ToTile $ln ([string]$firstSt.name_en) ([string]$firstSt.name_zh) (Get-Hira ([string]$firstSt.name_en)) (Join-Path $lvDir "${lineFolder}_To_Backward.png") $Scale; $totalFiles++
  }

  for ($idx = 0; $idx -lt $stops.Count; $idx++) {
    $st = $stops[$idx]
    $en = [string]$st.name_en
    $zh = [string]$st.name_zh
    $hi = Get-Hira $en
    $stSlug = Sanitize-FileName $en
    $stConns = Get-ConnectingStations $en
    $stXch   = Get-StationInterchangeData $ln $st.interchanges $stConns

    if (-not $seenStation.ContainsKey($stSlug)) {
      $seenStation[$stSlug] = $true
      Render-ToTile          $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_To_${stSlug}.png") $Scale; $totalFiles++
      Render-ViaTile         $ln 'L' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_L_${stSlug}.png") $Scale; $totalFiles++
      Render-ViaTile         $ln 'R' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_R_${stSlug}.png") $Scale; $totalFiles++
      Render-NSStationTile   $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_NS_${stSlug}.png") $Scale; $totalFiles++
      Render-InterchangeTile $ln $stXch (Join-Path $ovDir "${lineFolder}_Interchange_${stSlug}.png") $Scale; $totalFiles++

      $bgHex = Get-PillarBg $en
      Render-StationPillar $ln $en $zh $hi $bgHex (Join-Path $piDir "${stSlug}_${lineFolder}.png") $Scale; $totalFiles++

      if ($idx + 1 -lt $stops.Count) {
        $fwd = $stops[$idx + 1]
        $fEn = [string]$fwd.name_en; $fZh = [string]$fwd.name_zh; $fHi = Get-Hira $fEn
        $fConns = Get-ConnectingStations $fEn
        Render-NSStationTile   $ln $fEn $fZh $fHi (Join-Path $lvDir "${lineFolder}_${stSlug}_NS_Forward.png") $Scale; $totalFiles++
        Render-InterchangeTile $ln (Get-StationInterchangeData $ln $fwd.interchanges $fConns) (Join-Path $lvDir "${lineFolder}_${stSlug}_Interchange_Forward.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $fEn $fZh $fHi 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $fEn $fZh $fHi 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
      } else {
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
      }
      if ($idx - 1 -ge 0) {
        $bwd = $stops[$idx - 1]
        $bEn = [string]$bwd.name_en; $bZh = [string]$bwd.name_zh; $bHi = Get-Hira $bEn
        $bConns = Get-ConnectingStations $bEn
        Render-NSStationTile   $ln $bEn $bZh $bHi (Join-Path $lvDir "${lineFolder}_${stSlug}_NS_Backward.png") $Scale; $totalFiles++
        Render-InterchangeTile $ln (Get-StationInterchangeData $ln $bwd.interchanges $bConns) (Join-Path $lvDir "${lineFolder}_${stSlug}_Interchange_Backward.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $bEn $bZh $bHi 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $bEn $bZh $bHi 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
      } else {
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
      }
    }

    $adjNexts = @()
    if ($idx + 1 -lt $stops.Count) { $adjNexts += $stops[$idx + 1] }
    if ($idx - 1 -ge 0)            { $adjNexts += $stops[$idx - 1] }
    foreach ($nx in $adjNexts) {
      $nxEn = [string]$nx.name_en
      $nxZh = [string]$nx.name_zh
      $nxHi = Get-Hira $nxEn
      $nxSlug = Sanitize-FileName $nxEn
      $kR = "${lineFolder}_${stSlug}_to_${nxSlug}_R.png"
      $kL = "${lineFolder}_${stSlug}_to_${nxSlug}_L.png"
      if (-not $seenTrackWall.ContainsKey($kR)) { $seenTrackWall[$kR] = $true; Render-TrackWallSign $ln $en $zh $hi $nxEn $nxZh $nxHi 'R' (Join-Path $twDir $kR) $Scale; $totalFiles++ }
      if (-not $seenTrackWall.ContainsKey($kL)) { $seenTrackWall[$kL] = $true; Render-TrackWallSign $ln $en $zh $hi $nxEn $nxZh $nxHi 'L' (Join-Path $twDir $kL) $Scale; $totalFiles++ }
    }
    if ($idx -eq 0 -or $idx -eq ($stops.Count - 1)) {
      $kTR = "${lineFolder}_${stSlug}_Terminus_R.png"
      $kTL = "${lineFolder}_${stSlug}_Terminus_L.png"
      if (-not $seenTrackWall.ContainsKey($kTR)) { $seenTrackWall[$kTR] = $true; Render-TrackWallSign $ln $en $zh $hi '' '' '' 'R' (Join-Path $twDir $kTR) $Scale; $totalFiles++ }
      if (-not $seenTrackWall.ContainsKey($kTL)) { $seenTrackWall[$kTL] = $true; Render-TrackWallSign $ln $en $zh $hi '' '' '' 'L' (Join-Path $twDir $kTL) $Scale; $totalFiles++ }
    }

    $xchSummary = @($stXch.allForManifest | ForEach-Object {
      [PSCustomObject]@{ co = $_.company; code = $_.line_code; badge = $_.badge; color = $_.colour_hex; name = $_.name; zh = $_.name_zh; viaConn = $_.connected }
    })
    $connSummary = @($stConns | ForEach-Object {
      [PSCustomObject]@{ en = $_.name_en; zh = $_.name_zh; passage = [bool]$_.physical_passageway }
    })

    $stopList += [PSCustomObject]@{
      seq = $st.sequence
      en = $en
      zh = $zh
      hira = $hi
      slug = $stSlug
      xchCount = $xchSummary.Count
      interchanges = $xchSummary
      connecting = $connSummary
    }
  }

  $manifestLines += [PSCustomObject]@{
    code = $ln.line_code
    folder = $lineFolder
    badge = (Get-BadgeText 'AR' $ln.line_code)
    name = $ln.name
    name_zh = $ln.name_zh
    color = $ln.colour_hex
    status = $ln.status
    platforms = $platNums
    stops = $stopList
  }
  Write-Output ("Rendered [{0,-4}] {1,-26} ({2} stops)" -f $ln.line_code, $ln.name, $stops.Count)
}

$newHashes | ConvertTo-Json -Depth 3 | Set-Content $hashPath -Encoding UTF8

$allPngCount = @(Get-ChildItem $OutDir -Recurse -File -Filter '*.png' -ErrorAction SilentlyContinue).Count
$manifest = [PSCustomObject]@{
  generatedAt = (Get-Date).ToString('o')
  scale = $Scale
  hasLiveAliases = $true
  lineCount = $manifestLines.Count
  totalPngs = $allPngCount
  lines = $manifestLines
}
$manifest | ConvertTo-Json -Depth 7 | Set-Content (Join-Path $DataDir 'manifest.json') -Encoding UTF8
Write-Output "`nDONE! Rendered $renderedLineCount lines ($totalFiles PNGs), skipped $skippedLineCount unchanged lines. Total on disk: $allPngCount PNGs."
