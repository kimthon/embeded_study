# Buildroot & Yocto Linux Build Environment

Yocto가 공식 검증하는 **Ubuntu 24.04 LTS** 기반의 Buildroot / Yocto 빌드 및 QEMU 테스트용 Docker 환경입니다.
호스트 PC와 유사한 사용자 계정, 로케일, 셸, 개발 도구 구성을 유지합니다.

## 포함된 주요 도구
- **OS Base**: Ubuntu 24.04 LTS (`embeded-study-builder:ubuntu24.04`, Yocto scarthgap `SANITY_TESTED_DISTROS` 검증 대상)
- **로케일/시간대**: `en_US.UTF-8`, `ko_KR.UTF-8` 생성, `LANG=ko_KR.UTF-8`, `LC_COLLATE=C`, `Asia/Seoul`
- **Yocto / Buildroot 필수 패키지**: `build-essential`, `cmake`, `gcc`, `g++`, `make`, `git`, `gawk`, `chrpath`, `diffstat`, `texinfo`, `cpio`, `socat`, `rpcsvc-proto`, `ruby`, `hostname`, `zstd`, `lz4`, `bc`, `bison`, `flex`, `gperf`, `libncurses-dev`, `libssl-dev`, `python3`(+`git`, `jinja2`, `pexpect`, `subunit`, `pip`) 등
- **이미지 생성/가상화**: `qemu-system-x86`, `qemu-system-arm`, `qemu-system-misc`, `qemu-user-static`, `qemu-utils`, `dosfstools`, `e2fsprogs`, `mtools`, `parted`, `gdisk`, `squashfs-tools` (호스트에 `/dev/kvm`이 있으면 자동 패스스루, 없으면 TCG 에뮬레이션으로 동작)
- **에디터 & 유틸리티**: `zsh` + `oh-my-zsh`, 최신 `nvim`, `tmux`, `starship`, `zoxide`, `fzf`, `fd`, `ripgrep`, `ccache`, `gdb`, `strace`, `ctags`, `jq`, `tree-sitter`, `repo`, `openssh-client`, `gh`(GitHub CLI), `docker` CLI + compose/buildx, GitHub Actions self-hosted runner(`/opt/actions-runner`), `rsyslog`(컨테이너 내부 `/dev/log` 제공) 등
- **사용자 계정**: 호스트와 동일한 사용자 이름 / UID / GID 로 생성되며 `sudo`(NOPASSWD) 사용 가능
- **GitHub 연동**: 호스트의 `~/.ssh`(비밀키, read-only)와 `~/.gitconfig`를 컨테이너에 마운트하고, `https://github.com/` URL을 자동으로 SSH(`git@github.com:`)로 연결합니다.
- **상태 영속화**: zsh 히스토리, Neovim shada/undo/플러그인, `~/.cache`, `gh` 인증 정보를 named volume에 보존해 컨테이너를 재생성해도 유지됩니다.
- **Neovim**: 실용적인 기본 옵션(`number`, `relativenumber`, `termguicolors`, `mouse`, `smartcase`, `undofile` 등), Tab 키를 공백 4칸으로 들여쓰기하는 설정(`expandtab`, `tabstop=4`, `shiftwidth=4`, `softtabstop=4`, Makefile은 실제 탭 유지), OSC 52 클립보드 설정이 포함되며, 컨테이너 안에서 `"+y`로 복사한 내용을 호스트 터미널에서 바로 붙여넣을 수 있습니다.
- **tmux 기본 설정**: 컨테이너에 `set-clipboard on`, 마우스, truecolor, 호스트와 유사한 prefix(`Ctrl-a`) 및 vim 스타일 패널 이동이 설정된 `.tmux.conf`가 포함됩니다.

## 사용 방법

### 1. 컨테이너 빌드 및 접속
```bash
./enter.sh
```
호스트의 사용자 이름, UID/GID, KVM/Docker 소켓 GID를 `.env`에 자동 반영한 뒤, 이미지가 없으면 빌드하고 컨테이너 내부 `~/workspace` zsh 셸로 진입합니다.
`/dev/kvm`과 Docker 소켓이 실제로 존재하는 경우에만 해당 compose 조각(`docker-compose.kvm.yml`, `docker-compose.docker-sock.yml`)을 자동으로 포함하므로 Linux와 WSL2에서 동일하게 사용할 수 있습니다.

이미지를 다시 빌드하려면:
```bash
./enter.sh --rebuild
```

컨테이너 안에서 명령만 실행하고 바로 나오려면:
```bash
./enter.sh -- git -C aeld-assignment-1 status
./enter.sh -- make -C buildroot O=../br-output -j"$(nproc)"
./enter.sh --rebuild -- bash -c 'echo rebuilt; nvim --version | head -1'
```
(`--`는 생략해도 됩니다. 예: `./enter.sh make -j4`)

### 2. 수동 제어 (Docker Compose)
```bash
# 이미지 빌드
docker compose build

# 백그라운드 실행 및 접속
docker compose up -d
docker compose exec builder zsh

# 컨테이너 중지
docker compose down
```

> `enter.sh`가 `.env`의 `COMPOSE_FILE`을 자동 갱신하므로 수동 `docker compose` 명령도 동일한 설정을 사용합니다.

### 3. Buildroot 빠른 시작 예시 (컨테이너 내부)
호스트의 `./buildroot` 디렉터리가 컨테이너의 `~/workspace/buildroot`에 그대로 마운트됩니다.
```bash
cd ~/workspace/buildroot
make O=../br-output qemu_x86_64_defconfig
make O=../br-output menuconfig
make O=../br-output -j$(nproc)
```
편의 함수 `br`를 사용하면 짧게 실행할 수 있습니다 (출력 디렉터리 기본값: `~/workspace/br-output`, `BR_OUT` 환경변수로 변경 가능):
```bash
br qemu_x86_64_defconfig
br menuconfig
br -j$(nproc)
```

### 4. Yocto (Poky) 빠른 시작 예시 (컨테이너 내부)
호스트의 `./yocto/poky`가 `~/workspace/yocto/poky`에 마운트됩니다.
```bash
cd ~/workspace/yocto/poky
source oe-init-build-env
bitbake core-image-minimal
runqemu qemux86-64 nographic
```
편의 함수 `yocto-env`는 기본 빌드 디렉터리(`~/workspace/yocto/build`)로 Poky 빌드 환경을 초기화합니다. 다른 경로를 쓰려면 `yocto-env ~/workspace/yocto/build-arm`처럼 인자를 넘기면 됩니다.
```bash
yocto-env
bitbake core-image-minimal
```

### 5. GitHub 인증 (SSH 키)
컨테이너는 호스트의 `~/.ssh`와 `~/.gitconfig`를 읽기 전용으로 마운트합니다.
- 호스트의 SSH 공개키(`~/.ssh/id_*.pub`)가 GitHub 계정에 등록되어 있어야 합니다.
- 컨테이너 안에서 `git clone` / `git pull` / `git push` 시 `https://github.com/...` 주소가 자동으로 `git@github.com:...`로 변환되어 SSH 키로 인증합니다.
- 비밀키는 이미지에 복사되지 않고 컨테이너 실행 시에만 마운트됩니다.
- 키를 추가/변경했거나 `Dockerfile`/`docker-compose.yml`을 수정했다면 `./enter.sh --rebuild`로 컨테이너를 재생성하세요.

### 6. 클립보드 (Neovim `"+y`)
컨테이너 안 Neovim에서 `"+y`(또는 `"*y`)로 복사하면 OSC 52 시퀀스로 호스트 터미널 클립보드에 기록되어, 터미널 밖에서도 붙여넣을 수 있습니다.
- OSC 52를 지원하는 터미널이 필요합니다 (대부분의 최신 터미널 지원).
- 호스트에서 `tmux`를 사용 중이라면 `~/.tmux.conf`에 `set -g set-clipboard on`이 설정되어 있어야 합니다.
- 터미널 자체 붙여넣기(`Ctrl+Shift+V` / `Cmd+V`)로 호스트 클립보드 내용을 Neovim에 붙여넣을 수도 있습니다.

### 7. 호스트 설정 공유 (선택)
호스트의 Neovim / Starship 설정을 그대로 쓰려면 `docker-compose.yml`의 주석 처리된 `volumes` 항목을 해제하세요.
단, 호스트 Neovim 설정을 마운트하면 컨테이너 기본 `nvim/init.lua`(옵션 + OSC 52 클립보드)가 가려지므로, 호스트 설정에도 동일한 클립보드 설정을 추가해야 합니다.

### 8. 편의 기능 요약 (컨테이너 내부)
- **zsh**: `ll`, `la`, `..`, `...`, `nv`, `reload`, `ws`(`~/workspace`), `aesd`, `br`, `yocto-env` 제공, 히스토리는 `~/.local/state/zsh/history`에 영속화
- **GitHub CLI**: `gh auth login`으로 로그인하면 인증 정보가 `gh-config` 볼륨에 저장되어 재빌드 후에도 유지됩니다.
- **Neovim**: `number`/`relativenumber`, `termguicolors`, `mouse`, `smartcase`, `signcolumn`, `undofile`(영속화), Tab → 공백 4칸(`expandtab`, Makefile은 탭 유지), `"+y` OSC 52 클립보드
- **tmux**: 컨테이너 기본 `~/.tmux.conf`에 `set-clipboard on`, 마우스, truecolor, `Ctrl-a` prefix, vim 스타일 pane 이동 포함
- **영속 볼륨**: `local-data`(`~/.local`), `xdg-cache`(`~/.cache`), `gh-config`(`~/.config/gh`), `runner-data`(`/opt/actions-runner`), `ccache-data`(`~/.ccache`)
- **참고**: 호스트에서 tmux를 사용 중이라면 호스트 `~/.tmux.conf`에도 `set -g set-clipboard on`을 추가해야 OSC 52가 호스트 터미널까지 전달됩니다.

### 8-1. 컨테이너 내부 syslog (rsyslog)
컨테이너에는 systemd/journald가 없으므로 `docker-entrypoint.sh`가 시작 시 `rsyslogd`를 실행해 `/dev/log` 소켓을 만듭니다. 따라서 컨테이너 안에서 실행한 프로그램의 `syslog()` 호출이나 `logger` 명령이 그대로 기록됩니다.

```bash
# 컨테이너 내부에서 확인
logger -t myapp "hello syslog"
tail -n 5 /var/log/syslog
```

- 로그 파일: `/var/log/syslog` (기본 `/etc/rsyslog.d/50-default.conf` 규칙에 따라 `auth.log`, `kern.log` 등에도 기록). 컨테이너 사용자는 `adm` 그룹에 속해 별도 sudo 없이 읽을 수 있습니다.
- `Dockerfile`/설정을 변경했거나 기존 컨테이너에 rsyslog가 없다면 `./enter.sh --rebuild`로 재생성하세요.
- `/var/log`는 컨테이너 레이어에 저장되므로 컨테이너를 삭제하면 로그도 사라집니다.

### 9. GitHub Actions self-hosted runner
컨테이너에 `actions/runner` v2.339.1이 `/opt/actions-runner`에 설치되어 있고, 호스트 Docker 소켓(`/var/run/docker.sock`)이 감지되면 자동으로 마운트되어 `container:` 기반 워크플로우도 실행할 수 있습니다.
- 호스트 Docker 소켓 접근을 위해 `enter.sh`가 소켓 소유 그룹 GID(없으면 `docker` 그룹)를 `.env`에 자동 반영합니다.
- 워크플로우 작업 디렉터리는 호스트와 컨테이너에서 동일한 절대 경로(`${HOME}/.gh-runner-work`)로 공유되므로 `actions/checkout`의 workspace 바인드 마운트가 정상 동작합니다.
- runner 등록 정보와 파일은 `runner-data` 볼륨에 저장되어 컨테이너를 재생성해도 유지됩니다.

```bash
# 최초 1회 GitHub CLI 로그인
gh auth login

# 기본 저장소(kimthon/aeld-assignment-1)에 runner 등록 (다른 저장소는 인자로 지정)
actions-runner-setup
# 또는: actions-runner-setup owner/repo
# 토큰을 직접 넘길 수도 있음: actions-runner-setup owner/repo <registration-token>

# runner 실행 (tmux 세션 안에서 실행하는 것을 권장)
actions-runner-run
# 예: tmux new -s gh-runner \; send-keys 'actions-runner-run' Enter
```

> 참고: 호스트 Docker 소켓을 마운트하므로 컨테이너 내부에서 호스트 Docker를 제어할 수 있는 권한이 생깁니다.

### 10. WSL2에서 사용하기
WSL2는 리눅스 커널 VM이므로 이 환경을 그대로 사용할 수 있습니다. `enter.sh`가 환경을 감지해 `/dev/kvm`이나 Docker 소켓이 없으면 해당 설정을 건너뜁니다.

1. **Docker 설치**: WSL2 배포판 안에 Docker Engine을 직접 설치하는 방식을 권장합니다 (Docker Desktop의 WSL integration도 동작하지만, runner의 `container:` job은 WSL2 내부 `dockerd`가 경로/권한 면에서 더 예측 가능합니다).
   ```bash
   # 예: Ubuntu WSL2 배포판에서 Docker Engine 설치 후
   sudo service docker start   # 또는 /etc/wsl.conf 에서 systemd=true 설정
   ```
2. **저장소 위치**: 빌드 성능과 권한 문제를 피하려면 `/mnt/c/...`가 아닌 WSL2 홈(예: `~/workspace/...`)에 저장소를 두세요. `~/.ssh` 키도 WSL2 홈에 두고 `chmod 600 ~/.ssh/id_*`을 확인하세요.
3. **KVM**: WSL2 기본 환경에는 `/dev/kvm`이 없는 경우가 많으며, 이때는 자동으로 KVM 없이(TCG 에뮬레이션) 실행됩니다. x86 KVM 가속이 필요하면 Windows 11 + 최신 WSL2에서 `%UserProfile%\.wslconfig`에 아래를 추가한 뒤 WSL을 재시작하세요.
   ```ini
   [wsl2]
   nestedVirtualization=true
   ```
4. **실행**: 저장소 디렉터리에서 평소처럼 `./enter.sh`를 실행하면 됩니다. WSL2에서도 `${HOME}/.gh-runner-work`가 동일한 절대 경로로 마운트되어 Actions runner가 정상 동작합니다.
5. **클립보드**: OSC 52를 지원하는 Windows Terminal 또는 VS Code 터미널에서 사용하면 Neovim `"+y`가 Windows 클립보드로 전달됩니다.

### 11. Git 저장소 및 다른 환경에서 이어하기
이 디렉터리는 Docker/에디터 설정, 스크립트, 문서가 Git으로 관리됩니다. 용량이 크거나 별도 저장소로 관리되는 항목은 `.gitignore`로 제외되어 있습니다.

- **추적 대상**: `Dockerfile`, `docker-entrypoint.sh`, `docker-compose*.yml`, `enter.sh`, `README.md`, `nvim/`, `tmux.conf`, `zshrc`, `.gitignore`, `.dockerignore`, `.gitmodules`
- **서브모듈**: `aeld-assignment/`(과제 저장소), `gnu-toolchains-for-arm/`(Arm GNU Toolchain 문서 저장소)
- **제외 대상**: `.env`(호스트별 자동 생성), `actions-runner/`(러너 자격 증명 포함), `buildroot/`, `yocto/`, 빌드 출력/이미지/로그

다른 PC에서 이어서 공부하려면:
```bash
# 1. 이 환경 설정 저장소 클론
git clone git@github.com:kimthon/embeded_study.git embedded_study
cd embedded_study

# 2. 서브모듈(과제 저장소 등) 및 제외된 소스 저장소 준비
git submodule update --init --recursive
git clone --depth=1 https://gitlab.com/buildroot.org/buildroot.git buildroot
git clone --depth=1 -b scarthgap https://git.yoctoproject.org/poky yocto/poky

# 3. 실행 (호스트에 맞는 .env 자동 생성)
./enter.sh
```
> `.env`는 `./enter.sh`가 현재 사용자 이름/UID/GID에 맞춰 새로 생성하므로 커밋하지 않습니다. `actions-runner` 등록도 새 환경에서 `actions-runner-setup`으로 다시 수행하세요.
