# shared settings for Zapret2Mac service scripts
BASE=/Library/Zapret2Mac
LABEL=io.github.zapret2mac
PLIST=/Library/LaunchDaemons/$LABEL.plist
ANCHOR=com.apple/zapret2mac
TOKEN_FILE=/var/run/zapret2mac.pf-token
KEEPINIT_FILE=/var/db/zapret2mac.keepinit
UTUN_UNIT=81
UTUN_IF=utun80
ENGINE=nfqws2
DATA_ROOT_PATTERN='/Users/*/Library/Application Support/Zapret2Mac'

check_data_root() {
    case "$1" in
        */../*|*/./*) echo 'invalid user data path' >&2; exit 1 ;;
        /Users/*/'Library/Application Support/Zapret2Mac') ;;
        *) echo 'invalid user data path' >&2; exit 1 ;;
    esac
}

valid_strategy() {
    printf '%s\n' "$1" | /usr/bin/grep -Eq '^general(-[a-z0-9]+)*$' && [ -f "$BASE/strategies/$1.conf" ]
}

release_pf_token() {
    if [ -s "$TOKEN_FILE" ]; then
        TOKEN=$(/bin/cat "$TOKEN_FILE" 2>/dev/null || true)
        if [ -n "$TOKEN" ]; then /sbin/pfctl -X "$TOKEN" >/dev/null 2>&1 || true; fi
        /bin/rm -f "$TOKEN_FILE"
    fi
}
