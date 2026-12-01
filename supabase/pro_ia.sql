-- Planes (Gratis / Pro / Negocio) y uso de Lumo IA. Ejecuta en Supabase > SQL Editor
-- después de app.sql. Se puede ejecutar varias veces.
--
-- La app solo LEE su plan y su uso. Quien escribe es el servidor (service_role):
-- la función lumo-ai registra cada pregunta y, más adelante, la verificación de
-- Google Play activa o vence el plan. Así nadie se pone Pro desde el celular.

create table if not exists public.subscriptions (
  user_id            uuid primary key references auth.users (id) on delete cascade,
  plan               text not null default 'free' check (plan in ('free', 'pro', 'negocio')),
  -- trialing: 7 días gratis de Pro; active: pagando; canceled: sigue hasta current_period_end
  status             text not null default 'active' check (status in ('trialing', 'active', 'canceled', 'expired')),
  current_period_end timestamptz,
  store_product_id   text,  -- p. ej. lumo_pro_mensual (Google Play)
  updated_at         timestamptz not null default now()
);

create table if not exists public.ai_usage (
  id            bigint generated always as identity primary key,
  user_id       uuid not null references auth.users (id) on delete cascade,
  created_at    timestamptz not null default now(),
  input_tokens  integer not null default 0,
  output_tokens integer not null default 0
);
create index if not exists ai_usage_user_month on public.ai_usage (user_id, created_at);

alter table public.subscriptions enable row level security;
alter table public.ai_usage      enable row level security;

drop policy if exists "dueño lee su plan" on public.subscriptions;
create policy "dueño lee su plan" on public.subscriptions for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "dueño lee su uso" on public.ai_usage;
create policy "dueño lee su uso" on public.ai_usage for select to authenticated
  using (user_id = (select auth.uid()));

grant select on public.subscriptions, public.ai_usage to authenticated;
revoke all on public.subscriptions, public.ai_usage from anon;

-- El plan vigente del usuario que llama, ya resuelto: un Pro vencido cuenta como Gratis.
create or replace function public.my_plan() returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select s.plan from public.subscriptions s
    where s.user_id = (select auth.uid())
      and s.status in ('trialing', 'active', 'canceled')
      and (s.current_period_end is null or s.current_period_end > now())
  ), 'free');
$$;
revoke all on function public.my_plan() from public, anon;
grant execute on function public.my_plan() to authenticated;
