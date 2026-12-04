module Equipamentos
  module Envios
    # Cautela de empréstimo: o termo que quem recebe lê e aceita. Fica gravado no envio no momento do aceite.
    module Termo
      module_function

      def texto(envio, em: Time.current)
        <<~TERMO.strip
          GOVERNO DO ESTADO DO AMAPÁ
          SECRETARIA DE ESTADO DA EDUCAÇÃO
          NÚCLEO DE INFORMÁTICA - NUINFO/CAD/SEED

          CAUTELA DE EMPRÉSTIMO
          TERMO DE EMPRÉSTIMO TEMPORÁRIO DE MATERIAL OU EQUIPAMENTO (#{envio.codigo})

          1. IDENTIFICAÇÃO
          Tipo: empréstimo temporário, com prazo para devolução.
          Data da entrega: #{I18n.l(em.to_date)}
          Setor de origem: #{envio.origem_nome}
          Setor de destino: #{envio.destino_nome}
          Responsável pela entrega: #{envio.criada_por_nome}
          Responsável pelo recebimento e guarda: #{envio.responsavel_nome}, lotado(a) em #{envio.destino_nome}
          Prazo previsto para devolução: #{I18n.l(envio.previsao_devolucao)}
          Finalidade: #{envio.descricao.presence || "Uso institucional."}

          2. EQUIPAMENTOS E CONDIÇÃO NA ENTREGA
          #{equipamentos(envio)}

          3. TERMOS DE USO, GUARDA E RESPONSABILIDADE
          1. Eu, #{envio.responsavel_nome}, lotado(a) em #{envio.destino_nome}, declaro que recebi de #{envio.criada_por_nome}, pela unidade #{envio.origem_nome}, o(s) equipamento(s) identificado(s) nesta cautela e assumo a guarda e a utilização para fins exclusivamente institucionais, a partir desta data.
          2. Devo zelar pela conservação e comunicar à unidade de origem, tão logo saiba, qualquer defeito, avaria, extravio ou ocorrência que comprometa o uso ou a integridade.
          3. O equipamento permanece no setor informado. Mudança de local ou entrega a terceiros depende de comunicação e autorização prévia da unidade #{envio.origem_nome}.
          4. Comprometo-me a devolver o equipamento e os acessórios à unidade #{envio.origem_nome} até #{I18n.l(envio.previsao_devolucao)}, nas condições em que os recebi, ressalvado o desgaste do uso regular.
          5. Esta cautela formaliza a entrega e a responsabilidade pela guarda física. Não substitui os registros oficiais de controle patrimonial.
          6. Dano, extravio ou uso inadequado serão apurados conforme as normas aplicáveis, sem obrigação automática de ressarcimento.

          4. ATESTO DE RECEBIMENTO
          Declaro o recebimento físico do(s) equipamento(s) nas condições da seção 2. O recebimento não atesta, por si só, o pleno funcionamento. A avaliação técnica pode ocorrer depois.
        TERMO
      end

      def equipamentos(envio)
        envio.itens.reject(&:cancelado?).each_with_index.map { |linha, indice| linha_do_equipamento(linha, indice) }.join("\n")
      end

      def linha_do_equipamento(linha, indice)
        fotos = linha.fotos_da_entrega.attached? ? "#{linha.fotos_da_entrega.size} foto(s) anexada(s)." : "nenhuma foto anexada."
        format("%02d. %s\n    Condição na entrega: %s\n    Fotos da entrega: %s", indice + 1, descricao(linha.item), linha.observacao_da_entrega.presence || "Nada informado além do estado aparente.", fotos)
      end

      def descricao(equipamento)
        ids = { "patrimônio" => equipamento.numero_patrimonio, "serial" => equipamento.numero_serial, "identificação" => equipamento.outra_identificacao }.compact_blank
        "#{equipamento.nome} (#{ids.map { |nome, valor| "#{nome} #{valor}" }.join(', ')})"
      end
    end
  end
end
