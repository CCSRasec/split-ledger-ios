# Arquitetura

MVVM em camadas, com a regra de negócio num Swift Package local que não conhece UI nem banco. Os motivos estão nos ADRs [0001](adr/0001-package-de-dominio-separado.md), [0002](adr/0002-mvvm-com-observation.md) e [0005](adr/0005-core-data-atras-de-repositorio-e-actor.md).

## Camadas

```mermaid
flowchart TD
  subgraph App["SplitLedger (app iOS)"]
    Views["Views SwiftUI\nGroupListView · GroupFormView\nGroupDetailView · ExpenseFormView"]
    Bridge["CurrencyTextField\n(UIViewRepresentable + UITextField)"]
    Root["AppDependencies\n(composition root)"]
    L10n["Localizable.xcstrings · Messages.swift\nGroupSummaryText"]
  end
  subgraph Presentation["LedgerPresentation"]
    VMs["ViewModels @MainActor @Observable\nGroupList (Combine debounce) · GroupForm\nGroupDetail · ExpenseForm"]
  end
  subgraph Kit["LedgerKit (só Foundation)"]
    Money["Money · MoneyFormatter · CentsInputMask"]
    Rules["SplitCalculator · BalanceCalculator\nSettlementPlanner · LedgerValidator\nLedgerSearch · GroupSummary"]
    Contract["LedgerRepository (protocolo)\nInMemoryLedgerRepository (actor)"]
  end
  subgraph Persistence["LedgerPersistence"]
    CD["CoreDataLedgerRepository (actor)\nLedgerModel (modelo em código)"]
  end
  Views --> VMs
  Views --> Bridge
  Bridge --> Money
  VMs --> Rules
  VMs --> Contract
  CD -. implementa .-> Contract
  Root --> CD
  Root --> VMs
  L10n --> Rules
```

As setas apontam para dentro: `LedgerKit` não importa nada dos outros módulos, e `LedgerPresentation` e `LedgerPersistence` não se conhecem.

## Estrutura de pastas

```
SplitLedger/
  App/                 SplitLedgerApp (@main), AppDependencies
  Features/
    Groups/            lista com busca, criação de grupo
    GroupDetail/       saldos, acertos, despesas, texto do ShareLink
    Expenses/          formulário de despesa com prévia da divisão
  Components/          CurrencyTextField (UIKit), mensagens de erro localizadas
  Resources/           Assets.xcassets, Localizable.xcstrings
Packages/LedgerKit/
  Sources/LedgerKit            domínio
  Sources/LedgerPersistence    Core Data
  Sources/LedgerPresentation   ViewModels
  Tests/...                    um alvo de teste por módulo
```

## Modelo de domínio

| Tipo | Papel |
|---|---|
| `Money` | centavos em `Int64`; soma, subtração, sinal |
| `Participant`, `LedgerGroup` | grupo com participantes **ordenados** (a ordem desempata centavos e acertos) |
| `SplitRule` | `equal`, `weighted` (pesos inteiros) ou `percentage` (pontos-base) |
| `Expense` | título, valor, pagador, regra de divisão, data |
| `Balance` | pago, devido e líquido de cada participante |
| `Settlement` | transferência "de → para" com valor |
| `GroupSummary` | total gasto, linhas de saldo e transferências com nomes, pronto para tela e texto |

## Fluxo principal: lançar uma despesa

```mermaid
sequenceDiagram
  actor U as Usuário
  participant V as ExpenseFormView
  participant F as CurrencyTextField
  participant VM as ExpenseFormViewModel
  participant R as CoreDataLedgerRepository
  participant D as GroupDetailViewModel

  U->>F: digita 4 5 0 0
  F->>F: CentsInputMask → R$ 45,00
  F->>VM: amount = 4500 centavos
  U->>V: escolhe pagador e "Por peso"
  V->>VM: setWeight(2, for: Carla)
  VM-->>V: preview (SplitCalculator)
  U->>V: Salvar
  V->>VM: await save()
  VM->>VM: LedgerValidator.validate
  VM->>R: await save(expense)
  R-->>VM: ok
  V->>D: await load()
  D->>R: group + expenses
  D->>D: GroupSummary (saldos + acertos)
  D-->>U: "Bruno paga R$ 15,00 a Ana"
```

1. O campo UIKit converte cada tecla em centavos com `CentsInputMask` e atualiza o binding.
2. O ViewModel recalcula a prévia a cada mudança com o mesmo `SplitCalculator` usado nos saldos, então o que a tela mostra é o que será gravado.
3. `save()` valida (título, pagador do grupo, participantes do grupo, divisão que fecha), grava pelo `actor` e devolve sucesso.
4. A tela do grupo recarrega e monta um `GroupSummary` novo: saldos de cada um e a lista mínima de acertos.
5. O botão de compartilhar gera texto simples a partir do mesmo `GroupSummary`.

## Concorrência

- Views e ViewModels: `@MainActor`.
- Repositório: `actor`; cada operação é um único `context.perform` com fetch, alteração e save.
- Entre camadas só passam tipos `Sendable` (structs e enums do domínio).
- Detalhes em [ADR 0006](adr/0006-swift-6-strict-concurrency-e-tsan.md).
