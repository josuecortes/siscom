module Equipamentos
  module Envios
    # Fotos de prova da cautela: na entrega e na devolução. Várias por equipamento, cada uma até 2 MB.
    module Fotos
      TIPOS = %w[image/jpeg image/png image/webp].freeze
      LIMITE = 2.megabytes

      module_function

      def recusa(arquivos)
        uteis(arquivos).each do |arquivo|
          return "Cada foto pode ter no máximo 2 MB." if Anexo.grande?(arquivo, maximo: LIMITE)
          return "As fotos devem ser PNG, JPG ou WebP." unless TIPOS.include?(arquivo.content_type.to_s)
        end
        nil
      end

      def anexar(registro, nome, arquivos)
        uteis(arquivos).each { |arquivo| registro.public_send(nome).attach(arquivo) }
      end

      def uteis(arquivos)
        Array(arquivos).select { |arquivo| arquivo.respond_to?(:size) && arquivo.size.to_i.positive? }
      end
    end
  end
end
