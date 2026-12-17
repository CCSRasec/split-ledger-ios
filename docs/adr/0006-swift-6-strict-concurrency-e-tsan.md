# 0006 — Swift 6 com concorrência estrita e Thread Sanitizer

**Status:** aceita

## Contexto

Data race em app financeiro aparece como saldo errado de vez em quando, o pior tipo de bug. O Swift 6 consegue provar a ausência de boa parte deles em compilação, desde que o projeto inteiro esteja no modo estrito.

## Decisão

- Package com `swift-tools-version: 6.0` e `swiftLanguageModes: [.v6]`; app com `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete` e `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES`.
- Regras de isolamento do projeto:
  - modelos de domínio são `struct`/`enum` `Sendable`;
  - ViewModels são `@MainActor`;
  - o repositório Core Data é `actor` e só devolve valores `Sendable` ([ADR 0005](0005-core-data-atras-de-repositorio-e-actor.md));
  - closures injetadas (`now`, `makeID`) são `@Sendable`.
- Escapes conscientes, todos com o motivo ao lado: `nonisolated(unsafe)` no modelo Core Data imutável, `@unchecked Sendable` na caixa do callback síncrono de `loadPersistentStores` e `MainActor.assumeIsolated` no `sink` que entrega na fila principal.
- **Thread Sanitizer** como segunda camada, porque o compilador não enxerga dentro do Core Data:

```bash
swift test --package-path Packages/LedgerKit --sanitize=thread
```

O `scripts/ci.sh` roda essa passada sempre, num diretório de build separado (`.build-tsan`) para não invalidar o cache do build normal.

## Alternativas consideradas

- **Swift 5 com `-strict-concurrency=minimal`**: compila mais fácil, mas adia o problema e não mostra domínio da linguagem atual.
- **Só TSan, sem modo estrito**: TSan pega o race que aconteceu na execução; o compilador pega o que poderia acontecer. Os dois se completam.

## Consequências

- Zero warnings de concorrência no package e no app.
- A suíte com TSan é de 2× a 5× mais lenta (poucos segundos de execução, puxados pelos testes de propriedade) e roda em toda CI.
- Testes de concorrência ficam em `Tests/LedgerPersistenceTests/ConcurrencyTests.swift`.
