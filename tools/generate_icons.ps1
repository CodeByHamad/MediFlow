# Original MediFlow mark. Run from the repository root.
Add-Type -AssemblyName System.Drawing
function Write-MediFlowIcon {
    param([string]$Target, [int]$Size)
    $bitmap = [Drawing.Bitmap]::new($Size, $Size)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $white = [Drawing.SolidBrush]::new([Drawing.Color]::White)
    try {
        $graphics.Clear([Drawing.ColorTranslator]::FromHtml('#0F766E'))
        $graphics.FillRectangle($white, [single]($Size * .435), [single]($Size * .24), [single]($Size * .13), [single]($Size * .52))
        $graphics.FillRectangle($white, [single]($Size * .24), [single]($Size * .435), [single]($Size * .52), [single]($Size * .13))
        $bitmap.Save((Join-Path (Get-Location) $Target), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $white.Dispose(); $graphics.Dispose(); $bitmap.Dispose() }
}
Write-MediFlowIcon 'web/favicon.png' 32
foreach ($size in @(192,512)) {
    Write-MediFlowIcon "web/icons/Icon-$size.png" $size
    Write-MediFlowIcon "web/icons/Icon-maskable-$size.png" $size
}
$iconSet = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
$catalog = Get-Content -LiteralPath "$iconSet/Contents.json" -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($entry in $catalog.images) {
    if ($entry.filename) {
        $points = [double]($entry.size.Split('x')[0])
        $scale = [double]($entry.scale.TrimEnd('x'))
        Write-MediFlowIcon "$iconSet/$($entry.filename)" ([int]($points * $scale))
    }
}
