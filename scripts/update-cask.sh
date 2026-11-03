#!/bin/bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cask="$repo_root/Casks/omnissa-horizon-client.rb"
api="https://customerconnect.omnissa.com/channel/public/api/v1.0"
catalog="$api/products/getRelatedDLGList?locale=en_US&category=virtual_desktop_and_apps&product=omnissa_horizon_clients&version=8&dlgType=PRODUCT_BINARY"

metadata=$(mktemp)
artifact=$(mktemp)
cleanup() {
  rm -f "$metadata" "$artifact"
}
trap cleanup EXIT

download_group=$(
  curl --fail --location --silent --show-error "$catalog" |
    brew ruby -rjson -e '
      data = JSON.parse(STDIN.read)
      groups = data.fetch("dlgEditionsLists").flat_map { |edition| edition.fetch("dlgList") }
      latest = groups
        .select { |group| group.fetch("code").end_with?("_TARBALL") }
        .max_by { |group| group.fetch("releaseDate") }
      abort "No Linux tarball release found" unless latest
      puts [latest.fetch("code"), latest.fetch("productId"), latest.fetch("releasePackageId")].join(" ")
    '
)
read -r code product_id release_package_id <<<"$download_group"

details="$api/dlg/details?locale=en_US&downloadGroup=$code&productId=$product_id&rPId=$release_package_id"
curl --fail --location --silent --show-error --output "$metadata" "$details"

readarray -t fields < <(
  brew ruby -rjson -e '
    file = JSON.parse(File.read(ARGV.fetch(0))).fetch("downloadFiles").first
    abort "Release has no downloadable file" unless file
    puts file.fetch("version")
    puts file.fetch("fileName")[/-(\d+(?:\.\d+)+)-(\d+)\.tar\.gz\z/, 1]
    puts file.fetch("build")
    puts file.fetch("thirdPartyDownloadUrl")
    puts file.fetch("sha256checksum")
  ' "$metadata"
)

marketing_version=${fields[0]}
internal_version=${fields[1]}
build=${fields[2]}
url=${fields[3]}
published_sha256=${fields[4]}

curl --fail --location --show-error --output "$artifact" "$url"
actual_sha256=$(brew ruby -rdigest -e 'puts Digest::SHA256.file(ARGV.fetch(0)).hexdigest' "$artifact")

if [[ "$published_sha256" != "$actual_sha256" ]]; then
  printf 'Error: Omnissa API SHA-256 %s does not match downloaded artifact %s\n' \
    "$published_sha256" "$actual_sha256" >&2
  exit 1
fi

MARKETING_VERSION="$marketing_version" \
INTERNAL_VERSION="$internal_version" \
BUILD="$build" \
SHA256="$actual_sha256" \
CASK="$cask" \
  brew ruby -e '
    path = ENV.fetch("CASK")
    text = File.read(path)
    version = [ENV.fetch("MARKETING_VERSION"), ENV.fetch("INTERNAL_VERSION"), ENV.fetch("BUILD")].join(",")
    text.sub!(/^  version ".*"$/, %(  version "#{version}")) or abort "version stanza not found"
    text.sub!(/^  sha256 ".*"$/, %(  sha256 "#{ENV.fetch("SHA256")}")) or abort "sha256 stanza not found"
    File.write(path, text)
  '

printf 'Updated %s to %s (%s)\n' "$cask" "$marketing_version" "$actual_sha256"
