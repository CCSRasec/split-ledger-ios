# 0010 — Projeto Xcode gerado por script, pipeline local e no Actions, Fastlane

**Status:** aceita

## Contexto

`project.pbxproj` escrito à mão é frágil e gera conflito de merge. Também queremos uma única pipeline que rode igual na máquina e na nuvem, sem custo e sem simulador.

## Decisão

- **`scripts/generate-xcodeproj.rb`** gera o `SplitLedger.xcodeproj` com a gem `xcodeproj` (a mesma usada pelo CocoaPods): target iOS 17, referência ao package local, os três produtos, String Catalog, assets e todas as build settings (Swift 6, concorrência estrita, warnings como erro, bundle id `dev.ccsrasec.splitledger`, `DEVELOPMENT_TEAM` vazio). O projeto gerado é versionado, então quem só quer abrir no Xcode não precisa da gem.
- **`scripts/ci.sh`**: `swift format lint --strict` → `swift test` com cobertura → `swift test --sanitize=thread` → `xcodebuild build` para `generic/platform=iOS Simulator` (não liga simulador) → conferência das traduções. Ferramentas opcionais (`swiftlint`, `xcbeautify`) são usadas só se existirem.
- **GitHub Actions** (`.github/workflows/ci.yml`) roda o mesmo `scripts/ci.sh` em `macos-latest`, com o Xcode estável mais recente, cache do SwiftPM, `permissions: contents: read` e cancelamento de execuções antigas. Em repositório público, o runner é gratuito.
- **Fastlane**: lane `test` chama o `scripts/ci.sh`; lane `beta` (documentada, não executada) usa chave da App Store Connect API vinda de variáveis de ambiente, incrementa o build pelo último do TestFlight, gera o `.ipa` e envia. Nenhuma credencial no repositório.

## Alternativas consideradas

- **XcodeGen ou Tuist**: melhores para projetos grandes, mas não estão instalados e seriam mais uma ferramenta para quem clona.
- **Pastas sincronizadas do Xcode 16** (`PBXFileSystemSynchronizedRootGroup`): evitam regenerar ao criar arquivo, mas amarram o projeto ao Xcode 16+ e dão menos controle explícito.
- **`xcodebuild test` no simulador na CI**: exigiria simulador e quadruplicaria o tempo; os testes que importam já rodam com `swift test`.

## Consequências

- Criou arquivo novo no app? Rode `ruby scripts/generate-xcodeproj.rb`.
- O projeto foi feito com Xcode 27 / Swift 6.4. O runner `macos-latest` precisa ter um Xcode com Swift 6.0 ou mais novo e SDK do iOS 17+; versões antigas do runner podem não compilar (ver README).
