@IsTest
public class ReclameAquiGetTicketsApiMocks {

    public static final String CORPO_VAZIO =
        '{"data":[],"meta":{"page":{"number":1,"size":50},"total":0}}';

    // Contador de chamadas dos mocks paginados (só a classe de topo pode ter static)
    public static Integer chamadas = 0;

    // Base: devolve sempre o mesmo status e corpo
    public virtual class RespostaMock implements HttpCalloutMock {
        protected Integer statusCode;
        protected String corpo;

        public RespostaMock(Integer statusCode, String corpo) {
            this.statusCode = statusCode;
            this.corpo = corpo;
        }

        public HttpResponse respond(HttpRequest req) {
            return resposta(statusCode, corpo);
        }
    }

    public class ConsultarSucessoMock extends RespostaMock {
        public ConsultarSucessoMock() {
            super(200, CORPO_VAZIO);
        }
    }

    // Formato de erro da RA API: {message, code, success}
    public class ConsultarNaoAutorizadoMock extends RespostaMock {
        public ConsultarNaoAutorizadoMock() {
            super(401, '{"message":"Invalid or empty credentials.","code":401,"success":false}');
        }
    }

    public class ConsultarIndisponivelMock extends RespostaMock {
        public ConsultarIndisponivelMock() {
            super(503, 'Service Unavailable');
        }
    }

    public class ConsultarLimiteRequisicoesMock extends RespostaMock {
        public ConsultarLimiteRequisicoesMock() {
            super(429, '{"message":"Too Many Requests","code":429,"success":false}');
        }
    }

    public class ConsultarCorpoInvalidoMock extends RespostaMock {
        public ConsultarCorpoInvalidoMock() {
            super(200, '<html>isto nao e JSON</html>');
        }
    }

    // Simula timeout ou falha de rede: não há resposta HTTP
    public class ConsultarExcecaoCalloutMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Read timed out');
        }
    }

    // Credencial inválida não gera 401: a plataforma falha ao buscar o token e lança exceção
    public class ConsultarTokenInvalidoMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Unable to fetch the OAuth token. Error: invalid_client. '
                + 'Error description: invalid client credentials.');
        }
    }

    // Responde conforme o page[number] da URL; página que não está no mapa devolve lista vazia
    public class ConsultarPaginadoMock implements HttpCalloutMock {
        private Map<Integer, String> corpoPorPagina;

        public ConsultarPaginadoMock(Map<Integer, String> corpoPorPagina) {
            this.corpoPorPagina = corpoPorPagina;
        }

        public HttpResponse respond(HttpRequest req) {
            chamadas++;
            Integer pagina = numeroDaPagina(req);
            return resposta(200, corpoPorPagina.containsKey(pagina) ? corpoPorPagina.get(pagina) : CORPO_VAZIO);
        }
    }

    // A página 1 responde 200; qualquer outra estoura o limite de requisições (429)
    public class ConsultarLimiteNaPaginaDoisMock implements HttpCalloutMock {
        private String corpoPagina1;

        public ConsultarLimiteNaPaginaDoisMock(String corpoPagina1) {
            this.corpoPagina1 = corpoPagina1;
        }

        public HttpResponse respond(HttpRequest req) {
            chamadas++;
            return numeroDaPagina(req) == 1
                ? resposta(200, corpoPagina1)
                : resposta(429, '{"message":"Too Many Requests","code":429,"success":false}');
        }
    }

    // Sempre devolve 1 ticket novo por página e diz que ainda há 1000 no total
    public class ConsultarSempreHaMaisMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            chamadas++;
            Integer pagina = numeroDaPagina(req);
            Map<String, Object> ticket = ReclameAquiTestFactory.ticket(
                'P' + pagina, '2026-11-27T20:0' + pagina + ':00.000Z');
            return resposta(200, ReclameAquiTestFactory.corpoPagina(new List<Object>{ ticket }, pagina, 50, 1000));
        }
    }

    // page[number] é o último parâmetro da URL montada pela ReclameAquiGetTicketsApi
    private static Integer numeroDaPagina(HttpRequest req) {
        return Integer.valueOf(req.getEndpoint().substringAfter('page[number]='));
    }

    private static HttpResponse resposta(Integer statusCode, String corpo) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(statusCode);
        res.setHeader('Content-Type', 'application/json');
        res.setBody(corpo);
        return res;
    }
}