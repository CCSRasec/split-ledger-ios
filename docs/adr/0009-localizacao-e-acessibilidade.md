# 0009 — Localização com String Catalog e acessibilidade

**Status:** aceita

## Contexto

O público principal fala português, mas o código e as chaves ficam em inglês. O app mostra valores e saldos, informação que não pode depender só de cor.

## Decisão

**Localização**

- `Localizable.xcstrings` no app, com inglês como idioma de origem e tradução **pt-BR completa**. Aparelho em português vê tudo em pt-BR.
- Chaves são o próprio texto em inglês (`Text("Settle up")`, `String(localized:)`), com interpolação (`"\(from) pays \(amount) to \(to)"`) e argumentos posicionais na tradução (`%1$@ paga %2$@ a %3$@`).
- O package não tem strings visíveis: erros são `enum` (`GroupValidationError`, `SplitError`) e o app traduz em `Messages.swift`.
- `scripts/check-strings.py` lê as strings que o compilador extraiu (`.stringsdata`) e falha se alguma não tem tradução pt-BR ou se o catálogo tem chave sem uso. Roda no `scripts/ci.sh` depois do build.
- Moeda e datas usam `FormatStyle` com `Locale.autoupdatingCurrent`; a moeda é sempre BRL.

**Acessibilidade**

- Fontes do sistema em tudo (Dynamic Type); o campo UIKit usa `adjustsFontForContentSizeCategory`.
- Linhas de saldo e de despesa usam `.accessibilityElement(children: .combine)`, para o VoiceOver ler "Bruno, deve R$ 30,00" de uma vez.
- Saldo não depende só de cor: há ícone (↙ recebe, ↗ deve) e texto ("recebe", "deve", "quite"); o ícone é escondido do VoiceOver para não duplicar.
- Linha de despesa troca de horizontal para vertical com `ViewThatFits` quando a fonte cresce.
- Ações destrutivas (apagar grupo) pedem confirmação.

## Alternativas consideradas

- **Português como idioma de origem**: mais direto para o público, mas mistura idiomas no código e dificulta abrir para outros idiomas.
- **`Localizable.strings` clássico**: sem verificação de chaves e sem plural/variações no mesmo arquivo.

## Consequências

- Toda string nova precisa entrar no catálogo; a CI barra se esquecer.
- A auditoria de acessibilidade em aparelho (VoiceOver, maior tamanho de fonte) não foi executada nesta entrega.
