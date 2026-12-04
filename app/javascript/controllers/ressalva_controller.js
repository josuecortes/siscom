import { Controller } from "@hotwired/stimulus"

// Na devolução, a descrição fica obrigatória quando o equipamento volta com ressalva.
export default class extends Controller {
  static targets = [ "texto" ]

  exigir(evento) {
    this.textoTarget.required = evento.target.value === "com_ressalva"
  }
}
