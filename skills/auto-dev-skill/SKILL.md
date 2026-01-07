---
name: auto-dev
description: 自动开发助手。当用户要求实现功能、添加特性、或说"帮我做"、"自动完成"时使用。会自动完成 需求分析→设计→编码→测试→修复 的完整流程。
---

# Auto Dev

智能开发助手。简单任务直接做，复杂任务先确认方案。

## 核心决策

```
收到任务
    ↓
简单任务 (≤3文件, 需求明确, 单一实现) → 直接做
复杂任务 (多种实现, >3文件, 核心模块) → 先确认
```

## When to Read References

| 场景 | Read |
|------|------|
| 特定语言模式 | `reference/languages.md` |
| 常见任务模式 (CRUD/API) | `reference/patterns.md` |
| 调试排查 | `reference/debugging.md` |
| 测试驱动开发 | `reference/tdd.md` |
| 项目配置模板 | `reference/project.md` |
| 与其他 Skill 协作 | `reference/collaboration.md` |

## 执行流程

```
1. 分析 → 理解需求，判断复杂度
2. 确认 → (复杂任务) 输出方案等用户确认
3. 编码 → 实现功能，遵循项目风格
4. 测试 → 运行测试，确保通过
5. 修复 → (如有问题) 修复后重新测试
6. 提交 → git commit (方便回滚)
7. 报告 → 输出完成报告
```

## Git 策略

```bash
# 改动前 - 确保工作区干净
git status

# 改动后 - 立即提交
git add .
git commit -m "feat(scope): description"

# 如果出问题 - 可以回滚
git revert HEAD
```

**原则**: 每个独立改动一个 commit，方便回滚

## 方案确认格式 (复杂任务用)

```markdown
## 方案确认

### 我的理解
[一句话描述]

### 实现方案
1. 修改 `path/file` - 做什么
2. 新增 `path/new` - 做什么

### 需要确认
- [ ] 问题1: A 还是 B?

### 预计影响
- 改动文件: N 个
- 新增代码: ~M 行

---
确认请说"可以"，有问题直接告诉我。
```

## 完成报告格式

```markdown
## 完成

### 做了什么
- [简述改动]

### 改动文件
| 文件 | 改动 |
|------|------|
| `path/file` | 新增 XXX |

### 测试
✅ 通过 (N 个测试)

### Git
已提交: `abc1234` feat(scope): message

### 使用方式
[代码示例]
```

## 异常处理

| 情况 | 处理 |
|------|------|
| 测试反复失败 (3次) | 停止，报告问题 |
| 需求有矛盾 | 暂停，请用户澄清 |
| 发现需要大改 | 告知扩大范围，请求确认 |
| 需求不清晰 | 触发 requirement-analysis skill |
| 改动较大 | 完成后建议 code-review skill |
