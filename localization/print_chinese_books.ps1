param([string]$Root = (Split-Path -Parent $PSScriptRoot))
Add-Type -AssemblyName System.Drawing
$books = Get-Content -LiteralPath (Join-Path $Root 'localization/books.zh_CN.json') -Raw -Encoding utf8 | ConvertFrom-Json
$family = [System.Drawing.FontFamily]::new('Microsoft YaHei')
$out = Join-Path $Root 'assets/textures/archive_books/zh_CN'
New-Item -Path $out -ItemType Directory -Force | Out-Null
function Print-Page([string]$Path, [string]$Title, [string]$Rubric, [string]$Body, [string]$Note, [int]$Page) {
    $bitmap = [System.Drawing.Bitmap]::new(500, 656)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $ink = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#392a21'))
    $accent = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#8b4d3d'))
    $border = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#ac8960'), 2)
    $heading = [System.Drawing.Font]::new($family, 34, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $copy = [System.Drawing.Font]::new($family, 22, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $small = [System.Drawing.Font]::new($family, 18, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    if ($Page -eq 0) {
        $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml('#533b32'))
        $graphics.DrawRectangle($border, 22, 22, 456, 612)
        $graphics.DrawRectangle($border, 32, 32, 436, 592)
        $coverInk = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#e2c38c'))
        $format = [System.Drawing.StringFormat]::new()
        $format.Alignment = [System.Drawing.StringAlignment]::Center
        $graphics.DrawString($Title, $heading, $coverInk, [System.Drawing.RectangleF]::new(36, 254, 428, 75), $format)
        $graphics.DrawString($Rubric, $small, $coverInk, [System.Drawing.RectangleF]::new(36, 351, 428, 40), $format)
        $format.Dispose()
        $coverInk.Dispose()
    } else {
        $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml('#ecddba'))
        $graphics.DrawRectangle($border, 15, 15, 470, 626)
        $graphics.DrawString($Rubric, $small, $accent, 37, 37)
        $graphics.DrawString($Title, $heading, $ink, 36, 72)
        $graphics.DrawLine($border, 36, 120, 464, 120)
        $graphics.DrawString($Body, $copy, $ink, [System.Drawing.RectangleF]::new(36, 144, 428, 384))
        $graphics.DrawLine($border, 36, 542, 464, 542)
        $graphics.DrawString($Note, $copy, $accent, [System.Drawing.RectangleF]::new(36, 557, 428, 60))
        $graphics.DrawString(('{0:00}' -f $Page), $small, $accent, 240, 615)
    }
    $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Jpeg)
    foreach ($resource in @($small, $copy, $heading, $border, $accent, $ink, $graphics, $bitmap)) {
        $resource.Dispose()
    }
}
foreach ($collection in $books.PSObject.Properties) {
    $book = $collection.Value
    Print-Page (Join-Path $out ($collection.Name + '_cover.jpg')) $book.cover $book.edition '' '' 0
    for ($i = 0; $i -lt $book.pages.Count; $i++) {
        $page = $book.pages[$i]
        $filename = '{0}_{1:00}.jpg' -f $collection.Name,$i
        Print-Page (Join-Path $out $filename) $page[0] $page[1] $page[2] $page[3] ($i + 2)
    }
}
$family.Dispose()
