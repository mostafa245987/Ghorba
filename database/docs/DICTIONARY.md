# Ghorba • physical MySQL 8.4.13 dictionary
Generated from the V017 INFORMATION_SCHEMA export; updated from V018 migration DDL (precise review reporting). V019 seeds governorate data and does not change table structure. V020 adds community bookmarks. The original catalog evidence remains historical. Each table is InnoDB, Dynamic row format, utf8mb4_unicode_ci unless a field overrides it. FK rules below come from the live catalog. A dash under default means no non-null default in the catalog. Field order follows ordinal position. Full SQL bodies are in the migrations and evidence JSONL files.
## Identity / governorates
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| governorate_id | bigint unsigned | NO | — | auto_increment |
| name_ar | varchar(100) | NO | — | utf8mb4_unicode_ci |
| center | point | NO | — | SRID 4326 |
| is_active | tinyint(1) | NO | 1 |  |

- UNIQUE BTREE name_ar (name_ar)
- UNIQUE BTREE PRIMARY (governorate_id)
- CHECK governorates_chk_1 (YES) ((char_length(trim(`name_ar`)) > 0) and (`is_active` in (0,1)))

## Identity / neighborhoods
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| neighborhood_id | bigint unsigned | NO | — | auto_increment |
| governorate_id | bigint unsigned | NO | — |  |
| name_ar | varchar(120) | NO | — | utf8mb4_unicode_ci |
| center | point | NO | — | SRID 4326 |
| is_active | tinyint(1) | NO | 1 |  |

- UNIQUE BTREE governorate_id (governorate_id, neighborhood_id)
- UNIQUE BTREE governorate_id_2 (governorate_id, name_ar)
- UNIQUE BTREE PRIMARY (neighborhood_id)
- FK neighborhoods_ibfk_1 (governorate_id) → governorates (governorate_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK neighborhoods_chk_1 (YES) ((char_length(trim(`name_ar`)) > 0) and (`is_active` in (0,1)))

## Identity / users
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — | auto_increment |
| full_name | varchar(160) | NO | — | utf8mb4_unicode_ci |
| phone_number | varchar(13) | NO | — | ascii_bin |
| email | varchar(254) | YES | — | utf8mb4_unicode_ci |
| password_hash | varbinary(255) | YES | — |  |
| role | enum('user','provider','admin') | NO | user | utf8mb4_unicode_ci |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | YES | — |  |
| avatar_url | varchar(1024) | YES | — | utf8mb4_unicode_ci |
| is_phone_verified | tinyint(1) | NO | 0 |  |
| status | enum('pending','active','suspended','disabled') | NO | pending | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- UNIQUE BTREE email (email)
- BTREE governorate_id (governorate_id, neighborhood_id)
- UNIQUE BTREE phone_number (phone_number)
- UNIQUE BTREE PRIMARY (user_id)
- UNIQUE BTREE uq_user_role (user_id, role)
- FK users_ibfk_1 (governorate_id) → governorates (governorate_id) UPDATE NO ACTION, DELETE NO ACTION
- FK users_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK users_chk_1 (YES) (char_length(trim(`full_name`)) > 0)
- CHECK users_chk_2 (YES) (regexp_like(`phone_number`,_ascii\'^[+]201[0125][0-9]{8}$\') and (char_length(`phone_number`) = 13))
- CHECK users_chk_3 (YES) ((`is_phone_verified` in (0,1)) and ((`status` <> _utf8mb4\'active\') or (`is_phone_verified` = 1)))
- CHECK users_chk_4 (YES) ((`password_hash` is null) or (length(`password_hash`) >= 32))

## Identity / user_addresses
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| address_id | bigint unsigned | NO | — | auto_increment |
| user_id | bigint unsigned | NO | — |  |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| label | varchar(100) | NO | — | utf8mb4_unicode_ci |
| street_details | varchar(300) | NO | — | utf8mb4_unicode_ci |
| building | varchar(30) | YES | — | utf8mb4_unicode_ci |
| floor_no | varchar(30) | YES | — | utf8mb4_unicode_ci |
| apartment | varchar(30) | YES | — | utf8mb4_unicode_ci |
| landmark_notes | varchar(255) | YES | — | utf8mb4_unicode_ci |
| location | point | YES | — | SRID 4326 |
| is_default | tinyint(1) | NO | 0 |  |
| default_owner | bigint unsigned | YES | — | STORED GENERATED if((`is_default` = 1),`user_id`,NULL) |

- UNIQUE BTREE default_owner (default_owner)
- BTREE governorate_id (governorate_id, neighborhood_id)
- UNIQUE BTREE PRIMARY (address_id)
- UNIQUE BTREE user_id (user_id, address_id)
- FK user_addresses_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK user_addresses_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK user_addresses_chk_1 (YES) ((`is_default` in (0,1)) and (char_length(trim(`street_details`)) > 0) and (char_length(trim(`label`)) > 0))

## Identity / otp_verifications
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| challenge_id | binary(16) | NO | — |  |
| user_id | bigint unsigned | YES | — |  |
| phone_number | varchar(13) | NO | — | ascii_bin |
| purpose | enum('register','login','phone_change') | NO | — | utf8mb4_unicode_ci |
| code_hash | varbinary(32) | NO | — |  |
| key_version | smallint unsigned | NO | — |  |
| attempts | tinyint unsigned | NO | 0 |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| expires_at | datetime(6) | NO | — |  |
| verified_at | datetime(6) | YES | — |  |
| invalidated_at | datetime(6) | YES | — |  |
| open_guard | tinyint | YES | — | STORED GENERATED if(((`verified_at` is null) and (`invalidated_at` is null)),1,NULL) |

- BTREE expires_at (expires_at)
- UNIQUE BTREE phone_number (phone_number, purpose, open_guard)
- BTREE phone_number_2 (phone_number, created_at)
- UNIQUE BTREE PRIMARY (challenge_id)
- BTREE user_id (user_id)
- FK otp_verifications_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK otp_verifications_chk_1 (YES) (regexp_like(`phone_number`,_utf8mb4\'^[+]201[0125][0-9]{8}$\') and (char_length(`phone_number`) = 13))
- CHECK otp_verifications_chk_2 (YES) (((`purpose` = _utf8mb4\'register\') and (`user_id` is null)) or ((`purpose` <> _utf8mb4\'register\') and (`user_id` is not null)))
- CHECK otp_verifications_chk_3 (YES) ((`attempts` <= 5) and (`key_version` > 0) and (length(`code_hash`) = 32))
- CHECK otp_verifications_chk_4 (YES) ((`expires_at` > `created_at`) and (`expires_at` <= (`created_at` + interval 5 minute)))
- CHECK otp_verifications_chk_5 (YES) ((`verified_at` is null) or ((`invalidated_at` is null) and (`verified_at` >= `created_at`) and (`verified_at` < `expires_at`) and (`attempts` < 5)))
- CHECK otp_verifications_chk_6 (YES) ((`invalidated_at` is null) or (`invalidated_at` >= `created_at`))

## Identity / auth_sessions
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| session_id | binary(16) | NO | — |  |
| user_id | bigint unsigned | NO | — |  |
| access_token_hash | varbinary(32) | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| access_expires_at | datetime(6) | NO | — |  |
| expires_at | datetime(6) | NO | — |  |
| revoked_at | datetime(6) | YES | — |  |

- UNIQUE BTREE access_token_hash (access_token_hash)
- UNIQUE BTREE PRIMARY (session_id)
- BTREE user_id (user_id, revoked_at, expires_at)
- FK auth_sessions_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK auth_sessions_chk_1 (YES) (length(`access_token_hash`) = 32)
- CHECK auth_sessions_chk_2 (YES) ((`created_at` < `access_expires_at`) and (`access_expires_at` <= `expires_at`) and (`expires_at` <= (`created_at` + interval 30 day)))
- CHECK auth_sessions_chk_3 (YES) ((`revoked_at` is null) or (`revoked_at` >= `created_at`))

## Identity / session_refresh_tokens
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| token_id | bigint unsigned | NO | — | auto_increment |
| session_id | binary(16) | NO | — |  |
| token_hash | varbinary(32) | NO | — |  |
| issued_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| expires_at | datetime(6) | NO | — |  |
| consumed_at | datetime(6) | YES | — |  |
| open_guard | tinyint | YES | — | STORED GENERATED if((`consumed_at` is null),1,NULL) |

- BTREE expires_at (expires_at)
- UNIQUE BTREE PRIMARY (token_id)
- UNIQUE BTREE session_id (session_id, open_guard)
- UNIQUE BTREE token_hash (token_hash)
- FK session_refresh_tokens_ibfk_1 (session_id) → auth_sessions (session_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK session_refresh_tokens_chk_1 (YES) ((length(`token_hash`) = 32) and (`issued_at` < `expires_at`))
- CHECK session_refresh_tokens_chk_2 (YES) ((`consumed_at` is null) or ((`consumed_at` >= `issued_at`) and (`consumed_at` < `expires_at`)))

## Operations / schema_migrations
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| version_no | smallint unsigned | NO | — |  |
| body_sha256 | binary(32) | NO | — |  |
| started_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| applied_at | datetime(6) | YES | — |  |

- UNIQUE BTREE PRIMARY (version_no)
- CHECK schema_migrations_chk_1 (YES) (`version_no` > 0)

## Operations / outbox_events
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| event_id | bigint unsigned | NO | — | auto_increment |
| event_key | varbinary(128) | NO | — |  |
| event_type | varchar(100) | NO | — | ascii_general_ci |
| aggregate_type | varchar(80) | NO | — | ascii_general_ci |
| aggregate_id | varbinary(64) | NO | — |  |
| payload | json | NO | — |  |
| status | enum('pending','processing','delivered','dead') | NO | pending | utf8mb4_unicode_ci |
| attempt_count | int unsigned | NO | 0 |  |
| available_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| lease_expires_at | datetime(6) | YES | — |  |
| processed_at | datetime(6) | YES | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE event_key (event_key)
- UNIQUE BTREE PRIMARY (event_id)
- BTREE status (status, available_at, event_id)
- BTREE status_2 (status, lease_expires_at)
- CHECK outbox_events_chk_1 (YES) ((length(`event_key`) > 0) and (length(`aggregate_id`) > 0) and (json_type(`payload`) = _utf8mb4\'OBJECT\'))
- CHECK outbox_events_chk_2 (YES) ((`status` = _utf8mb4\'processing\') = (`lease_expires_at` is not null))
- CHECK outbox_events_chk_3 (YES) ((`status` = _utf8mb4\'delivered\') = (`processed_at` is not null))
- CHECK outbox_events_chk_4 (YES) ((`processed_at` is null) or (`processed_at` >= `created_at`))

## Operations / outbox_delivery_attempts
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| attempt_id | bigint unsigned | NO | — | auto_increment |
| event_id | bigint unsigned | NO | — |  |
| attempt_number | int unsigned | NO | — |  |
| result | enum('success','retry','permanent_failure') | NO | — | utf8mb4_unicode_ci |
| error_code | varchar(64) | YES | — | ascii_general_ci |
| attempted_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE event_id (event_id, attempt_number)
- UNIQUE BTREE PRIMARY (attempt_id)
- FK outbox_delivery_attempts_ibfk_1 (event_id) → outbox_events (event_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK outbox_delivery_attempts_chk_1 (YES) ((`attempt_number` > 0) and ((`result` <> _utf8mb4\'success\') or (`error_code` is null)))
- BEFORE DELETE #1 gh_fixed_outbox_delivery_attempts_DELETE
- BEFORE UPDATE #1 gh_fixed_outbox_delivery_attempts_UPDATE

## Operations / idempotency_requests
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| request_id | bigint unsigned | NO | — | auto_increment |
| actor_user_id | bigint unsigned | NO | — |  |
| operation | varchar(80) | NO | — | ascii_bin |
| idempotency_key | varbinary(128) | NO | — |  |
| request_hash | varbinary(32) | NO | — |  |
| outcome | enum('pending','succeeded','failed') | NO | pending | utf8mb4_unicode_ci |
| response_status | smallint unsigned | YES | — |  |
| response_reference | varchar(160) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE actor_user_id (actor_user_id, operation, idempotency_key)
- BTREE outcome (outcome, created_at)
- UNIQUE BTREE PRIMARY (request_id)
- FK idempotency_requests_ibfk_1 (actor_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK idempotency_requests_chk_1 (YES) ((length(`request_hash`) = 32) and (length(`idempotency_key`) > 0) and (char_length(trim(`operation`)) > 0))
- CHECK idempotency_requests_chk_2 (YES) (((`outcome` = _utf8mb4\'pending\') and (`response_status` is null) and (`response_reference` is null)) or ((`response_status` is not null) and (((`outcome` = _utf8mb4\'succeeded\') and (`response_status` between 200 and 299)) or ((`outcome` = _utf8mb4\'failed\') and (`response_status` between 400 and 599)))))

## Starter guide / emergency_contacts
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| contact_id | bigint unsigned | NO | — | auto_increment |
| governorate_id | bigint unsigned | NO | — |  |
| title_ar | varchar(140) | NO | — | utf8mb4_unicode_ci |
| phone_number | varchar(20) | NO | — | ascii_general_ci |
| category | varchar(60) | NO | — | utf8mb4_unicode_ci |
| sort_order | smallint unsigned | NO | 0 |  |

- BTREE governorate_id (governorate_id, sort_order)
- UNIQUE BTREE PRIMARY (contact_id)
- FK emergency_contacts_ibfk_1 (governorate_id) → governorates (governorate_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK emergency_contacts_chk_1 (YES) ((trim(`title_ar`) <> _utf8mb4\'\') and regexp_like(`phone_number`,_utf8mb4\'^[+]?[0-9]{3,15}$\'))

## Starter guide / local_tips
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| tip_id | bigint unsigned | NO | — | auto_increment |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | YES | — |  |
| title_ar | varchar(160) | NO | — | utf8mb4_unicode_ci |
| body_ar | text | NO | — | utf8mb4_unicode_ci |
| author_label | varchar(100) | NO | — | utf8mb4_unicode_ci |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- BTREE governorate_id (governorate_id, neighborhood_id, updated_at)
- UNIQUE BTREE PRIMARY (tip_id)
- FK local_tips_ibfk_1 (governorate_id) → governorates (governorate_id) UPDATE NO ACTION, DELETE NO ACTION
- FK local_tips_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK local_tips_chk_1 (YES) ((trim(`title_ar`) <> _utf8mb4\'\') and (trim(`body_ar`) <> _utf8mb4\'\'))

## Starter guide / starter_checklist_items
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| checklist_item_id | bigint unsigned | NO | — | auto_increment |
| governorate_id | bigint unsigned | NO | — |  |
| title_ar | varchar(160) | NO | — | utf8mb4_unicode_ci |
| description_ar | text | NO | — | utf8mb4_unicode_ci |
| priority | enum('required','optional') | NO | — | utf8mb4_unicode_ci |
| linked_route | varchar(128) | YES | — | utf8mb4_unicode_ci |
| sort_order | smallint unsigned | NO | 0 |  |

- UNIQUE BTREE governorate_id (governorate_id, checklist_item_id)
- BTREE governorate_id_2 (governorate_id, sort_order)
- UNIQUE BTREE PRIMARY (checklist_item_id)
- FK starter_checklist_items_ibfk_1 (governorate_id) → governorates (governorate_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK starter_checklist_items_chk_1 (YES) ((trim(`title_ar`) <> _utf8mb4\'\') and (trim(`description_ar`) <> _utf8mb4\'\'))

## Starter guide / user_checklist_progress
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| checklist_item_id | bigint unsigned | NO | — |  |
| governorate_id | bigint unsigned | NO | — |  |
| is_completed | tinyint(1) | NO | 0 |  |
| completed_at | datetime(6) | YES | — |  |

- BTREE governorate_id (governorate_id, checklist_item_id)
- UNIQUE BTREE PRIMARY (user_id, checklist_item_id)
- FK user_checklist_progress_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK user_checklist_progress_ibfk_2 (governorate_id, checklist_item_id) → starter_checklist_items (governorate_id, checklist_item_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK user_checklist_progress_chk_1 (YES) ((`is_completed` in (0,1)) and (`is_completed` = (`completed_at` is not null)))

## Providers / service_categories
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| category_id | bigint unsigned | NO | — | auto_increment |
| slug | varchar(80) | NO | — | ascii_bin |
| name_ar | varchar(100) | NO | — | utf8mb4_unicode_ci |
| icon_key | varchar(80) | NO | — | utf8mb4_unicode_ci |
| category_kind | enum('provider_service','local_place') | NO | — | utf8mb4_unicode_ci |
| sort_order | smallint unsigned | NO | 0 |  |

- UNIQUE BTREE category_id (category_id, category_kind)
- BTREE category_kind (category_kind, sort_order)
- UNIQUE BTREE PRIMARY (category_id)
- UNIQUE BTREE slug (slug)
- CHECK service_categories_chk_1 (YES) ((trim(`name_ar`) <> _utf8mb4\'\') and regexp_like(`slug`,_utf8mb4\'^[a-z0-9]+(-[a-z0-9]+)*$\'))

## Providers / service_providers
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| provider_id | bigint unsigned | NO | — | auto_increment |
| user_id | bigint unsigned | NO | — |  |
| owner_role | enum('user','provider','admin') | NO | provider | utf8mb4_unicode_ci |
| category_id | bigint unsigned | NO | — |  |
| category_kind | enum('provider_service','local_place') | NO | provider_service | utf8mb4_unicode_ci |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| location | point | NO | — | SRID 4326 |
| bio_ar | text | NO | — | utf8mb4_unicode_ci |
| inspection_fee | decimal(10,2) | NO | — |  |
| emergency_available | tinyint(1) | NO | 0 |  |
| verification_status | enum('pending','approved','rejected','suspended') | NO | pending | utf8mb4_unicode_ci |
| verified_by_admin_id | bigint unsigned | YES | — |  |
| verifier_role | enum('user','provider','admin') | NO | admin | utf8mb4_unicode_ci |
| verified_at | datetime(6) | YES | — |  |
| criminal_record_verified | tinyint(1) | NO | 0 |  |
| availability_status | enum('available','busy','offline') | NO | offline | utf8mb4_unicode_ci |
| avg_eta_minutes | smallint unsigned | YES | — |  |
| cover_image_url | varchar(1024) | YES | — | utf8mb4_unicode_ci |
| rating_sum | bigint unsigned | NO | 0 |  |
| reviews_count | int unsigned | NO | 0 |  |
| completed_jobs_count | int unsigned | NO | 0 |  |
| avg_rating | decimal(3,2) | YES | — | STORED GENERATED if((`reviews_count` = 0),0,round((`rating_sum` / `reviews_count`),2)) |
| moderation_revision | int unsigned | NO | 0 |  |
| moderator_id | bigint unsigned | YES | — |  |
| moderation_reason | varchar(500) | YES | — | utf8mb4_unicode_ci |

- BTREE approved_directory (verification_status, governorate_id, category_id, avg_rating DESC, provider_id)
- BTREE category_id (category_id, category_kind)
- BTREE moderator_id (moderator_id)
- UNIQUE BTREE PRIMARY (provider_id)
- BTREE provider_filter (governorate_id, neighborhood_id, category_id, availability_status, avg_rating DESC)
- SPATIAL provider_geo (location)
- UNIQUE BTREE uq_provider_account (provider_id, user_id)
- UNIQUE BTREE user_id (user_id)
- BTREE user_id_2 (user_id, owner_role)
- BTREE verified_by_admin_id (verified_by_admin_id, verifier_role)
- FK service_providers_ibfk_1 (category_id, category_kind) → service_categories (category_id, category_kind) UPDATE NO ACTION, DELETE NO ACTION
- FK service_providers_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- FK service_providers_ibfk_3 (user_id, owner_role) → users (user_id, role) UPDATE NO ACTION, DELETE NO ACTION
- FK service_providers_ibfk_4 (verified_by_admin_id, verifier_role) → users (user_id, role) UPDATE NO ACTION, DELETE NO ACTION
- FK service_providers_ibfk_5 (moderator_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK service_providers_chk_1 (YES) ((`owner_role` = _utf8mb4\'provider\') and (`verifier_role` = _utf8mb4\'admin\') and (`category_kind` = _utf8mb4\'provider_service\'))
- CHECK service_providers_chk_2 (YES) ((`inspection_fee` >= 0) and (`emergency_available` in (0,1)) and (`criminal_record_verified` in (0,1)))
- CHECK service_providers_chk_3 (YES) (((`verification_status` = _utf8mb4\'pending\') and (`verified_by_admin_id` is null) and (`verified_at` is null)) or ((`verification_status` <> _utf8mb4\'pending\') and (`verified_by_admin_id` is not null) and (`verified_at` is not null)))
- CHECK service_providers_chk_4 (YES) ((`verification_status` = _utf8mb4\'approved\') or (`availability_status` = _utf8mb4\'offline\'))
- CHECK service_providers_chk_5 (YES) ((`rating_sum` between `reviews_count` and (5 * `reviews_count`)) and (`reviews_count` <= `completed_jobs_count`))
- CHECK service_providers_chk_6 (YES) (((`moderation_revision` = 0) and (`moderator_id` is null) and (`moderation_reason` is null)) or ((`moderation_revision` > 0) and (`moderator_id` is not null) and (`moderation_reason` is not null) and regexp_like(`moderation_reason`,_utf8mb4\'[^[:space:]]\')))
- BEFORE UPDATE #1 gh_guard_service_providers
- BEFORE INSERT #1 gh_initial_service_providers
- AFTER UPDATE #1 gh_log_service_providers

## Providers / provider_verification_history
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| decision_id | bigint unsigned | NO | — | auto_increment |
| provider_id | bigint unsigned | NO | — |  |
| actor_admin_id | bigint unsigned | NO | — |  |
| actor_role | enum('user','provider','admin') | NO | admin | utf8mb4_unicode_ci |
| previous_status | enum('pending','approved','rejected','suspended') | NO | — | utf8mb4_unicode_ci |
| new_status | enum('pending','approved','rejected','suspended') | NO | — | utf8mb4_unicode_ci |
| reason | varchar(500) | NO | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| moderation_revision | int unsigned | YES | — |  |

- BTREE actor_admin_id (actor_admin_id, actor_role)
- UNIQUE BTREE PRIMARY (decision_id)
- BTREE provider_id (provider_id, created_at, decision_id)
- UNIQUE BTREE provider_id_2 (provider_id, moderation_revision)
- FK provider_verification_history_ibfk_1 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- FK provider_verification_history_ibfk_2 (actor_admin_id, actor_role) → users (user_id, role) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_verification_history_chk_1 (YES) ((`actor_role` = _utf8mb4\'admin\') and (`previous_status` <> `new_status`) and (trim(`reason`) <> _utf8mb4\'\'))
- BEFORE DELETE #1 gh_fixed_provider_verification_history_DELETE
- BEFORE UPDATE #1 gh_fixed_provider_verification_history_UPDATE
- BEFORE INSERT #1 gh_history_match

## Providers / provider_services
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| provider_service_id | bigint unsigned | NO | — | auto_increment |
| provider_id | bigint unsigned | NO | — |  |
| service_name_ar | varchar(160) | NO | — | utf8mb4_unicode_ci |
| indicative_price | decimal(10,2) | NO | — |  |
| price_note_ar | varchar(300) | YES | — | utf8mb4_unicode_ci |
| is_active | tinyint(1) | NO | 1 |  |

- UNIQUE BTREE PRIMARY (provider_service_id)
- UNIQUE BTREE provider_id (provider_id, provider_service_id)
- BTREE provider_id_2 (provider_id, is_active)
- FK provider_services_ibfk_1 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_services_chk_1 (YES) ((`indicative_price` >= 0) and (`is_active` in (0,1)) and (trim(`service_name_ar`) <> _utf8mb4\'\'))

## Providers / provider_portfolio_media
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| media_id | bigint unsigned | NO | — | auto_increment |
| provider_id | bigint unsigned | NO | — |  |
| image_url | varchar(1024) | NO | — | utf8mb4_unicode_ci |
| caption_ar | varchar(250) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE PRIMARY (media_id)
- BTREE provider_id (provider_id, created_at)
- FK provider_portfolio_media_ibfk_1 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_portfolio_media_chk_1 (YES) (trim(`image_url`) <> _utf8mb4\'\')

## Providers / provider_search_documents
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| provider_id | bigint unsigned | NO | — |  |
| display_name_ar | varchar(160) | NO | — | utf8mb4_unicode_ci |
| bio_ar | text | NO | — | utf8mb4_unicode_ci |
| services_ar | text | NO | — | utf8mb4_unicode_ci |
| search_ar | mediumtext | YES | — | STORED GENERATED utf8mb4_unicode_ci replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(concat(`display_name_ar`,_utf8mb4\' \',`bio_ar`,_utf8mb4\' \',`services_ar`),_utf8mb4\'Ø£\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¥\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¢\',_utf8mb4\'Ø§\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\') |
| source_version | bigint unsigned | NO | — |  |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- UNIQUE BTREE PRIMARY (provider_id)
- FULLTEXT provider_words (search_ar)
- FK provider_search_documents_ibfk_1 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_search_documents_chk_1 (YES) ((`source_version` > 0) and (trim(`display_name_ar`) <> _utf8mb4\'\'))

## Places and saves / places
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| place_id | bigint unsigned | NO | — | auto_increment |
| category_id | bigint unsigned | NO | — |  |
| category_kind | enum('provider_service','local_place') | NO | local_place | utf8mb4_unicode_ci |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| location | point | NO | — | SRID 4326 |
| name_ar | varchar(160) | NO | — | utf8mb4_unicode_ci |
| address_ar | varchar(300) | NO | — | utf8mb4_unicode_ci |
| phone_number | varchar(20) | YES | — | utf8mb4_unicode_ci |
| is_open_24h | tinyint(1) | NO | 0 |  |
| opening_hours_ar | varchar(200) | YES | — | utf8mb4_unicode_ci |
| is_verified | tinyint(1) | NO | 0 |  |
| badge_text_ar | varchar(100) | YES | — | utf8mb4_unicode_ci |
| image_url | varchar(1024) | YES | — | utf8mb4_unicode_ci |
| reviews_count | int unsigned | NO | 0 |  |
| avg_rating | decimal(3,2) | NO | 0.00 |  |
| search_ar | text | YES | — | STORED GENERATED utf8mb4_unicode_ci replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(concat(`name_ar`,_utf8mb4\' \',`address_ar`),_utf8mb4\'Ø£\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¥\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¢\',_utf8mb4\'Ø§\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\') |

- BTREE category_id (category_id, category_kind)
- BTREE place_filter (governorate_id, neighborhood_id, category_id, is_verified, avg_rating DESC)
- SPATIAL place_geo (location)
- FULLTEXT place_words (search_ar)
- UNIQUE BTREE PRIMARY (place_id)
- FK places_ibfk_1 (category_id, category_kind) → service_categories (category_id, category_kind) UPDATE NO ACTION, DELETE NO ACTION
- FK places_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK places_chk_1 (YES) ((`category_kind` = _utf8mb4\'local_place\') and (trim(`name_ar`) <> _utf8mb4\'\') and (trim(`address_ar`) <> _utf8mb4\'\'))
- CHECK places_chk_2 (YES) ((`is_verified` in (0,1)) and (`is_open_24h` in (0,1)))
- CHECK places_chk_3 (YES) (((`reviews_count` = 0) and (`avg_rating` = 0)) or ((`reviews_count` > 0) and (`avg_rating` between 1 and 5)))

## Places and saves / saved_places
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| place_id | bigint unsigned | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE place_id (place_id)
- UNIQUE BTREE PRIMARY (user_id, place_id)
- FK saved_places_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK saved_places_ibfk_2 (place_id) → places (place_id) UPDATE NO ACTION, DELETE NO ACTION

## Places and saves / saved_providers
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE PRIMARY (user_id, provider_id)
- BTREE provider_id (provider_id)
- FK saved_providers_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK saved_providers_ibfk_2 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION

## Community / community_posts
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| post_id | bigint unsigned | NO | — | auto_increment |
| user_id | bigint unsigned | NO | — |  |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| topic_tag | varchar(64) | NO | — | utf8mb4_unicode_ci |
| title_ar | varchar(180) | NO | — | utf8mb4_unicode_ci |
| body_ar | text | NO | — | utf8mb4_unicode_ci |
| search_ar | mediumtext | YES | — | STORED GENERATED utf8mb4_unicode_ci replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(concat(`topic_tag`,_utf8mb4\' \',`title_ar`,_utf8mb4\' \',`body_ar`),_utf8mb4\'Ø£\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¥\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¢\',_utf8mb4\'Ø§\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\') |
| is_pinned | tinyint(1) | NO | 0 |  |
| status | enum('active','hidden','deleted') | NO | active | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |
| moderation_revision | int unsigned | NO | 0 |  |
| moderator_id | bigint unsigned | YES | — |  |
| moderation_reason | varchar(500) | YES | — | utf8mb4_unicode_ci |

- BTREE author_posts (user_id, created_at, post_id)
- BTREE moderator_id (moderator_id)
- BTREE neighborhood_feed (governorate_id, neighborhood_id, status, is_pinned DESC, created_at DESC, post_id DESC)
- FULLTEXT post_words (search_ar)
- UNIQUE BTREE PRIMARY (post_id)
- FK community_posts_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK community_posts_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- FK community_posts_ibfk_3 (moderator_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK community_posts_chk_1 (YES) ((`is_pinned` in (0,1)) and ((`is_pinned` = 0) or (`status` = _utf8mb4\'active\')))
- CHECK community_posts_chk_2 (YES) (regexp_like(`topic_tag`,_utf8mb4\'[^[:space:]]\') and regexp_like(`title_ar`,_utf8mb4\'[^[:space:]]\') and regexp_like(`body_ar`,_utf8mb4\'[^[:space:]]\'))
- CHECK community_posts_chk_3 (YES) (((`moderation_revision` = 0) and (`moderator_id` is null) and (`moderation_reason` is null)) or ((`moderation_revision` > 0) and (`moderator_id` is not null) and (`moderation_reason` is not null) and regexp_like(`moderation_reason`,_utf8mb4\'[^[:space:]]\')))
- BEFORE UPDATE #1 gh_guard_community_posts
- BEFORE INSERT #1 gh_initial_community_posts
- AFTER UPDATE #1 gh_log_community_posts

## Community / community_answers
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| answer_id | bigint unsigned | NO | — | auto_increment |
| post_id | bigint unsigned | NO | — |  |
| user_id | bigint unsigned | NO | — |  |
| body_ar | text | NO | — | utf8mb4_unicode_ci |
| search_ar | text | YES | — | STORED GENERATED utf8mb4_unicode_ci replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(`body_ar`,_utf8mb4\'Ø£\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¥\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¢\',_utf8mb4\'Ø§\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\') |
| status | enum('active','hidden','deleted') | NO | active | utf8mb4_unicode_ci |
| is_verified_local_best | tinyint(1) | NO | 0 |  |
| best_for_post | bigint unsigned | YES | — | STORED GENERATED if((`is_verified_local_best` = 1),`post_id`,NULL) |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |
| moderation_revision | int unsigned | NO | 0 |  |
| moderator_id | bigint unsigned | YES | — |  |
| moderation_reason | varchar(500) | YES | — | utf8mb4_unicode_ci |

- FULLTEXT answer_words (search_ar)
- BTREE author_answers (user_id, created_at, answer_id)
- UNIQUE BTREE best_for_post (best_for_post)
- BTREE moderator_id (moderator_id)
- BTREE post_thread (post_id, status, created_at, answer_id)
- UNIQUE BTREE PRIMARY (answer_id)
- FK community_answers_ibfk_1 (post_id) → community_posts (post_id) UPDATE NO ACTION, DELETE NO ACTION
- FK community_answers_ibfk_2 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK community_answers_ibfk_3 (moderator_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK community_answers_chk_1 (YES) ((`is_verified_local_best` in (0,1)) and ((`is_verified_local_best` = 0) or (`status` = _utf8mb4\'active\')))
- CHECK community_answers_chk_2 (YES) regexp_like(`body_ar`,_utf8mb4\'[^[:space:]]\')
- CHECK community_answers_chk_3 (YES) (((`moderation_revision` = 0) and (`moderator_id` is null) and (`moderation_reason` is null)) or ((`moderation_revision` > 0) and (`moderator_id` is not null) and (`moderation_reason` is not null) and regexp_like(`moderation_reason`,_utf8mb4\'[^[:space:]]\')))
- BEFORE UPDATE #1 gh_guard_community_answers
- BEFORE INSERT #1 gh_initial_community_answers
- AFTER UPDATE #1 gh_log_community_answers

## Community / community_bookmarks
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | - |  |
| post_id | bigint unsigned | NO | - |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE PRIMARY (user_id, post_id)
- BTREE recent_bookmarks (user_id, created_at DESC, post_id DESC)
- BTREE post_id (post_id)
- FK community_bookmarks_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK community_bookmarks_ibfk_2 (post_id) → community_posts (post_id) UPDATE NO ACTION, DELETE NO ACTION

## Community / post_votes
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| post_id | bigint unsigned | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE PRIMARY (user_id, post_id)
- BTREE target_voters (post_id, user_id)
- FK post_votes_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK post_votes_ibfk_2 (post_id) → community_posts (post_id) UPDATE NO ACTION, DELETE NO ACTION

## Community / answer_votes
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| answer_id | bigint unsigned | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE PRIMARY (user_id, answer_id)
- BTREE target_voters (answer_id, user_id)
- FK answer_votes_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK answer_votes_ibfk_2 (answer_id) → community_answers (answer_id) UPDATE NO ACTION, DELETE NO ACTION

## Scheduling / provider_slots
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| slot_id | bigint unsigned | NO | — | auto_increment |
| provider_id | bigint unsigned | NO | — |  |
| starts_at | datetime(6) | NO | — |  |
| ends_at | datetime(6) | NO | — |  |
| capacity | smallint unsigned | NO | 1 |  |
| status | enum('open','closed') | NO | open | utf8mb4_unicode_ci |

- UNIQUE BTREE PRIMARY (slot_id)
- UNIQUE BTREE provider_id (provider_id, slot_id)
- UNIQUE BTREE provider_id_2 (provider_id, starts_at, ends_at)
- BTREE slot_calendar (provider_id, status, starts_at)
- UNIQUE BTREE slot_id (slot_id, capacity)
- FK provider_slots_ibfk_1 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_slots_chk_1 (YES) ((`starts_at` < `ends_at`) and (`capacity` > 0))
- BEFORE INSERT #1 gh_slot_insert
- BEFORE UPDATE #1 gh_slot_update

## Scheduling / slot_reservations
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| reservation_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| slot_id | bigint unsigned | NO | — |  |
| seat_no | smallint unsigned | NO | — |  |
| capacity | smallint unsigned | NO | — |  |
| status | enum('held','confirmed','released','expired','consumed') | NO | — | utf8mb4_unicode_ci |
| live_seat | smallint unsigned | YES | — | STORED GENERATED if((`status` in (_utf8mb4\'released\',_utf8mb4\'expired\')),NULL,`seat_no`) |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| expires_at | datetime(6) | NO | — |  |
| released_at | datetime(6) | YES | — |  |

- UNIQUE BTREE booking_id (booking_id)
- BTREE booking_id_2 (booking_id, provider_id, slot_id, seat_no)
- UNIQUE BTREE PRIMARY (reservation_id)
- UNIQUE BTREE slot_id (slot_id, live_seat)
- BTREE slot_id_2 (slot_id, capacity)
- BTREE status (status, expires_at)
- FK slot_reservations_ibfk_1 (booking_id, provider_id, slot_id, seat_no) → service_bookings (booking_id, provider_id, slot_id, seat_no) UPDATE NO ACTION, DELETE NO ACTION
- FK slot_reservations_ibfk_2 (slot_id, capacity) → provider_slots (slot_id, capacity) UPDATE NO ACTION, DELETE NO ACTION
- CHECK slot_reservations_chk_1 (YES) ((`seat_no` between 1 and `capacity`) and (`expires_at` > `created_at`))
- CHECK slot_reservations_chk_2 (YES) (((`status` in (_utf8mb4\'released\',_utf8mb4\'expired\')) = (`released_at` is not null)) and ((`released_at` is null) or (`released_at` >= `created_at`)))
- BEFORE DELETE #1 gh_no_delete_slot_reservations
- BEFORE UPDATE #1 gh_reservation_change

## Scheduling / service_bookings
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| booking_id | bigint unsigned | NO | — | auto_increment |
| booking_code | varchar(40) | NO | — | ascii_bin |
| user_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| technician_id | bigint unsigned | NO | — |  |
| provider_service_id | bigint unsigned | NO | — |  |
| address_id | bigint unsigned | NO | — |  |
| idempotency_key | varbinary(128) | NO | — |  |
| request_hash | varbinary(32) | NO | — |  |
| address_snapshot | json | NO | — |  |
| service_snapshot | json | NO | — |  |
| inspection_fee_snapshot | decimal(10,2) | NO | — |  |
| issue_tags | json | NO | — |  |
| problem_description | varchar(200) | NO | — | utf8mb4_unicode_ci |
| urgency_type | enum('scheduled','emergency') | NO | — | utf8mb4_unicode_ci |
| slot_id | bigint unsigned | YES | — |  |
| seat_no | smallint unsigned | YES | — |  |
| payment_method | enum('cash','instapay') | NO | — | utf8mb4_unicode_ci |
| status | enum('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled') | NO | pending | utf8mb4_unicode_ci |
| version | int unsigned | NO | 1 |  |
| changed_by_user_id | bigint unsigned | NO | — |  |
| note_ar | varchar(300) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| completed_at | datetime(6) | YES | — |  |

- UNIQUE BTREE booking_code (booking_code)
- UNIQUE BTREE booking_id (booking_id, user_id, provider_id)
- UNIQUE BTREE booking_id_2 (booking_id, user_id, technician_id)
- UNIQUE BTREE booking_id_3 (booking_id, provider_id, slot_id, seat_no)
- BTREE changed_by_user_id (changed_by_user_id)
- BTREE customer_orders (user_id, status, created_at DESC)
- UNIQUE BTREE PRIMARY (booking_id)
- BTREE provider_id (provider_id, technician_id)
- BTREE provider_id_2 (provider_id, provider_service_id)
- BTREE provider_id_3 (provider_id, slot_id)
- BTREE provider_orders (provider_id, status, slot_id)
- UNIQUE BTREE user_id (user_id, idempotency_key)
- BTREE user_id_2 (user_id, address_id)
- FK service_bookings_ibfk_1 (user_id, address_id) → user_addresses (user_id, address_id) UPDATE NO ACTION, DELETE NO ACTION
- FK service_bookings_ibfk_2 (provider_id, technician_id) → service_providers (provider_id, user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK service_bookings_ibfk_3 (provider_id, provider_service_id) → provider_services (provider_id, provider_service_id) UPDATE NO ACTION, DELETE NO ACTION
- FK service_bookings_ibfk_4 (provider_id, slot_id) → provider_slots (provider_id, slot_id) UPDATE NO ACTION, DELETE NO ACTION
- FK service_bookings_ibfk_5 (changed_by_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK service_bookings_chk_1 (YES) ((`user_id` <> `technician_id`) and (`changed_by_user_id` in (`user_id`,`technician_id`)))
- CHECK service_bookings_chk_2 (YES) ((length(`idempotency_key`) > 0) and (length(`request_hash`) = 32) and (trim(`booking_code`) <> _utf8mb4\'\'))
- CHECK service_bookings_chk_3 (YES) ((json_type(`address_snapshot`) = _utf8mb4\'OBJECT\') and (json_length(`address_snapshot`) > 0) and (json_type(`service_snapshot`) = _utf8mb4\'OBJECT\') and (json_length(`service_snapshot`) > 0))
- CHECK service_bookings_chk_4 (YES) ((`inspection_fee_snapshot` >= 0) and (json_type(`issue_tags`) = _utf8mb4\'ARRAY\') and regexp_like(`problem_description`,_utf8mb4\'[^[:space:]]\'))
- CHECK service_bookings_chk_5 (YES) (((`urgency_type` = _utf8mb4\'scheduled\') and (`slot_id` is not null) and (`seat_no` is not null) and (`seat_no` > 0)) or ((`urgency_type` = _utf8mb4\'emergency\') and (`slot_id` is null) and (`seat_no` is null)))
- CHECK service_bookings_chk_6 (YES) (((`status` = _utf8mb4\'completed\') = (`completed_at` is not null)) and ((`completed_at` is null) or (`completed_at` >= `created_at`)))
- BEFORE UPDATE #1 gh_actor
- BEFORE UPDATE #2 gh_booking_change
- AFTER UPDATE #1 gh_booking_changed
- AFTER INSERT #1 gh_booking_created
- BEFORE INSERT #2 gh_booking_start
- BEFORE INSERT #1 gh_eligible
- AFTER UPDATE #2 gh_job_count
- BEFORE DELETE #1 gh_no_delete_service_bookings

## Booking operations / booking_photos
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| photo_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| image_url | varchar(1024) | NO | — | utf8mb4_unicode_ci |
| uploaded_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE booking_id (booking_id)
- UNIQUE BTREE PRIMARY (photo_id)
- FK booking_photos_ibfk_1 (booking_id) → service_bookings (booking_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK booking_photos_chk_1 (YES) (trim(`image_url`) <> _utf8mb4\'\')

## Booking operations / booking_tracking
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| booking_id | bigint unsigned | NO | — |  |
| technician_location | point | NO | — | SRID 4326 |
| eta_minutes | smallint unsigned | NO | — |  |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- UNIQUE BTREE PRIMARY (booking_id)
- FK booking_tracking_ibfk_1 (booking_id) → service_bookings (booking_id) UPDATE NO ACTION, DELETE NO ACTION
- BEFORE INSERT #1 gh_tracking_insert
- BEFORE UPDATE #1 gh_tracking_update

## Booking operations / booking_messages
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| message_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| customer_id | bigint unsigned | NO | — |  |
| technician_id | bigint unsigned | NO | — |  |
| sender_user_id | bigint unsigned | NO | — |  |
| body_text | text | NO | — | utf8mb4_unicode_ci |
| is_read | tinyint(1) | NO | 0 |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE booking_id (booking_id, customer_id, technician_id)
- UNIQUE BTREE PRIMARY (message_id)
- BTREE sender_user_id (sender_user_id)
- BTREE thread_order (booking_id, created_at, message_id)
- FK booking_messages_ibfk_1 (booking_id, customer_id, technician_id) → service_bookings (booking_id, user_id, technician_id) UPDATE NO ACTION, DELETE NO ACTION
- FK booking_messages_ibfk_2 (sender_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK booking_messages_chk_1 (YES) ((`sender_user_id` in (`customer_id`,`technician_id`)) and (`is_read` in (0,1)) and regexp_like(`body_text`,_utf8mb4\'[^[:space:]]\'))

## Booking operations / booking_status_history
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| history_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| version | int unsigned | NO | — |  |
| from_status | enum('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled') | YES | — | utf8mb4_unicode_ci |
| to_status | enum('pending','confirmed','en_route','inspecting','in_progress','completed','cancelled') | NO | — | utf8mb4_unicode_ci |
| changed_by_user_id | bigint unsigned | NO | — |  |
| note_ar | varchar(300) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE booking_id (booking_id, version)
- BTREE changed_by_user_id (changed_by_user_id)
- UNIQUE BTREE PRIMARY (history_id)
- FK booking_status_history_ibfk_1 (booking_id) → service_bookings (booking_id) UPDATE NO ACTION, DELETE NO ACTION
- FK booking_status_history_ibfk_2 (changed_by_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK booking_status_history_chk_1 (YES) (((`version` = 1) and (`from_status` is null) and (`to_status` = _utf8mb4\'pending\')) or ((`version` > 1) and (`from_status` is not null) and (((`from_status` = _utf8mb4\'pending\') and (`to_status` in (_utf8mb4\'confirmed\',_utf8mb4\'cancelled\'))) or ((`from_status` = _utf8mb4\'confirmed\') and (`to_status` in (_utf8mb4\'en_route\',_utf8mb4\'cancelled\'))) or ((`from_status` = _utf8mb4\'en_route\') and (`to_status` in (_utf8mb4\'inspecting\',_utf8mb4\'cancelled\'))) or ((`from_status` = _utf8mb4\'inspecting\') and (`to_status` in (_utf8mb4\'in_progress\',_utf8mb4\'completed\'))) or ((`from_status` = _utf8mb4\'in_progress\') and (`to_status` = _utf8mb4\'completed\')))))
- BEFORE INSERT #1 gh_history_insert
- BEFORE DELETE #1 gh_no_delete_booking_status_history
- BEFORE UPDATE #1 gh_no_update_booking_status_history

## Booking operations / booking_pins
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| pin_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| purpose | enum('arrival') | NO | arrival | utf8mb4_unicode_ci |
| verification_pin_hash | varbinary(32) | NO | — |  |
| key_version | smallint unsigned | NO | — |  |
| attempts | tinyint unsigned | NO | 0 |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| expires_at | datetime(6) | NO | — |  |
| consumed_at | datetime(6) | YES | — |  |
| invalidated_at | datetime(6) | YES | — |  |
| open_guard | tinyint | YES | — | STORED GENERATED if(((`consumed_at` is null) and (`invalidated_at` is null)),1,NULL) |

- UNIQUE BTREE booking_id (booking_id, purpose, open_guard)
- BTREE expires_at (expires_at)
- UNIQUE BTREE PRIMARY (pin_id)
- FK booking_pins_ibfk_1 (booking_id) → service_bookings (booking_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK booking_pins_chk_1 (YES) ((length(`verification_pin_hash`) = 32) and (`key_version` > 0) and (`attempts` <= 5))
- CHECK booking_pins_chk_2 (YES) ((`expires_at` > `created_at`) and (`expires_at` <= (`created_at` + interval 15 minute)))
- CHECK booking_pins_chk_3 (YES) ((`consumed_at` is null) or ((`invalidated_at` is null) and (`attempts` < 5) and (`consumed_at` >= `created_at`) and (`consumed_at` < `expires_at`)))
- CHECK booking_pins_chk_4 (YES) ((`invalidated_at` is null) or (`invalidated_at` >= `created_at`))
- BEFORE DELETE #1 gh_no_delete_booking_pins
- BEFORE UPDATE #1 gh_pin_change
- BEFORE INSERT #1 gh_pin_start

## Billing / promotions
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| promotion_id | bigint unsigned | NO | — | auto_increment |
| code | varbinary(64) | NO | — |  |
| eligibility_type | enum('first_booking','once_per_user') | NO | — | utf8mb4_unicode_ci |
| discount_value | decimal(10,2) | NO | — |  |
| starts_at | datetime(6) | NO | — |  |
| ends_at | datetime(6) | NO | — |  |
| is_active | tinyint(1) | NO | 1 |  |

- UNIQUE BTREE code (code)
- UNIQUE BTREE PRIMARY (promotion_id)
- CHECK promotions_chk_1 (YES) ((`discount_value` > 0) and (`ends_at` > `starts_at`) and (`is_active` in (0,1)) and (length(`code`) > 0))

## Billing / invoices
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| invoice_id | bigint unsigned | NO | — | auto_increment |
| invoice_number | varbinary(64) | NO | — |  |
| booking_id | bigint unsigned | NO | — |  |
| user_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| customer_snapshot | json | NO | — |  |
| provider_snapshot | json | NO | — |  |
| service_snapshot | json | NO | — |  |
| payment_method | enum('cash','instapay') | NO | — | utf8mb4_unicode_ci |
| promotion_id | bigint unsigned | YES | — |  |
| inspection_amount | decimal(10,2) | NO | 0.00 |  |
| labor_amount | decimal(10,2) | NO | 0.00 |  |
| parts_amount | decimal(10,2) | NO | 0.00 |  |
| platform_fee | decimal(10,2) | NO | 0.00 |  |
| discount_amount | decimal(10,2) | NO | 0.00 |  |
| provider_discount | decimal(10,2) | NO | 0.00 |  |
| platform_discount | decimal(10,2) | YES | — | STORED GENERATED (`discount_amount` - `provider_discount`) |
| total_amount | decimal(10,2) | YES | — | STORED GENERATED ((((`inspection_amount` + `labor_amount`) + `parts_amount`) + `platform_fee`) - `discount_amount`) |
| issued_at | datetime(6) | YES | — |  |

- UNIQUE BTREE booking_id (booking_id)
- BTREE booking_id_2 (booking_id, user_id, provider_id)
- UNIQUE BTREE invoice_id (invoice_id, user_id)
- UNIQUE BTREE invoice_number (invoice_number)
- UNIQUE BTREE PRIMARY (invoice_id)
- BTREE promotion_id (promotion_id)
- BTREE provider_id (provider_id, issued_at)
- BTREE user_id (user_id, issued_at)
- FK invoices_ibfk_1 (booking_id, user_id, provider_id) → service_bookings (booking_id, user_id, provider_id) UPDATE NO ACTION, DELETE NO ACTION
- FK invoices_ibfk_2 (promotion_id) → promotions (promotion_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK invoices_chk_1 (YES) ((length(`invoice_number`) > 0) and (`total_amount` >= 0) and (`provider_discount` between 0 and `discount_amount`) and (`provider_discount` <= ((`inspection_amount` + `labor_amount`) + `parts_amount`)))
- BEFORE DELETE #1 gh_invoice_keep
- BEFORE INSERT #1 gh_invoice_open
- BEFORE UPDATE #1 gh_issue
- AFTER UPDATE #1 gh_redeem

## Billing / invoice_line_items
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| line_item_id | bigint unsigned | NO | — | auto_increment |
| invoice_id | bigint unsigned | NO | — |  |
| line_type | enum('inspection','labor','parts','platform_fee') | NO | — | utf8mb4_unicode_ci |
| description_ar | varchar(250) | NO | — | utf8mb4_unicode_ci |
| quantity | decimal(8,2) | NO | — |  |
| unit_price | decimal(10,2) | NO | — |  |
| line_total | decimal(10,2) | YES | — | STORED GENERATED round((`quantity` * `unit_price`),2) |

- BTREE invoice_id (invoice_id, line_type)
- UNIQUE BTREE PRIMARY (line_item_id)
- FK invoice_line_items_ibfk_1 (invoice_id) → invoices (invoice_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK invoice_line_items_chk_1 (YES) ((`quantity` > 0) and (`unit_price` >= 0) and (trim(`description_ar`) <> _utf8mb4\'\'))
- BEFORE DELETE #1 gh_line_DELETE
- BEFORE INSERT #1 gh_line_INSERT
- BEFORE UPDATE #1 gh_line_UPDATE

## Billing / promotion_redemptions
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| invoice_id | bigint unsigned | NO | — |  |
| promotion_id | bigint unsigned | NO | — |  |
| user_id | bigint unsigned | NO | — |  |
| amount | decimal(10,2) | NO | — |  |
| redeemed_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE invoice_id (invoice_id, user_id)
- UNIQUE BTREE PRIMARY (invoice_id)
- UNIQUE BTREE promotion_id (promotion_id, user_id)
- FK promotion_redemptions_ibfk_1 (invoice_id, user_id) → invoices (invoice_id, user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK promotion_redemptions_ibfk_2 (promotion_id) → promotions (promotion_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK promotion_redemptions_chk_1 (YES) (`amount` > 0)
- BEFORE INSERT #1 gh_check_redemption
- BEFORE DELETE #1 gh_fixed_promotion_redemptions_DELETE
- BEFORE UPDATE #1 gh_fixed_promotion_redemptions_UPDATE

## Billing / provider_reviews
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| review_id | bigint unsigned | NO | — | auto_increment |
| booking_id | bigint unsigned | NO | — |  |
| user_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| rating | tinyint | NO | — |  |
| review_tags | json | NO | — |  |
| comment_ar | text | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE booking_id (booking_id)
- BTREE booking_id_2 (booking_id, user_id, provider_id)
- UNIQUE BTREE PRIMARY (review_id)
- UNIQUE BTREE uq_review_provider (review_id, provider_id) [V018]
- BTREE provider_id (provider_id, created_at)
- FK provider_reviews_ibfk_1 (booking_id, user_id, provider_id) → service_bookings (booking_id, user_id, provider_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK provider_reviews_chk_1 (YES) ((`rating` between 1 and 5) and (json_type(`review_tags`) = _utf8mb4\'ARRAY\'))
- BEFORE DELETE #1 gh_fixed_provider_reviews_DELETE
- BEFORE UPDATE #1 gh_fixed_provider_reviews_UPDATE
- BEFORE INSERT #1 gh_review_completed
- AFTER INSERT #1 gh_review_sum

## Settlement / payment_transactions
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| transaction_id | bigint unsigned | NO | — | auto_increment |
| invoice_id | bigint unsigned | NO | — |  |
| actor_user_id | bigint unsigned | NO | — |  |
| operation | enum('settle','zero_settlement','refund') | NO | — | utf8mb4_unicode_ci |
| method | enum('cash','instapay','none') | NO | — | utf8mb4_unicode_ci |
| amount | decimal(10,2) | NO | — |  |
| currency | char(3) | NO | EGP | ascii_bin |
| original_transaction_id | bigint unsigned | YES | — |  |
| idempotency_key | varbinary(128) | NO | — |  |
| request_hash | varbinary(32) | NO | — |  |
| simulation_reference | varbinary(64) | NO | — |  |
| result | enum('succeeded','declined') | NO | — | utf8mb4_unicode_ci |
| effective_kind | tinyint | YES | — | STORED GENERATED if((`result` = _utf8mb4\'succeeded\'),if((`operation` = _utf8mb4\'refund\'),2,1),NULL) |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- UNIQUE BTREE actor_user_id (actor_user_id, operation, idempotency_key)
- UNIQUE BTREE invoice_id (invoice_id, effective_kind)
- UNIQUE BTREE invoice_id_2 (invoice_id, transaction_id)
- BTREE invoice_id_3 (invoice_id, original_transaction_id)
- UNIQUE BTREE PRIMARY (transaction_id)
- UNIQUE BTREE simulation_reference (simulation_reference)
- FK payment_transactions_ibfk_1 (invoice_id) → invoices (invoice_id) UPDATE NO ACTION, DELETE NO ACTION
- FK payment_transactions_ibfk_2 (actor_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK payment_transactions_ibfk_3 (invoice_id, original_transaction_id) → payment_transactions (invoice_id, transaction_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK payment_transactions_chk_1 (YES) ((length(`request_hash`) = 32) and (length(`idempotency_key`) > 0) and (length(`simulation_reference`) > 0))
- CHECK payment_transactions_chk_2 (YES) ((`currency` = _utf8mb4\'EGP\') and ((`operation` = _utf8mb4\'refund\') = (`original_transaction_id` is not null)))
- CHECK payment_transactions_chk_3 (YES) (((`operation` = _utf8mb4\'zero_settlement\') and (`amount` = 0) and (`method` = _utf8mb4\'none\')) or ((`operation` <> _utf8mb4\'zero_settlement\') and (`amount` > 0) and (`method` <> _utf8mb4\'none\')))
- BEFORE DELETE #1 gh_fixed_payment_transactions_DELETE
- BEFORE UPDATE #1 gh_fixed_payment_transactions_UPDATE
- BEFORE INSERT #1 gh_pay
- AFTER INSERT #1 gh_post_payment

## Settlement / payment_disputes
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| dispute_id | bigint unsigned | NO | — | auto_increment |
| invoice_id | bigint unsigned | NO | — |  |
| opened_by_user_id | bigint unsigned | NO | — |  |
| reason | varchar(500) | NO | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| status | enum('open','resolved','dismissed') | NO | open | utf8mb4_unicode_ci |
| resolved_by_admin_id | bigint unsigned | YES | — |  |
| resolved_at | datetime(6) | YES | — |  |
| resolution | varchar(500) | YES | — | utf8mb4_unicode_ci |

- UNIQUE BTREE invoice_id (invoice_id)
- BTREE invoice_id_2 (invoice_id, opened_by_user_id)
- UNIQUE BTREE PRIMARY (dispute_id)
- BTREE resolved_by_admin_id (resolved_by_admin_id)
- FK payment_disputes_ibfk_1 (invoice_id, opened_by_user_id) → invoices (invoice_id, user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK payment_disputes_ibfk_2 (resolved_by_admin_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK payment_disputes_chk_1 (YES) ((trim(`reason`) <> _utf8mb4\'\') and (((`status` = _utf8mb4\'open\') and (`resolved_by_admin_id` is null) and (`resolved_at` is null) and (`resolution` is null)) or ((`status` <> _utf8mb4\'open\') and (`resolved_by_admin_id` is not null) and (`resolved_at` >= `created_at`) and (`resolved_at` is not null) and (`resolution` is not null) and (trim(`resolution`) <> _utf8mb4\'\'))))
- BEFORE UPDATE #1 gh_close_dispute
- BEFORE DELETE #1 gh_keep_dispute
- BEFORE INSERT #1 gh_open_dispute

## Settlement / warranties
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| invoice_id | bigint unsigned | NO | — |  |
| transaction_id | bigint unsigned | NO | — |  |
| certificate_code | varchar(64) | NO | — | ascii_general_ci |
| starts_at | datetime(6) | NO | — |  |
| duration_days | tinyint unsigned | NO | 14 |  |
| expires_at | datetime(6) | YES | — | STORED GENERATED (`starts_at` + interval 14 day) |
| claimed_at | datetime(6) | YES | — |  |

- UNIQUE BTREE certificate_code (certificate_code)
- BTREE invoice_id (invoice_id, transaction_id)
- UNIQUE BTREE PRIMARY (invoice_id)
- UNIQUE BTREE transaction_id (transaction_id)
- FK warranties_ibfk_1 (invoice_id, transaction_id) → payment_transactions (invoice_id, transaction_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK warranties_chk_1 (YES) ((`duration_days` = 14) and ((`claimed_at` is null) or ((`claimed_at` >= `starts_at`) and (`claimed_at` < `expires_at`))))
- BEFORE INSERT #1 gh_certificate
- BEFORE UPDATE #1 gh_claim
- BEFORE DELETE #1 gh_keep_warranty

## Settlement / provider_earnings_ledger
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| transaction_id | bigint unsigned | NO | — |  |
| invoice_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | NO | — |  |
| signed_amount | decimal(10,2) | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE invoice_id (invoice_id, transaction_id)
- UNIQUE BTREE PRIMARY (transaction_id)
- BTREE provider_id (provider_id, created_at)
- FK provider_earnings_ledger_ibfk_1 (invoice_id, transaction_id) → payment_transactions (invoice_id, transaction_id) UPDATE NO ACTION, DELETE NO ACTION
- FK provider_earnings_ledger_ibfk_2 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- BEFORE INSERT #1 gh_check_entry
- BEFORE DELETE #1 gh_fixed_provider_earnings_ledger_DELETE
- BEFORE UPDATE #1 gh_fixed_provider_earnings_ledger_UPDATE

## Housing / housing_listings
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| listing_id | bigint unsigned | NO | — | auto_increment |
| owner_id | bigint unsigned | NO | — |  |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| title_ar | varchar(180) | NO | — | utf8mb4_unicode_ci |
| description_ar | text | NO | — | utf8mb4_unicode_ci |
| search_ar | mediumtext | YES | — | STORED GENERATED utf8mb4_unicode_ci replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(concat(`title_ar`,_utf8mb4\' \',`description_ar`),_utf8mb4\'Ø£\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¥\',_utf8mb4\'Ø§\'),_utf8mb4\'Ø¢\',_utf8mb4\'Ø§\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\'),_utf8mb4\'Ù\',_utf8mb4\'\') |
| rent_price | decimal(10,2) | NO | — |  |
| furnishing | enum('unfurnished','partial','furnished') | NO | — | utf8mb4_unicode_ci |
| property_type | enum('apartment','studio','room','shared_room','house') | NO | — | utf8mb4_unicode_ci |
| area_sqm | decimal(8,2) | YES | — |  |
| bedrooms | smallint unsigned | YES | — |  |
| address_ar | varchar(320) | NO | — | utf8mb4_unicode_ci |
| location | point | NO | — | SRID 4326 |
| available_from | date | NO | — |  |
| available_until | date | YES | — |  |
| status | enum('draft','published','hidden','rented','archived') | NO | draft | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |
| moderation_revision | int unsigned | NO | 0 |  |
| moderator_id | bigint unsigned | YES | — |  |
| moderation_reason | varchar(500) | YES | — | utf8mb4_unicode_ci |

- BTREE housing_date (governorate_id, neighborhood_id, status, available_from, listing_id)
- BTREE housing_filter (governorate_id, neighborhood_id, status, furnishing, rent_price, listing_id)
- SPATIAL housing_geo (location)
- FULLTEXT housing_words (search_ar)
- BTREE moderator_id (moderator_id)
- BTREE owner_listings (owner_id, status, updated_at)
- UNIQUE BTREE PRIMARY (listing_id)
- FK housing_listings_ibfk_1 (owner_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK housing_listings_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- FK housing_listings_ibfk_3 (moderator_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK housing_listings_chk_1 (YES) ((`rent_price` > 0) and ((`area_sqm` is null) or (`area_sqm` > 0)))
- CHECK housing_listings_chk_2 (YES) ((`available_until` is null) or (`available_until` >= `available_from`))
- CHECK housing_listings_chk_3 (YES) (regexp_like(`title_ar`,_utf8mb4\'[^[:space:]]\') and regexp_like(`description_ar`,_utf8mb4\'[^[:space:]]\') and regexp_like(`address_ar`,_utf8mb4\'[^[:space:]]\'))
- CHECK housing_listings_chk_4 (YES) (((`moderation_revision` = 0) and (`moderator_id` is null) and (`moderation_reason` is null)) or ((`moderation_revision` > 0) and (`moderator_id` is not null) and (`moderation_reason` is not null) and regexp_like(`moderation_reason`,_utf8mb4\'[^[:space:]]\')))
- BEFORE UPDATE #1 gh_guard_housing_listings
- BEFORE INSERT #1 gh_initial_housing_listings
- AFTER UPDATE #1 gh_log_housing_listings

## Housing / housing_media
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| media_id | bigint unsigned | NO | — | auto_increment |
| listing_id | bigint unsigned | NO | — |  |
| image_url | varchar(1024) | NO | — | utf8mb4_unicode_ci |
| sort_order | smallint unsigned | NO | 0 |  |

- UNIQUE BTREE listing_id (listing_id, sort_order)
- UNIQUE BTREE PRIMARY (media_id)
- FK housing_media_ibfk_1 (listing_id) → housing_listings (listing_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK housing_media_chk_1 (YES) regexp_like(`image_url`,_utf8mb4\'[^[:space:]]\')

## Housing / saved_housing_listings
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| user_id | bigint unsigned | NO | — |  |
| listing_id | bigint unsigned | NO | — |  |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE listing_id (listing_id)
- UNIQUE BTREE PRIMARY (user_id, listing_id)
- FK saved_housing_listings_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK saved_housing_listings_ibfk_2 (listing_id) → housing_listings (listing_id) UPDATE NO ACTION, DELETE NO ACTION

## Roommates and budget / roommate_profiles
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| profile_id | bigint unsigned | NO | — | auto_increment |
| user_id | bigint unsigned | NO | — |  |
| governorate_id | bigint unsigned | NO | — |  |
| neighborhood_id | bigint unsigned | NO | — |  |
| budget_min | decimal(10,2) | NO | 0.00 |  |
| budget_max | decimal(10,2) | NO | — |  |
| habits | text | YES | — | utf8mb4_unicode_ci |
| bio_ar | text | YES | — | utf8mb4_unicode_ci |
| quiet_level | tinyint unsigned | NO | — |  |
| preferred_quiet_min | tinyint unsigned | NO | 1 |  |
| preferred_quiet_max | tinyint unsigned | NO | 5 |  |
| move_in_date | date | NO | — |  |
| visibility | enum('private','visible','paused') | NO | private | utf8mb4_unicode_ci |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- UNIQUE BTREE PRIMARY (profile_id)
- BTREE roommate_filter (governorate_id, neighborhood_id, visibility, budget_max, quiet_level)
- BTREE roommate_move (governorate_id, neighborhood_id, visibility, move_in_date)
- UNIQUE BTREE user_id (user_id)
- FK roommate_profiles_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK roommate_profiles_ibfk_2 (governorate_id, neighborhood_id) → neighborhoods (governorate_id, neighborhood_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK roommate_profiles_chk_1 (YES) ((`budget_min` >= 0) and (`budget_max` > 0) and (`budget_max` >= `budget_min`))
- CHECK roommate_profiles_chk_2 (YES) ((`quiet_level` between 1 and 5) and (`preferred_quiet_min` between 1 and 5) and (`preferred_quiet_max` between `preferred_quiet_min` and 5))

## Roommates and budget / roommate_profile_tags
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| profile_id | bigint unsigned | NO | — |  |
| tag_id | bigint unsigned | NO | — |  |
| tag_role | enum('self','preferred') | NO | — | utf8mb4_unicode_ci |

- UNIQUE BTREE PRIMARY (profile_id, tag_id, tag_role)
- BTREE trait_profiles (tag_id, tag_role, profile_id)
- FK roommate_profile_tags_ibfk_1 (profile_id) → roommate_profiles (profile_id) UPDATE NO ACTION, DELETE NO ACTION
- FK roommate_profile_tags_ibfk_2 (tag_id) → lifestyle_tags (tag_id) UPDATE NO ACTION, DELETE NO ACTION

## Roommates and budget / lifestyle_tags
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| tag_id | bigint unsigned | NO | — | auto_increment |
| slug | varchar(80) | NO | — | ascii_bin |
| name_ar | varchar(100) | NO | — | utf8mb4_unicode_ci |

- UNIQUE BTREE name_ar (name_ar)
- UNIQUE BTREE PRIMARY (tag_id)
- UNIQUE BTREE slug (slug)
- CHECK lifestyle_tags_chk_1 (YES) (regexp_like(`slug`,_utf8mb4\'^[a-z0-9]+(-[a-z0-9]+)*$\') and regexp_like(`name_ar`,_utf8mb4\'[^[:space:]]\'))

## Roommates and budget / budget_categories
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| category_id | bigint unsigned | NO | — | auto_increment |
| slug | varchar(80) | NO | — | ascii_bin |
| name_ar | varchar(100) | NO | — | utf8mb4_unicode_ci |
| icon_key | varchar(80) | NO | — | utf8mb4_unicode_ci |

- UNIQUE BTREE name_ar (name_ar)
- UNIQUE BTREE PRIMARY (category_id)
- UNIQUE BTREE slug (slug)
- CHECK budget_categories_chk_1 (YES) (regexp_like(`slug`,_utf8mb4\'^[a-z0-9]+(-[a-z0-9]+)*$\') and regexp_like(`name_ar`,_utf8mb4\'[^[:space:]]\'))

## Roommates and budget / budget_items
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| expense_id | bigint unsigned | NO | — | auto_increment |
| user_id | bigint unsigned | NO | — |  |
| category_id | bigint unsigned | NO | — |  |
| amount | decimal(10,2) | NO | — |  |
| expense_date | date | NO | — |  |
| notes_ar | varchar(500) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| updated_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED on update CURRENT_TIMESTAMP(6) |

- BTREE budget_category (user_id, category_id, expense_date)
- BTREE budget_month (user_id, expense_date, category_id)
- BTREE category_id (category_id)
- UNIQUE BTREE PRIMARY (expense_id)
- FK budget_items_ibfk_1 (user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK budget_items_ibfk_2 (category_id) → budget_categories (category_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK budget_items_chk_1 (YES) (`amount` > 0)

## Reports / moderation_reports
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| report_id | bigint unsigned | NO | — | auto_increment |
| reporter_user_id | bigint unsigned | NO | — |  |
| provider_id | bigint unsigned | YES | — |  |
| place_id | bigint unsigned | YES | — |  |
| post_id | bigint unsigned | YES | — |  |
| answer_id | bigint unsigned | YES | — |  |
| booking_id | bigint unsigned | YES | — |  |
| housing_listing_id | bigint unsigned | YES | — |  |
| category | varchar(80) | NO | — | utf8mb4_unicode_ci |
| description | text | NO | — | utf8mb4_unicode_ci |
| status | enum('open','under_review','resolved','dismissed') | NO | open | utf8mb4_unicode_ci |
| reviewed_by_admin_id | bigint unsigned | YES | — |  |
| reviewer_role | enum('user','provider','admin') | NO | admin | utf8mb4_unicode_ci |
| resolution_note | varchar(500) | YES | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |
| reviewed_at | datetime(6) | YES | — |  |
| resolved_at | datetime(6) | YES | — |  |
| revision | int unsigned | NO | 0 |  |
| review_id | bigint unsigned | YES | - | V018 exact review target |

- BTREE answer_id (answer_id)
- BTREE booking_id (booking_id)
- BTREE housing_listing_id (housing_listing_id)
- BTREE place_id (place_id)
- BTREE post_id (post_id)
- UNIQUE BTREE PRIMARY (report_id)
- BTREE provider_id (provider_id)
- BTREE report_queue (status, created_at, report_id)
- BTREE reporter_timeline (reporter_user_id, created_at)
- BTREE reviewed_by_admin_id (reviewed_by_admin_id, reviewer_role)
- FK moderation_reports_ibfk_1 (reporter_user_id) → users (user_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_2 (reviewed_by_admin_id, reviewer_role) → users (user_id, role) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_3 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_4 (place_id) → places (place_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_5 (post_id) → community_posts (post_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_6 (answer_id) → community_answers (answer_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_7 (booking_id) → service_bookings (booking_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_reports_ibfk_8 (housing_listing_id) → housing_listings (listing_id) UPDATE NO ACTION, DELETE NO ACTION
- FK fk_report_review (review_id, provider_id) -> provider_reviews (review_id, provider_id) UPDATE NO ACTION, DELETE NO ACTION [V018; supporting index created by MySQL]
- CHECK ck_review_context (YES) (review_id IS NULL OR provider_id IS NOT NULL) [V018]
- CHECK moderation_reports_chk_1 (YES) (((((((`provider_id` is not null) + (`place_id` is not null)) + (`post_id` is not null)) + (`answer_id` is not null)) + (`booking_id` is not null)) + (`housing_listing_id` is not null)) = 1)
- CHECK moderation_reports_chk_2 (YES) ((`reviewer_role` = _utf8mb4\'admin\') and regexp_like(`category`,_utf8mb4\'[^[:space:]]\') and regexp_like(`description`,_utf8mb4\'[^[:space:]]\'))
- CHECK moderation_reports_chk_3 (YES) (((`status` = _utf8mb4\'open\') and (`revision` = 0) and (`reviewed_by_admin_id` is null) and (`reviewed_at` is null) and (`resolved_at` is null) and (`resolution_note` is null)) or ((`status` = _utf8mb4\'under_review\') and (`revision` = 1) and (`reviewed_by_admin_id` is not null) and (`reviewed_at` is not null) and (`reviewed_at` >= `created_at`) and (`resolved_at` is null) and (`resolution_note` is null)) or ((`status` in (_utf8mb4\'resolved\',_utf8mb4\'dismissed\')) and (`revision` = 2) and (`reviewed_by_admin_id` is not null) and (`reviewed_at` is not null) and (`reviewed_at` >= `created_at`) and (`resolved_at` is not null) and (`resolved_at` >= `reviewed_at`) and (`resolution_note` is not null) and regexp_like(`resolution_note`,_utf8mb4\'[^[:space:]]\')))
- BEFORE DELETE #1 gh_keep_report
- AFTER UPDATE #1 gh_report_log
- BEFORE INSERT #1 gh_report_start
- BEFORE UPDATE #1 gh_report_step
- BEFORE UPDATE gh_keep_review_target [V018; review_id is immutable]

## Audit / moderation_audit_logs
| Field | Type | Nullable | Default | Attributes and collation |
|---|---|---|---|---|
| audit_id | bigint unsigned | NO | — | auto_increment |
| actor_admin_id | bigint unsigned | NO | — |  |
| actor_role | enum('user','provider','admin') | NO | admin | utf8mb4_unicode_ci |
| action_type | enum('report_review','report_resolved','report_dismissed','provider_verification','post_moderation','answer_moderation','housing_moderation') | NO | — | utf8mb4_unicode_ci |
| report_id | bigint unsigned | YES | — |  |
| provider_id | bigint unsigned | YES | — |  |
| post_id | bigint unsigned | YES | — |  |
| answer_id | bigint unsigned | YES | — |  |
| housing_listing_id | bigint unsigned | YES | — |  |
| target_revision | int unsigned | NO | — |  |
| previous_state | json | NO | — |  |
| new_state | json | NO | — |  |
| reason | varchar(500) | NO | — | utf8mb4_unicode_ci |
| created_at | datetime(6) | NO | CURRENT_TIMESTAMP(6) | DEFAULT_GENERATED |

- BTREE actor_admin_id (actor_admin_id, actor_role)
- BTREE admin_timeline (actor_admin_id, created_at)
- UNIQUE BTREE answer_id (answer_id, target_revision)
- UNIQUE BTREE housing_listing_id (housing_listing_id, target_revision)
- UNIQUE BTREE post_id (post_id, target_revision)
- UNIQUE BTREE PRIMARY (audit_id)
- UNIQUE BTREE provider_id (provider_id, target_revision)
- UNIQUE BTREE report_id (report_id, target_revision)
- FK moderation_audit_logs_ibfk_1 (actor_admin_id, actor_role) → users (user_id, role) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_audit_logs_ibfk_2 (report_id) → moderation_reports (report_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_audit_logs_ibfk_3 (provider_id) → service_providers (provider_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_audit_logs_ibfk_4 (post_id) → community_posts (post_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_audit_logs_ibfk_5 (answer_id) → community_answers (answer_id) UPDATE NO ACTION, DELETE NO ACTION
- FK moderation_audit_logs_ibfk_6 (housing_listing_id) → housing_listings (listing_id) UPDATE NO ACTION, DELETE NO ACTION
- CHECK moderation_audit_logs_chk_1 (YES) ((((((`report_id` is not null) + (`provider_id` is not null)) + (`post_id` is not null)) + (`answer_id` is not null)) + (`housing_listing_id` is not null)) = 1)
- CHECK moderation_audit_logs_chk_2 (YES) (((`report_id` is not null) and (`action_type` in (_utf8mb4\'report_review\',_utf8mb4\'report_resolved\',_utf8mb4\'report_dismissed\'))) or ((`provider_id` is not null) and (`action_type` = _utf8mb4\'provider_verification\')) or ((`post_id` is not null) and (`action_type` = _utf8mb4\'post_moderation\')) or ((`answer_id` is not null) and (`action_type` = _utf8mb4\'answer_moderation\')) or ((`housing_listing_id` is not null) and (`action_type` = _utf8mb4\'housing_moderation\')))
- CHECK moderation_audit_logs_chk_3 (YES) ((`actor_role` = _utf8mb4\'admin\') and (`target_revision` > 0) and regexp_like(`reason`,_utf8mb4\'[^[:space:]]\') and (json_type(`previous_state`) = _utf8mb4\'OBJECT\') and (json_type(`new_state`) = _utf8mb4\'OBJECT\') and (`previous_state` <> `new_state`))
- BEFORE INSERT #1 gh_audit_validate
- BEFORE DELETE #1 gh_fixed_moderation_audit_logs_DELETE
- BEFORE UPDATE #1 gh_fixed_moderation_audit_logs_UPDATE
- BEFORE INSERT #2 gh_target_revision

## View / budget_monthly_categories
SQL SECURITY INVOKER • check option NONE

user_id (bigint unsigned) | year_month_key (int) | category_id (bigint unsigned) | total_egp (decimal(32,2))

```sql
select `ghorba_test_a`.`budget_items`.`user_id` AS `user_id`,extract(year_month from `ghorba_test_a`.`budget_items`.`expense_date`) AS `year_month_key`,`ghorba_test_a`.`budget_items`.`category_id` AS `category_id`,sum(`ghorba_test_a`.`budget_items`.`amount`) AS `total_egp` from `ghorba_test_a`.`budget_items` group by `ghorba_test_a`.`budget_items`.`user_id`,extract(year_month from `ghorba_test_a`.`budget_items`.`expense_date`),`ghorba_test_a`.`budget_items`.`category_id`
```

## View / budget_monthly_totals
SQL SECURITY INVOKER • check option NONE

user_id (bigint unsigned) | year_month_key (int) | total_egp (decimal(32,2))

```sql
select `ghorba_test_a`.`budget_items`.`user_id` AS `user_id`,extract(year_month from `ghorba_test_a`.`budget_items`.`expense_date`) AS `year_month_key`,sum(`ghorba_test_a`.`budget_items`.`amount`) AS `total_egp` from `ghorba_test_a`.`budget_items` group by `ghorba_test_a`.`budget_items`.`user_id`,extract(year_month from `ghorba_test_a`.`budget_items`.`expense_date`)
```

## View / invoice_balances
SQL SECURITY INVOKER • check option NONE

invoice_id (bigint unsigned) | total_amount (decimal(10,2)) | paid_at (datetime(6)) | payment_status (varchar(8))

```sql
select `i`.`invoice_id` AS `invoice_id`,`i`.`total_amount` AS `total_amount`,`p`.`created_at` AS `paid_at`,(case when (`r`.`transaction_id` is not null) then 'refunded' when (`d`.`status` = 'open') then 'disputed' when (`p`.`transaction_id` is not null) then 'paid' else 'unpaid' end) AS `payment_status` from (((`ghorba_test_a`.`invoices` `i` left join `ghorba_test_a`.`payment_transactions` `p` on(((`p`.`invoice_id` = `i`.`invoice_id`) and (`p`.`effective_kind` = 1)))) left join `ghorba_test_a`.`payment_transactions` `r` on(((`r`.`invoice_id` = `i`.`invoice_id`) and (`r`.`effective_kind` = 2)))) left join `ghorba_test_a`.`payment_disputes` `d` on((`d`.`invoice_id` = `i`.`invoice_id`))) where (`i`.`issued_at` is not null)
```

## View / provider_slot_counts
SQL SECURITY INVOKER • check option NONE

slot_id (bigint unsigned) | provider_id (bigint unsigned) | starts_at (datetime(6)) | ends_at (datetime(6)) | capacity (smallint unsigned) | status (enum('open','closed')) | reserved_count (bigint)

```sql
select `s`.`slot_id` AS `slot_id`,`s`.`provider_id` AS `provider_id`,`s`.`starts_at` AS `starts_at`,`s`.`ends_at` AS `ends_at`,`s`.`capacity` AS `capacity`,`s`.`status` AS `status`,(select count(0) from `ghorba_test_a`.`slot_reservations` `r` where ((`r`.`slot_id` = `s`.`slot_id`) and (`r`.`live_seat` is not null))) AS `reserved_count` from `ghorba_test_a`.`provider_slots` `s`
```

## View / public_housing
SQL SECURITY INVOKER • check option NONE

listing_id (bigint unsigned) | governorate_id (bigint unsigned) | neighborhood_id (bigint unsigned) | title_ar (varchar(180)) | rent_price (decimal(10,2)) | furnishing (enum('unfurnished','partial','furnished')) | property_type (enum('apartment','studio','room','shared_room','house')) | area_sqm (decimal(8,2)) | bedrooms (smallint unsigned) | available_from (date) | available_until (date)

```sql
select `h`.`listing_id` AS `listing_id`,`h`.`governorate_id` AS `governorate_id`,`h`.`neighborhood_id` AS `neighborhood_id`,`h`.`title_ar` AS `title_ar`,`h`.`rent_price` AS `rent_price`,`h`.`furnishing` AS `furnishing`,`h`.`property_type` AS `property_type`,`h`.`area_sqm` AS `area_sqm`,`h`.`bedrooms` AS `bedrooms`,`h`.`available_from` AS `available_from`,`h`.`available_until` AS `available_until` from (`ghorba_test_a`.`housing_listings` `h` join `ghorba_test_a`.`users` `u` on((`u`.`user_id` = `h`.`owner_id`))) where ((`h`.`status` = 'published') and (`u`.`status` = 'active') and ((`h`.`available_until` is null) or (`h`.`available_until` >= utc_date())))
```

## View / visible_community_answers
SQL SECURITY INVOKER • check option NONE

answer_id (bigint unsigned) | post_id (bigint unsigned) | user_id (bigint unsigned) | body_ar (text) | is_verified_local_best (tinyint(1)) | created_at (datetime(6)) | updated_at (datetime(6)) | governorate_id (bigint unsigned) | neighborhood_id (bigint unsigned) | upvotes_count (bigint)

```sql
select `a`.`answer_id` AS `answer_id`,`a`.`post_id` AS `post_id`,`a`.`user_id` AS `user_id`,`a`.`body_ar` AS `body_ar`,`a`.`is_verified_local_best` AS `is_verified_local_best`,`a`.`created_at` AS `created_at`,`a`.`updated_at` AS `updated_at`,`p`.`governorate_id` AS `governorate_id`,`p`.`neighborhood_id` AS `neighborhood_id`,(select count(0) from `ghorba_test_a`.`answer_votes` `v` where (`v`.`answer_id` = `a`.`answer_id`)) AS `upvotes_count` from (`ghorba_test_a`.`community_answers` `a` join `ghorba_test_a`.`community_posts` `p` on((`p`.`post_id` = `a`.`post_id`))) where ((`a`.`status` = 'active') and (`p`.`status` = 'active'))
```

## View / visible_community_posts
SQL SECURITY INVOKER • check option NONE

post_id (bigint unsigned) | user_id (bigint unsigned) | governorate_id (bigint unsigned) | neighborhood_id (bigint unsigned) | topic_tag (varchar(64)) | title_ar (varchar(180)) | body_ar (text) | is_pinned (tinyint(1)) | created_at (datetime(6)) | updated_at (datetime(6)) | upvotes_count (bigint) | answers_count (bigint)

```sql
select `p`.`post_id` AS `post_id`,`p`.`user_id` AS `user_id`,`p`.`governorate_id` AS `governorate_id`,`p`.`neighborhood_id` AS `neighborhood_id`,`p`.`topic_tag` AS `topic_tag`,`p`.`title_ar` AS `title_ar`,`p`.`body_ar` AS `body_ar`,`p`.`is_pinned` AS `is_pinned`,`p`.`created_at` AS `created_at`,`p`.`updated_at` AS `updated_at`,(select count(0) from `ghorba_test_a`.`post_votes` `v` where (`v`.`post_id` = `p`.`post_id`)) AS `upvotes_count`,(select count(0) from `ghorba_test_a`.`community_answers` `a` where ((`a`.`post_id` = `p`.`post_id`) and (`a`.`status` = 'active'))) AS `answers_count` from `ghorba_test_a`.`community_posts` `p` where (`p`.`status` = 'active')
```

## View / visible_roommates
SQL SECURITY INVOKER • check option NONE

profile_id (bigint unsigned) | governorate_id (bigint unsigned) | neighborhood_id (bigint unsigned) | budget_min (decimal(10,2)) | budget_max (decimal(10,2)) | quiet_level (tinyint unsigned) | move_in_date (date)

```sql
select `r`.`profile_id` AS `profile_id`,`r`.`governorate_id` AS `governorate_id`,`r`.`neighborhood_id` AS `neighborhood_id`,`r`.`budget_min` AS `budget_min`,`r`.`budget_max` AS `budget_max`,`r`.`quiet_level` AS `quiet_level`,`r`.`move_in_date` AS `move_in_date` from (`ghorba_test_a`.`roommate_profiles` `r` join `ghorba_test_a`.`users` `u` on((`u`.`user_id` = `r`.`user_id`))) where ((`r`.`visibility` = 'visible') and (`u`.`status` = 'active'))
```

## View / warranty_state
SQL SECURITY INVOKER • check option NONE

invoice_id (bigint unsigned) | transaction_id (bigint unsigned) | certificate_code (varchar(64)) | starts_at (datetime(6)) | duration_days (tinyint unsigned) | expires_at (datetime(6)) | claimed_at (datetime(6)) | status (varchar(7))

```sql
select `w`.`invoice_id` AS `invoice_id`,`w`.`transaction_id` AS `transaction_id`,`w`.`certificate_code` AS `certificate_code`,`w`.`starts_at` AS `starts_at`,`w`.`duration_days` AS `duration_days`,`w`.`expires_at` AS `expires_at`,`w`.`claimed_at` AS `claimed_at`,(case when (`ghorba_test_a`.`b`.`payment_status` = 'refunded') then 'voided' when (`w`.`claimed_at` is not null) then 'claimed' when (now(6) >= `w`.`expires_at`) then 'expired' else 'active' end) AS `status` from (`ghorba_test_a`.`warranties` `w` join `ghorba_test_a`.`invoice_balances` `b` on((`ghorba_test_a`.`b`.`invoice_id` = `w`.`invoice_id`)))
```
