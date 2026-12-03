@IsTest
private class OrgOriginGetEmpreendimentosApiTest {

    @IsTest
    static void deveEnviarPelaNamedCredentialERegistrarOLogDaChamada() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarSucessoMock());
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();

        api.send(OrgOriginGetEmpreendimentosApi.SEM_CORPO);

        Assert.isTrue(api.isSuccess(), 'HTTP 200 deve ser sucesso');
        Assert.areEqual(200, api.getStatusCode(), 'Status HTTP incorreto');
        Assert.isNotNull(api.getResponseBody(), 'O corpo da resposta deve ser exposto');

        Assert.areEqual(1, api.getLogs().size(), 'Cada chamada deve gerar os dados de 1 log');
        LogsDTO log = api.getLogs()[0];
        Assert.areEqual(OrgOriginApiBase.SYSTEM_NAME, log.type, 'O tipo do log é o nome do sistema (padrão IT-561)');
        Assert.areEqual('GET', log.method, 'Método HTTP no log');
        Assert.isTrue(log.endpoint.startsWith(OrgOriginApiBase.NAMED_CREDENTIAL + OrgOriginApiBase.API_PATH + '/query?q='),
            'Endpoint = Named Credential (nível 2) + caminho da query (nível 3)');
        Assert.areEqual('CA_Empreendimento__c', log.source, 'Objeto de origem no log');
        Assert.areEqual(200, log.statusCode.intValue(), 'Status HTTP no log');
        Assert.isNull(log.errorDescription, 'Chamada com sucesso não tem descrição de erro');
    }

    @IsTest
    static void deveUsarAProximaPaginaComoEndpoint() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarPaginadoMock());
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();

        api.irParaProximaPagina(EmpreendimentosTestFactory.URL_PAGINA_2);
        api.send(OrgOriginGetEmpreendimentosApi.SEM_CORPO);

        Assert.areEqual(OrgOriginApiBase.NAMED_CREDENTIAL + EmpreendimentosTestFactory.URL_PAGINA_2,
            api.getLogs()[0].endpoint, 'O nextRecordsUrl deve ser usado como caminho, sem nova codificação');
    }

    @IsTest
    static void deveEnviarCorpoQuandoInformado() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarSucessoMock());
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();

        api.send('{"teste":true}');

        Assert.areEqual('{"teste":true}', api.getLogs()[0].payload, 'O payload enviado deve ir para o log');
    }

    @IsTest
    static void deveRegistrarOLogMesmoQuandoOStatusForDeErro() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarNaoAutorizadoMock());
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();

        api.send(OrgOriginGetEmpreendimentosApi.SEM_CORPO);

        Assert.isFalse(api.isSuccess(), 'HTTP 401 não é sucesso');
        Assert.areEqual(401, api.getStatusCode(), 'Status HTTP incorreto');
        Assert.areEqual(1, api.getLogs().size(), 'A chamada com erro HTTP também gera log');
        Assert.areEqual(401, api.getLogs()[0].statusCode.intValue(), 'Status HTTP no log');
    }

    @IsTest
    static void deveDeixarACalloutExceptionSubirSemLog() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarExcecaoCalloutMock());
        OrgOriginGetEmpreendimentosApi api = new OrgOriginGetEmpreendimentosApi();

        try {
            api.send(OrgOriginGetEmpreendimentosApi.SEM_CORPO);
            Assert.fail('A ApiBase padrão não trata CalloutException: ela deve subir para o Service');
        } catch (CalloutException e) {
            Assert.isTrue(e.getMessage().contains('Read timed out'), 'A mensagem original deve ser preservada');
        }
        Assert.isFalse(api.isSuccess(), 'Sem resposta não é sucesso');
        Assert.isNull(api.getStatusCode(), 'Sem resposta não há status');
        Assert.isNull(api.getResponseBody(), 'Sem resposta não há corpo');
        Assert.areEqual(0, api.getLogs().size(), 'Sem resposta a ApiBase não monta log: o Service cria');
    }
}
