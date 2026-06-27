#!/bin/bash
# ============================================================
# sharedreading.sh — SharedReading 工作流系统主脚本
#
# 用法:
#   bash sharedreading.sh init <project_name>      初始化新项目
#   bash sharedreading.sh review <project_name>     安全审查
#   bash sharedreading.sh progress <project_name>   更新进度日志
#   bash sharedreading.sh context <project_name>    更新上下文快照
#   bash sharedreading.sh status <project_name>     查看项目状态
#   bash sharedreading.sh update <project_name> <task_id> <status>  更新任务状态
#   bash sharedreading.sh list                      列出所有项目
#   bash sharedreading.sh cron-setup <project_name> 设置每小时自动更新
#   bash sharedreading.sh full-init <project_name>  完整初始化(init+review+context+cron)
#
# 所有项目文件输出到: projects/<project_name>/
# ============================================================

set -euo pipefail

# --- 加载配置 ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/sharedreading_config.sh"

# ============================================================
# 工具函数
# ============================================================

# 验证项目名是否合法
validate_project_name() {
    local name="$1"
    if [[ -z "$name" ]]; then
        log_error "项目名不能为空"
        return 1
    fi
    if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        log_error "项目名只能包含字母、数字、下划线和连字符: $name"
        return 1
    fi
    return 0
}

# 获取项目目录
project_dir() {
    echo "${SR_PROJECTS}/$1"
}

# 确保项目已存在
require_project() {
    local pdir
    pdir=$(project_dir "$1")
    if [[ ! -d "$pdir" ]]; then
        log_error "项目不存在: $1"
        log_info "可用项目列表:"
        list_projects
        return 1
    fi
    echo "$pdir"
}

# 从模板填充文件
fill_template() {
    local template="$1"
    local output="$2"
    shift 2

    if [[ ! -f "$template" ]]; then
        log_error "模板文件不存在: $template"
        return 1
    fi

    # 使用 Python 模板引擎处理（安全处理所有特殊字符）
    python3 "${SCRIPT_DIR}/sharedreading_template.py" "$template" "$output" "$@"

    # 输出生成的内容
    cat "$output"
}

# 列出所有项目
list_projects() {
    if [[ -d "$SR_PROJECTS" ]] && [[ -n "$(ls -A "$SR_PROJECTS" 2>/dev/null)" ]]; then
        for d in "$SR_PROJECTS"/*/; do
            local name
            name=$(basename "$d")
            local overview="${d}/${FILE_OVERVIEW}"
            local status="未初始化"
            if [[ -f "$overview" ]]; then
                status=$(grep -m1 '^\*\*状态\*\*' "$overview" 2>/dev/null | sed 's/.*| //' | sed 's/ |$//' || echo "未知")
            fi
            printf "  %-25s  %s\n" "$name" "$status"
        done
    else
        echo "  (暂无项目)"
    fi
}

# ============================================================
# 核心功能
# ============================================================

# --- 初始化项目 ---
cmd_init() {
    local project_name="$1"
    validate_project_name "$project_name" || return 1

    local pdir="${SR_PROJECTS}/${project_name}"

    if [[ -d "$pdir" ]]; then
        log_warn "项目目录已存在: $pdir"
        log_info "将更新现有项目文件..."
    else
        mkdir -p "$pdir"
        log_info "创建项目目录: $pdir"
    fi

    local now
    now=$(timestamp)

    # 收集项目信息
    log_header "SharedReading 项目初始化: $project_name"

    echo ""
    echo "请输入以下信息（直接回车使用默认值）:"
    echo ""

    read -r -p "  项目目标 (一句话描述): " project_goal
    project_goal="${project_goal:-待补充}"

    read -r -p "  技术栈 (如: Python 3.11, React, PostgreSQL): " tech_stack
    tech_stack="${tech_stack:-待补充}"

    read -r -p "  项目架构简述: " architecture
    architecture="${architecture:-待补充}"

    read -r -p "  当前工作目录 (绝对路径): " work_dir
    work_dir="${work_dir:-$(pwd)}"

    read -r -p "  项目阶段 (如: 需求分析/开发/测试/部署): " current_phase
    current_phase="${current_phase:-需求分析}"

    echo ""

    # --- 1. 生成 OVERVIEW.md ---
    log_step "生成 ${FILE_OVERVIEW}..."
    fill_template "${SR_TEMPLATES}/overview_template.md" "${pdir}/${FILE_OVERVIEW}" \
        "PROJECT_NAME=${project_name}" \
        "PROJECT_PATH=${work_dir}" \
        "TIMESTAMP=${now}" \
        "SR_VERSION=${SR_VERSION}" \
        "PROJECT_GOAL=${project_goal}" \
        "TECH_STACK=${tech_stack}" \
        "ARCHITECTURE=${architecture}" \
        "ENVIRONMENT=待补充" \
        "CURRENT_PHASE=${current_phase}" \
        "FILE_INDEX=待扫描后填充（运行 context 命令自动扫描）"

    log_info "  ✓ ${FILE_OVERVIEW}"

    # --- 2. 生成 TASKS.md ---
    log_step "生成 ${FILE_TASKS}..."
    fill_template "${SR_TEMPLATES}/tasks_template.md" "${pdir}/${FILE_TASKS}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "TOTAL_TASKS=0" \
        "COMPLETED_TASKS=0" \
        "PROGRESS_PERCENT=0" \
        "PROGRESS_BAR=░░░░░░░░░░░░░░░░░░░░ 0%" \
        "PHASE1_NAME=阶段一: 基础搭建" \
        "PHASE1_TASKS=(待拆解)" \
        "PHASE2_NAME=阶段二: 核心功能" \
        "PHASE2_TASKS=(待拆解)" \
        "PHASE3_NAME=阶段三: 完善与交付" \
        "PHASE3_TASKS=(待拆解)" \
        "BLOCKERS=暂无" \
        "RECENT_COMPLETIONS=暂无" \
        "NEXT_ACTIONS=使用安全审查 (review) 确认任务安全性后开始执行"

    log_info "  ✓ ${FILE_TASKS}"

    # --- 3. 生成 CONTEXT.md ---
    log_step "生成 ${FILE_CONTEXT}..."
    local os_info="$(uname -s) $(uname -r)"
    local shell_info="${SHELL:-/bin/bash}"
    local git_branch="N/A"
    if command -v git &>/dev/null && git rev-parse --git-dir &>/dev/null 2>&1; then
        git_branch=$(git branch --show-current 2>/dev/null || echo "N/A")
    fi

    fill_template "${SR_TEMPLATES}/context_template.md" "${pdir}/${FILE_CONTEXT}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "ONE_LINER=${project_goal}" \
        "CURRENT_WORK=项目刚初始化，尚未开始具体工作" \
        "NEXT_STEP=拆解任务并完成安全审查" \
        "ISSUES=无" \
        "RECENT_DECISIONS=项目创建于 ${now}" \
        "FILE_NAVIGATION=见 OVERVIEW.md 中的关键文件索引" \
        "OS_INFO=${os_info}" \
        "SHELL_INFO=${shell_info}" \
        "WORK_DIR=${work_dir}" \
        "GIT_BRANCH=${git_branch}" \
        "QUICK_COMMANDS=待补充" \
        "LLM_HINTS=请先阅读 OVERVIEW.md 了解项目全貌，再阅读 TASKS.md 了解具体任务"

    log_info "  ✓ ${FILE_CONTEXT}"

    # --- 4. 生成初始 PROGRESS_LOG.md ---
    log_step "生成 ${FILE_PROGRESS}..."
    fill_template "${SR_TEMPLATES}/progress_log_template.md" "${pdir}/${FILE_PROGRESS}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "PROJECT_STATUS=🟡 刚初始化" \
        "OVERALL_PROGRESS=0" \
        "COMPLETED_COUNT=0" \
        "TOTAL_COUNT=0" \
        "ACTIVE_COUNT=0" \
        "BLOCKED_COUNT=0" \
        "TREND_CHART=(数据积累后自动生成趋势图)" \
        "PHASE_PROGRESS=暂无阶段数据" \
        "RECENT_ACTIVITY=${now} — 项目初始化完成" \
        "UPDATE_HISTORY=- ${now} | 项目初始化"

    log_info "  ✓ ${FILE_PROGRESS}"

    # --- 5. 生成初始 SAFETY_REVIEW.md ---
    log_step "生成 ${FILE_SAFETY}..."
    fill_template "${SR_TEMPLATES}/safety_review_template.md" "${pdir}/${FILE_SAFETY}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "REVIEW_ID=INITIAL-${project_name}" \
        "SCOPE=项目初始化 — 尚未进行详细审查" \
        "TOTAL_CHECKS=0" \
        "PASSED=0" \
        "WARNINGS=0" \
        "CRITICALS=0" \
        "SAFETY_SCORE=N/A" \
        "GO_NOGO=⏳ 待审查" \
        "CRITICAL_DETAILS=暂无（未执行审查）" \
        "HIGH_DETAILS=暂无（未执行审查）" \
        "MEDIUM_DETAILS=暂无（未执行审查）" \
        "LOW_DETAILS=暂无（未执行审查）" \
        "RECOMMENDATIONS=请运行 review 命令执行安全审查" \
        "CHECKLIST_RESULTS=待执行" \
        "SR_VERSION=${SR_VERSION}" \
        "REVIEW_STATUS=⏳ 待审查"

    log_info "  ✓ ${FILE_SAFETY}"

    # --- 完成 ---
    echo ""
    log_header "项目初始化完成: $project_name"
    echo ""
    echo "  生成的文件:"
    echo "    ${pdir}/${FILE_OVERVIEW}     — 项目概要"
    echo "    ${pdir}/${FILE_TASKS}        — 任务清单"
    echo "    ${pdir}/${FILE_CONTEXT}      — 上下文快照"
    echo "    ${pdir}/${FILE_PROGRESS}     — 进度日志"
    echo "    ${pdir}/${FILE_SAFETY}       — 安全审查"
    echo ""
    echo "  下一步操作:"
    echo "    bash sharedreading.sh review ${project_name}      # 安全审查"
    echo "    bash sharedreading.sh context ${project_name}     # 更新上下文"
    echo "    bash sharedreading.sh cron-setup ${project_name}  # 设置自动更新"
    echo ""

    write_log "项目初始化完成: ${project_name}"
}

# --- 安全审查 ---
cmd_review() {
    local project_name="$1"
    local pdir
    pdir=$(require_project "$project_name") || return 1

    log_header "SharedReading 安全审查: $project_name"

    local now
    now=$(timestamp)
    local review_id="REVIEW-$(timestamp_compact)-${project_name}"

    # 读取项目文件
    local overview="${pdir}/${FILE_OVERVIEW}"
    local tasks="${pdir}/${FILE_TASKS}"

    log_info "扫描项目文件..."

    # 收集审查内容
    local scope=""
    if [[ -f "$overview" ]]; then scope+="OVERVIEW.md "; fi
    if [[ -f "$tasks" ]]; then scope+="TASKS.md "; fi
    scope="${scope:-全项目}"

    # 执行安全检查
    log_info "执行安全检查清单..."

    local total_checks=0 passed=0 warnings=0 criticals=0
    local critical_details="" high_details="" medium_details="" low_details=""
    local checklist_results=""

    # 遍历检查项
    for check in "${SAFETY_CHECKLIST[@]}"; do
        IFS=':' read -r check_name severity description <<< "$check"
        total_checks=$((total_checks + 1))

        local result="✅ 通过"
        local finding=""

        # 根据检查类型执行不同的检测逻辑
        case "$check_name" in
            "数据泄露风险")
                # 检查项目中是否硬编码了密钥/密码
                if [[ -f "$tasks" ]] && grep -qiE "(password|secret|api.key|token|密码|密钥)" "$tasks" 2>/dev/null; then
                    finding="任务描述中可能涉及敏感信息，请确认是否有安全处理方案"
                fi
                ;;
            "命令注入风险")
                if [[ -f "$tasks" ]] && grep -qiE "(eval|exec|system|subprocess|os\.system)" "$tasks" 2>/dev/null; then
                    finding="任务涉及命令执行，需确认输入校验机制"
                fi
                ;;
            "文件系统安全")
                if [[ -f "$tasks" ]] && grep -qiE "(rm\s+-rf|delete|remove|清理|删除)" "$tasks" 2>/dev/null; then
                    finding="任务包含文件删除操作，需确认不会误删系统文件"
                fi
                ;;
            "网络访问安全")
                if [[ -f "$tasks" ]] && grep -qiE "(curl|wget|http|api|download|联网)" "$tasks" 2>/dev/null; then
                    finding="任务涉及网络访问，需验证连接目标可信"
                fi
                ;;
            "权限提升风险")
                if [[ -f "$tasks" ]] && grep -qiE "(sudo|root|chmod\s+777|权限)" "$tasks" 2>/dev/null; then
                    finding="任务涉及权限相关操作，需确认必要性"
                fi
                ;;
            "依赖安全")
                if [[ -f "$tasks" ]] && grep -qiE "(pip\s+install|npm\s+install|apt\s+install|依赖)" "$tasks" 2>/dev/null; then
                    finding="任务涉及依赖安装，建议使用已知安全源"
                fi
                ;;
            "资源消耗")
                # 一般性检查 — 大文件操作/无限循环
                if [[ -f "$tasks" ]] && grep -qiE "(while\s+true|infinite|大量|下载.*模型|训练)" "$tasks" 2>/dev/null; then
                    finding="任务可能消耗大量资源，请确认有资源限制措施"
                fi
                ;;
            "数据完整性")
                if [[ -f "$tasks" ]] && grep -qiE "(迁移|migrate|转换|transform.*data)" "$tasks" 2>/dev/null; then
                    finding="任务涉及数据操作，建议先备份"
                fi
                ;;
            "并发安全")
                if [[ -f "$tasks" ]] && grep -qiE "(多线程|多进程|thread|process|async|并行)" "$tasks" 2>/dev/null; then
                    finding="任务涉及并发操作，需确认资源同步机制"
                fi
                ;;
            "日志安全")
                if [[ -f "$tasks" ]] && grep -qiE "(log|日志|debug.*print)" "$tasks" 2>/dev/null; then
                    finding="任务涉及日志，请避免记录敏感信息（密码/密钥）"
                fi
                ;;
        esac

        if [[ -n "$finding" ]]; then
            case "$severity" in
                critical)
                    result="🔴 严重 — ${finding}"
                    criticals=$((criticals + 1))
                    critical_details+="- **${check_name}**: ${finding}"$'\n'
                    ;;
                high)
                    result="🟠 高风险 — ${finding}"
                    warnings=$((warnings + 1))
                    high_details+="- **${check_name}**: ${finding}"$'\n'
                    ;;
                medium)
                    result="🟡 中等 — ${finding}"
                    warnings=$((warnings + 1))
                    medium_details+="- **${check_name}**: ${finding}"$'\n'
                    ;;
                low)
                    result="🟢 低风险 — ${finding}"
                    low_details+="- **${check_name}**: ${finding}"$'\n'
                    ;;
            esac
        else
            passed=$((passed + 1))
        fi

        checklist_results+="| ${check_name} | ${severity} | ${result} |"$'\n'
    done

    # 计算安全评分
    local safety_score=100
    if [[ $total_checks -gt 0 ]]; then
        safety_score=$(( 100 - (criticals * 25) - (warnings * 8) ))
        [[ $safety_score -lt 0 ]] && safety_score=0
    fi

    # 确定 go/nogo
    local go_nogo="✅ 可以继续"
    if [[ $criticals -gt 0 ]]; then
        go_nogo="🔴 存在严重风险，建议处理后再继续"
    elif [[ $safety_score -lt 60 ]]; then
        go_nogo="🟡 存在较多风险，请审慎评估后继续"
    fi

    # 生成建议
    local recommendations=""
    if [[ $criticals -gt 0 ]]; then
        recommendations+="- 🔴 优先处理 ${criticals} 个严重风险项"$'\n'
    fi
    if [[ $warnings -gt 0 ]]; then
        recommendations+="- 🟠 审查 ${warnings} 个风险警告"$'\n'
    fi
    if [[ $passed -eq $total_checks ]]; then
        recommendations="- ✅ 所有检查项均已通过，项目安全状态良好"$'\n'
    fi
    recommendations+="- 📋 建议每次代码变更后重新运行安全审查"$'\n'

    # 写入安全审查报告
    local critical_details_content="${critical_details:-暂无严重风险}"
    local high_details_content="${high_details:-暂无高风险}"
    local medium_details_content="${medium_details:-暂无中等风险}"
    local low_details_content="${low_details:-暂无低风险}"

    fill_template "${SR_TEMPLATES}/safety_review_template.md" "${pdir}/${FILE_SAFETY}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "REVIEW_ID=${review_id}" \
        "SCOPE=${scope}" \
        "TOTAL_CHECKS=${total_checks}" \
        "PASSED=${passed}" \
        "WARNINGS=${warnings}" \
        "CRITICALS=${criticals}" \
        "SAFETY_SCORE=${safety_score}" \
        "GO_NOGO=${go_nogo}" \
        "CRITICAL_DETAILS=${critical_details_content}" \
        "HIGH_DETAILS=${high_details_content}" \
        "MEDIUM_DETAILS=${medium_details_content}" \
        "LOW_DETAILS=${low_details_content}" \
        "RECOMMENDATIONS=${recommendations}" \
        "CHECKLIST_RESULTS=${checklist_results}" \
        "SR_VERSION=${SR_VERSION}" \
        "REVIEW_STATUS=✅ 审查完成"

    echo ""
    log_info "安全审查完成: ${pdir}/${FILE_SAFETY}"
    echo ""
    echo "  结果摘要:"
    echo "    总检查项: ${total_checks}"
    echo "    通过:     ${passed}"
    echo "    警告:     ${warnings}"
    echo "    严重:     ${criticals}"
    echo "    安全评分: ${safety_score}/100"
    echo "    建议:     ${go_nogo}"
    echo ""

    write_log "安全审查完成: ${project_name} (评分: ${safety_score}/100)"
}

# --- 更新进度日志 ---
cmd_progress() {
    local project_name="$1"
    local pdir
    pdir=$(require_project "$project_name") || return 1

    local now
    now=$(timestamp)

    # 分析 TASKS.md 获取任务统计
    local tasks_file="${pdir}/${FILE_TASKS}"
    local total=0 completed=0 active=0 blocked=0

    if [[ -f "$tasks_file" ]]; then
        # 统计各种状态
        completed=$(grep -cE '✅|\[x\]|\[X\]' "$tasks_file" 2>/dev/null || echo 0)
        active=$(grep -cE '🔄|\[\~\]' "$tasks_file" 2>/dev/null || echo 0)
        blocked=$(grep -cE '🚫|\[!\]' "$tasks_file" 2>/dev/null || echo 0)
        # 估算总任务数: 统计表格行（以 | 开头且包含任务名的行）
        total=$(grep -cE '^\|.*\|.*\|' "$tasks_file" 2>/dev/null || echo 0)
        # 减去表头行
        total=$((total > 0 ? total - 1 : 0))
    fi

    # 计算进度百分比
    local progress=0
    if [[ $total -gt 0 ]]; then
        progress=$(( completed * 100 / total ))
    fi

    # 生成进度条
    local bar=""
    local filled=$(( progress / 5 ))
    for ((i=0; i<20; i++)); do
        if [[ $i -lt $filled ]]; then
            bar+="█"
        else
            bar+="░"
        fi
    done

    # 确定项目状态
    local project_status="🟡 进行中"
    if [[ $progress -ge 100 ]]; then
        project_status="🟢 已完成"
    elif [[ $completed -eq 0 ]] && [[ $active -eq 0 ]]; then
        project_status="⚪ 未开始"
    elif [[ $blocked -gt 0 ]]; then
        project_status="🔴 有阻塞"
    fi

    # 读取旧日志中的更新历史
    local progress_file="${pdir}/${FILE_PROGRESS}"
    local old_history=""
    if [[ -f "$progress_file" ]]; then
        old_history=$(grep -A1000 '^## 更新历史' "$progress_file" 2>/dev/null | tail -n +3 || echo "")
    fi

    # 生成新的更新历史（保留最近50条）
    local new_entry="- ${now} | 进度 ${progress}% | 完成 ${completed}/${total} | 活跃 ${active} | 阻塞 ${blocked}"
    local updated_history="${new_entry}"$'\n'"${old_history}"
    updated_history=$(echo "$updated_history" | head -50)

    # 阶段进度
    local phase_progress=""
    if [[ -f "$tasks_file" ]]; then
        # 尝试提取阶段信息
        local phases
        phases=$(grep -E '^###.*阶段' "$tasks_file" 2>/dev/null || echo "")
        if [[ -z "$phases" ]]; then
            phase_progress="| 整体 | ${progress}% | ${project_status} |"
        else
            while IFS= read -r line; do
                local phase_name
                phase_name=$(echo "$line" | sed 's/^### //')
                phase_progress+="| ${phase_name} | — | — |"$'\n'
            done <<< "$phases"
        fi
    fi

    # 最近活动
    local recent_activity="${now} — 进度日志自动更新"
    if command -v git &>/dev/null; then
        local git_log
        git_log=$(git log --oneline --since="24 hours ago" 2>/dev/null | head -5 || echo "")
        if [[ -n "$git_log" ]]; then
            recent_activity="${git_log}"
        fi
    fi

    # 趋势图（简单ASCII）
    local trend_chart="进度: [${bar}] ${progress}%"$'\n'
    trend_chart+="完成: ${completed}  |  活跃: ${active}  |  阻塞: ${blocked}  |  总计: ${total}"

    # 写入进度日志
    fill_template "${SR_TEMPLATES}/progress_log_template.md" "$progress_file" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "PROJECT_STATUS=${project_status}" \
        "OVERALL_PROGRESS=${progress}" \
        "COMPLETED_COUNT=${completed}" \
        "TOTAL_COUNT=${total}" \
        "ACTIVE_COUNT=${active}" \
        "BLOCKED_COUNT=${blocked}" \
        "TREND_CHART=${trend_chart}" \
        "PHASE_PROGRESS=${phase_progress}" \
        "RECENT_ACTIVITY=${recent_activity}" \
        "UPDATE_HISTORY=${updated_history}"

    echo ""
    log_info "进度日志已更新: ${progress_file}"
    echo "  ${bar} ${progress}%"
    echo "  完成: ${completed} / ${total}  |  活跃: ${active}  |  阻塞: ${blocked}"
    echo ""

    write_log "进度更新: ${project_name} (${progress}%)"
}

# --- 更新上下文 ---
cmd_context() {
    local project_name="$1"
    local pdir
    pdir=$(require_project "$project_name") || return 1

    log_header "更新上下文快照: $project_name"

    local now
    now=$(timestamp)

    # 读取现有文件获取信息
    local overview="${pdir}/${FILE_OVERVIEW}"
    local tasks="${pdir}/${FILE_TASKS}"
    local one_liner="待补充"
    local work_dir="$(pwd)"

    if [[ -f "$overview" ]]; then
        one_liner=$(grep -m1 '^\*\*项目目标\*\*' "$overview" 2>/dev/null | head -1 || echo "待补充")
        work_dir=$(grep -m1 '^\*\*项目路径\*\*' "$overview" 2>/dev/null | sed 's/.*| //' | sed 's/ |$//' || echo "$(pwd)")
    fi

    # 获取环境信息
    local os_info="$(uname -s) $(uname -r)"
    local shell_info="${SHELL:-/bin/bash}"
    local git_branch="N/A"
    if command -v git &>/dev/null && git rev-parse --git-dir &>/dev/null 2>&1; then
        git_branch=$(git branch --show-current 2>/dev/null || echo "N/A")
    fi

    # 当前工作和下一步
    local current_work="待补充"
    local next_step="待补充"
    local issues="无"

    if [[ -f "$tasks" ]]; then
        # 提取进行中的任务
        current_work=$(grep -E '🔄|\[\~\]' "$tasks" 2>/dev/null | head -3 | sed 's/^/- /' || echo "无进行中的任务")
        # 提取待开始的任务
        next_step=$(grep -E '⏳|\[\ \]' "$tasks" 2>/dev/null | head -3 | sed 's/^/- /' || echo "无待开始的任务")
        # 提取阻塞项
        issues=$(grep -E '🚫|\[!\]' "$tasks" 2>/dev/null | head -3 | sed 's/^/- /' || echo "无阻塞项")
    fi

    # 获取最近决策
    local recent_decisions=""
    if command -v git &>/dev/null; then
        recent_decisions=$(git log --oneline -5 2>/dev/null | sed 's/^/- /' || echo "无git记录")
    else
        recent_decisions="无版本控制信息"
    fi

    # 文件导航 — 扫描工作目录
    local file_navigation=""
    if [[ -d "$work_dir" ]]; then
        file_navigation=$(cd "$work_dir" && find . -maxdepth 2 -type f \( -name "*.py" -o -name "*.sh" -o -name "*.md" -o -name "*.json" -o -name "*.yaml" -o -name "*.yml" -o -name "*.js" -o -name "*.ts" -o -name "*.toml" -o -name "*.cfg" -o -name "Makefile" -o -name "Dockerfile" \) 2>/dev/null | head -30 | sed 's/^/- /' || echo "无法扫描")
    fi
    file_navigation="${file_navigation:-待补充}"

    # 快速命令
    local quick_commands=""
    if [[ -f "${work_dir}/Makefile" ]]; then
        quick_commands=$(grep -E '^[a-zA-Z_-]+:' "${work_dir}/Makefile" 2>/dev/null | head -10 | sed 's/:.*//' | sed 's/^/  make /' || echo "待补充")
    elif [[ -f "${work_dir}/package.json" ]]; then
        quick_commands=$(grep -E '"scripts"' -A20 "${work_dir}/package.json" 2>/dev/null | grep -E '".*":' | head -10 | sed 's/".*":/  npm run/' | sed 's/"//g' || echo "待补充")
    fi
    quick_commands="${quick_commands:-待补充}"

    # LLM提示
    local llm_hints=""
    llm_hints+="1. 先阅读 OVERVIEW.md 了解项目全貌"$'\n'
    llm_hints+="2. 阅读 TASKS.md 了解具体任务和当前进度"$'\n'
    llm_hints+="3. 阅读 SAFETY_REVIEW.md 了解安全注意事项"$'\n'
    llm_hints+="4. 阅读本文件 (CONTEXT.md) 获取最新上下文"$'\n'
    llm_hints+="5. 项目文件位于 ${work_dir}"

    # 写入
    fill_template "${SR_TEMPLATES}/context_template.md" "${pdir}/${FILE_CONTEXT}" \
        "PROJECT_NAME=${project_name}" \
        "TIMESTAMP=${now}" \
        "ONE_LINER=${one_liner}" \
        "CURRENT_WORK=${current_work}" \
        "NEXT_STEP=${next_step}" \
        "ISSUES=${issues}" \
        "RECENT_DECISIONS=${recent_decisions}" \
        "FILE_NAVIGATION=${file_navigation}" \
        "OS_INFO=${os_info}" \
        "SHELL_INFO=${shell_info}" \
        "WORK_DIR=${work_dir}" \
        "GIT_BRANCH=${git_branch}" \
        "QUICK_COMMANDS=${quick_commands}" \
        "LLM_HINTS=${llm_hints}"

    log_info "上下文快照已更新: ${pdir}/${FILE_CONTEXT}"
    write_log "上下文更新: ${project_name}"
}

# --- 更新任务状态 ---
cmd_update() {
    local project_name="$1"
    local task_id="$2"
    local new_status="$3"

    local pdir
    pdir=$(require_project "$project_name") || return 1

    local tasks_file="${pdir}/${FILE_TASKS}"
    if [[ ! -f "$tasks_file" ]]; then
        log_error "任务文件不存在: ${tasks_file}"
        return 1
    fi

    local status_icon
    case "$new_status" in
        done|完成|complete)     status_icon="✅" ;;
        progress|进行中|active)  status_icon="🔄" ;;
        todo|待开始|pending)     status_icon="⏳" ;;
        blocked|阻塞)           status_icon="🚫" ;;
        cancel|取消)            status_icon="❌" ;;
        *)                      status_icon="🔄" ;;
    esac

    log_info "更新任务 ${task_id} -> ${status_icon} ${new_status}"
    # 简单实现：在TASKS.md中标记
    if grep -q "${task_id}" "$tasks_file" 2>/dev/null; then
        sed -i "s/| ${task_id} |.*|/${task_id} | ${status_icon} ${new_status} |/" "$tasks_file" 2>/dev/null || true
    fi

    # 更新后重新生成进度
    cmd_progress "$project_name"

    write_log "任务更新: ${project_name} - ${task_id} -> ${new_status}"
}

# --- 查看项目状态 ---
cmd_status() {
    local project_name="$1"
    local pdir
    pdir=$(require_project "$project_name") || return 1

    log_header "项目状态: $project_name"

    echo ""
    for f in "$FILE_OVERVIEW" "$FILE_TASKS" "$FILE_CONTEXT" "$FILE_PROGRESS" "$FILE_SAFETY"; do
        local fp="${pdir}/${f}"
        if [[ -f "$fp" ]]; then
            local size
            size=$(stat --format=%s "$fp" 2>/dev/null || echo "?")
            local mtime
            mtime=$(stat --format=%y "$fp" 2>/dev/null | cut -d. -f1 || echo "?")
            printf "  ${COLOR_GREEN}✓${COLOR_RESET} %-25s  %6s bytes  %s\n" "$f" "$size" "$mtime"
        else
            printf "  ${COLOR_RED}✗${COLOR_RESET} %-25s  (不存在)\n" "$f"
        fi
    done
    echo ""

    # 提取关键信息
    if [[ -f "${pdir}/${FILE_PROGRESS}" ]]; then
        echo "  --- 进度摘要 ---"
        grep -E '^\*\*' "${pdir}/${FILE_PROGRESS}" 2>/dev/null | head -10 || true
    fi
    echo ""

    if [[ -f "${pdir}/${FILE_SAFETY}" ]]; then
        echo "  --- 安全摘要 ---"
        grep -E '^\*\*安全评分\*\*|^\*\*是否可继续\*\*' "${pdir}/${FILE_SAFETY}" 2>/dev/null || true
    fi
    echo ""
}

# --- 设置定时任务 ---
cmd_cron_setup() {
    local project_name="$1"
    local pdir
    pdir=$(require_project "$project_name") || return 1

    log_header "设置自动进度更新: $project_name"

    echo ""
    echo "  将创建一个每小时自动更新进度的定时任务。"
    echo "  任务将在 Claude Code 会话中运行。"
    echo ""

    # 生成 CronCreate 可用的配置
    local cron_config="${SCRIPT_DIR}/sharedreading_cron_${project_name}.sh"
    cat > "$cron_config" << CRONEOF
#!/bin/bash
# Auto-generated cron handler for ${project_name}
cd "${SCRIPT_DIR}" && bash sharedreading.sh progress "${project_name}"
CRONEOF
    chmod +x "$cron_config"

    log_info "定时任务配置已创建: ${cron_config}"
    echo ""
    echo "  请使用以下命令手动设置 Claude Code cron 任务:"
    echo ""
    echo "  方式一: 在 Claude Code 中输入:"
    echo "    设置一个每小时执行的定时任务："
    echo "    cd ${SCRIPT_DIR} && bash sharedreading.sh progress ${project_name}"
    echo ""
    echo "  方式二: 直接使用 CronCreate 工具"
    echo "    cron: '7 * * * *'"
    echo "    prompt: '在 ${SCRIPT_DIR} 目录下运行 bash sharedreading.sh progress ${project_name}'"
    echo ""

    write_log "定时任务配置: ${project_name}"
}

# --- 完整初始化 ---
cmd_full_init() {
    local project_name="$1"
    validate_project_name "$project_name" || return 1

    log_header "完整初始化: $project_name"

    cmd_init "$project_name"
    cmd_review "$project_name"
    cmd_context "$project_name"
    cmd_cron_setup "$project_name"

    echo ""
    log_info "完整初始化完成！"
    log_info "项目 ${project_name} 已就绪，所有LLM可读文件已生成。"
}

# ============================================================
# 命令行入口
# ============================================================

show_help() {
    echo "SharedReading 工作流系统 v${SR_VERSION}"
    echo ""
    echo "用法: bash sharedreading.sh <命令> [参数...]"
    echo ""
    echo "命令:"
    echo "  init <project>          初始化新项目，生成所有LLM可读文件"
    echo "  full-init <project>     完整初始化 (init + review + context + cron)"
    echo "  review <project>        对项目进行安全审查"
    echo "  progress <project>      更新项目进度日志"
    echo "  context <project>       更新项目上下文快照"
    echo "  status <project>        查看项目状态"
    echo "  update <project> <id> <status>  更新任务状态"
    echo "  list                    列出所有项目"
    echo "  cron-setup <project>    配置每小时自动更新"
    echo "  help                    显示此帮助信息"
    echo ""
    echo "文件说明:"
    echo "  所有项目文件输出到: ${SR_PROJECTS}/<project_name>/"
    echo "  ${FILE_OVERVIEW}     — 项目概要 (LLM可读)"
    echo "  ${FILE_TASKS}        — 任务清单 (LLM可读)"
    echo "  ${FILE_PROGRESS}     — 进度日志 (每小时自动更新)"
    echo "  ${FILE_SAFETY}       — 安全审查报告"
    echo "  ${FILE_CONTEXT}      — 上下文快照 (LLM可读)"
}

# --- 主入口 ---
main() {
    local cmd="${1:-help}"

    case "$cmd" in
        init)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_init "$2"
            ;;
        full-init)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_full_init "$2"
            ;;
        review)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_review "$2"
            ;;
        progress)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_progress "$2"
            ;;
        context)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_context "$2"
            ;;
        status)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_status "$2"
            ;;
        update)
            [[ -z "${2:-}" || -z "${3:-}" || -z "${4:-}" ]] && { log_error "用法: sharedreading.sh update <project> <task_id> <status>"; exit 1; }
            cmd_update "$2" "$3" "$4"
            ;;
        list|ls)
            log_header "SharedReading 项目列表"
            echo ""
            list_projects
            echo ""
            ;;
        cron-setup)
            [[ -z "${2:-}" ]] && { log_error "缺少项目名"; show_help; exit 1; }
            cmd_cron_setup "$2"
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            log_error "未知命令: $cmd"
            show_help
            exit 1
            ;;
    esac
}

# 执行
main "$@"
