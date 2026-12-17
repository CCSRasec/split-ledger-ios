# Estratégia de testes

Decisão e alternativas em [ADR 0008](adr/0008-estrategia-de-testes.md).

## Como rodar

```bash
# tudo (lint, testes, TSan, build, traduções)
scripts/ci.sh

# só os testes do package
swift test --package-path Packages/LedgerKit

# com Thread Sanitizer
swift test --package-path Packages/LedgerKit --sanitize=thread

# uma classe
swift test --package-path Packages/LedgerKit --filter SplitCalculatorTests
```

Nada disso liga simulador.

## Pirâmide

| Alvo | Testes | O que cobre |
|---|---|---|
| `LedgerKitTests` | 32 | `Money` e formatação pt-BR; máscara de centavos (dígitos, apagar, colar, teto); divisão igual, por peso e por percentual com distribuição pelo maior resto; erros de divisão; saldos (Σ = 0, outros grupos ignorados); acertos (ordem gulosa, empate, grupo quite); resumo; validação de grupo e despesa (espaços, limites, nomes repetidos sem diferenciar acento); busca; repositório em memória |
| `LedgerPersistenceTests` | 10 | ida e volta de grupo mantendo a ordem dos participantes; upsert; as três regras de divisão em JSON; cascata ao apagar grupo; despesa em grupo inexistente sem efeito colateral; SQLite reaberto; **concorrência**: 200 escritas paralelas, leitores e escritores simultâneos com Σ saldos = 0 em cada leitura, 50 upserts concorrentes do mesmo grupo |
| `LedgerPresentationTests` | 18 | lista (ordem, debounce real da busca, filtro preservado ao recarregar, falha, apagar); formulário de grupo (adicionar/remover, `canSave`, normalização, erros, falha de gravação); detalhe (resumo, não encontrado, falha, apagar recalcula); formulário de despesa (padrões, prévia por modo, percentuais redistribuídos, pontos-base, limites de peso e percentual, validação e gravação) |

**Total: 60 testes**, todos passando também com `--sanitize=thread` e sem nenhum aviso do TSan.

## Testes de propriedade

- `SplitCalculatorTests.testPropertiesHoldForManyRandomInputs`: 2.000 entradas (valor, 1–8 participantes, pesos 1–50). Confere Σ partes = valor, ordem preservada, cada parte em `[floor, floor + 1]` e resultado idêntico ao repetir.
- `SettlementPlannerTests.testTransfersZeroEveryBalanceWithAtMostNMinusOneMoves`: 500 grupos aleatórios. Aplicar as transferências zera todos os saldos, todo valor é positivo e há no máximo `n − 1` transferências.

Os dois usam SplitMix64 com semente fixa: falha é reproduzível.

## Cobertura (linhas, `Sources/`)

Medida pelo `scripts/ci.sh` com `llvm-cov` sobre os três bundles de teste.

| Módulo | Linhas |
|---|---|
| `LedgerKit` | 99,7% |
| `LedgerPersistence` | 98,2% |
| `LedgerPresentation` | 95,1% |
| **Total** | **98,1%** |

O que fica de fora: ramos de erro do Core Data que exigem banco corrompido e alguns getters de conveniência usados só pelas Views.

## Mutação manual

Para cada regra, o código foi quebrado de propósito, um ponto por vez, rodando só os testes da classe; depois a mudança foi desfeita.

| Classe | Mutação | Resultado |
|---|---|---|
| `SplitCalculator` | desempate por ordem invertido (`lhs < rhs` → `lhs > rhs`) | morto por `testEqualSplitGivesExtraCentToEarlierParticipantsOnTie` |
| `SplitCalculator` | centavo para o **menor** resto (`>` → `<`) | morto por 3 testes (`testLeftoverGoesToLargestRemainderNotToFirst`, …) |
| `SplitCalculator` | percentual aceita soma ≤ 100% (`==` → `<=`) | morto por `testPercentageMustTotalExactly100` |
| `SettlementPlanner` | escolhe o **menor** credor/devedor | morto por `testLargestDebtorPaysLargestCreditorFirst` |
| `SettlementPlanner` | transfere `max` em vez de `min` | morto por 3 testes, incluindo o de propriedade |
| `Balance` | `net = owed − paid` | morto por testes de saldo e de acertos |
| `LedgerValidator` | limite do nome do participante `>` → `>=` | morto por `testLengthLimits` |
| `LedgerValidator` | limite do nome do **grupo** `>` → `>=` | **sobreviveu** → criado `testNamesAtTheLimitAreAccepted`; agora morto |
| `LedgerValidator` | limite do título da despesa `<=` → `<` | morto pelo caso de 60 caracteres acrescentado em `testRejectsInvalidExpenses` |
| `CentsInputMask` | teto exclusivo (`<=` → `<`) | morto por `testRejectsInputAboveMaximum` |
| `ExpenseFormViewModel` | sobra do percentual para um a mais (`<` → `<=`) | morto por 3 testes |
| `GroupListViewModel` | debounce zerado | **sobreviveu** (a checagem era síncrona) → o teste agora espera 60 ms com debounce de 300 ms antes de conferir; agora morto |

Dois sobreviventes reais, os dois viraram testes mais fortes. Nenhum mutante equivalente.

## O que não é testado

- Layout, navegação e Dynamic Type das Views SwiftUI.
- O comportamento do teclado e do cursor no `UITextField` (a regra da máscara é testada em `CentsInputMask`).
- O app não foi executado em simulador nem aparelho nesta entrega; a validação foi `xcodebuild build` para `generic/platform=iOS Simulator`.
