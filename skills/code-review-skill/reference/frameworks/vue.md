# Vue.js Review Guidelines

Vue.js 框架特定的代码审查规范（Vue 3 Composition API）。

## 组合式 API

### setup 组织
```vue
<script setup lang="ts">
// 1. 导入
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import type { User } from '@/types'

// 2. Props 和 Emits
const props = defineProps<{
  userId: number
}>()

const emit = defineEmits<{
  (e: 'update', user: User): void
  (e: 'delete'): void
}>()

// 3. 组合式函数
const router = useRouter()
const { user, loading, fetchUser } = useUser(props.userId)

// 4. 响应式状态
const isEditing = ref(false)
const formData = ref({ name: '', email: '' })

// 5. 计算属性
const displayName = computed(() => user.value?.name ?? 'Unknown')

// 6. 方法
function handleSubmit() {
  emit('update', formData.value)
}

// 7. 生命周期
onMounted(() => {
  fetchUser()
})
</script>
```

### 组合式函数提取
```typescript
// composables/useUser.ts
export function useUser(userId: Ref<number> | number) {
  const user = ref<User | null>(null)
  const loading = ref(false)
  const error = ref<Error | null>(null)

  const id = toRef(userId)

  async function fetchUser() {
    loading.value = true
    try {
      user.value = await api.getUser(id.value)
    } catch (e) {
      error.value = e as Error
    } finally {
      loading.value = false
    }
  }

  watch(id, fetchUser, { immediate: true })

  return { user, loading, error, fetchUser }
}
```

## 响应式

### ref vs reactive
```typescript
// ref: 原始值或需要替换的对象
const count = ref(0)
const user = ref<User | null>(null)

// reactive: 不会被替换的对象
const state = reactive({
  items: [] as Item[],
  filters: { search: '', category: '' }
})

// BAD: reactive 对象被替换
let state = reactive({ count: 0 })
state = reactive({ count: 1 })  // 失去响应性

// GOOD: 修改属性
state.count = 1
```

### 避免响应性丢失
```typescript
// BAD: 解构丢失响应性
const { name, age } = user.value

// GOOD: 使用 toRefs
const { name, age } = toRefs(user.value)

// 或使用计算属性
const name = computed(() => user.value.name)
```

### watchEffect vs watch
```typescript
// watchEffect: 自动追踪依赖
watchEffect(() => {
  console.log(user.value.name)  // 自动追踪 user
})

// watch: 显式指定依赖，可访问旧值
watch(
  () => user.value.id,
  (newId, oldId) => {
    console.log(`ID changed from ${oldId} to ${newId}`)
  }
)

// watch 多个源
watch(
  [userId, categoryId],
  ([newUserId, newCategoryId]) => {
    fetchData(newUserId, newCategoryId)
  }
)
```

## 模板

### v-if vs v-show
```vue
<!-- v-if: 条件渲染，有创建/销毁开销 -->
<Modal v-if="isOpen" />

<!-- v-show: CSS 切换，适合频繁切换 -->
<Dropdown v-show="isExpanded" />
```

### v-for 优化
```vue
<!-- BAD: 使用 index 作为 key -->
<li v-for="(item, index) in items" :key="index">

<!-- GOOD: 使用唯一标识 -->
<li v-for="item in items" :key="item.id">

<!-- BAD: v-if 和 v-for 在同一元素 -->
<li v-for="item in items" v-if="item.active" :key="item.id">

<!-- GOOD: 使用计算属性过滤 -->
<li v-for="item in activeItems" :key="item.id">
```

### 事件处理
```vue
<!-- 方法引用（推荐） -->
<button @click="handleClick">

<!-- 内联处理器（简单情况） -->
<button @click="count++">

<!-- 传递参数 -->
<button @click="handleClick(item.id, $event)">

<!-- 修饰符 -->
<form @submit.prevent="handleSubmit">
<input @keyup.enter="search">
<div @click.stop="handleClick">
```

## Props 和 Events

### Props 定义
```typescript
// 使用 TypeScript 类型
const props = defineProps<{
  title: string
  count?: number
  items: Item[]
}>()

// 带默认值
const props = withDefaults(defineProps<{
  title: string
  count?: number
}>(), {
  count: 0
})
```

### Events 定义
```typescript
const emit = defineEmits<{
  (e: 'update', value: string): void
  (e: 'delete', id: number): void
}>()

// 使用
emit('update', newValue)
```

### v-model 支持
```vue
<script setup>
const props = defineProps<{
  modelValue: string
}>()

const emit = defineEmits<{
  (e: 'update:modelValue', value: string): void
}>()

const value = computed({
  get: () => props.modelValue,
  set: (v) => emit('update:modelValue', v)
})
</script>

<template>
  <input v-model="value" />
</template>
```

## 状态管理 (Pinia)

### Store 定义
```typescript
// stores/user.ts
export const useUserStore = defineStore('user', () => {
  // state
  const user = ref<User | null>(null)
  const loading = ref(false)

  // getters
  const isLoggedIn = computed(() => user.value !== null)
  const displayName = computed(() => user.value?.name ?? 'Guest')

  // actions
  async function login(credentials: Credentials) {
    loading.value = true
    try {
      user.value = await api.login(credentials)
    } finally {
      loading.value = false
    }
  }

  function logout() {
    user.value = null
  }

  return { user, loading, isLoggedIn, displayName, login, logout }
})
```

### Store 使用
```typescript
// 在组件中
const userStore = useUserStore()

// 解构需要 storeToRefs
const { user, isLoggedIn } = storeToRefs(userStore)
const { login, logout } = userStore  // actions 直接解构
```

## 性能

### 组件懒加载
```typescript
// 路由懒加载
const routes = [
  {
    path: '/dashboard',
    component: () => import('@/views/Dashboard.vue')
  }
]

// 异步组件
const AsyncModal = defineAsyncComponent(
  () => import('@/components/Modal.vue')
)
```

### 大列表虚拟化
```vue
<script setup>
import { useVirtualList } from '@vueuse/core'

const { list, containerProps, wrapperProps } = useVirtualList(
  items,
  { itemHeight: 50 }
)
</script>

<template>
  <div v-bind="containerProps">
    <div v-bind="wrapperProps">
      <div v-for="item in list" :key="item.data.id">
        {{ item.data.name }}
      </div>
    </div>
  </div>
</template>
```

### 避免不必要的响应式
```typescript
// 大型只读数据，使用 shallowRef
const largeData = shallowRef(fetchLargeDataset())

// 或标记为非响应式
const staticConfig = markRaw(config)
```

## 安全

### 避免 v-html
```vue
<!-- BAD: XSS 风险 -->
<div v-html="userContent"></div>

<!-- GOOD: 使用插值 -->
<div>{{ userContent }}</div>

<!-- 如果必须，使用 DOMPurify -->
<div v-html="sanitizedContent"></div>

<script setup>
import DOMPurify from 'dompurify'
const sanitizedContent = computed(() =>
  DOMPurify.sanitize(userContent.value)
)
</script>
```

## 测试

### 组件测试
```typescript
import { mount } from '@vue/test-utils'
import UserCard from '@/components/UserCard.vue'

describe('UserCard', () => {
  it('displays user name', () => {
    const wrapper = mount(UserCard, {
      props: { user: { name: 'John' } }
    })
    expect(wrapper.text()).toContain('John')
  })

  it('emits delete event', async () => {
    const wrapper = mount(UserCard, {
      props: { user: { id: 1, name: 'John' } }
    })
    await wrapper.find('[data-test="delete-btn"]').trigger('click')
    expect(wrapper.emitted('delete')).toBeTruthy()
  })
})
```

### 组合式函数测试
```typescript
import { useUser } from '@/composables/useUser'

describe('useUser', () => {
  it('fetches user data', async () => {
    const { user, fetchUser } = useUser(1)
    await fetchUser()
    expect(user.value).toEqual({ id: 1, name: 'John' })
  })
})
```
