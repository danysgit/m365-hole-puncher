<#
.SYNOPSIS
    Builds installer\HolePuncher.ico (16/24/32/48/64/128/256 px, PNG-compressed) from images\logo\app-icon-512.png.
    The source logo is not square, so it is centred on a transparent square canvas first.
#>
[CmdletBinding()]
param(
    [string]$Source,
    [string]$Destination
)
$ErrorActionPreference = 'Stop'
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Source) { $Source = Join-Path (Split-Path $here -Parent) 'images\logo\app-icon-512.png' }
if (-not $Destination) { $Destination = Join-Path $here 'HolePuncher.ico' }
Add-Type -AssemblyName System.Drawing

$src = [System.Drawing.Image]::FromFile($Source)
$side = [Math]::Max($src.Width, $src.Height)
$sizes = 16, 24, 32, 48, 64, 128, 256
$pngs = foreach ($s in $sizes) {
    $bmp = New-Object System.Drawing.Bitmap $s, $s, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'
    $scale = $s / $side
    $w = $src.Width * $scale; $h = $src.Height * $scale
    $g.DrawImage($src, ($s - $w) / 2, ($s - $h) / 2, $w, $h)
    $g.Dispose()
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    , @{ Size = $s; Bytes = $ms.ToArray() }
}
$src.Dispose()

$out = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter $out
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$pngs.Count)
$offset = 6 + 16 * $pngs.Count
foreach ($p in $pngs) {
    $dim = if ($p.Size -ge 256) { 0 } else { $p.Size }
    $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32)
    $bw.Write([uint32]$p.Bytes.Length); $bw.Write([uint32]$offset)
    $offset += $p.Bytes.Length
}
foreach ($p in $pngs) { $bw.Write($p.Bytes) }
$bw.Flush()
[System.IO.File]::WriteAllBytes($Destination, $out.ToArray())
"Wrote $Destination ($([math]::Round((Get-Item $Destination).Length / 1KB, 1)) KB)"

