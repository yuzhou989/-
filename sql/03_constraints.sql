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
