# Generates the WotLK theme's frost textures as 32-bit TGA files.
#
#   powershell -ExecutionPolicy Bypass -File tools\make_frost_textures.ps1
#
# Output (Media\Textures):
#   frost_tile.tga  256x256  seamless ice-crystal pattern, tiled behind the window
#   frost_edge.tga  512x128  dense frost growing from the top edge, fading downward
#
# The pattern lives in the alpha channel; RGB is white so the addon can tint it
# with SetVertexColor. Dimensions are powers of two, as the 3.3.5a client needs.
# A fixed random seed keeps the output identical between runs.

param([string]$OutDir = (Join-Path $PSScriptRoot "..\Media\Textures"))

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function New-Canvas([int]$w, [int]$h) {
    $bmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
    return @{ Bitmap = $bmp; Graphics = $g; W = $w; H = $h }
}

# One frost dendrite: a main stroke with feathered side branches. Drawn at
# horizontal (and optionally vertical) offsets so the texture tiles seamlessly.
function Draw-Dendrite($canvas, $rng, [double]$x, [double]$y, [double]$angle, [double]$length,
                       [int]$depth, [int]$alpha, [bool]$wrapY) {
    if ($depth -le 0 -or $length -lt 2 -or $alpha -lt 8) { return }
    $x2 = $x + [Math]::Cos($angle) * $length
    $y2 = $y + [Math]::Sin($angle) * $length
    $glow = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb([int]($alpha * 0.35), 255, 255, 255)), ([single](1.0 + $depth * 0.9))
    $core = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb($alpha, 255, 255, 255)), ([single](0.6 + $depth * 0.25))
    $offsetsY = if ($wrapY) { @(-$canvas.H, 0, $canvas.H) } else { @(0) }
    foreach ($dx in @(-$canvas.W, 0, $canvas.W)) {
        foreach ($dy in $offsetsY) {
            $canvas.Graphics.DrawLine($glow, [single]($x + $dx), [single]($y + $dy), [single]($x2 + $dx), [single]($y2 + $dy))
            $canvas.Graphics.DrawLine($core, [single]($x + $dx), [single]($y + $dy), [single]($x2 + $dx), [single]($y2 + $dy))
        }
    }
    $glow.Dispose(); $core.Dispose()
    # Feathered side branches along the stroke, alternating sides like ice crystals.
    $steps = 2 + $rng.Next(3)
    for ($i = 1; $i -le $steps; $i++) {
        $t = $i / ($steps + 1)
        $bx = $x + ($x2 - $x) * $t
        $by = $y + ($y2 - $y) * $t
        $side = if ($i % 2 -eq 0) { 1 } else { -1 }
        $spread = (0.55 + $rng.NextDouble() * 0.5) * $side
        Draw-Dendrite $canvas $rng $bx $by ($angle + $spread) ($length * (0.32 + $rng.NextDouble() * 0.2)) ($depth - 1) ([int]($alpha * 0.8)) $wrapY
    }
    Draw-Dendrite $canvas $rng $x2 $y2 ($angle + ($rng.NextDouble() - 0.5) * 0.5) ($length * 0.6) ($depth - 1) ([int]($alpha * 0.85)) $wrapY
}

function Draw-Sparkles($canvas, $rng, [int]$count, [int]$maxAlpha) {
    for ($i = 0; $i -lt $count; $i++) {
        $x = $rng.NextDouble() * $canvas.W; $y = $rng.NextDouble() * $canvas.H
        $r = 0.5 + $rng.NextDouble() * 1.3
        $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(40 + $rng.Next($maxAlpha - 40), 255, 255, 255))
        $canvas.Graphics.FillEllipse($brush, [single]($x - $r), [single]($y - $r), [single]($r * 2), [single]($r * 2))
        $brush.Dispose()
    }
}

# Write a bottom-left-origin, uncompressed 32-bit TGA. RGB is forced to white so
# only alpha carries the pattern; an optional function scales alpha per row.
function Save-Tga($canvas, [string]$path, [scriptblock]$alphaScale) {
    $bmp = $canvas.Bitmap; $w = $canvas.W; $h = $canvas.H
    $rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = New-Object byte[] ($data.Stride * $h)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    $bmp.UnlockBits($data)
    $out = New-Object byte[] (18 + $w * $h * 4)
    $out[2] = 2                                   # uncompressed true-colour
    $out[12] = $w -band 0xFF; $out[13] = $w -shr 8
    $out[14] = $h -band 0xFF; $out[15] = $h -shr 8
    $out[16] = 32; $out[17] = 0x08                # 32 bpp, 8 alpha bits, bottom-left origin
    $o = 18
    for ($row = $h - 1; $row -ge 0; $row--) {
        $scale = if ($alphaScale) { & $alphaScale $row $h } else { 1.0 }
        $p = $row * $data.Stride
        for ($col = 0; $col -lt $w; $col++) {
            $a = [Math]::Min(255, [int]($bytes[$p + 3] * $scale))
            $out[$o] = 255; $out[$o + 1] = 255; $out[$o + 2] = 255; $out[$o + 3] = [byte]$a
            $o += 4; $p += 4
        }
    }
    [System.IO.File]::WriteAllBytes($path, $out)
    Write-Host "Wrote $path ($w x $h)"
}

# --- frost_tile.tga: sparse, seamless crystals ------------------------------
$rng = New-Object System.Random 3305
$tile = New-Canvas 256 256
for ($i = 0; $i -lt 14; $i++) {
    Draw-Dendrite $tile $rng ($rng.NextDouble() * 256) ($rng.NextDouble() * 256) ($rng.NextDouble() * 2 * [Math]::PI) (14 + $rng.NextDouble() * 20) 3 (90 + $rng.Next(70)) $true
}
Draw-Sparkles $tile $rng 70 180
Save-Tga $tile (Join-Path $OutDir "frost_tile.tga") $null
$tile.Graphics.Dispose(); $tile.Bitmap.Dispose()

# --- frost_edge.tga: dense frost along the top edge -------------------------
$rng = New-Object System.Random 4688
$edge = New-Canvas 512 128
for ($i = 0; $i -lt 90; $i++) {
    $angle = [Math]::PI / 2 + ($rng.NextDouble() - 0.5) * 1.6   # mostly growing downward
    Draw-Dendrite $edge $rng ($rng.NextDouble() * 512) ($rng.NextDouble() * 10 - 4) $angle (10 + $rng.NextDouble() * 26) 3 (120 + $rng.Next(100)) $false
}
# A frozen rim hugging the edge itself.
for ($y = 0; $y -lt 14; $y++) {
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb([int](150 * (1 - $y / 14.0)), 255, 255, 255)), 1
    $edge.Graphics.DrawLine($pen, 0, $y, 512, $y); $pen.Dispose()
}
Draw-Sparkles $edge $rng 160 220
Save-Tga $edge (Join-Path $OutDir "frost_edge.tga") { param($row, $height) [Math]::Pow(1 - $row / $height, 1.4) }
$edge.Graphics.Dispose(); $edge.Bitmap.Dispose()
