#!/bin/bash
# xcode-test's step: its inputs come in DEVICE, SCHEME, ARGUMENTS,
# ALLOW_SKIPPED and SETTLE_MINUTES. It runs the tests on the first simulator
# whose name holds DEVICE, that Xcode can test on and that boots, then prints
# how many ran, as `xcodebuild -quiet` prints none.
set -euo pipefail

if ! [[ "$SETTLE_MINUTES" =~ ^[1-9][0-9]*$ ]]; then
    echo "::error::settle-minutes must be a positive whole number, not \"$SETTLE_MINUTES\"."
    exit 1
fi
case "$ALLOW_SKIPPED" in
    true | false) ;;
    *)
        echo "::error::allow-skipped must be \"true\" or \"false\", not \"$ALLOW_SKIPPED\"."
        exit 1
        ;;
esac
read -ra arguments <<< "$ARGUMENTS"

# The scheme given, if it is there; or else the one scheme there is, or the
# package's "-Package" scheme, which has every test target when there is more
# than one product.
scheme="$(xcodebuild -list -json 2>/dev/null | python3 -c '
import json, os, sys
listing = json.load(sys.stdin)
schemes = (listing.get("workspace") or listing.get("project") or {}).get("schemes", [])
package = [s for s in schemes if s.endswith("-Package")]
wanted = os.environ["SCHEME"]
if wanted:
    print(wanted if wanted in schemes else "")
else:
    print(schemes[0] if len(schemes) == 1 else package[0] if len(package) == 1 else "")
' || true)"
if [ -z "$scheme" ]; then
    if [ -n "$SCHEME" ]; then
        echo "::error::There is no scheme \"$SCHEME\" here:"
    else
        echo "::error::No scheme given, and there is no one scheme to take:"
    fi
    xcodebuild -list
    exit 1
fi
echo "Scheme: $scheme"

# Whether some runtime disk image is still being copied, mounted or deleted.
unsettled() {
    xcrun simctl runtime list | grep -E '\((Copying|Deleting|Mounting|Staging|Verifying|Processing)\)'
}

# Boots the first simulator named like DEVICE that Xcode can test on, newest
# OS first, and prints its id.
#
# `-showdestinations` lists the simulators this Xcode can test on, each with
# its architecture and OS. `simctl` also lists devices it can't, such as a
# watch model the selected Xcode has no architecture for. Even a listed one
# can have a runtime that isn't loaded: Xcode then sees "watchOS Simulator
# (null)" and runs nothing. Booting loads it, or fails.
#
# The newest OS goes first because the older runtime is the one an image
# repairs: Xcode can list a watch on watchOS 27.0 ahead of one on 27.2, and
# 27.0 be unloaded before the tests run.
boot() {
    local line id booted
    xcodebuild -showdestinations -scheme "$scheme" 2>/dev/null |
        sed '/Ineligible destinations/,$d' |
        grep -F "name:" |
        grep -E "platform:[A-Za-z]+ Simulator, arch:arm64, id:[0-9A-F-]+, OS:[0-9.]+, name:" |
        grep -F -- "$DEVICE" |
        awk '{ match($0, /OS:[0-9.]+/); print substr($0, RSTART + 3, RLENGTH - 3), $0 }' |
        sort -s -k1,1Vr |
        cut -d' ' -f2- |
        while IFS= read -r line; do
            id="$(echo "$line" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | head -n 1)"
            if booted="$(xcrun simctl bootstatus "$id" -b 2>&1)"; then
                echo "Simulator: $line" >&2
                echo "$id"
                return
            fi
            echo "Could not boot: $line" >&2
            echo "$booted" | tail -3 >&2
        done
}

# An image can have a runtime Xcode can't use: asking for destinations then
# starts a repair, a new image "Copying" and the old one "Deleting", and until
# it is done no simulator of it boots. So each try waits for the images to
# settle first.
#
# The repair can also start once a simulator has booted on the old image, and
# unload it under the simulator: Xcode then sees "Simulator (null)" and runs
# nothing, or no longer finds the simulator it was just given ("Unable to find
# a destination matching"). That is tried again the same way; a test that
# fails is not.
results="$RUNNER_TEMP/xcode-test-$$.xcresult"
output="$RUNNER_TEMP/xcode-test-$$.log"
deadline=$((SECONDS + SETTLE_MINUTES * 60))
while :; do
    while [ "$SECONDS" -lt "$deadline" ] && images="$(unsettled)"; do
        echo "Waiting for runtime disk images to settle:"
        echo "$images"
        sleep 15
    done

    udid="$(boot || true)"
    if [ -z "$udid" ]; then
        if [ "$SECONDS" -ge "$deadline" ]; then
            echo "::error::No simulator named like \"$DEVICE\" that Xcode can test on and that boots:"
            xcrun simctl list devices available
            xcrun simctl list runtimes
            xcrun simctl runtime list
            exit 1
        fi
        echo "No simulator named like \"$DEVICE\" booted; trying again."
        sleep 15
        continue
    fi

    rm -rf "$results"
    status=0
    xcodebuild test -quiet -scheme "$scheme" -destination "id=$udid,arch=arm64" \
        -resultBundlePath "$results" ${arguments[@]+"${arguments[@]}"} 2>&1 | tee "$output" || status=$?
    if [ "$status" -ne 0 ] && grep -qE "Simulator \(null\)|Unable to find a destination matching" "$output" &&
        [ "$SECONDS" -lt "$deadline" ]; then
        echo "The simulator's runtime was unloaded before the tests ran; trying again."
        xcrun simctl runtime list
        sleep 15
        continue
    fi
    break
done
rm -f "$output"
echo "result-bundle=$results" >> "$GITHUB_OUTPUT"

if [ ! -d "$results" ]; then
    echo "::error::xcodebuild test failed ($status) before any test ran: a build error, in the log above."
    exit "$status"
fi

# The counts, and each failure's message, which `-quiet` leaves out.
counted=0
xcrun xcresulttool get test-results summary --path "$results" --compact | python3 -c '
import json, os, sys
summary = json.load(sys.stdin)
total, passed = summary["totalTestCount"], summary["passedTests"]
skipped, failed = summary["skippedTests"], summary["failedTests"]
with open(os.environ["GITHUB_OUTPUT"], "a") as output:
    for name, value in (("total", total), ("passed", passed), ("skipped", skipped), ("failed", failed)):
        output.write(f"{name}={value}\n")
print(f"{total} tests: {passed} passed, {skipped} skipped, {failed} failed")
for failure in summary.get("testFailures", []):
    name, text = failure.get("testName"), failure.get("failureText")
    print(f"::error::{name}: {text}")
if total == 0:
    print("::error::No test ran.")
    sys.exit(1)
if skipped > 0 and os.environ["ALLOW_SKIPPED"] != "true":
    print("::error::Some tests were skipped; allow-skipped: \"true\" passes that.")
    sys.exit(1)
' || counted=$?
if [ "$status" -ne 0 ]; then
    exit "$status"
fi
exit "$counted"
