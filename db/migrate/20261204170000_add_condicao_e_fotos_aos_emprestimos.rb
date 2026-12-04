class AddCondicaoEFotosAosEmprestimos < ActiveRecord::Migration[8.1]
  def change
    add_column :equipamentos_itens_movimentacao, :observacao_da_entrega, :text
    add_column :equipamentos_itens_movimentacao, :condicao_da_devolucao, :string
  end
end