#!/bin/sh

#  ci_pre_xcodebuild.sh
#  Xcode Cloud runs this after ci_post_clone.sh (project generated, packages
#  resolved) and right before xcodebuild.
#
#  project.yml pins CURRENT_PROJECT_VERSION to "1", so every archive would come
#  out as build "1.0 (1)". App Store Connect silently drops a build whose number
#  already exists — which is why a green Xcode Cloud build never shows up under
#  TestFlight / "Add Build". Stamp every build with Xcode Cloud's own
#  ever-increasing counter (CI_BUILD_NUMBER) so each one is unique.

set -e

# ── TMDB token ───────────────────────────────────────────────────────────────
# Posters, backdrops, ratings and descriptions come from TMDB. The token is
# never committed: add it in App Store Connect → Xcode Cloud → the workflow →
# Environment → Environment Variables as TMDB_READ_TOKEN (tick "Secret").
# Written into the bundled-defaults file for this build only; never echoed.
REPO_ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}"
# Forgive the usual paste slips: surrounding spaces/newlines, quotes, and a
# copied "Bearer " prefix.
TOKEN=$(printf '%s' "${TMDB_READ_TOKEN:-}" | tr -d '\r\n\t' | sed -e 's/^ *//' -e 's/ *$//' \
    -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\\1/" -e 's/^[Bb]earer  *//')
if [ -z "$TOKEN" ]; then
    echo "ci_pre_xcodebuild: warning: TMDB_READ_TOKEN not set — no TMDB artwork or ratings in this build." >&2
elif printf '%s' "$TOKEN" | grep -q '[^A-Za-z0-9._-]'; then
    echo "ci_pre_xcodebuild: error: TMDB_READ_TOKEN contains unexpected characters — paste only the token itself." >&2
    exit 1
else
    {
        echo 'import Foundation'
        echo ''
        echo '/// Written by ci_pre_xcodebuild.sh from the TMDB_READ_TOKEN secret.'
        echo 'enum TMDBDefaults {'
        printf '    static let readAccessToken = "%s"\n' "$TOKEN"
        echo '}'
    } > "$REPO_ROOT/Sources/App/TMDBDefaults.swift"
    # Say what kind of key it looks like — never the key itself.
    case "$TOKEN" in
        eyJ*.*.*) KIND="v4 API Read Access Token" ;;
        *) if [ ${#TOKEN} -eq 32 ]; then KIND="v3 API key"; else KIND="unrecognised format — check it"; fi ;;
    esac
    echo "ci_pre_xcodebuild: TMDB token found and written (${#TOKEN} chars, $KIND)."
fi

if [ -z "$CI_BUILD_NUMBER" ]; then
    echo "ci_pre_xcodebuild: CI_BUILD_NUMBER unset (local build?) — leaving the version as-is."
    exit 0
fi

cd "${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}"

# The app and the Top Shelf extension must ship the same CFBundleVersion.
for plist in Sources/App/Info.plist Sources/TopShelf/Info.plist; do
    if [ -f "$plist" ]; then
        /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $CI_BUILD_NUMBER" "$plist" 2>/dev/null \
            || /usr/libexec/PlistBuddy -c "Add :CFBundleVersion string $CI_BUILD_NUMBER" "$plist"
        echo "ci_pre_xcodebuild: $plist  CFBundleVersion -> $CI_BUILD_NUMBER"
    else
        echo "ci_pre_xcodebuild: $plist not found (did ci_post_clone.sh run?)" >&2
        exit 1
    fi
done
