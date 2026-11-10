-- Prevent points/achievement triggers from recreating rows while auth.users
-- cascades delete the account's private records.

create or replace function public.ecoscan_mark_auth_user_deleting()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_catalog.set_config(
    'ecoscan.deleting_user_id', old.id::text, true
  );
  return old;
end;
$$;
revoke all on function public.ecoscan_mark_auth_user_deleting()
  from public, anon, authenticated;

drop trigger if exists ecoscan_mark_user_deleting on auth.users;
create trigger ecoscan_mark_user_deleting
before delete on auth.users
for each row execute function public.ecoscan_mark_auth_user_deleting();

create or replace function public.ao_alterar_leitura_ecoscan()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if pg_catalog.current_setting('ecoscan.deleting_user_id', true)
      = old.usuario_id::text then
      return old;
    end if;
    perform public.recalcular_dados_usuario_ecoscan(old.usuario_id);
    return old;
  end if;

  if pg_catalog.current_setting('ecoscan.deleting_user_id', true)
    = new.usuario_id::text then
    return new;
  end if;
  perform public.recalcular_dados_usuario_ecoscan(new.usuario_id);
  return new;
end;
$$;
revoke all on function public.ao_alterar_leitura_ecoscan()
  from public, anon, authenticated;

create or replace function public.ao_alterar_exclusao_ecoscan()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if pg_catalog.current_setting('ecoscan.deleting_user_id', true)
      = old.usuario_id::text then
      return old;
    end if;
    perform public.recalcular_dados_usuario_ecoscan(old.usuario_id);
    return old;
  end if;

  if pg_catalog.current_setting('ecoscan.deleting_user_id', true)
    = new.usuario_id::text then
    return new;
  end if;
  perform public.recalcular_dados_usuario_ecoscan(new.usuario_id);
  return new;
end;
$$;
revoke all on function public.ao_alterar_exclusao_ecoscan()
  from public, anon, authenticated;
