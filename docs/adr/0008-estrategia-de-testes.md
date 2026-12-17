# 0008 — Estratégia de testes: o grosso no package, com mutação manual

**Status:** aceita

## Contexto

A máquina de desenvolvimento é compartilhada e a CI não deve depender de simulador. As regras que importam (divisão, saldos, acertos, validação, persistência, estado das telas) não dependem de UIKit.

## Decisão

- **XCTest no package**, três alvos: `LedgerKitTests` (domínio), `LedgerPersistenceTests` (Core Data em memória e SQLite temporário, concorrência) e `LedgerPresentationTests` (ViewModels com `InMemoryLedgerRepository`).
- **Determinismo**: data fixa, ids sequenciais injetados, testes de propriedade com gerador SplitMix64 de semente fixa, debounce com intervalo injetado.
- **Testes de propriedade** onde a regra é matemática: Σ partes = valor; cada parte entre `floor` e `floor + 1`; acertos zeram os saldos com ≤ n − 1 transferências.
- **Mutação manual** nas regras de negócio: quebrar 2–3 pontos por classe, rodar só os testes dela e exigir falha. Os mutantes que sobreviveram viraram testes novos (detalhes em [docs/testes.md](../testes.md)).
- **Cobertura** medida com `llvm-cov` sobre os três bundles; é informativa, não meta.
- **App target**: sem testes de UI nesta entrega. As Views só leem estado do ViewModel e chamam métodos dele; a ponte UIKit delega a regra para `CentsInputMask`, que é testada.
- **Thread Sanitizer** em toda execução da CI ([ADR 0006](0006-swift-6-strict-concurrency-e-tsan.md)).

## Alternativas consideradas

- **Swift Testing (`@Test`)**: mais moderno, mas o XCTest roda em qualquer Xcode da CI, integra com `--sanitize=thread` e cobertura sem ajuste e é o que a maioria dos times iOS ainda usa. Migrar é mecânico se for preciso.
- **XCUITest no simulador**: cobre a integração visual, mas é lento, frágil e exigiria simulador na CI. Fica como evolução.
- **Snapshot tests**: úteis para Dynamic Type e modo escuro, mas exigem simulador e uma dependência externa.

## Consequências

- `swift test` dá retorno em segundos e roda igual no Mac e na CI.
- O que não é coberto: layout, navegação e o comportamento do teclado no `UITextField`. Está listado nas limitações do README.
