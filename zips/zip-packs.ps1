# Safeguard: auto-download unsup.jar if missing from ANY staging folder
$ExpectedUnsup = @(
    "main\CurseForge\overrides\unsup.jar",
    "dev\CurseForge\overrides\unsup.jar",
    "main\Prism\.minecraft\unsup.jar",
    "dev\Prism\.minecraft\unsup.jar",
    "main\Server\unsup.jar",
    "dev\Server\unsup.jar"
)

if ($ExpectedUnsup | Where-Object { -not (Test-Path (Join-Path $PSScriptRoot $_)) }) {
    & (Join-Path $PSScriptRoot "update-unsup.ps1")
}

# Safeguard: auto-download the Forge or Fabric server jar & generate user_jvm_args.txt based on pack.toml
& (Join-Path $PSScriptRoot "update-loader.ps1")

$RepoName = Split-Path -Leaf (Split-Path -Parent $PSScriptRoot)
$Targets = @("main", "dev")
$Platforms = @("CurseForge", "Prism", "Server")

foreach ($Target in $Targets) {
    # Omit "-main" on stable releases for cleaner player filenames; keep "-dev" on test builds
    $Prefix = if ($Target -eq "main") { $RepoName } else { "$RepoName-$Target" }

    foreach ($Platform in $Platforms) {
        $SourceFolder = Join-Path $PSScriptRoot "$Target\$Platform"
        $OutputZip = Join-Path $PSScriptRoot "$Target\$Prefix-$Platform.zip"

        if (Test-Path $SourceFolder) {
            if (Test-Path $OutputZip) {
                Remove-Item $OutputZip -Force
            }

            Compress-Archive -Path "$SourceFolder\*" -DestinationPath $OutputZip -CompressionLevel Optimal
            Write-Host "Built: $Target\$Prefix-$Platform.zip" -ForegroundColor Green
        }
    }
}
