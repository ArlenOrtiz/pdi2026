@IsTest
private class ReclameAquiRespostaServiceTest {

    @TestSetup
    static void montarDados() {
        ReclameAquiTestFactory.prepararAutomacoesDeDemoDaSdo();
        insert new List<Case>{
            new Case(Subject = 'Caso RA 1', CA_IdTicketRA__c = 'T1'),
            new Case(Subject = 'Caso RA 2', CA_IdTicketRA__c = 'T2'),
            new Case(Subject = 'Caso comum')
        };
    }

    private class FalhaDeConexaoMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Read timed out');
        }
    }

    private static Id caso(String assunto) {
        return [SELECT Id FROM Case WHERE Subject = :assunto].Id;
    }

    // startTest abre um contexto novo: a DML do @TestSetup deixa de contar como "trabalho pendente"
    // e o callout é permitido (sem isso: "You have uncommitted work pending")
    private static ReclameAquiRespostaService.Resultado responder(String assunto, String acao, String mensagem) {
        Id idCaso = caso(assunto);
        Test.startTest();
        ReclameAquiRespostaService.Resultado resultado = ReclameAquiRespostaService.responder(
            new List<ReclameAquiRespostaService.Pedido>{ new ReclameAquiRespostaService.Pedido(idCaso, acao, mensagem) }
        )[0];
        Test.stopTest();
        return resultado;
    }

    // Todos os erros seguem o mesmo roteiro: mock → responder → texto para o atendente
    private static String traducaoPara(HttpCalloutMock mock) {
        Test.setMock(HttpCalloutMock.class, mock);
        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA, 'Oi');
        Assert.isFalse(resultado.sucesso, 'Erro da RA nunca é sucesso');
        return resultado.mensagem;
    }

    // ===== Envio com sucesso =====

    @IsTest
    static void deveEnviarRespostaPublicaERegistrarLog() {
        ReclameAquiPostApiMocks.SucessoMock mock = new ReclameAquiPostApiMocks.SucessoMock();
        Test.setMock(HttpCalloutMock.class, mock);

        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA, 'Já resolvemos.');

        Assert.isTrue(resultado.sucesso, 'Deveria enviar com sucesso: ' + resultado.mensagem);
        Assert.isTrue(mock.requisicao.getEndpoint().endsWith('/tickets/message/public'), 'Deveria chamar a resposta pública');
        Assert.isTrue(mock.requisicao.getBody().contains('T1'), 'Deveria enviar o id do ticket do caso');
        Assert.areEqual(1, [SELECT COUNT() FROM CA_Log__c WHERE CA_StatusCode__c = 200], 'Deveria gravar o log da chamada');
    }

    @IsTest
    static void deveEnviarPedidoDeAvaliacaoSemMensagem() {
        ReclameAquiPostApiMocks.SucessoMock mock = new ReclameAquiPostApiMocks.SucessoMock();
        Test.setMock(HttpCalloutMock.class, mock);

        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_PEDIDO_AVALIACAO, null);

        Assert.isTrue(resultado.sucesso, 'Pedido de avaliação não precisa de mensagem');
        Assert.isFalse(mock.requisicao.getBody().contains('name="message"'), 'Só o id vai no corpo');
    }

    @IsTest
    static void deveResponderVariosCasosNaMesmaTransacao() {
        // Prova que os logs ficam para o fim: se houvesse DML entre as chamadas, a segunda falharia
        Test.setMock(HttpCalloutMock.class, new ReclameAquiPostApiMocks.SucessoMock());

        List<ReclameAquiRespostaService.Pedido> pedidos = new List<ReclameAquiRespostaService.Pedido>{
            new ReclameAquiRespostaService.Pedido(caso('Caso RA 1'), ReclameAquiRespostaService.ACAO_MENSAGEM_PRIVADA, 'Oi 1'),
            new ReclameAquiRespostaService.Pedido(caso('Caso RA 2'), ReclameAquiRespostaService.ACAO_MENSAGEM_PRIVADA, 'Oi 2')
        };

        Test.startTest();
        List<ReclameAquiRespostaService.Resultado> resultados = ReclameAquiRespostaService.responder(pedidos);
        Test.stopTest();

        Assert.isTrue(resultados[0].sucesso && resultados[1].sucesso,
            'Os dois envios deveriam funcionar: ' + resultados[0].mensagem + ' / ' + resultados[1].mensagem);
        Assert.areEqual(2, [SELECT COUNT() FROM CA_Log__c], 'Um log por chamada');
    }

    @IsTest
    static void deveResponderPelaAcaoInvocavel() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiPostApiMocks.SucessoMock());
        ReclameAquiResponderCaseAction.Entrada entrada = new ReclameAquiResponderCaseAction.Entrada();
        entrada.idCaso = caso('Caso RA 1');
        entrada.acao = ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA;
        entrada.mensagem = 'Pelo Flow';

        Test.startTest();
        List<ReclameAquiResponderCaseAction.Saida> saidas =
            ReclameAquiResponderCaseAction.responder(new List<ReclameAquiResponderCaseAction.Entrada>{ entrada });
        Test.stopTest();

        Assert.areEqual(1, saidas.size(), 'Uma saída por entrada');
        Assert.isTrue(saidas[0].sucesso, 'A ação devolve o sucesso do Service: ' + saidas[0].mensagem);
    }

    // ===== Tradução de cada recusa da RA =====

    @IsTest
    static void deveTraduzirMensagemRepetida() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiPostApiMocks.ErroMock(409, 40930, 'Mensagem repetida'));

        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA, 'Repetida');

        Assert.isFalse(resultado.sucesso, '409 não é sucesso');
        Assert.isTrue(resultado.mensagem.contains('15 minutos'), 'Deveria explicar a repetição em português');
        CA_Log__c log = [SELECT CA_StatusCode__c, CA_ErrorDescription__c FROM CA_Log__c];
        Assert.areEqual(409, log.CA_StatusCode__c, 'O log guarda o status da RA');
        Assert.areEqual(resultado.mensagem, log.CA_ErrorDescription__c, 'O log guarda o motivo traduzido');
    }

    @IsTest
    static void deveTraduzirNaoAutorizado() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(401, null, 'Unauthorized'));
        Assert.isTrue(mensagem.contains('administrador'), '401 manda chamar o administrador: ' + mensagem);
    }

    @IsTest
    static void deveTraduzirLimiteDeRequisicoes() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(429, null, 'Too Many Requests'));
        Assert.isTrue(mensagem.contains('1 minuto'), '429 pede para tentar de novo: ' + mensagem);
    }

    @IsTest
    static void deveTraduzirRaIndisponivel() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(503, null, 'Service Unavailable'));
        Assert.isTrue(mensagem.contains('indisponível'), '5xx vira mensagem de indisponibilidade: ' + mensagem);
    }

    @IsTest
    static void deveTraduzirTicketInexistente() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(404, 4040, 'Not found'));
        Assert.areEqual('O ticket não existe mais no Reclame Aqui.', mensagem, 'Tradução do 4040');
    }

    @IsTest
    static void deveTraduzirTicketInativo() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(409, 4090, 'Inactive'));
        Assert.isTrue(mensagem.contains('inativo'), 'Tradução do 4090: ' + mensagem);
    }

    @IsTest
    static void deveTraduzirAcaoIndisponivel() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(409, 4093, 'Not answered'));
        Assert.isTrue(mensagem.startsWith('Ação indisponível'), 'Tradução do 4093: ' + mensagem);
    }

    @IsTest
    static void deveRepassarMensagemDaRaQuandoCodigoForDesconhecido() {
        String mensagem = traducaoPara(new ReclameAquiPostApiMocks.ErroMock(422, 9999, 'Texto muito curto'));
        Assert.isTrue(mensagem.contains('HTTP 422'), 'Mostra o status: ' + mensagem);
        Assert.isTrue(mensagem.contains('Texto muito curto'), 'Repassa o motivo da RA: ' + mensagem);
    }

    @IsTest
    static void deveUsarMensagemGenericaQuandoErroNaoForJson() {
        String mensagem = traducaoPara(new ReclameAquiGetTicketsApiMocks.RespostaMock(400, '<html>Bad Request</html>'));
        Assert.areEqual('O Reclame Aqui recusou o envio (HTTP 400).', mensagem,
            'Corpo fora do contrato não quebra a tradução');
    }

    // ===== Falhas antes ou durante a chamada =====

    @IsTest
    static void deveRegistrarFalhaDeConexao() {
        Test.setMock(HttpCalloutMock.class, new FalhaDeConexaoMock());

        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA, 'Oi');

        Assert.isFalse(resultado.sucesso, 'Falha de conexão não é sucesso');
        Assert.isTrue(resultado.mensagem.contains('Read timed out'), 'A causa aparece para o atendente');
        Assert.areEqual(1, [SELECT COUNT() FROM CA_Log__c WHERE CA_StatusCode__c = 0],
            'Sem resposta HTTP, o log usa o status de falha interna');
    }

    @IsTest
    static void naoDeveChamarARaParaCasoSemTicket() {
        // Sem mock: se houvesse callout, o teste quebraria
        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso comum', ReclameAquiRespostaService.ACAO_RESPOSTA_PUBLICA, 'Oi');

        Assert.isFalse(resultado.sucesso, 'Caso sem ticket não vai para a RA');
        Assert.areEqual(0, [SELECT COUNT() FROM CA_Log__c], 'Sem chamada não há log');
    }

    @IsTest
    static void naoDeveChamarARaComAcaoDesconhecida() {
        // Sem mock: se houvesse callout, o teste quebraria
        ReclameAquiRespostaService.Resultado resultado = responder('Caso RA 1', 'RESPONDER_EM_DOBRO', 'Oi');

        Assert.isFalse(resultado.sucesso, 'Ação fora da lista não é enviada');
        Assert.isTrue(resultado.mensagem.contains('RESPONDER_EM_DOBRO'), 'Mostra qual ação veio errada');
        Assert.areEqual(0, [SELECT COUNT() FROM CA_Log__c], 'Sem chamada não há log');
    }

    @IsTest
    static void naoDeveEnviarMensagemVazia() {
        ReclameAquiRespostaService.Resultado resultado =
            responder('Caso RA 1', ReclameAquiRespostaService.ACAO_MENSAGEM_PRIVADA, '   ');

        Assert.isFalse(resultado.sucesso, 'Mensagem em branco não é enviada');
        Assert.isTrue(resultado.mensagem.contains('Escreva a mensagem'), 'Deveria pedir a mensagem');
    }
}