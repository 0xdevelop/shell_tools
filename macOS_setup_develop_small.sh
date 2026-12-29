#!/bin/bash
# 契约
# 做：设置机器名、Finder 显示隐藏文件、装 Homebrew 与 Go / Rust / Node LTS / Python / VS Code，写 shell 环境
# 系统：macOS，Apple Silicon 原生终端（不支持 Intel 与 Rosetta），兼容系统自带 Bash 3.2
# 权限：管理员组的普通用户执行（不要包 sudo）；提权只在脚本内
# 参数：[--cn-mirror] [<机器名>]，省略时交互输入；-h/--help 查看用法；默认官方源，中国大陆镜像需确认
# 改：ComputerName/LocalHostName/HostName、Finder AppleShowAllFiles、/opt/homebrew、/Applications/Visual Studio Code.app、
#     ~/go、~/.cargo、~/.rustup、~/.nvm、~/.venvs/python3.x、~/.bash_profile 与 ~/.zshrc 的标记块
# 完：在新 zsh 中校验通过后自删；帮助/取消/失败保留，已完成的步骤不回滚，可重跑
[[ -n "${BASH_VERSION:-}" && "${BASH_SOURCE[0]}" == "$0" ]] || { echo "[ERROR] 请直接执行脚本，不要 source。" >&2; return 1 2>/dev/null || exit 1; }
set -euo pipefail

SCRIPT_NAME=$(basename -- "${BASH_SOURCE[0]}")
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

case "${1:-}" in
    -h|--help)
        echo "用法：$0 [--cn-mirror] [<机器名>]；初始化 macOS 精简开发环境。"
        echo "机器名限 1-63 位字母、数字、连字符，省略时交互输入。"
        echo "默认使用官方源。--cn-mirror 启用中国大陆镜像；未指定时交互询问，直接回车为否。"
        exit 0
        ;;
esac

MACOS_SETUP_CN_MIRROR=""
MACOS_SETUP_NAME=""
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --cn-mirror)
            [[ -z "${MACOS_SETUP_CN_MIRROR}" ]] || { echo "重复参数：--cn-mirror" >&2; exit 2; }
            MACOS_SETUP_CN_MIRROR=1
            ;;
        -*)
            echo "不支持参数：$1。用法：$0 [--cn-mirror] [<机器名>]" >&2
            exit 2
            ;;
        *)
            [[ -z "${MACOS_SETUP_NAME}" ]] || { echo "不支持多余参数。用法：$0 [--cn-mirror] [<机器名>]" >&2; exit 2; }
            MACOS_SETUP_NAME="$1"
            ;;
    esac
    shift
done

# =========================================================
# 中国大陆镜像：仅在用户确认后启用，默认留空即官方源
# =========================================================
MACOS_SETUP_BREW_GIT_REMOTE=""
MACOS_SETUP_BREW_API_DOMAIN=""
MACOS_SETUP_BREW_BOTTLE_DOMAIN=""
MACOS_SETUP_BREW_INSTALLER_MIRROR=""
MACOS_SETUP_GOPROXY=""
MACOS_SETUP_RUSTUP_DIST_SERVER=""
MACOS_SETUP_RUSTUP_UPDATE_ROOT=""
MACOS_SETUP_NVM_NODE_MIRROR=""
MACOS_SETUP_PIP_INDEX_URL=""
MACOS_SETUP_NPM_REGISTRY=""

MACOS_SETUP_BREW_INSTALLER="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
MACOS_SETUP_BREW_BIN="/opt/homebrew/bin/brew"
MACOS_SETUP_VSCODE_APP="/Applications/Visual Studio Code.app"
MACOS_SETUP_BLOCK_BEGIN="# >>> macOS_setup_develop_small >>>"
MACOS_SETUP_BLOCK_END="# <<< macOS_setup_develop_small <<<"

MACOS_SETUP_PYTHON_SERIES=""
MACOS_SETUP_WORK_DIR=""
MACOS_SETUP_PROFILE_TMP=""

die() { echo "[ERROR] $*" >&2; exit 1; }

macos_setup_cleanup() {
    if [[ -n "${MACOS_SETUP_PROFILE_TMP}" ]]; then
        rm -f -- "${MACOS_SETUP_PROFILE_TMP}"
    fi
    if [[ -n "${MACOS_SETUP_WORK_DIR}" && -d "${MACOS_SETUP_WORK_DIR}" ]]; then
        rm -rf -- "${MACOS_SETUP_WORK_DIR}"
        rmdir "${SCRIPT_DIR}/tmp" 2>/dev/null || true
    fi
}
trap macos_setup_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

macos_setup_download() {
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --retry 2 --connect-timeout 15 --max-time 120 "$1" -o "$2"
}

# 单个 DNS 标签：1-63 位字母、数字、连字符，首尾不能是连字符。
macos_setup_name_valid() {
    [[ "${#1}" -le 63 && "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]
}

# 标记块必须成对且至多一个，否则拒绝改写。
macos_setup_check_profile() {
    local file="$1"
    [[ ! -L "${file}" ]] || die "${file} 是符号链接，不改写。"
    [[ -e "${file}" ]] || return 0
    [[ -f "${file}" && -r "${file}" && -w "${file}" ]] || die "${file} 不是可读写的普通文件。"
    awk -v b="${MACOS_SETUP_BLOCK_BEGIN}" -v e="${MACOS_SETUP_BLOCK_END}" '
        $0 == b { begins++; if (inside) bad = 1; inside = 1 }
        $0 == e { ends++; if (!inside) bad = 1; inside = 0 }
        END { exit (bad || inside || begins != ends || begins > 1) }
    ' "${file}" || die "${file} 中的 macOS_setup_develop_small 标记块不完整或重复，请先手工修正。"
}

macos_setup_check_environment() {
    echo "=== 检查运行环境 ==="
    [[ "$(uname -s)" == Darwin ]] || die "仅支持 macOS。"
    [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" != 1 ]] || die "当前终端运行在 Rosetta 下，请改用原生终端。"
    [[ "$(uname -m)" == arm64 ]] || die "仅支持 Apple Silicon，Homebrew 安装器已不支持 Intel Mac。"
    [[ "${EUID}" -ne 0 ]] || die "请用普通用户直接执行，不要 sudo。"
    [[ " $(id -Gn) " == *" admin "* ]] || die "当前用户 $(id -un) 不在 admin 组。"
    [[ -n "${HOME:-}" && -d "${HOME}" && -w "${HOME}" ]] || die "HOME 不可写。"
    [[ -z "${ZDOTDIR:-}" || "${ZDOTDIR}" == "${HOME}" ]] || die "已设置 ZDOTDIR=${ZDOTDIR}，本脚本只管理 ~/.zshrc。"
    macos_setup_check_profile "${HOME}/.bash_profile"
    macos_setup_check_profile "${HOME}/.zshrc"
}

macos_setup_enable_cn_mirrors() {
    MACOS_SETUP_BREW_GIT_REMOTE="https://mirrors.ustc.edu.cn/brew.git"
    MACOS_SETUP_BREW_API_DOMAIN="https://mirrors.ustc.edu.cn/homebrew-bottles/api"
    MACOS_SETUP_BREW_BOTTLE_DOMAIN="https://mirrors.ustc.edu.cn/homebrew-bottles"
    MACOS_SETUP_BREW_INSTALLER_MIRROR="https://mirrors.ustc.edu.cn/misc/brew-install.sh"
    MACOS_SETUP_GOPROXY="https://goproxy.cn,direct"
    MACOS_SETUP_RUSTUP_DIST_SERVER="https://mirrors.ustc.edu.cn/rust-static"
    MACOS_SETUP_RUSTUP_UPDATE_ROOT="https://mirrors.ustc.edu.cn/rust-static/rustup"
    MACOS_SETUP_NVM_NODE_MIRROR="https://mirrors.ustc.edu.cn/node"
    MACOS_SETUP_PIP_INDEX_URL="https://mirrors.ustc.edu.cn/pypi/simple"
    MACOS_SETUP_NPM_REGISTRY="https://registry.npmmirror.com"
}

macos_setup_ask_cn_mirror() {
    local answer
    if [[ "${MACOS_SETUP_CN_MIRROR}" == 1 ]]; then
        macos_setup_enable_cn_mirrors
        echo "使用中国大陆镜像"
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo "未指定 --cn-mirror，使用官方源"
    else
        echo "中国大陆镜像会改 Homebrew、Go、Rust、Node、pip、npm 的下载地址。"
        read -r -p "是否使用中国大陆镜像加速？[y/N] " answer || answer=""
        case "${answer}" in
            y|Y|yes|YES)
                MACOS_SETUP_CN_MIRROR=1
                macos_setup_enable_cn_mirrors
                echo "使用中国大陆镜像"
                return 0
                ;;
            *)
                echo "使用官方源"
                ;;
        esac
    fi
    # 只撤掉本脚本写过的镜像，保留用户自己设置的其他源。
    [[ "${HOMEBREW_BREW_GIT_REMOTE-}" == "https://mirrors.ustc.edu.cn/brew.git" ]] && unset HOMEBREW_BREW_GIT_REMOTE
    [[ "${HOMEBREW_API_DOMAIN-}" == "https://mirrors.ustc.edu.cn/homebrew-bottles/api" ]] && unset HOMEBREW_API_DOMAIN
    [[ "${HOMEBREW_BOTTLE_DOMAIN-}" == "https://mirrors.ustc.edu.cn/homebrew-bottles" ]] && unset HOMEBREW_BOTTLE_DOMAIN
    [[ "${GOPROXY-}" == "https://goproxy.cn,direct" ]] && unset GOPROXY
    [[ "${RUSTUP_DIST_SERVER-}" == "https://mirrors.ustc.edu.cn/rust-static" ]] && unset RUSTUP_DIST_SERVER
    [[ "${RUSTUP_UPDATE_ROOT-}" == "https://mirrors.ustc.edu.cn/rust-static/rustup" ]] && unset RUSTUP_UPDATE_ROOT
    [[ "${NVM_NODEJS_ORG_MIRROR-}" == "https://mirrors.ustc.edu.cn/node" ]] && unset NVM_NODEJS_ORG_MIRROR
    [[ "${PIP_INDEX_URL-}" == "https://mirrors.ustc.edu.cn/pypi/simple" ]] && unset PIP_INDEX_URL
    [[ "${NPM_CONFIG_REGISTRY-}" == "https://registry.npmmirror.com" ]] && unset NPM_CONFIG_REGISTRY
    return 0
}

macos_setup_read_name() {
    if [[ -n "${MACOS_SETUP_NAME}" ]]; then
        macos_setup_name_valid "${MACOS_SETUP_NAME}" || die "机器名无效：限 1-63 位字母、数字、连字符，首尾不能是连字符。"
        return 0
    fi
    [[ -t 0 ]] || die "非交互运行时请传入机器名：$0 <机器名>"
    echo "当前用户：$(id -un)，当前机器名：$(scutil --get ComputerName 2>/dev/null || hostname)"
    while true; do
        read -r -p "请输入新机器名（直接回车取消）：" MACOS_SETUP_NAME || die "已取消。"
        [[ -n "${MACOS_SETUP_NAME}" ]] || die "已取消。"
        if macos_setup_name_valid "${MACOS_SETUP_NAME}"; then
            return 0
        fi
        echo "机器名无效：限 1-63 位字母、数字、连字符，首尾不能是连字符。"
    done
}

macos_setup_set_name() {
    local key
    echo "=== 设置机器名：${MACOS_SETUP_NAME} ==="
    sudo -v || die "sudo 验证失败。"
    for key in ComputerName LocalHostName HostName; do
        sudo scutil --set "${key}" "${MACOS_SETUP_NAME}" || die "设置 ${key} 失败。"
        [[ "$(scutil --get "${key}")" == "${MACOS_SETUP_NAME}" ]] || die "${key} 校验不一致。"
    done
}

macos_setup_show_hidden_files() {
    echo "=== Finder 显示隐藏文件 ==="
    defaults write com.apple.finder AppleShowAllFiles -bool true
    [[ "$(defaults read com.apple.finder AppleShowAllFiles)" == 1 ]] || die "AppleShowAllFiles 未生效。"
    killall Finder 2>/dev/null || true
}

macos_setup_render_mirrors() {
    if [[ -n "${MACOS_SETUP_BREW_GIT_REMOTE}" ]]; then
        echo "export HOMEBREW_BREW_GIT_REMOTE=\"${MACOS_SETUP_BREW_GIT_REMOTE}\""
    fi
    if [[ -n "${MACOS_SETUP_BREW_API_DOMAIN}" ]]; then
        echo "export HOMEBREW_API_DOMAIN=\"${MACOS_SETUP_BREW_API_DOMAIN}\""
    fi
    if [[ -n "${MACOS_SETUP_BREW_BOTTLE_DOMAIN}" ]]; then
        echo "export HOMEBREW_BOTTLE_DOMAIN=\"${MACOS_SETUP_BREW_BOTTLE_DOMAIN}\""
    fi
    if [[ -n "${MACOS_SETUP_RUSTUP_DIST_SERVER}" ]]; then
        echo "export RUSTUP_DIST_SERVER=\"${MACOS_SETUP_RUSTUP_DIST_SERVER}\""
    fi
    if [[ -n "${MACOS_SETUP_RUSTUP_UPDATE_ROOT}" ]]; then
        echo "export RUSTUP_UPDATE_ROOT=\"${MACOS_SETUP_RUSTUP_UPDATE_ROOT}\""
    fi
    if [[ -n "${MACOS_SETUP_NVM_NODE_MIRROR}" ]]; then
        echo "export NVM_NODEJS_ORG_MIRROR=\"${MACOS_SETUP_NVM_NODE_MIRROR}\""
    fi
    if [[ -n "${MACOS_SETUP_PIP_INDEX_URL}" ]]; then
        echo "export PIP_INDEX_URL=\"${MACOS_SETUP_PIP_INDEX_URL}\""
    fi
    if [[ -n "${MACOS_SETUP_NPM_REGISTRY}" ]]; then
        echo "export NPM_CONFIG_REGISTRY=\"${MACOS_SETUP_NPM_REGISTRY}\""
    fi
}

macos_setup_install_brew() {
    local installer shellenv
    echo "=== 安装 Homebrew ==="
    eval "$(macos_setup_render_mirrors)"
    if [[ -x "${MACOS_SETUP_BREW_BIN}" ]]; then
        echo "Homebrew 已安装"
    else
        installer="${MACOS_SETUP_WORK_DIR}/brew-install.sh"
        if ! macos_setup_download "${MACOS_SETUP_BREW_INSTALLER}" "${installer}"; then
            [[ -n "${MACOS_SETUP_BREW_INSTALLER_MIRROR}" ]] || die "下载 Homebrew 安装脚本失败。"
            echo "官方地址不可用，改用镜像：${MACOS_SETUP_BREW_INSTALLER_MIRROR}"
            macos_setup_download "${MACOS_SETUP_BREW_INSTALLER_MIRROR}" "${installer}" || die "下载 Homebrew 安装脚本失败。"
        fi
        [[ -s "${installer}" ]] || die "Homebrew 安装脚本为空。"
        sudo -v || die "sudo 验证失败。"
        NONINTERACTIVE=1 /bin/bash "${installer}" || die "Homebrew 安装失败。"
        [[ -x "${MACOS_SETUP_BREW_BIN}" ]] || die "安装后未找到 ${MACOS_SETUP_BREW_BIN}。"
    fi
    shellenv=$("${MACOS_SETUP_BREW_BIN}" shellenv bash)
    eval "${shellenv}"
    [[ -n "${HOMEBREW_PREFIX:-}" ]] || die "brew shellenv 未设置 HOMEBREW_PREFIX。"
}

macos_setup_install_packages() {
    local python_formula
    echo "=== 安装开发工具 ==="
    HOMEBREW_NO_ASK=1 brew install --formula go rustup nvm python3 || die "brew 安装开发工具失败。"

    # 固定到 python@3.x，虚拟环境不随 python3 别名漂移。
    python_formula=$(brew --cellar python3)
    MACOS_SETUP_PYTHON_SERIES=${python_formula##*/python@}
    [[ "${MACOS_SETUP_PYTHON_SERIES}" =~ ^[0-9]+\.[0-9]+$ ]] || die "无法识别 Homebrew Python 版本：${python_formula}"

    if [[ -d "${MACOS_SETUP_VSCODE_APP}" ]] && ! brew list --cask visual-studio-code >/dev/null 2>&1; then
        echo "已存在手动安装的 VS Code，保留原样"
    else
        HOMEBREW_NO_ASK=1 brew install --cask visual-studio-code || die "VS Code 安装失败。"
    fi
}

macos_setup_install_toolchains() {
    local venv="${HOME}/.venvs/python${MACOS_SETUP_PYTHON_SERIES}"
    local python_bin="${HOMEBREW_PREFIX}/opt/python@${MACOS_SETUP_PYTHON_SERIES}/bin/python${MACOS_SETUP_PYTHON_SERIES}"

    mkdir -p "${HOME}/go"

    echo "=== 安装 Rust stable ==="
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" \
        "${HOMEBREW_PREFIX}/opt/rustup/bin/rustup" update stable --no-self-update || die "Rust stable 安装失败。"
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" \
        "${HOMEBREW_PREFIX}/opt/rustup/bin/rustup" default stable || die "Rust stable 安装失败。"

    echo "=== 安装 Node 最新 LTS ==="
    mkdir -p "${HOME}/.nvm"
    # nvm 不保证兼容 set -eu，放在独立子 shell 中执行。
    (
        set +eu +o pipefail
        export NVM_DIR="${HOME}/.nvm"
        . "${HOMEBREW_PREFIX}/opt/nvm/nvm.sh" --no-use || exit 1
        nvm install --lts --default || exit 1
    ) || die "Node LTS 安装失败。"

    echo "=== 创建用户独立 Python 环境：${venv} ==="
    if [[ -e "${venv}" || -L "${venv}" ]]; then
        [[ -f "${venv}/pyvenv.cfg" ]] || die "${venv} 已存在且不是虚拟环境。"
        "${venv}/bin/python" -I -c 'import pip' >/dev/null 2>&1 || die "${venv} 已损坏，请移走后重跑。"
        echo "虚拟环境已存在，保留"
    else
        mkdir -p "${HOME}/.venvs"
        if ! "${python_bin}" -I -m venv "${venv}"; then
            rm -rf -- "${venv}"
            die "创建 Python 虚拟环境失败。"
        fi
    fi
}

macos_setup_render_bash_profile() {
    echo "${MACOS_SETUP_BLOCK_BEGIN}"
    cat <<'EOF'
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

export CLICOLOR='Yes'
export LSCOLORS='ExGxFxdaCxDaDahbadacec'

# Homebrew
EOF
    echo "if [ -n \"\${ZSH_VERSION-}\" ]; then"
    echo "    eval \"\$(${MACOS_SETUP_BREW_BIN} shellenv zsh)\""
    echo "else"
    echo "    eval \"\$(${MACOS_SETUP_BREW_BIN} shellenv bash)\""
    echo "fi"
    macos_setup_render_mirrors
    cat <<'EOF'

# Go
export GO111MODULE=on
export GOROOT="$(brew --prefix go)/libexec"
export GOPATH="$HOME/go"
export PATH="$GOPATH/bin:$GOROOT/bin:$PATH"
EOF
    if [[ -n "${MACOS_SETUP_GOPROXY}" ]]; then
        echo "export GOPROXY=\"${MACOS_SETUP_GOPROXY}\""
    fi
    cat <<'EOF'

# Rust
export CARGO_HOME="$HOME/.cargo"
export RUSTUP_HOME="$HOME/.rustup"
export PATH="$(brew --prefix rustup)/bin:$CARGO_HOME/bin:$PATH"

# Python：Homebrew 解释器；虚拟环境按项目自行创建，不自动激活
EOF
    echo "export PATH=\"\$(brew --prefix python@${MACOS_SETUP_PYTHON_SERIES})/libexec/bin:\$PATH\""
    cat <<'EOF'

# NVM / Node
export NVM_DIR="$HOME/.nvm"
[ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ] && . "$HOMEBREW_PREFIX/opt/nvm/nvm.sh"
if [ -s "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm" ]; then
    . "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm"
fi
EOF
    echo "${MACOS_SETUP_BLOCK_END}"
}

# 输出 $1 中标记块以外的内容。
macos_setup_outside_block() {
    [[ -f "$1" ]] || return 0
    awk -v b="${MACOS_SETUP_BLOCK_BEGIN}" -v e="${MACOS_SETUP_BLOCK_END}" '
        $0 == b { inside = 1; next }
        $0 == e { inside = 0; next }
        !inside { print }
    ' "$1"
}

# 块外已有引入或补全初始化时不重复添加。
macos_setup_render_zshrc() {
    local outside
    outside=$(macos_setup_outside_block "${HOME}/.zshrc")
    echo "${MACOS_SETUP_BLOCK_BEGIN}"
    if ! printf '%s\n' "${outside}" | grep -Eq '^[[:space:]]*(source|\.)[[:space:]]+.*\.bash_profile'; then
        echo 'source "$HOME/.bash_profile"'
    fi
    if ! printf '%s\n' "${outside}" | grep -Eq '^[^#]*(compinit|oh-my-zsh\.sh)'; then
        cat <<'EOF'

autoload -Uz compinit
compinit
EOF
    fi
    echo "${MACOS_SETUP_BLOCK_END}"
}

# 替换已有标记块；没有则默认置于文件开头，让块外的用户配置优先生效。
# 内容有变化时先校验合并结果的语法并备份，再原子替换。
macos_setup_write_block() {
    local file="$1" block="$2" backup
    MACOS_SETUP_PROFILE_TMP=$(mktemp "${file}.tmp.XXXXXX")
    if [[ -f "${file}" ]]; then
        cp -p "${file}" "${MACOS_SETUP_PROFILE_TMP}"
        if grep -qxF -- "${MACOS_SETUP_BLOCK_BEGIN}" "${file}"; then
            awk -v b="${MACOS_SETUP_BLOCK_BEGIN}" -v e="${MACOS_SETUP_BLOCK_END}" -v block="${block}" '
                $0 == b { while ((getline line < block) > 0) print line; close(block); inside = 1; next }
                $0 == e { inside = 0; next }
                !inside { print }
            ' "${file}" >"${MACOS_SETUP_PROFILE_TMP}"
        elif [[ "${file}" == "${HOME}/.zshrc" ]] && ! grep -q '^source ' "${block}"; then
            # 原有引入行在块外，补全初始化须排在其后。
            { cat "${file}"; printf '\n'; cat "${block}"; } >"${MACOS_SETUP_PROFILE_TMP}"
        else
            { cat "${block}"; echo; cat "${file}"; } >"${MACOS_SETUP_PROFILE_TMP}"
        fi
        if cmp -s "${file}" "${MACOS_SETUP_PROFILE_TMP}"; then
            rm -f -- "${MACOS_SETUP_PROFILE_TMP}"
            MACOS_SETUP_PROFILE_TMP=""
            echo "${file} 无需更新"
            return 0
        fi
        /bin/zsh -n "${MACOS_SETUP_PROFILE_TMP}" || die "合并后的 ${file} 有语法错误，未写入。"
        backup="${file}.bak-$(date +%Y%m%d-%H%M%S)"
        [[ ! -e "${backup}" ]] || die "备份已存在：${backup}"
        cp -p "${file}" "${backup}"
        cmp -s "${file}" "${backup}" || die "备份校验失败：${backup}"
        echo "已备份到 ${backup}"
    else
        cat "${block}" >"${MACOS_SETUP_PROFILE_TMP}"
        chmod 644 "${MACOS_SETUP_PROFILE_TMP}"
    fi
    mv -f -- "${MACOS_SETUP_PROFILE_TMP}" "${file}"
    MACOS_SETUP_PROFILE_TMP=""
    echo "已更新 ${file}"
}

macos_setup_write_cargo_mirror() {
    local file="${HOME}/.cargo/config.toml" block outside backup
    mkdir -p "${HOME}/.cargo"
    [[ ! -L "${file}" ]] || die "${file} 是符号链接，不改写。"
    macos_setup_check_profile "${file}"
    block="${MACOS_SETUP_WORK_DIR}/cargo-mirror"
    if [[ "${MACOS_SETUP_CN_MIRROR}" == 1 ]]; then
        outside=$(macos_setup_outside_block "${file}")
        if printf '%s\n' "${outside}" | grep -Eq '^[[:space:]]*(\[source\.crates-io\]|replace-with[[:space:]]*=)'; then
            echo "${file} 已有 crates 源配置，未改写"
            return 0
        fi
        cat >"${block}" <<EOF
${MACOS_SETUP_BLOCK_BEGIN}
[source.crates-io]
replace-with = "ustc"

[source.ustc]
registry = "sparse+https://mirrors.ustc.edu.cn/crates.io-index/"

[registries.ustc]
index = "sparse+https://mirrors.ustc.edu.cn/crates.io-index/"
${MACOS_SETUP_BLOCK_END}
EOF
    else
        : >"${block}"
    fi
    MACOS_SETUP_PROFILE_TMP=$(mktemp "${file}.tmp.XXXXXX")
    if [[ -f "${file}" ]]; then
        if grep -qxF -- "${MACOS_SETUP_BLOCK_BEGIN}" "${file}"; then
            awk -v b="${MACOS_SETUP_BLOCK_BEGIN}" -v e="${MACOS_SETUP_BLOCK_END}" -v block="${block}" '
                $0 == b { while ((getline line < block) > 0) print line; close(block); inside = 1; next }
                $0 == e { inside = 0; next }
                !inside { print }
            ' "${file}" >"${MACOS_SETUP_PROFILE_TMP}"
        elif [[ -s "${block}" ]]; then
            { cat "${block}"; echo; cat "${file}"; } >"${MACOS_SETUP_PROFILE_TMP}"
        else
            cp -p "${file}" "${MACOS_SETUP_PROFILE_TMP}"
        fi
        if cmp -s "${file}" "${MACOS_SETUP_PROFILE_TMP}"; then
            rm -f -- "${MACOS_SETUP_PROFILE_TMP}"
            MACOS_SETUP_PROFILE_TMP=""
            return 0
        fi
        backup="${file}.bak-$(date +%Y%m%d-%H%M%S)"
        [[ ! -e "${backup}" ]] || die "备份已存在：${backup}"
        cp -p "${file}" "${backup}"
        cmp -s "${file}" "${backup}" || die "备份校验失败：${backup}"
        echo "已备份到 ${backup}"
    elif [[ -s "${block}" ]]; then
        cat "${block}" >"${MACOS_SETUP_PROFILE_TMP}"
        chmod 644 "${MACOS_SETUP_PROFILE_TMP}"
    else
        rm -f -- "${MACOS_SETUP_PROFILE_TMP}"
        MACOS_SETUP_PROFILE_TMP=""
        return 0
    fi
    if [[ ! -s "${MACOS_SETUP_PROFILE_TMP}" ]]; then
        rm -f -- "${file}" "${MACOS_SETUP_PROFILE_TMP}"
        MACOS_SETUP_PROFILE_TMP=""
        echo "已移除 ${file}"
        return 0
    fi
    mv -f -- "${MACOS_SETUP_PROFILE_TMP}" "${file}"
    MACOS_SETUP_PROFILE_TMP=""
    echo "已更新 ${file}"
}

macos_setup_write_profiles() {
    echo "=== 写入 shell 环境 ==="
    macos_setup_write_cargo_mirror
    macos_setup_render_bash_profile >"${MACOS_SETUP_WORK_DIR}/bash_profile"
    macos_setup_render_zshrc >"${MACOS_SETUP_WORK_DIR}/zshrc"
    /bin/bash -n "${MACOS_SETUP_WORK_DIR}/bash_profile"
    /bin/zsh -n "${MACOS_SETUP_WORK_DIR}/bash_profile"
    /bin/zsh -n "${MACOS_SETUP_WORK_DIR}/zshrc"
    macos_setup_write_block "${HOME}/.bash_profile" "${MACOS_SETUP_WORK_DIR}/bash_profile"
    macos_setup_write_block "${HOME}/.zshrc" "${MACOS_SETUP_WORK_DIR}/zshrc"
}

# 用干净环境加载 ~/.zshrc，确认各工具来自本次安装的位置。
macos_setup_verify() {
    echo "=== 验证 ==="
    [[ -d "${MACOS_SETUP_VSCODE_APP}" ]] || die "未找到 ${MACOS_SETUP_VSCODE_APP}。"
    env -i HOME="${HOME}" USER="$(id -un)" TERM=dumb PATH=/usr/bin:/bin:/usr/sbin:/sbin \
        /bin/zsh -f -c '
            venv="$HOME/.venvs/python$1"
            macos_setup_same() { [[ -n "$1" && -e "$1" && -e "$2" && "$1" -ef "$2" ]]; }
            macos_setup_fail() { echo "校验失败：$1" >&2; exit 1; }
            source "$HOME/.zshrc" </dev/null >/dev/null || macos_setup_fail "加载 ~/.zshrc"
            macos_setup_same "$(command -v brew)" "$HOMEBREW_PREFIX/bin/brew" || macos_setup_fail brew
            macos_setup_same "$(command -v go)" "$HOMEBREW_PREFIX/opt/go/libexec/bin/go" || macos_setup_fail go
            macos_setup_same "$(command -v rustc)" "$HOMEBREW_PREFIX/opt/rustup/bin/rustc" || macos_setup_fail rustc
            [[ "$(command -v node)" == "$HOME/.nvm/versions/node/"* ]] || macos_setup_fail node
            [[ "$(nvm version default)" == "$(nvm version "lts/*")" ]] || macos_setup_fail "node 默认版本不是 LTS"
            [[ -z "${VIRTUAL_ENV-}" ]] || macos_setup_fail "默认进入了 Python 虚拟环境"
            macos_setup_same "$(command -v python3)" "$HOMEBREW_PREFIX/opt/python@$1/bin/python$1" || macos_setup_fail python3
            python3 -I -c "import sys; sys.exit(sys.prefix != sys.base_prefix)" || macos_setup_fail "python3 进入了虚拟环境"
            "$venv/bin/python" -I -c "import sys, pip; sys.exit(sys.prefix == sys.base_prefix)" || macos_setup_fail "python 虚拟环境"
            go version && rustc --version && cargo --version && node --version && npm --version \
                && python3 --version && python3 -m pip --version && "$venv/bin/python" -m pip --version
        ' verify "${MACOS_SETUP_PYTHON_SERIES}" || die "环境校验失败，请检查 ~/.zshrc 与 ~/.bash_profile 中块外的配置是否冲突。"
}

macos_setup_check_environment
macos_setup_read_name
macos_setup_ask_cn_mirror
mkdir -p "${SCRIPT_DIR}/tmp"
MACOS_SETUP_WORK_DIR=$(mktemp -d "${SCRIPT_DIR}/tmp/macos-setup.XXXXXX")
macos_setup_set_name
macos_setup_show_hidden_files
macos_setup_install_brew
macos_setup_install_packages
macos_setup_install_toolchains
macos_setup_write_profiles
macos_setup_verify
echo "=== 完成：重新打开终端后生效 ==="
rm -rf -- "${SCRIPT_DIR}/${SCRIPT_NAME}"
