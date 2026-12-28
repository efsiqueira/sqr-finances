// Só um acento solto (tecla morta) segura a busca: trocar o campo nesse momento
// daria "Caf´é". Palavras em composição, como no Gboard, seguem filtrando
// (PRD-003 §3.4). Decide pelo texto pendente, porque há celulares que se
// declaram com mouse. Composições longas (chinês, japonês) não são seguradas.
export function holdsComposition(text) {
  return /^[´`^~¨'"\u02C6\u02DC\u00B8]$/.test(text ?? "")
}
