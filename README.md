# EncomendasBar 0.3.2 — rastreio automático com Ship24

Aplicativo para a barra de menus do macOS. O painel compacto tem visual inspirado no [Codenotch](https://github.com/vinzdg/codenotch). Para cadastrar uma encomenda, informe apenas **nome** e **código de rastreio**. Com uma chave Ship24 configurada, o app tenta identificar a transportadora e mostra etapa, último evento, local e previsão, quando esses dados existem.

## Instalação e uso

1. Extraia o ZIP e abra `EncomendasBar-0.3.2.app` em um Mac Apple Silicon com macOS 13 ou posterior. Encerre uma versão anterior antes de abrir esta. As encomendas salvas continuam no mesmo arquivo.
2. Crie uma conta Ship24 e ative em [Assinaturas](https://dashboard.ship24.com/general/subscriptions) o plano gratuito **Tracking API e Webhook, por encomenda**. Ele cobre até 10 novas encomendas por mês. O plano gratuito do painel de encomendas é um produto diferente e não libera estes endpoints. Confira as [condições atuais](https://help.ship24.com/en/article/ship24-pricing-and-plans-explained-425d9d/).
3. Obtenha uma chave em [API Keys](https://dashboard.ship24.com/integrations/api-keys). A chave sozinha não ativa o plano.
4. Na engrenagem do app, cole a chave. Ela é guardada no Chaves do macOS. A chave antiga do 17TRACK não funciona com a Ship24.
5. Clique em **Adicionar** e informe nome e código. A primeira consulta pode levar até cerca de um minuto. O app volta a consultar a cada três horas enquanto estiver aberto, e você pode atualizar pelo botão ou menu de cada cartão.

Sem chave, o app guarda os códigos e mostra um link para o portal dos Correios quando reconhece seu formato, mas não obtém eventos, local ou previsão automaticamente. O código pode identificar a transportadora; **não garante identificar a loja** (Amazon, Mercado Livre, Shopee etc.). Alguns códigos são ambíguos ou exigem dados como CEP, país ou transportadora; nesses casos, a Ship24 pode não encontrar o pedido só com o código. O app mostra a mensagem de erro recebida, sem inventar um status.

O anel no cartão representa **etapa aproximada**, não distância percorrida nem porcentagem real. “Sem previsão” significa que a fonte não informou uma data. A referência da integração é a [especificação oficial da API Ship24](https://docs.ship24.com/assets/openapi/ship24-tracking-api.yaml): o app cria ou reutiliza um tracker com `POST /public/v1/trackers/track` e, depois, lê os resultados por `GET /public/v1/trackers/{trackerId}/results`.

## Privacidade e limitações

As encomendas ficam em `~/Library/Application Support/EncomendasBar/encomendas.json`. A chave fica no Chaves do macOS. Após configurar a chave, os códigos são enviados diretamente à Ship24. Não há servidor próprio nem telemetria do app. Excluir um cartão remove os dados locais; o tracker criado na Ship24 pode continuar ativo na sua conta e pode ser gerenciado no painel Ship24.

O macOS pode pedir a senha das chaves “login” para permitir que o app leia a chave Ship24. Esse aviso é esperado ao abrir uma versão atualizada, pois estas versões de teste têm assinatura local. Se você abriu este app e reconhece o item `br.com.encomendasbar.ship24`, escolha **Permitir** para essa leitura. **Permitir Sempre** dá acesso permanente a essa versão do app; **Negar** impede o rastreio automático. A versão 0.3.2 lê a chave uma vez por abertura, reduzindo avisos repetidos. Uma assinatura estável de distribuição da Apple é necessária para evitar nova autorização após atualizações.

O app foi compilado para Apple Silicon e o parser foi verificado com respostas no formato da documentação. Não houve consulta real sem a chave da sua conta, nem inspeção visual do painel neste ambiente. O pacote tem assinatura local e não é notarizado pela Apple. Se o macOS bloquear a primeira abertura, use **Abrir** no menu de contexto do Finder.

## Código-fonte

O ZIP de código-fonte contém o projeto Swift. Para compilar: `swift build -c release --product EncomendasBar`. Para verificar armazenamento e leitura das respostas Ship24: `swift run CoreCheck`. O núcleo de dados está separado da interface macOS para facilitar uma futura versão Windows.
