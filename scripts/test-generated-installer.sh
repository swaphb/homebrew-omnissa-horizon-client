#!/bin/bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Evaluate the real cask with a minimal DSL to capture its generated scripts.
brew ruby -rshellwords - "$tmp" "$repo_root/Casks/omnissa-horizon-client.rb" <<'RUBY'
TEST_ROOT = ARGV.shift
Object.send(:remove_const, :HOMEBREW_PREFIX) if defined?(HOMEBREW_PREFIX)
HOMEBREW_PREFIX = File.join(TEST_ROOT, "prefix")
class CaskFixture
  def staged_path
    File.join(TEST_ROOT, "stage")
  end

  def version(value = nil)
    @version = value if value
    @version
  end

  def generated_script(name, content:)
    File.write(File.join(TEST_ROOT, name), content)
  end

  def method_missing(*)
  end
end
class String
  def csv
    parts = split(",")
    Struct.new(:first, :second, :third).new(*parts)
  end
end
def cask(*, &block)
  CaskFixture.new.instance_eval(&block)
end
load ARGV.fetch(0)
RUBY

bash -n "$tmp/install-homebrew.sh"
bash -n "$tmp/uninstall-homebrew.sh"
release=$(sed -n 's/^release="\(.*\)"$/\1/p' "$tmp/install-homebrew.sh")
source_root="$tmp/stage/Omnissa-Horizon-Client-Linux-$release/x64"
mkdir -p "$source_root" "$tmp/client/usr/bin" "$tmp/client/usr/lib/omnissa" \
  "$tmp/client/usr/share/applications" "$tmp/client/usr/share/icons" \
  "$tmp/pcoip/usr/lib/pcoip/vchan_plugins" "$tmp/bin"
printf '#!/bin/bash\nprintf "%%s\\n" "$LD_LIBRARY_PATH"\n' > "$tmp/client/usr/bin/horizon-client"
chmod +x "$tmp/client/usr/bin/horizon-client"
printf 'Exec=horizon-client %%U\nIcon=horizon-client\n' > "$tmp/client/usr/share/applications/horizon.client.desktop"
touch "$tmp/client/usr/share/icons/horizon-client.png" "$tmp/client/usr/lib/libclientSdkCPrimitive.so" \
  "$tmp/pcoip/usr/lib/pcoip/vchan_plugins/libviewMMDevRedir.so"
tar -czf "$source_root/Omnissa-Horizon-Client-$release.x64.tar.gz" -C "$tmp/client" .
tar -czf "$source_root/Omnissa-Horizon-PCoIP-$release.x64.tar.gz" -C "$tmp/pcoip" .
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/bwrap"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/ldd"
chmod +x "$tmp/bin/bwrap" "$tmp/bin/ldd"

PATH="$tmp/bin:$PATH" XDG_DATA_HOME="$tmp/data" LD_LIBRARY_PATH=/install-time \
  bash "$tmp/install-homebrew.sh"
launcher="$tmp/stage/payload/usr/bin/horizon-client"
bash -n "$launcher"
expected="$tmp/stage/payload/usr/lib:$tmp/stage/payload/usr/lib/omnissa"
actual=$(LD_LIBRARY_PATH=/launch-time bash "$launcher")
[[ "$actual" == "$expected:/launch-time" ]] || { printf 'Unexpected launch path: %s\n' "$actual" >&2; exit 1; }
actual=$(env -u LD_LIBRARY_PATH bash "$launcher")
[[ "$actual" == "$expected" ]] || { printf 'Unexpected empty launch path: %s\n' "$actual" >&2; exit 1; }
printf 'Generated installer and launcher checks passed.\n'
