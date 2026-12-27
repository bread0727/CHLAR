param(
  [string]$DataDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'data'),
  [string]$OutDir  = (Join-Path (Split-Path $PSScriptRoot -Parent) 'signs'),
  [string[]]$Lines = @(),
  [string[]]$StationPillarOnly = @(),
  [switch]$PreviewOnly,
  [switch]$AllLines,
  [switch]$ChangedOnly,
  [switch]$WriteHashesOnly,
  [switch]$RouteOnly,
  [switch]$RenderPillarPalette,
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

  while ($em -ge 4.0) {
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
    $chosenPath.AddString($text, $ff, [int]$style, [float]4.0, (New-Object System.Drawing.PointF 0, 0), $sf)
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

function Split-TwoLines([string]$text, [bool]$isCjk = $false) {
  if ([string]::IsNullOrWhiteSpace($text) -or $text.Length -lt 4) { return @($text) }
  $mid = [int][Math]::Ceiling($text.Length / 2.0)
  if ($isCjk) {
    return @($text.Substring(0, $mid), $text.Substring($mid))
  }
  # English/Latin: prefer splitting cleanly at space or hyphen closest to midpoint
  $bestPos = -1; $bestDist = 9999; $keepBreakChar = $false
  for ($i = 2; $i -lt ($text.Length - 2); $i++) {
    $ch = $text[$i]
    if ($ch -eq ' ' -or $ch -eq '-') {
      $dist = [Math]::Abs($i - $mid)
      if ($dist -lt $bestDist) { $bestDist = $dist; $bestPos = $i; $keepBreakChar = ($ch -eq '-') }
    }
  }
  if ($bestPos -gt 0) {
    $l1 = if ($keepBreakChar) { $text.Substring(0, $bestPos + 1).Trim() } else { $text.Substring(0, $bestPos).Trim() }
    $l2 = $text.Substring($bestPos + 1).Trim()
    if ($l1 -and $l2) { return @($l1, $l2) }
  }
  return @($text.Substring(0, $mid), $text.Substring($mid))
}

function Measure-MixedFitPx($g, [string]$prefix, [string]$main, [string]$suffix, [string]$fontFam, [float]$maxPx, [float]$maxW, [float]$prefixScale = 0.86) {
  $px = $maxPx
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  while ($px -gt 6) {
    $fMain = New-Object System.Drawing.Font($fontFam, $px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $fSub  = New-Object System.Drawing.Font($fontFam, ($px * $prefixScale), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $wPre  = if ($prefix) { $g.MeasureString($prefix, $fSub, 9999, $sfM).Width } else { 0 }
    $wMain = if ($main)   { $g.MeasureString($main, $fMain, 9999, $sfM).Width } else { 0 }
    $wSuf  = if ($suffix) { $g.MeasureString($suffix, $fSub, 9999, $sfM).Width } else { 0 }
    $gap1  = if ($prefix -and $main) { $px * 0.20 } else { 0 }
    $gap2  = if ($suffix -and $main) { $px * 0.20 } else { 0 }
    $sum   = $wPre + $gap1 + $wMain + $gap2 + $wSuf
    $fMain.Dispose(); $fSub.Dispose()
    if ($sum -le $maxW) { return $px }
    $px -= 1.0
  }
  return 6.0
}

function Draw-MixedLineBaseline($g, [float]$yBase, [float]$totalW, [string]$prefix, [string]$main, [string]$suffix, [string]$fontFam, [float]$maxPx, [float]$maxW, [System.Drawing.Color]$mutedCol, [System.Drawing.Color]$mainCol, [float]$prefixScale = 0.86) {
  $px = $maxPx
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  while ($px -gt 6) {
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

# Smart 1-line or 2-line renderer for To / Via tiles (wraps long station names cleanly into 2 lines!)
function Draw-MixedLineOrWrap($g, [float]$ySingle, [float]$yLine1, [float]$yLine2, [float]$totalW, [string]$prefix, [string]$main, [string]$suffix, [string]$fontFam, [float]$maxPx, [float]$wrapMaxPx, [float]$wrapThresholdPx, [float]$maxW, [System.Drawing.Color]$mutedCol, [System.Drawing.Color]$mainCol, [bool]$isCjk, [float]$prefixScale = 0.86) {
  $fit1 = Measure-MixedFitPx $g $prefix $main $suffix $fontFam $maxPx $maxW $prefixScale
  if ($fit1 -ge $wrapThresholdPx -or $main.Length -lt 6) {
    Draw-MixedLineBaseline $g $ySingle $totalW $prefix $main $suffix $fontFam $maxPx $maxW $mutedCol $mainCol $prefixScale
  } else {
    $parts = Split-TwoLines $main $isCjk
    if ($parts.Count -ge 2) {
      Draw-MixedLineBaseline $g $yLine1 $totalW $prefix $parts[0] '' $fontFam $wrapMaxPx $maxW $mutedCol $mainCol $prefixScale
      Draw-MixedLineBaseline $g $yLine2 $totalW '' $parts[1] $suffix $fontFam $wrapMaxPx $maxW $mutedCol $mainCol $prefixScale
    } else {
      Draw-MixedLineBaseline $g $ySingle $totalW $prefix $main $suffix $fontFam $maxPx $maxW $mutedCol $mainCol $prefixScale
    }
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

# 1b. [Line]_P[N] (2x1) Platform Header — with 3 languages (English / 中文 / Japanese Hiragana)
function Render-PlatformHeader($line, [string]$platNum, [string]$outFile, [int]$S) {
  $cv = New-Canvas 2 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $badge = Get-BadgeText 'AR' $line.line_code
  $lineHi = Get-LineHira $line.line_code

  if ($lineHi) {
    Draw-LineBadge $g (58 * $S) (34 * $S) (46 * $S) $badge $acc

    $fEn = New-FitFont $g $line.name 'Noto Sans' (11.0 * $S) (112 * $S) ([System.Drawing.FontStyle]::Regular) (6.0 * $S)
    Draw-BaselineText $g $line.name $fEn ([System.Drawing.Brushes]::White) (58 * $S) (73.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fEn.Dispose()

    $fZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (20.0 * $S) (112 * $S) ([System.Drawing.FontStyle]::Regular) (9.0 * $S)
    Draw-BaselineText $g $line.name_zh $fZh ([System.Drawing.Brushes]::White) (58 * $S) (98.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fZh.Dispose()

    $bHi = New-Object System.Drawing.SolidBrush (Parse-HexColor '#DCE2EA')
    $fHi = New-FitFont $g $lineHi 'Noto Sans JP' (11.5 * $S) (112 * $S) ([System.Drawing.FontStyle]::Regular) (6.0 * $S)
    Draw-BaselineText $g $lineHi $fHi $bHi (58 * $S) (115.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fHi.Dispose(); $bHi.Dispose()
  } else {
    Draw-LineBadge $g (58 * $S) (39 * $S) (50 * $S) $badge $acc

    $fEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (112 * $S)
    Draw-BaselineText $g $line.name $fEn ([System.Drawing.Brushes]::White) (58 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
    $fEn.Dispose()

    $fZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (21 * $S) (112 * $S)
    Draw-BaselineText $g $line.name_zh $fZh ([System.Drawing.Brushes]::White) (58 * $S) (110 * $S) ([System.Drawing.StringAlignment]::Center)
    $fZh.Dispose()
  }

  $bDiv = New-Object System.Drawing.SolidBrush (Parse-HexColor '#B8B8B8')
  $g.FillRectangle($bDiv, (126.5 * $S), (19 * $S), (2.5 * $S), (98 * $S))
  $bDiv.Dispose()

  Draw-InkCentered $g $platNum 'Bahnschrift SemiCondensed' (192 * $S) (68 * $S) (106 * $S) (104 * $S) (74 * $S) ([System.Drawing.Color]::White)

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1c. [Line]_To_[Dest] (1x1) — Auto-wraps very long names into 2 crisp lines!
function Render-ToTile($line, [string]$en, [string]$zh, [string]$hira, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $muted = Parse-HexColor '#B8B8B8'
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  Draw-MixedLineOrWrap $g (43.5 * $S) (28.0 * $S) (43.0 * $S) $cv.W 'To' $en '' 'Noto Sans' (14 * $S) (13.0 * $S) (10.5 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) $false 0.92
  Draw-MixedLineOrWrap $g (78.5 * $S) (67.0 * $S) (87.5 * $S) $cv.W '往' $zh '' 'Noto Sans TC' (24 * $S) (18.5 * $S) (15.5 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) $true 0.88
  if ($hira) {
    Draw-MixedLineOrWrap $g (104.5 * $S) (104.0 * $S) (118.5 * $S) $cv.W '' $hira '行' 'Noto Sans JP' (14.5 * $S) (12.5 * $S) (10.5 * $S) (118 * $S) $muted ([System.Drawing.Color]::White) $true 0.92
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# Helper for multi-run centered text on 1x1 To tiles
function New-TextRun([string]$t, [bool]$m = $false, [float]$sc = 1.0, $col = $null) {
  return [PSCustomObject]@{ t = $t; m = $m; sc = $sc; col = $col }
}

function Draw-CenteredTextRuns($g, [float]$areaW, [float]$maxW, [float]$yBase, [object[]]$runs, [string]$fam, [float]$maxPx, [float]$minPx, [System.Drawing.Color]$mutedCol, [System.Drawing.Color]$whtCol, [System.Drawing.FontStyle]$style = [System.Drawing.FontStyle]::Regular, [float]$xOffset = 0.0) {
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  $px = $maxPx
  while ($px -ge $minPx) {
    $tot = 0.0; $ws = @(); $fs = @()
    for ($i = 0; $i -lt $runs.Count; $i++) {
      $r = $runs[$i]
      $f = New-Object System.Drawing.Font($fam, [float]([Math]::Max(3.0, $px * $r.sc)), $style, [System.Drawing.GraphicsUnit]::Pixel)
      $w = $g.MeasureString($r.t, $f, 9999, $sfM).Width
      $fs += $f; $ws += $w; $tot += $w
      if ($i -gt 0) { $tot += $px * 0.16 }
    }
    if ($tot -le $maxW -or $px -le ($minPx + 0.75)) {
      $x = $xOffset + ($areaW - $tot) / 2.0
      for ($i = 0; $i -lt $runs.Count; $i++) {
        if ($i -gt 0) { $x += $px * 0.16 }
        $c = if ($runs[$i].col -ne $null) { $runs[$i].col } elseif ($runs[$i].m) { $mutedCol } else { $whtCol }
        $br = New-Object System.Drawing.SolidBrush $c
        Draw-BaselineText $g $runs[$i].t $fs[$i] $br $x $yBase ([System.Drawing.StringAlignment]::Near)
        $br.Dispose()
        $x += $ws[$i]
        $fs[$i].Dispose()
      }
      return
    }
    foreach ($f in $fs) { $f.Dispose() }
    $px -= 0.75
  }
}

# 1c-dual. Dual/Multi-Terminus 1x1 To Tile — Style A (Centered, for branched lines like A12!)
function Render-DualToTile($line, $dests, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $muted = Parse-HexColor '#B8B8B8'
  $wht = [System.Drawing.Color]::White
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  $maxW = 115.0 * $S
  $d1 = $dests[0]; $d2 = $dests[1]

  # 1. English (wraps ultra-long 2nd station name cleanly into 2 lines!)
  $d2Fit = Measure-MixedFitPx $g '' $d2.en '' 'Noto Sans' (12.6 * $S) $maxW 1.0
  if ($d2Fit -lt (8.2 * $S) -and $d2.en.Length -ge 20) {
    $ep = Split-TwoLines $d2.en $false
    Draw-CenteredTextRuns $g $cv.W $maxW (23.5 * $S) @((New-TextRun 'To' $true 0.90), (New-TextRun $d1.en $false 1.0), (New-TextRun '/' $true 0.95)) 'Noto Sans' (11.8 * $S) (6.5 * $S) $muted $wht
    Draw-CenteredTextRuns $g $cv.W $maxW (36.5 * $S) @((New-TextRun $ep[0] $false 1.0)) 'Noto Sans' (10.5 * $S) (6.2 * $S) $muted $wht
    Draw-CenteredTextRuns $g $cv.W $maxW (48.0 * $S) @((New-TextRun $ep[1] $false 1.0)) 'Noto Sans' (10.5 * $S) (6.2 * $S) $muted $wht
  } else {
    Draw-CenteredTextRuns $g $cv.W $maxW (28.0 * $S) @((New-TextRun 'To' $true 0.90), (New-TextRun $d1.en $false 1.0), (New-TextRun '/' $true 0.95)) 'Noto Sans' (12.8 * $S) (6.5 * $S) $muted $wht
    Draw-CenteredTextRuns $g $cv.W $maxW (44.0 * $S) @((New-TextRun $d2.en $false 1.0)) 'Noto Sans' (12.8 * $S) (6.5 * $S) $muted $wht
  }

  # 2. Traditional Chinese
  $zhCheckPx = Measure-MixedFitPx $g '往' "$($d1.zh) / $($d2.zh)" '' 'Noto Sans TC' (19.0 * $S) $maxW 0.86
  if ($zhCheckPx -ge (12.5 * $S)) {
    Draw-CenteredTextRuns $g $cv.W $maxW (74.5 * $S) @((New-TextRun '往' $true 0.86), (New-TextRun $d1.zh $false 1.0), (New-TextRun '/' $true 0.90), (New-TextRun $d2.zh $false 1.0)) 'Noto Sans TC' (19.0 * $S) (9.5 * $S) $muted $wht
  } else {
    Draw-CenteredTextRuns $g $cv.W $maxW (67.5 * $S) @((New-TextRun '往' $true 0.86), (New-TextRun $d1.zh $false 1.0), (New-TextRun '/' $true 0.90)) 'Noto Sans TC' (16.0 * $S) (9.0 * $S) $muted $wht
    Draw-CenteredTextRuns $g $cv.W $maxW (84.5 * $S) @((New-TextRun $d2.zh $false 1.0)) 'Noto Sans TC' (16.0 * $S) (9.0 * $S) $muted $wht
  }

  # 3. Japanese Hiragana
  if ($d1.hira -or $d2.hira) {
    $hiCheckPx = Measure-MixedFitPx $g '' "$($d1.hira) / $($d2.hira)" '行' 'Noto Sans JP' (12.5 * $S) $maxW 0.90
    if ($hiCheckPx -ge (10.5 * $S)) {
      Draw-CenteredTextRuns $g $cv.W $maxW (104.5 * $S) @((New-TextRun $d1.hira $false 1.0), (New-TextRun '/' $true 0.92), (New-TextRun $d2.hira $false 1.0), (New-TextRun '行' $true 0.90)) 'Noto Sans JP' (12.5 * $S) (6.5 * $S) $muted $wht
    } else {
      Draw-CenteredTextRuns $g $cv.W $maxW (100.5 * $S) @((New-TextRun $d1.hira $false 1.0), (New-TextRun '/' $true 0.92)) 'Noto Sans JP' (11.8 * $S) (6.5 * $S) $muted $wht
      Draw-CenteredTextRuns $g $cv.W $maxW (116.5 * $S) @((New-TextRun $d2.hira $false 1.0), (New-TextRun '行' $true 0.90)) 'Noto Sans JP' (11.8 * $S) (6.5 * $S) $muted $wht
    }
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# Helper: draw "(badge) To <DestEn>" with GRAY "To" and WHITE destination name!
function Draw-ThroughBadgeToEn($g, [float]$centerX, [float]$maxW, [float]$yBase, [float]$badgeCy, [float]$bd, [string]$badgeTxt, $badgeCol, [string]$enTxt, [float]$maxFontPx, [int]$S) {
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  $px = $maxFontPx
  $g1 = 3.0 * $S; $g2 = 2.2 * $S
  while ($px -ge (6.0 * $S)) {
    $fTo = New-Object System.Drawing.Font('Noto Sans', ($px * 0.88), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $fEn = New-Object System.Drawing.Font('Noto Sans', $px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $wTo = $g.MeasureString('To', $fTo, 999, $sfM).Width
    $wEn = $g.MeasureString($enTxt, $fEn, 999, $sfM).Width
    $tot = $bd + $g1 + $wTo + $g2 + $wEn
    if ($tot -le $maxW -or $px -le (6.5 * $S)) {
      $x = $centerX - $tot / 2.0
      Draw-LineBadge $g ($x + $bd / 2.0) $badgeCy $bd $badgeTxt $badgeCol
      $bGray = New-Object System.Drawing.SolidBrush (Parse-HexColor '#B8B8B8')
      Draw-BaselineText $g 'To' $fTo $bGray ($x + $bd + $g1) $yBase ([System.Drawing.StringAlignment]::Near)
      Draw-BaselineText $g $enTxt $fEn ([System.Drawing.Brushes]::White) ($x + $bd + $g1 + $wTo + $g2) $yBase ([System.Drawing.StringAlignment]::Near)
      $bGray.Dispose(); $fTo.Dispose(); $fEn.Dispose()
      return
    }
    $fTo.Dispose(); $fEn.Dispose()
    $px -= 0.75
  }
}

# 1c-dual-th. S3b Seamless Vertical-Bar Dual-Terminus + Through-Service 1x1 To Tile (e.g. A24 Leviathan Reach + (16) Sinnam!)
# Exact Bread specs:
# - Seamless #545454 dark gray with left vertical line-color bars (main line upper, through line lower)
# - Gray "To" (#B8B8B8)
# - Japanese Hiragana BELOW Chinese ("往 新南" -> "しんなん 行")
# - NO abbreviations in green through-service note (auto-scales down cleanly to fit full station name!)
function Render-DualThroughToTile($line, $mainDest, $thDest, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $thCol = Parse-HexColor $thDest.toColor
  $muted = Parse-HexColor '#B8B8B8'
  $wht = [System.Drawing.Color]::White
  $g.Clear((Parse-HexColor '#545454'))

  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  # Left vertical color bars (main line upper y=11..54, through line lower y=62..123)
  $g.FillRectangle($bAcc, (5 * $S), (11 * $S), (3.5 * $S), (43 * $S))
  $bAcc.Dispose()
  $bTh = New-Object System.Drawing.SolidBrush $thCol
  $g.FillRectangle($bTh, (5 * $S), (62 * $S), (3.5 * $S), (61 * $S))
  $bTh.Dispose()

  $pDiv = New-Object System.Drawing.Pen (Parse-HexColor '#737A84'), (1.0 * $S)
  $g.DrawLine($pDiv, (5 * $S), (58.0 * $S), (122 * $S), (58.0 * $S))
  $pDiv.Dispose()

  $innerW = 109.0 * $S; $innerOff = 12.0 * $S; $innerCx = $innerOff + $innerW / 2.0

  # Upper deck: Main line terminus
  Draw-CenteredTextRuns $g $innerW $innerW (21.5 * $S) @((New-TextRun 'To' $true 0.90), (New-TextRun $mainDest.en $false 1.0)) 'Noto Sans' (11.4 * $S) (6.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  Draw-CenteredTextRuns $g $innerW $innerW (39.5 * $S) @((New-TextRun '往' $true 0.85), (New-TextRun $mainDest.zh $false 1.0)) 'Noto Sans TC' (16.5 * $S) (9.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  if ($mainDest.hira) {
    Draw-CenteredTextRuns $g $innerW $innerW (51.5 * $S) @((New-TextRun $mainDest.hira $false 1.0), (New-TextRun '行' $true 0.90)) 'Noto Sans JP' (9.2 * $S) (5.8 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  }

  # Lower deck: Through-service terminus (cleanly matches upper deck: gray "To", Hiragana directly under Chinese!)
  Draw-CenteredTextRuns $g $innerW $innerW (72.5 * $S) @((New-TextRun 'To' $true 0.90), (New-TextRun $thDest.en $false 1.0)) 'Noto Sans' (11.4 * $S) (6.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  Draw-CenteredTextRuns $g $innerW $innerW (89.5 * $S) @((New-TextRun '往' $true 0.85), (New-TextRun $thDest.zh $false 1.0)) 'Noto Sans TC' (16.2 * $S) (9.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  if ($thDest.hira) {
    Draw-CenteredTextRuns $g $innerW $innerW (101.0 * $S) @((New-TextRun $thDest.hira $false 1.0), (New-TextRun '行' $true 0.90)) 'Noto Sans JP' (9.0 * $S) (5.8 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  }

  # Footer: [經原灣半島直通 / via Archebay Peninsula] + (16) circle badge vertically centered between ZH & EN lines!
  $noteCol = [System.Drawing.Color]::FromArgb(255, [int]([Math]::Min(255, $thCol.R * 0.55 + 125)), [int]([Math]::Min(255, $thCol.G * 0.55 + 135)), [int]([Math]::Min(255, $thCol.B * 0.55 + 125)))
  $bNote = New-Object System.Drawing.SolidBrush $noteCol
  $zhNote = "經$($thDest.atZh)直通"
  $enNote = "via $($thDest.atEn)"
  $bdF = 16.5 * $S
  $gapF = 3.5 * $S
  $maxTxtW = $innerW - $bdF - $gapF
  $fN1 = New-FitFont $g $zhNote 'Noto Sans TC' (8.8 * $S) $maxTxtW ([System.Drawing.FontStyle]::Regular) (4.6 * $S)
  $fN2 = New-FitFont $g $enNote 'Noto Sans'    (7.6 * $S) $maxTxtW ([System.Drawing.FontStyle]::Regular) (4.2 * $S)
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  $wN1 = $g.MeasureString($zhNote, $fN1, 999, $sfM).Width
  $wN2 = $g.MeasureString($enNote, $fN2, 999, $sfM).Width
  $txtBlockW = [Math]::Max($wN1, $wN2)
  $totFootW = $txtBlockW + $gapF + $bdF
  $fx0 = $innerCx - $totFootW / 2.0
  $txtRightX = $fx0 + $txtBlockW
  Draw-BaselineText $g $zhNote $fN1 $bNote $txtRightX (113.0 * $S) ([System.Drawing.StringAlignment]::Far)
  Draw-BaselineText $g $enNote $fN2 $bNote $txtRightX (122.2 * $S) ([System.Drawing.StringAlignment]::Far)
  Draw-LineBadge $g ($txtRightX + $gapF + $bdF / 2.0) (114.2 * $S) $bdF $thDest.toBadge $thCol
  $fN1.Dispose(); $fN2.Dispose(); $bNote.Dispose()

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 1c-single-th. Single-Terminus Through-Service 1x1 To Tile (for branch-only platforms like A24 Branch A heading to Sinnam!)
function Render-SingleThroughToTile($line, $thDest, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $thCol = Parse-HexColor $thDest.toColor
  $muted = Parse-HexColor '#B8B8B8'
  $wht = [System.Drawing.Color]::White
  $g.Clear((Parse-HexColor '#545454'))

  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()
  $bTh = New-Object System.Drawing.SolidBrush $thCol
  $g.FillRectangle($bTh, (5 * $S), (14 * $S), (3.8 * $S), (104 * $S))
  $bTh.Dispose()

  $innerW = 109.0 * $S; $innerOff = 12.0 * $S; $innerCx = $innerOff + $innerW / 2.0
  Draw-CenteredTextRuns $g $innerW $innerW (36.5 * $S) @((New-TextRun 'To' $true 0.90), (New-TextRun $thDest.en $false 1.0)) 'Noto Sans' (14.5 * $S) (7.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  Draw-CenteredTextRuns $g $innerW $innerW (66.5 * $S) @((New-TextRun '往' $true 0.86), (New-TextRun $thDest.zh $false 1.0)) 'Noto Sans TC' (23.5 * $S) (10.0 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  if ($thDest.hira) {
    Draw-CenteredTextRuns $g $innerW $innerW (86.0 * $S) @((New-TextRun $thDest.hira $false 1.0), (New-TextRun '行' $true 0.90)) 'Noto Sans JP' (13.0 * $S) (6.5 * $S) $muted $wht ([System.Drawing.FontStyle]::Regular) $innerOff
  }

  $noteCol = [System.Drawing.Color]::FromArgb(255, [int]([Math]::Min(255, $thCol.R * 0.55 + 125)), [int]([Math]::Min(255, $thCol.G * 0.55 + 135)), [int]([Math]::Min(255, $thCol.B * 0.55 + 125)))
  $bNote = New-Object System.Drawing.SolidBrush $noteCol
  $zhNote = "經$($thDest.atZh)直通"
  $enNote = "via $($thDest.atEn)"
  $bdF = 18.5 * $S
  $gapF = 4.0 * $S
  $maxTxtW = $innerW - $bdF - $gapF
  $fN1 = New-FitFont $g $zhNote 'Noto Sans TC' (10.0 * $S) $maxTxtW ([System.Drawing.FontStyle]::Regular) (5.0 * $S)
  $fN2 = New-FitFont $g $enNote 'Noto Sans'    (8.6 * $S) $maxTxtW ([System.Drawing.FontStyle]::Regular) (4.4 * $S)
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  $wN1 = $g.MeasureString($zhNote, $fN1, 999, $sfM).Width
  $wN2 = $g.MeasureString($enNote, $fN2, 999, $sfM).Width
  $txtBlockW = [Math]::Max($wN1, $wN2)
  $totFootW = $txtBlockW + $gapF + $bdF
  $fx0 = $innerCx - $totFootW / 2.0
  $txtRightX = $fx0 + $txtBlockW
  Draw-BaselineText $g $zhNote $fN1 $bNote $txtRightX (106.5 * $S) ([System.Drawing.StringAlignment]::Far)
  Draw-BaselineText $g $enNote $fN2 $bNote $txtRightX (117.5 * $S) ([System.Drawing.StringAlignment]::Far)
  Draw-LineBadge $g ($txtRightX + $gapF + $bdF / 2.0) (108.5 * $S) $bdF $thDest.toBadge $thCol
  $fN1.Dispose(); $fN2.Dispose(); $bNote.Dispose()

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
    Draw-MixedLineOrWrap $g (27 * $S) (19.5 * $S) (30.5 * $S) $cv.W 'via' $en '' 'Noto Sans' (12.5 * $S) (10.5 * $S) (9.2 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) $false 0.90
    Draw-MixedLineOrWrap $g (51 * $S) (45.5 * $S) (59.5 * $S) $cv.W '經' $zh '' 'Noto Sans TC' (19 * $S) (13.5 * $S) (12.5 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) $true 0.85
    if ($hira) {
      Draw-MixedLineOrWrap $g (70 * $S) (68.0 * $S) (77.0 * $S) $cv.W '' $hira '経由' 'Noto Sans JP' (11.5 * $S) (9.5 * $S) (8.5 * $S) (116 * $S) $muted ([System.Drawing.Color]::White) $true 0.90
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

# 1d-circ. [Line]_[CW|ACW]_[L|R](_[Via]) (2x1) — Design C1 Combined Circular Direction + Via + 7 Chevrons
function Render-CircularDirVia2x1($line, [bool]$isClockwise, [string]$dir, [string]$viaEn, [string]$viaZh, [string]$viaHi, [string]$cwHex, [string]$acwHex, [string]$outFile, [int]$S) {
  $cv = New-Canvas 2 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)

  $dirCol = if ($isClockwise) { Parse-HexColor $cwHex } else { Parse-HexColor $acwHex }
  $muted  = Parse-HexColor '#C8CFD8'
  $wht    = [System.Drawing.Color]::White

  $enDir = if ($isClockwise) { 'Clockwise' } else { 'Anticlockwise' }
  $zhDir = if ($isClockwise) { '順時針' } else { '逆時針' }
  $jpDir = if ($isClockwise) { '時計回り' } else { '反時計回り' }

  $drawCircRow = {
    param([float]$yBase, [string]$dTxt, [string]$pTxt, [string]$stTxt, [string]$sTxt, [string]$fam, [float]$maxPx, [float]$maxW)
    $px = $maxPx
    $sfM = [System.Drawing.StringFormat]::GenericTypographic
    while ($px -gt 6) {
      $fD = New-Object System.Drawing.Font($fam, $px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
      $fM = New-Object System.Drawing.Font($fam, $px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
      $fP = New-Object System.Drawing.Font($fam, ($px * 0.88), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
      $wD = $g.MeasureString($dTxt, $fD, 9999, $sfM).Width
      $wP = if ($pTxt) { $g.MeasureString($pTxt, $fP, 9999, $sfM).Width } else { 0 }
      $wS = if ($stTxt) { $g.MeasureString($stTxt, $fM, 9999, $sfM).Width } else { 0 }
      $wE = if ($sTxt) { $g.MeasureString($sTxt, $fP, 9999, $sfM).Width } else { 0 }
      $g1 = if ($pTxt -or $stTxt) { $px * 0.34 } else { 0 }
      $g2 = if ($pTxt -and $stTxt) { $px * 0.22 } else { 0 }
      $g3 = if ($stTxt -and $sTxt) { $px * 0.20 } else { 0 }
      $tot = $wD + $g1 + $wP + $g2 + $wS + $g3 + $wE
      if ($tot -le $maxW) {
        $x = ($cv.W - $tot) / 2.0
        $bD = New-Object System.Drawing.SolidBrush $dirCol
        $bP = New-Object System.Drawing.SolidBrush $muted
        $bW = New-Object System.Drawing.SolidBrush $wht
        Draw-BaselineText $g $dTxt $fD $bD $x $yBase ([System.Drawing.StringAlignment]::Near); $x += $wD + $g1
        if ($pTxt)  { Draw-BaselineText $g $pTxt  $fP $bP $x $yBase ([System.Drawing.StringAlignment]::Near); $x += $wP + $g2 }
        if ($stTxt) { Draw-BaselineText $g $stTxt $fM $bW $x $yBase ([System.Drawing.StringAlignment]::Near); $x += $wS + $g3 }
        if ($sTxt)  { Draw-BaselineText $g $sTxt  $fP $bP $x $yBase ([System.Drawing.StringAlignment]::Near) }
        $bD.Dispose(); $bP.Dispose(); $bW.Dispose(); $fD.Dispose(); $fM.Dispose(); $fP.Dispose()
        return
      }
      $fD.Dispose(); $fM.Dispose(); $fP.Dispose()
      $px -= 1.0
    }
  }

  if ($viaEn) {
    & $drawCircRow (27.5 * $S) $enDir 'via' $viaEn ''     'Noto Sans'    (14.5 * $S) (242 * $S)
    & $drawCircRow (54.0 * $S) $zhDir '經'  $viaZh ''     'Noto Sans TC' (23.0 * $S) (242 * $S)
    if ($viaHi) {
      & $drawCircRow (73.5 * $S) $jpDir ''  $viaHi '経由' 'Noto Sans JP' (14.5 * $S) (242 * $S)
    } else {
      & $drawCircRow (73.5 * $S) $jpDir ''  ''     ''     'Noto Sans JP' (14.5 * $S) (242 * $S)
    }
  } else {
    & $drawCircRow (27.5 * $S) $enDir '' '' '' 'Noto Sans'    (16.0 * $S) (242 * $S)
    & $drawCircRow (54.0 * $S) $zhDir '' '' '' 'Noto Sans TC' (24.5 * $S) (242 * $S)
    & $drawCircRow (73.5 * $S) $jpDir '' '' '' 'Noto Sans JP' (15.0 * $S) (242 * $S)
  }

  $yTop = 83.5 * $S; $yMid = 100.5 * $S; $yBot = 117.5 * $S
  $thick = 16.5 * $S; $depth = 16.5 * $S
  $nChev = 7; $step = 30.5 * $S
  $totalChevW = ($nChev - 1) * $step + $thick + $depth
  $startX = ($cv.W - $totalChevW) / 2.0
  for ($i = 0; $i -lt $nChev; $i++) {
    $x0 = $startX + $i * $step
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

# 1f. [Line]_NS_[Next] (1x1) — Auto-wraps very long names into 2 crisp lines!
function Render-NSStationTile($line, [string]$en, [string]$zh, [string]$hira, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  Draw-MixedLineOrWrap $g (43.5 * $S) (28.0 * $S) (43.0 * $S) $cv.W '' $en '' 'Noto Sans' (15.0 * $S) (13.0 * $S) (10.5 * $S) (118 * $S) ([System.Drawing.Color]::White) ([System.Drawing.Color]::White) $false 1.0
  Draw-MixedLineOrWrap $g (78.5 * $S) (67.0 * $S) (87.5 * $S) $cv.W '' $zh '' 'Noto Sans TC' (23.0 * $S) (18.5 * $S) (15.5 * $S) (118 * $S) ([System.Drawing.Color]::White) ([System.Drawing.Color]::White) $true 1.0
  if ($hira) {
    Draw-MixedLineOrWrap $g (104.5 * $S) (104.0 * $S) (118.5 * $S) $cv.W '' $hira '' 'Noto Sans JP' (15.5 * $S) (12.5 * $S) (10.5 * $S) (118 * $S) ([System.Drawing.Color]::White) ([System.Drawing.Color]::White) $true 1.0
  }

  $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# Helper to build separated interchange data:
# - EXCLUDES the current line the passenger is riding (and excludes integrated CO corridor)
# - Separates direct interchanges at this station from connected stations (station_connections table)
function Get-StationInterchangeData($line, $interchanges, $connStations, [string[]]$extraExcludeCodes = @()) {
  $selfKey = "AR:$($line.line_code)"

  # 1. Direct transfer lines at this station (excluding current line, CO, and any through-service target line)
  $direct = @()
  $seenDirect = @{ $selfKey = $true }
  foreach ($ec in @($extraExcludeCodes)) {
    if ($ec) { $seenDirect["AR:$ec"] = $true }
  }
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
  foreach ($ec in @($extraExcludeCodes)) { if ($ec) { $seenManifest["AR:$ec"] = $true } }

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

# 1h. [Line]_[Station]_Route_[Forward|Backward]_[R|L] (4x1 Variant 1A Route Strip)
# - Current station (highlighted white card + 本站 / Here · 当駅) with gray passed-section line behind it (if prior stops exist)
# - Up to next 5 stations in full 3 languages (Hiragana + Traditional Chinese + English)
# - Smart Interchange Overflow: Rule A (AR lines larger, other companies smaller) -> Rule B (scale down further if mega-hub)
# - Connecting stations in 3-language capsules (Hiragana + ⇄ ZH + EN) WITH their actual transfer line circles
# - Clean directional arrow + trilingual remaining stop count (+N / 站·駅 / stops)
function Measure-TierRows([int]$count, [float]$d, [float]$gap, [float]$boxW) {
  if ($count -le 0) { return @{ rows = 0; perRow = 1; h = 0.0 } }
  $perRow = [Math]::Max(1, [int][Math]::Floor(($boxW + $gap) / ($d + $gap)))
  $rows = [int][Math]::Ceiling($count / [double]$perRow)
  $h = $rows * $d + ($rows - 1) * $gap
  return @{ rows = $rows; perRow = $perRow; h = $h }
}

function Draw-BadgeBlock($g, $items, [float]$cx, [float]$yStart, [float]$d, [float]$gap, [int]$perRow, [int]$S) {
  $n = $items.Count
  if ($n -le 0) { return $yStart }
  $rows = [int][Math]::Ceiling($n / [double]$perRow)
  $y = $yStart
  for ($r = 0; $r -lt $rows; $r++) {
    $sIdx = $r * $perRow
    $cnt = [Math]::Min($perRow, $n - $sIdx)
    $rowW = $cnt * $d + ($cnt - 1) * $gap
    $x0 = $cx - $rowW / 2.0
    $cy = $y + $d / 2.0
    for ($i = 0; $i -lt $cnt; $i++) {
      $ic = $items[$sIdx + $i]
      Draw-LineBadge $g (($x0 + $i * ($d + $gap) + $d / 2.0) * $S) ($cy * $S) ($d * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
    }
    $y += $d + $gap
  }
  return $y
}

function Draw-SmartDirectBadges($g, $directList, [float]$cx, [float]$yTop, [float]$boxW, [float]$boxH, [int]$S) {
  $all = @($directList)
  if ($all.Count -eq 0 -or $boxH -lt 6.0) { return $yTop }

  $arList    = @($all | Where-Object { $_.company -eq 'AR' })
  $otherList = @($all | Where-Object { $_.company -ne 'AR' })

  # Case 1: Plenty of room on a single row at comfortable size (<= 5 total lines)
  $gap0 = 1.8
  $dSingle = [Math]::Min(14.2, [Math]::Min($boxH, ($boxW - ($all.Count - 1) * $gap0) / [Math]::Max($all.Count, 1)))
  if ($dSingle -ge 11.8 -and $all.Count -le 5) {
    $rowW = $all.Count * $dSingle + ($all.Count - 1) * $gap0
    $x0 = $cx - $rowW / 2.0
    $cy = $yTop + $dSingle / 2.0
    for ($i = 0; $i -lt $all.Count; $i++) {
      $ic = $all[$i]
      Draw-LineBadge $g (($x0 + $i * ($dSingle + $gap0) + $dSingle / 2.0) * $S) ($cy * $S) ($dSingle * $S) $ic.badge (Parse-HexColor $ic.colour_hex)
    }
    return ($yTop + $dSingle + 2.0)
  }

  # Case 2 (Rule A first, then Rule B): Keep AR lines visibly LARGER than other company lines!
  $best = $null
  # Tier A: AR 13.6 down to 8.0, Other ~0.74x AR (min 5.8)
  for ($dAR = 13.6; $dAR -ge 5.4; $dAR -= 0.5) {
    $ratio = if ($dAR -ge 8.0) { 0.74 } else { 0.80 }
    $dOth = [Math]::Max(4.5, $dAR * $ratio)
    $gap = if ($dAR -ge 10.0) { 1.6 } elseif ($dAR -ge 7.5) { 1.3 } else { 1.0 }
    $mAR  = Measure-TierRows $arList.Count $dAR $gap $boxW
    $mOth = Measure-TierRows $otherList.Count $dOth $gap $boxW
    $midGap = if ($arList.Count -gt 0 -and $otherList.Count -gt 0) { 1.6 } else { 0.0 }
    $totH = $mAR.h + $midGap + $mOth.h
    if ($totH -le $boxH) {
      $best = @{ dAR = $dAR; dOth = $dOth; gap = $gap; perAR = $mAR.perRow; perOth = $mOth.perRow; midGap = $midGap; totH = $totH }
      break
    }
  }
  if (-not $best) {
    $gap = 0.9; $dAR = 5.4; $dOth = 4.4
    $mAR  = Measure-TierRows $arList.Count $dAR $gap $boxW
    $mOth = Measure-TierRows $otherList.Count $dOth $gap $boxW
    $best = @{ dAR = $dAR; dOth = $dOth; gap = $gap; perAR = $mAR.perRow; perOth = $mOth.perRow; midGap = 1.0; totH = ($mAR.h + $mOth.h + 1.0) }
  }

  $y = $yTop
  if ($arList.Count -gt 0) {
    $y = Draw-BadgeBlock $g $arList $cx $y $best.dAR $best.gap $best.perAR $S
    if ($otherList.Count -gt 0) { $y += ($best.midGap - $best.gap) }
  }
  if ($otherList.Count -gt 0) {
    $y = Draw-BadgeBlock $g $otherList $cx $y $best.dOth $best.gap $best.perOth $S
  }
  return ($y + 0.6)
}

function Draw-Route3LangStation($g, [float]$cx, [float]$maxW, [string]$hi, [string]$zh, [string]$en, [bool]$isCurrent, [int]$S) {
  $bMut = New-Object System.Drawing.SolidBrush (Parse-HexColor '#CBD5E1')
  $bHi  = New-Object System.Drawing.SolidBrush (Parse-HexColor '#E2E8F0')
  $colZ = [System.Drawing.Brushes]::White
  $colH = $bHi
  $colE = $bMut

  if ($isCurrent) {
    $rp = New-RoundRectPath (($cx - $maxW / 2.0 - 1.5) * $S) (10.5 * $S) (($maxW + 3.0) * $S) (38.5 * $S) (5.0 * $S)
    $g.FillPath([System.Drawing.Brushes]::White, $rp); $rp.Dispose()
    $colZ = [System.Drawing.Brushes]::Black
    $colH = New-Object System.Drawing.SolidBrush (Parse-HexColor '#334155')
    $colE = New-Object System.Drawing.SolidBrush (Parse-HexColor '#334155')
  }

  $padW = if ($isCurrent) { $maxW - 4.0 } else { $maxW - 3.5 }
  $zhPx = if ($isCurrent) { 14.0 } else { 14.0 }
  $enFit = New-FitFont $g $en 'Noto Sans' (7.6 * $S) ($padW * $S) ([System.Drawing.FontStyle]::Regular) (3.0 * $S)
  $wrapEn = ($enFit.Size -lt (5.1 * $S) -and $en.Length -ge 12)
  $enFit.Dispose()

  if ($hi) {
    $yHi = if ($wrapEn) { 17.5 } else { 19.8 }
    $fHi = New-FitFont $g $hi 'Noto Sans JP' (7.2 * $S) ($padW * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
    Draw-BaselineText $g $hi $fHi $colH ($cx * $S) ($yHi * $S) ([System.Drawing.StringAlignment]::Center)
    $fHi.Dispose()
  }
  $yZh = if ($wrapEn) { 31.8 } else { 35.2 }
  $fZh = New-FitFont $g $zh 'Noto Sans TC' ($zhPx * $S) ($padW * $S) ([System.Drawing.FontStyle]::Bold) (6.2 * $S)
  Draw-BaselineText $g $zh $fZh $colZ ($cx * $S) ($yZh * $S) ([System.Drawing.StringAlignment]::Center)
  $fZh.Dispose()

  if ($wrapEn) {
    $ep = Split-TwoLines $en $false
    $fE1 = New-FitFont $g $ep[0] 'Noto Sans' (6.2 * $S) ($padW * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
    $fE2 = New-FitFont $g $ep[1] 'Noto Sans' (6.2 * $S) ($padW * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
    Draw-BaselineText $g $ep[0] $fE1 $colE ($cx * $S) (40.5 * $S) ([System.Drawing.StringAlignment]::Center)
    Draw-BaselineText $g $ep[1] $fE2 $colE ($cx * $S) (47.0 * $S) ([System.Drawing.StringAlignment]::Center)
    $fE1.Dispose(); $fE2.Dispose()
  } else {
    $fEn = New-FitFont $g $en 'Noto Sans' (7.6 * $S) ($padW * $S) ([System.Drawing.FontStyle]::Regular) (3.0 * $S)
    Draw-BaselineText $g $en $fEn $colE ($cx * $S) (45.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fEn.Dispose()
  }

  if ($isCurrent) { $colH.Dispose(); $colE.Dispose() }
  $bMut.Dispose(); $bHi.Dispose()
}

function Draw-RouteConnCapsules($g, $connGroups, [float]$cx, [float]$colW, [float]$yTop, [float]$availH, [int]$S) {
  $conns = @($connGroups)
  if ($conns.Count -eq 0 -or $availH -lt 12.0) { return }

  $bCap = New-Object System.Drawing.SolidBrush (Parse-HexColor '#3D4148')
  $pCap = New-Object System.Drawing.Pen (Parse-HexColor '#828A96'), (0.9 * $S)
  $bSub = New-Object System.Drawing.SolidBrush (Parse-HexColor '#DCE2EA')

  $cGap = 1.6
  $maxCaps = [Math]::Min($conns.Count, 3)
  $pillW = $colW - 4.0
  $pillH = [Math]::Min(21.0, ($availH - ($maxCaps - 1) * $cGap) / $maxCaps)
  $y = $yTop

  for ($ci = 0; $ci -lt $maxCaps; $ci++) {
    $cs = $conns[$ci]
    $px = $cx - $pillW / 2.0
    $rp = New-RoundRectPath ($px * $S) ($y * $S) ($pillW * $S) ($pillH * $S) (3.5 * $S)
    $g.FillPath($bCap, $rp); $g.DrawPath($pCap, $rp); $rp.Dispose()

    $cLines = @($cs.lines)
    $cAR    = @($cLines | Where-Object { $_.company -eq 'AR' })
    $cOth   = @($cLines | Where-Object { $_.company -ne 'AR' })
    $nL     = $cLines.Count

    # Allocate right area for transfer badges (Rule A: AR bigger, Other smaller; wrap 2 rows if >=4 lines!)
    $maxBadgeAreaW = $pillW * 0.48
    $cRows = if ($nL -ge 4) { 2 } else { 1 }
    $perR  = [int][Math]::Ceiling($nL / [double]$cRows)
    $bgap  = 1.2
    $dMaxH = if ($cRows -eq 1) { [Math]::Min(12.2, $pillH - 4.0) } else { [Math]::Min(8.2, ($pillH - 3.6 - $bgap) / 2.0) }
    $dMaxW = ($maxBadgeAreaW - ($perR - 1) * $bgap) / [Math]::Max($perR, 1)
    $dBase = [Math]::Max(5.2, [Math]::Min($dMaxH, $dMaxW))
    $hasBothCo = ($cAR.Count -gt 0 -and $cOth.Count -gt 0)

    # Calculate exact width used by badges so left 3-language text gets maximum breathing room!
    $actualBadgeW = 0.0
    for ($r = 0; $r -lt $cRows; $r++) {
      $sI = $r * $perR; $cnt = [Math]::Min($perR, $nL - $sI); $rw = 0.0
      for ($k = 0; $k -lt $cnt; $k++) {
        $cl = $cLines[$sI + $k]
        $dd = if ($hasBothCo -and $cl.company -ne 'AR') { $dBase * 0.82 } else { $dBase }
        $rw += $dd + $(if ($k -gt 0) { $bgap } else { 0.0 })
      }
      if ($rw -gt $actualBadgeW) { $actualBadgeW = $rw }
    }

    # Dedicated left ⇄ icon column (vertically centered), ALL 3 languages cleanly left-aligned right beside it!
    $iconColW = 8.5
    $fSym = New-Object System.Drawing.Font('Noto Sans', (7.5 * $S), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    Draw-BaselineText $g '⇄' $fSym $bSub (($px + 5.2) * $S) (($y + $pillH / 2.0 + 2.6) * $S) ([System.Drawing.StringAlignment]::Center)
    $fSym.Dispose()

    $tx = $px + $iconColW + 1.5
    $textW = $pillW - $actualBadgeW - $iconColW - 6.0
    $csHi = Get-Hira $cs.en

    # Full 3-language stack cleanly left-aligned at $tx: Hiragana / ZH / English!
    if ($pillH -ge 17.0) {
      if ($csHi) {
        $fH = New-FitFont $g $csHi 'Noto Sans JP' (4.7 * $S) ($textW * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
        Draw-BaselineText $g $csHi $fH $bSub ($tx * $S) (($y + 5.6) * $S) ([System.Drawing.StringAlignment]::Near)
        $fH.Dispose()
      }
      $fZ = New-FitFont $g $cs.zh 'Noto Sans TC' (6.8 * $S) ($textW * $S) ([System.Drawing.FontStyle]::Bold) (4.4 * $S)
      Draw-BaselineText $g $cs.zh $fZ ([System.Drawing.Brushes]::White) ($tx * $S) (($y + 12.6) * $S) ([System.Drawing.StringAlignment]::Near)
      $fZ.Dispose()

      $fE = New-FitFont $g $cs.en 'Noto Sans' (4.8 * $S) ($textW * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
      Draw-BaselineText $g $cs.en $fE $bSub ($tx * $S) (($y + 18.2) * $S) ([System.Drawing.StringAlignment]::Near)
      $fE.Dispose()
    } else {
      # Ultra-compact 3-lang fallback when 3 connecting stations stack
      $fZ = New-FitFont $g $cs.zh 'Noto Sans TC' (6.2 * $S) ($textW * $S) ([System.Drawing.FontStyle]::Bold) (4.0 * $S)
      Draw-BaselineText $g $cs.zh $fZ ([System.Drawing.Brushes]::White) ($tx * $S) (($y + 7.5) * $S) ([System.Drawing.StringAlignment]::Near)
      $fZ.Dispose()
      $sub3 = if ($csHi) { "$csHi · $($cs.en)" } else { $cs.en }
      $fS = New-FitFont $g $sub3 'Noto Sans JP' (4.3 * $S) ($textW * $S) ([System.Drawing.FontStyle]::Regular) (3.2 * $S)
      Draw-BaselineText $g $sub3 $fS $bSub ($tx * $S) (($y + 13.5) * $S) ([System.Drawing.StringAlignment]::Near)
      $fS.Dispose()
    }

    # Draw connecting station badges on right side (right-aligned inside capsule)
    $bRight = $px + $pillW - 2.5
    $totBH = $cRows * $dBase + ($cRows - 1) * $bgap
    $by0 = $y + ($pillH - $totBH) / 2.0
    for ($r = 0; $r -lt $cRows; $r++) {
      $sI = $r * $perR; $cnt = [Math]::Min($perR, $nL - $sI)
      $rw = 0.0
      for ($k = 0; $k -lt $cnt; $k++) {
        $cl = $cLines[$sI + $k]
        $dd = if ($hasBothCo -and $cl.company -ne 'AR') { $dBase * 0.82 } else { $dBase }
        $rw += $dd + $(if ($k -gt 0) { $bgap } else { 0.0 })
      }
      $bx = $bRight - $rw
      $bcy = $by0 + $r * ($dBase + $bgap) + $dBase / 2.0
      for ($k = 0; $k -lt $cnt; $k++) {
        $cl = $cLines[$sI + $k]
        $dd = if ($hasBothCo -and $cl.company -ne 'AR') { $dBase * 0.82 } else { $dBase }
        Draw-LineBadge $g (($bx + $dd / 2.0) * $S) ($bcy * $S) ($dd * $S) $cl.badge (Parse-HexColor $cl.colour_hex)
        $bx += $dd + $bgap
      }
    }

    $y += $pillH + $cGap
  }

  $bCap.Dispose(); $pCap.Dispose(); $bSub.Dispose()
}

# Sleek minimalist Through-Service indicator (small target-line circle badge + "直通 / Through", clamped strictly clear of arrowheads!)
function Draw-ThroughTag($g, [float]$cx, [float]$yTrack, [string]$badgeTxt, [string]$colorHex, [int]$S, [bool]$compact = $false, [float]$minX = 4.0, [float]$maxX = 508.0) {
  $bMut = New-Object System.Drawing.SolidBrush (Parse-HexColor '#E2E8F0')
  $bd = if ($compact) { 9.8 } else { 11.8 }
  $yMid = $yTrack - $(if ($compact) { 14.0 } else { 16.0 })
  $fZ = New-FitFont $g '直通' 'Noto Sans TC' ($(if($compact){5.8}else{7.0}) * $S) (22 * $S) ([System.Drawing.FontStyle]::Bold) (4.2 * $S)
  $fE = New-FitFont $g 'Through' 'Noto Sans' ($(if($compact){4.4}else{5.2}) * $S) (24 * $S) ([System.Drawing.FontStyle]::Regular) (3.4 * $S)
  $sfM = [System.Drawing.StringFormat]::GenericTypographic
  $tw = [Math]::Max($g.MeasureString('直通', $fZ, 999, $sfM).Width, $g.MeasureString('Through', $fE, 999, $sfM).Width) / $S
  $totW = $bd + 2.0 + $tw
  $x0 = $cx - $totW / 2.0
  if (($x0 + $totW) -gt $maxX) { $x0 = $maxX - $totW }
  if ($x0 -lt $minX) { $x0 = $minX }

  Draw-LineBadge $g (($x0 + $bd / 2.0) * $S) ($yMid * $S) ($bd * $S) $badgeTxt (Parse-HexColor $colorHex)
  $tx = $x0 + $bd + 2.0
  Draw-BaselineText $g '直通' $fZ ([System.Drawing.Brushes]::White) ($tx * $S) (($yMid - 0.5) * $S) ([System.Drawing.StringAlignment]::Near)
  Draw-BaselineText $g 'Through' $fE $bMut ($tx * $S) (($yMid + $(if($compact){4.3}else{5.1})) * $S) ([System.Drawing.StringAlignment]::Near)

  $fZ.Dispose(); $fE.Dispose(); $bMut.Dispose()
}

# Compact 3-language station header for Design F2 dual-track Y-fork rows (generous top/middle clearance & auto-shrink!)
function Draw-Fork3LangStation($g, [float]$cx, [float]$yTrack, [float]$maxW, [string]$hi, [string]$zh, [string]$en, [bool]$isCurrent, [int]$S) {
  $bMut = New-Object System.Drawing.SolidBrush (Parse-HexColor '#D8DFE8')
  $bHi  = New-Object System.Drawing.SolidBrush (Parse-HexColor '#E8EDF3')
  $colZ = [System.Drawing.Brushes]::White; $colH = $bHi; $colE = $bMut

  $boxH = 25.0
  $topY = $yTrack - $boxH - 5.5

  if ($isCurrent) {
    $rp = New-RoundRectPath (($cx - $maxW / 2.0 - 1.5) * $S) ($topY * $S) (($maxW + 3.0) * $S) ($boxH * $S) (4.5 * $S)
    $g.FillPath([System.Drawing.Brushes]::White, $rp); $rp.Dispose()
    $colZ = [System.Drawing.Brushes]::Black
    $colH = New-Object System.Drawing.SolidBrush (Parse-HexColor '#334155')
    $colE = New-Object System.Drawing.SolidBrush (Parse-HexColor '#334155')
  }

  $fitW = ($maxW - 4.0) * $S
  if ($hi) {
    $fH = New-FitFont $g $hi 'Noto Sans JP' (5.3 * $S) $fitW ([System.Drawing.FontStyle]::Regular) (3.2 * $S)
    Draw-BaselineText $g $hi $fH $colH ($cx * $S) (($topY + 5.8) * $S) ([System.Drawing.StringAlignment]::Center)
    $fH.Dispose()
  }
  $fZ = New-FitFont $g $zh 'Noto Sans TC' (10.8 * $S) $fitW ([System.Drawing.FontStyle]::Bold) (5.6 * $S)
  Draw-BaselineText $g $zh $fZ $colZ ($cx * $S) (($topY + 16.0) * $S) ([System.Drawing.StringAlignment]::Center)
  $fZ.Dispose()

  $fE = New-FitFont $g $en 'Noto Sans' (5.7 * $S) $fitW ([System.Drawing.FontStyle]::Regular) (3.2 * $S)
  Draw-BaselineText $g $en $fE $colE ($cx * $S) (($topY + 22.8) * $S) ([System.Drawing.StringAlignment]::Center)
  $fE.Dispose()

  if ($isCurrent) { $colH.Dispose(); $colE.Dispose() }
  $bMut.Dispose(); $bHi.Dispose()
}

# Design F2: Seamless Frameless Symmetric Y-Fork 4x1 Route Strip
# - Seamless #545454 background (zero outer dark box!)
# - Upper Main & Lower Branch stations STRICTLY vertically aligned on shared column X coordinates!
# - Zero top/bottom/arrowhead clipping + full 3 languages & Rule A/B interchanges!
function Render-RouteFork4x1($line, $trunkStops, [bool]$hasPrev, $mainProng, [bool]$mainHasMore, $branchProng, [bool]$brHasMore, $throughInfo, [string]$dir, [string]$outFile, [int]$S) {
  $cv = New-Canvas 4 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)

  $bMut = New-Object System.Drawing.SolidBrush (Parse-HexColor '#D8DFE8')
  $yMid = 69.5; $yTop = 40.5; $yBot = 98.5

  $tr = @($trunkStops)   # [0] = Current station, ..., [-1] = Junction station!
  $mp = @($mainProng)    # Up to 3 main stations after junction
  $bp = @($branchProng)  # Up to 3 branch stations after junction

  $nTr = $tr.Count
  $nM  = $mp.Count
  $nB  = $bp.Count
  $nCols = [Math]::Max($nM, $nB)

  # Layout X columns symmetrically for R or L across ALL trunk lengths (nTr = 1..5 -> dist 0..4)!
  if ($nTr -eq 1) {
    $trunkXs = @(if ($dir -eq 'R') { 52.0 } else { 460.0 })
    $prongStart = if ($dir -eq 'R') { 130.0 } else { 382.0 }
  } elseif ($nTr -eq 2) {
    $trunkXs = if ($dir -eq 'R') { @(40.0, 120.0) } else { @(472.0, 392.0) }
    $prongStart = if ($dir -eq 'R') { 184.0 } else { 328.0 }
  } elseif ($nTr -eq 3) {
    $trunkXs = if ($dir -eq 'R') { @(38.0, 102.0, 166.0) } else { @(474.0, 410.0, 346.0) }
    $prongStart = if ($dir -eq 'R') { 216.0 } else { 296.0 }
  } elseif ($nTr -eq 4) {
    $trunkXs = if ($dir -eq 'R') { @(38.0, 102.0, 166.0, 230.0) } else { @(474.0, 410.0, 346.0, 282.0) }
    $prongStart = if ($dir -eq 'R') { 280.0 } else { 232.0 }
  } else {
    $trunkXs = if ($dir -eq 'R') { @(36.0, 99.0, 162.0, 225.0, 288.0) } else { @(476.0, 413.0, 350.0, 287.0, 224.0) }
    $prongStart = if ($dir -eq 'R') { 340.0 } else { 172.0 }
  }
  $xCur  = $trunkXs[0]
  $xJunc = $trunkXs[$nTr - 1]

  # SHARED prongEnd & colXs so Upper Main & Lower Branch stations are 100% VERTICALLY ALIGNED!
  $handoffIsLast = ($throughInfo -and $nB -gt 0 -and ([string]$bp[$nB - 1].name_en -eq [string]$throughInfo.atStation))
  $anyHasMore = ($mainHasMore -or $brHasMore)
  $prongEnd = if ($dir -eq 'R') {
    if ($handoffIsLast) { 436.0 } elseif ($anyHasMore) { 484.0 } else { 498.0 }
  } else {
    if ($handoffIsLast) { 76.0 } elseif ($anyHasMore) { 28.0 } else { 14.0 }
  }

  $pSpan = [Math]::Abs($prongEnd - $prongStart)
  $pStep = $pSpan / [Math]::Max($nCols, 1)
  $pColW = [Math]::Min(108.0, $pStep)
  $colXs = @()
  for ($i = 0; $i -lt $nCols; $i++) {
    $colXs += if ($dir -eq 'R') { $prongStart + $pStep * ($i + 0.5) } else { $prongStart - $pStep * ($i + 0.5) }
  }
  $mColW = $pColW; $bColW = $pColW
  $mXs = @(); for ($i = 0; $i -lt $nM; $i++) { $mXs += $colXs[$i] }
  $bXs = @(); for ($i = 0; $i -lt $nB; $i++) { $bXs += $colXs[$i] }

  # 1. Gray PASSED-SECTION line behind Current Station (extends seamlessly to tile edge!)
  if ($hasPrev) {
    $bGray = New-Object System.Drawing.SolidBrush (Parse-HexColor '#8C929C')
    if ($dir -eq 'R') { $g.FillRectangle($bGray, 0, (($yMid - 3.2) * $S), ($xCur * $S), (6.4 * $S)) }
    else              { $g.FillRectangle($bGray, ($xCur * $S), (($yMid - 3.2) * $S), ((512 - $xCur) * $S), (6.4 * $S)) }
    $bGray.Dispose()
  }

  # 2. Active Trunk Line from xCur to xJunc
  if ($nTr -gt 1) {
    $txMin = [Math]::Min($xCur, $xJunc); $txW = [Math]::Abs($xJunc - $xCur)
    $g.FillRectangle($bAcc, ($txMin * $S), (($yMid - 3.2) * $S), ($txW * $S), (6.4 * $S))
  }

  # 3. Symmetric Smooth Bezier Y-Fork Curves from xJunc -> Upper Prong & Lower Prong!
  $pFork = New-Object System.Drawing.Pen $acc, (6.4 * $S)
  $pFork.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pFork.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
  if ($nM -gt 0) {
    $dxM = $mXs[0] - $xJunc
    $pU = New-Object System.Drawing.Drawing2D.GraphicsPath
    $pU.AddBezier(($xJunc * $S), ($yMid * $S), (($xJunc + $dxM * 0.48) * $S), ($yMid * $S), (($xJunc + $dxM * 0.44) * $S), ($yTop * $S), ($mXs[0] * $S), ($yTop * $S))
    $g.DrawPath($pFork, $pU); $pU.Dispose()
  }
  if ($nB -gt 0) {
    $dxB = $bXs[0] - $xJunc
    $pD = New-Object System.Drawing.Drawing2D.GraphicsPath
    $pD.AddBezier(($xJunc * $S), ($yMid * $S), (($xJunc + $dxB * 0.48) * $S), ($yMid * $S), (($xJunc + $dxB * 0.44) * $S), ($yBot * $S), ($bXs[0] * $S), ($yBot * $S))
    $g.DrawPath($pFork, $pD); $pD.Dispose()
  }
  $pFork.Dispose()

  # 4. Upper Main Prong Horizontal Track + optional directional arrow
  if ($nM -gt 0) {
    if ($dir -eq 'R') {
      $mBarEnd = if ($mainHasMore) { 491.0 } else { $mXs[$nM - 1] }
      if ($mBarEnd -gt $mXs[0]) { $g.FillRectangle($bAcc, ($mXs[0] * $S), (($yTop - 3.2) * $S), (($mBarEnd - $mXs[0]) * $S), (6.4 * $S)) }
      if ($mainHasMore) {
        $ap = @((New-Object System.Drawing.PointF (488*$S),(($yTop-8.2)*$S)), (New-Object System.Drawing.PointF (503*$S),($yTop*$S)), (New-Object System.Drawing.PointF (488*$S),(($yTop+8.2)*$S)))
        $g.FillPolygon($bAcc, $ap)
      }
    } else {
      $mBarEnd = if ($mainHasMore) { 21.0 } else { $mXs[$nM - 1] }
      if ($mXs[0] -gt $mBarEnd) { $g.FillRectangle($bAcc, ($mBarEnd * $S), (($yTop - 3.2) * $S), (($mXs[0] - $mBarEnd) * $S), (6.4 * $S)) }
      if ($mainHasMore) {
        $ap = @((New-Object System.Drawing.PointF (24*$S),(($yTop-8.2)*$S)), (New-Object System.Drawing.PointF (9*$S),($yTop*$S)), (New-Object System.Drawing.PointF (24*$S),(($yTop+8.2)*$S)))
        $g.FillPolygon($bAcc, $ap)
      }
    }
  }

  # 5. Lower Branch Prong Horizontal Track — supports seamless Through-Service color switch!
  $handoffIdx = -1
  if ($throughInfo -and $nB -gt 0) {
    for ($i = 0; $i -lt $nB; $i++) {
      if ([string]$bp[$i].name_en -eq [string]$throughInfo.atStation) { $handoffIdx = $i; break }
    }
  }
  $bThBrush = if ($throughInfo) { New-Object System.Drawing.SolidBrush (Parse-HexColor $throughInfo.color) } else { $null }
  if ($nB -gt 0) {
    if ($handoffIdx -ge 0 -and $bThBrush) {
      $xHandoff = $bXs[$handoffIdx]
      # Branch color up to handoff station
      $xStartMin = [Math]::Min($bXs[0], $xHandoff); $w1 = [Math]::Abs($xHandoff - $bXs[0])
      if ($w1 -gt 0) { $g.FillRectangle($bAcc, ($xStartMin * $S), (($yBot - 3.2) * $S), ($w1 * $S), (6.4 * $S)) }
      # Target through-service color from handoff station onward (+ arrow!)
      if ($dir -eq 'R') {
        $bBarEnd = if ($brHasMore) { 491.0 } else { $bXs[$nB - 1] }
        if ($bBarEnd -gt $xHandoff) { $g.FillRectangle($bThBrush, ($xHandoff * $S), (($yBot - 3.2) * $S), (($bBarEnd - $xHandoff) * $S), (6.4 * $S)) }
        if ($brHasMore) {
          $ap = @((New-Object System.Drawing.PointF (488*$S),(($yBot-8.2)*$S)), (New-Object System.Drawing.PointF (503*$S),($yBot*$S)), (New-Object System.Drawing.PointF (488*$S),(($yBot+8.2)*$S)))
          $g.FillPolygon($bThBrush, $ap)
        }
      } else {
        $bBarEnd = if ($brHasMore) { 21.0 } else { $bXs[$nB - 1] }
        if ($xHandoff -gt $bBarEnd) { $g.FillRectangle($bThBrush, ($bBarEnd * $S), (($yBot - 3.2) * $S), (($xHandoff - $bBarEnd) * $S), (6.4 * $S)) }
        if ($brHasMore) {
          $ap = @((New-Object System.Drawing.PointF (24*$S),(($yBot-8.2)*$S)), (New-Object System.Drawing.PointF (9*$S),($yBot*$S)), (New-Object System.Drawing.PointF (24*$S),(($yBot+8.2)*$S)))
          $g.FillPolygon($bThBrush, $ap)
        }
      }
      # Sleek minimalist Through-Service indicator strictly clamped clear of BOTH station label & arrowhead!
      if ($handoffIdx + 1 -lt $nB) {
        $nextThX = ($xHandoff + $bXs[$handoffIdx + 1]) / 2.0
        Draw-ThroughTag $g $nextThX $yBot $throughInfo.badge $throughInfo.color $S $true 26.0 486.0
      } elseif ($dir -eq 'R') {
        $nextThX = ($prongEnd + 485.0) / 2.0
        Draw-ThroughTag $g $nextThX $yBot $throughInfo.badge $throughInfo.color $S $true ($prongEnd + 2.0) 485.0
      } else {
        $nextThX = ($prongEnd + 27.0) / 2.0
        Draw-ThroughTag $g $nextThX $yBot $throughInfo.badge $throughInfo.color $S $true 27.0 ($prongEnd - 2.0)
      }
    } else {
      if ($dir -eq 'R') {
        $bBarEnd = if ($brHasMore) { 491.0 } else { $bXs[$nB - 1] }
        if ($bBarEnd -gt $bXs[0]) { $g.FillRectangle($bAcc, ($bXs[0] * $S), (($yBot - 3.2) * $S), (($bBarEnd - $bXs[0]) * $S), (6.4 * $S)) }
        if ($brHasMore) {
          $ap = @((New-Object System.Drawing.PointF (488*$S),(($yBot-8.2)*$S)), (New-Object System.Drawing.PointF (503*$S),($yBot*$S)), (New-Object System.Drawing.PointF (488*$S),(($yBot+8.2)*$S)))
          $g.FillPolygon($bAcc, $ap)
        }
      } else {
        $bBarEnd = if ($brHasMore) { 21.0 } else { $bXs[$nB - 1] }
        if ($bXs[0] -gt $bBarEnd) { $g.FillRectangle($bAcc, ($bBarEnd * $S), (($yBot - 3.2) * $S), (($bXs[0] - $bBarEnd) * $S), (6.4 * $S)) }
        if ($brHasMore) {
          $ap = @((New-Object System.Drawing.PointF (24*$S),(($yBot-8.2)*$S)), (New-Object System.Drawing.PointF (9*$S),($yBot*$S)), (New-Object System.Drawing.PointF (24*$S),(($yBot+8.2)*$S)))
          $g.FillPolygon($bAcc, $ap)
        }
      }
    }
  }

  # 6. Draw Trunk Stations (Current + any intermediate + Junction) with real interchanges!
  $trColW = if ($nTr -eq 1) { 74.0 } elseif ($nTr -eq 2) { 64.0 } elseif ($nTr -eq 3) { 58.0 } elseif ($nTr -eq 4) { 60.0 } else { 58.0 }
  for ($i = 0; $i -lt $nTr; $i++) {
    $tst = $tr[$i]; $tx = $trunkXs[$i]
    $tEn = [string]$tst.name_en; $tZh = [string]$tst.name_zh; $tHi = Get-Hira $tEn
    $isC = ($i -eq 0)
    Draw-Fork3LangStation $g $tx $yMid $trColW $tHi $tZh $tEn $isC $S
    if ($isC) {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($tx - 6.8) * $S), (($yMid - 6.8) * $S), (13.6 * $S), (13.6 * $S))
      $g.FillEllipse($bAcc, (($tx - 3.5) * $S), (($yMid - 3.5) * $S), (7.0 * $S), (7.0 * $S))
      $fH1 = New-FitFont $g '本站' 'Noto Sans TC' (8.5 * $S) (48 * $S) ([System.Drawing.FontStyle]::Bold)
      $fH2 = New-FitFont $g 'Here · 当駅' 'Noto Sans JP' (6.8 * $S) (56 * $S)
      Draw-BaselineText $g '本站' $fH1 ([System.Drawing.Brushes]::White) ($tx * $S) (($yMid + 17.5) * $S) ([System.Drawing.StringAlignment]::Center)
      Draw-BaselineText $g 'Here · 当駅' $fH2 $bMut ($tx * $S) (($yMid + 26.5) * $S) ([System.Drawing.StringAlignment]::Center)
      $fH1.Dispose(); $fH2.Dispose()
    } else {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($tx - 5.8) * $S), (($yMid - 5.8) * $S), (11.6 * $S), (11.6 * $S))
      $tConns = Get-ConnectingStations $tEn
      $tXch   = Get-StationInterchangeData $line $tst.interchanges $tConns
      $afterY = Draw-SmartDirectBadges $g $tXch.direct $tx ($yMid + 8.0) ($trColW - 2.0) 38.0 $S
      if ($tXch.connGroups.Count -gt 0) { Draw-RouteConnCapsules $g $tXch.connGroups $tx $trColW $afterY (122.0 - $afterY) $S }
    }
  }

  # 7. Draw Upper Main Prong Stations with 100% REAL Rule A/B Interchanges (fixes Attachment 5!)
  for ($i = 0; $i -lt $nM; $i++) {
    $mst = $mp[$i]; $mx = $mXs[$i]
    $mEn = [string]$mst.name_en; $mZh = [string]$mst.name_zh; $mHi = Get-Hira $mEn
    $isTerm = (-not $mainHasMore -and $i -eq ($nM - 1))
    Draw-Fork3LangStation $g $mx $yTop ($mColW - 4.0) $mHi $mZh $mEn $false $S
    if ($isTerm) {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($mx - 6.4) * $S), (($yTop - 6.4) * $S), (12.8 * $S), (12.8 * $S))
      $g.FillEllipse($bAcc, (($mx - 3.2) * $S), (($yTop - 3.2) * $S), (6.4 * $S), (6.4 * $S))
    } else {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($mx - 5.2) * $S), (($yTop - 5.2) * $S), (10.4 * $S), (10.4 * $S))
    }
    $mConns = Get-ConnectingStations $mEn
    $mXch   = Get-StationInterchangeData $line $mst.interchanges $mConns
    $mAvailH = 16.5
    $afterY = Draw-SmartDirectBadges $g $mXch.direct $mx ($yTop + 6.6) ($mColW - 4.0) $mAvailH $S
  }

  # 8. Draw Lower Branch Prong Stations with 100% REAL Rule A/B Interchanges (and EXCLUDE through-service target line on through segment — fixes Attachment 1!)
  for ($i = 0; $i -lt $nB; $i++) {
    $bst = $bp[$i]; $bx = $bXs[$i]
    $bEn = [string]$bst.name_en; $bZh = [string]$bst.name_zh; $bHi = Get-Hira $bEn
    $isTerm = (-not $brHasMore -and $i -eq ($nB - 1))
    $isHandoff = ($handoffIdx -ge 0 -and $i -eq $handoffIdx)
    $isOnThrough = ($handoffIdx -ge 0 -and $i -gt $handoffIdx)
    Draw-Fork3LangStation $g $bx $yBot ($bColW - 4.0) $bHi $bZh $bEn $false $S
    if ($isHandoff -and $bThBrush) {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($bx - 6.2) * $S), (($yBot - 6.2) * $S), (12.4 * $S), (12.4 * $S))
      $g.FillEllipse($bThBrush, (($bx - 3.0) * $S), (($yBot - 3.0) * $S), (6.0 * $S), (6.0 * $S))
    } elseif ($isTerm) {
      $dotB = if ($isOnThrough -and $bThBrush) { $bThBrush } else { $bAcc }
      $g.FillEllipse([System.Drawing.Brushes]::White, (($bx - 6.4) * $S), (($yBot - 6.4) * $S), (12.8 * $S), (12.8 * $S))
      $g.FillEllipse($dotB, (($bx - 3.2) * $S), (($yBot - 3.2) * $S), (6.4 * $S), (6.4 * $S))
    } else {
      $g.FillEllipse([System.Drawing.Brushes]::White, (($bx - 5.2) * $S), (($yBot - 5.2) * $S), (10.4 * $S), (10.4 * $S))
    }
    $extraEx = if ($isOnThrough -and $throughInfo) { @($throughInfo.toLineCode) } else { @() }
    $bConns = Get-ConnectingStations $bEn
    $bXch   = Get-StationInterchangeData $line $bst.interchanges $bConns $extraEx
    $afterY = Draw-SmartDirectBadges $g $bXch.direct $bx ($yBot + 6.6) ($bColW - 4.0) 20.5 $S
  }

  if ($bThBrush) { $bThBrush.Dispose() }
  $bMut.Dispose(); $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

function Render-RouteStrip4x1($line, $curStop, [bool]$hasPrev, $upcomingStops, [int]$remainAfter5, [string]$dir, [string]$outFile, [int]$S, $throughInfo = $null) {
  $cv = New-Canvas 4 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)

  $yLine = 56.0
  $up = @($upcomingStops)
  $nUp = $up.Count
  $bMut = New-Object System.Drawing.SolidBrush (Parse-HexColor '#D8DFE8')
  $curEn = [string]$curStop.name_en
  $curZh = [string]$curStop.name_zh
  $curHi = Get-Hira $curEn

  if ($nUp -eq 0) {
    # Terminus state (no further stops in this direction)
    $xCur = 256.0
    if ($hasPrev) {
      $bGray = New-Object System.Drawing.SolidBrush (Parse-HexColor '#8C929C')
      if ($dir -eq 'R') { $g.FillRectangle($bGray, 0, (($yLine - 3.5) * $S), ($xCur * $S), (7 * $S)) }
      else              { $g.FillRectangle($bGray, ($xCur * $S), (($yLine - 3.5) * $S), ((512 - $xCur) * $S), (7 * $S)) }
      $bGray.Dispose()
    }
    Draw-Route3LangStation $g $xCur 140 $curHi $curZh $curEn $true $S
    $g.FillEllipse([System.Drawing.Brushes]::White, (($xCur - 8.0) * $S), (($yLine - 8.0) * $S), (16 * $S), (16 * $S))
    $g.FillEllipse($bAcc, (($xCur - 4.2) * $S), (($yLine - 4.2) * $S), (8.4 * $S), (8.4 * $S))
    $fT1 = New-FitFont $g '終點站' 'Noto Sans TC' (11.5 * $S) (120 * $S) ([System.Drawing.FontStyle]::Bold)
    $fT2 = New-FitFont $g 'Terminus · 終点' 'Noto Sans JP' (9.0 * $S) (140 * $S)
    Draw-BaselineText $g '終點站' $fT1 ([System.Drawing.Brushes]::White) ($xCur * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
    Draw-BaselineText $g 'Terminus · 終点' $fT2 $bMut ($xCur * $S) (95 * $S) ([System.Drawing.StringAlignment]::Center)
    $fT1.Dispose(); $fT2.Dispose()
  } else {
    $hasMore = ($remainAfter5 -gt 0)
    # EXACT UNIFORM SPACING across ALL stations (xCur + xNext[0..nUp-1])!
    # When no arrow (e.g. 2 upcoming stops: Cur -> Mid -> Term), xCur=56/456 & xLast=456/56 so Mid sits at EXACT center 256.0!
    if ($nUp -eq 1) {
      $xCur = if ($dir -eq 'R') { 52.0 } else { 460.0 }
      $xNexts = @(256.0)
      $step = 204.0
      $colW = 148.0
    } else {
      if ($hasMore) {
        $xCur        = if ($dir -eq 'R') { 44.0 } else { 468.0 }
        $xLastTarget = if ($dir -eq 'R') { 444.0 } else { 68.0 }
      } else {
        $xCur        = if ($dir -eq 'R') { 56.0 } else { 456.0 }
        $xLastTarget = if ($dir -eq 'R') { 456.0 } else { 56.0 }
      }
      $step = [Math]::Abs($xLastTarget - $xCur) / $nUp
      $colW = [Math]::Min(124.0, $step - 4.0)
      $xNexts = @()
      for ($i = 0; $i -lt $nUp; $i++) {
        if ($dir -eq 'R') { $xNexts += ($xCur + $step * ($i + 1)) }
        else              { $xNexts += ($xCur - $step * ($i + 1)) }
      }
    }
    $xLast = $xNexts[$nUp - 1]

    # 1. Gray PASSED-SECTION line behind Current Station (extends seamlessly to tile edge!)
    if ($hasPrev) {
      $bGray = New-Object System.Drawing.SolidBrush (Parse-HexColor '#8C929C')
      if ($dir -eq 'R') { $g.FillRectangle($bGray, 0, (($yLine - 3.5) * $S), ($xCur * $S), (7 * $S)) }
      else              { $g.FillRectangle($bGray, ($xCur * $S), (($yLine - 3.5) * $S), ((512 - $xCur) * $S), (7 * $S)) }
      $bGray.Dispose()
    }

    # 2. Active colored track line (with seamless Through-Service color switch if configured!) + clean directional arrow
    $handoffIdx = -1
    $curIsHandoff = ($throughInfo -and ([string]$curStop.name_en -eq [string]$throughInfo.atStation))
    if ($throughInfo -and -not $curIsHandoff) {
      for ($i = 0; $i -lt $nUp; $i++) {
        if ([string]$up[$i].name_en -eq [string]$throughInfo.atStation) { $handoffIdx = $i; break }
      }
    }
    $bThBrush = if ($throughInfo) { New-Object System.Drawing.SolidBrush (Parse-HexColor $throughInfo.color) } else { $null }
    $xSwitch = if ($curIsHandoff) { $xCur } elseif ($handoffIdx -ge 0) { $xNexts[$handoffIdx] } else { -1.0 }

    if ($dir -eq 'R') {
      $xBarEnd = if ($hasMore) { 491.0 } else { $xLast }
      if ($xSwitch -ge 0 -and $bThBrush) {
        if ($xSwitch -gt $xCur) { $g.FillRectangle($bAcc, ($xCur * $S), (($yLine - 3.5) * $S), (($xSwitch - $xCur) * $S), (7 * $S)) }
        if ($xBarEnd -gt $xSwitch) { $g.FillRectangle($bThBrush, ($xSwitch * $S), (($yLine - 3.5) * $S), (($xBarEnd - $xSwitch) * $S), (7 * $S)) }
        if ($hasMore) {
          $arrowPts = @((New-Object System.Drawing.PointF (488*$S),(($yLine-9.0)*$S)), (New-Object System.Drawing.PointF (503*$S),($yLine*$S)), (New-Object System.Drawing.PointF (488*$S),(($yLine+9.0)*$S)))
          $g.FillPolygon($bThBrush, $arrowPts)
        }
        $nextTx = if ($curIsHandoff) { ($xCur + $xNexts[0]) / 2.0 } elseif ($handoffIdx + 1 -lt $nUp) { ($xSwitch + $xNexts[$handoffIdx + 1]) / 2.0 } else { $xSwitch + 24.0 }
        Draw-ThroughTag $g $nextTx $yLine $throughInfo.badge $throughInfo.color $S $false 26.0 484.0
      } else {
        $g.FillRectangle($bAcc, ($xCur * $S), (($yLine - 3.5) * $S), (($xBarEnd - $xCur) * $S), (7 * $S))
        if ($hasMore) {
          $arrowPts = @((New-Object System.Drawing.PointF (488*$S),(($yLine-9.0)*$S)), (New-Object System.Drawing.PointF (503*$S),($yLine*$S)), (New-Object System.Drawing.PointF (488*$S),(($yLine+9.0)*$S)))
          $g.FillPolygon($bAcc, $arrowPts)
        }
      }
    } else {
      $xBarEnd = if ($hasMore) { 21.0 } else { $xLast }
      if ($xSwitch -ge 0 -and $bThBrush) {
        if ($xCur -gt $xSwitch) { $g.FillRectangle($bAcc, ($xSwitch * $S), (($yLine - 3.5) * $S), (($xCur - $xSwitch) * $S), (7 * $S)) }
        if ($xSwitch -gt $xBarEnd) { $g.FillRectangle($bThBrush, ($xBarEnd * $S), (($yLine - 3.5) * $S), (($xSwitch - $xBarEnd) * $S), (7 * $S)) }
        if ($hasMore) {
          $arrowPts = @((New-Object System.Drawing.PointF (24*$S),(($yLine-9.0)*$S)), (New-Object System.Drawing.PointF (9*$S),($yLine*$S)), (New-Object System.Drawing.PointF (24*$S),(($yLine+9.0)*$S)))
          $g.FillPolygon($bThBrush, $arrowPts)
        }
        $nextTx = if ($curIsHandoff) { ($xCur + $xNexts[0]) / 2.0 } elseif ($handoffIdx + 1 -lt $nUp) { ($xSwitch + $xNexts[$handoffIdx + 1]) / 2.0 } else { $xSwitch - 24.0 }
        Draw-ThroughTag $g $nextTx $yLine $throughInfo.badge $throughInfo.color $S $false 28.0 486.0
      } else {
        $g.FillRectangle($bAcc, ($xBarEnd * $S), (($yLine - 3.5) * $S), (($xCur - $xBarEnd) * $S), (7 * $S))
        if ($hasMore) {
          $arrowPts = @((New-Object System.Drawing.PointF (24*$S),(($yLine-9.0)*$S)), (New-Object System.Drawing.PointF (9*$S),($yLine*$S)), (New-Object System.Drawing.PointF (24*$S),(($yLine+9.0)*$S)))
          $g.FillPolygon($bAcc, $arrowPts)
        }
      }
    }

    # 3. Current station (THIS STATION — bright white card + double-ring dot + 本站 / Here · 当駅)
    Draw-Route3LangStation $g $xCur 62 $curHi $curZh $curEn $true $S
    $g.FillEllipse([System.Drawing.Brushes]::White, (($xCur - 7.5) * $S), (($yLine - 7.5) * $S), (15 * $S), (15 * $S))
    $g.FillEllipse($bAcc, (($xCur - 4.0) * $S), (($yLine - 4.0) * $S), (8 * $S), (8 * $S))
    $fH1 = New-FitFont $g '本站' 'Noto Sans TC' (9.0 * $S) (50 * $S) ([System.Drawing.FontStyle]::Bold)
    $fH2 = New-FitFont $g 'Here · 当駅' 'Noto Sans JP' (7.2 * $S) (54 * $S)
    Draw-BaselineText $g '本站' $fH1 ([System.Drawing.Brushes]::White) ($xCur * $S) (76.5 * $S) ([System.Drawing.StringAlignment]::Center)
    Draw-BaselineText $g 'Here · 当駅' $fH2 $bMut ($xCur * $S) (87.0 * $S) ([System.Drawing.StringAlignment]::Center)
    $fH1.Dispose(); $fH2.Dispose()

    # 4. Upcoming stops (up to 5) — full 3 languages + smart Rule A/B direct badges + 3-lang connecting capsules
    for ($i = 0; $i -lt $nUp; $i++) {
      $ust = $up[$i]
      $ux = $xNexts[$i]
      $uEn = [string]$ust.name_en; $uZh = [string]$ust.name_zh; $uHi = Get-Hira $uEn
      $isTermNode = (-not $hasMore -and $i -eq ($nUp - 1))

      $edgeDist = [Math]::Min($ux, 512.0 - $ux)
      $stColW = [Math]::Min($colW, [Math]::Max(54.0, 2.0 * ($edgeDist - 4.0)))
      Draw-Route3LangStation $g $ux ($stColW - 2.0) $uHi $uZh $uEn $false $S
      if ($isTermNode) {
        $g.FillEllipse([System.Drawing.Brushes]::White, (($ux - 7.2) * $S), (($yLine - 7.2) * $S), (14.4 * $S), (14.4 * $S))
        $g.FillEllipse($bAcc, (($ux - 3.5) * $S), (($yLine - 3.5) * $S), (7.0 * $S), (7.0 * $S))
      } else {
        $g.FillEllipse([System.Drawing.Brushes]::White, (($ux - 6.0) * $S), (($yLine - 6.0) * $S), (12 * $S), (12 * $S))
      }

      $isOnThrough = ($curIsHandoff -or ($handoffIdx -ge 0 -and $i -gt $handoffIdx))
      $extraEx = if ($isOnThrough -and $throughInfo) { @($throughInfo.toLineCode) } else { @() }
      $uConns = Get-ConnectingStations $uEn
      $uXch   = Get-StationInterchangeData $line $ust.interchanges $uConns $extraEx
      $nConns = [Math]::Min($uXch.connGroups.Count, 3)

      # Reserve clean bottom height for 3-language connecting-station capsules so direct badges never collide!
      $connH = if ($nConns -eq 0) { 0.0 } elseif ($nConns -eq 1) { 21.5 } elseif ($nConns -eq 2) { 39.5 } else { 49.0 }
      $directAvailH = 125.0 - 65.5 - $(if ($nConns -gt 0) { $connH + 1.5 } else { 0.0 })
      $afterY = Draw-SmartDirectBadges $g $uXch.direct $ux 65.5 ($stColW - 3.0) $directAvailH $S

      if ($nConns -gt 0) {
        $capY = [Math]::Max($afterY, 65.5)
        $remCapH = 125.0 - $capY
        Draw-RouteConnCapsules $g $uXch.connGroups $ux $stColW $capY $remCapH $S
      }
    }
    if ($bThBrush) { $bThBrush.Dispose() }
    # Note: intentionally no "+N stops" text under directional arrow (avoids needless upstream re-renders!)
  }

  $bMut.Dispose(); $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# 2. [Station]_[Line] (1x2 Vertical Station Nameboard — supports solid hex OR TRANSPARENT_WHITE / TRANSPARENT_DARK!)
function Render-StationPillar($line, [string]$en, [string]$zh, [string]$hira, [string]$bgHex, [string]$outFile, [int]$S) {
  $cv = New-Canvas 1 2 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  if ($bgHex -eq 'TRANSPARENT_WHITE') {
    $g.Clear([System.Drawing.Color]::Transparent)
    $fg = [System.Drawing.Color]::White
  } elseif ($bgHex -eq 'TRANSPARENT_DARK') {
    $g.Clear([System.Drawing.Color]::Transparent)
    $fg = [System.Drawing.Color]::FromArgb(24, 24, 24)
  } else {
    $bg = Parse-HexColor $bgHex
    $g.Clear($bg)
    $fg = Get-ContrastColor $bg 150
  }
  $bFg = New-Object System.Drawing.SolidBrush $fg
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
  $lineHi = Get-LineHira $line.line_code

  # Left white panel: ALWAYS on the left (matching both Origin_P11 and LukShui_P1!) with 3 languages!
  if ($lineHi) {
    Draw-LineBadge $g (68 * $S) (34 * $S) (46 * $S) $badge $acc
    $fLEn = New-FitFont $g $line.name 'Noto Sans' (11.0 * $S) (122 * $S) ([System.Drawing.FontStyle]::Regular) (6.0 * $S)
    Draw-BaselineText $g $line.name $fLEn $bBlk (68 * $S) (73.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLEn.Dispose()
    $fLZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (19.5 * $S) (122 * $S) ([System.Drawing.FontStyle]::Regular) (9.0 * $S)
    Draw-BaselineText $g $line.name_zh $fLZh $bBlk (68 * $S) (98.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLZh.Dispose()
    $bLHi = New-Object System.Drawing.SolidBrush (Parse-HexColor '#334155')
    $fLHi = New-FitFont $g $lineHi 'Noto Sans JP' (11.0 * $S) (122 * $S) ([System.Drawing.FontStyle]::Regular) (6.0 * $S)
    Draw-BaselineText $g $lineHi $fLHi $bLHi (68 * $S) (115.5 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLHi.Dispose(); $bLHi.Dispose()
  } else {
    Draw-LineBadge $g (68 * $S) (38 * $S) (52 * $S) $badge $acc
    $fLEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (124 * $S)
    Draw-BaselineText $g $line.name $fLEn $bBlk (68 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLEn.Dispose()
    $fLZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (20 * $S) (124 * $S)
    Draw-BaselineText $g $line.name_zh $fLZh $bBlk (68 * $S) (109 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLZh.Dispose()
  }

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
$lineHiraPath = Join-Path $DataDir 'line_hiragana.json'
$lineHiraRaw  = if (Test-Path $lineHiraPath) { Get-Content $lineHiraPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
$styleRaw = Get-Content (Join-Path $DataDir 'station_styles.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$connPath = Join-Path $DataDir 'connecting_stations.json'
$connRaw  = if (Test-Path $connPath) { Get-Content $connPath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
$thPath   = Join-Path $DataDir 'through_services.json'
$throughRules = @()
if (Test-Path $thPath) {
  $thRawTxt = Get-Content $thPath -Raw -Encoding UTF8
  if (-not [string]::IsNullOrWhiteSpace($thRawTxt)) {
    $parsedTh = $thRawTxt | ConvertFrom-Json
    $throughRules = @($parsedTh)
  }
}
$circPath = Join-Path $DataDir 'circular_lines.json'
$circularByCode = @{}
if (Test-Path $circPath) {
  $circRawTxt = Get-Content $circPath -Raw -Encoding UTF8
  if (-not [string]::IsNullOrWhiteSpace($circRawTxt)) {
    foreach ($cr in @($circRawTxt | ConvertFrom-Json)) {
      if ($cr -and $cr.line_code) { $circularByCode[[string]$cr.line_code] = $cr }
    }
  }
}
$lineByCode = @{}
foreach ($lnObj in $network) { $lineByCode[$lnObj.line_code] = $lnObj }

function Get-ThroughServiceInfo([string]$fromLineCode, [string]$fromBranchCode, [string]$atStationEn, [int]$maxExtra = 3) {
  $rule = $throughRules | Where-Object {
    $_.from_line -eq $fromLineCode -and ([string]$_.from_branch -eq [string]$fromBranchCode) -and $_.at_station -eq $atStationEn
  } | Select-Object -First 1
  if (-not $rule) { return $null }
  $tLn = $lineByCode[[string]$rule.to_line]
  if (-not $tLn) { return $null }
  $tStops = @($tLn.stops)
  $tIdx = -1
  for ($i = 0; $i -lt $tStops.Count; $i++) {
    if ([string]$tStops[$i].name_en -eq $atStationEn) { $tIdx = $i; break }
  }
  if ($tIdx -lt 0) { return $null }
  $extra = @(); $hasMore = $false
  if ([string]$rule.to_direction -eq 'Forward') {
    $avail = $tStops.Count - 1 - $tIdx
    for ($k = 1; $k -le [Math]::Min($maxExtra, $avail); $k++) { $extra += $tStops[$tIdx + $k] }
    $hasMore = ($avail -gt $maxExtra)
  } else {
    $avail = $tIdx
    for ($k = 1; $k -le [Math]::Min($maxExtra, $avail); $k++) { $extra += $tStops[$tIdx - $k] }
    $hasMore = ($avail -gt $maxExtra)
  }
  # Also keep arrow on through-service continuation (e.g. A16 continues south past Sinnam!) if extra.Count > 0 and rule allows continuation
  return [PSCustomObject]@{
    atStation   = $atStationEn
    atStationZh = [string]$tStops[$tIdx].name_zh
    toLineCode  = [string]$tLn.line_code
    toLineName  = [string]$tLn.name
    toLineZh    = [string]$tLn.name_zh
    badge       = (Get-BadgeText 'AR' ([string]$tLn.line_code))
    color       = [string]$tLn.colour_hex
    finalStop   = $(if ([string]$rule.to_direction -eq 'Forward') { $tStops[$tStops.Count - 1] } else { $tStops[0] })
    stops       = $extra
    hasMore     = $hasMore
  }
}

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
function Get-LineHira([string]$lineCode) {
  if ($lineHiraRaw -and $lineHiraRaw.PSObject.Properties[$lineCode]) { return [string]$lineHiraRaw.PSObject.Properties[$lineCode].Value }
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

# ---- Fast Single-Station Pillar Mode (On-Demand Custom Color Generate & Upload!) ----
if ($StationPillarOnly.Count -gt 0) {
  $targetSet = @{}
  foreach ($sn in $StationPillarOnly) { if (-not [string]::IsNullOrWhiteSpace($sn)) { $targetSet[$sn.Trim()] = $true } }
  $rendered = @()
  $arLinesOnly = @($network | Where-Object { $_.line_code -ne 'CO' })
  foreach ($ln in $arLinesOnly) {
    $lineFolder = Sanitize-FileName $ln.line_code
    $piDir = Join-Path (Join-Path $OutDir $lineFolder) 'pillar'
    $allSts = @($ln.stops)
    foreach ($br in @($ln.branches | Where-Object { $_ -ne $null })) { $allSts += @($br.stops) }
    $doneHere = @{}
    foreach ($st in @($allSts | Where-Object { $_ -ne $null })) {
      $en = [string]$st.name_en
      if (-not $targetSet.ContainsKey($en) -or $doneHere.ContainsKey($en)) { continue }
      $doneHere[$en] = $true
      New-Item -ItemType Directory -Force -Path $piDir | Out-Null
      $stSlug = Sanitize-FileName $en
      $outPng = Join-Path $piDir "${stSlug}_${lineFolder}.png"
      Render-StationPillar $ln $en ([string]$st.name_zh) (Get-Hira $en) (Get-PillarBg $en) $outPng $Scale
      $relPng = "signs/${lineFolder}/pillar/${stSlug}_${lineFolder}.png"
      $rendered += $relPng
      Write-Output "PILLAR_FILE:$relPng"
    }
  }
  Write-Output "DONE_PILLARS:$($rendered.Count)"
  exit 0
}

# ---- In-Game Pillar Color Palette Mode (2 Transparent + 16 Solid MTR/MC Colors for /ar GUI!) ----
if ($RenderPillarPalette) {
  $paletteMap = [ordered]@{
    'trans_w' = 'TRANSPARENT_WHITE'
    'trans_b' = 'TRANSPARENT_DARK'
    'gray'    = '#545454'
    'red'     = '#C62828'
    'orange'  = '#E65100'
    'amber'   = '#F59E0B'
    'cream'   = '#FFEC9E'
    'lime'    = '#65A30D'
    'green'   = '#15803D'
    'teal'    = '#50C8C4'
    'cyan'    = '#0E7490'
    'sky'     = '#38BDF8'
    'blue'    = '#1D4ED8'
    'navy'    = '#1E3A5F'
    'purple'  = '#6D28D9'
    'magenta' = '#BE185D'
    'pink'    = '#F472B6'
    'white'   = '#F3F4F6'
    'black'   = '#1F242B'
  }
  $pCount = 0
  $arLinesOnly = @($network | Where-Object { $_.line_code -ne 'CO' })
  if ($Lines.Count -gt 0) { $arLinesOnly = @($arLinesOnly | Where-Object { $Lines -contains $_.line_code }) }
  foreach ($ln in $arLinesOnly) {
    $lineFolder = Sanitize-FileName $ln.line_code
    $cDir = Join-Path (Join-Path (Join-Path $OutDir $lineFolder) 'pillar') 'c'
    $allSts = @($ln.stops)
    foreach ($br in @($ln.branches | Where-Object { $_ -ne $null })) { $allSts += @($br.stops) }
    $doneSt = @{}
    foreach ($st in @($allSts | Where-Object { $_ -ne $null })) {
      $en = [string]$st.name_en
      if ($doneSt.ContainsKey($en)) { continue }
      $doneSt[$en] = $true
      New-Item -ItemType Directory -Force -Path $cDir | Out-Null
      $stSlug = Sanitize-FileName $en
      $hi = Get-Hira $en
      foreach ($ck in $paletteMap.Keys) {
        $outPng = Join-Path $cDir "${stSlug}_${lineFolder}_${ck}.png"
        Render-StationPillar $ln $en ([string]$st.name_zh) $hi $paletteMap[$ck] $outPng $Scale
        $pCount++
      }
    }
    Write-Output ("Palette [{0,-4}] done ({1} stations)" -f $ln.line_code, $doneSt.Count)
  }
  Write-Output "DONE_PALETTE:$pCount PNGs"
  exit 0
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
  [void]$sb.Append("v9-uniform-center-scale$S|")
  [void]$sb.Append("|LH:" + (Get-LineHira $ln.line_code))
  [void]$sb.Append(($ln | ConvertTo-Json -Depth 7 -Compress))
  $lnTh = @($throughRules | Where-Object { $_.from_line -eq $ln.line_code })
  if ($lnTh.Count -gt 0) { [void]$sb.Append("|TH:" + ($lnTh | ConvertTo-Json -Depth 4 -Compress)) }
  if (@($ln.branches | Where-Object { $_ -ne $null -and @($_.stops).Count -gt 0 }).Count -gt 0) {
    [void]$sb.Append("|BR-DUAL-TO-S3B-v3")
  }
  if ($circularByCode.ContainsKey($ln.line_code)) {
    [void]$sb.Append("|CIRC-C1:" + ($circularByCode[$ln.line_code] | ConvertTo-Json -Depth 3 -Compress))
  }
  $allSts = @($ln.stops)
  foreach ($br in @($ln.branches)) { $allSts += @($br.stops) }
  foreach ($st in $allSts) {
    $en = [string]$st.name_en
    [void]$sb.Append("|H:$en=" + (Get-Hira $en))
    [void]$sb.Append("|P:$en=" + (Get-PillarBg $en))
    $cs = Get-ConnectingStations $en
    if ($cs.Count -gt 0) {
      [void]$sb.Append("|C:$en=" + ($cs | ConvertTo-Json -Depth 5 -Compress))
      foreach ($cItem in $cs) { [void]$sb.Append("|CH:$($cItem.name_en)=" + (Get-Hira ([string]$cItem.name_en))) }
    }
  }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($sb.ToString())
  $hash = ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
  $sha.Dispose()
  return $hash
}

function Build-ManifestStopList($ln, $stopRows) {
  $list = New-Object System.Collections.Generic.List[object]
  foreach ($st in @($stopRows | Where-Object { $_ -ne $null })) {
    $en = [string]$st.name_en; $zh = [string]$st.name_zh; $hi = Get-Hira $en; $stSlug = Sanitize-FileName $en
    $stConns = Get-ConnectingStations $en
    $stXch   = Get-StationInterchangeData $ln $st.interchanges $stConns
    $xchSummary = @($stXch.allForManifest | ForEach-Object {
      [PSCustomObject]@{ co = $_.company; code = $_.line_code; badge = $_.badge; color = $_.colour_hex; name = $_.name; zh = $_.name_zh; viaConn = $_.connected }
    })
    $connSummary = @($stConns | ForEach-Object {
      [PSCustomObject]@{ en = $_.name_en; zh = $_.name_zh; passage = [bool]$_.physical_passageway }
    })
    $list.Add([PSCustomObject]@{
      seq = $st.sequence; en = $en; zh = $zh; hira = $hi; slug = $stSlug
      xchCount = $xchSummary.Count; interchanges = $xchSummary; connecting = $connSummary
    })
  }
  return ,($list.ToArray())
}

function Build-ManifestBranchList($ln) {
  $out = New-Object System.Collections.Generic.List[object]
  $mainStops = @($ln.stops | Where-Object { $_ -ne $null })
  foreach ($br in @($ln.branches | Where-Object { $_ -ne $null })) {
    if (@($br.stops).Count -eq 0) { continue }
    $bTag = 'Br' + (Sanitize-FileName ([string]$br.branch_code))
    $bStopsArr = Build-ManifestStopList $ln $br.stops
    $divIdx = -1
    for ($mi = 0; $mi -lt $mainStops.Count; $mi++) {
      if ([string]$mainStops[$mi].name_en -eq [string]$br.divergence_station_en) { $divIdx = $mi; break }
    }
    $out.Add([PSCustomObject]@{
      code   = [string]$br.branch_code
      tag    = $bTag
      name   = [string]$br.branch_name
      divEn  = [string]$br.divergence_station_en
      divZh  = [string]$br.divergence_station_zh
      divIdx = $divIdx
      dir    = [string]$br.divergence_direction
      stops  = @($bStopsArr)
    })
  }
  return ,($out.ToArray())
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

  $circInfo = if ($circularByCode.ContainsKey($ln.line_code)) { $circularByCode[$ln.line_code] } else { $null }
  $isCirc   = ($circInfo -ne $null -and @($ln.stops).Count -ge 2)
  $cwHex    = if ($circInfo -and $circInfo.clockwise_color)     { [string]$circInfo.clockwise_color }     else { '#6AD957' }
  $acwHex   = if ($circInfo -and $circInfo.anticlockwise_color) { [string]$circInfo.anticlockwise_color } else { '#FF4A47' }
  $fwdDirName = if ($circInfo -and $circInfo.forward_direction) { [string]$circInfo.forward_direction }   else { 'clockwise' }

  $canSkip = $WriteHashesOnly -or ($ChangedOnly -and $prevHashes.ContainsKey($ln.line_code) -and ($prevHashes[$ln.line_code] -eq $fp) -and (Test-Path (Join-Path $ovDir "Blank_$lineFolder.png")))
  if ($canSkip) {
    $skippedLineCount++
    $sArr = Build-ManifestStopList $ln $ln.stops
    $bArr = Build-ManifestBranchList $ln
    $manifestLines += [PSCustomObject]@{
      code = $ln.line_code; folder = $lineFolder; badge = (Get-BadgeText 'AR' $ln.line_code)
      name = $ln.name; name_zh = $ln.name_zh; color = $ln.colour_hex; status = $ln.status
      circular = [bool]($circInfo -ne $null); forwardDirection = $fwdDirName
      platforms = @($platNums); stops = @($sArr); branches = @($bArr)
    }
    continue
  }

  $renderedLineCount++
  New-Item -ItemType Directory -Force -Path $ovDir, $piDir, $twDir, $lvDir | Out-Null

  if (-not $RouteOnly) {
    Render-BlankTile   $ln (Join-Path $ovDir "Blank_$lineFolder.png") $Scale; $totalFiles++
    Render-NSLabelTile $ln (Join-Path $ovDir "${lineFolder}_NS.png")  $Scale; $totalFiles++
    Render-ViaTile     $ln 'L' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_L.png") $Scale; $totalFiles++
    Render-ViaTile     $ln 'R' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_R.png") $Scale; $totalFiles++

    if ($isCirc) {
      Render-CircularDirVia2x1 $ln $true  'R' '' '' '' $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_CW_R.png")  $Scale; $totalFiles++
      Render-CircularDirVia2x1 $ln $true  'L' '' '' '' $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_CW_L.png")  $Scale; $totalFiles++
      Render-CircularDirVia2x1 $ln $false 'R' '' '' '' $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_ACW_R.png") $Scale; $totalFiles++
      Render-CircularDirVia2x1 $ln $false 'L' '' '' '' $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_ACW_L.png") $Scale; $totalFiles++
    }

    foreach ($pn in $platNums) {
      Render-PlatformHeader $ln $pn (Join-Path $ovDir "${lineFolder}_P${pn}.png") $Scale; $totalFiles++
    }
  }

  $stops = @($ln.stops)
  $seenStation = @{}
  $seenTrackWall = @{}
  $stopList = @()

  if (-not $RouteOnly -and $stops.Count -ge 1) {
    $firstSt = $stops[0]
    $lastSt  = $stops[$stops.Count - 1]
    $mainFwd = @{ en = [string]$lastSt.name_en;  zh = [string]$lastSt.name_zh;  hira = (Get-Hira ([string]$lastSt.name_en)) }
    $mainBwd = @{ en = [string]$firstSt.name_en; zh = [string]$firstSt.name_zh; hira = (Get-Hira ([string]$firstSt.name_en)) }

    # Always emit single-terminus Main-prong To tiles (used for stations AFTER a fork on the main prong!)
    Render-ToTile $ln $mainFwd.en $mainFwd.zh $mainFwd.hira (Join-Path $lvDir "${lineFolder}_Main_To_Forward.png")  $Scale; $totalFiles++
    Render-ToTile $ln $mainBwd.en $mainBwd.zh $mainBwd.hira (Join-Path $lvDir "${lineFolder}_Main_To_Backward.png") $Scale; $totalFiles++

    # Helper to render Trunk To tile (auto Dual-Terminus Style A, or S3b Through-Service Dual-Terminus if branch has through_services.json!)
    foreach ($dirPair in @(@('Forward','UP',$mainFwd), @('Backward','DOWN',$mainBwd))) {
      $dName = $dirPair[0]; $dCode = $dirPair[1]; $mDest = $dirPair[2]
      $outTo = Join-Path $lvDir "${lineFolder}_To_${dName}.png"
      $dirBrs = @($ln.branches | Where-Object { $_ -ne $null -and [string]$_.divergence_direction -eq $dCode -and @($_.branch_stops).Count -gt 0 })
      if ($dirBrs.Count -eq 0) {
        Render-ToTile $ln $mDest.en $mDest.zh $mDest.hira $outTo $Scale; $totalFiles++
      } else {
        $br0 = $dirBrs[0]
        $brOnly = @($br0.branch_stops)
        $brOuter = $brOnly[$brOnly.Count - 1]
        $brOuterEn = [string]$brOuter.name_en
        $thChk = Get-ThroughServiceInfo $ln.line_code ([string]$br0.branch_code) $brOuterEn 1
        if ($thChk -and $thChk.finalStop) {
          $fs = $thChk.finalStop
          $thObj = @{
            en       = [string]$fs.name_en
            zh       = [string]$fs.name_zh
            hira     = (Get-Hira ([string]$fs.name_en))
            atEn     = $thChk.atStation
            atZh     = $thChk.atStationZh
            toBadge  = $thChk.badge
            toColor  = $thChk.color
            toLineZh = $thChk.toLineZh
          }
          Render-DualThroughToTile $ln $mDest $thObj $outTo $Scale; $totalFiles++
        } else {
          $bDest = @{ en = $brOuterEn; zh = [string]$brOuter.name_zh; hira = (Get-Hira $brOuterEn) }
          Render-DualToTile $ln @($mDest, $bDest) $outTo $Scale; $totalFiles++
        }
      }
    }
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

      if ($isCirc) {
        # Circular Line: seamless modulo-N loop wrap-around in BOTH directions (never hits a fake terminus!)
        $nCirc = $stops.Count
        $take = [Math]::Min(5, $nCirc - 1)
        $fwdUp = @(); for ($k = 1; $k -le $take; $k++) { $fwdUp += $stops[($idx + $k) % $nCirc] }
        $bwdUp = @(); for ($k = 1; $k -le $take; $k++) { $bwdUp += $stops[($idx - $k + $nCirc) % $nCirc] }
        Render-RouteStrip4x1 $ln $st $true $fwdUp 1 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_R.png")  $Scale; $totalFiles++
        Render-RouteStrip4x1 $ln $st $true $fwdUp 1 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_L.png")  $Scale; $totalFiles++
        Render-RouteStrip4x1 $ln $st $true $bwdUp 1 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_R.png") $Scale; $totalFiles++
        Render-RouteStrip4x1 $ln $st $true $bwdUp 1 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_L.png") $Scale; $totalFiles++
      } else {
        # New 4x1 Variant 1A / Design F2 Y-Fork Route Strips (Forward & Backward, Right & Left) in live/!
        # Helper: check if this station is AT or 1-4 stops BEFORE a branch divergence heading in this direction (ALL visible forks!)
        $fwdForkBr = $null; $fwdDivIdx = -1
        foreach ($candBr in @($ln.branches)) {
          if ([string]$candBr.divergence_direction -eq 'UP' -and @($candBr.branch_stops).Count -gt 0) {
            for ($di = $idx; $di -le [Math]::Min($stops.Count - 1, $idx + 4); $di++) {
              if ([string]$stops[$di].name_en -eq [string]$candBr.divergence_station_en) { $fwdForkBr = $candBr; $fwdDivIdx = $di; break }
            }
          }
          if ($fwdForkBr) { break }
        }
        if ($fwdForkBr) {
          $trSts = @($stops[$idx..$fwdDivIdx])
          $dist = $fwdDivIdx - $idx
          $maxProng = [Math]::Min(3, [Math]::Max(1, 5 - $dist))
          $mRem = $stops.Count - 1 - $fwdDivIdx
          $mProng = @(); for ($k = 1; $k -le [Math]::Min($maxProng, $mRem); $k++) { $mProng += $stops[$fwdDivIdx + $k] }
          $mMore = ($mRem -gt $maxProng)
          $bOnly = @($fwdForkBr.branch_stops)
          $bProng = @(); for ($k = 0; $k -lt [Math]::Min($maxProng, $bOnly.Count); $k++) { $bProng += $bOnly[$k] }
          $bMore = ($bOnly.Count -gt $maxProng)
          $thInfo = $null
          if ($bProng.Count -gt 0) {
            $lastBrEn = [string]$bProng[$bProng.Count - 1].name_en
            $extraSlots = $maxProng - $bProng.Count
            $thCheck = Get-ThroughServiceInfo $ln.line_code ([string]$fwdForkBr.branch_code) $lastBrEn ([Math]::Max(1, $extraSlots))
            if ($thCheck -and $thCheck.stops.Count -gt 0) {
              $thInfo = $thCheck
              if ($extraSlots -gt 0) {
                $bProng += @($thCheck.stops | Select-Object -First $extraSlots)
              }
              $bMore = $true # Through-service continues onward along target line!
            }
          }
          Render-RouteFork4x1 $ln $trSts ($idx -gt 0) $mProng $mMore $bProng $bMore $thInfo 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_R.png") $Scale; $totalFiles++
          Render-RouteFork4x1 $ln $trSts ($idx -gt 0) $mProng $mMore $bProng $bMore $thInfo 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_L.png") $Scale; $totalFiles++
        } else {
          $fwdCount = $stops.Count - 1 - $idx
          $fwdUp = @()
          for ($k = 1; $k -le [Math]::Min(5, $fwdCount); $k++) { $fwdUp += $stops[$idx + $k] }
          $fwdRem = [Math]::Max(0, $fwdCount - 5)
          Render-RouteStrip4x1 $ln $st ($idx -gt 0) $fwdUp $fwdRem 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_R.png") $Scale; $totalFiles++
          Render-RouteStrip4x1 $ln $st ($idx -gt 0) $fwdUp $fwdRem 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Forward_L.png") $Scale; $totalFiles++
        }

        $bwdForkBr = $null; $bwdDivIdx = -1
        foreach ($candBr in @($ln.branches)) {
          if ([string]$candBr.divergence_direction -eq 'DOWN' -and @($candBr.branch_stops).Count -gt 0) {
            for ($di = $idx; $di -ge [Math]::Max(0, $idx - 4); $di--) {
              if ([string]$stops[$di].name_en -eq [string]$candBr.divergence_station_en) { $bwdForkBr = $candBr; $bwdDivIdx = $di; break }
            }
          }
          if ($bwdForkBr) { break }
        }
        if ($bwdForkBr) {
          $trSts = @(); for ($ti = $idx; $ti -ge $bwdDivIdx; $ti--) { $trSts += $stops[$ti] }
          $dist = $idx - $bwdDivIdx
          $maxProng = [Math]::Min(3, [Math]::Max(1, 5 - $dist))
          $mRem = $bwdDivIdx
          $mProng = @(); for ($k = 1; $k -le [Math]::Min($maxProng, $mRem); $k++) { $mProng += $stops[$bwdDivIdx - $k] }
          $mMore = ($mRem -gt $maxProng)
          $bOnly = @($bwdForkBr.branch_stops)
          $bProng = @(); for ($k = 0; $k -lt [Math]::Min($maxProng, $bOnly.Count); $k++) { $bProng += $bOnly[$k] }
          $bMore = ($bOnly.Count -gt $maxProng)
          $thInfo = $null
          if ($bProng.Count -gt 0) {
            $lastBrEn = [string]$bProng[$bProng.Count - 1].name_en
            $extraSlots = $maxProng - $bProng.Count
            $thCheck = Get-ThroughServiceInfo $ln.line_code ([string]$bwdForkBr.branch_code) $lastBrEn ([Math]::Max(1, $extraSlots))
            if ($thCheck -and $thCheck.stops.Count -gt 0) {
              $thInfo = $thCheck
              if ($extraSlots -gt 0) { $bProng += @($thCheck.stops | Select-Object -First $extraSlots) }
              $bMore = $true
            }
          }
          Render-RouteFork4x1 $ln $trSts ($idx -lt ($stops.Count - 1)) $mProng $mMore $bProng $bMore $thInfo 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_R.png") $Scale; $totalFiles++
          Render-RouteFork4x1 $ln $trSts ($idx -lt ($stops.Count - 1)) $mProng $mMore $bProng $bMore $thInfo 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_L.png") $Scale; $totalFiles++
        } else {
          $bwdCount = $idx
          $bwdUp = @()
          for ($k = 1; $k -le [Math]::Min(5, $bwdCount); $k++) { $bwdUp += $stops[$idx - $k] }
          $bwdRem = [Math]::Max(0, $bwdCount - 5)
          Render-RouteStrip4x1 $ln $st ($idx -lt ($stops.Count - 1)) $bwdUp $bwdRem 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_R.png") $Scale; $totalFiles++
          Render-RouteStrip4x1 $ln $st ($idx -lt ($stops.Count - 1)) $bwdUp $bwdRem 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_Route_Backward_L.png") $Scale; $totalFiles++
        }
      }

      if (-not $RouteOnly) {
        Render-ToTile          $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_To_${stSlug}.png") $Scale; $totalFiles++
        Render-ViaTile         $ln 'L' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_L_${stSlug}.png") $Scale; $totalFiles++
        Render-ViaTile         $ln 'R' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_R_${stSlug}.png") $Scale; $totalFiles++
        if ($isCirc) {
          Render-CircularDirVia2x1 $ln $true  'R' $en $zh $hi $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_CW_R_${stSlug}.png")  $Scale; $totalFiles++
          Render-CircularDirVia2x1 $ln $true  'L' $en $zh $hi $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_CW_L_${stSlug}.png")  $Scale; $totalFiles++
          Render-CircularDirVia2x1 $ln $false 'R' $en $zh $hi $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_ACW_R_${stSlug}.png") $Scale; $totalFiles++
          Render-CircularDirVia2x1 $ln $false 'L' $en $zh $hi $cwHex $acwHex (Join-Path $ovDir "${lineFolder}_ACW_L_${stSlug}.png") $Scale; $totalFiles++
        }
        Render-NSStationTile   $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_NS_${stSlug}.png") $Scale; $totalFiles++
        Render-InterchangeTile $ln $stXch (Join-Path $ovDir "${lineFolder}_Interchange_${stSlug}.png") $Scale; $totalFiles++

        $bgHex = Get-PillarBg $en
        Render-StationPillar $ln $en $zh $hi $bgHex (Join-Path $piDir "${stSlug}_${lineFolder}.png") $Scale; $totalFiles++

        if ($isCirc -or ($idx + 1 -lt $stops.Count)) {
          $fwd = if ($isCirc) { $stops[($idx + 1) % $stops.Count] } else { $stops[$idx + 1] }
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
        if ($isCirc -or ($idx - 1 -ge 0)) {
          $bwd = if ($isCirc) { $stops[($idx - 1 + $stops.Count) % $stops.Count] } else { $stops[$idx - 1] }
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
    }

    if (-not $RouteOnly) {
      $adjNexts = @()
      if ($isCirc) {
        $adjNexts += $stops[($idx + 1) % $stops.Count]
        $adjNexts += $stops[($idx - 1 + $stops.Count) % $stops.Count]
      } else {
        if ($idx + 1 -lt $stops.Count) { $adjNexts += $stops[$idx + 1] }
        if ($idx - 1 -ge 0)            { $adjNexts += $stops[$idx - 1] }
      }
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
      if (-not $isCirc -and ($idx -eq 0 -or $idx -eq ($stops.Count - 1))) {
        $kTR = "${lineFolder}_${stSlug}_Terminus_R.png"
        $kTL = "${lineFolder}_${stSlug}_Terminus_L.png"
        if (-not $seenTrackWall.ContainsKey($kTR)) { $seenTrackWall[$kTR] = $true; Render-TrackWallSign $ln $en $zh $hi '' '' '' 'R' (Join-Path $twDir $kTR) $Scale; $totalFiles++ }
        if (-not $seenTrackWall.ContainsKey($kTL)) { $seenTrackWall[$kTL] = $true; Render-TrackWallSign $ln $en $zh $hi '' '' '' 'L' (Join-Path $twDir $kTL) $Scale; $totalFiles++ }
      }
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

  # Render ALL branch routes (e.g. A12 Branch B, A24 Branch A, and any future AR branches!)
  foreach ($br in @($ln.branches)) {
    $bStops = @($br.stops)
    if ($bStops.Count -eq 0) { continue }
    $bTag = 'Br' + (Sanitize-FileName ([string]$br.branch_code))
    $bPrefix = "${lineFolder}_${bTag}"

    if (-not $RouteOnly) {
      $bFirst = $bStops[0]; $bLast = $bStops[$bStops.Count - 1]
      $thFwd = Get-ThroughServiceInfo $ln.line_code ([string]$br.branch_code) ([string]$bLast.name_en) 1
      if ($thFwd -and $thFwd.finalStop) {
        $fs = $thFwd.finalStop
        $thObj = @{ en=[string]$fs.name_en; zh=[string]$fs.name_zh; hira=(Get-Hira ([string]$fs.name_en)); atEn=$thFwd.atStation; atZh=$thFwd.atStationZh; toBadge=$thFwd.badge; toColor=$thFwd.color; toLineZh=$thFwd.toLineZh }
        Render-SingleThroughToTile $ln $thObj (Join-Path $lvDir "${bPrefix}_To_Forward.png") $Scale; $totalFiles++
      } else {
        Render-ToTile $ln ([string]$bLast.name_en) ([string]$bLast.name_zh) (Get-Hira ([string]$bLast.name_en)) (Join-Path $lvDir "${bPrefix}_To_Forward.png") $Scale; $totalFiles++
      }
      $thBwd = Get-ThroughServiceInfo $ln.line_code ([string]$br.branch_code) ([string]$bFirst.name_en) 1
      if ($thBwd -and $thBwd.finalStop) {
        $fs = $thBwd.finalStop
        $thObj = @{ en=[string]$fs.name_en; zh=[string]$fs.name_zh; hira=(Get-Hira ([string]$fs.name_en)); atEn=$thBwd.atStation; atZh=$thBwd.atStationZh; toBadge=$thBwd.badge; toColor=$thBwd.color; toLineZh=$thBwd.toLineZh }
        Render-SingleThroughToTile $ln $thObj (Join-Path $lvDir "${bPrefix}_To_Backward.png") $Scale; $totalFiles++
      } else {
        Render-ToTile $ln ([string]$bFirst.name_en) ([string]$bFirst.name_zh) (Get-Hira ([string]$bFirst.name_en)) (Join-Path $lvDir "${bPrefix}_To_Backward.png") $Scale; $totalFiles++
      }
    }

    $seenBrSt = @{}
    for ($bi = 0; $bi -lt $bStops.Count; $bi++) {
      $bst = $bStops[$bi]
      $ben = [string]$bst.name_en; $bzh = [string]$bst.name_zh; $bhi = Get-Hira $ben
      $bSlug = Sanitize-FileName $ben
      $bConns = Get-ConnectingStations $ben
      $bXch   = Get-StationInterchangeData $ln $bst.interchanges $bConns

      # Render branch-only station's individual overhead & pillar tiles if not already on main line!
      if (-not $seenStation.ContainsKey($bSlug)) {
        $seenStation[$bSlug] = $true
        if (-not $RouteOnly) {
          Render-ToTile          $ln $ben $bzh $bhi (Join-Path $ovDir "${lineFolder}_To_${bSlug}.png") $Scale; $totalFiles++
          Render-ViaTile         $ln 'L' $ben $bzh $bhi (Join-Path $ovDir "${lineFolder}_Via_L_${bSlug}.png") $Scale; $totalFiles++
          Render-ViaTile         $ln 'R' $ben $bzh $bhi (Join-Path $ovDir "${lineFolder}_Via_R_${bSlug}.png") $Scale; $totalFiles++
          Render-NSStationTile   $ln $ben $bzh $bhi (Join-Path $ovDir "${lineFolder}_NS_${bSlug}.png") $Scale; $totalFiles++
          Render-InterchangeTile $ln $bXch (Join-Path $ovDir "${lineFolder}_Interchange_${bSlug}.png") $Scale; $totalFiles++
          Render-StationPillar   $ln $ben $bzh $bhi (Get-PillarBg $ben) (Join-Path $piDir "${bSlug}_${lineFolder}.png") $Scale; $totalFiles++
        }
      }

      if (-not $seenBrSt.ContainsKey($bSlug)) {
        $seenBrSt[$bSlug] = $true
        $bfCnt = $bStops.Count - 1 - $bi
        $bfUp = @(); for ($k = 1; $k -le [Math]::Min(5, $bfCnt); $k++) { $bfUp += $bStops[$bi + $k] }
        $bfRem = [Math]::Max(0, $bfCnt - 5)
        $bfTh = $null
        if ($bfRem -eq 0 -and $bfUp.Count -lt 5) {
          $chkEn = if ($bfUp.Count -gt 0) { [string]$bfUp[$bfUp.Count - 1].name_en } else { $ben }
          $bfTh = Get-ThroughServiceInfo $ln.line_code ([string]$br.branch_code) $chkEn (5 - $bfUp.Count)
          if ($bfTh -and $bfTh.stops.Count -gt 0) { $bfUp += $bfTh.stops; $bfRem = 1 }
        }
        Render-RouteStrip4x1 $ln $bst ($bi -gt 0) $bfUp $bfRem 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_Route_Forward_R.png") $Scale $bfTh; $totalFiles++
        Render-RouteStrip4x1 $ln $bst ($bi -gt 0) $bfUp $bfRem 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_Route_Forward_L.png") $Scale $bfTh; $totalFiles++

        $bbCnt = $bi
        $bbUp = @(); for ($k = 1; $k -le [Math]::Min(5, $bbCnt); $k++) { $bbUp += $bStops[$bi - $k] }
        $bbRem = [Math]::Max(0, $bbCnt - 5)
        $bbTh = $null
        if ($bbRem -eq 0 -and $bbUp.Count -lt 5) {
          $chkEn = if ($bbUp.Count -gt 0) { [string]$bbUp[$bbUp.Count - 1].name_en } else { $ben }
          $bbTh = Get-ThroughServiceInfo $ln.line_code ([string]$br.branch_code) $chkEn (5 - $bbUp.Count)
          if ($bbTh -and $bbTh.stops.Count -gt 0) { $bbUp += $bbTh.stops; $bbRem = 1 }
        }
        Render-RouteStrip4x1 $ln $bst ($bi -lt ($bStops.Count - 1)) $bbUp $bbRem 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_Route_Backward_R.png") $Scale $bbTh; $totalFiles++
        Render-RouteStrip4x1 $ln $bst ($bi -lt ($bStops.Count - 1)) $bbUp $bbRem 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_Route_Backward_L.png") $Scale $bbTh; $totalFiles++

        if (-not $RouteOnly) {
          if ($bi + 1 -lt $bStops.Count) {
            $bf = $bStops[$bi + 1]; $bfEn = [string]$bf.name_en; $bfZh = [string]$bf.name_zh; $bfHi = Get-Hira $bfEn
            Render-NSStationTile   $ln $bfEn $bfZh $bfHi (Join-Path $lvDir "${bPrefix}_${bSlug}_NS_Forward.png") $Scale; $totalFiles++
            Render-InterchangeTile $ln (Get-StationInterchangeData $ln $bf.interchanges (Get-ConnectingStations $bfEn)) (Join-Path $lvDir "${bPrefix}_${bSlug}_Interchange_Forward.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi $bfEn $bfZh $bfHi 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi $bfEn $bfZh $bfHi 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
          } else {
            Render-TrackWallSign   $ln $ben $bzh $bhi '' '' '' 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi '' '' '' 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
          }
          if ($bi - 1 -ge 0) {
            $bb = $bStops[$bi - 1]; $bbEn = [string]$bb.name_en; $bbZh = [string]$bb.name_zh; $bbHi = Get-Hira $bbEn
            Render-NSStationTile   $ln $bbEn $bbZh $bbHi (Join-Path $lvDir "${bPrefix}_${bSlug}_NS_Backward.png") $Scale; $totalFiles++
            Render-InterchangeTile $ln (Get-StationInterchangeData $ln $bb.interchanges (Get-ConnectingStations $bbEn)) (Join-Path $lvDir "${bPrefix}_${bSlug}_Interchange_Backward.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi $bbEn $bbZh $bbHi 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi $bbEn $bbZh $bbHi 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
          } else {
            Render-TrackWallSign   $ln $ben $bzh $bhi '' '' '' 'R' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
            Render-TrackWallSign   $ln $ben $bzh $bhi '' '' '' 'L' (Join-Path $lvDir "${bPrefix}_${bSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
          }
        }
      }

      if (-not $RouteOnly) {
        $bAdj = @()
        if ($bi + 1 -lt $bStops.Count) { $bAdj += $bStops[$bi + 1] }
        if ($bi - 1 -ge 0)             { $bAdj += $bStops[$bi - 1] }
        foreach ($nx in $bAdj) {
          $nxEn = [string]$nx.name_en; $nxZh = [string]$nx.name_zh; $nxHi = Get-Hira $nxEn; $nxSlug = Sanitize-FileName $nxEn
          $kR = "${lineFolder}_${bSlug}_to_${nxSlug}_R.png"; $kL = "${lineFolder}_${bSlug}_to_${nxSlug}_L.png"
          if (-not $seenTrackWall.ContainsKey($kR)) { $seenTrackWall[$kR] = $true; Render-TrackWallSign $ln $ben $bzh $bhi $nxEn $nxZh $nxHi 'R' (Join-Path $twDir $kR) $Scale; $totalFiles++ }
          if (-not $seenTrackWall.ContainsKey($kL)) { $seenTrackWall[$kL] = $true; Render-TrackWallSign $ln $ben $bzh $bhi $nxEn $nxZh $nxHi 'L' (Join-Path $twDir $kL) $Scale; $totalFiles++ }
        }
        if ($bi -eq 0 -or $bi -eq ($bStops.Count - 1)) {
          $kTR = "${lineFolder}_${bSlug}_Terminus_R.png"; $kTL = "${lineFolder}_${bSlug}_Terminus_L.png"
          if (-not $seenTrackWall.ContainsKey($kTR)) { $seenTrackWall[$kTR] = $true; Render-TrackWallSign $ln $ben $bzh $bhi '' '' '' 'R' (Join-Path $twDir $kTR) $Scale; $totalFiles++ }
          if (-not $seenTrackWall.ContainsKey($kTL)) { $seenTrackWall[$kTL] = $true; Render-TrackWallSign $ln $ben $bzh $bhi '' '' '' 'L' (Join-Path $twDir $kTL) $Scale; $totalFiles++ }
        }
      }
    }
  }

  $bArr2 = Build-ManifestBranchList $ln
  $manifestLines += [PSCustomObject]@{
    code = $ln.line_code
    folder = $lineFolder
    badge = (Get-BadgeText 'AR' $ln.line_code)
    name = $ln.name
    name_zh = $ln.name_zh
    color = $ln.colour_hex
    status = $ln.status
    circular = [bool]($circInfo -ne $null)
    forwardDirection = $fwdDirName
    platforms = @($platNums)
    stops = @($stopList)
    branches = @($bArr2)
  }
  $brNote = if (@($ln.branches).Count -gt 0) { " + $(@($ln.branches).Count) branch(es)" } else { "" }
  Write-Output ("Rendered [{0,-4}] {1,-26} ({2} stops{3})" -f $ln.line_code, $ln.name, $stops.Count, $brNote)
}

$newHashes | ConvertTo-Json -Depth 3 | Set-Content $hashPath -Encoding UTF8

$allPngCount = @(Get-ChildItem $OutDir -Recurse -File -Filter '*.png' -ErrorAction SilentlyContinue).Count
$manifest = [PSCustomObject]@{
  generatedAt = (Get-Date).ToString('o')
  scale = $Scale
  hasLiveAliases = $true
  hasRoute4x1 = $true
  lineCount = $manifestLines.Count
  totalPngs = $allPngCount
  lines = $manifestLines
}
$manifest | ConvertTo-Json -Depth 7 | Set-Content (Join-Path $DataDir 'manifest.json') -Encoding UTF8
Write-Output "`nDONE! Rendered $renderedLineCount lines ($totalFiles PNGs), skipped $skippedLineCount unchanged lines. Total on disk: $allPngCount PNGs."
