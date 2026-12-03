#!/usr/bin/env bash
# Signs build/unsigned/*.apk into build/release. Uses the keystore in the
# ANDROID_SIGNING secret (JSON: keystore_base64, alias, store_password,
# optional key_password) when it is set; otherwise a throwaway key, which
# installs fine but cannot update an install signed with another key.
set -euo pipefail
umask 077
keydir=$(mktemp -d)
trap 'rm -rf "$keydir"' EXIT
export KEYDIR="$keydir"
if [[ -n "${ANDROID_SIGNING:-}" ]]; then
  python3 - <<'PY'
import base64, json, os, re
from pathlib import Path
d = Path(os.environ["KEYDIR"])
# A secret pasted through a web form can pick up line breaks anywhere, even
# inside a key name, so all whitespace is removed before parsing. (Aliases
# and passwords therefore must not contain spaces.)
c = json.loads(re.sub(r"\s", "", os.environ["ANDROID_SIGNING"]))
(d / "key").write_bytes(base64.b64decode("".join(c["keystore_base64"].split()), validate=True))
(d / "alias").write_text(c["alias"].strip())
(d / "store").write_text(c["store_password"].strip())
(d / "pass").write_text(c.get("key_password", c["store_password"]).strip())
PY
else
  echo "::warning::ANDROID_SIGNING is not set; signing with a throwaway key."
  pw=$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')
  keytool -genkeypair -keystore "$keydir/key" -alias miniworld -storepass "$pw" -keypass "$pw" -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Mini World, O=Mini World" >/dev/null 2>&1
  printf miniworld > "$keydir/alias"; printf %s "$pw" > "$keydir/store"; printf %s "$pw" > "$keydir/pass"
fi
unset ANDROID_SIGNING
tool=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
mkdir -p build/release
out="build/release/MiniWorld-$(cat release-version.txt)-arm64.apk"
"$tool" sign --ks "$keydir/key" --ks-key-alias "$(cat "$keydir/alias")" --ks-pass "file:$keydir/store" \
  --key-pass "file:$keydir/pass" --out "$out" build/unsigned/MiniWorld-unsigned.apk
"$tool" verify "$out"
(cd build/release && sha256sum *.apk > SHA256SUMS.txt)
