#!/usr/bin/env bash
# Publishes a Trustee Application release on this site. aion-dk/rustee-app's
# release workflow starts this pipeline through its custom webhook, with the
# body {"trustee_app_version": "X.Y.Z"}, once the signed installers are on the
# rustee-app release vX.Y.Z. This script:
#  1. downloads SHA256SUMS and the Windows and macOS installers it lists from
#     that release, checks them against it, and checks that the Windows
#     installer is signed with Lumi's code signing certificate;
#  2. creates the draft release trustee-app-vX.Y.Z here with the installers;
#  3. adds the version at the top of _data/trustee_app.yml on er;
#  4. publishes the release, which creates its tag on that commit.
# GitHub Pages takes a minute or two to rebuild after step 3, so the release is
# public before the page links to it. Safe to rerun.
#
# Reads the webhook body from WEBHOOK_BODY. Needs gh logged in with write
# access to this repository's contents, RUSTEE_APP_TOKEN with read access to
# aion-dk/rustee-app's contents, and jq, osslsigncode and openssl.
set -euo pipefail

source_repo=aion-dk/rustee-app
apps_repo=aion-dk/apps
branch=er
data_file=_data/trustee_app.yml
# Lumi's EV code signing certificate, matched on the UK company number and name
# so that a renewed certificate still passes.
signer_subject='^subject=jurisdictionC=GB, .*serialNumber=04597176, .*CN=LUMI HOLDINGS LIMITED$'
ca_bundle=/etc/ssl/certs/ca-certificates.crt

if ! version=$(jq -er '.trustee_app_version | strings' <<<"${WEBHOOK_BODY:-}" 2>/dev/null) ||
  ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Expected a webhook body like {\"trustee_app_version\": \"X.Y.Z\"}, got: ${WEBHOOK_BODY:-nothing}" >&2
  exit 1
fi
tag="trustee-app-v${version}"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

# 1. Download and check the installers. SHA256SUMS lists what rustee-app's CI
#    built; files attached to the release by hand aren't published from here.
download() { GH_TOKEN="$RUSTEE_APP_TOKEN" gh release download "v${version}" --repo "$source_repo" "$@"; }
download --pattern SHA256SUMS
mapfile -t windows < <(awk '{ file = $2; sub(/^\*/, "", file) } file ~ /_x64-setup\.exe$/ { print file }' SHA256SUMS)
mapfile -t macos < <(awk '{ file = $2; sub(/^\*/, "", file) } file ~ /_universal\.dmg$/ { print file }' SHA256SUMS)
installers=("${windows[@]}" "${macos[@]}")
if [ ${#installers[@]} -eq 0 ]; then
  echo "SHA256SUMS on the rustee-app release v${version} lists no Windows or macOS installer" >&2
  exit 1
fi
for installer in "${installers[@]}"; do
  download --pattern "$installer"
done

for installer in "${installers[@]}"; do
  expected=$(awk -v name="$installer" '{ file = $2; sub(/^\*/, "", file) } file == name { print $1 }' SHA256SUMS)
  if [ -z "$expected" ] || [ "$expected" != "$(sha256sum "$installer" | cut -d' ' -f1)" ]; then
    echo "${installer} doesn't match SHA256SUMS on the rustee-app release" >&2
    exit 1
  fi
done

for installer in "${windows[@]}"; do
  if ! osslsigncode verify -in "$installer" -CAfile "$ca_bundle" -TSA-CAfile "$ca_bundle" >verify.log 2>&1; then
    cat verify.log >&2
    echo "${installer} has no valid signature" >&2
    exit 1
  fi
  rm -f signature.der
  osslsigncode extract-signature -in "$installer" -out signature.der >/dev/null
  if ! openssl pkcs7 -inform DER -in signature.der -print_certs -noout | grep -Eq "$signer_subject"; then
    openssl pkcs7 -inform DER -in signature.der -print_certs -noout | grep '^subject=' >&2
    echo "${installer} isn't signed with Lumi's code signing certificate" >&2
    exit 1
  fi
  echo "${installer}: signed by LUMI HOLDINGS LIMITED"
done

# 2. Create the draft release, or update the files of one an earlier run left.
state=$(gh release view "$tag" --repo "$apps_repo" --json isDraft \
  --jq 'if .isDraft then "draft" else "published" end' 2>/dev/null || echo missing)
case "$state" in
missing)
  gh release create "$tag" --repo "$apps_repo" --draft --target "$branch" \
    --title "$tag" --notes "Trustee Application ${version}." "${installers[@]}" ;;
draft) gh release upload "$tag" --repo "$apps_repo" --clobber "${installers[@]}" ;;
published) echo "${tag} is already published; left its files as they are." ;;
esac

# 3. Add the version to the data file.
if ! response=$(gh api "repos/${apps_repo}/contents/${data_file}?ref=${branch}"); then
  echo "Could not read ${data_file} on ${apps_repo}@${branch}" >&2
  exit 1
fi
jq -r .content <<<"$response" | base64 -d >data.yml

if grep -Eq "^- version: \"?${version//./\\.}\"?[[:space:]]*$" data.yml; then
  echo "v${version} is already in ${data_file}; left it as it is."
  commit=$(gh api "repos/${apps_repo}/commits/${branch}" --jq .sha)
else
  entry="- version: \"${version}\""
  url="https://github.com/${apps_repo}/releases/download/${tag}"
  [ ${#windows[@]} -eq 0 ] || entry+=$'\n'"  windows: ${url}/${windows[0]}"
  [ ${#macos[@]} -eq 0 ] || entry+=$'\n'"  macos: ${url}/${macos[0]}"
  # The data file is a YAML list after a comment header: the new entry goes in
  # front of the first item.
  ENTRY="$entry" awk '
    !done && /^- / { print ENVIRON["ENTRY"]; done = 1 }
    { print }
    END { if (!done) print ENVIRON["ENTRY"] }
  ' data.yml >updated.yml
  commit=$(gh api --method PUT "repos/${apps_repo}/contents/${data_file}" \
    -f branch="$branch" \
    -f sha="$(jq -r .sha <<<"$response")" \
    -f message="Add Trustee Application v${version}"$'\n\n'"Published by ${CIRCLE_BUILD_URL:-the publish-trustee-app pipeline}" \
    -f content="$(base64 -w0 updated.yml)" \
    --jq .commit.sha)
  echo "Added v${version} to ${data_file} in ${commit}"
fi

# 4. Publish the release, tagging the commit that lists it.
if [ "$state" != published ]; then
  gh release edit "$tag" --repo "$apps_repo" --target "$commit" --draft=false >/dev/null
fi
echo "Published https://github.com/${apps_repo}/releases/tag/${tag}"
echo "https://aion-dk.github.io/apps/ shows v${version} once GitHub Pages has rebuilt, usually within a few minutes."
