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
