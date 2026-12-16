#!/bin/bash
# Back up the release signing keys (vendor/lineage-priv) as one passphrase-encrypted file, to store off the VM.
# Run it interactively on the build VM, so you can type the passphrase:
#   gcloud compute ssh mist-builder --zone us-central1-a -- -t 'bash /src/axion23/.repo/local_manifests/scripts/backup-keys.sh'
# Writes ~/axion-keys-<UTC date>.tar.gpg (AES-256), checks that it decrypts to the same file list, and prints its
# SHA-256. The key files themselves are never printed.
# Restore into a tree: gpg -d axion-keys-<date>.tar.gpg | tar -x -C <tree>/vendor
set -euo pipefail
TOP=${TOP:-/src/axion23}
SRC=$TOP/vendor/lineage-priv
[ -s "$SRC/keys/releasekey.pk8" ] || { echo "no release keys in $SRC/keys" >&2; exit 1; }
command -v gpg >/dev/null || { echo "gpg is missing: sudo apt-get install -y gnupg" >&2; exit 1; }
[ -t 0 ] || { echo "run this interactively (ssh -t), so you can type the passphrase" >&2; exit 1; }
OUT=$HOME/axion-keys-$(date -u +%Y%m%d).tar.gpg
[ -e "$OUT" ] && { echo "$OUT already exists; move it away first" >&2; exit 1; }
umask 077

read -rsp "Passphrase (12+ characters, keep it in your password manager): " P </dev/tty; echo
read -rsp "Same passphrase again: " P2 </dev/tty; echo
[ "$P" = "$P2" ] || { echo "the passphrases differ" >&2; exit 1; }
[ ${#P} -ge 12 ] || { echo "use at least 12 characters" >&2; exit 1; }
unset P2

# The passphrase goes to gpg through a pipe from the printf builtin: no temp file, not visible in ps.
tar -C "$TOP/vendor" -cf - lineage-priv \
  | gpg --batch --yes --symmetric --cipher-algo AES256 --pinentry-mode loopback --passphrase-fd 3 \
        -o "$OUT" 3< <(printf '%s' "$P")

want=$(tar -C "$TOP/vendor" -cf - lineage-priv | tar -t | sort)
got=$(gpg --batch --quiet --pinentry-mode loopback --passphrase-fd 3 -d "$OUT" 3< <(printf '%s' "$P") | tar -t | sort)
unset P
if [ "$want" != "$got" ]; then
  rm -f "$OUT"; echo "check failed: the archive does not decrypt to the same files; nothing kept" >&2; exit 1
fi

echo "OK: $(echo "$got" | grep -vc '/$') files encrypted into $OUT"
sha256sum "$OUT"
echo "Next: copy it to two places off the VM, for example:"
echo "  gcloud compute scp --zone us-central1-a mist-builder:$OUT <folder on your PC>"
echo "Without this file and its passphrase, no future update can be signed for phones running these builds."
