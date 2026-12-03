require "zip"

# Lê o texto das células de um .xlsx gerado pelo sistema (para conferir o que foi exportado).
module LeituraDePlanilha
  def textos_da_planilha(conteudo)
    xml = +""
    Zip::File.open_buffer(StringIO.new(conteudo)) do |zip|
      zip.glob("xl/{sharedStrings.xml,worksheets/*.xml}").each { |parte| xml << parte.get_input_stream.read.force_encoding(Encoding::UTF_8) << " " }
    end
    xml.scan(%r{<t[^>]*>([^<]*)</t>|<v>([^<]*)</v>}).flatten.compact.map { |texto| CGI.unescapeHTML(texto) }
  end

  def graficos_da_planilha(conteudo)
    Zip::File.open_buffer(StringIO.new(conteudo)).glob("xl/charts/chart*.xml").map { |parte| parte.get_input_stream.read.force_encoding(Encoding::UTF_8) }
  end

  # O Excel mostra "encontramos um problema" e apaga o gráfico quando o XML não abre
  # ou quando os dois gráficos da aba repetem o mesmo identificador.
  def planilha_integra?(conteudo)
    Zip::File.open_buffer(StringIO.new(conteudo)) do |zip|
      zip.glob("xl/**/*.xml").each do |parte|
        xml = parte.get_input_stream.read
        return false if xml.include?("<c:f></c:f>")

        Nokogiri::XML(xml) { |config| config.strict }
      end
      zip.glob("xl/drawings/drawing*.xml").each do |parte|
        ids = parte.get_input_stream.read.scan(/cNvPr id="(\d+)"/).flatten
        return false if ids.empty? || ids.uniq.size != ids.size || ids.any? { |id| id.to_i < 1 }
      end
    end
    true
  rescue Nokogiri::XML::SyntaxError
    false
  end
end

RSpec.configure { |config| config.include LeituraDePlanilha, type: :request }
