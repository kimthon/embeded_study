#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./enter.sh [--rebuild] [--] [command ...]

  (no command)       Enter the container's zsh shell
  --rebuild          Rebuild the image and recreate the container first
  -- <command...>    Run a command inside the container and exit
                     (also works without "--", e.g. ./enter.sh make -j4)

Examples:
  ./enter.sh
  ./enter.sh --rebuild
  ./enter.sh -- git -C aeld-assignment-1 status
  ./enter.sh -- make -C buildroot O=../br-output -j"$(nproc)"
EOF
}

if ! command -v docker >/dev/null 2>&1; then
    echo "[!] docker 명령을 찾을 수 없습니다. 호스트 PC(또는 WSL2 배포판)에 Docker를 설치해주세요." >&2
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "[!] 'docker compose' 플러그인을 찾을 수 없습니다. Docker Compose를 설치해주세요." >&2
    echo "    Arch: sudo pacman -S docker-compose / Ubuntu: sudo apt install docker-compose-plugin" >&2
    exit 1
fi

REBUILD=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --rebuild) REBUILD=1; shift ;;
        --) shift; break ;;
        -h|--help) usage; exit 0 ;;
        *) break ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONTAINER_NAME="embeded-study-builder"
IMAGE="embeded-study-builder:ubuntu24.04"

# Mirror the current host user UID/GID and device/socket GIDs
HOST_USER=$(id -un)
HOST_UID=$(id -u)
HOST_GID=$(id -g)

# Expose an Arm GNU toolchain placed inside the workspace (mounted at
# /home/${HOST_USER}/workspace) by appending its bin directories to PATH.
# Supports both <root>/bin and extracted archives such as
# <root>/arm-gnu-toolchain-*/bin.
ARM_TOOLCHAIN_DIR="${SCRIPT_DIR}/gnu-toolchains-for-arm"
ARM_TOOLCHAIN_PATH=""
if [ -d "$ARM_TOOLCHAIN_DIR" ]; then
    while IFS= read -r bin_dir; do
        [ -n "$bin_dir" ] || continue
        rel_bin="${bin_dir#"$SCRIPT_DIR"/}"
        ARM_TOOLCHAIN_PATH="${ARM_TOOLCHAIN_PATH}:/home/${HOST_USER}/workspace/${rel_bin}"
    done < <(find "$ARM_TOOLCHAIN_DIR" -maxdepth 2 -type d -name bin 2>/dev/null \
        | while IFS= read -r d; do
            { compgen -G "${d}/arm-*-gcc" >/dev/null 2>&1 || compgen -G "${d}/aarch64-*-gcc" >/dev/null 2>&1; } && printf '%s\n' "$d"
        done | sort)
    if [ -z "$ARM_TOOLCHAIN_PATH" ]; then
        echo "[!] ${ARM_TOOLCHAIN_DIR} 에서 arm-*-gcc 또는 aarch64-*-gcc 실행 파일을 찾지 못했습니다. 툴체인 바이너리 압축을 풀어주세요." >&2
    fi
fi

if [ -c /dev/kvm ]; then
    HOST_KVM_GID=$(stat -Lc '%g' /dev/kvm 2>/dev/null || true)
fi
if [ -z "${HOST_KVM_GID:-}" ]; then
    HOST_KVM_GID=$(getent group kvm 2>/dev/null | cut -d: -f3 || true)
fi
HOST_KVM_GID="${HOST_KVM_GID:-992}"

# Docker socket (DOCKER_HOST=unix://... is respected; Docker Desktop/WSL2 uses /var/run/docker.sock)
DOCKER_SOCK_PATH="/var/run/docker.sock"
if [ -n "${DOCKER_HOST:-}" ]; then
    case "$DOCKER_HOST" in
        unix://*) DOCKER_SOCK_PATH="${DOCKER_HOST#unix://}" ;;
    esac
fi
if [ -S "$DOCKER_SOCK_PATH" ]; then
    HOST_DOCKER_GID=$(stat -Lc '%g' "$DOCKER_SOCK_PATH" 2>/dev/null || true)
fi
if [ -z "${HOST_DOCKER_GID:-}" ]; then
    HOST_DOCKER_GID=$(getent group docker 2>/dev/null | cut -d: -f3 || true)
fi
HOST_DOCKER_GID="${HOST_DOCKER_GID:-961}"

# Include optional compose fragments only for features available on this host.
# This keeps the same setup working on Linux and WSL2 (where /dev/kvm may be absent).
COMPOSE_FILES="docker-compose.yml"
if [ -c /dev/kvm ]; then
    COMPOSE_FILES="${COMPOSE_FILES}:docker-compose.kvm.yml"
else
    echo "[i] /dev/kvm 없음: KVM 없이 시작합니다 (WSL2 등, QEMU는 TCG 에뮬레이션 사용)."
fi
if [ -S "$DOCKER_SOCK_PATH" ]; then
    COMPOSE_FILES="${COMPOSE_FILES}:docker-compose.docker-sock.yml"
else
    echo "[!] Docker 소켓(${DOCKER_SOCK_PATH}) 없음: 컨테이너 내부 docker CLI와 Actions runner의 container job은 사용할 수 없습니다." >&2
fi
export COMPOSE_FILE="$COMPOSE_FILES"

# Host path shared with the container at the same absolute path for Actions runner jobs
mkdir -p "${HOME}/.gh-runner-work"
# The container bind-mounts ~/.gitconfig as a file; if it is missing Docker would
# create a root-owned directory there instead, so make sure an empty file exists.
[ -e "${HOME}/.gitconfig" ] || touch "${HOME}/.gitconfig"

cat > .env <<EOF
USER_NAME=${HOST_USER}
USER_UID=${HOST_UID}
USER_GID=${HOST_GID}
KVM_GID=${HOST_KVM_GID}
DOCKER_GID=${HOST_DOCKER_GID}
DOCKER_SOCK_PATH=${DOCKER_SOCK_PATH}
COMPOSE_FILE=${COMPOSE_FILES}
ARM_TOOLCHAIN_PATH=${ARM_TOOLCHAIN_PATH}
EOF

NEED_BUILD=0
if [ "$REBUILD" = "1" ] || ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    NEED_BUILD=1
else
    # An image built outside enter.sh (e.g. plain `docker build`) uses the default
    # builder user; rebuild so the image matches the host user/home paths.
    IMAGE_USER=$(docker image inspect -f '{{.Config.User}}' "$IMAGE" 2>/dev/null || true)
    if [ "$IMAGE_USER" != "$HOST_USER" ]; then
        echo "[!] 이미지 사용자(${IMAGE_USER:-root})가 호스트 사용자(${HOST_USER})와 달라 이미지를 다시 빌드합니다..."
        NEED_BUILD=1
    fi
fi

if [ "$NEED_BUILD" = "1" ]; then
    echo "[*] Building Docker image (${IMAGE})..."
    docker compose build
fi

# Recreate when rebuilding, or when the running container uses an older image
RECREATE=0
if [ "$REBUILD" = "1" ]; then
    RECREATE=1
elif docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    CURRENT_IMAGE=$(docker inspect -f '{{.Config.Image}}' "$CONTAINER_NAME")
    CURRENT_IMAGE_ID=$(docker inspect -f '{{.Image}}' "$CONTAINER_NAME")
    TARGET_IMAGE_ID=$(docker image inspect -f '{{.Id}}' "$IMAGE")
    if [ "$CURRENT_IMAGE" != "$IMAGE" ] || [ "$CURRENT_IMAGE_ID" != "$TARGET_IMAGE_ID" ]; then
        RECREATE=1
    fi
fi

if [ "$RECREATE" = "1" ]; then
    echo "[*] Recreating container with ${IMAGE}..."
    docker compose down
fi

echo "[*] Starting container..."
# docker compose up recreates the container automatically when config changes
docker compose up -d

if [ "$#" -gt 0 ]; then
    echo "[*] Running in ${CONTAINER_NAME}: $*"
    if [ -t 0 ] && [ -t 1 ]; then
        exec docker compose exec builder "$@"
    else
        exec docker compose exec -T builder "$@"
    fi
fi

echo "[*] Entering ${CONTAINER_NAME} container..."
exec docker compose exec builder zsh
