# Testing Review Guidelines

测试代码审查规范。

## 测试命名

### 清晰的测试名称
```go
// BAD: 不清楚测试什么
func TestUser(t *testing.T) {}
func Test1(t *testing.T) {}

// GOOD: 描述行为
func TestCreateUser_WithValidInput_ReturnsNewUser(t *testing.T) {}
func TestCreateUser_WithDuplicateEmail_ReturnsError(t *testing.T) {}
func TestLogin_WithWrongPassword_ReturnsUnauthorized(t *testing.T) {}
```

### 命名模式
```
// 推荐模式: Test<Function>_<Scenario>_<Expected>
TestParseDate_WithInvalidFormat_ReturnsError
TestCalculateTotal_WithEmptyCart_ReturnsZero
TestSendEmail_WhenServiceDown_RetriesThreeTimes
```

## 测试结构

### AAA 模式
```go
func TestCalculateDiscount(t *testing.T) {
    // Arrange - 准备测试数据
    cart := &Cart{
        Items: []Item{{Price: 100}, {Price: 200}},
    }
    customer := &Customer{Level: "VIP"}

    // Act - 执行被测方法
    discount := CalculateDiscount(cart, customer)

    // Assert - 验证结果
    assert.Equal(t, 30.0, discount)
}
```

### 表驱动测试
```go
func TestParseStatus(t *testing.T) {
    tests := []struct {
        name     string
        input    string
        expected Status
        wantErr  bool
    }{
        {
            name:     "valid active status",
            input:    "active",
            expected: StatusActive,
            wantErr:  false,
        },
        {
            name:     "valid pending status",
            input:    "pending",
            expected: StatusPending,
            wantErr:  false,
        },
        {
            name:     "invalid status",
            input:    "unknown",
            expected: 0,
            wantErr:  true,
        },
    }

    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            got, err := ParseStatus(tt.input)
            if tt.wantErr {
                assert.Error(t, err)
            } else {
                assert.NoError(t, err)
                assert.Equal(t, tt.expected, got)
            }
        })
    }
}
```

## 测试隔离

### 独立的测试
```go
// BAD: 测试依赖执行顺序
var globalUser *User

func TestCreateUser(t *testing.T) {
    globalUser = CreateUser("test")  // 设置全局状态
}

func TestDeleteUser(t *testing.T) {
    DeleteUser(globalUser.ID)  // 依赖上一个测试
}

// GOOD: 每个测试独立
func TestCreateUser(t *testing.T) {
    user := CreateUser("test")
    assert.NotNil(t, user)
}

func TestDeleteUser(t *testing.T) {
    user := CreateUser("test")  // 自己创建
    err := DeleteUser(user.ID)
    assert.NoError(t, err)
}
```

### 测试数据清理
```go
func TestWithDatabase(t *testing.T) {
    // Setup
    db := setupTestDB()
    defer db.Close()
    defer cleanupTestData(db)

    // Test
    user := createTestUser(db)
    // ...
}

// 或使用事务回滚
func TestWithTransaction(t *testing.T) {
    tx := db.Begin()
    defer tx.Rollback()  // 测试结束自动回滚

    // 所有操作在事务中
    user := createUserInTx(tx)
    // ...
}
```

## Mock 使用

### 接口抽象
```go
// GOOD: 依赖接口，便于 mock
type UserRepository interface {
    GetByID(id int) (*User, error)
    Save(user *User) error
}

type UserService struct {
    repo UserRepository
}

// 测试时使用 mock
type MockUserRepo struct {
    mock.Mock
}

func (m *MockUserRepo) GetByID(id int) (*User, error) {
    args := m.Called(id)
    return args.Get(0).(*User), args.Error(1)
}

func TestUserService(t *testing.T) {
    mockRepo := new(MockUserRepo)
    mockRepo.On("GetByID", 1).Return(&User{ID: 1, Name: "John"}, nil)

    service := &UserService{repo: mockRepo}
    user, err := service.GetUser(1)

    assert.NoError(t, err)
    assert.Equal(t, "John", user.Name)
    mockRepo.AssertExpectations(t)
}
```

### 避免过度 Mock
```go
// BAD: mock 太多，测试失去意义
func TestComplexFlow(t *testing.T) {
    mockA := new(MockA)
    mockB := new(MockB)
    mockC := new(MockC)
    mockD := new(MockD)
    // 测试只是验证 mock 调用，不验证真实行为
}

// GOOD: 只 mock 外部依赖
func TestComplexFlow(t *testing.T) {
    // 只 mock 数据库和外部 API
    mockDB := setupMockDB()
    mockHTTP := setupMockHTTP()

    // 使用真实的业务逻辑
    service := NewService(mockDB, mockHTTP)
    result := service.Process(input)

    assert.Equal(t, expected, result)
}
```

## 边界条件

### 必须测试的边界
```go
func TestDivide(t *testing.T) {
    tests := []struct {
        name    string
        a, b    int
        want    float64
        wantErr bool
    }{
        {"normal case", 10, 2, 5.0, false},
        {"zero dividend", 0, 5, 0.0, false},
        {"zero divisor", 10, 0, 0, true},         // 边界：除以零
        {"negative numbers", -10, 2, -5.0, false},
        {"both negative", -10, -2, 5.0, false},
        {"large numbers", math.MaxInt64, 1, float64(math.MaxInt64), false},
    }
    // ...
}

func TestSlice(t *testing.T) {
    // 边界测试
    testEmptySlice(t)      // 空切片
    testSingleElement(t)   // 单元素
    testLargeSlice(t)      // 大切片
    testNilSlice(t)        // nil 切片
}
```

### 错误路径测试
```go
func TestCreateUser(t *testing.T) {
    t.Run("success", func(t *testing.T) {
        // 正常情况
    })

    t.Run("database error", func(t *testing.T) {
        mockRepo.On("Save").Return(errors.New("db error"))
        _, err := service.CreateUser(input)
        assert.Error(t, err)
    })

    t.Run("validation error", func(t *testing.T) {
        input := &UserInput{Email: "invalid"}
        _, err := service.CreateUser(input)
        assert.ErrorIs(t, err, ErrInvalidEmail)
    })

    t.Run("duplicate email", func(t *testing.T) {
        mockRepo.On("Save").Return(ErrDuplicateKey)
        _, err := service.CreateUser(input)
        assert.ErrorIs(t, err, ErrEmailExists)
    })
}
```

## 测试覆盖率

### 有意义的覆盖率
```go
// BAD: 追求 100% 但无意义
func TestGetters(t *testing.T) {
    u := User{Name: "John"}
    assert.Equal(t, "John", u.GetName())  // getter 不需要测试
}

// GOOD: 关注关键逻辑的覆盖
func TestBusinessLogic(t *testing.T) {
    // 测试复杂的业务逻辑
    // 测试边界条件
    // 测试错误处理
}
```

### 覆盖率目标建议
| 代码类型 | 建议覆盖率 |
|---------|-----------|
| 核心业务逻辑 | > 80% |
| API 处理器 | > 70% |
| 工具函数 | > 60% |
| 数据访问层 | 集成测试覆盖 |

## 测试类型

### 单元测试
```go
// 快速、隔离、可重复
func TestCalculatePrice(t *testing.T) {
    price := CalculatePrice(100, 0.1)
    assert.Equal(t, 90.0, price)
}
```

### 集成测试
```go
// 测试组件间交互
func TestUserAPI(t *testing.T) {
    if testing.Short() {
        t.Skip("skipping integration test")
    }

    // 使用真实数据库
    db := setupTestDB()
    defer db.Close()

    server := setupTestServer(db)

    resp := server.POST("/users", userJSON)
    assert.Equal(t, 201, resp.Code)
}
```

### E2E 测试
```go
// 端到端测试
func TestUserJourney(t *testing.T) {
    // 1. 注册
    // 2. 登录
    // 3. 创建订单
    // 4. 支付
    // 5. 查看订单
}
```

## 审查检查清单

### 测试质量
- [ ] 测试名称清晰描述场景
- [ ] 使用 AAA 模式组织代码
- [ ] 测试相互独立
- [ ] 测试数据正确清理

### 测试覆盖
- [ ] 覆盖正常路径
- [ ] 覆盖错误路径
- [ ] 覆盖边界条件
- [ ] 关键逻辑覆盖率 > 80%

### 测试可维护性
- [ ] 无硬编码的测试数据
- [ ] Mock 使用合理
- [ ] 测试代码无重复
- [ ] 测试执行速度合理
