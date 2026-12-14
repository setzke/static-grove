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
