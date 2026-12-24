# Changelog

## 0.1.3

- `relay.orPortFamily` limits the ORPort to IPv4 (`IPv4Only`, with
  `AddressDisableIPv6`) or to IPv6 (`IPv6Only`). Empty keeps both.

## 0.1.2

- The image is `latest` by digest, with Tor 0.4.9.15 and lyrebird 0.9.0: the
  Tor Project publishes no tag per version since v0.25, and its Tor 0.4.9.9 is
  obsolete for the directory authorities. `image.tag` is now required, and the
  appVersion is the version of Tor.

## 0.1.1

- `service.allocateLoadBalancerNodePorts`, so that a `LoadBalancer` Service can
  go without node ports.

## 0.1.0

- First release: one Tor relay per release, as an obfs4 bridge (the default), a
  middle relay or an exit relay, on `thetorproject/obfs4-bridge` v0.25
  (Tor 0.4.9.9, lyrebird 0.8.1).
