create or replace function public.redeem_access_code(p_code text)
returns table (expires_at timestamptz, access_type text, label text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  normalized_code text;
  selected_code public.access_codes%rowtype;
  new_expiry timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'Bitte zuerst anmelden';
  end if;

  normalized_code := upper(trim(regexp_replace(coalesce(p_code, ''), '\s+', '', 'g')));

  if length(normalized_code) < 6 then
    raise exception 'Der Freischaltcode ist ungültig';
  end if;

  select *
  into selected_code
  from public.access_codes
  where code_hash = pg_catalog.encode(extensions.digest(normalized_code, 'sha256'), 'hex')
  for update;

  if not found
    or not selected_code.is_active
    or (selected_code.valid_from is not null and selected_code.valid_from > now())
    or (selected_code.valid_until is not null and selected_code.valid_until <= now())
    or selected_code.redemption_count >= selected_code.max_redemptions then
    raise exception 'Der Freischaltcode ist ungültig oder nicht mehr verfügbar';
  end if;

  if exists (
    select 1
    from public.access_code_redemptions
    where code_id = selected_code.id
      and user_id = (select auth.uid())
  ) then
    raise exception 'Dieser Freischaltcode wurde für dein Konto bereits verwendet';
  end if;

  new_expiry := public.grant_user_access(
    (select auth.uid()),
    selected_code.duration_days,
    'code',
    'code:' || selected_code.id::text || ':' || (select auth.uid())::text,
    'access-code',
    selected_code.label
  );

  insert into public.access_code_redemptions (code_id, user_id, granted_until)
  values (selected_code.id, (select auth.uid()), new_expiry);

  update public.access_codes
  set redemption_count = redemption_count + 1,
      updated_at = now()
  where id = selected_code.id;

  return query
  select new_expiry, 'code'::text, selected_code.label;
end;
$$;

revoke all on function public.redeem_access_code(text) from public;
grant execute on function public.redeem_access_code(text) to authenticated;
