# TypeScript Code Review Guidelines

TypeScript 语言特定的代码审查规范。

## 类型安全

### 避免 any
```typescript
// BAD: 失去类型安全
function process(data: any) {
  return data.foo.bar;
}

// GOOD: 使用具体类型或 unknown
function process(data: unknown) {
  if (isValidData(data)) {
    return data.foo.bar;
  }
  throw new Error("Invalid data");
}
```

### 使用类型守卫
```typescript
// GOOD: 类型守卫
function isUser(obj: unknown): obj is User {
  return (
    typeof obj === "object" &&
    obj !== null &&
    "id" in obj &&
    "name" in obj
  );
}

if (isUser(data)) {
  console.log(data.name); // TypeScript 知道这是 User
}
```

### 使用 satisfies 操作符
```typescript
// GOOD: 检查类型同时保留字面量类型
const config = {
  host: "localhost",
  port: 3000,
} satisfies Config;

// config.host 类型是 "localhost" 而不是 string
```

### 避免类型断言
```typescript
// BAD: 跳过类型检查
const user = data as User;

// GOOD: 运行时验证
const user = parseUser(data); // 返回 User 或抛出异常
```

## 错误处理

### 使用 Result 模式
```typescript
// GOOD: 显式错误处理
type Result<T, E> = { ok: true; value: T } | { ok: false; error: E };

function divide(a: number, b: number): Result<number, string> {
  if (b === 0) {
    return { ok: false, error: "Division by zero" };
  }
  return { ok: true, value: a / b };
}

const result = divide(10, 2);
if (result.ok) {
  console.log(result.value);
} else {
  console.error(result.error);
}
```

### Promise 错误处理
```typescript
// BAD: 未处理 rejection
async function fetch() {
  const data = await api.get("/users");
  return data;
}

// GOOD: try-catch
async function fetch() {
  try {
    const data = await api.get("/users");
    return data;
  } catch (error) {
    if (error instanceof ApiError) {
      logger.error("API failed", { error });
    }
    throw error;
  }
}
```

## 空值处理

### 使用可选链和空值合并
```typescript
// BAD: 冗长的检查
const name = user && user.profile && user.profile.name
  ? user.profile.name
  : "Anonymous";

// GOOD: 可选链 + 空值合并
const name = user?.profile?.name ?? "Anonymous";
```

### 区分 null 和 undefined
```typescript
// GOOD: 明确语义
interface Options {
  timeout?: number;        // 可选，使用默认值
  callback: (() => void) | null;  // 必须提供，可以显式为空
}
```

## 不可变性

### 使用 readonly
```typescript
// GOOD: 防止意外修改
interface Config {
  readonly host: string;
  readonly port: number;
}

// 数组也使用 readonly
function process(items: readonly string[]) {
  // items.push("x"); // 编译错误
}
```

### 使用 as const
```typescript
// GOOD: 字面量类型
const DIRECTIONS = ["up", "down", "left", "right"] as const;
type Direction = (typeof DIRECTIONS)[number]; // "up" | "down" | "left" | "right"
```

## 函数设计

### 使用函数重载
```typescript
// GOOD: 清晰的 API
function createElement(tag: "div"): HTMLDivElement;
function createElement(tag: "span"): HTMLSpanElement;
function createElement(tag: string): HTMLElement {
  return document.createElement(tag);
}
```

### 避免过多参数
```typescript
// BAD: 参数过多
function createUser(
  name: string,
  email: string,
  age: number,
  role: string,
  active: boolean
) {}

// GOOD: 使用对象参数
interface CreateUserOptions {
  name: string;
  email: string;
  age: number;
  role: string;
  active?: boolean;
}

function createUser(options: CreateUserOptions) {}
```

## 异步模式

### 避免回调地狱
```typescript
// BAD: 嵌套回调
getData((data) => {
  process(data, (result) => {
    save(result, (saved) => {
      // ...
    });
  });
});

// GOOD: async/await
const data = await getData();
const result = await process(data);
const saved = await save(result);
```

### 并发请求
```typescript
// BAD: 串行请求
const user = await getUser(id);
const posts = await getPosts(id);
const comments = await getComments(id);

// GOOD: 并发请求
const [user, posts, comments] = await Promise.all([
  getUser(id),
  getPosts(id),
  getComments(id),
]);
```

## React 特定（如适用）

### 使用正确的事件类型
```typescript
// GOOD: 正确的事件类型
const handleClick = (e: React.MouseEvent<HTMLButtonElement>) => {
  e.preventDefault();
};

const handleChange = (e: React.ChangeEvent<HTMLInputElement>) => {
  setValue(e.target.value);
};
```

### 组件 Props 类型
```typescript
// GOOD: 接口定义 props
interface ButtonProps {
  label: string;
  onClick: () => void;
  disabled?: boolean;
  children?: React.ReactNode;
}

const Button: React.FC<ButtonProps> = ({ label, onClick, disabled }) => {
  return (
    <button onClick={onClick} disabled={disabled}>
      {label}
    </button>
  );
};
```

### 避免不必要的重渲染
```typescript
// GOOD: 使用 useMemo/useCallback
const expensiveValue = useMemo(
  () => computeExpensive(data),
  [data]
);

const handleClick = useCallback(() => {
  doSomething(id);
}, [id]);
```

## 模块导入

### 使用 type 导入
```typescript
// GOOD: 仅类型导入
import type { User, Config } from "./types";
import { processUser } from "./utils";
```

### 避免循环依赖
```typescript
// 如果 A 导入 B，B 导入 A，考虑：
// 1. 提取共享类型到单独文件
// 2. 使用依赖注入
// 3. 重构模块边界
```

## 工具配置

### tsconfig 严格模式
```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitReturns": true,
    "noFallthroughCasesInSwitch": true
  }
}
```

### ESLint 规则
```bash
# 推荐工具
npx eslint .
npx tsc --noEmit  # 类型检查
```

## 安全

### 避免 innerHTML
```typescript
// BAD: XSS 风险
element.innerHTML = userInput;

// GOOD: 使用 textContent 或适当转义
element.textContent = userInput;

// React: 避免 dangerouslySetInnerHTML
```

### URL 处理
```typescript
// BAD: 直接拼接
const url = `/api/users/${userId}`;

// GOOD: 使用 URL API
const url = new URL(`/api/users/${userId}`, baseUrl);
```
