# Homebrew Omnissa Horizon Client

Linux-only Homebrew cask for the x86_64 Omnissa Horizon Client. It installs the
official redistribution tarball without writing to `/usr`, making it suitable
for immutable desktops such as Bazzite.

## Install

```sh
brew tap OWNER/omnissa-horizon-client https://github.com/OWNER/homebrew-omnissa-horizon-client.git
brew install --cask OWNER/omnissa-horizon-client/omnissa-horizon-client
horizon-client
```

Replace `OWNER` with the GitHub account or organization hosting this repository.

To launch the new 2609 interface directly:

```sh
horizon-client-next
```

## Scope

The cask installs the core client and Omnissa's mandatory display-protocol
payload. Privileged modules such as USB redirection and udev rules are omitted;
they require root-owned host changes and do not fit an immutable Bazzite host.

Omnissa supports selected Debian, Ubuntu, and RHEL releases, not Bazzite. This
tap is therefore best-effort packaging rather than a claim of vendor support.

## Update

`scripts/update-cask.sh` discovers the newest Linux tarball from Omnissa's
public catalog API, downloads it, independently computes SHA-256, and updates
the cask atomically.

```sh
./scripts/update-cask.sh
```

For release 2609, Omnissa's published MD5 and SHA-1 match the CDN object, but
its API-provided SHA-256 does not. The cask pins the independently computed
SHA-256 of the object whose MD5, SHA-1, size, and S3 ETag match Omnissa's
published metadata.

## Uninstall

```sh
brew uninstall --cask omnissa-horizon-client
```
