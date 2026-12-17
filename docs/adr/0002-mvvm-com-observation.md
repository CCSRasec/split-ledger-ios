# 0002 — MVVM com Observation (`@Observable`) e Combine só no debounce

**Status:** aceita

## Contexto

O app mira iOS 17+, onde o framework Observation está disponível. As telas têm estado simples (formulários, listas), mas a busca da lista de grupos precisa de debounce para não refiltrar a cada tecla.

## Decisão

- Cada tela tem um ViewModel `@MainActor @Observable final class` em `LedgerPresentation`. A View guarda a instância em `@State` e usa `@Bindable`/`$viewModel.campo` para os bindings.
- Propriedades que a tela lê são `public private(set)`; mudança de estado só por métodos (`load()`, `save()`, `setWeight(_:for:)`).
- Dependências e detalhes internos (`repository`, `PassthroughSubject`, `AnyCancellable`) são `@ObservationIgnored`, para não disparar redesenho.
- O fluxo de dados é `async/await`: `load()` e `save()` são `async` e chamam o repositório, que é um `actor`.
- **Combine aparece num ponto só**: `GroupListViewModel` manda cada mudança de `query` para um `PassthroughSubject` com `.debounce(250 ms)` e `.removeDuplicates()`. Debounce é exatamente o tipo de problema que Combine resolve bem, e o intervalo é injetável no teste.
- Datas (`now`) e geradores de id são injetados nos ViewModels de formulário para os testes serem determinísticos.

## Alternativas consideradas

- **`ObservableObject` + `@Published` em tudo**: funciona desde o iOS 13, mas redesenha a View a cada `objectWillChange`, mesmo quando a propriedade alterada não é lida. Com Observation a View só reage ao que leu.
- **Debounce com `Task.sleep` e cancelamento**: daria certo, mas exige gerenciar o cancelamento à mão a cada tecla; o operador `debounce` do Combine resolve isso e deixa a intenção explícita em uma linha.
- **TCA ou Redux**: excessivo para quatro telas, e uma dependência externa a mais.

## Consequências

- ViewModels testáveis no Mac com XCTest, sem SwiftUI (18 testes).
- O `sink` do Combine entrega na fila principal e usa `MainActor.assumeIsolated` para voltar ao isolamento do ViewModel sem `Task` extra; isso depende do `scheduler: DispatchQueue.main` e está coberto por teste.
- Mistura dois modelos de reatividade, mas em um ponto pequeno e documentado.
