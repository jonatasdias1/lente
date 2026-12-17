-- Controle da Lente: banco Postgres (Supabase)
-- Rode este arquivo inteiro uma vez em: Supabase > SQL Editor > New query > Run.
-- Cada usuário só enxerga e altera as próprias linhas (Row Level Security).
-- Pode rodar de novo sem perder dados.

-- ---------- contrato: termos do aluguel e escolhas ----------
create table if not exists public.contrato (
  user_id             uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  lente               text          not null default 'Canon RF 70-200 f/2.8',
  parcela_valor       numeric(10,2) not null default 950    check (parcela_valor > 0),
  parcelas_total      int           not null default 24     check (parcelas_total > 0),
  inicio              date          not null default '2025-04-01' check (extract(day from inicio) = 1),
  parcelas_pagas_antes int          not null default 6      check (parcelas_pagas_antes >= 0),
  primeiro_mes_plano  date          not null default '2026-10-01' check (extract(day from primeiro_mes_plano) = 1),
  mensalidade         numeric(10,2) not null default 2500   check (mensalidade > 0),
  extra_mes           date                   default '2027-04-01' check (extract(day from extra_mes) = 1),
  extra_valor         numeric(10,2) not null default 2100   check (extra_valor >= 0),
  compra_valor        numeric(10,2) not null default 9000   check (compra_valor > 0),
  renovacao_parcelas  int           not null default 12     check (renovacao_parcelas > 0),
  escolha             text check (escolha in ('renovar', 'comprar')),
  atualizado_em       timestamptz   not null default now()
);

-- ---------- pagamentos do plano mensal (um valor por mês) ----------
create table if not exists public.pagamentos (
  user_id       uuid          not null default auth.uid() references auth.users (id) on delete cascade,
  mes           date          not null check (extract(day from mes) = 1),
  valor         numeric(10,2) not null check (valor > 0),
  atualizado_em timestamptz   not null default now(),
  primary key (user_id, mes)
);

-- ---------- dinheiro guardado para comprar a lente ----------
create table if not exists public.reserva_compra (
  id        uuid          primary key default gen_random_uuid(),
  user_id   uuid          not null default auth.uid() references auth.users (id) on delete cascade,
  data      date          not null default current_date,
  valor     numeric(10,2) not null check (valor > 0),
  criado_em timestamptz   not null default now()
);
create index if not exists reserva_compra_user_idx on public.reserva_compra (user_id);

-- ---------- atualizado_em automático ----------
create or replace function public.tocar_atualizado_em() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end $$;

drop trigger if exists contrato_atualizado on public.contrato;
create trigger contrato_atualizado before update on public.contrato
  for each row execute function public.tocar_atualizado_em();
drop trigger if exists pagamentos_atualizado on public.pagamentos;
create trigger pagamentos_atualizado before update on public.pagamentos
  for each row execute function public.tocar_atualizado_em();

-- ---------- acesso: só quem fez login, e só às próprias linhas ----------
alter table public.contrato       enable row level security;
alter table public.pagamentos     enable row level security;
alter table public.reserva_compra enable row level security;

revoke all on public.contrato, public.pagamentos, public.reserva_compra from anon;
grant select, insert, update, delete on public.contrato, public.pagamentos, public.reserva_compra to authenticated;

drop policy if exists "dono do contrato" on public.contrato;
create policy "dono do contrato" on public.contrato for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "dono dos pagamentos" on public.pagamentos;
create policy "dono dos pagamentos" on public.pagamentos for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "dono da reserva" on public.reserva_compra;
create policy "dono da reserva" on public.reserva_compra for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
