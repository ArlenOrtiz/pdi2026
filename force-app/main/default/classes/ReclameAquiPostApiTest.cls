@IsTest
private class ReclameAquiPostApiTest {

    private static String boundaryDo(HttpRequest req) {
        return req.getHeader('Content-Type').substringAfter('boundary=');
    }

    @IsTest
    static void deveEnviarRespostaPublicaComoMultipart() {
        ReclameAquiPostApiMocks.SucessoMock mock = new ReclameAquiPostApiMocks.SucessoMock();
        Test.setMock(HttpCalloutMock.class, mock);

        ReclameAquiPostRespostaPublicaApi api = new ReclameAquiPostRespostaPublicaApi();
        api.enviar(new Map<String, String>{ 'id' => 'T1', 'message' => 'Olá, já resolvemos.' });

        HttpRequest req = mock.requisicao;
        Assert.areEqual('POST', req.getMethod(), 'Escrita na RA é POST');
        Assert.areEqual('callout:CA_ReclameAqui/tickets/message/public', req.getEndpoint(),
            'Deveria chamar o endpoint de resposta pública pela Named Credential');
        Assert.isTrue(req.getHeader('Content-Type').startsWith(System.Label.CA_ReclameAquiTipoConteudoEscrita + '; boundary='),
            'O Content-Type vem do rótulo e leva o boundary');
        Assert.isTrue(req.getBody().contains('name="message"\r\n\r\nOlá, já resolvemos.\r\n'),
            'O corpo deveria trazer a mensagem como parte multipart');
        Assert.isTrue(api.isSuccess(), '200 é sucesso');
        Assert.areEqual(1, api.getLogs().size(), 'Toda chamada gera um log');
    }

    @IsTest
    static void deveUsarOMesmoBoundaryNoHeaderENoCorpo() {
        ReclameAquiPostApiMocks.SucessoMock mock = new ReclameAquiPostApiMocks.SucessoMock();
        Test.setMock(HttpCalloutMock.class, mock);

        new ReclameAquiPostMensagemPrivadaApi().enviar(new Map<String, String>{ 'id' => 'T1', 'message' => 'Oi' });

        String boundary = boundaryDo(mock.requisicao);
        String corpo = mock.requisicao.getBody();
        Assert.isTrue(String.isNotBlank(boundary), 'O header deveria trazer um boundary');
        Assert.isTrue(corpo.startsWith('--' + boundary + '\r\n'), 'O corpo abre com o boundary do header');
        Assert.isTrue(corpo.endsWith('--' + boundary + '--\r\n'), 'O corpo fecha com o boundary do header');
    }

    @IsTest
    static void deveApontarCadaApiParaSeuEndpoint() {
        ReclameAquiPostApiMocks.SucessoMock mock = new ReclameAquiPostApiMocks.SucessoMock();
        Test.setMock(HttpCalloutMock.class, mock);

        new ReclameAquiPostMensagemPrivadaApi().enviar(new Map<String, String>{ 'id' => 'T1', 'message' => 'Oi' });
        Assert.areEqual('callout:CA_ReclameAqui/tickets/message/private', mock.requisicao.getEndpoint(),
            'Mensagem privada tem endpoint próprio');

        new ReclameAquiPostPedidoAvaliacaoApi().enviar(new Map<String, String>{ 'id' => 'T1' });
        Assert.areEqual('callout:CA_ReclameAqui/tickets/evaluation', mock.requisicao.getEndpoint(),
            'Pedido de avaliação tem endpoint próprio');
        Assert.isFalse(mock.requisicao.getBody().contains('name="message"'),
            'O pedido de avaliação só envia o id');
    }

    @IsTest
    static void deveExporStatusECorpoQuandoARaRecusa() {
        Test.setMock(HttpCalloutMock.class,
            new ReclameAquiPostApiMocks.ErroMock(409, 40930, 'Mensagem repetida'));

        ReclameAquiPostRespostaPublicaApi api = new ReclameAquiPostRespostaPublicaApi();
        api.enviar(new Map<String, String>{ 'id' => 'T1', 'message' => 'Repetida' });

        Assert.isFalse(api.isSuccess(), '409 não é sucesso');
        Assert.areEqual(409, api.getStatusCode(), 'O status deveria ficar disponível para o Service');
        Assert.isTrue(api.getResponseBody().contains('40930'),
            'O corpo de erro deveria ficar disponível para o Service traduzir na B8');
    }
}