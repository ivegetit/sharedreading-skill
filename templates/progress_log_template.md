# {{PROJECT_NAME}} — 进度日志

> **自动更新**: 每小时刷新
> **LLM兼容**: 本文件为Markdown格式，可供任何大语言模型直接读取
> **最后更新**: {{TIMESTAMP}}

---

## 当前状态

| 指标 | 数值 |
|------|------|
| **项目状态** | {{PROJECT_STATUS}} |
| **总体进度** | {{OVERALL_PROGRESS}}% |
| **已完成任务** | {{COMPLETED_COUNT}} / {{TOTAL_COUNT}} |
| **活跃任务** | {{ACTIVE_COUNT}} |
| **阻塞任务** | {{BLOCKED_COUNT}} |
| **本次更新** | {{TIMESTAMP}} |

---

## 进度趋势

```
{{TREND_CHART}}
```

---

## 阶段进度

| 阶段 | 进度 | 状态 |
|------|------|------|
{{PHASE_PROGRESS}}

---

## 最近活动 (最近24小时)

{{RECENT_ACTIVITY}}

---

## 更新历史

{{UPDATE_HISTORY}}

---

## 元信息

- **自动化更新**: 每60分钟由 SharedReading 工作流系统自动刷新
- **手动更新**: 运行 `bash sharedreading.sh progress {{PROJECT_NAME}}` 手动触发
- **数据源**: TASKS.md + OVERVIEW.md + git log（如适用）
