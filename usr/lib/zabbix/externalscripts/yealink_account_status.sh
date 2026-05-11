#!/bin/bash

HOST="$1"
USER="$2"
PASS="$3"
ACCOUNT="${4:-1}"

COOKIE_FILE="$(mktemp)"
trap 'rm -f "$COOKIE_FILE"' EXIT

BASE_URL="https://${HOST}"

LOGIN_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  -c "$COOKIE_FILE" \
  -H "Content-Type: application/x-www-form-urlencoded;charset=utf-8" \
  -H "Origin: ${BASE_URL}" \
  -H "Referer: ${BASE_URL}/api" \
  --data-urlencode "username=${USER}" \
  --data-urlencode "pwd=${PASS}" \
  "${BASE_URL}/api/auth/login?p=Login")

CURL_CODE=$?

if [ "$CURL_CODE" -ne 0 ]; then
  echo 97
  exit 0
fi

echo "$LOGIN_RESP" | grep -q '"ret":"ok"'
if [ $? -ne 0 ]; then
  echo 98
  exit 0
fi

STATUS_RESP=$(curl -sk --connect-timeout 3 --max-time 7 \
  -b "$COOKIE_FILE" \
  "${BASE_URL}/api/account/status?p=AccountRegister")

STATUS=$(echo "$STATUS_RESP" | sed -nE 's/.*"'"${ACCOUNT}"'":"?([0-9]+)"?.*/\1/p')

if [ -z "$STATUS" ]; then
  echo 99
  exit 0
fi

echo "$STATUS"
