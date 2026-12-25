param(
  [string]$DataDir = 'c:\Users\user\Desktop\Project\data',
  [string]$OutDir  = 'c:\Users\user\Desktop\Project\signs',
  [string[]]$Lines = @(),
  [switch]$PreviewOnly,
  [switch]$AllLines,
  [int]$MaxPlatform = 16,
  [int]$Scale = 2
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

function Sanitize-FileName([string]$s) {
  $clean = $s -replace 'α','Alpha' -replace 'β','Beta' -replace 'δ','Delta'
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
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  return @{ Bmp = $bmp; G = $g; W = $w; H = $h }
}

function New-FitFont($g, [string]$text, [string]$family, [float]$maxPx, [float]$maxWidth, [System.Drawing.FontStyle]$style = [System.Drawing.FontStyle]::Regular, [float]$minPx = 10) {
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

# Compute exact ascent in pixels for true baseline alignment across different fonts/sizes
function Get-AscentPx([System.Drawing.Font]$font) {
  $ff = $font.FontFamily
  $style = $font.Style
  return $font.Size * ($ff.GetCellAscent($style) / [double]$ff.GetEmHeight($style))
}

# Draw text aligned on an exact typographic baseline yBase
function Draw-BaselineText($g, [string]$text, [System.Drawing.Font]$font, [System.Drawing.Brush]$brush, [float]$x, [float]$yBase, [System.Drawing.StringAlignment]$align = [System.Drawing.StringAlignment]::Near) {
  $asc = Get-AscentPx $font
  $sf = New-SF $align ([System.Drawing.StringAlignment]::Near)
  $g.DrawString($text, $font, $brush, [float]$x, [float]($yBase - $asc), $sf)
  $sf.Dispose()
}

# Optically center text using its ACTUAL rendered glyph ink bounding box (GraphicsPath.GetBounds)!
# Fits both maxW and maxH so digits, Greek alpha/beta (with descender), and platform numbers sit DEAD-CENTER.
function Draw-InkCentered($g, [string]$text, [string]$family, [float]$cx, [float]$cy, [float]$maxEmPx, [float]$maxW, [float]$maxH, [System.Drawing.Color]$color, [System.Drawing.FontStyle]$style = [System.Drawing.FontStyle]::Regular) {
  $ff = New-Object System.Drawing.FontFamily $family
  $sf = New-SF ([System.Drawing.StringAlignment]::Near) ([System.Drawing.StringAlignment]::Near)
  $em = $maxEmPx
  $chosenPath = $null
  $chosenBounds = [System.Drawing.RectangleF]::Empty

  while ($em -ge 8.0) {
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
    $chosenPath.AddString($text, $ff, [int]$style, [float]8.0, (New-Object System.Drawing.PointF 0, 0), $sf)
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
  $isGreek = ($badgeText -match '[αβδ]')
  $fontFamily = if ($isGreek) { 'Noto Sans' } else { 'Bahnschrift SemiCondensed' }
  $maxEm = if ($badgeText.Length -le 2) { $diameter * 0.72 } elseif ($badgeText.Length -eq 3) { $diameter * 0.56 } else { $diameter * 0.44 }
  # Keep ink comfortably inside circle (even for descenders like beta!)
  $maxW = $diameter * 0.72
  $maxH = if ($badgeText -match 'β') { $diameter * 0.62 } else { $diameter * 0.56 }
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

# ---- Shared Overhead Row Baselines (identical across NS label + NS station + To tile!) ----
# At 1x (128px height, top bar = 6px, usable dark panel = y 6..128):
#   EN baseline = 43.5
#   ZH baseline = 78.5
#   JA baseline = 104.5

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

  # Center divider: y=19..117 -> midpoint y=68
  $bDiv = New-Object System.Drawing.SolidBrush (Parse-HexColor '#B8B8B8')
  $g.FillRectangle($bDiv, (126.5 * $S), (19 * $S), (2.5 * $S), (98 * $S))
  $bDiv.Dispose()

  # Optically center the platform number DEAD-CENTER against divider (cy = 68*S)!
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

# 1e. [Line]_NS (1x1) "Next Station :" Label — EXACT same baselines as Render-NSStationTile!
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

# 1f. [Line]_NS_[Next] (1x1) — EXACT same baselines as Render-NSLabelTile!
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

# 1g. [Line]_Interchange_[Station] (2x1)
function Render-InterchangeTile($line, $interchanges, [string]$outFile, [int]$S) {
  $cv = New-Canvas 2 1 $S; $g = $cv.G
  $acc = Parse-HexColor $line.colour_hex
  $g.Clear((Parse-HexColor '#545454'))
  $bAcc = New-Object System.Drawing.SolidBrush $acc
  $g.FillRectangle($bAcc, 0, 0, $cv.W, 6 * $S)
  $bAcc.Dispose()

  # Exclude CO (integrated corridor of A2/U2/α2/U2X/δ2)
  $filtered = @($interchanges | Where-Object { $_.line_code -ne 'CO' })
  $order = @{ 'AR'=1; 'KCR'=2; 'UR'=3; 'ISR'=4; 'O'=5; 'CR'=6; 'RC'=7 }
  $sorted = @($filtered | Sort-Object @{Expression={ if ($order.ContainsKey($_.company)) { $order[$_.company] } else { 9 } }}, @{Expression={ $_.line_code }})
  $maxShow = [Math]::Min($sorted.Count, 12)
  $diam = 37.0 * $S
  $gapX = 5.0 * $S
  $gapY = 6.0 * $S
  $startX = 6.0 * $S
  $startY = 12.0 * $S

  for ($i = 0; $i -lt $maxShow; $i++) {
    $ic = $sorted[$i]
    $col = $i % 6
    $row = [Math]::Floor($i / 6)
    $cx = $startX + $col * ($diam + $gapX) + ($diam / 2.0)
    $cy = $startY + $row * ($diam + $gapY) + ($diam / 2.0)
    $bt = Get-BadgeText $ic.company $ic.line_code
    Draw-LineBadge $g $cx $cy $diam $bt (Parse-HexColor $ic.colour_hex)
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

    Draw-LineBadge $g (68 * $S) (38 * $S) (52 * $S) $badge $acc
    $fLEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (124 * $S)
    Draw-BaselineText $g $line.name $fLEn $bBlk (68 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLEn.Dispose()
    $fLZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (20 * $S) (124 * $S)
    Draw-BaselineText $g $line.name_zh $fLZh $bBlk (68 * $S) (109 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLZh.Dispose()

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

    Draw-LineBadge $g (700 * $S) (38 * $S) (52 * $S) $badge $acc
    $fLEn = New-FitFont $g $line.name 'Noto Sans' (11.5 * $S) (124 * $S)
    Draw-BaselineText $g $line.name $fLEn $bBlk (700 * $S) (82 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLEn.Dispose()
    $fLZh = New-FitFont $g $line.name_zh 'Noto Sans TC' (20 * $S) (124 * $S)
    Draw-BaselineText $g $line.name_zh $fLZh $bBlk (700 * $S) (109 * $S) ([System.Drawing.StringAlignment]::Center)
    $fLZh.Dispose()

    if ($nextEn) {
      if ($nextHira) {
        $fNH = New-FitFont $g $nextHira 'Noto Sans JP' (10.5 * $S) (136 * $S)
        Draw-BaselineText $g $nextHira $fNH $bWht (186 * $S) (47 * $S) ([System.Drawing.StringAlignment]::Near)
        $fNH.Dispose()
      }
      $fNZ = New-FitFont $g $nextZh 'Noto Sans TC' (21 * $S) (136 * $S)
      Draw-BaselineText $g $nextZh $fNZ $bWht (185 * $S) (73 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNZ.Dispose()
      $fNE = New-FitFont $g $nextEn 'Noto Sans' (13.5 * $S) (136 * $S)
      Draw-BaselineText $g $nextEn $fNE $bWht (186 * $S) (95 * $S) ([System.Drawing.StringAlignment]::Near)
      $fNE.Dispose()
    }

    if ($curHira) {
      $fCH = New-FitFont $g $curHira 'Noto Sans JP' (14 * $S) (190 * $S)
      Draw-BaselineText $g $curHira $fCH $bWht (378 * $S) (36 * $S) ([System.Drawing.StringAlignment]::Near)
      $fCH.Dispose()
    }
    $fCZ = New-FitFont $g $curZh 'Noto Sans TC' (36 * $S) (190 * $S)
    Draw-BaselineText $g $curZh $fCZ $bWht (376 * $S) (78 * $S) ([System.Drawing.StringAlignment]::Near)
    $fCZ.Dispose()
    $fCE = New-FitFont $g $curEn 'Noto Sans' (22 * $S) (190 * $S)
    Draw-BaselineText $g $curEn $fCE $bWht (378 * $S) (110 * $S) ([System.Drawing.StringAlignment]::Near)
    $fCE.Dispose()
  }

  $bDark.Dispose(); $bAcc.Dispose(); $g.Dispose()
  $cv.Bmp.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png); $cv.Bmp.Dispose()
}

# ---- Load Data ----
$network = Get-Content (Join-Path $DataDir 'ar_network.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$hiraRaw = Get-Content (Join-Path $DataDir 'hiragana.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$styleRaw = Get-Content (Join-Path $DataDir 'station_styles.json') -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-Hira([string]$en) {
  if ($hiraRaw.PSObject.Properties[$en]) { return [string]$hiraRaw.PSObject.Properties[$en].Value }
  return ''
}
function Get-PillarBg([string]$en) {
  if ($styleRaw.PSObject.Properties[$en]) { return [string]$styleRaw.PSObject.Properties[$en].Value.pillarBg }
  return [string]$styleRaw._default.pillarBg
}

if ($PreviewOnly) {
  $prevDir = 'c:\Users\user\Desktop\Project\previews'
  New-Item -ItemType Directory -Force -Path $prevDir | Out-Null

  # 1. A16 Brightpine Line at Origin
  $a16 = $network | Where-Object { $_.line_code -eq 'A16' }
  $a16Arche = $a16.stops | Where-Object { $_.name_en -eq 'Archebay Peninsula' }
  Render-PlatformHeader $a16 '11' (Join-Path $prevDir 'A16_P11.png') $Scale
  Render-ToTile $a16 'Luminaris Harbour' '海影城' (Get-Hira 'Luminaris Harbour') (Join-Path $prevDir 'A16_To_LuminarisHarbour.png') $Scale
  Render-ViaTile $a16 'R' 'Miyashiro Village' '宮白村' (Get-Hira 'Miyashiro Village') (Join-Path $prevDir 'A16_Via_R_MiyashiroVillage.png') $Scale
  Render-NSLabelTile $a16 (Join-Path $prevDir 'A16_NS.png') $Scale
  Render-NSStationTile $a16 'Archebay Peninsula' '原灣半島' (Get-Hira 'Archebay Peninsula') (Join-Path $prevDir 'A16_NS_ArchebayPeninsula.png') $Scale
  Render-InterchangeTile $a16 $a16Arche.interchanges (Join-Path $prevDir 'A16_Interchange_ArchebayPeninsula.png') $Scale
  Render-BlankTile $a16 (Join-Path $prevDir 'Blank_A16.png') $Scale
  Render-StationPillar $a16 'Origin' '原點' (Get-Hira 'Origin') (Get-PillarBg 'Origin') (Join-Path $prevDir 'Origin_A16.png') $Scale
  Render-TrackWallSign $a16 'Origin' '原點' (Get-Hira 'Origin') 'King Long' '景朗' (Get-Hira 'King Long') 'R' (Join-Path $prevDir 'A16_Origin_to_KingLong_R.png') $Scale

  # 2. A2 Crapemyrtle Line at Origin (AR line — NOT Chuo Main Line CO!)
  $a2 = $network | Where-Object { $_.line_code -eq 'A2' }
  $a2Wtn = $a2.stops | Where-Object { $_.name_en -eq 'Wang Tuen Ngai' }
  Render-PlatformHeader $a2 '3' (Join-Path $prevDir 'A2_P3.png') $Scale
  Render-ToTile $a2 'Meridian Cape' '天岬灣' (Get-Hira 'Meridian Cape') (Join-Path $prevDir 'A2_To_MeridianCape.png') $Scale
  Render-ViaTile $a2 'R' 'Lunebend' '彎月' (Get-Hira 'Lunebend') (Join-Path $prevDir 'A2_Via_R_Lunebend.png') $Scale
  Render-NSLabelTile $a2 (Join-Path $prevDir 'A2_NS.png') $Scale
  Render-NSStationTile $a2 'Wang Tuen Ngai' '橫斷崖' (Get-Hira 'Wang Tuen Ngai') (Join-Path $prevDir 'A2_NS_WangTuenNgai.png') $Scale
  Render-InterchangeTile $a2 $a2Wtn.interchanges (Join-Path $prevDir 'A2_Interchange_WangTuenNgai.png') $Scale
  Render-StationPillar $a2 'Origin' '原點' (Get-Hira 'Origin') (Get-PillarBg 'Origin') (Join-Path $prevDir 'Origin_A2.png') $Scale
  Render-TrackWallSign $a2 'Origin' '原點' (Get-Hira 'Origin') 'Allied Twilight' '聯夕' (Get-Hira 'Allied Twilight') 'L' (Join-Path $prevDir 'A2_Origin_to_AlliedTwilight_L.png') $Scale

  # 3. A1 Rephoenix Line + Alpha3 examples
  $a1 = $network | Where-Object { $_.line_code -eq 'A1' }
  Render-StationPillar $a1 'Tokiwagawa' '常盤河' (Get-Hira 'Tokiwagawa') (Get-PillarBg 'Tokiwagawa') (Join-Path $prevDir 'Tokiwagawa_A1.png') $Scale

  $al3 = $network | Where-Object { $_.line_code -eq 'α3' }
  Render-PlatformHeader $al3 '9' (Join-Path $prevDir 'Alpha3_P9.png') $Scale
  Render-StationPillar $al3 'Upper Plains' '上野' (Get-Hira 'Upper Plains') (Get-PillarBg 'Upper Plains') (Join-Path $prevDir 'UpperPlains_Alpha3.png') $Scale

  # Composite showcase sheet (v2 — optical centering & baseline alignment fixed!)
  $sheet = New-Object System.Drawing.Bitmap 2080, 1280
  $sg = [System.Drawing.Graphics]::FromImage($sheet)
  $sg.Clear((Parse-HexColor '#1E1E22'))
  $sfH = New-Object System.Drawing.Font('Noto Sans', 28, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
  $sfSub = New-Object System.Drawing.Font('Noto Sans', 18, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

  $sg.DrawString('Allied Railways Signage Preview v2 — Centered Badges, Platform Numbers & Baseline Alignment', $sfH, [System.Drawing.Brushes]::White, 24, 18)

  $sg.DrawString('1. Platform Overhead Wayfinding — A16 Brightpine Line (Origin P11)', $sfSub, [System.Drawing.Brushes]::LightGray, 24, 68)
  $x = 24
  foreach ($fn in @('A16_P11.png','A16_To_LuminarisHarbour.png','A16_Via_R_MiyashiroVillage.png','A16_NS.png','A16_NS_ArchebayPeninsula.png','A16_Interchange_ArchebayPeninsula.png')) {
    $im = [System.Drawing.Image]::FromFile((Join-Path $prevDir $fn))
    $sg.DrawImage($im, $x, 100, $im.Width, $im.Height)
    $x += $im.Width
    $im.Dispose()
  }

  $sg.DrawString('2. Platform Overhead Wayfinding — A2 Crapemyrtle Line (Origin P3 — AR lines only, CO excluded)', $sfSub, [System.Drawing.Brushes]::LightGray, 24, 378)
  $x = 24
  foreach ($fn in @('A2_P3.png','A2_To_MeridianCape.png','A2_Via_R_Lunebend.png','A2_NS.png','A2_NS_WangTuenNgai.png','A2_Interchange_WangTuenNgai.png')) {
    $im = [System.Drawing.Image]::FromFile((Join-Path $prevDir $fn))
    $sg.DrawImage($im, $x, 410, $im.Width, $im.Height)
    $x += $im.Width
    $im.Dispose()
  }

  $sg.DrawString('3. Platform Track-Wall Next Station Board (6x1 — Right & Left direction variants)', $sfSub, [System.Drawing.Brushes]::LightGray, 24, 688)
  $im1 = [System.Drawing.Image]::FromFile((Join-Path $prevDir 'A16_Origin_to_KingLong_R.png'))
  $sg.DrawImage($im1, 24, 720, 1200, 200); $im1.Dispose()
  $im2 = [System.Drawing.Image]::FromFile((Join-Path $prevDir 'A2_Origin_to_AlliedTwilight_L.png'))
  $sg.DrawImage($im2, 24, 940, 1200, 200); $im2.Dispose()

  $sg.DrawString('4. Station Nameboards (1x2 Pillar)', $sfSub, [System.Drawing.Brushes]::LightGray, 1260, 688)
  $px = 1260
  foreach ($fn in @('Origin_A16.png','Tokiwagawa_A1.png','UpperPlains_Alpha3.png')) {
    $im = [System.Drawing.Image]::FromFile((Join-Path $prevDir $fn))
    $sg.DrawImage($im, $px, 720, 210, 420)
    $px += 235
    $im.Dispose()
  }

  $sfH.Dispose(); $sfSub.Dispose(); $sg.Dispose()
  $sheetPath = Join-Path $prevDir '_PREVIEW_SHEET.png'
  $sheet.Save($sheetPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $sheet.Dispose()
  Write-Output "Generated v2 preview sheet at $sheetPath"
  exit 0
}

# ---- Full Batch Generation (Allied Railways — excluding integrated CO corridor) ----
$targetLines = @($network | Where-Object { $_.line_code -ne 'CO' })
if ($Lines.Count -gt 0 -and -not $AllLines) {
  $targetLines = @($targetLines | Where-Object { $Lines -contains $_.line_code })
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$totalFiles = 0
$manifestLines = @()

foreach ($ln in $targetLines) {
  $lineFolder = Sanitize-FileName $ln.line_code
  $baseLineDir = Join-Path $OutDir $lineFolder
  $ovDir = Join-Path $baseLineDir 'overhead'
  $piDir = Join-Path $baseLineDir 'pillar'
  $twDir = Join-Path $baseLineDir 'trackwall'
  $lvDir = Join-Path $baseLineDir 'live'
  New-Item -ItemType Directory -Force -Path $ovDir, $piDir, $twDir, $lvDir | Out-Null

  # Shared line overhead tiles
  Render-BlankTile   $ln (Join-Path $ovDir "Blank_$lineFolder.png") $Scale; $totalFiles++
  Render-NSLabelTile $ln (Join-Path $ovDir "${lineFolder}_NS.png")  $Scale; $totalFiles++
  Render-ViaTile     $ln 'L' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_L.png") $Scale; $totalFiles++
  Render-ViaTile     $ln 'R' '' '' '' (Join-Path $ovDir "${lineFolder}_Via_R.png") $Scale; $totalFiles++

  # Platform headers P1..P{MaxPlatform} (+ any explicit higher platform numbers in DB)
  $platNums = 1..$MaxPlatform | ForEach-Object { [string]$_ }
  foreach ($st in $ln.stops) {
    if ($st.platform_number) {
      foreach ($pPart in ($st.platform_number -split '[,\s/]+')) {
        if ($pPart -match '^\d+$' -and ($platNums -notcontains $pPart)) { $platNums += $pPart }
      }
    }
  }
  foreach ($pn in $platNums) {
    Render-PlatformHeader $ln $pn (Join-Path $ovDir "${lineFolder}_P${pn}.png") $Scale; $totalFiles++
  }

  # Per-station tiles
  $stops = @($ln.stops)
  $seenStation = @{}
  $stopList = @()

  # Auto-updating line terminus destination links (live/ — SAME URL even when line extends!)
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

    if (-not $seenStation.ContainsKey($stSlug)) {
      $seenStation[$stSlug] = $true
      # Overhead per-station tiles
      Render-ToTile        $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_To_${stSlug}.png") $Scale; $totalFiles++
      Render-ViaTile       $ln 'L' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_L_${stSlug}.png") $Scale; $totalFiles++
      Render-ViaTile       $ln 'R' $en $zh $hi (Join-Path $ovDir "${lineFolder}_Via_R_${stSlug}.png") $Scale; $totalFiles++
      Render-NSStationTile $ln $en $zh $hi (Join-Path $ovDir "${lineFolder}_NS_${stSlug}.png") $Scale; $totalFiles++
      Render-InterchangeTile $ln $st.interchanges (Join-Path $ovDir "${lineFolder}_Interchange_${stSlug}.png") $Scale; $totalFiles++

      # 1x2 Vertical Station Nameboard
      $bgHex = Get-PillarBg $en
      Render-StationPillar $ln $en $zh $hi $bgHex (Join-Path $piDir "${stSlug}_${lineFolder}.png") $Scale; $totalFiles++

      # Auto-updating per-station NEXT STATION & TRACK-WALL links (live/ — SAME URL even if a new station is inserted!)
      if ($idx + 1 -lt $stops.Count) {
        $fwd = $stops[$idx + 1]
        $fEn = [string]$fwd.name_en; $fZh = [string]$fwd.name_zh; $fHi = Get-Hira $fEn
        Render-NSStationTile   $ln $fEn $fZh $fHi (Join-Path $lvDir "${lineFolder}_${stSlug}_NS_Forward.png") $Scale; $totalFiles++
        Render-InterchangeTile $ln $fwd.interchanges (Join-Path $lvDir "${lineFolder}_${stSlug}_Interchange_Forward.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $fEn $fZh $fHi 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $fEn $fZh $fHi 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
      } else {
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Forward_L.png") $Scale; $totalFiles++
      }
      if ($idx - 1 -ge 0) {
        $bwd = $stops[$idx - 1]
        $bEn = [string]$bwd.name_en; $bZh = [string]$bwd.name_zh; $bHi = Get-Hira $bEn
        Render-NSStationTile   $ln $bEn $bZh $bHi (Join-Path $lvDir "${lineFolder}_${stSlug}_NS_Backward.png") $Scale; $totalFiles++
        Render-InterchangeTile $ln $bwd.interchanges (Join-Path $lvDir "${lineFolder}_${stSlug}_Interchange_Backward.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $bEn $bZh $bHi 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi $bEn $bZh $bHi 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
      } else {
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'R' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_R.png") $Scale; $totalFiles++
        Render-TrackWallSign   $ln $en $zh $hi '' '' '' 'L' (Join-Path $lvDir "${lineFolder}_${stSlug}_TrackWall_Backward_L.png") $Scale; $totalFiles++
      }
    }

    # 6x1 Track-Wall Next Station signs (forward, backward, and terminus where applicable — both R and L!)
    $adjNexts = @()
    if ($idx + 1 -lt $stops.Count) { $adjNexts += $stops[$idx + 1] }
    if ($idx - 1 -ge 0)            { $adjNexts += $stops[$idx - 1] }
    foreach ($nx in $adjNexts) {
      $nxEn = [string]$nx.name_en
      $nxZh = [string]$nx.name_zh
      $nxHi = Get-Hira $nxEn
      $nxSlug = Sanitize-FileName $nxEn
      $fR = Join-Path $twDir "${lineFolder}_${stSlug}_to_${nxSlug}_R.png"
      $fL = Join-Path $twDir "${lineFolder}_${stSlug}_to_${nxSlug}_L.png"
      if (-not (Test-Path $fR)) { Render-TrackWallSign $ln $en $zh $hi $nxEn $nxZh $nxHi 'R' $fR $Scale; $totalFiles++ }
      if (-not (Test-Path $fL)) { Render-TrackWallSign $ln $en $zh $hi $nxEn $nxZh $nxHi 'L' $fL $Scale; $totalFiles++ }
    }
    if ($idx -eq 0 -or $idx -eq ($stops.Count - 1)) {
      $tR = Join-Path $twDir "${lineFolder}_${stSlug}_Terminus_R.png"
      $tL = Join-Path $twDir "${lineFolder}_${stSlug}_Terminus_L.png"
      if (-not (Test-Path $tR)) { Render-TrackWallSign $ln $en $zh $hi '' '' '' 'R' $tR $Scale; $totalFiles++ }
      if (-not (Test-Path $tL)) { Render-TrackWallSign $ln $en $zh $hi '' '' '' 'L' $tL $Scale; $totalFiles++ }
    }

    $stopList += [PSCustomObject]@{
      seq = $st.sequence
      en = $en
      zh = $zh
      hira = $hi
      slug = $stSlug
      xchCount = (@($st.interchanges | Where-Object { $_.line_code -ne 'CO' })).Count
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

$manifest = [PSCustomObject]@{
  generatedAt = (Get-Date).ToString('o')
  scale = $Scale
  hasLiveAliases = $true
  lineCount = $manifestLines.Count
  totalPngs = $totalFiles
  lines = $manifestLines
}
$manifest | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $DataDir 'manifest.json') -Encoding UTF8
Write-Output "`nDONE! Generated $totalFiles PNGs across $($manifestLines.Count) Allied Railways lines."

