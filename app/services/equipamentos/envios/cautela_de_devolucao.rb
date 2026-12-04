module Equipamentos
  module Envios
    # PDF da cautela de devolução, aberto numa aba nova para imprimir. Registra quem gerou, quando e onde.
    class CautelaDeDevolucao
      def self.gerar(envio:, gerado_por:, em: Time.current) = new(envio:, gerado_por:, em:).render

      def initialize(envio:, gerado_por:, em:)
        @envio = envio
        @gerado_por = gerado_por
        @em = em
        @linhas = envio.itens.select(&:devolvido?)
      end

      def render
        Prawn::Fonts::AFM.hide_m17n_warning = true
        pdf = Prawn::Document.new(page_size: "A4", margin: 48, compress: false)
        cabecalho(pdf)
        identificacao(pdf)
        equipamentos(pdf)
        termos(pdf)
        pdf.number_pages "Página <page> de <total>", at: [ pdf.bounds.right - 120, -12 ], size: 9
        pdf.render
      end

      private

      def cabecalho(pdf)
        pdf.text "GOVERNO DO ESTADO DO AMAPÁ", size: 10, align: :center
        pdf.text "SECRETARIA DE ESTADO DA EDUCAÇÃO", size: 10, align: :center
        pdf.text "NÚCLEO DE INFORMÁTICA - NUINFO/CAD/SEED", size: 10, align: :center
        pdf.move_down 12
        pdf.text "CAUTELA DE DEVOLUÇÃO", size: 14, style: :bold, align: :center
        pdf.text "TERMO DE DEVOLUÇÃO DE MATERIAL OU EQUIPAMENTO", size: 11, align: :center
        pdf.move_down 8
        pdf.text "Documento gerado no SISCOM por #{@gerado_por.nome} em #{I18n.l(@em, format: '%d/%m/%Y %H:%M')}.", size: 9
        pdf.text "Local da devolução: #{@envio.origem_nome}.", size: 9
        pdf.move_down 12
      end

      def identificacao(pdf)
        recebidos = @linhas.filter_map { |linha| linha.devolucao_recebida_por&.nome }.uniq
        pdf.text "1. IDENTIFICAÇÃO", size: 12, style: :bold
        pdf.move_down 4
        pdf.text "Empréstimo: #{@envio.codigo}", size: 10
        pdf.text "Quem devolve: #{@envio.responsavel_nome} (#{@envio.destino_nome})", size: 10
        pdf.text "Devolvido para: #{@envio.origem_nome}", size: 10
        pdf.text "Recebido por: #{recebidos.join(', ').presence || 'não registrado'}", size: 10
        pdf.text "Cautela de empréstimo aceita em: #{(@envio.aceita_em ? I18n.l(@envio.aceita_em, format: '%d/%m/%Y %H:%M') : 'não aceita')}", size: 10
        pdf.move_down 12
      end

      def equipamentos(pdf)
        pdf.text "2. EQUIPAMENTOS DEVOLVIDOS", size: 12, style: :bold
        pdf.move_down 4
        @linhas.each_with_index do |linha, indice|
          pdf.text format("%02d. %s", indice + 1, Termo.descricao(linha.item)), size: 10, style: :bold
          pdf.text "Condição na entrega: #{linha.observacao_da_entrega.presence || 'Nada informado.'}", size: 10
          pdf.text "Na devolução: #{linha.nome_da_condicao || 'não informada' }#{" — #{linha.observacao_da_devolucao}" if linha.observacao_da_devolucao.present?}", size: 10
          pdf.text "Devolvido em #{I18n.l(linha.devolvido_em, format: '%d/%m/%Y %H:%M')}.", size: 10 if linha.devolvido_em
          pdf.move_down 6
        end
        pdf.move_down 6
      end

      def termos(pdf)
        pdf.text "3. TERMOS", size: 12, style: :bold
        pdf.move_down 4
        pdf.text "Este documento formaliza a devolução e o recebimento físico do(s) equipamento(s) pela unidade #{@envio.origem_nome}. " \
                 "O recebimento não atesta, por si só, o pleno funcionamento. A avaliação técnica pode ocorrer depois. " \
                 "Não substitui os registros de controle patrimonial.", size: 10
        pdf.move_down 6
        pdf.text "A condição de cada equipamento é a conferida por quem recebeu a devolução. \"Com ressalva\" registra o que não voltou como saiu " \
                 "(acessório faltando, avaria ou defeito). As fotos, quando houver, ficam anexadas ao empréstimo no SISCOM.", size: 10
        return if @envio.termo.blank?

        pdf.move_down 12
        pdf.text "4. CAUTELA DE EMPRÉSTIMO ACEITA", size: 12, style: :bold
        pdf.move_down 4
        pdf.text @envio.termo, size: 9
      end
    end
  end
end
