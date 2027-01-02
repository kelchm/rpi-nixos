# Test the account handoff in isolation. No sudo, real PAM or block devices.
set -euo pipefail
export REKEY_STATE="$PWD/pending"
login_user=test
sed -n '/^login_matches() {/,/^kill_slot() {/p' omarchy-drive-password |
  sed -e '$d' -e 's|/run/wrappers/bin/passwd|fake_passwd|' -e 's|@pamtester@|verify|' > functions
source functions

# Without a running daemon PAM would accept any password.
verify() { cat >/dev/null; }
unset GNOME_KEYRING_CONTROL
export XDG_RUNTIME_DIR="$PWD/no-daemon"
if keyring_matches new; then exit 1; fi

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

# A mismatch must stop before the disk changes.
sed -n '/^change_selected_drive() {/,/^}/p' omarchy-drive-password > selected
source selected
touch disk
root_drive=$(readlink -f disk)
luks_drives() { echo "$root_drive"; }
drive_key_slot() { [[ $2 == old ]] && echo 0 || return 2; }
owner_slot_matches() { :; }
other_key_slots() { :; }
omarchy-i18n() { echo "$1"; }
gum() { [[ ${*: -1} == drive.currentPassword ]] && echo old || echo new; }
change_system_password() { echo "$*" > changed; }

login=true account=old collection=old
change_selected_drive
grep -qx 'old new 0' changed
rm changed

for mismatch in login=false account=other collection=other; do
  login=true account=old collection=old
  declare "$mismatch"
  if change_selected_drive; then exit 1; fi
  test ! -e changed
done
