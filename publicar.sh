#!/bin/sh
# Exporta a web la versión del último commit y la publica en GitHub Pages (rama gh-pages).
# Uso: ./publicar.sh   → https://<usuario>.github.io/isla-recoleccion/
set -e
cd "$(dirname "$0")"
REMOTO="$(git remote get-url origin)"
TMP="$(mktemp -d)"

# Se exporta lo que está en el commit actual (HEAD), no cambios a medias.
git archive HEAD | tar -x -C "$TMP"
mkdir -p "$TMP/export/web"
godot --headless --path "$TMP" --import
godot --headless --path "$TMP" --export-release "Web" "$TMP/export/web/index.html"
touch "$TMP/export/web/.nojekyll"  # GitHub Pages sirve los archivos tal cual

# La rama gh-pages solo guarda la última exportación (sin historial que pese).
cd "$TMP/export/web"
git init -q && git checkout -q -b gh-pages
git add -A && git commit -qm "Publicar juego"
git push -qf "$REMOTO" gh-pages
rm -rf "$TMP"
echo "Publicado en la rama gh-pages de $REMOTO"
