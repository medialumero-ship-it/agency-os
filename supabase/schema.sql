-- Agency OS — database setup
-- Run once in Supabase (SQL Editor → New query → paste → Run). Safe to re-run.
--
-- How access works:
--   * Every browser signs in anonymously, then proves who it is with crm_login(role, name, password).
--   * Passwords are stored scrambled (bcrypt) and checked inside the database.
--   * Admin: everything. Editors: the project board, teams, their own login.
--   * Clients: only their own projects. Finance, leads, salaries and logins are admin-only.

create extension if not exists pgcrypto with schema extensions;

-- ───────────── Tables ─────────────
create table if not exists settings (
  id text primary key default 'main',
  split jsonb, point_tiers jsonb, rates jsonb, last_rollover_for text,
  priority_clients jsonb, default_salaries jsonb,
  updated_at timestamptz default now()
);
insert into settings (id) values ('main') on conflict do nothing;

create table if not exists period_settings (
  period text primary key, month_rate jsonb, taka_revenue jsonb, profit_override jsonb,
  profit_note jsonb, notes jsonb, updated_at timestamptz default now()
);
create table if not exists columns (
  id text primary key, label text, type text, admin_only boolean, locked boolean,
  editor_editable boolean, sort_order int, updated_at timestamptz default now()
);
create table if not exists projects (
  id text primary key, period text, raw_file jsonb, editor text, client text,
  revenue jsonb, revenue_gross jsonb, revenue_source text, points jsonb, point_calc jsonb,
  status text, deadline text, frameio jsonb, final_video jsonb, notes jsonb, rolled_from text,
  created_at text, created_by text, custom_fields jsonb, updated_at timestamptz default now()
);
-- an editor can ask the admin to delete one of their rows (e.g. added twice); the admin decides
alter table projects add column if not exists delete_request text;
alter table projects add column if not exists delete_request_at timestamptz;
create table if not exists teams (
  id text primary key, name text, leader text, password text, members jsonb,
  sort_order int, updated_at timestamptz default now()
);
create table if not exists individuals (name text primary key, sort_order int);
create table if not exists editor_accounts (name text primary key, password text);
create table if not exists client_accounts (name text primary key, password text, columns jsonb);
create table if not exists expenses (
  id text primary key, period text, name text, usd jsonb, taka jsonb, bonus jsonb, notes jsonb,
  type text, salary_kind text, created_at text, updated_at timestamptz default now()
);
create table if not exists leads (
  id text primary key, name text, contact text, source text, stage text, next_follow_up text,
  notes jsonb, follow_up_count jsonb, created_at text, last_touch text
);
create table if not exists project_bin (id text primary key, project_data jsonb, deleted_at text, deleted_by text);
create table if not exists expense_bin (id text primary key, expense_data jsonb, period text, deleted_at text);
create table if not exists roster_history (period text primary key, teams jsonb, individuals jsonb, snapshot_at text);
create table if not exists invoices (
  id text primary key, number text, client text, client_email text, status text default 'draft',
  currency text, total numeric, issue_date text, due_date text, data jsonb,
  created_at timestamptz default now(), updated_at timestamptz default now()
);
-- Work log: minutes edited, thumbnails and scripts per person (admin only)
create table if not exists work_log (
  id text primary key, period text, work_date text, person text, role text, qty numeric,
  client text, note text, created_at timestamptz default now()
);
alter table settings add column if not exists work_profile jsonb;
-- Editor pay per project: minutes edited, optional special rate, extra for advanced projects (admin only)
create table if not exists project_pay (
  project_id text primary key, minutes numeric, rate numeric, extra numeric, note text,
  updated_at timestamptz default now()
);
-- Client payments per project: done projects are unpaid until marked paid (admin only)
create table if not exists project_billing (
  project_id text primary key, paid boolean default false, paid_at timestamptz, invoice_id text,
  updated_at timestamptz default now()
);
-- Your business details, payment info and saved client emails for invoices (admin only)
alter table settings add column if not exists invoice_profile jsonb;

-- Minutes edited per project (entered by the editor or admin)
alter table projects add column if not exists minutes numeric;
-- When a project was first sent to the client (Client Review or Done): it counts as unpaid from then on
alter table project_billing add column if not exists billable_at timestamptz;
-- Team logins have a job: video editor, thumbnail designer or scriptwriter (set by admin)
alter table editor_accounts add column if not exists kind text not null default 'editor';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'editor_accounts_kind_known') then
    alter table editor_accounts add constraint editor_accounts_kind_known check (kind in ('editor', 'designer', 'scriptwriter'));
  end if;
end $$;
-- Work submitted by designers/scriptwriters themselves (admin approves it in the Work Log)
alter table work_log add column if not exists title text;
alter table work_log add column if not exists link text;
alter table work_log add column if not exists status text not null default 'approved';
alter table work_log add column if not exists created_by text;
-- Thumbnail and script tasks the admin assigns to designers and scriptwriters
create table if not exists tasks (
  id text primary key, kind text not null, assignee text, title text not null, client text,
  qty numeric not null default 1, deadline text, status text not null default 'Assigned',
  link text, brief text, maker_note text, created_at timestamptz default now(), updated_at timestamptz default now(),
  done_at timestamptz
);
alter table tasks add column if not exists added_by text;   -- null = the admin assigned it, 'self' = they submitted it themselves
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'tasks_safe') then
    alter table tasks add constraint tasks_safe check (
      id ~ '^[A-Za-z0-9_-]{1,100}$' and kind in ('thumbnail', 'script') and qty > 0 and qty <= 500
      and status in ('Assigned', 'In Progress', 'Submitted', 'Needs Changes', 'Done')
      and length(title) between 1 and 200 and (deadline is null or deadline ~ '^\d{4}-\d{2}-\d{2}$')
      and (link is null or (link ~* '^https?://' and length(link) <= 500)));
  end if;
end $$;
-- Monthly goals: feedback events, admin corrections and the goal settings
create table if not exists project_events (
  id bigint generated always as identity primary key, project_id text, editor text, period text,
  kind text not null, at timestamptz default now()
);
create index if not exists project_events_lookup on project_events (period, editor, kind);
create table if not exists goal_adjust (period text not null, editor text not null, feedback_delta int not null default 0,
  primary key (period, editor));
alter table settings add column if not exists goals jsonb;
-- What each client pays: per minute or a flat price per video, in US dollars (admin only)
create table if not exists client_rates (
  client text primary key, mode text not null default 'minute' check (mode in ('minute','flat')),
  rate numeric not null check (rate >= 0), updated_at timestamptz default now()
);
-- Safe formats for anything that reaches the screen (blocks code hidden in IDs or statuses)
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'projects_id_safe') then
    alter table projects add constraint projects_id_safe check (id ~ '^[A-Za-z0-9_-]{1,100}$');
  end if;
  if not exists (select 1 from pg_constraint where conname = 'projects_status_known') then
    alter table projects add constraint projects_status_known check (status is null or status in
      ('Assigned','In Progress','In QC','Client Review','Need Revision','Done'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'projects_minutes_range') then
    alter table projects add constraint projects_minutes_range check (minutes is null or (minutes >= 0 and minutes < 100000));
  end if;
end $$;

-- Private tables (no API access at all)
create table if not exists crm_secrets (key text primary key, value text not null);
create table if not exists crm_sessions (
  uid uuid primary key, role text not null, name text, created_at timestamptz default now()
);
create table if not exists crm_login_attempts (id bigint generated always as identity primary key,
  who text not null, at timestamptz default now());
create index if not exists crm_login_attempts_who on crm_login_attempts (who, at);
-- Scrambled passwords live here, never in a table the app can read
create table if not exists crm_passwords (role text not null, name text not null, hash text not null, primary key (role, name));
-- Browsers that have signed in successfully before (used so a lockout can't shut out the real person)
create table if not exists crm_trusted_devices (uid uuid not null, role text not null, name text not null default '', last_ok timestamptz default now(), primary key (uid, role, name));
alter table crm_login_attempts add column if not exists uid uuid;

-- ───────────── Who is signed in ─────────────
-- A login lasts 30 days, and ends at once if the person's account is removed.
create or replace function crm_role() returns text
language sql stable security definer set search_path = public as $$
  select s.role from crm_sessions s
  where s.uid = auth.uid()
    and s.created_at > now() - case when s.role = 'admin' then interval '7 days' else interval '30 days' end
    and (s.role = 'admin'
      or (s.role = 'editor' and exists (select 1 from editor_accounts a where a.name = s.name))
      or (s.role = 'client' and exists (select 1 from client_accounts a where a.name = s.name)))
$$;
create or replace function crm_name() returns text
language sql stable security definer set search_path = public as
$$ select name from crm_sessions where uid = auth.uid() and crm_role() is not null $$;
create or replace function crm_kind() returns text
language sql stable security definer set search_path = public as $$
  select case when crm_role() = 'editor'
              then coalesce((select a.kind from editor_accounts a where a.name = crm_name()), 'editor') end $$;
create or replace function crm_whoami() returns jsonb
language sql stable security definer set search_path = public as
$$ select case when crm_role() is null then null else jsonb_build_object('role', crm_role(), 'name', crm_name(), 'kind', crm_kind()) end $$;

create or replace function crm_login(p_role text, p_name text, p_pass text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_who text := coalesce(p_role, '') || ':' || lower(coalesce(trim(p_name), ''));
  v_name text;
  v_ok boolean := false;
begin
  if auth.uid() is null then raise exception 'Not connected. Refresh the page.'; end if;
  if p_role not in ('admin', 'editor', 'client') or length(coalesce(p_pass, '')) > 200 then return null; end if;
  -- this browser: 5 wrong tries per 15 minutes
  if (select count(*) from crm_login_attempts where uid = auth.uid() and at > now() - interval '15 minutes') >= 5 then
    raise exception 'Too many wrong tries. Wait 15 minutes and try again.';
  end if;
  -- this account from anywhere: 20 per 15 minutes, unless this browser has signed in to it before
  if (select count(*) from crm_login_attempts where who = v_who and at > now() - interval '15 minutes') >= 20
     and not exists (select 1 from crm_trusted_devices t where t.uid = auth.uid() and t.role = p_role
                     and lower(t.name) = lower(coalesce(trim(p_name), '')) and t.last_ok > now() - interval '90 days') then
    raise exception 'Too many wrong tries on this account. Wait 15 minutes and try again.';
  end if;
  if p_role = 'admin' then
    select true into v_ok from crm_secrets where key = 'admin_pass' and value = crypt(p_pass, value);
  else
    select a.name into v_name
      from (select name from editor_accounts where p_role = 'editor' union all select name from client_accounts where p_role = 'client') a
      join crm_passwords pw on pw.role = p_role and pw.name = a.name
      where lower(a.name) = lower(trim(p_name)) and pw.hash = crypt(p_pass, pw.hash)
      limit 1;
    v_ok := v_name is not null;
  end if;
  if not coalesce(v_ok, false) then
    insert into crm_login_attempts (who, uid) values (v_who, auth.uid());
    return null;
  end if;
  delete from crm_login_attempts where (who = v_who and uid = auth.uid()) or at < now() - interval '1 day';
  insert into crm_trusted_devices (uid, role, name, last_ok) values (auth.uid(), p_role, lower(coalesce(trim(p_name), '')), now())
    on conflict (uid, role, name) do update set last_ok = now();
  insert into crm_sessions (uid, role, name) values (auth.uid(), p_role, v_name)
    on conflict (uid) do update set role = excluded.role, name = excluded.name, created_at = now();
  return jsonb_build_object('role', p_role, 'name', v_name, 'mode', 'full',
    'kind', case when p_role = 'editor' then (select kind from editor_accounts where name = v_name) end);
end $$;

create or replace function crm_logout() returns void
language sql security definer set search_path = public as
$$ delete from crm_sessions where uid = auth.uid() $$;

create or replace function crm_set_admin_password(p_new text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if crm_role() is distinct from 'admin' then raise exception 'Admins only'; end if;
  if length(coalesce(p_new, '')) < 8 then raise exception 'Use at least 8 characters'; end if;
  update crm_secrets set value = crypt(p_new, gen_salt('bf')) where key = 'admin_pass';
  delete from crm_sessions where role = 'admin' and uid <> auth.uid();   -- sign out other admin browsers
end $$;

-- Keep a person's password (and their logins) when the admin renames them
create or replace function crm_rename_login(p_role text, p_old text, p_new text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if crm_role() is distinct from 'admin' then raise exception 'Admins only'; end if;
  delete from crm_passwords where role = p_role and name = p_new and p_new <> p_old;
  update crm_passwords set name = p_new where role = p_role and name = p_old;
  update crm_sessions set name = p_new where role = p_role and name = p_old;
end $$;

-- Settings that editors/clients need: nothing about money, salaries or clients
create or replace function crm_public_settings() returns jsonb
language sql stable security definer set search_path = public as
$$ select case when crm_role() is null then null else '{}'::jsonb end $$;

-- ───────────── Passwords ─────────────
-- Whatever is typed is scrambled into crm_passwords; the account table never keeps it.
create or replace function crm_hash_password() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare r text := case tg_table_name when 'editor_accounts' then 'editor' else 'client' end; h text;
begin
  if new.password is not null and new.password <> '' then
    if new.password ~ '^\$2[aby]\$\d\d\$.{53}$' then h := new.password;
    else
      if length(new.password) < 8 then raise exception 'Password must be at least 8 characters'; end if;
      if length(new.password) > 200 then raise exception 'Password is too long'; end if;
      h := crypt(new.password, gen_salt('bf'));
    end if;
    insert into crm_passwords (role, name, hash) values (r, new.name, h)
      on conflict (role, name) do update set hash = excluded.hash;
    -- a new password signs that person out everywhere else
    delete from crm_sessions where role = r and name = new.name and uid is distinct from auth.uid();
  end if;
  new.password := null;
  return new;
end $$;
drop trigger if exists hash_pw on editor_accounts;
create trigger hash_pw before insert or update on editor_accounts for each row execute function crm_hash_password();
drop trigger if exists hash_pw on client_accounts;
create trigger hash_pw before insert or update on client_accounts for each row execute function crm_hash_password();

create or replace function crm_keep_kind() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if crm_role() is distinct from 'admin' and crm_role() is not null then
    new.kind := case when tg_op = 'UPDATE' then old.kind else 'editor' end;
  end if;
  return new;
end $$;
drop trigger if exists keep_kind on editor_accounts;
create trigger keep_kind before insert or update on editor_accounts for each row execute function crm_keep_kind();

create or replace function crm_forget_account() returns trigger
language plpgsql security definer set search_path = public as $$
declare r text := case tg_table_name when 'editor_accounts' then 'editor' else 'client' end;
begin
  delete from crm_passwords where role = r and name = old.name;
  delete from crm_sessions where role = r and name = old.name;
  delete from crm_trusted_devices where role = r and name = lower(old.name);
  return old;
end $$;
drop trigger if exists forget_account on editor_accounts;
create trigger forget_account after delete on editor_accounts for each row execute function crm_forget_account();
drop trigger if exists forget_account on client_accounts;
create trigger forget_account after delete on client_accounts for each row execute function crm_forget_account();

-- Move any old-style passwords out of the account tables
insert into crm_passwords (role, name, hash) select 'editor', name, password from editor_accounts where password ~ '^\$2' on conflict do nothing;
insert into crm_passwords (role, name, hash) select 'client', name, password from client_accounts where password ~ '^\$2' on conflict do nothing;
update editor_accounts set password = null where password is not null;
update client_accounts set password = null where password is not null;

-- Teams never store a password
create or replace function crm_no_team_password() returns trigger language plpgsql as
$$ begin new.password := null; return new; end $$;
drop trigger if exists no_team_password on teams;
create trigger no_team_password before insert or update on teams for each row execute function crm_no_team_password();
update teams set password = null where password is not null;

-- ───────────── Projects: money and billing ─────────────
-- Editors/clients can't change money, points, minutes (clients) or who a project belongs to
create or replace function crm_guard_project() returns trigger
language plpgsql set search_path = public as $$
declare r text := crm_role(); n text := crm_name();
begin
  if r = 'admin' then return new; end if;
  if tg_op = 'INSERT' then
    new.revenue := null; new.revenue_gross := null; new.revenue_source := null;
    new.points := null; new.point_calc := null;
    if r = 'editor' then new.editor := n; new.client := null; end if;
    if r = 'client' then new.client := n; new.editor := null; new.minutes := null; end if;
  else
    new.revenue := old.revenue; new.revenue_gross := old.revenue_gross; new.revenue_source := old.revenue_source;
    new.points := old.points; new.point_calc := old.point_calc;
    new.editor := old.editor; new.client := old.client; new.period := old.period;
    if r = 'editor' then new.deadline := old.deadline; end if;
    if r = 'client' then new.minutes := old.minutes; new.status := old.status; end if;
  end if;
  return new;
end $$;
drop trigger if exists guard_project on projects;
create trigger guard_project before insert or update on projects for each row execute function crm_guard_project();

-- Revenue fills in from the client's rate (per minute × minutes, or flat), unless typed in by hand.
-- Runs after guard_project (triggers fire in name order). Paid projects keep their amount.
create or replace function crm_set_revenue() returns trigger
language plpgsql security definer set search_path = public as $$
declare cr record;
begin
  if coalesce(new.revenue_source, '') not in ('', 'auto') then return new; end if;
  if tg_op = 'UPDATE' and exists (select 1 from project_billing b where b.project_id = new.id and b.paid) then return new; end if;
  select * into cr from client_rates where lower(client) = lower(coalesce(new.client, ''));
  if not found then
    if new.revenue_source = 'auto' then new.revenue := null; new.revenue_gross := null; new.revenue_source := null; end if;
    return new;
  end if;
  new.revenue := to_jsonb(case when cr.mode = 'flat' then cr.rate else round(coalesce(new.minutes, 0) * cr.rate, 2) end);
  new.revenue_gross := new.revenue;
  new.revenue_source := 'auto';
  return new;
end $$;
drop trigger if exists set_revenue on projects;
create trigger set_revenue before insert or update on projects for each row execute function crm_set_revenue();

-- First time a video goes to the client (Client Review or Done), it starts counting as unpaid
create or replace function crm_mark_billable() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status in ('Client Review', 'Done') then
    insert into project_billing (project_id, billable_at) values (new.id, now())
      on conflict (project_id) do update set billable_at = coalesce(project_billing.billable_at, now());
  end if;
  return null;
end $$;
drop trigger if exists mark_billable on projects;
create trigger mark_billable after insert or update of status on projects for each row execute function crm_mark_billable();

-- Admin sets a client's price; unpaid auto-priced projects for that client update straight away
create or replace function crm_set_client_rate(p_client text, p_mode text, p_rate numeric) returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if crm_role() is distinct from 'admin' then raise exception 'Admins only'; end if;
  if coalesce(trim(p_client), '') = '' then raise exception 'Client name missing'; end if;
  if p_rate is null then
    delete from client_rates where lower(client) = lower(trim(p_client));
  else
    if p_mode not in ('minute', 'flat') or p_rate < 0 then raise exception 'Invalid rate'; end if;
    delete from client_rates where lower(client) = lower(trim(p_client)) and client <> trim(p_client);
    insert into client_rates (client, mode, rate, updated_at) values (trim(p_client), p_mode, p_rate, now())
      on conflict (client) do update set mode = excluded.mode, rate = excluded.rate, updated_at = now();
  end if;
  update projects p set updated_at = now()
    where lower(p.client) = lower(trim(p_client)) and coalesce(p.revenue_source, '') in ('', 'auto')
      and not exists (select 1 from project_billing b where b.project_id = p.id and b.paid);
  get diagnostics n = row_count;
  return n;
end $$;

-- ───────────── Monthly goals ─────────────
-- The agency month is a calendar month (1st to the last day, Bangladesh time), like the rest of the app.
create or replace function crm_period_of(ts timestamptz) returns text language sql stable as $$
  select to_char(ts at time zone 'Asia/Dhaka', 'YYYY-MM') $$;

-- A video that was with the client and comes back to work (anything but Done) = one client feedback.
create or replace function crm_track_feedback() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.status = 'Client Review' and new.status is distinct from 'Client Review' and new.status is distinct from 'Done'
     and new.editor is not null then
    insert into project_events (project_id, editor, period, kind) values (new.id, new.editor, crm_period_of(now()), 'feedback');
  end if;
  return null;
end $$;
drop trigger if exists track_feedback on projects;
create trigger track_feedback after update of status on projects for each row execute function crm_track_feedback();

-- Everything the Goals page shows: names, counts and minutes only (no titles, clients, dates or prices).
create or replace function crm_goal_stats(p_period text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  r text := crm_role(); v_start date; v_end date; v_today date := (now() at time zone 'Asia/Dhaka')::date;
  cfg jsonb; out jsonb;
begin
  if r is null or r not in ('admin', 'editor') or (r = 'editor' and crm_kind() <> 'editor') then return null; end if;
  if p_period !~ '^\d{4}-\d{2}$' then raise exception 'Bad month'; end if;
  v_start := (p_period || '-01')::date; v_end := (v_start + interval '1 month' - interval '1 day')::date;
  select coalesce(goals, '{}'::jsonb) into cfg from settings where id = 'main';
  cfg := jsonb_build_object(
    'feedback', jsonb_build_object('on', coalesce((cfg #>> '{feedback,on}')::boolean, true),
                                   'max', greatest(1, least(50, coalesce(crm_num(cfg #>> '{feedback,max}'), 5)::int)),
                                   'bonus', crm_num(cfg #>> '{feedback,bonus}')),
    'deadline', jsonb_build_object('on', coalesce((cfg #>> '{deadline,on}')::boolean, true), 'bonus', crm_num(cfg #>> '{deadline,bonus}')),
    'minutes',  jsonb_build_object('on', coalesce((cfg #>> '{minutes,on}')::boolean, true),  'bonus', crm_num(cfg #>> '{minutes,bonus}')),
    'min_delivered', greatest(0, least(100, coalesce(crm_num(cfg #>> '{min_delivered}'), 3)::int)));
  with eds as (
    select name from editor_accounts where kind = 'editor'
    union select editor from projects where editor is not null and period = p_period
      and editor not in (select name from editor_accounts where kind <> 'editor')
  ), del as (
    select editor, count(*) n, coalesce(sum(minutes), 0) mins from projects
    where period = p_period and status in ('Client Review', 'Done') and editor is not null group by editor
  ), fb as (
    select editor, count(*) n from project_events where period = p_period and kind = 'feedback' group by editor
  ), dl as (
    select p.editor,
      case when b.billable_at is not null then
             case when (b.billable_at at time zone 'Asia/Dhaka')::date <= p.deadline::date then 'ok' else 'miss' end
           when v_today > p.deadline::date then 'miss' else 'soon' end as st,
      p.deadline::date as d
    from projects p left join project_billing b on b.project_id = p.id
    where p.editor is not null and p.deadline ~ '^\d{4}-\d{2}-\d{2}$' and p.deadline::date between v_start and v_end
  )
  select jsonb_build_object(
    'period', p_period, 'start', v_start, 'end', v_end, 'today', v_today, 'final', v_today > v_end,
    'days_left', greatest(0, v_end - v_today), 'goals', cfg, 'you', case when r = 'editor' then crm_name() end,
    'editors', coalesce(jsonb_agg(jsonb_build_object(
        'name', e.name,
        'delivered', coalesce(del.n, 0),
        'minutes', coalesce(del.mins, 0),
        'feedback', greatest(0, coalesce(fb.n, 0) + coalesce(ga.feedback_delta, 0)),
        'deadlines', coalesce((select jsonb_agg(dl.st order by dl.d) from dl where dl.editor = e.name), '[]'::jsonb)
      ) order by e.name), '[]'::jsonb))
  into out
  from eds e left join del on del.editor = e.name left join fb on fb.editor = e.name
       left join goal_adjust ga on ga.period = p_period and ga.editor = e.name;
  return out;
end $$;

-- ───────────── Designers & scriptwriters: assigned tasks ─────────────
drop function if exists crm_my_work(text);
drop function if exists crm_work_submit(text, numeric, text, text, text);
drop function if exists crm_work_delete(text);

-- A task can only go to a login with the right job; finishing it adds it to the Work Log for pay
create or replace function crm_task_rules() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.assignee is not null and not exists (select 1 from editor_accounts a where a.name = new.assignee
       and a.kind = case new.kind when 'thumbnail' then 'designer' else 'scriptwriter' end) then
    raise exception '% is not a %', new.assignee, case new.kind when 'thumbnail' then 'designer' else 'scriptwriter' end;
  end if;
  if new.status = 'Done' and (tg_op = 'INSERT' or old.status is distinct from 'Done') then new.done_at := now(); end if;
  if new.status <> 'Done' then new.done_at := null; end if;
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists task_rules on tasks;
create trigger task_rules before insert or update on tasks for each row execute function crm_task_rules();

create or replace function crm_task_to_worklog() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then delete from work_log where id = 'task_' || old.id; return old; end if;
  if new.status = 'Done' and new.assignee is not null then
    insert into work_log (id, period, work_date, person, role, qty, client, title, link, note, status, created_by)
    values ('task_' || new.id, crm_period_of(new.done_at), to_char(new.done_at at time zone 'Asia/Dhaka', 'YYYY-MM-DD'), new.assignee,
            case new.kind when 'thumbnail' then 'designer' else 'scriptwriter' end, new.qty, new.client, new.title, new.link,
            new.maker_note, 'approved', 'task')
    on conflict (id) do update set period = excluded.period, work_date = excluded.work_date, person = excluded.person,
      role = excluded.role, qty = excluded.qty, client = excluded.client, title = excluded.title, link = excluded.link,
      note = excluded.note, status = 'approved';
  else
    delete from work_log where id = 'task_' || new.id;
  end if;
  return new;
end $$;
drop trigger if exists task_to_worklog on tasks;
create trigger task_to_worklog after insert or update or delete on tasks for each row execute function crm_task_to_worklog();

-- What a designer/scriptwriter sees: only their own tasks, never the client
create or replace function crm_my_tasks() returns setof jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'kind', t.kind, 'title', t.title, 'qty', t.qty, 'deadline', t.deadline,
                            'status', t.status, 'link', t.link, 'brief', t.brief, 'maker_note', t.maker_note,
                            'created_at', t.created_at, 'done_at', t.done_at, 'added_by', t.added_by)
  from tasks t
  where crm_role() = 'editor' and crm_kind() in ('designer', 'scriptwriter') and t.assignee = crm_name()
    and t.kind = case crm_kind() when 'designer' then 'thumbnail' else 'script' end
    and (t.status <> 'Done' or t.done_at > now() - interval '62 days')
  order by (t.status = 'Done'), t.deadline nulls last, t.created_at $$;

-- What they can change: start it, add the file link and a note, submit it for review (never mark it Done)
create or replace function crm_task_update(p_id text, p_status text, p_link text, p_note text) returns boolean
language plpgsql security definer set search_path = public as $$
declare t tasks;
begin
  if crm_role() is distinct from 'editor' or crm_kind() not in ('designer', 'scriptwriter') then raise exception 'Not allowed'; end if;
  select * into t from tasks where id = p_id and assignee = crm_name();
  if not found then return false; end if;
  if t.status = 'Done' then raise exception 'This task is already approved'; end if;
  if p_status is not null and p_status not in ('In Progress', 'Submitted') then raise exception 'Not allowed'; end if;
  if p_link is not null and trim(p_link) <> '' and (p_link !~* '^https?://' or length(p_link) > 500) then raise exception 'The link must start with https://'; end if;
  if length(coalesce(p_note, '')) > 500 then raise exception 'The note is too long'; end if;
  if p_status = 'Submitted' and coalesce(nullif(trim(p_link), ''), t.link) is null then raise exception 'Add the link to your files before submitting'; end if;
  update tasks set status = coalesce(p_status, status),
    link = case when p_link is null then link else nullif(trim(p_link), '') end,
    maker_note = case when p_note is null then maker_note else nullif(trim(p_note), '') end
  where id = p_id;
  return true;
end $$;

-- Work they finished that the admin didn't assign: they submit it themselves, the admin approves it like any task
create or replace function crm_task_submit_new(p_title text, p_qty numeric, p_link text, p_note text) returns text
language plpgsql security definer set search_path = public as $$
declare me text := crm_name(); v_id text;
begin
  if crm_role() is distinct from 'editor' or crm_kind() not in ('designer', 'scriptwriter') then raise exception 'Not allowed'; end if;
  p_title := trim(coalesce(p_title, '')); p_link := trim(coalesce(p_link, '')); p_note := nullif(trim(coalesce(p_note, '')), '');
  if length(p_title) < 1 or length(p_title) > 200 then raise exception 'Give it a short title'; end if;
  if p_qty is null or p_qty < 1 or p_qty > 500 or p_qty <> trunc(p_qty) then raise exception 'How many? (a whole number, 1 to 500)'; end if;
  if p_link !~* '^https?://' or length(p_link) > 500 then raise exception 'Add the link to your files (it must start with https://)'; end if;
  if length(coalesce(p_note, '')) > 500 then raise exception 'The note is too long'; end if;
  if (select count(*) from tasks where assignee = me and added_by = 'self' and status <> 'Done') >= 40
     or (select count(*) from tasks where assignee = me and added_by = 'self' and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Too many submissions waiting. Ask the admin to review them first';
  end if;
  v_id := 'tks_' || replace(gen_random_uuid()::text, '-', '');
  insert into tasks (id, kind, assignee, title, qty, status, link, maker_note, added_by)
  values (v_id, case crm_kind() when 'designer' then 'thumbnail' else 'script' end, me, p_title, p_qty, 'Submitted', p_link, p_note, 'self');
  return v_id;
end $$;

-- They can take back their own submission until the admin approves it
create or replace function crm_task_withdraw(p_id text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if crm_role() is distinct from 'editor' or crm_kind() not in ('designer', 'scriptwriter') then raise exception 'Not allowed'; end if;
  delete from tasks where id = p_id and assignee = crm_name() and added_by = 'self' and status <> 'Done';
  return found;
end $$;

-- ───────────── Safe helpers ─────────────
create or replace function crm_num(t text) returns numeric language plpgsql immutable as $$
begin return nullif(trim(t), '')::numeric; exception when others then return null; end $$;
-- only custom board columns (col_…) are shown to editors and clients
create or replace function crm_safe_custom(j jsonb) returns jsonb language sql immutable as $$
  select coalesce(jsonb_object_agg(k, v), '{}'::jsonb)
  from jsonb_each(case when jsonb_typeof(j) = 'object' then j else '{}'::jsonb end) e(k, v)
  where k ~ '^col_[A-Za-z0-9_]{1,60}$' $$;
create or replace function crm_merge_custom(old_j jsonb, new_j jsonb) returns jsonb language sql immutable as $$
  select (coalesce(old_j, '{}'::jsonb) - coalesce((select array_agg(k) from jsonb_object_keys(coalesce(old_j, '{}'::jsonb)) k where k ~ '^col_'), '{}'::text[]))
         || crm_safe_custom(new_j) $$;

-- ───────────── Access rules ─────────────
do $$
declare t text;
begin
  foreach t in array array['settings','period_settings','columns','projects','teams','individuals',
    'editor_accounts','client_accounts','expenses','leads','project_bin','expense_bin','roster_history','invoices','work_log',
    'project_pay','project_billing','client_rates','project_events','goal_adjust','tasks','crm_secrets','crm_sessions','crm_login_attempts','crm_passwords','crm_trusted_devices'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists admin_all on %I', t);
    execute format('drop policy if exists staff_read on %I', t);
  end loop;
  -- Admin can do everything on the app tables
  foreach t in array array['settings','period_settings','columns','projects','teams','individuals',
    'editor_accounts','client_accounts','expenses','leads','project_bin','expense_bin','roster_history','invoices','work_log',
    'project_pay','project_billing','client_rates','project_events','goal_adjust','tasks'] loop
    execute format($p$create policy admin_all on %I for all to authenticated
      using (crm_role() = 'admin') with check (crm_role() = 'admin')$p$, t);
  end loop;
  -- Editors can read teams (for the leaderboard); editors and clients can read the board layout
  foreach t in array array['teams','individuals','roster_history'] loop
    execute format($p$create policy staff_read on %I for select to authenticated using (crm_role() = 'editor')$p$, t);
  end loop;
  execute $p$create policy staff_read on columns for select to authenticated using (crm_role() in ('editor','client') and not coalesce(admin_only, false))$p$;
end $$;

-- Projects: editors and clients never touch the table directly.
-- They read through functions that leave out money, minutes rates and other people's details,
-- and save through functions that only accept the fields they're allowed to change.
drop policy if exists editor_read on projects;
drop policy if exists editor_write on projects;
drop policy if exists editor_insert on projects;
drop policy if exists client_read on projects;
drop policy if exists client_write on projects;
drop policy if exists client_insert on projects;

create or replace function crm_editor_projects() returns setof jsonb
language sql stable security definer set search_path = public as $$
  -- their own projects: everything they work with (never client, money or points)
  select (to_jsonb(p) - 'client' - 'revenue' - 'revenue_gross' - 'revenue_source' - 'points' - 'point_calc'
          - 'created_by' - 'custom_fields')
         || jsonb_build_object('custom_fields', crm_safe_custom(p.custom_fields),
              'minutes_locked', exists (select 1 from project_billing b where b.project_id = p.id and b.billable_at is not null),
              'can_delete', p.created_by = 'editor:' || crm_name()
                            and not exists (select 1 from project_billing b where b.project_id = p.id and b.billable_at is not null))
  from projects p where crm_role() = 'editor' and crm_kind() = 'editor' and p.editor = crm_name()
  union all
  -- everyone else's: only what the leaderboard and team view need (no titles, notes, links or dates)
  select jsonb_build_object('id', p.id, 'period', p.period, 'editor', p.editor, 'status', p.status, 'minutes', p.minutes)
  from projects p where crm_role() = 'editor' and crm_kind() = 'editor' and p.editor is distinct from crm_name() $$;

create or replace function crm_editor_save(p_rows jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare r jsonb; me text := crm_name(); v_id text; v_status text; v_min numeric;
begin
  if crm_role() is distinct from 'editor' or crm_kind() <> 'editor' then raise exception 'Editors only'; end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 200 then raise exception 'Bad request'; end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    v_id := r->>'id';
    if v_id is null or v_id !~ '^[A-Za-z0-9_-]{1,100}$' then continue; end if;
    v_status := case when r->>'status' in ('Assigned','In Progress','In QC','Client Review','Need Revision','Done') then r->>'status' end;
    v_min := crm_num(r->>'minutes');
    if v_min is not null and (v_min < 0 or v_min >= 100000) then v_min := null; end if;
    if exists (select 1 from projects where id = v_id) then
      -- only the fields an editor may change, only on their own projects;
      -- minutes lock once the video has gone to the client
      update projects set
        raw_file      = case when r ? 'raw_file'      then r->'raw_file'      else raw_file end,
        status        = coalesce(v_status, status),
        final_video   = case when r ? 'final_video'   then r->'final_video'   else final_video end,
        frameio       = case when r ? 'frameio'       then r->'frameio'       else frameio end,
        notes         = case when r ? 'notes'         then r->'notes'         else notes end,
        custom_fields = case when r ? 'custom_fields' then crm_merge_custom(custom_fields, r->'custom_fields') else custom_fields end,
        minutes       = case when r ? 'minutes' and not exists (select 1 from project_billing b where b.project_id = v_id and b.billable_at is not null)
                             then v_min else minutes end,
        updated_at    = now()
      where id = v_id and editor = me;
    else
      insert into projects (id, period, raw_file, editor, status, final_video, notes, custom_fields, minutes, created_at, created_by)
      values (v_id, case when r->>'period' ~ '^\d{4}-\d{2}$' then r->>'period' end, r->'raw_file', me,
              coalesce(v_status, 'Assigned'), r->'final_video', r->'notes', crm_safe_custom(r->'custom_fields'), v_min,
              now()::text, 'editor:' || me);
    end if;
  end loop;
end $$;

create or replace function crm_editor_delete(p_id text) returns boolean
language plpgsql security definer set search_path = public as $$
declare me text := crm_name(); r projects;
begin
  if crm_role() is distinct from 'editor' or crm_kind() <> 'editor' then raise exception 'Editors only'; end if;
  select * into r from projects where id = p_id and editor = me and created_by = 'editor:' || me
    and not exists (select 1 from project_billing b where b.project_id = p_id and b.billable_at is not null);
  if not found then return false; end if;
  insert into project_bin (id, project_data, deleted_at, deleted_by)
    values (r.id, (to_jsonb(r) - 'id') || jsonb_build_object('custom_fields', r.custom_fields), now()::text, 'editor:' || me)
    on conflict (id) do update set project_data = excluded.project_data, deleted_at = excluded.deleted_at, deleted_by = excluded.deleted_by;
  delete from projects where id = p_id;
  return true;
end $$;

-- Editors can't delete rows the admin added or videos already sent to the client (that would also hide
-- a missed deadline from the Goals), so they ask the admin instead. p_reason null = take the request back.
create or replace function crm_editor_request_delete(p_id text, p_reason text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if crm_role() is distinct from 'editor' or crm_kind() <> 'editor' then raise exception 'Editors only'; end if;
  if length(coalesce(p_reason, '')) > 200 then raise exception 'Please keep the reason short'; end if;
  update projects set
    delete_request = case when p_reason is null then null else coalesce(nullif(trim(p_reason), ''), 'Added by mistake') end,
    delete_request_at = case when p_reason is null then null else now() end
  where id = p_id and editor = crm_name();
  return found;
end $$;

create or replace function crm_client_projects() returns setof jsonb
language sql stable security definer set search_path = public as $$
  select (to_jsonb(p) - 'revenue' - 'revenue_gross' - 'revenue_source' - 'points' - 'point_calc' - 'minutes'
          - 'editor' - 'created_by' - 'custom_fields' - 'final_video' - 'delete_request' - 'delete_request_at')
         || jsonb_build_object('custom_fields', crm_safe_custom(p.custom_fields),
              'final_video', case when p.status in ('Client Review','Need Revision','Done') then p.final_video end)
  from projects p where crm_role() = 'client' and p.client = crm_name() $$;

create or replace function crm_client_save(p_rows jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare r jsonb; me text := crm_name(); v_id text; v_dl text;
begin
  if crm_role() is distinct from 'client' then raise exception 'Clients only'; end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 200 then raise exception 'Bad request'; end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    v_id := r->>'id';
    if v_id is null or v_id !~ '^[A-Za-z0-9_-]{1,100}$' then continue; end if;
    v_dl := case when r->>'deadline' ~ '^\d{4}-\d{2}-\d{2}$' then r->>'deadline' end;
    if exists (select 1 from projects where id = v_id) then
      update projects set
        raw_file      = case when r ? 'raw_file' then r->'raw_file' else raw_file end,
        deadline      = case when r ? 'deadline' then v_dl else deadline end,
        notes         = case when r ? 'notes'    then r->'notes'    else notes end,
        custom_fields = case when r ? 'custom_fields' then crm_merge_custom(custom_fields, r->'custom_fields') else custom_fields end,
        updated_at    = now()
      where id = v_id and client = me;
    else
      insert into projects (id, period, raw_file, client, status, deadline, notes, custom_fields, created_at, created_by)
      values (v_id, case when r->>'period' ~ '^\d{4}-\d{2}$' then r->>'period' end, r->'raw_file', me, 'Assigned', v_dl,
              r->'notes', crm_safe_custom(r->'custom_fields'), now()::text, 'client');
    end if;
  end loop;
end $$;

revoke execute on all functions in schema public from public, anon;
grant execute on function crm_role(), crm_name(), crm_whoami(), crm_login(text,text,text), crm_logout(),
  crm_set_admin_password(text), crm_public_settings(), crm_rename_login(text,text,text), crm_set_client_rate(text,text,numeric),
  crm_editor_projects(), crm_editor_save(jsonb), crm_editor_delete(text), crm_client_projects(), crm_client_save(jsonb),
  crm_goal_stats(text), crm_kind(), crm_my_tasks(), crm_task_update(text,text,text,text),
  crm_task_submit_new(text,numeric,text,text), crm_task_withdraw(text), crm_editor_request_delete(text,text) to authenticated;

-- Own login: an editor/client can see their own account name and change their own password
do $$
declare t text; r text;
begin
  foreach t in array array['editor_accounts','client_accounts'] loop
    r := case t when 'editor_accounts' then 'editor' else 'client' end;
    execute format('drop policy if exists own_account on %I', t);
    execute format('drop policy if exists own_read on %I', t);
    execute format('drop policy if exists own_insert on %I', t);
    execute format('drop policy if exists own_update on %I', t);
    execute format($p$create policy own_read on %I for select to authenticated
      using (crm_role() = %L and name = crm_name())$p$, t, r);
    execute format($p$create policy own_insert on %I for insert to authenticated
      with check (crm_role() = %L and name = crm_name())$p$, t, r);
    execute format($p$create policy own_update on %I for update to authenticated
      using (crm_role() = %L and name = crm_name()) with check (crm_role() = %L and name = crm_name())$p$, t, r, r);
  end loop;
end $$;

-- Table permissions (the rules above then decide which rows each person gets)
grant usage on schema public to authenticated;
grant select, insert, update, delete on settings, period_settings, columns, projects, teams, individuals,
  editor_accounts, client_accounts, expenses, leads, project_bin, expense_bin, roster_history, invoices, work_log,
  project_pay, project_billing, client_rates, project_events, goal_adjust, tasks to authenticated;
revoke all on crm_secrets, crm_sessions, crm_login_attempts, crm_passwords, crm_trusted_devices from authenticated, anon;
-- Logged-out visitors get nothing
revoke all on all tables in schema public from anon;

-- ───────────── Live updates (admin) ─────────────
do $$
declare t text;
begin
  foreach t in array array['projects','columns','expenses','leads','teams','individuals','settings',
    'period_settings','project_bin','expense_bin','tasks'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = t) then
      execute format('alter publication supabase_realtime add table %I', t);
    end if;
  end loop;
  -- account tables are not broadcast
  foreach t in array array['editor_accounts','client_accounts'] loop
    if exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = t) then
      execute format('alter publication supabase_realtime drop table %I', t);
    end if;
  end loop;
end $$;
