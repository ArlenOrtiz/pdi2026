@IsTest
private class ReclameAquiTicketsServiceTest {

    @TestSetup
    static void setup() {
        ReclameAquiTestFactory.prepararAutomacoesDeDemoDaSdo();

        // Case de uma importação anterior: define a marca d'água e prova o upsert sem duplicar.
        // O DML fica aqui: depois dele, chamada HTTP só em outra transação (o startTest libera)
        insert new Case(
            Subject = 'Assunto antigo',
            CA_IdTicketRA__c = 'T1',
            CA_StatusRA__c = '5',
            CA_UltimaModificacaoRA__c = Datetime.newInstanceGmt(2026, 11, 27, 19, 0, 0)
        );
    }

    // ===== Importação com sucesso =====

    @IsTest
    static void deveInserirNovosEAtualizarExistentesSemDuplicar() {
        Map<String, Object> existente = ReclameAquiTestFactory.ticket('T1', '2026-11-27T19:30:00.000Z');
        existente.put('ra_status', new List<Integer>{ 6 });
        existente.put('rating', '9');
        Map<String, Object> novo = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:40:00.000Z');
        String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>{ existente, novo }, 1, 50, 2);

        Boolean haMais = executar(new ReclameAquiGetTicketsApiMocks.ConsultarPaginadoMock(
            new Map<Integer, String>{ 1 => corpo }));

        Assert.isFalse(haMais, 'Era a última página: não há mais o que buscar');
        Map<String, Case> porTicket = casosPorTicket();
        Assert.areEqual(2, porTicket.size(), 'Deve haver 1 caso atualizado e 1 novo, sem duplicar');

        Case atualizado = porTicket.get('T1');
        Assert.areEqual('6', atualizado.CA_StatusRA__c, 'O status deve ser atualizado pela importação');
        Assert.areEqual(9, atualizado.CA_NotaRA__c.intValue(), 'A nota deve ser atualizada');

        Case criado = porTicket.get('T2');
        Assert.areEqual('RA-T2', criado.CA_IdPublicoRA__c, 'ID público');
        Assert.areEqual('Produto chegou quebrado', criado.Subject, 'Assunto = título da reclamação');
        Assert.areEqual('Recebi o produto com a tela trincada.', criado.Description, 'Descrição');
        Assert.areEqual('Maria Souza', criado.SuppliedName, 'Nome do consumidor');
        Assert.areEqual('maria@exemplo.com', criado.SuppliedEmail, 'E-mail do consumidor');
        Assert.areEqual(ReclameAquiTicketsService.ORIGEM_CASO, criado.Origin, 'Origem do caso');
        Assert.areEqual('5', criado.CA_StatusRA__c, 'Status inicial do RA');
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 27, 19, 40, 0), criado.CA_UltimaModificacaoRA__c, 'Última modificação');
        Assert.isTrue(criado.CA_AtivoRA__c, 'Ticket ativo');
        Assert.isNull(criado.CA_NotaRA__c, 'Sem avaliação, a nota fica vazia');
        assertSemFalhaNoLog(1);
    }

    @IsTest
    static void deveBuscarSomenteOQueMudouDepoisDoUltimoCasoGravado() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarPaginadoMock(new Map<Integer, String>()));

        CA_Log__c chamada = [SELECT CA_Endpoint__c FROM CA_Log__c];
        Assert.isTrue(chamada.CA_Endpoint__c.contains('last_modification_date[gte]=2026-11-27T19%3A00%3A00.000Z'),
            'A marca d\'água deve ser a maior data já gravada: ' + chamada.CA_Endpoint__c);
        assertSemFalhaNoLog(1);
    }

    @IsTest
    static void deveManterAUltimaOcorrenciaQuandoUmTicketVemEmDuasPaginas() {
        Map<String, Object> antiga = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:10:00.000Z');
        Map<String, Object> nova = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:20:00.000Z');
        nova.put('ra_status', new List<Integer>{ 6 });

        executar(new ReclameAquiGetTicketsApiMocks.ConsultarPaginadoMock(new Map<Integer, String>{
            1 => ReclameAquiTestFactory.corpoPagina(new List<Object>{ antiga }, 1, 1, 2),
            2 => ReclameAquiTestFactory.corpoPagina(new List<Object>{ nova }, 2, 1, 2)
        }));

        Assert.areEqual(2, ReclameAquiGetTicketsApiMocks.chamadas, 'Deve buscar as duas páginas');
        Map<String, Case> porTicket = casosPorTicket();
        Assert.areEqual(2, porTicket.size(), 'O ticket repetido deve virar um único caso');
        Assert.areEqual('6', porTicket.get('T2').CA_StatusRA__c, 'Vale a ocorrência mais nova');
        assertSemFalhaNoLog(2);
    }

    @IsTest
    static void devePararNoLimiteDePaginasEAvisarQueHaMais() {
        Boolean haMais = executar(new ReclameAquiGetTicketsApiMocks.ConsultarSempreHaMaisMock());

        Assert.isTrue(haMais, 'Parou no limite com tickets pendentes: quem agenda deve rodar de novo');
        Assert.areEqual(ReclameAquiTicketsService.MAX_PAGINAS_POR_EXECUCAO, ReclameAquiGetTicketsApiMocks.chamadas,
            'Não pode passar do limite de páginas por rodada (rate limit da RA)');
        Assert.areEqual(1 + ReclameAquiTicketsService.MAX_PAGINAS_POR_EXECUCAO, casosPorTicket().size(),
            'Deve gravar o caso antigo + 1 ticket por página buscada');
        assertSemFalhaNoLog(ReclameAquiTicketsService.MAX_PAGINAS_POR_EXECUCAO);
    }

    // ===== Falha no meio da busca: o que já chegou é gravado =====

    @IsTest
    static void deveGravarOQueChegouQuandoUmaPaginaPosteriorEstouraOLimite() {
        Map<String, Object> ticket = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:40:00.000Z');
        String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>{ ticket }, 1, 1, 2);

        Boolean haMais = executar(new ReclameAquiGetTicketsApiMocks.ConsultarLimiteNaPaginaDoisMock(corpo));

        Assert.isFalse(haMais, 'Com falha não se reenfileira: o próximo agendamento continua de onde parou');
        Assert.isTrue(casosPorTicket().containsKey('T2'), 'O ticket da página 1 deve ser gravado');

        CA_Log__c log = assertFalhaNoLog(ReclameAquiTicketsService.TIPO_LIMITE_REQUISICOES);
        Assert.areEqual(429, log.CA_StatusCode__c.intValue(), 'O status HTTP da chamada deve ir para o log');
    }

    // ===== Falhas na busca: nada gravado, motivo no log =====

    @IsTest
    static void naoDeveGravarQuandoNaoAutorizado() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarNaoAutorizadoMock());

        assertNadaGravado(1);
        CA_Log__c log = assertFalhaNoLog(ReclameAquiTicketsService.TIPO_AUTENTICACAO);
        Assert.areEqual(401, log.CA_StatusCode__c.intValue(), 'O status HTTP da chamada deve ir para o log');
        Assert.isTrue(log.CA_Endpoint__c.startsWith(ReclameAquiApiBase.NAMED_CREDENTIAL), 'O endpoint deve ir para o log');
    }

    @IsTest
    static void naoDeveGravarQuandoFalharOTokenOAuth() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarTokenInvalidoMock());

        assertNadaGravado(1);
        CA_Log__c log = assertFalhaNoLog(ReclameAquiTicketsService.TIPO_AUTENTICACAO);
        Assert.isTrue(log.CA_Response__c.contains('OAuth token'), 'A mensagem da exceção deve ir para o log');
        Assert.areEqual(ReclameAquiTicketsService.STATUS_FALHA_INTERNA, log.CA_StatusCode__c.intValue(),
            'Sem resposta HTTP, o log usa o status de falha interna');
    }

    @IsTest
    static void naoDeveGravarQuandoExcederOLimiteDeRequisicoes() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarLimiteRequisicoesMock());

        assertNadaGravado(1);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_LIMITE_REQUISICOES);
    }

    @IsTest
    static void naoDeveGravarQuandoIndisponivel() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarIndisponivelMock());

        assertNadaGravado(1);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_INDISPONIVEL);
    }

    @IsTest
    static void naoDeveGravarQuandoOcorreTimeout() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarExcecaoCalloutMock());

        assertNadaGravado(1);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_INDISPONIVEL);
    }

    @IsTest
    static void naoDeveGravarQuandoARequisicaoForRejeitada() {
        executar(new ReclameAquiGetTicketsApiMocks.RespostaMock(400,
            '{"message":"Valor inválido","code":4000,"success":false}'));

        assertNadaGravado(1);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_REJEITADA);
    }

    @IsTest
    static void naoDeveGravarQuandoOCorpoNaoForJson() {
        executar(new ReclameAquiGetTicketsApiMocks.ConsultarCorpoInvalidoMock());

        // 1 log da chamada (que deu 200) + 1 log da resposta inválida
        assertNadaGravado(2);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_RESPOSTA_INVALIDA);
    }

    @IsTest
    static void naoDeveGravarQuandoOMetaNaoVier() {
        executar(new ReclameAquiGetTicketsApiMocks.RespostaMock(200, '{"data":[]}'));

        assertNadaGravado(2);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_RESPOSTA_INVALIDA);
    }

    @IsTest
    static void naoDeveGravarQuandoUmTicketVierSemId() {
        executar(new ReclameAquiGetTicketsApiMocks.RespostaMock(200,
            '{"data":[{"last_modification_date":"2026-11-27T19:40:00.000Z"}],'
            + '"meta":{"page":{"number":1,"size":50},"total":1}}'));

        assertNadaGravado(2);
        assertFalhaNoLog(ReclameAquiTicketsService.TIPO_RESPOSTA_INVALIDA);
    }

    // ===== Falha na gravação: rollback total, motivo no log =====

    @IsTest
    static void deveDesfazerTudoQuandoGravacaoDeUmTicketFalha() {
        Map<String, Object> valido = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:40:00.000Z');
        Map<String, Object> invalido = ReclameAquiTestFactory.ticket('T3', '2026-11-27T19:50:00.000Z');
        invalido.put('complaint_title', 'x'.repeat(300));   // Subject aceita no máximo 255

        executar(new ReclameAquiGetTicketsApiMocks.ConsultarPaginadoMock(new Map<Integer, String>{
            1 => ReclameAquiTestFactory.corpoPagina(new List<Object>{ valido, invalido }, 1, 50, 2)
        }));

        // O ticket válido também não pode ficar gravado: 1 log da chamada + 1 da gravação
        assertNadaGravado(2);
        String motivo = assertFalhaNoLog(ReclameAquiTicketsService.TIPO_GRAVACAO).CA_ErrorDescription__c;
        Assert.isTrue(motivo.contains('T3'), 'O log deve identificar o ticket pelo ID');
        Assert.isTrue(motivo.contains('Subject'), 'O log deve indicar o campo com problema');
    }

    // ===== Falha não tratada (chamada pelo Finalizer) =====

    @IsTest
    static void deveRegistrarFalhaNaoTratada() {
        ReclameAquiTicketsService.registrarFalhaNaoTratada('System.LimitException', 'Too many SOQL queries: 101');

        CA_Log__c log = assertFalhaNoLog(ReclameAquiTicketsService.TIPO_NAO_TRATADA);
        Assert.areEqual('APEX', log.CA_Method__c, 'Falha do próprio Apex');
        Assert.areEqual(ReclameAquiTicketsService.STATUS_FALHA_INTERNA, log.CA_StatusCode__c.intValue(), 'Status de falha interna');
        Assert.isTrue(log.CA_ErrorDescription__c.contains('Too many SOQL queries'), 'A mensagem deve ir para o log');
    }

    // ===== Auxiliares =====

    private static Boolean executar(HttpCalloutMock mock) {
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        Boolean haMais = ReclameAquiTicketsService.importar();   // não deve lançar exceção: o Service trata e loga
        Test.stopTest();
        return haMais;
    }

    private static Map<String, Case> casosPorTicket() {
        Map<String, Case> porTicket = new Map<String, Case>();
        for (Case caso : [
                SELECT Subject, Description, Origin, SuppliedName, SuppliedEmail, CA_IdTicketRA__c, CA_IdPublicoRA__c,
                    CA_AtivoRA__c, CA_StatusRA__c, CA_UltimaModificacaoRA__c, CA_NotaRA__c
                FROM Case
                WHERE CA_IdTicketRA__c != null]) {
            porTicket.put(caso.CA_IdTicketRA__c, caso);
        }
        return porTicket;
    }

    private static void assertNadaGravado(Integer logsEsperados) {
        Map<String, Case> porTicket = casosPorTicket();
        Assert.areEqual(1, porTicket.size(), 'Só o caso do TestSetup pode existir');
        Assert.areEqual('5', porTicket.get('T1').CA_StatusRA__c, 'O caso existente não pode ser alterado');
        Assert.areEqual(logsEsperados, [SELECT COUNT() FROM CA_Log__c], 'Quantidade de logs incorreta');
    }

    private static void assertSemFalhaNoLog(Integer logsEsperados) {
        Assert.areEqual(logsEsperados, [SELECT COUNT() FROM CA_Log__c], 'Quantidade de logs incorreta');
        for (CA_Log__c log : [SELECT CA_ErrorDescription__c FROM CA_Log__c]) {
            Assert.isNull(log.CA_ErrorDescription__c, 'Importação com sucesso não tem descrição de erro');
        }
    }

    // CA_ErrorDescription__c é texto longo (não filtrável no WHERE): filtra em Apex
    private static CA_Log__c assertFalhaNoLog(String tipoEsperado) {
        List<CA_Log__c> falhas = new List<CA_Log__c>();
        for (CA_Log__c log : [
                SELECT CA_ErrorDescription__c, CA_StatusCode__c, CA_Endpoint__c, CA_Response__c, CA_Method__c
                FROM CA_Log__c]) {
            if (log.CA_ErrorDescription__c != null) {
                falhas.add(log);
            }
        }
        Assert.areEqual(1, falhas.size(), 'Deve haver exatamente 1 log com o motivo da falha');
        Assert.isTrue(falhas[0].CA_ErrorDescription__c.startsWith(tipoEsperado),
            'O motivo deve começar com ' + tipoEsperado);
        return falhas[0];
    }
}