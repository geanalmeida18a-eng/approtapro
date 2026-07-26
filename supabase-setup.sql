-- ════════════════════════════════════════════════════════════════════
--  MOTORISTA PRO — Estrutura do banco (Supabase / PostgreSQL)
--  Cole TUDO no SQL Editor do Supabase e clique em RUN.
--  As colunas correspondem exatamente ao que o app (index.html) lê/grava.
-- ════════════════════════════════════════════════════════════════════

create extension if not exists "uuid-ossp";

-- ── PERFIS (1:1 com auth.users) ──────────────────────────────────────
create table if not exists public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  nome       text,
  email      text,
  plano      text not null default 'free',   -- free | pro
  criado_em  timestamptz default now()
);

-- ── CONFIGURAÇÕES (1 por usuário) ────────────────────────────────────
create table if not exists public.settings (
  user_id            uuid primary key references auth.users(id) on delete cascade,
  preco_combustivel  numeric(6,3) default 5.89,
  consumo_medio      numeric(5,2) default 11.5,   -- km/l
  modelo_veiculo     text,
  ano_veiculo        text,
  cidade             text,
  moeda              text default 'BRL',
  idioma             text default 'pt-BR',
  tema               text default 'escuro'        -- escuro | claro
);

-- ── METAS (1 por usuário) ────────────────────────────────────────────
create table if not exists public.goals (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  diaria   numeric(10,2) default 350,
  semanal  numeric(10,2) default 2000,
  mensal   numeric(10,2) default 8000
);

-- ── CORRIDAS ─────────────────────────────────────────────────────────
create table if not exists public.trips (
  id             uuid primary key default uuid_generate_v4(),
  user_id        uuid not null references auth.users(id) on delete cascade,
  valor          numeric(10,2) not null,        -- valor recebido
  app            text not null default 'Uber',  -- Uber | 99 | InDrive | Igo | Outro
  distancia      numeric(7,2) default 0,        -- km rodados
  tempo          integer default 0,             -- minutos
  pedagio        numeric(10,2) default 0,
  estacionamento numeric(10,2) default 0,
  gastos         numeric(10,2) default 0,       -- gastos relacionados
  lucro          numeric(10,2),                 -- opcional (calculado no app)
  data           date not null default current_date,
  hora           integer,                       -- 0–23 (insights de horário)
  obs            text,
  criado_em      timestamptz default now()
);
create index if not exists idx_trips_user_data on public.trips(user_id, data);

-- ── ABASTECIMENTOS ───────────────────────────────────────────────────
create table if not exists public.fuel_logs (
  id           uuid primary key default uuid_generate_v4(),
  user_id      uuid not null references auth.users(id) on delete cascade,
  valor        numeric(10,2) not null,
  litros       numeric(7,2) default 0,
  preco_litro  numeric(6,3) default 0,
  posto        text,
  km           integer,                          -- hodômetro (para consumo real)
  data         date not null default current_date,
  criado_em    timestamptz default now()
);
create index if not exists idx_fuel_user_data on public.fuel_logs(user_id, data);

-- ── MANUTENÇÃO ───────────────────────────────────────────────────────
create table if not exists public.maintenance (
  id         uuid primary key default uuid_generate_v4(),
  user_id    uuid not null references auth.users(id) on delete cascade,
  tipo       text not null,   -- Troca de óleo, Filtro, Pneu, Freio, Suspensão, Alinhamento, Balanceamento, Lavagem, Documentação, Seguro, IPVA, Outro
  valor      numeric(10,2) not null,
  data       date not null default current_date,
  obs        text,
  criado_em  timestamptz default now()
);
create index if not exists idx_maint_user_data on public.maintenance(user_id, data);

-- ── DESPESAS (gerais) ────────────────────────────────────────────────
create table if not exists public.expenses (
  id         uuid primary key default uuid_generate_v4(),
  user_id    uuid not null references auth.users(id) on delete cascade,
  categoria  text not null check (categoria in ('combustivel','manutencao','alimentacao','outros')),
  descricao  text,
  valor      numeric(10,2) not null,
  data       date not null default current_date,
  criado_em  timestamptz default now()
);
create index if not exists idx_exp_user_data on public.expenses(user_id, data);

-- ── ALERTAS / LEMBRETES ──────────────────────────────────────────────
create table if not exists public.alerts (
  id          uuid primary key default uuid_generate_v4(),
  user_id     uuid not null references auth.users(id) on delete cascade,
  tipo        text not null,   -- Troca de óleo, IPVA, Seguro, Licenciamento, Revisão, Pneus
  vencimento  date not null,
  feito       boolean default false,
  criado_em   timestamptz default now()
);
create index if not exists idx_alerts_user on public.alerts(user_id, vencimento);

-- ════════════════════════════════════════════════════════════════════
--  ROW LEVEL SECURITY — cada usuário só acessa os próprios dados
-- ════════════════════════════════════════════════════════════════════
alter table public.profiles    enable row level security;
alter table public.settings    enable row level security;
alter table public.goals       enable row level security;
alter table public.trips       enable row level security;
alter table public.fuel_logs   enable row level security;
alter table public.maintenance enable row level security;
alter table public.expenses    enable row level security;
alter table public.alerts      enable row level security;

-- profiles usa a coluna id (é o próprio auth.uid())
drop policy if exists "perfil proprio" on public.profiles;
create policy "perfil proprio" on public.profiles
  for all using (auth.uid() = id) with check (auth.uid() = id);

-- demais tabelas: isolamento por user_id
do $$
declare t text;
begin
  foreach t in array array['settings','goals','trips','fuel_logs','maintenance','expenses','alerts']
  loop
    execute format('drop policy if exists "dados proprios" on public.%I;', t);
    execute format(
      'create policy "dados proprios" on public.%I for all
         using (auth.uid() = user_id) with check (auth.uid() = user_id);', t);
  end loop;
end $$;

-- ════════════════════════════════════════════════════════════════════
--  TRIGGER: ao criar usuário, cria perfil + config + metas + alertas
-- ════════════════════════════════════════════════════════════════════
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, nome, email)
    values (new.id, coalesce(new.raw_user_meta_data->>'nome', 'Motorista'), new.email)
    on conflict (id) do nothing;

  insert into public.settings (user_id) values (new.id) on conflict do nothing;
  insert into public.goals    (user_id) values (new.id) on conflict do nothing;

  insert into public.alerts (user_id, tipo, vencimento) values
    (new.id, 'Troca de óleo', current_date + 30),
    (new.id, 'Revisão',       current_date + 45),
    (new.id, 'IPVA',          current_date + 60),
    (new.id, 'Seguro',        current_date + 90),
    (new.id, 'Licenciamento', current_date + 120);

  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ✅ Pronto. Ative Email/senha em Authentication → Providers.
-- (Opcional) Para o botão Google, ative o provider Google em Authentication.
