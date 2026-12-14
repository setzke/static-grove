$ApiUrl = "https://git.sleeping.town/api/v1/repos/exa/unsup/releases/latest"

try {
    $Release = Invoke-RestMethod -Uri $ApiUrl
} catch {
    Write-Host "Failed to reach Forgejo API to fetch unsup: $_" -ForegroundColor Red
    exit 1
}

$JarAsset = $Release.assets | Where-Object { $_.name -like "unsup-*.jar" } | Select-Object -First 1

if ($JarAsset) {
    $TempJar = Join-Path $env:TEMP "unsup.jar"
    Invoke-WebRequest -Uri $JarAsset.browser_download_url -OutFile $TempJar

    $JarTargets = @(
        "main\CurseForge\overrides\unsup.jar",
        "dev\CurseForge\overrides\unsup.jar",
        "main\Prism\.minecraft\unsup.jar",
        "dev\Prism\.minecraft\unsup.jar",
        "main\Server\unsup.jar",
        "dev\Server\unsup.jar"
    )

    foreach ($Target in $JarTargets) {
        $FullPath = Join-Path $PSScriptRoot $Target
        if (Test-Path (Split-Path $FullPath)) {
            Copy-Item $TempJar -Destination $FullPath -Force
            Write-Host "Updated: $Target ($($Release.tag_name))" -ForegroundColor Green
        }
    }
    Remove-Item $TempJar -Force
} else {
    Write-Host "Could not find unsup-*.jar in the latest release assets." -ForegroundColor Yellow
}
