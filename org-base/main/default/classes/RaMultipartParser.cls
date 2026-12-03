public with sharing class RaMultipartParser {

    private static final String QUEBRA = '\r\n';

    public static Map<String, String> ler(String contentType, Blob corpo) {
        Map<String, String> campos = new Map<String, String>();
        String boundary = extrairBoundary(contentType);
        if (boundary == null || corpo == null) {
            return campos;
        }

        // split usa regex: o quote evita que '.', '+' etc. do boundary virem comandos
        for (String parte : corpo.toString().split('--' + Pattern.quote(boundary))) {
            Integer fimDoCabecalho = parte.indexOf(QUEBRA + QUEBRA);
            if (fimDoCabecalho < 0) {
                continue;   // trecho vazio ou o "--" que fecha o corpo
            }
            String cabecalho = parte.substring(0, fimDoCabecalho);
            String valor = parte.substring(fimDoCabecalho + 4);
            if (valor.endsWith(QUEBRA)) {
                valor = valor.substring(0, valor.length() - 2);   // a quebra antes do próximo boundary
            }

            Matcher nome = Pattern.compile('name="([^"]+)"').matcher(cabecalho);
            if (nome.find()) {
                campos.put(nome.group(1), valor);
            }
        }
        return campos;
    }

    private static String extrairBoundary(String contentType) {
        if (String.isBlank(contentType)) {
            return null;
        }
        Matcher achado = Pattern.compile('boundary="?([^";\\s]+)"?').matcher(contentType);
        return achado.find() ? achado.group(1) : null;
    }
}