#!/bin/bash
# Notarizes TARGET with an App Store Connect API key, waits for Apple,
# staples the ticket to what can hold one and checks that Gatekeeper accepts
# it. Its inputs come in TARGET, NOTARY_KEY, NOTARY_KEY_ID, NOTARY_ISSUER,
# STAPLE and TIMEOUT, and it writes the submission's id to GITHUB_OUTPUT.
# notarize runs it, and so do codesign and xcode-archive when they are given
# the key.
set -euo pipefail

if [ "$RUNNER_OS" != macOS ]; then
    echo "::error::notarytool is macOS's; this runner is $RUNNER_OS."
    exit 1
fi
if [ -z "$NOTARY_KEY" ] || [ -z "$NOTARY_KEY_ID" ] || [ -z "$NOTARY_ISSUER" ]; then
    echo "::error::The API key, its ID and its issuer are all needed: some of the secrets are empty here."
    exit 1
fi
if [ ! -e "$TARGET" ]; then
    echo "::error::There's nothing at $TARGET to notarize."
    exit 1
fi

# The key is on disk only while this runs.
key="$RUNNER_TEMP/notary-$$-$RANDOM.p8"
trap 'rm -f "$key"' EXIT
(umask 077 && : > "$key")
if grep -q 'BEGIN PRIVATE KEY' <<< "$NOTARY_KEY"; then
    printf '%s\n' "$NOTARY_KEY" > "$key"
else
    printf '%s' "$NOTARY_KEY" | base64 --decode > "$key" 2> /dev/null || true
fi
if ! openssl pkey -in "$key" -noout 2> /dev/null; then
    echo "::error::The key isn't a .p8's text, nor a .p8 in base64: base64 -i AuthKey_KEYID.p8 | gh secret set NOTARY_KEY"
    exit 1
fi
auth=(--key "$key" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")

# notarytool takes a .dmg, .pkg or .zip: anything else goes in a zip.
case "$TARGET" in
    *.dmg | *.pkg | *.zip) submitted=$TARGET ;;
    *)
        # A folder, as a .app, is zipped by its name; a file as itself.
        submitted="$RUNNER_TEMP/$(basename "$TARGET").zip"
        kept=()
        if [ -d "$TARGET" ]; then kept=(--keepParent); fi
        ditto -c -k --norsrc --noextattr ${kept[@]+"${kept[@]}"} "$TARGET" "$submitted"
        ;;
esac
result=$(mktemp "$RUNNER_TEMP/notary-result-XXXXXX")
xcrun notarytool submit "$submitted" "${auth[@]}" \
    --wait --timeout "$TIMEOUT" --output-format json > "$result" || true
cat "$result"
id=$(jq -r '.id // empty' "$result" 2> /dev/null || true)
status=$(jq -r '.status // empty' "$result" 2> /dev/null || true)
rm -f "$result"
echo "id=$id" >> "$GITHUB_OUTPUT"
if [ "$status" != Accepted ]; then
    if [ -n "$id" ]; then xcrun notarytool log "$id" "${auth[@]}" || true; fi
    echo "::error title=Not notarized::Notarization of $TARGET ended with \"${status:-no status}\"."
    exit 1
fi

# A bare binary or a zip holds no ticket: Gatekeeper looks it up online.
case "$TARGET" in
    *.app | *.app/) kind=exec ;;
    *.dmg) kind=open ;;
    *.pkg) kind=install ;;
    *.zip) exit 0 ;;
    *) kind=binary ;;
esac
if [ "$kind" != binary ] && [ "$STAPLE" = true ]; then
    xcrun stapler staple "$TARGET"
    xcrun stapler validate "$TARGET"
fi
case $kind in
    exec) assessed=(--type exec) ;;
    open) assessed=(--type open --context context:primary-signature) ;;
    *) assessed=(--type install) ;;
esac
spctl --assess "${assessed[@]}" --verbose=2 "$TARGET" \
    || echo "::warning::Notarized, but Gatekeeper doesn't accept $TARGET yet."
