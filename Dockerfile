FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
ARG USER_NAME=builder
ARG USER_UID=1000
ARG USER_GID=984
ARG RUNNER_VERSION=2.339.1

ENV LANG=ko_KR.UTF-8 \
    LC_COLLATE=C \
    SHELL=/bin/zsh \
    EDITOR=nvim \
    VISUAL=nvim \
    HOME=/home/${USER_NAME} \
    CCACHE_DIR=/home/${USER_NAME}/.ccache

# Install Buildroot / Yocto host dependencies (Ubuntu 24.04 is validated by Poky)
# plus image tools, QEMU, and developer utilities matching the host PC.
RUN apt-get update && apt-get install -y --no-install-recommends \
    # Core, locale, timezone
    ca-certificates \
    curl \
    gnupg \
    locales \
    sudo \
    tzdata \
    # Yocto required host packages
    build-essential \
    cmake \
    chrpath \
    cpio \
    debianutils \
    diffstat \
    file \
    gawk \
    gcc \
    git \
    hostname \
    iputils-ping \
    libacl1 \
    liblz4-tool \
    lz4 \
    python3 \
    python3-git \
    python3-jinja2 \
    python3-pexpect \
    python3-pip \
    python3-pyelftools \
    python3-setuptools \
    python3-subunit \
    python3-wheel \
    python3-yaml \
    rpcsvc-proto \
    ruby \
    socat \
    texinfo \
    unzip \
    wget \
    xz-utils \
    zstd \
    # Buildroot additional host packages (menuconfig, kernel, image creation)
    bash \
    bc \
    binutils \
    bison \
    bzip2 \
    diffutils \
    findutils \
    flex \
    g++ \
    gperf \
    grep \
    gzip \
    libncurses-dev \
    libssl-dev \
    libtirpc-dev \
    make \
    patch \
    perl \
    pkg-config \
    rsync \
    sed \
    tar \
    which \
    zip \
    dosfstools \
    e2fsprogs \
    gdisk \
    mtools \
    parted \
    squashfs-tools \
    util-linux \
    # QEMU & emulation
    qemu-system-arm \
    qemu-system-misc \
    qemu-system-x86 \
    qemu-user-static \
    qemu-utils \
    # System logging (syslog(3) / logger inside the container, no systemd)
    procps \
    rsyslog \
    # Developer utilities matching the host PC
    ccache \
    fd-find \
    fzf \
    gdb \
    jq \
    less \
    nano \
    openssh-client \
    ripgrep \
    strace \
    tmux \
    tree-sitter-cli \
    universal-ctags \
    zoxide \
    zsh \
    zsh-autosuggestions \
    zsh-syntax-highlighting \
    && rm -rf /var/lib/apt/lists/*

# GitHub CLI (official apt repository)
RUN mkdir -p -m 755 /etc/apt/keyrings \
 && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    > /etc/apt/sources.list.d/github-cli.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends gh \
 && rm -rf /var/lib/apt/lists/*

# Docker CLI (uses the host Docker daemon through the mounted docker.sock)
RUN install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    -o /etc/apt/keyrings/docker.asc \
 && chmod a+r /etc/apt/keyrings/docker.asc \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    > /etc/apt/sources.list.d/docker.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
    docker-ce-cli docker-buildx-plugin docker-compose-plugin \
 && rm -rf /var/lib/apt/lists/*

# GitHub Actions self-hosted runner
RUN curl -fsSL "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz" \
    -o /tmp/actions-runner.tar.gz \
 && mkdir -p /opt/actions-runner \
 && tar -C /opt/actions-runner -xzf /tmp/actions-runner.tar.gz \
 && rm -f /tmp/actions-runner.tar.gz \
 && /opt/actions-runner/bin/installdependencies.sh \
 && rm -rf /var/lib/apt/lists/*

# Locale (en_US required by Yocto, ko_KR matching the host) and timezone
RUN sed -ri 's/^# *en_US\.UTF-8 UTF-8/en_US.UTF-8 UTF-8/; s/^# *ko_KR\.UTF-8 UTF-8/ko_KR.UTF-8 UTF-8/' /etc/locale.gen \
 && locale-gen \
 && ln -sf /usr/share/zoneinfo/Asia/Seoul /etc/localtime \
 && ln -sf /usr/bin/fdfind /usr/local/bin/fd

# Latest stable Neovim (host has v0.13)
RUN curl -fsSL https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz \
    -o /tmp/nvim-linux-x86_64.tar.gz \
 && tar -C /opt -xzf /tmp/nvim-linux-x86_64.tar.gz \
 && ln -sf /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim \
 && rm -f /tmp/nvim-linux-x86_64.tar.gz

# Starship prompt (not packaged in Ubuntu 24.04)
RUN curl -fsSL https://github.com/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-musl.tar.gz \
    -o /tmp/starship.tar.gz \
 && tar -C /usr/local/bin -xzf /tmp/starship.tar.gz starship \
 && chmod +x /usr/local/bin/starship \
 && rm -f /tmp/starship.tar.gz

# Google repo tool (useful for Yocto/BSP manifests)
RUN curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
    -o /usr/local/bin/repo \
 && chmod a+x /usr/local/bin/repo

# oh-my-zsh + host-like zsh / Neovim / tmux config for the created user
RUN git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git /etc/skel/.oh-my-zsh
COPY zshrc /etc/skel/.zshrc
# Default Neovim config: practical options + OSC 52 clipboard (`"+y` works outside)
COPY nvim/init.lua /etc/skel/.config/nvim/init.lua
COPY tmux.conf /etc/skel/.tmux.conf

# Containers cannot read /proc/kmsg; disable imklog to avoid startup warnings.
RUN sed -i '/imklog/d' /etc/rsyslog.conf

# Start rsyslogd (local /dev/log socket) before handing off to the command.
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh

# Create non-root user matching host user name / UID / GID
RUN if id -u ubuntu >/dev/null 2>&1 \
       && { [ "$(id -u ubuntu)" = "${USER_UID}" ] || [ "${USER_NAME}" = "ubuntu" ]; }; then \
        userdel -r ubuntu 2>/dev/null || true; \
    fi \
 && if getent group ubuntu >/dev/null 2>&1; then \
        groupdel ubuntu 2>/dev/null || true; \
    fi \
 && if ! getent group "${USER_GID}" >/dev/null; then \
        groupadd -g "${USER_GID}" "${USER_NAME}"; \
    fi \
 && GROUP_NAME=$(getent group "${USER_GID}" | cut -d: -f1) \
 && useradd -m -s /bin/zsh -u "${USER_UID}" -g "${GROUP_NAME}" -G sudo,adm "${USER_NAME}" \
 && echo "${USER_NAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/10-${USER_NAME}" \
 && chmod 440 "/etc/sudoers.d/10-${USER_NAME}" \
 && mkdir -p "/home/${USER_NAME}/workspace" "/home/${USER_NAME}/.ccache" \
    "/home/${USER_NAME}/.local/state" "/home/${USER_NAME}/.local/share" \
    "/home/${USER_NAME}/.cache" "/home/${USER_NAME}/.config/gh" \
 && chown -R "${USER_UID}:${USER_GID}" "/home/${USER_NAME}" "/opt/actions-runner"

USER ${USER_NAME}
WORKDIR /home/${USER_NAME}/workspace

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/bin/zsh"]
