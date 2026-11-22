param(
    [Parameter(Mandatory = $true, Position = 0)][string[]]$Path,
    [Parameter(Mandatory = $true)][string]$Destination
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -Language CSharp -TypeDefinition @'
using System;

namespace PrepareImages
{
    public static class StrayPixels
    {
        public static int Clear(byte[] pixels, int width, int height, int minAlpha, int reach)
        {
            int cleared = 0;
            for (int y = 0; y < height; y++)
            {
                for (int x = 0; x < width; x++)
                {
                    int i = (y * width + x) * 4;
                    int alpha = pixels[i + 3];
                    if (alpha == 0 || alpha >= minAlpha || NearShape(pixels, width, height, x, y, minAlpha, reach))
                    {
                        continue;
                    }
                    pixels[i] = 0;
                    pixels[i + 1] = 0;
                    pixels[i + 2] = 0;
                    pixels[i + 3] = 0;
                    cleared++;
                }
            }
            return cleared;
        }

        static bool NearShape(byte[] pixels, int width, int height, int x, int y, int minAlpha, int reach)
        {
            for (int ny = Math.Max(0, y - reach); ny <= Math.Min(height - 1, y + reach); ny++)
            {
                for (int nx = Math.Max(0, x - reach); nx <= Math.Min(width - 1, x + reach); nx++)
                {
                    if (pixels[(ny * width + nx) * 4 + 3] >= minAlpha)
                    {
                        return true;
                    }
                }
            }
            return false;
        }
    }
}
'@

$minAlpha = 32
$edgeReach = 2
$maxSide = 7999
$maxBytes = 20MB
$format = [Drawing.Imaging.PixelFormat]::Format32bppArgb
$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)

$files = @(foreach ($item in $Path) {
        $resolved = Get-Item -LiteralPath $item
        if ($resolved.PSIsContainer) { Get-ChildItem -LiteralPath $resolved.FullName -Filter '*.png' -File } else { $resolved }
    })
if ($files.Count -eq 0) { throw "No PNG files found in $($Path -join ', ')" }
New-Item -ItemType Directory -Force -Path $target | Out-Null

foreach ($file in $files) {
    $source = [Drawing.Bitmap]::new($file.FullName)
    try {
        $scale = [Math]::Min(1.0, $maxSide / [Math]::Max($source.Width, $source.Height))
        $width = [Math]::Max(1, [int][Math]::Floor($source.Width * $scale))
        $height = [Math]::Max(1, [int][Math]::Floor($source.Height * $scale))
        $bounds = [Drawing.Rectangle]::new(0, 0, $width, $height)
        if ($scale -eq 1.0) {
            $image = $source.Clone($bounds, $format)
        } else {
            $image = [Drawing.Bitmap]::new($width, $height, $format)
            $graphics = [Drawing.Graphics]::FromImage($image)
            $attributes = [Drawing.Imaging.ImageAttributes]::new()
            try {
                $graphics.CompositingMode = 'SourceCopy'
                $graphics.InterpolationMode = 'HighQualityBicubic'
                $graphics.PixelOffsetMode = 'HighQuality'
                $attributes.SetWrapMode('TileFlipXY')
                $graphics.DrawImage($source, $bounds, 0, 0, $source.Width, $source.Height, 'Pixel', $attributes)
            } finally {
                $attributes.Dispose()
                $graphics.Dispose()
            }
        }
    } finally {
        $source.Dispose()
    }

    try {
        $data = $image.LockBits($bounds, 'ReadWrite', $format)
        $bytes = New-Object byte[] ($data.Stride * $height)
        [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
        $cleared = [PrepareImages.StrayPixels]::Clear($bytes, $width, $height, $minAlpha, $edgeReach)
        [Runtime.InteropServices.Marshal]::Copy($bytes, 0, $data.Scan0, $bytes.Length)
        $image.UnlockBits($data)
        $output = Join-Path $target "$($file.BaseName).png"
        $image.Save($output, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $image.Dispose()
    }
    if ((Get-Item -LiteralPath $output).Length -gt $maxBytes) { throw "$output is over 20 MB, which Open Cloud rejects" }
    Write-Host "${output}: ${width}x${height}, cleared $cleared stray pixels"
}
