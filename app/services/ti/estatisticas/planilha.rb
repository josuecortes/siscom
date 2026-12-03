# O caxlsx grava coisas que o Excel recusa ou desenha errado:
# título da série como fórmula vazia, os dois gráficos da aba com o mesmo id,
# e a sobreposição da barra depois do espaço (a ordem do XML). Sem sobreposição 100,
# a parte cinza sai numa faixa acima da colorida, em vez de continuar a mesma barra.
module Axlsx
  class SeriesTitle
    def to_xml_string(str = +"")
      texto = Axlsx.trust_input ? @text.to_s : ::CGI.escapeHTML(Axlsx.sanitize(@text.to_s))
      str << "<c:tx><c:v>" << texto << "</c:v></c:tx>"
    end
  end

  class GraphicFrame
    def to_xml_string(str = +"")
      identificador = (@anchor.index + 1).to_s
      str << "<xdr:graphicFrame>"
      str << "<xdr:nvGraphicFramePr>"
      str << %(<xdr:cNvPr id="#{identificador}" name="grafico_#{identificador}"/>)
      str << "<xdr:cNvGraphicFramePr/>"
      str << "</xdr:nvGraphicFramePr>"
      str << "<xdr:xfrm>"
      str << %(<a:off x="0" y="0"/>)
      str << %(<a:ext cx="0" cy="0"/>)
      str << "</xdr:xfrm>"
      str << "<a:graphic>"
      str << %(<a:graphicData uri="#{XML_NS_C}">)
      str << %(<c:chart xmlns:c="#{XML_NS_C}" xmlns:r="#{XML_NS_R}" r:id="#{rId}"/>)
      str << "</a:graphicData>"
      str << "</a:graphic>"
      str << "</xdr:graphicFrame>"
    end
  end

  class BarChart
    def to_xml_string(str = +"")
      super do
        str << "<c:barChart>"
        str << %(<c:barDir val="#{bar_dir}"/>)
        str << %(<c:grouping val="#{grouping}"/>)
        str << %(<c:varyColors val="#{vary_colors}"/>)
        @series.each { |ser| ser.to_xml_string(str) }
        @d_lbls.to_xml_string(str) if @d_lbls
        str << %(<c:gapWidth val="#{@gap_width}"/>) unless @gap_width.nil?
        str << %(<c:overlap val="#{@overlap}"/>) unless @overlap.nil?
        str << %(<c:shape val="#{@shape}"/>) unless @shape.nil?
        axes.to_xml_string(str, ids: true)
        str << "</c:barChart>"
        axes.to_xml_string(str)
      end
    end
  end
end

module Ti
  module Estatisticas
    # Monta o Excel (.xlsx) das estatísticas: uma aba de resumo e uma por seção.
    # Cada aba leva um gráfico de pizza e um de barras de progresso (a parte de cada
    # item no total, de 0 a 100%), com cores, rótulos e um mapa que explica cada cor.
    module Planilha
      CORES = %w[2563EB 16A34A D97706 DC2626 7C3AED 0891B2 DB2777 65A30D 4F46E5 0F766E EA580C 0369A1 BE185D 4338CA CA8A04 0E7490 9333EA B45309 15803D 1D4ED8].freeze
      COR_RESTANTE = "CBD5E1"
      PARTES_DO_RESUMO = {
        "Atendidos (concluídos e finalizados)" => "Atendidos",
        "Em andamento" => "Em andamento",
        "Cancelados" => "Cancelados"
      }.freeze
      COL_FIM_GRAFICO = 5
      COL_MAPA = 6
      COL_ITEM = 7
      COL_QTD = 8
      COL_PART = 9
      COL_RESTO = 10
      # A barra invertida evita as aspas no formato. Com aspas, o caxlsx quebra o XML
      # (formatCode="0.0"%"") e o Excel abre o arquivo só depois de apagar os gráficos.
      # O número já está de 0 a 100; \% mostra o sinal sem multiplicar de novo.
      FORMATO_PERCENTUAL = "0.0\\%"

      module_function

      def gerar(resultado)
        pacote = Axlsx::Package.new
        pacote.workbook.tap do |pasta|
          estilos = estilos(pasta)
          aba_resumo(pasta, resultado, estilos)
          resultado.secoes.each { |secao| aba_secao(pasta, secao, estilos) }
        end
        pacote.to_stream.read
      end

      def estilos(pasta)
        {
          negrito: pasta.styles.add_style(b: true),
          cabecalho_mapa: pasta.styles.add_style(b: true, bg_color: "E2E8F0"),
          percentual: pasta.styles.add_style(format_code: FORMATO_PERCENTUAL),
          nota: pasta.styles.add_style(i: true, fg_color: "475569"),
          cores: {}
        }
      end

      def estilo_cor(pasta, estilos, hex)
        estilos[:cores][hex] ||= pasta.styles.add_style(bg_color: hex, fg_color: hex)
      end

      def aba_resumo(pasta, resultado, estilos)
        pasta.add_worksheet(name: "Resumo") do |aba|
          negrito = estilos[:negrito]
          aba.add_row [ "Relatórios da TI" ], style: negrito
          aba.add_row [ "Período (data de abertura)", "#{I18n.l(resultado.inicio)} a #{I18n.l(resultado.fim)}" ]
          aba.add_row [ "Categoria", texto_categorias(resultado) ]
          aba.add_row [ "Técnico", resultado.tecnico&.nome || "Todos" ]
          aba.add_row [ "Gerado em", I18n.l(Time.current, format: "%d/%m/%Y %H:%M") ]
          aba.add_row []
          resultado.resumo.each { |rotulo, valor| aba.add_row [ rotulo, valor ], style: [ negrito, nil ] }
          desenhar(aba, pasta, estilos, itens_do_resumo(resultado))
          aba.column_widths 46, 42, 12, 12, 12, 8, 14, 42, 16, 18, 16
        end
      end

      def aba_secao(pasta, secao, estilos)
        pasta.add_worksheet(name: secao.titulo.first(28)) do |aba|
          aba.add_row secao.colunas, style: estilos[:negrito]
          secao.linhas.each { |linha| aba.add_row linha }
          desenhar(aba, pasta, estilos, itens_da_secao(secao))
          aba.column_widths 36, 18, 18, 28, 22, 8, 14, 42, 16, 18, 16
        end
      end

      def texto_categorias(resultado)
        nomes = resultado.categorias.map(&:nome)
        nomes.empty? ? "Todas" : nomes.join(", ")
      end

      def itens_do_resumo(resultado)
        PARTES_DO_RESUMO.filter_map do |rotulo, curto|
          valor = resultado.resumo[rotulo]
          [ curto, valor ] if valor.is_a?(Numeric) && valor.positive?
        end
      end

      def itens_da_secao(secao)
        indice = secao.colunas.index("Chamados") || secao.colunas.index("Abertos")
        return [] unless indice

        secao.linhas.filter_map do |linha|
          valor = linha[indice]
          [ linha[0].to_s, valor ] if valor.is_a?(Numeric) && valor.positive?
        end
      end

      def desenhar(aba, pasta, estilos, itens)
        return if itens.empty?

        # Uma linha em branco depois da tabela, e outra entre os dois gráficos.
        # O gráfico termina antes da coluna do mapa, então fica uma coluna livre no meio.
        partes = com_participacao(itens)
        linha_pizza = aba.rows.size + 1
        mapa_pizza = escrever_mapa(aba, pasta, estilos, linha_pizza, partes, "Cada fatia é a quantidade do item no total desta aba. A legenda do gráfico repete as cores.")
        altura = [ 12, partes.size + 6 ].max
        grafico_pizza(aba, mapa_pizza, linha_pizza, altura)

        linha_barra = linha_pizza + altura + 1
        mapa_barras = escrever_mapa(aba, pasta, estilos, linha_barra, partes, "A barra colorida é a parte do item no total. A cinza é o que falta para 100%.")
        grafico_barras(aba, mapa_barras, linha_barra, altura)
      end

      def com_participacao(itens)
        total = itens.sum { |_nome, quantidade| quantidade.to_f }
        itens.map do |nome, quantidade|
          participacao = (quantidade.to_f / total * 100).round(1)
          participacao = 0.1 if participacao.zero?
          [ nome, quantidade, participacao, [ (100 - participacao).round(1), 0 ].max ]
        end
      end

      def escrever_mapa(aba, pasta, estilos, linha, partes, nota)
        [ "Cor", "Item", "Quantidade", "Participação", "Restante" ].each_with_index do |texto, indice|
          escrever(aba, linha, COL_MAPA + indice, texto, estilos[:cabecalho_mapa])
        end

        linhas = partes.each_with_index.map { |parte, indice| linha_do_mapa(aba, pasta, estilos, linha + 1 + indice, parte, indice) }
        escrever(aba, linha + partes.size + 1, COL_ITEM, nota, estilos[:nota])
        { nomes: linhas.map { |linha| linha[:nome] }, quantidades: linhas.map { |linha| linha[:quantidade] },
          participacoes: linhas.map { |linha| linha[:participacao] }, restantes: linhas.map { |linha| linha[:restante] },
          titulo_quantidade: aba.rows[linha].cells[COL_QTD], titulo_participacao: aba.rows[linha].cells[COL_PART],
          titulo_restante: aba.rows[linha].cells[COL_RESTO], cores: partes.each_index.map { |indice| CORES[indice % CORES.size] } }
      end

      def linha_do_mapa(aba, pasta, estilos, linha, parte, indice)
        nome, quantidade, participacao, restante = parte
        cor = CORES[indice % CORES.size]
        escrever(aba, linha, COL_MAPA, "■", estilo_cor(pasta, estilos, cor))
        { nome: escrever(aba, linha, COL_ITEM, nome), quantidade: escrever(aba, linha, COL_QTD, quantidade),
          participacao: escrever(aba, linha, COL_PART, participacao, estilos[:percentual]),
          restante: escrever(aba, linha, COL_RESTO, restante, estilos[:percentual]) }
      end

      def grafico_pizza(aba, mapa, linha, altura)
        aba.add_chart(Axlsx::PieChart, start_at: [ 0, linha ], end_at: [ COL_FIM_GRAFICO, linha + altura ], legend_position: :r) do |chart|
          chart.add_series data: mapa[:quantidades], labels: mapa[:nomes], colors: mapa[:cores], title: mapa[:titulo_quantidade]
          chart.d_lbls.show_val = true
          chart.d_lbls.show_percent = true
          chart.d_lbls.show_legend_key = true
          chart.d_lbls.show_cat_name = false
          chart.d_lbls.d_lbl_pos = :outEnd
          chart.d_lbls.show_leader_lines = true
        end
      end

      def grafico_barras(aba, mapa, linha, altura)
        aba.add_chart(Axlsx::BarChart, start_at: [ 0, linha ], end_at: [ COL_FIM_GRAFICO, linha + altura ],
                      bar_dir: :bar, grouping: :stacked, gap_width: 40, overlap: 100, legend_position: :b) do |chart|
          chart.add_series data: mapa[:participacoes], labels: mapa[:nomes], colors: mapa[:cores], title: mapa[:titulo_participacao]
          chart.add_series data: mapa[:restantes], labels: mapa[:nomes], title: mapa[:titulo_restante], series_color: COR_RESTANTE
          chart.d_lbls.show_val = true
          chart.val_axis.scaling.min = 0.0
          chart.val_axis.scaling.max = 100.0
          chart.val_axis.format_code = FORMATO_PERCENTUAL
          chart.val_axis.gridlines = false
          chart.cat_axis.gridlines = false
        end
      end

      def escrever(aba, linha, coluna, valor, estilo = nil)
        aba.add_row([]) while aba.rows.size <= linha
        fileira = aba.rows[linha]
        fileira.add_cell(nil) while fileira.cells.size < coluna
        fileira.add_cell(valor, estilo ? { style: estilo } : {})
      end
    end
  end
end
