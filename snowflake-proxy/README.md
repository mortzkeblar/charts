# snowflake-proxy Helm chart

A standalone [Snowflake](https://snowflake.torproject.org) proxy on Kubernetes,
under Pod Security Standards `restricted`. Snowflake helps users whose network
blocks Tor: the broker of the Tor Project hands each of them a proxy, the client
talks to it over WebRTC, and the proxy relays the traffic to a Snowflake bridge.
The chart runs the official image of the Tor Project,
[`thetorproject/snowflake-proxy`](https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/snowflake).

## Included features

- A Deployment of stateless proxies: more replicas serve more clients
- The limit of clients per proxy, and the UDP port range of their connections
- An optional Service that publishes that range, for an unrestricted NAT
- Optional Prometheus metrics on a ClusterIP Service of their own
- Optional NetworkPolicy
- Values that would break the proxy fail the render: a capacity that is not a
  whole number, a port range narrower than twice the capacity, privileged ports

## Defaults

- One replica, spread across nodes when there are more
- No limit of clients (`proxy.capacity: 0`), the default of the proxy
- A summary of connections and traffic in the log every hour, and a test of the
  NAT type every 24 hours
- Pod Security Standards `restricted`: UID/GID 65534 (`nobody`; the image
  declares no user), `readOnlyRootFilesystem: true`,
  `seccompProfile: RuntimeDefault`, every capability dropped
- No Service, no PersistentVolumeClaim: the proxy listens on no port until you
  publish a port range, and keeps nothing between restarts
- Metrics and NetworkPolicy disabled

## Install with Helm

```bash
helm install snowflake oci://ghcr.io/mortzkeblar/charts/snowflake-proxy --version 0.2.0 \
  --namespace snowflake --create-namespace \
  --set proxy.capacity=20
```

The log says the NAT type and, every interval, what the proxy relayed:

```bash
kubectl -n snowflake logs deploy/snowflake-snowflake-proxy | grep -E "NAT type|In the last"
```

## Network

The proxy only opens connections; nothing reaches it first:

| To | Protocol | Why |
|---|---|---|
| DNS | UDP and TCP 53 | Names of the broker, the bridge and STUN |
| The broker and the bridge | TCP 443 | Polls for clients, and relays them over WebSocket |
| The NAT probe of the broker | TCP 8443 | Tests the NAT type |
| STUN servers | UDP 19302 and 3478 | Learns its public address |
| The clients | UDP, any port | The WebRTC sessions |

So the egress needs UDP to any public address and port. With
`networkPolicy.enabled`, list these flows; `ci/full-values.yaml` has an example.

## NAT type

The proxy tests its NAT with the broker, which then matches it only with
clients that can reach it:

- **unrestricted**: any client. Each client connection takes its own UDP port.
- **restricted**: only clients whose own NAT is open, so fewer of them.

Behind a router that masquerades, the proxy is usually restricted. To make it
unrestricted:

1. Set `proxy.ephemeralPortsRange`, at least twice as wide as
   `proxy.capacity` (both ends count: `50000:50019` is 20 ports).
2. Set `service.enabled`: a `LoadBalancer` Service with one UDP entry per port
   of the range, at most 100, and the same numbers inside and outside.
3. Forward that UDP range from the public address to the address of the
   Service, without translating the ports, through every NAT on the way.

The proxy learns its public port from STUN, through the NAT of its outbound
traffic, and announces it. That port must be the one forwarded, so the NATs on
the way must keep the source port, which a masquerade does when the port is
free. The NAT type in the log says whether it worked.

The Service needs one replica: a forward reaches one pod, and every replica
would take the same ports. With it, the Deployment uses the `Recreate`
strategy.

```yaml
proxy:
  capacity: 20
  ephemeralPortsRange: "50000:50039"
service:
  enabled: true
  allocateLoadBalancerNodePorts: false
```

## Sharing an address with a bridge

A proxy behind the same public address as a Tor bridge or relay is blocked
together with it where that address is censored. Where you can, give the proxy
another outbound address.

## Values

| Key | Default | Description |
|---|---|---|
| `image.repository` | `docker.io/thetorproject/snowflake-proxy` | Image |
| `image.tag` | `v2.15.5@sha256:…` | Tag and digest; empty uses the appVersion, without digest |
| `replicaCount` | `1` | Number of proxies |
| `proxy.capacity` | `0` | Clients at once per proxy; `0` is no limit |
| `proxy.ephemeralPortsRange` | `""` | UDP range of the clients, `"<min>:<max>"` |
| `proxy.summaryInterval` | `1h` | Interval of the summary in the log; `0s` disables it |
| `proxy.natRetestInterval` | `24h` | Interval of the NAT test; `0s` disables it |
| `proxy.verbose` | `false` | More log lines |
| `proxy.extraArgs` | `[]` | More arguments, such as `-broker` or `-stun` |
| `service.enabled` | `false` | A Service for the UDP range; needs the range and one replica |
| `service.type` | `LoadBalancer` | Service type |
| `service.annotations` | `{}` | Annotations, such as the address of a load balancer |
| `service.labels` | `{}` | Labels, such as the one that selects an address pool |
| `service.externalTrafficPolicy` | `Local` | For `LoadBalancer` and `NodePort` |
| `service.loadBalancerClass` | `""` | For `LoadBalancer` |
| `service.allocateLoadBalancerNodePorts` | `true` | `false`: a `LoadBalancer` without node ports |
| `metrics.enabled` | `false` | Metrics at `/internal/metrics`, on their own Service |
| `metrics.port` | `9999` | Port of the metrics |
| `serviceAccount.*` | created, token not mounted | ServiceAccount |
| `podSecurityContext` | UID/GID 65534 | Pod security context |
| `securityContext` | read-only root, no capabilities | Container security context |
| `resources` | 50m / 64Mi, limit 512Mi | Resources of each proxy |
| `livenessProbe` | HTTP on the metrics | Only when the metrics are enabled |
| `networkPolicy.enabled` | `false` | NetworkPolicy with the rules below |
| `networkPolicy.ingress` | `[]` | Ingress rules |
| `networkPolicy.egress` | `[]` | Egress rules, see [Network](#network) |
| `topologySpreadConstraints` | `[]` | Empty spreads the replicas across nodes |
| `nodeSelector`, `tolerations`, `affinity` | empty | Scheduling |

## Metrics

With `metrics.enabled`, each proxy serves Prometheus metrics at
`/internal/metrics`: connections, timeouts and traffic, never addresses. They
are on a ClusterIP Service, `<release>-metrics`; with several replicas, scrape
the pods, not the Service.

## License

[Apache License 2.0](LICENSE). The image is the work of the Tor Project, under
its own license.
