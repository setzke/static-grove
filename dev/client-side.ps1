$clientMods = @(
  "better-fog",
  "better-fps-render-distance",
  "chloride",
  "continuity",
  "entity-model-features",
  "entity-texture-features-fabric",
  "entityculling",
  "farsight",
  "fusion-connected-textures",
  "immediatelyfast",
  "item-borders",
  "keybind-bundles",
  "loot-beams",
  "mouse-tweaks",
  "not-enough-animations",
  "oculus",
  "overflowing-bars",
  "overloaded-armor-bar",
  "presence-footsteps-forge",
  "resource-pack-overrides",
  "simply-tooltips",
  "skin-layers-3d",
  "sodium-options-api"
)

foreach ($slug in $clientMods) {
  $path = "mods/$slug.pw.toml"
  if (Test-Path $path) {
    $raw = Get-Content $path -Raw
    $updated = $raw -replace '(?m)^side\s*=\s*"both"', 'side = "client"'
    if ($updated -ne $raw) {
      Set-Content -Path $path -Value $updated -NoNewline
      Write-Host "client -> $path"
    }
  }
}

New-Item -ItemType Directory -Force -Path "shaderpacks" | Out-Null
$shaders = @(
  "bliss-shader.pw.toml",
  "complementary-reimagined.pw.toml",
  "complementary-unbound.pw.toml",
  "hysteria-shaders.pw.toml",
  "sildurs-vibrant-shaders.pw.toml",
  "solas-shader.pw.toml"
)

foreach ($shader in $shaders) {
  if (Test-Path $shader) {
    Move-Item -Path $shader -Destination "shaderpacks/$shader" -Force
    Write-Host "moved -> shaderpacks/$shader"
  }
}

packwiz refresh
