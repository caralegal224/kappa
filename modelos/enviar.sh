#!/usr/bin/env bash
# Envia um modelo .glb para a conta do Roblox pela API Open Cloud (Assets) e imprime o ID.
# Uso:  modelos/enviar.sh caminho/modelo.glb "Nome do modelo" "Descrição"
# A chave (permissão asset:write) vem do ambiente: ROBLOX_API_KEY, ou é injetada pelo proxy na sessão do Claude.
set -euo pipefail
ARQ="$1"; NOME="$2"; DESC="${3:-Modelo do jogo Kappa}"
USER_ID="${ROBLOX_USER_ID:-7558118153}"
CHAVE="${ROBLOX_API_KEY:-chave-injetada-pelo-proxy}"
REQ=$(python3 -c 'import json,sys;print(json.dumps({"assetType":"Model","displayName":sys.argv[1],"description":sys.argv[2],"creationContext":{"creator":{"userId":sys.argv[3]}}}))' "$NOME" "$DESC" "$USER_ID")
RESP=$(curl -sS -X POST https://apis.roblox.com/assets/v1/assets -H "x-api-key: $CHAVE" \
  --form-string "request=$REQ" -F "fileContent=@$ARQ;type=model/gltf-binary")
echo "$RESP" >&2
OP=$(echo "$RESP" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("path",""))')
[ -n "$OP" ] || { echo "falhou ao enviar" >&2; exit 1; }
for i in $(seq 1 40); do
  sleep 3
  R=$(curl -sS "https://apis.roblox.com/assets/v1/$OP" -H "x-api-key: $CHAVE")
  DONE=$(echo "$R" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("done",False))')
  if [ "$DONE" = "True" ]; then echo "$R" >&2; echo "$R" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["response"]["assetId"])'; exit 0; fi
done
echo "a operação não terminou a tempo: $OP" >&2; exit 1
