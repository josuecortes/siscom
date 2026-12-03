require "rails_helper"

RSpec.describe "TI: relatórios (estatísticas)" do
  def com_papel(papel, nome) = create(:user, nome: nome).tap { |u| create(:core_concessao, user: u, modulo: "ti", papel: papel) }

  let(:maria) { create(:user, nome: "MARIA OLIVEIRA") }
  let(:joao) { com_papel("tecnico", "JOAO TECNICO") }
  let(:redes) { create(:ti_categoria, nome: "Rede") }
  let(:internet) { create(:ti_problema, nome: "Sem internet", categoria: redes) }
  let(:impressora) { create(:ti_problema, nome: "Impressora parada", categoria: create(:ti_categoria, nome: "Hardware")) }

  def chamado(solicitacao, aberto_em, **outros)
    Ti::Chamado.create!({ problema: solicitacao, solicitante: maria, solicitante_nome: maria.nome, solicitante_email: maria.email, aberto_em: aberto_em, unidade_nome: "NUINFO" }.merge(outros))
  end

  before do
    travel_to Time.zone.local(2026, 10, 5, 10, 0)
    chamado(internet, Time.zone.local(2026, 9, 10, 9, 0), status: "finalizado", responsavel: joao, concluido_em: Time.zone.local(2026, 9, 10, 11, 0), avaliacao: 5)
    chamado(internet, Time.zone.local(2026, 9, 30, 22, 30), status: "concluido", responsavel: joao, concluido_em: Time.zone.local(2026, 10, 1, 2, 30), unidade_nome: "ASJUR")
    chamado(impressora, Time.zone.local(2026, 10, 2, 8, 0), status: "cancelado")
    chamado(impressora, Time.zone.local(2026, 10, 3, 8, 0))
    chamado(internet, Time.zone.local(2024, 1, 5, 8, 0), status: "finalizado", responsavel: joao, avaliacao: 1) # fora do período padrão (último ano)
  end

  def secao(chave, **filtros) = Ti::Estatisticas::Consultar.call(filtros: filtros).secoes.find { |item| item.chave == chave }.linhas

  it "resume o período e separa por mês (no horário local), categoria, solicitação, unidade e técnico" do
    resultado = Ti::Estatisticas::Consultar.call

    expect(resultado.resumo).to eq("Chamados abertos no período" => 4, "Atendidos (concluídos e finalizados)" => 2, "Em andamento" => 1, "Cancelados" => 1,
                                   "Tempo médio até concluir" => "3 h 0 min", "Avaliação média (1 a 5)" => 5.0)
    expect(secao("mes")).to eq([ [ "09/2026", 2, 2, 0 ], [ "10/2026", 2, 0, 1 ] ])
    expect([ secao("categoria"), secao("solicitacao") ]).to eq([ [ [ "HARDWARE", 2 ], [ "REDE", 2 ] ], [ [ "IMPRESSORA PARADA", 2 ], [ "SEM INTERNET", 2 ] ] ])
    expect(secao("unidade")).to eq([ [ "NUINFO", 3 ], [ "ASJUR", 1 ] ])
    expect(secao("tecnico")).to eq([ [ "JOAO TECNICO", 2, 2, "3 h 0 min", 5.0 ] ])
  end

  it "filtra por período, categoria e técnico" do
    expect(secao("mes", inicio: "01/01/2024", fim: "31/12/2024")).to eq([ [ "01/2024", 1, 1, 0 ] ])
    expect(secao("solicitacao", categoria_id: redes.id)).to eq([ [ "SEM INTERNET", 2 ] ])
    expect(secao("categoria", categoria_ids: [ redes.id, impressora.categoria_id ])).to eq([ [ "HARDWARE", 2 ], [ "REDE", 2 ] ])
    expect(secao("tecnico", tecnico_id: joao.id, inicio: "01/01/2024")).to eq([ [ "JOAO TECNICO", 3, 3, "3 h 0 min", 3.0 ] ])
  end

  it "lista cada solicitação e cada unidade com pelo menos um chamado" do
    21.times do |n|
      problema = create(:ti_problema, nome: format("Pedido %02d", n), categoria: redes)
      chamado(problema, Time.zone.local(2026, 9, 1, 8, 0), unidade_nome: format("Unidade %02d", n))
    end

    resultado = Ti::Estatisticas::Consultar.call
    solicitacoes = resultado.secoes.find { |item| item.chave == "solicitacao" }
    unidades = resultado.secoes.find { |item| item.chave == "unidade" }
    expect([ solicitacoes.titulo, solicitacoes.linhas.size, unidades.titulo, unidades.linhas.size ]).to eq([ "Solicitações pedidas", 23, "Unidades que pediram", 23 ])
    expect(solicitacoes.linhas.map(&:last) + unidades.linhas.map(&:last)).to all(be_positive)
  end

  it "o supervisor vê a tela, procura o técnico e exporta o Excel; o técnico não entra" do
    sign_in com_papel("supervisor", "SUPERVISOR")

    get ti_estatisticas_path
    expect(response.body).to include("Relatórios", "Chamados abertos de 06/10/2025 a 05/10/2026", "Por mês de abertura", "Solicitações pedidas", "Unidades que pediram", "JOAO TECNICO", "Exportar Excel")
    get tecnicos_ti_estatisticas_path, params: { q: "joa" }
    expect(response.parsed_body["opcoes"].pluck("rotulo")).to eq([ "JOAO TECNICO" ])
    get ti_estatisticas_path(format: :xlsx)
    expect([ response.media_type, response.body[0, 2] ]).to eq([ "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "PK" ])

    sign_in joao
    get ti_estatisticas_path
    expect(response).to have_http_status(:forbidden)
  end

  context "com o supervisor" do
    before { sign_in com_papel("supervisor", "SUPERVISOR") }

    it "o Excel obedece os filtros: só os chamados da categoria e do período escolhidos" do
      get ti_estatisticas_path(format: :xlsx), params: { inicio: "01/09/2026", fim: "30/09/2026", categoria_id: redes.id }

      textos = textos_da_planilha(response.body)
      expect(textos).to include("Relatórios da TI", "01/09/2026 a 30/09/2026", "REDE", "SEM INTERNET")
      expect(textos).not_to include("IMPRESSORA PARADA", "HARDWARE")
    end

    it "o botão Exportar envia o formulário de filtros (vale o que está preenchido, mesmo sem ter filtrado)" do
      get ti_estatisticas_path

      documento = Nokogiri::HTML(response.body)
      botao = documento.at_css("button[title='Exportar Excel']")
      expect(botao.to_h.slice("type", "form", "formaction", "formmethod", "data-turbo")).to eq("type" => "submit", "form" => "filtros_do_relatorio", "formaction" => "/ti/relatorios.xlsx",
                                                                                                "formmethod" => "get", "data-turbo" => "false")
      expect(documento.at_css("form#filtros_do_relatorio")["action"]).to eq("/ti/relatorios")
      expect(documento.at_css("[data-escolha-multipla-target='todas']")["checked"]).to eq("checked")
      expect(documento.css("input[name='categoria_ids[]']").map { |campo| campo.next.text.squish }).to eq(%w[HARDWARE REDE])
    end

    it "filtra por várias categorias ao mesmo tempo e o Excel lista as escolhidas" do
      get ti_estatisticas_path, params: { categoria_ids: [ redes.id, impressora.categoria_id ] }

      documento = Nokogiri::HTML(response.body)
      marcadas = documento.css("input[name='categoria_ids[]'][checked]").map { |campo| campo["value"].to_i }
      expect(marcadas).to contain_exactly(redes.id, impressora.categoria_id)
      expect(documento.at_css("[data-escolha-multipla-target='todas']")["checked"]).to be_nil
      expect(documento.at_css("[data-escolha-multipla-target='resumo']").text).to eq("HARDWARE, REDE")

      get ti_estatisticas_path(format: :xlsx), params: { categoria_ids: [ redes.id, impressora.categoria_id ], inicio: "01/09/2026", fim: "05/10/2026" }
      expect(textos_da_planilha(response.body)).to include("HARDWARE, REDE", "SEM INTERNET", "IMPRESSORA PARADA")
    end

    it "o Excel traz pizza e barras de progresso, com cores e legenda, em cada aba" do
      get ti_estatisticas_path(format: :xlsx), params: { inicio: "01/09/2026", fim: "05/10/2026" }

      graficos = graficos_da_planilha(response.body)
      pizzas = graficos.select { |xml| xml.include?("<c:pieChart>") }
      barras = graficos.select { |xml| xml.include?("<c:barChart>") }
      expect([ pizzas.size, barras.size ]).to eq([ 6, 6 ])
      expect(pizzas).to all(include("<c:legend>", "<c:numRef>", "<c:strRef>", "<a:srgbClr", "showPercent val='true'"))
      expect(barras).to all(include("<c:legend>", "<c:numRef>", "<c:v>Restante</c:v>", 'barDir val="bar"', 'grouping val="stacked"', "<c:max val=\"100.0\"/>", '<c:overlap val="100"/>'))
      expect(planilha_integra?(response.body)).to be(true)
      textos = textos_da_planilha(response.body)
      expect(
        %w[Participação Restante].all? { |texto| textos.include?(texto) } &&
          textos.none? { |texto| texto.match?(/\AMapa\b|Pizza —|Barras de progresso/) } &&
          graficos.none? { |xml| xml.include?("<c:title>") }
      ).to be(true)
    end

    it "fica em Administração → Relatórios, e o endereço antigo leva para lá" do
      get "/ti/estatisticas?inicio=01/09/2026"
      expect(response).to redirect_to("/ti/relatorios?inicio=01/09/2026")

      get ti_estatisticas_path
      menu = Nokogiri::HTML(response.body).css("a[href='/ti/relatorios']").map { |link| link.text.squish }
      expect(menu).to include("Relatórios")
    end
  end
end
