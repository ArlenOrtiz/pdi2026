@IsTest
private class ReclameAquiTicketsIntegracaoTest {

    @TestSetup
    static void montarDados() {
        ReclameAquiTestFactory.prepararAutomacoesDeDemoDaSdo();
    }

    @IsTest
    static void deveImportarTicketsAoExecutarOQueueable() {
        String corpo = ReclameAquiTestFactory.corpoPagina(
            new List<Object>{ ReclameAquiTestFactory.ticket('T1', '2026-11-27T19:00:00.000Z') }, 1, 50, 1);
        Test.setMock(HttpCalloutMock.class,
            new ReclameAquiGetTicketsApiMocks.ConsultarPaginadoMock(new Map<Integer, String>{ 1 => corpo }));

        Test.startTest();
        System.enqueueJob(new ReclameAquiTicketsIntegracaoQueueable());
        Test.stopTest();   // executa o Queueable

        Assert.areEqual(1, [SELECT COUNT() FROM Case WHERE CA_IdTicketRA__c = 'T1'],
            'O Queueable deve chamar o Service e gravar o ticket como Case');
    }

    // Há mais páginas só na rodada inicial (ainda sem Cases). Na rodada seguinte, já com Cases
    // importados, devolve lista vazia: assim o job filho (que o teste executa) encerra a corrente
    private class MaisPaginasSoNaPrimeiraRodadaMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            Boolean primeiraRodada = [SELECT COUNT() FROM Case WHERE CA_IdTicketRA__c LIKE 'P%'] == 0;
            return primeiraRodada
                ? new ReclameAquiGetTicketsApiMocks.ConsultarSempreHaMaisMock().respond(req)
                : new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock().respond(req);
        }
    }

    @IsTest
    static void deveReenfileirarQuandoAindaHaPaginas() {
        Test.setMock(HttpCalloutMock.class, new MaisPaginasSoNaPrimeiraRodadaMock());

        // Chama rodar() direto: um Queueable já executado como job não pode enfileirar outro em teste
        Test.startTest();
        new ReclameAquiTicketsIntegracaoQueueable().rodar();
        Test.stopTest();   // executa o job filho, que não encontra mais páginas

        Assert.areEqual(1, [SELECT COUNT() FROM AsyncApexJob
            WHERE ApexClass.Name = 'ReclameAquiTicketsIntegracaoQueueable'],
            'Com mais páginas a buscar, o Queueable deve enfileirar a próxima rodada');
    }

    @IsTest
    static void naoDeveReenfileirarQuandoOsTicketsAcabaram() {
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock());

        Test.startTest();
        System.enqueueJob(new ReclameAquiTicketsIntegracaoQueueable());
        Test.stopTest();

        Assert.areEqual(1, [SELECT COUNT() FROM AsyncApexJob
            WHERE ApexClass.Name = 'ReclameAquiTicketsIntegracaoQueueable'],
            'Sem páginas restantes, a corrente de rodadas termina');
    }

    @IsTest
    static void deveAgendarOJobHorario() {
        for (CronTrigger existente : [
                SELECT Id FROM CronTrigger
                WHERE CronJobDetail.Name = :ReclameAquiTicketsIntegracaoSchedule.NOME_JOB]) {
            System.abortJob(existente.Id);
        }
        Test.setMock(HttpCalloutMock.class, new ReclameAquiGetTicketsApiMocks.ConsultarSucessoMock());

        Test.startTest();
        Id jobId = ReclameAquiTicketsIntegracaoSchedule.agendar();
        Test.stopTest();

        CronTrigger agendado = [
            SELECT CronExpression, CronJobDetail.Name
            FROM CronTrigger WHERE Id = :jobId];
        Assert.areEqual(ReclameAquiTicketsIntegracaoSchedule.CRON_A_CADA_HORA, agendado.CronExpression,
            'O job deve rodar de hora em hora');
        Assert.areEqual(ReclameAquiTicketsIntegracaoSchedule.NOME_JOB, agendado.CronJobDetail.Name,
            'O job deve ter o nome padrão');
    }
}