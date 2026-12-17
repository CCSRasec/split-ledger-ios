# 0005 — Core Data atrás de um repositório, coordenado por um `actor`

**Status:** aceita

## Contexto

Os dados são locais (offline, sem conta). Precisamos de persistência confiável, com relações (grupo → participantes ordenados, grupo → despesas em cascata), que funcione no iOS 17 e que possa ser testada sem simulador. Com Swift 6 em modo estrito, `NSManagedObject` não é `Sendable` e não pode atravessar fronteiras de isolamento.

## Decisão

- **Contrato no domínio**: `LedgerRepository` (protocolo `Sendable`, métodos `async throws`) em `LedgerKit`. Devolve só tipos de domínio (`LedgerGroup`, `Expense`), que são `Sendable`.
- **Core Data** em `LedgerPersistence`, com `CoreDataLedgerRepository` como `actor`:
  - um `NSPersistentContainer` e um único contexto privado (`newBackgroundContext`);
  - cada operação roda **inteira** dentro de um `context.perform { }` (buscar, alterar, salvar); em erro, `rollback()`;
  - o mapeamento `NSManagedObject` → struct acontece dentro do `perform`, então nenhum objeto gerenciado sai do contexto.
- **Modelo em código** (`LedgerModel`), não em `.xcdatamodeld`: o mesmo modelo é usado pelo app e pelo `swift test` no macOS, sem depender do compilador de modelos do Xcode. É uma instância única por processo (`nonisolated(unsafe) static let`, imutável depois de montada).
- **Entidades**: `GroupEntity` (relação ordenada `participants`, cascata; `expenses`, cascata), `ParticipantEntity`, `ExpenseEntity` (valor em `Int64`, regra de divisão como JSON `Codable` em `splitData`).
- **Store**: SQLite em Application Support com `NSFileProtectionCompleteUntilFirstUserAuthentication`; migração leve automática ligada. Testes usam `.inMemory` e um teste reabre um SQLite temporário.
- **Falha ao abrir o banco**: o app cai para `InMemoryLedgerRepository` e mostra um aviso de que nada será salvo, em vez de travar.

```mermaid
sequenceDiagram
  participant VM as ViewModel (@MainActor)
  participant R as CoreDataLedgerRepository (actor)
  participant C as NSManagedObjectContext (fila privada)
  VM->>R: await save(expense)
  R->>C: await perform { fetch grupo, upsert, save }
  C-->>R: ok / erro (rollback)
  R-->>VM: retorno ou LedgerRepositoryError
```

## Por que `actor` se o contexto já serializa?

O `perform` serializa cada bloco, mas não dá garantia em tempo de compilação. O `actor` torna o repositório `Sendable` sem `@unchecked`, concentra a única referência ao contexto e deixa o compilador barrar acesso fora do isolamento. Reentrância entre `await`s não é problema porque cada operação é atômica dentro de um único `perform`.

## Alternativas consideradas

- **SwiftData**: menos código, mas o Core Data é maduro, roda em iOS 17 sem ressalvas, o comportamento com concorrência estrita ainda muda entre versões e o `ModelActor` esconde parte do que queremos mostrar.
- **`.xcdatamodeld`**: editor visual e codegen, mas o SwiftPM pela linha de comando não compila o modelo, e os testes de persistência teriam de ir para o simulador.
- **`NSManagedObject` subclasses expostas à UI** (`@FetchRequest`): prático no SwiftUI, porém acopla as Views ao Core Data e não convive bem com Swift 6 estrito.
- **Arquivo JSON**: simples, mas sem atualização parcial, sem cascata e com risco de corromper tudo numa escrita interrompida.

## Consequências

- Trocar a persistência exige só outra implementação de `LedgerRepository`.
- Testes de concorrência (200 escritas paralelas, leitores e escritores simultâneos, upserts concorrentes do mesmo grupo) rodam também com Thread Sanitizer ([ADR 0006](0006-swift-6-strict-concurrency-e-tsan.md)).
- O app não edita participantes depois de criar o grupo. O repositório suporta upsert, mas remover alguém que tem despesas quebraria os saldos; essa regra fica para quando a edição existir.
