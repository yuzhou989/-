# 新闻管理系统数据库

数据库课程实践项目（第 4.1～4.10 节数据库详细设计 SQL 脚本）。

## 运行环境

- MySQL 8.0 及以上（InnoDB 引擎，字符集 `utf8mb4`）
- 客户端：MySQL Workbench 8.0 / MySQL CLI

## 目录说明

- `sql/schema.sql`：一键建库、建账号、建表、外键、索引、视图、触发器、存储过程/函数、定时事件与角色授权（合并自 `01`～`09`）。
- `sql/data.sql`：一键初始化测试数据（同 `10_test_data.sql`）。
- 分节脚本：
  - `sql/01_create_db_user.sql`：创建数据库 `news_db` 与 8 类账号
  - `sql/02_create_tables.sql`：创建 14 张数据表（含 `view_log` 按月分区）
  - `sql/03_constraints.sql`：添加 22 项外键约束
  - `sql/04_indexes.sql`：创建 16 个二级与全文索引
  - `sql/05_views.sql`：创建 9 个业务、脱敏与 AI 只读视图
  - `sql/06_triggers.sql`：创建 15 个校验与计数维护触发器
  - `sql/07_procedures.sql`：创建 3 个函数、7 个存储过程与定时发布事件
  - `sql/08_transaction.sql`：创建乐观锁草稿保存过程 `sp_news_save_draft`
  - `sql/09_privileges.sql`：创建 8 个角色并配置最小权限授权
  - `sql/10_test_data.sql`：初始化 2026 年 10～12 月测试数据

## 使用方法

在 MySQL Workbench 或命令行中依次执行以下两个脚本即可完成复现：

```sql
SOURCE sql/schema.sql;
SOURCE sql/data.sql;
```

也可以使用 `sql/` 目录下的分节脚本按 `01` → `10` 顺序执行。
