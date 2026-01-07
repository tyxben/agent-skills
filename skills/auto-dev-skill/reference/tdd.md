# TDD Workflow

测试驱动开发工作流。

## 流程

```
红 → 绿 → 重构
```

### 1. 红：先写失败的测试

```go
func TestCalculateDiscount_VIPCustomer(t *testing.T) {
    customer := &Customer{Level: "VIP"}
    cart := &Cart{Total: 100}

    discount := CalculateDiscount(customer, cart)

    assert.Equal(t, 20.0, discount) // VIP 享受 20% 折扣
}
```

运行测试，确认失败。

### 2. 绿：写最少代码让测试通过

```go
func CalculateDiscount(c *Customer, cart *Cart) float64 {
    if c.Level == "VIP" {
        return cart.Total * 0.2
    }
    return 0
}
```

运行测试，确认通过。

### 3. 重构：优化代码

```go
var discountRates = map[string]float64{
    "VIP":      0.20,
    "Premium":  0.10,
    "Standard": 0.05,
}

func CalculateDiscount(c *Customer, cart *Cart) float64 {
    rate, ok := discountRates[c.Level]
    if !ok {
        return 0
    }
    return cart.Total * rate
}
```

运行测试，确认仍然通过。

## 循环

对每个新需求重复上述循环：

1. 添加新测试（会失败）
2. 写代码让测试通过
3. 重构
4. 确认所有测试仍然通过

## 何时使用 TDD

✅ 适合：
- 业务逻辑复杂
- 需求明确
- 核心算法

❌ 不适合：
- 探索性开发
- UI 原型
- 一次性脚本
