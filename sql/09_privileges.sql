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
