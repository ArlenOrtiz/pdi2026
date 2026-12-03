@IsTest
public class ReclameAquiPostApiMocks {

    public class SucessoMock implements HttpCalloutMock {
        public HttpRequest requisicao;

        public HttpResponse respond(HttpRequest req) {
            this.requisicao = req;
            return resposta(200, '{"success":true}');
        }
    }

    public class ErroMock implements HttpCalloutMock {
        private Integer status;
        private Integer codigo;
        private String mensagem;

        public ErroMock(Integer status, Integer codigo, String mensagem) {
            this.status = status;
            this.codigo = codigo;
            this.mensagem = mensagem;
        }

        public HttpResponse respond(HttpRequest req) {
            return resposta(this.status, JSON.serialize(new Map<String, Object>{
                'message' => this.mensagem,
                'code' => this.codigo,
                'success' => false
            }));
        }
    }

    private static HttpResponse resposta(Integer status, String corpo) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(status);
        res.setHeader('Content-Type', 'application/json');
        res.setBody(corpo);
        return res;
    }
}