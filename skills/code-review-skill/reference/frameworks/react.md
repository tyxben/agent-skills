# React Code Review Guidelines

React 框架特定的代码审查规范。

## 组件设计

### 组件粒度
```tsx
// BAD: 组件过大，职责不清
function UserPage() {
  // 500 行代码，包含表单、列表、弹窗...
}

// GOOD: 拆分为小组件
function UserPage() {
  return (
    <div>
      <UserHeader />
      <UserForm onSubmit={handleSubmit} />
      <UserList users={users} />
    </div>
  );
}
```

### Props 设计
```tsx
// BAD: props 过多
<Button
  text="Submit"
  onClick={onClick}
  disabled={disabled}
  loading={loading}
  size="large"
  color="primary"
  icon={<Icon />}
  iconPosition="left"
  fullWidth={true}
  rounded={true}
/>

// GOOD: 使用组合和变体
<Button variant="primary" size="lg" loading={loading}>
  <Icon /> Submit
</Button>
```

## Hooks 使用

### 依赖数组正确性
```tsx
// BAD: 缺少依赖
useEffect(() => {
  fetchUser(userId);  // userId 是依赖但未列出
}, []);

// GOOD: 完整依赖
useEffect(() => {
  fetchUser(userId);
}, [userId]);
```

### 避免过度使用 useEffect
```tsx
// BAD: 可以用派生状态
const [items, setItems] = useState([]);
const [filteredItems, setFilteredItems] = useState([]);

useEffect(() => {
  setFilteredItems(items.filter(i => i.active));
}, [items]);

// GOOD: 直接计算
const [items, setItems] = useState([]);
const filteredItems = useMemo(
  () => items.filter(i => i.active),
  [items]
);
```

### 自定义 Hook 提取
```tsx
// GOOD: 逻辑复用
function useUser(userId: string) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<Error | null>(null);

  useEffect(() => {
    setLoading(true);
    fetchUser(userId)
      .then(setUser)
      .catch(setError)
      .finally(() => setLoading(false));
  }, [userId]);

  return { user, loading, error };
}
```

## 性能优化

### 避免不必要的渲染
```tsx
// BAD: 每次渲染都创建新对象
<Child style={{ color: 'red' }} />
<Child onClick={() => handleClick(id)} />

// GOOD: 稳定引用
const style = useMemo(() => ({ color: 'red' }), []);
const handleChildClick = useCallback(() => handleClick(id), [id]);

<Child style={style} />
<Child onClick={handleChildClick} />
```

### 列表渲染优化
```tsx
// BAD: 使用 index 作为 key
{items.map((item, index) => (
  <Item key={index} {...item} />
))}

// GOOD: 使用稳定唯一标识
{items.map(item => (
  <Item key={item.id} {...item} />
))}
```

### 大列表虚拟化
```tsx
// GOOD: 使用虚拟列表
import { FixedSizeList } from 'react-window';

<FixedSizeList
  height={400}
  itemCount={items.length}
  itemSize={50}
>
  {({ index, style }) => (
    <div style={style}>{items[index].name}</div>
  )}
</FixedSizeList>
```

## 状态管理

### 状态提升 vs Context
```tsx
// 简单共享: 状态提升
function Parent() {
  const [value, setValue] = useState('');
  return (
    <>
      <Input value={value} onChange={setValue} />
      <Display value={value} />
    </>
  );
}

// 跨层级共享: Context
const ThemeContext = createContext<Theme>('light');

function App() {
  return (
    <ThemeContext.Provider value="dark">
      <DeepNestedComponent />
    </ThemeContext.Provider>
  );
}
```

### Context 拆分
```tsx
// BAD: 大而全的 Context
const AppContext = createContext({ user, theme, settings, ... });

// GOOD: 按职责拆分
const UserContext = createContext<User | null>(null);
const ThemeContext = createContext<Theme>('light');
const SettingsContext = createContext<Settings>(defaultSettings);
```

## 错误处理

### Error Boundary
```tsx
// GOOD: 错误边界
class ErrorBoundary extends Component<Props, State> {
  state = { hasError: false };

  static getDerivedStateFromError() {
    return { hasError: true };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    logError(error, info);
  }

  render() {
    if (this.state.hasError) {
      return <ErrorFallback />;
    }
    return this.props.children;
  }
}

// 使用
<ErrorBoundary>
  <RiskyComponent />
</ErrorBoundary>
```

## 表单处理

### 受控 vs 非受控
```tsx
// 受控组件: 需要实时验证或联动
const [value, setValue] = useState('');
<input value={value} onChange={e => setValue(e.target.value)} />

// 非受控组件: 简单表单，提交时取值
const inputRef = useRef<HTMLInputElement>(null);
<input ref={inputRef} defaultValue="" />
// 提交时: inputRef.current?.value
```

### 使用表单库
```tsx
// GOOD: 复杂表单使用 react-hook-form
import { useForm } from 'react-hook-form';

function Form() {
  const { register, handleSubmit, formState: { errors } } = useForm();

  return (
    <form onSubmit={handleSubmit(onSubmit)}>
      <input {...register('email', { required: true })} />
      {errors.email && <span>Email is required</span>}
    </form>
  );
}
```

## 安全

### XSS 防护
```tsx
// BAD: 直接渲染 HTML
<div dangerouslySetInnerHTML={{ __html: userContent }} />

// GOOD: 使用文本或安全库
<div>{userContent}</div>

// 如果必须渲染 HTML，使用 DOMPurify
import DOMPurify from 'dompurify';
<div dangerouslySetInnerHTML={{
  __html: DOMPurify.sanitize(userContent)
}} />
```

### 敏感数据
```tsx
// BAD: 敏感数据存在客户端状态
const [creditCard, setCreditCard] = useState(response.creditCard);

// GOOD: 敏感数据只在需要时请求，用完即清
```

## 测试友好

### 可测试的组件设计
```tsx
// GOOD: 依赖注入，便于测试
interface Props {
  fetchUser: (id: string) => Promise<User>;  // 可 mock
}

function UserProfile({ fetchUser }: Props) {
  // ...
}

// 测试
<UserProfile fetchUser={mockFetchUser} />
```

### 添加测试 ID
```tsx
// GOOD: 为测试添加标识
<button data-testid="submit-button">Submit</button>

// 测试中
screen.getByTestId('submit-button')
```
