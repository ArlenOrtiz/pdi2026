@IsTest
private class TicketRATriggerHandlerTest {

    private static CA_TicketRA__c criarTicket() {
        CA_TicketRA__c ticket = new CA_TicketRA__c(
            CA_Titulo__c = 'Produto chegou quebrado',
            CA_Descricao__c = 'Recebi o produto com a tela trincada.',
            CA_NomeConsumidor__c = 'Consumidor Teste',
            CA_EmailConsumidor__c = 'consumidor@teste.com'
        );
        insert ticket;
        return ticket;
    }

    private static void interagir(Id ticketId, String tipo) {
        insert new CA_InteracaoRA__c(
            CA_Ticket__c = ticketId,
            CA_Tipo__c = tipo,
            CA_Mensagem__c = 'Mensagem de teste'
        );
    }

    private static CA_TicketRA__c buscar(Id ticketId) {
        return [
            SELECT CA_Status__c, CA_PodeSolicitarAvaliacao__c, CA_DataUltimaModificacao__c
            FROM CA_TicketRA__c
            WHERE Id = :ticketId
        ];
    }

    @IsTest
    static void deveCriarManifestacaoAoAbrirTicket() {
        Test.startTest();
        CA_TicketRA__c ticket = criarTicket();
        Test.stopTest();

        List<CA_InteracaoRA__c> interacoes = [
            SELECT CA_Tipo__c, CA_Mensagem__c FROM CA_InteracaoRA__c WHERE CA_Ticket__c = :ticket.Id
        ];
        Assert.areEqual(1, interacoes.size(), 'Deveria criar uma manifestação');
        Assert.areEqual('1', interacoes[0].CA_Tipo__c, 'A interação deveria ser do tipo Manifestação');
        Assert.areEqual('Recebi o produto com a tela trincada.', interacoes[0].CA_Mensagem__c, 'A manifestação deveria levar a descrição');

        CA_TicketRA__c salvo = buscar(ticket.Id);
        Assert.areEqual('5', salvo.CA_Status__c, 'Ticket novo deveria ficar Não respondido');
        Assert.isNotNull(salvo.CA_DataUltimaModificacao__c, 'A data de modificação deveria ser preenchida');
    }

    @IsTest
    static void deveMarcarRespondidoAoRespostaPublica() {
        CA_TicketRA__c ticket = criarTicket();

        Test.startTest();
        interagir(ticket.Id, '2');
        Test.stopTest();

        CA_TicketRA__c salvo = buscar(ticket.Id);
        Assert.areEqual('6', salvo.CA_Status__c, 'Deveria ficar Respondido');
        Assert.isTrue(salvo.CA_PodeSolicitarAvaliacao__c, 'Deveria liberar o pedido de avaliação');
    }

    @IsTest
    static void deveMarcarReplicaDaEmpresaAposReplicaDoConsumidor() {
        CA_TicketRA__c ticket = criarTicket();
        interagir(ticket.Id, '2');

        Test.startTest();
        interagir(ticket.Id, '4');
        CA_TicketRA__c aposReplica = buscar(ticket.Id);
        interagir(ticket.Id, '2');
        Test.stopTest();

        Assert.areEqual('7', aposReplica.CA_Status__c, 'Deveria ficar Réplica do consumidor');
        Assert.isFalse(aposReplica.CA_PodeSolicitarAvaliacao__c, 'Com réplica do consumidor não pode pedir avaliação');
        Assert.areEqual('8', buscar(ticket.Id).CA_Status__c, 'Deveria ficar Réplica da empresa');
    }

    @IsTest
    static void deveManterStatusEmMensagemPrivada() {
        CA_TicketRA__c ticket = criarTicket();

        Test.startTest();
        interagir(ticket.Id, '3');
        Test.stopTest();

        Assert.areEqual('5', buscar(ticket.Id).CA_Status__c, 'Mensagem privada não muda o status');
    }

    @IsTest
    static void deveMarcarAvaliadoResolvido() {
        CA_TicketRA__c ticket = criarTicket();
        ticket.CA_Nota__c = 9;
        ticket.CA_Resolvido__c = true;

        Test.startTest();
        update ticket;
        Test.stopTest();

        CA_TicketRA__c salvo = buscar(ticket.Id);
        Assert.areEqual('18', salvo.CA_Status__c, 'Deveria ficar Avaliado Resolvido');
        Assert.isFalse(salvo.CA_PodeSolicitarAvaliacao__c, 'Depois de avaliado não pode pedir avaliação');
    }

    @IsTest
    static void deveMarcarAvaliadoNaoResolvido() {
        CA_TicketRA__c ticket = criarTicket();
        ticket.CA_Nota__c = 2;
        ticket.CA_Resolvido__c = false;

        Test.startTest();
        update ticket;
        Test.stopTest();

        Assert.areEqual('19', buscar(ticket.Id).CA_Status__c, 'Deveria ficar Avaliado Não Resolvido');
    }

    @IsTest
    static void deveProcessarEmLote() {
        List<CA_TicketRA__c> tickets = new List<CA_TicketRA__c>();
        for (Integer i = 0; i < 200; i++) {
            tickets.add(new CA_TicketRA__c(CA_Titulo__c = 'Ticket ' + i, CA_Descricao__c = 'Descrição ' + i));
        }
        insert tickets;

        List<CA_InteracaoRA__c> respostas = new List<CA_InteracaoRA__c>();
        for (CA_TicketRA__c ticket : tickets) {
            respostas.add(new CA_InteracaoRA__c(CA_Ticket__c = ticket.Id, CA_Tipo__c = '2', CA_Mensagem__c = 'Resposta'));
        }

        Test.startTest();
        insert respostas;
        Test.stopTest();

        Assert.areEqual(200, [SELECT COUNT() FROM CA_TicketRA__c WHERE CA_Status__c = '6'], 'Todos deveriam ficar Respondidos');
        Assert.areEqual(400, [SELECT COUNT() FROM CA_InteracaoRA__c], 'Deveria haver 200 manifestações e 200 respostas');
    }
}