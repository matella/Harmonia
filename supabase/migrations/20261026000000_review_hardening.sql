-- Code-review hardening of the sharing server:
--  1. Drop direct member INSERT on key_envelopes (all valid writes go through checked RPCs)
--     and enforce epoch >= 1 and 80-byte sealed-box length on key_envelopes.
--  2. Fix finish_join() so it accepts an explicit target_epoch, sets signer_device_id, and
--     never overwrites a post-rotation envelope (ON CONFLICT DO NOTHING).
--  3. Fix rotate_unlimited() and seal_missing() to lock spaces FOR UPDATE first, check
--     NOT FOUND / IS DISTINCT FROM, and re-check caller/target membership under the lock.
--  4. Enforce max 2 persons per space in approve_invite() (PARTNER_SYNC.md §1).
--  5. Fix records trigger ordering and quota accounting: run membership, epoch, clock-skew,
--     stale-version, purged, and advisory-lock checks BEFORE rate limits and record_bytes,
--     cap purge ciphertexts at 256 bytes, and allow the deleted grace only when moving an
--     existing live row to trash.
--  6. Lock rows and validate secret length in rebind_device(); check box_public_key on
--     register_device() retry; pin search_path on SECURITY INVOKER functions; explicit grants
--     and default privilege revocations for authenticated; add missing indexes; extend
--     operator cleanup for partial blobs, expired invites and stale rate_counters.

-- 1. Key envelopes --------------------------------------------------------------------

drop policy if exists envelopes_own_insert on public.key_envelopes;

alter table public.key_envelopes
  add constraint key_envelopes_epoch_check check (epoch >= 1),
  add constraint key_envelopes_sealed_length_check check (length(sealed) = 80);

-- 2. finish_join ----------------------------------------------------------------------

drop function public.finish_join(uuid, bytea, bytea);

create function public.finish_join(
  invite uuid,
  sealed_key bytea,
  signature bytea default null,
  target_epoch integer default null
)
returns void
language plpgsql security definer set search_path = public as $$
declare
  device uuid := current_device_id();
  row invites%rowtype;
  target uuid;
  current_epoch integer;
  store_epoch integer;
begin
  if device is null then raise exception 'unknown device'; end if;
  select * into row from invites i where i.id = invite for update;
  if not found or row.joiner_device_id is distinct from device or row.approved_at is null then
    raise exception 'invite unavailable';
  end if;
  select s.id, s.epoch into target, current_epoch from spaces s where s.id = row.space_id for share;
  if not found then raise exception 'invite unavailable'; end if;
  store_epoch := coalesce(target_epoch, current_epoch);
  if store_epoch < 1 or store_epoch > current_epoch then raise exception 'epoch changed'; end if;
  insert into key_envelopes (space_id, epoch, device_id, sealed, signature, signer_device_id)
    values (target, store_epoch, device, sealed_key, finish_join.signature, device)
    on conflict (space_id, epoch, device_id) where device_id is not null do nothing;
  update invites set envelope = null where id = invite;
end
$$;

revoke all on function public.finish_join(uuid, bytea, bytea, integer) from public, anon;
grant execute on function public.finish_join(uuid, bytea, bytea, integer) to authenticated;

-- 3. rotate_unlimited & seal_missing --------------------------------------------------

create or replace function public.rotate_unlimited(
  target uuid,
  expected_epoch integer,
  envelopes jsonb,
  recovery_envelopes jsonb default '[]'::jsonb,
  new_lookup_hash bytea default null,
  new_public_key_hash bytea default null
)
returns integer
language plpgsql security definer set search_path = public as $$
declare
  caller uuid := current_device_id();
  me devices%rowtype;
  space uuid;
  current_epoch integer;
  next_epoch integer;
  item jsonb;
begin
  if caller is null then raise exception 'not a member'; end if;
  if (new_lookup_hash is null) <> (new_public_key_hash is null) then raise exception 'not allowed'; end if;
  select * into me from devices d where d.id = caller;
  space := me.space_id;
  if not found or space is null or me.revoked_at is not null then raise exception 'not a member'; end if;

  select s.epoch into current_epoch from spaces s where s.id = space for update;
  if not found or current_epoch is distinct from expected_epoch then raise exception 'epoch changed'; end if;

  -- Re-check caller and target under the space lock in case of a concurrent rotation or dissolve.
  select * into me from devices d where d.id = caller and d.space_id = space and d.revoked_at is null;
  if not found then raise exception 'not a member'; end if;
  if target is not null and not exists (
    select 1 from devices d where d.id = target and d.space_id = space and d.revoked_at is null
  ) then
    raise exception 'target not in space';
  end if;

  if target is not null then update devices set revoked_at = now() where id = target; end if;
  next_epoch := current_epoch + 1;
  update spaces set epoch = next_epoch where id = space;

  for item in select * from jsonb_array_elements(coalesce(envelopes, '[]'::jsonb)) loop
    if not exists (
      select 1 from devices d
      where d.id = (item->>'device_id')::uuid and d.space_id = space and d.revoked_at is null
    ) then
      raise exception 'unknown recipient';
    end if;
    insert into key_envelopes (space_id, epoch, device_id, sealed, signature, signer_device_id)
      values (space, next_epoch, (item->>'device_id')::uuid, decode(item->>'sealed', 'base64'),
              decode(item->>'signature', 'base64'), caller);
  end loop;

  if new_lookup_hash is not null then
    insert into recovery_lookups (space_id, person_id, lookup_hash, public_key_hash)
      values (space, me.person_id, new_lookup_hash, new_public_key_hash)
      on conflict (space_id, person_id) do update
        set lookup_hash = excluded.lookup_hash, public_key_hash = excluded.public_key_hash, updated_at = now();
    delete from key_envelopes e where e.space_id = space and e.recovery_person_id = me.person_id;
    perform store_recovery_envelopes(
      space, caller,
      (select coalesce(jsonb_agg(i), '[]'::jsonb) from jsonb_array_elements(recovery_envelopes) i
        where (i->>'person_id')::uuid = me.person_id),
      1, next_epoch, me.person_id);
    perform store_recovery_envelopes(
      space, caller,
      (select coalesce(jsonb_agg(i), '[]'::jsonb) from jsonb_array_elements(recovery_envelopes) i
        where (i->>'person_id')::uuid <> me.person_id),
      next_epoch, next_epoch, null);
  else
    perform store_recovery_envelopes(space, caller, recovery_envelopes, next_epoch, next_epoch, null);
  end if;
  return next_epoch;
end
$$;

create or replace function public.seal_missing(target_epoch integer, envelopes jsonb)
returns void
language plpgsql security definer set search_path = public as $$
declare
  caller uuid := current_device_id();
  space uuid := (select d.space_id from devices d where d.id = current_device_id());
  current_epoch integer;
  item jsonb;
begin
  if caller is null or space is null then raise exception 'not a member'; end if;
  select s.epoch into current_epoch from spaces s where s.id = space for share;
  if not found or current_epoch is distinct from target_epoch then raise exception 'epoch changed'; end if;
  for item in select * from jsonb_array_elements(coalesce(envelopes, '[]'::jsonb)) loop
    if not exists (
      select 1 from devices d
      where d.id = (item->>'device_id')::uuid and d.space_id = space and d.revoked_at is null
    ) then
      raise exception 'unknown device';
    end if;
    insert into key_envelopes (space_id, epoch, device_id, sealed, signature, signer_device_id)
      values (space, target_epoch, (item->>'device_id')::uuid, decode(item->>'sealed', 'base64'),
              decode(item->>'signature', 'base64'), caller)
      on conflict (space_id, epoch, device_id) where device_id is not null do nothing;
  end loop;
end
$$;

-- 4. approve_invite: max 2 persons per space ------------------------------------------

create or replace function public.approve_invite(invite uuid, as_person uuid default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  row invites%rowtype;
  person uuid;
begin
  select * into row from invites i where i.id = invite for update;
  if not found or not is_space_member(row.space_id) then raise exception 'not allowed'; end if;
  if row.approved_at is not null then
    return (select d.person_id from devices d where d.id = row.joiner_device_id);
  end if;
  if row.joiner_device_id is null or row.expires_at <= now() then raise exception 'invite not ready'; end if;
  perform 1 from spaces s where s.id = row.space_id for update;
  if as_person is not null then
    if as_person is distinct from (select d.person_id from devices d where d.id = current_device_id()) then
      raise exception 'not allowed';
    end if;
    person := as_person;
  else
    if (select count(*) from persons p where p.space_id = row.space_id) >= 2 then
      raise exception 'space full';
    end if;
    person := row.joiner_person_id;
    insert into persons (id, space_id) values (person, row.space_id);
  end if;
  update devices set space_id = row.space_id, person_id = person
    where id = row.joiner_device_id and space_id is null;
  if not found then raise exception 'invite not ready'; end if;
  update invites set approved_at = now() where id = invite;
  return person;
end
$$;

-- 5. register_device & rebind_device --------------------------------------------------

create or replace function public.register_device(
  sign_key bytea, box_key bytea, device_platform text, credential bytea
)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  caller uuid := auth.uid();
  existing devices%rowtype;
  device uuid;
begin
  if caller is null then raise exception 'not signed in'; end if;
  if credential is null or length(credential) <> 32 then raise exception 'invalid credential'; end if;
  select * into existing from devices d where d.auth_user_id = caller for update;
  if found then
    if existing.sign_public_key <> sign_key
       or existing.box_public_key <> box_key
       or existing.revoked_at is not null then
      raise exception 'already registered';
    end if;
    update device_credentials set rebind_hash = credential, updated_at = now() where device_id = existing.id;
    return existing.id;
  end if;
  insert into devices (auth_user_id, sign_public_key, box_public_key, platform)
    values (caller, sign_key, box_key, device_platform)
    returning id into device;
  insert into device_credentials (device_id, rebind_hash) values (device, credential);
  return device;
end
$$;

create or replace function public.rebind_device(device uuid, secret bytea, next_credential bytea)
returns void
language plpgsql security definer set search_path = public as $$
declare
  caller uuid := auth.uid();
  cred bytea;
  revoked timestamptz;
begin
  if caller is null then raise exception 'not signed in'; end if;
  if next_credential is null or length(next_credential) <> 32 then raise exception 'invalid credential'; end if;
  if secret is null or length(secret) <> 32 then raise exception 'not allowed'; end if;
  select c.rebind_hash, d.revoked_at into cred, revoked
    from device_credentials c join devices d on d.id = c.device_id
    where c.device_id = rebind_device.device
    for update of c, d;
  if not found or revoked is not null or cred <> sha256(secret) then
    raise exception 'not allowed';
  end if;
  if exists (select 1 from devices d where d.auth_user_id = caller and d.id <> rebind_device.device) then
    raise exception 'already registered';
  end if;
  update devices set auth_user_id = caller, last_seen_at = now() where id = rebind_device.device;
  update device_credentials set rebind_hash = next_credential, updated_at = now()
    where device_id = rebind_device.device;
end
$$;

-- 6. Records trigger ordering, quota checks & search_path -----------------------------

create or replace function public.records_version_too_far_ahead(version text) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select split_part(version, '-', 1)::bigint > (extract(epoch from now()) * 1000)::bigint + 86400000
$$;

create or replace function public.records_assign_seq() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if public.records_version_too_far_ahead(new.version)
     or new.epoch is distinct from (select s.epoch from public.spaces s where s.id = new.space_id) then
    return null; -- skip this write (also skips non-members, who cannot see spaces.epoch)
  end if;
  perform pg_advisory_xact_lock(hashtextextended('harmonia.records:' || new.space_id::text, 0));
  new.seq := nextval(pg_get_serial_sequence('public.records', 'seq'));
  return new;
end
$$;

create or replace function public.records_keep_newest() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.space_id <> old.space_id or new.record_type <> old.record_type or new.record_id <> old.record_id then
    raise exception 'record identity is immutable';
  end if;
  if new.version <= old.version or public.records_version_too_far_ahead(new.version)
     or new.epoch is distinct from (select s.epoch from public.spaces s where s.id = new.space_id) then
    return null; -- skip this write
  end if;
  perform pg_advisory_xact_lock(hashtextextended('harmonia.records:' || new.space_id::text, 0));
  new.seq := nextval(pg_get_serial_sequence('public.records', 'seq'));
  return new;
end
$$;

create or replace function public.records_limits() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  stored bigint;
  was_deleted boolean;
  added bigint;
begin
  if length(new.nonce) <> 24 or length(new.ciphertext) > 65536 then
    raise exception 'record too large';
  end if;
  if new.record_type = 'purge' and length(new.ciphertext) > 256 then
    raise exception 'record too large';
  end if;
  if tg_op = 'UPDATE' then
    stored := length(old.ciphertext);
    was_deleted := old.deleted;
  else
    select length(r.ciphertext), r.deleted into stored, was_deleted from records r
      where r.space_id = new.space_id and r.record_type = new.record_type and r.record_id = new.record_id;
  end if;
  if tg_op = 'UPDATE' or stored is null then perform take_rate('record', 20000, 3600); end if;
  added := length(new.ciphertext) - coalesce(stored, 0);
  -- What frees room must always get through, even in a full space: a small purge record,
  -- or transitioning an existing live record into the trash (a tombstone barely grows).
  if new.record_type = 'purge' or (was_deleted is false and new.deleted and added <= 1024) then
    return new;
  end if;
  if added > 0 and (select s.record_bytes from spaces s where s.id = new.space_id) + added
       > (select st.record_bytes_per_space from storage_settings st where st.id = 1) then
    raise exception 'space full';
  end if;
  return new;
end
$$;

-- Re-order BEFORE triggers so skipped writes (non-member, wrong epoch, far-future, stale
-- version, purged, wrong recovery/nudge owner) stop BEFORE burning rate limits or hitting
-- space-full checks, and so space-full checks run AFTER the per-space advisory lock.
drop trigger records_a_limits on public.records;
drop trigger records_a_nudge on public.records;
create trigger records_z_limits before insert or update on public.records
  for each row execute function public.records_limits();
create trigger records_z_nudge before insert or update on public.records
  for each row execute function public.records_nudge();

-- 7. Grants & default privileges ------------------------------------------------------

grant execute on function public.current_device_id(), public.is_space_member(uuid) to authenticated;
alter default privileges in schema public revoke execute on functions from authenticated;

-- 8. Indexes --------------------------------------------------------------------------

create index if not exists devices_space_idx on public.devices (space_id) where space_id is not null;
create index if not exists key_envelopes_device_idx on public.key_envelopes (device_id) where device_id is not null;
create index if not exists blobs_created_at_idx on public.blobs (created_at);
create index if not exists invites_space_idx on public.invites (space_id);
create index if not exists invites_expires_at_idx on public.invites (expires_at);

-- 9. Operator cleanup: partial blobs, expired invites & stale rate counters -----------

create or replace function public.release_stale_reservations(older_than interval default interval '1 day')
returns integer
language plpgsql security definer set search_path = public as $$
declare
  released integer;
begin
  -- Release reservations older than older_than that never finished uploading all parts
  -- (0 parts or partial upload from a lost/crashed device). Remaining orphan parts are
  -- then deleted by orphan_photo_parts() on the next cleanup pass.
  delete from blobs b
  where b.created_at < now() - older_than
    and (
      select count(*) from storage.objects o
      where o.bucket_id = 'photos' and o.name like b.space_id::text || '/' || b.id::text || '/%'
    ) < b.parts;
  get diagnostics released = row_count;
  return released;
end
$$;

create function public.cleanup_expired_metadata(older_than interval default interval '2 days')
returns table (expired_invites integer, old_rate_counters integer)
language plpgsql security definer set search_path = public as $$
declare
  inv integer;
  rc integer;
begin
  delete from invites where expires_at < now() - older_than;
  get diagnostics inv = row_count;
  delete from rate_counters where window_start < now() - older_than;
  get diagnostics rc = row_count;
  return query select inv, rc;
end
$$;

revoke all on function public.cleanup_expired_metadata(interval) from public, anon, authenticated;
grant execute on function public.cleanup_expired_metadata(interval) to service_role;
