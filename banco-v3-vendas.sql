-- Controle financeiro: tipo "venda" (venda parcelada), separado de empréstimo.
-- Rode uma vez em: Supabase > SQL Editor > New query > Run. Pode rodar de novo.

alter table public.itens drop constraint if exists itens_tipo_check;
alter table public.itens add constraint itens_tipo_check check (tipo in ('emprestimo', 'venda', 'aluguel'));

-- itens cadastrados como empréstimo cuja descrição começa com "Venda" passam a ser vendas
update public.itens set tipo = 'venda'
where tipo = 'emprestimo' and descricao ilike 'venda%';
