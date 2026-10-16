# EncomendasBar 0.7.2 — ícones do aplicativo e da barra de menus

Esta versão incorpora as duas imagens fornecidas: a caixa laranja aparece como ícone do aplicativo no Finder, e o símbolo branco aparece na barra de menus do macOS. O ícone da barra é tratado como imagem de modelo pelo sistema para manter contraste nos temas claro e escuro.

A edição de nome, código de rastreio e transportadora da versão 0.7.1 continua disponível no lápis de cada encomenda. Alterar apenas o nome preserva o rastreamento. Alterar código ou transportadora inicia uma nova consulta à 17TRACK, que pode consumir cota de registro.

## Instalação

1. Encerre a versão anterior pelo botão **Sair**.
2. Extraia o ZIP e abra `EncomendasBar-0.7.2.app` em um Mac Apple Silicon com macOS 13 ou posterior.
3. As encomendas e a chave já cadastradas são lidas da mesma pasta das versões anteriores: `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`.

Os dados de status, evento, local e previsão exibidos no app continuam vindo da API 17TRACK quando disponíveis. A 4Tracking permanece como atalho externo para a Shopee Express Brasil. O app não inventa eventos ausentes.

A chave de API fica em `17track-api-key.txt` e as encomendas em `encomendas.json`, na pasta acima. A chave é salva em texto simples com permissão de leitura apenas para a sua conta do Mac. O app envia chave e códigos à 17TRACK; o ícone de uma transportadora pode ser carregado do site dela. Não há servidor próprio nem telemetria.

A assinatura do app é local e ele não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

O código-fonte inclui as imagens originais em `Assets/`. Para compilar o executável: `swift build -c release --product EncomendasBar`. Ao criar o pacote `.app`, inclua `MenuBarIcon.png` e `AppIcon.icns` em `Contents/Resources/` e defina `CFBundleIconFile` para `AppIcon.icns`. Para verificar armazenamento e leitura das respostas: `swift run CoreCheck`.
