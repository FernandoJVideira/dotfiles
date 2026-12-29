#!/usr/bin/env bash
# Run in a new Work/Development login. No account or image download is needed.
set -euo pipefail

for cmd in zeditor go node pnpm tsc java javac dotnet python3 conda-shell gh just \
  shellcheck cloudflared migrate air mockgen sqlc gopls typescript-language-server \
  docker obsidian onlyoffice-desktopeditors element-desktop localsend_app pass-cli; do
  command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }
done
[[ $(node --version) == v26.* ]]
[[ $(javac -version) == "javac 27"* ]]
[[ $("$JAVA_HOME/bin/java" --version) == "$(java --version)" ]]
[[ $("$JAVA17_HOME/bin/javac" -version) == "javac 17"* ]]
[[ $(dotnet --version) == 10.* ]]
go version
python3 --version
tsc --version
pnpm --version
pass-cli --version
echo "ok    development commands and default runtimes"

systemctl --user is-active --quiet docker.service
[[ $DOCKER_HOST == "unix://$XDG_RUNTIME_DIR/docker.sock" ]]
docker info --format '{{json .SecurityOptions}}' | jq -e 'any(.[]; contains("rootless"))' >/dev/null
docker compose version
docker compose -p skein-test -f - config --quiet <<'YAML'
services:
  example:
    image: hello-world
YAML
echo "ok    rootless Docker and Compose"
