# 0007 — `UITextField` com máscara de centavos via `UIViewRepresentable`

**Status:** aceita

## Contexto

Digitar dinheiro no celular funciona melhor no estilo de maquininha: cada dígito entra pela direita (1 → R$ 0,01 → R$ 0,12 → R$ 1,23), sem vírgula para acertar. O `TextField` do SwiftUI com `format: .currency` só converte o texto ao confirmar, aceita qualquer caractere enquanto se digita e não permite fixar o cursor.

## Decisão

`CurrencyTextField` (em `SplitLedger/Components`) envolve um `UITextField` com `UIViewRepresentable`:

- o `Coordinator` é o `UITextFieldDelegate`; em `textField(_:shouldChangeCharactersIn:replacementString:)` ele aplica a máscara, atualiza o `@Binding var amount: Money`, reescreve o texto formatado e devolve `false`;
- `textFieldDidChangeSelection` mantém o cursor sempre no fim, porque a máscara só faz sentido editando por ali;
- teclado `numberPad`, fonte `preferredFont(forTextStyle:)` com `adjustsFontForContentSizeCategory` (Dynamic Type) e `accessibilityLabel` vindo do String Catalog.

A regra da máscara fica fora do UIKit, em `CentsInputMask` no `LedgerKit`: dígito entra como centavo, texto vazio apaga o último dígito, o que não é dígito ASCII é ignorado (colar "R$ 12,50" vira 1.250 centavos) e valores acima de `Money.maximum` são recusados. Isso é testado no Mac, sem simulador.

## Alternativas consideradas

- **`TextField` + `onChange` reformatando**: o SwiftUI reposiciona o cursor depois da troca de texto e a digitação "pula"; também não há como recusar uma tecla antes de ela aparecer.
- **`TextField` com `format: .currency(code:)`**: correto ao confirmar, ruim durante a digitação, e depende do separador decimal do teclado.
- **Biblioteca de máscara de terceiros**: dependência a mais para uma regra de 20 linhas.

## Consequências

- A ponte é pequena (um arquivo) e o comportamento crítico está testado no package.
- O comportamento visual do campo (cursor, teclado) só é verificável em aparelho ou simulador; não foi executado nesta entrega (ver README, limitações).
