-- Read-only project metadata for the notebook. No account or note data.
select jsonb_build_object(
  'columns', (select jsonb_agg(to_jsonb(c)) from (
    select table_name, column_name, data_type, is_nullable, column_default
    from information_schema.columns
    where table_schema = 'public' and table_name in ('courses', 'notes')
    order by table_name, ordinal_position
  ) c),
  'constraints', (select jsonb_agg(jsonb_build_object(
    'table', conrelid::regclass::text, 'definition', pg_get_constraintdef(oid)))
    from pg_constraint where conrelid in (to_regclass('public.courses'), to_regclass('public.notes'))),
  'rls', (select jsonb_object_agg(oid::regclass::text, relrowsecurity)
    from pg_class where oid in (to_regclass('public.courses'), to_regclass('public.notes'),
      to_regclass('storage.objects'))),
  'policies', (select jsonb_agg(to_jsonb(p)) from pg_policies p
    where (schemaname = 'public' and tablename in ('courses', 'notes'))
       or (schemaname = 'storage' and tablename = 'objects')),
  'bucket', (select jsonb_build_object('public', public, 'limit', file_size_limit,
    'types', allowed_mime_types) from storage.buckets where id = 'notebook-images')
) as notebook_configuration;
