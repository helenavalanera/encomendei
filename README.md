# Encomendei

> Rastreio de encomendas na barra de menus do Mac. O projeto se chamava EncomendasBar.

Um app pequeno para a **barra de menus do Mac** que mostra, num só lugar, onde estão as suas encomendas.

Você cadastra o nome e o código de rastreio. O app consulta o código e mostra no painel o status, o último evento, o local e a previsão de entrega, quando essas informações existem. Sem abrir site de transportadora, sem planilha, sem janela no Dock.

## Como funciona

1. Clique no ícone de caixa na barra de menus.
2. Escolha **Adicionar** e informe o nome da encomenda e o código de rastreio. Se quiser, escolha a transportadora numa lista com busca; se não escolher, o app tenta descobrir sozinho.
3. O app consulta o código e volta a consultar a cada três horas enquanto estiver aberto.
4. Cada encomenda aparece em um cartão. O lápis permite editar nome, código e transportadora.
   A previsão de entrega só aparece quando a 17TRACK informa uma data. O app não calcula nem estima prazos por conta própria.
5. Enquanto a consulta está em andamento, o cartão mostra um indicador de carregamento com o tempo decorrido. Quando a encomenda consta como "Saiu para entrega" ou "Entregue", aparece um ✓ verde para removê-la da lista.

O app não inventa informação. Se a transportadora ainda não mandou nenhum evento, o cartão fica sem evento em vez de mostrar um palpite.

## O que você precisa

- Um Mac com macOS 13 ou mais recente.
- Uma chave da **API da 17TRACK**, que é o serviço que busca os dados de rastreio. Crie uma conta de API em [api.17track.net](https://api.17track.net/) e copie a chave em **Settings**. A conta comum do site da 17TRACK pode ser diferente da conta de API. Confira no painel da 17TRACK a cota gratuita vigente antes de cadastrar muitos códigos, porque cada código registrado pode consumir cota.

## Privacidade

- As encomendas ficam num arquivo no seu Mac (`encomendas.json`) e a chave fica em `17track-api-key.txt`, ambos em `~/Library/Application Support/EncomendasBar-17TRACK-0.5-Limpo/`. A chave é guardada em texto simples, com permissão de leitura apenas para a sua conta.
- O app envia a chave e os códigos de rastreio diretamente à 17TRACK. Não existe servidor próprio e não há telemetria.
- O ícone de uma transportadora pode ser carregado do site dela.

## Tecnologias

| O quê | Para quê |
| --- | --- |
| [Swift 6](https://www.swift.org/) | Linguagem do projeto |
| [SwiftUI](https://developer.apple.com/xcode/swiftui/) e AppKit | Painel da barra de menus, cartões e janelas |
| Swift Package Manager | Compilação e organização em módulos |
| [API 17TRACK v2.4](https://api.17track.net/en/doc) | Registro e consulta dos códigos (`/track/v2.4/register` e `/track/v2.4/gettrackinfo`) |
| Arquivos locais (JSON e texto) | Guardar encomendas e chave |

O código está dividido em três partes:

- `TrackingCore`: regras do app, sem interface. Modelo da encomenda, armazenamento, catálogo de transportadoras e leitura das respostas da API.
- `EncomendasBar`: o app em si, com a interface e o cliente que fala com a 17TRACK.
- `CoreCheck`: verificações locais do armazenamento e da leitura de respostas, usando exemplos fictícios.

## Compilar

```sh
swift build -c release --product EncomendasBar
```

O nome público do projeto agora é Encomendei, mas o código mantém os nomes internos de antes (pacote, módulos, executável `EncomendasBar` e a pasta de dados). Por isso os comandos e caminhos desta página ainda usam `EncomendasBar`.

Para rodar as verificações:

```sh
swift run CoreCheck
```

O executável precisa ser empacotado como `.app`. Inclua `Assets/MenuBarIcon.png` e `Assets/AppIcon.icns` em `Contents/Resources/` e defina `CFBundleIconFile` como `AppIcon.icns` no `Info.plist`. Sem assinatura da Apple, o macOS pode bloquear a primeira abertura; use **Abrir** no menu de contexto do Finder.

## Convite: Windows, Linux e outros sistemas

Hoje o Encomendei existe só para macOS, porque a interface usa SwiftUI e AppKit. Mas a ideia é simples e serve em qualquer sistema: um ícone na bandeja que mostra suas encomendas.

Se você quer levar isso para **Windows, Linux** ou outro sistema, a contribuição é muito bem-vinda. Alguns caminhos possíveis:

- uma versão para a bandeja do Windows ou do Linux, na linguagem que preferir;
- reaproveitar a lógica de `TrackingCore`, que não depende da interface, ou reescrevê-la na sua stack;
- melhorar o catálogo de transportadoras, a leitura de eventos ou a documentação.

Abra uma *issue* contando o que pretende fazer ou envie um *pull request*. Não precisa ser perfeito para começar a conversa.

## Créditos

O visual do painel é inspirado no [Codenotch](https://github.com/vinzdg/codenotch).
