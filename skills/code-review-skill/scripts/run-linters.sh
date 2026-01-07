#!/bin/bash
# 运行各语言的 linter 并收集结果
# 用法: ./run-linters.sh [language]

set -e

LANG=${1:-auto}
OUTPUT_FILE="lint-results.md"

detect_language() {
    if ls *.go &>/dev/null || ls **/*.go &>/dev/null 2>/dev/null; then
        echo "go"
    elif ls Cargo.toml &>/dev/null; then
        echo "rust"
    elif ls pyproject.toml &>/dev/null || ls requirements.txt &>/dev/null; then
        echo "python"
    elif ls package.json &>/dev/null; then
        echo "typescript"
    else
        echo "unknown"
    fi
}

if [ "$LANG" = "auto" ]; then
    LANG=$(detect_language)
fi

echo "# Lint Results" > $OUTPUT_FILE
echo "" >> $OUTPUT_FILE
echo "Language: $LANG" >> $OUTPUT_FILE
echo "Generated: $(date)" >> $OUTPUT_FILE
echo "" >> $OUTPUT_FILE

case $LANG in
    go)
        echo "## Go Vet" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        go vet ./... 2>&1 >> $OUTPUT_FILE || true
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## Staticcheck" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v staticcheck &>/dev/null; then
            staticcheck ./... 2>&1 >> $OUTPUT_FILE || true
        else
            echo "staticcheck not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## Govulncheck" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v govulncheck &>/dev/null; then
            govulncheck ./... 2>&1 >> $OUTPUT_FILE || true
        else
            echo "govulncheck not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        ;;

    rust)
        echo "## Cargo Clippy" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        cargo clippy 2>&1 >> $OUTPUT_FILE || true
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## Cargo Audit" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v cargo-audit &>/dev/null; then
            cargo audit 2>&1 >> $OUTPUT_FILE || true
        else
            echo "cargo-audit not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        ;;

    python)
        echo "## Ruff" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v ruff &>/dev/null; then
            ruff check . 2>&1 >> $OUTPUT_FILE || true
        else
            echo "ruff not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## Mypy" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v mypy &>/dev/null; then
            mypy . 2>&1 >> $OUTPUT_FILE || true
        else
            echo "mypy not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## Bandit (Security)" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v bandit &>/dev/null; then
            bandit -r . 2>&1 >> $OUTPUT_FILE || true
        else
            echo "bandit not installed" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        ;;

    typescript)
        echo "## ESLint" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v npx &>/dev/null; then
            npx eslint . 2>&1 >> $OUTPUT_FILE || true
        else
            echo "npm/npx not available" >> $OUTPUT_FILE
        fi
        echo '```' >> $OUTPUT_FILE
        echo "" >> $OUTPUT_FILE

        echo "## TypeScript Check" >> $OUTPUT_FILE
        echo '```' >> $OUTPUT_FILE
        if command -v npx &>/dev/null; then
            npx tsc --noEmit 2>&1 >> $OUTPUT_FILE || true
        fi
        echo '```' >> $OUTPUT_FILE
        ;;

    *)
        echo "Unknown language: $LANG" >> $OUTPUT_FILE
        ;;
esac

echo "✅ Lint results saved to $OUTPUT_FILE"
