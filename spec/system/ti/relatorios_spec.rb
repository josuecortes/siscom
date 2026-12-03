require "rails_helper"

RSpec.describe "TI: filtro de categorias do relatório", :js do
  let(:supervisor) { create(:user, nome: "SUPERVISOR").tap { |u| create(:core_concessao, user: u, modulo: "ti", papel: "supervisor") } }

  before do
    create(:ti_categoria, nome: "Rede")
    create(:ti_categoria, nome: "Hardware")
    sign_in supervisor
  end

  it "marca várias categorias, ou todas, e a escolha vai no relatório" do
    visit ti_estatisticas_path

    find("button[aria-haspopup='listbox']").click
    expect(page).to have_checked_field("Todas")
    check "REDE"
    check "HARDWARE"
    expect(page).to have_unchecked_field("Todas")
    expect(page).to have_button("Categoria, HARDWARE, REDE")
    find("button[aria-haspopup='listbox']").click
    click_on "Gerar relatório"

    expect(page).to have_current_path(/categoria_ids.*categoria_ids/, url: true)
    expect(page).to have_button("Categoria, HARDWARE, REDE")

    find("button[aria-haspopup='listbox']").click
    uncheck "REDE"
    uncheck "HARDWARE"
    expect(page).to have_checked_field("Todas")
    find("button[aria-haspopup='listbox']").click
    endereco = page.current_url
    click_on "Gerar relatório"

    expect(page).not_to have_current_path(endereco, url: true)
    expect(page.current_url).not_to include("categoria_ids")
    expect(page).to have_button("Categoria, Todas")
  end
end
