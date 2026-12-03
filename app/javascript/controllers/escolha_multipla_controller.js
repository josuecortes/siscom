import { Controller } from "@hotwired/stimulus"

// Caixas de um filtro: "Todas" sozinha, ou uma ou mais opções.
// O botão mostra o que está marcado. "Todas" não entra no formulário.
export default class extends Controller {
  static targets = ["botao", "menu", "resumo", "todas", "opcao"]

  connect() {
    this.atualizar()
  }

  alternar() {
    this.menuTarget.classList.contains("hidden") ? this.abrir() : this.fechar()
  }

  abrir() {
    this.menuTarget.classList.remove("hidden")
    this.botaoTarget.setAttribute("aria-expanded", "true")
  }

  fechar() {
    this.menuTarget.classList.add("hidden")
    this.botaoTarget.setAttribute("aria-expanded", "false")
  }

  fecharFora(event) {
    if (!this.element.contains(event.target)) this.fechar()
  }

  marcarTodas() {
    if (this.todasTarget.checked) {
      this.opcaoTargets.forEach((caixa) => { caixa.checked = false })
    } else if (!this.opcaoTargets.some((caixa) => caixa.checked)) {
      this.todasTarget.checked = true
    }
    this.atualizar()
  }

  marcarOpcao() {
    this.todasTarget.checked = !this.opcaoTargets.some((caixa) => caixa.checked)
    this.atualizar()
  }

  atualizar() {
    const marcadas = this.opcaoTargets.filter((caixa) => caixa.checked)
    const texto = marcadas.length === 0 ? "Todas" : marcadas.map((caixa) => caixa.dataset.rotulo).join(", ")
    this.resumoTarget.textContent = texto
    this.botaoTarget.title = texto
    this.botaoTarget.setAttribute("aria-label", `Categoria, ${texto}`)
  }
}
