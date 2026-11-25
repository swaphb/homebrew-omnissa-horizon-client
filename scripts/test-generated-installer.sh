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
    @version = VersionFixture.new(value) if value
    @version
  end

  def generated_script(name, content:)
    File.write(File.join(TEST_ROOT, name), content)
  end

  def livecheck(&block)
    LivecheckFixture.new.instance_eval(&block)
  end

  %i[sha256 url name desc homepage depends_on installer uninstall caveats].each do |name|
    define_method(name) { |*| nil }
  end
end
class LivecheckFixture
  def skip(*)
  end
end
class VersionFixture
  def initialize(value)
    @value = value
  end

  def csv
    parts = @value.split(",")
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
printf '#!/bin/bash\nprintf "%%s\\n" "$@" > "$BWRAP_ARGS"\n' > "$tmp/bin/bwrap"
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

payload="$tmp/stage/payload"
wrapper="$payload/usr/bin/horizon-homebrew-wrapper"
bash -n "$wrapper"
[[ -x "$wrapper" && "$(readlink "$tmp/prefix/bin/horizon-client")" == "$wrapper" ]]
PATH="$tmp/bin:$PATH" BWRAP_ARGS="$tmp/bwrap-args" "$tmp/prefix/bin/horizon-client" 'argument with spaces'
printf '%s\n' --dev-bind / / --overlay-src /usr/lib --tmp-overlay /usr/lib \
  --ro-bind "$payload/usr/lib/omnissa" /usr/lib/omnissa \
  --ro-bind "$payload/usr/lib/pcoip" /usr/lib/pcoip \
  --ro-bind "$payload/usr/lib/libclientSdkCPrimitive.so" /usr/lib/libclientSdkCPrimitive.so \
  -- "$launcher" 'argument with spaces' > "$tmp/expected-bwrap-args"
diff -u "$tmp/expected-bwrap-args" "$tmp/bwrap-args"

desktop="$payload/usr/share/applications/horizon.client.desktop"
printf 'Exec=%s/bin/horizon-client %%U\nIcon=%s/usr/share/icons/horizon-client.png\n' \
  "$tmp/prefix" "$payload" > "$tmp/expected-desktop"
diff -u "$tmp/expected-desktop" "$desktop"
[[ "$(readlink "$tmp/data/applications/horizon.client.desktop")" == "$desktop" ]]
[[ "$(readlink "$tmp/data/icons/horizon-client.png")" == "$payload/usr/share/icons/horizon-client.png" ]]

XDG_DATA_HOME="$tmp/data" bash "$tmp/uninstall-homebrew.sh"
[[ ! -e "$tmp/prefix/bin/horizon-client" && ! -L "$tmp/prefix/bin/horizon-client" ]]
[[ ! -L "$tmp/data/applications/horizon.client.desktop" && ! -L "$tmp/data/icons/horizon-client.png" ]]
printf 'Generated installer, launcher, wrapper, desktop, and uninstall checks passed.\n'
