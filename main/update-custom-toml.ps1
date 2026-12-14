# Detect whether this script is running inside "main" or "dev", and grab the parent repo name
$CurrentFolder = Split-Path -Leaf $PSScriptRoot
$RepoName = Split-Path -Leaf (Split-Path -Parent $PSScriptRoot)

# Find all .pw.toml metafiles anywhere inside this pack folder
$PwTomlFiles = Get-ChildItem -Path $PSScriptRoot -Recurse -Filter "*.pw.toml"

foreach ($PwToml in $PwTomlFiles) {
    $Content = Get-Content $PwToml.FullName -Raw

    # Only touch metafiles hosted on your GitHub Pages / GitHub Raw repo (skip CurseForge/Modrinth mods)
    if ($Content -match 'url\s*=\s*"https?://(?:setzke\.github\.io|raw\.githubusercontent\.com/setzke)/') {
        # Ensure the URL points to the current repo and /main/ or /dev/ subfolder
        $Updated = $Content -replace '(url\s*=\s*"https?://(?:setzke\.github\.io|raw\.githubusercontent\.com/setzke)/)[^/]+(?:/(?:main|dev))?/', "`$1$RepoName/$CurrentFolder/"

        # Read the target filename (e.g., "server-icon.png") and recalculate its SHA-256 hash if the raw file exists
        if ($Updated -match 'filename\s*=\s*"([^"]+)"') {
            $RawFile = Join-Path $PwToml.DirectoryName $Matches[1]
            if (Test-Path $RawFile) {
                $NewHash = (Get-FileHash -Path $RawFile -Algorithm SHA256).Hash.ToLower()
                $Updated = $Updated -replace 'hash\s*=\s*"[a-fA-F0-9]{64}"', "hash = `"$NewHash`""
            }
        }

        # Only save and print a message if the URL or hash actually changed (keeps terminal output clean)
        if ($Updated -ne $Content) {
            Set-Content -Path $PwToml.FullName -Value $Updated -NoNewline
            $RelPath = $PwToml.FullName.Substring($PSScriptRoot.Length + 1)
            Write-Host "[$CurrentFolder] Updated URL & SHA256: $RelPath" -ForegroundColor Green
        }
    }
}
