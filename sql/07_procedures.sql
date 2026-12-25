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
