module Equipamentos
  # Um equipamento dentro de um envio. Movimentação: pendente → recebido (ou cancelado).
  # Empréstimo/cautela: pendente → emprestado (termo aceito) → devolucao_pendente → devolvido (ou cancelado).
  class ItemMovimentacao < ApplicationRecord
    self.table_name = "equipamentos_itens_movimentacao"

    STATUS = { "pendente" => "Aguardando recebimento", "recebido" => "Recebido", "cancelado" => "Cancelado", "emprestado" => "Emprestado",
               "devolucao_pendente" => "Devolução aguardando recebimento", "devolvido" => "Devolvido" }.freeze
    CONDICOES = { "ok" => "Em ordem", "com_ressalva" => "Com ressalva" }.freeze
    ABERTOS = %w[pendente emprestado devolucao_pendente].freeze

    belongs_to :movimentacao, class_name: "Equipamentos::Movimentacao", inverse_of: :itens
    belongs_to :item, class_name: "Equipamentos::Item", inverse_of: :itens_de_movimentacao
    belongs_to :recebido_por, class_name: "User", optional: true
    belongs_to :cancelado_por, class_name: "User", optional: true
    belongs_to :devolver_para, class_name: "User", optional: true
    belongs_to :devolucao_recebida_por, class_name: "User", optional: true
    has_many_attached :fotos_da_entrega
    has_many_attached :fotos_da_devolucao

    enum :status, STATUS.keys.index_by(&:itself), validate: true
    validates :condicao_da_devolucao, inclusion: { in: CONDICOES.keys }, allow_nil: true

    scope :abertos, -> { where(status: ABERTOS) }

    # Movimentação definitiva já recebida: o equipamento saiu da origem e passou a ser do destino.
    def self.recebidas_entre(origem_id, destino_id)
      where(status: "recebido").joins(:movimentacao).merge(
        Equipamentos::Movimentacao.definitivas.where(origem_rh_unidade_id: origem_id, destino_rh_unidade_id: destino_id)
      )
    end

    def nome_do_status = STATUS[status]
    def nome_da_condicao = CONDICOES[condicao_da_devolucao]
    def aberto? = ABERTOS.include?(status)
  end
end
