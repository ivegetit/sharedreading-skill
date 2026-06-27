#!/bin/bash
# ============================================================
# sharedreading_config.sh
# SharedReading 工作流系统 — 全局配置文件
# 所有路径、常量、默认值集中管理
# ============================================================

# --- 根目录 ---
SR_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SR_PROJECTS="${SR_ROOT}/projects"
SR_TEMPLATES="${SR_ROOT}/templates"

# --- 项目文件命名 ---
# 每个项目文件夹下自动生成以下文件：
FILE_OVERVIEW="OVERVIEW.md"       # 项目概要（LLM可读）
FILE_TASKS="TASKS.md"             # 任务清单（LLM可读）
FILE_PROGRESS="PROGRESS_LOG.md"   # 进度日志（每小时更新）
FILE_SAFETY="SAFETY_REVIEW.md"    # 安全审查报告
FILE_CONTEXT="CONTEXT.md"         # 上下文快照（供LLM接续任务）

# --- 日志配置 ---
LOG_DIR="${SR_ROOT}/logs"
LOG_FILE="${LOG_DIR}/sharedreading.log"
mkdir -p "$LOG_DIR"

# --- 时间戳 ---
timestamp() {
    date "+%Y-%m-%d %H:%M:%S"
}

timestamp_compact() {
    date "+%Y%m%d-%H%M%S"
}

# --- 颜色输出 ---
COLOR_RESET='\033[0m'
COLOR_GREEN='\033[0;32m'
COLOR_YELLOW='\033[1;33m'
COLOR_RED='\033[0;31m'
COLOR_BLUE='\033[0;34m'
COLOR_CYAN='\033[0;36m'

log_info()    { echo -e "${COLOR_GREEN}[INFO]${COLOR_RESET}  $(timestamp)  $*"; }
log_warn()    { echo -e "${COLOR_YELLOW}[WARN]${COLOR_RESET}  $(timestamp)  $*"; }
log_error()   { echo -e "${COLOR_RED}[ERROR]${COLOR_RESET} $(timestamp)  $*"; }
log_step()    { echo -e "${COLOR_CYAN}[STEP]${COLOR_RESET}  $(timestamp)  $*"; }
log_header()  { echo -e "${COLOR_BLUE}============================================================${COLOR_RESET}"; echo -e "${COLOR_BLUE}  $*${COLOR_RESET}"; echo -e "${COLOR_BLUE}============================================================${COLOR_RESET}"; }

# --- 写入日志文件 ---
write_log() {
    echo "[$(timestamp)] $*" >> "$LOG_FILE"
}

# --- 安全检查清单 ---
# 每项用 : 分隔：检查项:严重程度(critical/high/medium/low):描述
SAFETY_CHECKLIST=(
    "数据泄露风险:critical:任务是否涉及敏感数据（密码/API密钥/个人信息）的存储或传输"
    "命令注入风险:critical:任务是否包含动态命令执行或未校验的用户输入"
    "文件系统安全:high:任务是否会删除/修改系统关键文件或非项目文件"
    "网络访问安全:high:任务是否会连接外部服务或下载未验证的代码"
    "权限提升风险:high:任务是否涉及sudo/root操作或权限变更"
    "依赖安全:medium:任务引入的第三方依赖是否有已知漏洞"
    "资源消耗:medium:任务是否可能导致CPU/内存/磁盘耗尽"
    "数据完整性:medium:任务是否有可能导致数据丢失或损坏"
    "并发安全:low:任务是否处理多进程/多线程共享资源"
    "日志安全:low:任务日志中是否会记录敏感信息"
)

# --- 项目模板元信息 ---
SR_VERSION="1.0.0"
SR_AUTHOR="SharedReading Workflow System"
SR_LLM_COMPATIBLE="true"  # 所有生成文件均采用Markdown格式，方便LLM读取
