#requires -Version 5.1
<#
.SYNOPSIS
  コトホグの4x4スプライトシート(PNG/WebP)を可逆圧縮WebP/GIFに変換します。
.EXAMPLE
  .\Split-KotohoguSprites.ps1 -InputPng 'C:\Users\mail\Downloads\cat.png' -Name '004_neko'
.EXAMPLE
  .\Split-KotohoguSprites.ps1 -InputImage '.\006_kuma_sitting_sheet_4x4.webp' -Name '006_kuma_sitting' -Align BottomCenter
.NOTES
  -Align Keep（既定）: 元のコマ位置を維持。
  -Align Center: 最大の前景連結成分（本体）を中央に配置。
  -Align BottomCenter: 本体を左右中央、最下端をy=264に統一。
  位置計測はアルファ5%超の8近傍連結成分。エフェクトも一緒に移動します。
  -AlphaNoisePercent 2: 不透明度2%以下を完全透過にする（既定0、最大4）。
  コマ別の拡大縮小は行いません。
  ImageMagick 7 の magick コマンドが必要です。
  レイアウト: 1行目=前歩行×4、2行目=後歩行×4、3行目=右歩行×4、
  4行目=待機×1・拍手×2・空欄×1（-IncludeSleep 指定時は右下を居眠りとして保存）。
  指定された微小アルファの除去以外のノイズ修復・はみ出し修復はしません。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [Alias('InputImage')]
    [string] $InputPng,
    [Parameter()]
    [string] $Name,
    [Parameter()]
    [string] $OutputRoot,
    [Parameter()]
    [ValidateSet('Keep', 'Center', 'BottomCenter')]
    [string] $Align = 'Keep',
    [Parameter()]
    [ValidateRange(0, 4)]
    [int] $AlphaNoisePercent = 0,
    [Parameter()]
    [switch] $IncludeSleep
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-Magick {
    param([Parameter(Mandatory = $true)][string[]] $Arguments)
    & $script:MagickExe @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "ImageMagick failed (exit=$LASTEXITCODE): magick $($Arguments -join ' ')"
    }
}

# Measure all nonzero-alpha pixels, with a fixed black border for trim.
function Get-AlphaBounds {
    param([Parameter(Mandatory = $true)][string] $Path)
    $raw = @(Invoke-Magick -Arguments @(
        $Path, '-alpha', 'extract', '-threshold', '0',
        '-bordercolor', 'black', '-border', '1', '-format', '%@', 'info:'
    ))
    $value = ($raw -join '').Trim()
    $match = [regex]::Match($value, '^(\d+)x(\d+)\+(\d+)\+(\d+)$')
    if (-not $match.Success) {
        throw "アルファ境界取得失敗: $Path (actual=$value)"
    }
    $w = [int]$match.Groups[1].Value
    $h = [int]$match.Groups[2].Value
    $x = [int]$match.Groups[3].Value - 1
    $y = [int]$match.Groups[4].Value - 1
    if ($w -le 0 -or $h -le 0 -or $x -lt 0 -or $y -lt 0 -or
        $x + $w -gt 288 -or $y + $h -gt 288) {
        throw "空または不正なコマ: $Path (bounds=$value)"
    }
    return @{ X = $x; Y = $y; W = $w; H = $h }
}

# A binary alpha mask is used only to locate the largest foreground component.
# Black components (including enclosed holes) are never anchor candidates.
function Get-AnchorBounds {
    param([Parameter(Mandatory = $true)][string] $Path)
    $lines = @(Invoke-Magick -Arguments @(
        $Path, '-alpha', 'extract', '-threshold', '5%', '-alpha', 'off',
        '-colorspace', 'gray', '-type', 'bilevel',
        '-define', 'connected-components:verbose=true',
        '-connected-components', '8', 'null:'
    ))
    $best = $null
    $tied = $false
    $pattern = '^\s*\d+:\s+(\d+)x(\d+)\+(\d+)\+(\d+)\s+\S+\s+(\d+)\s+(gray\((?:0|255|0%|100%)\))\s*$'
    foreach ($line in $lines) {
        if ($line -match '^\s*(?:Objects \(id: bounding-box centroid area mean-color\):)?\s*$') { continue }
        $m = [regex]::Match($line, $pattern)
        if (-not $m.Success) {
            throw "連結成分の出力形式が不正です: $Path (line=$line)"
        }
        if ($m.Groups[6].Value -in @('gray(0)', 'gray(0%)')) { continue }
        $candidate = @{
            W = [int]$m.Groups[1].Value
            H = [int]$m.Groups[2].Value
            X = [int]$m.Groups[3].Value
            Y = [int]$m.Groups[4].Value
            Area = [int]$m.Groups[5].Value
        }
        if ($null -eq $best -or $candidate.Area -gt $best.Area) {
            $best = $candidate
            $tied = $false
        } elseif ($candidate.Area -eq $best.Area) {
            $tied = $true
        }
    }
    if ($null -eq $best -or $tied) {
        throw "本体を一意に特定できません: $Path (components=$($lines -join '; '))"
    }
    if ($best.W -le 0 -or $best.H -le 0 -or $best.X -le 0 -or $best.Y -le 0 -or
        $best.X + $best.W -ge 288 -or $best.Y + $best.H -ge 288) {
        throw "本体の境界が不正またはマスの端に接しています: $Path (x=$($best.X), y=$($best.Y), w=$($best.W), h=$($best.H))"
    }
    return $best
}

function Align-SpriteFrame {
    param([Parameter(Mandatory = $true)][string] $Path,
          [Parameter(Mandatory = $true)][string] $Mode)
    $all = Get-AlphaBounds -Path $Path
    if ($all.X -eq 0 -or $all.Y -eq 0 -or
        $all.X + $all.W -eq 288 -or $all.Y + $all.H -eq 288) {
        throw "コマの輪郭が境界に接しています: $Path (x=$($all.X), y=$($all.Y), w=$($all.W), h=$($all.H))"
    }
    $b = Get-AnchorBounds -Path $Path
    $left = [int][math]::Floor((288 - $b.W) / 2)
    $top = if ($Mode -eq 'BottomCenter') {
        264 - $b.H
    } else {
        [int][math]::Floor((288 - $b.H) / 2)
    }
    $dx = $left - $b.X
    $dy = $top - $b.Y
    # Check ALL visible pixels before translating; never clip an effect.
    if ($all.X + $dx -lt 0 -or $all.Y + $dy -lt 0 -or
        $all.X + $dx + $all.W -gt 288 -or $all.Y + $dy + $all.H -gt 288) {
        throw "位置調整後に本体またはエフェクトがマスからはみ出します: $Path (mode=$Mode, dx=$dx, dy=$dy, bounds=$($all.X),$($all.Y),$($all.W),$($all.H))"
    }
    $offsetX = -$dx
    $offsetY = -$dy
    $gx = if ($offsetX -ge 0) { "+$offsetX" } else { "$offsetX" }
    $gy = if ($offsetY -ge 0) { "+$offsetY" } else { "$offsetY" }
    $extent = "288x288$gx$gy"
    $temp = Join-Path ([System.IO.Path]::GetDirectoryName($Path)) ('__align_' + [System.IO.Path]::GetFileName($Path))
    if (Test-Path -LiteralPath $temp) {
        throw "位置調整の一時ファイルが既にあります: $temp"
    }
    try {
        Invoke-Magick -Arguments @(
            $Path, '+repage', '-background', 'none', '-gravity', 'northwest',
            '-extent', $extent, $temp
        )
        $actual = Get-AnchorBounds -Path $temp
        $actualAll = Get-AlphaBounds -Path $temp
        if ($actual.X -ne $left -or $actual.Y -ne $top -or
            $actual.W -ne $b.W -or $actual.H -ne $b.H -or $actual.Area -ne $b.Area -or
            $actualAll.X -ne ($all.X + $dx) -or $actualAll.Y -ne ($all.Y + $dy) -or
            $actualAll.W -ne $all.W -or $actualAll.H -ne $all.H) {
            throw "位置調整の検証に失敗: $Path (mode=$Mode, dx=$dx, dy=$dy, expected=$left,$top,$($b.W),$($b.H), actual=$($actual.X),$($actual.Y),$($actual.W),$($actual.H))"
        }
        Move-Item -LiteralPath $temp -Destination $Path -Force -ErrorAction Stop
    } finally {
        if (Test-Path -LiteralPath $temp) {
            Remove-Item -LiteralPath $temp -ErrorAction Stop
        }
    }
}

# 依存コマンド・入力を事前検証
$magickCommand = Get-Command 'magick' -ErrorAction Stop
$script:MagickExe = $magickCommand.Source
$inputFile = Get-Item -LiteralPath $InputPng -ErrorAction Stop
if ($inputFile.PSIsContainer -or $inputFile.Extension -notin @('.png', '.webp')) {
    throw "入力はPNGまたはWebPファイルで指定してください: $InputPng"
}
$source = $inputFile.FullName

if ([string]::IsNullOrWhiteSpace($Name)) { $Name = $inputFile.BaseName }
if ($Name -match '[\\/:*?"<>|]' -or $Name -eq '.' -or $Name -eq '..') {
    throw "出力名に使用できない文字が含まれています: $Name"
}
if ([string]::IsNullOrWhiteSpace($OutputRoot)) { $OutputRoot = $inputFile.DirectoryName }
$outputItem = Get-Item -LiteralPath $OutputRoot -ErrorAction Stop
if (-not $outputItem.PSIsContainer -or $outputItem.PSProvider.Name -ne 'FileSystem') {
    throw "出力先はファイルシステムのフォルダで指定してください: $OutputRoot"
}
$outputBase = $outputItem.FullName
if (-not (Test-Path -LiteralPath $outputBase -PathType Container)) {
    throw "出力先フォルダがありません: $outputBase"
}
$outDir = Join-Path $outputBase "${Name}"
if (Test-Path -LiteralPath $outDir) {
    throw "同名の出力フォルダが既にあります。上書きせず停止します: $outDir"
}

# アルファチャンネルとサイズを確認（1254pxなど4で割れない寸法も対応）
$meta = & $script:MagickExe identify -format '%m|%w|%h|%[channels]|%[opaque]' $source
if ($LASTEXITCODE -ne 0) { throw "ImageMagick identify failed (exit=$LASTEXITCODE): $source" }
$parts = ($meta -join '').Trim() -split '\|'
$expectedFormat = if ($inputFile.Extension -ieq '.webp') { 'WEBP' } else { 'PNG' }
if ($parts.Count -ne 5 -or $parts[0] -cne $expectedFormat) {
    throw "画像形式またはメタデータが不正です (expected=$expectedFormat): $meta"
}
$width = [int]::Parse($parts[1], [System.Globalization.CultureInfo]::InvariantCulture)
$height = [int]::Parse($parts[2], [System.Globalization.CultureInfo]::InvariantCulture)
if ($width -ne $height -or $width -lt 400) {
    throw "4x4の正方形スプライトシートを指定してください。実際: ${width}x${height}"
}
if ($parts[3] -notmatch 'a' -or $parts[4] -ne 'False') {
    throw "透過画像ではありません (channels=$($parts[3]), opaque=$($parts[4]))。背景を透過させてから実行してください。"
}

New-Item -ItemType Directory -Path $outDir -ErrorAction Stop | Out-Null

# 行優先（左から右、上から下）の名前付け
$names = @(
    'walk_front_01', 'walk_front_02', 'walk_front_03', 'walk_front_04',
    'walk_back_01', 'walk_back_02', 'walk_back_03', 'walk_back_04',
    'walk_right_01', 'walk_right_02', 'walk_right_03', 'walk_right_04',
    'idle_front_01', 'clap_front_01', 'clap_front_02'
)

if ($IncludeSleep) { $names += 'sleep_front_01' }

# 端数を含む4x4をピクセル境界で16分割。隙間・重複を作らない。
for ($index = 0; $index -lt $names.Count; $index++) {
    $row = [int][math]::Floor($index / 4)
    $col = $index % 4
    $x1 = [int][math]::Floor($width * $col / 4)
    $x2 = [int][math]::Floor($width * ($col + 1) / 4)
    $y1 = [int][math]::Floor($height * $row / 4)
    $y2 = [int][math]::Floor($height * ($row + 1) / 4)
    $tileW = $x2 - $x1
    $tileH = $y2 - $y1
    $geometry = "${tileW}x${tileH}+${x1}+${y1}"
    $path = Join-Path $outDir ($names[$index] + '.png')

    $argsForTile = @(
        $source, '-crop', $geometry, '+repage',
        '-resize', '288x288', '-background', 'none',
        '-gravity', 'center', '-extent', '288x288'
    )
    if ($AlphaNoisePercent -gt 0) {
        $argsForTile += @('-channel', 'A', '-fx', "u <= $AlphaNoisePercent/100 ? 0 : u", '+channel')
    }
    Invoke-Magick -Arguments ($argsForTile + @($path))
    if ($IncludeSleep -and $index -eq 15) {
        $null = Get-AnchorBounds -Path $path
    }
    if ($Align -ne 'Keep') {
        Align-SpriteFrame -Path $path -Mode $Align
    }
}

# 左向きは右向きから左右反転
for ($i = 1; $i -le 4; $i++) {
    $number = '{0:D2}' -f $i
    $right = Join-Path $outDir "walk_right_${number}.png"
    $left  = Join-Path $outDir "walk_left_${number}.png"
    Invoke-Magick -Arguments @($right, '-flop', $left)
}

 # PNGを4x4に再配置。居眠りを指定しない場合だけ最後を透明セルにする。
$blank = Join-Path $outDir '__blank_for_sheet.png'
$sheetInputs = @()
foreach ($n in $names) { $sheetInputs += (Join-Path $outDir ($n + '.png')) }
if (-not $IncludeSleep) {
    Invoke-Magick -Arguments @('-size', '288x288', 'xc:none', $blank)
    $sheetInputs += $blank
}
$sheet = Join-Path $outDir "${Name}_sheet_4x4.png"
Invoke-Magick -Arguments (@('montage') + $sheetInputs + @(
    '-tile', '4x4', '-geometry', '288x288+0+0', '-background', 'none', $sheet
))
if (-not $IncludeSleep) { Remove-Item -LiteralPath $blank -ErrorAction Stop }

# GIF（歩行=0.18秒/コマ、拍手=0.25秒/コマ）
$animations = @(
    @{ Prefix = 'walk_front'; Count = 4; Delay = '18' },
    @{ Prefix = 'walk_back';  Count = 4; Delay = '18' },
    @{ Prefix = 'walk_right'; Count = 4; Delay = '18' },
    @{ Prefix = 'clap_front'; Count = 2; Delay = '25' }
)
foreach ($animation in $animations) {
    $framePaths = @()
    for ($i = 1; $i -le $animation.Count; $i++) {
        $number = '{0:D2}' -f $i
        $framePaths += (Join-Path $outDir "$($animation.Prefix)_${number}.png")
    }
    $gifBase = if ($animation.Prefix -eq 'clap_front') { 'preview_clap.gif' } else { "preview_$($animation.Prefix).gif" }
    $gif = Join-Path $outDir $gifBase
    Invoke-Magick -Arguments (@('-delay', $animation.Delay, '-dispose', 'background') + $framePaths + @('-loop', '0', $gif))
}

@"
Kotohogu sprite package: $Name
Source: $($inputFile.Name)
Source size: ${width}x${height}
Output lossless WebP: 288x288 pixels, transparent
Alignment: $Align (Keep = original; Center = largest foreground component center; BottomCenter = component bottom boundary at y=264)
Alpha noise removal: $AlphaNoisePercent percent (0 = disabled)
Anchor mask: alpha > 5%, 8-connected, largest foreground component

walk_front_01..04: front walk
walk_back_01..04: back walk
walk_right_01..04: right walk
walk_left_01..04: horizontal flips of right walk
idle_front_01: idle
clap_front_01..02: clap
sleep_front_01: optional sleep pose (IncludeSleep=$IncludeSleep)
${Name}_sheet_4x4.webp: 4x4 sprite sheet
preview_*.gif: animation previews

IMPORTANT:
Equal-grid crop/resizing with optional translation and explicitly requested low-alpha cleanup.
Detached effects move with the character. This script does not reconstruct overlapping cells.
Inspect the preview before adding assets to the app.
"@ | Set-Content -LiteralPath (Join-Path $outDir 'README.txt') -Encoding UTF8

# 位置調整とプレビュー生成後に一度だけ可逆圧縮し、透過部分を含むRGBAを照合する。
$frames = @(Get-ChildItem -LiteralPath $outDir -Filter '*.png' -File -ErrorAction Stop)
$expectedCount = if ($IncludeSleep) { 21 } else { 20 }
if ($frames.Count -ne $expectedCount) {
    throw "画像数が想定外です: expected=$expectedCount, actual=$($frames.Count), output=$outDir"
}
foreach ($frame in $frames) {
    $target = [IO.Path]::ChangeExtension($frame.FullName, '.webp')
    if (Test-Path -LiteralPath $target) { throw "出力先が既にあります: $target" }
}
function Get-RgbaSignature {
    param([string] $Path)
    $result = Invoke-Magick -Arguments @($Path, '-alpha', 'on', '-depth', '8', '-format', '%m|%wx%h|%#', 'info:')
    return ($result -join '').Split('|')
}
foreach ($frame in $frames) {
    $target = [IO.Path]::ChangeExtension($frame.FullName, '.webp')
    $size = if ($frame.FullName -eq $sheet) { '1152x1152' } else { '288x288' }
    $before = @(Get-RgbaSignature $frame.FullName)
    if ($before.Count -ne 3 -or $before[0] -ne 'PNG' -or $before[1] -ne $size -or !$before[2]) {
        throw "変換元の検証失敗: $($frame.FullName) (expected=$size, actual=$before)"
    }
    Invoke-Magick -Arguments @($frame.FullName, '-strip', '-define', 'webp:lossless=true',
        '-define', 'webp:exact=true', $target)
    $bytes = [IO.File]::ReadAllBytes($target)
    if ($bytes.Length -lt 26 -or [Text.Encoding]::ASCII.GetString($bytes, 8, 8) -cne 'WEBPVP8L') {
        throw "可逆圧縮WebPの検証失敗: $target (bytes=$($bytes.Length))"
    }
    $after = @(Get-RgbaSignature $target)
    if ($after.Count -ne 3 -or $after[0] -ne 'WEBP' -or $after[1] -ne $size -or $after[2] -ne $before[2]) {
        throw "寸法・RGBAの検証失敗: $target (expected=$before, actual=$after)"
    }
}
$webps = @(Get-ChildItem -LiteralPath $outDir -Filter '*.webp' -File -ErrorAction Stop)
if ($webps.Count -ne $expectedCount) {
    throw "WebP数が想定外です: expected=$expectedCount, actual=$($webps.Count), output=$outDir"
}
foreach ($frame in $frames) {
    Remove-Item -LiteralPath $frame.FullName -ErrorAction Stop
}

Write-Host "完了（可逆圧縮WebP/GIF）: $outDir"
Write-Host "注意: はみ出しや本体とつながったエフェクトは自動修復しません。プレビューを確認してください。"
