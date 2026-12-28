# Test the account handoff in isolation. No sudo, real PAM or block devices.
set -euo pipefail
export REKEY_STATE="$PWD/pending"
login_user=test
sed -n '/^login_matches() {/,/^kill_slot() {/p' omarchy-drive-password |
  sed -e '$d' -e 's|/run/wrappers/bin/passwd|fake_passwd|' -e 's|@pamtester@|verify|' > functions
source functions
keyring_matches() { [[ $1 == "$collection" ]]; }
collection=new

verify() { grep -qx "$account"; }
rekey_state_put() { printf '%s=%s\n' "$1" "$2" >"$REKEY_STATE"; }
gum() { echo old; }
fake_passwd() {
  grep -qx 'phase=login' "$REKEY_STATE" || return 1
  diff - <(printf 'old\nnew\nnew\n') || return 1
  touch invoked
  return "$status"
}

account=old
status=1
if set_login_password new old; then exit 1; fi
test -e invoked && grep -qx 'phase=login' "$REKEY_STATE"
rm invoked

# Resume after the disk changed but the account did not.
status=0
set_login_password new
test -e invoked
test ! -e "$REKEY_STATE"
rm invoked

# Interruption after the account change must not rotate it again.
account=new
set_login_password new
test ! -e invoked
test ! -e "$REKEY_STATE"

# The account can commit before the keyring. Preserve the pending phase.
collection=old
if set_login_password new; then exit 1; fi
grep -qx 'phase=login' "$REKEY_STATE"
test ! -e invoked
collection=new
set_login_password new
test ! -e "$REKEY_STATE"
test ! -e invoked

grep -Fq 'status=0 sync_login=true' omarchy-drive-password
