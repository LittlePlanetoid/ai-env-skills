#!/usr/bin/env bash
# Tests the release skill's claude-collaborator.sh with a mock gh.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/release/scripts/claude-collaborator.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh: logs "<token> <args>" to GH_LOG; the user's token is "user-token".
# GH_COLLABORATOR=1 makes Claude's account a collaborator already.
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
printf '%s %s\n' "$GH_TOKEN" "$*" >>"$GH_LOG"
case "$*" in
    "api user --jq .login")
        [[ "$GH_TOKEN" == user-token ]] && echo Owner || echo owner-claude ;;
    "api repos/"*"/collaborators/owner-claude --silent")
        [[ "${GH_COLLABORATOR:-0}" == 1 ]] ;;
    "api user/repository_invitations --jq "*)
        echo 42 ;;
esac
MOCK
chmod +x "$test_root/bin/gh"

run() {
    : >"$test_root/log"
    env PATH="$test_root/bin:$PATH" GH_LOG="$test_root/log" \
        GH_TOKEN=user-token CLAUDE_GH_TOKEN=claude-token "$@" "$script" "$repo" >/dev/null 2>&1
}

repo=owner/project
if ! run; then
    fail 'The script failed on a repository the user owns.'
fi
if ! grep -Fqx 'user-token api -X PUT repos/owner/project/collaborators/owner-claude -f permission=push --silent' "$test_root/log"; then
    fail 'The script did not invite Claude with the user token.'
fi
if ! grep -Fqx 'claude-token api -X PATCH user/repository_invitations/42 --silent' "$test_root/log"; then
    fail 'The script did not accept the invitation with the Claude token.'
fi

if ! run GH_COLLABORATOR=1 || grep -Fq -- '-X' "$test_root/log"; then
    fail 'The script changed a repository where Claude already collaborates.'
fi

repo=someone-else/project
if run AI_ENV_SKILLS_LOG="$test_root/run.log" || grep -Fq -- '-X' "$test_root/log"; then
    fail "The script acted on a repository the user does not own."
fi
if [[ "$(cut -d' ' -f2- "$test_root/run.log")" != 'ERROR release.collaborator someone-else/project failed' ]]; then
    fail "A failure did not go to the run log: $(cat "$test_root/run.log")"
fi

finish 'Claude collaborator tests passed.'
