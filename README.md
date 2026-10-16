# EncomendasBar 0.7 — Shopee Express e painel translúcido

Esta versão usa a mesma chave e as mesmas encomendas da edição 0.5 limpa e da 0.6. Os dados ficam em `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`.

## Novidades

- **Shopee Express Brasil (SPX)** aparece na busca de transportadoras. O app envia à API 17TRACK o código de transportadora correspondente e oferece, no menu `…`, o atalho **Rastrear na 4Tracking** para a [página indicada](https://www.4tracking.net/pt/carriers/shopee-express-brazil).
- A 4Tracking é um **site externo de consulta**. A página não fornece ao app uma API pública documentada, então os dados mostrados no cartão continuam vindo da 17TRACK. No site, pode ser necessário colar o código manualmente.
- O painel usa o vidro do sistema no macOS 26 e um material translúcido nas versões anteriores. A camada escura que encobria a transparência foi removida. Texto e controles acompanham o tema claro ou escuro do macOS.
- Para **renomear**, clique no ícone de lápis ao lado da encomenda, dê dois cliques no nome ou use **Renomear…** no menu `…`. O novo nome é salvo e aparece ao reabrir o app.

## Como usar

1. Encerre a versão anterior pelo botão **Sair** e extraia o ZIP.
2. Abra `EncomendasBar-0.7.app` em um Mac Apple Silicon com macOS 13 ou posterior.
3. Ao cadastrar ou editar uma encomenda da Shopee Express Brasil, busque por **Shopee Express** e selecione a opção **Shopee Express Brasil (SPX)**.
4. Para abrir a 4Tracking, clique em `…` no cartão e depois em **Rastrear na 4Tracking**.

A chave de API pode ser obtida em [api.17track.net](https://api.17track.net/) > **Settings**. A versão 0.7 conserva a consulta de status, evento com data, local e previsão quando a 17TRACK fornece os campos. A API pode demorar mais de cinco minutos para disponibilizar os primeiros eventos; o app não inventa dados ausentes. O registro de um código e a troca de transportadora podem consumir cota da 17TRACK. Veja a [documentação oficial](https://api.17track.net/en/doc).

A chave fica em `17track-api-key.txt` e as encomendas em `encomendas.json`, na pasta de dados acima. A chave é salva em texto simples com permissão de leitura apenas para a sua conta do Mac. O app envia chave e códigos à 17TRACK; o ícone de uma transportadora pode ser carregado do site dela. Não há servidor próprio nem telemetria.

O app foi compilado e as verificações locais passaram. Uma consulta real requer a chave da sua conta e não foi executada neste pacote. A assinatura é local e o app não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

Para compilar: `swift build -c release --product EncomendasBar`. Para verificar armazenamento e leitura das respostas: `swift run CoreCheck`.
