# SharedReading 工作流系统

> **版本**: 1.0.0
> **用途**: 为大语言模型(LLM)提供标准化的项目可读文件，实现任务接续与自动安全审查
> **LLM兼容**: 所有生成文件均为Markdown格式，任何大语言模型均可直接读取

---

## 设计理念

当多个LLM需要协作完成一个项目，或者人类与LLM交替工作时，最大的痛点是**上下文丢失**。每个LLM都需要重新理解项目。

SharedReading 解决这个问题：为每个项目自动生成并维护一组标准化的Markdown文件，让任何LLM都能在几秒钟内理解项目全貌、当前进度、安全约束，直接开始工作。

---

## 快速开始

### 1. 初始化项目

```bash
cd /home/yu/skill/sharedreading
bash sharedreading.sh full-init my-awesome-project
```

这会自动完成：
- 创建项目文件夹 `projects/my-awesome-project/`
- 生成 5 个LLM可读文件
- 执行安全审查
- 配置每小时自动进度更新

### 2. 手动使用各命令

```bash
# 查看所有项目
bash sharedreading.sh list

# 安全审查
bash sharedreading.sh review my-awesome-project

# 更新进度
bash sharedreading.sh progress my-awesome-project

# 更新上下文快照
bash sharedreading.sh context my-awesome-project

# 更新某个任务状态
bash sharedreading.sh update my-awesome-project TASK-001 done

# 查看项目状态
bash sharedreading.sh status my-awesome-project
```

---

## 生成的文件

每个项目文件夹 (`projects/<项目名>/`) 下包含：

| 文件 | 用途 | 更新频率 |
|------|------|----------|
| `OVERVIEW.md` | 项目概要：目标、技术栈、架构、文件索引 | 手动/初始化 |
| `TASKS.md` | 任务清单：分阶段任务、优先级、状态 | 手动更新 |
| `PROGRESS_LOG.md` | 进度日志：完成度、趋势、活动历史 | 每小时自动 |
| `SAFETY_REVIEW.md` | 安全审查：10项检查清单、风险评级、建议 | 手动触发 |
| `CONTEXT.md` | 上下文快照：环境信息、最近决策、给LLM的提示 | 手动/按需 |

---

## 安全审查清单

系统自动检查以下10项：

| 检查项 | 严重程度 |
|--------|----------|
| 数据泄露风险 | 🔴 Critical |
| 命令注入风险 | 🔴 Critical |
| 文件系统安全 | 🟠 High |
| 网络访问安全 | 🟠 High |
| 权限提升风险 | 🟠 High |
| 依赖安全 | 🟡 Medium |
| 资源消耗 | 🟡 Medium |
| 数据完整性 | 🟡 Medium |
| 并发安全 | 🟢 Low |
| 日志安全 | 🟢 Low |

---

## 定时自动更新

进度日志每小时自动刷新。设置方式：

```bash
bash sharedreading.sh cron-setup my-awesome-project
```

然后在 Claude Code 中使用 CronCreate 工具设置定时任务。

---

## 文件结构

```
/home/yu/skill/sharedreading/
├── sharedreading.sh                    # 主脚本
├── sharedreading_config.sh             # 配置文件
├── sharedreading_README.md             # 本文件
├── templates/                          # 模板
│   ├── overview_template.md
│   ├── tasks_template.md
│   ├── progress_log_template.md
│   ├── safety_review_template.md
│   └── context_template.md
├── projects/                           # 项目输出
│   └── <项目名>/
│       ├── OVERVIEW.md
│       ├── TASKS.md
│       ├── PROGRESS_LOG.md
│       ├── SAFETY_REVIEW.md
│       └── CONTEXT.md
└── logs/
    └── sharedreading.log
```

---

## 给LLM的指令模板

将以下内容粘贴给任何大语言模型，即可让它无缝接续项目：

```
请阅读以下文件以理解项目：
1. /home/yu/skill/sharedreading/projects/<项目名>/OVERVIEW.md
2. /home/yu/skill/sharedreading/projects/<项目名>/TASKS.md
3. /home/yu/skill/sharedreading/projects/<项目名>/CONTEXT.md
4. /home/yu/skill/sharedreading/projects/<项目名>/SAFETY_REVIEW.md

然后从 TASKS.md 中的第一个待开始任务继续工作。
```
