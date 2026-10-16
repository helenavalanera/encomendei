# EncomendasBar 0.7.1 — edição completa da encomenda

Esta versão usa a mesma chave e as mesmas encomendas das versões 0.5, 0.6 e 0.7. Os dados continuam em `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`.

## Novidades

- O lápis ao lado da encomenda, dois cliques no nome ou **Editar nome, código e transportadora…** no menu `…` abrem a edição dos três campos.
- Alterar apenas o nome preserva o rastreamento atual. Alterar código ou transportadora limpa os eventos do código anterior e inicia uma consulta para os dados novos. O app impede o cadastro de um código já usado por outra encomenda.
- Uma resposta atrasada da consulta anterior é ignorada após a mudança. Se a consulta antiga ainda estiver em andamento, a nova começa em seguida.

## Como usar

1. Encerre a versão anterior pelo botão **Sair**, extraia o ZIP e abra `EncomendasBar-0.7.1.app` em um Mac Apple Silicon com macOS 13 ou posterior.
2. No cartão de uma encomenda, clique no lápis, edite os campos e escolha **Salvar**.
3. Acompanhe status, último evento, local e previsão quando a 17TRACK fornecer essas informações.

A [Shopee Express Brasil (SPX)](https://www.4tracking.net/pt/carriers/shopee-express-brazil) continua disponível na busca de transportadoras. A 4Tracking é um site externo; os dados exibidos no app vêm da API 17TRACK. O atalho **Rastrear na 4Tracking** abre a página, onde pode ser necessário colar o código.

A alteração de código ou de transportadora pode consumir cota de registro na 17TRACK. Veja a [documentação oficial](https://api.17track.net/en/doc). A API pode demorar a disponibilizar os primeiros eventos, e alguns códigos exigem dados adicionais. O app não inventa informações ausentes.

A chave de API pode ser obtida em [api.17track.net](https://api.17track.net/) > **Settings**. Ela fica em `17track-api-key.txt` e as encomendas em `encomendas.json`, na pasta de dados acima. A chave é salva em texto simples com permissão de leitura apenas para a sua conta do Mac. O app envia chave e códigos à 17TRACK; o ícone de uma transportadora pode ser carregado do site dela. Não há servidor próprio nem telemetria.

O app foi compilado e as verificações locais passaram. Uma consulta real requer a chave da sua conta e não foi executada neste pacote. A assinatura é local e o app não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

Para compilar: `swift build -c release --product EncomendasBar`. Para verificar armazenamento e leitura das respostas: `swift run CoreCheck`.
