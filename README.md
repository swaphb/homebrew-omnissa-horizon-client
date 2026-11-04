# Homebrew Omnissa Horizon Client

Linux-only Homebrew cask for the x86_64 Omnissa Horizon Client. The cask installs
the official redistribution tarball and leaves `/usr` unchanged, so an immutable
desktop such as Bazzite can install it.

## Install

```sh
brew tap swaphb/omnissa-horizon-client https://git.swaphb.com/swaphb/homebrew-omnissa-horizon-client.git
brew install --cask swaphb/omnissa-horizon-client/omnissa-horizon-client
horizon-client
```

## Scope

The cask installs the core client and Omnissa's mandatory display-protocol
payload. It omits privileged modules such as USB redirection and udev rules.
Those modules need root-owned changes on the host. An immutable Bazzite host
does not allow those changes.

Omnissa supports selected Debian, Ubuntu, and RHEL releases. Bazzite is outside
that list, so this tap packages the client on a best-effort basis.

## Update

`scripts/update-cask.sh` reads Omnissa's public catalog API and selects the
newest Linux tarball. It downloads that tarball, computes the SHA-256, and
checks it against the checksum Omnissa published. The script then writes the
version and checksum into the cask.

```sh
./scripts/update-cask.sh
```

## Uninstall

```sh
brew uninstall --cask omnissa-horizon-client
```
