# EncomendasBar 0.4 — rastreio automático com Ship24

Aplicativo para a barra de menus do macOS. O painel compacto tem visual inspirado no [Codenotch](https://github.com/vinzdg/codenotch). Para cadastrar uma encomenda, informe apenas **nome** e **código de rastreio**. Com uma chave Ship24 configurada, o app tenta identificar a transportadora e mostra etapa, último evento, local e previsão, quando esses dados existem.

## Instalação e uso

1. No menu de cada versão anterior do EncomendasBar, clique em **Sair**. Extraia o ZIP e abra `EncomendasBar-0.4.app` em um Mac Apple Silicon com macOS 13 ou posterior. As encomendas já cadastradas continuam no mesmo arquivo.
2. Crie uma conta Ship24 e ative em [Assinaturas](https://dashboard.ship24.com/general/subscriptions) o plano gratuito **Tracking API e Webhook, por encomenda**. Ele cobre até 10 novas encomendas por mês. O plano gratuito do painel de encomendas é um produto diferente e não libera estes endpoints. Confira as [condições atuais](https://help.ship24.com/en/article/ship24-pricing-and-plans-explained-425d9d/).
3. Obtenha uma chave em [API Keys](https://dashboard.ship24.com/integrations/api-keys). A chave sozinha não ativa o plano.
4. Na engrenagem do app, cole a chave Ship24 que começa com `apik_`. A senha da conta Ship24 não serve nesse campo. A chave antiga do 17TRACK também não funciona. Por causa da mudança de armazenamento, **cole a chave Ship24 novamente mesmo que ela já estivesse salva em uma versão anterior**.
5. Clique em **Adicionar** e informe nome e código. A primeira consulta pode levar até cerca de um minuto. O app volta a consultar a cada três horas enquanto estiver aberto, e você pode atualizar pelo botão ou menu de cada cartão.

Sem chave, o app guarda os códigos e mostra um link para o portal dos Correios quando reconhece seu formato, mas não obtém eventos, local ou previsão automaticamente. O código pode identificar a transportadora; **não garante identificar a loja** (Amazon, Mercado Livre, Shopee etc.). Alguns códigos são ambíguos ou exigem dados como CEP, país ou transportadora; nesses casos, a Ship24 pode não encontrar o pedido só com o código. O app mostra a mensagem de erro recebida, sem inventar um status.

O anel no cartão representa **etapa aproximada**, não distância percorrida nem porcentagem real. “Sem previsão” significa que a fonte não informou uma data. A referência da integração é a [especificação oficial da API Ship24](https://docs.ship24.com/assets/openapi/ship24-tracking-api.yaml): o app cria ou reutiliza um tracker com `POST /public/v1/trackers/track` e, depois, lê os resultados por `GET /public/v1/trackers/{trackerId}/results`.

## Privacidade e limitações

As encomendas ficam em `~/Library/Application Support/EncomendasBar/encomendas.json`. A chave fica em `~/Library/Application Support/EncomendasBar/ship24-api-key.txt`, em texto simples, com permissão de leitura apenas para a sua conta do Mac. Essa escolha evita os avisos do Chaves nas versões de teste, mas apps executados na mesma conta podem acessar o arquivo. Não compartilhe esse arquivo; ative o FileVault se quiser proteger dados locais quando o Mac estiver desligado. Após configurar a chave, os códigos são enviados diretamente à Ship24. Não há servidor próprio nem telemetria do app. Excluir um cartão remove os dados locais; o tracker criado na Ship24 pode continuar ativo na sua conta e pode ser gerenciado no painel Ship24.

A versão 0.4 não acessa o Chaves do macOS. O item antigo `br.com.encomendasbar.ship24` pode continuar lá, mas este app não o consulta. Se a janela do Chaves continuar aparecendo, há uma versão antiga do EncomendasBar em execução: encerre-a pelo botão **Sair**. Depois, se quiser, remova o item antigo no app **Acesso às Chaves** do macOS. O nome é um identificador interno criado para as versões anteriores, não o nome de uma empresa ou conta.

O app foi compilado para Apple Silicon e o parser foi verificado com respostas no formato da documentação. Não houve consulta real sem a chave da sua conta, nem inspeção visual do painel neste ambiente. O pacote tem assinatura local e não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

## Código-fonte

O ZIP de código-fonte contém o projeto Swift. Para compilar: `swift build -c release --product EncomendasBar`. Para verificar armazenamento e leitura das respostas Ship24: `swift run CoreCheck`. O núcleo de dados está separado da interface macOS para facilitar uma futura versão Windows.
