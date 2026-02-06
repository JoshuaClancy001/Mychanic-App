create table public.chat_messages (
  id uuid not null default gen_random_uuid (),
  session_id uuid not null,
  content text not null,
  is_user boolean not null,
  message_type text not null default 'text'::text,
  referenced_step_id text null,
  tokens_used integer null,
  response_time_ms integer null,
  model_used text null,
  metadata jsonb null,
  timestamp timestamp with time zone null default now(),
  constraint chat_messages_pkey primary key (id),
  constraint chat_messages_session_id_fkey foreign KEY (session_id) references diagnostic_sessions (id) on delete CASCADE,
  constraint chat_messages_message_type_check check (
    (
      message_type = any (
        array[
          'text'::text,
          'step_reference'::text,
          'clarification'::text,
          'alternative'::text,
          'troubleshooting'::text,
          'system_message'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_chat_messages_session_id on public.chat_messages using btree (session_id) TABLESPACE pg_default;

create index IF not exists idx_chat_messages_timestamp on public.chat_messages using btree ("timestamp" desc) TABLESPACE pg_default;

create index IF not exists idx_chat_messages_is_user on public.chat_messages using btree (is_user) TABLESPACE pg_default;

create index IF not exists idx_chat_messages_content_search on public.chat_messages using gin (to_tsvector('english'::regconfig, content)) TABLESPACE pg_default;

create index IF not exists idx_chat_messages_session_and_type on public.chat_messages using btree (session_id, message_type) TABLESPACE pg_default;

create table public.conversation_data (
  id uuid not null default gen_random_uuid (),
  session_id uuid null,
  prompt_data jsonb null,
  ai_response jsonb null,
  response_time_ms integer null,
  tokens_used integer null,
  created_at timestamp without time zone null default now(),
  constraint conversation_data_pkey primary key (id),
  constraint conversation_data_session_id_fkey foreign KEY (session_id) references diagnostic_sessions (id)
) TABLESPACE pg_default;

create table public.diagnostic_sessions (
  id uuid not null default gen_random_uuid (),
  vin text null,
  vehicle_year integer null,
  vehicle_make text null,
  vehicle_model text null,
  dtc_codes jsonb null,
  symptoms text null,
  steps_data jsonb null,
  final_notes text null,
  status text null default 'in_progress'::text,
  created_at timestamp without time zone null default now(),
  updated_at timestamp without time zone null default now(),
  shop_id uuid null,
  user_id uuid null,
  chat_messages jsonb null default '[]'::jsonb,
  active_step_id text null,
  vehicle_engine text null,
  vehicle_mileage integer null,
  session_started_at timestamp with time zone null default now(),
  completed_at timestamp with time zone null,
  session_duration_minutes numeric(10, 2) null,
  overall_rating text null,
  overall_feedback text null,
  identified_issue text null,
  parts_replaced text[] null,
  resolution_status text null,
  constraint diagnostic_sessions_pkey primary key (id),
  constraint diagnostic_sessions_shop_id_fkey foreign KEY (shop_id) references shops (id) on delete CASCADE,
  constraint diagnostic_sessions_user_id_fkey foreign KEY (user_id) references users (id) on delete set null,
  constraint diagnostic_sessions_overall_rating_check check (
    (
      overall_rating = any (
        array[
          'not_helpful_at_all'::text,
          'not_very_helpful'::text,
          'somewhat_helpful'::text,
          'very_helpful'::text,
          'extremely_helpful'::text
        ]
      )
    )
  ),
  constraint diagnostic_sessions_resolution_status_check check (
    (
      resolution_status = any (
        array[
          'resolved'::text,
          'needs_more_work'::text,
          'referred_out'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_sessions_vin on public.diagnostic_sessions using btree (vin) TABLESPACE pg_default;

create index IF not exists idx_sessions_vehicle_make_model on public.diagnostic_sessions using btree (vehicle_make, vehicle_model) TABLESPACE pg_default;

create index IF not exists idx_sessions_completed_at on public.diagnostic_sessions using btree (completed_at desc) TABLESPACE pg_default;

create index IF not exists idx_sessions_symptoms_search on public.diagnostic_sessions using gin (
  to_tsvector(
    'english'::regconfig,
    COALESCE(symptoms, ''::text)
  )
) TABLESPACE pg_default;

create index IF not exists idx_sessions_issue_search on public.diagnostic_sessions using gin (
  to_tsvector(
    'english'::regconfig,
    COALESCE(identified_issue, ''::text)
  )
) TABLESPACE pg_default;

create index IF not exists idx_diagnostic_sessions_shop_id on public.diagnostic_sessions using btree (shop_id) TABLESPACE pg_default;

create index IF not exists idx_diagnostic_sessions_user_id on public.diagnostic_sessions using btree (user_id) TABLESPACE pg_default;

create table public.invite_code_usage (
  id uuid not null default extensions.uuid_generate_v4 (),
  invite_code_id uuid null,
  code_used text not null,
  shop_id uuid null,
  user_id uuid null,
  shop_name text null,
  user_email text null,
  used_at timestamp with time zone null default now(),
  constraint invite_code_usage_pkey primary key (id),
  constraint invite_code_usage_invite_code_id_fkey foreign KEY (invite_code_id) references invite_codes (id) on delete CASCADE,
  constraint invite_code_usage_shop_id_fkey foreign KEY (shop_id) references shops (id) on delete set null,
  constraint invite_code_usage_user_id_fkey foreign KEY (user_id) references users (id) on delete set null
) TABLESPACE pg_default;

create index IF not exists idx_invite_usage_code on public.invite_code_usage using btree (invite_code_id) TABLESPACE pg_default;

create index IF not exists idx_invite_usage_shop on public.invite_code_usage using btree (shop_id) TABLESPACE pg_default;

create table public.invite_codes (
  id uuid not null default extensions.uuid_generate_v4 (),
  code text not null,
  code_type text null default 'shop'::text,
  max_uses integer null default 1,
  uses_count integer null default 0,
  is_active boolean null default true,
  expires_at timestamp with time zone null,
  created_by text null default 'Admin'::text,
  notes text null,
  assigned_shop_name text null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  last_used_at timestamp with time zone null,
  constraint invite_codes_pkey primary key (id),
  constraint invite_codes_code_key unique (code),
  constraint invite_codes_code_type_check check (
    (
      code_type = any (array['shop'::text, 'beta'::text, 'demo'::text])
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_invite_codes_code on public.invite_codes using btree (code) TABLESPACE pg_default;

create index IF not exists idx_invite_codes_active on public.invite_codes using btree (is_active) TABLESPACE pg_default;

create table public.session_feedback (
  id uuid not null default gen_random_uuid (),
  session_id uuid null,
  feedback_type text null,
  issue_found boolean null,
  issue_description text null,
  ai_accuracy_rating integer null,
  additional_notes text null,
  created_at timestamp without time zone null default now(),
  constraint session_feedback_pkey primary key (id),
  constraint session_feedback_session_id_fkey foreign KEY (session_id) references diagnostic_sessions (id),
  constraint session_feedback_ai_accuracy_rating_check check (
    (
      (ai_accuracy_rating >= 1)
      and (ai_accuracy_rating <= 5)
    )
  ),
  constraint session_feedback_feedback_type_check check (
    (
      feedback_type = any (
        array[
          'not_helpful'::text,
          'helpful'::text,
          'very_helpful'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create table public.session_reviews (
  id uuid not null default gen_random_uuid (),
  session_id uuid not null,
  user_id uuid not null,
  rating text not null,
  feedback text null,
  total_messages integer not null,
  total_steps_rated integer not null,
  thumbs_up_count integer null default 0,
  thumbs_down_count integer null default 0,
  created_at timestamp with time zone null default now(),
  constraint session_reviews_pkey primary key (id),
  constraint session_reviews_session_id_key unique (session_id),
  constraint session_reviews_session_id_fkey foreign KEY (session_id) references diagnostic_sessions (id) on delete CASCADE,
  constraint session_reviews_user_id_fkey foreign KEY (user_id) references users (id) on delete CASCADE,
  constraint session_reviews_rating_check check (
    (
      rating = any (
        array[
          'not_helpful_at_all'::text,
          'not_very_helpful'::text,
          'somewhat_helpful'::text,
          'very_helpful'::text,
          'extremely_helpful'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_session_reviews_session_id on public.session_reviews using btree (session_id) TABLESPACE pg_default;

create index IF not exists idx_session_reviews_user_id on public.session_reviews using btree (user_id) TABLESPACE pg_default;

create index IF not exists idx_session_reviews_rating on public.session_reviews using btree (rating) TABLESPACE pg_default;

create index IF not exists idx_session_reviews_created_at on public.session_reviews using btree (created_at desc) TABLESPACE pg_default;

create view public.shop_tracking_summary as
select
  s.id as shop_id,
  s.name as shop_name,
  s.city,
  s.state,
  s.invite_code_used,
  s.created_at as shop_created_at,
  s.status,
  count(distinct u.id) as user_count,
  u_admin.email as admin_email,
  (u_admin.first_name || ' '::text) || u_admin.last_name as admin_name,
  ic.code_type,
  ic.notes as invite_notes
from
  shops s
  left join users u on s.id = u.shop_id
  left join users u_admin on s.id = u_admin.shop_id
  and u_admin.role = 'admin'::text
  left join invite_codes ic on s.invite_code_id = ic.id
group by
  s.id,
  s.name,
  s.city,
  s.state,
  s.invite_code_used,
  s.created_at,
  s.status,
  u_admin.email,
  u_admin.first_name,
  u_admin.last_name,
  ic.code_type,
  ic.notes
order by
  s.created_at desc;

create table public.shops (
  id uuid not null default extensions.uuid_generate_v4 (),
  name text not null,
  slug text null,
  address text not null,
  city text not null,
  state text not null,
  zip_code text not null,
  country text not null default 'United States'::text,
  phone_number text null,
  email text null,
  website text null,
  invite_code_used text null,
  invite_code_id uuid null,
  settings jsonb null default '{}'::jsonb,
  logo_url text null,
  status text null default 'active'::text,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  constraint shops_pkey primary key (id),
  constraint shops_slug_key unique (slug),
  constraint fk_shops_invite_code foreign KEY (invite_code_id) references invite_codes (id) on delete set null,
  constraint shops_status_check check (
    (
      status = any (
        array[
          'active'::text,
          'inactive'::text,
          'suspended'::text,
          'pending'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_shops_status on public.shops using btree (status) TABLESPACE pg_default;

create index IF not exists idx_shops_invite_code on public.shops using btree (invite_code_used) TABLESPACE pg_default;

create trigger update_shops_updated_at BEFORE
update on shops for EACH row
execute FUNCTION update_updated_at_column ();

create table public.step_ratings (
  id uuid not null default gen_random_uuid (),
  session_id uuid not null,
  user_id uuid not null,
  step_text text not null,
  step_index integer null,
  rating boolean null,
  rated_at timestamp with time zone null default now(),
  constraint step_ratings_pkey primary key (id),
  constraint step_ratings_session_id_step_text_key unique (session_id, step_text),
  constraint step_ratings_session_id_fkey foreign KEY (session_id) references diagnostic_sessions (id) on delete CASCADE,
  constraint step_ratings_user_id_fkey foreign KEY (user_id) references users (id) on delete CASCADE
) TABLESPACE pg_default;

create index IF not exists idx_step_ratings_session_id on public.step_ratings using btree (session_id) TABLESPACE pg_default;

create index IF not exists idx_step_ratings_user_id on public.step_ratings using btree (user_id) TABLESPACE pg_default;

create index IF not exists idx_step_ratings_rating on public.step_ratings using btree (rating) TABLESPACE pg_default
where
  (rating is not null);

create index IF not exists idx_step_ratings_step_text on public.step_ratings using btree (step_text) TABLESPACE pg_default
where
  (rating = true);

create table public.users (
  id uuid not null,
  shop_id uuid not null,
  first_name text not null,
  last_name text not null,
  email text not null,
  phone_number text null,
  role text not null default 'technician'::text,
  department text null,
  permissions jsonb null default '[]'::jsonb,
  settings jsonb null default '{}'::jsonb,
  profile_image_url text null,
  is_active boolean null default true,
  last_login_at timestamp with time zone null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  constraint users_pkey primary key (id),
  constraint users_id_fkey foreign KEY (id) references auth.users (id) on delete CASCADE,
  constraint users_shop_id_fkey foreign KEY (shop_id) references shops (id) on delete CASCADE,
  constraint users_role_check check (
    (
      role = any (
        array[
          'admin'::text,
          'manager'::text,
          'technician'::text
        ]
      )
    )
  )
) TABLESPACE pg_default;

create index IF not exists idx_users_shop_id on public.users using btree (shop_id) TABLESPACE pg_default;

create index IF not exists idx_users_email on public.users using btree (email) TABLESPACE pg_default;

create index IF not exists idx_users_role on public.users using btree (role) TABLESPACE pg_default;

create trigger update_users_updated_at BEFORE
update on users for EACH row
execute FUNCTION update_updated_at_column ();
