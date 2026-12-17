-- Controle financeiro: pessoas, itens (empréstimo ou aluguel) e o controle de pagamento de cada item.
-- Rode uma vez em: Supabase > SQL Editor > New query > Run. Pode rodar de novo sem perder dados.
-- Precisa do banco.sql já aplicado. No fim, leva para cá o aluguel da lente (e empréstimos da versão anterior, se houver).

-- ---------- pessoas ----------
create table if not exists public.pessoas (
  id            uuid        primary key default gen_random_uuid(),
  user_id       uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  nome          text        not null check (length(btrim(nome)) between 1 and 80),
  contato       text        check (length(contato) <= 120),
  observacao    text        check (length(observacao) <= 500),
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index if not exists pessoas_user_idx on public.pessoas (user_id);

-- ---------- itens: cada empréstimo ou aluguel de uma pessoa ----------
create table if not exists public.itens (
  id               uuid          primary key default gen_random_uuid(),
  user_id          uuid          not null default auth.uid() references auth.users (id) on delete cascade,
  pessoa_id        uuid          not null references public.pessoas (id) on delete cascade,
  tipo             text          not null check (tipo in ('emprestimo', 'venda', 'aluguel')),
  descricao        text          not null check (length(btrim(descricao)) between 1 and 120),
  inicio           date          not null default current_date,   -- data do empréstimo ou início do aluguel
  mensalidade      numeric(12,2) check (mensalidade > 0),          -- aluguel: valor de cada mês
  compra_valor     numeric(12,2) check (compra_valor > 0),         -- aluguel: opção de compra no fim (opcional)
  renovacao_meses  int           check (renovacao_meses > 0),      -- aluguel: meses de uma renovação (opcional)
  escolha          text          check (escolha in ('renovar', 'comprar')),
  observacao       text          check (length(observacao) <= 500),
  criado_em        timestamptz   not null default now(),
  atualizado_em    timestamptz   not null default now()
);
create index if not exists itens_user_idx on public.itens (user_id);
create index if not exists itens_pessoa_idx on public.itens (pessoa_id);

-- ---------- parcelas: o cronograma de cada item (previsto e pago por mês) ----------
create table if not exists public.parcelas (
  id            uuid          primary key default gen_random_uuid(),
  user_id       uuid          not null default auth.uid() references auth.users (id) on delete cascade,
  item_id       uuid          not null references public.itens (id) on delete cascade,
  mes           date          not null check (extract(day from mes) = 1),
  previsto      numeric(12,2) not null default 0 check (previsto >= 0),
  pago          numeric(12,2) not null default 0 check (pago >= 0),
  rotulo        text          check (length(rotulo) <= 80),
  atualizado_em timestamptz   not null default now(),
  unique (item_id, mes)
);
create index if not exists parcelas_user_idx on public.parcelas (user_id);

-- ---------- reservas: dinheiro guardado para a opção de compra de um aluguel ----------
create table if not exists public.reservas (
  id        uuid          primary key default gen_random_uuid(),
  user_id   uuid          not null default auth.uid() references auth.users (id) on delete cascade,
  item_id   uuid          not null references public.itens (id) on delete cascade,
  data      date          not null default current_date,
  valor     numeric(12,2) not null check (valor > 0),
  criado_em timestamptz   not null default now()
);
create index if not exists reservas_item_idx on public.reservas (item_id);

-- ---------- atualizado_em automático ----------
create or replace function public.tocar_atualizado_em() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end $$;
drop trigger if exists pessoas_atualizado on public.pessoas;
create trigger pessoas_atualizado before update on public.pessoas for each row execute function public.tocar_atualizado_em();
drop trigger if exists itens_atualizado on public.itens;
create trigger itens_atualizado before update on public.itens for each row execute function public.tocar_atualizado_em();
drop trigger if exists parcelas_atualizado on public.parcelas;
create trigger parcelas_atualizado before update on public.parcelas for each row execute function public.tocar_atualizado_em();

-- ---------- acesso: só quem fez login, e só às próprias linhas ----------
alter table public.pessoas  enable row level security;
alter table public.itens    enable row level security;
alter table public.parcelas enable row level security;
alter table public.reservas enable row level security;
revoke all on public.pessoas, public.itens, public.parcelas, public.reservas from anon;
grant select, insert, update, delete on public.pessoas, public.itens, public.parcelas, public.reservas to authenticated;

drop policy if exists "dono das pessoas" on public.pessoas;
create policy "dono das pessoas" on public.pessoas for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "dono dos itens" on public.itens;
create policy "dono dos itens" on public.itens for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.pessoas p where p.id = pessoa_id and p.user_id = (select auth.uid())));

drop policy if exists "dono das parcelas" on public.parcelas;
create policy "dono das parcelas" on public.parcelas for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.itens i where i.id = item_id and i.user_id = (select auth.uid())));

drop policy if exists "dono das reservas" on public.reservas;
create policy "dono das reservas" on public.reservas for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.itens i where i.id = item_id and i.user_id = (select auth.uid())));

-- ---------- resumo por item, para consultar no Table Editor ----------
create or replace view public.itens_resumo with (security_invoker = true) as
select i.id, p.nome as pessoa, i.tipo, i.descricao,
       coalesce(sum(x.previsto), 0)                                   as total,
       coalesce(sum(x.pago), 0)                                       as recebido,
       greatest(coalesce(sum(x.previsto), 0) - coalesce(sum(x.pago), 0), 0) as falta,
       min(x.mes) as primeiro_mes, max(x.mes) as ultimo_mes
from public.itens i
join public.pessoas p on p.id = i.pessoa_id
left join public.parcelas x on x.item_id = i.id
group by i.id, p.nome;
revoke all on public.itens_resumo from anon;
grant select on public.itens_resumo to authenticated;

-- ---------- migração: leva o aluguel da lente (e empréstimos antigos) para o novo formato ----------
-- Roda só para quem ainda não tem nenhum item cadastrado.
do $$
declare
  c record; e record; p uuid; it uuid; k date; fim date;
  prior numeric; n int; extra numeric; tem_emp boolean;
begin
  if to_regclass('public.contrato') is null then return; end if;
  tem_emp := to_regclass('public.emprestimos') is not null and to_regclass('public.recebimentos') is not null;
  for c in select * from public.contrato loop
    if exists (select 1 from public.itens where user_id = c.user_id) then continue; end if;

    p := gen_random_uuid();
    insert into public.pessoas (id, user_id, nome, observacao)
      values (p, c.user_id, 'Locatário da lente', 'Troque pelo nome de quem alugou');
    it := gen_random_uuid();
    insert into public.itens (id, user_id, pessoa_id, tipo, descricao, inicio, mensalidade, compra_valor, renovacao_meses, escolha)
      values (it, c.user_id, p, 'aluguel', 'Lente ' || c.lente, c.inicio, c.parcela_valor, c.compra_valor, c.renovacao_parcelas, c.escolha);

    -- parcelas pagas antes do plano mensal, numa linha só
    prior := c.parcelas_pagas_antes * c.parcela_valor;
    if prior > 0 then
      insert into public.parcelas (user_id, item_id, mes, previsto, pago, rotulo)
        values (c.user_id, it, c.inicio, prior, prior,
                c.parcelas_pagas_antes || ' parcelas de ' || to_char(c.parcela_valor, 'FM999G990') || ' pagas antes');
    end if;

    -- plano mensal até o fim do contrato
    fim := (c.inicio + make_interval(months => c.parcelas_total - 1))::date;
    n := 0; k := c.primeiro_mes_plano;
    while k <= fim loop
      insert into public.parcelas (user_id, item_id, mes, previsto, pago)
        values (c.user_id, it, k, c.mensalidade,
                coalesce((select valor from public.pagamentos g where g.user_id = c.user_id and g.mes = k), 0))
        on conflict (item_id, mes) do nothing;
      n := n + 1; k := (k + interval '1 month')::date;
    end loop;

    -- diferença final (mês seguinte à última parcela)
    extra := c.parcela_valor * c.parcelas_total - prior - n * c.mensalidade;
    if c.extra_mes is not null and (extra > 0 or exists (select 1 from public.pagamentos g where g.user_id = c.user_id and g.mes = c.extra_mes)) then
      insert into public.parcelas (user_id, item_id, mes, previsto, pago, rotulo)
        values (c.user_id, it, c.extra_mes, greatest(extra, 0),
                coalesce((select valor from public.pagamentos g where g.user_id = c.user_id and g.mes = c.extra_mes), 0),
                'Diferença final do contrato')
        on conflict (item_id, mes) do nothing;
    end if;

    -- pagamentos em meses fora do plano
    insert into public.parcelas (user_id, item_id, mes, previsto, pago)
      select g.user_id, it, g.mes, g.valor, g.valor from public.pagamentos g where g.user_id = c.user_id
      on conflict (item_id, mes) do nothing;

    -- dinheiro guardado para a compra
    insert into public.reservas (user_id, item_id, data, valor)
      select r.user_id, it, r.data, r.valor from public.reserva_compra r where r.user_id = c.user_id;

    -- empréstimos da versão anterior: uma pessoa por nome, um item por empréstimo
    if tem_emp then
      for e in execute 'select * from public.emprestimos where user_id = $1 order by data' using c.user_id loop
        select id into p from public.pessoas where user_id = c.user_id and lower(btrim(nome)) = lower(btrim(e.pessoa)) limit 1;
        if p is null then
          p := gen_random_uuid();
          insert into public.pessoas (id, user_id, nome) values (p, c.user_id, btrim(e.pessoa));
        end if;
        it := gen_random_uuid();
        insert into public.itens (id, user_id, pessoa_id, tipo, descricao, inicio, observacao)
          values (it, c.user_id, p, 'emprestimo', 'Empréstimo', e.data, e.observacao);
        execute 'insert into public.parcelas (user_id, item_id, mes, previsto, pago)
                 select $1, $2, date_trunc(''month'', coalesce($3, $4))::date, $5,
                        coalesce((select sum(valor) from public.recebimentos where emprestimo_id = $6), 0)'
          using c.user_id, it, e.vencimento, e.data, e.valor, e.id;
        p := null;
      end loop;
    end if;
  end loop;
end $$;
