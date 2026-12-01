$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$flutterRoot = $env:FLUTTER_ROOT
$flutter = $null

if (-not [string]::IsNullOrWhiteSpace($flutterRoot)) {
    $candidate = Join-Path $flutterRoot 'bin\flutter.bat'
    if (Test-Path -LiteralPath $candidate) { $flutter = $candidate }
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
    throw "O Flutter está em um caminho com caracteres acentuados: $flutter`nMova o SDK para C:\src\flutter e use C:\src\flutter\bin no Path."
}

Push-Location $projectRoot
try {
    & $flutter pub get
    if ($LASTEXITCODE -ne 0) {
        throw "flutter pub get terminou com código $LASTEXITCODE."
    }
    Write-Host 'O servidor ficará ativo nesta janela. Não feche o terminal durante o login; o retorno OAuth usa http://localhost:3000.' -ForegroundColor Yellow
    & $flutter run -d chrome --web-hostname localhost --web-port 3000 --dart-define-from-file=config/mobile.json
    if ($LASTEXITCODE -ne 0) {
        throw "O servidor Web terminou com código $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}
