# Split Ledger — divisão de despesas em grupo (iOS nativo)

[![CI](https://github.com/CCSRasec/split-ledger-ios/actions/workflows/ci.yml/badge.svg)](https://github.com/CCSRasec/split-ledger-ios/actions/workflows/ci.yml)

App iOS para dividir despesas entre amigos: crie um grupo (viagem, república), cadastre quem participa, lance despesas dizendo quem pagou e como dividir (igual, por peso ou por percentual) e veja o saldo de cada um e a lista mínima de acertos, como "Ana paga R$ 30,00 a Bruno". Funciona offline, com os dados só no aparelho, e compartilha o resumo do grupo como texto.

O projeto comprova: **Swift 6** com concorrência estrita, **SwiftUI** + **UIKit** (`UIViewRepresentable`), MVVM com **Observation**, **Combine**, **async/await** e `actor`, **Core Data**, **XCTest** com **Thread Sanitizer**, Swift Package local para o domínio, dinheiro em centavos com arredondamento documentado, String Catalog pt-BR, acessibilidade e **Fastlane**.

## Telas

| Tela | O que faz |
|---|---|
| Grupos | lista com busca (debounce com Combine), estado vazio, apagar com confirmação |
| Novo grupo | nome e participantes, validação (mínimo 2, sem nomes repetidos ignorando acento) |
| Grupo | total gasto, saldo de cada um, acertos, despesas; compartilhar resumo (ShareLink) |
| Nova despesa | valor com máscara de centavos (UIKit), pagador, data, divisão igual/peso/% com prévia ao vivo |

## Pré-requisitos

| Ferramenta | Versão |
|---|---|
| Xcode | **27.0** (feito e validado nesta versão); mínimo esperado: Xcode com Swift 6.0 |
| Swift | 6.4 (modo de linguagem Swift 6) |
| iOS | 17.0 ou mais novo (deployment target) |
| macOS | 14+ para rodar os testes do package |
| Ruby + gem `xcodeproj` | só para regenerar o `.xcodeproj` |
| Fastlane | opcional |

Não há dependências externas no app nem no package.

## Como rodar

```bash
open SplitLedger.xcodeproj
```

Escolha o scheme **SplitLedger** e um simulador com iOS 17+. Para rodar num aparelho, defina seu time em *Signing & Capabilities* (o projeto vem com `DEVELOPMENT_TEAM` vazio).

Build pela linha de comando, sem ligar simulador:

```bash
xcodebuild build -project SplitLedger.xcodeproj -scheme SplitLedger \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

Criou ou removeu arquivo no app? Regere o projeto:

```bash
ruby scripts/generate-xcodeproj.rb
```

## Testes

```bash
swift test --package-path Packages/LedgerKit
swift test --package-path Packages/LedgerKit --sanitize=thread
```

### Resultado atual

- **60 testes** XCTest (domínio 32, persistência 10, ViewModels 18), todos passando, também com Thread Sanitizer e sem avisos.
- Cobertura de linhas do package: **98,1%**.
- Testes de propriedade com semente fixa para a divisão de centavos e para os acertos.
- Mutação manual em 12 pontos de regra de negócio: dois sobreviventes viraram testes novos. Detalhes em [docs/testes.md](docs/testes.md).

## CI

A mesma pipeline roda na máquina e no GitHub Actions:

```bash
scripts/ci.sh             # tudo
scripts/ci.sh --skip-build --skip-tsan   # só lint e testes
```

| Etapa | Comando |
|---|---|
| Formatação e lint | `swift format lint --strict` (do toolchain); `swiftlint` se estiver instalado e configurado |
| Testes + cobertura | `swift test --enable-code-coverage` + `llvm-cov report` |
| Concorrência | `swift test --sanitize=thread` |
| Build do app | `xcodebuild build` para `generic/platform=iOS Simulator`, warnings como erro |
| Traduções | `scripts/check-strings.py`: toda string extraída tem pt-BR, nenhuma chave sobrando |

**GitHub Actions** ([.github/workflows/ci.yml](.github/workflows/ci.yml)): em push na `main` e em pull requests, roda `scripts/ci.sh` em `macos-latest` com o Xcode estável mais recente do runner, cache do SwiftPM, `permissions: contents: read` e cancelamento de execuções antigas. Em repositório público, os runners do GitHub não têm custo.

> O projeto foi feito com Xcode 27 / Swift 6.4. O runner precisa de um Xcode com Swift 6.0+ e SDK do iOS 17+. Se a imagem `macos-latest` ainda tiver um Xcode mais antigo que isso, troque `xcode-version` no workflow por uma versão específica disponível no runner.

## Arquitetura

MVVM em camadas, com domínio, persistência e ViewModels num Swift Package local. Diagrama, modelo e fluxo principal em [docs/arquitetura.md](docs/arquitetura.md).

```
SplitLedger/                 app: Views SwiftUI, CurrencyTextField (UIKit), String Catalog, AppDependencies
Packages/LedgerKit/
  Sources/LedgerKit          Money, SplitCalculator, BalanceCalculator, SettlementPlanner, validação, contrato do repositório
  Sources/LedgerPersistence  CoreDataLedgerRepository (actor) e modelo Core Data em código
  Sources/LedgerPresentation ViewModels @MainActor @Observable
fastlane/                    lanes test e beta
scripts/                     ci.sh, generate-xcodeproj.rb, check-strings.py
docs/                        arquitetura, testes, ADRs
```

```mermaid
flowchart LR
  View[SwiftUI View] -->|ações| VM[ViewModel @Observable]
  VM -->|estado| View
  VM --> Domain[LedgerKit: divisão, saldos, acertos]
  VM --> Repo[(LedgerRepository)]
  Repo --> CD[(Core Data via actor)]
```

## Decisões (ADRs)

| Tema | Resumo | ADR |
|---|---|---|
| Módulos | Domínio, persistência e ViewModels num package local, testável com `swift test` | [0001](docs/adr/0001-package-de-dominio-separado.md) |
| Estado | MVVM com `@Observable`; Combine só no debounce da busca | [0002](docs/adr/0002-mvvm-com-observation.md) |
| Dinheiro | Centavos em `Int64`; divisão pelo maior resto, empate pela ordem do grupo | [0003](docs/adr/0003-dinheiro-em-centavos-e-maior-resto.md) |
| Acertos | Saldos líquidos e algoritmo guloso, ≤ n − 1 transferências | [0004](docs/adr/0004-algoritmo-de-acertos.md) |
| Persistência | Core Data atrás de um repositório, `actor` com contexto privado, modelo em código | [0005](docs/adr/0005-core-data-atras-de-repositorio-e-actor.md) |
| Concorrência | Swift 6 estrito, warnings como erro, Thread Sanitizer na CI | [0006](docs/adr/0006-swift-6-strict-concurrency-e-tsan.md) |
| UIKit | `UITextField` com máscara de centavos via `UIViewRepresentable` | [0007](docs/adr/0007-ponte-uikit-no-campo-monetario.md) |
| Testes | Grosso no package, testes de propriedade, mutação manual | [0008](docs/adr/0008-estrategia-de-testes.md) |
| i18n e a11y | String Catalog pt-BR verificado na CI, Dynamic Type, VoiceOver | [0009](docs/adr/0009-localizacao-e-acessibilidade.md) |
| Build | `.xcodeproj` gerado por script, pipeline local + Actions, Fastlane | [0010](docs/adr/0010-projeto-xcode-gerado-e-pipeline.md) |

## Regras de negócio

- **Dinheiro**: sempre centavos inteiros. R$ 100,00 dividido por 3 vira 33,34 + 33,33 + 33,33; a soma das partes é sempre o valor da despesa.
- **Divisão por peso**: pesos inteiros de 1 a 20 por pessoa na tela (ex.: casal = 2).
- **Divisão por percentual**: inteiros na tela, convertidos para pontos-base; precisa somar exatamente 100%.
- **Acertos**: o maior devedor paga ao maior credor, repetindo até zerar; no máximo `n − 1` transferências.
- **Validação**: nomes com até 60 caracteres, espaços normalizados, pelo menos 2 pessoas, nomes repetidos barrados sem diferenciar maiúsculas e acentos.

## Segurança e privacidade

- Sem rede, sem conta, sem analytics: os dados ficam só no aparelho.
- Banco SQLite com proteção de arquivo do iOS (`completeUntilFirstUserAuthentication`).
- Nenhuma credencial no repositório. A lane `beta` lê a chave da App Store Connect de variáveis de ambiente (`fastlane/.env.example`); `fastlane/.env` está no `.gitignore`.
- Bundle id `dev.ccsrasec.splitledger` e `DEVELOPMENT_TEAM` vazio.
- Falha ao abrir o banco não derruba o app: ele avisa que está sem armazenamento e segue em memória.

## Limitações conhecidas

- O app não foi executado em simulador nem aparelho nesta entrega (máquina compartilhada); a validação foi build para `generic/platform=iOS Simulator` e os 60 testes do package. Layout, teclado do campo monetário e VoiceOver não foram verificados visualmente.
- Não há edição de grupo nem de despesa: dá para criar e apagar. Remover participante com despesas exigiria uma regra de negócio que ainda não existe ([ADR 0005](docs/adr/0005-core-data-atras-de-repositorio-e-actor.md)).
- O algoritmo de acertos não garante o mínimo absoluto de transferências ([ADR 0004](docs/adr/0004-algoritmo-de-acertos.md)).
- Uma moeda só (BRL) por grupo.
- Sem testes de UI (XCUITest) nem snapshot.

## Evolução para produção

1. Edição de despesas e grupos, com regra para participante que já tem lançamentos.
2. Registrar acertos pagos como lançamentos, para o saldo zerar dentro do app.
3. XCUITest do fluxo principal e snapshots com Dynamic Type e modo escuro.
4. Sincronização entre aparelhos (CloudKit com `NSPersistentCloudKitContainer`, que encaixa no repositório atual).
5. Várias moedas por grupo, com conversão explícita na hora do lançamento.

## Contribuições

Este é um portfólio pessoal: não aceito pull requests externos (são fechados automaticamente). Leia [CONTRIBUTING.md](CONTRIBUTING.md); para relatar uma vulnerabilidade, siga o [SECURITY.md](SECURITY.md).

## Uso de IA

Usei o Claude Code (Anthropic) como assistente para acelerar a escrita de código, testes e documentação. O escopo, as decisões de arquitetura registradas nos ADRs e a revisão do que entrou no repositório ficaram comigo. A validação foi feita com os testes do package (inclusive com Thread Sanitizer), mutação manual nas regras de negócio e build do app com warnings tratados como erro.

## Licença

[MIT](LICENSE) © 2026 Chrystian Cesar dos Santos
