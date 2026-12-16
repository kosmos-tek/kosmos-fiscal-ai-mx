#!/usr/bin/env bash
# Compila las dos ediciones de KOSMOS Fiscal AI MX con el compilador AL oficial (Linux, NuGet) contra los símbolos
# públicos de BC 21 (mínima; en línea y on-premises) y de la última versión, con CodeCop, UICop y PerTenantExtensionCop sin advertencias:
#   - Completa: bc-extension/app (símbolo KOSMOS_COMPLETA: el cliente administra su IA)
#   - Lite:     el mismo código con bc-extension/ediciones/lite/app.json (sin el símbolo: la IA vive en KOSMOS)
#   - Pruebas:  bc-extension/test contra la edición Completa
#   - Asistente: bc-extension/asistente (Kosmo, app KOSMOS Business Assistant). Va primero: las dos ediciones dependen de él.
#     Antes de compilarlo se generan sus traducciones (tools/bc/traducir_xlf.py; el español de México debe estar completo).
# Requisitos: .NET 8, python3, curl, unzip. Uso: tools/bc/compilar.sh
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
CACHE="${BC_CACHE:-$RAIZ/.bc-cache}"
ALC_VERSION="${ALC_VERSION:-18.1.43.24897}"
CDN="https://bcartifacts-exdbf9fwegejdqak.b02.azurefd.net/sandbox"
PAIS="${BC_PAIS:-mx}"
BC_MIN="${BC_MIN:-21.5.53619.63803}"
BC_ULTIMA="${BC_ULTIMA:-29.1.57326.58990}"
DIST="$RAIZ/bc-extension/dist"
mkdir -p "$CACHE/alc" "$DIST"

python3 "$RAIZ/tools/bc/recursos_al.py" --verificar
python3 "$RAIZ/tools/bc/kosmo_temas.py" >/dev/null || { python3 "$RAIZ/tools/bc/kosmo_temas.py"; echo "✗ Kosmo eligió otro tema en las preguntas de ejemplo"; exit 1; }

if [ ! -f "$CACHE/alc/$ALC_VERSION/tools/net8.0/any/alc.dll" ]; then
  echo "· Descargando el compilador AL $ALC_VERSION (NuGet)"
  PKG=microsoft.dynamics.businesscentral.development.tools
  curl -fsSL -o "$CACHE/alc.nupkg" "https://api.nuget.org/v3-flatcontainer/$PKG/$ALC_VERSION/$PKG.$ALC_VERSION.nupkg"
  unzip -q -o "$CACHE/alc.nupkg" -d "$CACHE/alc/$ALC_VERSION"
fi
ALC="$CACHE/alc/$ALC_VERSION/tools/net8.0/any"

simbolos() { # versión → carpeta con los .app de Microsoft
  local dir="$CACHE/bc-$1"
  if [ ! -f "$dir/System.app" ]; then
    echo "· Descargando símbolos de BC $1 ($PAIS)" >&2
    mkdir -p "$dir"
    python3 "$RAIZ/tools/bc/zip_remoto.py" "$CDN/$1/$PAIS" "$dir" \
      '^Applications\.[A-Z]+[/\\]Microsoft_(Application|Base Application|Business Foundation|System Application|Library Assert|Any|Tests-TestLibraries|Test Runner|System Application Test Library|Business Foundation Test Libraries)_[0-9.]+\.app$' >/dev/null
    python3 "$RAIZ/tools/bc/zip_remoto.py" "$CDN/$1/platform" "$dir" 'AL Development Environment[/\\]System\.app$' >/dev/null
  fi
  echo "$dir"
}

compilar() { # proyecto símbolos salida etiqueta
  local salida
  salida=$(dotnet "$ALC/alc.dll" /project:"$1" /packagecachepath:"$2" /out:"$3" \
    /analyzer:"$ALC/Microsoft.Dynamics.Nav.CodeCop.dll" /analyzer:"$ALC/Microsoft.Dynamics.Nav.UICop.dll" \
    /analyzer:"$ALC/Microsoft.Dynamics.Nav.PerTenantExtensionCop.dll" 2>&1) || { echo "$salida"; echo "✗ $4"; exit 1; }
  if echo "$salida" | grep -E "error|warning"; then echo "✗ $4 tiene errores o advertencias"; exit 1; fi
  echo "✓ $4 sin errores ni advertencias"
}

VERSION=$(python3 -c "import json;print(json.load(open('$RAIZ/bc-extension/app/app.json'))['version'])")
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
S_MIN=$(simbolos "$BC_MIN"); S_ULT=$(simbolos "$BC_ULTIMA")

# Edición Lite: mismo código, otro app.json (sin KOSMOS_COMPLETA) y sin los recursos de IA.
mkdir -p "$TMP/lite"
cp -r "$RAIZ/bc-extension/app/src" "$RAIZ/bc-extension/app/logo" "$TMP/lite/"
cp "$RAIZ/bc-extension/ediciones/lite/app.json" "$TMP/lite/app.json"

# Asistente Kosmo: una compilación para generar Translations/*.g.xlf, las traducciones, y la compilación final.
ASIS_VERSION=$(python3 -c "import json;print(json.load(open('$RAIZ/bc-extension/asistente/app.json'))['version'])")
ASISTENTE="$DIST/Kosmos Tek Software ©_KOSMOS Business Assistant ©_$ASIS_VERSION.app"
dotnet "$ALC/alc.dll" /project:"$RAIZ/bc-extension/asistente" /packagecachepath:"$S_MIN" /out:"$TMP/asis-g.app" >/dev/null 2>&1 || true
python3 "$RAIZ/tools/bc/traducir_xlf.py" "$RAIZ/bc-extension/asistente"
compilar "$RAIZ/bc-extension/asistente" "$S_ULT" "$TMP/a-ult.app" "Asistente con BC $BC_ULTIMA"
compilar "$RAIZ/bc-extension/asistente" "$S_MIN" "$ASISTENTE" "Asistente con BC $BC_MIN"
# Las ediciones compilan contra los símbolos de Microsoft más el asistente.
mkdir -p "$TMP/s-min" "$TMP/s-ult"
cp "$S_MIN"/*.app "$ASISTENTE" "$TMP/s-min/"; cp "$S_ULT"/*.app "$TMP/a-ult.app" "$TMP/s-ult/"
S_MIN="$TMP/s-min"; S_ULT="$TMP/s-ult"

COMPLETA="$DIST/KOSMOS TEK_KOSMOS Fiscal AI MX_Empresarial_$VERSION.app"
LITE="$DIST/KOSMOS TEK_KOSMOS Fiscal AI MX_Suscripcion_$VERSION.app"
compilar "$RAIZ/bc-extension/app" "$S_ULT" "$TMP/c-ult.app" "Completa con BC $BC_ULTIMA"
compilar "$TMP/lite" "$S_ULT" "$TMP/l-ult.app" "Lite con BC $BC_ULTIMA"
compilar "$RAIZ/bc-extension/app" "$S_MIN" "$COMPLETA" "Completa con BC $BC_MIN"
compilar "$TMP/lite" "$S_MIN" "$LITE" "Lite con BC $BC_MIN"
if [ -d "$RAIZ/bc-extension/test" ]; then
  mkdir -p "$TMP/c-min"; cp "$S_MIN"/*.app "$COMPLETA" "$TMP/c-min/"
  compilar "$RAIZ/bc-extension/test" "$TMP/c-min" "$DIST/KOSMOS TEK_KOSMOS Fiscal AI MX - Pruebas_$VERSION.app" "Pruebas con BC $BC_MIN"
fi
