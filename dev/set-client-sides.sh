#!/usr/bin/env bash
set -euo pipefail

# Run inside static-grove/dev/
CLIENT_MODS=(
  # --- Rendering & Shaders ---
  "embeddium"
  "oculus"
  "chloride"
  "sodium-options-api"
  "continuity"
  "fusion-connected-textures"
  "dynamiclights-reforged"
  "better-fog"
  "create-better-fps"

  # --- Client FPS & View Distance ---
  "dynamic-fps"
  "entityculling"
  "immediatelyfast"
  "farsight"
  "better-fps-render-distance"

  # --- Client-Only HUD, Tooltips & Visual Cosmetics ---
  "item-borders"
  "simply-tooltips"
  "enchantment-descriptions"
  "overflowing-bars"
  "overloaded-armor-bar"
  "loot-beams"
  "travelers-titles"
  "beautiful-enchanted-books"
  "nekos-enchanted-books"

  # --- Animations, Camera & Controls ---
  "not-enough-animations"
  "skin-layers-3d"
  "eating-animation-forge"
  "presence-footsteps-forge"
  "just-zoom"
  "controlling"
  "keybind-bundles"
  "dynamickeybinds"
  "mouse-tweaks"

  # --- Client-Only Utilities ---
  "crash-assistant"
  "configured-defaults"
)

for mod in "${CLIENT_MODS[@]}"; do
  file="mods/${mod}.pw.toml"
  if [[ -f "$file" ]]; then
    sed -i -E 's/^side\s*=\s*"[^"]+"/side = "client"/' "$file"
    echo "Updated: $file -> side = \"client\""
  else
    echo "Skipped (not found): $file"
  fi
done

# Move the 5 root shader .pw.toml files into shaderpacks/ and mark side = "client"
SHADERS=(
  "bliss-shader.pw.toml"
  "complementary-reimagined.pw.toml"
  "complementary-unbound.pw.toml"
  "hysteria-shaders.pw.toml"
  "solas-shader.pw.toml"
)

mkdir -p shaderpacks
for shader in "${SHADERS[@]}"; do
  if [[ -f "$shader" ]]; then
    mv "$shader" "shaderpacks/$shader"
    sed -i -E 's/^side\s*=\s*"[^"]+"/side = "client"/' "shaderpacks/$shader"
    echo "Moved & updated: shaderpacks/$shader -> side = \"client\""
  fi
done

packwiz refresh
echo "Done! All client sides updated and index.toml refreshed."
