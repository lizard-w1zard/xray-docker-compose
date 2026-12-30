#!/bin/sh
set -eu

MODE="${MODE:-reality}"
CONF_DIR="${CONF_DIR:-/etc/xray/conf}"
TPL="${CONF_DIR}/config.${MODE}.json.tpl"
OUT="/etc/xray/config.json"
LOG_DIR="${LOG_DIR:-/var/log/xray}"
LINK_FILE="${LOG_DIR}/vless-link.txt"

UUID="${UUID:-}"
DEST="${DEST:-}"
PRIVATE_KEY="${PRIVATE_KEY:-}"
SID="${SID:-}"
SERVER_HOST="${SERVER_HOST:-}"

case "$MODE" in
  ''|*[!A-Za-z0-9_-]*)
    echo "entrypoint: invalid MODE='$MODE' (allowed: letters, digits, '_' and '-')" >&2
    exit 1
    ;;
esac

if [ ! -f "$TPL" ]; then
  echo "entrypoint: template not found: $TPL" >&2
  echo "entrypoint: available templates in ${CONF_DIR}:" >&2
  ls -1 "${CONF_DIR}"/config.*.json.tpl >&2 2>/dev/null || true
  exit 1
fi

mkdir -p /etc/xray
envsubst '${UUID} ${DEST} ${PRIVATE_KEY} ${SID}' < "$TPL" > "$OUT"

derive_public_key() {
  xray x25519 -i "$1" 2>/dev/null | tr -d '\r' | while IFS=: read -r label value; do
    case "$label" in
      "Public key"|"Password (PublicKey)"|"PublicKey")
        printf '%s' "$value" | tr -d '[:space:]'
        break
        ;;
    esac
  done
}

if [ -z "$UUID" ] || [ -z "$DEST" ] || [ -z "$PRIVATE_KEY" ] || [ -z "$SID" ] || [ -z "$SERVER_HOST" ]; then
  echo "entrypoint: VLESS link skipped: set UUID, DEST, PRIVATE_KEY, SID and SERVER_HOST" >&2
else
  PUBLIC_KEY="$(derive_public_key "$PRIVATE_KEY")"
  if [ -z "$PUBLIC_KEY" ]; then
    echo "entrypoint: failed to derive REALITY public key from PRIVATE_KEY" >&2
  else
    LINK=""
    case "$MODE" in
      reality)
        LINK="vless://${UUID}@${SERVER_HOST}:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${DEST}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SID}&type=tcp&headerType=none#xray-${MODE}"
        ;;
      grpc)
        LINK="vless://${UUID}@${SERVER_HOST}:443?encryption=none&security=reality&sni=${DEST}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SID}&type=grpc&serviceName=grpc&mode=gun#xray-${MODE}"
        ;;
      *)
        echo "entrypoint: VLESS link not generated for MODE='$MODE'" >&2
        ;;
    esac

    if [ -n "$LINK" ]; then
      mkdir -p "$LOG_DIR"
      printf '%s\n' "$LINK" > "$LINK_FILE"
      echo "entrypoint: VLESS link saved to ${LINK_FILE}"
      echo "$LINK"
    fi
  fi
fi

exec "$@"
