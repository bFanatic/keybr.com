#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Builds keybr and the teacher dashboard from the LOCAL source on the TrueNAS
# over plain SSH and restarts the containers. No GitHub, no local Docker needed.
# Same approach as ovfortuniek/handjes/dockerbuild.sh.
# Requires on the NAS: "/usr/bin/docker" in the NAS user's
# "Allowed sudo commands with no password".
#
# Usage: ./dockerbuild.sh            -> keybr + dashboard
#        ./dockerbuild.sh dashboard  -> only the dashboard (fast)
#        ./dockerbuild.sh keybr      -> only keybr
REMOTE_DIR="${REMOTE_DIR:-/mnt/main/docker/keybr.com}"
PROJECT="keybrcom"
ENV_FILE=".env.truenas"
WHAT="${1:-all}"

# SSH target (user@host) from .env.truenas, unless REMOTE is already set in the shell
if [ -z "${REMOTE:-}" ] && [ -f "$ENV_FILE" ]; then
    REMOTE="$(grep -E '^REMOTE=' "$ENV_FILE" | tail -n 1 | cut -d= -f2- | tr -d "\"'")"
fi
if [ -z "${REMOTE:-}" ]; then
    echo "REMOTE missing: put REMOTE=user@nas.lan in $ENV_FILE" >&2
    exit 1
fi

VERSION="$(date +%Y.%m.%d-%H%M)"

if [ "$WHAT" = "all" ] || [ "$WHAT" = "keybr" ]; then
    echo "Building keybrcom-keybr:$VERSION on $REMOTE (takes a few minutes)"
    # A context via stdin skips .dockerignore, so apply its patterns here.
    # tar matches a pattern anywhere ("data" would also drop packages/*/lib/data),
    # Docker only from the root: anchor plain patterns with "./".
    # tar does not know "**/", but its "*" also matches "/": "*/" works the same.
    tar -czf - \
        --exclude-from=<(grep -vE '^\s*(#|$)' .dockerignore \
            | sed -e 's#/$##' -e 's#^/##' -e 's#^\*\*/#*/#' -e 's#^\([^*]\)#./\1#') . \
        | ssh "$REMOTE" "sudo docker build -t keybrcom-keybr:$VERSION -t keybrcom-keybr:latest -"
fi

if [ "$WHAT" = "all" ] || [ "$WHAT" = "dashboard" ]; then
    echo "Building keybrcom-dashboard:$VERSION on $REMOTE"
    tar -czf - dashboard.ts dashboard.Dockerfile \
        | ssh "$REMOTE" "sudo docker build -f dashboard.Dockerfile -t keybrcom-dashboard:$VERSION -t keybrcom-dashboard:latest -"
fi

# Compose file over (the .env with secrets stays on the NAS), then recreate
scp -q docker-compose.yaml "$REMOTE:$REMOTE_DIR/docker-compose.yaml"
ssh "$REMOTE" "cd $REMOTE_DIR && sudo docker compose -p $PROJECT up -d"

echo
echo "Deployed: $VERSION ($WHAT)"
echo "Logs:     ssh $REMOTE 'sudo docker logs -f ${PROJECT}-keybr-1'"
