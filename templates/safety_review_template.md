# {{PROJECT_NAME}} — 安全审查报告

> **审查时间**: {{TIMESTAMP}}
> **审查编号**: {{REVIEW_ID}}
> **审查范围**: {{SCOPE}}
> **LLM兼容**: 本文件为Markdown格式，可供任何大语言模型直接读取

---

## 审查摘要

| 指标 | 数值 |
|------|------|
| **总检查项** | {{TOTAL_CHECKS}} |
| **通过** | {{PASSED}} |
| **警告** | {{WARNINGS}} |
| **严重** | {{CRITICALS}} |
| **安全评分** | {{SAFETY_SCORE}}/100 |
| **是否可继续** | {{GO_NOGO}} |

---

## 逐项审查

### 🔴 严重风险 (Critical)

{{CRITICAL_DETAILS}}

### 🟠 高风险 (High)

{{HIGH_DETAILS}}

### 🟡 中等风险 (Medium)

{{MEDIUM_DETAILS}}

### 🟢 低风险 (Low)

{{LOW_DETAILS}}

---

## 安全建议

{{RECOMMENDATIONS}}

---

## 审查清单

{{CHECKLIST_RESULTS}}

---

## 审查签名

- **审查引擎**: SharedReading Safety Review v{{SR_VERSION}}
- **下次审查**: 建议在代码变更或添加新依赖后重新审查
- **审查状态**: {{REVIEW_STATUS}}
