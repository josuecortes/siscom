// Todo arquivo enviado ao sistema tem no máximo 1 MB (regra do sistema; o servidor confere de novo, em Anexo).
// Para a pessoa não esbarrar nisso com foto de celular:
// - imagem acima do limite é reduzida aqui mesmo (tamanho e qualidade) até caber, e vai como JPG;
// - documento (PDF etc.) acima do limite é recusado na hora, com o aviso embaixo do campo, antes de enviar.
// Vale para qualquer <input type="file"> do sistema, sem precisar marcar nada no campo.
const LIMITE = 1024 * 1024
const LADOS = [ 1920, 1600, 1280, 1024, 800 ]
const QUALIDADES = [ 0.85, 0.72, 0.6 ]
const REDUZIVEIS = [ "image/jpeg", "image/png", "image/webp" ]

// O padrão é 1 MB. A foto da cautela (entrega e devolução) marca data-limite-mb="2".
const limiteDe = (campo) => {
  const mb = Number(campo.dataset.limiteMb)
  return Number.isFinite(mb) && mb > 0 ? Math.round(mb * 1024 * 1024) : LIMITE
}

const tamanho = (bytes) => bytes >= 1024 * 1024 ? `${(bytes / (1024 * 1024)).toFixed(1).replace(".", ",")} MB` : `${Math.max(1, Math.round(bytes / 1024))} KB`

function avisar(campo, texto, erro) {
  let aviso = campo.parentElement.querySelector("[data-arquivo-aviso]")
  if (!aviso) {
    aviso = document.createElement("p")
    aviso.dataset.arquivoAviso = "1"
    campo.after(aviso)
  }
  aviso.setAttribute("role", erro ? "alert" : "status")
  aviso.className = `mt-1.5 w-full basis-full text-sm ${erro ? "text-[var(--danger-text)]" : "text-[var(--text-secondary)]"}`
  aviso.textContent = texto
  aviso.hidden = !texto
}

function paraBlob(tela, qualidade) {
  return new Promise((resolve) => tela.toBlob(resolve, "image/jpeg", qualidade))
}

// Devolve a imagem em JPG dentro do limite, ou null se nem no menor tamanho coube (ou se não deu para ler).
async function reduzir(arquivo, limite) {
  let imagem
  try {
    imagem = await createImageBitmap(arquivo)
  } catch {
    return null
  }
  for (const lado of LADOS) {
    const escala = Math.min(1, lado / Math.max(imagem.width, imagem.height))
    const tela = document.createElement("canvas")
    tela.width = Math.round(imagem.width * escala)
    tela.height = Math.round(imagem.height * escala)
    const pincel = tela.getContext("2d")
    pincel.fillStyle = "#ffffff" // PNG com transparência vira fundo branco no JPG
    pincel.fillRect(0, 0, tela.width, tela.height)
    pincel.drawImage(imagem, 0, 0, tela.width, tela.height)
    for (const qualidade of QUALIDADES) {
      const blob = await paraBlob(tela, qualidade)
      if (blob && blob.size <= limite) return new File([ blob ], arquivo.name.replace(/\.[^.]+$/, "") + ".jpg", { type: "image/jpeg", lastModified: arquivo.lastModified })
    }
  }
  return null
}

async function conferir(campo) {
  const limite = limiteDe(campo)
  const legenda = tamanho(limite)
  const arquivos = [ ...campo.files ]
  if (arquivos.every((arquivo) => arquivo.size <= limite)) return avisar(campo, "", false)

  const formulario = campo.form
  if (formulario) formulario.dataset.arquivosEmPreparo = String(Number(formulario.dataset.arquivosEmPreparo || 0) + 1)
  avisar(campo, "Preparando o arquivo…", false)
  try {
    const prontos = new DataTransfer()
    const reduzidos = []
    for (const arquivo of arquivos) {
      if (arquivo.size <= limite) {
        prontos.items.add(arquivo)
        continue
      }
      const menor = REDUZIVEIS.includes(arquivo.type) ? await reduzir(arquivo, limite) : null
      if (!menor) {
        campo.value = "" // nada vai: a pessoa escolhe de novo
        campo.dispatchEvent(new CustomEvent("siscom:arquivo-recusado", { bubbles: true }))
        return avisar(campo, `"${arquivo.name}" tem ${tamanho(arquivo.size)}. O limite é ${legenda} por arquivo: reduza o arquivo (ou divida o documento) e escolha de novo.`, true)
      }
      prontos.items.add(menor)
      reduzidos.push(`${arquivo.name}: de ${tamanho(arquivo.size)} para ${tamanho(menor.size)}`)
    }
    campo.files = prontos.files
    avisar(campo, `Imagem reduzida para caber em ${legenda} (${reduzidos.join("; ")}).`, false)
  } finally {
    if (formulario) formulario.dataset.arquivosEmPreparo = String(Math.max(0, Number(formulario.dataset.arquivosEmPreparo || 1) - 1))
  }
}

function listarFotos(campo) {
  const destino = campo.parentElement?.querySelector("[data-fotos-escolhidas]")
  if (!destino) return
  const nomes = [ ...campo.files ].map((arquivo) => arquivo.name)
  destino.textContent = nomes.length === 0 ? "Nenhuma foto escolhida." : nomes.join(", ")
}

document.addEventListener("change", async (evento) => {
  if (!(evento.target instanceof HTMLInputElement) || evento.target.type !== "file") return
  await conferir(evento.target)
  listarFotos(evento.target)
})

// Enquanto uma imagem está sendo reduzida, o formulário espera (senão iria o arquivo grande).
// Campo de arquivo vazio ainda vai no pedido como arquivo. Numa lista grande (um campo por
// equipamento) isso passa de 128 e o servidor recusa o envio inteiro, sem gravar nada.
document.addEventListener("submit", (evento) => {
  const formulario = evento.target
  if (!(formulario instanceof HTMLFormElement)) return
  if (Number(formulario.dataset.arquivosEmPreparo || 0) > 0) {
    evento.preventDefault()
    evento.stopImmediatePropagation()
    return
  }
  formulario.querySelectorAll("input[type=file]:not(:disabled)").forEach((campo) => {
    if (campo.files.length === 0) campo.disabled = true
  })
}, true)

document.addEventListener("turbo:submit-end", (evento) => {
  const formulario = evento.target
  if (!(formulario instanceof HTMLFormElement) || evento.detail.success) return
  formulario.querySelectorAll("input[type=file]").forEach((campo) => {
    const bloco = campo.closest("[data-selecao-detalhe]")
    if (bloco?.hidden) return
    campo.disabled = false
  })
})
