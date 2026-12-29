@IsTest
private class SmartyZipPulseCheckTest {
    private class StatusMock implements HttpCalloutMock {
        private Integer statusCode;

        StatusMock(Integer statusCode) {
            this.statusCode = statusCode;
        }

        public HttpResponse respond(HttpRequest request) {
            System.assertEquals('GET', request.getMethod(), 'Pulse check must stay a read-only GET.');
            System.assert(
                request.getEndpoint().startsWith('callout:Smarty_ZIP/lookup?zipcode='),
                'Pulse check must use the Smarty ZIP Named Credential.'
            );

            HttpResponse response = new HttpResponse();
            response.setStatusCode(statusCode);
            response.setBody('[]');
            return response;
        }
    }

    private class TimeoutMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            throw new System.CalloutException('Read timed out');
        }
    }

    @IsTest
    static void blankZipUsesDefaultAndReportsLive() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(200));
        SmartyZipPulseCheck.PulseRequest request = new SmartyZipPulseCheck.PulseRequest();

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(
            new List<SmartyZipPulseCheck.PulseRequest>{ request }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals('Smarty ZIP', results[0].integrationName);
        System.assertEquals('live', results[0].verdict);
        System.assertEquals(200, results[0].httpStatus);
        System.assert(results[0].responseTimeMs >= 0);
        System.assert(results[0].reason.contains('HTTP 200'));
    }

    @IsTest
    static void emptyRequestListUsesDefaultZip() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(200));

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(
            new List<SmartyZipPulseCheck.PulseRequest>()
        );
        Test.stopTest();

        System.assertEquals('live', results[0].verdict);
    }

    @IsTest
    static void rejectedCredentialsAreFailed() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(401));

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(null);
        Test.stopTest();

        System.assertEquals('failed', results[0].verdict);
        System.assertEquals(401, results[0].httpStatus);
        System.assert(results[0].reason.contains('rejected the stored credentials'));
    }

    @IsTest
    static void serverErrorIsFailed() {
        Test.setMock(HttpCalloutMock.class, new StatusMock(503));

        SmartyZipPulseCheck.PulseRequest request = new SmartyZipPulseCheck.PulseRequest();
        request.zipCode = '10001';

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(
            new List<SmartyZipPulseCheck.PulseRequest>{ request }
        );
        Test.stopTest();

        System.assertEquals('failed', results[0].verdict);
        System.assertEquals(503, results[0].httpStatus);
    }

    @IsTest
    static void timeoutIsFailed() {
        Test.setMock(HttpCalloutMock.class, new TimeoutMock());

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(null);
        Test.stopTest();

        System.assertEquals('failed', results[0].verdict);
        System.assertEquals(0, results[0].httpStatus);
        System.assert(results[0].reason.contains('Read timed out'));
    }

    @IsTest
    static void invalidZipDoesNotCallOut() {
        SmartyZipPulseCheck.PulseRequest request = new SmartyZipPulseCheck.PulseRequest();
        request.zipCode = 'ABCDE';

        Test.startTest();
        List<SmartyZipPulseCheck.PulseResult> results = SmartyZipPulseCheck.checkPulse(
            new List<SmartyZipPulseCheck.PulseRequest>{ request }
        );
        Test.stopTest();

        System.assertEquals('failed', results[0].verdict);
        System.assertEquals(0, results[0].httpStatus);
        System.assertEquals('ZIP code must be 5 digits.', results[0].reason);
    }
}
