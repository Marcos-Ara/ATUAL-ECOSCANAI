param(
    [switch]$BuildWeb,
    [switch]$BuildReleaseApk
)

# Compatibility entry point for older instructions. The 4.0.0 workflow
# always validates and builds both targets from the same source and config.
& (Join-Path $PSScriptRoot 'build_all.ps1')
if ($LASTEXITCODE -ne 0) {
    throw "A verificação/build terminou com código $LASTEXITCODE."
}
