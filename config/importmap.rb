# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
pin "confirmacao"
pin "pwa"
pin "sons"
pin "arquivos"
pin "envio_de_arquivo"
pin "sessao"
pin "aba"
pin "leaflet" # @1.9.4
