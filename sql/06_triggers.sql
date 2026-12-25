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
