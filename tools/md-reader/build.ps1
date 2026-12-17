param(
    [Parameter(Mandatory)][string]$ElectronDist,
    [Parameter(Mandatory)][string]$RcEdit
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\output\XplorMD'))
$app = Join-Path $root 'resources\app'
$exe = Join-Path $root 'XplorMD.exe'
$runtime = Join-Path $ElectronDist 'electron.exe'
if (!(Test-Path -LiteralPath $runtime) -or !(Test-Path -LiteralPath $RcEdit)) { throw 'Missing Electron or rcedit.' }
New-Item -ItemType Directory -Path $app -Force | Out-Null
Get-ChildItem -LiteralPath $ElectronDist -Exclude 'resources','electron.exe' | Where-Object Name -NotIn 'resources','electron.exe' | Copy-Item -Destination $root -Force -Recurse
Copy-Item -LiteralPath $runtime -Destination $exe -Force
Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'app') | Copy-Item -Destination $app -Force -Recurse

# Draw the same open-book mark used in the sidebar, at each Windows shell size.
Add-Type -AssemblyName System.Drawing
$icon = Join-Path $app 'book.ico'
$sizes = 16,24,32,48,64,128,256
$writer = [IO.BinaryWriter]::new([IO.File]::Create($icon))
try {
    $writer.Write([uint16]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]$sizes.Count)
    $offset = 6 + 16*$sizes.Count
    $images = @()
    foreach ($size in $sizes) {
        $img = [Drawing.Bitmap]::new($size,$size)
        $g = [Drawing.Graphics]::FromImage($img)
        $g.SmoothingMode = 'AntiAlias'
        $g.ScaleTransform($size/100.0,$size/100.0)
        $bg = [Drawing.Drawing2D.GraphicsPath]::new()
        $bg.AddArc(2,2,40,40,180,90)
        $bg.AddArc(58,2,40,40,270,90)
        $bg.AddArc(58,58,40,40,0,90)
        $bg.AddArc(2,58,40,40,90,90)
        $bg.CloseFigure()
        $brush = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#355dc6'))
        $g.FillPath($brush,$bg)
        $pen = [Drawing.Pen]::new([Drawing.Color]::White,5.5)
        $pen.LineJoin='Round'
        $book = [Drawing.Drawing2D.GraphicsPath]::new()
        $book.AddBezier(50,33,40,25,30,25,19,29)
        $book.AddLine(19,29,19,70)
        $book.AddBezier(19,70,31,66,40,66,50,74)
        $book.AddBezier(50,74,60,66,69,66,81,70)
        $book.AddLine(81,70,81,29)
        $book.AddBezier(81,29,70,25,60,25,50,33)
        $book.CloseFigure()
        $g.DrawPath($pen,$book)
        $g.DrawLine($pen,50,33,50,74)
        $stream = [IO.MemoryStream]::new()
        $img.Save($stream,[Drawing.Imaging.ImageFormat]::Png)
        $bytes = $stream.ToArray()
        $images += ,$bytes
        $writer.Write([byte]($size % 256))
        $writer.Write([byte]($size % 256))
        $writer.Write([uint16]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]32)
        $writer.Write([int]$bytes.Length)
        $writer.Write([int]$offset)
        $offset += $bytes.Length
        foreach ($item in $stream,$book,$pen,$brush,$bg,$g,$img) { $item.Dispose() }
    }
    foreach ($bytes in $images) { $writer.Write([byte[]]$bytes) }
} finally { $writer.Dispose() }
& $RcEdit $exe --set-icon $icon --set-version-string ProductName XplorMD --set-version-string FileDescription XplorMD --set-version-string InternalName XplorMD --set-version-string OriginalFilename XplorMD.exe --set-version-string CompanyName XplorMD --set-file-version 1.0.0 --set-product-version 1.0.0
if ($LASTEXITCODE) { throw 'rcedit failed' }
Write-Output $exe
