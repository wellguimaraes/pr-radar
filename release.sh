#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

fail() { echo "$*" >&2; exit 1; }
usage="Usage: ./release.sh X.Y.Z [--publish [notes.md]]"
[[ $# -ge 1 && $# -le 3 && ( $# == 1 || $2 == --publish ) ]] || fail "$usage"
version="${1#v}"
tag="v$version"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "$usage"
[[ "$version" == "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)" ]] ||
    fail "Update the version and build number in Resources/Info.plist first."
[[ -z "$(git status --porcelain)" ]] || fail "Commit changes before building a release."
commit="$(git rev-parse HEAD)"
if [[ $# -gt 1 ]]; then
    [[ $# == 2 || -s "$3" ]] || fail "Release notes file missing or empty."
    gh auth status --hostname github.com >/dev/null
    refs="$(git ls-remote origin refs/heads/main "refs/tags/$tag")"
    [[ "$refs" == "$commit"$'\t'refs/heads/main ]] ||
        fail "Push the release commit to main and check that $tag is available."
fi

: "${CSC_NAME:?Set the Developer ID Application identity name}"
: "${CSC_KEYCHAIN:?Set the path to the signing keychain}"
: "${APPLE_API_KEY:?Set the path to the App Store Connect private key}"
: "${APPLE_API_KEY_ID:?Set the App Store Connect key ID}"
: "${APPLE_API_ISSUER:?Set the App Store Connect issuer ID}"
identity="Developer ID Application: ${CSC_NAME#Developer ID Application: }"
sign=(codesign --force --timestamp --keychain "$CSC_KEYCHAIN" --sign "$identity")

output="$PWD/.build/release"
mkdir -p "$output"
work="$(mktemp -d "$output/stage.XXXXXX")"
trap 'rm -rf "$work"' EXIT
app="$work/image/PR Radar.app"
name="PR-Radar-$version.dmg"
dmg="$work/$name"

notarize() {
    echo "Submitting $(basename "$1") for notarization…"
    xcrun notarytool submit "$1" --wait --output-format json \
        --key "$APPLE_API_KEY" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER" \
        | tee "$work/submission.json"
    [[ "$(plutil -extract status raw "$work/submission.json")" == Accepted ]] ||
        fail "Apple did not accept the submission. Check the submission ID above."
    xcrun stapler staple "$2"
    xcrun stapler validate "$2"
    codesign --verify --strict --verbose "$2"
}

swift test
./scripts/build-app.sh "$app" --arch arm64 --arch x86_64
archs="$(lipo -archs "$app/Contents/MacOS/PRRadar")"
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] ||
    fail "Expected a universal binary, found $archs."
"${sign[@]}" --options runtime "$app"

# Keep the app's ticket with it even after it leaves the disk image.
ditto -c -k --keepParent "$app" "$work/PR-Radar.zip"
notarize "$work/PR-Radar.zip" "$app"
spctl --assess --type execute --verbose "$app"

ln -s /Applications "$work/image/Applications"
hdiutil create -volname "PR Radar" -srcfolder "$work/image" -format UDZO "$dmg"
bundleID="$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")"
"${sign[@]}" --identifier "$bundleID.dmg" "$dmg"
notarize "$dmg" "$dmg"
spctl --assess --type open --context context:primary-signature --verbose "$dmg"
hdiutil verify "$dmg"

mv "$dmg" "$output/$name"
(cd "$output" && shasum -a 256 "$name" > "$name.sha256")
echo "Verified $output/$name"

if [[ $# -gt 1 ]]; then
    [[ "$(git rev-parse HEAD)" == "$commit" && -z "$(git status --porcelain)" ]] ||
        fail "The checkout changed during the build."
    notes=(--generate-notes)
    if [[ $# == 3 ]]; then notes=(--notes-file "$3"); fi
    git tag "$tag" "$commit"
    git push origin "refs/tags/$tag"
    gh release create "$tag" --verify-tag --title "PR Radar $tag" "${notes[@]}" \
        "$output/$name" "$output/$name.sha256"
fi
