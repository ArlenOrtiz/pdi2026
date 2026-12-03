@IsTest
private class ReclameAquiGetTicketsApiTest {

    @IsTest
    static void deveEnviarPelaNamedCredentialERegistrarOLogDaChamada() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock());
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(null);

        api.send(ReclameAquiGetTicketsApi.SEM_CORPO);

        Assert.isTrue(api.isSuccess(), 'HTTP 200 deve ser sucesso');
        Assert.areEqual(200, api.getStatusCode(), 'Status HTTP incorreto');
        Assert.isNotNull(api.getResponseBody(), 'O corpo da resposta deve ser exposto');

        Assert.areEqual(1, api.getLogs().size(), 'Cada chamada deve gerar os dados de 1 log');
        LogsDTO log = api.getLogs()[0];
        Assert.areEqual(ReclameAquiApiBase.SYSTEM_NAME, log.type, 'O tipo do log é o nome do sistema (padrão IT-561)');
        Assert.areEqual('GET', log.method, 'Método HTTP no log');
        Assert.isTrue(log.endpoint.startsWith(ReclameAquiApiBase.NAMED_CREDENTIAL + '/tickets?'),
            'Endpoint = Named Credential (nível 2) + caminho (nível 3)');
        Assert.areEqual('Case', log.source, 'Objeto de origem no log');
        Assert.areEqual(200, log.statusCode.intValue(), 'Status HTTP no log');
        Assert.isNull(log.errorDescription, 'Chamada com sucesso não tem descrição de erro');
    }

    @IsTest
    static void deveMontarOsParametrosDaRAApi() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock());
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(Datetime.newInstanceGmt(2026, 11, 27, 14, 30, 0));

        api.irParaPagina(3);
        api.send(ReclameAquiGetTicketsApi.SEM_CORPO);

        Assert.areEqual(
            'callout:CA_ReclameAqui/tickets?last_modification_date[gte]=2026-11-27T14%3A30%3A00.000Z'
                + '&sort[last_modification_date]=ASC&page[size]=50&page[number]=3',
            api.getLogs()[0].endpoint,
            'Data em UTC, ordem ASC, 50 por página e a página pedida'
        );
    }

    @IsTest
    static void deveOmitirOFiltroDeDataNaPrimeiraCarga() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock());
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(null);

        api.send(ReclameAquiGetTicketsApi.SEM_CORPO);

        Assert.isFalse(api.getLogs()[0].endpoint.contains('[gte]'), 'Sem marca d\'água não há filtro de data');
        Assert.isTrue(api.getLogs()[0].endpoint.contains('page[number]=1'), 'Começa na página 1');
    }

    @IsTest
    static void deveRegistrarOLogMesmoQuandoOStatusForDeErro() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarNaoAutorizadoMock());
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(null);

        api.send(ReclameAquiGetTicketsApi.SEM_CORPO);

        Assert.isFalse(api.isSuccess(), 'HTTP 401 não é sucesso');
        Assert.areEqual(401, api.getStatusCode(), 'Status HTTP incorreto');
        Assert.areEqual(1, api.getLogs().size(), 'A chamada com erro HTTP também gera log');
        Assert.areEqual(401, api.getLogs()[0].statusCode.intValue(), 'Status HTTP no log');
    }

    @IsTest
    static void deveDeixarACalloutExceptionSubirSemLog() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarExcecaoCalloutMock());
        ReclameAquiGetTicketsApi api = new ReclameAquiGetTicketsApi(null);

        try {
            api.send(ReclameAquiGetTicketsApi.SEM_CORPO);
            Assert.fail('A ApiBase padrão não trata CalloutException: ela deve subir para o Service');
        } catch (CalloutException e) {
            Assert.isTrue(e.getMessage().contains('Read timed out'), 'A mensagem original deve ser preservada');
        }
        Assert.isFalse(api.isSuccess(), 'Sem resposta não é sucesso');
        Assert.isNull(api.getStatusCode(), 'Sem resposta não há status');
        Assert.areEqual(0, api.getLogs().size(), 'Sem resposta a ApiBase não monta log: o Service cria');
    }
}