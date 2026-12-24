# tor-relay Helm chart

A [Tor](https://www.torproject.org) relay on Kubernetes, under Pod Security
Standards `restricted`: an obfs4 bridge by default, or a middle (guard) relay,
or an exit relay. It runs the official image of the Tor Project,
[`thetorproject/obfs4-bridge`](https://gitlab.torproject.org/tpo/anti-censorship/docker-obfs4-bridge),
with a torrc the chart writes.

## Included features

- One relay per release: Deployment, Service, ConfigMap with the torrc and a
  PersistentVolumeClaim for its keys
- Modes `bridge` (obfs4 through lyrebird), `middle` and `exit`
- Bandwidth and accounting limits, the relay family, and an exit policy
- Optional Prometheus metrics (`MetricsPort`) on a ClusterIP Service of their
  own, open only to the networks you list
- `publishDescriptor: false` to run the relay without joining the network
- Optional NetworkPolicy
- Values that would break or expose the relay fail the render: no nickname or
  contact, privileged or repeated ports, an exit without a policy, open metrics

## Defaults

- Mode `bridge`, ORPort 9001 and obfs4 port 9002
- One replica with the `Recreate` strategy: two pods with the same keys would
  be the same relay twice
- Pod Security Standards `restricted`: UID/GID 101 (`debian-tor` of the image),
  `readOnlyRootFilesystem: true`, `seccompProfile: RuntimeDefault`, every
  capability dropped. A bridge adds `NET_BIND_SERVICE`, see
  [Capabilities](#capabilities)
- A 1 GiB claim on the default storage class, kept on uninstall
  (`helm.sh/resource-policy: keep`)
- Service `ClusterIP`: the relay is not reachable until you choose how
- Metrics and NetworkPolicy disabled

## Install with Helm

```bash
helm install bridge oci://ghcr.io/mortzkeblar/charts/tor-relay --version 0.1.0 \
  --namespace tor --create-namespace \
  --set relay.nickname=MyBridge \
  --set relay.contactInfo=operator@example.org
```

Read the [relay operator guide](https://community.torproject.org/relay/) of the
Tor Project first: what each kind of relay needs, and what running it means
with your provider.

## Reachability

Tor tests its own ports from the outside before it publishes the relay, and it
announces the ports it listens on. So:

- The ORPort, and the obfs4 port of a bridge, must be reachable from the
  internet on **the same port numbers**: a `LoadBalancer` Service with a public
  address, or a port forward on the router to the Service, without translating
  the port.
- Behind NAT, set `relay.address` to the public address; otherwise Tor guesses it
  from the directory authorities.
- A load balancer that reaches the pods without node ports (Cilium, MetalLB,
  kube-vip) takes `allocateLoadBalancerNodePorts: false`, and opens no port on
  the nodes.
- `externalTrafficPolicy: Local` keeps the clients' addresses, which Tor uses for
  its statistics by country.

```yaml
relay:
  nickname: MyBridge
  contactInfo: operator@example.org
  address: 203.0.113.7
service:
  type: LoadBalancer
  externalTrafficPolicy: Local
  allocateLoadBalancerNodePorts: false
```

The log says whether the test passed:

```bash
kubectl -n tor logs deploy/bridge-tor-relay | grep -i reachab
```

## Bridges

A bridge is left out of the public list of relays: the Tor Project hands its
line to users whose network blocks Tor (`relay.bridge.distribution`), or nobody
does (`none`) and you share it yourself. Its line, with the public address in
place of `<IP ADDRESS>`:

```bash
kubectl -n tor exec deploy/bridge-tor-relay -- cat /var/lib/tor/data/bridgelines
```

The line holds the identity and the obfs4 keys of the volume. A new volume is a
new bridge, and every user of the old line loses it.

The image's lyrebird serves obfs4 only. WebTunnel and Snowflake have their own
servers and images, not this chart.

## Middle and exit relays

`relay.mode: middle` runs a public relay that never exits: the network measures
it for weeks before it sends much traffic, and it may become a guard. Declare
your relays as one family with `relay.family`, in each of them.

`relay.mode: exit` needs `relay.exit.policy`; the chart closes it with
`reject *:*`. Read the
[exit guidelines](https://community.torproject.org/relay/community-resources/tor-exit-guidelines/)
before you run one.

## Capabilities

The image gives lyrebird the file capability `cap_net_bind_service`. The kernel
refuses to run a binary whose file capability is outside the container's bounding
set, so with every capability dropped Tor cannot start obfs4 (`Operation not
permitted`). In mode `bridge` the chart adds `NET_BIND_SERVICE`, the one
capability Pod Security `restricted` allows. Ports below 1025 stay refused by
the chart: nothing binds them.

## Metrics

```yaml
relay:
  metrics:
    enabled: true
    allowedNetworks: [10.0.0.0/8]
```

Tor answers only the networks in `allowedNetworks`, on the Service
`<fullname>-metrics`. The metrics describe the relay's traffic: keep them inside
the cluster.

## NetworkPolicy

Policies add up, so the chart's is off by default: where the namespace already
declares its flows, add the relay's there. A relay takes connections on its
ports from any address, and connects to the ORPorts of other relays, on any
port of any public address:

```yaml
networkPolicy:
  enabled: true
  ingress:
    - ports:
        - {protocol: TCP, port: 9001}
        - {protocol: TCP, port: 9002}
  egress:
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0
            except: [10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10]
      ports:
        - {protocol: TCP}
    - to:
        - namespaceSelector: {}
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - {protocol: UDP, port: 53}
        - {protocol: TCP, port: 53}
```

An exit relay also needs DNS outside the cluster and every port its policy
accepts.

## Values

| Key | Default | Description |
|---|---|---|
| `image.repository` | `docker.io/thetorproject/obfs4-bridge` | Image repository |
| `image.tag` | `latest@sha256:…` | Tag and digest; required. The image has only `latest` since v0.25 |
| `relay.mode` | `bridge` | `bridge`, `middle` or `exit` |
| `relay.nickname` | `""` | Nickname, required: 1 to 19 letters and digits |
| `relay.contactInfo` | `""` | `ContactInfo`, required |
| `relay.address` | `""` | Public address (`Address`) |
| `relay.orPort` | `9001` | ORPort, the same inside and outside |
| `relay.orPortFamily` | `""` | `ipv4` or `ipv6` only; empty for both. `ipv6` needs pods with IPv6 |
| `relay.publishDescriptor` | `true` | `PublishServerDescriptor`; off to test |
| `relay.bandwidth.rate` | `""` | `RelayBandwidthRate` |
| `relay.bandwidth.burst` | `""` | `RelayBandwidthBurst` |
| `relay.accounting.max` | `""` | `AccountingMax` |
| `relay.accounting.start` | `""` | `AccountingStart` |
| `relay.family` | `[]` | Fingerprints for `MyFamily`; not used by bridges |
| `relay.bridge.obfs4Port` | `9002` | Port of obfs4, the same inside and outside |
| `relay.bridge.distribution` | `""` | `BridgeDistribution`; empty is `any` |
| `relay.exit.policy` | `[]` | `ExitPolicy` lines, required in mode `exit` |
| `relay.metrics.enabled` | `false` | `MetricsPort` on its own Service |
| `relay.metrics.port` | `9035` | Port of the metrics |
| `relay.metrics.allowedNetworks` | `[]` | `MetricsPortPolicy accept`, required when enabled |
| `relay.extraConfig` | `""` | More torrc lines |
| `podSecurityContext` | UID/GID 101, `fsGroup` 101 | Pod security context |
| `securityContext` | read-only root, no capabilities | Container security context; a bridge adds `NET_BIND_SERVICE` |
| `service.type` | `ClusterIP` | Service type |
| `service.annotations` | `{}` | Annotations, such as the address of a load balancer |
| `service.labels` | `{}` | Labels, such as the one that selects an address pool |
| `service.externalTrafficPolicy` | `""` | For `LoadBalancer` and `NodePort` |
| `service.loadBalancerClass` | `""` | For `LoadBalancer` |
| `service.allocateLoadBalancerNodePorts` | `true` | `false`: a `LoadBalancer` without node ports |
| `service.nodePorts.*` | `""` | Node ports of a `NodePort` Service |
| `resources` | 100m / 256Mi, limit 1Gi | Resources of tor |
| `probes.*` | TCP on the ORPort | Startup and liveness probes |
| `persistence.enabled` | `true` | Keys on a claim |
| `persistence.existingClaim` | `""` | Use an existing claim |
| `persistence.storageClass` | `""` | Storage class; `-` for `""` |
| `persistence.size` | `1Gi` | Size |
| `persistence.keep` | `true` | Keep the claim on uninstall |
| `networkPolicy.enabled` | `false` | Create a NetworkPolicy |
| `networkPolicy.ingress` | `[]` | Ingress rules |
| `networkPolicy.egress` | `[]` | Egress rules |

`values.yaml` documents each key.
