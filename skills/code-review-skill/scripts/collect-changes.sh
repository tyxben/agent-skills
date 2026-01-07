#!/bin/bash
# 收集待审查的代码变更
# 用法: ./collect-changes.sh [base-branch]

set -e

BASE_BRANCH=${1:-main}
OUTPUT_FILE="review-context.md"

echo "# Code Review Context" > $OUTPUT_FILE
echo "" >> $OUTPUT_FILE
echo "Generated: $(date)" >> $OUTPUT_FILE
echo "Base branch: $BASE_BRANCH" >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE

# 变更的文件列表
echo "## Changed Files" >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE
echo '```' >> $OUTPUT_FILE
git diff --name-status $BASE_BRANCH...HEAD >> $OUTPUT_FILE
echo '```' >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE

# 统计信息
echo "## Stats" >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE
echo '```' >> $OUTPUT_FILE
git diff --stat $BASE_BRANCH...HEAD >> $OUTPUT_FILE
echo '```' >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE

# 完整 diff
echo "## Full Diff" >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE
echo '```diff' >> $OUTPUT_FILE
git diff $BASE_BRANCH...HEAD >> $OUTPUT_FILE
echo '```' >> $OUTPUT_FILE

echo "✅ Review context saved to $OUTPUT_FILE"
