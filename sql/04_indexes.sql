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
