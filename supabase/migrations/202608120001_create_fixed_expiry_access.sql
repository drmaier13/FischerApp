create or replace function public.grant_user_access_until(
  p_user_id uuid,
  p_expires_at timestamptz,
  p_access_type text,
  p_source_reference text default null,
  p_granted_by text default null,
  p_note text default null
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_access public.user_access%rowtype;
  existing_grant public.access_grants%rowtype;
  effective_expiry timestamptz;
  remaining_days integer;
begin
  if p_expires_at <= now() or p_expires_at > now() + interval '3660 days' then
    raise exception 'Ungültiges Ablaufdatum';
  end if;

  if p_access_type not in ('legacy', 'paid', 'complimentary', 'code') then
    raise exception 'Ungültige Zugangsart';
  end if;

  if p_source_reference is not null then
    select *
    into existing_grant
    from public.access_grants
    where access_type = p_access_type
      and source_reference = p_source_reference;

    if found then
      return greatest(existing_grant.expires_at, (
        select expires_at from public.user_access where user_id = p_user_id
      ));
    end if;
  end if;

  select *
  into current_access
  from public.user_access
  where user_id = p_user_id
  for update;

  effective_expiry := p_expires_at;
  if found and current_access.revoked_at is null then
    effective_expiry := greatest(effective_expiry, current_access.expires_at);
  end if;

  remaining_days := greatest(1, ceil(extract(epoch from (p_expires_at - now())) / 86400)::integer);

  insert into public.access_grants (
    user_id,
    access_type,
    starts_at,
    expires_at,
    duration_days,
    source_reference,
    granted_by,
    note
  )
  values (
    p_user_id,
    p_access_type,
    now(),
    p_expires_at,
    remaining_days,
    p_source_reference,
    p_granted_by,
    p_note
  );

  insert into public.user_access (
    user_id,
    starts_at,
    expires_at,
    access_type,
    source_reference,
    granted_by,
    note,
    revoked_at,
    updated_at
  )
  values (
    p_user_id,
    now(),
    effective_expiry,
    p_access_type,
    p_source_reference,
    p_granted_by,
    p_note,
    null,
    now()
  )
  on conflict (user_id) do update
  set
    starts_at = least(public.user_access.starts_at, now()),
    expires_at = excluded.expires_at,
    access_type = excluded.access_type,
    source_reference = excluded.source_reference,
    granted_by = excluded.granted_by,
    note = excluded.note,
    revoked_at = null,
    updated_at = now();

  return effective_expiry;
end;
$$;

revoke all on function public.grant_user_access_until(uuid, timestamptz, text, text, text, text) from public;
grant execute on function public.grant_user_access_until(uuid, timestamptz, text, text, text, text) to service_role;
