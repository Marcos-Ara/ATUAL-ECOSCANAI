-- If a user enrolled a verified MFA factor, require an aal2 JWT to access
-- private account rows and private account/training files. Users who have not
-- enrolled MFA continue to use aal1. Public catalogs and released model files
-- are not affected.
--
-- This is a restrictive policy, so it is ANDed with the existing owner-based
-- policies instead of replacing them.

do $$
declare
  table_name text;
  policy_name text;
  table_has_rls boolean;
  aal_condition text :=
    '(array[(select auth.jwt()->>''aal'')] <@ (select case when count(id) > 0 then array[''aal2''] else array[''aal1'', ''aal2''] end from auth.mfa_factors where user_id = (select auth.uid()) and status = ''verified''))';
begin
  foreach table_name in array array[
    'profiles',
    'perfis',
    'configuracoes_usuario',
    'fato_scan',
    'leituras_scan',
    'fato_scan_deletions',
    'exclusoes_leitura',
    'correcoes_usuario',
    'ecoscan_training_samples',
    'amostras_treinamento',
    'conquistas_usuario',
    'eventos_pontos'
  ] loop
    if to_regclass(format('public.%I', table_name)) is not null then
      select c.relrowsecurity into strict table_has_rls
      from pg_class c
      where c.oid = to_regclass(format('public.%I', table_name));

      if not table_has_rls then
        raise exception 'RLS precisa estar ativo em public.% antes da política MFA.', table_name;
      end if;

      policy_name := 'ecoscan_mfa_' || table_name;
      execute format('drop policy if exists %I on public.%I', policy_name, table_name);
      execute format(
        'create policy %I on public.%I as restrictive for all to authenticated using (%s) with check (%s)',
        policy_name,
        table_name,
        aal_condition,
        aal_condition
      );
    end if;
  end loop;
end
$$;

-- Photos and voluntary training uploads are private user data. Preserve every
-- existing bucket-specific owner rule while adding the MFA requirement.
drop policy if exists ecoscan_mfa_private_storage on storage.objects;
create policy ecoscan_mfa_private_storage
on storage.objects
as restrictive
for all
to authenticated
using (
  bucket_id not in ('ecoscan-account-data', 'ecoscan-training')
  or array[(select auth.jwt()->>'aal')] <@ (
    select case
      when count(id) > 0 then array['aal2']
      else array['aal1', 'aal2']
    end
    from auth.mfa_factors
    where user_id = (select auth.uid()) and status = 'verified'
  )
)
with check (
  bucket_id not in ('ecoscan-account-data', 'ecoscan-training')
  or array[(select auth.jwt()->>'aal')] <@ (
    select case
      when count(id) > 0 then array['aal2']
      else array['aal1', 'aal2']
    end
    from auth.mfa_factors
    where user_id = (select auth.uid()) and status = 'verified'
  )
);
