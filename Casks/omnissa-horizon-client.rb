cask "omnissa-horizon-client" do
  version "2609,8.20.0,39006907675"
  sha256 "c1f6c9de0c2bc5cfe213bd0acbdb27ade8d2e145e14c51b5b20f9d05039391b9"

  url "https://download3.omnissa.com/software/CART27FQ3_LIN_2609_TARBALL/Omnissa-Horizon-Client-Linux-#{version.csv.first}-#{version.csv.second}-#{version.csv.third}.tar.gz"
  name "Omnissa Horizon Client"
  desc "Client for Omnissa Horizon virtual desktops and applications"
  homepage "https://www.omnissa.com/products/horizon-8/"

  livecheck do
    skip "Version updates are handled by scripts/update-cask.sh using the Omnissa catalog API"
  end

  depends_on arch: :x86_64
  depends_on :linux

  generated_script "install-homebrew.sh", content: <<~SH
    #!/bin/bash
    set -euo pipefail

    staged_path=#{staged_path.to_s.shellescape}
    payload="$staged_path/payload"
    brew_prefix=#{HOMEBREW_PREFIX.to_s.shellescape}
    release="#{version.csv.first}-#{version.csv.second}-#{version.csv.third}"
    source_root="$staged_path/Omnissa-Horizon-Client-Linux-$release/x64"

    if ! command -v bwrap >/dev/null 2>&1; then
      echo "bubblewrap is required to expose Horizon's relocated plug-ins on Bazzite" >&2
      exit 1
    fi

    mkdir -p "$payload"

    for component in Client PCoIP; do
      archive="$source_root/Omnissa-Horizon-$component-$release.x64.tar.gz"
      test -f "$archive"
      tar -xzf "$archive" --strip-components=1 -C "$payload"
    done

    omnissa_lib="$payload/usr/lib/omnissa"
    for launcher in "$payload"/usr/bin/horizon-*; do
      test -f "$launcher" || continue
      sed -i \
        -e "s|/usr/lib/omnissa|$omnissa_lib|g" \
        -e "s|/usr/lib/pcoip|$payload/usr/lib/pcoip|g" \
        -e "s|/usr/lib/libclientSdkCPrimitive.so|$payload/usr/lib/libclientSdkCPrimitive.so|g" \
        -e "1a export LD_LIBRARY_PATH=\\"$payload/usr/lib:$omnissa_lib\\${LD_LIBRARY_PATH:+:\\$LD_LIBRARY_PATH}\\"" \
        "$launcher"
    done

    # horizon-protocol has absolute, compiled-in plug-in paths under /usr/lib.
    # Use a private mount namespace so those paths resolve to the Caskroom
    # payload without modifying Bazzite's immutable /usr.
    wrapper="$payload/usr/bin/horizon-homebrew-wrapper"
    cat >"$wrapper" <<'WRAPPER'
    #!/bin/bash
    set -euo pipefail

    payload=__PAYLOAD__
    command_name="$(basename "$0")"
    vendor_command="$payload/usr/bin/$command_name"

    if [[ ! -x "$vendor_command" ]]; then
      echo "Horizon command not found: $vendor_command" >&2
      exit 1
    fi

    exec bwrap \
      --dev-bind / / \
      --overlay-src /usr/lib \
      --tmp-overlay /usr/lib \
      --ro-bind "$payload/usr/lib/omnissa" /usr/lib/omnissa \
      --ro-bind "$payload/usr/lib/pcoip" /usr/lib/pcoip \
      --ro-bind "$payload/usr/lib/libclientSdkCPrimitive.so" /usr/lib/libclientSdkCPrimitive.so \
      -- "$vendor_command" "$@"
    WRAPPER
    sed -i "s|__PAYLOAD__|$payload|" "$wrapper"
    chmod 755 "$wrapper"

    mkdir -p "$brew_prefix/bin"
    for command in horizon-client horizon-client-next horizon-client-lib-scan horizon-client-log-collector horizon-url-filter; do
      test -e "$payload/usr/bin/$command" || continue
      ln -sfn "$wrapper" "$brew_prefix/bin/$command"
    done

    rtav_plugin="$payload/usr/lib/pcoip/vchan_plugins/libviewMMDevRedir.so"
    test -f "$rtav_plugin"
    if missing="$(LD_LIBRARY_PATH="$payload/usr/lib:$omnissa_lib" ldd "$rtav_plugin" | sed -n '/not found/p')" && [[ -n "$missing" ]]; then
      echo "Horizon Real-Time Audio-Video has missing host libraries:" >&2
      echo "$missing" >&2
      exit 1
    fi

    data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    mkdir -p "$data_home/applications" "$data_home/icons"
    desktop="$payload/usr/share/applications/horizon.client.desktop"
    sed -i \
      -e "s|^Exec=horizon-client |Exec=$brew_prefix/bin/horizon-client |" \
      -e "s|^Icon=.*|Icon=$payload/usr/share/icons/horizon-client.png|" \
      "$desktop"
    ln -sfn "$desktop" "$data_home/applications/horizon.client.desktop"
    ln -sfn "$payload/usr/share/icons/horizon-client.png" "$data_home/icons/horizon-client.png"
  SH
  generated_script "uninstall-homebrew.sh", content: <<~SH
    #!/bin/bash
    set -euo pipefail

    staged_path=#{staged_path.to_s.shellescape}
    brew_prefix=#{HOMEBREW_PREFIX.to_s.shellescape}

    remove_owned_link() {
      local path="$1"
      if [[ -L "$path" && "$(readlink "$path")" == "$staged_path"/* ]]; then
        rm "$path"
      fi
    }

    for command in horizon-client horizon-client-next horizon-client-lib-scan horizon-client-log-collector horizon-url-filter; do
      remove_owned_link "$brew_prefix/bin/$command"
    done

    data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    remove_owned_link "$data_home/applications/horizon.client.desktop"
    remove_owned_link "$data_home/icons/horizon-client.png"
  SH
  installer script: "install-homebrew.sh"

  uninstall script: "uninstall-homebrew.sh"

  caveats <<~EOS
    This cask installs the unprivileged Horizon Client, PCoIP, and Real-Time
    Audio-Video payload in Homebrew's Caskroom. It uses bubblewrap at launch to
    expose vendor plug-ins at their compiled-in /usr/lib paths without modifying
    Bazzite's immutable /usr. It does not install USB redirection, udev rules,
    scanner redirection, serial-port redirection, or integrated printing because
    those components require root-owned host changes.

    Omnissa supports selected Debian, Ubuntu, and RHEL releases. Bazzite is not an
    upstream-supported client OS, so this tap provides best-effort packaging only.
  EOS
end
