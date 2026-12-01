-- Tablas que sincroniza la app Lumo. Ejecuta este archivo en Supabase > SQL Editor
-- (en el mismo proyecto que usa la web; no choca con supabase/web.sql de cuadra-landing).
--
-- Cada fila pertenece a un usuario (owner_id). RLS hace que cada quien solo vea y
-- escriba lo suyo. El celular manda updated_at con su reloj; server_updated_at lo pone
-- el servidor y es lo que usa la app para pedir "lo nuevo desde la última vez".
-- Se puede ejecutar varias veces sin romper nada.

create or replace function public.lumo_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
  -- Gana el cambio más reciente: un celular que sube una edición más vieja que la
  -- guardada no la pisa: la fila queda como está.
  if tg_op = 'UPDATE' then
    if new.updated_at < old.updated_at then
      return null;
    end if;
    new.owner_id := old.owner_id; -- una fila nunca cambia de dueño
  end if;
  new.server_updated_at := clock_timestamp();
  return new;
end $$;

-- ---------- Tablas ----------

create table if not exists public.products (
  id                uuid primary key,
  owner_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name              text not null check (char_length(name) between 1 and 80),
  category          text not null default 'General',
  price_cents       integer not null,
  cost_cents        integer not null default 0,
  stock             integer not null default 0,
  min_stock         integer not null default 5,
  barcode           text,
  created_at        timestamptz not null,
  updated_at        timestamptz not null,
  deleted_at        timestamptz,
  server_updated_at timestamptz not null default clock_timestamp()
);

create table if not exists public.customers (
  id                uuid primary key,
  owner_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name              text not null check (char_length(name) between 1 and 80),
  phone             text,
  created_at        timestamptz not null,
  updated_at        timestamptz not null,
  deleted_at        timestamptz,
  server_updated_at timestamptz not null default clock_timestamp()
);

create table if not exists public.sales (
  id                uuid primary key,
  owner_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  number            integer not null,
  total_cents       integer not null,
  profit_cents      integer not null,
  method            text not null check (method in ('efectivo', 'yape', 'plin', 'tarjeta', 'fiado')),
  customer_id       uuid,
  created_at        timestamptz not null,
  updated_at        timestamptz not null,
  deleted_at        timestamptz,
  server_updated_at timestamptz not null default clock_timestamp()
);

create table if not exists public.sale_items (
  id                uuid primary key,
  owner_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  sale_id           uuid not null,
  product_id        uuid not null,
  product_name      text not null,
  quantity          integer not null,
  price_cents       integer not null,
  cost_cents        integer not null,
  created_at        timestamptz not null,
  updated_at        timestamptz not null,
  deleted_at        timestamptz,
  server_updated_at timestamptz not null default clock_timestamp()
);

create table if not exists public.credit_payments (
  id                uuid primary key,
  owner_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  customer_id       uuid not null,
  amount_cents      integer not null,
  method            text not null check (method in ('efectivo', 'yape', 'plin', 'tarjeta', 'fiado')),
  created_at        timestamptz not null,
  updated_at        timestamptz not null,
  deleted_at        timestamptz,
  server_updated_at timestamptz not null default clock_timestamp()
);

-- ---------- Índices, triggers y RLS (igual para las 5 tablas) ----------

do $$
declare t text;
begin
  foreach t in array array['products', 'customers', 'sales', 'sale_items', 'credit_payments'] loop
    execute format('create index if not exists %1$s_owner_pull on public.%1$I (owner_id, server_updated_at)', t);

    execute format('drop trigger if exists %1$s_touch on public.%1$I', t);
    execute format('create trigger %1$s_touch before insert or update on public.%1$I
                    for each row execute function public.lumo_touch()', t);

    execute format('alter table public.%I enable row level security', t);

    execute format('drop policy if exists "dueño lee" on public.%I', t);
    execute format('create policy "dueño lee" on public.%I for select to authenticated
                    using (owner_id = (select auth.uid()))', t);

    execute format('drop policy if exists "dueño crea" on public.%I', t);
    execute format('create policy "dueño crea" on public.%I for insert to authenticated
                    with check (owner_id = (select auth.uid()))', t);

    execute format('drop policy if exists "dueño edita" on public.%I', t);
    execute format('create policy "dueño edita" on public.%I for update to authenticated
                    using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()))', t);

    -- Sin política de DELETE: la app borra con deleted_at para que el borrado llegue a los demás celulares.
    execute format('grant select, insert, update on public.%I to authenticated', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;
