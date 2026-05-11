#!/bin/bash

HOST="$1"
USER="$2"
PASS="$3"
FIELD="$4"
ACCOUNT="${5:-1}"

COOKIE_FILE="$(mktemp)"
trap 'rm -f "$COOKIE_FILE"' EXIT

BASE_URL="https://${HOST}"

PYTHON_BIN="$(command -v python3 || command -v python)"

if [ -z "$PYTHON_BIN" ]; then
  echo "Python not found"
  exit 0
fi

# Unauthenticated response usually contains phoneName and firmware.
NOAUTH_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  "${BASE_URL}/api/account/status?p=AccountRegister")

LOGIN_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  -c "$COOKIE_FILE" \
  -H "Content-Type: application/x-www-form-urlencoded;charset=utf-8" \
  -H "Origin: ${BASE_URL}" \
  -H "Referer: ${BASE_URL}/api" \
  --data-urlencode "username=${USER}" \
  --data-urlencode "pwd=${PASS}" \
  "${BASE_URL}/api/auth/login?p=Login")

echo "$LOGIN_RESP" | grep -q '"ret":"ok"'
if [ $? -ne 0 ]; then
  echo "Login failed"
  exit 0
fi

COMMON_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  -b "$COOKIE_FILE" \
  "${BASE_URL}/api/common/info?p=Status")

ACCOUNT_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  -b "$COOKIE_FILE" \
  "${BASE_URL}/api/account/info?p=AccountRegister")

VALUE=$(NOAUTH_RESP="$NOAUTH_RESP" COMMON_RESP="$COMMON_RESP" ACCOUNT_RESP="$ACCOUNT_RESP" FIELD="$FIELD" ACCOUNT="$ACCOUNT" "$PYTHON_BIN" - <<'PY'
import os
import json

field = os.environ.get("FIELD", "")
account = str(os.environ.get("ACCOUNT", "1"))

def load_json(env_name):
    raw = os.environ.get(env_name, "")
    try:
        return json.loads(raw)
    except Exception:
        return {}

noauth = load_json("NOAUTH_RESP")
common = load_json("COMMON_RESP")
acc = load_json("ACCOUNT_RESP")

def find_key(obj, keys):
    if isinstance(obj, dict):
        for key in keys:
            if key in obj and obj[key] not in ("", None):
                return str(obj[key])
        for value in obj.values():
            found = find_key(value, keys)
            if found:
                return found
    elif isinstance(obj, list):
        for item in obj:
            found = find_key(item, keys)
            if found:
                return found
    return ""

def get_account_field(name):
    data = acc.get("data", [])
    if isinstance(data, list):
        for item in data:
            if str(item.get("id", "")) == account:
                return str(item.get(name, "") or "")
    return ""

if field == "model":
    print(
        find_key(common, ["phoneName", "wui.device.model", "model"]) or
        find_key(noauth, ["phoneName", "wui.device.model", "model"]) or
        "N/A"
    )

elif field == "firmware":
    print(
        find_key(common, ["firmware", "wui.device.firmware"]) or
        find_key(noauth, ["firmware", "wui.device.firmware"]) or
        "N/A"
    )

elif field == "login_note":
    print(
        find_key(common, ["loginNote"]) or
        find_key(noauth, ["loginNote"]) or
        "N/A"
    )

elif field == "sip_user":
    print(get_account_field("userName") or "N/A")

elif field == "sip_label":
    print(get_account_field("label") or "N/A")

elif field == "sip_display_name":
    print(get_account_field("displayName") or "N/A")

elif field == "sip_server":
    print(get_account_field("sipServer") or "N/A")

elif field == "sip_status":
    print(get_account_field("status") or "N/A")

else:
    print("Unknown field")
PY
)

[ -z "$VALUE" ] && VALUE="N/A"
echo "$VALUE"
