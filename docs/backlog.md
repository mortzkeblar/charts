# Backlog

## tor-relay

1. Go back to an image with a tag per version. `thetorproject/obfs4-bridge` publishes only `latest` since v0.25 (the
   git tag v0.26 exists, its image does not), so the chart pins `latest` by digest, and which Tor runs is only in a
   comment. The image also freezes Tor at its build, so even `latest` lags behind the recommended versions. Options:
   - Ask upstream to publish the image of each git tag again.
   - Build our own image from the same Dockerfile, with Tor and lyrebird pinned by version, rebuilt and published
     with a tag per version when Tor releases.

   Whatever the choice, a tag only helps if it follows Tor: a pinned version that the directory authorities call
   obsolete is worth little. So the scheme needs a check of the recommended versions (`recommended-server-versions` of
   the consensus) that says when to bump.
