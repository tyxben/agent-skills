---
name: code-review
description: 代码审查助手。当用户请求审查代码、review 代码、检查代码质量、或提交 PR 审查时使用。支持 Go、Rust、Python、TypeScript 多语言审查，涵盖安全、性能、架构、质量、测试、文档等维度。
---

# Code Review

## 审查流程

```
1. 识别改动 → 确定语言、框架、改动规模
2. 选择深度 → 小改动用 quick，大功能用 deep，安全敏感用 security
3. 按需加载 → 根据语言/框架读取对应参考文档
4. 分层审查 → 安全 → 架构 → 性能 → 质量
5. 输出报告 → 使用标准格式
```

## 何时读取参考文档

### 按语言 (必读)
| 语言 | 读取 |
|------|------|
| Go | `reference/languages/go.md` |
| Python | `reference/languages/python.md` |
| Rust | `reference/languages/rust.md` |
| TypeScript/JS | `reference/languages/typescript.md` |

### 按框架 (如涉及)
| 框架 | 读取 |
|------|------|
| React | `reference/frameworks/react.md` |
| Vue | `reference/frameworks/vue.md` |
| Gin (Go) | `reference/frameworks/gin.md` |
| FastAPI | `reference/frameworks/fastapi.md` |

### 按关注点 (按需)
| 场景 | 读取 |
|------|------|
| 安全敏感代码 | `reference/topics/security.md` |
| 数据库操作 | `reference/topics/database.md` |
| API 设计 | `reference/topics/api.md` |
| 测试代码 | `reference/topics/testing.md` |
| 文档审查 | `reference/topics/documentation.md` |

### 审查模板
| 场景 | 读取 |
|------|------|
| < 100 行小改动 | `reference/templates/quick.md` |
| > 300 行大功能 | `reference/templates/deep.md` |
| 认证/支付/数据 | `reference/templates/security-review.md` |

## 严重程度

| 级别 | 含义 | 行动 |
|------|------|------|
| CRITICAL | 安全漏洞、数据丢失 | 必须立即修复 |
| HIGH | 架构缺陷、重大 bug | 本次必须修复 |
| MEDIUM | 性能问题、潜在 bug | 建议修复 |
| LOW | 代码风格 | 可选 |

## 输出格式

```markdown
## Code Review Report

### Summary
- 文件: `path/to/file`
- 语言: [语言]
- 评价: [优秀 / 良好 / 需改进 / 需重构]

### Issues

#### [CRITICAL] 问题标题
- **位置**: L42-L45
- **问题**: 具体描述
- **风险**: 可能的危害
- **建议**: 修复代码

#### [HIGH] ...
#### [MEDIUM] ...
#### [LOW] ...

### Highlights
- 做得好的地方

### Stats
- Critical: N | High: N | Medium: N | Low: N
```

## 辅助脚本

```bash
# 收集 git 变更
./scripts/collect-changes.sh main

# 运行 linter
./scripts/run-linters.sh go
```
