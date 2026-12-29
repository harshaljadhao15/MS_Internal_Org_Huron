@IsTest
private class CertificateStatusSyncTest {
    private class SyncMock implements HttpCalloutMock {
        private Boolean failToken;
        private SyncMock(Boolean failToken) {
            this.failToken = failToken;
        }
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            if (failToken) {
                response.setStatusCode(400);
                response.setBody('{"error":"invalid_grant"}');
                return response;
            }
            response.setStatusCode(200);
            if (request.getEndpoint().contains('/oauth2/token')) {
                response.setBody('{"access_token":"test-token","token_type":"Bearer"}');
            } else {
                response.setBody(
                    '{"done":true,"totalSize":1,"records":[{"DeveloperName":"Dummy_MCP_Query_Test","MasterLabel":"Dummy MCP Query Test","ExpirationDate":"2027-12-16T00:00:00.000+0000"}]}'
                );
            }
            return response;
        }
    }

    @IsTest
    static void syncUpsertsCertificateAndRemovesStaleRows() {
        insert new Certificate_Status__c(
            Name = 'Old Certificate',
            Developer_Name__c = 'Old_Certificate',
            Expiration_Date__c = Date.today()
        );
        Test.setMock(HttpCalloutMock.class, new SyncMock(false));

        Test.startTest();
        CertificateStatusSync.sync();
        Test.stopTest();

        Certificate_Status__c row = [
            SELECT Name, Developer_Name__c, Expiration_Date__c
            FROM Certificate_Status__c
            WHERE Developer_Name__c = 'Dummy_MCP_Query_Test'
        ];
        System.assertEquals('Dummy MCP Query Test', row.Name);
        System.assertEquals(Date.newInstance(2027, 12, 16), row.Expiration_Date__c);
        System.assertEquals(0, [SELECT COUNT() FROM Certificate_Status__c WHERE Developer_Name__c = 'Old_Certificate']);
    }

    @IsTest
    static void tokenFailureRaises() {
        Test.setMock(HttpCalloutMock.class, new SyncMock(true));
        try {
            CertificateStatusSync.sync();
            System.assert(false, 'Expected the token failure to raise.');
        } catch (CertificateStatusSync.CertificateStatusException ex) {
            System.assert(ex.getMessage().contains('400'));
        }
    }

    @IsTest
    static void scheduleDailyCreatesOneJob() {
        Test.setMock(HttpCalloutMock.class, new SyncMock(false));
        Test.startTest();
        CertificateStatusSync.scheduleDaily();
        CertificateStatusSync.scheduleDaily();
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name = 'Certificate Status Sync']);
    }
}