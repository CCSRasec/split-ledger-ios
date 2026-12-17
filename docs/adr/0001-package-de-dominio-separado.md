# 0001 — Domínio, persistência e ViewModels num Swift Package local

**Status:** aceita

## Contexto

A parte que pode dar errado num app de divisão de despesas é a conta: distribuir centavos, somar saldos, montar a lista de acertos. Essa lógica precisa de muitos testes rápidos, e testes de app iOS exigem simulador, que não queremos depender no dia a dia nem na CI.

## Decisão

O código fica em dois lugares:

```
SplitLedger/                 app iOS: SwiftUI, ponte UIKit, String Catalog, composition root
Packages/LedgerKit/          Swift Package local
  Sources/LedgerKit          domínio puro (só Foundation): Money, regras de divisão, saldos, acertos, validação, contrato do repositório
  Sources/LedgerPersistence  Core Data atrás do contrato (depende só de LedgerKit)
  Sources/LedgerPresentation ViewModels @Observable (Observation + Combine, sem SwiftUI/UIKit)
```

- `LedgerKit` não importa UIKit, SwiftUI nem Core Data. Roda igual no iOS e no macOS.
- `LedgerPersistence` e `LedgerPresentation` dependem de `LedgerKit` e não se conhecem.
- O app junta tudo em `AppDependencies` (composition root) e só desenha telas.
- O package declara `platforms: [.iOS(.v17), .macOS(.v14)]`, então `swift test` roda no Mac, sem simulador e em segundos.

```mermaid
flowchart LR
  App[SplitLedger app] --> Presentation[LedgerPresentation]
  App --> Persistence[LedgerPersistence]
  App --> Kit[LedgerKit]
  Presentation --> Kit
  Persistence --> Kit
```

## Alternativas consideradas

- **Tudo no target do app**: menos arquivos, mas cada teste precisaria de simulador e o compilador não impediria a View de chamar o Core Data direto.
- **Um framework por feature** (grupos, despesas): granularidade que só se paga com time maior. O app tem quatro telas.
- **ViewModels no app**: deixariam o estado das telas sem teste executável fora do simulador. Como os ViewModels não importam SwiftUI, cabem no package.

## Consequências

- As fronteiras são verificadas pelo compilador: o domínio não consegue importar Core Data por engano.
- 60 testes rodam com `swift test` em cerca de um segundo de execução, e também com Thread Sanitizer.
- Strings visíveis ficam no app (String Catalog); o package expõe erros como `enum`, e a tradução acontece na borda ([ADR 0009](0009-localizacao-e-acessibilidade.md)).
