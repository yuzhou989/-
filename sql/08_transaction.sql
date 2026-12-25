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
