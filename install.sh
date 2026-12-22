#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mode=install
if [[ ${1:-} == update ]]; then mode=update; shift; fi
if (( $# )) && [[ $mode != update || $# != 1 || $1 != --git ]]; then
  echo "bash install.sh | bash update.sh [--git]" >&2
  exit 2
fi
. /etc/os-release
if [[ $ID != ubuntu ]] || ! dpkg --compare-versions "$VERSION_ID" ge 22.04; then
  echo "Требуется Ubuntu 22.04 или новее." >&2
  exit 1
fi
admin=()
if (( EUID != 0 )); then admin=(sudo); fi
if ! command -v docker >/dev/null; then
  if [[ $mode == update ]]; then echo "Docker не найден"; exit 1; fi
  read -r -p "Установить Docker Engine и Compose из репозитория Docker? [y/N] " answer
  case "$answer" in y|Y|да|Да) ;; *) exit 1 ;; esac
  "${admin[@]}" apt-get update
  "${admin[@]}" apt-get install -y ca-certificates curl libstdc++6
  "${admin[@]}" install -m 0755 -d /etc/apt/keyrings
  "${admin[@]}" curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  "${admin[@]}" chmod a+r /etc/apt/keyrings/docker.asc
  "${admin[@]}" tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
  "${admin[@]}" apt-get update
  "${admin[@]}" apt-get install -y --no-remove docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  "${admin[@]}" systemctl enable --now docker
fi
work=$(mktemp -d)
trap 'rm -f -- "$work/docker" "$work/node"; rmdir -- "$work"' EXIT
# Keep project files and Git under the current user.
if (( EUID != 0 )) && ! docker info >/dev/null 2>&1; then
  sudo -v
  printf '%s\n' '#!/bin/sh' 'exec sudo docker "$@"' > "$work/docker"
  chmod 700 "$work/docker"
  export PATH="$work:$PATH"
fi
docker info >/dev/null
if ! docker compose version; then
  echo "Установите плагин Compose v2 для существующего Docker." >&2
  exit 1
fi
runtime=node
if ! node --input-type=module -e 'process.exit(typeof import.meta.main === "boolean" && parseInt(process.versions.node)>=24 ? 0 : 1)' 2>/dev/null; then
  echo "Получаю временный Node.js 24 из образа Docker…"
  runtime="$work/node"
  docker run --rm --network none node:24-bookworm-slim cat /usr/local/bin/node > "$runtime"
  chmod 700 "$runtime"
fi
"$runtime" manage.mjs "$mode" "$@"
