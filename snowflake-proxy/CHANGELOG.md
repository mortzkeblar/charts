# Changelog

## 0.2.0

- `service.enabled` publishes `proxy.ephemeralPortsRange` on a Service, one UDP
  entry per port, so that a port forward makes the NAT unrestricted. It needs one
  replica, and the Deployment then uses the `Recreate` strategy.
- The width check of the range counts both ends: `50000:50019` is 20 ports.

## 0.1.0

- First release: stateless Snowflake proxies in a Deployment, on
  `thetorproject/snowflake-proxy` v2.15.5, with a limit of clients, the UDP
  port range of their connections, and optional metrics and NetworkPolicy.
