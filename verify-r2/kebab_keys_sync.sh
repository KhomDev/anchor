#!/usr/bin/env bash
# Repro: `anchor new <kebab-name>` keys the Anchor.toml entry by the raw name,
# while `anchor keys sync` only matches entries by the snake_case lib name.
set -u
ANCHOR="$(pwd)/target/release/anchor"
"$ANCHOR" --version
ROOT="$(mktemp -d)"
cd "$ROOT"
"$ANCHOR" init ws --no-install --no-git; echo "init exit=$?"
cd ws || exit 1

section() { echo; echo "### $*"; }

for NAME in my-prog myprog; do
  section "anchor new $NAME"
  "$ANCHOR" new "$NAME" >/dev/null 2>&1; echo "new exit=$?"
  echo "-- Anchor.toml localnet block:"
  sed -n '/\[programs.localnet\]/,/^$/p' Anchor.toml
  LIB=$(echo "$NAME" | tr '-' '_')
  KP="target/deploy/${LIB}-keypair.json"
  echo "-- keypair file: $KP exists=$( [ -f "$KP" ] && echo yes || echo no )"
  "$ANCHOR" keys list
  section "rotate $LIB keypair, then anchor keys sync"
  "$ANCHOR" keygen new -o "$KP" --force --no-passphrase --silent >/dev/null 2>&1; echo "keygen exit=$?"
  NEW_ID=$("$ANCHOR" keys list | grep "^${LIB}:" | awk '{print $2}')
  echo "new id for $LIB: $NEW_ID"
  "$ANCHOR" keys sync 2>&1 | tail -n 4; echo "sync exit=${PIPESTATUS[0]}"
  echo "-- lib.rs declare_id:"; grep -n "declare_id" "programs/$NAME/src/lib.rs"
  echo "-- Anchor.toml localnet block after sync:"
  sed -n '/\[programs.localnet\]/,/^$/p' Anchor.toml
  if grep -q "$NEW_ID" Anchor.toml; then echo "RESULT $NAME: Anchor.toml UPDATED"; else echo "RESULT $NAME: Anchor.toml NOT UPDATED (new id $NEW_ID absent)"; fi
done
