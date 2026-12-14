#!/bin/bash
# One-time, offline generation for Lineage releasetools.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
repo=$(realpath "$here/../..")
top=$(realpath -m "$HOME/los24")
keys=$(realpath -m "${T545_KEYS:-$HOME/t545/keys}")
subject=${T545_KEY_SUBJECT:-/O=Android/OU=Development/CN=Android}
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $keys != "$repo" && $keys != "$repo/"* && $keys != "$top" && $keys != "$top/"* &&
   $keys != /mnt/* && $keys =~ ^/[a-zA-Z0-9._/-]+$ ]] ||
    fail "Choose a Linux key directory outside both checkouts, without spaces."
roles=(releasekey platform shared media networkstack sdk_sandbox bluetooth nfc cyngn-app testcert verity cts_uicc_2021)
mapfile -t modules < "$here/apex-keys-los24.txt"
((${#modules[@]})) || fail "No APEX key names"
expected=()
for name in "${roles[@]}" "${modules[@]}"; do
    [[ $name =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]+$ ]] || fail "Invalid key name"
    expected+=("$name.pk8" "$name.x509.pem")
done
for name in "${modules[@]}"; do expected+=("$name.pem"); done

make_pair() {
    local name=$1 bits=$2
    openssl genrsa -out "$name.tmp" "$bits" || return 1
    openssl req -new -x509 -sha256 -days 10000 -key "$name.tmp" \
        -subj "$subject" -out "$name.x509.pem" || return 1
    openssl pkcs8 -topk8 -nocrypt -outform DER -in "$name.tmp" -out "$name.pk8" || return 1
    rm "$name.tmp" || return 1
    if [[ $bits == 4096 ]]; then openssl genrsa -out "$name.pem" 4096; fi
}
if [[ $* == --check ]]; then
    [[ -d $keys && -O $keys && $(stat -c %a "$keys") == 700 && -s $keys/SHA256SUMS ]] ||
        fail "Missing or unsafe $keys. Restore your backup if you have already signed a build."
    cd "$keys"
    for f in "${expected[@]}" SHA256SUMS; do
        [[ -s $f && -f $f && ! -L $f && -O $f && $(stat -c %a "$f") == 600 ]] ||
            fail "Missing or unsafe $f. Restore the original key set."
    done
    sha256sum "${expected[@]}" | cmp -s - SHA256SUMS || fail "Signing keys changed. Check your backup."
    exit 0
fi
if [[ $* == --add-missing ]]; then
    # Adds keys for APEX names appended to apex-keys-los24.txt. Existing files are verified and never rewritten.
    [[ -d $keys && -O $keys && $(stat -c %a "$keys") == 700 && -s $keys/SHA256SUMS ]] ||
        fail "Missing or unsafe $keys. Restore your backup first."
    cd "$keys"
    sha256sum --quiet -c SHA256SUMS || fail "Existing signing keys changed. Restore your backup."
    added=()
    for name in "${modules[@]}"; do
        if [[ -e $name.pk8 || -e $name.x509.pem || -e $name.pem ]]; then
            [[ -s $name.pk8 && -s $name.x509.pem && -s $name.pem ]] || fail "Incomplete key set for $name"
            continue
        fi
        work=$(mktemp -d "$keys/.add.XXXXXXXX")
        (cd "$work" && make_pair "$name" 4096) || { rm -rf -- "$work"; fail "Key generation failed for $name"; }
        chmod 600 "$work"/*
        for f in "$name.pk8" "$name.x509.pem" "$name.pem"; do mv -n "$work/$f" "$f"; done
        rm -rf -- "$work"
        added+=("$name")
    done
    sha256sum "${expected[@]}" >SHA256SUMS.new && chmod 600 SHA256SUMS.new && mv SHA256SUMS.new SHA256SUMS
    if ((${#added[@]})); then
        printf 'Added keys for: %s\n' "${added[@]}"
        echo "Update your backup of $keys now."
    else
        echo "No missing keys."
    fi
    exit 0
fi
[[ $# == 0 ]] || fail "Usage: $0 [--check|--add-missing]"
[[ ! -e $keys && ! -L $keys ]] || fail "Refusing to overwrite $keys. Back it up and reuse it."
mkdir -p "$(dirname "$keys")"
work=$(mktemp -d "$keys.new.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
echo "Generating unencrypted signing keys. Keep this directory private."
# Equivalent to the unencrypted RSA output of development/tools/make_key.
# Each APEX has a distinct payload key and a separate container certificate.
for name in "${roles[@]}"; do make_pair "$name" 2048; done
export -f make_pair
export subject
printf '%s\n' "${modules[@]}" | xargs -P 4 -n 1 bash -c 'make_pair "$1" 4096' _
sha256sum "${expected[@]}" >SHA256SUMS
cd ..
mv -nT "$work" "$keys"
[[ ! -e $work ]] || fail "Another process created $keys. Refusing to replace it."
trap - EXIT
echo "Back up the entire $keys directory to encrypted offline storage now. Never commit or share it."
