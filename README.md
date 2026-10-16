# EncomendasBar 0.5 — edição 17TRACK API

Esta edição usa a [API oficial da 17TRACK](https://api.17track.net/en/doc) para registrar e consultar códigos de rastreio. Você informa apenas o nome e o código da encomenda. O app tenta identificar a transportadora e exibe status, último evento, local e previsão quando a 17TRACK fornece esses dados. O visual continua inspirado no [Codenotch](https://github.com/vinzdg/codenotch).

## Como usar

1. Encerre versões anteriores do EncomendasBar pelo botão **Sair**. Extraia o ZIP e abra `EncomendasBar-0.5.app` em um Mac Apple Silicon com macOS 13 ou posterior. As encomendas já cadastradas permanecem salvas.
2. Crie uma **conta de API** em [api.17track.net](https://api.17track.net/) e copie sua chave no painel da API. A conta comum do site/app 17TRACK não é a mesma coisa que a conta de API.
3. Na engrenagem do EncomendasBar, cole a chave da API. A chave Ship24 usada na versão 0.4 não funciona nesta edição.
4. Ao adicionar uma encomenda ou atualizar as existentes, o app registra o código na 17TRACK e depois lê os eventos. A primeira resposta pode ainda não ter eventos; tente mais tarde. As consultas seguintes ocorrem a cada três horas enquanto o app estiver aberto.

Segundo a [documentação atual da 17TRACK](https://api.17track.net/en/doc), contas de API criadas após 7 de janeiro de 2026 recebem **200 códigos gratuitos uma única vez**. Não é uma cota mensal recorrente. Registrar um código aceito consome cota; consultar os eventos de um código já registrado não consome outra unidade. Confira a cota da sua conta no painel da API. O app usa os endpoints `POST /track/v2.4/register` e `POST /track/v2.4/gettrackinfo`; ele não usa a consulta em tempo real, que tem cobrança por chamada.

Alguns códigos podem exigir transportadora, CEP, país ou outros dados para obter eventos. Nesse caso, o app mostra o erro em vez de inventar um status. O código de rastreio pode identificar a transportadora, mas não garante descobrir a loja onde a compra foi feita. O anel no cartão representa uma etapa aproximada, não distância ou porcentagem real.

## Privacidade e limites

As encomendas ficam em `~/Library/Application Support/EncomendasBar/encomendas.json`. A chave 17TRACK fica em `~/Library/Application Support/EncomendasBar/17track-api-key.txt`, em texto simples, com permissão de leitura apenas para sua conta do Mac. Outros apps executados na mesma conta podem ler o arquivo; não o compartilhe. A chave Ship24 antiga continua no arquivo separado da versão anterior, mas este app não a lê. O app envia os códigos e a chave diretamente à 17TRACK; não há servidor próprio nem telemetria.

O app e o leitor de respostas foram compilados e verificados com exemplos no formato documentado. Uma consulta real ainda depende da chave da sua conta. O pacote tem assinatura local e não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

## Código-fonte

O código-fonte está em um ZIP separado. Para compilar: `swift build -c release --product EncomendasBar`. Para verificar o armazenamento e a leitura das respostas: `swift run CoreCheck`.
