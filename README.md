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

The cask installs the core client, Omnissa's mandatory display-protocol payload,
and Real-Time Audio-Video (RTAV) for webcam and microphone redirection. Horizon
contains compiled-in `/usr/lib` plug-in paths, so the launchers use Bubblewrap to
map the Caskroom payload to those paths in a private mount namespace. This does
not modify Bazzite's immutable `/usr`, and the process retains access to the
host camera devices and PipeWire/PulseAudio session socket.

Privileged modules such as USB redirection and udev rules are omitted; they
require root-owned host changes and do not fit an immutable Bazzite host.

After installation, verify the RTAV plug-in and its shared libraries with:

```sh
horizon-client-lib-scan
```

Both `Omnissa Horizon Real-Time Audio-Video` and `Omnissa Horizon PCoIP` should
report `Success`. In Horizon settings, select **Real-Time Audio-Video** and choose
the desired webcam and microphone. RTAV works over Blast and PCoIP; it does not
require USB redirection.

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
