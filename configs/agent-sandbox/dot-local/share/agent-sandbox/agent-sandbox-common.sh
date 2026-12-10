# shellcheck shell=bash disable=SC2034
#
# Description: Shared constants and helpers for agent-sandbox and agent-sandbox-bake
#

image_alias="agent-base"
incus_profile="${INCUS_PROFILE:-agent-sandbox}"

sandbox_uid=1000
sandbox_gid=1000
sandbox_user="$(id -un)"

_print_header() { echo "==> $1"; }

check_incus() {
    if ! command -v incus >/dev/null 2>&1; then
        echo "Error: incus command not found" >&2
        return 1
    fi
    if ! incus list >/dev/null 2>&1; then
        echo "Error: Cannot connect to Incus. Are you in the incus-admin group?" >&2
        return 1
    fi
}

_wait_until() {
    local timeout="$1" what="$2" deadline
    shift 2
    deadline=$((SECONDS + timeout))
    until "$@" >/dev/null 2>&1; do
        if ((SECONDS >= deadline)); then
            echo "Error: timed out after ${timeout}s waiting for $what" >&2
            return 1
        fi
        sleep 1
    done
}

_wait_for_container() {
    _wait_until 30 "$1" incus exec "$1" -- true
}

_wait_for_network() {
    echo -n "Waiting for network in $1... "
    _wait_until 60 "network in $1" incus exec "$1" -- ping -c1 -W1 1.1.1.1 && echo "done!"
}
