module Equipamentos
  module Itens
    # Excel (.xlsx) da lista de equipamentos, com os filtros da tela (porta de exportar_excel.xlsx.axlsx):
    # cabeçalho com quem gerou e quando, e as peças de cada kit juntas.
    module Planilha
      COLUNAS = [ "Código do kit", "Identificação do kit", "Tipo", "Marca", "Modelo", "Número serial", "Patrimônio", "Outra identificação", "Situação", "Disponibilidade", "Unidade",
                  "Em movimentação para", "Emprestado para", "Contrato/Referência", "Processo", "Garantia (meses)", "Host", "IP", "MAC", "Ativo de rede", "Localização física", "Rack", "Descrição",
                  "Cadastrado em" ].freeze
      COLUNAS_DA_VIAGEM = [ "Origem da movimentação", "Destino da movimentação", "Recebido em", "Enviado por", "Recebido por" ].freeze
      POSICAO_DA_VIAGEM = COLUNAS.index("Em movimentação para") + 1
      COLUNAS_DO_TRAJETO = COLUNAS.dup.insert(POSICAO_DA_VIAGEM, *COLUNAS_DA_VIAGEM).freeze

      module_function

      def gerar(itens, gerado_por:)
        destinos = destinos_em_aberto(itens)
        pacote = Axlsx::Package.new
        pacote.workbook.tap do |pasta|
          negrito = pasta.styles.add_style(b: true)
          pasta.add_worksheet(name: "Equipamentos") do |aba|
            aba.add_row [ "Relatório de equipamentos" ], style: negrito
            aba.add_row [ "Gerado por", gerado_por.nome ]
            aba.add_row [ "Gerado em", I18n.l(Time.current, format: "%d/%m/%Y %H:%M") ]
            aba.add_row [ "Total de equipamentos", itens.count ]
            aba.add_row []
            aba.add_row COLUNAS, style: negrito
            itens.find_each(batch_size: 500) { |item| aba.add_row linha(item, destinos[item.id]), types: [ :string ] * COLUNAS.size }
          end
        end
        pacote.to_stream.read
      end

      # Uma linha por viagem recebida da origem ao destino. A coluna Unidade continua sendo onde o equipamento está hoje.
      def gerar_trajeto(itens, origem_id:, destino_id:, gerado_por:)
        viagens = Equipamentos::ItemMovimentacao.recebidas_entre(origem_id, destino_id).where(item_id: itens.select(:id))
        destinos = destinos_em_aberto(itens.where(id: viagens.select(:item_id)))
        pacote = Axlsx::Package.new
        pacote.workbook.tap do |pasta|
          negrito = pasta.styles.add_style(b: true)
          pasta.add_worksheet(name: "Equipamentos") do |aba|
            aba.add_row [ "Relatório de equipamentos" ], style: negrito
            aba.add_row [ "Gerado por", gerado_por.nome ]
            aba.add_row [ "Gerado em", I18n.l(Time.current, format: "%d/%m/%Y %H:%M") ]
            aba.add_row [ "Total de equipamentos", viagens.distinct.count(:item_id) ]
            aba.add_row [ "Total de movimentações", viagens.count ]
            aba.add_row []
            aba.add_row COLUNAS_DO_TRAJETO, style: negrito
            viagens.includes(:movimentacao, :item, :recebido_por).find_each(batch_size: 500) do |viagem|
              aba.add_row linha_da_viagem(viagem, destinos[viagem.item_id]), types: [ :string ] * COLUNAS_DO_TRAJETO.size
            end
          end
        end
        pacote.to_stream.read
      end

      # Unidade de destino do envio ainda não recebido. Só entra na linha quando a disponibilidade é "Em movimentação".
      def destinos_em_aberto(itens)
        Equipamentos::ItemMovimentacao.where(status: "pendente", item_id: itens.where(situacao: "em_movimentacao").select(:id))
                                      .joins(:movimentacao)
                                      .pluck("equipamentos_itens_movimentacao.item_id", "equipamentos_movimentacoes.destino_nome").to_h
      end

      def linha(item, destino = nil)
        [ item.codigo_kit, item.identificacao_kit, item.tipo_equipamento, item.marca, item.modelo, item.numero_serial, item.numero_patrimonio, item.outra_identificacao, item.nome_do_status,
          item.nome_da_situacao, item.unidade_nome, (destino if item.em_movimentacao?), item.posse_unidade_nome, item.contrato, item.processo, item.garantia, item.host, item.ip, item.mac, item.ativo_de_rede,
          item.localizacao_fisica, item.rack, item.descricao, I18n.l(item.created_at, format: "%d/%m/%Y %H:%M") ].map { |valor| valor.to_s }
      end

      def linha_da_viagem(viagem, destino_aberto)
        envio = viagem.movimentacao
        linha(viagem.item, destino_aberto).insert(POSICAO_DA_VIAGEM, envio.origem_nome, envio.destino_nome, data_hora(viagem.recebido_em), envio.criada_por_nome, viagem.recebido_por&.nome)
                                          .map { |valor| valor.to_s }
      end

      def data_hora(valor) = (I18n.l(valor, format: "%d/%m/%Y %H:%M") if valor)
    end
  end
end
