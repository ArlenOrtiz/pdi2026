@IsTest
private class RaMultipartParserTest {

    private static Blob corpo(String boundary, Map<String, String> campos) {
        String texto = '';
        for (String nome : campos.keySet()) {
            texto += '--' + boundary + '\r\n'
                + 'Content-Disposition: form-data; name="' + nome + '"\r\n\r\n'
                + campos.get(nome) + '\r\n';
        }
        return Blob.valueOf(texto + '--' + boundary + '--\r\n');
    }

    @IsTest
    static void deveLerOsCamposDoCorpoMultipart() {
        Blob entrada = corpo('limite123', new Map<String, String>{
            'id' => 'a4t000000000001',
            'message' => 'Primeira linha\r\nSegunda linha'
        });

        Map<String, String> campos = RaMultipartParser.ler('multipart/form-data; boundary=limite123', entrada);

        Assert.areEqual('a4t000000000001', campos.get('id'), 'Deveria ler o campo id');
        Assert.areEqual('Primeira linha\r\nSegunda linha', campos.get('message'),
            'Deveria preservar quebras de linha dentro do valor');
    }

    @IsTest
    static void deveAceitarBoundaryEntreAspasEComCaracteresDeRegex() {
        // '.' e '+' são especiais em regex: sem o Pattern.quote o split quebraria
        Blob entrada = corpo('a.b+c', new Map<String, String>{ 'id' => '123' });

        Map<String, String> campos = RaMultipartParser.ler('text/plain; boundary="a.b+c"', entrada);

        Assert.areEqual('123', campos.get('id'), 'Deveria ler o campo mesmo com boundary entre aspas e com . e +');
    }

    @IsTest
    static void naoDeveLerNadaSemBoundaryNoContentType() {
        Blob entrada = corpo('limite', new Map<String, String>{ 'id' => '123' });

        Assert.isTrue(RaMultipartParser.ler('application/json', entrada).isEmpty(),
            'Sem boundary no Content-Type não há como separar as partes');
        Assert.isTrue(RaMultipartParser.ler(null, entrada).isEmpty(),
            'Sem Content-Type deveria devolver mapa vazio');
    }

    @IsTest
    static void naoDeveLerNadaSemCorpo() {
        Assert.isTrue(RaMultipartParser.ler('text/plain; boundary=limite', null).isEmpty(),
            'Sem corpo deveria devolver mapa vazio');
    }
}