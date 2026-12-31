<!-- TOC -->

- [shell\_tools](#shell_tools)
- [1. 系统初始化与账号](#1-系统初始化与账号)
  - [1.1. setup\_ubuntu20.sh —— Ubuntu 20+ 基线初始化](#11-setup_ubuntu20sh--ubuntu-20-基线初始化)
  - [1.2. ubuntu20+adduser\_to\_login.sh —— 添加可登录用户](#12-ubuntu20adduser_to_loginsh--添加可登录用户)
  - [1.3. create\_restricted\_user.sh —— 添加受限用户](#13-create_restricted_usersh--添加受限用户)
  - [1.4. optimize\_network.sh —— 系统网络调优（51200 并发）](#14-optimize_networksh--系统网络调优51200-并发)
  - [1.5. ubuntu\_cn\_dir\_to\_en\_dir.sh —— 中文用户目录改英文](#15-ubuntu_cn_dir_to_en_dirsh--中文用户目录改英文)
  - [1.6. ubuntu20+\_disable\_ubuntu\_pro.sh —— 关闭 Ubuntu Pro / ESM](#16-ubuntu20_disable_ubuntu_prosh--关闭-ubuntu-pro--esm)
  - [1.7. ubuntu22.04+_setup-xrdp.sh —— 安装 xrdp 与 XFCE](#17-ubuntu2204_setup-xrdpsh--安装-xrdp-与-xfce)
  - [1.8. macOS\_setup\_develop\_small.sh —— macOS 新机精简开发环境](#18-macos_setup_develop_smallsh--macos-新机精简开发环境)
- [2. 软件安装](#2-软件安装)
  - [2.1. install\_softs.sh —— 常用软件一键聚合安装](#21-install_softssh--常用软件一键聚合安装)
  - [2.2. install\_docker.sh](#22-install_dockersh)
  - [2.3. install\_redis.sh](#23-install_redissh)
  - [2.4. install\_nginx.sh](#24-install_nginxsh)
  - [2.5. install\_nacos.sh](#25-install_nacossh)
  - [2.6. ftp\_manager.sh —— VSFTPD 安装与 FTP 用户管理](#26-ftp_managersh--vsftpd-安装与-ftp-用户管理)
  - [2.7. install\_mysql.sh —— MySQL 官方 APT 源安装](#27-install_mysqlsh--mysql-官方-apt-源安装)
- [3. Redis 生产配置](#3-redis-生产配置)
  - [3.1. redis\_persistence\_setup.sh —— 持久化与认证配置器](#31-redis_persistence_setupsh--持久化与认证配置器)
- [4. Nginx 调优](#4-nginx-调优)
  - [4.1. nginx\_optimize.sh](#41-nginx_optimizesh)
- [5. SSL/TLS 证书](#5-ssltls-证书)
  - [5.1. auto\_ssl.sh —— 证书自动签发与续期](#51-auto_sslsh--证书自动签发与续期)
  - [5.2. check\_cert.sh —— 证书到期检查](#52-check_certsh--证书到期检查)
- [6. GitHub 仓库版本工具](#6-github-仓库版本工具)
  - [6.1. github\_repo\_version\_scan.sh / .ps1 —— 公开仓](#61-github_repo_version_scansh--ps1--公开仓)
  - [6.2. private\_repo\_tools.sh —— 私有仓（需 PAT）](#62-private_repo_toolssh--私有仓需-pat)
- [7. 图像工具](#7-图像工具)
  - [7.1. imagemagick\_covert\_icons.sh —— Logo 转多尺寸图标](#71-imagemagick_covert_iconssh--logo-转多尺寸图标)
- [8. 网络诊断](#8-网络诊断)
  - [8.1. network\_flow\_watch.sh —— 全接口实时网络流向](#81-network_flow_watchsh--全接口实时网络流向)
- [9. 文件传输](#9-文件传输)
  - [9.1. ssh\_upload.sh —— SSH 文件上传](#91-ssh_uploadsh--ssh-文件上传)

<!-- /TOC -->

# shell_tools

Linux 服务器初始化 / 软件安装 / 生产配置 / 证书 / 仓库版本 / 网络诊断 / 文件传输 / 远程桌面 / macOS 开发环境 的 shell 工具集。
本仓独立维护；xjb_coding 等调用方使用时拉当次 `main`，不把脚本抄走、不把清单冻进插件发版。

人工直接下载时，一键调用形态统一（**分支段是 `main`**）：

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/<脚本名> && chmod a+x ./<脚本名> && ./<脚本名> [参数]
```

全新 macOS 没有 `wget`，改用系统自带的 `curl -fsSLO`，见 1.8。

已经拿到本仓副本的 agent：读当次目录里的文件，不要再 `wget`，也不要 `--no-check-certificate`。每个 `.sh` 开头的「契约」是可直接读的边界（做什么、系统、权限、参数、会改什么、成功后是否自删）；细节以该文件和下面章节为准。不另维护 JSON / SKILL.md。新增脚本带同一套契约即可被发现。

一次性安装、配置和转换入口在所选步骤成功完成后自删；失败、帮助、取消或提前退出时保留。版本工具、FTP 管理菜单、持续监控及含用户上传配置的脚本保留，供重复调用。Ubuntu Pro 入口多处容忍命令失败，尚不能以末尾提示判断全部成功，因此保留供核对；不把退出码当作完整业务验收。

同族脚本的分工：**安装（第 2 节）管「装上」，配置 / 调优（第 3、4 节）管「配好」**——
如 `install_redis.sh` 负责从官方源装 Redis，`redis_persistence_setup.sh` 负责把装好的实例
配成生产形态，二者是上下游不是重复。

# 1. 系统初始化与账号

## 1.1. setup_ubuntu20.sh —— Ubuntu 20+ 基线初始化

装基础工具链（unzip / wget / logrotate / 证书链等）并串起网络调优，新机开荒第一步。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/setup_ubuntu20.sh && chmod a+x ./setup_ubuntu20.sh && sudo ./setup_ubuntu20.sh
```

## 1.2. ubuntu20+adduser_to_login.sh —— 添加可登录用户

创建用户并写入 SSH 公钥。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ubuntu20+adduser_to_login.sh && chmod a+x ./ubuntu20+adduser_to_login.sh && ./ubuntu20+adduser_to_login.sh <username> "<ssh_public_key>"
```

## 1.3. create_restricted_user.sh —— 添加受限用户

创建家目录在 `/usr/local/<用户>` 的 Bash 账号并写入 SSH 公钥，不授予 sudo 权限，也不提供目录隔离。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/create_restricted_user.sh && chmod a+x ./create_restricted_user.sh && ./create_restricted_user.sh <username> "<ssh_public_key>"
```

## 1.4. optimize_network.sh —— 系统网络调优（51200 并发）

文件句柄上限 + 内核网络参数，优化至承载 51200 并发。ipv6 因软件兼容性考虑默认关闭。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/optimize_network.sh && chmod a+x ./optimize_network.sh && ./optimize_network.sh
```

## 1.5. ubuntu_cn_dir_to_en_dir.sh —— 中文用户目录改英文

把中文 Ubuntu 桌面的 XDG 用户目录（桌面/下载/文档等）迁移为英文（Desktop/Downloads/Documents 等），
终端里 cd 不用再敲中文。内容先复制进英文目录，中文目录整体移入
`~/.xdg-user-dirs-cn-backup-<时间戳>/` 备份——不删任何数据，重复执行安全。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ubuntu_cn_dir_to_en_dir.sh && chmod a+x ./ubuntu_cn_dir_to_en_dir.sh && ./ubuntu_cn_dir_to_en_dir.sh
```

- 以目标桌面用户身份直接执行，**不要 sudo**（sudo 后 HOME 指向 /root，脚本会直接拒绝）。
- 默认交互确认后才动目录；无人值守加 `-y`。
- 同名文件以中文目录一侧为准合并进英文目录；原件始终完整留在备份目录。
- 执行完注销重登（或 reboot）生效；确认英文目录内容无缺后可自行删除备份目录。

## 1.6. ubuntu20+_disable_ubuntu_pro.sh —— 关闭 Ubuntu Pro / ESM

用于 Ubuntu 20+：解绑 Ubuntu Pro 订阅，关闭相关后台检查、APT News 和 ESM 提示，
停用 ESM 软件源及相关 APT 配置。脚本不禁用普通 Ubuntu 的 `apt-daily.timer` /
`apt-daily-upgrade.timer`，也不主动关闭普通 Ubuntu 软件源。

```bash
wget https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ubuntu20+_disable_ubuntu_pro.sh && chmod a+x ./ubuntu20+_disable_ubuntu_pro.sh && sudo ./ubuntu20+_disable_ubuntu_pro.sh
```

- 需要 root、APT/dpkg 和 systemd 环境；没有参数或交互确认，执行即修改系统。
- 仓库文件是执行入口，会覆盖生成 `/root/disable-ubuntu-pro.sh` 并立即运行；请用上面的 `sudo` 方式调用。
- 尝试解绑订阅、关闭 APT News，停止并屏蔽 Pro 相关 systemd 单元；禁用 ESM APT hook、源和优先级配置，隐藏 ESM MOTD 并清理相关消息缓存。
- ESM 的 `.list` / `.sources` 文件整体改名为 `原文件名.disabled-by-admin`，保留原内容并停用其中全部配置段；已有同名备份时停止，不覆盖备份。
- **会停止获取 ESM 扩展安全更新**；普通源能提供哪些更新取决于当前 Ubuntu 版本及其支持状态。此脚本适用于明确不再使用 Pro / ESM 的机器。
- 脚本没有自动回滚入口。执行末尾输出单元、APT hook、源和普通 APT 定时器的检查结果；多处命令失败会继续执行，最终完成提示不代表每项修改均成功，需核对这些输出。

## 1.7. ubuntu22.04+_setup-xrdp.sh —— 安装 xrdp 与 XFCE

Ubuntu 22.04 及以上：停掉 GNOME 自带远程桌面，安装 xrdp、xorgxrdp 和 XFCE，
给当前用户写 `~/.xsession`，启用并重启 xrdp，再按本机已启用的防火墙放行 `3389/tcp`。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ubuntu22.04+_setup-xrdp.sh && chmod a+x ./ubuntu22.04+_setup-xrdp.sh && ./ubuntu22.04+_setup-xrdp.sh
```

- 以要登录远程桌面的普通用户执行，不要 root，也不要用 `sudo` 包住整个脚本；提权只发生在脚本内部。
- 仅支持 Ubuntu 22.04+、sudo 和正在运行的 systemd。没有参数。
- 会停止并禁用已安装的 `gnome-remote-desktop`（系统级和当前用户级）。正在使用的 GNOME 远程桌面会断开。
- 安装 `xrdp`、`xorgxrdp`、`xfce4`、`xfce4-goodies`，不覆盖已有软件包配置。`xfce4-goodies` 会带上一整套 XFCE 组件。
- 只给当前用户写 `~/.xsession`（执行 `/usr/bin/startxfce4`）。内容不同时先备份为 `~/.xsession.bak-<时间戳>`。
- 把 `xrdp` 用户加入 `ssl-cert` 后重启 xrdp，使证书私钥的组权限生效。已有 xrdp 会话会断开。
- 防火墙只处理已经启用的规则：ufw 已启用则放行；否则 firewalld 在运行则永久放行并重载；否则 iptables INPUT 存在 DROP 或 REJECT 时插入 IPv4 放行。这条 iptables 规则重启后不保留。没有活跃防火墙则不改规则，也不主动打开防火墙。
- 云服务器安全组需要另行放行 `3389/tcp`。xrdp 默认监听所有接口。
- 用 Windows App 连接 `局域网IP:3389`，Session 选 Xorg，用户名是执行脚本的用户，密码是该用户的系统登录密码。`/etc/xrdp/xrdp.ini` 没有 `[Xorg]` 时脚本会警告。
- 可以重复执行。3389 未监听时以非零状态退出。
- 执行成功后删除当前目录下的脚本自身；中途失败或 3389 未监听则保留。

## 1.8. macOS_setup_develop_small.sh —— macOS 新机精简开发环境

新 Mac 一键配置开发环境。仅支持 Apple Silicon；用管理员账户直接运行，不要加 `sudo`。

```bash
curl -fsSLO https://raw.githubusercontent.com/0xdevelop/shell_tools/main/macOS_setup_develop_small.sh && chmod a+x ./macOS_setup_develop_small.sh && ./macOS_setup_develop_small.sh
```

**安装内容**

- 始终安装：Command Line Tools、Homebrew、Go、Rust、Node（最新 LTS）、Python、VS Code。
- 可选工具：运行时在勾选列表中选择。默认勾选 `git` `wget` `jq` `ripgrep` `tree`，**不改动直接回车就会安装这 5 个**；其余默认不勾：`git-lfs` `yq` `fd` `fzf` `htop` `tmux` `gh` `gnupg`，以及开发环境 `java`（Temurin 25 LTS + Maven + Gradle）、`container`（colima + docker CLI）、`db`（mysql、psql、redis 客户端）、`k8s`（kubectl + helm + k9s）、`pytools`（uv + pipx）、`cross`（mingw-w64 + musl-cross 交叉编译器，约 3 GB；musl-cross 来自第三方 tap `filosottile/musl-cross`）。
- 完整 Xcode：下载需要 Apple ID，脚本无法代为下载。已有 `Xcode_*.xip` 时，运行时输入路径或用 `--xcode-xip` 安装；不提供则不装。

**运行过程**

1. 依次询问语言、电脑名、是否使用中国大陆镜像、可选工具、Xcode `.xip` 路径。全部直接回车，即默认英语（default english）、电脑名不变、使用官方源、安装默认勾选的 `git` `wget` `jq` `ripgrep` `tree`、不装 Xcode。
2. 列出将要做的改动，回车后开始。整个过程只需输入一次登录密码。
3. 每步显示 `[序号/总数 用时]`，通常 20–60 分钟，请接通电源。
4. 完成后退出并重新打开终端。选了 `container` 时，首次使用 docker 前执行 `colima start`。

**参数**（省略时询问；没有终端时取默认值）

| 参数 | 说明 | 默认 |
| --- | --- | --- |
| `--lang 1\|2\|3\|4` | 1 英语、2 简体中文、3 俄语、4 繁体中文 | 默认英语（default english），直接回车即英语 |
| `--cn-mirror` | Homebrew、Go、Rust、Node、pip、npm、cargo 改用中国大陆镜像 | 官方源；重跑时沿用上次选择 |
| `--with 名称,…` | 可选工具；另有 `default`（默认勾选项）、`all`、`none` | `default`，即 `git` `wget` `jq` `ripgrep` `tree` |
| `--locale 名称` | 标记块中的 `LANG`、`LC_ALL`，须为 `locale -a` 列出的 UTF-8 语言环境，如 `zh_CN.UTF-8` | `en_US.UTF-8`（命令输出跨平台一致）；重跑时沿用上次的值 |
| `--xcode-xip 路径` | 从本地 `.xip` 安装完整 Xcode，并接受其许可协议 | 不装 |
| `<电脑名>` | 1–63 位英文字母、数字、连字符 | 不改 |

**改动范围**

- 系统：电脑名（仅在指定时修改）；Finder 显示隐藏文件。
- shell 配置：在 `~/.bash_profile`、`~/.zshrc` 中写入标记块（启用镜像时还有 `~/.cargo/config.toml`），原文件先备份为 `<原文件>.bak-<时间>`，重跑只替换标记块。标记块包含各工具的 PATH、`LANG`/`LC_ALL`（默认 `en_US.UTF-8`，见 `--locale`），以及 `ll` `la` `l` 别名。
- Python：另建 `~/.venvs/python3.x` 虚拟环境，不自动激活。
- 日志：`~/Library/Logs/macOS_setup_develop_small/`。

**失败与重跑**

失败时显示停在哪一步、日志位置和继续执行的命令。已完成的步骤保留，按提示重跑即可。成功后脚本删除自身；位于 git 仓库内时保留。

# 2. 软件安装

## 2.1. install_softs.sh —— 常用软件一键聚合安装

菜单入口：按选择运行本仓的 `install_docker.sh`、`install_redis.sh` 或
`install_nginx.sh`，每次只选一项。直接安装对应软件也可用 2.2-2.5。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_softs.sh && chmod a+x ./install_softs.sh && ./install_softs.sh
```

## 2.2. install_docker.sh

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_docker.sh && chmod a+x ./install_docker.sh && ./install_docker.sh
```

## 2.3. install_redis.sh

从 Redis 官方 apt 源安装。装完的生产配置（持久化 / ACL）见第 3 节。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_redis.sh && chmod a+x ./install_redis.sh && ./install_redis.sh
```

## 2.4. install_nginx.sh

从 Nginx 官方源安装到 Ubuntu。装完的并发调优见 4.1。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_nginx.sh && chmod a+x ./install_nginx.sh && ./install_nginx.sh
```

## 2.5. install_nacos.sh

安装 Nacos（固定配置写死在脚本内，不提供环境变量覆盖——改配置直接改脚本头部常量段）。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_nacos.sh && chmod a+x ./install_nacos.sh && sudo ./install_nacos.sh
```

## 2.6. ftp_manager.sh —— VSFTPD 安装与 FTP 用户管理

Ubuntu / Debian 交互式 FTP 管理：菜单 1 安装初始化，菜单 2 创建用户并绑定目录。
使用 chroot 限定访问目录，ACL 授予读写权限，保留目录 owner/group。

```bash
wget https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ftp_manager.sh && chmod a+x ./ftp_manager.sh && sudo ./ftp_manager.sh
```

- 初始化会备份配置、重启 VSFTPD；UFW 启用时放行端口 `21`、`30000:30100`。
- 云服务器还需放行安全组；NAT 环境可能需要设置 `pasv_address`。
- 默认普通 FTP，不加密；公网使用需配置 FTPS 或 VPN。

## 2.7. install_mysql.sh —— MySQL 官方 APT 源安装

Ubuntu / Debian 新装 MySQL Community Server，使用 `repo.mysql.com` 官方 APT 源。
交互选择 **8.0 或 LTS 长期支持系列**，安装所选系列的最新补丁包；不提供 Innovation、测试版或 NDB Cluster。
菜单从当前系统代号和 CPU 架构对应的官方包索引生成，仅显示实际有服务端包的系列，不跨发行版借用源。

```bash
wget https://raw.githubusercontent.com/0xdevelop/shell_tools/main/install_mysql.sh && chmod a+x ./install_mysql.sh && sudo ./install_mysql.sh
```

- 需要 root、交互终端和运行中的 systemd。先安装下载与签名校验工具，再显示版本菜单；输入 `0` 退出，选择后再次确认安装。
- 通过 HTTPS 获取官方公钥并核对指纹，验证仓库签名与包索引 SHA-256；APT 继续校验实际安装包。
- 检测到已有 MySQL / MariaDB / Percona 服务端、非空 `/var/lib/mysql` 或已有 MySQL 官方源时停止，不自动升级、降级或覆盖现有配置。
- 安装时按官方软件包提示配置 root 认证。安装后启用并启动 `mysql.service`，连接本地 socket 执行 `SELECT VERSION()`；需要密码时交互输入，不将密码写入脚本或命令参数。
- 写入 `/etc/apt/sources.list.d/mysql-community.list`、`/etc/apt/preferences.d/mysql-community` 和 `/usr/share/keyrings/mysql-community.gpg`，后续 APT 更新沿用选定系列。
- 下载和校验中间文件位于脚本目录的 `tmp/`，退出时清理本次临时目录。安装失败不自动卸载软件或回滚 APT 配置，需按错误信息检查。

官方说明：[MySQL APT 安装指南](https://dev.mysql.com/doc/mysql-apt-repo-quick-guide/en/) /
[当前仓库版本列表](https://dev.mysql.com/downloads/repo/apt/)。仓库提供安装包不等同于该系列仍处于支持期。

# 3. Redis 生产配置

## 3.1. redis_persistence_setup.sh —— 持久化与认证配置器

生产机 Redis（7/8）配置器：开启 RDB + AOF 双持久化、驱逐策略钉死 `noeviction`
（适配「不用 TTL、数据生命周期由程序显式管理」的存储型用法——任何 LRU 驱逐都等于
静默丢数据）、可选启用 ACL 命名用户并关闭 default。与 2.3 的分工：先 `install_redis.sh`
装上，再用本脚本配成生产形态。

交互式：全部变更先 diff 预览、确认后才写入，不适合无人值守。需要 root。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/redis_persistence_setup.sh && chmod a+x ./redis_persistence_setup.sh && sudo ./redis_persistence_setup.sh
```

不带参数自动找 `/etc/redis/redis.conf` 等常见路径，也可显式指定：

```
sudo ./redis_persistence_setup.sh /path/to/redis.conf
```

改参数只动脚本**头部「配置区」**，执行段不需要读：

| 变量 | 含义 |
| --- | --- |
| `REDIS_DIRECTIVES` | 持久化与内存目标值数组，`key\|目标行` 一行一项、行行带注释；加新指令往数组添一行即可 |
| `REDIS_DIRECTIVES_V7` | 仅 Redis >=7 生效的指令（multipart AOF 目录） |
| `REDIS_MAXMEMORY` | 空 = 不改机器现状；填值（如 `8gb`）才写。noeviction 下内存满表现为写报错，设了上限必须配容量告警 |
| `ACL_USER_RULES` | ACL 用户权限，默认 `~* &* +@all`；生产建议收窄：`~* &* +@all -flushall -flushdb -debug -shutdown` |
| `ACL_MIN_PASSWORD_LENGTH` | 密码最短长度，短于此值二次确认 |
| `AOF_WAIT_TIMEOUT_SECONDS` | 运行时开启 AOF 后等待 rewrite 收敛的超时 |
| `REDIS_MIN_MAJOR` | 支持的最低主版本 |

`appendfsync` 默认 `everysec`（掉电最多丢 1 秒已确认写）；账本级零窗口改 `always`，
吞吐降一个量级。

行为边界：

- 原配置硬备份 + cmp 校验（备份失败绝不动原文件）；原子替换 + 写后 SHA-256 复核。
- 对运行中的实例安全执行 RDB→AOF 切换（`CONFIG SET` 后等 rewrite 完成、带超时）——
  避免「只改配置就重启 → 空 AOF 把存量数据清零」。
- ACL：命名用户 + SHA-256 密码 hash（明文不落盘）、关 default、禁 requirepass；
  兼容外部 aclfile 与 conf 内 user（互斥检查）。
- 环境体检只警告不改值：bind 全接口 / protected-mode off / 副本实例关 default 会断主从认证。
- **不自动重启 Redis**；不改 `dir`、不递归改 `include`、相对路径 aclfile 直接拒绝。

# 4. Nginx 调优

## 4.1. nginx_optimize.sh

改写 `nginx.conf` 的并发相关参数（worker 连接数等）。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/nginx_optimize.sh && chmod a+x ./nginx_optimize.sh && sudo ./nginx_optimize.sh
```

# 5. SSL/TLS 证书

## 5.1. auto_ssl.sh —— 证书自动签发与续期

签发证书并配置定时续期。

```
# 交互式一键
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/auto_ssl.sh && chmod a+x ./auto_ssl.sh && sudo ./auto_ssl.sh

# 显式传参
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/auto_ssl.sh && chmod a+x ./auto_ssl.sh && sudo ./auto_ssl.sh -nginx_web_root /testberoot -domain www.test.com -email testtest@gmail.com
```

## 5.2. check_cert.sh —— 证书到期检查

检查指定证书文件的到期时间（与 5.1 分工：签发续期归 auto_ssl，巡检归本脚本）。

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/check_cert.sh && chmod a+x ./check_cert.sh && ./check_cert.sh /path/to/your/certificate.crt
```

# 6. GitHub 仓库版本工具

公开仓走 6.1（无凭据），私有仓走 6.2（需 GitHub PAT）——同一族能力按仓可见性分两个脚本，不重复。

## 6.1. github_repo_version_scan.sh / .ps1 —— 公开仓

仅支持公开 GitHub 仓。四个子命令（`$..._REPO_URI` 形如 `github.com/user/repo`）：

监测两个同步库是否需要更新：

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/github_repo_version_scan.sh && chmod a+x ./github_repo_version_scan.sh && ./github_repo_version_scan.sh --check_need_update $CURRENT_REPO_URI $REMOTE_REPO_URI
```

获取指定库 latest 版本名：

```
./github_repo_version_scan.sh --get_latest_version $REMOTE_REPO_URI
```

获取指定库 latest 版本 upload_url：

```
./github_repo_version_scan.sh --get_latest_upload_url github.com/user/repo
```

检查 latest assets 中是否存在指定文件：

```
./github_repo_version_scan.sh --check_file_exist_from_repo_latest github.com/user/repo testfile.zip
```

Windows（PowerShell，常用于 GitHub Actions）：

```
Invoke-WebRequest -Uri https://raw.githubusercontent.com/0xdevelop/shell_tools/main/github_repo_version_scan.ps1 -OutFile github_repo_version_scan.ps1
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
. ./github_repo_version_scan.ps1
$file_exist = Check-FileExistFromRepoLatest -Repo "github.com/$env:GITHUB_REPOSITORY" -FileName "$env:over_file_name"
echo "file_exist=$file_exist" | Out-File -FilePath $env:GITHUB_ENV -Encoding utf8 -Append
```

## 6.2. private_repo_tools.sh —— 私有仓（需 PAT）

下载脚本本体：

```
wget --no-check-certificate https://raw.githubusercontent.com/0xdevelop/shell_tools/main/private_repo_tools.sh && chmod a+x ./private_repo_tools.sh
```

四个子命令（`${GITHUB_PAT}` 为访问令牌）：

```
# latest 版本名
./private_repo_tools.sh -get_latest_releases_name ${GITHUB_PAT} owner/repo

# 指定 release 的 upload_url
./private_repo_tools.sh -get_releases_upload_url ${GITHUB_PAT} owner/repo ${release_name}

# 两库版本对比是否需更新
./private_repo_tools.sh -check_repo_need_update ${GITHUB_PAT} ${owner}/${repo} ${remote_owner}/${remote_repo}

# 下载指定 release 的 assets（文件名或 all）
./private_repo_tools.sh -download_private_repo_asstes ${GITHUB_PAT} ${owner}/${repo} ${release_name} ${assets_file_name}|all ${save_dir}
```

# 7. 图像工具

## 7.1. imagemagick_covert_icons.sh —— Logo 转多尺寸图标

用 ImageMagick 把一张 Logo 批量转出多平台图标尺寸。

```
# 默认路径
wget --no-check-certificate --secure-protocol=TLSv1_2 https://raw.githubusercontent.com/0xdevelop/shell_tools/main/imagemagick_covert_icons.sh && chmod a+x ./imagemagick_covert_icons.sh && ./imagemagick_covert_icons.sh

# 自定义 Logo 路径
./imagemagick_covert_icons.sh ./my_logo.png
```

# 8. 网络诊断

## 8.1. network_flow_watch.sh —— 全接口实时网络流向

Linux 实时抓包，显示接口、方向、地址、协议和长度。需要 tcpdump 和抓包权限。
默认覆盖物理与虚拟接口，排除当前 SSH 会话；按 `Ctrl+C` 退出。

```bash
sudo apt-get update && sudo apt-get install -y tcpdump
wget https://raw.githubusercontent.com/0xdevelop/shell_tools/main/network_flow_watch.sh && chmod a+x ./network_flow_watch.sh && ./network_flow_watch.sh
./network_flow_watch.sh -i wg0
./network_flow_watch.sh -- 'host 10.0.0.8 and port 443'
```

`--include-ssh` 包含当前 SSH 会话，`--list-interfaces` 列出接口。
隧道包可能在多个接口重复出现；旧版 libpcap 可能不显示接口名。

# 9. 文件传输

## 9.1. ssh_upload.sh —— SSH 文件上传

通过私钥和指定端口，将本地文件上传到多台服务器，自动创建远端目录并覆盖同名文件。

```bash
wget https://raw.githubusercontent.com/0xdevelop/shell_tools/main/ssh_upload.sh && chmod a+x ./ssh_upload.sh
```

先修改脚本开头的配置，再运行 `./ssh_upload.sh`：

```bash
LOCAL_DIR="/data/files"
REMOTE_DIR="/opt/files"
SSH_PRIVATE_KEY="$HOME/.ssh/id_ed25519"
FILE_NAME="*"
AUTO_ROUTE=false
TARGET_REMOTES=(
    "deploy@192.0.2.10:22"
    "deploy@192.0.2.11:2222"
)
```

- `FILE_NAME` 填文件名；`"*"` 上传所有文件，包含隐藏文件，不递归子目录。
- 全程无交互；公钥需已配置到远端，加密私钥需提前加载到 ssh-agent。
- 逐文件反馈结果，失败后继续；全部成功返回 `0`，存在失败返回 `1`。
- `AUTO_ROUTE=true` 仅用于 Linux：目标走 `docker0` / `br-*` 时，经唯一默认网关添加 `/32` 路由。需要 root 或 CAP_NET_ADMIN，影响本机所有进程；重启后再次运行会补齐。
- 本地需要 OpenSSH 9.0+，远端启用 SFTP；首次自动记录主机指纹，指纹变化则失败。
