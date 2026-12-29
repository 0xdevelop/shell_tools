#!/bin/bash
# 契约
# 做：选择提示语言，设置机器名、Finder 显示隐藏文件、装 Homebrew 与 Go / Rust / Node LTS / Python / VS Code，写 shell 环境
# 系统：macOS，Apple Silicon 原生终端（不支持 Intel 与 Rosetta），兼容系统自带 Bash 3.2
# 权限：管理员组的普通用户执行（不要包 sudo）；提权只在脚本内
# 参数：[--lang 1|2|3|4] [--cn-mirror] [<机器名>]；语言 1 英语、2 简体中文、3 俄语、4 繁体中文；直接回车保持机器名、使用官方源
# 改：ComputerName/LocalHostName/HostName、Finder AppleShowAllFiles、/opt/homebrew、/Applications/Visual Studio Code.app、
#     ~/go、~/.cargo、~/.rustup、~/.nvm、~/.venvs/python3.x、~/.bash_profile 与 ~/.zshrc 的标记块
# 完：在新 zsh 中校验通过后自删；帮助/取消/失败保留，已完成的步骤不回滚，可重跑
[[ -n "${BASH_VERSION:-}" && "${BASH_SOURCE[0]}" == "$0" ]] || { echo "[ERROR] Run this script directly. Do not source it. / 请直接执行脚本，不要 source。 / Запускайте скрипт напрямую, не через source. / 請直接執行腳本，不要 source。" >&2; return 1 2>/dev/null || exit 1; }
set -euo pipefail

SCRIPT_NAME=$(basename -- "${BASH_SOURCE[0]}")
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

MACOS_SETUP_LANG=""
MACOS_SETUP_CN_MIRROR=""
MACOS_SETUP_NAME=""
MACOS_SETUP_KEEP_NAME=""

macos_setup_lang_valid() {
    case "$1" in
        1|2|3|4) return 0 ;;
        *) return 1 ;;
    esac
}

# 按当前语言输出。$1 为文案键，其余参数填入 %s。
macos_setup_text() {
    local key="$1"
    shift
    local text=""
    case "${MACOS_SETUP_LANG}:${key}" in
        1:help_usage) text='Usage: %s [--lang 1|2|3|4] [--cn-mirror] [<computer name>]'
            ;;
        1:help_lang) text='Languages: 1 English, 2 Simplified Chinese, 3 Russian, 4 Traditional Chinese. If omitted, the script asks. Press Enter for English.'
            ;;
        1:help_name) text='Computer name: 1-63 letters, digits, or hyphens. If omitted, the script asks. Press Enter to keep the current name.'
            ;;
        1:help_mirror) text='Default download source is the official source. --cn-mirror enables mainland China mirrors. If omitted, the script asks. Press Enter for no.'
            ;;
        1:dup_lang) text='Duplicate option: --lang'
            ;;
        1:need_lang) text='--lang requires 1, 2, 3, or 4.'
            ;;
        1:bad_lang) text='Invalid language: %s. Use 1, 2, 3, or 4.'
            ;;
        1:dup_mirror) text='Duplicate option: --cn-mirror'
            ;;
        1:bad_opt) text='Unsupported option: %s. Usage: %s [--lang 1|2|3|4] [--cn-mirror] [<computer name>]'
            ;;
        1:extra_arg) text='Unexpected argument. Usage: %s [--lang 1|2|3|4] [--cn-mirror] [<computer name>]'
            ;;
        1:ask_lang) text='Select language. Default is 1 English. Press Enter to use the default.'
            ;;
        1:lang_prompt) text='Language [default 1 English, press Enter]: '
            ;;
        1:lang_invalid) text='Enter 1, 2, 3, or 4. Press Enter for English.'
            ;;
        1:lang_noninteractive) text='No --lang given. Using English.'
            ;;
        1:lang_set) text='Language: English'
            ;;
        1:check_env) text='=== Checking the environment ==='
            ;;
        1:only_macos) text='This script supports macOS only.'
            ;;
        1:rosetta) text='This terminal is running under Rosetta. Use a native terminal.'
            ;;
        1:intel) text='Apple Silicon only. The Homebrew installer no longer supports Intel Macs.'
            ;;
        1:no_root) text='Run as a normal user. Do not use sudo.'
            ;;
        1:not_admin) text='User %s is not in the admin group.'
            ;;
        1:home_bad) text='HOME is not writable.'
            ;;
        1:zdotdir) text='ZDOTDIR=%s is set. This script only manages ~/.zshrc.'
            ;;
        1:symlink) text='%s is a symbolic link and will not be rewritten.'
            ;;
        1:not_file) text='%s is not a readable and writable regular file.'
            ;;
        1:bad_block) text='The macOS_setup_develop_small marker block in %s is incomplete or duplicated. Fix it manually first.'
            ;;
        1:name_invalid) text='Invalid computer name: use 1-63 letters, digits, or hyphens, and do not start or end with a hyphen.'
            ;;
        1:name_invalid_keep) text='Invalid computer name: use 1-63 letters, digits, or hyphens, and do not start or end with a hyphen. Press Enter to keep the current name.'
            ;;
        1:keep_name_noninteractive) text='No computer name given. Keeping the current name: %s'
            ;;
        1:current_user) text='Current user: %s. Current computer name: %s'
            ;;
        1:name_default_hint) text='Press Enter to use the default: keep the current computer name.'
            ;;
        1:name_prompt) text='New computer name [default: keep %s, press Enter]: '
            ;;
        1:cancelled) text='Cancelled.'
            ;;
        1:keep_name) text='Keeping the current computer name: %s'
            ;;
        1:keep_name_step) text='=== Keeping the current computer name: %s ==='
            ;;
        1:set_name_step) text='=== Setting the computer name: %s ==='
            ;;
        1:sudo_fail) text='sudo authentication failed.'
            ;;
        1:set_name_fail) text='Failed to set %s.'
            ;;
        1:set_name_mismatch) text='%s does not match after setting.'
            ;;
        1:hidden_step) text='=== Showing hidden files in Finder ==='
            ;;
        1:hidden_fail) text='AppleShowAllFiles did not take effect.'
            ;;
        1:brew_step) text='=== Installing Homebrew ==='
            ;;
        1:brew_present) text='Homebrew is already installed'
            ;;
        1:brew_download_fail) text='Failed to download the Homebrew install script.'
            ;;
        1:brew_mirror) text='The official address is unavailable. Using the mirror: %s'
            ;;
        1:brew_empty) text='The Homebrew install script is empty.'
            ;;
        1:brew_install_fail) text='Homebrew installation failed.'
            ;;
        1:brew_missing) text='%s was not found after installation.'
            ;;
        1:brew_shellenv) text='brew shellenv did not set HOMEBREW_PREFIX.'
            ;;
        1:pkg_step) text='=== Installing development tools ==='
            ;;
        1:pkg_fail) text='brew failed to install the development tools.'
            ;;
        1:python_series) text='Could not identify the Homebrew Python version: %s'
            ;;
        1:vscode_manual) text='A manually installed VS Code is already present and was left unchanged'
            ;;
        1:vscode_fail) text='VS Code installation failed.'
            ;;
        1:rust_step) text='=== Installing Rust stable ==='
            ;;
        1:rust_fail) text='Rust stable installation failed.'
            ;;
        1:node_step) text='=== Installing the latest Node LTS ==='
            ;;
        1:node_fail) text='Node LTS installation failed.'
            ;;
        1:venv_step) text='=== Creating the user Python environment: %s ==='
            ;;
        1:venv_not) text='%s already exists and is not a virtual environment.'
            ;;
        1:venv_broken) text='%s is damaged. Move it aside and run the script again.'
            ;;
        1:venv_kept) text='The virtual environment already exists and was kept'
            ;;
        1:venv_fail) text='Failed to create the Python virtual environment.'
            ;;
        1:profile_step) text='=== Writing the shell environment ==='
            ;;
        1:profile_syntax) text='The merged %s has a syntax error and was not written.'
            ;;
        1:backup_exists) text='Backup already exists: %s'
            ;;
        1:backup_fail) text='Backup verification failed: %s'
            ;;
        1:backed_up) text='Backed up to %s'
            ;;
        1:unchanged) text='%s does not need an update'
            ;;
        1:updated) text='Updated %s'
            ;;
        1:cargo_kept) text='%s already has a crates source configuration and was not rewritten'
            ;;
        1:removed) text='Removed %s'
            ;;
        1:verify_step) text='=== Verifying ==='
            ;;
        1:vscode_missing) text='%s was not found.'
            ;;
        1:verify_fail) text='Environment verification failed. Check the configuration outside the marker blocks in ~/.zshrc and ~/.bash_profile.'
            ;;
        1:verify_load) text='Verification failed: could not load ~/.zshrc'
            ;;
        1:verify_item) text='Verification failed: %s'
            ;;
        1:verify_node_lts) text='Verification failed: the default Node version is not LTS'
            ;;
        1:verify_venv_on) text='Verification failed: the shell entered a Python virtual environment by default'
            ;;
        1:verify_python_venv) text='Verification failed: python3 entered a virtual environment'
            ;;
        1:verify_venv) text='Verification failed: Python virtual environment'
            ;;
        1:done) text='=== Done. Open a new terminal for the changes to take effect. ==='
            ;;
        1:mirror_flag) text='Using mainland China mirrors'
            ;;
        1:mirror_noninteractive) text='No --cn-mirror given. Using the official sources.'
            ;;
        1:mirror_hint) text='Default download source is the official source. Mainland China mirrors change the download addresses for Homebrew, Go, Rust, Node, pip, and npm.'
            ;;
        1:mirror_prompt) text='Use mainland China mirrors? Default is no. Press Enter for no [y/N] '
            ;;
        1:mirror_official) text='Using the official sources'
            ;;
        1:mirror_invalid) text='Enter y or n. Press Enter for no.'
            ;;
        1:comment_python) text='# Python: Homebrew interpreter. Create a virtual environment per project. It is not activated automatically.'
            ;;

        2:help_usage) text='用法：%s [--lang 1|2|3|4] [--cn-mirror] [<机器名>]'
            ;;
        2:help_lang) text='语言：1 英语，2 简体中文，3 俄语，4 繁体中文。省略时询问，直接回车使用英语。'
            ;;
        2:help_name) text='机器名限 1-63 位字母、数字、连字符。省略时询问，直接回车保持当前机器名。'
            ;;
        2:help_mirror) text='默认使用官方源。--cn-mirror 启用中国大陆镜像。省略时询问，直接回车为否。'
            ;;
        2:dup_lang) text='重复参数：--lang'
            ;;
        2:need_lang) text='--lang 需要 1、2、3 或 4。'
            ;;
        2:bad_lang) text='语言无效：%s。请使用 1、2、3 或 4。'
            ;;
        2:dup_mirror) text='重复参数：--cn-mirror'
            ;;
        2:bad_opt) text='不支持参数：%s。用法：%s [--lang 1|2|3|4] [--cn-mirror] [<机器名>]'
            ;;
        2:extra_arg) text='不支持多余参数。用法：%s [--lang 1|2|3|4] [--cn-mirror] [<机器名>]'
            ;;
        2:ask_lang) text='请选择语言。默认 1 英语，直接回车使用默认值。'
            ;;
        2:lang_prompt) text='语言 [默认 1 英语，直接回车]: '
            ;;
        2:lang_invalid) text='请输入 1、2、3 或 4。直接回车使用英语。'
            ;;
        2:lang_noninteractive) text='未指定 --lang，使用英语。'
            ;;
        2:lang_set) text='语言：简体中文'
            ;;
        2:check_env) text='=== 检查运行环境 ==='
            ;;
        2:only_macos) text='仅支持 macOS。'
            ;;
        2:rosetta) text='当前终端运行在 Rosetta 下，请改用原生终端。'
            ;;
        2:intel) text='仅支持 Apple Silicon，Homebrew 安装器已不支持 Intel Mac。'
            ;;
        2:no_root) text='请用普通用户直接执行，不要 sudo。'
            ;;
        2:not_admin) text='当前用户 %s 不在 admin 组。'
            ;;
        2:home_bad) text='HOME 不可写。'
            ;;
        2:zdotdir) text='已设置 ZDOTDIR=%s，本脚本只管理 ~/.zshrc。'
            ;;
        2:symlink) text='%s 是符号链接，不改写。'
            ;;
        2:not_file) text='%s 不是可读写的普通文件。'
            ;;
        2:bad_block) text='%s 中的 macOS_setup_develop_small 标记块不完整或重复，请先手工修正。'
            ;;
        2:name_invalid) text='机器名无效：限 1-63 位字母、数字、连字符，首尾不能是连字符。'
            ;;
        2:name_invalid_keep) text='机器名无效：限 1-63 位字母、数字、连字符，首尾不能是连字符。直接回车保持当前机器名。'
            ;;
        2:keep_name_noninteractive) text='未指定机器名，保持当前机器名：%s'
            ;;
        2:current_user) text='当前用户：%s，当前机器名：%s'
            ;;
        2:name_default_hint) text='直接回车使用默认值：不改机器名。'
            ;;
        2:name_prompt) text='新机器名 [默认保持 %s，直接回车不改]: '
            ;;
        2:cancelled) text='已取消。'
            ;;
        2:keep_name) text='保持当前机器名：%s'
            ;;
        2:keep_name_step) text='=== 保持当前机器名：%s ==='
            ;;
        2:set_name_step) text='=== 设置机器名：%s ==='
            ;;
        2:sudo_fail) text='sudo 验证失败。'
            ;;
        2:set_name_fail) text='设置 %s 失败。'
            ;;
        2:set_name_mismatch) text='%s 校验不一致。'
            ;;
        2:hidden_step) text='=== Finder 显示隐藏文件 ==='
            ;;
        2:hidden_fail) text='AppleShowAllFiles 未生效。'
            ;;
        2:brew_step) text='=== 安装 Homebrew ==='
            ;;
        2:brew_present) text='Homebrew 已安装'
            ;;
        2:brew_download_fail) text='下载 Homebrew 安装脚本失败。'
            ;;
        2:brew_mirror) text='官方地址不可用，改用镜像：%s'
            ;;
        2:brew_empty) text='Homebrew 安装脚本为空。'
            ;;
        2:brew_install_fail) text='Homebrew 安装失败。'
            ;;
        2:brew_missing) text='安装后未找到 %s。'
            ;;
        2:brew_shellenv) text='brew shellenv 未设置 HOMEBREW_PREFIX。'
            ;;
        2:pkg_step) text='=== 安装开发工具 ==='
            ;;
        2:pkg_fail) text='brew 安装开发工具失败。'
            ;;
        2:python_series) text='无法识别 Homebrew Python 版本：%s'
            ;;
        2:vscode_manual) text='已存在手动安装的 VS Code，保留原样'
            ;;
        2:vscode_fail) text='VS Code 安装失败。'
            ;;
        2:rust_step) text='=== 安装 Rust stable ==='
            ;;
        2:rust_fail) text='Rust stable 安装失败。'
            ;;
        2:node_step) text='=== 安装 Node 最新 LTS ==='
            ;;
        2:node_fail) text='Node LTS 安装失败。'
            ;;
        2:venv_step) text='=== 创建用户独立 Python 环境：%s ==='
            ;;
        2:venv_not) text='%s 已存在且不是虚拟环境。'
            ;;
        2:venv_broken) text='%s 已损坏，请移走后重跑。'
            ;;
        2:venv_kept) text='虚拟环境已存在，保留'
            ;;
        2:venv_fail) text='创建 Python 虚拟环境失败。'
            ;;
        2:profile_step) text='=== 写入 shell 环境 ==='
            ;;
        2:profile_syntax) text='合并后的 %s 有语法错误，未写入。'
            ;;
        2:backup_exists) text='备份已存在：%s'
            ;;
        2:backup_fail) text='备份校验失败：%s'
            ;;
        2:backed_up) text='已备份到 %s'
            ;;
        2:unchanged) text='%s 无需更新'
            ;;
        2:updated) text='已更新 %s'
            ;;
        2:cargo_kept) text='%s 已有 crates 源配置，未改写'
            ;;
        2:removed) text='已移除 %s'
            ;;
        2:verify_step) text='=== 验证 ==='
            ;;
        2:vscode_missing) text='未找到 %s。'
            ;;
        2:verify_fail) text='环境校验失败，请检查 ~/.zshrc 与 ~/.bash_profile 中块外的配置是否冲突。'
            ;;
        2:verify_load) text='校验失败：加载 ~/.zshrc'
            ;;
        2:verify_item) text='校验失败：%s'
            ;;
        2:verify_node_lts) text='校验失败：node 默认版本不是 LTS'
            ;;
        2:verify_venv_on) text='校验失败：默认进入了 Python 虚拟环境'
            ;;
        2:verify_python_venv) text='校验失败：python3 进入了虚拟环境'
            ;;
        2:verify_venv) text='校验失败：python 虚拟环境'
            ;;
        2:done) text='=== 完成：重新打开终端后生效 ==='
            ;;
        2:mirror_flag) text='使用中国大陆镜像'
            ;;
        2:mirror_noninteractive) text='未指定 --cn-mirror，使用官方源'
            ;;
        2:mirror_hint) text='下载源默认官方源。中国大陆镜像会改 Homebrew、Go、Rust、Node、pip、npm 的下载地址。'
            ;;
        2:mirror_prompt) text='是否使用中国大陆镜像加速？默认否，直接回车为否 [y/N] '
            ;;
        2:mirror_official) text='使用官方源'
            ;;
        2:mirror_invalid) text='请输入 y 或 n，直接回车为否。'
            ;;
        2:comment_python) text='# Python：Homebrew 解释器；虚拟环境按项目自行创建，不自动激活'
            ;;

        3:help_usage) text='Использование: %s [--lang 1|2|3|4] [--cn-mirror] [<имя компьютера>]'
            ;;
        3:help_lang) text='Язык: 1 английский, 2 упрощённый китайский, 3 русский, 4 традиционный китайский. Если не указан, скрипт спросит. Enter выбирает английский.'
            ;;
        3:help_name) text='Имя компьютера: 1-63 латинские буквы, цифры или дефисы. Если не указано, скрипт спросит. Enter сохраняет текущее имя.'
            ;;
        3:help_mirror) text='Источник загрузки по умолчанию — официальный. --cn-mirror включает зеркала материкового Китая. Если не указан, скрипт спросит. Enter означает нет.'
            ;;
        3:dup_lang) text='Повтор параметра: --lang'
            ;;
        3:need_lang) text='Для --lang нужно указать 1, 2, 3 или 4.'
            ;;
        3:bad_lang) text='Недопустимый язык: %s. Укажите 1, 2, 3 или 4.'
            ;;
        3:dup_mirror) text='Повтор параметра: --cn-mirror'
            ;;
        3:bad_opt) text='Неподдерживаемый параметр: %s. Использование: %s [--lang 1|2|3|4] [--cn-mirror] [<имя компьютера>]'
            ;;
        3:extra_arg) text='Лишний аргумент. Использование: %s [--lang 1|2|3|4] [--cn-mirror] [<имя компьютера>]'
            ;;
        3:ask_lang) text='Выберите язык. По умолчанию 1, английский. Enter использует значение по умолчанию.'
            ;;
        3:lang_prompt) text='Язык [по умолчанию 1, английский, нажмите Enter]: '
            ;;
        3:lang_invalid) text='Введите 1, 2, 3 или 4. Enter выбирает английский.'
            ;;
        3:lang_noninteractive) text='Параметр --lang не указан. Используется английский.'
            ;;
        3:lang_set) text='Язык: русский'
            ;;
        3:check_env) text='=== Проверка среды ==='
            ;;
        3:only_macos) text='Скрипт поддерживает только macOS.'
            ;;
        3:rosetta) text='Этот терминал работает через Rosetta. Используйте обычный терминал.'
            ;;
        3:intel) text='Только Apple Silicon. Установщик Homebrew больше не поддерживает Intel Mac.'
            ;;
        3:no_root) text='Запускайте от обычного пользователя, без sudo.'
            ;;
        3:not_admin) text='Пользователь %s не входит в группу admin.'
            ;;
        3:home_bad) text='Каталог HOME недоступен для записи.'
            ;;
        3:zdotdir) text='Задан ZDOTDIR=%s. Этот скрипт управляет только ~/.zshrc.'
            ;;
        3:symlink) text='%s является символической ссылкой и не будет перезаписан.'
            ;;
        3:not_file) text='%s не является обычным файлом, доступным для чтения и записи.'
            ;;
        3:bad_block) text='Блок маркеров macOS_setup_develop_small в %s неполный или повторяется. Сначала исправьте его вручную.'
            ;;
        3:name_invalid) text='Недопустимое имя компьютера: 1-63 латинские буквы, цифры или дефисы, без дефиса в начале и в конце.'
            ;;
        3:name_invalid_keep) text='Недопустимое имя компьютера: 1-63 латинские буквы, цифры или дефисы, без дефиса в начале и в конце. Enter сохраняет текущее имя.'
            ;;
        3:keep_name_noninteractive) text='Имя компьютера не указано. Текущее имя сохраняется: %s'
            ;;
        3:current_user) text='Текущий пользователь: %s. Текущее имя компьютера: %s'
            ;;
        3:name_default_hint) text='Enter использует значение по умолчанию: имя компьютера не меняется.'
            ;;
        3:name_prompt) text='Новое имя компьютера [по умолчанию сохранить %s, нажмите Enter]: '
            ;;
        3:cancelled) text='Отменено.'
            ;;
        3:keep_name) text='Текущее имя компьютера сохранено: %s'
            ;;
        3:keep_name_step) text='=== Текущее имя компьютера сохранено: %s ==='
            ;;
        3:set_name_step) text='=== Установка имени компьютера: %s ==='
            ;;
        3:sudo_fail) text='Проверка sudo не удалась.'
            ;;
        3:set_name_fail) text='Не удалось задать %s.'
            ;;
        3:set_name_mismatch) text='%s после установки не совпадает.'
            ;;
        3:hidden_step) text='=== Показ скрытых файлов в Finder ==='
            ;;
        3:hidden_fail) text='AppleShowAllFiles не применился.'
            ;;
        3:brew_step) text='=== Установка Homebrew ==='
            ;;
        3:brew_present) text='Homebrew уже установлен'
            ;;
        3:brew_download_fail) text='Не удалось скачать установочный скрипт Homebrew.'
            ;;
        3:brew_mirror) text='Официальный адрес недоступен. Используется зеркало: %s'
            ;;
        3:brew_empty) text='Установочный скрипт Homebrew пуст.'
            ;;
        3:brew_install_fail) text='Установка Homebrew не удалась.'
            ;;
        3:brew_missing) text='После установки не найден %s.'
            ;;
        3:brew_shellenv) text='brew shellenv не задал HOMEBREW_PREFIX.'
            ;;
        3:pkg_step) text='=== Установка средств разработки ==='
            ;;
        3:pkg_fail) text='brew не смог установить средства разработки.'
            ;;
        3:python_series) text='Не удалось определить версию Python из Homebrew: %s'
            ;;
        3:vscode_manual) text='VS Code уже установлен вручную и оставлен без изменений'
            ;;
        3:vscode_fail) text='Установка VS Code не удалась.'
            ;;
        3:rust_step) text='=== Установка Rust stable ==='
            ;;
        3:rust_fail) text='Установка Rust stable не удалась.'
            ;;
        3:node_step) text='=== Установка последней Node LTS ==='
            ;;
        3:node_fail) text='Установка Node LTS не удалась.'
            ;;
        3:venv_step) text='=== Создание пользовательской среды Python: %s ==='
            ;;
        3:venv_not) text='%s уже существует и не является виртуальной средой.'
            ;;
        3:venv_broken) text='%s повреждена. Уберите её и запустите скрипт снова.'
            ;;
        3:venv_kept) text='Виртуальная среда уже существует и сохранена'
            ;;
        3:venv_fail) text='Не удалось создать виртуальную среду Python.'
            ;;
        3:profile_step) text='=== Запись окружения оболочки ==='
            ;;
        3:profile_syntax) text='В объединённом %s есть синтаксическая ошибка, файл не записан.'
            ;;
        3:backup_exists) text='Резервная копия уже существует: %s'
            ;;
        3:backup_fail) text='Проверка резервной копии не удалась: %s'
            ;;
        3:backed_up) text='Резервная копия сохранена в %s'
            ;;
        3:unchanged) text='%s не требует обновления'
            ;;
        3:updated) text='Обновлён %s'
            ;;
        3:cargo_kept) text='В %s уже задан источник crates, файл не изменён'
            ;;
        3:removed) text='Удалён %s'
            ;;
        3:verify_step) text='=== Проверка ==='
            ;;
        3:vscode_missing) text='Не найден %s.'
            ;;
        3:verify_fail) text='Проверка среды не удалась. Проверьте настройки вне блоков маркеров в ~/.zshrc и ~/.bash_profile.'
            ;;
        3:verify_load) text='Проверка не удалась: не удалось загрузить ~/.zshrc'
            ;;
        3:verify_item) text='Проверка не удалась: %s'
            ;;
        3:verify_node_lts) text='Проверка не удалась: версия Node по умолчанию не LTS'
            ;;
        3:verify_venv_on) text='Проверка не удалась: оболочка по умолчанию вошла в виртуальную среду Python'
            ;;
        3:verify_python_venv) text='Проверка не удалась: python3 вошёл в виртуальную среду'
            ;;
        3:verify_venv) text='Проверка не удалась: виртуальная среда Python'
            ;;
        3:done) text='=== Готово. Откройте новый терминал, чтобы изменения вступили в силу. ==='
            ;;
        3:mirror_flag) text='Используются зеркала материкового Китая'
            ;;
        3:mirror_noninteractive) text='Параметр --cn-mirror не указан. Используются официальные источники.'
            ;;
        3:mirror_hint) text='Источник загрузки по умолчанию — официальный. Зеркала материкового Китая меняют адреса загрузки Homebrew, Go, Rust, Node, pip и npm.'
            ;;
        3:mirror_prompt) text='Использовать зеркала материкового Китая? По умолчанию нет. Enter означает нет [y/N] '
            ;;
        3:mirror_official) text='Используются официальные источники'
            ;;
        3:mirror_invalid) text='Введите y или n. Enter означает нет.'
            ;;
        3:comment_python) text='# Python: интерпретатор Homebrew. Виртуальную среду создавайте для каждого проекта. Автоматически она не активируется.'
            ;;

        4:help_usage) text='用法：%s [--lang 1|2|3|4] [--cn-mirror] [<機器名>]'
            ;;
        4:help_lang) text='語言：1 英語，2 簡體中文，3 俄語，4 繁體中文。省略時詢問，直接按 Enter 使用英語。'
            ;;
        4:help_name) text='機器名限 1-63 位字母、數字、連字號。省略時詢問，直接按 Enter 保持目前機器名。'
            ;;
        4:help_mirror) text='預設使用官方來源。--cn-mirror 啟用中國大陸鏡像。省略時詢問，直接按 Enter 為否。'
            ;;
        4:dup_lang) text='重複參數：--lang'
            ;;
        4:need_lang) text='--lang 需要 1、2、3 或 4。'
            ;;
        4:bad_lang) text='語言無效：%s。請使用 1、2、3 或 4。'
            ;;
        4:dup_mirror) text='重複參數：--cn-mirror'
            ;;
        4:bad_opt) text='不支援參數：%s。用法：%s [--lang 1|2|3|4] [--cn-mirror] [<機器名>]'
            ;;
        4:extra_arg) text='不支援多餘參數。用法：%s [--lang 1|2|3|4] [--cn-mirror] [<機器名>]'
            ;;
        4:ask_lang) text='請選擇語言。預設 1 英語，直接按 Enter 使用預設值。'
            ;;
        4:lang_prompt) text='語言 [預設 1 英語，直接按 Enter]: '
            ;;
        4:lang_invalid) text='請輸入 1、2、3 或 4。直接按 Enter 使用英語。'
            ;;
        4:lang_noninteractive) text='未指定 --lang，使用英語。'
            ;;
        4:lang_set) text='語言：繁體中文'
            ;;
        4:check_env) text='=== 檢查執行環境 ==='
            ;;
        4:only_macos) text='僅支援 macOS。'
            ;;
        4:rosetta) text='目前終端機執行在 Rosetta 下，請改用原生終端機。'
            ;;
        4:intel) text='僅支援 Apple Silicon，Homebrew 安裝程式已不支援 Intel Mac。'
            ;;
        4:no_root) text='請用一般使用者直接執行，不要 sudo。'
            ;;
        4:not_admin) text='目前使用者 %s 不在 admin 群組。'
            ;;
        4:home_bad) text='HOME 不可寫入。'
            ;;
        4:zdotdir) text='已設定 ZDOTDIR=%s，本腳本只管理 ~/.zshrc。'
            ;;
        4:symlink) text='%s 是符號連結，不改寫。'
            ;;
        4:not_file) text='%s 不是可讀寫的一般檔案。'
            ;;
        4:bad_block) text='%s 中的 macOS_setup_develop_small 標記區塊不完整或重複，請先手動修正。'
            ;;
        4:name_invalid) text='機器名無效：限 1-63 位字母、數字、連字號，開頭與結尾不能是連字號。'
            ;;
        4:name_invalid_keep) text='機器名無效：限 1-63 位字母、數字、連字號，開頭與結尾不能是連字號。直接按 Enter 保持目前機器名。'
            ;;
        4:keep_name_noninteractive) text='未指定機器名，保持目前機器名：%s'
            ;;
        4:current_user) text='目前使用者：%s，目前機器名：%s'
            ;;
        4:name_default_hint) text='直接按 Enter 使用預設值：不改機器名。'
            ;;
        4:name_prompt) text='新機器名 [預設保持 %s，直接按 Enter 不改]: '
            ;;
        4:cancelled) text='已取消。'
            ;;
        4:keep_name) text='保持目前機器名：%s'
            ;;
        4:keep_name_step) text='=== 保持目前機器名：%s ==='
            ;;
        4:set_name_step) text='=== 設定機器名：%s ==='
            ;;
        4:sudo_fail) text='sudo 驗證失敗。'
            ;;
        4:set_name_fail) text='設定 %s 失敗。'
            ;;
        4:set_name_mismatch) text='%s 校驗不一致。'
            ;;
        4:hidden_step) text='=== Finder 顯示隱藏檔案 ==='
            ;;
        4:hidden_fail) text='AppleShowAllFiles 未生效。'
            ;;
        4:brew_step) text='=== 安裝 Homebrew ==='
            ;;
        4:brew_present) text='Homebrew 已安裝'
            ;;
        4:brew_download_fail) text='下載 Homebrew 安裝腳本失敗。'
            ;;
        4:brew_mirror) text='官方位址不可用，改用鏡像：%s'
            ;;
        4:brew_empty) text='Homebrew 安裝腳本為空。'
            ;;
        4:brew_install_fail) text='Homebrew 安裝失敗。'
            ;;
        4:brew_missing) text='安裝後找不到 %s。'
            ;;
        4:brew_shellenv) text='brew shellenv 未設定 HOMEBREW_PREFIX。'
            ;;
        4:pkg_step) text='=== 安裝開發工具 ==='
            ;;
        4:pkg_fail) text='brew 安裝開發工具失敗。'
            ;;
        4:python_series) text='無法識別 Homebrew Python 版本：%s'
            ;;
        4:vscode_manual) text='已存在手動安裝的 VS Code，保留原樣'
            ;;
        4:vscode_fail) text='VS Code 安裝失敗。'
            ;;
        4:rust_step) text='=== 安裝 Rust stable ==='
            ;;
        4:rust_fail) text='Rust stable 安裝失敗。'
            ;;
        4:node_step) text='=== 安裝 Node 最新 LTS ==='
            ;;
        4:node_fail) text='Node LTS 安裝失敗。'
            ;;
        4:venv_step) text='=== 建立使用者獨立 Python 環境：%s ==='
            ;;
        4:venv_not) text='%s 已存在且不是虛擬環境。'
            ;;
        4:venv_broken) text='%s 已損壞，請移走後重跑。'
            ;;
        4:venv_kept) text='虛擬環境已存在，保留'
            ;;
        4:venv_fail) text='建立 Python 虛擬環境失敗。'
            ;;
        4:profile_step) text='=== 寫入 shell 環境 ==='
            ;;
        4:profile_syntax) text='合併後的 %s 有語法錯誤，未寫入。'
            ;;
        4:backup_exists) text='備份已存在：%s'
            ;;
        4:backup_fail) text='備份校驗失敗：%s'
            ;;
        4:backed_up) text='已備份到 %s'
            ;;
        4:unchanged) text='%s 無需更新'
            ;;
        4:updated) text='已更新 %s'
            ;;
        4:cargo_kept) text='%s 已有 crates 來源設定，未改寫'
            ;;
        4:removed) text='已移除 %s'
            ;;
        4:verify_step) text='=== 驗證 ==='
            ;;
        4:vscode_missing) text='找不到 %s。'
            ;;
        4:verify_fail) text='環境校驗失敗，請檢查 ~/.zshrc 與 ~/.bash_profile 中區塊外的設定是否衝突。'
            ;;
        4:verify_load) text='校驗失敗：載入 ~/.zshrc'
            ;;
        4:verify_item) text='校驗失敗：%s'
            ;;
        4:verify_node_lts) text='校驗失敗：node 預設版本不是 LTS'
            ;;
        4:verify_venv_on) text='校驗失敗：預設進入了 Python 虛擬環境'
            ;;
        4:verify_python_venv) text='校驗失敗：python3 進入了虛擬環境'
            ;;
        4:verify_venv) text='校驗失敗：python 虛擬環境'
            ;;
        4:done) text='=== 完成：重新開啟終端機後生效 ==='
            ;;
        4:mirror_flag) text='使用中國大陸鏡像'
            ;;
        4:mirror_noninteractive) text='未指定 --cn-mirror，使用官方來源'
            ;;
        4:mirror_hint) text='下載來源預設官方來源。中國大陸鏡像會改 Homebrew、Go、Rust、Node、pip、npm 的下載位址。'
            ;;
        4:mirror_prompt) text='是否使用中國大陸鏡像加速？預設否，直接按 Enter 為否 [y/N] '
            ;;
        4:mirror_official) text='使用官方來源'
            ;;
        4:mirror_invalid) text='請輸入 y 或 n，直接按 Enter 為否。'
            ;;
        4:comment_python) text='# Python：Homebrew 直譯器；虛擬環境按專案自行建立，不自動啟用'
            ;;
        *)
            echo "missing text: ${MACOS_SETUP_LANG}:${key}" >&2
            exit 1
            ;;
    esac
    # shellcheck disable=SC2059
    printf "${text}\n" "$@"
}

macos_setup_die_text() {
    local key="$1"
    shift
    echo "[ERROR] $(macos_setup_text "${key}" "$@")" >&2
    exit 1
}

macos_setup_print_help() {
    local lang
    for lang in 1 2 3 4; do
        MACOS_SETUP_LANG="${lang}"
        macos_setup_text help_usage "$0"
        macos_setup_text help_lang
        macos_setup_text help_name
        macos_setup_text help_mirror
        echo
    done
}

macos_setup_early_error() {
    local key="$1"
    shift
    local lang
    for lang in 1 2 3 4; do
        MACOS_SETUP_LANG="${lang}"
        echo "[ERROR] $(macos_setup_text "${key}" "$@")" >&2
    done
    exit 2
}

macos_setup_choose_lang() {
    local answer
    if [[ -n "${MACOS_SETUP_LANG}" ]]; then
        macos_setup_text lang_set
        return 0
    fi
    if [[ ! -t 0 ]]; then
        MACOS_SETUP_LANG=1
        macos_setup_text lang_noninteractive
        return 0
    fi
    echo "1) English"
    echo "2) 简体中文"
    echo "3) Русский"
    echo "4) 繁體中文"
    echo "Select language. Default is 1 English. Press Enter to use the default."
    echo "请选择语言。默认 1 英语，直接回车使用默认值。"
    echo "Выберите язык. По умолчанию 1, английский. Enter использует значение по умолчанию."
    echo "請選擇語言。預設 1 英語，直接按 Enter 使用預設值。"
    while true; do
        read -r -p "Language / 语言 / Язык / 語言 [1]: " answer || answer=""
        if [[ -z "${answer}" ]]; then
            MACOS_SETUP_LANG=1
            macos_setup_text lang_set
            return 0
        fi
        if macos_setup_lang_valid "${answer}"; then
            MACOS_SETUP_LANG="${answer}"
            macos_setup_text lang_set
            return 0
        fi
        echo "Enter 1, 2, 3, or 4. Press Enter for English."
        echo "请输入 1、2、3 或 4。直接回车使用英语。"
        echo "Введите 1, 2, 3 или 4. Enter выбирает английский."
        echo "請輸入 1、2、3 或 4。直接按 Enter 使用英語。"
    done
}

case "${1:-}" in
    -h|--help)
        macos_setup_print_help
        exit 0
        ;;
esac

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --lang)
            [[ -z "${MACOS_SETUP_LANG}" ]] || macos_setup_early_error dup_lang
            shift
            [[ "$#" -gt 0 ]] || macos_setup_early_error need_lang
            macos_setup_lang_valid "$1" || macos_setup_early_error bad_lang "$1"
            MACOS_SETUP_LANG="$1"
            ;;
        --lang=*)
            [[ -z "${MACOS_SETUP_LANG}" ]] || macos_setup_early_error dup_lang
            macos_setup_lang_valid "${1#--lang=}" || macos_setup_early_error bad_lang "${1#--lang=}"
            MACOS_SETUP_LANG="${1#--lang=}"
            ;;
        --cn-mirror)
            [[ -z "${MACOS_SETUP_CN_MIRROR}" ]] || macos_setup_early_error dup_mirror
            MACOS_SETUP_CN_MIRROR=1
            ;;
        -*)
            macos_setup_early_error bad_opt "$1" "$0"
            ;;
        *)
            [[ -z "${MACOS_SETUP_NAME}" ]] || macos_setup_early_error extra_arg "$0"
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
    [[ ! -L "${file}" ]] || macos_setup_die_text symlink "${file}"
    [[ -e "${file}" ]] || return 0
    [[ -f "${file}" && -r "${file}" && -w "${file}" ]] || macos_setup_die_text not_file "${file}"
    awk -v b="${MACOS_SETUP_BLOCK_BEGIN}" -v e="${MACOS_SETUP_BLOCK_END}" '
        $0 == b { begins++; if (inside) bad = 1; inside = 1 }
        $0 == e { ends++; if (!inside) bad = 1; inside = 0 }
        END { exit (bad || inside || begins != ends || begins > 1) }
    ' "${file}" || macos_setup_die_text bad_block "${file}"
}

macos_setup_check_environment() {
    macos_setup_text check_env
    [[ "$(uname -s)" == Darwin ]] || macos_setup_die_text only_macos
    [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" != 1 ]] || macos_setup_die_text rosetta
    [[ "$(uname -m)" == arm64 ]] || macos_setup_die_text intel
    [[ "${EUID}" -ne 0 ]] || macos_setup_die_text no_root
    [[ " $(id -Gn) " == *" admin "* ]] || macos_setup_die_text not_admin "$(id -un)"
    [[ -n "${HOME:-}" && -d "${HOME}" && -w "${HOME}" ]] || macos_setup_die_text home_bad
    [[ -z "${ZDOTDIR:-}" || "${ZDOTDIR}" == "${HOME}" ]] || macos_setup_die_text zdotdir "${ZDOTDIR}"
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
        macos_setup_text mirror_flag
        return 0
    fi
    if [[ ! -t 0 ]]; then
        macos_setup_text mirror_noninteractive
    else
        macos_setup_text mirror_hint
        while true; do
            read -r -p "$(macos_setup_text mirror_prompt)" answer || answer=""
            case "${answer}" in
                "")
                    macos_setup_text mirror_official
                    break
                    ;;
                y|Y|yes|YES)
                    MACOS_SETUP_CN_MIRROR=1
                    macos_setup_enable_cn_mirrors
                    macos_setup_text mirror_flag
                    return 0
                    ;;
                n|N|no|NO)
                    macos_setup_text mirror_official
                    break
                    ;;
                *)
                    macos_setup_text mirror_invalid
                    ;;
            esac
        done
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

macos_setup_current_name() {
    scutil --get ComputerName 2>/dev/null || hostname
}

macos_setup_read_name() {
    local current
    current=$(macos_setup_current_name)
    if [[ -n "${MACOS_SETUP_NAME}" ]]; then
        macos_setup_name_valid "${MACOS_SETUP_NAME}" || macos_setup_die_text name_invalid
        return 0
    fi
    if [[ ! -t 0 ]]; then
        MACOS_SETUP_KEEP_NAME=1
        macos_setup_text keep_name_noninteractive "${current}"
        return 0
    fi
    macos_setup_text current_user "$(id -un)" "${current}"
    macos_setup_text name_default_hint
    while true; do
        read -r -p "$(macos_setup_text name_prompt "${current}")" MACOS_SETUP_NAME || macos_setup_die_text cancelled
        if [[ -z "${MACOS_SETUP_NAME}" ]]; then
            MACOS_SETUP_KEEP_NAME=1
            macos_setup_text keep_name "${current}"
            return 0
        fi
        if macos_setup_name_valid "${MACOS_SETUP_NAME}"; then
            return 0
        fi
        macos_setup_text name_invalid_keep
    done
}

macos_setup_set_name() {
    local key
    if [[ "${MACOS_SETUP_KEEP_NAME}" == 1 ]]; then
        macos_setup_text keep_name_step "$(macos_setup_current_name)"
        return 0
    fi
    macos_setup_text set_name_step "${MACOS_SETUP_NAME}"
    sudo -v || macos_setup_die_text sudo_fail
    for key in ComputerName LocalHostName HostName; do
        sudo scutil --set "${key}" "${MACOS_SETUP_NAME}" || macos_setup_die_text set_name_fail "${key}"
        [[ "$(scutil --get "${key}")" == "${MACOS_SETUP_NAME}" ]] || macos_setup_die_text set_name_mismatch "${key}"
    done
}

macos_setup_show_hidden_files() {
    macos_setup_text hidden_step
    defaults write com.apple.finder AppleShowAllFiles -bool true
    [[ "$(defaults read com.apple.finder AppleShowAllFiles)" == 1 ]] || macos_setup_die_text hidden_fail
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
    macos_setup_text brew_step
    eval "$(macos_setup_render_mirrors)"
    if [[ -x "${MACOS_SETUP_BREW_BIN}" ]]; then
        macos_setup_text brew_present
    else
        installer="${MACOS_SETUP_WORK_DIR}/brew-install.sh"
        if ! macos_setup_download "${MACOS_SETUP_BREW_INSTALLER}" "${installer}"; then
            [[ -n "${MACOS_SETUP_BREW_INSTALLER_MIRROR}" ]] || macos_setup_die_text brew_download_fail
            macos_setup_text brew_mirror "${MACOS_SETUP_BREW_INSTALLER_MIRROR}"
            macos_setup_download "${MACOS_SETUP_BREW_INSTALLER_MIRROR}" "${installer}" || macos_setup_die_text brew_download_fail
        fi
        [[ -s "${installer}" ]] || macos_setup_die_text brew_empty
        sudo -v || macos_setup_die_text sudo_fail
        NONINTERACTIVE=1 /bin/bash "${installer}" || macos_setup_die_text brew_install_fail
        [[ -x "${MACOS_SETUP_BREW_BIN}" ]] || macos_setup_die_text brew_missing "${MACOS_SETUP_BREW_BIN}"
    fi
    shellenv=$("${MACOS_SETUP_BREW_BIN}" shellenv bash)
    eval "${shellenv}"
    [[ -n "${HOMEBREW_PREFIX:-}" ]] || macos_setup_die_text brew_shellenv
}

macos_setup_install_packages() {
    local python_formula
    macos_setup_text pkg_step
    HOMEBREW_NO_ASK=1 brew install --formula go rustup nvm python3 || macos_setup_die_text pkg_fail

    # 固定到 python@3.x，虚拟环境不随 python3 别名漂移。
    python_formula=$(brew --cellar python3)
    MACOS_SETUP_PYTHON_SERIES=${python_formula##*/python@}
    [[ "${MACOS_SETUP_PYTHON_SERIES}" =~ ^[0-9]+\.[0-9]+$ ]] || macos_setup_die_text python_series "${python_formula}"

    if [[ -d "${MACOS_SETUP_VSCODE_APP}" ]] && ! brew list --cask visual-studio-code >/dev/null 2>&1; then
        macos_setup_text vscode_manual
    else
        HOMEBREW_NO_ASK=1 brew install --cask visual-studio-code || macos_setup_die_text vscode_fail
    fi
}

macos_setup_install_toolchains() {
    local venv="${HOME}/.venvs/python${MACOS_SETUP_PYTHON_SERIES}"
    local python_bin="${HOMEBREW_PREFIX}/opt/python@${MACOS_SETUP_PYTHON_SERIES}/bin/python${MACOS_SETUP_PYTHON_SERIES}"

    mkdir -p "${HOME}/go"

    macos_setup_text rust_step
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" \
        "${HOMEBREW_PREFIX}/opt/rustup/bin/rustup" update stable --no-self-update || macos_setup_die_text rust_fail
    CARGO_HOME="${HOME}/.cargo" RUSTUP_HOME="${HOME}/.rustup" \
        "${HOMEBREW_PREFIX}/opt/rustup/bin/rustup" default stable || macos_setup_die_text rust_fail

    macos_setup_text node_step
    mkdir -p "${HOME}/.nvm"
    # nvm 不保证兼容 set -eu，放在独立子 shell 中执行。
    (
        set +eu +o pipefail
        export NVM_DIR="${HOME}/.nvm"
        . "${HOMEBREW_PREFIX}/opt/nvm/nvm.sh" --no-use || exit 1
        nvm install --lts --default || exit 1
    ) || macos_setup_die_text node_fail

    macos_setup_text venv_step "${venv}"
    if [[ -e "${venv}" || -L "${venv}" ]]; then
        [[ -f "${venv}/pyvenv.cfg" ]] || macos_setup_die_text venv_not "${venv}"
        "${venv}/bin/python" -I -c 'import pip' >/dev/null 2>&1 || macos_setup_die_text venv_broken "${venv}"
        macos_setup_text venv_kept
    else
        mkdir -p "${HOME}/.venvs"
        if ! "${python_bin}" -I -m venv "${venv}"; then
            rm -rf -- "${venv}"
            macos_setup_die_text venv_fail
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

EOF
    macos_setup_text comment_python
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
            macos_setup_text unchanged "${file}"
            return 0
        fi
        /bin/zsh -n "${MACOS_SETUP_PROFILE_TMP}" || macos_setup_die_text profile_syntax "${file}"
        backup="${file}.bak-$(date +%Y%m%d-%H%M%S)"
        [[ ! -e "${backup}" ]] || macos_setup_die_text backup_exists "${backup}"
        cp -p "${file}" "${backup}"
        cmp -s "${file}" "${backup}" || macos_setup_die_text backup_fail "${backup}"
        macos_setup_text backed_up "${backup}"
    else
        cat "${block}" >"${MACOS_SETUP_PROFILE_TMP}"
        chmod 644 "${MACOS_SETUP_PROFILE_TMP}"
    fi
    mv -f -- "${MACOS_SETUP_PROFILE_TMP}" "${file}"
    MACOS_SETUP_PROFILE_TMP=""
    macos_setup_text updated "${file}"
}

macos_setup_write_cargo_mirror() {
    local file="${HOME}/.cargo/config.toml" block outside backup
    mkdir -p "${HOME}/.cargo"
    [[ ! -L "${file}" ]] || macos_setup_die_text symlink "${file}"
    macos_setup_check_profile "${file}"
    block="${MACOS_SETUP_WORK_DIR}/cargo-mirror"
    if [[ "${MACOS_SETUP_CN_MIRROR}" == 1 ]]; then
        outside=$(macos_setup_outside_block "${file}")
        if printf '%s\n' "${outside}" | grep -Eq '^[[:space:]]*(\[source\.crates-io\]|replace-with[[:space:]]*=)'; then
            macos_setup_text cargo_kept "${file}"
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
        [[ ! -e "${backup}" ]] || macos_setup_die_text backup_exists "${backup}"
        cp -p "${file}" "${backup}"
        cmp -s "${file}" "${backup}" || macos_setup_die_text backup_fail "${backup}"
        macos_setup_text backed_up "${backup}"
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
        macos_setup_text removed "${file}"
        return 0
    fi
    mv -f -- "${MACOS_SETUP_PROFILE_TMP}" "${file}"
    MACOS_SETUP_PROFILE_TMP=""
    macos_setup_text updated "${file}"
}

macos_setup_write_profiles() {
    macos_setup_text profile_step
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
    local verify_load verify_item verify_node verify_venv_on verify_python verify_venv
    macos_setup_text verify_step
    [[ -d "${MACOS_SETUP_VSCODE_APP}" ]] || macos_setup_die_text vscode_missing "${MACOS_SETUP_VSCODE_APP}"
    verify_load=$(macos_setup_text verify_load)
    verify_item=$(macos_setup_text verify_item '%s')
    verify_node=$(macos_setup_text verify_node_lts)
    verify_venv_on=$(macos_setup_text verify_venv_on)
    verify_python=$(macos_setup_text verify_python_venv)
    verify_venv=$(macos_setup_text verify_venv)
    env -i HOME="${HOME}" USER="$(id -un)" TERM=dumb PATH=/usr/bin:/bin:/usr/sbin:/sbin \
        VERIFY_LOAD="${verify_load}" VERIFY_ITEM="${verify_item}" VERIFY_NODE="${verify_node}" \
        VERIFY_VENV_ON="${verify_venv_on}" VERIFY_PYTHON="${verify_python}" VERIFY_VENV="${verify_venv}" \
        /bin/zsh -f -c '
            venv="$HOME/.venvs/python$1"
            macos_setup_same() { [[ -n "$1" && -e "$1" && -e "$2" && "$1" -ef "$2" ]]; }
            macos_setup_fail() { echo "$1" >&2; exit 1; }
            source "$HOME/.zshrc" </dev/null >/dev/null || macos_setup_fail "$VERIFY_LOAD"
            macos_setup_same "$(command -v brew)" "$HOMEBREW_PREFIX/bin/brew" || macos_setup_fail "${VERIFY_ITEM//%s/brew}"
            macos_setup_same "$(command -v go)" "$HOMEBREW_PREFIX/opt/go/libexec/bin/go" || macos_setup_fail "${VERIFY_ITEM//%s/go}"
            macos_setup_same "$(command -v rustc)" "$HOMEBREW_PREFIX/opt/rustup/bin/rustc" || macos_setup_fail "${VERIFY_ITEM//%s/rustc}"
            [[ "$(command -v node)" == "$HOME/.nvm/versions/node/"* ]] || macos_setup_fail "${VERIFY_ITEM//%s/node}"
            [[ "$(nvm version default)" == "$(nvm version "lts/*")" ]] || macos_setup_fail "$VERIFY_NODE"
            [[ -z "${VIRTUAL_ENV-}" ]] || macos_setup_fail "$VERIFY_VENV_ON"
            macos_setup_same "$(command -v python3)" "$HOMEBREW_PREFIX/opt/python@$1/bin/python$1" || macos_setup_fail "${VERIFY_ITEM//%s/python3}"
            python3 -I -c "import sys; sys.exit(sys.prefix != sys.base_prefix)" || macos_setup_fail "$VERIFY_PYTHON"
            "$venv/bin/python" -I -c "import sys, pip; sys.exit(sys.prefix == sys.base_prefix)" || macos_setup_fail "$VERIFY_VENV"
            go version && rustc --version && cargo --version && node --version && npm --version \
                && python3 --version && python3 -m pip --version && "$venv/bin/python" -m pip --version
        ' verify "${MACOS_SETUP_PYTHON_SERIES}" || macos_setup_die_text verify_fail
}

macos_setup_choose_lang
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
macos_setup_text done
rm -rf -- "${SCRIPT_DIR}/${SCRIPT_NAME}"
