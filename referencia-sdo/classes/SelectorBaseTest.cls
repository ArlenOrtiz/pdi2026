@isTest
private class SelectorBaseTest {

    private class TestSelector extends SelectorBase {
        public TestSelector() {
            super(
                new List<SObjectField>{
                    Account.Id,
                    Account.Name
                },
                new Map<String, List<SObjectField>>{
                    'Owner' => new List<SObjectField>{
                        User.Name
                    }
                },
                'Account'
            );
        }

        public List<Account> getAccountsByIds(Set<Id> accountIds) {
            this.resetState();
            this.whereQuery = ' WHERE Id IN :accountIds';
            this.bindVars.put('accountIds', accountIds);
            return (List<Account>) this.executeQuery();
        }

        public List<Account> getAccountsByName(String name) {
            this.resetState();
            this.whereQuery = ' WHERE Name = :name';
            this.bindVars.put('name', name);
            return (List<Account>) this.executeQuery();
        }

        public List<Account> getAllAccounts() {
            this.resetState();
            return (List<Account>) this.executeQuery();
        }

        public List<Account> getAccountsWithContacts(Set<Id> accountIds) {
            this.resetState();
            this.whereQuery = ' WHERE Id IN :accountIds';
            this.bindVars.put('accountIds', accountIds);
            this.addSubquery('SELECT Id, LastName FROM Contacts');
            return (List<Account>) this.executeQuery();
        }

        public void exposeAddSubquery(String subquery) {
            this.addSubquery(subquery);
        }

        private void resetState() {
            this.whereQuery = '';
            this.bindVars.clear();
            this.subqueries.clear();
            this.makeQueryString();
        }
    }

    @isTest
    static void testQueryConstruction() {
        TestSelector selector = new TestSelector();

        System.assertEquals(
            'SELECT Id, Name, Owner.Name FROM Account ',
            selector.query,
            'Query base deve ser montada corretamente'
        );
    }

    @isTest
    static void testGetAccountsByIds() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        TestSelector selector = new TestSelector();

        Test.startTest();
        List<Account> results = selector.getAccountsByIds(new Set<Id>{ acc.Id });
        Test.stopTest();

        System.assertEquals(1, results.size(), 'Deve retornar 1 conta');
        System.assertEquals('Test Account', results[0].Name, 'Nome deve ser Test Account');
        System.assertNotEquals(null, results[0].Owner.Name, 'Campo relacionado deve ser carregado');
    }

    @isTest
    static void testGetAccountsByName() {
        Account acc = new Account(Name = 'Unique Name');
        insert acc;

        TestSelector selector = new TestSelector();

        Test.startTest();
        List<Account> results = selector.getAccountsByName('Unique Name');
        Test.stopTest();

        System.assertEquals(1, results.size(), 'Deve retornar 1 conta');
    }

    @isTest
    static void testEmptyResults() {
        TestSelector selector = new TestSelector();

        Test.startTest();
        List<Account> results = selector.getAccountsByIds(new Set<Id>());
        Test.stopTest();

        System.assertEquals(0, results.size(), 'Não deve retornar registros');
    }

    @isTest
    static void testAddSubquery() {
        TestSelector selector = new TestSelector();

        selector.exposeAddSubquery('SELECT Id FROM Contacts');
        selector.makeQueryString();

        System.assert(selector.query.contains('(SELECT Id FROM Contacts)'), 'Query deve conter a subquery');
    }

    @isTest
    static void testMakeQueryStringRebuilds() {
        TestSelector selector = new TestSelector();

        selector.whereQuery = ' WHERE Name = \'Test\'';
        selector.makeQueryString();

        System.assert(selector.query.contains('WHERE Name'), 'Query deve conter o WHERE');
    }

    @isTest
    static void testExecuteQueryWithSubquery() {
        Account acc = new Account(Name = 'Account With Contact');
        insert acc;

        Contact con = new Contact(LastName = 'Contato Teste', AccountId = acc.Id);
        insert con;

        TestSelector selector = new TestSelector();

        Test.startTest();
        List<Account> results = selector.getAccountsWithContacts(new Set<Id>{ acc.Id });
        Test.stopTest();

        System.assertEquals(1, results.size(), 'Deve retornar a conta');
        System.assertEquals(1, results[0].Contacts.size(), 'Deve carregar a subquery de contatos');
        System.assertEquals('Contato Teste', results[0].Contacts[0].LastName, 'Contato deve ser retornado na subquery');
    }
}