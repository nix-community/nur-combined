# Cases for alpine-recovery-install and its hook. Uses INSTALLER, HOOK_OK,
# HOOK_BAD_KEY, HOOK_LZBT_FAILS, COMMAND_FAILS, IMAGE_A and IMAGE_B from the
# environment.
fail() { echo "FAIL: $*" >&2; exit 1; }
case_() { echo "--- $*"; }

for name in one two; do
  openssl req -new -x509 -newkey rsa:2048 -nodes -subj "/CN=$name/" -days 30 \
    -keyout $name.key -out $name.pem 2>/dev/null
done
esp=$PWD/esp
dir=$esp/EFI/Linux
dst=$dir/alpine-recovery.efi
tmp=$dir/.alpine-recovery.efi.tmp
mkdir -p "$esp"
# IMAGE KEY CERT ESP
install_() { "$INSTALLER" "$1" "$4" "$2" "$3"; }
plain() { "$INSTALLER" "$1" "$esp"; }
verifies() { sbverify --cert "$1" "$dst" >/dev/null 2>&1; }
no_leftovers() {
  [ "$(ls -A "$dir" | sort | tr '\n' ' ')" = "alpine-recovery.efi alpine-recovery.stamp " ] ||
    fail "unexpected files: $(ls -A "$dir")"
}

case_ fresh install
install_ "$IMAGE_A" one.key one.pem "$esp" || fail status
verifies one.pem || fail "bad signature"
no_leftovers

case_ unchanged
before=$(stat -c '%i %Y %Z' "$dst"); sleep 1.1
install_ "$IMAGE_A" one.key one.pem "$esp" || fail status
[ "$before" = "$(stat -c '%i %Y %Z' "$dst")" ] || fail rewritten

case_ different image
old=$(sha256sum <"$dst")
install_ "$IMAGE_B" one.key one.pem "$esp" || fail status
[ "$old" != "$(sha256sum <"$dst")" ] || fail "not replaced"
verifies one.pem || fail "bad signature"

case_ different certificate
install_ "$IMAGE_B" two.key two.pem "$esp" || fail status
verifies two.pem || fail "not signed with the new key"
if verifies one.pem; then fail "still signed with the old key"; fi

case_ interrupted install
echo partial >"$tmp"
install_ "$IMAGE_B" two.key two.pem "$esp" || fail status
no_leftovers

case_ corrupt image, current stamp
printf 'XXXXXXXX' | dd of="$dst" bs=1 seek=20000 conv=notrunc status=none
if verifies two.pem; then fail "corruption not visible to the test"; fi
install_ "$IMAGE_B" two.key two.pem "$esp" || fail status
verifies two.pem || fail "not repaired"

case_ missing key
old=$(sha256sum <"$dst")
if install_ "$IMAGE_A" missing.key two.pem "$esp"; then fail "status 0"; fi
[ "$old" = "$(sha256sum <"$dst")" ] || fail "old image changed"
no_leftovers

case_ mismatched key and certificate
if install_ "$IMAGE_A" one.key two.pem "$esp"; then fail "status 0"; fi
[ "$old" = "$(sha256sum <"$dst")" ] || fail "old image changed"
no_leftovers

case_ not enough space
truncate -s 15T huge.efi
if install_ huge.efi two.key two.pem "$esp" 2>err; then fail "status 0"; fi
grep -q 'not enough space' err || fail "message: $(cat err)"
[ "$old" = "$(sha256sum <"$dst")" ] || fail "old image changed"
rm huge.efi

case_ switch to unsigned
plain "$IMAGE_B" || fail status
cmp "$IMAGE_B" "$dst" || fail "not the unsigned image"
no_leftovers

case_ unsigned, unchanged
before=$(stat -c '%i %Y %Z' "$dst"); sleep 1.1
plain "$IMAGE_B" || fail status
[ "$before" = "$(stat -c '%i %Y %Z' "$dst")" ] || fail rewritten

case_ unsigned, corrupt image, current stamp
printf 'XXXXXXXX' | dd of="$dst" bs=1 seek=20000 conv=notrunc status=none
plain "$IMAGE_B" || fail status
cmp "$IMAGE_B" "$dst" || fail "not repaired"

case_ switch back to signed
install_ "$IMAGE_B" two.key two.pem "$esp" || fail status
verifies two.pem || fail "not signed"

case_ key without certificate
rc=0; "$INSTALLER" "$IMAGE_B" "$esp" two.key 2>/dev/null || rc=$?
[ $rc = 2 ] || fail "status $rc"

case_ hook runs lzbt with its arguments, then the installer
mkdir hook-esp
"$HOOK_OK" /toplevel || fail status
[ "$(cat lzbt-args)" = /toplevel ] || fail "lzbt arguments"
sbverify --cert one.pem hook-esp/EFI/Linux/alpine-recovery.efi >/dev/null || fail "not installed"

case_ hook, lzbt fails
rm -r hook-esp; mkdir hook-esp
rc=0; "$HOOK_LZBT_FAILS" /toplevel || rc=$?
[ $rc = 3 ] || fail "status $rc"
[ -z "$(ls -A hook-esp)" ] || fail "installer ran"

case_ hook, installer fails
rc=0; "$HOOK_BAD_KEY" /toplevel 2>err || rc=$?
[ $rc = 0 ] || fail "status $rc"
grep -q 'WARNING: recovery image was not updated' err || fail "message: $(cat err)"

case_ command, installer fails in a strict script
rc=0; "$COMMAND_FAILS" >out 2>err || rc=$?
[ $rc = 0 ] || fail "status $rc"
[ "$(tail -n 1 out)" = "still running" ] || fail "the script stopped"
grep -q 'WARNING: recovery image was not updated' err || fail "message: $(cat err)"
touch "$out"
