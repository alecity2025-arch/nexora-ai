#!/bin/sh
# Gera o build web (HTML5) do TERRAVIVA em build/web/.
# Requer o Godot 4.7.2 e o template de export web instalado.
set -e
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path "$(dirname "$0")" --export-release "Web" build/web/index.html
echo "Build gerado em build/web/"
