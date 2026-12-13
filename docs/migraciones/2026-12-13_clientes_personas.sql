-- Tienda: clientes ligados a la lista compartida de personas (aplicado 2026-12-13)
-- La liga de los registros existentes se hizo aparte; aquí no hay datos personales.
alter table public.clientes add column persona_id uuid unique references public.personas(id);

alter table public.clientes add column activo boolean not null default true;

create or replace view public.saldo_clientes with (security_invoker = true) as
select c.id, c.nombre, c.telefono,
  coalesce((select sum(v.total) from public.ventas v where v.cliente_id = c.id and v.a_credito), 0::numeric)
  - coalesce((select sum(a.monto) from public.abonos a where a.cliente_id = c.id), 0::numeric) as saldo,
  c.activo
from public.clientes c;

create function public.nombre_norm(t text) returns text language sql immutable set search_path = '' as
$$ select trim(regexp_replace(translate(lower(t), 'áéíóúüñ', 'aeiouun'), '\s+', ' ', 'g')) $$;

-- Alta: liga con la persona existente o la crea
create function public.cliente_ligar_persona() returns trigger
language plpgsql security definer set search_path = public as $$
declare p public.personas; c public.clientes;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') and not public.es_dueno() then
    return new;  -- las reglas de acceso rechazan el alta
  end if;
  new.nombre := trim(new.nombre);
  new.telefono := nullif(regexp_replace(coalesce(new.telefono, ''), '\D', '', 'g'), '');
  if new.telefono is not null then
    select * into p from personas where telefono = new.telefono
      order by (nombre_norm(nombre) = nombre_norm(new.nombre)) desc, creado limit 1;
    if found and nombre_norm(p.nombre) <> nombre_norm(new.nombre) then
      raise exception 'Ese teléfono ya es de % en la lista de personas. Escribe ese mismo nombre.', p.nombre;
    end if;
  end if;
  if p.id is null then
    select * into p from personas where nombre_norm(nombre) = nombre_norm(new.nombre)
      order by (telefono is null) desc, creado limit 1;
    if found and new.telefono is not null and p.telefono is not null then
      raise exception '% ya está en la lista de personas con otro teléfono.', p.nombre;
    end if;
  end if;
  if p.id is null then
    insert into personas (nombre, telefono) values (new.nombre, new.telefono) returning * into p;
  end if;
  select * into c from clientes where persona_id = p.id;
  if found then
    if c.activo then raise exception 'Ese cliente ya existe: %.', c.nombre; end if;
    update clientes set activo = true, telefono = coalesce(new.telefono, telefono) where id = c.id;
    return null;  -- se reactiva el anterior con su historial
  end if;
  new.persona_id := p.id;
  new.nombre := p.nombre;
  if new.telefono is null then
    new.telefono := p.telefono;
  elsif p.telefono is null then
    update personas set telefono = new.telefono where id = p.id;
  end if;
  return new;
end $$;

-- Cambios hechos en la tienda pasan a personas
create function public.cliente_actualiza_persona() returns trigger
language plpgsql security definer set search_path = public as $$
declare p public.personas;
begin
  select * into p from personas where id = new.persona_id;
  if not found or (p.nombre = new.nombre and p.telefono is not distinct from new.telefono) then
    return new;
  end if;
  if new.telefono is distinct from p.telefono and new.telefono is not null
     and exists (select 1 from personas where telefono = new.telefono and id <> p.id) then
    raise exception 'Ese teléfono ya es de otra persona.';
  end if;
  update personas set nombre = new.nombre, telefono = new.telefono where id = p.id;
  return new;
end $$;

-- Cambios hechos en personas pasan a la tienda
create function public.persona_actualiza_cliente() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update clientes set nombre = new.nombre, telefono = new.telefono
   where persona_id = new.id and (nombre, telefono) is distinct from (new.nombre, new.telefono);
  return new;
end $$;

-- Eliminar = desactivar
create function public.cliente_desactivar() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update clientes set activo = false where id = old.id;
  return null;
end $$;

revoke execute on function public.cliente_ligar_persona(), public.cliente_actualiza_persona(),
  public.persona_actualiza_cliente(), public.cliente_desactivar() from public, anon, authenticated;

create trigger trg_cliente_alta before insert on public.clientes
  for each row execute function public.cliente_ligar_persona();
create trigger trg_cliente_cambio after update of nombre, telefono on public.clientes
  for each row execute function public.cliente_actualiza_persona();
create trigger trg_persona_cambio after update of nombre, telefono on public.personas
  for each row execute function public.persona_actualiza_cliente();
create trigger trg_cliente_baja before delete on public.clientes
  for each row execute function public.cliente_desactivar();
