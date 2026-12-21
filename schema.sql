-- Kenova: databas, behörigheter och fotolagring för Supabase.
-- Kör hela filen en gång i Supabase: SQL Editor > New query > klistra in > Run.

-- 1. En tabell för allt: kunder, projekt, personal, tid, ÄTA, offerter och inställningar.
create table if not exists public.docs (
  col text not null,
  id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (col, id)
);
alter table public.docs enable row level security;
alter table public.docs replica identity full;

-- 2. Hjälpfunktioner: vem är den inloggade, och är den admin?
create or replace function public.kn_email() returns text
language sql stable as $$ select lower(coalesce(auth.jwt() ->> 'email', '')) $$;

create or replace function public.kn_staff_id() returns text
language sql stable security definer set search_path = public as $$
  select id from public.docs
  where col = 'staff' and lower(data ->> 'email') = public.kn_email()
    and coalesce(data ->> 'access', 'anställd') <> 'inaktiv'
  limit 1
$$;

create or replace function public.kn_is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.docs
    where col = 'staff' and lower(data ->> 'email') = public.kn_email()
      and data ->> 'access' = 'admin'
  )
$$;

create or replace function public.kn_no_admin_yet() returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.docs where col = 'staff' and data ->> 'access' = 'admin')
$$;

-- Får den inloggade jobba på projektet (och huset)? Tom lista betyder alla.
-- Har projektet hus måste raden höra till ett hus som personen får jobba i.
create or replace function public.kn_can_work(pid text, hid text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.docs p
    where p.col = 'projects' and p.id = pid
      and (jsonb_array_length(coalesce(p.data -> 'staffIds', '[]'::jsonb)) = 0
           or p.data -> 'staffIds' ? public.kn_staff_id())
      and (jsonb_array_length(coalesce(p.data -> 'houses', '[]'::jsonb)) = 0
           or exists (
             select 1 from jsonb_array_elements(p.data -> 'houses') h
             where h ->> 'id' = hid
               and (jsonb_array_length(coalesce(h -> 'staffIds', '[]'::jsonb)) = 0
                    or h -> 'staffIds' ? public.kn_staff_id())))
  )
$$;

-- 3. Regler. Admin får allt. Anställda ser projekt, personal och ÄTA,
--    bara sina egna tidrader, och får bara ändra egna ofakturerade rader
--    och egna ÄTA som väntar på kund. Kunder, offerter och inställningar är dolda för dem.
drop policy if exists kn_select on public.docs;
create policy kn_select on public.docs for select to authenticated using (
  public.kn_is_admin()
  or (public.kn_staff_id() is not null and (
        col in ('projects', 'staff', 'ata')
        or (col = 'time' and data ->> 'staffId' = public.kn_staff_id())
  ))
);

drop policy if exists kn_insert on public.docs;
create policy kn_insert on public.docs for insert to authenticated with check (
  public.kn_is_admin()
  or (col = 'time' and data ->> 'staffId' = public.kn_staff_id()
      and coalesce((data ->> 'billed')::boolean, false) = false
      and public.kn_can_work(data ->> 'projectId', data ->> 'house'))
  or (col = 'ata' and data ->> 'by' = public.kn_staff_id() and data ->> 'status' = 'väntar'
      and public.kn_can_work(data ->> 'projectId', data ->> 'house'))
  or (col = 'staff' and public.kn_no_admin_yet() and data ->> 'access' = 'admin'
      and lower(data ->> 'email') = public.kn_email())
);

drop policy if exists kn_update on public.docs;
create policy kn_update on public.docs for update to authenticated using (
  public.kn_is_admin()
  or (col = 'time' and data ->> 'staffId' = public.kn_staff_id()
      and coalesce((data ->> 'billed')::boolean, false) = false)
  or (col = 'ata' and data ->> 'by' = public.kn_staff_id() and data ->> 'status' = 'väntar')
) with check (
  public.kn_is_admin()
  or (col = 'time' and data ->> 'staffId' = public.kn_staff_id()
      and coalesce((data ->> 'billed')::boolean, false) = false
      and public.kn_can_work(data ->> 'projectId', data ->> 'house'))
  or (col = 'ata' and data ->> 'by' = public.kn_staff_id() and data ->> 'status' = 'väntar'
      and public.kn_can_work(data ->> 'projectId', data ->> 'house'))
);

drop policy if exists kn_delete on public.docs;
create policy kn_delete on public.docs for delete to authenticated using (
  public.kn_is_admin()
  or (col = 'time' and data ->> 'staffId' = public.kn_staff_id()
      and coalesce((data ->> 'billed')::boolean, false) = false)
  or (col = 'ata' and data ->> 'by' = public.kn_staff_id() and data ->> 'status' = 'väntar')
);

-- 4. Livesynk: ändringar syns direkt för alla som har appen öppen.
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null; end $$;

-- 5. Fotolagring för kvitton och ÄTA-bilder (privat, bara för personal).
insert into storage.buckets (id, name, public)
values ('photos', 'photos', false)
on conflict (id) do nothing;

drop policy if exists kn_photos_read on storage.objects;
create policy kn_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'photos' and public.kn_staff_id() is not null);

drop policy if exists kn_photos_write on storage.objects;
create policy kn_photos_write on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and public.kn_staff_id() is not null);

drop policy if exists kn_photos_delete on storage.objects;
create policy kn_photos_delete on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and public.kn_is_admin());

-- 6. Låter appen fråga om företaget saknar admin (för första inloggningen).
grant execute on function public.kn_no_admin_yet() to authenticated;

-- 7. Logg: inloggningar och alla ändringar. Bara admin kan läsa den.
create table if not exists public.log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  email text,
  action text not null,
  col text,
  doc_id text,
  info text
);
create index if not exists log_at on public.log (at desc);
alter table public.log enable row level security;
grant select, insert on public.log to authenticated;

drop policy if exists kn_log_read on public.log;
create policy kn_log_read on public.log for select to authenticated using (public.kn_is_admin());

-- Appen får bara skriva in-/utloggningar för den som själv är inloggad.
drop policy if exists kn_log_write on public.log;
create policy kn_log_write on public.log for insert to authenticated with check (
  email = public.kn_email() and action in ('login', 'ej_kopplad', 'logout') and col is null
);

-- Ändringar loggas av databasen själv, så de går inte att fuska bort.
create or replace function public.kn_log_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare d jsonb := coalesce(new.data, old.data); r text := coalesce(new.col, old.col);
begin
  insert into public.log (email, action, col, doc_id, info) values (
    public.kn_email(), lower(tg_op), r, coalesce(new.id, old.id),
    left(case
      when r = 'time' then concat_ws(' ', d ->> 'date', d ->> 'qty', d ->> 'kind', nullif(d ->> 'note', ''),
             case when new.data is not null and old.data is not null and (new.data ->> 'billed') is distinct from (old.data ->> 'billed') then '(fakturerad)' end)
      when r = 'ata' then concat_ws(' ', d ->> 'title', d ->> 'amount', d ->> 'status')
      when r = 'quotes' then concat_ws(' ', d ->> 'number', d ->> 'title', d ->> 'status')
      when r = 'settings' then coalesce(new.id, old.id)
      else coalesce(d ->> 'name', d ->> 'title', '')
    end, 200));
  return null;
end $$;

drop trigger if exists kn_log_docs on public.docs;
create trigger kn_log_docs after insert or update or delete on public.docs
  for each row execute function public.kn_log_change();
