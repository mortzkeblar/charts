# silverbullet Helm chart

[SilverBullet](https://silverbullet.md) 3 server on Kubernetes, under Pod
Security Standards `restricted`, with an optional restore of a space from Git
when its disk comes back empty.

This is a fork of the `silverbullet` chart of
[stone/helm-charts](https://github.com/stone/helm-charts) (MIT), version 1.0.2.
See the [Fork](#fork) section for the changes and [NOTICE](./NOTICE) for
attribution.

## Included features

- SilverBullet server Deployment, Service and PersistentVolumeClaim
- The `-slim` image by default (no Chromium, so the Runtime API is off)
- Optional Gateway API `HTTPRoute` attached to an existing Gateway, with route
  filters (for example security headers)
- Optional Ingress and NetworkPolicy
- Git credentials over HTTPS from an existing Secret, for Git sync and the
  restore
- Optional restore: clones a repository into a space folder before the server
  starts, when that folder is missing or empty

## Defaults

- One replica with the `Recreate` strategy: one server owns the data folder
- Pod Security Standards `restricted`: UID/GID 1000, all capabilities dropped,
  `readOnlyRootFilesystem: true`, `seccompProfile: RuntimeDefault`
- A 5 GiB claim on the default storage class, kept on uninstall
  (`helm.sh/resource-policy: keep`)
- Probes on `/.instance`, the endpoint of the image's own `HEALTHCHECK`
- Gateway API, Ingress, NetworkPolicy, Git credentials and restore disabled

## Install with Helm

```bash
helm install notes oci://ghcr.io/mortzkeblar/charts/silverbullet --version 0.1.2 \
  --namespace notes --create-namespace
```

Then open the server: on a new data folder SilverBullet runs its setup wizard,
which creates the first administrator account. Do it right away, before anyone
else reaches the server.

## Accounts

SilverBullet 3 keeps its accounts in `users.json` in the data folder and
manages them in its Dashboard. The chart sets no user or password: the
`SB_USER` variable of SilverBullet 2 is only read to migrate a version 2
folder, and is ignored on a new one.

SilverBullet Desktop syncs with the server using one of those accounts, so the
server cannot sit behind an authentication proxy.

## Git credentials

Git sync, in "Use server credentials" mode, and the restore use the git command
line of the image. The chart gives git a credential helper that reads one
Secret and answers only for URLs under `git.credentials.url`, so the token never
goes to another host.

The Secret holds the git credential protocol. For GitLab, a project access
token with the `write_repository` scope, and any user name:

```bash
kubectl -n notes create secret generic silverbullet-git \
  --from-literal=credential="$(printf 'username=oauth2\npassword=%s\n' "$TOKEN")"
```

```yaml
git:
  credentials:
    existingSecret: silverbullet-git
    url: https://gitlab.example.com
```

With External Secrets Operator, build the same key with a template:

```yaml
target:
  template:
    data:
      credential: |
        username=oauth2
        password={{ .token }}
```

## Restore from Git

SilverBullet clients (browsers and Desktop) keep a copy of the space and delete
locally every synced file that disappears from the server. A server whose disk
comes back empty, after a lost volume or a deleted node, would make every client
delete its notes.

With the restore on, an init container clones the repository into the space
folder before the server starts, whenever that folder is missing or empty. When
the folder has files, it does nothing. When the clone fails, the pod does not
start: a server that is down cannot empty its clients.

```yaml
git:
  restore:
    enabled: true
    url: https://gitlab.example.com/me/notes.git
    path: spaces/notes
```

Use the repository the space syncs to with Git sync, so the restore brings back
what was last pushed. SilverBullet's "managed" revisions use the Git repository
already in the space folder, so the restored clone becomes the space's history,
with the remote already set.

SilverBullet takes a data folder that has files but no `spaces.json` for the
single space of an older version, and offers to migrate it. When the data
folder only holds what the restore wrote (and `lost+found`), the restore also
writes an empty `spaces.json`, so the server runs its setup wizard instead.

First setup, and after a lost volume:

1. Deploy: the restore clones the repository into `/data/<path>`.
2. Open the server. The setup wizard asks for the administrator, then for the
   first space: give it the folder `/data/<path>`. The wizard sees that the
   folder already has notes and adds no starter content.
3. In the space settings, connect Git sync to the same repository with
   **Use server credentials**.

Desktop and browsers cannot sync while the account and the space do not exist
yet, so they keep their copies until step 2.

## Security headers

SilverBullet runs scripts written in the space (Space Lua) in the browser, so a
Content Security Policy for it needs `'unsafe-eval'` and more than a static
site. Test any policy in a browser before adding it to `gateway.filters`.
Headers that do not depend on the application are safe:

```yaml
gateway:
  filters:
    - type: ResponseHeaderModifier
      responseHeaderModifier:
        set:
          - name: Strict-Transport-Security
            value: max-age=31536000
          - name: X-Frame-Options
            value: DENY
```

## Values

| Key | Default | Description |
|---|---|---|
| `image.repository` | `ghcr.io/silverbulletmd/silverbullet` | Image repository |
| `image.tag` | `""` | Tag; empty uses `<appVersion>-slim`. Append `@sha256:` to pin |
| `podSecurityContext` | UID/GID 1000, `fsGroup` 1000 | Pod security context |
| `securityContext` | read-only root, no capabilities | Container security context |
| `service.port` | `3000` | Service port |
| `gateway.enabled` | `false` | Create an `HTTPRoute` |
| `gateway.parentRefs` | `[]` | Gateways to attach to, required when enabled |
| `gateway.hostnames` | `[]` | Host names |
| `gateway.filters` | `[]` | Route filters |
| `ingress.enabled` | `false` | Create an Ingress |
| `resources` | 50m / 128Mi, limit 512Mi | Resources of the server |
| `probes.*` | `/.instance` | Startup, readiness and liveness probes |
| `persistence.enabled` | `true` | Data folder on a claim |
| `persistence.existingClaim` | `""` | Use an existing claim |
| `persistence.storageClass` | `""` | Storage class; `-` for `""` |
| `persistence.size` | `5Gi` | Size |
| `persistence.keep` | `true` | Keep the claim on uninstall |
| `silverbullet.updateCheck` | `true` | Daily update check to silverbullet.md (`SB_UPDATE_CHECK`) |
| `silverbullet.sessionDays` | `""` | `SB_SESSION_DAYS` |
| `silverbullet.trustedProxies` | `""` | `SB_TRUSTED_PROXIES`, exact addresses only |
| `silverbullet.fsWatch` | `""` | `SB_FS_WATCH`: `auto`, `poll` or `off` |
| `silverbullet.disableServiceWorker` | `false` | `SB_DISABLE_SERVICE_WORKER` |
| `silverbullet.metrics.enabled` | `false` | `SB_METRICS_PORT` |
| `git.credentials.existingSecret` | `""` | Secret with the git credential |
| `git.credentials.key` | `credential` | Key of the Secret |
| `git.credentials.url` | `""` | URL prefix that gets the credential |
| `git.restore.enabled` | `false` | Restore a space folder from Git when empty |
| `git.restore.url` | `""` | Repository |
| `git.restore.branch` | `""` | Branch; empty uses the default |
| `git.restore.path` | `""` | Space folder, relative to the data folder |
| `networkPolicy.enabled` | `false` | Create a NetworkPolicy |

## Fork

Changes against stone/helm-charts silverbullet 1.0.2:

- SilverBullet 3: the data folder is `/data` (`SB_FOLDER`), and the version 2
  variables (`SB_USER`, `SB_AUTH_TOKEN`, `SB_INDEX_PAGE`, `SB_SHELL_BACKEND`,
  `SB_READ_ONLY` and others) and the auth Secret are removed
- The `-slim` image by default
- `Recreate` strategy and one replica; autoscaling removed
- The claim is kept on uninstall
- Probes on `/.instance`, with a startup probe
- The `HTTPRoute` attaches to existing Gateways only, with route filters; the
  chart no longer creates a Gateway
- Git credentials, restore from Git and value checks that fail the render
- `HOME` on `/tmp`, so the read-only root filesystem works with git
