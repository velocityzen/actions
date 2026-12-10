# velocityzen/actions

GitHub Actions shared by velocityzen's apps and packages. Pin each by
commit, as every action is pinned:

```yaml
uses: velocityzen/actions/notarize@<commit sha> # v1
```

## Swift

- **`setup-swift`**: installs `swift-version` (`"6.4"`, the latest 6.4.x,
  or `"6.4.2"`) with a pinned, checked swiftly, on macOS and on Linux
  x86_64 and arm64. A `swift:` container has Swift already.
- **`swift-test`**: runs `swift test` with `arguments`; when it fails, it
  shows each issue a test recorded at the end. `retry-on` runs it again,
  up to 3 times, when it crashes with that text and no test failed.
- **`swift-sdk`**: installs an SDK bundle, such as the Static Linux or
  Android SDK, from `url` once its `sha256` checks out. It must be for the
  toolchain's exact version.

```yaml
- uses: velocityzen/actions/setup-swift@<sha> # v1
  with:
    swift-version: "6.4"
- uses: velocityzen/actions/swift-test@<sha> # v1
  with:
    arguments: --parallel
```

### Nightly runs

A reusable workflow running the tests with Hegel's nightly profile, on macOS
and on Linux x86_64 and arm64, and optionally under the thread sanitizer.
The caller sets when:

```yaml
on:
  schedule:
    - cron: "23 5 * * *"
  workflow_dispatch:
permissions:
  contents: read
jobs:
  nightly:
    uses: velocityzen/actions/.github/workflows/swift-nightly.yml@<sha> # v1
    with:
      arguments: --filter PropertyTests
      scale: "20"
```

Its inputs: `swift-version`, `arguments`, `scale`
(`HEGEL_TEST_CASES_SCALE`), `working-directory`, `macos-runner`, `xcode`,
`linux`, `linux-arm64`, `arm64-arguments`, `thread-sanitizer`,
`thread-sanitizer-arguments`, `retry-on` and `timeout-minutes`.

## Signing and notarizing on macOS

The secrets, the same names in every repository:

| Secret | Holds |
|---|---|
| `DEVELOPER_ID_P12` | the Developer ID Application `.p12`, in base64 |
| `DEVELOPER_ID_P12_PASSWORD` | its export password |
| `NOTARY_KEY` | an App Store Connect API key's `AuthKey_….p8`, its text or in base64 |
| `NOTARY_KEY_ID` | that key's ID |
| `NOTARY_ISSUER` | the issuer ID |

```bash
base64 -i DeveloperID.p12 | gh secret set DEVELOPER_ID_P12
gh secret set DEVELOPER_ID_P12_PASSWORD
base64 -i AuthKey_KEYID.p8 | gh secret set NOTARY_KEY
gh secret set NOTARY_KEY_ID
gh secret set NOTARY_ISSUER
```

- **`macos-keychain`**: imports the `.p12` into a keychain of its own;
  outputs `keychain`, `identity` (its SHA-1) and `identity-name`.
- **`codesign`**: signs `paths`, nested code first, with the hardened
  runtime and a timestamp; `identifier` for a bare binary.
- **`notarize`**: notarizes a `.app`, `.dmg`, `.pkg`, `.zip` or bare binary
  with the API key, staples what can be stapled and checks Gatekeeper.

```yaml
- id: keychain
  uses: velocityzen/actions/macos-keychain@<sha> # v1
  with:
    p12: ${{ secrets.DEVELOPER_ID_P12 }}
    password: ${{ secrets.DEVELOPER_ID_P12_PASSWORD }}
- uses: velocityzen/actions/codesign@<sha> # v1
  with:
    paths: bin/runners
    identity: ${{ steps.keychain.outputs.identity }}
    keychain: ${{ steps.keychain.outputs.keychain }}
    identifier: com.2dubs.runners
- uses: velocityzen/actions/notarize@<sha> # v1
  with:
    path: bin/runners
    key: ${{ secrets.NOTARY_KEY }}
    key-id: ${{ secrets.NOTARY_KEY_ID }}
    issuer: ${{ secrets.NOTARY_ISSUER }}
- if: always()
  env:
    KEYCHAIN: ${{ steps.keychain.outputs.keychain }}
  run: if [ -n "$KEYCHAIN" ]; then security delete-keychain "$KEYCHAIN"; fi
```

Keep the secrets out of jobs that run the repository's code: sign in a job
of its own that checks nothing out.

### DMG

**`dmg`** makes an app's DMG with a pinned [dmgs](https://github.com/velocityzen/dmgs):
the app beside a link to Applications, over `background`, named for the app.
Sign it with `codesign` (`options: ""`), then notarize it, which staples it.
The app's and background's paths can't have a space yet.

```yaml
- id: dmg
  uses: velocityzen/actions/dmg@<sha> # v1
  with:
    app: build/Plays.app
    background: resources/macos/dmg-background.tiff
    icon-size: "128"
- uses: velocityzen/actions/codesign@<sha> # v1
  with:
    paths: ${{ steps.dmg.outputs.path }}
    identity: ${{ steps.keychain.outputs.identity }}
    keychain: ${{ steps.keychain.outputs.keychain }}
    options: ""
```

## Releases

- **`release-notes`**: checks `release.md` is there and not blank;
  `required: "false"` makes a missing one a notice and `found` false, for a
  tag that releases nothing.
- **`github-release`**: releases `tag` with `files` (a path or glob a line)
  and `release.md` as its notes. `checksums: "true"` adds a `.sha256` beside
  each file; `attest: "true"` attests their build provenance. A tag with a
  `-` is a pre-release. `existing` is `fail`, `skip` or `upload`, for a tag
  released already; `remove-notes: "true"` removes `release.md` from the
  default branch afterwards, unless it has changed since.

```yaml
permissions:
  contents: write
steps:
  - uses: actions/checkout@<sha> # v7
    with:
      persist-credentials: false
  - uses: velocityzen/actions/release-notes@<sha> # v1
  - uses: actions/download-artifact@<sha> # v8
    with:
      path: dist
      merge-multiple: true
  - uses: velocityzen/actions/github-release@<sha> # v1
    with:
      tag: ${{ github.ref_name }}
      files: dist/*
      checksums: "true"
```

## zizmor

A reusable workflow: when a push or pull request changes `.github`, zizmor
audits the workflows and actions, and its findings fail the job.

```yaml
jobs:
  zizmor:
    uses: velocityzen/actions/.github/workflows/zizmor.yml@<sha> # v1
  build:
    needs: zizmor
```
