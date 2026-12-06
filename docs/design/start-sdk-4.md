# Design: move the StartOS packages from start-sdk 2.0.9 to 4.1.0

- **Status:** draft
- **Applies to:** this package first, then `sovereign-swap-client-startos`, `shulcrum-startos` and
  `shrike-startos`, one at a time, in that order.

## Problem

All four packages pin `@start9labs/start-sdk` 2.0.9. Its dependency tree carries 13 open security
advisories on each repo where Dependabot reports them (a critical `cross-spawn` and `brace-expansion`, `minimatch` and `js-yaml` through
the ESLint chain, `fast-xml-parser`, and the exactly pinned `zod`). `npm audit fix` cannot clear them,
because they sit inside the SDK's own dependency ranges. Packages built on 2.0.9 also miss fixes that
matter to running services: a daemon that captures one stream and fills the other hangs (fixed in
4.1.0), and `ready` checks grow in memory every time they run (fixed in 4.0.0).

## Approach

Move straight to 4.1.0, the current release. 4.1.0 requires StartOS 0.4.2 or newer, and every node we
run is on 0.4.2.1. Nothing is gained by stopping at 3.x: each step breaks the same files.

### Changes every package gets

1. **package.json.** `@start9labs/start-sdk` `4.1.0`, exact. The SDK now ships TypeScript, Prettier,
   ESLint, `@types/node` and `ncc`, so `devDependencies`, the `build`/`check`/`prettier` scripts and
   the inline `prettier` block go. A `.prettierrc` points at
   `@start9labs/start-sdk/prettier.config.json` (the same four settings we already use, so no
   reformatting).
2. **The one advisory left.** 4.1.0 still pins `fast-xml-parser` `~5.7`, which has two moderate
   advisories fixed in 5.12.1. An `overrides` entry lifts it to `^5.12.1`. The SDK uses it only for XML
   file models, which none of these packages has. With it, `npm audit` reports 0 vulnerabilities.
3. **File models keep every field they should.** From 3.0 a `z.object` shape deletes any key it does
   not declare on the next `merge()`. Each shape is decided on its own: `z.looseObject`, at every
   nesting level, where the file holds keys this package does not own; a strict object where dropping
   unknown keys is the intent. The reason is written next to the shape.
4. **Dependencies leave the manifest.** `setupManifest` no longer takes `dependencies`. They are built
   once with `sdk.Dependencies.of()` (empty for a package with none) and passed to `buildManifest`
   and `setupInit`.
5. **Action results name `launchable`.** A `single` result value now requires `launchable`; `false`
   wherever a value is not a link.
6. **CI.** `start-cli` moves from 2.0.0 to 2.8.0. Its release is now signed by `start9` and a second
   Start9 developer key (`B416C0E67B9DF3F1718480AE7CFFDA41CA66056A`) in place of the old second signer.
   The new fingerprint was checked against the keyserver and the signer's GitHub account before it was
   pinned. Both signatures stay required. The build step `make javascript/index.js` now also runs the
   SDK's lint and writes formatting. CI keeps its own `prettier --check`, so unformatted code still
   fails instead of being silently fixed in the runner. `init-workspace`, used for a Dependabot build
   with no signing key, now also writes `.agents/` and `.claude/`; the cleanup removes them with the
   rest.
7. **No behaviour change in the release.** Each package's first SDK 4 release changes the SDK and
   nothing else, with a release note saying so. The version gets a new downstream revision (`:N+1`).

### Per package

- **This relay.** The smallest: one file model (`settings.json`, fully modelled, `.strip()` on
  purpose, so it stays a strict object), one plain-`ws` binding with `addSsl: null`, no dependencies,
  no `exec`. A trial migration found exactly three type errors: the manifest's `dependencies: {}`, the
  missing third argument to `buildManifest`, and `launchable` in the status action's results. With
  those fixed, types, the SDK lint and formatting pass and `npm audit` reports 0.
- **Client.** `settings.json` is the daemon's own config and also carries values that the daemon and
  the web app write. Today the shape ends in `.strip()`. Before the move, the key set of each node's
  live file is compared against the shape; any key the shape does not list decides between
  `looseObject` and adding the key.
- **Shulcrum.** `fulcrum.conf` stays strict. Its shape keeps `rpcuser`/`rpcpassword` out by
  construction (Fulcrum refuses them next to `rpccookie`), and a loose shape would keep a stale
  credential in the file. The live file's key set is compared against the shape first, so nothing the
  package does want is dropped. Dependencies move to
  `dependencies.ts` with `sdk.Dependency.required` and are passed to `buildManifest` and
  `setupInit`. The node mount is `readonly: true`, which is now enforced: correct, because Shulcrum
  only reads the cookie. `addSsl.auth` (null today) moves to `proxy`. The `bitcoin-core-startos`
  dependency is pinned by commit to a package built on an older SDK; its typings are checked against
  4.1.0, and the pin moves to a 4.x build if they conflict.
- **Shrike.** `shrike.json` is Shrike's own config, merged into rather than written, so **it must
  become `z.looseObject`**, otherwise the wallet's own settings would be deleted on the next start.
  `store.yaml` is the package's own file; it becomes strict, and the stale `user`/`password` keys
  that its comment says are kept but ignored are dropped on the first write. That drop is expected
  and listed in the test. Dependencies move to `dependencies.ts` as for
  Shulcrum, with the `tor-startos` pin checked the same way.

## Alternatives considered

- **Stay on 2.0.9 and override the vulnerable packages.** `zod` is pinned exactly and the ESLint chain
  is nested inside the SDK's ranges. Overrides that far outside the SDK's own constraints build a
  package nobody has tested, and they leave the runtime fixes out.
- **3.1.1 first, 4.1.0 later.** Two migrations instead of one. The 4.0 changes that affect us
  (health-check `waiting`, `addSsl.auth`) are small.
- **All four packages in one change.** One bad release would take down every service at once. One
  package at a time, smallest first, keeps the blast radius to one service.

## Risks

- **A config file loses fields.** This is the one silent failure, and the reason for the looseObject
  rule. Every package's test (below) compares the key set of each file before and after.
- **A node refuses the package.** 4.1.0 writes a minimum StartOS of 0.4.2. All nodes are on 0.4.2.1,
  checked before each install.
- **The way back.** Every version's `down` migration is `IMPOSSIBLE`, so the older s9pk cannot simply
  be reinstalled. The way back is a revert of the pull request, released as the next revision, built
  on 2.0.9 again. On the relay this is tried once, from the CI build, before the other packages move.
- **New signer key.** If `start-cli` is re-signed later, CI fails closed on the pinned fingerprints;
  that is the intended behaviour.

## Test plan

Per package, in order, before its pull request merges:

1. CI green: types, lint, formatting, workflows parse, `npm audit` 0, the s9pk builds.
2. On a node, record the package's file models (key names only, never values) and the service health.
3. Install the pull request's CI build on that node over the running 2.0.9 build.
4. The service starts and its health checks pass. Every key recorded in step 2 is still present,
   except a drop this note lists in advance.
   Every action opens its form with the stored values.
5. Package-specific: the relay serves its NIP-11 document and a client connects; the client reaches
   both nodes and both relays, engine on; Shulcrum serves Electrum and the sync progress; Shrike opens
   its web desktop and connects to Shulcrum.
6. Relay only: build the 2.0.9 code at the new revision number and install it over the 4.1.0 build
   (a same-version reinstall), then the 4.1.0 build again. This proves the way back without a
   release.

Then tag, install the signed release on every node that runs the package, and repeat step 4 there.
