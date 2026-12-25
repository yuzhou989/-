DROP DATABASE IF EXISTS news_db;

CREATE DATABASE news_db
    DEFAULT CHARACTER SET utf8mb4
    DEFAULT COLLATE utf8mb4_0900_ai_ci;

USE news_db;

DROP USER IF EXISTS
    'news_app'@'localhost',
    'news_reporter'@'localhost',
    'news_chief'@'localhost',
    'news_comment'@'localhost',
    'news_zongbian'@'localhost',
    'news_admin'@'localhost',
    'news_ai'@'localhost',
    'news_backup'@'localhost';

CREATE USER 'news_app'@'localhost' IDENTIFIED BY 'App#News2026'
    PASSWORD EXPIRE NEVER
    COMMENT '应用后端连接账号';

CREATE USER 'news_reporter'@'localhost' IDENTIFIED BY 'Rpt#News2026'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1
    COMMENT '记者/编辑';

CREATE USER 'news_chief'@'localhost' IDENTIFIED BY 'Chf#News2026'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1
    COMMENT '栏目主编';

CREATE USER 'news_comment'@'localhost' IDENTIFIED BY 'Cmt#News2026'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1
    COMMENT '评论管理员';

CREATE USER 'news_zongbian'@'localhost' IDENTIFIED BY 'Zb#News2026'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1
    COMMENT '总编辑';

CREATE USER 'news_admin'@'localhost' IDENTIFIED BY 'Adm#News2026'
    PASSWORD EXPIRE INTERVAL 90 DAY
    FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1
    COMMENT '系统管理员';

CREATE USER 'news_ai'@'localhost' IDENTIFIED BY 'Ai#News2026'
    PASSWORD EXPIRE NEVER
    COMMENT 'AI只读账号';

CREATE USER 'news_backup'@'localhost' IDENTIFIED BY 'Bak#News2026'
    PASSWORD EXPIRE NEVER
    COMMENT '备份账号';

SHOW CREATE DATABASE news_db;

SELECT user, host, plugin, password_lifetime, account_locked,
       JSON_UNQUOTE(JSON_EXTRACT(user_attributes, '$.metadata.comment')) AS remark
FROM mysql.user
WHERE user LIKE 'news\_%'
ORDER BY user;
