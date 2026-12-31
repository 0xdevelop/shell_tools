#!/bin/bash
# =============================================================================
# macOS_setup_develop_small.sh —— macOS 新机精简开发环境
# =============================================================================
# 契约
# 做：选择提示语言，设置机器名、Finder 显示隐藏文件，装 Command Line Tools、Homebrew 与
#     Go / Rust / Node LTS / Python / VS Code；按勾选装可选工具和本地 .xip 中的完整 Xcode；写 shell 环境
# 系统：macOS，Apple Silicon 原生终端（不支持 Intel 与 Rosetta），兼容系统自带 Bash 3.2
# 权限：管理员组的普通用户执行（不要包 sudo）；提权只在脚本内，长任务期间后台续期 sudo
# 参数：[--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名称] [--xcode-xip 路径] [<机器名>]
#     语言 1 英语、2 简体中文、3 俄语、4 繁体中文；默认英语（default english）
#     一路回车 = 默认英语、保持机器名、官方源、安装默认勾选的可选工具 git wget jq ripgrep tree、跳过完整 Xcode
# 改：ComputerName/LocalHostName/HostName、Finder AppleShowAllFiles、/Library/Developer/CommandLineTools、
#     /opt/homebrew、/Applications/Visual Studio Code.app、~/go、~/.cargo、~/.rustup、~/.nvm、
#     ~/.venvs/python3.x、~/.bash_profile 与 ~/.zshrc 的标记块；
#     可选：/Library/Java/JavaVirtualMachines/temurin-25.jdk、~/.docker/cli-plugins、
#     ~/.gitconfig 的 git-lfs 过滤器、~/.local/bin、/Applications/Xcode*.app
# 日志：~/Library/Logs/macOS_setup_develop_small/setup-<时间戳>.log（交互问答之后开始记录）
# 完：在新 zsh 中校验通过后自删；帮助/取消/失败保留，已完成的步骤不回滚，可重跑
#
# 文件结构（自上而下；下层只引用上层，main 在最后）
#    1. 常量      CONF_*      版本、路径、镜像表、组件清单；改版本只改这里
#    2. 状态      OPT_*       命令行与交互得到的选择
#                 STATE_*     运行期资源，供退出清理
#    3. 文案      msg_*       全部提示语；每个键四种语言并列，按流程分组
#    4. 基础库    lib_*       输出与退出、清理、sudo、日志、下载、镜像、标记块读写
#    5. 组件      comp_*      可选工具注册表与安装钩子；新增一项改本节、CONF_COMPONENTS 和文案 item_<项>
#    6. 交互      ui_*        参数解析与各项询问，只记录选择，不改系统
#    7. 检查      check_*     运行环境与磁盘空间，只读
#    8. 渲染      render_*    生成 shell 配置文本，只输出不写文件
#    9. 步骤      step_*      每步一个函数，改系统；失败即停，可重跑
#   10. 校验      verify_*    在干净的 zsh 中核对结果
#   11. 入口      phase_* / main
#
# 调用树
#   main
#   ├─ ui_parse_args ─ ui_print_help / comp_parse_list
#   ├─ phase_prepare                     只询问与检查，不改系统
#   │   ├─ ui_choose_lang                直接回车 = 默认英语
#   │   ├─ check_environment ─ lib_block_check
#   │   ├─ ui_read_name
#   │   ├─ ui_choose_mirror ─ lib_mirror_apply（重跑时默认沿用上次的镜像选择）
#   │   ├─ ui_choose_locale              默认 en_US.UTF-8，--locale 可改，重跑沿用
#   │   ├─ ui_choose_components ─ ui_checklist_tui / ui_checklist_plain
#   │   ├─ ui_choose_xcode ─ ui_normalize_xip
#   │   ├─ check_disk ─ check_disk_need ─ comp_disk_gb / check_xcode_installed
#   │   ├─ ui_build_rerun                失败时提示的继续命令
#   │   └─ ui_confirm_plan               列出将做的事，回车确认
#   ├─ phase_install                     依次改系统，每步标题带 [序号/总数 用时]
#   │   ├─ lib_log_start / caffeinate / lib_sudo（只要一次密码，后台续期）
#   │   ├─ step_set_name
#   │   ├─ step_show_hidden_files
#   │   ├─ step_install_clt
#   │   ├─ step_install_brew
#   │   ├─ step_install_base_packages
#   │   ├─ step_install_rust
#   │   ├─ step_install_node
#   │   ├─ step_create_venv
#   │   ├─ step_install_components ─ comp_install_selected ─ comp_pre_<项> / comp_post_<项>
#   │   ├─ step_install_xcode ─ step_signed_by_apple / lib_wait_pid
#   │   ├─ lib_sudo_end                  之后的步骤不再持有 root 凭证
#   │   └─ step_write_profiles ─ render_* / lib_block_write
#   └─ phase_finish
#       ├─ verify_environment ─ verify_component_script
#       └─ 下一步提示、自删（在 git 工作区内时保留）
# =============================================================================
[[ -n "${BASH_VERSION:-}" && "${BASH_SOURCE[0]}" == "$0" ]] || { echo "[ERROR] Run this script directly. Do not source it. / 请直接执行脚本，不要 source。 / Запускайте скрипт напрямую, не через source. / 請直接執行腳本，不要 source。" >&2; return 1 2>/dev/null || exit 1; }
set -euo pipefail

# =============================================================================
# 1. 常量 CONF_*
# =============================================================================
CONF_SCRIPT_NAME=$(basename -- "${BASH_SOURCE[0]}")
CONF_SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
readonly CONF_SCRIPT_NAME CONF_SCRIPT_DIR

readonly CONF_BLOCK_BEGIN="# >>> macOS_setup_develop_small >>>"
readonly CONF_BLOCK_END="# <<< macOS_setup_develop_small <<<"
readonly CONF_LOG_SUBDIR="Library/Logs/macOS_setup_develop_small"

# Command Line Tools：与 Homebrew 安装器相同的无界面安装方式，不需要 Apple ID。
readonly CONF_CLT_DIR="/Library/Developer/CommandLineTools"
readonly CONF_CLT_PLACEHOLDER="/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress"
readonly CONF_CLT_GUI_WAIT_SECONDS=1800

# Homebrew 与基础工具。Node 取最新 LTS；Go、Rust、Python、VS Code 没有官方 LTS 渠道，取稳定版。
readonly CONF_BREW_BIN="/opt/homebrew/bin/brew"
readonly CONF_BREW_INSTALLER="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
readonly CONF_BREW_INSTALLER_CN="https://mirrors.ustc.edu.cn/misc/brew-install.sh"
readonly CONF_BASE_FORMULAE="go rustup nvm python3"
readonly CONF_VSCODE_CASK="visual-studio-code"
readonly CONF_VSCODE_APP="/Applications/Visual Studio Code.app"

# Java 取当前最新 LTS；下一个 LTS 发布后改这三项。
readonly CONF_JDK_CASK="temurin@25"
readonly CONF_JDK_VERSION="25"
readonly CONF_JDK_HOME="/Library/Java/JavaVirtualMachines/temurin-25.jdk/Contents/Home"

# musl 交叉编译器所在的第三方 tap 与 formula（tap 名取 formula 的前两段）。
readonly CONF_MUSL_CROSS_FORMULA="filosottile/musl-cross/musl-cross"

# 可选工具，顺序即勾选列表顺序；定义（分组、是否默认勾选、包名、校验）见第 5 节 comp_define。
readonly CONF_COMPONENTS="git wget jq ripgrep tree git-lfs yq fd fzf htop tmux gh gnupg java container db k8s pytools cross"

# 磁盘：基础环境约 10 GB，可选工具按 COMP_DISK_GB 累加；Xcode 解压峰值按 .xip 大小的 4 倍估算。
readonly CONF_DISK_BASE_GB=10
readonly CONF_XCODE_EXPAND_FACTOR=4

# 中国大陆镜像：每行「环境变量=镜像值」。启用时导出并写入 shell 环境；
# 未启用时只撤掉与本表相同的值，保留用户自己设置的其他源。
readonly CONF_CN_MIRRORS='HOMEBREW_BREW_GIT_REMOTE=https://mirrors.ustc.edu.cn/brew.git
HOMEBREW_API_DOMAIN=https://mirrors.ustc.edu.cn/homebrew-bottles/api
HOMEBREW_BOTTLE_DOMAIN=https://mirrors.ustc.edu.cn/homebrew-bottles
GOPROXY=https://goproxy.cn,direct
RUSTUP_DIST_SERVER=https://mirrors.ustc.edu.cn/rust-static
RUSTUP_UPDATE_ROOT=https://mirrors.ustc.edu.cn/rust-static/rustup
NVM_NODEJS_ORG_MIRROR=https://mirrors.ustc.edu.cn/node
PIP_INDEX_URL=https://mirrors.ustc.edu.cn/pypi/simple
NPM_CONFIG_REGISTRY=https://registry.npmmirror.com'
# shell 语言环境默认值：统一英文，保证命令输出、排序与报错跨平台一致；--locale 可改，重跑沿用。
readonly CONF_DEFAULT_LOCALE="en_US.UTF-8"
readonly CONF_CN_CARGO_INDEX="sparse+https://mirrors.ustc.edu.cn/crates.io-index/"

# =============================================================================
# 2. 状态
# =============================================================================
# 选择：命令行或交互得到，phase_prepare 之后只读。
OPT_LANG=""             # 1-4
OPT_CN_MIRROR=""        # 1 = 中国大陆镜像
OPT_NAME=""             # 新机器名
OPT_KEEP_NAME=""        # 1 = 保持机器名
OPT_WITH_SET=""         # 1 = 已由 --with 指定
OPT_COMPONENTS=""       # 所选可选工具，按 CONF_COMPONENTS 顺序，空格分隔
OPT_XCODE_XIP=""        # .xip 绝对路径
OPT_LOCALE=""           # 标记块中的 LANG/LC_ALL

# 运行期：退出时由 lib_cleanup 回收。
STATE_BAD_TOKEN=""      # 组件解析失败的输入
STATE_PYTHON_SERIES=""  # 如 3.13
STATE_WORK_DIR=""       # 工作目录，位于当前用户私有的 $TMPDIR 下
STATE_TMP_FILE=""       # 正在写入、尚未原子替换的临时文件
STATE_SUDO_PID=""       # sudo 续期后台进程
STATE_CLT_PENDING=""    # 1 = CLT 占位文件待删
STATE_XCODE_TMP=""      # Xcode 解压目录
STATE_LOG=""            # 日志文件
STATE_LOG_PID=""        # tee 进程
STATE_DONE_COMPONENTS="" # 本次实际安装的可选工具，供校验
STATE_TUI=""            # 1 = 勾选对话框占用终端，中断时须恢复
STATE_STEP_NO=0         # 已开始的步骤数
STATE_STEP_TOTAL=0      # 本次要执行的步骤总数
STATE_STEP_TITLE=""     # 当前步骤标题，失败时指出停在哪一步
STATE_RERUN=""          # 失败后继续执行的完整命令

# =============================================================================
# 3. 文案 msg_*
# =============================================================================
# msg_define <键>：把四种语言写入 MSG_1..MSG_4（1 英语、2 简体中文、3 俄语、4 繁体中文）。
# 文案里的 %s 由 msg_text 的参数依次填入。新增文案时四种语言须同时给出。
msg_define() {
    MSG_1="" MSG_2="" MSG_3="" MSG_4=""
    case "$1" in
        # ---- 参数与帮助 ----
        help_usage)
            MSG_1='Usage: %s [--lang 1|2|3|4] [--cn-mirror] [--with NAMES] [--locale NAME] [--xcode-xip PATH] [<computer name>]'
            MSG_2='用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名称] [--xcode-xip 路径] [<机器名>]'
            MSG_3='Использование: %s [--lang 1|2|3|4] [--cn-mirror] [--with ИМЕНА] [--locale ИМЯ] [--xcode-xip ПУТЬ] [<имя компьютера>]'
            MSG_4='用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名稱] [--xcode-xip 路徑] [<電腦名稱>]'
            ;;
        help_lang)
            MSG_1='Languages: 1 English, 2 Simplified Chinese, 3 Russian, 4 Traditional Chinese. Default English: if omitted, the script asks, and pressing Enter selects English. Without a terminal, English is used.'
            MSG_2='语言：1 英语，2 简体中文，3 俄语，4 繁体中文。默认英语：省略时询问，直接回车使用英语；无终端时使用英语。'
            MSG_3='Язык: 1 английский, 2 упрощённый китайский, 3 русский, 4 традиционный китайский. По умолчанию английский: если не указан, скрипт спросит, Enter выбирает английский. Без терминала — английский.'
            MSG_4='語言：1 英語，2 簡體中文，3 俄語，4 繁體中文。預設英語：省略時詢問，直接按 Enter 使用英語；無終端機時使用英語。'
            ;;
        help_name)
            MSG_1='Computer name: 1-63 English letters, digits, or hyphens. If omitted, the script asks. Press Enter to keep the current name.'
            MSG_2='机器名限 1-63 位英文字母、数字、连字符。省略时询问，直接回车保持当前机器名。'
            MSG_3='Имя компьютера: 1-63 латинские буквы, цифры или дефисы. Если не указано, скрипт спросит. Enter сохраняет текущее имя.'
            MSG_4='電腦名稱限 1-63 位英文字母、數字、連字號。省略時詢問，直接按 Enter 保持目前電腦名稱。'
            ;;
        help_mirror)
            MSG_1='Default download source is the official source. --cn-mirror enables mainland China mirrors. If omitted, the script asks. Press Enter for no.'
            MSG_2='默认使用官方源。--cn-mirror 启用中国大陆镜像。省略时询问，直接回车为否。'
            MSG_3='Источник загрузки по умолчанию — официальный. --cn-mirror включает зеркала материкового Китая. Если не указан, скрипт спросит. Enter означает нет.'
            MSG_4='預設使用官方來源。--cn-mirror 啟用中國大陸鏡像。省略時詢問，直接按 Enter 為否。'
            ;;
        help_with)
            MSG_1='Optional tools: --with <names>, separated by commas. Names: %s. Also default (%s), all, none. If omitted, a checklist opens with the default items checked, and pressing Enter without changes installs them. Without a terminal, the default items are installed.'
            MSG_2='可选工具：--with <名称>，逗号分隔。名称：%s。另有 default（默认项：%s）、all、none。省略时打开勾选列表，默认项已勾选，不改动直接回车就会安装它们；无终端时也安装默认项。'
            MSG_3='Дополнительные инструменты: --with <имена> через запятую. Имена: %s. Также default (по умолчанию: %s), all, none. Если не указано, откроется список с отмеченными пунктами по умолчанию; Enter без изменений устанавливает их. Без терминала они тоже устанавливаются.'
            MSG_4='可選工具：--with <名稱>，逗號分隔。名稱：%s。另有 default（預設項：%s）、all、none。省略時開啟勾選清單，預設項已勾選，不變更直接按 Enter 就會安裝它們；無終端機時也安裝預設項。'
            ;;
        help_locale)
            MSG_1='--locale <name> sets LANG and LC_ALL in the shell block, for example zh_CN.UTF-8. Default en_US.UTF-8, which keeps tool output the same on every platform. A re-run keeps the last value.'
            MSG_2='--locale <名称> 设置标记块中的 LANG 与 LC_ALL，例如 zh_CN.UTF-8。默认 en_US.UTF-8，保证各平台命令输出一致；重跑沿用上次的值。'
            MSG_3='--locale <имя> задаёт LANG и LC_ALL в блоке оболочки, например ru_RU.UTF-8. По умолчанию en_US.UTF-8 — одинаковый вывод инструментов на всех платформах. Повторный запуск сохраняет прошлое значение.'
            MSG_4='--locale <名稱> 設定標記區塊中的 LANG 與 LC_ALL，例如 zh_TW.UTF-8。預設 en_US.UTF-8，確保各平台命令輸出一致；重新執行沿用上次的值。'
            ;;
        help_xcode)
            MSG_1='Xcode: Command Line Tools need no Apple ID and are installed automatically. Downloading the full Xcode needs an Apple ID. Download Xcode_*.xip from developer.apple.com once, then pass --xcode-xip <path>.'
            MSG_2='Xcode：Command Line Tools 不需要 Apple ID，脚本自动安装。完整 Xcode 的下载需要 Apple ID，请先从 developer.apple.com 下载 Xcode_*.xip，再用 --xcode-xip <路径> 安装。'
            MSG_3='Xcode: Command Line Tools не требуют Apple ID и устанавливаются автоматически. Для загрузки полного Xcode нужен Apple ID. Скачайте Xcode_*.xip с developer.apple.com и передайте --xcode-xip <путь>.'
            MSG_4='Xcode：Command Line Tools 不需要 Apple ID，腳本自動安裝。完整 Xcode 的下載需要 Apple ID，請先從 developer.apple.com 下載 Xcode_*.xip，再用 --xcode-xip <路徑> 安裝。'
            ;;
        dup_lang)
            MSG_1='Duplicate option: --lang'
            MSG_2='重复参数：--lang'
            MSG_3='Повтор параметра: --lang'
            MSG_4='重複參數：--lang'
            ;;
        need_lang)
            MSG_1='--lang requires 1, 2, 3, or 4.'
            MSG_2='--lang 需要 1、2、3 或 4。'
            MSG_3='Для --lang нужно указать 1, 2, 3 или 4.'
            MSG_4='--lang 需要 1、2、3 或 4。'
            ;;
        bad_lang)
            MSG_1='Invalid language: %s. Use 1, 2, 3, or 4.'
            MSG_2='语言无效：%s。请使用 1、2、3 或 4。'
            MSG_3='Недопустимый язык: %s. Укажите 1, 2, 3 или 4.'
            MSG_4='語言無效：%s。請使用 1、2、3 或 4。'
            ;;
        dup_mirror)
            MSG_1='Duplicate option: --cn-mirror'
            MSG_2='重复参数：--cn-mirror'
            MSG_3='Повтор параметра: --cn-mirror'
            MSG_4='重複參數：--cn-mirror'
            ;;
        dup_with)
            MSG_1='Duplicate option: --with'
            MSG_2='重复参数：--with'
            MSG_3='Повтор параметра: --with'
            MSG_4='重複參數：--with'
            ;;
        need_with)
            MSG_1='--with requires names, for example default,java.'
            MSG_2='--with 需要名称，例如 default,java。'
            MSG_3='Для --with нужны имена, например default,java.'
            MSG_4='--with 需要名稱，例如 default,java。'
            ;;
        bad_with)
            MSG_1='Unknown tool: %s. See --help for the names.'
            MSG_2='未知工具：%s。名称见 --help。'
            MSG_3='Неизвестный инструмент: %s. Имена см. в --help.'
            MSG_4='未知工具：%s。名稱見 --help。'
            ;;
        dup_xcode)
            MSG_1='Duplicate option: --xcode-xip'
            MSG_2='重复参数：--xcode-xip'
            MSG_3='Повтор параметра: --xcode-xip'
            MSG_4='重複參數：--xcode-xip'
            ;;
        need_xcode)
            MSG_1='--xcode-xip requires the path of a .xip file.'
            MSG_2='--xcode-xip 需要 .xip 文件路径。'
            MSG_3='Для --xcode-xip нужен путь к файлу .xip.'
            MSG_4='--xcode-xip 需要 .xip 檔案路徑。'
            ;;
        dup_locale)
            MSG_1='Duplicate option: --locale'
            MSG_2='重复参数：--locale'
            MSG_3='Повтор параметра: --locale'
            MSG_4='重複參數：--locale'
            ;;
        need_locale)
            MSG_1='--locale requires a name, for example zh_CN.UTF-8.'
            MSG_2='--locale 需要名称，例如 zh_CN.UTF-8。'
            MSG_3='Для --locale нужно имя, например ru_RU.UTF-8.'
            MSG_4='--locale 需要名稱，例如 zh_TW.UTF-8。'
            ;;
        bad_locale)
            MSG_1='Unsupported locale: %s. Use a UTF-8 locale listed by locale -a, for example zh_CN.UTF-8.'
            MSG_2='不支持的语言环境：%s。请使用 locale -a 列出的 UTF-8 语言环境，例如 zh_CN.UTF-8。'
            MSG_3='Неподдерживаемая локаль: %s. Укажите UTF-8 локаль из locale -a, например ru_RU.UTF-8.'
            MSG_4='不支援的語言環境：%s。請使用 locale -a 列出的 UTF-8 語言環境，例如 zh_TW.UTF-8。'
            ;;
        bad_opt)
            MSG_1='Unsupported option: %s. Usage: %s [--lang 1|2|3|4] [--cn-mirror] [--with NAMES] [--locale NAME] [--xcode-xip PATH] [<computer name>]'
            MSG_2='不支持参数：%s。用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名称] [--xcode-xip 路径] [<机器名>]'
            MSG_3='Неподдерживаемый параметр: %s. Использование: %s [--lang 1|2|3|4] [--cn-mirror] [--with ИМЕНА] [--locale ИМЯ] [--xcode-xip ПУТЬ] [<имя компьютера>]'
            MSG_4='不支援參數：%s。用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名稱] [--xcode-xip 路徑] [<電腦名稱>]'
            ;;
        extra_arg)
            MSG_1='Unexpected argument. Usage: %s [--lang 1|2|3|4] [--cn-mirror] [--with NAMES] [--locale NAME] [--xcode-xip PATH] [<computer name>]'
            MSG_2='不支持多余参数。用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名称] [--xcode-xip 路径] [<机器名>]'
            MSG_3='Лишний аргумент. Использование: %s [--lang 1|2|3|4] [--cn-mirror] [--with ИМЕНА] [--locale ИМЯ] [--xcode-xip ПУТЬ] [<имя компьютера>]'
            MSG_4='不支援多餘參數。用法：%s [--lang 1|2|3|4] [--cn-mirror] [--with 工具] [--locale 名稱] [--xcode-xip 路徑] [<電腦名稱>]'
            ;;
        # ---- 交互：语言 ----
        ask_lang)
            MSG_1='Select language. Default English: press Enter to use 1 English.'
            MSG_2='请选择语言。默认英语：直接回车使用 1 英语。'
            MSG_3='Выберите язык. По умолчанию английский: Enter — 1 английский.'
            MSG_4='請選擇語言。預設英語：直接按 Enter 使用 1 英語。'
            ;;
        lang_invalid)
            MSG_1='Enter 1, 2, 3, or 4. Press Enter for English.'
            MSG_2='请输入 1、2、3 或 4。直接回车使用英语。'
            MSG_3='Введите 1, 2, 3 или 4. Enter — английский.'
            MSG_4='請輸入 1、2、3 或 4。直接按 Enter 使用英語。'
            ;;
        lang_noninteractive)
            MSG_1='No --lang given. Using the default, English.'
            MSG_2='未指定 --lang，使用默认的英语。'
            MSG_3='Параметр --lang не указан. Используется английский по умолчанию.'
            MSG_4='未指定 --lang，使用預設的英語。'
            ;;
        lang_set)
            MSG_1='Language: English'
            MSG_2='语言：简体中文'
            MSG_3='Язык: русский'
            MSG_4='語言：繁體中文'
            ;;
        # ---- 检查：运行环境与磁盘 ----
        check_env)
            MSG_1='=== Checking the environment ==='
            MSG_2='=== 检查运行环境 ==='
            MSG_3='=== Проверка среды ==='
            MSG_4='=== 檢查執行環境 ==='
            ;;
        only_macos)
            MSG_1='This script supports macOS only.'
            MSG_2='仅支持 macOS。'
            MSG_3='Скрипт поддерживает только macOS.'
            MSG_4='僅支援 macOS。'
            ;;
        rosetta)
            MSG_1='This terminal is running under Rosetta. Use a native terminal.'
            MSG_2='当前终端运行在 Rosetta 下，请改用原生终端。'
            MSG_3='Этот терминал работает через Rosetta. Используйте обычный терминал.'
            MSG_4='目前終端機執行在 Rosetta 下，請改用原生終端機。'
            ;;
        intel)
            MSG_1='Apple Silicon only. The Homebrew installer no longer supports Intel Macs.'
            MSG_2='仅支持 Apple Silicon，Homebrew 安装器已不支持 Intel Mac。'
            MSG_3='Только Apple Silicon. Установщик Homebrew больше не поддерживает Intel Mac.'
            MSG_4='僅支援 Apple Silicon，Homebrew 安裝程式已不支援 Intel Mac。'
            ;;
        no_root)
            MSG_1='Run as a normal user. Do not use sudo.'
            MSG_2='请用普通用户直接执行，不要 sudo。'
            MSG_3='Запускайте от обычного пользователя, без sudo.'
            MSG_4='請用一般使用者直接執行，不要 sudo。'
            ;;
        not_admin)
            MSG_1='User %s is not in the admin group.'
            MSG_2='当前用户 %s 不在 admin 组。'
            MSG_3='Пользователь %s не входит в группу admin.'
            MSG_4='目前使用者 %s 不在 admin 群組。'
            ;;
        home_bad)
            MSG_1='HOME is not writable.'
            MSG_2='HOME 不可写。'
            MSG_3='Каталог HOME недоступен для записи.'
            MSG_4='HOME 不可寫入。'
            ;;
        zdotdir)
            MSG_1='ZDOTDIR=%s is set. This script only manages ~/.zshrc.'
            MSG_2='已设置 ZDOTDIR=%s，本脚本只管理 ~/.zshrc。'
            MSG_3='Задан ZDOTDIR=%s. Этот скрипт управляет только ~/.zshrc.'
            MSG_4='已設定 ZDOTDIR=%s，本腳本只管理 ~/.zshrc。'
            ;;
        symlink)
            MSG_1='%s is a symbolic link and will not be rewritten.'
            MSG_2='%s 是符号链接，不改写。'
            MSG_3='%s является символической ссылкой и не будет перезаписан.'
            MSG_4='%s 是符號連結，不改寫。'
            ;;
        not_file)
            MSG_1='%s is not a readable and writable regular file.'
            MSG_2='%s 不是可读写的普通文件。'
            MSG_3='%s не является обычным файлом, доступным для чтения и записи.'
            MSG_4='%s 不是可讀寫的一般檔案。'
            ;;
        bad_block)
            MSG_1='The macOS_setup_develop_small marker block in %s is incomplete or duplicated. Fix it manually first.'
            MSG_2='%s 中的 macOS_setup_develop_small 标记块不完整或重复，请先手工修正。'
            MSG_3='Блок маркеров macOS_setup_develop_small в %s неполный или повторяется. Сначала исправьте его вручную.'
            MSG_4='%s 中的 macOS_setup_develop_small 標記區塊不完整或重複，請先手動修正。'
            ;;
        disk_low)
            MSG_1='Not enough free disk space: %s GB available, %s GB required.'
            MSG_2='磁盘空间不足：可用 %s GB，需要 %s GB。'
            MSG_3='Недостаточно места на диске: свободно %s ГБ, нужно %s ГБ.'
            MSG_4='磁碟空間不足：可用 %s GB，需要 %s GB。'
            ;;
        # ---- 交互：机器名 ----
        name_invalid)
            MSG_1='Invalid computer name: use 1-63 English letters, digits, or hyphens, and do not start or end with a hyphen.'
            MSG_2='机器名无效：限 1-63 位英文字母、数字、连字符，首尾不能是连字符。'
            MSG_3='Недопустимое имя компьютера: 1-63 латинские буквы, цифры или дефисы, без дефиса в начале и в конце.'
            MSG_4='電腦名稱無效：限 1-63 位英文字母、數字、連字號，開頭與結尾不能是連字號。'
            ;;
        name_invalid_keep)
            MSG_1='Invalid computer name: use 1-63 English letters, digits, or hyphens, and do not start or end with a hyphen. Press Enter to keep the current name.'
            MSG_2='机器名无效：限 1-63 位英文字母、数字、连字符，首尾不能是连字符。直接回车保持当前机器名。'
            MSG_3='Недопустимое имя компьютера: 1-63 латинские буквы, цифры или дефисы, без дефиса в начале и в конце. Enter сохраняет текущее имя.'
            MSG_4='電腦名稱無效：限 1-63 位英文字母、數字、連字號，開頭與結尾不能是連字號。直接按 Enter 保持目前電腦名稱。'
            ;;
        keep_name_noninteractive)
            MSG_1='No computer name given. Keeping the current name: %s'
            MSG_2='未指定机器名，保持当前机器名：%s'
            MSG_3='Имя компьютера не указано. Текущее имя сохраняется: %s'
            MSG_4='未指定電腦名稱，保持目前電腦名稱：%s'
            ;;
        current_user)
            MSG_1='Current user: %s. Current computer name: %s'
            MSG_2='当前用户：%s，当前机器名：%s'
            MSG_3='Текущий пользователь: %s. Текущее имя компьютера: %s'
            MSG_4='目前使用者：%s，目前電腦名稱：%s'
            ;;
        name_default_hint)
            MSG_1='Press Enter to use the default: keep the current computer name.'
            MSG_2='直接回车使用默认值：不改机器名。'
            MSG_3='Enter использует значение по умолчанию: имя компьютера не меняется.'
            MSG_4='直接按 Enter 使用預設值：不改電腦名稱。'
            ;;
        name_prompt)
            MSG_1='New computer name [default: keep %s, press Enter]: '
            MSG_2='新机器名 [默认保持 %s，直接回车不改]: '
            MSG_3='Новое имя компьютера [по умолчанию сохранить %s, нажмите Enter]: '
            MSG_4='新電腦名稱 [預設保持 %s，直接按 Enter 不改]: '
            ;;
        cancelled)
            MSG_1='Cancelled.'
            MSG_2='已取消。'
            MSG_3='Отменено.'
            MSG_4='已取消。'
            ;;
        keep_name)
            MSG_1='Keeping the current computer name: %s'
            MSG_2='保持当前机器名：%s'
            MSG_3='Текущее имя компьютера сохранено: %s'
            MSG_4='保持目前電腦名稱：%s'
            ;;
        # ---- 交互：下载源 ----
        mirror_hint)
            MSG_1='Default download source is the official source. Mainland China mirrors (also saved to ~/.bash_profile) change the download addresses for Homebrew, Go, Rust, Node, pip, and npm.'
            MSG_2='下载源默认官方源。中国大陆镜像（同时写入 ~/.bash_profile）会改 Homebrew、Go、Rust、Node、pip、npm 的下载地址。'
            MSG_3='Источник загрузки по умолчанию — официальный. Зеркала материкового Китая (сохраняются в ~/.bash_profile) меняют адреса загрузки Homebrew, Go, Rust, Node, pip и npm.'
            MSG_4='下載來源預設官方來源。中國大陸鏡像（同時寫入 ~/.bash_profile）會改 Homebrew、Go、Rust、Node、pip、npm 的下載位址。'
            ;;
        mirror_prompt)
            MSG_1='Use mainland China mirrors? Default is no. Press Enter for no [y/N] '
            MSG_2='是否使用中国大陆镜像加速？默认否，直接回车为否 [y/N] '
            MSG_3='Использовать зеркала материкового Китая? По умолчанию нет. Enter означает нет [y/N] '
            MSG_4='是否使用中國大陸鏡像加速？預設否，直接按 Enter 為否 [y/N] '
            ;;
        mirror_prompt_keep)
            MSG_1='The last run used mainland China mirrors. Keep using them? Press Enter for yes [Y/n] '
            MSG_2='上次运行使用了中国大陆镜像，继续使用？直接回车为是 [Y/n] '
            MSG_3='В прошлый раз использовались зеркала материкового Китая. Оставить? Enter — да [Y/n] '
            MSG_4='上次執行使用了中國大陸鏡像，繼續使用？直接按 Enter 為是 [Y/n] '
            ;;
        mirror_invalid)
            MSG_1='Enter y or n. Press Enter for no.'
            MSG_2='请输入 y 或 n，直接回车为否。'
            MSG_3='Введите y или n. Enter означает нет.'
            MSG_4='請輸入 y 或 n，直接按 Enter 為否。'
            ;;
        mirror_flag)
            MSG_1='Using mainland China mirrors'
            MSG_2='使用中国大陆镜像'
            MSG_3='Используются зеркала материкового Китая'
            MSG_4='使用中國大陸鏡像'
            ;;
        mirror_official)
            MSG_1='Using the official sources'
            MSG_2='使用官方源'
            MSG_3='Используются официальные источники'
            MSG_4='使用官方來源'
            ;;
        mirror_noninteractive)
            MSG_1='No --cn-mirror given. Using the official sources.'
            MSG_2='未指定 --cn-mirror，使用官方源。'
            MSG_3='Параметр --cn-mirror не указан. Используются официальные источники.'
            MSG_4='未指定 --cn-mirror，使用官方來源。'
            ;;
        # ---- 交互：可选工具 ----
        comp_hint)
            MSG_1='Default items are checked. Enter numbers to toggle, separated by spaces or commas. d restores defaults, a selects all, n clears all. Press Enter to confirm.'
            MSG_2='默认项已勾选。输入编号切换勾选，空格或逗号分隔；d 恢复默认，a 全选，n 全不选；直接回车确认。'
            MSG_3='Пункты по умолчанию отмечены. Введите номера для переключения через пробел или запятую; d — по умолчанию, a — все, n — ничего; Enter — подтвердить.'
            MSG_4='預設項已勾選。輸入編號切換勾選，空格或逗號分隔；d 恢復預設，a 全選，n 全不選；直接按 Enter 確認。'
            ;;
        comp_prompt)
            MSG_1='Toggle [press Enter to confirm]: '
            MSG_2='切换 [直接回车确认]: '
            MSG_3='Переключить [Enter — подтвердить]: '
            MSG_4='切換 [直接按 Enter 確認]: '
            ;;
        comp_invalid)
            MSG_1='Unknown choice: %s. Use item numbers, d, a, or n.'
            MSG_2='无法识别：%s。请输入编号、d、a 或 n。'
            MSG_3='Неизвестный выбор: %s. Используйте номера, d, a или n.'
            MSG_4='無法識別：%s。請輸入編號、d、a 或 n。'
            ;;
        comp_none)
            MSG_1='No optional tools selected'
            MSG_2='不安装可选工具'
            MSG_3='Дополнительные инструменты не выбраны'
            MSG_4='不安裝可選工具'
            ;;
        comp_selected)
            MSG_1='Optional tools: %s'
            MSG_2='可选工具：%s'
            MSG_3='Дополнительные инструменты: %s'
            MSG_4='可選工具：%s'
            ;;
        comp_noninteractive)
            MSG_1='No --with given. Installing the default tools: %s'
            MSG_2='未指定 --with，安装默认项：%s'
            MSG_3='Параметр --with не указан. Устанавливаются инструменты по умолчанию: %s'
            MSG_4='未指定 --with，安裝預設項：%s'
            ;;
        comp_title)
            MSG_1='Extras (Go, Rust, Node, Python, VS Code are always installed)'
            MSG_2='可选工具（Go、Rust、Node、Python、VS Code 始终安装）'
            MSG_3='Дополнительно (Go, Rust, Node, Python, VS Code ставятся всегда)'
            MSG_4='可選工具（Go、Rust、Node、Python、VS Code 一律安裝）'
            ;;
        comp_default)
            MSG_1='Default (Enter without changes) installs: %s'
            MSG_2='默认（不改动直接回车）安装：%s'
            MSG_3='По умолчанию (Enter без изменений) ставятся: %s'
            MSG_4='預設（不變更直接按 Enter）安裝：%s'
            ;;
        comp_group_cli)
            MSG_1='Command-line tools'
            MSG_2='命令行工具'
            MSG_3='Утилиты командной строки'
            MSG_4='命令列工具'
            ;;
        comp_group_env)
            MSG_1='Development environments'
            MSG_2='开发环境'
            MSG_3='Среды разработки'
            MSG_4='開發環境'
            ;;
        comp_keys)
            MSG_1='Up/Down move  Space toggle  d defaults  a all  n none  Enter confirm'
            MSG_2='↑/↓ 移动  空格 勾选/取消  d 默认  a 全选  n 全不选  回车 确认'
            MSG_3='↑/↓ выбор  Пробел отметить  d умолч.  a все  n ничего  Enter OK'
            MSG_4='↑/↓ 移動  空白鍵 勾選/取消  d 預設  a 全選  n 全不選  Enter 確認'
            ;;
        # ---- 可选工具说明：item_<项>，连字符写作下划线 ----
        item_git)
            MSG_1='Git, newer than the macOS built-in'
            MSG_2='Git，比系统自带版本新'
            MSG_3='Git новее системного'
            MSG_4='Git，比系統內建版本新'
            ;;
        item_wget)
            MSG_1='Download files over HTTP/FTP'
            MSG_2='HTTP/FTP 下载工具'
            MSG_3='Загрузка файлов по HTTP/FTP'
            MSG_4='HTTP/FTP 下載工具'
            ;;
        item_jq)
            MSG_1='JSON processor'
            MSG_2='JSON 处理'
            MSG_3='Обработка JSON'
            MSG_4='JSON 處理'
            ;;
        item_ripgrep)
            MSG_1='Fast code search (rg)'
            MSG_2='快速代码搜索（rg）'
            MSG_3='Быстрый поиск по коду (rg)'
            MSG_4='快速程式碼搜尋（rg）'
            ;;
        item_tree)
            MSG_1='Show directory trees'
            MSG_2='以树形显示目录'
            MSG_3='Дерево каталогов'
            MSG_4='以樹狀顯示目錄'
            ;;
        item_git_lfs)
            MSG_1='Git large file storage'
            MSG_2='Git 大文件存储'
            MSG_3='Хранение больших файлов в Git'
            MSG_4='Git 大型檔案儲存'
            ;;
        item_yq)
            MSG_1='YAML processor'
            MSG_2='YAML 处理'
            MSG_3='Обработка YAML'
            MSG_4='YAML 處理'
            ;;
        item_fd)
            MSG_1='Fast file finder'
            MSG_2='快速查找文件'
            MSG_3='Быстрый поиск файлов'
            MSG_4='快速尋找檔案'
            ;;
        item_fzf)
            MSG_1='Fuzzy finder'
            MSG_2='模糊查找'
            MSG_3='Нечёткий поиск'
            MSG_4='模糊搜尋'
            ;;
        item_htop)
            MSG_1='Process monitor'
            MSG_2='进程监视'
            MSG_3='Монитор процессов'
            MSG_4='行程監視'
            ;;
        item_tmux)
            MSG_1='Terminal multiplexer'
            MSG_2='终端复用'
            MSG_3='Мультиплексор терминала'
            MSG_4='終端機多工'
            ;;
        item_gh)
            MSG_1='GitHub CLI'
            MSG_2='GitHub 命令行'
            MSG_3='GitHub CLI'
            MSG_4='GitHub 命令列'
            ;;
        item_gnupg)
            MSG_1='GnuPG signing and encryption'
            MSG_2='GnuPG 签名与加密'
            MSG_3='Подпись и шифрование GnuPG'
            MSG_4='GnuPG 簽章與加密'
            ;;
        item_java)
            MSG_1='Java LTS: Temurin + Maven + Gradle'
            MSG_2='Java LTS：Temurin + Maven + Gradle'
            MSG_3='Java LTS: Temurin + Maven + Gradle'
            MSG_4='Java LTS：Temurin + Maven + Gradle'
            ;;
        item_container)
            MSG_1='Containers: colima + docker CLI + compose + buildx'
            MSG_2='容器：colima + docker CLI + compose + buildx'
            MSG_3='Контейнеры: colima + docker CLI + compose + buildx'
            MSG_4='容器：colima + docker CLI + compose + buildx'
            ;;
        item_db)
            MSG_1='Database clients: mysql, psql, redis-cli'
            MSG_2='数据库客户端：mysql、psql、redis-cli'
            MSG_3='Клиенты БД: mysql, psql, redis-cli'
            MSG_4='資料庫用戶端：mysql、psql、redis-cli'
            ;;
        item_k8s)
            MSG_1='Kubernetes: kubectl + helm + k9s'
            MSG_2='Kubernetes：kubectl + helm + k9s'
            MSG_3='Kubernetes: kubectl + helm + k9s'
            MSG_4='Kubernetes：kubectl + helm + k9s'
            ;;
        item_pytools)
            MSG_1='Python tools: uv + pipx'
            MSG_2='Python 工具：uv + pipx'
            MSG_3='Инструменты Python: uv + pipx'
            MSG_4='Python 工具：uv + pipx'
            ;;
        item_cross)
            MSG_1='Cross compilers: mingw-w64 (Windows) + musl-cross (Linux)'
            MSG_2='交叉编译器：mingw-w64（Windows）+ musl-cross（Linux 静态链接）'
            MSG_3='Кросс-компиляторы: mingw-w64 (Windows) + musl-cross (Linux)'
            MSG_4='交叉編譯器：mingw-w64（Windows）+ musl-cross（Linux 靜態連結）'
            ;;
        # ---- 交互：完整 Xcode ----
        xcode_hint)
            MSG_1='Command Line Tools are installed automatically. The full Xcode download needs an Apple ID. If you already have Xcode_*.xip from developer.apple.com, enter its path or drag the file into this window. Default is skip.'
            MSG_2='Command Line Tools 会自动安装。完整 Xcode 的下载需要 Apple ID；如已从 developer.apple.com 下载 Xcode_*.xip，请输入路径，或把文件拖进本窗口。默认跳过。'
            MSG_3='Command Line Tools устанавливаются автоматически. Для загрузки полного Xcode нужен Apple ID. Если у вас уже есть Xcode_*.xip с developer.apple.com, введите путь к нему или перетащите файл в это окно. По умолчанию пропустить.'
            MSG_4='Command Line Tools 會自動安裝。完整 Xcode 的下載需要 Apple ID；如已從 developer.apple.com 下載 Xcode_*.xip，請輸入路徑，或把檔案拖進本視窗。預設跳過。'
            ;;
        xcode_prompt)
            MSG_1='Xcode .xip path [default skip, press Enter]: '
            MSG_2='Xcode .xip 路径 [默认跳过，直接回车]: '
            MSG_3='Путь к Xcode .xip [по умолчанию пропустить, нажмите Enter]: '
            MSG_4='Xcode .xip 路徑 [預設跳過，直接按 Enter]: '
            ;;
        xcode_skip)
            MSG_1='Skipping the full Xcode'
            MSG_2='跳过完整 Xcode'
            MSG_3='Полный Xcode пропущен'
            MSG_4='跳過完整 Xcode'
            ;;
        xcode_not_found)
            MSG_1='Not a readable .xip file: %s'
            MSG_2='不是可读的 .xip 文件：%s'
            MSG_3='Не найден читаемый файл .xip: %s'
            MSG_4='不是可讀的 .xip 檔案：%s'
            ;;
        plan_title)
            MSG_1='=== Planned changes ==='
            MSG_2='=== 即将执行 ==='
            MSG_3='=== Что будет сделано ==='
            MSG_4='=== 即將執行 ==='
            ;;
        plan_name_keep)
            MSG_1='Computer name: keep %s'
            MSG_2='电脑名：保持 %s'
            MSG_3='Имя компьютера: оставить %s'
            MSG_4='電腦名稱：保持 %s'
            ;;
        plan_name_set)
            MSG_1='Computer name: change %s to %s'
            MSG_2='电脑名：%s 改为 %s'
            MSG_3='Имя компьютера: %s изменить на %s'
            MSG_4='電腦名稱：%s 改為 %s'
            ;;
        plan_mirror_cn)
            MSG_1='Download source: mainland China mirrors'
            MSG_2='下载源：中国大陆镜像'
            MSG_3='Источник загрузки: зеркала материкового Китая'
            MSG_4='下載來源：中國大陸鏡像'
            ;;
        plan_mirror_official)
            MSG_1='Download source: official'
            MSG_2='下载源：官方源'
            MSG_3='Источник загрузки: официальный'
            MSG_4='下載來源：官方來源'
            ;;
        plan_locale)
            MSG_1='Shell locale (LANG, LC_ALL): %s'
            MSG_2='shell 语言环境（LANG、LC_ALL）：%s'
            MSG_3='Локаль оболочки (LANG, LC_ALL): %s'
            MSG_4='shell 語言環境（LANG、LC_ALL）：%s'
            ;;
        plan_base)
            MSG_1='Always: Command Line Tools, Homebrew, Go, Rust, Node LTS, Python, VS Code'
            MSG_2='始终安装：Command Line Tools、Homebrew、Go、Rust、Node LTS、Python、VS Code'
            MSG_3='Всегда: Command Line Tools, Homebrew, Go, Rust, Node LTS, Python, VS Code'
            MSG_4='一律安裝：Command Line Tools、Homebrew、Go、Rust、Node LTS、Python、VS Code'
            ;;
        plan_extras)
            MSG_1='Extras: %s'
            MSG_2='可选工具：%s'
            MSG_3='Дополнительно: %s'
            MSG_4='可選工具：%s'
            ;;
        plan_extras_none)
            MSG_1='Extras: none'
            MSG_2='可选工具：无'
            MSG_3='Дополнительно: нет'
            MSG_4='可選工具：無'
            ;;
        plan_xcode)
            MSG_1='Full Xcode: %s (accepts the Xcode license)'
            MSG_2='完整 Xcode：%s（将接受 Xcode 许可协议）'
            MSG_3='Полный Xcode: %s (лицензия Xcode будет принята)'
            MSG_4='完整 Xcode：%s（將接受 Xcode 授權合約）'
            ;;
        plan_xcode_skip)
            MSG_1='Full Xcode: skip'
            MSG_2='完整 Xcode：跳过'
            MSG_3='Полный Xcode: пропустить'
            MSG_4='完整 Xcode：跳過'
            ;;
        plan_other)
            MSG_1='Also: Finder shows hidden files (Finder restarts); ~/.bash_profile and ~/.zshrc get a marked block (backed up first)'
            MSG_2='另外：Finder 显示隐藏文件（会重启 Finder）；~/.bash_profile 与 ~/.zshrc 写入标记块（先备份）'
            MSG_3='Также: Finder показывает скрытые файлы (Finder перезапустится); в ~/.bash_profile и ~/.zshrc добавляется блок (с резервной копией)'
            MSG_4='另外：Finder 顯示隱藏檔案（會重新啟動 Finder）；~/.bash_profile 與 ~/.zshrc 寫入標記區塊（先備份）'
            ;;
        plan_time)
            MSG_1='Takes about 20-60 minutes (Xcode adds 10-30) and about %s GB of disk. Keep the Mac plugged in.'
            MSG_2='预计 20-60 分钟（Xcode 另加 10-30 分钟），约需磁盘 %s GB。请接通电源。'
            MSG_3='Займёт около 20-60 минут (Xcode ещё 10-30) и около %s ГБ на диске. Подключите питание.'
            MSG_4='預計 20-60 分鐘（Xcode 另加 10-30 分鐘），約需磁碟 %s GB。請接上電源。'
            ;;
        plan_prompt)
            MSG_1='Press Enter to start, or Ctrl-C to cancel: '
            MSG_2='按回车开始，Ctrl-C 取消: '
            MSG_3='Enter — начать, Ctrl-C — отмена: '
            MSG_4='按 Enter 開始，Ctrl-C 取消: '
            ;;
        # ---- 运行：日志与提权 ----
        log_file)
            MSG_1='Log file: %s'
            MSG_2='日志文件：%s'
            MSG_3='Файл журнала: %s'
            MSG_4='記錄檔：%s'
            ;;
        fail_log)
            MSG_1='Failed. Completed steps were kept. Fix the problem and run the script again. Log: %s'
            MSG_2='执行失败，已完成的步骤保留。处理后可直接重跑。日志：%s'
            MSG_3='Ошибка. Выполненные шаги сохранены. Устраните проблему и запустите скрипт снова. Журнал: %s'
            MSG_4='執行失敗，已完成的步驟保留。處理後可直接重新執行。記錄檔：%s'
            ;;
        fail_step)
            MSG_1='Stopped at: %s'
            MSG_2='停在：%s'
            MSG_3='Остановлено на шаге: %s'
            MSG_4='停在：%s'
            ;;
        fail_rerun)
            MSG_1='To continue, run: %s'
            MSG_2='继续执行：%s'
            MSG_3='Чтобы продолжить, выполните: %s'
            MSG_4='繼續執行：%s'
            ;;
        hint_cn_mirror)
            MSG_1='Downloads slow or failing in mainland China? Add --cn-mirror when you run it again.'
            MSG_2='在中国大陆下载慢或失败？重跑时加上 --cn-mirror。'
            MSG_3='Загрузки медленные или не проходят в материковом Китае? Добавьте --cn-mirror при повторном запуске.'
            MSG_4='在中國大陸下載慢或失敗？重新執行時加上 --cn-mirror。'
            ;;
        still_working)
            MSG_1='Still working, %s elapsed...'
            MSG_2='仍在进行，已用 %s……'
            MSG_3='Ещё выполняется, прошло %s...'
            MSG_4='仍在進行，已用 %s……'
            ;;
        sudo_fail)
            MSG_1='sudo authentication failed. Use your Mac login password; the account must be an administrator.'
            MSG_2='sudo 验证失败。请输入本机登录密码，且账户须为管理员。'
            MSG_3='Проверка sudo не удалась. Введите пароль входа в Mac; учётная запись должна быть администратором.'
            MSG_4='sudo 驗證失敗。請輸入本機登入密碼，且帳號須為管理員。'
            ;;
        sudo_why)
            MSG_1='Administrator rights are needed. Enter your Mac login password (nothing is shown while you type). It is asked once for the whole run.'
            MSG_2='需要管理员权限：请输入本机登录密码（输入时不显示字符），整个过程只需输入一次。'
            MSG_3='Нужны права администратора. Введите пароль входа в Mac (символы не отображаются). Он запрашивается один раз.'
            MSG_4='需要管理員權限：請輸入本機登入密碼（輸入時不顯示字元），整個過程只需輸入一次。'
            ;;
        sudo_nocache)
            MSG_1='sudo does not keep the password on this Mac (often set by device management). You may be asked again, and unattended steps may fail.'
            MSG_2='本机 sudo 不保留密码（常见于设备管理策略），可能会再次要求输入，无人值守的步骤可能失败。'
            MSG_3='На этом Mac sudo не сохраняет пароль (часто задаётся управлением устройствами). Пароль могут спросить снова, шаги без участия могут не пройти.'
            MSG_4='本機 sudo 不保留密碼（常見於裝置管理原則），可能會再次要求輸入，無人值守的步驟可能失敗。'
            ;;
        # ---- 步骤：机器名与 Finder ----
        keep_name_step)
            MSG_1='=== Keeping the current computer name: %s ==='
            MSG_2='=== 保持当前机器名：%s ==='
            MSG_3='=== Текущее имя компьютера сохранено: %s ==='
            MSG_4='=== 保持目前電腦名稱：%s ==='
            ;;
        set_name_step)
            MSG_1='=== Setting the computer name: %s ==='
            MSG_2='=== 设置机器名：%s ==='
            MSG_3='=== Установка имени компьютера: %s ==='
            MSG_4='=== 設定電腦名稱：%s ==='
            ;;
        set_name_fail)
            MSG_1='Failed to set %s.'
            MSG_2='设置 %s 失败。'
            MSG_3='Не удалось задать %s.'
            MSG_4='設定 %s 失敗。'
            ;;
        set_name_mismatch)
            MSG_1='%s does not match after setting.'
            MSG_2='%s 校验不一致。'
            MSG_3='%s после установки не совпадает.'
            MSG_4='%s 校驗不一致。'
            ;;
        hidden_step)
            MSG_1='=== Showing hidden files in Finder ==='
            MSG_2='=== Finder 显示隐藏文件 ==='
            MSG_3='=== Показ скрытых файлов в Finder ==='
            MSG_4='=== Finder 顯示隱藏檔案 ==='
            ;;
        hidden_fail)
            MSG_1='AppleShowAllFiles did not take effect.'
            MSG_2='AppleShowAllFiles 未生效。'
            MSG_3='AppleShowAllFiles не применился.'
            MSG_4='AppleShowAllFiles 未生效。'
            ;;
        # ---- 步骤：Command Line Tools ----
        clt_step)
            MSG_1='=== Installing Command Line Tools ==='
            MSG_2='=== 安装 Command Line Tools ==='
            MSG_3='=== Установка Command Line Tools ==='
            MSG_4='=== 安裝 Command Line Tools ==='
            ;;
        clt_present)
            MSG_1='Command Line Tools are already installed: %s'
            MSG_2='Command Line Tools 已安装：%s'
            MSG_3='Command Line Tools уже установлены: %s'
            MSG_4='Command Line Tools 已安裝：%s'
            ;;
        clt_install)
            MSG_1='Installing through Software Update: %s'
            MSG_2='通过软件更新安装：%s'
            MSG_3='Установка через Обновление ПО: %s'
            MSG_4='透過軟體更新安裝：%s'
            ;;
        clt_gui)
            MSG_1='Software Update did not offer Command Line Tools. Finish the installer window that opens. The script waits up to 30 minutes.'
            MSG_2='软件更新未提供 Command Line Tools，请在弹出的安装窗口中完成安装。脚本最多等待 30 分钟。'
            MSG_3='Обновление ПО не предложило Command Line Tools. Завершите установку в открывшемся окне. Скрипт ждёт до 30 минут.'
            MSG_4='軟體更新未提供 Command Line Tools，請在彈出的安裝視窗中完成安裝。腳本最多等待 30 分鐘。'
            ;;
        clt_fail)
            MSG_1='Command Line Tools installation failed.'
            MSG_2='Command Line Tools 安装失败。'
            MSG_3='Установка Command Line Tools не удалась.'
            MSG_4='Command Line Tools 安裝失敗。'
            ;;
        # ---- 步骤：Homebrew ----
        brew_step)
            MSG_1='=== Installing Homebrew ==='
            MSG_2='=== 安装 Homebrew ==='
            MSG_3='=== Установка Homebrew ==='
            MSG_4='=== 安裝 Homebrew ==='
            ;;
        brew_present)
            MSG_1='Homebrew is already installed'
            MSG_2='Homebrew 已安装'
            MSG_3='Homebrew уже установлен'
            MSG_4='Homebrew 已安裝'
            ;;
        brew_download_fail)
            MSG_1='Failed to download the Homebrew install script.'
            MSG_2='下载 Homebrew 安装脚本失败。'
            MSG_3='Не удалось скачать установочный скрипт Homebrew.'
            MSG_4='下載 Homebrew 安裝腳本失敗。'
            ;;
        brew_mirror)
            MSG_1='The official address is unavailable. Using the mirror: %s'
            MSG_2='官方地址不可用，改用镜像：%s'
            MSG_3='Официальный адрес недоступен. Используется зеркало: %s'
            MSG_4='官方位址不可用，改用鏡像：%s'
            ;;
        brew_empty)
            MSG_1='The Homebrew install script is empty.'
            MSG_2='Homebrew 安装脚本为空。'
            MSG_3='Установочный скрипт Homebrew пуст.'
            MSG_4='Homebrew 安裝腳本為空。'
            ;;
        brew_install_fail)
            MSG_1='Homebrew installation failed.'
            MSG_2='Homebrew 安装失败。'
            MSG_3='Установка Homebrew не удалась.'
            MSG_4='Homebrew 安裝失敗。'
            ;;
        brew_missing)
            MSG_1='%s was not found after installation.'
            MSG_2='安装后未找到 %s。'
            MSG_3='После установки не найден %s.'
            MSG_4='安裝後找不到 %s。'
            ;;
        brew_shellenv)
            MSG_1='brew shellenv did not set HOMEBREW_PREFIX.'
            MSG_2='brew shellenv 未设置 HOMEBREW_PREFIX。'
            MSG_3='brew shellenv не задал HOMEBREW_PREFIX.'
            MSG_4='brew shellenv 未設定 HOMEBREW_PREFIX。'
            ;;
        # ---- 步骤：基础工具链 ----
        pkg_step)
            MSG_1='=== Installing development tools ==='
            MSG_2='=== 安装开发工具 ==='
            MSG_3='=== Установка средств разработки ==='
            MSG_4='=== 安裝開發工具 ==='
            ;;
        pkg_fail)
            MSG_1='brew failed to install the development tools.'
            MSG_2='brew 安装开发工具失败。'
            MSG_3='brew не смог установить средства разработки.'
            MSG_4='brew 安裝開發工具失敗。'
            ;;
        python_series)
            MSG_1='Could not identify the Homebrew Python version: %s'
            MSG_2='无法识别 Homebrew Python 版本：%s'
            MSG_3='Не удалось определить версию Python из Homebrew: %s'
            MSG_4='無法識別 Homebrew Python 版本：%s'
            ;;
        vscode_manual)
            MSG_1='A manually installed VS Code is already present and was left unchanged'
            MSG_2='已存在手动安装的 VS Code，保留原样'
            MSG_3='VS Code уже установлен вручную и оставлен без изменений'
            MSG_4='已存在手動安裝的 VS Code，保留原樣'
            ;;
        vscode_fail)
            MSG_1='VS Code installation failed.'
            MSG_2='VS Code 安装失败。'
            MSG_3='Установка VS Code не удалась.'
            MSG_4='VS Code 安裝失敗。'
            ;;
        rust_step)
            MSG_1='=== Installing Rust stable ==='
            MSG_2='=== 安装 Rust stable ==='
            MSG_3='=== Установка Rust stable ==='
            MSG_4='=== 安裝 Rust stable ==='
            ;;
        rust_fail)
            MSG_1='Rust stable installation failed.'
            MSG_2='Rust stable 安装失败。'
            MSG_3='Установка Rust stable не удалась.'
            MSG_4='Rust stable 安裝失敗。'
            ;;
        node_step)
            MSG_1='=== Installing the latest Node LTS ==='
            MSG_2='=== 安装 Node 最新 LTS ==='
            MSG_3='=== Установка последней Node LTS ==='
            MSG_4='=== 安裝 Node 最新 LTS ==='
            ;;
        node_fail)
            MSG_1='Node LTS installation failed.'
            MSG_2='Node LTS 安装失败。'
            MSG_3='Установка Node LTS не удалась.'
            MSG_4='Node LTS 安裝失敗。'
            ;;
        venv_step)
            MSG_1='=== Creating the user Python environment: %s ==='
            MSG_2='=== 创建用户独立 Python 环境：%s ==='
            MSG_3='=== Создание пользовательской среды Python: %s ==='
            MSG_4='=== 建立使用者獨立 Python 環境：%s ==='
            ;;
        venv_not)
            MSG_1='%s already exists and is not a virtual environment.'
            MSG_2='%s 已存在且不是虚拟环境。'
            MSG_3='%s уже существует и не является виртуальной средой.'
            MSG_4='%s 已存在且不是虛擬環境。'
            ;;
        venv_broken)
            MSG_1='%s is damaged. Move it aside and run the script again.'
            MSG_2='%s 已损坏，请移走后重跑。'
            MSG_3='%s повреждена. Уберите её и запустите скрипт снова.'
            MSG_4='%s 已損壞，請移走後重新執行。'
            ;;
        venv_kept)
            MSG_1='The virtual environment already exists and was kept'
            MSG_2='虚拟环境已存在，保留'
            MSG_3='Виртуальная среда уже существует и сохранена'
            MSG_4='虛擬環境已存在，保留'
            ;;
        venv_fail)
            MSG_1='Failed to create the Python virtual environment.'
            MSG_2='创建 Python 虚拟环境失败。'
            MSG_3='Не удалось создать виртуальную среду Python.'
            MSG_4='建立 Python 虛擬環境失敗。'
            ;;
        # ---- 步骤：可选工具 ----
        comp_step)
            MSG_1='=== Installing optional tools: %s ==='
            MSG_2='=== 安装可选工具：%s ==='
            MSG_3='=== Установка дополнительных инструментов: %s ==='
            MSG_4='=== 安裝可選工具：%s ==='
            ;;
        comp_fail)
            MSG_1='Failed to install: %s'
            MSG_2='安装失败：%s'
            MSG_3='Не удалось установить: %s'
            MSG_4='安裝失敗：%s'
            ;;
        docker_desktop)
            MSG_1='Docker Desktop is installed. Skipping container to avoid conflicts.'
            MSG_2='已安装 Docker Desktop，为避免冲突跳过 container。'
            MSG_3='Установлен Docker Desktop. Пункт container пропущен, чтобы избежать конфликтов.'
            MSG_4='已安裝 Docker Desktop，為避免衝突跳過 container。'
            ;;
        jdk_manual)
            MSG_1='A manually installed JDK is already present and was left unchanged: %s'
            MSG_2='已存在手动安装的 JDK，保留原样：%s'
            MSG_3='JDK уже установлен вручную и оставлен без изменений: %s'
            MSG_4='已存在手動安裝的 JDK，保留原樣：%s'
            ;;
        jdk_missing)
            MSG_1='JDK not found after installation: %s'
            MSG_2='安装后未找到 JDK：%s'
            MSG_3='После установки не найден JDK: %s'
            MSG_4='安裝後找不到 JDK：%s'
            ;;
        path_kept)
            MSG_1='%s already exists and was left unchanged'
            MSG_2='%s 已存在，保留原样'
            MSG_3='%s уже существует и оставлен без изменений'
            MSG_4='%s 已存在，保留原樣'
            ;;
        # ---- 步骤：完整 Xcode ----
        xcode_step)
            MSG_1='=== Installing Xcode from %s ==='
            MSG_2='=== 从 %s 安装 Xcode ==='
            MSG_3='=== Установка Xcode из %s ==='
            MSG_4='=== 從 %s 安裝 Xcode ==='
            ;;
        xcode_sig)
            MSG_1='The .xip is not signed by Apple: %s'
            MSG_2='该 .xip 不是 Apple 签名：%s'
            MSG_3='Файл .xip не подписан Apple: %s'
            MSG_4='該 .xip 不是 Apple 簽署：%s'
            ;;
        xcode_expand)
            MSG_1='Expanding the archive. This usually takes 10-30 minutes.'
            MSG_2='正在解压，通常需要 10-30 分钟。'
            MSG_3='Распаковка архива. Обычно это занимает 10-30 минут.'
            MSG_4='正在解壓縮，通常需要 10-30 分鐘。'
            ;;
        xcode_no_app)
            MSG_1='No Xcode application was found in the archive.'
            MSG_2='归档中未找到 Xcode 应用。'
            MSG_3='В архиве не найдено приложение Xcode.'
            MSG_4='封存檔中找不到 Xcode 應用程式。'
            ;;
        xcode_present)
            MSG_1='Xcode %s is already installed at %s. The expanded copy was discarded.'
            MSG_2='Xcode %s 已安装在 %s，丢弃本次解压的副本。'
            MSG_3='Xcode %s уже установлен в %s. Распакованная копия удалена.'
            MSG_4='Xcode %s 已安裝在 %s，捨棄本次解壓縮的副本。'
            ;;
        xcode_already)
            MSG_1='Xcode %s is already installed at %s. Skipping.'
            MSG_2='Xcode %s 已安装在 %s，跳过。'
            MSG_3='Xcode %s уже установлен в %s. Пропуск.'
            MSG_4='Xcode %s 已安裝在 %s，跳過。'
            ;;
        xcode_installed)
            MSG_1='Installed Xcode %s at %s'
            MSG_2='已安装 Xcode %s 到 %s'
            MSG_3='Xcode %s установлен в %s'
            MSG_4='已安裝 Xcode %s 到 %s'
            ;;
        xcode_exists)
            MSG_1='%s already exists and was not replaced.'
            MSG_2='%s 已存在，未替换。'
            MSG_3='%s уже существует и не заменён.'
            MSG_4='%s 已存在，未替換。'
            ;;
        xcode_fail)
            MSG_1='Xcode setup failed: %s'
            MSG_2='Xcode 配置失败：%s'
            MSG_3='Настройка Xcode не удалась: %s'
            MSG_4='Xcode 設定失敗：%s'
            ;;
        # ---- 步骤：shell 环境 ----
        profile_step)
            MSG_1='=== Writing the shell environment ==='
            MSG_2='=== 写入 shell 环境 ==='
            MSG_3='=== Запись окружения оболочки ==='
            MSG_4='=== 寫入 shell 環境 ==='
            ;;
        profile_syntax)
            MSG_1='The merged %s has a syntax error and was not written.'
            MSG_2='合并后的 %s 有语法错误，未写入。'
            MSG_3='В объединённом %s есть синтаксическая ошибка, файл не записан.'
            MSG_4='合併後的 %s 有語法錯誤，未寫入。'
            ;;
        backup_exists)
            MSG_1='Backup already exists: %s'
            MSG_2='备份已存在：%s'
            MSG_3='Резервная копия уже существует: %s'
            MSG_4='備份已存在：%s'
            ;;
        backup_fail)
            MSG_1='Backup verification failed: %s'
            MSG_2='备份校验失败：%s'
            MSG_3='Проверка резервной копии не удалась: %s'
            MSG_4='備份校驗失敗：%s'
            ;;
        backed_up)
            MSG_1='Backed up to %s'
            MSG_2='已备份到 %s'
            MSG_3='Резервная копия сохранена в %s'
            MSG_4='已備份到 %s'
            ;;
        unchanged)
            MSG_1='%s does not need an update'
            MSG_2='%s 无需更新'
            MSG_3='%s не требует обновления'
            MSG_4='%s 無需更新'
            ;;
        updated)
            MSG_1='Updated %s'
            MSG_2='已更新 %s'
            MSG_3='Обновлён %s'
            MSG_4='已更新 %s'
            ;;
        cargo_kept)
            MSG_1='%s already has a crates source configuration and was not rewritten'
            MSG_2='%s 已有 crates 源配置，未改写'
            MSG_3='В %s уже задан источник crates, файл не изменён'
            MSG_4='%s 已有 crates 來源設定，未改寫'
            ;;
        removed)
            MSG_1='Removed %s'
            MSG_2='已移除 %s'
            MSG_3='Удалён %s'
            MSG_4='已移除 %s'
            ;;
        comment_python)
            MSG_1='# Python: Homebrew interpreter. User virtual environment: source ~/.venvs/python%s/bin/activate (not activated automatically).'
            MSG_2='# Python：Homebrew 解释器。用户虚拟环境：source ~/.venvs/python%s/bin/activate（不自动激活）'
            MSG_3='# Python: интерпретатор Homebrew. Виртуальная среда пользователя: source ~/.venvs/python%s/bin/activate (не активируется автоматически).'
            MSG_4='# Python：Homebrew 直譯器。使用者虛擬環境：source ~/.venvs/python%s/bin/activate（不自動啟用）'
            ;;
        # ---- 校验与结束 ----
        verify_step)
            MSG_1='=== Verifying ==='
            MSG_2='=== 校验 ==='
            MSG_3='=== Проверка ==='
            MSG_4='=== 校驗 ==='
            ;;
        vscode_missing)
            MSG_1='%s was not found.'
            MSG_2='未找到 %s。'
            MSG_3='Не найден %s.'
            MSG_4='找不到 %s。'
            ;;
        verify_fail)
            MSG_1='Environment verification failed. Check the configuration outside the marker blocks in ~/.zshrc and ~/.bash_profile.'
            MSG_2='环境校验失败，请检查 ~/.zshrc 与 ~/.bash_profile 中块外的配置是否冲突。'
            MSG_3='Проверка среды не удалась. Проверьте настройки вне блоков маркеров в ~/.zshrc и ~/.bash_profile.'
            MSG_4='環境校驗失敗，請檢查 ~/.zshrc 與 ~/.bash_profile 中區塊外的設定是否衝突。'
            ;;
        verify_load)
            MSG_1='Verification failed: could not load ~/.zshrc'
            MSG_2='校验失败：无法加载 ~/.zshrc'
            MSG_3='Проверка не удалась: не удалось загрузить ~/.zshrc'
            MSG_4='校驗失敗：無法載入 ~/.zshrc'
            ;;
        verify_item)
            MSG_1='Verification failed: %s'
            MSG_2='校验失败：%s'
            MSG_3='Проверка не удалась: %s'
            MSG_4='校驗失敗：%s'
            ;;
        verify_node_lts)
            MSG_1='Verification failed: the default Node version is not LTS'
            MSG_2='校验失败：node 默认版本不是 LTS'
            MSG_3='Проверка не удалась: версия Node по умолчанию не LTS'
            MSG_4='校驗失敗：node 預設版本不是 LTS'
            ;;
        verify_venv_on)
            MSG_1='Verification failed: the shell entered a Python virtual environment by default'
            MSG_2='校验失败：默认进入了 Python 虚拟环境'
            MSG_3='Проверка не удалась: оболочка по умолчанию вошла в виртуальную среду Python'
            MSG_4='校驗失敗：預設進入了 Python 虛擬環境'
            ;;
        verify_python_venv)
            MSG_1='Verification failed: python3 entered a virtual environment'
            MSG_2='校验失败：python3 进入了虚拟环境'
            MSG_3='Проверка не удалась: python3 вошёл в виртуальную среду'
            MSG_4='校驗失敗：python3 進入了虛擬環境'
            ;;
        verify_venv)
            MSG_1='Verification failed: Python virtual environment'
            MSG_2='校验失败：python 虚拟环境'
            MSG_3='Проверка не удалась: виртуальная среда Python'
            MSG_4='校驗失敗：python 虛擬環境'
            ;;
        done)
            MSG_1='=== Done ==='
            MSG_2='=== 完成 ==='
            MSG_3='=== Готово ==='
            MSG_4='=== 完成 ==='
            ;;
        done_reopen)
            MSG_1='Quit Terminal (Cmd+Q) and open it again for the changes to take effect.'
            MSG_2='请退出终端（Cmd+Q）后重新打开，配置即生效。'
            MSG_3='Закройте Терминал (Cmd+Q) и откройте снова, чтобы изменения вступили в силу.'
            MSG_4='請結束終端機（Cmd+Q）後重新開啟，設定即生效。'
            ;;
        done_venv)
            MSG_1='Python virtual environment: source %s/bin/activate (leave with deactivate)'
            MSG_2='Python 虚拟环境：source %s/bin/activate（deactivate 退出）'
            MSG_3='Виртуальная среда Python: source %s/bin/activate (выход — deactivate)'
            MSG_4='Python 虛擬環境：source %s/bin/activate（deactivate 離開）'
            ;;
        done_log)
            MSG_1='Log: %s'
            MSG_2='日志：%s'
            MSG_3='Журнал: %s'
            MSG_4='記錄檔：%s'
            ;;
        done_backup)
            MSG_1='Changed shell files were backed up as <file>.bak-<time>.'
            MSG_2='改动过的 shell 配置已备份为 <原文件>.bak-<时间>。'
            MSG_3='Изменённые файлы оболочки сохранены как <файл>.bak-<время>.'
            MSG_4='變更過的 shell 設定已備份為 <原檔案>.bak-<時間>。'
            ;;
        done_selfdel)
            MSG_1='This script has deleted itself.'
            MSG_2='脚本已自删。'
            MSG_3='Скрипт удалил себя.'
            MSG_4='腳本已自行刪除。'
            ;;
        done_kept)
            MSG_1='The script is inside a git work tree and was kept.'
            MSG_2='脚本位于 git 工作区内，未删除。'
            MSG_3='Скрипт находится в рабочем дереве git и сохранён.'
            MSG_4='腳本位於 git 工作區內，未刪除。'
            ;;
        hint_colima)
            MSG_1='Containers: run colima start once before using docker.'
            MSG_2='容器：首次使用 docker 前先执行 colima start。'
            MSG_3='Контейнеры: перед первым использованием docker выполните colima start.'
            MSG_4='容器：首次使用 docker 前先執行 colima start。'
            ;;
        *)
            echo "missing text: $1" >&2
            exit 1
            ;;
    esac
}

# msg_text <键> [参数...]：按当前语言输出一行；未选语言时用英语。
msg_text() {
    local key="$1" text
    shift
    msg_define "${key}"
    case "${OPT_LANG}" in
        2) text="${MSG_2}" ;;
        3) text="${MSG_3}" ;;
        4) text="${MSG_4}" ;;
        *) text="${MSG_1}" ;;
    esac
    # shellcheck disable=SC2059
    printf -- "${text}\n" "$@"
}

# msg_all <键> [参数...]：语言未定时四种语言各输出一行。
msg_all() {
    local key="$1" text
    shift
    msg_define "${key}"
    for text in "${MSG_1}" "${MSG_2}" "${MSG_3}" "${MSG_4}"; do
        # shellcheck disable=SC2059
        printf -- "${text}\n" "$@"
    done
}

# =============================================================================
# 4. 基础库 lib_*
# =============================================================================
# ---- 输出与退出 ----
# 运行期错误：当前语言，退出码 1。
lib_die() {
    echo "[ERROR] $(msg_text "$@")" >&2
    exit 1
}

# 参数错误：退出码 2。已由 --lang 指定语言时只用该语言，否则四种语言都输出。
lib_die_usage() {
    if [[ -n "${OPT_LANG}" ]]; then
        echo "[ERROR] $(msg_text "$@")" >&2
    else
        msg_all "$@" | sed 's/^/[ERROR] /' >&2
    fi
    exit 2
}

# ---- 退出清理 ----
# 按创建的逆序回收运行期资源；失败时指出日志位置；最后等 tee 写完。
lib_cleanup() {
    local rc=$? i=0 title
    if [[ -n "${STATE_TUI}" ]]; then
        printf '\033[?25h\033[?1049l'
        stty sane 2>/dev/null || true
    fi
    if [[ -n "${STATE_CLT_PENDING}" ]]; then
        sudo -n /bin/rm -f "${CONF_CLT_PLACEHOLDER}" 2>/dev/null || true
    fi
    if [[ -n "${STATE_XCODE_TMP}" && -d "${STATE_XCODE_TMP}" ]]; then
        rm -rf -- "${STATE_XCODE_TMP}" || true
    fi
    if [[ -n "${STATE_TMP_FILE}" ]]; then
        rm -f -- "${STATE_TMP_FILE}"
    fi
    if [[ -n "${STATE_WORK_DIR}" && -d "${STATE_WORK_DIR}" ]]; then
        rm -rf -- "${STATE_WORK_DIR}"
    fi
    lib_sudo_end
    if [[ "${rc}" -ne 0 && -n "${STATE_LOG}" ]]; then
        if [[ -n "${STATE_STEP_TITLE}" ]]; then
            title="${STATE_STEP_TITLE#=== }"
            echo "[ERROR] $(msg_text fail_step "${title% ===}")" >&2
        fi
        echo "[ERROR] $(msg_text fail_log "${STATE_LOG}")" >&2
        if [[ -n "${STATE_RERUN}" ]]; then
            echo "[ERROR] $(msg_text fail_rerun "${STATE_RERUN}")" >&2
        fi
        if [[ "${OPT_CN_MIRROR}" != 1 ]]; then
            echo "[ERROR] $(msg_text hint_cn_mirror)" >&2
        fi
    fi
    # Bash 3.2 不能 wait 进程替换，关闭管道后最多轮询 3 秒。
    if [[ -n "${STATE_LOG_PID}" ]]; then
        exec >&- 2>&-
        while [[ "${i}" -lt 30 ]] && kill -0 "${STATE_LOG_PID}" 2>/dev/null; do
            sleep 0.1
            i=$((i + 1))
        done
    fi
    return "${rc}"
}

lib_install_traps() {
    trap lib_cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
}

# ---- 提权 ----
# 首次提权后在后台每 50 秒续期，避免 brew、pkg、Xcode 等长任务中途再要密码。
lib_sudo() {
    if [[ -n "${STATE_SUDO_PID}" ]] && sudo -n true 2>/dev/null; then
        return 0
    fi
    if ! sudo -n true 2>/dev/null; then
        msg_text sudo_why
    fi
    sudo -v || lib_die sudo_fail
    if ! sudo -n true 2>/dev/null; then
        msg_text sudo_nocache
    fi
    if [[ -z "${STATE_SUDO_PID}" ]] || ! kill -0 "${STATE_SUDO_PID}" 2>/dev/null; then
        (
            while kill -0 "$$" 2>/dev/null; do
                sudo -n -v 2>/dev/null || exit 0
                sleep 50
            done
        ) >/dev/null 2>&1 </dev/null &
        STATE_SUDO_PID=$!
    fi
}

# 需要 root 的步骤结束后调用（退出时也会调用）：停止续期并作废缓存的凭证。
lib_sudo_end() {
    if [[ -n "${STATE_SUDO_PID}" ]]; then
        kill "${STATE_SUDO_PID}" 2>/dev/null || true
        STATE_SUDO_PID=""
        sudo -k 2>/dev/null || true
    fi
}

# ---- 进度 ----
# lib_elapsed：自开始以来的 分:秒。
lib_elapsed() {
    printf '%d:%02d' $((SECONDS / 60)) $((SECONDS % 60))
}

# lib_title <键> [参数...]：步骤标题，带「[序号/总数 用时]」前缀，并记下当前步骤供失败时提示。
lib_title() {
    STATE_STEP_NO=$((STATE_STEP_NO + 1))
    STATE_STEP_TITLE=$(msg_text "$@")
    printf '[%d/%d %s] %s\n' "${STATE_STEP_NO}" "${STATE_STEP_TOTAL}" "$(lib_elapsed)" "${STATE_STEP_TITLE}"
}

# lib_wait_pid <进程号>：等待后台任务结束，每分钟提示一次仍在进行；返回该任务的退出码。
lib_wait_pid() {
    local pid="$1" waited=0
    while kill -0 "${pid}" 2>/dev/null; do
        sleep 5
        waited=$((waited + 5))
        if [[ $((waited % 60)) -eq 0 ]]; then
            msg_text still_working "$(lib_elapsed)"
        fi
    done
    wait "${pid}"
}

# ---- 日志 ----
# 交互问答之后调用：此后输出同时写终端和日志。
lib_log_start() {
    local dir="${HOME}/${CONF_LOG_SUBDIR}"
    mkdir -p "${dir}"
    STATE_LOG="${dir}/setup-$(date +%Y%m%d-%H%M%S).log"
    exec > >(tee -a "${STATE_LOG}") 2>&1
    STATE_LOG_PID=$!
    msg_text log_file "${STATE_LOG}"
}

# ---- 下载 ----
# lib_download <url> <文件>：只走 HTTPS，含重定向。
lib_download() {
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --retry 2 --connect-timeout 15 --max-time 120 "$1" -o "$2"
}

# ---- 镜像 ----
# lib_mirror_apply：按 OPT_CN_MIRROR 导出或撤掉 CONF_CN_MIRRORS 中的环境变量。
lib_mirror_apply() {
    local line name value
    while IFS= read -r line; do
        [[ -n "${line}" ]] || continue
        name="${line%%=*}"
        value="${line#*=}"
        if [[ "${OPT_CN_MIRROR}" == 1 ]]; then
            export "${name}=${value}"
        elif [[ "$(printenv "${name}" || true)" == "${value}" ]]; then
            unset "${name}"
        fi
    done <<<"${CONF_CN_MIRRORS}"
}

# lib_mirror_exports：启用镜像时输出 export 行，供写入 shell 环境。
lib_mirror_exports() {
    local line
    [[ "${OPT_CN_MIRROR}" == 1 ]] || return 0
    while IFS= read -r line; do
        [[ -n "${line}" ]] || continue
        echo "export ${line%%=*}=\"${line#*=}\""
    done <<<"${CONF_CN_MIRRORS}"
}

# ---- 标记块读写 ----
# 脚本只改写 CONF_BLOCK_BEGIN 与 CONF_BLOCK_END 之间的内容，块外的用户配置保留。

# lib_block_check <文件>：拒绝符号链接、不可读写的文件，以及不成对或重复的标记块。
lib_block_check() {
    local file="$1"
    [[ ! -L "${file}" ]] || lib_die symlink "${file}"
    [[ -e "${file}" ]] || return 0
    [[ -f "${file}" && -r "${file}" && -w "${file}" ]] || lib_die not_file "${file}"
    awk -v b="${CONF_BLOCK_BEGIN}" -v e="${CONF_BLOCK_END}" '
        $0 == b { begins++; if (inside) bad = 1; inside = 1 }
        $0 == e { ends++; if (!inside) bad = 1; inside = 0 }
        END { exit (bad || inside || begins != ends || begins > 1) }
    ' "${file}" || lib_die bad_block "${file}"
}

# lib_block_has <文件>：文件中已有标记块。
lib_block_has() {
    [[ -f "$1" ]] && grep -qxF -- "${CONF_BLOCK_BEGIN}" "$1"
}

# lib_block_outside <文件>：输出标记块以外的内容。
lib_block_outside() {
    [[ -f "$1" ]] || return 0
    awk -v b="${CONF_BLOCK_BEGIN}" -v e="${CONF_BLOCK_END}" '
        $0 == b { inside = 1; next }
        $0 == e { inside = 0; next }
        !inside { print }
    ' "$1"
}

# lib_block_inside <文件>：输出标记块内的内容。
lib_block_inside() {
    [[ -f "$1" ]] || return 0
    awk -v b="${CONF_BLOCK_BEGIN}" -v e="${CONF_BLOCK_END}" '
        $0 == b { inside = 1; next }
        $0 == e { inside = 0; next }
        inside { print }
    ' "$1"
}

# lib_block_merge <文件> <块文件> <head|tail> <输出>：
#   已有标记块则原位替换（块文件为空即删除旧块）；没有则按 head/tail 放到文件开头或末尾。
lib_block_merge() {
    local file="$1" block="$2" placement="$3" out="$4"
    if [[ ! -f "${file}" ]]; then
        cat "${block}" >"${out}"
    elif lib_block_has "${file}"; then
        MACOS_SETUP_BLOCK_FILE="${block}" awk -v b="${CONF_BLOCK_BEGIN}" -v e="${CONF_BLOCK_END}" '
            BEGIN { block = ENVIRON["MACOS_SETUP_BLOCK_FILE"] }
            $0 == b { while ((getline line < block) > 0) print line; close(block); inside = 1; next }
            $0 == e { inside = 0; next }
            !inside { print }
        ' "${file}" >"${out}"
    elif [[ ! -s "${block}" ]]; then
        cat "${file}" >"${out}"
    elif [[ "${placement}" == tail ]]; then
        { cat "${file}"; printf '\n'; cat "${block}"; } >"${out}"
    else
        { cat "${block}"; echo; cat "${file}"; } >"${out}"
    fi
}

# lib_block_write <文件> <块文件> <head|tail> <zsh|none>：
#   合并后无变化则不动；有变化先按需做 zsh 语法检查、备份原文件，再原子替换；
#   合并结果为空则删除原文件（仅可能发生在 cargo 配置）。
lib_block_write() {
    local file="$1" block="$2" placement="$3" syntax="$4" backup
    STATE_TMP_FILE=$(mktemp "${file}.tmp.XXXXXX")
    if [[ -f "${file}" ]]; then
        cp -p "${file}" "${STATE_TMP_FILE}"
    else
        chmod 644 "${STATE_TMP_FILE}"
    fi
    lib_block_merge "${file}" "${block}" "${placement}" "${STATE_TMP_FILE}"

    if [[ ! -f "${file}" && ! -s "${STATE_TMP_FILE}" ]]; then
        rm -f -- "${STATE_TMP_FILE}"
        STATE_TMP_FILE=""
        return 0
    fi
    if [[ -f "${file}" ]] && cmp -s "${file}" "${STATE_TMP_FILE}"; then
        rm -f -- "${STATE_TMP_FILE}"
        STATE_TMP_FILE=""
        msg_text unchanged "${file}"
        return 0
    fi
    if [[ "${syntax}" == zsh ]]; then
        /bin/zsh -n "${STATE_TMP_FILE}" || lib_die profile_syntax "${file}"
    fi
    if [[ -f "${file}" ]]; then
        backup="${file}.bak-$(date +%Y%m%d-%H%M%S)"
        [[ ! -e "${backup}" ]] || lib_die backup_exists "${backup}"
        cp -p "${file}" "${backup}"
        cmp -s "${file}" "${backup}" || lib_die backup_fail "${backup}"
        msg_text backed_up "${backup}"
    fi
    if [[ ! -s "${STATE_TMP_FILE}" ]]; then
        rm -f -- "${file}" "${STATE_TMP_FILE}"
        STATE_TMP_FILE=""
        msg_text removed "${file}"
        return 0
    fi
    mv -f -- "${STATE_TMP_FILE}" "${file}"
    STATE_TMP_FILE=""
    msg_text updated "${file}"
}

# =============================================================================
# 5. 组件 comp_*
# =============================================================================
# comp_define <项>：写入该项的全部定义。说明文字在文案表的 item_<项>（连字符写作下划线）。
# 新增一项：在 CONF_COMPONENTS 加名字，在这里加一段定义，在文案表加 item_<项>；
# 需要时再加钩子 comp_pre_<项>（返回 1 跳过）/ comp_post_<项> / comp_profile_<项>。
#   COMP_GROUP     cli 命令行工具 | env 开发环境，决定对话框中的分组
#   COMP_DEFAULT   1 = 默认勾选，直接回车就会安装；改动时同步文件头和 README
#   COMP_ALIASES   --with 可用的其他名称
#   COMP_FORMULAE  brew formula
#   COMP_CASKS     brew cask（需要 sudo 时统一提权）
#   COMP_COMMANDS  校验时必须能在 PATH 中找到的命令
#   COMP_CHECK     校验时在已加载 ~/.zshrc 的 zsh 中执行的检查，返回 0 为通过
#   COMP_DISK_GB   预估占用磁盘，计入 check_disk
comp_define() {
    COMP_GROUP=cli COMP_DEFAULT=0 COMP_ALIASES="" COMP_FORMULAE="$1" COMP_CASKS=""
    COMP_COMMANDS="$1" COMP_CHECK="" COMP_DISK_GB=0
    case "$1" in
        # ---- 命令行工具：默认勾选 ----
        git)
            COMP_DEFAULT=1
            COMP_CHECK='[[ "$(command -v git)" -ef "$HOMEBREW_PREFIX/bin/git" ]] && git --version'
            ;;
        wget|jq|tree)
            COMP_DEFAULT=1
            ;;
        ripgrep)
            COMP_DEFAULT=1
            COMP_ALIASES="rg"
            COMP_COMMANDS="rg"
            ;;
        # ---- 命令行工具：默认不勾 ----
        git-lfs)
            COMP_CHECK='git lfs version'
            ;;
        yq|fd|fzf|htop|tmux|gh)
            ;;
        gnupg)
            COMP_ALIASES="gpg"
            COMP_COMMANDS="gpg"
            ;;
        # ---- 开发环境：默认不勾 ----
        java)
            COMP_GROUP=env
            COMP_FORMULAE="maven gradle"
            COMP_CASKS="${CONF_JDK_CASK}"
            COMP_COMMANDS="java mvn gradle"
            COMP_CHECK='[[ -x "$JAVA_HOME/bin/java" ]] && "$JAVA_HOME/bin/java" -version && mvn -v'
            COMP_DISK_GB=1
            ;;
        container)
            COMP_GROUP=env
            COMP_ALIASES="docker"
            COMP_FORMULAE="colima docker docker-compose docker-buildx"
            COMP_COMMANDS="colima docker"
            COMP_CHECK='docker compose version && docker buildx version'
            COMP_DISK_GB=2
            ;;
        db)
            COMP_GROUP=env
            COMP_FORMULAE="mysql-client libpq redis"
            COMP_COMMANDS="mysql psql redis-cli"
            COMP_CHECK='mysql --version && psql --version && redis-cli --version'
            COMP_DISK_GB=1
            ;;
        k8s)
            COMP_GROUP=env
            COMP_FORMULAE="kubernetes-cli helm k9s"
            COMP_COMMANDS="kubectl helm k9s"
            COMP_CHECK='kubectl version --client && helm version --short'
            COMP_DISK_GB=1
            ;;
        pytools)
            COMP_GROUP=env
            COMP_FORMULAE="uv pipx"
            COMP_COMMANDS="uv pipx"
            COMP_CHECK='uv --version && pipx --version'
            COMP_DISK_GB=1
            ;;
        cross)
            COMP_GROUP=env
            COMP_ALIASES="mingw mingw-w64 musl musl-cross"
            COMP_FORMULAE="mingw-w64 ${CONF_MUSL_CROSS_FORMULA}"
            COMP_COMMANDS="x86_64-w64-mingw32-gcc x86_64-linux-musl-gcc aarch64-linux-musl-gcc"
            COMP_CHECK='x86_64-w64-mingw32-gcc --version && x86_64-linux-musl-gcc --version && aarch64-linux-musl-gcc --version'
            COMP_DISK_GB=3
            ;;
        *)
            echo "missing component: $1" >&2
            exit 1
            ;;
    esac
}

# comp_hook <钩子> <项>：输出钩子函数名（连字符换成下划线）；未定义返回 1。
comp_hook() {
    local name="comp_$1_${2//-/_}"
    declare -F "${name}" >/dev/null || return 1
    echo "${name}"
}

# comp_desc <项>：当前语言的说明。
comp_desc() {
    local key="item_${1//-/_}"
    msg_text "${key}"
}

# comp_defaults：默认勾选的项。
comp_defaults() {
    local c out=""
    for c in ${CONF_COMPONENTS}; do
        comp_define "${c}"
        if [[ "${COMP_DEFAULT}" == 1 ]]; then
            out="${out:+${out} }${c}"
        fi
    done
    echo "${out}"
}

# comp_resolve <名称>：输出对应的项；default/all/none 为集合；无法识别返回 1。
comp_resolve() {
    local token="$1" c alias
    case "${token}" in
        default|defaults) comp_defaults; return 0 ;;
        all) echo "${CONF_COMPONENTS}"; return 0 ;;
        none) return 0 ;;
    esac
    for c in ${CONF_COMPONENTS}; do
        [[ "${token}" == "${c}" ]] && { echo "${c}"; return 0; }
        comp_define "${c}"
        for alias in ${COMP_ALIASES}; do
            [[ "${token}" == "${alias}" ]] && { echo "${c}"; return 0; }
        done
    done
    return 1
}

# comp_parse_list <列表>：空格或逗号分隔，按 CONF_COMPONENTS 顺序去重写入 OPT_COMPONENTS。
comp_parse_list() {
    local input="${1//,/ }" picked=" " token names
    local -a tokens=()
    read -r -a tokens <<<"${input}" || true
    for token in ${tokens[@]+"${tokens[@]}"}; do
        if ! names=$(comp_resolve "${token}"); then
            STATE_BAD_TOKEN="${token}"
            return 1
        fi
        picked="${picked}${names} "
    done
    OPT_COMPONENTS=$(comp_ordered "${picked}")
}

# comp_ordered <集合>：按 CONF_COMPONENTS 顺序输出集合中的项。
comp_ordered() {
    local set=" $1 " c out=""
    for c in ${CONF_COMPONENTS}; do
        if [[ "${set}" == *" ${c} "* ]]; then
            out="${out:+${out} }${c}"
        fi
    done
    echo "${out}"
}

# comp_disk_gb：所选项预估占用之和。
comp_disk_gb() {
    local c sum=0
    for c in ${OPT_COMPONENTS}; do
        comp_define "${c}"
        sum=$((sum + COMP_DISK_GB))
    done
    echo "${sum}"
}

# comp_install_selected：逐项执行 pre 钩子（可跳过或调整），汇总后一次装 cask、一次装 formula，再执行 post 钩子。
comp_install_selected() {
    local c hook formulae="" casks="" installing=""
    [[ -n "${OPT_COMPONENTS}" ]] || return 0
    lib_title comp_step "${OPT_COMPONENTS}"
    for c in ${OPT_COMPONENTS}; do
        comp_define "${c}"
        if hook=$(comp_hook pre "${c}") && ! "${hook}"; then
            continue
        fi
        formulae="${formulae} ${COMP_FORMULAE}"
        casks="${casks} ${COMP_CASKS}"
        installing="${installing:+${installing} }${c}"
    done
    if [[ -n "${casks// /}" ]]; then
        lib_sudo
        # shellcheck disable=SC2086
        HOMEBREW_NO_ASK=1 brew install --cask ${casks} || lib_die comp_fail "${casks# }"
    fi
    if [[ -n "${formulae// /}" ]]; then
        # shellcheck disable=SC2086
        HOMEBREW_NO_ASK=1 brew install --formula ${formulae} || lib_die comp_fail "${formulae# }"
    fi
    for c in ${installing}; do
        if hook=$(comp_hook post "${c}"); then
            "${hook}"
        fi
    done
    STATE_DONE_COMPONENTS="${installing}"
}

# ---- 钩子：git-lfs ----
comp_post_git_lfs() {
    "${HOMEBREW_PREFIX}/bin/git-lfs" install --skip-repo || lib_die comp_fail git-lfs
}

# ---- 钩子：java ----
# 同一路径已有手动安装的 JDK 时不经 brew 覆盖。
comp_pre_java() {
    if [[ -d "${CONF_JDK_HOME}" ]] && ! brew list --cask "${CONF_JDK_CASK}" >/dev/null 2>&1; then
        msg_text jdk_manual "${CONF_JDK_HOME}"
        COMP_CASKS=""
    fi
    return 0
}

comp_post_java() {
    [[ -x "${CONF_JDK_HOME}/bin/java" ]] || lib_die jdk_missing "${CONF_JDK_HOME}"
}

comp_profile_java() {
    echo "if [ -d \"${CONF_JDK_HOME}\" ]; then"
    echo "    export JAVA_HOME=\"${CONF_JDK_HOME}\""
    echo "fi"
}

# ---- 钩子：container ----
# 已有 Docker Desktop 时跳过，避免两套 docker CLI 互相覆盖。
comp_pre_container() {
    if [[ -d "/Applications/Docker.app" ]]; then
        msg_text docker_desktop
        return 1
    fi
    return 0
}

# compose、buildx 以 CLI 插件形式链接到 ~/.docker/cli-plugins；已有的同名文件保留。
comp_post_container() {
    local dir="${HOME}/.docker/cli-plugins" plugin target link
    mkdir -p "${dir}"
    for plugin in docker-compose docker-buildx; do
        target="${HOMEBREW_PREFIX}/lib/docker/cli-plugins/${plugin}"
        [[ -x "${target}" ]] || target="${HOMEBREW_PREFIX}/opt/${plugin}/bin/${plugin}"
        link="${dir}/${plugin}"
        if [[ -L "${link}" && "$(readlink "${link}")" == "${target}" ]]; then
            continue
        fi
        if [[ -e "${link}" || -L "${link}" ]]; then
            msg_text path_kept "${link}"
            continue
        fi
        ln -s "${target}" "${link}"
    done
}

# ---- 钩子：db ----
comp_profile_db() {
    local keg
    for keg in mysql-client libpq; do
        echo "if [ -d \"\$HOMEBREW_PREFIX/opt/${keg}/bin\" ]; then"
        echo "    export PATH=\"\$HOMEBREW_PREFIX/opt/${keg}/bin:\$PATH\""
        echo "fi"
    done
}

# ---- 钩子：cross ----
# musl-cross 在第三方 tap：先 tap；Homebrew 有 trust 命令时再信任该 formula，否则无法加载。
# 预编译包从 GitHub Releases 下载，不经 --cn-mirror 的镜像。
comp_pre_cross() {
    local tap="${CONF_MUSL_CROSS_FORMULA%/*}"
    brew tap "${tap}" || lib_die comp_fail "${tap}"
    if brew help trust >/dev/null 2>&1; then
        brew trust --formula "${CONF_MUSL_CROSS_FORMULA}" || lib_die comp_fail "${CONF_MUSL_CROSS_FORMULA}"
    fi
    return 0
}

# ---- 钩子：pytools ----
comp_post_pytools() {
    mkdir -p "${HOME}/.local/bin"
}

comp_profile_pytools() {
    cat <<'EOF'
if [ -d "$HOME/.local/bin" ]; then
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) export PATH="$PATH:$HOME/.local/bin" ;;
    esac
fi
EOF
}

# =============================================================================
# 6. 交互 ui_*
# =============================================================================
ui_lang_valid() {
    case "$1" in
        1|2|3|4) return 0 ;;
        *) return 1 ;;
    esac
}

# 单个 DNS 标签：1-63 位字母、数字、连字符，首尾不能是连字符。
ui_name_valid() {
    [[ "${#1}" -le 63 && "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]
}

# ui_locale_valid <名称>：须为 UTF-8，且在本机 locale -a 中存在。
# 不用 grep -q：提前退出会让 locale 收到 SIGPIPE，在 pipefail 下误判为不存在。
ui_locale_valid() {
    [[ "$1" == *.UTF-8 ]] || return 1
    locale -a 2>/dev/null | grep -xF -- "$1" >/dev/null
}

# ui_choose_locale：未指定 --locale 时沿用上次写入标记块的值，否则用默认值。
ui_choose_locale() {
    local last
    [[ -z "${OPT_LOCALE}" ]] || return 0
    last=$(lib_block_inside "${HOME}/.bash_profile" | sed -n 's/^export LANG=["]*\([^"]*\)["]*$/\1/p' | tail -n 1) || last=""
    if [[ -n "${last}" ]] && ui_locale_valid "${last}"; then
        OPT_LOCALE="${last}"
    else
        OPT_LOCALE="${CONF_DEFAULT_LOCALE}"
    fi
}

ui_print_help() {
    local lang langs="1 2 3 4"
    if [[ -n "${OPT_LANG}" ]]; then
        langs="${OPT_LANG}"
    fi
    for lang in ${langs}; do
        OPT_LANG="${lang}"
        msg_text help_usage "$0"
        msg_text help_lang
        msg_text help_name
        msg_text help_mirror
        msg_text help_with "${CONF_COMPONENTS// /, }" "$(comp_defaults)"
        msg_text help_locale
        msg_text help_xcode
        echo
    done
}

ui_parse_args() {
    local value
    while [[ "$#" -gt 0 ]]; do
        case "$1" in
            -h|--help)
                ui_print_help
                exit 0
                ;;
            --lang|--lang=*)
                [[ -z "${OPT_LANG}" ]] || lib_die_usage dup_lang
                if [[ "$1" == --lang ]]; then
                    shift
                    [[ "$#" -gt 0 ]] || lib_die_usage need_lang
                    value="$1"
                else
                    value="${1#--lang=}"
                fi
                ui_lang_valid "${value}" || lib_die_usage bad_lang "${value}"
                OPT_LANG="${value}"
                ;;
            --cn-mirror)
                [[ -z "${OPT_CN_MIRROR}" ]] || lib_die_usage dup_mirror
                OPT_CN_MIRROR=1
                ;;
            --with|--with=*)
                [[ -z "${OPT_WITH_SET}" ]] || lib_die_usage dup_with
                if [[ "$1" == --with ]]; then
                    shift
                    [[ "$#" -gt 0 ]] || lib_die_usage need_with
                    value="$1"
                else
                    value="${1#--with=}"
                fi
                [[ -n "${value//[ ,]/}" ]] || lib_die_usage need_with
                comp_parse_list "${value}" || lib_die_usage bad_with "${STATE_BAD_TOKEN}"
                OPT_WITH_SET=1
                ;;
            --locale|--locale=*)
                [[ -z "${OPT_LOCALE}" ]] || lib_die_usage dup_locale
                if [[ "$1" == --locale ]]; then
                    shift
                    [[ "$#" -gt 0 ]] || lib_die_usage need_locale
                    value="$1"
                else
                    value="${1#--locale=}"
                fi
                [[ -n "${value}" ]] || lib_die_usage need_locale
                ui_locale_valid "${value}" || lib_die_usage bad_locale "${value}"
                OPT_LOCALE="${value}"
                ;;
            --xcode-xip|--xcode-xip=*)
                [[ -z "${OPT_XCODE_XIP}" ]] || lib_die_usage dup_xcode
                if [[ "$1" == --xcode-xip ]]; then
                    shift
                    [[ "$#" -gt 0 ]] || lib_die_usage need_xcode
                    value="$1"
                else
                    value="${1#--xcode-xip=}"
                fi
                [[ -n "${value}" ]] || lib_die_usage need_xcode
                OPT_XCODE_XIP="${value}"
                ;;
            -*)
                lib_die_usage bad_opt "$1" "$0"
                ;;
            *)
                [[ -z "${OPT_NAME}" ]] || lib_die_usage extra_arg "$0"
                OPT_NAME="$1"
                ;;
        esac
        shift
    done
}

# ui_choose_lang：未指定 --lang 时询问，直接回车使用英语。
ui_choose_lang() {
    local answer
    if [[ -n "${OPT_LANG}" ]]; then
        msg_text lang_set
        return 0
    fi
    if [[ ! -t 0 ]]; then
        OPT_LANG=1
        msg_text lang_noninteractive
        return 0
    fi
    echo "1) English"
    echo "2) 简体中文"
    echo "3) Русский"
    echo "4) 繁體中文"
    msg_all ask_lang
    while true; do
        read -r -p "Language / 语言 / Язык / 語言 [default English / 默认英语: 1]: " answer || answer=""
        if [[ -z "${answer}" ]]; then
            OPT_LANG=1
            break
        fi
        if ui_lang_valid "${answer}"; then
            OPT_LANG="${answer}"
            break
        fi
        msg_all lang_invalid
    done
    msg_text lang_set
}

ui_current_name() {
    scutil --get ComputerName 2>/dev/null || hostname
}

ui_read_name() {
    local current
    current=$(ui_current_name)
    if [[ -n "${OPT_NAME}" ]]; then
        ui_name_valid "${OPT_NAME}" || lib_die name_invalid
        return 0
    fi
    if [[ ! -t 0 ]]; then
        OPT_KEEP_NAME=1
        msg_text keep_name_noninteractive "${current}"
        return 0
    fi
    msg_text current_user "$(id -un)" "${current}"
    msg_text name_default_hint
    while true; do
        read -r -p "$(msg_text name_prompt "${current}")" OPT_NAME || lib_die cancelled
        if [[ -z "${OPT_NAME}" ]]; then
            OPT_KEEP_NAME=1
            msg_text keep_name "${current}"
            return 0
        fi
        if ui_name_valid "${OPT_NAME}"; then
            return 0
        fi
        msg_text name_invalid_keep
    done
}

ui_choose_mirror() {
    local answer
    if [[ "${OPT_CN_MIRROR}" == 1 ]]; then
        msg_text mirror_flag
    elif [[ ! -t 0 ]]; then
        msg_text mirror_noninteractive
    elif lib_block_inside "${HOME}/.bash_profile" | grep -q '^export HOMEBREW_BOTTLE_DOMAIN='; then
        msg_text mirror_hint
        while true; do
            read -r -p "$(msg_text mirror_prompt_keep)" answer || answer=""
            case "${answer}" in
                ""|y|Y|yes|YES)
                    OPT_CN_MIRROR=1
                    msg_text mirror_flag
                    break
                    ;;
                n|N|no|NO)
                    msg_text mirror_official
                    break
                    ;;
                *)
                    msg_text mirror_invalid
                    ;;
            esac
        done
    else
        msg_text mirror_hint
        while true; do
            read -r -p "$(msg_text mirror_prompt)" answer || answer=""
            case "${answer}" in
                ""|n|N|no|NO)
                    msg_text mirror_official
                    break
                    ;;
                y|Y|yes|YES)
                    OPT_CN_MIRROR=1
                    msg_text mirror_flag
                    break
                    ;;
                *)
                    msg_text mirror_invalid
                    ;;
            esac
        done
    fi
    lib_mirror_apply
}

ui_report_components() {
    if [[ -n "${OPT_COMPONENTS}" ]]; then
        msg_text comp_selected "${OPT_COMPONENTS}"
    else
        msg_text comp_none
    fi
}

# ---- 勾选对话框 ----
# UI_IDS / UI_GROUPS / UI_DESCS / UI_SEL：与 CONF_COMPONENTS 同序的项、分组、说明与勾选状态（0/1）。
UI_IDS=()
UI_GROUPS=()
UI_DESCS=()
UI_SEL=()

# 由 OPT_COMPONENTS 载入勾选状态，说明文字只取一次。
ui_checklist_load() {
    local c
    UI_IDS=() UI_GROUPS=() UI_DESCS=() UI_SEL=()
    for c in ${CONF_COMPONENTS}; do
        comp_define "${c}"
        UI_IDS+=("${c}")
        UI_GROUPS+=("${COMP_GROUP}")
        UI_DESCS+=("$(comp_desc "${c}")")
        if [[ " ${OPT_COMPONENTS} " == *" ${c} "* ]]; then
            UI_SEL+=(1)
        else
            UI_SEL+=(0)
        fi
    done
}

ui_checklist_store() {
    local i out=""
    for ((i = 0; i < ${#UI_IDS[@]}; i++)); do
        if [[ "${UI_SEL[i]}" == 1 ]]; then
            out="${out:+${out} }${UI_IDS[i]}"
        fi
    done
    OPT_COMPONENTS="${out}"
}

# ui_checklist_set <default|all|none>：批量设置勾选。
ui_checklist_set() {
    local i defaults=" $(comp_defaults) "
    for ((i = 0; i < ${#UI_IDS[@]}; i++)); do
        case "$1" in
            all) UI_SEL[i]=1 ;;
            none) UI_SEL[i]=0 ;;
            default)
                if [[ "${defaults}" == *" ${UI_IDS[i]} "* ]]; then UI_SEL[i]=1; else UI_SEL[i]=0; fi
                ;;
        esac
    done
}

ui_checklist_toggle() {
    if [[ "${UI_SEL[$1]}" == 1 ]]; then UI_SEL[$1]=0; else UI_SEL[$1]=1; fi
}

# ui_checklist_lines <光标|-1> <编号 0|1>：输出列表，按分组加标题；光标行反色。
ui_checklist_lines() {
    local cur="$1" numbered="$2" i group="" box line
    for ((i = 0; i < ${#UI_IDS[@]}; i++)); do
        if [[ "${UI_GROUPS[i]}" != "${group}" ]]; then
            group="${UI_GROUPS[i]}"
            msg_text "comp_group_${group}"
        fi
        box="[ ]"
        [[ "${UI_SEL[i]}" == 1 ]] && box="[x]"
        if [[ "${numbered}" == 1 ]]; then
            line=$(printf '  %2d) %s %-10s %s' "$((i + 1))" "${box}" "${UI_IDS[i]}" "${UI_DESCS[i]}")
        else
            line=$(printf '  %s %-10s %s' "${box}" "${UI_IDS[i]}" "${UI_DESCS[i]}")
        fi
        if [[ "${i}" == "${cur}" ]]; then
            printf '\033[7m%s\033[0m\n' "${line}"
        else
            printf '%s\n' "${line}"
        fi
    done
}

# 全屏对话框：使用备用屏幕，退出后恢复原画面；中断时由 lib_cleanup 恢复终端。
ui_checklist_tui() {
    local cur=0 n=${#UI_IDS[@]} key rest
    STATE_TUI=1
    printf '\033[?1049h\033[?25l'
    while true; do
        printf '\033[H\033[2J'
        msg_text comp_title
        msg_text comp_default "$(comp_defaults)"
        ui_checklist_lines "${cur}" 0
        printf '%s' "$(msg_text comp_keys)"  # 末行不换行，24 行的窗口也放得下
        IFS= read -rsn1 key || key=""
        case "${key}" in
            $'\033')
                IFS= read -rsn2 -t 1 rest || rest=""
                case "${rest}" in
                    '[A'|'OA') cur=$(( (cur + n - 1) % n )) ;;
                    '[B'|'OB') cur=$(( (cur + 1) % n )) ;;
                esac
                ;;
            k) cur=$(( (cur + n - 1) % n )) ;;
            j) cur=$(( (cur + 1) % n )) ;;
            ' ') ui_checklist_toggle "${cur}" ;;
            d|D) ui_checklist_set default ;;
            a|A) ui_checklist_set all ;;
            n|N) ui_checklist_set none ;;
            '') break ;;
        esac
    done
    printf '\033[?25h\033[?1049l'
    STATE_TUI=""
}

# 退化模式：终端不支持全屏或窗口太矮时，输入编号切换勾选。
ui_checklist_plain() {
    local answer token n=${#UI_IDS[@]}
    local -a tokens
    while true; do
        msg_text comp_title
        msg_text comp_default "$(comp_defaults)"
        ui_checklist_lines -1 1
        msg_text comp_hint
        read -r -p "$(msg_text comp_prompt)" answer || answer=""
        [[ -n "${answer//[ ,]/}" ]] || return 0
        tokens=()
        read -r -a tokens <<<"${answer//,/ }" || true
        for token in ${tokens[@]+"${tokens[@]}"}; do
            case "${token}" in
                d|D) ui_checklist_set default ;;
                a|A) ui_checklist_set all ;;
                n|N) ui_checklist_set none ;;
                *)
                    if [[ "${token}" =~ ^[0-9]+$ && "${token}" -ge 1 && "${token}" -le "${n}" ]]; then
                        ui_checklist_toggle "$((token - 1))"
                    else
                        msg_text comp_invalid "${token}"
                    fi
                    ;;
            esac
        done
    done
}

# 全屏需要：标准输入输出都是终端、TERM 可用、行数放得下（标题 + 默认项说明 + 分组标题 + 各项 + 按键说明）。
ui_checklist_fits() {
    local rows
    [[ -t 1 && -n "${TERM:-}" && "${TERM}" != dumb ]] || return 1
    rows=$(stty size 2>/dev/null | awk '{ print $1 }') || return 1
    [[ "${rows}" =~ ^[0-9]+$ && "${rows}" -ge $(( ${#UI_IDS[@]} + 5 )) ]]
}

# --with 指定时按指定；否则打开勾选列表；无终端时装默认勾选的项。
ui_choose_components() {
    if [[ -n "${OPT_WITH_SET}" ]]; then
        ui_report_components
        return 0
    fi
    OPT_COMPONENTS=$(comp_defaults)
    if [[ ! -t 0 ]]; then
        msg_text comp_noninteractive "${OPT_COMPONENTS}"
        return 0
    fi
    ui_checklist_load
    if ui_checklist_fits; then
        ui_checklist_tui
    else
        ui_checklist_plain
    fi
    ui_checklist_store
    ui_report_components
}

# ui_normalize_xip <路径>：支持 ~/、拖入终端产生的引号、反斜杠转义和行尾空格；结果写入 OPT_XCODE_XIP。
ui_normalize_xip() {
    local p="$1" dir
    while [[ "${p}" == *" " ]]; do
        p="${p% }"
    done
    if [[ "${#p}" -ge 2 && ( "${p}" == \'*\' || "${p}" == \"*\" ) ]]; then
        p="${p:1:${#p}-2}"
    elif [[ "${p}" == *\\* ]]; then
        p=$(printf '%s\n' "${p}" | sed 's/\\\(.\)/\1/g')
    fi
    if [[ "${p}" == "~/"* ]]; then
        p="${HOME}/${p#\~/}"
    fi
    [[ "${p}" == *.xip && -f "${p}" && -r "${p}" ]] || return 1
    dir=$(cd -- "$(dirname -- "${p}")" && pwd) || return 1
    OPT_XCODE_XIP="${dir}/$(basename -- "${p}")"
}

ui_choose_xcode() {
    local answer
    if [[ -n "${OPT_XCODE_XIP}" ]]; then
        ui_normalize_xip "${OPT_XCODE_XIP}" || lib_die xcode_not_found "${OPT_XCODE_XIP}"
        return 0
    fi
    [[ -t 0 ]] || return 0
    msg_text xcode_hint
    while true; do
        read -r -p "$(msg_text xcode_prompt)" answer || answer=""
        if [[ -z "${answer// /}" ]]; then
            msg_text xcode_skip
            return 0
        fi
        if ui_normalize_xip "${answer}"; then
            return 0
        fi
        msg_text xcode_not_found "${answer}"
    done
}

# =============================================================================
# 7. 检查 check_*
# =============================================================================
check_environment() {
    local zdotdir
    msg_text check_env
    [[ "$(uname -s)" == Darwin ]] || lib_die only_macos
    [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" != 1 ]] || lib_die rosetta
    [[ "$(uname -m)" == arm64 ]] || lib_die intel
    [[ "${EUID}" -ne 0 ]] || lib_die no_root
    [[ " $(id -Gn) " == *" admin "* ]] || lib_die not_admin "$(id -un)"
    [[ -n "${HOME:-}" && -d "${HOME}" && -w "${HOME}" ]] || lib_die home_bad
    [[ -z "${ZDOTDIR:-}" || "${ZDOTDIR}" == "${HOME}" ]] || lib_die zdotdir "${ZDOTDIR}"
    zdotdir=$(env -u ZDOTDIR /bin/zsh -c 'print -r -- "${ZDOTDIR:-$HOME}"' 2>/dev/null </dev/null) || zdotdir="${HOME}"
    [[ "${zdotdir}" == "${HOME}" ]] || lib_die zdotdir "${zdotdir}"
    lib_block_check "${HOME}/.bash_profile"
    lib_block_check "${HOME}/.zshrc"
    lib_block_check "${HOME}/.cargo/config.toml"
}

# 读取 .app 的版本号。
check_app_version() {
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null
}

# check_xcode_installed：.xip 文件名中的版本（如 Xcode_16.4.xip）已装在 /Applications 时输出其路径。
check_xcode_installed() {
    local name version candidate
    name=$(basename -- "${OPT_XCODE_XIP}")
    [[ "${name}" =~ ^Xcode_([0-9]+(\.[0-9]+)*)\.xip$ ]] || return 1
    version="${BASH_REMATCH[1]}"
    for candidate in "/Applications/Xcode.app" "/Applications/Xcode-${version}.app"; do
        if [[ -d "${candidate}" && "$(check_app_version "${candidate}" || true)" == "${version}" ]]; then
            echo "${candidate}"
            return 0
        fi
    done
    return 1
}

# check_disk_need：本次预估需要的磁盘 GB。
check_disk_need() {
    local need_gb="${CONF_DISK_BASE_GB}" xip_kb
    need_gb=$((need_gb + $(comp_disk_gb)))
    if [[ -n "${OPT_XCODE_XIP}" ]] && ! check_xcode_installed >/dev/null; then
        xip_kb=$(( $(stat -f %z "${OPT_XCODE_XIP}") / 1024 ))
        need_gb=$((need_gb + xip_kb * CONF_XCODE_EXPAND_FACTOR / 1024 / 1024 + 1))
    fi
    echo "${need_gb}"
}

check_disk() {
    local need_gb free_kb free_gb
    need_gb=$(check_disk_need)
    free_kb=$(df -Pk "${HOME}" | awk 'NR == 2 { print $4 }')
    [[ "${free_kb}" =~ ^[0-9]+$ ]] || return 0
    free_gb=$((free_kb / 1024 / 1024))
    [[ "${free_gb}" -ge "${need_gb}" ]] || lib_die disk_low "${free_gb}" "${need_gb}"
}

# =============================================================================
# 8. 渲染 render_*（只输出文本）
# =============================================================================
# ~/.bash_profile 标记块：bash 与 zsh 共用。工具目录用 $HOMEBREW_PREFIX 取得，不在启动时调用 brew。
render_bash_profile() {
    local c hook
    echo "${CONF_BLOCK_BEGIN}"
    echo "export LC_ALL=\"${OPT_LOCALE:-${CONF_DEFAULT_LOCALE}}\""
    echo "export LANG=\"${OPT_LOCALE:-${CONF_DEFAULT_LOCALE}}\""
    cat <<'EOF'

alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

export CLICOLOR='Yes'
export LSCOLORS='ExGxFxdaCxDaDahbadacec'

# Homebrew
EOF
    echo "if [ -n \"\${ZSH_VERSION-}\" ]; then"
    echo "    eval \"\$(${CONF_BREW_BIN} shellenv zsh)\""
    echo "else"
    echo "    eval \"\$(${CONF_BREW_BIN} shellenv bash)\""
    echo "fi"
    lib_mirror_exports
    cat <<'EOF'

# Go
export GO111MODULE=on
export GOROOT="$HOMEBREW_PREFIX/opt/go/libexec"
export GOPATH="$HOME/go"
export PATH="$GOPATH/bin:$GOROOT/bin:$PATH"

# Rust
export CARGO_HOME="$HOME/.cargo"
export RUSTUP_HOME="$HOME/.rustup"
export PATH="$HOMEBREW_PREFIX/opt/rustup/bin:$CARGO_HOME/bin:$PATH"

EOF
    msg_text comment_python "${STATE_PYTHON_SERIES}"
    echo "export PATH=\"\$HOMEBREW_PREFIX/opt/python@${STATE_PYTHON_SERIES}/libexec/bin:\$PATH\""
    echo
    echo "# Optional components (each takes effect only when installed)"
    for c in ${CONF_COMPONENTS}; do
        if hook=$(comp_hook profile "${c}"); then
            "${hook}"
        fi
    done
    cat <<'EOF'

# NVM / Node
export NVM_DIR="$HOME/.nvm"
[ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ] && . "$HOMEBREW_PREFIX/opt/nvm/nvm.sh"
# nvm 的补全脚本只用于 bash；zsh 下它会提前执行 compinit
if [ -n "${BASH_VERSION-}" ] && [ -s "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm" ]; then
    . "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm"
fi
macos_setup_develop_small_loaded=1
EOF
    echo "${CONF_BLOCK_END}"
}

# ~/.zshrc 标记块：块外已有引入或补全初始化时不重复添加。
render_zshrc() {
    local outside
    outside=$(lib_block_outside "${HOME}/.zshrc")
    echo "${CONF_BLOCK_BEGIN}"
    if ! printf '%s\n' "${outside}" | grep -Eq '^[[:space:]]*(source|\.)[[:space:]]+.*\.bash_profile'; then
        echo 'source "$HOME/.bash_profile"'
    fi
    if ! printf '%s\n' "${outside}" | grep -Eq '^[^#]*(compinit|oh-my-zsh\.sh)'; then
        cat <<'EOF'

autoload -Uz compinit
compinit
EOF
    fi
    echo "${CONF_BLOCK_END}"
}

# ~/.zshrc 的放置位置：没有引入行（块外已有）时补全初始化须排在其后，放末尾；否则放开头。
render_zshrc_placement() {
    if grep -q '^source ' "$1"; then
        echo head
    else
        echo tail
    fi
}

# ~/.cargo/config.toml 标记块：未启用镜像时输出空块（删除旧块）；块外已有 crates 源时返回 1 不改写。
render_cargo_mirror() {
    local outside
    [[ "${OPT_CN_MIRROR}" == 1 ]] || return 0
    outside=$(lib_block_outside "${HOME}/.cargo/config.toml")
    if printf '%s\n' "${outside}" | grep -Eq '^[[:space:]]*(\[source\.crates-io\]|replace-with[[:space:]]*=)'; then
        return 1
    fi
    cat <<EOF
${CONF_BLOCK_BEGIN}
[source.crates-io]
replace-with = "ustc"

[source.ustc]
registry = "${CONF_CN_CARGO_INDEX}"

[registries.ustc]
index = "${CONF_CN_CARGO_INDEX}"
${CONF_BLOCK_END}
EOF
}

# =============================================================================
# 9. 步骤 step_*（按 phase_install 中的顺序）
# =============================================================================
step_set_name() {
    local key
    if [[ "${OPT_KEEP_NAME}" == 1 ]]; then
        lib_title keep_name_step "$(ui_current_name)"
        return 0
    fi
    lib_title set_name_step "${OPT_NAME}"
    lib_sudo
    for key in ComputerName LocalHostName HostName; do
        sudo scutil --set "${key}" "${OPT_NAME}" || lib_die set_name_fail "${key}"
        [[ "$(scutil --get "${key}")" == "${OPT_NAME}" ]] || lib_die set_name_mismatch "${key}"
    done
}

step_show_hidden_files() {
    lib_title hidden_step
    defaults write com.apple.finder AppleShowAllFiles -bool true
    [[ "$(defaults read com.apple.finder AppleShowAllFiles)" == 1 ]] || lib_die hidden_fail
    killall Finder 2>/dev/null || true
}

step_clt_ready() {
    [[ -x "${CONF_CLT_DIR}/usr/bin/git" ]]
}

# 放置占位文件让 softwareupdate 列出 CLT 并无界面安装；未提供时退回 xcode-select --install 弹窗（仅交互终端）。
step_install_clt() {
    local label version waited=0
    lib_title clt_step
    if step_clt_ready; then
        version=$(pkgutil --pkg-info=com.apple.pkg.CLTools_Executables 2>/dev/null | awk '/^version:/ { print $2 }') || version=""
        msg_text clt_present "${version:-${CONF_CLT_DIR}}"
    else
        lib_sudo
        STATE_CLT_PENDING=1
        # /tmp 是共享目录：拒绝他人预先放置的符号链接，用 noclobber 创建，不跟随链接。
        [[ ! -L "${CONF_CLT_PLACEHOLDER}" ]] || lib_die clt_fail
        if [[ ! -f "${CONF_CLT_PLACEHOLDER}" ]]; then
            sudo /bin/sh -c 'set -C; : >"$1"' _ "${CONF_CLT_PLACEHOLDER}" || lib_die clt_fail
        fi
        label=$(/usr/sbin/softwareupdate -l 2>/dev/null \
            | grep -B 1 -E 'Command Line Tools' \
            | awk -F'*' '/^ *\*/ { print $2 }' \
            | sed -e 's/^ *Label: //' -e 's/^ *//' \
            | sort -V \
            | tail -n 1) || label=""
        if [[ -n "${label}" ]]; then
            msg_text clt_install "${label}"
            sudo /usr/sbin/softwareupdate -i "${label}" || true
        fi
        sudo /bin/rm -f "${CONF_CLT_PLACEHOLDER}"
        STATE_CLT_PENDING=""
        if ! step_clt_ready && [[ -t 0 ]]; then
            msg_text clt_gui
            /usr/bin/xcode-select --install >/dev/null 2>&1 || true
            while ! step_clt_ready && [[ "${waited}" -lt "${CONF_CLT_GUI_WAIT_SECONDS}" ]]; do
                sleep 10
                waited=$((waited + 10))
                if [[ $((waited % 60)) -eq 0 ]]; then
                    msg_text still_working "$(lib_elapsed)"
                fi
            done
        fi
        step_clt_ready || lib_die clt_fail
    fi
    # 当前开发者目录无效时才切换，已选中的 Xcode 保持不变。
    if ! /usr/bin/xcode-select -p >/dev/null 2>&1 || [[ ! -d "$(/usr/bin/xcode-select -p)" ]]; then
        lib_sudo
        sudo /usr/bin/xcode-select --switch "${CONF_CLT_DIR}" || lib_die clt_fail
    fi
}

step_install_brew() {
    local installer
    lib_title brew_step
    if [[ -x "${CONF_BREW_BIN}" ]]; then
        msg_text brew_present
    else
        installer="${STATE_WORK_DIR}/brew-install.sh"
        if ! lib_download "${CONF_BREW_INSTALLER}" "${installer}"; then
            [[ "${OPT_CN_MIRROR}" == 1 ]] || lib_die brew_download_fail
            msg_text brew_mirror "${CONF_BREW_INSTALLER_CN}"
            lib_download "${CONF_BREW_INSTALLER_CN}" "${installer}" || lib_die brew_download_fail
        fi
        [[ -s "${installer}" ]] || lib_die brew_empty
        lib_sudo
        NONINTERACTIVE=1 /bin/bash "${installer}" || lib_die brew_install_fail
        [[ -x "${CONF_BREW_BIN}" ]] || lib_die brew_missing "${CONF_BREW_BIN}"
    fi
    eval "$("${CONF_BREW_BIN}" shellenv bash)"
    [[ -n "${HOMEBREW_PREFIX:-}" ]] || lib_die brew_shellenv
}

step_install_base_packages() {
    local python_cellar
    lib_title pkg_step
    # shellcheck disable=SC2086
    HOMEBREW_NO_ASK=1 brew install --formula ${CONF_BASE_FORMULAE} || lib_die pkg_fail

    # 固定到 python@3.x，虚拟环境不随 python3 别名漂移。
    python_cellar=$(brew --cellar python3)
    STATE_PYTHON_SERIES=${python_cellar##*/python@}
    [[ "${STATE_PYTHON_SERIES}" =~ ^[0-9]+\.[0-9]+$ ]] || lib_die python_series "${python_cellar}"

    if [[ -d "${CONF_VSCODE_APP}" ]] && ! brew list --cask "${CONF_VSCODE_CASK}" >/dev/null 2>&1; then
        msg_text vscode_manual
    else
        HOMEBREW_NO_ASK=1 brew install --cask "${CONF_VSCODE_CASK}" || lib_die vscode_fail
    fi
}

step_install_rust() {
    local rustup="${HOMEBREW_PREFIX}/opt/rustup/bin/rustup"
    lib_title rust_step
    mkdir -p "${HOME}/go"
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" "${rustup}" update stable --no-self-update || lib_die rust_fail
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" "${rustup}" default stable || lib_die rust_fail
}

step_install_node() {
    lib_title node_step
    mkdir -p "${HOME}/.nvm"
    # nvm 不保证兼容 set -eu，放在独立子 shell 中执行。
    (
        set +eu +o pipefail
        export NVM_DIR="${HOME}/.nvm"
        . "${HOMEBREW_PREFIX}/opt/nvm/nvm.sh" --no-use || exit 1
        nvm install --lts --default || exit 1
    ) || lib_die node_fail
}

step_create_venv() {
    local venv="${HOME}/.venvs/python${STATE_PYTHON_SERIES}"
    local python_bin="${HOMEBREW_PREFIX}/opt/python@${STATE_PYTHON_SERIES}/bin/python${STATE_PYTHON_SERIES}"
    lib_title venv_step "${venv}"
    if [[ -e "${venv}" || -L "${venv}" ]]; then
        [[ -f "${venv}/pyvenv.cfg" ]] || lib_die venv_not "${venv}"
        "${venv}/bin/python" -I -c 'import pip' >/dev/null 2>&1 || lib_die venv_broken "${venv}"
        msg_text venv_kept
        return 0
    fi
    mkdir -p "${HOME}/.venvs"
    if ! "${python_bin}" -I -m venv "${venv}"; then
        rm -rf -- "${venv}"
        lib_die venv_fail
    fi
}

step_install_components() {
    comp_install_selected
}

# step_signed_by_apple <pkgutil 输出>：签名状态行须整行为 Apple 软件签名。
step_signed_by_apple() {
    local line
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        [[ "${line}" == "Status: signed Apple Software" ]] && return 0
    done <<<"$1"
    return 1
}


# 校验 Apple 签名 → 解压到 /Applications 下的临时目录（同卷，移动即重命名）→
# 同版本已装则丢弃，否则装为 Xcode.app（已占用时为 Xcode-<版本>.app）→ 选中、接受许可、首次启动组件。
step_install_xcode() {
    local xip="${OPT_XCODE_XIP}" signature app candidate version target=""
    [[ -n "${xip}" ]] || return 0
    lib_title xcode_step "${xip}"
    if target=$(check_xcode_installed); then
        msg_text xcode_already "$(check_app_version "${target}")" "${target}"
        return 0
    fi
    signature=$(pkgutil --check-signature "${xip}" 2>&1) || true
    step_signed_by_apple "${signature}" || lib_die xcode_sig "${xip}"

    STATE_XCODE_TMP=$(mktemp -d "/Applications/.macos-setup-xcode.XXXXXX") || lib_die xcode_fail "mktemp /Applications"
    msg_text xcode_expand
    (cd "${STATE_XCODE_TMP}" && /usr/bin/xip --expand "${xip}") &
    lib_wait_pid "$!" || lib_die xcode_fail "xip --expand"
    app=""
    for candidate in "${STATE_XCODE_TMP}"/Xcode*.app; do
        if [[ -d "${candidate}" ]]; then
            app="${candidate}"
            break
        fi
    done
    [[ -n "${app}" ]] || lib_die xcode_no_app
    version=$(check_app_version "${app}") || lib_die xcode_fail "Info.plist"

    for candidate in "/Applications/Xcode.app" "/Applications/Xcode-${version}.app"; do
        if [[ -d "${candidate}" && "$(check_app_version "${candidate}" || true)" == "${version}" ]]; then
            target="${candidate}"
            msg_text xcode_present "${version}" "${target}"
            break
        fi
    done
    if [[ -z "${target}" ]]; then
        target="/Applications/Xcode.app"
        [[ ! -e "${target}" ]] || target="/Applications/Xcode-${version}.app"
        [[ ! -e "${target}" ]] || lib_die xcode_exists "${target}"
        mv -n -- "${app}" "${target}" || lib_die xcode_fail "mv"
        [[ -d "${target}/Contents/Developer" ]] || lib_die xcode_fail "mv"
        # 与 App Store 安装一致归 root 所有，避免随后以 root 运行用户可改写的文件。
        sudo /usr/sbin/chown -R root:wheel "${target}" || lib_die xcode_fail "chown"
        sudo /bin/chmod -R go-w "${target}" || lib_die xcode_fail "chmod"
        msg_text xcode_installed "${version}" "${target}"
    fi
    rm -rf -- "${STATE_XCODE_TMP}"
    STATE_XCODE_TMP=""

    sudo /usr/bin/xcode-select --switch "${target}/Contents/Developer" || lib_die xcode_fail "xcode-select"
    sudo /usr/bin/xcodebuild -license accept || lib_die xcode_fail "xcodebuild -license"
    sudo /usr/bin/xcodebuild -runFirstLaunch || lib_die xcode_fail "xcodebuild -runFirstLaunch"
    /usr/bin/xcodebuild -version || lib_die xcode_fail "xcodebuild -version"
}

step_write_profiles() {
    local work="${STATE_WORK_DIR}"
    lib_title profile_step

    mkdir -p "${HOME}/.cargo"
    if ! render_cargo_mirror >"${work}/cargo"; then
        msg_text cargo_kept "${HOME}/.cargo/config.toml"
        : >"${work}/cargo"
    fi
    lib_block_write "${HOME}/.cargo/config.toml" "${work}/cargo" head none

    render_bash_profile >"${work}/bash_profile"
    render_zshrc >"${work}/zshrc"
    /bin/bash -n "${work}/bash_profile"
    /bin/zsh -n "${work}/bash_profile"
    /bin/zsh -n "${work}/zshrc"
    lib_block_write "${HOME}/.bash_profile" "${work}/bash_profile" head zsh
    lib_block_write "${HOME}/.zshrc" "${work}/zshrc" "$(render_zshrc_placement "${work}/zshrc")" zsh
}

# =============================================================================
# 10. 校验 verify_*
# =============================================================================
# verify_component_script：把本次安装的组件的检查拼成 zsh 片段。
verify_component_script() {
    local c cmd
    for c in ${STATE_DONE_COMPONENTS}; do
        comp_define "${c}"
        for cmd in ${COMP_COMMANDS}; do
            echo "command -v ${cmd} >/dev/null 2>&1 || macos_setup_fail \"\${VERIFY_ITEM//\\%s/${cmd}}\""
        done
        if [[ -n "${COMP_CHECK}" ]]; then
            echo "{ ${COMP_CHECK}; } || macos_setup_fail \"\${VERIFY_ITEM//\\%s/${c}}\""
        fi
    done
}

# 用干净环境加载 ~/.zshrc，确认各工具来自本次安装的位置。
verify_environment() {
    lib_title verify_step
    [[ -d "${CONF_VSCODE_APP}" ]] || lib_die vscode_missing "${CONF_VSCODE_APP}"
    env -i HOME="${HOME}" USER="$(id -un)" TERM=dumb PATH=/usr/bin:/bin:/usr/sbin:/sbin \
        VERIFY_LOAD="$(msg_text verify_load)" VERIFY_ITEM="$(msg_text verify_item '%s')" \
        VERIFY_NODE="$(msg_text verify_node_lts)" VERIFY_VENV_ON="$(msg_text verify_venv_on)" \
        VERIFY_PYTHON="$(msg_text verify_python_venv)" VERIFY_VENV="$(msg_text verify_venv)" \
        /bin/zsh -f -c '
            venv="$HOME/.venvs/python$1"
            macos_setup_same() { [[ -n "$1" && -e "$1" && -e "$2" && "$1" -ef "$2" ]]; }
            macos_setup_fail() { echo "$1" >&2; exit 1; }
            # 用户配置最后一条命令为假时 source 也返回非零，因此只看标记块末尾的哨兵是否已执行。
            source "$HOME/.zshrc" </dev/null >/dev/null || true
            [[ "${macos_setup_develop_small_loaded-}" == 1 ]] || macos_setup_fail "$VERIFY_LOAD"
            macos_setup_same "$(command -v brew)" "$HOMEBREW_PREFIX/bin/brew" || macos_setup_fail "${VERIFY_ITEM//\%s/brew}"
            macos_setup_same "$(command -v go)" "$HOMEBREW_PREFIX/opt/go/libexec/bin/go" || macos_setup_fail "${VERIFY_ITEM//\%s/go}"
            macos_setup_same "$(command -v rustc)" "$HOMEBREW_PREFIX/opt/rustup/bin/rustc" || macos_setup_fail "${VERIFY_ITEM//\%s/rustc}"
            [[ "$(command -v node)" == "$HOME/.nvm/versions/node/"* ]] || macos_setup_fail "${VERIFY_ITEM//\%s/node}"
            [[ "$(nvm version default)" == "$(nvm version "lts/*")" ]] || macos_setup_fail "$VERIFY_NODE"
            [[ -z "${VIRTUAL_ENV-}" ]] || macos_setup_fail "$VERIFY_VENV_ON"
            macos_setup_same "$(command -v python3)" "$HOMEBREW_PREFIX/opt/python@$1/bin/python$1" || macos_setup_fail "${VERIFY_ITEM//\%s/python3}"
            python3 -I -c "import sys; sys.exit(sys.prefix != sys.base_prefix)" || macos_setup_fail "$VERIFY_PYTHON"
            "$venv/bin/python" -I -c "import sys, pip; sys.exit(sys.prefix == sys.base_prefix)" || macos_setup_fail "$VERIFY_VENV"
            go version && rustc --version && cargo --version && node --version && npm --version \
                && python3 --version && python3 -m pip --version && "$venv/bin/python" -m pip --version \
                || macos_setup_fail "${VERIFY_ITEM//\%s/version}"
            eval "$2"
        ' verify "${STATE_PYTHON_SERIES}" "$(verify_component_script)" || lib_die verify_fail
}

# =============================================================================
# 11. 入口
# =============================================================================
# 失败后继续执行的命令：带上本次全部选择，重跑时不再询问。
ui_build_rerun() {
    local cmd
    cmd="$(printf '%q' "${CONF_SCRIPT_DIR}/${CONF_SCRIPT_NAME}") --lang ${OPT_LANG}"
    if [[ "${OPT_CN_MIRROR}" == 1 ]]; then
        cmd="${cmd} --cn-mirror"
    fi
    if [[ -n "${OPT_LOCALE}" && "${OPT_LOCALE}" != "${CONF_DEFAULT_LOCALE}" ]]; then
        cmd="${cmd} --locale ${OPT_LOCALE}"
    fi
    cmd="${cmd} --with ${OPT_COMPONENTS:-none}"
    cmd="${cmd// --with ${OPT_COMPONENTS}/ --with ${OPT_COMPONENTS// /,}}"
    if [[ -n "${OPT_XCODE_XIP}" ]]; then
        cmd="${cmd} --xcode-xip $(printf '%q' "${OPT_XCODE_XIP}")"
    fi
    if [[ "${OPT_KEEP_NAME}" != 1 && -n "${OPT_NAME}" ]]; then
        cmd="${cmd} ${OPT_NAME}"
    fi
    STATE_RERUN="${cmd}"
}

# 开始改系统前列出将要做的事；交互时须回车确认，Ctrl-C 取消。
ui_confirm_plan() {
    local answer
    echo
    msg_text plan_title
    if [[ "${OPT_KEEP_NAME}" == 1 ]]; then
        msg_text plan_name_keep "$(ui_current_name)"
    else
        msg_text plan_name_set "$(ui_current_name)" "${OPT_NAME}"
    fi
    if [[ "${OPT_CN_MIRROR}" == 1 ]]; then
        msg_text plan_mirror_cn
    else
        msg_text plan_mirror_official
    fi
    msg_text plan_locale "${OPT_LOCALE}"
    msg_text plan_base
    if [[ -n "${OPT_COMPONENTS}" ]]; then
        msg_text plan_extras "${OPT_COMPONENTS}"
    else
        msg_text plan_extras_none
    fi
    if [[ -n "${OPT_XCODE_XIP}" ]]; then
        msg_text plan_xcode "${OPT_XCODE_XIP}"
    else
        msg_text plan_xcode_skip
    fi
    msg_text plan_other
    msg_text plan_time "$(check_disk_need)"
    [[ -t 0 ]] || return 0
    read -r -p "$(msg_text plan_prompt)" answer || lib_die cancelled
}

# 只询问与检查，不改系统。
phase_prepare() {
    ui_choose_lang
    check_environment
    ui_read_name
    ui_choose_mirror
    ui_choose_locale
    ui_choose_components
    ui_choose_xcode
    check_disk
    ui_build_rerun
    ui_confirm_plan
}

# 依次改系统；任何一步失败即退出，已完成的步骤保留，可重跑。
# 步骤总数：固定 10 步（机器名、Finder、CLT、Homebrew、基础工具、Rust、Node、venv、shell 环境、校验），
# 选了可选工具或 Xcode 各加 1 步。
phase_install() {
    STATE_STEP_TOTAL=10
    if [[ -n "${OPT_COMPONENTS}" ]]; then
        STATE_STEP_TOTAL=$((STATE_STEP_TOTAL + 1))
    fi
    if [[ -n "${OPT_XCODE_XIP}" ]]; then
        STATE_STEP_TOTAL=$((STATE_STEP_TOTAL + 1))
    fi
    lib_log_start
    # 运行期间阻止休眠，脚本退出即解除。
    caffeinate -dimsu -w "$$" >/dev/null 2>&1 </dev/null &
    STATE_WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/macos-setup.XXXXXX")
    SECONDS=0
    lib_sudo
    step_set_name
    step_show_hidden_files
    step_install_clt
    step_install_brew
    step_install_base_packages
    step_install_rust
    step_install_node
    step_create_venv
    step_install_components
    step_install_xcode
    lib_sudo_end
    step_write_profiles
}

# 校验通过后给出下一步提示；脚本在 git 工作区内时不自删（避免删掉仓库中的文件）。
phase_finish() {
    verify_environment
    STATE_STEP_TITLE=""
    msg_text done
    msg_text done_reopen
    msg_text done_venv "~/.venvs/python${STATE_PYTHON_SERIES}"
    if [[ " ${STATE_DONE_COMPONENTS} " == *" container "* ]]; then
        msg_text hint_colima
    fi
    msg_text done_backup
    msg_text done_log "${STATE_LOG}"
    if /usr/bin/git -C "${CONF_SCRIPT_DIR}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        msg_text done_kept
    else
        rm -f -- "${CONF_SCRIPT_DIR}/${CONF_SCRIPT_NAME}"
        msg_text done_selfdel
    fi
}

main() {
    lib_install_traps
    ui_parse_args "$@"
    phase_prepare
    phase_install
    phase_finish
}

main "$@"
