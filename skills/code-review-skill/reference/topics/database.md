# Database Review Guidelines

数据库相关代码审查规范。

## SQL 查询

### 避免 SQL 注入
```go
// BAD: 字符串拼接
query := fmt.Sprintf("SELECT * FROM users WHERE name = '%s'", name)

// GOOD: 参数化查询
db.Query("SELECT * FROM users WHERE name = ?", name)

// GOOD: ORM
db.Where("name = ?", name).Find(&users)
```

### 避免 SELECT *
```sql
-- BAD: 获取所有列
SELECT * FROM users WHERE id = 1

-- GOOD: 明确指定需要的列
SELECT id, name, email FROM users WHERE id = 1
```

### N+1 查询问题
```go
// BAD: N+1 查询
users := db.Find(&users)
for _, user := range users {
    db.Where("user_id = ?", user.ID).Find(&user.Orders)  // N 次查询
}

// GOOD: 预加载
db.Preload("Orders").Find(&users)

// 或使用 JOIN
db.Joins("LEFT JOIN orders ON orders.user_id = users.id").Find(&users)
```

### 批量操作
```go
// BAD: 循环插入
for _, item := range items {
    db.Create(&item)
}

// GOOD: 批量插入
db.CreateInBatches(items, 100)

// 或使用 VALUES 批量
db.Exec("INSERT INTO items (name, value) VALUES (?, ?), (?, ?)",
    "a", 1, "b", 2)
```

## 索引使用

### 需要索引的场景
```sql
-- WHERE 条件列
SELECT * FROM orders WHERE user_id = 1;
-- 需要: CREATE INDEX idx_orders_user_id ON orders(user_id);

-- JOIN 关联列
SELECT * FROM orders o JOIN users u ON o.user_id = u.id;
-- 需要: user_id 索引

-- ORDER BY 排序列
SELECT * FROM posts ORDER BY created_at DESC;
-- 需要: CREATE INDEX idx_posts_created_at ON posts(created_at);

-- 组合查询（联合索引）
SELECT * FROM orders WHERE user_id = 1 AND status = 'pending';
-- 需要: CREATE INDEX idx_orders_user_status ON orders(user_id, status);
```

### 索引失效场景
```sql
-- BAD: 对索引列使用函数
SELECT * FROM users WHERE YEAR(created_at) = 2024;

-- GOOD: 使用范围查询
SELECT * FROM users WHERE created_at >= '2024-01-01' AND created_at < '2025-01-01';

-- BAD: 隐式类型转换
SELECT * FROM users WHERE phone = 13800138000;  -- phone 是 varchar

-- GOOD: 保持类型一致
SELECT * FROM users WHERE phone = '13800138000';

-- BAD: LIKE 以通配符开头
SELECT * FROM users WHERE name LIKE '%john%';

-- GOOD: 前缀匹配（可用索引）
SELECT * FROM users WHERE name LIKE 'john%';
```

## 事务处理

### 事务边界
```go
// GOOD: 明确事务边界
tx := db.Begin()
defer func() {
    if r := recover(); r != nil {
        tx.Rollback()
    }
}()

if err := tx.Create(&order).Error; err != nil {
    tx.Rollback()
    return err
}

if err := tx.Create(&payment).Error; err != nil {
    tx.Rollback()
    return err
}

return tx.Commit().Error
```

### 避免长事务
```go
// BAD: 事务中包含外部调用
tx := db.Begin()
db.Create(&order)
result := callExternalAPI()  // 可能很慢
db.Create(&payment)
tx.Commit()

// GOOD: 外部调用放事务外
result := callExternalAPI()  // 先调用
tx := db.Begin()
db.Create(&order)
db.Create(&payment)
tx.Commit()
```

### 死锁预防
```sql
-- GOOD: 按固定顺序加锁
-- 总是先锁 id 小的，再锁 id 大的
SELECT * FROM accounts WHERE id = 1 FOR UPDATE;
SELECT * FROM accounts WHERE id = 2 FOR UPDATE;

-- 使用合适的隔离级别
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
```

## 连接池配置

```go
// GOOD: 合理配置连接池
sqlDB, _ := db.DB()

// 最大打开连接数
sqlDB.SetMaxOpenConns(100)

// 最大空闲连接数
sqlDB.SetMaxIdleConns(10)

// 连接最大生命周期
sqlDB.SetConnMaxLifetime(time.Hour)

// 空闲连接超时
sqlDB.SetConnMaxIdleTime(10 * time.Minute)
```

## 数据迁移

### 迁移脚本规范
```sql
-- 文件名: 20240115_001_create_users_table.sql

-- Up
CREATE TABLE users (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_email ON users(email);

-- Down
DROP TABLE IF EXISTS users;
```

### 安全迁移原则
```sql
-- BAD: 直接删除列（可能有应用还在使用）
ALTER TABLE users DROP COLUMN old_field;

-- GOOD: 分步进行
-- 1. 先部署不使用该列的代码
-- 2. 再删除列

-- BAD: 直接重命名列
ALTER TABLE users RENAME COLUMN name TO full_name;

-- GOOD: 分步进行
-- 1. 添加新列
ALTER TABLE users ADD COLUMN full_name VARCHAR(100);
-- 2. 数据迁移
UPDATE users SET full_name = name;
-- 3. 部署使用新列的代码
-- 4. 删除旧列
ALTER TABLE users DROP COLUMN name;
```

## 查询优化

### EXPLAIN 分析
```sql
-- 查看执行计划
EXPLAIN SELECT * FROM orders WHERE user_id = 1;

-- 检查关键指标
-- type: 最好是 ref/eq_ref，避免 ALL
-- rows: 扫描行数，越少越好
-- Extra: 避免 Using filesort, Using temporary
```

### 分页优化
```sql
-- BAD: 大偏移量分页
SELECT * FROM posts ORDER BY id LIMIT 10 OFFSET 100000;

-- GOOD: 游标分页
SELECT * FROM posts WHERE id > 100000 ORDER BY id LIMIT 10;

-- GOOD: 延迟关联
SELECT * FROM posts p
JOIN (SELECT id FROM posts ORDER BY id LIMIT 10 OFFSET 100000) t
ON p.id = t.id;
```

### 大表处理
```sql
-- 批量更新，避免锁表
-- BAD
UPDATE users SET status = 'inactive' WHERE last_login < '2023-01-01';

-- GOOD: 分批处理
UPDATE users SET status = 'inactive'
WHERE last_login < '2023-01-01'
LIMIT 1000;
-- 循环执行直到影响行数为 0
```

## 审查检查清单

### 安全
- [ ] 无 SQL 注入风险
- [ ] 敏感数据加密存储
- [ ] 连接使用 SSL

### 性能
- [ ] 无 N+1 查询
- [ ] 必要的索引已添加
- [ ] 无全表扫描
- [ ] 大数据量分批处理
- [ ] 连接池配置合理

### 可靠性
- [ ] 事务边界正确
- [ ] 错误正确回滚
- [ ] 有死锁预防措施
- [ ] 迁移脚本可回滚

### 维护性
- [ ] 表/列命名规范
- [ ] 有适当的注释
- [ ] 迁移脚本版本化
