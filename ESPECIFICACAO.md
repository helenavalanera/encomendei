# EncomendasBar 0.2 — versão compacta

## O que mudou

O clique no ícone de caixa na barra de menus abre um painel escuro e compacto, inspirado na linguagem visual do [Codenotch](https://github.com/vinzdg/codenotch). Cada encomenda aparece em um cartão com um anel de **etapa** (não representa distância ou porcentagem real), status, previsão, transportadora identificada, último evento e local. A tela de cadastro pede apenas **nome** e **código de rastreio**.

## Para usar

1. Abra `EncomendasBar-0.2.app` em um Mac Apple Silicon com macOS 13 ou mais recente. Se estiver usando a versão 0.1, encerre-a antes. As encomendas já salvas são preservadas.
2. No painel, clique em **Adicionar** e informe nome e código.
3. Para receber dados automaticamente, abra a engrenagem, obtenha uma chave de API em [17TRACK API](https://api.17track.net/en) e cole-a uma vez. A chave fica no Chaves do macOS. O app enviará os códigos cadastrados ao 17TRACK para consulta.
4. O app consulta após adicionar, ao abrir quando os dados têm mais de três horas e a cada três horas enquanto estiver aberto. O botão de atualização força nova consulta e pode consumir créditos da API.

Sem a chave, o app ainda guarda as encomendas e reconhece o formato de código dos Correios, mas **não recebe eventos, local nem previsão automaticamente**. O submenu do cartão abre o portal oficial dos Correios para códigos brasileiros compatíveis. O 17TRACK pode não identificar códigos ambíguos e algumas transportadoras exigem dados adicionais, como CEP ou telefone; esses casos aparecem como erro de consulta. O código de rastreio normalmente identifica a transportadora, mas não necessariamente a loja onde a compra foi feita.

A [documentação oficial do 17TRACK](https://api.17track.net/en/doc) descreve a consulta `/track/v2.4/getRealTimeTrackInfo`, a detecção automática da transportadora, os campos retornados e o consumo de cotas. O [guia oficial](https://help.17track.net/hc/en-us/articles/37468614764569-What-to-do-if-the-carrier-for-a-tracking-number-is-unknown) alerta que a identificação é menos confiável para códigos apenas numéricos.

## Privacidade e dados

Os dados das encomendas ficam em `~/Library/Application Support/EncomendasBar/encomendas.json`. A chave da API fica no Chaves do macOS, separada do JSON. Os códigos são transmitidos ao 17TRACK apenas quando a chave estiver configurada. Não há conta própria, telemetria nem servidor do app.

## Limites desta versão

O painel foi compilado, mas não foi inspecionado visualmente neste ambiente porque a permissão de automação da interface do macOS não estava disponível. O parser foi verificado com uma amostra no formato documentado pelo 17TRACK; uma consulta real não foi executada sem a chave da sua conta. O app usa assinatura local, sem notarização da Apple. Se o macOS bloquear a abertura inicial, use **Abrir** no menu de contexto do Finder.

## Código-fonte

O pacote `EncomendasBar-0.2-source` mantém o núcleo (`TrackingCore`) separado da interface macOS. Para compilar: `swift build -c release --product EncomendasBar`. Para verificar armazenamento e o parser: `swift run CoreCheck`. Uma versão Windows precisará de interface e armazenamento próprios; o modelo de dados e o contrato de rastreio servem de referência.
