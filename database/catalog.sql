SELECT JSON_ARRAY(table_name,engine,table_collation,row_format) FROM information_schema.tables
WHERE table_schema=DATABASE() AND table_type='BASE TABLE' ORDER BY table_name
INTO OUTFILE '__OUTPUT__/tables.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(table_name,ordinal_position,column_name,column_type,is_nullable,column_default,extra,generation_expression,collation_name,srs_id) FROM information_schema.columns
WHERE table_schema=DATABASE() AND 1 ORDER BY table_name,ordinal_position
INTO OUTFILE '__OUTPUT__/columns.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(table_name,index_name,non_unique,index_type,seq_in_index,column_name,collation,sub_part,is_visible,expression) FROM information_schema.statistics
WHERE table_schema=DATABASE() AND 1 ORDER BY table_name,index_name,seq_in_index
INTO OUTFILE '__OUTPUT__/indexes.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(table_name,constraint_name,ordinal_position,column_name,referenced_table_name,referenced_column_name) FROM information_schema.key_column_usage
WHERE table_schema=DATABASE() AND referenced_table_name IS NOT NULL ORDER BY table_name,constraint_name,ordinal_position
INTO OUTFILE '__OUTPUT__/foreign_keys.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(table_name,constraint_name,update_rule,delete_rule) FROM information_schema.referential_constraints
WHERE constraint_schema=DATABASE() AND 1 ORDER BY table_name,constraint_name
INTO OUTFILE '__OUTPUT__/rules.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(tc.table_name,tc.constraint_name,cc.check_clause,tc.enforced) FROM information_schema.table_constraints tc JOIN information_schema.check_constraints cc ON tc.constraint_schema=cc.constraint_schema AND tc.constraint_name=cc.constraint_name
WHERE tc.table_schema=DATABASE() AND tc.constraint_type='CHECK' ORDER BY tc.table_name,tc.constraint_name
INTO OUTFILE '__OUTPUT__/checks.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(table_name,view_definition,security_type,check_option) FROM information_schema.views
WHERE table_schema=DATABASE() AND 1 ORDER BY table_name
INTO OUTFILE '__OUTPUT__/views.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
SELECT JSON_ARRAY(event_object_table,trigger_name,action_timing,event_manipulation,action_order,action_statement,sql_mode) FROM information_schema.triggers
WHERE trigger_schema=DATABASE() AND 1 ORDER BY event_object_table,trigger_name
INTO OUTFILE '__OUTPUT__/triggers.jsonl' CHARACTER SET utf8mb4 FIELDS TERMINATED BY '' ESCAPED BY '' LINES TERMINATED BY '\n';
