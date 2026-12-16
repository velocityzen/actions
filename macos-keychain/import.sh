#!/bin/bash
# macos-keychain's import, run by main.mjs: P12, P12_PASSWORD and KIND are
# its inputs. The keychain's own password is random and never leaves this
# script. The .p12 is on disk only while it's imported. The keychain goes
# first in the search list, before the ones there were.
set -eo pipefail
if [ "$RUNNER_OS" != macOS ]; then
  echo "::error::A signing keychain is macOS's; this runner is $RUNNER_OS."
  exit 1
fi
if [ -z "$P12" ] || [ -z "$P12_PASSWORD" ]; then
  echo "::error::p12 and password are both needed: the secrets are empty here."
  exit 1
fi
keychain="$RUNNER_TEMP/signing-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$RANDOM.keychain-db"
# For the post step, which deletes the keychain when the job ends.
echo "keychain=$keychain" >> "$GITHUB_STATE"
# A failure leaves no keychain, nor the .p12, behind.
fail() {
  rm -f "$RUNNER_TEMP/identity.p12"
  security delete-keychain "$keychain" 2> /dev/null || true
  echo "::error::$1"
  exit 1
}
password=$(openssl rand -base64 24)
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$password" "$keychain"
printf '%s' "$P12" | base64 --decode > "$RUNNER_TEMP/identity.p12" 2> /dev/null \
  || fail "p12 isn't base64: base64 -i identity.p12 | gh secret set DEVELOPER_ID_P12"
security import "$RUNNER_TEMP/identity.p12" -k "$keychain" -P "$P12_PASSWORD" \
  -T /usr/bin/codesign -T /usr/bin/productsign -T /usr/bin/xcodebuild > /dev/null \
  || fail "The .p12 didn't import: is password its export password?"
rm -f "$RUNNER_TEMP/identity.p12"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" > /dev/null
searched=()
while IFS= read -r line; do
  line=${line#"${line%%[![:space:]]*}"}
  line=${line#\"}
  searched+=("${line%\"}")
done < <(security list-keychains -d user)
security list-keychains -d user -s "$keychain" "${searched[@]}"
# Valid for code signing; an installer's identity signs packages,
# which the basic policy judges.
policy=codesigning
case $KIND in *Installer*) policy=basic ;; esac
found=$(security find-identity -v -p "$policy" "$keychain" | grep -F "\"$KIND: " | head -n 1 || true)
if [ -z "$found" ]; then
  # The identities it has, valid or not, each with why it isn't:
  # an expired or untrusted certificate, say.
  security find-identity -p "$policy" "$keychain" || true
  fail "The .p12 has no valid \"$KIND\" identity with its private key; the identities it has are above."
fi
identity=$(awk '{ print $2 }' <<< "$found")
name=$(sed -E 's/^[^"]*"(.*)"[^"]*$/\1/' <<< "$found")
echo "Signing as $name"
{
  echo "keychain=$keychain"
  echo "identity=$identity"
  echo "identity-name=$name"
} >> "$GITHUB_OUTPUT"
