@IsTest
private class ReclameAquiTicketsDTOTest {

    @IsTest
    static void deveConverterUmTicketCompleto() {
        Map<String, Object> ticket = ReclameAquiTestFactory.ticket('T1', '2026-11-27T19:27:05.000Z');
        ticket.put('rating', '9');
        ticket.put('resolved_issue', true);
        ticket.put('ra_status', new List<Integer>{ 18 });
        String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>{ ticket }, 1, 50, 1);

        ReclameAquiTicketsDTO.PaginaDTO pagina = ReclameAquiTicketsDTO.parse(corpo);

        Assert.areEqual(1, pagina.tickets.size(), 'Deve ler o ticket');
        ReclameAquiTicketsDTO.TicketDTO dto = pagina.tickets[0];
        Assert.areEqual('T1', dto.id, 'Deve ler o id');
        Assert.areEqual('RA-T1', dto.idPublico, 'Deve ler o ID público');
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 27, 10, 0, 0), dto.criadoEm, 'Data de criação em UTC');
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 27, 19, 27, 5), dto.modificadoEm, 'Data de modificação em UTC');
        Assert.isTrue(dto.ativo, 'Deve ler active');
        Assert.areEqual(1, dto.statusIds.size(), 'Deve ler a lista de status');
        Assert.areEqual(18, dto.statusIds[0], 'Deve ler o código do status');
        Assert.areEqual('Maria Souza', dto.nomeConsumidor, 'Deve ler o nome do consumidor');
        Assert.areEqual('maria@exemplo.com', dto.emailConsumidor, 'Deve ler o e-mail do consumidor');
        Assert.areEqual('Produto chegou quebrado', dto.titulo, 'Deve ler o título');
        Assert.areEqual('Recebi o produto com a tela trincada.', dto.descricao, 'Deve ler a descrição');
        Assert.areEqual(9, dto.nota, 'A nota vem como texto e deve virar número');
        Assert.isTrue(dto.resolvido, 'Deve ler resolved_issue');
        Assert.isFalse(dto.podeSolicitarAvaliacao, 'Deve ler request_evaluation');

        Assert.areEqual(1, dto.interacoes.size(), 'Deve ler as interações');
        ReclameAquiTicketsDTO.InteracaoDTO interacao = dto.interacoes[0];
        Assert.areEqual('INT-T1', interacao.id, 'Deve ler o id da interação');
        Assert.areEqual(1, interacao.tipoId, 'Deve ler o tipo da interação');
        Assert.areEqual('Recebi o produto com a tela trincada.', interacao.mensagem, 'Deve ler a mensagem');
        Assert.areEqual(Datetime.newInstanceGmt(2026, 11, 27, 10, 0, 0), interacao.criadaEm, 'Data da interação em UTC');
    }

    @IsTest
    static void deveLerAPaginacaoDoMeta() {
        String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>(), 2, 50, 120);

        ReclameAquiTicketsDTO.PaginaDTO pagina = ReclameAquiTicketsDTO.parse(corpo);

        Assert.areEqual(2, pagina.numero, 'Número da página');
        Assert.areEqual(50, pagina.tamanho, 'Tamanho da página');
        Assert.areEqual(120, pagina.total, 'Total de tickets');
        Assert.areEqual(0, pagina.tickets.size(), 'Página sem tickets');
    }

    @IsTest
    static void deveTratarNotaMenosUmComoSemAvaliacao() {
        Map<String, Object> semNota = ReclameAquiTestFactory.ticket('T1', '2026-11-27T19:27:05.000Z');
        Map<String, Object> comNota = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:28:05.000Z');
        comNota.put('rating', '7');
        String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>{ semNota, comNota }, 1, 50, 2);

        ReclameAquiTicketsDTO.PaginaDTO pagina = ReclameAquiTicketsDTO.parse(corpo);

        Assert.isNull(pagina.tickets[0].nota, 'rating -1 significa sem avaliação e deve virar nulo');
        Assert.areEqual(7, pagina.tickets[1].nota, 'rating 7 deve virar o número 7');
    }

    @IsTest
    static void deveTratarCamposAusentesSemErro() {
        String corpo = '{"data":[{"id":"T1"}],"meta":{"page":{"number":1,"size":50},"total":1}}';

        ReclameAquiTicketsDTO.TicketDTO dto = ReclameAquiTicketsDTO.parse(corpo).tickets[0];

        Assert.areEqual('T1', dto.id, 'Deve ler o id');
        Assert.isNull(dto.modificadoEm, 'Data ausente deve continuar nula');
        Assert.isNull(dto.ativo, 'Boolean ausente deve continuar nulo');
        Assert.isNull(dto.nomeConsumidor, 'Sem customer, o nome deve ser nulo');
        Assert.isNull(dto.nota, 'Sem rating, a nota deve ser nula');
        Assert.areEqual(0, dto.statusIds.size(), 'Sem ra_status, a lista deve vir vazia');
        Assert.areEqual(0, dto.interacoes.size(), 'Sem interactions, a lista deve vir vazia');
    }

    @IsTest
    static void deveTratarRespostaSemTickets() {
        ReclameAquiTicketsDTO.PaginaDTO pagina = ReclameAquiTicketsDTO.parse(ReclameAquiGetTicketsApiMocks.CORPO_VAZIO);

        Assert.areEqual(0, pagina.tickets.size(), 'Sem tickets, a lista deve vir vazia');
        Assert.areEqual(0, pagina.total, 'Deve ler o total zero');
    }

    @IsTest
    static void deveLancarExcecaoQuandoOCorpoNaoForJson() {
        try {
            ReclameAquiTicketsDTO.parse('<html>isto nao e JSON</html>');
            Assert.fail('Corpo que não é JSON deve lançar exceção');
        } catch (JSONException e) {
            Assert.isNotNull(e.getMessage(), 'A exceção deve trazer mensagem');
        }
    }

    @IsTest
    static void deveLancarExcecaoQuandoDataOuTipoEstiveremForaDoContrato() {
        Map<String, Object> dataInvalida = ReclameAquiTestFactory.ticket('T1', 'ontem');
        Map<String, Object> tipoInvalido = ReclameAquiTestFactory.ticket('T2', '2026-11-27T19:27:05.000Z');
        tipoInvalido.put('active', 'sim');

        for (Map<String, Object> ticket : new List<Map<String, Object>>{ dataInvalida, tipoInvalido }) {
            String corpo = ReclameAquiTestFactory.corpoPagina(new List<Object>{ ticket }, 1, 50, 1);
            Boolean lancou = false;
            try {
                ReclameAquiTicketsDTO.parse(corpo);
            } catch (Exception e) {
                lancou = true;
            }
            Assert.isTrue(lancou, 'Valor fora do contrato deve lançar exceção: ' + corpo);
        }
    }
}