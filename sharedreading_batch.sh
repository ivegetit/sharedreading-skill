#!/bin/bash
# ============================================================
# sharedreading_batch.sh
# 批量更新所有项目的进度日志
# 由 cron 定时任务调用（每小时一次）
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/sharedreading_config.sh"

PROJECTS_DIR="${SR_PROJECTS}"

log_header "SharedReading 批量进度更新"
log_info "扫描项目目录: ${PROJECTS_DIR}"

updated=0
failed=0

if [[ ! -d "$PROJECTS_DIR" ]] || [[ -z "$(ls -A "$PROJECTS_DIR" 2>/dev/null)" ]]; then
    log_warn "无项目可更新（projects/ 目录为空）"
    exit 0
fi

for project_dir in "$PROJECTS_DIR"/*/; do
    project_name=$(basename "$project_dir")

    # 检查项目是否有任务文件（已初始化）
    if [[ ! -f "${project_dir}/${FILE_TASKS}" ]]; then
        log_warn "跳过未初始化项目: ${project_name}"
        continue
    fi

    log_info "更新进度: ${project_name}..."

    if bash "${SCRIPT_DIR}/sharedreading.sh" progress "$project_name" >> "$LOG_FILE" 2>&1; then
        updated=$((updated + 1))
        log_info "  ✓ ${project_name} 更新成功"
    else
        failed=$((failed + 1))
        log_error "  ✗ ${project_name} 更新失败"
    fi
done

echo ""
log_info "批量更新完成: 成功 ${updated} 个, 失败 ${failed} 个"
echo "[$(timestamp)] 批量进度更新: 成功=${updated} 失败=${failed}" >> "$LOG_FILE"
