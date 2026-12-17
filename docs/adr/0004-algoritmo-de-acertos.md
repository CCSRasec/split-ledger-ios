# 0004 — Saldos e lista de acertos pelo método guloso

**Status:** aceita

## Contexto

Depois de várias despesas, cada pessoa tem um saldo líquido (pagou − deve). O usuário quer saber quem paga quanto a quem, com o menor número de transferências possível, em frases como "Ana paga R$ 30,00 a Bruno".

## Decisão

**Saldos** (`BalanceCalculator`): para cada despesa do grupo, soma o valor em `paid` do pagador e cada parte da divisão em `owed` de quem participa. `net = paid − owed`. Como a divisão fecha no centavo ([ADR 0003](0003-dinheiro-em-centavos-e-maior-resto.md)), Σ net = 0 sempre.

**Acertos** (`SettlementPlanner`), algoritmo guloso:

```mermaid
flowchart TD
  A[Separar credores net > 0 e devedores net < 0] --> B{Há credor e devedor?}
  B -- não --> F[Fim]
  B -- sim --> C[Maior devedor paga ao maior credor\nmin(dívida, crédito)]
  C --> D[Atualiza os dois e remove quem zerou]
  D --> B
```

- Empate de valor: vence quem vem antes na ordem do grupo, então a lista é determinística.
- Cada passo zera pelo menos uma pessoa, logo são no máximo `n − 1` transferências.

Exemplo: Ana +50, Bruno +10, Carla −40, Davi −20 → Carla paga 40 a Ana; Davi paga 10 a Ana; Davi paga 10 a Bruno.

## Alternativas consideradas

- **Mínimo absoluto de transferências**: equivale a particionar os saldos em subconjuntos de soma zero, problema NP-difícil. Para grupos de amigos (até ~15 pessoas) daria para fazer força bruta, mas o ganho raramente passa de uma transferência e o código fica bem mais difícil de verificar.
- **Cada devedor paga a quem pagou cada despesa**: muitas transferências cruzadas (A paga B, B paga A), que é justamente o que o app quer evitar.

## Consequências

- Teste de propriedade com 500 grupos aleatórios (semente fixa): aplicar as transferências zera todos os saldos, todo valor é positivo e o total de transferências é ≤ n − 1.
- Pode haver casos em que outra combinação usaria uma transferência a menos. Está documentado no código e aqui; se virar demanda, o `SettlementPlanner` é o único ponto a trocar.
