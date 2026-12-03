import { Controller } from "@hotwired/stimulus"

// Preenche "Outra identificação" com 8 letras maiúsculas e números.
// A unicidade é conferida ao salvar: se outra pessoa já gravou o mesmo código, o servidor pede para gerar de novo.
const ALFABETO = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const TAMANHO = 8

export default class extends Controller {
  gerar() {
    const campo = this.element.querySelector("input")
    if (!campo) return

    campo.value = this.codigo()
    campo.dispatchEvent(new Event("input", { bubbles: true }))
    campo.focus()
  }

  codigo() {
    const sorteio = new Uint8Array(TAMANHO)
    crypto.getRandomValues(sorteio)
    return Array.from(sorteio, (numero) => ALFABETO[numero % ALFABETO.length]).join("")
  }
}
