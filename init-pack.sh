#!/usr/bin/env bash

echo "=== Initializing Modpack Repository Structure (v6b) ==="

# Grab the current folder's name (e.g., "MIJ" or "Hearth-and-Hex") to use as the repo slug
REPO_NAME=$(basename "$PWD")
read -r -p "Enter pack display name (or press ENTER for \"$REPO_NAME\"): " INPUT_NAME
PACK_NAME="${INPUT_NAME:-$REPO_NAME}"

echo "Using Repository Name: $REPO_NAME"
echo "Using Display Name:    $PACK_NAME"
echo ""

# ---------------------------------------------------------------------------
# 1. CREATE FOLDER SKELETON
# ---------------------------------------------------------------------------
# - main:           Live, player-facing modpack files
# - dev:            Testing/staging modpack files
# - main-overrides: Optional files (like prod server.properties) applied only when promoting dev -> main
# - zips:           Staging templates and final downloadable .zip bundles for Prism, CurseForge, and Servers
mkdir -p main dev main-overrides
mkdir -p zips/main/CurseForge/overrides zips/main/CurseForge/profileImage
mkdir -p zips/main/Prism/.minecraft zips/main/Server
mkdir -p zips/dev/CurseForge/overrides zips/dev/CurseForge/profileImage
mkdir -p zips/dev/Prism/.minecraft zips/dev/Server

# ---------------------------------------------------------------------------
# 2. CREATE ROOT REPOSITORY FILES
# ---------------------------------------------------------------------------
# .nojekyll tells GitHub Pages not to ignore dot-files or run Jekyll site generation
touch .nojekyll

# Prevent Git on Windows from converting LF <-> CRLF line endings (which changes SHA-256 hashes in packwiz)
cat << 'EOF' > .gitattributes
* -text
EOF

# Tell Git which temporary/exported files not to track
cat << 'EOF' > .gitignore
# Exclude exported zips in root, /main/, and /dev/ (without blocking /zips/ or /resourcepacks/*.zip)
/*.zip
/main/*.zip
/dev/*.zip

# Exclude loose .jar binaries in /zips/ (they are still bundled inside the tracked .zip files)
/zips/**/unsup.jar
/zips/**/forge-*-installer.jar
/zips/**/fabric-server-*.jar

# Exclude local main-only override backup folder
/main-overrides/

# Exclude exported Modrinth modpacks
*.mrpack

# Exclude Windows folder icon settings
desktop.ini
EOF

# Generate the main GitHub README with dynamic download links matching zip-packs.ps1
cat << EOF > README.md
# $PACK_NAME

Short description of the modpack goes here.

> **⚠️ CurseForge Users:**  
> After importing the zip, open **Profile Options** and add \`-javaagent:unsup.jar\` to **Additional Arguments** *before* launching for the first time, otherwise mods and default keybinds will not download.

### Downloads

| Platform | ![Main Version](https://img.shields.io/badge/Main%20(Stable)-v0.0.0-brightgreen) | ![Dev Version](https://img.shields.io/badge/Dev%20(Testing)-v0.0.0-orange) |
| :--- | :--- | :--- |
| **Prism Launcher** | [Download Prism.zip](https://setzke.github.io/$REPO_NAME/zips/main/$REPO_NAME-Prism.zip) | [Download Prism.zip (Dev)](https://setzke.github.io/$REPO_NAME/zips/dev/$REPO_NAME-dev-Prism.zip) |
| **CurseForge** | [Download CurseForge.zip](https://setzke.github.io/$REPO_NAME/zips/main/$REPO_NAME-CurseForge.zip) | [Download CurseForge.zip (Dev)](https://setzke.github.io/$REPO_NAME/zips/dev/$REPO_NAME-dev-CurseForge.zip) |
| **Server** | [Download Server.zip](https://setzke.github.io/$REPO_NAME/zips/main/$REPO_NAME-Server.zip) | [Download Server.zip (Dev)](https://setzke.github.io/$REPO_NAME/zips/dev/$REPO_NAME-dev-Server.zip) |

## Changelog

### $(date +"%b %d, %Y")
* Initial release!

<details>
<summary>Older Updates</summary>

* Previous patch notes will go here.

</details>
EOF

# Generate a personal scratchpad for tracking pack tasks
cat << 'EOF' > TODO.md
# Modpack Scratchpad & TODO

## High Priority
- Run `packwiz init` inside `/dev/` and `/main/`
- Set up base mods and configs in `/dev/`
- Configure server vs. client overrides in `.packwizignore`

## Low Priority / Polish
- Custom `unsup.ini` theme colors & subtitle
- Main menu / custom resource pack tweaks

## Backburner / Ideas
- KubeJS recipes or custom tweaks
EOF

# ---------------------------------------------------------------------------
# 3. CREATE PACKWIZ & LAUNCHER TEMPLATES FOR BOTH /main/ AND /dev/
# ---------------------------------------------------------------------------
for dir in main dev; do
    # Tell packwiz which raw files to skip indexing (so we can host them via custom .pw.toml metafiles instead)
    cat << 'EOF' > "$dir/.packwizignore"
# Ignore docs and helper scripts
/README.md
*.ps1

# Ignore custom self-hosted files (tracked via their matching .pw.toml wrappers instead)
/server.properties
/server-icon.png

# Ignore Windows folder icon settings
desktop.ini
EOF

    # PowerShell script that keeps custom GitHub-hosted .pw.toml URLs and SHA-256 hashes in sync
    cat << 'EOF' > "$dir/update-custom-toml.ps1"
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
EOF

    PACK_LABEL="$PACK_NAME"
    [ "$dir" = "dev" ] && PACK_LABEL="$PACK_NAME (DEV)"

    # Create unsup.ini in each launcher staging folder so unsup.jar knows which pack.toml to sync from
    for dest in "zips/$dir/Prism/.minecraft" "zips/$dir/CurseForge/overrides" "zips/$dir/Server"; do
        cat << EOF > "$dest/unsup.ini"
version=1
source_format=packwiz
source=https://setzke.github.io/$REPO_NAME/$dir/pack.toml
preset=minecraft
EOF
    done

    # Prism Launcher instance config (attaches unsup.jar as a Java agent on launch)
    cat << EOF > "zips/$dir/Prism/instance.cfg"
[General]
ConfigVersion=1.3
InstanceType=OneSix
iconKey=PACK_ICON
name=$PACK_LABEL
OverrideCommands=false
OverrideJavaArgs=true
JvmArgs=-javaagent:unsup.jar -Ddiscordfix="net.minecraft.client.main.Main"
EOF

    # Prism Launcher component metadata (update versions if not using MC 1.20.1 / Forge)
    cat << 'EOF' > "zips/$dir/Prism/mmc-pack.json"
{
    "components": [
        {
            "cachedName": "LWJGL 3",
            "cachedVersion": "3.3.1",
            "dependencyOnly": true,
            "uid": "org.lwjgl3",
            "version": "3.3.1"
        },
        {
            "cachedName": "Minecraft",
            "cachedRequires": [
                {
                    "suggests": "3.3.1",
                    "uid": "org.lwjgl3"
                }
            ],
            "cachedVersion": "1.20.1",
            "important": true,
            "uid": "net.minecraft",
            "version": "1.20.1"
        },
        {
            "cachedName": "Forge",
            "cachedRequires": [
                {
                    "equals": "1.20.1",
                    "uid": "net.minecraft"
                }
            ],
            "cachedVersion": "47.4.28",
            "uid": "net.minecraftforge",
            "version": "47.4.28"
        }
    ],
    "formatVersion": 1
}
EOF

    # CurseForge import manifest (empty files array because unsup.jar downloads mods on first launch)
    cat << EOF > "zips/$dir/CurseForge/manifest.json"
{
  "minecraft": {
    "version": "1.20.1",
    "modLoaders": [
      {
        "id": "forge-47.4.28",
        "primary": true
      }
    ]
  },
  "manifestType": "minecraftModpack",
  "manifestVersion": 1,
  "name": "$PACK_LABEL",
  "overrides": "overrides",
  "files": [],
  "image": "profileImage/PACK_ICON.png"
}
EOF
done

# ---------------------------------------------------------------------------
# 4. CREATE /zips/ HELPER SCRIPTS (unsup, loader jar, and zip packager)
# ---------------------------------------------------------------------------

# Downloads the latest unsup.jar from Forgejo and copies it into all 6 staging folders
cat << 'EOF' > zips/update-unsup.ps1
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
EOF

# Reads main/pack.toml and dev/pack.toml, downloads the matching Forge or Fabric server jar,
# writes a shared user_jvm_args.txt (12GB plan safe G1GC + unsup), and creates server startup scripts
cat << 'EOF' > zips/update-loader.ps1
$RepoRoot = Split-Path -Parent $PSScriptRoot

# Optimal Java 17 G1GC flags for a 12GB server container (leaves 2GB headroom for unsup + Linux overhead)
$JvmArgs = @"
-Xms8G
-Xmx10G
-XX:+UseG1GC
-XX:+ParallelRefProcEnabled
-XX:MaxGCPauseMillis=200
-XX:+UnlockExperimentalVMOptions
-XX:+DisableExplicitGC
-XX:G1NewSizePercent=30
-XX:G1MaxNewSizePercent=40
-XX:G1HeapRegionSize=8M
-XX:G1ReservePercent=20
-XX:G1HeapWastePercent=5
-XX:G1MixedGCCountTarget=4
-XX:InitiatingHeapOccupancyPercent=15
-XX:G1MixedGCLiveThresholdPercent=90
-XX:G1RSetUpdatingPauseTimePercent=5
-XX:SurvivorRatio=32
-XX:+PerfDisableSharedMem
-XX:MaxTenuringThreshold=1
-javaagent:unsup.jar
"@

foreach ($Target in @("main", "dev")) {
    $PackToml = Join-Path $RepoRoot "$Target\pack.toml"
    $ServerDir = Join-Path $PSScriptRoot "$Target\Server"

    # Skip if packwiz init hasn't created pack.toml yet
    if (-not (Test-Path $PackToml) -or -not (Test-Path $ServerDir)) { continue }

    $Content = Get-Content $PackToml -Raw
    if ($Content -match 'minecraft\s*=\s*"([^"]+)"') { $McVer = $Matches[1] }

    # Write user_jvm_args.txt into Server folder (Forge's --installServer preserves existing user_jvm_args.txt,
    # and Fabric's _run-nogui.bat loads it directly via @user_jvm_args.txt)
    Set-Content -Path (Join-Path $ServerDir "user_jvm_args.txt") -Value $JvmArgs

    # --- CASE 1: FORGE ---
    if ($Content -match 'forge\s*=\s*"([^"]+)"') {
        $ForgeVer = $Matches[1]
        $JarName = "forge-$McVer-$ForgeVer-installer.jar"
        $DestJar = Join-Path $ServerDir $JarName
        $Url = "https://maven.minecraftforge.net/net/minecraftforge/forge/$McVer-$ForgeVer/$JarName"

        if (-not (Test-Path $DestJar)) {
            # Remove any outdated Forge installer jars before downloading the new version
            Get-ChildItem -Path $ServerDir -Filter "forge-*-installer.jar" | Remove-Item -Force
            Write-Host "[$Target] Downloading $JarName..." -ForegroundColor Cyan
            Invoke-WebRequest -Uri $Url -OutFile $DestJar
            Write-Host "[$Target] Downloaded $JarName" -ForegroundColor Green
        }

        # Write Forge installer batch file (installs Forge server libraries and creates _run-nogui.bat)
        $InstallBat = @"
java -jar .\$JarName --installServer
echo run.bat nogui > _run-nogui.bat
"@
        Set-Content -Path (Join-Path $ServerDir "install.bat") -Value $InstallBat
    }
    # --- CASE 2: FABRIC ---
    elseif ($Content -match 'fabric\s*=\s*"([^"]+)"') {
        $FabricVer = $Matches[1]
        $MetaBase = "https://meta.fabricmc.net/v2/versions"
        $LauncherInfo = Invoke-RestMethod -Uri "$MetaBase/installer"
        $InstallerVer = $LauncherInfo[0].version
        $JarName = "fabric-server-mc.$McVer-loader.$FabricVer-launcher.$InstallerVer.jar"
        $DestJar = Join-Path $ServerDir $JarName
        $Url = "$MetaBase/loader/$McVer/$FabricVer/$InstallerVer/server/jar"

        if (-not (Test-Path $DestJar)) {
            # Remove any outdated Fabric server jars before downloading the new version
            Get-ChildItem -Path $ServerDir -Filter "fabric-server-*.jar" | Remove-Item -Force
            Write-Host "[$Target] Downloading $JarName..." -ForegroundColor Cyan
            Invoke-WebRequest -Uri $Url -OutFile $DestJar
            Write-Host "[$Target] Downloaded $JarName" -ForegroundColor Green
        }

        # Fabric's universal server jar runs directly using @user_jvm_args.txt without needing an installer step
        $RunBat = "java @user_jvm_args.txt -jar $JarName nogui"
        Set-Content -Path (Join-Path $ServerDir "_run-nogui.bat") -Value $RunBat
    }
}
EOF

# Zips up CurseForge, Prism, and Server folders into named archives (e.g., MIJ-Prism.zip, MIJ-dev-Prism.zip)
cat << 'EOF' > zips/zip-packs.ps1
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
EOF

# ---------------------------------------------------------------------------
# 5. CREATE ROOT 'refresh' AND 'promote' COMMANDS
# ---------------------------------------------------------------------------

cat << 'EOF' > refresh
#!/usr/bin/env bash

# Updates custom .pw.toml URLs/hashes and runs packwiz refresh inside /dev/ or /main/
run_refresh() {
    local target="$1"

    if [ ! -d "$target" ]; then
        echo "❌ Folder '$target' not found!"
        return 1
    fi

    echo "=== Refreshing $target ==="
    (
        cd "$target" || exit 1
        # Use $(pwd -W) so Git Bash passes a native Windows path to PowerShell
        powershell.exe -ExecutionPolicy Bypass -File "$(pwd -W)\\update-custom-toml.ps1"
        packwiz refresh
    )

    local ver
    ver=$(grep -E '^version\s*=' "$target/pack.toml" | sed -E 's/^version\s*=\s*"([^"]+)".*/\1/')
    if [ -n "$ver" ] && [ -f "README.md" ]; then
        if [ "$target" = "main" ]; then
            sed -i -E "s|(Main%20\(Stable\)-v)[^-]+(-brightgreen)|\1${ver}\2|" README.md
        elif [ "$target" = "dev" ]; then
            sed -i -E "s|(Dev%20\(Testing\)-v)[^-]+(-orange)|\1${ver}\2|" README.md
        fi
    fi

    echo ""
}

# Rebuilds all 6 bootstrap .zip files inside /zips/
run_zips() {
    if [ ! -f "./zips/zip-packs.ps1" ]; then
        echo "❌ Could not find ./zips/zip-packs.ps1!"
        return 1
    fi

    echo "=== Rebuilding Bootstrap Zips ==="
    powershell.exe -ExecutionPolicy Bypass -File "$(pwd -W)\\zips\\zip-packs.ps1"
    echo ""
}

# Downloads the latest unsup.jar into all /zips/ staging folders
run_unsup() {
    if [ ! -f "./zips/update-unsup.ps1" ]; then
        echo "❌ Could not find ./zips/update-unsup.ps1!"
        return 1
    fi

    echo "=== Downloading Latest unsup.jar ==="
    powershell.exe -ExecutionPolicy Bypass -File "$(pwd -W)\\zips\\update-unsup.ps1"
    echo ""
}

# Downloads the matching Forge or Fabric server jar & generates user_jvm_args.txt from pack.toml
run_loader() {
    if [ ! -f "./zips/update-loader.ps1" ]; then
        echo "❌ Could not find ./zips/update-loader.ps1!"
        return 1
    fi

    echo "=== Checking Server Loader Jar ==="
    powershell.exe -ExecutionPolicy Bypass -File "$(pwd -W)\\zips\\update-loader.ps1"
    echo ""
}

case "$1" in
    dev)
        run_refresh "dev"
        ;;
    main)
        run_refresh "main"
        ;;
    all)
        run_refresh "dev"
        run_refresh "main"
        ;;
    zips)
        run_zips
        ;;
    unsup)
        run_unsup
        ;;
    loader)
        run_loader
        ;;
    *)
        echo "Usage: ./refresh [dev | main | all | zips | unsup | loader]"
        echo "  ./refresh dev    -> Updates URLs/hashes and runs packwiz refresh in /dev/"
        echo "  ./refresh main   -> Updates URLs/hashes and runs packwiz refresh in /main/"
        echo "  ./refresh all    -> Runs both /dev/ and /main/"
        echo "  ./refresh zips   -> Rebuilds CurseForge, Prism, and Server zips in /zips/"
        echo "  ./refresh unsup  -> Downloads the latest unsup.jar into all /zips/ folders"
        echo "  ./refresh loader -> Downloads the matching Forge or Fabric server jar from pack.toml"
        ;;
esac
EOF

chmod +x refresh

# Mirrors /dev/ -> /main/, applies /main-overrides/, and refreshes /main/
cat << 'EOF' > promote
#!/usr/bin/env bash

if [ ! -d "dev" ] || [ ! -d "main" ]; then
    echo "❌ Both 'dev' and 'main' folders must exist in the root directory!"
    exit 1
fi

echo "⚠️  This will mirror /dev/ into /main/ (deleting removed files), apply /main-overrides/, and run ./refresh main."
read -r -p "Proceed with promoting dev -> main? [y/N]: " CONFIRM

if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
    echo "Promotion cancelled."
    exit 0
fi

echo ""
echo "=== 1. Mirroring /dev/ -> /main/ ==="
robocopy dev main //MIR //NJH //NJS //NDL


if [ -d "main-overrides" ]; then
    echo ""
    echo "=== 2. Applying /main-overrides/ -> /main/ ==="
    robocopy main-overrides main //E //NJH //NJS //NDL
fi

echo ""
echo "=== 3. Refreshing /main/ ==="
./refresh main

echo "✅ Promotion complete! Review your diffs in GitHub Desktop before committing."
EOF

chmod +x promote

# ---------------------------------------------------------------------------
# 6. INITIAL DOWNLOADS
# ---------------------------------------------------------------------------
./refresh unsup

echo "✅ All folders, scripts, docs, launcher templates, and unsup.jar files are ready! You can delete init-pack.sh now."
read -n 1 -s -r -p "Press any key to exit..." && echo ""
