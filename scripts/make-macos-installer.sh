#!/bin/bash
#
# Builds the macOS installer package (Svarog-Wider-macOS.pkg) that installs the
# VST3 and AU builds of Svarog Wider in one go, instead of shipping the two
# bundles as separate downloads.
#
# Usage:
#   scripts/make-macos-installer.sh <artefacts-dir> <version> <output.pkg>
#
# <artefacts-dir> is a CMake artefacts folder, e.g.
#   build/src/SvarogWider_artefacts/Release
# and must contain:
#   VST3/Svarog Wider.vst3
#   AU/Svarog Wider.component
#
# The package installs system-wide:
#   /Library/Audio/Plug-Ins/VST3/Svarog Wider.vst3
#   /Library/Audio/Plug-Ins/Components/Svarog Wider.component
#
# Set SVAROG_WIDER_INSTALLER_SIGN_IDENTITY to a "Developer ID Installer"
# identity (e.g. "Developer ID Installer: Svarog Studio (TEAMID)") to sign the
# package; without it the package is unsigned.

set -euo pipefail

if [ "$#" -ne 3 ]; then
    echo "usage: $0 <artefacts-dir> <version> <output.pkg>" >&2
    exit 2
fi

ARTEFACTS_DIR=$1
VERSION=$2
OUTPUT_PKG=$3

VST3_BUNDLE="$ARTEFACTS_DIR/VST3/Svarog Wider.vst3"
AU_BUNDLE="$ARTEFACTS_DIR/AU/Svarog Wider.component"

for bundle in "$VST3_BUNDLE" "$AU_BUNDLE"; do
    if [ ! -d "$bundle" ]; then
        echo "error: missing plug-in bundle: $bundle" >&2
        exit 1
    fi
done

BUNDLE_ID=com.svarogstudio.svarogwider
VST3_PKG_ID="$BUNDLE_ID.vst3"
AU_PKG_ID="$BUNDLE_ID.au"

# Everything is staged in a scratch directory that is removed on exit.
WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/svarog-wider-pkg.XXXXXX")
trap 'rm -rf "$WORK_DIR"' EXIT

PACKAGES_DIR="$WORK_DIR/packages"
RESOURCES_DIR="$WORK_DIR/resources"
mkdir -p "$PACKAGES_DIR" "$RESOURCES_DIR" "$(dirname "$OUTPUT_PKG")"

# ---------------------------------------------------------------------------
# Component packages: one per plug-in, each with its own root so the bundle
# lands in the folder its host searches.
# ---------------------------------------------------------------------------
VST3_ROOT="$WORK_DIR/vst3-root/Library/Audio/Plug-Ins/VST3"
AU_ROOT="$WORK_DIR/au-root/Library/Audio/Plug-Ins/Components"
mkdir -p "$VST3_ROOT" "$AU_ROOT"

# `ditto` preserves the bundle layout, symlinks and executable bits; `--norsrc`
# keeps most extended attributes and resource forks out of the payload. The
# package may still list `._*` AppleDouble entries in its BOM for the
# `com.apple.provenance` attribute that macOS attaches to built binaries; the
# Installer applies those as extended attributes rather than visible files.
ditto --norsrc "$VST3_BUNDLE" "$VST3_ROOT/Svarog Wider.vst3"
ditto --norsrc "$AU_BUNDLE" "$AU_ROOT/Svarog Wider.component"

pkgbuild --root "$WORK_DIR/vst3-root" \
         --identifier "$VST3_PKG_ID" \
         --version "$VERSION" \
         --install-location "/" \
         --ownership recommended \
         "$PACKAGES_DIR/Svarog-Wider-VST3.pkg"

pkgbuild --root "$WORK_DIR/au-root" \
         --identifier "$AU_PKG_ID" \
         --version "$VERSION" \
         --install-location "/" \
         --ownership recommended \
         "$PACKAGES_DIR/Svarog-Wider-AU.pkg"

# ---------------------------------------------------------------------------
# Distribution: one installer window that installs both components with no
# choices to make, plus a short welcome/conclusion text.
# ---------------------------------------------------------------------------
cat > "$RESOURCES_DIR/welcome.html" <<EOF
<html>
<body>
<h2>Svarog Wider $VERSION</h2>
<p>This installer places the Svarog Wider plug-in in the system plug-in
folders so every audio host on this Mac can load it:</p>
<ul>
  <li><b>VST3</b> &ndash; /Library/Audio/Plug-Ins/VST3</li>
  <li><b>Audio Unit</b> &ndash; /Library/Audio/Plug-Ins/Components</li>
</ul>
<p>Administrator rights are required. No restart is needed; rescan the plug-ins
in your host after installing.</p>
</body>
</html>
EOF

cat > "$RESOURCES_DIR/conclusion.html" <<EOF
<html>
<body>
<h2>Installation complete</h2>
<p>Svarog Wider $VERSION is installed. Open your plug-in host and rescan for
new plug-ins to find it under <b>Svarog Studio</b>.</p>
</body>
</html>
EOF

cat > "$WORK_DIR/distribution.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>Svarog Wider</title>
    <organization>$BUNDLE_ID</organization>
    <options customize="never" require-scripts="false" rootVolumeOnly="true"
             hostArchitectures="arm64,x86_64"/>
    <domains enable_localSystem="true" enable_currentUserHome="false" enable_anywhere="false"/>
    <volume-check>
        <allowed-os-versions>
            <os-version min="10.13"/>
        </allowed-os-versions>
    </volume-check>
    <welcome file="welcome.html"/>
    <conclusion file="conclusion.html"/>
    <choices-outline>
        <line choice="default">
            <line choice="$VST3_PKG_ID"/>
            <line choice="$AU_PKG_ID"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="$VST3_PKG_ID" visible="false" enabled="false" selected="true">
        <pkg-ref id="$VST3_PKG_ID"/>
    </choice>
    <choice id="$AU_PKG_ID" visible="false" enabled="false" selected="true">
        <pkg-ref id="$AU_PKG_ID"/>
    </choice>
    <pkg-ref id="$VST3_PKG_ID" version="$VERSION" onConclusion="none">Svarog-Wider-VST3.pkg</pkg-ref>
    <pkg-ref id="$AU_PKG_ID" version="$VERSION" onConclusion="none">Svarog-Wider-AU.pkg</pkg-ref>
</installer-gui-script>
EOF

SIGN_ARGS=()
if [ -n "${SVAROG_WIDER_INSTALLER_SIGN_IDENTITY:-}" ]; then
    SIGN_ARGS=(--sign "$SVAROG_WIDER_INSTALLER_SIGN_IDENTITY")
fi

# macOS still ships bash 3.2, where `"${SIGN_ARGS[@]}"` on an empty array trips
# `set -u`; the `+` form expands to nothing in that case.
productbuild --distribution "$WORK_DIR/distribution.xml" \
             --package-path "$PACKAGES_DIR" \
             --resources "$RESOURCES_DIR" \
             ${SIGN_ARGS[@]+"${SIGN_ARGS[@]}"} \
             "$OUTPUT_PKG"

echo "Built $OUTPUT_PKG"
