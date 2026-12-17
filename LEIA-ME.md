# Controle Financeiro

Cadastro de clientes, cada um com os itens dele (venda, empréstimo ou aluguel) e o controle de pagamento de cada item.
Os dados ficam no Postgres (Supabase) e o login é feito pelo servidor. O site (GitHub Pages) só tem os arquivos do app.

## Arquivos

| Arquivo | Para quê |
|---|---|
| `index.html`, `sw.js`, `manifest.webmanifest`, `icon-*.png`, `config.js` | o app (sobem para o GitHub) |
| `banco.sql` | primeira versão do banco (já aplicada) |
| `banco-v2.sql` | clientes, itens, parcelas e reservas, e leva a lente para o formato novo (já aplicado) |
| `banco-v3-vendas.sql` | cria o tipo Venda e converte itens cuja descrição começa com "Venda" (roda uma vez no Supabase) |

## Atualizar para esta versão

1. Supabase > **SQL Editor** > New query: cole o `banco-v2.sql` e clique em **Run** (o aviso de "destructive operations" é esperado, pode confirmar).
   - A lente vira um aluguel da pessoa "Locatário da lente". Em **Clientes > Editar cliente**, troque pelo nome certo.
2. GitHub, repositório `lente`: **Add file > Upload files** com `index.html`, `sw.js` e `manifest.webmanifest`, e **Commit changes**.
3. Abra o site e aperte **Ctrl+Shift+R** (Cmd+Shift+R no Mac). No iPhone, feche e abra o app.

## Como usar

- **Visão geral**: a receber, já recebido, recebido no mês, em atraso, gráfico por mês, próximos recebimentos e tudo que está em aberto.
- **Clientes**: cadastre o cliente e use **+ Venda**, **+ Empréstimo** ou **+ Aluguel**. O tipo de um item pode ser trocado em **Dados > Editar**.
  - Venda: o que foi vendido, valor, data, número de parcelas e primeiro vencimento.
  - Empréstimo: valor, data, número de parcelas e primeiro vencimento. O valor é dividido nas parcelas.
  - Aluguel: item, mensalidade, número de meses, primeiro mês e, se tiver, opção de compra e renovação.
- **Painel do item**: cartões, progresso, gráfico previsto x recebido e o **controle de pagamento** mês a mês. Digite quanto recebeu (valor menor conta como parcial), use **Recebi** para quitar o mês, ajuste o previsto, adicione ou remova meses.
  **Recalcular dívida** (no controle de pagamento, quando ainda falta receber): para renegociação. Digite quanto a pessoa vai pagar por mês ou em quantos meses (um calcula o outro), o primeiro vencimento e, se tiver, juros ou multa. O app mostra as novas parcelas e quantos meses o prazo se estende. Ao aplicar, os meses em aberto saem do cronograma, o que já entrou em parciais fica registrado, as parcelas novas entram como "Renegociação 1/N" e a observação do item guarda a data e o acordo.
  Aluguel com opção de compra mostra a escolha do fim do contrato e a reserva para a compra.

## Banco

- `pessoas`, `itens` (tipo `emprestimo` ou `aluguel`), `parcelas` (previsto e pago por mês) e `reservas`.
- A visão `itens_resumo` mostra total, recebido e falta de cada item no Table Editor.
- Cada usuário só vê as próprias linhas (Row Level Security). As tabelas da versão anterior (`contrato`, `pagamentos`, `reserva_compra`) ficam lá sem uso.
