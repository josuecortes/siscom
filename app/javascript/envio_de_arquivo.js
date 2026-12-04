// Quando o filtro da rede (PRODAP) corta um anexo, o Turbo não recebe resposta:
// o pedido nem chega no Siscom e o botão parece não fazer nada. Vale no painel
// do Hotwire (abrir chamado) e nos outros formulários com arquivo.
// A frase segue o que o campo aceita: foto de perfil é só imagem; chamado e
// documento de viagem aceitam PDF, Word e imagem.
const NOMES_DE_IMAGEM = { png: "PNG", jpg: "JPG", jpeg: "JPG", webp: "WebP", gif: "GIF", ico: "ICO" }
const MENSAGEM_DE_DOCUMENTO = "O sistema não aceitou este arquivo. Envie outro arquivo, ou mude o formato: um print do documento (PNG ou JPEG) ou um arquivo do Word."

function extensoes(campo) {
  return campo.accept.split(",").map((parte) => parte.trim().toLowerCase().replace(/^\./, "").replace(/^image\//, "")).filter(Boolean)
}

function soImagem(campo) {
  const lista = extensoes(campo)
  return lista.length > 0 && lista.every((extensao) => extensao === "*" || Object.hasOwn(NOMES_DE_IMAGEM, extensao))
}

function mensagemDeImagem(campos) {
  const nomes = []
  campos.forEach((campo) => extensoes(campo).forEach((extensao) => {
    const nome = NOMES_DE_IMAGEM[extensao]
    if (nome && !nomes.includes(nome)) nomes.push(nome)
  }))
  const lista = nomes.join(", ").replace(/, ([^,]*)$/, " ou $1")
  return `O sistema não aceitou esta imagem. Envie outra, em ${lista}.`
}

function mensagem(formulario) {
  const campos = [ ...formulario.querySelectorAll("input[type='file']") ].filter((campo) => campo.files?.length > 0)
  if (campos.length === 0) return null

  return campos.every(soImagem) ? mensagemDeImagem(campos) : MENSAGEM_DE_DOCUMENTO
}

function avisar(formulario, texto) {
  let aviso = formulario.querySelector("[data-envio-arquivo]")
  if (!aviso) {
    aviso = document.createElement("div")
    aviso.dataset.envioArquivo = "1"
    aviso.setAttribute("role", "alert")
    aviso.className = "rounded-[var(--radius-card)] border border-[var(--danger-border-soft)] bg-[var(--danger-surface)] px-5 py-4 text-sm text-[var(--danger-text)]"
    formulario.prepend(aviso)
  }
  aviso.textContent = texto
  aviso.hidden = false
  aviso.scrollIntoView({ block: "nearest" })
}

document.addEventListener("turbo:submit-end", (evento) => {
  const formulario = evento.target
  if (!(formulario instanceof HTMLFormElement)) return
  if (evento.detail.success !== false || !evento.detail.error) return

  const texto = mensagem(formulario)
  if (texto) avisar(formulario, texto)
})

document.addEventListener("change", (evento) => {
  if (!(evento.target instanceof HTMLInputElement) || evento.target.type !== "file") return

  evento.target.form?.querySelector("[data-envio-arquivo]")?.remove()
})
