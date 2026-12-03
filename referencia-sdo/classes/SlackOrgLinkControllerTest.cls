@IsTest
private class SlackOrgLinkControllerTest {

    private static final String FED_EMAIL_1 = 'slacktest+adam_ferris@example.com';
    private static final String FED_EMAIL_2 = 'slacktest+admin_user@example.com';

    @TestSetup
    static void seedFederatedUsers() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        insert new List<User>{
            new User(
                FirstName = 'Slack', LastName = 'TestAdam',
                Username = 'slacktest_adam_' + DateTime.now().getTime() + '@example.com.invalid',
                Email = FED_EMAIL_1,
                FederationIdentifier = FED_EMAIL_1,
                Alias = 'sladam', TimeZoneSidKey = 'America/Los_Angeles',
                LocaleSidKey = 'en_US', EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US', ProfileId = p.Id, IsActive = true
            ),
            new User(
                FirstName = 'Slack', LastName = 'TestAdmin',
                Username = 'slacktest_admin_' + DateTime.now().getTime() + '@example.com.invalid',
                Email = FED_EMAIL_2,
                FederationIdentifier = FED_EMAIL_2,
                Alias = 'sladmn', TimeZoneSidKey = 'America/Los_Angeles',
                LocaleSidKey = 'en_US', EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US', ProfileId = p.Id, IsActive = true
            )
        };
    }

    private class UsersMock implements HttpCalloutMock {
        Integer status;
        String body;
        UsersMock(Integer status, String body) {
            this.status = status;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(status);
            res.setHeader('Content-Type', 'application/json');
            res.setBody(body);
            return res;
        }
    }

    // Custom Metadata records can't be DML-inserted, so we build an in-memory
    // SObject and inject it through the controller's @TestVisible hook.
    private static Slack__mdt buildDetails(String enterpriseId, String orgUuid) {
        return buildDetails(enterpriseId, orgUuid, 'fernanda.barbosa@salesforce.com');
    }

    private static Slack__mdt buildDetails(String enterpriseId, String orgUuid, String ownerEmail) {
        Slack__mdt d = new Slack__mdt();
        d.Enterprise_ID__c = enterpriseId;
        d.Org_UUID__c = orgUuid;
        d.Owner_Email__c = ownerEmail;
        SlackOrgLinkController.setMockDetails(d);
        return d;
    }

    @IsTest
    static void getSlackOrgDetails_returnsAllFields() {
        Slack__mdt d = buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236');
        d.Org_Name__c = 'Slack Demo 31582';
        d.Org__c = 'slack-demo-31582';
        d.Org_Url__c = 'https://slack-demo-31582.enterprise.slack.com/';
        SlackOrgLinkController.setMockDetails(d);

        Test.startTest();
        SlackOrgLinkController.SlackOrgDetails out = SlackOrgLinkController.getSlackOrgDetails();
        Test.stopTest();

        Assert.areEqual('Slack Demo 31582', out.environmentName);
        Assert.areEqual('slack-demo-31582', out.domain);
        Assert.areEqual('E0B1QEQB4E7', out.slackId);
        Assert.areEqual('79350b14-4ee1-11f1-a57b-d6e36552d236', out.orgId);
        Assert.areEqual('https://slack-demo-31582.enterprise.slack.com/', out.workspaceUrl);
    }

    @IsTest
    static void getSlackOrgDetails_throwsWhenOrgUuidMissing() {
        buildDetails('E0B1QEQB4E7', null);

        Test.startTest();
        try {
            SlackOrgLinkController.getSlackOrgDetails();
            Assert.fail('Expected SlackOrgLinkException when Org_UUID__c is blank');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('No Slack Org details'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getSlackOrgDetails_throwsWhenNoRecord() {
        // Brix not installed: no Slack__mdt row at all.
        SlackOrgLinkController.setMockDetails(null);

        Test.startTest();
        try {
            SlackOrgLinkController.getSlackOrgDetails();
            Assert.fail('Expected SlackOrgLinkException when no Slack__mdt row exists');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('No Slack Org details'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getOrgUsers_parsesArrayOnSuccess() {
        // The intersection-by-FID is the test's whole point. @TestSetup
        // creates two predictable federated users; reuse their FIDs as the
        // Slack-side `email` values so the SOQL `IN :slackEmails` filter
        // returns exactly two rows.
        buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236');
        String body = '[' +
            '{"id":"79351712-4ee1-11f1-a57b-d6e36552d236","slack_id":"U0B2XV6RFE3",' +
            '"username":"adam_ferris","email":"' + FED_EMAIL_1 + '",' +
            '"is_primary_user":false},' +
            '{"id":"79352086-4ee1-11f1-a57b-d6e36552d236","slack_id":"U0B3H1SKXGU",' +
            '"username":"admin_user","email":"' + FED_EMAIL_2 + '",' +
            '"is_primary_user":true}' +
            ']';
        Test.setMock(HttpCalloutMock.class, new UsersMock(200, body));

        Test.startTest();
        List<SlackOrgLinkController.SlackUser> users = SlackOrgLinkController.getOrgUsers();
        Test.stopTest();

        Assert.areEqual(2, users.size());
        // Primary user comes first regardless of Demo Zone's response order.
        Assert.areEqual('admin_user', users[0].slackUserName,
            'primary user should be sorted to the top of the list');
        Assert.isTrue(users[0].isPrimaryUser);
        Assert.areEqual(FED_EMAIL_2, users[0].email);
        // Primary's displayName comes from the matched Salesforce User
        // (the SDO owner), same as every other row.
        Assert.areEqual('Slack TestAdmin', users[0].displayName);
        Assert.isNotNull(users[0].photoUrl, 'photoUrl should be set from User.SmallPhotoUrl');
        // Non-primary follows.
        Assert.areEqual('adam_ferris', users[1].slackUserName);
        Assert.areEqual('79351712-4ee1-11f1-a57b-d6e36552d236', users[1].slackUserId);
        Assert.isFalse(users[1].isPrimaryUser);
        Assert.areEqual('Slack TestAdam', users[1].displayName);
        Assert.isNotNull(users[1].photoUrl, 'photoUrl should be set from User.SmallPhotoUrl');
    }

    @IsTest
    static void getOrgUsers_throwsWhenOrgUuidMissing() {
        buildDetails('E0B1QEQB4E7', null);

        Test.startTest();
        try {
            SlackOrgLinkController.getOrgUsers();
            Assert.fail('Expected SlackOrgLinkException when Org_UUID__c is blank');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('No Slack Org details'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getOrgUsers_throwsWhenApiNon200() {
        buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236');
        Test.setMock(HttpCalloutMock.class, new UsersMock(404, '{"detail":"not found"}'));

        Test.startTest();
        try {
            SlackOrgLinkController.getOrgUsers();
            Assert.fail('Expected SlackOrgLinkException on non-200 response');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('404'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getUserMagicLink_returnsLinkOnSuccess() {
        buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236');
        Test.setMock(HttpCalloutMock.class, new UsersMock(200,
            '{"magic_link":"https://app.slack.com/e/slack-demo-22192/login/z-app-abc","token":"z-app-abc"}'));

        Test.startTest();
        String link = SlackOrgLinkController.getUserMagicLink('adam_ferris');
        Test.stopTest();

        Assert.areEqual('https://app.slack.com/e/slack-demo-22192/login/z-app-abc', link);
    }

    @IsTest
    static void getUserMagicLink_throwsWhenOrgUuidMissing() {
        buildDetails('E0B1QEQB4E7', null);

        Test.startTest();
        try {
            SlackOrgLinkController.getUserMagicLink('adam_ferris');
            Assert.fail('Expected SlackOrgLinkException when Org_UUID__c is blank');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('No Slack Org details'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getUserMagicLink_throwsWhenOwnerEmailMissing() {
        buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236', null);

        Test.startTest();
        try {
            SlackOrgLinkController.getUserMagicLink('adam_ferris');
            Assert.fail('Expected SlackOrgLinkException when Owner_Email__c is blank');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('No Slack Org details'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getUserMagicLink_throwsWhenApiNon200() {
        buildDetails('E0B1QEQB4E7', '79350b14-4ee1-11f1-a57b-d6e36552d236');
        Test.setMock(HttpCalloutMock.class, new UsersMock(500, '{"detail":"boom"}'));

        Test.startTest();
        try {
            SlackOrgLinkController.getUserMagicLink('adam_ferris');
            Assert.fail('Expected SlackOrgLinkException on non-200 response');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('500'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getUserMagicLink_throwsWhenSlackUserNameMissing() {
        Test.startTest();
        try {
            SlackOrgLinkController.getUserMagicLink('');
            Assert.fail('Expected SlackOrgLinkException when slackUserName is blank');
        } catch (SlackOrgLinkController.SlackOrgLinkException e) {
            Assert.isTrue(e.getMessage().contains('slackUserName'));
        }
        Test.stopTest();
    }
}