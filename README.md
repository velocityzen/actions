# velocityzen/actions

GitHub Actions shared by velocityzen's apps and packages. Pin each by
commit, as every action is pinned:

```yaml
uses: velocityzen/actions/notarize@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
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
- **`xcode-test`**: runs `xcodebuild test` on the first simulator whose
  name holds `device`, newest OS first. It waits for the runtimes to
  settle. If a runtime unloads before the tests run, it tries again. If a
  test fails, no test runs, or a test is skipped, the step fails. Set
  `allow-skipped: "true"` to pass skips. Empty `scheme` takes the
  package's `-Package` scheme. It outputs `total`, `passed`, `skipped`,
  `failed` and `result-bundle`.

```yaml
simulators:
  runs-on: xcode-27
  strategy:
    fail-fast: false
    matrix:
      device: [iPhone, Apple TV, Apple Watch, Apple Vision]
  env:
    DEVELOPER_DIR: /Applications/Xcode_27.1.app/Contents/Developer
  steps:
    - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      with:
        persist-credentials: false
    - uses: velocityzen/actions/xcode-test@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
      with:
        device: ${{ matrix.device }}
```

To give the tests on a simulator a variable, start its name with
`TEST_RUNNER_`. xcodebuild passes only those, without the prefix.

```yaml
- uses: velocityzen/actions/setup-swift@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    swift-version: "6.4"
- uses: velocityzen/actions/swift-test@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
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
    uses: velocityzen/actions/.github/workflows/swift-nightly.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
    with:
      arguments: --filter PropertyTests
      scale: "20"
```

Its inputs: `swift-version`, `arguments`, `scale`
(`HEGEL_TEST_CASES_SCALE`), `working-directory`, `macos-runner`, `xcode`,
`linux`, `linux-arm64`, `arm64-arguments`, `thread-sanitizer`,
`thread-sanitizer-arguments`, `retry-on` and `timeout-minutes`.

### Benchmarks

A reusable workflow running a package's
[benchmarks](https://github.com/ordo-one/benchmark) on macOS, on this commit
and on the commit it compares with: a pull request's base, or the commit a
push went on top of. Every metric's change goes in the run's summary. If a
metric regresses past its threshold, the run fails. Give wall-clock time an
empty threshold, `BenchmarkThresholds()`, because the plugin checks a metric
with no threshold against its default ones. If there is no commit to
compare with, or that commit has no benchmarks, the run reports this
commit's results alone.

```yaml
on:
  push:
    branches: [main]
  pull_request:
permissions:
  contents: read
jobs:
  benchmarks:
    uses: velocityzen/actions/.github/workflows/swift-benchmarks.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
    with:
      macos-runner: xcode-27
      xcode: /Applications/Xcode_27.1.app
```

Its inputs: `swift-version`, `working-directory` (the benchmarks' package,
`Benchmarks` by default), `base` (a commit or ref to compare with instead),
`macos-runner`, `xcode` and `timeout-minutes`.

## Node

- **`setup-npm`**: installs `node-version` with npm's cache, then runs
  `npm ci`. `install` adds packages without saving them, such as the
  oldest peer dependencies.
- **`npm-run`**: runs `scripts`, npm scripts one a line, in order, and stops
  at the first that fails. The scripts get an empty standard input.
  `unchanged-paths` names paths the scripts must leave as committed, such as
  a docs folder that a script makes. If the scripts change one, the step
  fails.

### CI

A reusable workflow that runs `npm ci` and the package's scripts on each
Node version, with read-only permissions and pinned actions:

```yaml
on:
  push:
    branches: [main]
  pull_request:
permissions:
  contents: read
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true
jobs:
  zizmor:
    uses: velocityzen/actions/.github/workflows/zizmor.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  ci:
    needs: zizmor
    uses: velocityzen/actions/.github/workflows/node-ci.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
    with:
      peer-floor: fp-ts@2.16.0 io-ts@2.2.20
      peer-floor-scripts: test:unit
```

Its inputs:

| Input | Default |
|---|---|
| `node-versions` | `["22.x", "24.x", "26.x"]` |
| `scripts` | `compile`, `format`, `lint`, `build`, `check:package`, `test` |
| `unchanged-paths` | none |
| `peer-floor` | none, which skips the job |
| `peer-floor-node-version` | `22.x` |
| `peer-floor-scripts` | `test` |
| `working-directory` | `.` |
| `timeout-minutes` | `20` |

The peer floor job installs the oldest peer dependencies over the lock
file. Then it runs `peer-floor-scripts` once, on the oldest Node version.

### Nightly runs

A reusable workflow that runs the property tests with `PROPERTY_TESTS`
set to `nightly`. The package's test setup reads it to use Hegel's
randomized settings in place of the derandomized `ci` ones. The caller sets
when:

```yaml
on:
  schedule:
    - cron: "17 3 * * *"
  workflow_dispatch:
permissions:
  contents: read
jobs:
  nightly:
    uses: velocityzen/actions/.github/workflows/node-nightly.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
    with:
      scripts: |
        test:props
        test:fuzz:nightly
```

Its inputs: `node-version` (`24.x`), `scripts` (`test:props`),
`working-directory` and `timeout-minutes`. A script sets its other
settings itself, such as `"test:fuzz:nightly": "FUZZ_CASES=3000 vitest run
--project fuzz"`.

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

- **`signing-secrets`**: whether a release can be signed: `sign` is
  `"true"` when all five are set, `"false"` with a warning when none is,
  and some of them is an error, as is none with `required: "true"`. Pass
  whether each is set, never its value.
- **`macos-keychain`**: imports the `.p12` into a keychain of its own. It
  outputs `keychain`, `identity` (its SHA-1) and `identity-name`. When the
  job ends, passed or failed, it deletes the keychain.
- **`codesign`**: signs `paths`, nested code first, with the hardened
  runtime and a timestamp. Set `identifier` for a bare binary. If you give
  `notary-key`, `notary-key-id` and `notary-issuer`, it then notarizes the
  last path, as `notarize` does.
- **`notarize`**: notarizes a `.app`, `.dmg`, `.pkg`, `.zip` or bare binary
  with the API key, staples what can be stapled and checks Gatekeeper.
  Use it for what you did not sign with `codesign` or `xcode-archive`.

```yaml
- id: secrets
  uses: velocityzen/actions/signing-secrets@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    developer-id-p12: ${{ secrets.DEVELOPER_ID_P12 != '' }}
    developer-id-p12-password: ${{ secrets.DEVELOPER_ID_P12_PASSWORD != '' }}
    notary-key: ${{ secrets.NOTARY_KEY != '' }}
    notary-key-id: ${{ secrets.NOTARY_KEY_ID != '' }}
    notary-issuer: ${{ secrets.NOTARY_ISSUER != '' }}
```

In the signing job, run only `if: needs.<job>.outputs.sign == 'true'`:

```yaml
- id: keychain
  uses: velocityzen/actions/macos-keychain@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    p12: ${{ secrets.DEVELOPER_ID_P12 }}
    password: ${{ secrets.DEVELOPER_ID_P12_PASSWORD }}
- uses: velocityzen/actions/codesign@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    paths: bin/runners
    identity: ${{ steps.keychain.outputs.identity }}
    keychain: ${{ steps.keychain.outputs.keychain }}
    identifier: com.2dubs.runners
    notary-key: ${{ secrets.NOTARY_KEY }}
    notary-key-id: ${{ secrets.NOTARY_KEY_ID }}
    notary-issuer: ${{ secrets.NOTARY_ISSUER }}
```

From v1.5.0, `macos-keychain` deletes the keychain itself, so the
`security delete-keychain` step that older workflows have is not needed.
If such a step stays, `macos-keychain` finds the keychain gone and does
nothing.

Keep the secrets out of jobs that run the repository's code: sign in a job
of its own that checks nothing out.

### Xcode archive

**`xcode-archive`** archives `scheme`'s app, signed with the Developer ID
as it's built, and exports it for `developer-id`, as Product > Archive and
Distribute App do. Run it after `macos-keychain`, so xcodebuild finds the
identity. `version` sets `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`,
such as a tag's, and empty keeps the project's. `export-options` takes an
`ExportOptions.plist`, and empty writes one from `team-id`.
`build-settings` adds settings, one `NAME=value` a line, and `clean:
"true"` cleans first. If you give `notary-key`, `notary-key-id` and
`notary-issuer`, it notarizes and staples the app. It outputs `app`, the
exported `.app`, and `archive`.

```yaml
- id: app
  uses: velocityzen/actions/xcode-archive@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    project: Wool.xcodeproj
    scheme: Wool
    team-id: AEYF632Y3N
    version: ${{ github.event_name == 'push' && github.ref_name || '' }}
    notary-key: ${{ secrets.NOTARY_KEY }}
    notary-key-id: ${{ secrets.NOTARY_KEY_ID }}
    notary-issuer: ${{ secrets.NOTARY_ISSUER }}
```

### DMG

**`dmg`** makes an app's DMG with a pinned [dmgs](https://github.com/velocityzen/dmgs):
the app beside a link to Applications, over `background`, named for the app.
Sign and notarize it with `codesign`, with `options: ""` and the notary
key.
The app's and background's paths can't have a space yet.

```yaml
- id: dmg
  uses: velocityzen/actions/dmg@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    app: build/Plays.app
    background: resources/macos/dmg-background.tiff
    icon-size: "128"
- uses: velocityzen/actions/codesign@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  with:
    paths: ${{ steps.dmg.outputs.path }}
    identity: ${{ steps.keychain.outputs.identity }}
    keychain: ${{ steps.keychain.outputs.keychain }}
    options: ""
    notary-key: ${{ secrets.NOTARY_KEY }}
    notary-key-id: ${{ secrets.NOTARY_KEY_ID }}
    notary-issuer: ${{ secrets.NOTARY_ISSUER }}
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
  - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
    with:
      persist-credentials: false
  - uses: velocityzen/actions/release-notes@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  - uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2
    with:
      path: dist
      merge-multiple: true
  - uses: velocityzen/actions/github-release@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
    with:
      tag: ${{ github.ref_name }}
      files: dist/*
      checksums: "true"
```

## Sparkle

- **`sparkle-sign`**: signs an update, the stapled `.dmg`, `.zip` or
  `.tar.*`, with `private-key`, with `sign_update` from a pinned, checked
  Sparkle release, on macOS; outputs `signature` and `length`. Given `app`,
  it checks the signature with the app's `SUPublicEDKey` and outputs its
  `version`, `short-version` and `minimum-system-version`.
- **`sparkle-appcast`**: adds the update's item to `appcast`
  (`docs/appcast.xml`), newest first, then commits and pushes it to the
  branch checked out, with anything staged, on top if the branch moved. A
  version listed already is an error. The job needs `contents: write`.
  `release-notes` is a Markdown file, such as `release.md`. Its text goes
  in the item as `<description sparkle:format="markdown">`, the release
  notes for the update window. A `]]>` in the notes is split, so it cannot
  end their CDATA section early.

The key stays in the login keychain, where Sparkle's `generate_keys` puts
it; its private half is the `SPARKLE_PRIVATE_KEY` secret:

```bash
generate_keys --account com.2dubs.app -x key && gh secret set SPARKLE_PRIVATE_KEY < key && rm key
```

```yaml
build:
  outputs:
    signature: ${{ steps.sparkle.outputs.signature }}
    length: ${{ steps.sparkle.outputs.length }}
    version: ${{ steps.sparkle.outputs.version }}
    short-version: ${{ steps.sparkle.outputs.short-version }}
    minimum-system-version: ${{ steps.sparkle.outputs.minimum-system-version }}
  steps:
    # … once the DMG is notarized:
    - id: sparkle
      uses: velocityzen/actions/sparkle-sign@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
      with:
        path: ${{ steps.dmg.outputs.path }}
        private-key: ${{ secrets.SPARKLE_PRIVATE_KEY }}
        app: build/App.app
publish:
  needs: build
  permissions:
    contents: write
  steps:
    # … in the tag's checkout, before github-release removes release.md:
    - run: cp release.md "$RUNNER_TEMP/release.md"
    # … once released:
    - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      with:
        ref: main
        persist-credentials: false
    - uses: velocityzen/actions/sparkle-appcast@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
      with:
        url: https://github.com/${{ github.repository }}/releases/download/${{ github.ref_name }}/App.dmg
        signature: ${{ needs.build.outputs.signature }}
        length: ${{ needs.build.outputs.length }}
        version: ${{ needs.build.outputs.version }}
        short-version: ${{ needs.build.outputs.short-version }}
        minimum-system-version: ${{ needs.build.outputs.minimum-system-version }}
        release-notes: ${{ runner.temp }}/release.md
```

Copy `release.md` out of the workspace before the checkout of main. That
checkout replaces the workspace, and main has no `release.md` after
`github-release` removes it with `remove-notes: "true"`.

## zizmor

A reusable workflow: when a push or pull request changes `.github`, zizmor
audits the workflows and actions, and its findings fail the job.

```yaml
jobs:
  zizmor:
    uses: velocityzen/actions/.github/workflows/zizmor.yml@2c9692c9cc281d73291483a8af2f604a2e28e5f3 # v1.5.0
  build:
    needs: zizmor
```
