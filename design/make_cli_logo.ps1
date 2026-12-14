# Draws the Circuit Logistics Infinity logo (no game assets). Usage: pwsh design/make_cli_logo.ps1
param([string]$Root = (Split-Path $PSScriptRoot -Parent))
Add-Type -AssemblyName System.Drawing
$S = 1024
$bmp = New-Object System.Drawing.Bitmap $S, $S
$c = [System.Drawing.Graphics]::FromImage($bmp)
$c.SmoothingMode = 'AntiAlias'; $c.InterpolationMode = 'HighQualityBicubic'; $c.TextRenderingHint = 'AntiAliasGridFit'
function Col($a,$r,$g,$b){ [System.Drawing.Color]::FromArgb($a,$r,$g,$b) }
function Br($col){ New-Object System.Drawing.SolidBrush $col }
function Pn($col,$w){ $p = New-Object System.Drawing.Pen $col, $w; $p.LineJoin='Round'; $p }
function Pt($x,$y){ New-Object System.Drawing.PointF ([single]$x), ([single]$y) }
function VGrad($x,$y,$w,$h,$a,$b){ New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.RectangleF $x,$y,$w,$h), $a, $b, 90 }

# Beveled panel like the Factorio GUI: light top-left edge, dark bottom-right edge, inset fill.
function Bevel($x,$y,$w,$h,$fillTop,$fillBottom,$bw,$hi,$lo){
  $c.FillRectangle((Br $lo), $x, $y, $w, $h)
  $tl = [System.Drawing.PointF[]]@((Pt $x $y),(Pt ($x+$w) $y),(Pt ($x+$w-$bw) ($y+$bw)),(Pt ($x+$bw) ($y+$bw)),(Pt ($x+$bw) ($y+$h-$bw)),(Pt $x ($y+$h)))
  $c.FillPolygon((Br $hi), $tl)
  $c.FillRectangle((VGrad ($x+$bw) ($y+$bw) ($w-2*$bw) ($h-2*$bw) $fillTop $fillBottom), ($x+$bw), ($y+$bw), ($w-2*$bw), ($h-2*$bw))
}
function Rivet($x,$y,$r){
  $c.FillEllipse((Br (Col 255 20 18 16)), $x-$r-3, $y-$r-3, 2*$r+6, 2*$r+6)
  $c.FillEllipse((VGrad ($x-$r) ($y-$r) (2*$r) (2*$r) (Col 255 200 196 186) (Col 255 92 88 82)), $x-$r, $y-$r, 2*$r, 2*$r)
}

# Background: Factorio window frame (dark grey, bevel), inner panel slightly lighter.
Bevel 0 0 $S $S (Col 255 64 62 60) (Col 255 46 44 42) 18 (Col 255 104 100 94) (Col 255 16 15 14)
Bevel 40 40 ($S-80) ($S-80) (Col 255 49 48 49) (Col 255 36 35 36) 10 (Col 255 22 21 21) (Col 255 78 76 72)
# Hazard stripes along the bottom (Factorio concrete markings feel)
$c.SetClip((New-Object System.Drawing.RectangleF 50, 930, ($S-100), 44))
for($i=-60;$i -lt $S;$i+=70){
  $poly = [System.Drawing.PointF[]]@((Pt $i 974),(Pt ($i+35) 974),(Pt ($i+79) 930),(Pt ($i+44) 930))
  $c.FillPolygon((Br (Col 255 230 152 34)), $poly)
}
$c.ResetClip()
$c.FillRectangle((Br (Col 120 0 0 0)), 50, 930, ($S-100), 44)
$c.SetClip((New-Object System.Drawing.RectangleF 50, 930, ($S-100), 44))
for($i=-60;$i -lt $S;$i+=70){
  $poly = [System.Drawing.PointF[]]@((Pt $i 974),(Pt ($i+35) 974),(Pt ($i+79) 930),(Pt ($i+44) 930))
  $c.FillPolygon((Br (Col 255 236 160 40)), $poly)
}
$c.ResetClip()

# Constant combinator (top-left): grey box, dark face, lamp.
Bevel 96 96 210 170 (Col 255 128 124 116) (Col 255 86 82 76) 10 (Col 255 170 166 158) (Col 255 40 38 36)
$c.FillRectangle((Br (Col 255 28 27 26)), 124, 124, 154, 70)
foreach($k in 0..5){ $c.FillRectangle((Br (Col 255 (90+$k*20) 200 255)), 134+$k*24, 140, 14, 38) }
$c.FillEllipse((Br (Col 255 255 90 60)), 128, 210, 30, 30)
Rivet 120 248 7; Rivet 282 248 7

# Chest: steel body with magenta band (vanilla infinity chest colours), dark outline, rivets.
$cx = 300; $cy = 390; $cw = 560; $ch = 470
$c.FillRectangle((Br (Col 110 0 0 0)), $cx+18, $cy+24, $cw, $ch)        # drop shadow
Bevel $cx $cy $cw $ch (Col 255 118 112 104) (Col 255 70 66 62) 14 (Col 255 170 164 152) (Col 255 30 28 26)
# Lid
Bevel $cx $cy $cw 120 (Col 255 136 130 120) (Col 255 96 92 86) 12 (Col 255 190 184 172) (Col 255 40 38 36)
# Magenta band across the lid
$c.FillRectangle((VGrad ($cx+12) ($cy+44) ($cw-24) 40 (Col 255 214 82 196) (Col 255 128 36 120)), ($cx+12), ($cy+44), ($cw-24), 40)
$c.DrawLine((Pn (Col 255 240 150 228) 4), ($cx+12), ($cy+46), ($cx+$cw-12), ($cy+46))
# Vertical steel straps
foreach($sx in @(($cx+70), ($cx+$cw-110))){
  $c.FillRectangle((VGrad $sx ($cy+120) 40 ($ch-134) (Col 255 150 144 134) (Col 255 92 88 82)), $sx, ($cy+120), 40, ($ch-134))
  $c.DrawRectangle((Pn (Col 255 34 32 30) 4), $sx, ($cy+120), 40, ($ch-134))
}
foreach($p in @(@(($cx+32),($cy+32)),@(($cx+$cw-32),($cy+32)),@(($cx+32),($cy+$ch-32)),@(($cx+$cw-32),($cy+$ch-32)),@(($cx+90),($cy+160)),@(($cx+$cw-90),($cy+160)),@(($cx+90),($cy+$ch-40)),@(($cx+$cw-90),($cy+$ch-40)))){ Rivet $p[0] $p[1] 11 }

# Infinity symbol: glowing Factorio orange on a dark inset plate
$px = $cx+130; $py = $cy+170; $pw = $cw-260; $ph = 230
Bevel $px $py $pw $ph (Col 255 26 24 24) (Col 255 40 36 36) 8 (Col 255 18 17 17) (Col 255 120 114 106)
$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
$ix = $px + $pw/2; $iy = $py + $ph/2; $a = 128
for($k=0;$k -le 360;$k+=2){ $t = $k*[Math]::PI/180; $den = 1 + [Math]::Pow([Math]::Sin($t),2)
  $pts.Add((Pt ($ix + $a*[Math]::Cos($t)/$den) ($iy + $a*[Math]::Sin($t)*[Math]::Cos($t)/$den))) }
$path.AddLines($pts.ToArray()); $path.CloseFigure()
$c.DrawPath((Pn (Col 70 255 160 40) 64), $path)
$c.DrawPath((Pn (Col 255 240 150 30) 30), $path)
$c.DrawPath((Pn (Col 255 255 222 150) 9), $path)

# Wires: Factorio-style sagging cables from the combinator to the chest
function Cable($col, $x1,$y1, $x2,$y2, $sag){
  $mid1 = Pt ($x1 + ($x2-$x1)*0.05) ($y1 + ($y2-$y1)*0.75 + $sag)
  $mid2 = Pt ($x1 + ($x2-$x1)*0.45) ($y2 + $sag)
  $c.DrawBezier((Pn (Col 150 0 0 0) 22), (Pt $x1 ($y1+6)), $mid1, $mid2, (Pt $x2 ($y2+6)))
  $c.DrawBezier((Pn $col 14), (Pt $x1 $y1), $mid1, $mid2, (Pt $x2 $y2))
  $hl = [System.Drawing.Color]::FromArgb(255, [Math]::Min(255,$col.R+90), [Math]::Min(255,$col.G+90), [Math]::Min(255,$col.B+90))
  $c.DrawBezier((Pn $hl 4), (Pt $x1 ($y1-3)), $mid1, $mid2, (Pt $x2 ($y2-3)))
  foreach($e in @(@($x1,$y1),@($x2,$y2))){ $c.FillEllipse((Br (Col 255 30 28 26)), $e[0]-14, $e[1]-14, 28, 28); $c.FillEllipse((Br $col), $e[0]-8, $e[1]-8, 16, 16) }
}
Cable (Col 255 214 46 38) 250 266 ($cx+22) ($cy+200) 10
Cable (Col 255 56 190 70) 280 266 ($cx+22) ($cy+270) 30

# Signal slot (top-right): Factorio item slot with an iron plate and the count "500"
$sx = 640; $sy = 96; $sw = 260
Bevel $sx $sy $sw $sw (Col 255 58 56 54) (Col 255 44 42 40) 10 (Col 255 22 21 20) (Col 255 110 106 98)
# Iron plate icon: beveled grey plate drawn in perspective
$plate = [System.Drawing.PointF[]]@((Pt ($sx+50) ($sy+120)),(Pt ($sx+140) ($sy+64)),(Pt ($sx+214) ($sy+112)),(Pt ($sx+124) ($sy+170)))
$side  = [System.Drawing.PointF[]]@((Pt ($sx+50) ($sy+120)),(Pt ($sx+124) ($sy+170)),(Pt ($sx+124) ($sy+186)),(Pt ($sx+50) ($sy+136)))
$side2 = [System.Drawing.PointF[]]@((Pt ($sx+124) ($sy+170)),(Pt ($sx+214) ($sy+112)),(Pt ($sx+214) ($sy+128)),(Pt ($sx+124) ($sy+186)))
$c.FillPolygon((Br (Col 255 96 102 108)), $side); $c.FillPolygon((Br (Col 255 70 76 82)), $side2)
$plateBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush (Pt ($sx+50) ($sy+64)), (Pt ($sx+214) ($sy+170)), (Col 255 206 212 218), (Col 255 128 136 144)
$c.FillPolygon($plateBrush, $plate)
$c.DrawPolygon((Pn (Col 255 40 42 46) 4), $plate)
# Count, bottom-right, white with black outline like in game
$gp = New-Object System.Drawing.Drawing2D.GraphicsPath
$ff = New-Object System.Drawing.FontFamily 'Arial'
$sf = New-Object System.Drawing.StringFormat; $sf.Alignment='Far'; $sf.LineAlignment='Far'
$gp.AddString('500', $ff, [int][System.Drawing.FontStyle]::Bold, 96, (New-Object System.Drawing.RectangleF ($sx), ($sy), ($sw-14), ($sw-6)), $sf)
$c.DrawPath((Pn (Col 255 0 0 0) 16), $gp)
$c.FillPath((Br (Col 255 255 255 255)), $gp)
# Red wire tag linking the slot to the chest lid
$c.DrawLine((Pn (Col 255 214 46 38) 10), ($sx+$sw/2), ($sy+$sw), ($sx+$sw/2), $cy)

$c.Dispose()
function Save($size, $path){
  $o = New-Object System.Drawing.Bitmap $size, $size
  $g2 = [System.Drawing.Graphics]::FromImage($o); $g2.InterpolationMode='HighQualityBicubic'; $g2.SmoothingMode='AntiAlias'; $g2.PixelOffsetMode='HighQuality'
  $g2.DrawImage($bmp, 0, 0, $size, $size); $g2.Dispose()
  $o.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $o.Dispose()
}
Save 1024 (Join-Path $Root 'design\circuit-logistics-infinity-logo.png')
Save 144 (Join-Path $Root 'CircuitLogisticsInfinity/thumbnail.png')
$bmp.Dispose()
