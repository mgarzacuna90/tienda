-- Tienda: copia diaria en la base y restauración en tablas vacías. No contiene datos personales.
create table public.tienda_respaldos (
  id bigint generated always as identity primary key,
  creado timestamptz not null default now(),
  datos jsonb not null
);
alter table public.tienda_respaldos enable row level security;  -- sin políticas: las apps no la leen
revoke all on public.tienda_respaldos from anon, authenticated;

create function public.tienda_copia() returns jsonb
language plpgsql set search_path = '' as $$
declare t text; filas jsonb; todo jsonb := '{}';
begin
  foreach t in array array['personas','duenos','ajustes','destinatarios_lista','productos','clientes','compras',
                           'lotes','ventas','compra_items','venta_items','venta_lotes','abonos'] loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from public.%I x', t) into filas;
    todo := todo || jsonb_build_object(t, filas);
  end loop;
  return jsonb_build_object('app', 'tienda', 'fecha', now(), 'tablas', todo);
end $$;

create function public.tienda_guardar_respaldo() returns void
language plpgsql set search_path = '' as $$
begin
  insert into public.tienda_respaldos (datos) values (public.tienda_copia());
  delete from public.tienda_respaldos
   where id not in (select id from public.tienda_respaldos order by id desc limit 30);
end $$;

-- Solo restaura sobre tablas vacías (personas: agrega las que falten). Nunca borra.
-- Uso: select public.tienda_restaurar(datos) from ... ;
create function public.tienda_restaurar(copia jsonb, esquema text default 'public') returns text
language plpgsql set search_path = '' as $$
declare
  t text; n bigint; identidad boolean; resumen text := '';
  tablas text[] := array['personas','duenos','ajustes','destinatarios_lista','productos','clientes','compras',
                         'lotes','ventas','compra_items','venta_items','venta_lotes','abonos'];
begin
  foreach t in array tablas loop
    if copia->'tablas'->t is null then raise exception 'La copia no trae la tabla %', t; end if;
    if t <> 'personas' then
      execute format('select count(*) from %I.%I', esquema, t) into n;
      if n > 0 then raise exception 'La tabla % no está vacía; no se restaura nada', t; end if;
    end if;
  end loop;
  execute format('alter table %I.clientes disable trigger user', esquema);
  foreach t in array tablas loop
    identidad := exists (select 1 from information_schema.columns
      where table_schema = esquema and table_name = t and is_identity = 'YES');
    execute format('insert into %I.%I %s select * from jsonb_populate_recordset(null::public.%I, $1) %s',
      esquema, t, case when identidad then 'overriding system value' else '' end, t,
      case when t = 'personas' then 'on conflict (id) do nothing' else '' end)
      using copia->'tablas'->t;
    get diagnostics n = row_count;
    resumen := resumen || t || ':' || n || ' ';
    if identidad then
      execute format('select setval(pg_get_serial_sequence(%L, ''id''), coalesce(max(id), 0) + 1, false) from %I.%I',
        esquema || '.' || t, esquema, t);
    end if;
  end loop;
  execute format('alter table %I.clientes enable trigger user', esquema);
  return resumen;
end $$;

revoke execute on function public.tienda_copia(), public.tienda_guardar_respaldo(),
  public.tienda_restaurar(jsonb, text) from public, anon, authenticated;

-- Correo de los martes con la copia adjunta. Las claves siguen en Vault.
create or replace function public.enviar_respaldo() returns bigint language plpgsql as $function$
declare clave text; destino text; cuerpo text; adjunto text; solicitud bigint;
begin
  select decrypted_secret into clave from vault.decrypted_secrets where name = 'resend_api_key';
  select decrypted_secret into destino from vault.decrypted_secrets where name = 'correo_respaldo';
  cuerpo := texto_respaldo() || E'\n\nSe adjunta la copia completa de la tienda. Guarda este correo; contiene nombres y teléfonos.';
  adjunto := replace(encode(convert_to(tienda_copia()::text, 'UTF8'), 'base64'), E'\n', '');
  select net.http_post(
    url := 'https://api.resend.com/emails',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || clave),
    body := jsonb_build_object('from', 'Mi tienda <onboarding@resend.dev>', 'to', jsonb_build_array(destino), 'subject', 'Respaldo semanal de la tienda', 'text', cuerpo,
      'attachments', jsonb_build_array(jsonb_build_object('filename', 'tienda-respaldo-' || to_char(now() at time zone 'America/Monterrey', 'YYYY-MM-DD') || '.json', 'content', adjunto))),
    timeout_milliseconds := 15000
  ) into solicitud;
  return solicitud;
end;
$function$;

-- Copia diaria a las 3:00 a. m. (09:00 UTC)
select cron.schedule('respaldo-tienda-diario', '0 9 * * *', 'select public.tienda_guardar_respaldo()');
