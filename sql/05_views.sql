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
