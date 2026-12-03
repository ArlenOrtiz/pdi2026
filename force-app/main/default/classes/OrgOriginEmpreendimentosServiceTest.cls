@IsTest
private class OrgOriginEmpreendimentosServiceTest {

    @TestSetup
    static void setup() {
        // Registro antigo (simula uma importação anterior). O DML fica explícito aqui (IT-561)
        CA_Empreendimento__c existente = EmpreendimentosTestFactory.buildEmpreendimento(
            EmpreendimentosTestFactory.COD_EMP_EXISTENTE, 'Nome Antigo');
        insert existente;
        insert new List<CA_Unidade__c>{
            EmpreendimentosTestFactory.buildUnidade(existente.Id, 'UN001'),
            EmpreendimentosTestFactory.buildUnidade(existente.Id, 'UN002')
        };

        // Usuário que agenda o job (PO-017: testes com perfis dos usuários).
        // O runAs separa o DML de configuração (User) do DML de dados, evitando MIXED_DML_OPERATION
        System.runAs(new User(Id = UserInfo.getUserId())) {
            User executor = EmpreendimentosTestFactory.buildUsuarioExecutor();
            insert executor;
            PermissionSet executorPs = [
                SELECT Id FROM PermissionSet
                WHERE Name = :EmpreendimentosTestFactory.PERMISSION_SET_EXECUTOR];
            insert new PermissionSetAssignment(AssigneeId = executor.Id, PermissionSetId = executorPs.Id);
        }
    }

    // ===== Busca =====

    @IsTest
    static void deveBuscarTodasAsPaginasDeEmpreendimentosEUnidades() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarPaginadoMock());

        // O startTest libera o callout depois dos dados do @TestSetup
        Test.startTest();
        List<EmpreendimentosDTO.EmpreendimentoDTO> lista =
            OrgOriginEmpreendimentosService.consultarEmpreendimentos(new OrgOriginGetEmpreendimentosApi());
        Test.stopTest();

        Assert.areEqual(2, lista.size(), 'Deve juntar os empreendimentos das duas páginas');
        Assert.areEqual(3, OrgOriginGetEmpreendimentosApiMocks.chamadasPaginado,
            'Deve fazer 3 callouts: página 1, página 2 e página extra de unidades');
        Assert.areEqual(EmpreendimentosTestFactory.COD_EMP_EXISTENTE, lista[0].codigo, 'A ordem das páginas deve ser mantida');
        Assert.areEqual(2, lista[0].unidades.size(), 'Deve juntar as unidades da página extra');
        Assert.isTrue(lista[0].unidadesDone, 'A paginação de unidades deve terminar com done = true');
    }

    // ===== Importação com sucesso =====

    @IsTest
    static void deveInserirNovosEAtualizarExistentesSemDuplicar() {
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarSucessoMock());

        Test.startTest();
        OrgOriginEmpreendimentosService.importar();
        Test.stopTest();

        Map<String, CA_Empreendimento__c> porCodigo = new Map<String, CA_Empreendimento__c>();
        for (CA_Empreendimento__c emp : [
                SELECT Name, CA_CodigoEmpreendimento__c, CA_DataUltimaIntegracao__c,
                    (SELECT CA_CodigoUnidade__c, CA_ValorTabela__c FROM Unidades__r ORDER BY CA_CodigoUnidade__c)
                FROM CA_Empreendimento__c]) {
            porCodigo.put(emp.CA_CodigoEmpreendimento__c, emp);
        }

        Assert.areEqual(2, porCodigo.size(), 'Deve haver 1 empreendimento atualizado e 1 novo, sem duplicar');
        Assert.areEqual(4, [SELECT COUNT() FROM CA_Unidade__c], 'Deve haver 2 unidades atualizadas e 2 novas');

        CA_Empreendimento__c existente = porCodigo.get(EmpreendimentosTestFactory.COD_EMP_EXISTENTE);
        Assert.areEqual('Residencial Alfa', existente.Name, 'O nome deve ser atualizado pela importação');
        Assert.areEqual(500000, existente.Unidades__r[0].CA_ValorTabela__c, 'O valor da unidade deve ser atualizado');
        Assert.isNotNull(existente.CA_DataUltimaIntegracao__c, 'A data da última integração deve ser preenchida');

        CA_Empreendimento__c novo = porCodigo.get(EmpreendimentosTestFactory.COD_EMP_NOVO);
        Assert.areEqual(2, novo.Unidades__r.size(), 'As unidades novas devem ser ligadas ao pai pelo código externo');

        // IT-561: toda chamada é registrada; no sucesso, sem descrição de erro
        List<CA_Log__c> logs = [SELECT CA_Type__c, CA_StatusCode__c, CA_ErrorDescription__c FROM CA_Log__c];
        Assert.areEqual(1, logs.size(), 'Deve haver 1 log por chamada (1 página)');
        Assert.areEqual(OrgOriginApiBase.SYSTEM_NAME, logs[0].CA_Type__c, 'O log da chamada vem da ApiBase');
        Assert.areEqual(200, logs[0].CA_StatusCode__c.intValue(), 'Status da chamada no log');
        Assert.isNull(logs[0].CA_ErrorDescription__c, 'Sucesso não tem descrição de erro');
    }

    @IsTest
    static void deveImportarComOPerfilDoUsuarioQueAgendaOJob() {
        User executor = [SELECT Id FROM User WHERE Email = 'executor.integracao@pdi.test' LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new OrgOriginGetEmpreendimentosApiMocks.ConsultarSucessoMock());

        System.runAs(executor) {
            Test.startTest();
            OrgOriginEmpreendimentosService.importar();
            Test.stopTest();
        }

        CA_Empreendimento__c novo = [
            SELECT CreatedById FROM CA_Empreendimento__c
            WHERE CA_CodigoEmpreendimento__c = :EmpreendimentosTestFactory.COD_EMP_NOVO];
        Assert.areEqual(executor.Id, novo.CreatedById, 'A importação deve rodar com o usuário que agenda o job');
        Assert.areEqual(4, [SELECT COUNT() FROM CA_Unidade__c], 'Com o perfil do executor, todas as unidades devem ser gravadas');
        assertSemFalhaNoLog();
    }

    // ===== Falhas na busca: nada gravado, motivo no log =====

    @IsTest
    static void naoDeveGravarQuandoNaoAutorizado() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarNaoAutorizadoMock());
        assertDadosIntactos(1);

        // O log é o da chamada (montado pela ApiBase) com o motivo acrescentado pelo Service
        CA_Log__c log = assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_AUTENTICACAO);
        Assert.areEqual(401, log.CA_StatusCode__c.intValue(), 'O status HTTP da chamada deve ir para o log');
        Assert.isTrue(log.CA_Endpoint__c.startsWith(OrgOriginApiBase.NAMED_CREDENTIAL), 'O endpoint da chamada deve ir para o log');
    }

    @IsTest
    static void naoDeveGravarQuandoFalharOTokenOAuth() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarTokenInvalidoMock());
        assertDadosIntactos(1);

        // Sem resposta HTTP, o Service cria o log com a mensagem da exceção e status de falha interna
        CA_Log__c log = assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_AUTENTICACAO);
        Assert.isTrue(log.CA_Response__c.contains('OAuth token'), 'A mensagem da exceção deve ir para o log');
        Assert.areEqual(OrgOriginEmpreendimentosService.STATUS_FALHA_INTERNA, log.CA_StatusCode__c.intValue(),
            'Sem resposta HTTP, o log usa o status de falha interna');
    }

    @IsTest
    static void naoDeveGravarQuandoIndisponivel() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarIndisponivelMock());
        assertDadosIntactos(1);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_INDISPONIVEL);
    }

    @IsTest
    static void naoDeveGravarQuandoOcorreTimeout() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarExcecaoCalloutMock());
        assertDadosIntactos(1);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_INDISPONIVEL);
    }

    @IsTest
    static void naoDeveGravarQuandoStatusForRejeitado() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.RespostaMock(400, '[{"errorCode":"MALFORMED_QUERY"}]'));
        assertDadosIntactos(1);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_REJEITADA);
    }

    @IsTest
    static void naoDeveGravarQuandoRespostaInvalida() {
        // Logs: 1 da chamada (200, sem erro) + 1 da falha (status de falha interna)
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarCorpoInvalidoMock());
        assertDadosIntactos(2);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_RESPOSTA_INVALIDA);
    }

    @IsTest
    static void naoDeveGravarQuandoPaginaDeUnidadesForInvalida() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.RoteadoMock(
            EmpreendimentosTestFactory.corpoPagina1(),
            new Map<String, String>{
                EmpreendimentosTestFactory.URL_PAGINA_2 => EmpreendimentosTestFactory.corpoPagina2(),
                EmpreendimentosTestFactory.URL_UNIDADES_2 => '<html>isto nao e JSON</html>'
            }));
        // 3 chamadas registradas (todas 200) + 1 log da falha
        assertDadosIntactos(4);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_RESPOSTA_INVALIDA);
    }

    @IsTest
    static void naoDeveGravarQuandoPaginacaoVierSemProximaUrl() {
        // done = false sem nextRecordsUrl: sem a validação, chamaria "callout:CA_OrgBasenull"
        executar(new OrgOriginGetEmpreendimentosApiMocks.RespostaMock(200, '{"done":false,"records":[]}'));
        assertDadosIntactos(2);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_RESPOSTA_INVALIDA);
    }

    @IsTest
    static void deveRegistrarLogMesmoComRespostaMuitoGrande() {
        // 200 mil caracteres não-JSON: o CodeLogger corta a resposta no tamanho do campo
        executar(new OrgOriginGetEmpreendimentosApiMocks.RespostaMock(200, 'x'.repeat(200000)));
        assertDadosIntactos(2);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_RESPOSTA_INVALIDA);

        // A resposta gigante fica no log da chamada (200), cortada pelo CodeLogger
        CA_Log__c chamada = [SELECT CA_Response__c FROM CA_Log__c WHERE CA_StatusCode__c = 200];
        Assert.isTrue(chamada.CA_Response__c.length() <= CA_Log__c.CA_Response__c.getDescribe().getLength(),
            'A resposta deve caber no campo');
    }

    // ===== Falhas na gravação: rollback total, motivo no log =====

    @IsTest
    static void deveDesfazerTudoQuandoGravacaoDasUnidadesFalha() {
        // Empreendimentos gravam, unidades falham: o rollback desfaz os dois.
        // Logs: 1 da chamada (que deu certo) + 1 da gravação
        executar(new OrgOriginGetEmpreendimentosApiMocks.ConsultarUnidadeInvalidaMock());
        assertDadosIntactos(2);
        assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_GRAVACAO);
    }

    @IsTest
    static void deveListarNoLogTodasAsUnidadesComProblemaPeloCodigo() {
        executar(new OrgOriginGetEmpreendimentosApiMocks.RespostaMock(200,
            EmpreendimentosTestFactory.corpoDuasUnidadesComStatusInvalido()));
        assertDadosIntactos(2);

        String motivo = assertFalhaNoLog(OrgOriginEmpreendimentosService.TIPO_GRAVACAO).CA_ErrorDescription__c;
        Assert.isTrue(motivo.contains('UN003'), 'O log deve identificar a primeira unidade pelo código');
        Assert.isTrue(motivo.contains('UN004'), 'O log deve listar todas as unidades com erro, não só a primeira');
        Assert.isTrue(motivo.contains('CA_Status__c'), 'O log deve indicar o campo com problema');
    }

    // ===== Auxiliares =====
    private static void executar(HttpCalloutMock mock) {
        Test.setMock(HttpCalloutMock.class, mock);
        Test.startTest();
        OrgOriginEmpreendimentosService.importar();   // não deve lançar exceção: o Service trata e loga
        Test.stopTest();
    }

    private static void assertDadosIntactos(Integer logsEsperados) {
        // A consulta de 1 linha falha sozinha se houver 0 ou mais de 1 empreendimento
        CA_Empreendimento__c emp = [SELECT Name, CA_DataUltimaIntegracao__c FROM CA_Empreendimento__c];
        Assert.areEqual('Nome Antigo', emp.Name, 'O empreendimento existente não pode ser alterado');
        Assert.isNull(emp.CA_DataUltimaIntegracao__c, 'A data da última integração não pode ser preenchida em falha');
        Assert.areEqual(2, [SELECT COUNT() FROM CA_Unidade__c], 'Nenhuma unidade pode ser criada ou removida');
        Assert.areEqual(logsEsperados, [SELECT COUNT() FROM CA_Log__c], 'Quantidade de logs incorreta');
    }

    // CA_ErrorDescription__c é texto longo (não filtrável no WHERE): filtra em Apex
    private static CA_Log__c assertFalhaNoLog(String tipoEsperado) {
        List<CA_Log__c> falhas = new List<CA_Log__c>();
        for (CA_Log__c log : [
                SELECT CA_ErrorDescription__c, CA_StatusCode__c, CA_Endpoint__c, CA_Response__c
                FROM CA_Log__c]) {
            if (log.CA_ErrorDescription__c != null) {
                falhas.add(log);
            }
        }
        Assert.areEqual(1, falhas.size(), 'Deve haver exatamente 1 log com o motivo da falha');
        Assert.isTrue(falhas[0].CA_ErrorDescription__c.startsWith(tipoEsperado),
            'O motivo deve começar com ' + tipoEsperado);
        // O Log Viewer conta como erro só status fora de 2xx: o log da falha não pode ficar como sucesso
        Integer status = falhas[0].CA_StatusCode__c.intValue();
        Assert.isTrue(status < 200 || status >= 300, 'O log da falha deve aparecer no filtro de erros do Log Viewer');
        return falhas[0];
    }

    private static void assertSemFalhaNoLog() {
        for (CA_Log__c log : [SELECT CA_ErrorDescription__c FROM CA_Log__c]) {
            Assert.isNull(log.CA_ErrorDescription__c, 'Nenhum log deve ter descrição de erro');
        }
    }
}
