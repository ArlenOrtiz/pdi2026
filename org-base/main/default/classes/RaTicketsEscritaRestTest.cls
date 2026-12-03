@IsTest
private class RaTicketsEscritaRestTest {

    private static final String BOUNDARY = 'limiteTeste';
    private static final String PUBLICA = 'message/public';
    private static final String PRIVADA = 'message/private';
    private static final String AVALIACAO = 'evaluation';

    @TestSetup
    static void criarDados() {
        insert new CA_TicketRA__c(
            CA_Titulo__c = 'Reclamação de teste',
            CA_Descricao__c = 'Descrição de teste',
            CA_NomeConsumidor__c = 'Consumidor',
            CA_EmailConsumidor__c = 'consumidor@teste.com'
        );
    }

    // ---------- helpers ----------

    private static String idTicket() {
        return [SELECT Id FROM CA_TicketRA__c LIMIT 1].Id;
    }

    private static CA_TicketRA__c ticket() {
        return [SELECT CA_Status__c, CA_PodeSolicitarAvaliacao__c FROM CA_TicketRA__c LIMIT 1];
    }

    private static RestResponse postar(String caminho, Map<String, String> campos) {
        String texto = '';
        for (String nome : campos.keySet()) {
            texto += '--' + BOUNDARY + '\r\n'
                + 'Content-Disposition: form-data; name="' + nome + '"\r\n\r\n'
                + campos.get(nome) + '\r\n';
        }

        RestRequest requisicao = new RestRequest();
        requisicao.requestURI = '/services/apexrest/ra/api/ticket/v1/tickets/' + caminho;
        requisicao.httpMethod = 'POST';
        requisicao.addHeader('Content-Type', 'text/plain; boundary=' + BOUNDARY);
        requisicao.requestBody = Blob.valueOf(texto + '--' + BOUNDARY + '--\r\n');
        RestContext.request = requisicao;
        RestContext.response = new RestResponse();

        switch on caminho {
            when 'message/public' { RaMensagemPublicaRest.enviar(); }
            when 'message/private' { RaMensagemPrivadaRest.enviar(); }
            when 'evaluation' { RaAvaliacaoRest.solicitar(); }
        }
        return RestContext.response;
    }

    private static RestResponse responder(String mensagem) {
        return postar(PUBLICA, new Map<String, String>{ 'id' => idTicket(), 'message' => mensagem });
    }

    private static Object codigo(RestResponse resposta) {
        return ((Map<String, Object>) JSON.deserializeUntyped(resposta.responseBody.toString())).get('code');
    }

    private static Integer interacoesDoTipo(String tipo) {
        return [SELECT COUNT() FROM CA_InteracaoRA__c WHERE CA_Tipo__c = :tipo];
    }

    // ---------- resposta pública ----------

    @IsTest
    static void deveRegistrarRespostaPublicaEMarcarComoRespondido() {
        RestResponse resposta = responder('Olá, já estamos verificando.');

        Assert.areEqual(200, resposta.statusCode, 'A resposta pública deveria ser aceita');
        Assert.areEqual(1, interacoesDoTipo('2'), 'Deveria gravar uma interação do tipo 2');
        Assert.areEqual('6', ticket().CA_Status__c, 'O ticket deveria passar para Respondido');
        Assert.isTrue(ticket().CA_PodeSolicitarAvaliacao__c, 'Depois da resposta a avaliação fica disponível');
    }

    @IsTest
    static void naoDeveAceitarMensagemRepetidaEmMenosDe15Minutos() {
        responder('Mesmo texto');
        RestResponse repetida = responder('Mesmo texto');

        Assert.areEqual(409, repetida.statusCode, 'Mensagem repetida deveria dar 409');
        Assert.areEqual(40930, codigo(repetida), 'Código da mensagem repetida é 40930');
        Assert.areEqual(1, interacoesDoTipo('2'), 'A repetida não pode ser gravada');
    }

    @IsTest
    static void deveTratarMaiusculasComoMensagemDiferente() {
        // Prova o uso de equals: com == as duas seriam "iguais" e a segunda seria recusada
        responder('texto');
        RestResponse outra = responder('TEXTO');

        Assert.areEqual(200, outra.statusCode, 'Texto com caixa diferente não é repetição');
        Assert.areEqual(2, interacoesDoTipo('2'), 'As duas respostas deveriam ser gravadas');
    }

    // ---------- mensagem privada ----------

    @IsTest
    static void naoDeveEnviarMensagemPrivadaAntesDaRespostaPublica() {
        RestResponse resposta = postar(PRIVADA, new Map<String, String>{ 'id' => idTicket(), 'message' => 'Oi' });

        Assert.areEqual(409, resposta.statusCode, 'Ticket não respondido deveria recusar mensagem privada');
        Assert.areEqual(4093, codigo(resposta), 'Código de ticket não respondido é 4093');
    }

    @IsTest
    static void deveEnviarMensagemPrivadaDepoisDaRespostaPublica() {
        responder('Resposta pública');
        RestResponse resposta = postar(PRIVADA, new Map<String, String>{ 'id' => idTicket(), 'message' => 'Me passa seu CPF?' });

        Assert.areEqual(200, resposta.statusCode, 'Depois da resposta pública a privada é aceita');
        Assert.areEqual(1, interacoesDoTipo('3'), 'Deveria gravar uma interação do tipo 3');
        Assert.areEqual('6', ticket().CA_Status__c, 'Mensagem privada não muda o status');
    }

    // ---------- avaliação ----------

    @IsTest
    static void deveSolicitarAvaliacaoUmaUnicaVez() {
        responder('Resolvido, pode avaliar.');

        RestResponse primeira = postar(AVALIACAO, new Map<String, String>{ 'id' => idTicket() });
        Assert.areEqual(200, primeira.statusCode, 'O primeiro pedido de avaliação deveria ser aceito');
        Assert.isFalse(ticket().CA_PodeSolicitarAvaliacao__c, 'Depois do pedido a avaliação deixa de estar disponível');

        RestResponse segunda = postar(AVALIACAO, new Map<String, String>{ 'id' => idTicket() });
        Assert.areEqual(409, segunda.statusCode, 'O segundo pedido deveria ser recusado');
        Assert.areEqual(4093, codigo(segunda), 'Código de avaliação indisponível é 4093');
    }

    @IsTest
    static void naoDeveSolicitarAvaliacaoDeTicketNaoRespondido() {
        RestResponse resposta = postar(AVALIACAO, new Map<String, String>{ 'id' => idTicket() });

        Assert.areEqual(409, resposta.statusCode, 'Sem resposta pública não há avaliação');
        Assert.areEqual(4093, codigo(resposta), 'Código de avaliação indisponível é 4093');
    }

    // ---------- erros comuns ----------

    @IsTest
    static void deveRetornar404ParaTicketInexistente() {
        RestResponse malformado = postar(PUBLICA, new Map<String, String>{ 'id' => 'naoexiste', 'message' => 'X' });
        Assert.areEqual(404, malformado.statusCode, 'Id malformado deveria dar 404');
        Assert.areEqual(4040, codigo(malformado), 'Código de não encontrado é 4040');

        // Id válido, mas de outro objeto: passa no Id.valueOf e não acha ticket
        RestResponse deOutroObjeto = postar(PUBLICA, new Map<String, String>{ 'id' => UserInfo.getUserId(), 'message' => 'X' });
        Assert.areEqual(404, deOutroObjeto.statusCode, 'Id que não é de ticket deveria dar 404');
    }

    @IsTest
    static void deveRetornar409ParaTicketInativo() {
        update new CA_TicketRA__c(Id = idTicket(), CA_Ativo__c = false);

        RestResponse resposta = responder('Oi');

        Assert.areEqual(409, resposta.statusCode, 'Ticket inativo deveria dar 409');
        Assert.areEqual(4090, codigo(resposta), 'Código de ticket inativo é 4090');
    }

    @IsTest
    static void deveExigirIdEMensagem() {
        RestResponse semMensagem = postar(PUBLICA, new Map<String, String>{ 'id' => idTicket() });
        Assert.areEqual(400, semMensagem.statusCode, 'Sem message deveria dar 400');
        Assert.areEqual(4000, codigo(semMensagem), 'Código de parâmetro inválido é 4000');

        RestResponse semId = postar(AVALIACAO, new Map<String, String>());
        Assert.areEqual(400, semId.statusCode, 'Sem id deveria dar 400');
        Assert.areEqual(4000, codigo(semId), 'Código de parâmetro inválido é 4000');
    }
}