#requires -Version 5.1
<#
.SYNOPSIS
  assets/characters にある複数の4x4スプライトシートを一括分割します。
.DESCRIPTION
  ファイル名が「3桁の番号_英小文字名.png」または同名形式のWebPに一致する直下の画像を処理します。
  *_source.png と *_sheet_4x4.png は生成物・保存用素材として除外します（WebPも同様）。
  各画像の分割処理・透過検証は Split-KotohoguSprites.ps1 に委譲します。
  既存の出力は -Name と -Rebuild を明示した場合のみ更新し、エラー時は停止します。
.EXAMPLE
  .\Split-KotohoguSpritesBatch.ps1 -SkipExisting
.EXAMPLE
  .\Split-KotohoguSpritesBatch.ps1 -SkipExisting -WhatIf
.EXAMPLE
  .\Split-KotohoguSpritesBatch.ps1 -InputDirectory 'C:\sprites' -OutputRoot 'C:\output'
.EXAMPLE
  .\Split-KotohoguSpritesBatch.ps1 -Name 051_dog_aunt -Rebuild
.NOTES
  -Name は対象シートを限定します。-Rebuild は生成・検証後に既存フォルダを一時領域へバックアップし、生成ファイルのみ更新します。
  ImageMagick 7 の magick コマンドが必要です。
  -SkipExisting は完成済みの出力フォルダがある場合にスキップします。
  ファイル一覧を検証し、欠損・空ファイル・未知の画像がある場合は停止します。
  既存出力の sleep_front_01.webp は任意の追加素材として許容します。
  -Align と -AlphaNoisePercent は分割スクリプトへ渡します。Keep（既定）/ Center / BottomCenter。
  -SkipExisting は既存画像の位置を変更しません。
  -IncludeSleep は新規分割の全シートに右下の居眠りポーズを要求し、既存出力にも居眠り画像を要求します。
  新規分割で居眠りポーズの有無が混在する場合は個別分割してください。
  ZIPファイルは生成しません。既存のZIPは変更しません。
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [string] $InputDirectory = $PSScriptRoot,

    [Parameter()]
    [string] $OutputRoot = $PSScriptRoot,

    [Parameter()]
    [switch] $SkipExisting,
    [Parameter()]
    [ValidatePattern('^[0-9]{3}_[a-z][a-z0-9_]*$')]
    [string] $Name,
    [Parameter()]
    [switch] $Rebuild,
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

if ($Rebuild -and (-not $Name -or $SkipExisting)) {
    throw "-Rebuild には -Name が必要です。-SkipExisting とは併用できません。"
}

$splitter = Join-Path $PSScriptRoot 'Split-KotohoguSprites.ps1'
if (-not (Test-Path -LiteralPath $splitter -PathType Leaf)) {
    throw "分割スクリプトがありません: $splitter"
}

$inputItem = Get-Item -LiteralPath $InputDirectory -ErrorAction Stop
if (-not $inputItem.PSIsContainer) {
    throw "入力先はフォルダで指定してください: $InputDirectory"
}
$outputItem = Get-Item -LiteralPath $OutputRoot -ErrorAction Stop
if (-not $outputItem.PSIsContainer) {
    throw "出力先はフォルダで指定してください: $OutputRoot"
}

$inputs = @(
    Get-ChildItem -LiteralPath $inputItem.FullName -File -ErrorAction Stop |
        Where-Object {
            (-not $Name -or $_.BaseName -ceq $Name) -and
            $_.Extension -in @('.png', '.webp') -and
            $_.BaseName -cmatch '^[0-9]{3}_[a-z][a-z0-9_]*$' -and
            $_.BaseName -cnotmatch '(_source|_sheet_4x4(_v[0-9]+)?)$'
        } |
        Sort-Object Name
)
if ($inputs.Count -eq 0) {
    throw "対象のPNG/WebPがありません。必要な名前形式: 014_construction_worker.png (入力先: $($inputItem.FullName))"
}

# -SkipExisting でスキップする前に、元スクリプトが生成する成果物がそろっているか検証する。
# 既存フォルダが不完全な場合は暗黙にやり直したり無視したりせず停止する。
function Assert-CompleteSpriteOutput {
    param(
        [Parameter(Mandatory = $true)][string] $Directory,
        [Parameter(Mandatory = $true)][string] $Name
    )

    if (-not (Test-Path -LiteralPath $Directory -PathType Container)) {
        throw "既存の出力先がフォルダではありません: $Directory"
    }

    $required = @(
        'README.txt',
        'idle_front_01.webp',
        'clap_front_01.webp',
        'clap_front_02.webp',
        "${Name}_sheet_4x4.webp",
        'preview_walk_front.gif',
        'preview_walk_back.gif',
        'preview_walk_right.gif',
        'preview_clap.gif'
    )
    # 既存出力は居眠りポーズの有無が混在する。存在する場合も必須ファイルと同様に検証する。
    $sleepPath = Join-Path $Directory 'sleep_front_01.webp'
    if ($IncludeSleep -or (Test-Path -LiteralPath $sleepPath)) {
        $required += 'sleep_front_01.webp'
    }
    foreach ($direction in @('front', 'back', 'right', 'left')) {
        for ($frame = 1; $frame -le 4; $frame++) {
            $required += ("walk_${direction}_{0:D2}.webp" -f $frame)
        }
    }

    foreach ($fileName in $required) {
        $filePath = Join-Path $Directory $fileName
        if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
            throw "既存の出力フォルダに必要なファイルがありません: $filePath"
        }
        $file = Get-Item -LiteralPath $filePath -ErrorAction Stop
        if ($file.Length -eq 0) {
            throw "既存の出力ファイルが空です: $filePath"
        }
    }
    $actualImages = @(Get-ChildItem -LiteralPath $Directory -File -ErrorAction Stop |
        Where-Object { $_.Extension -in @('.png', '.webp') })
    $expectedWebps = @($required | Where-Object { $_ -like '*.webp' })
    $unexpectedWebps = @($actualImages | Where-Object { $_.Name -notin $expectedWebps } | ForEach-Object { $_.Name })
    if ($unexpectedWebps.Count -gt 0 -or $actualImages.Count -ne $expectedWebps.Count) {
        throw "既存の出力画像が想定外です: $Directory (expected=$($expectedWebps.Count), actual=$($actualImages.Count), unexpected=$($unexpectedWebps -join ', '))"
    }
}

# 全入力について出力先の衝突を先に調べてから処理を開始する。
$destinations = @{}
foreach ($inputImage in $inputs) {
    $name = $inputImage.BaseName
    if ($destinations.ContainsKey($name)) {
        throw "出力名が重複しています: $($destinations[$name]) / $($inputImage.FullName)"
    }
    $destinations[$name] = $inputImage.FullName
}
$pending = @()
$skipped = 0
foreach ($inputImage in $inputs) {
    $name = $inputImage.BaseName
    $outDir = Join-Path $outputItem.FullName $name
    if (Test-Path -LiteralPath $outDir) {
        if ($Rebuild) {
            if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
                throw "再生成対象がフォルダではありません: $outDir"
            }
            if ((Test-Path -LiteralPath (Join-Path $outDir 'sleep_front_01.webp')) -and -not $IncludeSleep) {
                throw "既存の居眠り素材を失わないよう -IncludeSleep を明示してください: $outDir"
            }
            $pending += $inputImage
            continue
        }
        if ($SkipExisting) {
            Assert-CompleteSpriteOutput -Directory $outDir -Name $name
            Write-Host "スキップ（出力済み）: $name"
            $skipped++
            continue
        }

        throw "出力先が既に存在します: $outDir。-SkipExisting は完成済みフォルダのみスキップできます。"
    }
    $pending += $inputImage
}

if ($pending.Count -gt 0) {
    Get-Command 'magick' -ErrorAction Stop | Out-Null
}

$completed = 0
foreach ($inputImage in $pending) {
    $name = $inputImage.BaseName
    if ($PSCmdlet.ShouldProcess($inputImage.FullName, "分割・GIF生成 ($name)")) {
        Write-Host "処理中: $($inputImage.Name)"
        $outDir = Join-Path $outputItem.FullName $name
        if ($Rebuild -and (Test-Path -LiteralPath $outDir)) {
            # Generate and validate before moving any existing files.
            $stage = Join-Path $outputItem.FullName ('.sprite-stage-' + [guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
            & $splitter -InputImage $inputImage.FullName -Name $name -OutputRoot $stage -Align $Align -AlphaNoisePercent $AlphaNoisePercent -IncludeSleep:$IncludeSleep
            $generated = Join-Path $stage $name
            Assert-CompleteSpriteOutput -Directory $generated -Name $name
            # Keep backups outside the repository's character asset tree.
            $backupRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('kotohogu-sprite-backup-' + [guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $backupRoot -ErrorAction Stop | Out-Null
            $backup = Join-Path $backupRoot $name
            Copy-Item -LiteralPath $outDir -Destination $backup -Recurse -ErrorAction Stop
            Write-Host "バックアップ: $backup"
            # Replace generated files only; preserve unrelated custom assets.
            foreach ($file in (Get-ChildItem -LiteralPath $generated -File -ErrorAction Stop)) {
                Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $outDir $file.Name) -Force -ErrorAction Stop
            }
            Remove-Item -LiteralPath $stage -Recurse -ErrorAction Stop
        } else {
            & $splitter -InputImage $inputImage.FullName -Name $name -OutputRoot $outputItem.FullName -Align $Align -AlphaNoisePercent $AlphaNoisePercent -IncludeSleep:$IncludeSleep
        }
        $completed++
    }
}
Write-Host "一括処理終了: 対象=$($inputs.Count)、完了=$completed、スキップ=$skipped"
