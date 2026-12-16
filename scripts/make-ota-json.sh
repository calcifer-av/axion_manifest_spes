#!/bin/bash
# Print the updater JSON entry for a release zip, in the AxionOS official_devices format.
# Usage: scripts/make-ota-json.sh <zip> <download-url> > OTA/GMS/spes.json   (in calcifer-av/axion_ota_spes)
# The URL must be a direct download. GitHub release assets must be under 2 GiB; the GMS zip is about 1.9 GiB.
set -eu
ZIP=$1; URL=$2
[ -f "$ZIP" ] || { echo "no such zip: $ZIP" >&2; exit 1; }
NAME=$(basename "$ZIP")
TS=$(unzip -p "$ZIP" META-INF/com/android/metadata | sed -n 's/^post-timestamp=//p')
VER=$(echo "$NAME" | sed -nE 's/^axion-([0-9.]+)-.*/\1/p')
TYPE=$(echo "$NAME" | sed -nE 's/^axion-[0-9.]+-[A-Z]+-[0-9]{8}-([A-Z]+)-.*/\1/p')
[ -n "$TS" ] && [ -n "$VER" ] && [ -n "$TYPE" ] || { echo "cannot parse $NAME or its metadata" >&2; exit 1; }
cat <<EOF
{
    "response": [
        {
            "datetime": $TS,
            "filename": "$NAME",
            "id": "$(sha256sum "$ZIP" | cut -d' ' -f1)",
            "romtype": "$TYPE",
            "size": $(stat -c %s "$ZIP"),
            "url": "$URL",
            "version": "$VER"
        }
    ]
}
EOF
