$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$flutterRoot = $env:FLUTTER_ROOT
$flutter = $null

if (-not [string]::IsNullOrWhiteSpace($flutterRoot)) {
    $candidate = Join-Path $flutterRoot 'bin\flutter.bat'
    if (Test-Path -LiteralPath $candidate) {
        $flutter = $candidate
    }
}

if (-not $flutter) {
    $command = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $command) { $command = Get-Command flutter.bat -ErrorAction SilentlyContinue }
    if ($command) { $flutter = $command.Source }
}

if (-not $flutter) {
    throw 'Flutter não foi encontrado. Instale o SDK e defina FLUTTER_ROOT ou adicione flutter\bin ao Path.'
}

if ($flutter -match '[^\u0000-\u007F]') {
    throw "O Flutter está em um caminho com caracteres acentuados: $flutter`nMova o SDK para C:\src\flutter e use C:\src\flutter\bin no Path. Isso evita erros do Gradle e do compilador de shaders no Windows."
}

Push-Location $projectRoot
try {
    if (-not (Test-Path -LiteralPath 'config\mobile.json')) {
        throw 'Arquivo ausente: config\mobile.json'
    }

    function Invoke-Flutter([string[]]$FlutterArgs) {
        Write-Host "`n> flutter $($FlutterArgs -join ' ')" -ForegroundColor Cyan
        & $script:flutter @FlutterArgs
        if ($LASTEXITCODE -ne 0) {
            throw "O comando flutter $($FlutterArgs -join ' ') falhou com código $LASTEXITCODE."
        }
    }

    Invoke-Flutter @('pub', 'get')
    Invoke-Flutter @('analyze')
    Invoke-Flutter @('test')
    Invoke-Flutter @('build', 'web', '--release', '--no-web-resources-cdn', '--dart-define-from-file=config/mobile.json')
    Invoke-Flutter @('build', 'apk', '--release', '--dart-define-from-file=config/mobile.json')

    $webIndex = Join-Path $projectRoot 'build\web\index.html'
    $apk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-release.apk'
    foreach ($artifact in @($webIndex, $apk)) {
        if (-not (Test-Path -LiteralPath $artifact) -or (Get-Item -LiteralPath $artifact).Length -le 0) {
            throw "Artefato esperado não foi criado: $artifact"
        }
    }

    Write-Host "`nBuilds concluídos. Versão 4.0.0+54" -ForegroundColor Green
    Write-Host "Web: $webIndex"
    Write-Host "APK: $apk"
}
finally {
    Pop-Location
}
