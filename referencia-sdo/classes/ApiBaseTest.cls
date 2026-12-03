@isTest
private class ApiBaseTest {

    private class TestApi extends ApiBase {
        protected override String getEndpointPath() {
            return '/test';
        }

        protected override String getHttpMethod() {
            return 'POST';
        }

        protected override String getSourceObject() {
            return 'Account';
        }

        protected override String getBaseUrl() {
            return 'https://api.example.com';
        }

        protected override String getSystemName() {
            return 'Test System';
        }
    }

    private class TestApiWithCustomHeaders extends ApiBase {
        protected override String getEndpointPath() {
            return '/custom';
        }

        protected override String getHttpMethod() {
            return 'GET';
        }

        protected override String getSourceObject() {
            return 'Contact';
        }

        protected override String getBaseUrl() {
            return 'https://api.example.com';
        }

        protected override String getSystemName() {
            return 'Custom System';
        }

        protected override Map<String, String> getHeaders() {
            return new Map<String, String>{
                'Content-Type' => 'application/json',
                'X-Custom-Header' => 'custom-value'
            };
        }

        protected override Integer getTimeout() {
            return 60000;
        }
    }

    private class SuccessMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success":true}');
            return res;
        }
    }

    private class ErrorMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"error":"Internal Server Error"}');
            return res;
        }
    }

    @isTest
    static void testSendSuccess() {
        Test.setMock(HttpCalloutMock.class, new SuccessMock());

        TestApi api = new TestApi();

        Test.startTest();
        api.send('{"test":true}');
        Test.stopTest();

        System.assertEquals(true, api.isSuccess(), 'Deve ser sucesso');
        System.assertEquals(200, api.getStatusCode(), 'Status code deve ser 200');
        System.assertNotEquals(null, api.getResponseBody(), 'Response body não deve ser null');
        System.assertEquals(1, api.getLogs().size(), 'Deve ter 1 log');
    }

    @isTest
    static void testSendError() {
        Test.setMock(HttpCalloutMock.class, new ErrorMock());

        TestApi api = new TestApi();

        Test.startTest();
        api.send('{"test":true}');
        Test.stopTest();

        System.assertEquals(false, api.isSuccess(), 'Não deve ser sucesso');
        System.assertEquals(500, api.getStatusCode(), 'Status code deve ser 500');
        System.assertEquals(1, api.getLogs().size(), 'Deve ter 1 log');
    }

    @isTest
    static void testInitialState() {
        TestApi api = new TestApi();

        System.assertEquals(false, api.isSuccess(), 'isSuccess deve ser false antes de enviar');
        System.assertEquals(null, api.getResponseBody(), 'Response body deve ser null antes de enviar');
        System.assertEquals(null, api.getStatusCode(), 'Status code deve ser null antes de enviar');
        System.assertEquals(0, api.getLogs().size(), 'Não deve ter logs antes de enviar');
    }

    @isTest
    static void testCustomHeadersAndTimeout() {
        Test.setMock(HttpCalloutMock.class, new SuccessMock());

        TestApiWithCustomHeaders api = new TestApiWithCustomHeaders();

        Test.startTest();
        api.send('{}');
        Test.stopTest();

        System.assertEquals(true, api.isSuccess(), 'Deve ser sucesso');
        System.assertEquals(1, api.getLogs().size(), 'Deve ter 1 log');
    }
}