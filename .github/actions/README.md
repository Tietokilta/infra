# Shared CI actions

Composite actions for Tietokilta's repositories. They run as steps inside the
caller's own job, so the caller keeps its job names (required checks),
`environment`, `concurrency`, `permissions` and any extra steps. Composite
actions cannot read `secrets`; pass them as inputs.

**The cache save rule** lives here and in no caller: caches are restored
everywhere and saved only when

```text
github.event_name == 'push' && github.ref == format('refs/heads/{0}', github.event.repository.default_branch)
```

Pull request cache entries are visible to that pull request alone and would
only evict the default branch's.

## Using them

Pin by full commit SHA with a `# main` comment. There are no tags or releases:

```yaml
- uses: Tietokilta/infra/.github/actions/setup-pnpm@<40-character sha> # main
```

The comment matters. Renovate skips a bare SHA; with `# main` it tracks the
branch and proposes digest updates. Add this rule to the caller's
`renovate.json`, after any rule that disables automerge for GitHub Actions
(later rules win):

```json
{
  "description": "Shared CI actions from Tietokilta/infra: one weekly PR, merged when this repo's checks pass",
  "matchManagers": ["github-actions"],
  "matchPackageNames": ["Tietokilta/infra"],
  "matchUpdateTypes": ["digest"],
  "groupName": "Tietokilta/infra actions",
  "schedule": ["before 4am on monday"],
  "automerge": true
}
```

The infra `main` branch moves weekly for unrelated reasons, so expect one such
PR per week. Inputs stay backward compatible: new inputs are added, deprecated
ones warn with `::warning::` before removal. A changed cache key costs one cold
run.

Actions used inside these are SHA-pinned here and updated by infra's Renovate.

**Tests:** `.github/workflows/actions.yml` lints the actions, runs the deploy
wait against a local server and smoke-tests each setup action. The Azure login
and deploy steps are exercised by `build-status.yaml`, which uses
`deploy-azure` from the same commit and deploys the status app whenever a
change here reaches `main`.

## `setup-nix`

Installs Nix with `nixbuild/nix-quick-install-action` and restores the Nix
store with `nix-community/cache-nix-action`. The store is saved in that
action's post step, at the end of the job, under the save rule.

| Input | Default | Purpose |
| --- | --- | --- |
| `cache` | `store` | `store`: whole store. `gc-roots`: only paths reachable from GC roots made during the job (such as `nix build .#deps --out-link deps`), so dependencies only. `off`: no cache. |
| `cache-prefix` | `nix` | Key prefix. Use distinct prefixes for jobs that build different things. |
| `cache-key-hash` | hash of `**/*.nix`, `**/flake.lock` | Hash in the primary key, such as `${{ hashFiles('flake.nix', 'flake.lock', 'Cargo.lock') }}` |
| `gc-max-store-size` | empty | With `cache: store`, GC down to this size before saving, such as `1G` |
| `save` | `true` | `false` to only restore (all but one matrix job) |
| `extra-conf` | empty | Extra `nix.conf` lines |

| Output | |
| --- | --- |
| `cache-hit-primary` | `true` when the primary key matched exactly |
| `primary-key` | The primary key |

## `setup-pnpm`

Installs pnpm (`pnpm/action-setup`, version from `packageManager`) and Node.js
(`actions/setup-node`), restores the pnpm store with `restore-keys`, runs
`pnpm install --frozen-lockfile`, and saves the store right after the install
under the save rule.

| Input | Default | Purpose |
| --- | --- | --- |
| `working-directory` | `.` | Directory of the package |
| `node-version-file` | `package.json` | Relative to `working-directory`. `package.json` reads `devEngines.runtime`, then `engines.node`; or `.nvmrc` |
| `install` | `true` | Run `pnpm install --frozen-lockfile` |
| `save` | `true` | `false` to only restore (all but one matrix job) |

| Output | |
| --- | --- |
| `store-path` | Path of the pnpm store |
| `cache-hit` | `true` when the store was restored from the exact lockfile hash |

## `cache`

`actions/cache` with the save rule, for caches the setup actions don't own,
such as turbo or Playwright browsers. Under the rule it saves in the post step
at the end of the job; otherwise it only restores.

| Input | Default | Purpose |
| --- | --- | --- |
| `path` | required | Paths to cache, one per line |
| `key` | required | Primary key |
| `restore-keys` | empty | Fallback prefixes, one per line |
| `save` | `true` | `false` to only restore |

| Output | |
| --- | --- |
| `cache-hit` | `true` when the primary key matched exactly |
| `primary-key` | The primary key |

## `deploy-azure`

Logs in with `azure/login` (OIDC), deploys with `azure/webapps-deploy` or
`Azure/functions-container-action`, then optionally waits until the app serves
the new version. The calling job needs `id-token: write`, and keeps its own
`environment` (which the federated credential may require) and concurrency.

| Input | Default | Purpose |
| --- | --- | --- |
| `client-id`, `tenant-id`, `subscription-id` | required | Pass `secrets.AZURE_*` |
| `app-name` | required | App Service or Functions app name |
| `image` | required | Full image reference |
| `target` | `webapp` | `webapp` or `functions` |
| `url` | empty | URL to poll after the deploy; empty skips the wait |
| `header` | empty | Response header that reports the version, by convention `x-git-commit-sha`; empty is health-only |
| `expected` | `github.sha` | Version to wait for |
| `consecutive` | `3` | Matches needed in a row; any miss resets the count |
| `interval-seconds` | `10` | Seconds between requests |
| `timeout-seconds` | `600` | Seconds before the wait fails |

**Convention:** an app reports its deployed commit in an `x-git-commit-sha`
response header, and callers pass `header: x-git-commit-sha` (web already
does). ilmomasiina keeps its `x-ilmomasiina-version` header and passes the tag
as `expected`.

**The wait** (`deploy-azure/wait.sh`) runs a new `curl` per request (no
connection reuse or cookies, so App Service affinity cannot pin it), sends
`Cache-Control: no-cache`, does not follow redirects, and fails a request on
an HTTP error status or after 10 seconds. On failure it reports the last value
with `::error::`.

Without `header`, it is **health-only**: any non-error response counts, so an
old container still serving also passes. Use it as a stop-gap until the app
reports its commit.

```yaml
deploy:
  needs: push
  runs-on: ubuntu-latest
  environment: production
  concurrency:
    group: deploy-<app>
    cancel-in-progress: false
  permissions:
    contents: read
    id-token: write
  steps:
    - uses: Tietokilta/infra/.github/actions/deploy-azure@<sha> # main
      with:
        client-id: ${{ secrets.AZURE_CLIENT_ID }}
        tenant-id: ${{ secrets.AZURE_TENANT_ID }}
        subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
        app-name: <app>
        image: ghcr.io/tietokilta/<app>:sha-${{ github.sha }}
        url: https://<app>.tietokilta.fi/
        header: x-git-commit-sha
```
