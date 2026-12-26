# Changelog

## 0.1.2

- The timeout for the HTTPRoute is set to 0s because gateways such as Envoy,
  which have a timeout limit of 15s, cut off requests used by sb—specifically
  /<space>/.events—which in Firefox resulted in the error NS_ERROR_NET_PARTIAL_TRANSFER.

## 0.1.1

- The restore writes an empty `spaces.json` when the data folder holds only the
  restored space, so SilverBullet runs its setup wizard. Before, it offered to
  migrate the folder as a single space of an older version, and the migration
  could not run because of the folder `spaces/`.

## 0.1.0

- First release, forked from stone/helm-charts silverbullet 1.0.2 and adapted
  to SilverBullet 3.0.1. See the Fork section of README.md.
