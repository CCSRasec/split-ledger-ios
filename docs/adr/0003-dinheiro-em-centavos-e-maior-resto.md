# 0003 — Dinheiro em centavos (`Int64`) e divisão pelo maior resto

**Status:** aceita

## Contexto

Dividir R$ 100,00 por três não fecha: 33,333... Com `Double` aparecem erros de representação (0,1 + 0,2 ≠ 0,3); com arredondamento ingênuo, a soma das partes vira R$ 99,99 ou R$ 100,01 e o saldo do grupo deixa de bater.

## Decisão

**Representação.** `Money` guarda `cents: Int64`. Não existe inicializador a partir de `Double`. O teto de um lançamento é `Money.maximum` (R$ 999.999.999,99), e a soma dos pesos é limitada a 1.000.000; assim `centavos × peso` fica abaixo de 10¹⁷, longe do limite de `Int64` (~9,2 × 10¹⁸). Exibição via `Decimal(cents) / 100` com `FormatStyle.currency`, sem passar por ponto flutuante.

**Divisão (método do maior resto, ou de Hamilton)** em `SplitCalculator`:

1. Cada participante recebe `floor(valor × peso / somaDosPesos)`.
2. Sobram `valor − Σ partes` centavos, sempre menos que o número de participantes.
3. Os centavos restantes vão, um a um, para quem tem o maior resto `valor × peso mod somaDosPesos`.
4. Empate no resto: vence quem vem antes na ordem do grupo.

Exemplos (cobertos por teste):

| Valor | Regra | Resultado |
|---|---|---|
| R$ 100,00 | igual entre 3 | 33,34 · 33,33 · 33,33 |
| R$ 1,00 | pesos 1 e 2 | 0,33 · 0,67 (o centavo vai para o maior resto, não para o primeiro) |
| R$ 1,01 | pesos 1, 1, 3 | 0,20 · 0,20 · 0,61 |
| R$ 1,00 | 33,33% · 33,33% · 33,34% | 0,33 · 0,33 · 0,34 |

**Regras de divisão** (`SplitRule`): `equal` (peso 1 para todos), `weighted` (pesos inteiros positivos, ex.: casal = 2) e `percentage` (pontos-base, 10.000 = 100%, soma exata obrigatória). Percentual é só um caso de pesos com validação extra, então os três passam pelo mesmo algoritmo.

## Alternativas consideradas

- **`Decimal` como representação**: exato, mas mais lento, não é `Int` para persistir e ainda exige decidir o arredondamento.
- **Arredondar cada parte e jogar a diferença no pagador**: simples, mas injusto e difícil de explicar quando a diferença é de vários centavos.
- **Centavo extra sempre para os primeiros da lista**: só é justo na divisão igual; com pesos, ignora quem estava mais perto de ganhar o centavo.

## Consequências

- Σ partes = valor, sempre. O teste de propriedade confere isso em 2.000 entradas aleatórias com semente fixa, além de checar que cada parte fica entre `floor` e `floor + 1` do valor exato.
- O resultado depende só da entrada e da ordem dos participantes, então a mesma despesa mostra a mesma divisão em qualquer aparelho.
- A ordem dos participantes passa a ser dado de negócio: o Core Data guarda participantes numa relação ordenada ([ADR 0005](0005-core-data-atras-de-repositorio-e-actor.md)).
