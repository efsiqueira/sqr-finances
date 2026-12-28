// Segurar a busca enquanto há texto em composição só faz sentido com mouse ou
// trackpad e teclado físico (acento pendente). Teclados de toque, como o Gboard,
// compõem a palavra inteira: ali a lista filtra durante a digitação (PRD-003 §3.4).
export function holdsComposition() {
  return window.matchMedia("(any-hover: hover) and (any-pointer: fine)").matches
}
