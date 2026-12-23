#!/usr/bin/env bash
# The version cache written by version.sh --cache is sourced by hyde-shell, so
# it has to give back the commit message as it is and never run a part of it.

. "$(dirname -- "$0")/lib/common.sh"

version_sh="$REPO_ROOT/Scripts/version.sh"
[ -f "$version_sh" ] || {
    fail "missing Scripts/version.sh"
    finish
}

work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

marker="$work_dir/executed"

##
# Commits a message in a new repository, caches its version and sources the
# cache in a clean shell.
#
# Arguments:
#   $1 - directory name of the repository
#   $2 - commit message
##
check_message() {
    local repo="$work_dir/$1" message="$2" state="$work_dir/state-$1" sourced

    git init -q "$repo"
    git -C "$repo" -c user.name=test -c user.email=test@example.com \
        -c commit.gpgsign=false commit -q --allow-empty -m "$message"

    (cd "$repo" && XDG_STATE_HOME="$state" bash "$version_sh" --cache) >/dev/null 2>&1 ||
        fail "$1: version.sh --cache failed"

    # shellcheck disable=SC2016
    sourced=$(cd "$work_dir" && bash -c '
        . "$1" || exit 1
        printf "%s\n%s\n%s" "$HYDE_CLONE_PATH" "$HYDE_COMMIT_HASH" "$HYDE_VERSION_COMMIT_MSG"
    ' _ "$state/hyde/version" 2>&1)

    [ "$sourced" = "$repo
$(git -C "$repo" rev-parse HEAD)
$message" ] || fail "$1: the sourced cache differs from the commit: $sourced"
    [ ! -e "$marker" ] || fail "$1: sourcing the cache ran a part of the commit message"
    rm -f "$marker"
}

check_message plain 'fix: a plain message'
check_message multiline 'chore: release

- first change
- second change'
check_message quote "fix: follow the user's locale"
check_message quoted_command "fix: keep the user's locale

touch $marker
don't run the line above"
check_message expansions "fix: \$(touch $marker) \`touch $marker\` \"\$HOME\" \\ & it's"
check_message "repo's path" 'fix: a plain message'

finish
