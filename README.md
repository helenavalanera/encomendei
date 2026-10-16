# EncomendasBar 0.6 — 17TRACK

Esta versão continua a instalação limpa da 0.5 e usa a mesma pasta de dados: `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`. Ao abrir, ela recupera a chave 17TRACK e as encomendas que você já cadastrou nessa edição. Não lê os dados das versões antigas com Ship24.

## O que mudou

- Cadastro com busca e lista de 30 transportadoras, cada uma associada ao código de transportadora da 17TRACK e ao site listado no catálogo dela. A seleção é opcional; o app também aceita detecção automática.
- Uma encomenda existente pode ter a transportadora alterada pelo menu `…` do cartão. A nova consulta usa o código escolhido.
- O cartão exibe status, último evento, data e hora do evento, local e previsão quando esses dados constam da resposta da API. Se o evento mais recente não vier no resumo, o app procura o mais recente na lista de eventos.
- Após registrar um código, o app volta a consultar a 17TRACK após 25 segundos, 90 segundos e 4 minutos se ela ainda não tiver enviado eventos. As consultas regulares seguem a cada três horas enquanto o app estiver aberto. Há um pequeno intervalo entre as solicitações para respeitar o limite de chamadas da API.
- Visual translúcido com Liquid Glass no macOS 26 e material translúcido nas versões anteriores. O anel usa uma cor ligada à transportadora. O app tenta mostrar o ícone do site dela; se não encontrar, usa a inicial do nome.
- O painel fecha ao clicar fora. Campos de texto aceitam copiar e colar por Command+C/V e Control+C/V.

## Como usar

1. Encerre a edição anterior pelo botão **Sair**. Extraia o ZIP e abra `EncomendasBar-0.6.app` em um Mac Apple Silicon com macOS 13 ou posterior.
2. A chave e as encomendas cadastradas na edição limpa 0.5 aparecem automaticamente. Se ainda não tiver uma chave, obtenha-a em [api.17track.net](https://api.17track.net/) > **Settings** e cole-a na engrenagem.
3. Clique em **Adicionar**, informe nome e código e, se souber, selecione a transportadora. A escolha é opcional.
4. No menu `…` de cada cartão, você pode alterar a transportadora, consultar agora, abrir o site dela ou rastrear o código na 17TRACK.

As 30 sugestões são uma seleção do [catálogo público de códigos da 17TRACK](https://api.17track.net/en/doc), consultado em 16 de outubro de 2026. Alguns links abrem a página inicial da transportadora, onde pode ser necessário inserir o código; o comando **Rastrear na 17TRACK** abre a consulta com o código. Amazon, Mercado Livre e Shopee são lojas ou plataformas: o código da encomenda não identifica necessariamente em qual delas a compra foi feita. A opção “Amazon Shipping” é a transportadora desse nome nos EUA, não uma integração com os pedidos da Amazon Brasil.

A [documentação da 17TRACK](https://api.17track.net/en/doc) diz que uma consulta aceita pode demorar mais de cinco minutos para ter eventos. Mesmo após as novas tentativas, alguns códigos não terão status, previsão ou localização disponíveis. O app não inventa esses dados. Algumas transportadoras exigem CEP, país ou outros campos extras para rastrear; nesses casos, a API pode recusar o código. Uma chave de API válida e cota disponível são necessárias. Contas de API criadas após 7 de janeiro de 2026 recebem 200 códigos gratuitos uma única vez, segundo a documentação atual; confirme a cota no seu painel.

Trocar a transportadora de um código já registrado solicita um novo registro com o código da transportadora escolhida. A 17TRACK informa que mudar a transportadora para o mesmo número pode consumir uma unidade da cota quando o novo registro é aceito.

## Privacidade e instalação

A chave fica em `17track-api-key.txt` e as encomendas em `encomendas.json`, na pasta de dados acima. A chave é salva em texto simples com permissão de leitura apenas para a sua conta do Mac. O app envia chave e códigos à 17TRACK para consultar; ao tentar carregar ícones, pode contatar os sites das transportadoras. Não há servidor próprio nem telemetria.

O aplicativo foi compilado e a leitura de respostas, o catálogo e a migração do arquivo da 0.5 foram verificados localmente. Uma consulta real depende da chave da sua conta e não foi testada neste pacote. A assinatura é local e o app não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

Para compilar o código-fonte: `swift build -c release --product EncomendasBar`. Para executar as verificações locais: `swift run CoreCheck`.
