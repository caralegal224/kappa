#!/usr/bin/env bash
# Publica dist/Kappa.rbxlx na experiência do Roblox pela API Open Cloud.
#
# Uso:  UNIVERSE_ID=123 PLACE_ID=456 tools/publicar.sh
#
# A chave de API NÃO fica neste repositório: na sessão do Claude ela é injetada
# pelo proxy de rede no cabeçalho x-api-key. Para rodar em outro lugar, defina
# ROBLOX_API_KEY no ambiente.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${UNIVERSE_ID:?defina UNIVERSE_ID}"
: "${PLACE_ID:?defina PLACE_ID}"
CHAVE="${ROBLOX_API_KEY:-chave-injetada-pelo-proxy}"

# antes de enviar: gera o place e roda o jogo no Roblox simulado (tools/testar.py).
# Um erro de Lua ali barra a publicação. PULAR_TESTE=1 publica sem testar (não recomendado).
python3 tools/build.py
if [ "${PULAR_TESTE:-0}" != "1" ]; then
  python3 tools/testar.py || { echo "o teste falhou: nada foi publicado" >&2; exit 1; }
fi

curl --fail-with-body -sS -X POST \
  "https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=Published" \
  -H "x-api-key: ${CHAVE}" \
  -H "Content-Type: application/xml" \
  --data-binary @dist/Kappa.rbxlx
echo
