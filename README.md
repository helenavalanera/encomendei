# EncomendasBar 0.5 — instalação limpa para a API 17TRACK

Esta edição abre sem encomendas e sem chave de API. Ela usa um armazenamento separado das versões anteriores, em `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`. As encomendas e chaves das instalações antigas não são alteradas.

## Como usar

1. Encerre a versão anterior pelo botão **Sair** e extraia o ZIP.
2. Abra `EncomendasBar-0.5-Limpo.app` em um Mac Apple Silicon com macOS 13 ou posterior.
3. Crie ou acesse uma **conta de API** em [api.17track.net](https://api.17track.net/) e copie a chave em **Settings**. A conta comum do site 17TRACK pode ser diferente da conta de API.
4. Na engrenagem do app, cole a chave; depois adicione cada encomenda com nome e código de rastreio. A chave não está incluída no aplicativo.

O app usa os endpoints oficiais `POST /track/v2.4/register` e `POST /track/v2.4/gettrackinfo`. O registro e a identificação da transportadora dependem da 17TRACK; alguns códigos exigem dados adicionais. Uma resposta aceita pode demorar a receber os primeiros eventos. O app apresenta previsão e localização somente quando a API as fornece.

Segundo a [documentação da 17TRACK](https://api.17track.net/en/doc), contas de API criadas após 7 de janeiro de 2026 recebem 200 códigos gratuitos uma única vez. Confira a cota vigente da sua conta no painel antes de registrar códigos.

## Privacidade e limites

As encomendas são salvas em `encomendas.json` e a chave em `17track-api-key.txt` na pasta separada acima. A chave fica em texto simples com permissão de leitura apenas para a sua conta do Mac. O app envia códigos e chave diretamente à 17TRACK, sem servidor próprio.

O aplicativo foi compilado e o armazenamento e a leitura de respostas foram testados localmente. Uma consulta real requer a chave da sua conta. O pacote tem assinatura local e não é notarizado pela Apple; se o macOS bloquear a abertura, use **Abrir** no menu de contexto do Finder.

Para compilar o código-fonte: `swift build -c release --product EncomendasBar`. Para executar as verificações locais: `swift run CoreCheck`.
