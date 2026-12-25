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

USE news_db;
SET NAMES utf8mb4;

CREATE TABLE news_category (
    category_id      INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '栏目ID',
    parent_id        INT UNSIGNED NULL                    COMMENT '上级栏目ID，一级栏目为空',
    category_name    VARCHAR(50)  NOT NULL                COMMENT '栏目名称',
    category_code    VARCHAR(30)  NOT NULL                COMMENT '栏目编码，用于前台URL',
    level_no         TINYINT      NOT NULL DEFAULT 1      COMMENT '层级：1一级栏目 2二级栏目',
    chief_editor_id  INT UNSIGNED NULL                    COMMENT '栏目主编，对应editor.editor_id',
    sort_no          INT          NOT NULL DEFAULT 0      COMMENT '排序号，越小越靠前',
    status           TINYINT      NOT NULL DEFAULT 1      COMMENT '状态：1启用 0停用',
    created_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
    PRIMARY KEY (category_id),
    UNIQUE KEY uk_category_code (category_code),
    UNIQUE KEY uk_category_parent_name (parent_id, category_name),
    CONSTRAINT ck_category_level  CHECK (level_no IN (1, 2)),
    CONSTRAINT ck_category_status CHECK (status IN (0, 1)),
    CONSTRAINT ck_category_parent CHECK ((level_no = 1 AND parent_id IS NULL)
                                      OR (level_no = 2 AND parent_id IS NOT NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '新闻栏目表';

CREATE TABLE editor (
    editor_id    INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '编辑ID',
    user_id      INT UNSIGNED NULL                    COMMENT '绑定的系统账号，未开通账号时为空',
    editor_name  VARCHAR(30)  NOT NULL                COMMENT '真实姓名',
    pen_name     VARCHAR(30)  NULL                    COMMENT '笔名，前台署名优先显示笔名',
    gender       CHAR(1)      NOT NULL DEFAULT 'M'    COMMENT '性别：M男 F女',
    position     VARCHAR(10)  NOT NULL DEFAULT '记者' COMMENT '岗位：记者/编辑/栏目主编/总编辑',
    phone        CHAR(11)     NULL                    COMMENT '手机号',
    email        VARCHAR(100) NULL                    COMMENT '工作邮箱',
    hire_date    DATE         NULL                    COMMENT '入职日期',
    status       TINYINT      NOT NULL DEFAULT 1      COMMENT '状态：1在职 0离职',
    created_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '建档时间',
    PRIMARY KEY (editor_id),
    UNIQUE KEY uk_editor_user  (user_id),
    UNIQUE KEY uk_editor_phone (phone),
    CONSTRAINT ck_editor_gender   CHECK (gender IN ('M', 'F')),
    CONSTRAINT ck_editor_position CHECK (position IN ('记者', '编辑', '栏目主编', '总编辑')),
    CONSTRAINT ck_editor_status   CHECK (status IN (0, 1)),
    CONSTRAINT ck_editor_phone    CHECK (phone IS NULL OR phone REGEXP '^1[3-9][0-9]{9}$'),
    CONSTRAINT ck_editor_email    CHECK (email IS NULL OR email LIKE '%_@_%._%')
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '编辑（采编人员）表';

CREATE TABLE news (
    news_id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '稿件ID',
    category_id        INT UNSIGNED    NOT NULL                COMMENT '所属栏目ID',
    author_id          INT UNSIGNED    NOT NULL                COMMENT '作者，对应editor.editor_id',
    title              VARCHAR(200)    NOT NULL                COMMENT '标题',
    subtitle           VARCHAR(200)    NULL                    COMMENT '副标题',
    summary            VARCHAR(500)    NULL                    COMMENT '摘要，可采纳AI建议后人工确认',
    content            TEXT            NOT NULL                COMMENT '正文',
    source             VARCHAR(100)    NOT NULL DEFAULT '本站原创' COMMENT '稿件来源',
    status             TINYINT         NOT NULL DEFAULT 0      COMMENT '状态：0草稿 1待审 2已发布 3已下线',
    plan_publish_time  DATETIME        NULL                    COMMENT '定时发布时间，空表示终审通过后立即发布',
    publish_time       DATETIME        NULL                    COMMENT '实际发布时间',
    offline_time       DATETIME        NULL                    COMMENT '下线时间',
    offline_reason     VARCHAR(200)    NULL                    COMMENT '下线原因',
    view_count         INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '阅读量（冗余计数，触发器维护）',
    comment_count      INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '已通过评论数（冗余计数，触发器维护）',
    version            INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '乐观锁版本号，每保存一次加1',
    is_deleted         TINYINT         NOT NULL DEFAULT 0      COMMENT '逻辑删除：0正常 1已删除',
    created_at         DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at         DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
    PRIMARY KEY (news_id),
    CONSTRAINT ck_news_status  CHECK (status IN (0, 1, 2, 3)),
    CONSTRAINT ck_news_deleted CHECK (is_deleted IN (0, 1)),
    CONSTRAINT ck_news_title   CHECK (CHAR_LENGTH(TRIM(title)) >= 5),
    CONSTRAINT ck_news_publish CHECK (status NOT IN (2, 3) OR publish_time IS NOT NULL),
    CONSTRAINT ck_news_offline CHECK (status <> 3 OR (offline_time IS NOT NULL AND offline_reason IS NOT NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '稿件表';

CREATE TABLE tag (
    tag_id      INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '标签ID',
    tag_name    VARCHAR(30)  NOT NULL                COMMENT '标签名称',
    tag_type    VARCHAR(10)  NOT NULL DEFAULT '主题' COMMENT '标签类型：主题/人物/地区/机构',
    use_count   INT UNSIGNED NOT NULL DEFAULT 0      COMMENT '被引用次数（触发器维护）',
    merged_to   INT UNSIGNED NULL                    COMMENT '合并后指向的标签ID，未合并为空',
    status      TINYINT      NOT NULL DEFAULT 1      COMMENT '状态：1正常 0已合并或停用',
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    PRIMARY KEY (tag_id),
    UNIQUE KEY uk_tag_name (tag_name),
    CONSTRAINT ck_tag_type   CHECK (tag_type IN ('主题', '人物', '地区', '机构')),
    CONSTRAINT ck_tag_status CHECK (status IN (0, 1))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '标签字典表';

CREATE TABLE news_tag (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '主键',
    news_id     BIGINT UNSIGNED NOT NULL                COMMENT '稿件ID',
    tag_id      INT UNSIGNED    NOT NULL                COMMENT '标签ID',
    source      VARCHAR(10)     NOT NULL DEFAULT 'MANUAL' COMMENT '来源：MANUAL人工 AI模型建议后采纳',
    created_by  INT UNSIGNED    NULL                    COMMENT '打标签的编辑ID',
    created_at  DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_news_tag (news_id, tag_id),
    CONSTRAINT ck_news_tag_source CHECK (source IN ('MANUAL', 'AI'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '稿件标签关联表';

CREATE TABLE review_log (
    log_id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '流水ID',
    news_id        BIGINT UNSIGNED NOT NULL                COMMENT '稿件ID',
    review_step    VARCHAR(10)     NOT NULL                COMMENT '环节：SUBMIT提交 FIRST初审 FINAL终审 OFFLINE下线',
    result         VARCHAR(10)     NULL                    COMMENT '结论：PASS通过 REJECT驳回，提交和下线时为空',
    reviewer_id    INT UNSIGNED    NOT NULL                COMMENT '操作人editor_id（提交时为作者本人）',
    opinion        VARCHAR(500)    NULL                    COMMENT '审核意见或下线原因',
    status_before  TINYINT         NOT NULL                COMMENT '操作前稿件状态',
    status_after   TINYINT         NOT NULL                COMMENT '操作后稿件状态',
    created_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '操作时间',
    PRIMARY KEY (log_id),
    CONSTRAINT ck_review_step   CHECK (review_step IN ('SUBMIT', 'FIRST', 'FINAL', 'OFFLINE')),
    CONSTRAINT ck_review_result CHECK ((review_step IN ('FIRST', 'FINAL') AND result IN ('PASS', 'REJECT'))
                                    OR (review_step IN ('SUBMIT', 'OFFLINE') AND result IS NULL)),
    CONSTRAINT ck_review_opinion CHECK (result IS NULL OR result <> 'REJECT' OR CHAR_LENGTH(TRIM(opinion)) > 0),
    CONSTRAINT ck_review_status CHECK (status_before BETWEEN 0 AND 3 AND status_after BETWEEN 0 AND 3)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '稿件审核流水表';

CREATE TABLE attachment (
    attach_id    BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '附件ID',
    news_id      BIGINT UNSIGNED NOT NULL                COMMENT '所属稿件ID',
    file_name    VARCHAR(200)    NOT NULL                COMMENT '原始文件名',
    file_path    VARCHAR(300)    NOT NULL                COMMENT '存储路径（相对路径）',
    file_type    VARCHAR(10)     NOT NULL DEFAULT 'image' COMMENT '类型：image图片 video视频 audio音频 file文档',
    file_size    INT UNSIGNED    NOT NULL                COMMENT '文件大小（字节）',
    uploader_id  INT UNSIGNED    NOT NULL                COMMENT '上传人editor_id',
    sort_no      TINYINT         NOT NULL DEFAULT 1      COMMENT '在稿件中的显示顺序',
    created_at   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '上传时间',
    PRIMARY KEY (attach_id),
    UNIQUE KEY uk_attach_path (file_path),
    CONSTRAINT ck_attach_type CHECK (file_type IN ('image', 'video', 'audio', 'file')),
    CONSTRAINT ck_attach_size CHECK (file_size > 0 AND file_size <= 104857600)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '稿件附件表';

CREATE TABLE comment (
    comment_id     BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '评论ID',
    news_id        BIGINT UNSIGNED NOT NULL                COMMENT '稿件ID',
    parent_id      BIGINT UNSIGNED NULL                    COMMENT '回复的评论ID，顶层评论为空',
    reader_nick    VARCHAR(30)     NOT NULL DEFAULT '网友' COMMENT '读者昵称',
    reader_ip      VARCHAR(45)     NOT NULL                COMMENT '读者IP（兼容IPv6长度）',
    content        VARCHAR(1000)   NOT NULL                COMMENT '评论内容',
    status         TINYINT         NOT NULL DEFAULT 0      COMMENT '状态：0待审 1通过 2驳回 3屏蔽',
    audit_user_id  INT UNSIGNED    NULL                    COMMENT '审核人，对应sys_user.user_id',
    audit_time     DATETIME        NULL                    COMMENT '审核时间',
    audit_remark   VARCHAR(200)    NULL                    COMMENT '审核备注',
    like_count     INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '点赞数',
    created_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发表时间',
    PRIMARY KEY (comment_id),
    CONSTRAINT ck_comment_status  CHECK (status IN (0, 1, 2, 3)),
    CONSTRAINT ck_comment_content CHECK (CHAR_LENGTH(TRIM(content)) > 0),
    CONSTRAINT ck_comment_audit   CHECK (status = 0 OR (audit_user_id IS NOT NULL AND audit_time IS NOT NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '读者评论表';

CREATE TABLE view_log (
    view_id       BIGINT UNSIGNED   NOT NULL AUTO_INCREMENT COMMENT '日志ID',
    news_id       BIGINT UNSIGNED   NOT NULL                COMMENT '稿件ID',
    reader_key    VARCHAR(64)       NOT NULL                COMMENT '读者标识（用户ID或设备Cookie摘要），用于去重',
    ip            VARCHAR(45)       NOT NULL                COMMENT '访问IP',
    client_type   VARCHAR(10)       NOT NULL DEFAULT 'PC'   COMMENT '终端：PC/APP/H5',
    stay_seconds  SMALLINT UNSIGNED NOT NULL DEFAULT 0      COMMENT '页面停留秒数',
    view_time     DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '浏览时间',
    PRIMARY KEY (view_id, view_time),
    CONSTRAINT ck_view_client CHECK (client_type IN ('PC', 'APP', 'H5'))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '稿件浏览日志表'
PARTITION BY RANGE COLUMNS (view_time) (
    PARTITION p202609 VALUES LESS THAN ('2026-10-01'),
    PARTITION p202610 VALUES LESS THAN ('2026-11-01'),
    PARTITION p202611 VALUES LESS THAN ('2026-12-01'),
    PARTITION p202612 VALUES LESS THAN ('2027-01-01'),
    PARTITION p202701 VALUES LESS THAN ('2027-02-01'),
    PARTITION pmax    VALUES LESS THAN (MAXVALUE)
);

CREATE TABLE recommend (
    rec_id         INT UNSIGNED    NOT NULL AUTO_INCREMENT COMMENT '推荐记录ID',
    news_id        BIGINT UNSIGNED NOT NULL                COMMENT '被推荐的稿件ID',
    position_code  VARCHAR(20)     NOT NULL                COMMENT '推荐位置：HOME_TOP首页头条 HOME_FOCUS首页焦点图 CHANNEL_TOP频道头条',
    slot_no        TINYINT         NOT NULL DEFAULT 1      COMMENT '位置内序号',
    start_time     DATETIME        NOT NULL                COMMENT '生效开始时间',
    end_time       DATETIME        NOT NULL                COMMENT '生效结束时间',
    created_by     INT UNSIGNED    NOT NULL                COMMENT '安排人editor_id',
    status         TINYINT         NOT NULL DEFAULT 1      COMMENT '状态：1有效 0已取消',
    created_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    PRIMARY KEY (rec_id),
    UNIQUE KEY uk_rec_slot_start (position_code, slot_no, start_time),
    CONSTRAINT ck_rec_position CHECK (position_code IN ('HOME_TOP', 'HOME_FOCUS', 'CHANNEL_TOP')),
    CONSTRAINT ck_rec_slot     CHECK (slot_no BETWEEN 1 AND 10),
    CONSTRAINT ck_rec_time     CHECK (end_time > start_time),
    CONSTRAINT ck_rec_status   CHECK (status IN (0, 1))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '推荐位排期表';

CREATE TABLE sys_role (
    role_id     INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '角色ID',
    role_code   VARCHAR(30)  NOT NULL                COMMENT '角色编码',
    role_name   VARCHAR(30)  NOT NULL                COMMENT '角色名称',
    data_scope  VARCHAR(10)  NOT NULL DEFAULT 'SELF' COMMENT '数据范围：SELF本人 CATEGORY本栏目 ALL全部',
    remark      VARCHAR(200) NULL                    COMMENT '角色说明',
    status      TINYINT      NOT NULL DEFAULT 1      COMMENT '状态：1启用 0停用',
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    PRIMARY KEY (role_id),
    UNIQUE KEY uk_role_code (role_code),
    UNIQUE KEY uk_role_name (role_name),
    CONSTRAINT ck_role_scope  CHECK (data_scope IN ('SELF', 'CATEGORY', 'ALL')),
    CONSTRAINT ck_role_status CHECK (status IN (0, 1))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '系统角色表';

CREATE TABLE sys_user (
    user_id          INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '用户ID',
    username         VARCHAR(30)  NOT NULL                COMMENT '登录名',
    password_hash    CHAR(64)     NOT NULL                COMMENT '密码哈希（SHA-256，十六进制64位）',
    salt             CHAR(16)     NOT NULL                COMMENT '随机盐值',
    real_name        VARCHAR(30)  NOT NULL                COMMENT '真实姓名',
    phone            CHAR(11)     NULL                    COMMENT '手机号（敏感字段，视图中脱敏）',
    email            VARCHAR(100) NULL                    COMMENT '邮箱',
    role_id          INT UNSIGNED NOT NULL                COMMENT '角色ID',
    status           TINYINT      NOT NULL DEFAULT 1      COMMENT '状态：1正常 0禁用',
    last_login_time  DATETIME     NULL                    COMMENT '最近登录时间',
    created_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    updated_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
    PRIMARY KEY (user_id),
    UNIQUE KEY uk_user_name  (username),
    UNIQUE KEY uk_user_phone (phone),
    CONSTRAINT ck_user_name   CHECK (CHAR_LENGTH(username) >= 4),
    CONSTRAINT ck_user_hash   CHECK (CHAR_LENGTH(password_hash) = 64),
    CONSTRAINT ck_user_status CHECK (status IN (0, 1)),
    CONSTRAINT ck_user_phone  CHECK (phone IS NULL OR phone REGEXP '^1[3-9][0-9]{9}$')
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '系统用户表';

CREATE TABLE ai_request_log (
    req_id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '调用ID',
    scene_code         VARCHAR(20)     NOT NULL                COMMENT '场景：NL2SQL自然语言查询 SUMMARY_TAG摘要标签 DB_ASSIST建表与优化',
    user_id            INT UNSIGNED    NOT NULL                COMMENT '发起调用的用户ID',
    question           TEXT            NOT NULL                COMMENT '用户提问或输入内容（已脱敏）',
    prompt_version     VARCHAR(20)     NOT NULL                COMMENT '提示词模板版本号',
    model_name         VARCHAR(50)     NOT NULL                COMMENT '模型名称',
    context_digest     VARCHAR(500)    NULL                    COMMENT '上下文摘要，如用到的视图名',
    response           MEDIUMTEXT      NULL                    COMMENT '模型返回内容',
    elapsed_ms         INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '耗时（毫秒）',
    prompt_tokens      INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '输入Token数',
    completion_tokens  INT UNSIGNED    NOT NULL DEFAULT 0      COMMENT '输出Token数',
    call_status        VARCHAR(10)     NOT NULL DEFAULT 'SUCCESS' COMMENT '调用结果：SUCCESS成功 FAIL失败 TIMEOUT超时',
    error_msg          VARCHAR(500)    NULL                    COMMENT '失败原因',
    created_at         DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '调用时间',
    PRIMARY KEY (req_id),
    CONSTRAINT ck_ai_scene  CHECK (scene_code IN ('NL2SQL', 'SUMMARY_TAG', 'DB_ASSIST')),
    CONSTRAINT ck_ai_status CHECK (call_status IN ('SUCCESS', 'FAIL', 'TIMEOUT')),
    CONSTRAINT ck_ai_error  CHECK (call_status = 'SUCCESS' OR error_msg IS NOT NULL)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = 'AI调用日志表';

CREATE TABLE ai_suggestion (
    sug_id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '建议ID',
    req_id         BIGINT UNSIGNED NULL                    COMMENT '来源调用ID',
    target_type    VARCHAR(10)     NOT NULL                COMMENT '建议对象类型：NEWS稿件 COMMENT评论',
    target_id      BIGINT UNSIGNED NOT NULL                COMMENT '建议对象ID',
    sug_type       VARCHAR(10)     NOT NULL                COMMENT '建议类型：SUMMARY摘要 TAG标签 RISK敏感风险 CATEGORY栏目',
    content        JSON            NOT NULL                COMMENT '建议内容（JSON）',
    confidence     DECIMAL(4, 3)   NOT NULL DEFAULT 0.000  COMMENT '置信度0~1',
    review_status  TINYINT         NOT NULL DEFAULT 0      COMMENT '处理状态：0待确认 1已采纳 2已拒绝',
    reviewer_id    INT UNSIGNED    NULL                    COMMENT '确认人sys_user.user_id',
    review_time    DATETIME        NULL                    COMMENT '确认时间',
    created_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生成时间',
    PRIMARY KEY (sug_id),
    CONSTRAINT ck_sug_target CHECK (target_type IN ('NEWS', 'COMMENT')),
    CONSTRAINT ck_sug_type   CHECK (sug_type IN ('SUMMARY', 'TAG', 'RISK', 'CATEGORY')),
    CONSTRAINT ck_sug_conf   CHECK (confidence BETWEEN 0 AND 1),
    CONSTRAINT ck_sug_status CHECK (review_status IN (0, 1, 2)),
    CONSTRAINT ck_sug_review CHECK (review_status = 0 OR (reviewer_id IS NOT NULL AND review_time IS NOT NULL))
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = 'AI建议表';

SELECT table_name, table_comment, table_rows, create_options
FROM information_schema.tables
WHERE table_schema = 'news_db'
ORDER BY create_time, table_name;

SELECT table_name, COUNT(*) AS column_cnt,
       SUM(column_comment = '') AS no_comment_cnt
FROM information_schema.columns
WHERE table_schema = 'news_db'
GROUP BY table_name;

USE news_db;

ALTER TABLE news_category
    ADD CONSTRAINT fk_category_parent FOREIGN KEY (parent_id)
        REFERENCES news_category (category_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    ADD CONSTRAINT fk_category_chief FOREIGN KEY (chief_editor_id)
        REFERENCES editor (editor_id) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE editor
    ADD CONSTRAINT fk_editor_user FOREIGN KEY (user_id)
        REFERENCES sys_user (user_id) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE news
    ADD CONSTRAINT fk_news_category FOREIGN KEY (category_id)
        REFERENCES news_category (category_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT fk_news_author FOREIGN KEY (author_id)
        REFERENCES editor (editor_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE tag
    ADD CONSTRAINT fk_tag_merged FOREIGN KEY (merged_to)
        REFERENCES tag (tag_id) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE news_tag
    ADD CONSTRAINT fk_news_tag_news FOREIGN KEY (news_id)
        REFERENCES news (news_id) ON DELETE CASCADE ON UPDATE CASCADE,
    ADD CONSTRAINT fk_news_tag_tag FOREIGN KEY (tag_id)
        REFERENCES tag (tag_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT fk_news_tag_editor FOREIGN KEY (created_by)
        REFERENCES editor (editor_id) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE review_log
    ADD CONSTRAINT fk_review_news FOREIGN KEY (news_id)
        REFERENCES news (news_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT fk_review_editor FOREIGN KEY (reviewer_id)
        REFERENCES editor (editor_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE attachment
    ADD CONSTRAINT fk_attach_news FOREIGN KEY (news_id)
        REFERENCES news (news_id) ON DELETE CASCADE ON UPDATE CASCADE,
    ADD CONSTRAINT fk_attach_uploader FOREIGN KEY (uploader_id)
        REFERENCES editor (editor_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE comment
    ADD CONSTRAINT fk_comment_news FOREIGN KEY (news_id)
        REFERENCES news (news_id) ON DELETE CASCADE ON UPDATE CASCADE,
    ADD CONSTRAINT fk_comment_parent FOREIGN KEY (parent_id)
        REFERENCES comment (comment_id) ON DELETE CASCADE ON UPDATE CASCADE,
    ADD CONSTRAINT fk_comment_auditor FOREIGN KEY (audit_user_id)
        REFERENCES sys_user (user_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE recommend
    ADD CONSTRAINT fk_rec_news FOREIGN KEY (news_id)
        REFERENCES news (news_id) ON DELETE CASCADE ON UPDATE CASCADE,
    ADD CONSTRAINT fk_rec_editor FOREIGN KEY (created_by)
        REFERENCES editor (editor_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE sys_user
    ADD CONSTRAINT fk_user_role FOREIGN KEY (role_id)
        REFERENCES sys_role (role_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE ai_request_log
    ADD CONSTRAINT fk_ai_req_user FOREIGN KEY (user_id)
        REFERENCES sys_user (user_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE ai_suggestion
    ADD CONSTRAINT fk_sug_req FOREIGN KEY (req_id)
        REFERENCES ai_request_log (req_id) ON DELETE SET NULL ON UPDATE CASCADE,
    ADD CONSTRAINT fk_sug_reviewer FOREIGN KEY (reviewer_id)
        REFERENCES sys_user (user_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

SELECT k.table_name      AS 子表,
       k.column_name     AS 外键字段,
       k.referenced_table_name  AS 父表,
       k.referenced_column_name AS 父表字段,
       r.delete_rule     AS 删除规则,
       r.update_rule     AS 更新规则,
       k.constraint_name AS 约束名
FROM information_schema.key_column_usage k
JOIN information_schema.referential_constraints r
  ON r.constraint_schema = k.constraint_schema AND r.constraint_name = k.constraint_name
WHERE k.table_schema = 'news_db' AND k.referenced_table_name IS NOT NULL
ORDER BY k.table_name, k.constraint_name;

SELECT tc.table_name, COUNT(*) AS check_cnt
FROM information_schema.table_constraints tc
WHERE tc.table_schema = 'news_db' AND tc.constraint_type = 'CHECK'
GROUP BY tc.table_name
ORDER BY check_cnt DESC;

USE news_db;

CREATE INDEX idx_news_cat_status_pub ON news (category_id, status, publish_time);
CREATE INDEX idx_news_author_status ON news (author_id, status, created_at);
CREATE INDEX idx_news_status_plan ON news (status, plan_publish_time);
CREATE INDEX idx_news_status_pub ON news (status, publish_time);
CREATE FULLTEXT INDEX ft_news_title_content ON news (title, content) WITH PARSER ngram;

CREATE INDEX idx_review_news_step ON review_log (news_id, review_step, result);
CREATE INDEX idx_review_reviewer_time ON review_log (reviewer_id, created_at);

CREATE INDEX idx_comment_news_status ON comment (news_id, status, created_at);
CREATE INDEX idx_comment_status_time ON comment (status, created_at);

CREATE INDEX idx_view_news_time ON view_log (news_id, view_time);
CREATE INDEX idx_view_time ON view_log (view_time);

CREATE INDEX idx_news_tag_tag ON news_tag (tag_id, news_id);
CREATE INDEX idx_rec_pos_time ON recommend (position_code, status, start_time, end_time);
CREATE INDEX idx_attach_news ON attachment (news_id, sort_no);
CREATE INDEX idx_ai_scene_time ON ai_request_log (scene_code, created_at);
CREATE INDEX idx_sug_target ON ai_suggestion (target_type, target_id, review_status);

SELECT table_name AS 表名,
       index_name AS 索引名,
       GROUP_CONCAT(column_name ORDER BY seq_in_index) AS 索引列,
       IF(non_unique = 0, '唯一', '普通') AS 类型,
       index_type AS 结构
FROM information_schema.statistics
WHERE table_schema = 'news_db' AND index_name <> 'PRIMARY'
GROUP BY table_name, index_name, non_unique, index_type
ORDER BY table_name, index_name;

USE news_db;

CREATE OR REPLACE VIEW v_news_published AS
SELECT n.news_id,
       n.title,
       c.category_name,
       IFNULL(p.category_name, c.category_name) AS top_category,
       IFNULL(e.pen_name, e.editor_name)        AS author,
       n.source,
       n.summary,
       n.publish_time,
       n.view_count,
       n.comment_count
FROM news n
JOIN news_category c      ON c.category_id = n.category_id
LEFT JOIN news_category p ON p.category_id = c.parent_id
JOIN editor e             ON e.editor_id = n.author_id
WHERE n.status = 2 AND n.is_deleted = 0;

CREATE OR REPLACE VIEW v_news_review_todo AS
SELECT n.news_id,
       n.title,
       c.category_name,
       e.editor_name AS author,
       s.submit_time,
       CASE
           WHEN f1.log_id IS NULL THEN '待初审'
           WHEN f2.log_id IS NULL THEN '待终审'
           ELSE '待定时发布'
       END AS todo_step,
       n.plan_publish_time,
       TIMESTAMPDIFF(HOUR, s.submit_time, NOW()) AS waiting_hours
FROM news n
JOIN news_category c ON c.category_id = n.category_id
JOIN editor e        ON e.editor_id = n.author_id
JOIN (SELECT news_id, MAX(log_id) AS last_submit_id, MAX(created_at) AS submit_time
      FROM review_log
      WHERE review_step = 'SUBMIT'
      GROUP BY news_id) s ON s.news_id = n.news_id
LEFT JOIN review_log f1 ON f1.news_id = n.news_id AND f1.review_step = 'FIRST'
                       AND f1.result = 'PASS' AND f1.log_id > s.last_submit_id
LEFT JOIN review_log f2 ON f2.news_id = n.news_id AND f2.review_step = 'FINAL'
                       AND f2.result = 'PASS' AND f2.log_id > s.last_submit_id
WHERE n.status = 1 AND n.is_deleted = 0;

CREATE OR REPLACE VIEW v_editor_work_stat AS
SELECT e.editor_id,
       e.editor_name,
       e.position,
       COUNT(n.news_id)                    AS total_cnt,
       IFNULL(SUM(n.status = 2), 0)        AS published_cnt,
       IFNULL(SUM(n.status = 3), 0)        AS offline_cnt,
       IFNULL(SUM(n.status IN (0, 1)), 0)  AS working_cnt,
       IFNULL(SUM(n.view_count), 0)        AS total_views,
       ROUND(AVG(CASE WHEN n.status IN (2, 3)
                      THEN TIMESTAMPDIFF(MINUTE, s.submit_time, n.publish_time) END) / 60, 1) AS avg_review_hours
FROM editor e
LEFT JOIN news n ON n.author_id = e.editor_id AND n.is_deleted = 0
LEFT JOIN (SELECT news_id, MAX(created_at) AS submit_time
           FROM review_log
           WHERE review_step = 'SUBMIT'
           GROUP BY news_id) s ON s.news_id = n.news_id
WHERE e.position IN ('记者', '编辑')
GROUP BY e.editor_id, e.editor_name, e.position;

CREATE OR REPLACE VIEW v_category_read_rank AS
SELECT t.category_id,
       t.category_name,
       t.news_cnt,
       t.total_views,
       t.total_comments,
       RANK() OVER (ORDER BY t.total_views DESC) AS read_rank
FROM (SELECT top.category_id,
             top.category_name,
             COUNT(n.news_id)                AS news_cnt,
             IFNULL(SUM(n.view_count), 0)    AS total_views,
             IFNULL(SUM(n.comment_count), 0) AS total_comments
      FROM news_category top
      LEFT JOIN news_category c ON c.category_id = top.category_id OR c.parent_id = top.category_id
      LEFT JOIN news n ON n.category_id = c.category_id AND n.status = 2 AND n.is_deleted = 0
      WHERE top.level_no = 1 AND top.status = 1
      GROUP BY top.category_id, top.category_name) t;

CREATE OR REPLACE VIEW v_hot_news_7d AS
SELECT n.news_id,
       n.title,
       c.category_name,
       COUNT(*)                     AS pv,
       COUNT(DISTINCT v.reader_key) AS uv,
       DENSE_RANK() OVER (ORDER BY COUNT(*) DESC) AS hot_rank
FROM view_log v
JOIN news n          ON n.news_id = v.news_id
JOIN news_category c ON c.category_id = n.category_id
WHERE v.view_time >= NOW() - INTERVAL 7 DAY
  AND n.status = 2 AND n.is_deleted = 0
GROUP BY n.news_id, n.title, c.category_name;

CREATE OR REPLACE VIEW v_comment_pending AS
SELECT cm.comment_id,
       cm.news_id,
       n.title AS news_title,
       cm.reader_nick,
       CONCAT(SUBSTRING_INDEX(cm.reader_ip, '.', 2), '.*.*') AS reader_ip_mask,
       cm.content,
       cm.parent_id,
       cm.created_at
FROM comment cm
JOIN news n ON n.news_id = cm.news_id
WHERE cm.status = 0;

CREATE OR REPLACE VIEW v_sys_user_safe AS
SELECT u.user_id,
       u.username,
       u.real_name,
       CONCAT(LEFT(u.phone, 3), '****', RIGHT(u.phone, 4)) AS phone_mask,
       r.role_name,
       r.data_scope,
       IF(u.status = 1, '正常', '禁用') AS status_name,
       u.last_login_time
FROM sys_user u
JOIN sys_role r ON r.role_id = u.role_id;

CREATE OR REPLACE VIEW v_ai_news_brief AS
SELECT n.news_id                          AS 稿件编号,
       n.title                            AS 标题,
       IFNULL(p.category_name, c.category_name) AS 一级栏目,
       c.category_name                    AS 栏目,
       IFNULL(e.pen_name, e.editor_name)  AS 署名,
       CASE n.status WHEN 0 THEN '草稿' WHEN 1 THEN '待审'
                     WHEN 2 THEN '已发布' WHEN 3 THEN '已下线' END AS 状态,
       n.publish_time                     AS 发布时间,
       DATE_FORMAT(n.publish_time, '%Y-%m') AS 发布月份,
       n.view_count                       AS 阅读量,
       n.comment_count                    AS 评论数
FROM news n
JOIN news_category c      ON c.category_id = n.category_id
LEFT JOIN news_category p ON p.category_id = c.parent_id
JOIN editor e             ON e.editor_id = n.author_id
WHERE n.is_deleted = 0;

CREATE OR REPLACE VIEW v_ai_view_daily AS
SELECT DATE(v.view_time)                        AS 日期,
       IFNULL(p.category_name, c.category_name) AS 一级栏目,
       COUNT(*)                                 AS 浏览次数,
       COUNT(DISTINCT v.reader_key)             AS 访客数
FROM view_log v
JOIN news n               ON n.news_id = v.news_id
JOIN news_category c      ON c.category_id = n.category_id
LEFT JOIN news_category p ON p.category_id = c.parent_id
GROUP BY DATE(v.view_time), IFNULL(p.category_name, c.category_name);

SELECT table_name AS view_name, security_type, is_updatable
FROM information_schema.views
WHERE table_schema = 'news_db'
ORDER BY table_name;

USE news_db;

DROP TRIGGER IF EXISTS trg_news_bi;
DROP TRIGGER IF EXISTS trg_news_bu;
DROP TRIGGER IF EXISTS trg_news_bd;
DROP TRIGGER IF EXISTS trg_review_log_bu;
DROP TRIGGER IF EXISTS trg_review_log_bd;
DROP TRIGGER IF EXISTS trg_view_log_bi;
DROP TRIGGER IF EXISTS trg_view_log_ai;
DROP TRIGGER IF EXISTS trg_comment_bi;
DROP TRIGGER IF EXISTS trg_comment_bu;
DROP TRIGGER IF EXISTS trg_comment_au;
DROP TRIGGER IF EXISTS trg_news_tag_ai;
DROP TRIGGER IF EXISTS trg_news_tag_ad;
DROP TRIGGER IF EXISTS trg_category_bu;
DROP TRIGGER IF EXISTS trg_recommend_bi;
DROP TRIGGER IF EXISTS trg_recommend_bu;

DELIMITER $$

CREATE TRIGGER trg_news_bi BEFORE INSERT ON news
FOR EACH ROW
BEGIN
    IF NEW.status <> 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '新建稿件只能是草稿状态';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM news_category
                   WHERE category_id = NEW.category_id AND status = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '栏目不存在或已停用';
    END IF;
    SET NEW.view_count = 0,
        NEW.comment_count = 0,
        NEW.version = 0,
        NEW.publish_time = NULL;
END$$

CREATE TRIGGER trg_news_bu BEFORE UPDATE ON news
FOR EACH ROW
BEGIN
    DECLARE v_last_submit BIGINT UNSIGNED;

    IF NEW.status <> OLD.status THEN
        IF NOT ((OLD.status = 0 AND NEW.status = 1)
             OR (OLD.status = 1 AND NEW.status IN (0, 2))
             OR (OLD.status = 2 AND NEW.status = 3)) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '非法的稿件状态跳转';
        END IF;

        IF NEW.status = 2 THEN
            SELECT MAX(log_id) INTO v_last_submit
            FROM review_log
            WHERE news_id = NEW.news_id AND review_step = 'SUBMIT';

            IF v_last_submit IS NULL
               OR NOT EXISTS (SELECT 1 FROM review_log
                              WHERE news_id = NEW.news_id AND review_step = 'FIRST'
                                AND result = 'PASS' AND log_id > v_last_submit)
               OR NOT EXISTS (SELECT 1 FROM review_log
                              WHERE news_id = NEW.news_id AND review_step = 'FINAL'
                                AND result = 'PASS' AND log_id > v_last_submit) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '缺少本轮初审或终审通过记录，禁止发布';
            END IF;

            IF NEW.publish_time IS NULL THEN
                SET NEW.publish_time = NOW();
            END IF;
        END IF;

        IF NEW.status = 3 AND NEW.offline_time IS NULL THEN
            SET NEW.offline_time = NOW();
        END IF;
    END IF;

    IF OLD.status IN (2, 3) AND (NEW.title <> OLD.title OR NEW.content <> OLD.content) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '已发布稿件不能直接修改标题或正文';
    END IF;

    IF NEW.is_deleted = 1 AND OLD.is_deleted = 0 AND NEW.status = 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '已发布稿件请先下线再删除';
    END IF;
END$$

CREATE TRIGGER trg_news_bd BEFORE DELETE ON news
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不允许物理删除，请将is_deleted置为1';
END$$

CREATE TRIGGER trg_review_log_bu BEFORE UPDATE ON review_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '审核流水只允许新增，不能修改';
END$$

CREATE TRIGGER trg_review_log_bd BEFORE DELETE ON review_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '审核流水只允许新增，不能删除';
END$$

CREATE TRIGGER trg_view_log_bi BEFORE INSERT ON view_log
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM news
                   WHERE news_id = NEW.news_id AND status = 2 AND is_deleted = 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不存在或未发布，不能记录浏览';
    END IF;
END$$

CREATE TRIGGER trg_view_log_ai AFTER INSERT ON view_log
FOR EACH ROW
BEGIN
    UPDATE news
    SET view_count = view_count + 1,
        updated_at = updated_at
    WHERE news_id = NEW.news_id;
END$$

CREATE TRIGGER trg_comment_bi BEFORE INSERT ON comment
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM news
                   WHERE news_id = NEW.news_id AND status = 2 AND is_deleted = 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只能评论已发布的稿件';
    END IF;
    IF NEW.parent_id IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM comment
           WHERE comment_id = NEW.parent_id AND news_id = NEW.news_id AND status = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '被回复的评论不存在、未通过审核或不属于该稿件';
    END IF;
    SET NEW.status = 0,
        NEW.audit_user_id = NULL,
        NEW.audit_time = NULL,
        NEW.audit_remark = NULL,
        NEW.like_count = 0;
END$$

CREATE TRIGGER trg_comment_bu BEFORE UPDATE ON comment
FOR EACH ROW
BEGIN
    IF NEW.content <> OLD.content THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '评论内容不允许修改';
    END IF;
    IF NEW.status <> OLD.status THEN
        IF NOT ((OLD.status = 0 AND NEW.status IN (1, 2))
             OR (OLD.status = 1 AND NEW.status = 3)) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '非法的评论状态变更';
        END IF;
        IF NEW.audit_time IS NULL OR NEW.audit_time = OLD.audit_time THEN
            SET NEW.audit_time = NOW();
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_comment_au AFTER UPDATE ON comment
FOR EACH ROW
BEGIN
    IF OLD.status <> 1 AND NEW.status = 1 THEN
        UPDATE news SET comment_count = comment_count + 1, updated_at = updated_at
        WHERE news_id = NEW.news_id;
    ELSEIF OLD.status = 1 AND NEW.status <> 1 THEN
        UPDATE news SET comment_count = IF(comment_count > 0, comment_count - 1, 0), updated_at = updated_at
        WHERE news_id = NEW.news_id;
    END IF;
END$$

CREATE TRIGGER trg_news_tag_ai AFTER INSERT ON news_tag
FOR EACH ROW
BEGIN
    UPDATE tag SET use_count = use_count + 1 WHERE tag_id = NEW.tag_id;
END$$

CREATE TRIGGER trg_news_tag_ad AFTER DELETE ON news_tag
FOR EACH ROW
BEGIN
    UPDATE tag SET use_count = IF(use_count > 0, use_count - 1, 0) WHERE tag_id = OLD.tag_id;
END$$

CREATE TRIGGER trg_category_bu BEFORE UPDATE ON news_category
FOR EACH ROW
BEGIN
    IF OLD.status = 1 AND NEW.status = 0 THEN
        IF EXISTS (SELECT 1 FROM news_category WHERE parent_id = OLD.category_id AND status = 1) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '请先停用该栏目下的二级栏目';
        END IF;
        IF EXISTS (SELECT 1 FROM news n
                   JOIN news_category c ON c.category_id = n.category_id
                   WHERE (c.category_id = OLD.category_id OR c.parent_id = OLD.category_id)
                     AND n.is_deleted = 0) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '栏目下仍有稿件，不能停用';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_recommend_bi BEFORE INSERT ON recommend
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM news WHERE news_id = NEW.news_id AND status = 2 AND is_deleted = 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只能推荐已发布的稿件';
    END IF;
    IF NEW.status = 1 AND EXISTS (
           SELECT 1 FROM recommend
           WHERE position_code = NEW.position_code AND slot_no = NEW.slot_no AND status = 1
             AND NEW.start_time < end_time AND NEW.end_time > start_time) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '该推荐位在此时段已被占用';
    END IF;
END$$

CREATE TRIGGER trg_recommend_bu BEFORE UPDATE ON recommend
FOR EACH ROW
BEGIN
    IF NEW.status = 1 AND EXISTS (
           SELECT 1 FROM recommend
           WHERE position_code = NEW.position_code AND slot_no = NEW.slot_no AND status = 1
             AND rec_id <> NEW.rec_id
             AND NEW.start_time < end_time AND NEW.end_time > start_time) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '该推荐位在此时段已被占用';
    END IF;
END$$

DELIMITER ;

SELECT trigger_name, event_object_table AS table_name,
       action_timing AS timing, event_manipulation AS event
FROM information_schema.triggers
WHERE trigger_schema = 'news_db'
ORDER BY event_object_table, action_timing, event_manipulation;

USE news_db;

DROP FUNCTION  IF EXISTS fn_news_status_name;
DROP FUNCTION  IF EXISTS fn_mask_phone;
DROP FUNCTION  IF EXISTS fn_can_publish;
DROP PROCEDURE IF EXISTS sp_news_submit;
DROP PROCEDURE IF EXISTS sp_news_review;
DROP PROCEDURE IF EXISTS sp_news_publish;
DROP PROCEDURE IF EXISTS sp_news_offline;
DROP PROCEDURE IF EXISTS sp_comment_audit;
DROP PROCEDURE IF EXISTS sp_comment_batch_audit;
DROP PROCEDURE IF EXISTS sp_monthly_report;
DROP EVENT     IF EXISTS ev_timed_publish;

DELIMITER $$

CREATE FUNCTION fn_news_status_name(p_status TINYINT)
RETURNS VARCHAR(10)
DETERMINISTIC NO SQL
BEGIN
    RETURN CASE p_status
               WHEN 0 THEN '草稿'
               WHEN 1 THEN '待审'
               WHEN 2 THEN '已发布'
               WHEN 3 THEN '已下线'
               ELSE '未知'
           END;
END$$

CREATE FUNCTION fn_mask_phone(p_phone VARCHAR(11))
RETURNS VARCHAR(11)
DETERMINISTIC NO SQL
BEGIN
    IF p_phone IS NULL OR CHAR_LENGTH(p_phone) <> 11 THEN
        RETURN p_phone;
    END IF;
    RETURN CONCAT(LEFT(p_phone, 3), '****', RIGHT(p_phone, 4));
END$$

CREATE FUNCTION fn_can_publish(p_news_id BIGINT UNSIGNED)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_last_submit BIGINT UNSIGNED;
    DECLARE v_first INT DEFAULT 0;
    DECLARE v_final INT DEFAULT 0;

    SELECT MAX(log_id) INTO v_last_submit
    FROM review_log WHERE news_id = p_news_id AND review_step = 'SUBMIT';
    IF v_last_submit IS NULL THEN
        RETURN 0;
    END IF;

    SELECT COUNT(*) INTO v_first FROM review_log
    WHERE news_id = p_news_id AND review_step = 'FIRST' AND result = 'PASS' AND log_id > v_last_submit;
    SELECT COUNT(*) INTO v_final FROM review_log
    WHERE news_id = p_news_id AND review_step = 'FINAL' AND result = 'PASS' AND log_id > v_last_submit;

    RETURN IF(v_first > 0 AND v_final > 0, 1, 0);
END$$

CREATE PROCEDURE sp_news_submit(IN p_news_id BIGINT UNSIGNED, IN p_editor_id INT UNSIGNED)
BEGIN
    DECLARE v_status TINYINT;
    DECLARE v_author INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT status, author_id INTO v_status, v_author
    FROM news WHERE news_id = p_news_id AND is_deleted = 0
    FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不存在';
    END IF;
    IF v_author <> p_editor_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只能提交本人撰写的稿件';
    END IF;
    IF v_status <> 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只有草稿状态的稿件可以提交审核';
    END IF;

    UPDATE news SET status = 1 WHERE news_id = p_news_id;
    INSERT INTO review_log (news_id, review_step, result, reviewer_id, opinion, status_before, status_after)
    VALUES (p_news_id, 'SUBMIT', NULL, p_editor_id, '提交审核', 0, 1);
    COMMIT;
END$$

CREATE PROCEDURE sp_news_review(
    IN p_news_id     BIGINT UNSIGNED,
    IN p_reviewer_id INT UNSIGNED,
    IN p_step        VARCHAR(10),
    IN p_result      VARCHAR(10),
    IN p_opinion     VARCHAR(500))
BEGIN
    DECLARE v_status      TINYINT;
    DECLARE v_category    INT UNSIGNED;
    DECLARE v_plan_time   DATETIME;
    DECLARE v_position    VARCHAR(10);
    DECLARE v_last_submit BIGINT UNSIGNED;
    DECLARE v_first_pass  INT DEFAULT 0;
    DECLARE v_final_pass  INT DEFAULT 0;
    DECLARE v_after       TINYINT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_step NOT IN ('FIRST', 'FINAL') OR p_result NOT IN ('PASS', 'REJECT') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '审核环节或审核结论参数错误';
    END IF;
    IF p_result = 'REJECT' AND (p_opinion IS NULL OR TRIM(p_opinion) = '') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '驳回时必须填写审核意见';
    END IF;

    START TRANSACTION;
    SELECT status, category_id, plan_publish_time
      INTO v_status, v_category, v_plan_time
    FROM news WHERE news_id = p_news_id AND is_deleted = 0
    FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不存在';
    END IF;
    IF v_status <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不是待审状态';
    END IF;

    SELECT position INTO v_position FROM editor WHERE editor_id = p_reviewer_id AND status = 1;

    SELECT MAX(log_id) INTO v_last_submit
    FROM review_log WHERE news_id = p_news_id AND review_step = 'SUBMIT';
    SELECT COUNT(*) INTO v_first_pass FROM review_log
    WHERE news_id = p_news_id AND review_step = 'FIRST' AND result = 'PASS' AND log_id > v_last_submit;
    SELECT COUNT(*) INTO v_final_pass FROM review_log
    WHERE news_id = p_news_id AND review_step = 'FINAL' AND result = 'PASS' AND log_id > v_last_submit;

    IF p_step = 'FIRST' THEN
        IF v_first_pass > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '本轮已通过初审，请勿重复初审';
        END IF;
        IF NOT EXISTS (SELECT 1
                       FROM news_category c
                       LEFT JOIN news_category p ON p.category_id = c.parent_id
                       WHERE c.category_id = v_category
                         AND (c.chief_editor_id = p_reviewer_id OR p.chief_editor_id = p_reviewer_id)) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '初审必须由本栏目主编执行';
        END IF;
    ELSE
        IF v_first_pass = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '尚未通过初审，不能进行终审';
        END IF;
        IF v_final_pass > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '本轮已通过终审，请勿重复终审';
        END IF;
        IF v_position IS NULL OR v_position <> '总编辑' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '终审必须由总编辑执行';
        END IF;
    END IF;

    IF p_result = 'REJECT' THEN
        SET v_after = 0;
    ELSEIF p_step = 'FINAL' AND (v_plan_time IS NULL OR v_plan_time <= NOW()) THEN
        SET v_after = 2;
    ELSE
        SET v_after = 1;
    END IF;

    INSERT INTO review_log (news_id, review_step, result, reviewer_id, opinion, status_before, status_after)
    VALUES (p_news_id, p_step, p_result, p_reviewer_id, p_opinion, 1, v_after);

    IF v_after <> 1 THEN
        UPDATE news SET status = v_after WHERE news_id = p_news_id;
    END IF;
    COMMIT;

    SELECT p_news_id AS news_id, fn_news_status_name(v_after) AS current_status;
END$$

CREATE PROCEDURE sp_news_publish(IN p_news_id BIGINT UNSIGNED)
BEGIN
    DECLARE v_status TINYINT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT status INTO v_status FROM news
    WHERE news_id = p_news_id AND is_deleted = 0
    FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '稿件不存在';
    END IF;
    IF v_status <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只有待审状态的稿件才能发布';
    END IF;
    IF fn_can_publish(p_news_id) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '审核记录不完整，缺少初审或终审通过，禁止发布';
    END IF;

    UPDATE news SET status = 2, publish_time = NOW() WHERE news_id = p_news_id;
    COMMIT;
END$$

CREATE PROCEDURE sp_news_offline(
    IN p_news_id     BIGINT UNSIGNED,
    IN p_operator_id INT UNSIGNED,
    IN p_reason      VARCHAR(200))
BEGIN
    DECLARE v_status   TINYINT;
    DECLARE v_position VARCHAR(10);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_reason IS NULL OR TRIM(p_reason) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '下线必须填写原因';
    END IF;
    SELECT position INTO v_position FROM editor WHERE editor_id = p_operator_id AND status = 1;
    IF v_position IS NULL OR v_position NOT IN ('栏目主编', '总编辑') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只有栏目主编或总编辑可以下线稿件';
    END IF;

    START TRANSACTION;
    SELECT status INTO v_status FROM news
    WHERE news_id = p_news_id AND is_deleted = 0
    FOR UPDATE;
    IF v_status IS NULL OR v_status <> 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '只有已发布的稿件可以下线';
    END IF;

    UPDATE news SET status = 3, offline_time = NOW(), offline_reason = p_reason
    WHERE news_id = p_news_id;
    INSERT INTO review_log (news_id, review_step, result, reviewer_id, opinion, status_before, status_after)
    VALUES (p_news_id, 'OFFLINE', NULL, p_operator_id, p_reason, 2, 3);
    COMMIT;
END$$

CREATE PROCEDURE sp_comment_audit(
    IN p_comment_id BIGINT UNSIGNED,
    IN p_user_id    INT UNSIGNED,
    IN p_status     TINYINT,
    IN p_remark     VARCHAR(200))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys_user u JOIN sys_role r ON r.role_id = u.role_id
                   WHERE u.user_id = p_user_id AND u.status = 1
                     AND r.role_code IN ('COMMENT_ADMIN', 'EDITOR_IN_CHIEF')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '当前用户没有评论审核权限';
    END IF;
    IF p_status NOT IN (1, 2, 3) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '审核结果只能是1通过 2驳回 3屏蔽';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM comment WHERE comment_id = p_comment_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '评论不存在';
    END IF;

    UPDATE comment
    SET status = p_status, audit_user_id = p_user_id, audit_time = NOW(), audit_remark = p_remark
    WHERE comment_id = p_comment_id;
END$$

CREATE PROCEDURE sp_comment_batch_audit(
    IN  p_ids      VARCHAR(2000),
    IN  p_user_id  INT UNSIGNED,
    IN  p_status   TINYINT,
    IN  p_remark   VARCHAR(200),
    OUT p_affected INT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys_user u JOIN sys_role r ON r.role_id = u.role_id
                   WHERE u.user_id = p_user_id AND u.status = 1
                     AND r.role_code IN ('COMMENT_ADMIN', 'EDITOR_IN_CHIEF')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '当前用户没有评论审核权限';
    END IF;
    IF p_status NOT IN (1, 2) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '批量审核只能通过或驳回';
    END IF;

    UPDATE comment
    SET status = p_status, audit_user_id = p_user_id, audit_time = NOW(), audit_remark = p_remark
    WHERE status = 0 AND FIND_IN_SET(comment_id, REPLACE(p_ids, ' ', '')) > 0;
    SET p_affected = ROW_COUNT();
END$$

CREATE PROCEDURE sp_monthly_report(IN p_month CHAR(7))
BEGIN
    DECLARE v_begin DATETIME;
    DECLARE v_end   DATETIME;
    SET v_begin = STR_TO_DATE(CONCAT(p_month, '-01'), '%Y-%m-%d');
    IF v_begin IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '月份格式应为YYYY-MM';
    END IF;
    SET v_end = v_begin + INTERVAL 1 MONTH;

    SELECT e.editor_name AS 编辑, COUNT(*) AS 当月发布篇数, SUM(n.view_count) AS 累计阅读量
    FROM news n JOIN editor e ON e.editor_id = n.author_id
    WHERE n.publish_time >= v_begin AND n.publish_time < v_end AND n.is_deleted = 0
    GROUP BY e.editor_id, e.editor_name
    ORDER BY 当月发布篇数 DESC, 累计阅读量 DESC;

    SELECT IFNULL(p.category_name, c.category_name) AS 一级栏目,
           COUNT(*) AS 当月浏览量,
           COUNT(DISTINCT v.reader_key) AS 当月访客数
    FROM view_log v
    JOIN news n               ON n.news_id = v.news_id
    JOIN news_category c      ON c.category_id = n.category_id
    LEFT JOIN news_category p ON p.category_id = c.parent_id
    WHERE v.view_time >= v_begin AND v.view_time < v_end
    GROUP BY IFNULL(p.category_name, c.category_name)
    ORDER BY 当月浏览量 DESC;
END$$

CREATE EVENT ev_timed_publish
ON SCHEDULE EVERY 1 MINUTE
COMMENT '定时发布稿件'
DO
BEGIN
    UPDATE news
    SET status = 2
    WHERE status = 1 AND is_deleted = 0
      AND plan_publish_time IS NOT NULL AND plan_publish_time <= NOW()
      AND fn_can_publish(news_id) = 1;
END$$

DELIMITER ;

SELECT routine_name, routine_type, sql_data_access, is_deterministic
FROM information_schema.routines
WHERE routine_schema = 'news_db'
ORDER BY routine_type, routine_name;

SELECT event_name, interval_value, interval_field, status
FROM information_schema.events
WHERE event_schema = 'news_db';

USE news_db;

DROP PROCEDURE IF EXISTS sp_news_save_draft;

DELIMITER $$

CREATE PROCEDURE sp_news_save_draft(
    IN  p_news_id   BIGINT UNSIGNED,
    IN  p_editor_id INT UNSIGNED,
    IN  p_title     VARCHAR(200),
    IN  p_content   TEXT,
    IN  p_version   INT UNSIGNED,
    OUT p_result    VARCHAR(100))
BEGIN
    UPDATE news
    SET title   = p_title,
        content = p_content,
        version = version + 1
    WHERE news_id   = p_news_id
      AND author_id = p_editor_id
      AND status    = 0
      AND is_deleted = 0
      AND version   = p_version;

    IF ROW_COUNT() = 1 THEN
        SET p_result = CONCAT('保存成功，当前版本号 ', p_version + 1);
    ELSE
        SET p_result = '保存失败：稿件已被他人修改或已提交审核，请刷新后重试';
    END IF;
END$$

DELIMITER ;

SELECT @@transaction_isolation AS 隔离级别,
       @@innodb_lock_wait_timeout AS 锁等待超时秒数,
       @@autocommit AS 自动提交;

USE news_db;

DROP ROLE IF EXISTS 'r_app', 'r_reporter', 'r_chief', 'r_comment',
                    'r_zongbian', 'r_admin', 'r_ai_read', 'r_backup';

CREATE ROLE 'r_app', 'r_reporter', 'r_chief', 'r_comment',
            'r_zongbian', 'r_admin', 'r_ai_read', 'r_backup';

GRANT SELECT, INSERT, UPDATE ON news_db.* TO 'r_app';
GRANT DELETE ON news_db.news_tag   TO 'r_app';
GRANT DELETE ON news_db.attachment TO 'r_app';
GRANT DELETE ON news_db.recommend  TO 'r_app';
GRANT EXECUTE ON news_db.* TO 'r_app';

GRANT SELECT ON news_db.news_category TO 'r_reporter';
GRANT SELECT ON news_db.tag           TO 'r_reporter';
GRANT SELECT, INSERT ON news_db.news  TO 'r_reporter';
GRANT SELECT, INSERT, DELETE ON news_db.attachment TO 'r_reporter';
GRANT SELECT, INSERT, DELETE ON news_db.news_tag   TO 'r_reporter';
GRANT SELECT ON news_db.review_log         TO 'r_reporter';
GRANT SELECT ON news_db.v_news_published   TO 'r_reporter';
GRANT SELECT ON news_db.v_editor_work_stat TO 'r_reporter';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_save_draft TO 'r_reporter';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_submit     TO 'r_reporter';

GRANT SELECT ON news_db.news        TO 'r_chief';
GRANT SELECT ON news_db.review_log  TO 'r_chief';
GRANT SELECT ON news_db.attachment  TO 'r_chief';
GRANT SELECT ON news_db.news_tag    TO 'r_chief';
GRANT SELECT, INSERT, UPDATE ON news_db.tag       TO 'r_chief';
GRANT SELECT, INSERT, UPDATE ON news_db.recommend TO 'r_chief';
GRANT SELECT, INSERT ON news_db.news_category     TO 'r_chief';
GRANT UPDATE (category_name, sort_no, status) ON news_db.news_category TO 'r_chief';
GRANT SELECT (editor_id, editor_name, pen_name, position, status) ON news_db.editor TO 'r_chief';
GRANT SELECT ON news_db.v_news_review_todo   TO 'r_chief';
GRANT SELECT ON news_db.v_news_published     TO 'r_chief';
GRANT SELECT ON news_db.v_category_read_rank TO 'r_chief';
GRANT SELECT ON news_db.v_hot_news_7d        TO 'r_chief';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_review  TO 'r_chief';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_publish TO 'r_chief';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_offline TO 'r_chief';

GRANT SELECT (comment_id, news_id, parent_id, reader_nick, content, status,
              audit_user_id, audit_time, audit_remark, like_count, created_at)
      ON news_db.comment TO 'r_comment';
GRANT UPDATE (status, audit_user_id, audit_time, audit_remark) ON news_db.comment TO 'r_comment';
GRANT SELECT (news_id, title, status) ON news_db.news TO 'r_comment';
GRANT SELECT ON news_db.v_comment_pending TO 'r_comment';
GRANT EXECUTE ON PROCEDURE news_db.sp_comment_audit       TO 'r_comment';
GRANT EXECUTE ON PROCEDURE news_db.sp_comment_batch_audit TO 'r_comment';

GRANT SELECT ON news_db.news          TO 'r_zongbian';
GRANT SELECT ON news_db.news_category TO 'r_zongbian';
GRANT SELECT ON news_db.review_log    TO 'r_zongbian';
GRANT SELECT ON news_db.recommend     TO 'r_zongbian';
GRANT SELECT ON news_db.v_news_published     TO 'r_zongbian';
GRANT SELECT ON news_db.v_news_review_todo   TO 'r_zongbian';
GRANT SELECT ON news_db.v_editor_work_stat   TO 'r_zongbian';
GRANT SELECT ON news_db.v_category_read_rank TO 'r_zongbian';
GRANT SELECT ON news_db.v_hot_news_7d        TO 'r_zongbian';
GRANT SELECT ON news_db.ai_request_log TO 'r_zongbian';
GRANT SELECT ON news_db.ai_suggestion  TO 'r_zongbian';
GRANT UPDATE (review_status, reviewer_id, review_time) ON news_db.ai_suggestion TO 'r_zongbian';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_review    TO 'r_zongbian';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_publish   TO 'r_zongbian';
GRANT EXECUTE ON PROCEDURE news_db.sp_news_offline   TO 'r_zongbian';
GRANT EXECUTE ON PROCEDURE news_db.sp_monthly_report TO 'r_zongbian';

GRANT SELECT, INSERT, UPDATE ON news_db.sys_user TO 'r_admin';
GRANT SELECT, INSERT, UPDATE ON news_db.sys_role TO 'r_admin';
GRANT SELECT, INSERT, UPDATE ON news_db.editor   TO 'r_admin';
GRANT SELECT ON news_db.v_sys_user_safe TO 'r_admin';

GRANT SELECT ON news_db.v_ai_news_brief TO 'r_ai_read';
GRANT SELECT ON news_db.v_ai_view_daily TO 'r_ai_read';

GRANT SELECT, SHOW VIEW, TRIGGER, LOCK TABLES, EVENT ON news_db.* TO 'r_backup';
GRANT PROCESS, SHOW_ROUTINE ON *.* TO 'r_backup';

GRANT 'r_app'      TO 'news_app'@'localhost';
GRANT 'r_reporter' TO 'news_reporter'@'localhost';
GRANT 'r_chief'    TO 'news_chief'@'localhost';
GRANT 'r_comment'  TO 'news_comment'@'localhost';
GRANT 'r_zongbian' TO 'news_zongbian'@'localhost';
GRANT 'r_admin'    TO 'news_admin'@'localhost';
GRANT 'r_ai_read'  TO 'news_ai'@'localhost';
GRANT 'r_backup'   TO 'news_backup'@'localhost';

SET DEFAULT ROLE ALL TO
    'news_app'@'localhost', 'news_reporter'@'localhost', 'news_chief'@'localhost',
    'news_comment'@'localhost', 'news_zongbian'@'localhost', 'news_admin'@'localhost',
    'news_ai'@'localhost', 'news_backup'@'localhost';

FLUSH PRIVILEGES;

SELECT to_user AS 账号, from_user AS 角色, default_role_yes AS 是否默认角色
FROM (SELECT r.to_user, r.from_user,
             IF(d.default_role_user IS NULL, 'N', 'Y') AS default_role_yes
      FROM mysql.role_edges r
      LEFT JOIN mysql.default_roles d
             ON d.user = r.to_user AND d.default_role_user = r.from_user) t
ORDER BY to_user;
