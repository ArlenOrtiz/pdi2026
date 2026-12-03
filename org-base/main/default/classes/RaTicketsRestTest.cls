@IsTest
private class RaTicketsRestTest {

    @TestSetup
    static void criarDados() {
        List<CA_TicketRA__c> tickets = new List<CA_TicketRA__c>();
        for (Integer i = 1; i <= 3; i++) {
            tickets.add(new CA_TicketRA__c(
                CA_Titulo__c = 'Reclamação ' + i,
                CA_Descricao__c = 'Descrição ' + i,
                CA_NomeConsumidor__c = 'Consumidor ' + i,
                CA_EmailConsumidor__c = 'consumidor' + i + '@teste.com'
            ));
        }
        insert tickets;
    }

    private static RestResponse consultar(Map<String, String> parametros) {
        RestRequest requisicao = new RestRequest();
        requisicao.requestURI = '/services/apexrest/ra/api/ticket/v1/tickets';
        requisicao.httpMethod = 'GET';
        for (String chave : parametros.keySet()) {
            requisicao.params.put(chave, parametros.get(chave));
        }
        RestContext.request = requisicao;
        RestContext.response = new RestResponse();
        RaTicketsRest.consultar();
        return RestContext.response;
    }

    private static Map<String, Object> corpo(RestResponse resposta) {
        return (Map<String, Object>) JSON.deserializeUntyped(resposta.responseBody.toString());
    }

    private static List<Object> dados(RestResponse resposta) {
        return (List<Object>) corpo(resposta).get('data');
    }

    private static Map<String, Object> paginaDe(RestResponse resposta) {
        Map<String, Object> meta = (Map<String, Object>) corpo(resposta).get('meta');
        return (Map<String, Object>) meta.get('page');
    }

    private static String idDe(Object ticket) {
        return (String) ((Map<String, Object>) ticket).get('id');
    }

    private static Map<String, String> filtroData(String data) {
        return new Map<String, String>{ 'last_modification_date[gte]' => data };
    }

    @IsTest
    static void deveRetornarEstruturaDataEMeta() {
        RestResponse resposta = consultar(new Map<String, String>());

        Assert.areEqual(200, resposta.statusCode, 'Deveria responder 200');
        Map<String, Object> meta = (Map<String, Object>) corpo(resposta).get('meta');
        Assert.areEqual(3, meta.get('total'), 'Deveria contar os 3 tickets');
        Assert.areEqual(1, paginaDe(resposta).get('number'), 'Deveria estar na página 1');
        Assert.areEqual(25, paginaDe(resposta).get('size'), 'O tamanho padrão é 25');

        List<Object> tickets = dados(resposta);
        Assert.areEqual(3, tickets.size(), 'Deveria trazer os 3 tickets');
        Map<String, Object> ticket = (Map<String, Object>) tickets[0];
        Assert.isTrue(((String) ticket.get('source_external_id')).startsWith('RA-'), 'O ID público deveria começar com RA-');
        Assert.areEqual(true, ticket.get('active'), 'Ticket novo deveria estar ativo');
        Assert.areEqual('-1', ticket.get('rating'), 'Sem avaliação a nota é -1');
        Assert.areEqual(5, ((List<Object>) ticket.get('ra_status'))[0], 'Deveria estar Não respondido');

        List<Object> interacoes = (List<Object>) ticket.get('interactions');
        Assert.areEqual(1, interacoes.size(), 'Deveria trazer a manifestação');
        Assert.areEqual(1, ((Map<String, Object>) interacoes[0]).get('ticket_interaction_type_id'), 'Deveria ser do tipo 1');
    }

    @IsTest
    static void devePaginar() {
        RestResponse primeira = consultar(new Map<String, String>{ 'page[size]' => '2', 'page[number]' => '1' });
        RestResponse segunda = consultar(new Map<String, String>{ 'page[size]' => '2', 'page[number]' => '2' });

        Assert.areEqual(2, dados(primeira).size(), 'A primeira página deveria ter 2');
        Assert.areEqual(1, dados(segunda).size(), 'A segunda página deveria ter 1');
        Assert.areNotEqual(idDe(dados(primeira)[0]), idDe(dados(segunda)[0]), 'As páginas não podem repetir tickets');
        Assert.areEqual(3, ((Map<String, Object>) corpo(segunda).get('meta')).get('total'), 'O total não muda entre páginas');
    }

    @IsTest
    static void deveLimitarOTamanhoMaximo() {
        RestResponse resposta = consultar(new Map<String, String>{ 'page[size]' => '500' });

        Assert.areEqual(50, paginaDe(resposta).get('size'), 'O tamanho máximo é 50');
    }

    @IsTest
    static void deveFiltrarPorDataMinima() {
        String formato = 'yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'';
        String amanha = Datetime.now().addDays(1).formatGmt(formato);
        String ontem = Datetime.now().addDays(-1).formatGmt(formato);

        Assert.areEqual(0, dados(consultar(filtroData(amanha))).size(), 'Nada foi modificado depois de amanhã');
        Assert.areEqual(3, dados(consultar(filtroData(ontem))).size(), 'Tudo foi modificado depois de ontem');
    }

    @IsTest
    static void deveAceitarOsFormatosDeDataDaDocumentacao() {
        Datetime ontem = Datetime.now().addDays(-1);
        List<String> formatos = new List<String>{
            ontem.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\''),
            ontem.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\''),
            ontem.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss')
        };

        for (String formato : formatos) {
            RestResponse resposta = consultar(filtroData(formato));
            Assert.areEqual(200, resposta.statusCode, 'Deveria aceitar o formato ' + formato);
            Assert.areEqual(3, dados(resposta).size(), 'Deveria filtrar com o formato ' + formato);
        }
    }

    @IsTest
    static void deveOrdenarEmAscEDesc() {
        List<Object> crescente = dados(consultar(new Map<String, String>{ 'sort[last_modification_date]' => 'ASC' }));
        List<Object> decrescente = dados(consultar(new Map<String, String>{ 'sort[last_modification_date]' => 'desc' }));

        Assert.areEqual(idDe(crescente[0]), idDe(decrescente[2]), 'DESC deveria ser o inverso de ASC');
        Assert.areEqual(idDe(crescente[2]), idDe(decrescente[0]), 'DESC deveria ser o inverso de ASC');
    }

    @IsTest
    static void deveRetornarAvaliacaoDoConsumidor() {
        CA_TicketRA__c avaliado = [SELECT Id, Name FROM CA_TicketRA__c LIMIT 1];
        avaliado.CA_Nota__c = 9;
        avaliado.CA_Resolvido__c = true;
        update avaliado;

        Map<String, Object> encontrado = null;
        for (Object item : dados(consultar(new Map<String, String>()))) {
            Map<String, Object> atual = (Map<String, Object>) item;
            if ((String) atual.get('source_external_id') == avaliado.Name) {
                encontrado = atual;
            }
        }

        Assert.isNotNull(encontrado, 'O ticket avaliado deveria vir na resposta');
        Assert.areEqual('9', encontrado.get('rating'), 'A nota deveria vir como texto');
        Assert.areEqual(true, encontrado.get('resolved_issue'), 'Deveria vir resolvido');
        Assert.areEqual(18, ((List<Object>) encontrado.get('ra_status'))[0], 'Deveria estar Avaliado Resolvido');
        Assert.areEqual(false, encontrado.get('request_evaluation'), 'Já avaliado, não pode pedir avaliação');
    }

    @IsTest
    static void deveDevolver400ParaParametrosInvalidos() {
        List<Map<String, String>> invalidos = new List<Map<String, String>>{
            new Map<String, String>{ 'page[size]' => 'abc' },
            new Map<String, String>{ 'page[size]' => '0' },
            new Map<String, String>{ 'page[number]' => '-1' },
            new Map<String, String>{ 'sort[last_modification_date]' => 'aleatorio' },
            new Map<String, String>{ 'last_modification_date[gte]' => 'ontem' }
        };

        for (Map<String, String> parametros : invalidos) {
            RestResponse resposta = consultar(parametros);
            Assert.areEqual(400, resposta.statusCode, 'Deveria rejeitar ' + parametros);
            Assert.areEqual(4000, corpo(resposta).get('code'), 'Código de erro de parâmetro inválido');
            Assert.areEqual(false, corpo(resposta).get('success'), 'success deveria ser false');
        }
    }

    @IsTest
    static void deveRejeitarPaginaAlemDoLimite() {
        RestResponse resposta = consultar(new Map<String, String>{ 'page[size]' => '50', 'page[number]' => '2000' });

        Assert.areEqual(400, resposta.statusCode, 'Deveria rejeitar página muito distante');
        Assert.areEqual(4001, corpo(resposta).get('code'), 'Código de página fora do limite');
    }
}