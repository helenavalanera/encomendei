# EncomendasBar — MVP 0.1

Aplicativo local de barra de menus para macOS 13 ou superior. Clique no ícone de caixa na barra para ver as encomendas ativas, o status, o último evento, o local registrado e a previsão. Cada encomenda tem um submenu com detalhes, edição, exclusão e link de rastreio. Para códigos no padrão dos Correios, o app monta um link para o portal oficial.

## Como usar

1. Abra `EncomendasBar.app`. O ícone de caixa aparecerá na barra de menus. O aplicativo não abre janela no Dock.
2. Escolha **Adicionar encomenda…** e informe nome, loja ou transportadora, status e, se houver, código, link, último evento, local e data prevista.
3. Abra o submenu de cada encomenda para consultar ou editar os detalhes. **Sair** encerra o app.

Os registros ficam em `~/Library/Application Support/EncomendasBar/encomendas.json`. Eles permanecem neste Mac e não são sincronizados. O app não solicita credenciais e não consulta automaticamente lojas ou transportadoras. O campo de local corresponde ao último evento que você digitou; não é localização em tempo real. “Prevista para hoje/amanhã/em N dias” usa a data informada por você, não a distância física da encomenda.

O pacote foi compilado para Apple Silicon e assinado localmente, sem notarização da Apple. Se o macOS bloquear a primeira abertura, use **Abrir** pelo menu de contexto no Finder. Para instalar de modo permanente, mova o app para Aplicativos; para iniciar com o Mac, adicione-o em **Ajustes do Sistema → Geral → Itens de Início**.

## Escopo do MVP

- Cadastro, edição e exclusão de várias encomendas de qualquer loja ou transportadora.
- Resumo compacto no menu, com entregas ativas primeiro e ordenação pela previsão.
- Status, último evento, local, previsão e data da atualização manual.
- Link de rastreio fornecido pelo usuário; link dos Correios gerado para código brasileiro válido.
- Persistência local em JSON, sem conta, servidor ou dependências externas.

## Integrações: situação verificada em outubro de 2026

| Serviço | Documentação oficial localizada | Decisão para este MVP |
| --- | --- | --- |
| Correios | A [API Rastro](https://www.correios.com.br/atendimento/developers/) existe, mas o acesso exige credenciais e a consulta é restrita a objetos vinculados ao contrato do remetente. Há [portal público de rastreamento](https://rastreamento.correios.com.br/app/index.php). | Link para o portal; sem consulta automática. |
| Mercado Livre | A [API de envios](https://developers.mercadolivre.com.br/pt_br/gerenciamento-de-vendas) usa token de acesso e contexto de pedidos/envios da conta autorizada. | Cadastro e link manuais. |
| Amazon | A [Shipping API](https://developer-docs.shipping.amazon.com/apis/docs/tutorial-track-a-shipment) atende remessas criadas no programa Amazon Shipping, com autorização de parceiro/vendedor; não é uma API geral de compras pessoais. | Cadastro e link manuais. |
| Shopee | Há plataforma oficial para parceiros/vendedores, mas não foi verificado um endpoint público autorizado para consultar compras pessoais brasileiras. | Cadastro e link manuais. |
| Anjun e Xing | Não foi verificada uma API oficial pública adequada a este caso. | Cadastro e link manuais. |
| Outros | Dependem de documentação e credenciais próprias. | Cadastro e link manuais. |

A API do Mercado Livre deve ser revisitada antes de implementar um conector: sua documentação informa uma mudança de formato da resposta de envios em setembro de 2026.

## Evolução proposta

O núcleo `TrackingCore` usa apenas Foundation e concentra modelo, cálculo de prazo, validação de links e armazenamento. A interface de menu fica separada em `EncomendasBar` com AppKit. O próximo passo para sincronização autorizada é definir um protocolo de provedores que normalize eventos (`status`, `descrição`, `local`, `horário`, `previsão`), implementar OAuth/credenciais por provedor elegível e obter consentimento explícito do usuário. Um futuro app Windows pode reaproveitar o modelo e as regras de domínio, mas precisará de interface e armazenamento próprios; o código Swift atual não é binário multiplataforma.

## Código-fonte e verificação

O diretório `EncomendasBar-source` contém o pacote Swift. Em um Mac com ferramentas de desenvolvimento compatíveis:

```sh
cd EncomendasBar-source
swift build -c release --product EncomendasBar
swift run CoreCheck
```

A verificação `CoreCheck` cobre persistência, cálculo da previsão e validação dos links. A compilação do executável e essas verificações foram concluídas neste Mac. A interface visual não foi automatizada.
