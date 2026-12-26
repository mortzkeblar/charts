# cyberchef Helm chart

[CyberChef](https://github.com/gchq/CyberChef) on Kubernetes, under Pod Security
Standards `restricted`, with the official image of GCHQ. It is a static page:
every operation runs in the browser, so there is no volume and no secret, and the
server never sees the data.

## Install with Helm

```bash
helm install cyberchef oci://ghcr.io/mortzkeblar/charts/cyberchef --version 0.1.0 \
  --namespace cyberchef --create-namespace
```

## Security headers

The image sends none. Put them in `gateway.filters`, as a
`ResponseHeaderModifier`. A Content Security Policy needs `'unsafe-inline'` and
`'unsafe-eval'` in `script-src`: without them, operations such as Bzip2, YARA or
the charts of Entropy fail. It can still keep the page from the network, with
`connect-src 'self' data: blob:`; the operations that need it, such as HTTP
request, then stop working.

## Values

| Key | Default | Description |
|---|---|---|
| `image.repository` | `ghcr.io/gchq/cyberchef` | Image |
| `image.tag` | `11.7.0@sha256:…` | Tag and digest; empty uses the appVersion, without digest |
| `replicaCount` | `1` | Number of replicas |
| `service.type`, `service.port` | `ClusterIP`, `8080` | Service |
| `gateway.enabled` | `false` | An `HTTPRoute` on an existing Gateway |
| `gateway.parentRefs` | `[]` | Gateways of the route; required when enabled |
| `gateway.hostnames` | `[]` | Host names of the route |
| `gateway.filters` | `[]` | Filters of the route |
| `resources` | 10m / 32Mi, limit 128Mi | Resources |
| `podSecurityContext` | UID/GID 101 | Pod security context |
| `securityContext` | read-only root, no capabilities | Container security context |
| `imagePullSecrets`, `podAnnotations`, `podLabels` | empty | Pod |
| `nodeSelector`, `tolerations`, `affinity` | empty | Scheduling |

## License

[Apache License 2.0](LICENSE). CyberChef is the work of GCHQ, under the same
license.
